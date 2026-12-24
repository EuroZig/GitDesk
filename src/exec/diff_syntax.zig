//! The colours of a diff's lines by their language: the old and the new file read, each up to
//! `syntax_limit`, tokenised on a thread each through the runs of lines a hunk shows of it, for a
//! time at most, and each line of a hunk given the spans of its line of the file, as GitHub
//! Desktop picks the side (`getLineFilters` of `app/src/ui/diff/syntax-highlighting/index.ts`)
//! (docs/adr/0288-the-diff-is-coloured-by-its-language.md, decision 1). How much of a file is
//! read and where the tokeniser starts are
//! docs/adr/0305-a-hunk-far-into-a-file-is-coloured-from-near-it.md.
//!
//! A run whose first line lies within `sync_reach` lines of where the tokeniser is, the top of
//! the file first, is tokenised on from there; one further is tokenised anew from `sync_lines`
//! above it, at the first blank line among them, with no rule left open, as Vim's
//! `syntax sync minlines` does. A run that starts inside a comment or a string of more lines than
//! that has the colours of code until it ends.
//!
//! A line longer than `syntax.Lines.max_line`, a minified file's, has no colours, and the
//! tokeniser starts anew after it: it costs the budget nothing.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const t = @import("gitdesk_machine").types;
const syntax = @import("gitdesk_syntax");
const git = @import("git.zig");

/// How much of each file is read at most, against a file of any size: 64 MiB. A line past it,
/// and the line it cuts, have no colours.
const syntax_limit = 64 * 1024 * 1024;

/// How far ahead of where the tokeniser is, in lines, the first line of a run may lie for the
/// lines between to be tokenised: a run further is tokenised anew near it. Tokenising a thousand
/// lines costs some milliseconds, a part of `syntax_budget` the exact colours are worth.
const sync_reach = 1000;

/// How many lines above a run the tokeniser starts anew where the run lies past `sync_reach`:
/// a construct opened further above, and still open, is not seen.
const sync_lines = 200;

comptime {
    std.debug.assert(sync_lines <= sync_reach);
}

/// How long each side of a diff is tokenised for at most, the compiling of a grammar's regexes
/// left out: the lines of the diff past the one it reached have no colours.
pub const syntax_budget: Io.Duration = .fromMilliseconds(150);

/// Where a side of a diff is read from: its colours and the version of an image it shows.
pub const Source = union(enum) {
    /// The side is no file: the diff adds or deletes it.
    none,
    /// The blob of the repository with this id.
    blob: []const u8,
    /// The file of the working tree at this absolute path.
    tree: []const u8,

    /// The first `limit` bytes of the side, or all of it where it is shorter, in `r.arena`; null
    /// for a side that is no file, and for one of the working tree that `readFile` reads none of.
    pub fn read(source: Source, r: *git.Run, limit: usize) git.Error!?[]const u8 {
        return switch (source) {
            .none => null,
            .blob => |id| try r.head(&.{ "cat-file", "blob", id }, limit),
            .tree => |path| try readFile(r.io, r.arena, path, limit),
        };
    }
};

/// The first `limit` bytes of the regular file at `path`, or all of it where it is shorter, in
/// `a`; null where there is no regular file, a link neither, or it can't be read.
pub fn readFile(io: Io, a: Allocator, path: []const u8, limit: usize) error{ Canceled, OutOfMemory }!?[]u8 {
    const cwd = Io.Dir.cwd();
    const stat = cwd.statFile(io, path, .{ .follow_symlinks = false }) catch |e| return orNull(e);
    if (stat.kind != .file) return null;
    const file = cwd.openFile(io, path, .{}) catch |e| return orNull(e);
    defer file.close(io);
    const buffer = try a.alloc(u8, @min(stat.size, limit));
    return buffer[0 .. file.readPositionalAll(io, buffer, 0) catch |e| return orNull(e)];
}

/// Null for an error of the disk, which `readFile` reads no file through; a cancel stays one.
fn orNull(e: anyerror) error{Canceled}!?[]u8 {
    return if (e == error.Canceled) error.Canceled else null;
}

/// What a diff's colours are made of.
pub const Request = struct {
    /// The file, whose name says its language.
    path: []const u8,
    old: Source,
    new: Source,
    /// The text of a line of context is the new file's, as a diff that hides white space shows
    /// it: it takes the new file's colours.
    context_of_new: bool = false,
};

/// What colours the lines: the grammars, and the allocator the tokeniser works in, which the
/// threads share.
pub const Colouring = struct {
    gpa: Allocator,
    languages: *syntax.Languages,
    budget: Io.Duration,
};

const Side = enum { old, new };

/// `hunks` with the spans of each line whose side was coloured that far: the lines are copied
/// into `r.arena`, their texts not. A side that can't be read, of a language not known, past
/// `syntax_limit`, not UTF-8 or that the tokeniser gives up on leaves its lines without spans: no
/// error but a cancel and a lack of memory fails it.
pub fn colour(
    r: *git.Run,
    colouring: Colouring,
    request: Request,
    hunks: []const t.DiffHunk,
) error{ Canceled, OutOfMemory }![]const t.DiffHunk {
    const a = r.arena;
    var any_added = false;
    var any_removed = false;
    for (hunks) |hunk| for (hunk.lines) |line| switch (line.kind) {
        .added => any_added = true,
        .removed => any_removed = true,
        .context => {},
    };
    // GitHub Desktop's choice: a line of context is the old file's, or the new one's where the
    // diff only adds, so a diff of one kind of change reads one side.
    const context_side: Side = if (request.context_of_new or (any_added and !any_removed)) .new else .old;

    // The lines of each side a hunk shows, by their numbers from 0, as many as the hunks show
    // whatever their numbers.
    var numbers: [2]std.ArrayList(u32) = .{ .empty, .empty };
    for (hunks) |hunk| for (hunk.lines) |line| {
        const at = placeOf(line, context_side) orelse continue;
        try numbers[@backingInt(at.side)].append(a, at.line - 1);
    };
    var sides: [2]Coloured = undefined;
    for (&sides, &numbers) |*side, *list| side.* = try .init(a, ascendingApart(list.items), 0);
    const any = [2]bool{ sides[0].texts.len != 0, sides[1].texts.len != 0 };

    // The old side on a thread of its own where both are coloured.
    const io = r.io;
    var old_side = if (any[0] and any[1])
        io.async(colourSide, .{ r.beside(), colouring, request.path, request.old, &sides[0] })
    else
        null;
    // Both are awaited before a cancel or a lack of memory returns: each uses the arena of the work.
    var stopped: ?error{ Canceled, OutOfMemory } = null;
    if (any[1]) colourSide(r.beside(), colouring, request.path, request.new, &sides[1]) catch |e| {
        stopped = e;
    };
    if (old_side) |*f| f.await(io) catch |e| {
        stopped = stopped orelse e;
    } else if (any[0]) colourSide(r.beside(), colouring, request.path, request.old, &sides[0]) catch |e| {
        stopped = e;
    };
    if (stopped) |e| return e;

    const out = try a.alloc(t.DiffHunk, hunks.len);
    for (hunks, out) |hunk, *copy| {
        copy.* = hunk;
        const lines = try a.dupe(t.DiffLine, hunk.lines);
        for (lines) |*line| {
            const at = placeOf(line.*, context_side) orelse continue;
            const side = sides[@backingInt(at.side)];
            const k = side.indexOf(at.line - 1).?;
            // A line of the file other than the diff's, which changed since its patch was read,
            // has no colours.
            const text = side.texts[k] orelse continue;
            if (!std.mem.eql(u8, text, std.mem.trimEnd(u8, line.text, "\r"))) continue;
            line.syntax = side.spans[k];
        }
        copy.lines = lines;
    }
    return out;
}

/// `numbers` sorted, each once: the start of it, which it is rearranged into.
fn ascendingApart(numbers: []u32) []const u32 {
    std.mem.sortUnstable(u32, numbers, {}, std.sort.asc(u32));
    var n: usize = 0;
    for (numbers) |number| {
        if (n > 0 and numbers[n - 1] == number) continue;
        numbers[n] = number;
        n += 1;
    }
    return numbers[0..n];
}

/// A side of a diff as it is coloured: the lines wanted, and of those that were reached, the
/// line and its spans, by the place of each among those wanted. A side of a diff wants the lines
/// its hunks show, wherever in the file they stand; the file viewer every line.
const Coloured = struct {
    /// The numbers of the lines wanted, from 0, ascending and apart; null where each of the first
    /// `texts.len` lines is.
    numbers: ?[]const u32,
    texts: []?[]const u8,
    spans: [][]const t.SyntaxSpan,

    /// The lines numbered `numbers`, or where it is null the first `count`, not reached yet, in `a`.
    fn init(a: Allocator, numbers: ?[]const u32, count: usize) !Coloured {
        const n = if (numbers) |list| list.len else count;
        const side: Coloured = .{
            .numbers = numbers,
            .texts = try a.alloc(?[]const u8, n),
            .spans = try a.alloc([]const t.SyntaxSpan, n),
        };
        @memset(side.texts, null);
        @memset(side.spans, &.{});
        return side;
    }

    /// The number of the line wanted at place `k`.
    fn numberOf(side: Coloured, k: usize) usize {
        return if (side.numbers) |list| list[k] else k;
    }

    /// The place among those wanted of the line numbered `number`, or null where it is not wanted.
    fn indexOf(side: Coloured, number: usize) ?usize {
        const list = side.numbers orelse return if (number < side.texts.len) number else null;
        return std.sort.binarySearch(u32, list, number, struct {
            fn order(n: usize, item: u32) std.math.Order {
                return std.math.order(n, item);
            }
        }.order);
    }
};

/// Where the colours of a line come from: the side, and the number of its line there.
fn placeOf(line: t.DiffLine, context_side: Side) ?struct { side: Side, line: u32 } {
    const side: Side = switch (line.kind) {
        .removed => .old,
        .added => .new,
        .context => context_side,
    };
    const number = (if (side == .old) line.oldLine else line.newLine) orelse return null;
    if (number == 0) return null;
    return .{ .side = side, .line = number };
}

/// The spans of each of the `count` lines of `content`, a file's text, by the language of `path`,
/// from its first line on as far as `colouring.budget` allows, in `r.arena`: a line past it,
/// every line of a language not known, and those the tokeniser gives up on have none. Of the
/// file viewer, as a side of a diff is coloured.
pub fn colourText(
    r: *git.Run,
    colouring: Colouring,
    path: []const u8,
    content: []const u8,
    count: usize,
) error{OutOfMemory}![]const []const t.SyntaxSpan {
    const a = r.arena;
    var side: Coloured = try .init(a, null, count);
    tokenise(r.io, a, colouring, path, content, &side) catch |e| switch (e) {
        error.OutOfMemory => return error.OutOfMemory,
        else => {},
    };
    return side.spans;
}

/// Reads the side of `source` and tokenises its lines into `side`, as far as the time allows.
fn colourSide(
    run: git.Run,
    colouring: Colouring,
    path: []const u8,
    source: Source,
    side: *Coloured,
) error{ Canceled, OutOfMemory }!void {
    var r = run;
    const read = contentOf(&r, source) catch |e| switch (e) {
        error.Canceled, error.OutOfMemory => |stop| return stop,
        else => return,
    } orelse return;
    tokenise(r.io, r.arena, colouring, path, read, side) catch |e| switch (e) {
        error.OutOfMemory => return error.OutOfMemory,
        else => {},
    };
}

/// The side of `source` up to `syntax_limit`, without the line that limit cuts; null for a side
/// that is no file, no regular file, or whose text is not UTF-8. The text read is validated whole:
/// some milliseconds for a file of 10 MB.
fn contentOf(r: *git.Run, source: Source) !?[]const u8 {
    // A byte more, which tells a file longer than the limit.
    const read = try source.read(r, syntax_limit + 1) orelse return null;
    const whole = if (read.len > syntax_limit)
        read[0 .. (std.mem.findScalarLast(u8, read[0..syntax_limit], '\n') orelse return null) + 1]
    else
        read;
    if (!std.unicode.utf8ValidateSlice(whole)) return null;
    return whole;
}

/// Tokenises the runs of lines of `content` that `side` wants, in their order, by the grammar of
/// the language of `path`, for `colouring.budget` at most in all, and keeps each wanted line's
/// text and spans. A run within `sync_reach` lines of where the tokeniser is, the top first, is
/// tokenised on from there; one further is tokenised anew from where `skipToStart` puts it. The
/// lines between are found in one pass over `content`.
fn tokenise(
    io: Io,
    arena: Allocator,
    colouring: Colouring,
    path: []const u8,
    content: []const u8,
    side: *Coloured,
) !void {
    const count = side.texts.len;
    if (count == 0) return;
    var lines: Lines = .of(content);
    var top = lines;
    const grammar = try colouring.languages.acquireFile(path, top.next() orelse "") orelse return;
    defer colouring.languages.release(grammar);
    const deadline = Io.Clock.Timestamp.now(io, .awake).addDuration(.{ .raw = colouring.budget, .clock = .awake });
    var tokens: syntax.Lines = .init(colouring.gpa, grammar, .{ .io = io, .at = deadline });
    defer tokens.deinit();
    var spans: std.ArrayList(syntax.Span) = .empty;
    defer spans.deinit(colouring.gpa);
    // The number of the line `lines` gives next, from 0, and the place of the next line wanted.
    var i: usize = 0;
    var k: usize = 0;
    while (k < count) : (k += 1) {
        const want = side.numberOf(k);
        if (want - i > sync_reach) {
            i = skipToStart(&lines, i, want);
            tokens.restart();
        }
        while (i <= want) : (i += 1) {
            const line = lines.next() orelse return;
            spans.clearRetainingCapacity();
            try tokens.next(line, &spans);
            if (i < want) continue;
            const kept = try arena.alloc(t.SyntaxSpan, spans.items.len);
            for (spans.items, kept) |span, *to|
                to.* = .{ .span = .{ .start = span.start, .end = span.end }, .scope = span.scope };
            side.texts[k] = line;
            side.spans[k] = kept;
        }
    }
}

/// Moves `lines`, which gives the line numbered `from` next, on to where the tokeniser starts
/// anew for the run whose first line is numbered `first`, past `sync_reach` lines ahead: the
/// first of the `sync_lines` above it that is blank, else the first of them. Returns the number
/// of the line `lines` gives next.
fn skipToStart(lines: *Lines, from: usize, first: usize) usize {
    var i = from;
    const top = first - sync_lines;
    while (i < top) : (i += 1) _ = lines.next() orelse return i;
    var look = lines.*;
    var blank = i;
    while (blank < first) : (blank += 1) {
        const line = look.next() orelse return i;
        if (std.mem.trim(u8, line, " \t\r").len == 0) break;
    } else return i;
    while (i < blank) : (i += 1) _ = lines.next();
    return i;
}

/// The lines of a text, in their order, without their line ends: it is split at each `\n`, a `\r`
/// before it is trimmed, and the text after the last `\n` is a line where it is not empty. The
/// file viewer reads its lines and their colours by it, which it pairs by their place
/// (`files.content`). It holds where it is in the text alone, so a copy reads on from there, and a
/// line passed over costs no more than a look for its end.
pub const Lines = struct {
    split: std.mem.SplitIterator(u8, .scalar),

    pub fn of(text: []const u8) Lines {
        return .{ .split = std.mem.splitScalar(u8, text, '\n') };
    }

    /// The next line; null past the last.
    pub fn next(lines: *Lines) ?[]const u8 {
        const line = lines.split.next() orelse return null;
        if (lines.split.index == null and line.len == 0) return null;
        return std.mem.trimEnd(u8, line, "\r");
    }
};

const testing = std.testing;
const grammars = @import("gitdesk_grammars");

/// A side of `content`, a TypeScript file, coloured for the lines numbered `wanted`, from 0,
/// ascending, in `arena`, for `budget` at most.
fn colouredOf(arena: Allocator, budget: Io.Duration, content: []const u8, wanted: []const u32) !Coloured {
    var languages: syntax.Languages = .init(testing.allocator, testing.io, &grammars.entries, grammars.table);
    defer languages.deinit();
    var side: Coloured = try .init(arena, wanted, 0);
    const colouring: Colouring = .{ .gpa = testing.allocator, .languages = &languages, .budget = budget };
    tokenise(testing.io, arena, colouring, "a.ts", content, &side) catch |e| switch (e) {
        error.OutOfTime => {},
        else => return e,
    };
    return side;
}

/// The text of the line numbered `i`, or null where it was not reached.
fn textOf(side: Coloured, i: usize) ?[]const u8 {
    return side.texts[side.indexOf(i).?];
}

/// Whether the line numbered `i` begins with a keyword.
fn isCode(side: Coloured, i: usize) bool {
    const spans = side.spans[side.indexOf(i).?];
    return spans.len > 0 and spans[0].scope == .keyword and spans[0].span.start == 0;
}

/// Whether the line numbered `i` is a comment whole.
fn isComment(side: Coloured, i: usize) bool {
    const spans = side.spans[side.indexOf(i).?];
    return spans.len == 1 and spans[0].scope == .comment;
}

/// Appends `count` lines of `line`.
fn appendLines(a: Allocator, out: *std.ArrayList(u8), count: usize, line: []const u8) !void {
    for (0..count) |_| {
        try out.appendSlice(a, line);
        try out.append(a, '\n');
    }
}

test "a changed line far past sync_reach is coloured, the tokeniser starting anew near it" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var content: std.ArrayList(u8) = .empty;
    try appendLines(a, &content, 100_000, "const filler = \"some text\";");
    try content.appendSlice(a, "let x = 1;\n");
    try testing.expect(content.items.len > 2 * 1024 * 1024);
    const side = try colouredOf(a, .fromSeconds(60), content.items, &.{100_000});
    try testing.expectEqualStrings("let x = 1;", textOf(side, 100_000).?);
    try testing.expect(isCode(side, 100_000));
}

test "a hunk far into a file takes memory by its lines, not by the number of its first" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var counting: std.testing.FailingAllocator = .init(arena.allocator(), .{});
    var languages: syntax.Languages = .init(testing.allocator, testing.io, &grammars.entries, grammars.table);
    defer languages.deinit();
    // Neither side is a file: no command runs.
    var no_git: git.Git = undefined;
    var r: git.Run = .{ .git = &no_git, .io = testing.io, .arena = counting.allocator(), .cwd = "" };
    const colouring: Colouring = .{ .gpa = testing.allocator, .languages = &languages, .budget = syntax_budget };
    const lines = [_]t.DiffLine{
        .{ .kind = .context, .oldLine = 999_999, .newLine = 999_999, .text = "let a = 1;" },
        .{ .kind = .removed, .oldLine = 1_000_000, .text = "let x = 1;" },
        .{ .kind = .added, .newLine = 1_000_000, .text = "let x = 2;" },
    };
    const hunks = [_]t.DiffHunk{.{
        .header = "@@ -999999,2 +999999,2 @@",
        .oldStart = 999_999,
        .oldLines = 2,
        .newStart = 999_999,
        .newLines = 2,
        .lines = &lines,
    }};
    const out = try colour(&r, colouring, .{ .path = "a.ts", .old = .none, .new = .none }, &hunks);
    try testing.expectEqual(lines.len, out[0].lines.len);
    // The hunks copied, and a place for each of its lines: a side by its line numbers would
    // take some 33 MB.
    try testing.expect(counting.allocated_bytes < 4096);
}

test "a run near the top, or near the run before, is tokenised on from there" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var content: std.ArrayList(u8) = .empty;
    // A comment opened on the first line and left open: a run within reach of the top sees it.
    try content.appendSlice(a, "/*\n");
    try appendLines(a, &content, sync_reach, "let x = 1;");
    const near_top = try colouredOf(a, .fromSeconds(60), content.items, &.{sync_reach});
    try testing.expect(isComment(near_top, sync_reach));
    // And a run within reach of the one before, a comment opened between them.
    var runs: std.ArrayList(u8) = .empty;
    try appendLines(a, &runs, 2500, "let x = 1;");
    try runs.appendSlice(a, "/*\n");
    try appendLines(a, &runs, 500, "let x = 1;");
    const near_run = try colouredOf(a, .fromSeconds(60), runs.items, &.{ 2000, 2900 });
    try testing.expect(isCode(near_run, 2000) and isComment(near_run, 2900));
}

test "a run that starts inside a long block comment has the colours of code, its opening not seen" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var content: std.ArrayList(u8) = .empty;
    try content.appendSlice(a, "/*\n");
    try appendLines(a, &content, 3000, "let x = 1;");
    try content.appendSlice(a, "*/\n");
    const side = try colouredOf(a, .fromSeconds(60), content.items, &.{2500});
    try testing.expect(isCode(side, 2500));
}

test "the tokeniser starts anew at the first blank line of the window above a run, else at its top" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var content: std.ArrayList(u8) = .empty;
    const first = 5000;
    const top = first - sync_lines;
    try appendLines(a, &content, top + 30, "x");
    try content.appendSlice(a, " \t\n");
    try appendLines(a, &content, 50, "x");
    try content.appendSlice(a, "\n");
    try appendLines(a, &content, 2 * sync_lines, "x");
    var lines: Lines = .of(content.items);
    try testing.expectEqual(top + 30, skipToStart(&lines, 0, first));
    try testing.expectEqualStrings(" \t", lines.next().?);
    // A window with no blank line: its top.
    try testing.expectEqual(top + 100, skipToStart(&lines, top + 31, first + 100));
    try testing.expectEqualStrings("x", lines.next().?);
}

test "a text's lines lose their line ends, and the text after the last break is a line unless empty" {
    var lines: Lines = .of("a\r\n\nb\n\r");
    try testing.expectEqualStrings("a", lines.next().?);
    try testing.expectEqualStrings("", lines.next().?);
    try testing.expectEqualStrings("b", lines.next().?);
    try testing.expectEqualStrings("", lines.next().?);
    try testing.expectEqual(null, lines.next());
    var ended: Lines = .of("a\n");
    try testing.expectEqualStrings("a", ended.next().?);
    try testing.expectEqual(null, ended.next());
    var empty: Lines = .of("");
    try testing.expectEqual(null, empty.next());
}

test "the budget is spent on the runs in their order, and a run not reached has no colours" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var content: std.ArrayList(u8) = .empty;
    try appendLines(a, &content, 10_000, "let x = 1;");
    const none = try colouredOf(a, .zero, content.items, &.{ 5000, 9000 });
    try testing.expectEqual(null, textOf(none, 5000));
    try testing.expectEqual(null, textOf(none, 9000));
}

test "a line of 5 MB is no part of the budget: the lines after it have their colours" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var content: std.ArrayList(u8) = .empty;
    try content.appendSlice(a, "let x = 1;\n");
    // A minified file's line.
    while (content.items.len < 5 * 1024 * 1024) try content.appendSlice(a, "var a=\"b\",c=/d+/g;f(a,c);");
    try content.appendSlice(a, "\nlet y = 2;\n");
    // Tokenised, the line took some 1800 ms of the 150 the budget allows.
    const side = try colouredOf(a, syntax_budget, content.items, &.{ 0, 1, 2 });
    try testing.expect(isCode(side, 0));
    try testing.expect(textOf(side, 1) != null);
    try testing.expectEqual(0, side.spans[side.indexOf(1).?].len);
    try testing.expectEqualStrings("let y = 2;", textOf(side, 2).?);
    try testing.expect(isCode(side, 2));
}

test "two runs far apart are each tokenised anew" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var content: std.ArrayList(u8) = .empty;
    // A comment left open on the first line and after the first run: each run starts after it.
    try content.appendSlice(a, "/*\n");
    try appendLines(a, &content, 5999, "let x = 1;");
    try content.appendSlice(a, "/*\n");
    try appendLines(a, &content, 9999, "let x = 1;");
    const side = try colouredOf(a, .fromSeconds(60), content.items, &.{ 5000, 5001, 15_000 });
    try testing.expect(isCode(side, 5000) and isCode(side, 5001));
    try testing.expect(isCode(side, 15_000));
}
