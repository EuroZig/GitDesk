//! A patch as `git diff` writes it, read into the hunks and lines of the
//! machine's types, and the line endings git says beside the patch that it
//! converts. Whether the hunks grow, the hunks of an expanded diff, cut out
//! of a patch that holds the whole file, and whether one holds a
//! bidirectional control are `DiffHunk`'s, which the fake git reads them
//! with too. Nothing here runs git.

const std = @import("std");
const Allocator = std.mem.Allocator;
const t = @import("gitdesk_machine").types;
const Mode = @import("index_entries.zig").Mode;

const context = t.DiffHunk.context;

/// What a patch holds.
pub const Patch = struct {
    /// The hunks of its files, one file after the other.
    hunks: []t.DiffHunk = &.{},
    /// How many files it is of.
    files: u32 = 0,
    /// A file git shows no lines of.
    binary: bool = false,
    /// A file was added or deleted: the patch holds all of it.
    whole: bool = false,
    /// A line had bytes that are not UTF-8, which its text has replaced.
    not_utf8: bool = false,
    /// What its file is, as the modes its headers name say: a link or a submodule where a side of
    /// it is one, else what the last mode named says.
    kind: t.TreeEntryKind = .file,
    /// The blobs of the old and the new file its `index` lines name, as long as git wrote them;
    /// null for a side that is no file. Of a file whose type changed, the deleted one's old blob
    /// and the added one's new blob.
    old_blob: ?[]const u8 = null,
    new_blob: ?[]const u8 = null,

    /// A header of the patch names `mode`, of a side of its file.
    fn namesMode(read: *Patch, mode: []const u8) void {
        switch (read.kind) {
            .link, .submodule => {},
            .file, .executable => read.kind = switch (Mode.of(mode)) {
                .file => .file,
                .executable => .executable,
                .link => .link,
                .submodule => .submodule,
            },
        }
    }
};

/// Reads a patch `git diff` wrote. A hunk holds the lines its header counts: an empty line among
/// them is a blank line of context, as git writes one under `diff.suppressBlankEmpty`. The text of
/// a line is copied, and what is not UTF-8 in it is replaced.
pub fn parse(a: Allocator, text: []const u8) Allocator.Error!Patch {
    var read: Patch = .{};
    var hunks: std.ArrayList(t.DiffHunk) = .empty;
    var lines: std.ArrayList(t.DiffLine) = .empty;
    var open: ?t.DiffHunk = null;
    var old: u32 = 0;
    var new: u32 = 0;
    // The lines of each side the open hunk's header counts that are still to come.
    var old_left: u32 = 0;
    var new_left: u32 = 0;
    // The header of the last file: git writes a file whose type changed, one that became a link,
    // as two of the same header, a deletion and an addition, which are one file.
    var last_file: []const u8 = "";
    var rest = std.mem.splitScalar(u8, text, '\n');
    while (rest.next()) |line| {
        // The text ends with a line end, after which nothing is a line.
        if (line.len == 0 and rest.peek() == null) break;
        if (open != null) {
            const sign: u8 = if (line.len == 0) ' ' else line[0];
            const counted = switch (sign) {
                ' ' => old_left != 0 and new_left != 0,
                '-' => old_left != 0,
                '+' => new_left != 0,
                else => false,
            };
            if (counted) {
                const said = if (line.len == 0) line else line[1..];
                var entry: t.DiffLine = .{ .kind = .context, .text = try t.DiffHunk.utf8(a, said, &read.not_utf8) };
                if (sign != '+') {
                    entry.oldLine = old;
                    old += 1;
                    old_left -= 1;
                }
                if (sign != '-') {
                    entry.newLine = new;
                    new += 1;
                    new_left -= 1;
                }
                if (sign != ' ') entry.kind = if (sign == '+') .added else .removed;
                try lines.append(a, entry);
                continue;
            }
            // "\ No newline at end of file" is said of the line before it.
            if (sign == '\\') {
                if (lines.items.len != 0) lines.items[lines.items.len - 1].noNewline = true;
                continue;
            }
        }
        // Any other line ends the hunk.
        if (open) |*hunk| {
            hunk.lines = try lines.toOwnedSlice(a);
            try hunks.append(a, hunk.*);
            open = null;
        }
        if (starts(line, "@@ ")) {
            if (header(line)) |numbers| {
                open = numbers;
                // A header is no line of the file: what it replaces is not applied.
                var header_replaced = false;
                open.?.header = try t.DiffHunk.utf8(a, line, &header_replaced);
                old = numbers.oldStart;
                new = numbers.newStart;
                old_left = numbers.oldLines;
                new_left = numbers.newLines;
            }
        } else if (starts(line, "diff --git ")) {
            if (!std.mem.eql(u8, line, last_file)) read.files += 1;
            last_file = line;
        } else if (starts(line, "Binary files ") or starts(line, "GIT binary patch")) {
            read.binary = true;
        } else if (starts(line, "new file mode ") or starts(line, "deleted file mode ")) {
            read.whole = true;
            read.namesMode(line[std.mem.findScalarLast(u8, line, ' ').? + 1 ..]);
        } else if (starts(line, "old mode ") or starts(line, "new mode ")) {
            read.namesMode(line[std.mem.findScalarLast(u8, line, ' ').? + 1 ..]);
        } else if (starts(line, "index ")) {
            // `index <old>..<new>`, and the mode where it didn't change.
            var words = std.mem.tokenizeScalar(u8, line["index ".len..], ' ');
            const ids = words.next() orelse continue;
            if (words.next()) |mode| read.namesMode(mode);
            const dots = std.mem.find(u8, ids, "..") orelse continue;
            if (blob(ids[0..dots])) |id| read.old_blob = id;
            if (blob(ids[dots + 2 ..])) |id| read.new_blob = id;
        }
    }
    if (open) |*hunk| {
        hunk.lines = try lines.toOwnedSlice(a);
        try hunks.append(a, hunk.*);
    }
    read.hunks = hunks.items;
    return read;
}

/// The numbers of `@@ -4,7 +4,8 @@`; a count that is left out is 1.
fn header(line: []const u8) ?t.DiffHunk {
    var parts = std.mem.tokenizeScalar(u8, line, ' ');
    _ = parts.next();
    const old = range(parts.next() orelse return null, '-') orelse return null;
    const new = range(parts.next() orelse return null, '+') orelse return null;
    return .{
        .header = "",
        .oldStart = old[0],
        .oldLines = old[1],
        .newStart = new[0],
        .newLines = new[1],
        .lines = &.{},
    };
}

fn range(text: []const u8, sign: u8) ?[2]u32 {
    if (text.len < 2 or text[0] != sign) return null;
    const comma = std.mem.findScalar(u8, text, ',');
    const start = std.fmt.parseInt(u32, text[1 .. comma orelse text.len], 10) catch return null;
    const count = if (comma) |at| std.fmt.parseInt(u32, text[at + 1 ..], 10) catch return null else 1;
    return .{ start, count };
}

/// The id of a blob an `index` line names, or null for one of zeros, which names no file.
fn blob(id: []const u8) ?[]const u8 {
    if (id.len == 0 or std.mem.trimStart(u8, id, "0").len == 0) return null;
    return id;
}

fn starts(line: []const u8, prefix: []const u8) bool {
    return std.mem.startsWith(u8, line, prefix);
}

/// Whether the last of the `hunks` of a patch with `context` lines of context ends where the file
/// does: it has fewer lines of context after its last change, or its last line says the file ends
/// there. Null where its lines can't tell, as they end with `context` lines of context.
pub fn lastEndsFile(hunks: []const t.DiffHunk) ?bool {
    const last = if (hunks.len != 0) hunks[hunks.len - 1] else return true;
    const lines = last.lines;
    if (lines.len != 0 and lines[lines.len - 1].noNewline) return true;
    var trailing: usize = 0;
    while (trailing < lines.len and lines[lines.len - 1 - trailing].kind == .context) trailing += 1;
    return if (trailing < context) true else null;
}

/// Whether the file has a line after the last of `hunks`, as the last of `more`, the hunks of the
/// same patch with more context, reaches further.
pub fn linesAfter(hunks: []const t.DiffHunk, more: []const t.DiffHunk) bool {
    if (hunks.len == 0 or more.len == 0) return false;
    return more[more.len - 1].lineAfter() > hunks[hunks.len - 1].lineAfter();
}

const LfsSizes = t.LfsSizes;

/// The sizes of the files `hunks` change where they are of a pointer of Git LFS, which git holds
/// in place of a file Git LFS stores: one hunk, whose old and new lines, those of each side that
/// has any, are a whole pointer, its version, its other keys and its `size` (the specification
/// of Git LFS, `docs/spec.md`). Null for any other diff.
pub fn lfsSizes(hunks: []const t.DiffHunk) ?LfsSizes {
    if (hunks.len != 1) return null;
    var old: Pointer = .{};
    var new: Pointer = .{};
    for (hunks[0].lines) |line| {
        if (line.kind != .added and !old.add(line.text)) return null;
        if (line.kind != .removed and !new.add(line.text)) return null;
    }
    const sizes: LfsSizes = .{ .before = old.size() orelse return null, .after = new.size() orelse return null };
    return if (sizes.before == null and sizes.after == null) null else sizes;
}

/// The lines of a side of a diff, read as a pointer of Git LFS.
const Pointer = struct {
    lines: u32 = 0,
    bytes: ?u64 = null,

    const version = "version https://git-lfs.github.com/spec/v1";

    /// Reads `text`, the next line; false where it is none of a pointer's.
    fn add(pointer: *Pointer, text: []const u8) bool {
        defer pointer.lines += 1;
        if (pointer.lines == 0) return std.mem.eql(u8, text, version);
        const space = std.mem.findScalar(u8, text, ' ') orelse return false;
        const key = text[0..space];
        if (key.len == 0) return false;
        for (key) |c| if (!std.ascii.isLower(c) and !std.ascii.isDigit(c) and c != '.' and c != '-') return false;
        if (std.mem.eql(u8, key, "size"))
            pointer.bytes = std.fmt.parseInt(u64, text[space + 1 ..], 10) catch return false;
        return true;
    }

    /// The size the pointer names: null for a side with no lines; none where it is no whole pointer.
    fn size(pointer: Pointer) ??u64 {
        if (pointer.lines == 0) return @as(?u64, null);
        return if (pointer.bytes) |bytes| @as(?u64, bytes) else null;
    }
};

/// The line endings git says it converts, in `said`, what it wrote on stderr while it read a file
/// of the working tree: "warning: in the working copy of 'a.txt', LF will be replaced by CRLF the
/// next time Git touches it". The first such warning; null where it says none.
pub fn lineEndings(said: []const u8) ?t.LineEndingsChange {
    var lines = std.mem.splitScalar(u8, said, '\n');
    while (lines.next()) |line| if (lineEndingsIn(line)) |change| return change;
    return null;
}

/// Whether all `said` says on stderr is warnings of line endings git converts, where it says
/// anything. git up to 2.36 writes the warning on two lines, "warning: LF will be replaced by
/// CRLF in a.txt." and `original_endings` after it.
pub fn onlyLineEndings(said: []const u8) bool {
    const original_endings = "The file will have its original line endings in your working directory";
    var lines = std.mem.splitScalar(u8, said, '\n');
    var after_warning = false;
    while (lines.next()) |line| {
        if (line.len == 0) continue;
        const warning = lineEndingsIn(line) != null;
        if (!warning and !(after_warning and std.mem.eql(u8, line, original_endings))) return false;
        after_warning = warning;
    }
    return true;
}

/// The line endings the warning `line` names, after the path it quotes, which may hold any words.
fn lineEndingsIn(line: []const u8) ?t.LineEndingsChange {
    if (!starts(line, "warning: ")) return null;
    const phrase = " will be replaced by ";
    const at = std.mem.findLast(u8, line, phrase) orelse return null;
    const before = line[0..at];
    const after = line[at + phrase.len ..];
    const from = before[(std.mem.findScalarLast(u8, before, ' ') orelse return null) + 1 ..];
    const to = after[0 .. std.mem.findScalar(u8, after, ' ') orelse after.len];
    return .{ .has = lineEndingNamed(from) orelse return null, .becomes = lineEndingNamed(to) orelse return null };
}

/// The line ending git names `name`: "CR", "LF" or "CRLF".
fn lineEndingNamed(name: []const u8) ?t.LineEnding {
    const named = [_]struct { []const u8, t.LineEnding }{ .{ "CR", .cr }, .{ "LF", .lf }, .{ "CRLF", .crlf } };
    for (named) |n| if (std.mem.eql(u8, name, n[0])) return n[1];
    return null;
}

// ---- tests ----

const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

test "a patch is read into hunks of lines with their kind and their numbers" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const read = try parse(arena.allocator(),
        \\diff --git a/a.txt b/a.txt
        \\index 1..2 100644
        \\--- a/a.txt
        \\+++ b/a.txt
        \\@@ -1,3 +1,3 @@ fn main()
        \\ one
        \\-two
        \\+2
        \\ three
        \\@@ -10 +10,2 @@
        \\ ten
        \\+eleven
        \\\ No newline at end of file
        \\
    );
    try expectEqual(.{ 1, false, false }, .{ read.files, read.binary, read.whole });
    try expectEqual(2, read.hunks.len);
    const first = read.hunks[0];
    try expectEqualStrings("@@ -1,3 +1,3 @@ fn main()", first.header);
    try expectEqual(.{ 1, 3, 1, 3 }, .{ first.oldStart, first.oldLines, first.newStart, first.newLines });
    try expectEqual(4, first.lines.len);
    try expectEqual(.{ .context, 1, 1 }, .{ first.lines[0].kind, first.lines[0].oldLine, first.lines[0].newLine });
    try expectEqualStrings("one", first.lines[0].text);
    try expectEqual(.{ .removed, 2, null }, .{ first.lines[1].kind, first.lines[1].oldLine, first.lines[1].newLine });
    try expectEqual(.{ .added, null, 2 }, .{ first.lines[2].kind, first.lines[2].oldLine, first.lines[2].newLine });
    try expectEqual(.{ 3, 3 }, .{ first.lines[3].oldLine, first.lines[3].newLine });
    const second = read.hunks[1];
    try expectEqual(.{ 10, 1, 10, 2 }, .{ second.oldStart, second.oldLines, second.newStart, second.newLines });
    try expectEqual(11, second.lines[1].newLine);
    try expect(second.lines[1].noNewline and !second.lines[0].noNewline);
}

test "a hunk holds the lines its header counts, a blank line of context written as an empty line among them" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    // As git 2.54 writes a patch under `diff.suppressBlankEmpty=true`.
    const read = try parse(arena.allocator(), "diff --git a/f b/f\n--- a/f\n+++ b/f\n" ++
        "@@ -1,6 +1,6 @@\n a\n\n-b\n+B\n c\n d\n E\n" ++
        "@@ -20,2 +20,2 @@\n\n-x\n+y\n" ++
        "diff --git a/g b/g\n--- a/g\n+++ b/g\n@@ -1 +1 @@\n-1\n+2\n");
    try expectEqual(.{ 2, 3 }, .{ read.files, read.hunks.len });
    const first = read.hunks[0].lines;
    try expectEqual(7, first.len);
    try expectEqual(.{ .context, 2, 2 }, .{ first[1].kind, first[1].oldLine, first[1].newLine });
    try expectEqualStrings("", first[1].text);
    try expectEqual(.{ .removed, 3 }, .{ first[2].kind, first[2].oldLine });
    try expectEqual(.{ .context, 6, 6 }, .{ first[6].kind, first[6].oldLine, first[6].newLine });
    const second = read.hunks[1].lines;
    try expectEqual(3, second.len);
    try expectEqual(.{ .context, 20, 20 }, .{ second[0].kind, second[0].oldLine, second[0].newLine });
    try expectEqual(.{ .added, 21 }, .{ second[2].kind, second[2].newLine });
    try expectEqual(2, read.hunks[2].lines.len);
}

test "the headers of a patch say whether it holds a whole file, a binary one or several" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const added = try parse(a, "diff --git a/n b/n\nnew file mode 100644\n--- /dev/null\n+++ b/n\n@@ -0,0 +1 @@\n+x\n");
    try expectEqual(.{ 1, false, true }, .{ added.hunks.len, added.binary, added.whole });
    try expectEqual(.{ 0, 0, 1, 1 }, .{
        added.hunks[0].oldStart, added.hunks[0].oldLines, added.hunks[0].newStart, added.hunks[0].newLines,
    });
    const binary = try parse(a, "diff --git a/i.png b/i.png\nBinary files a/i.png and b/i.png differ\n");
    try expectEqual(.{ 0, true, false }, .{ binary.hunks.len, binary.binary, binary.whole });
    const two = try parse(a, "diff --git a/x b/x\n@@ -1 +1 @@\n-a\n+b\ndiff --git a/y b/y\n@@ -1 +1 @@\n-c\n+d\n");
    try expectEqual(.{ 2, 2 }, .{ two.files, two.hunks.len });
    try expectEqual(0, (try parse(a, "")).hunks.len);
    // A file that became a link is one file, deleted and added.
    const retyped = try parse(a, "diff --git a/f b/f\ndeleted file mode 100644\n--- a/f\n+++ /dev/null\n" ++
        "@@ -1 +0,0 @@\n-a\ndiff --git a/f b/f\nnew file mode 120000\n--- /dev/null\n+++ b/f\n" ++
        "@@ -0,0 +1 @@\n+g\n\\ No newline at end of file\n");
    try expectEqual(.{ 1, 2, true }, .{ retyped.files, retyped.hunks.len, retyped.whole });
    // A line that is not UTF-8 is still text a view can show.
    const latin = try parse(a, "@@ -1 +1 @@\n-caf\xe9\n+ok\n");
    try expectEqualStrings("caf\u{FFFD}", latin.hunks[0].lines[0].text);
    try expect(latin.not_utf8 and !two.not_utf8);
    // A header names no line of the file.
    try expect(!(try parse(a, "@@ -1 +1 @@ caf\xe9\n-a\n+b\n")).not_utf8);
}

test "the index lines of a patch name the blobs of the old and the new file" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const changed = try parse(a, "diff --git a/f b/f\nindex 1a2b..3c4d 100644\n--- a/f\n+++ b/f\n" ++
        "@@ -1 +1 @@\n-a\n+b\n");
    try expectEqualStrings("1a2b", changed.old_blob.?);
    try expectEqualStrings("3c4d", changed.new_blob.?);
    // A side of zeros is no file.
    const added = try parse(a, "diff --git a/n b/n\nnew file mode 100644\nindex 0000000..3c4d\n--- /dev/null\n");
    try expectEqual(null, added.old_blob);
    try expectEqualStrings("3c4d", added.new_blob.?);
    // A file that became a link: the file deleted is the old one, the link added the new one.
    const retyped = try parse(a, "diff --git a/f b/f\ndeleted file mode 100644\nindex 1a2b..0000\n" ++
        "diff --git a/f b/f\nnew file mode 120000\nindex 0000..9e8f\n");
    try expectEqualStrings("1a2b", retyped.old_blob.?);
    try expectEqualStrings("9e8f", retyped.new_blob.?);
}

test "the modes of a patch say whether its file is a link or a submodule" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const kind = struct {
        fn of(al: Allocator, text: []const u8) !t.TreeEntryKind {
            return (try parse(al, text)).kind;
        }
    }.of;
    try expectEqual(.file, try kind(a, "diff --git a/f b/f\nindex 1a2b..3c4d 100644\n--- a/f\n+++ b/f\n"));
    try expectEqual(.submodule, try kind(a, "diff --git a/s b/s\nindex 1a2b..3c4d 160000\n--- a/s\n+++ b/s\n" ++
        "@@ -1 +1 @@\n-Subproject commit 1a2b\n+Subproject commit 3c4d\n"));
    try expectEqual(.link, try kind(a, "diff --git a/l b/l\nindex 1a2b..3c4d 120000\n--- a/l\n+++ b/l\n"));
    try expectEqual(.link, try kind(a, "diff --git a/l b/l\nnew file mode 120000\nindex 0000..9e8f\n"));
    try expectEqual(.executable, try kind(a, "diff --git a/r b/r\nold mode 100644\nnew mode 100755\n"));
    // A file that became a link is a link, whichever side the patch names last.
    try expectEqual(.link, try kind(a, "diff --git a/f b/f\ndeleted file mode 120000\nindex 1a2b..0000\n" ++
        "diff --git a/f b/f\nnew file mode 100644\nindex 0000..9e8f\n"));
}

test "an expanded diff shows the changes, their context and the lines asked for" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A file of 30 lines: line 10 is changed, and a line is added after line 25.
    var lines: std.ArrayList(t.DiffLine) = .empty;
    var old: u32 = 1;
    var new: u32 = 1;
    while (old <= 30) : (old += 1) {
        if (old == 10) {
            try lines.append(a, .{ .kind = .removed, .oldLine = old, .text = "old" });
            try lines.append(a, .{ .kind = .added, .newLine = new, .text = "new" });
            new += 1;
            continue;
        }
        try lines.append(a, .{ .kind = .context, .oldLine = old, .newLine = new, .text = "same" });
        new += 1;
        if (old == 25) {
            try lines.append(a, .{ .kind = .added, .newLine = new, .text = "more" });
            new += 1;
        }
    }
    // With no line asked for, it is what git shows with three lines of context, and each hunk
    // grows both ways.
    const plain = try t.DiffHunk.expanded(a, lines.items, &.{});
    try expectEqual(2, plain.len);
    try expectEqualStrings("@@ -7,7 +7,7 @@", plain[0].header);
    try expectEqualStrings("@@ -23,6 +23,7 @@", plain[1].header);
    try expectEqual(8, plain[0].lines.len);
    for (plain) |hunk| try expect(hunk.growsUp and hunk.growsDown);

    // The first hunk grown up to the first line, the second down to the last: the lines 14 to 22
    // are still hidden, between them.
    const grown = try t.DiffHunk.expanded(a, lines.items, &.{ .{ .from = 1, .to = 13 }, .{ .from = 23, .to = 99 } });
    try expectEqualStrings("@@ -1,13 +1,13 @@", grown[0].header);
    try expectEqualStrings("@@ -23,8 +23,9 @@", grown[1].header);
    try expectEqual(.{ false, true }, .{ grown[0].growsUp, grown[0].growsDown });
    try expectEqual(.{ true, false }, .{ grown[1].growsUp, grown[1].growsDown });

    // Hunks that meet are one, and one that shows every line grows no way.
    const whole = try t.DiffHunk.expanded(a, lines.items, &.{.{ .from = 1, .to = 31 }});
    try expectEqual(1, whole.len);
    try expectEqualStrings("@@ -1,30 +1,31 @@", whole[0].header);
    try expectEqual(.{ false, false }, .{ whole[0].growsUp, whole[0].growsDown });

    // Lines that were removed with nothing left around them.
    const gone: []const t.DiffLine = &.{
        .{ .kind = .removed, .oldLine = 1, .text = "a" },
        .{ .kind = .removed, .oldLine = 2, .text = "b" },
    };
    const emptied = try t.DiffHunk.expanded(a, gone, &.{});
    try expectEqualStrings("@@ -1,2 +0,0 @@", emptied[0].header);
    try expectEqual(.{ false, false }, .{ emptied[0].growsUp, emptied[0].growsDown });
}

test "the hunks of a patch say whether they grow up and down, to the first line, the next hunk and the end" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A change at the first line, one at line 12 and one at line 30, the last of the file: lines
    // are hidden between each two.
    const read = try parse(a,
        \\@@ -1,4 +1,4 @@
        \\-1
        \\+one
        \\ 2
        \\ 3
        \\ 4
        \\@@ -9,7 +9,7 @@
        \\ 9
        \\ 10
        \\ 11
        \\-12
        \\+twelve
        \\ 13
        \\ 14
        \\ 15
        \\@@ -27,4 +27,4 @@
        \\ 27
        \\ 28
        \\ 29
        \\-30
        \\+thirty
        \\
    );
    // The last hunk has no context after its change: the file ends there.
    try expectEqual(true, lastEndsFile(read.hunks));
    t.DiffHunk.grow(read.hunks, true);
    const hunks = read.hunks;
    try expectEqual(.{ false, true }, .{ hunks[0].growsUp, hunks[0].growsDown });
    try expectEqual(.{ true, true }, .{ hunks[1].growsUp, hunks[1].growsDown });
    try expectEqual(.{ true, false }, .{ hunks[2].growsUp, hunks[2].growsDown });

    // Three lines of context after the last change can be the end of the file or not; the last
    // line saying it has no line break can only be the end.
    const three = try parse(a, "@@ -4,4 +4,4 @@\n-4\n+four\n 5\n 6\n 7\n");
    try expectEqual(null, lastEndsFile(three.hunks));
    const ending = try parse(a, "@@ -4,4 +4,4 @@\n-4\n+four\n 5\n 6\n 7\n\\ No newline at end of file\n");
    try expectEqual(true, lastEndsFile(ending.hunks));
    // With a line more of context, a last hunk that reaches further says a line is after it.
    const more = try parse(a, "@@ -3,6 +3,6 @@\n 3\n-4\n+four\n 5\n 6\n 7\n 8\n");
    try expect(linesAfter(three.hunks, more.hunks));
    try expect(!linesAfter(three.hunks, three.hunks));
    t.DiffHunk.grow(three.hunks, false);
    try expectEqual(.{ true, true }, .{ three.hunks[0].growsUp, three.hunks[0].growsDown });

    // The lines of an emptied file, removed with nothing around them, grow no way.
    const emptied = try parse(a, "@@ -1,2 +0,0 @@\n-a\n-b\n");
    try expectEqual(true, lastEndsFile(emptied.hunks));
    t.DiffHunk.grow(emptied.hunks, true);
    try expectEqual(.{ false, false }, .{ emptied.hunks[0].growsUp, emptied.hunks[0].growsDown });
}

test "a diff of a pointer of Git LFS gives the sizes of the files it stands for" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const changed = try parse(a,
        \\@@ -1,3 +1,3 @@
        \\ version https://git-lfs.github.com/spec/v1
        \\-oid sha256:4d7a214614ab2935c943f9e0ff69d22eadbb8f32b1258daaa5e2ca24d17e2393
        \\-size 12345
        \\+oid sha256:6ae8a75555209fd6c44157c0aed8016e763ff435a19cf186f76863140143ff72
        \\+size 4404019
        \\
    );
    try expectEqual(LfsSizes{ .before = 12345, .after = 4404019 }, lfsSizes(changed.hunks).?);
    const added = try parse(a,
        \\@@ -0,0 +1,3 @@
        \\+version https://git-lfs.github.com/spec/v1
        \\+oid sha256:4d7a214614ab2935c943f9e0ff69d22eadbb8f32b1258daaa5e2ca24d17e2393
        \\+size 12345
        \\
    );
    try expectEqual(LfsSizes{ .after = 12345 }, lfsSizes(added.hunks).?);
    // A file whose lines look like a pointer's and are none, and one that holds more.
    const text = try parse(a, "@@ -1,2 +1,2 @@\n version 1\n-size 3\n+size 4\n");
    try expectEqual(null, lfsSizes(text.hunks));
    const more = try parse(a,
        \\@@ -0,0 +1,4 @@
        \\+version https://git-lfs.github.com/spec/v1
        \\+oid sha256:4d7a214614ab2935c943f9e0ff69d22eadbb8f32b1258daaa5e2ca24d17e2393
        \\+size 12345
        \\+And then, some prose.
        \\
    );
    try expectEqual(null, lfsSizes(more.hunks));
}

test "a line or a header that holds a bidirectional control is found, and no other character" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const plain = try parse(a, "@@ -1 +1 @@ main\n-a \u{2026}\n+b \u{2028} \u{2065} \u{202f}\n");
    try expect(!t.DiffHunk.hiddenBidi(plain.hunks));
    for ([_][]const u8{ "\u{202a}", "\u{202e}", "\u{2066}", "\u{2069}" }) |control| {
        const line = try parse(a, try std.fmt.allocPrint(a, "@@ -1 +1 @@\n-a\n+if ok {s}b\n", .{control}));
        try expect(t.DiffHunk.hiddenBidi(line.hunks));
        const headed = try parse(a, try std.fmt.allocPrint(a, "@@ -1 +1 @@ x{s}\n-a\n+b\n", .{control}));
        try expect(t.DiffHunk.hiddenBidi(headed.hunks));
    }
    // Cut short at the end of a line.
    const short: t.DiffHunk = .{
        .header = "a\xe2\x80",
        .oldStart = 1,
        .oldLines = 0,
        .newStart = 1,
        .newLines = 0,
        .lines = &.{},
    };
    try expect(!t.DiffHunk.hiddenBidi(&.{short}));
}

test "git's warning of line endings it converts names the ending the file has and the one it gets" {
    const crlf = "warning: in the working copy of 'a.txt', LF will be replaced by CRLF the next time Git touches it\n";
    try expectEqual(t.LineEndingsChange{ .has = .lf, .becomes = .crlf }, lineEndings(crlf).?);
    try expect(onlyLineEndings(crlf));
    // A path that holds the words itself, after another warning.
    const odd = "warning: something else\n" ++
        "warning: in the working copy of 'LF will be replaced by CR', CRLF will be replaced by LF the next time" ++
        " Git touches it\n";
    try expectEqual(t.LineEndingsChange{ .has = .crlf, .becomes = .lf }, lineEndings(odd).?);
    try expect(!onlyLineEndings(odd));
    try expectEqual(null, lineEndings("error: Could not access 'a.txt'\n"));
    try expect(!onlyLineEndings("error: Could not access 'a.txt'\n"));
    try expect(onlyLineEndings(""));
}

test "git 2.36's warning of line endings on two lines is a warning of line endings alone" {
    const second = "The file will have its original line endings in your working directory\n";
    const lf = "warning: LF will be replaced by CRLF in a.txt.\n" ++ second;
    try expectEqual(t.LineEndingsChange{ .has = .lf, .becomes = .crlf }, lineEndings(lf).?);
    try expect(onlyLineEndings(lf));
    const crlf = "warning: CRLF will be replaced by LF in n.txt.\n" ++ second;
    try expectEqual(t.LineEndingsChange{ .has = .crlf, .becomes = .lf }, lineEndings(crlf).?);
    try expect(onlyLineEndings(crlf));
    try expect(onlyLineEndings(lf ++ crlf));
    // The second line counts only right after the first.
    try expect(!onlyLineEndings(second));
    try expect(!onlyLineEndings(lf ++ second));
    try expect(!onlyLineEndings("warning: LF will be replaced by CRLF in a.txt.\nThe file will have\n"));
}
