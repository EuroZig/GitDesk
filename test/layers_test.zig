//! GitDesk's layers, checked from the source, by the rules of `gitdesk_layers`
//! (tools/layers.zig). The build copies the `.zig` files of `src/`, of
//! `askpass/`, of `debug/`, of `cli/`, of the library's `src/`, as `uim/`, of the file watcher's, as
//! `nightwatch/`, of git-native-issuez's module, as `issuez/`, and of
//! markdownz's parser and its document, as `markdownz/` and `markdownz-document/`, beside this
//! file, so `@embedFile` reads them and the check reads their folders by the path `sources`
//! gives it. It checks the
//! machine by type, whose root makes its namespaces public; the app core checks
//! its own files by type, from `src/app_types_test.zig` (ADR 0197), which this
//! file checks imports every file of `app/`.

const std = @import("std");
const gitdesk_machine = @import("gitdesk_machine");
const layers = @import("gitdesk_layers");
const sources = @import("layers_paths").sources;

const Layer = layers.Layer;
const check = layers.check;
const rules = layers.rules;

fn file(comptime path: []const u8, layer: Layer) check.File {
    return .of(path, layer, @embedFile("src/" ++ path));
}

/// The files of `src/` that are not in a folder of one layer.
const files = [_]check.File{
    .ofModule("gitdesk_machine", "machine.zig", .machine, @embedFile("src/machine.zig")),
    file("types.zig", .machine),
    file("words.zig", .machine),
    file("shipped.zig", .machine),
    .ofModule("gitdesk_app", "app.zig", .app, @embedFile("src/app.zig")),
    file("app_types_test.zig", .checks),
    file("core.zig", .core),
    .ofModule("gitdesk_issues", "issues.zig", .issue_types, @embedFile("src/issues.zig")),
    // The root files of the modules the build makes, so that what they re-export is followed.
    .ofModule("gitdesk_options", "modules/gitdesk_options.zig", .machine, @embedFile("modules/gitdesk_options.zig")),
    .ofModule("gitdesk_build", "modules/gitdesk_build.zig", .core, @embedFile("modules/gitdesk_build.zig")),
    .ofModule(
        "gitdesk_grammars",
        "modules/gitdesk_grammars.zig",
        .executors,
        @embedFile("modules/gitdesk_grammars.zig"),
    ),
    .ofModule("gitdesk_layers", "modules/gitdesk_layers.zig", .checks, @embedFile("modules/gitdesk_layers.zig")),
    // The command line tool and the URL it writes, as `cli/`.
    .ofModule("gitdesk_url", "cli/url.zig", .url, @embedFile("cli/url.zig")),
    .of("cli/gitdesk.zig", .tool, @embedFile("cli/gitdesk.zig")),
};

/// The folders whose files are all of one layer, as `sources` holds them.
const folders = [_]check.Folder{
    .{ .dir = "src/machine", .path = "machine", .layer = .machine },
    .{ .dir = "src/types", .path = "types", .layer = .machine },
    .{ .dir = "src/words", .path = "words", .layer = .machine },
    .{ .dir = "src/app", .path = "app", .layer = .app },
    .{ .dir = "src/exec", .path = "exec", .layer = .executors },
    .{
        .dir = "src/markdown",
        .path = "markdown",
        .layer = .markdown,
        .root = .{ .module = "gitdesk_markdown", .path = "markdown.zig" },
    },
    .{
        .dir = "src/syntax",
        .path = "syntax",
        .layer = .syntax,
        .root = .{ .module = "gitdesk_syntax", .path = "syntax.zig" },
    },
    .{
        .dir = "askpass",
        .path = "askpass",
        .layer = .askpass,
        .root = .{ .module = "gitdesk_askpass", .path = "askpass.zig" },
    },
    .{ .dir = "debug", .path = "debug", .layer = .debug },
    .{ .dir = "uim", .path = "uim", .layer = .library, .root = .{ .module = "uim", .path = "root.zig" } },
    .{
        .dir = "nightwatch",
        .path = "nightwatch",
        .layer = .watcher,
        .root = .{ .module = "nightwatch", .path = "nightwatch.zig" },
    },
    .{ .dir = "issuez", .path = "issuez", .layer = .issues, .root = .{ .module = "issuez", .path = "root.zig" } },
    .{
        .dir = "markdownz-document",
        .path = "markdownz-document",
        .layer = .markdownz,
        .root = .{ .module = "markdownz", .path = "document.zig" },
    },
    .{
        .dir = "markdownz",
        .path = "markdownz",
        .layer = .markdownz,
        .root = .{ .module = "markdown", .path = "Parser.zig" },
    },
};

/// Every file the check knows: `files` and those of `folders`.
fn everyFile(arena: std.mem.Allocator) ![]const check.File {
    var all: std.ArrayList(check.File) = .empty;
    try all.appendSlice(arena, &files);
    var dir = try std.Io.Dir.cwd().openDir(std.testing.io, sources, .{});
    defer dir.close(std.testing.io);
    for (folders) |folder| try all.appendSlice(arena, try check.readFolder(arena, std.testing.io, dir, folder));
    return all.items;
}

test "each layer of GitDesk keeps to its imports and its IO" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try check.expectNone(try everyFile(arena.allocator()), rules);
}

test "every file of GitDesk has its layer" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const all = try everyFile(arena.allocator());
    var dir = try std.Io.Dir.cwd().openDir(std.testing.io, sources, .{});
    defer dir.close(std.testing.io);
    const read = try check.readFolder(arena.allocator(), std.testing.io, dir, .{
        .dir = "src",
        .path = "src",
        .layer = .core,
    });
    var missing = false;
    for (read) |found| {
        const path = found.path["src/".len..];
        for (all) |f| {
            if (std.mem.eql(u8, f.path, path)) break;
        } else {
            std.debug.print("src/{s} has no layer\n", .{path});
            missing = true;
        }
    }
    if (missing) return error.LayerViolated;
}

test "the app core's check by type imports every file of app/" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const listed = @embedFile("src/app_types_test.zig");
    var missing = false;
    for (try everyFile(a)) |found| {
        if (!std.mem.startsWith(u8, found.path, "app/")) continue;
        const import = try std.fmt.allocPrint(a, "@import(\"{s}\")", .{found.path});
        if (std.mem.find(u8, listed, import) != null) continue;
        std.debug.print("src/app_types_test.zig doesn't import src/{s}\n", .{found.path});
        missing = true;
    }
    if (missing) return error.LayerViolated;
}

// ---- a text of no language ----

/// A literal of words outside the tables of each language: its file, from `src/`, its line, and the
/// literal as written, or the first line of a literal of lines.
const Loose = struct {
    path: []const u8,
    line: u32,
    literal: []const u8,

    pub fn format(l: Loose, w: *std.Io.Writer) std.Io.Writer.Error!void {
        try w.print("src/{s}:{d}: {s} holds words outside the tables of src/words/", .{ l.path, l.line, l.literal });
    }
};

/// The literals of `source` that hold words, but in a test, in a doc comment, and among the arguments
/// of a call of `calls`. A literal of lines is one, at its first line.
fn looseWords(
    a: std.mem.Allocator,
    path: []const u8,
    source: [:0]const u8,
    calls: []const layers.NoLanguageCall,
) ![]const Loose {
    var found: std.ArrayList(Loose) = .empty;
    // The name of the call each open bracket is of; null for a brace and a bracket.
    var open: std.ArrayList(?[]const u8) = .empty;
    var tokenizer: std.zig.Tokenizer = .init(source);
    var previous: std.zig.Token = .{ .tag = .invalid, .loc = .{ .start = 0, .end = 0 } };
    var line: u32 = 1;
    var counted: usize = 0;
    // The number of brackets open that a test's body closes at, while one is read.
    var test_closes: ?usize = null;
    // The literal of lines read, and whether a line of it holds words.
    var lines: ?Loose = null;
    var lines_hold_words = false;
    while (true) {
        const token = tokenizer.next();
        if (token.tag != .multiline_string_literal_line) if (lines) |read| {
            if (lines_hold_words) try found.append(a, read);
            lines = null;
            lines_hold_words = false;
        };
        if (token.tag == .eof) break;
        line += @intCast(std.mem.countScalar(u8, source[counted..token.loc.start], '\n'));
        counted = token.loc.start;
        defer previous = token;
        switch (token.tag) {
            .keyword_test => if (test_closes == null) {
                test_closes = open.items.len;
            },
            .l_paren => try open.append(a, switch (previous.tag) {
                .identifier, .builtin => source[previous.loc.start..previous.loc.end],
                else => null,
            }),
            .l_brace, .l_bracket => try open.append(a, null),
            .r_paren, .r_bracket, .r_brace => {
                _ = open.pop();
                if (token.tag == .r_brace and test_closes == open.items.len) test_closes = null;
            },
            .string_literal, .multiline_string_literal_line => {
                if (test_closes != null or ofCall(open.items, calls)) continue;
                const literal = std.mem.trimEnd(u8, source[token.loc.start..token.loc.end], "\r\n");
                if (token.tag == .string_literal) {
                    if (holdsWords(literal)) try found.append(a, .{ .path = path, .line = line, .literal = literal });
                    continue;
                }
                if (lines == null) lines = .{ .path = path, .line = line, .literal = literal };
                lines_hold_words = lines_hold_words or holdsWords(literal);
            },
            else => {},
        }
    }
    return found.items;
}

/// Whether the innermost bracket open is of a call of `calls`.
fn ofCall(open: []const ?[]const u8, calls: []const layers.NoLanguageCall) bool {
    const name = (if (open.len == 0) null else open[open.len - 1]) orelse return false;
    for (calls) |call| if (std.mem.eql(u8, call.name, name)) return true;
    return false;
}

/// Whether `text` holds two words of letters with a space between them. A byte past ASCII is a
/// letter, as the letters of a language other than English are.
fn holdsWords(text: []const u8) bool {
    var i: usize = 0;
    while (i < text.len) : (i += 1) {
        if (!letter(text[i]) or (i > 0 and partOfName(text[i - 1]))) continue;
        var end = i;
        while (end < text.len and letter(text[end])) end += 1;
        if (end + 1 < text.len and text[end] == ' ' and letter(text[end + 1])) {
            var next = end + 1;
            while (next < text.len and letter(text[next])) next += 1;
            if (next == text.len or !partOfName(text[next])) return true;
        }
        i = end;
    }
    return false;
}

fn letter(c: u8) bool {
    return std.ascii.isAlphabetic(c) or c >= 0x80;
}

fn partOfName(c: u8) bool {
    return letter(c) or std.ascii.isDigit(c) or c == '_';
}

/// Whether the list of no language names `literal` of the file `path`.
fn onTheList(path: []const u8, literal: []const u8) bool {
    for (layers.no_language) |entry| {
        if (!std.mem.eql(u8, entry.path, path)) continue;
        for (entry.literals) |named| if (std.mem.eql(u8, named, literal)) return true;
    }
    return false;
}

/// A file of `src/` the check reads, by its path from `src/`, and its source.
const Source = struct { path: []const u8, source: [:0]const u8 };

/// The files of `src/` but those of the folders of `apart_from_words`, sorted by their path.
fn wordedFiles(a: std.mem.Allocator) ![]const Source {
    const io = std.testing.io;
    var root = try std.Io.Dir.cwd().openDir(io, sources, .{});
    defer root.close(io);
    var src = try root.openDir(io, "src", .{ .iterate = true });
    defer src.close(io);
    var walker = try src.walk(a);
    defer walker.deinit();
    var out: std.ArrayList(Source) = .empty;
    walking: while (try walker.next(io)) |entry| {
        if (entry.kind != .file or !std.mem.endsWith(u8, entry.path, ".zig")) continue;
        for (layers.apart_from_words) |folder| if (std.mem.startsWith(u8, entry.path, folder)) continue :walking;
        try out.append(a, .{
            .path = try a.dupe(u8, entry.path),
            .source = try src.readFileAllocOptions(io, entry.path, a, .unlimited, .of(u8), 0),
        });
    }
    std.mem.sort(Source, out.items, {}, struct {
        fn less(_: void, x: Source, y: Source) bool {
            return std.mem.lessThan(u8, x.path, y.path);
        }
    }.less);
    return out.items;
}

test "the core's source holds no words outside the tables of each language" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const worded = try wordedFiles(a);
    try std.testing.expect(worded.len > 50);
    var loose = false;
    for (worded) |f| for (try looseWords(a, f.path, f.source, &layers.no_language_calls)) |found| {
        if (onTheList(found.path, found.literal)) continue;
        std.debug.print("{f}\n", .{found});
        loose = true;
    };
    if (loose) return error.LayerViolated;
}

test "every literal and call the list of no language names holds words where it names it" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const worded = try wordedFiles(a);
    var unneeded = false;
    for (layers.no_language) |entry| {
        const source = for (worded) |f| {
            if (std.mem.eql(u8, f.path, entry.path)) break f.source;
        } else {
            std.debug.print("src/{s}, which the list of no language names, is not read\n", .{entry.path});
            return error.TestExpectedFile;
        };
        const found = try looseWords(a, entry.path, source, &layers.no_language_calls);
        for (entry.literals) |literal| {
            for (found) |f| {
                if (std.mem.eql(u8, f.literal, literal)) break;
            } else {
                std.debug.print("src/{s} holds no {s} of words\n", .{ entry.path, literal });
                unneeded = true;
            }
        }
    }
    // Each call keeps a literal of words of the source from being reported.
    for (layers.no_language_calls) |call| {
        for (worded) |f| {
            const all = try looseWords(a, f.path, f.source, &.{});
            if ((try looseWords(a, f.path, f.source, &.{call})).len < all.len) break;
        } else {
            std.debug.print("no literal of words is an argument of {s}\n", .{call.name});
            unneeded = true;
        }
    }
    if (unneeded) return error.TestUnexpectedResult;
}

fn expectLoose(source: [:0]const u8, line: u32, literal: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const found = try looseWords(arena.allocator(), "app/planted.zig", source, &layers.no_language_calls);
    try std.testing.expectEqual(1, found.len);
    try std.testing.expectEqualStrings("app/planted.zig", found[0].path);
    try std.testing.expectEqual(line, found[0].line);
    try std.testing.expectEqualStrings(literal, found[0].literal);
}

test "a literal of words planted in the app core is reported with its file and line" {
    try expectLoose(
        \\const title = "Commit";
        \\/// "Doc comments hold words"
        \\fn cause() []const u8 {
        \\    return "the branch has no commit";
        \\}
    , 4, "\"the branch has no commit\"");
    // A literal of lines, at its first line, where a later line holds the words.
    try expectLoose(
        \\
        \\const text =
        \\    \\# Type:
        \\    \\what kind of change
        \\;
    , 3, "\\\\# Type:");
    // A word past ASCII is a word.
    try expectLoose("const s = .{ .x = \"Änderungen übernehmen\" };", 1, "\"Änderungen übernehmen\"");
}

test "a name, a test, a fault and a call of the list are no text of a language" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const found = try looseWords(arena.allocator(), "app/planted.zig",
        \\const key = "issue.workflowStates", path = "a/b_c d.zig", flag = "--no-edit";
        \\fn fail(op: u8) void {
        \\    return invalid(op, if (op == 0) "no commit is named" else "the list has no such row");
        \\}
        \\comptime { @compileError(@tagName(view) ++ " asks nothing before it acts"); }
        \\test "a test's name holds words" {
        \\    try expect(.{ .text = "and so does what it expects" });
        \\}
        \\const lines =
        \\    \\a.b c_d
        \\;
    , &layers.no_language_calls);
    for (found) |f| std.debug.print("{f}\n", .{f});
    try std.testing.expectEqual(0, found.len);
}

// The executors and the core may do any IO, so only the pure layers have types to check.
test "the types of the machine hold no IO" {
    try check.expectTypesKnowing(rules.machine, &layers.library, &.{
        gitdesk_machine,
        gitdesk_machine.types,
        gitdesk_machine.texts,
    });
}
