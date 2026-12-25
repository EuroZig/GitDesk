//! The changed lines of a file the next commit includes, and the patches of
//! picked lines git applies
//! (docs/adr/index.md#0112,
//! docs/adr/index.md#0113).
//!
//! A pick is a flag per line of the hunks of a diff, in their order: whether
//! the line is picked. Only an added or a removed line is ever picked; the
//! flag of a line of context is not read. Nothing here does IO.

const std = @import("std");
const builtin = @import("builtin");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../app.zig");
const t = core.t;
const must = uim.must;
const Always = uim.Always;

/// A file of which the next commit includes some changed lines and leaves out others.
pub const PartialFile = struct {
    path: []const u8,
    /// The hunks of its diff as it was read last: a commit takes its lines from them.
    hunks: []const t.DiffHunk,
    /// Whether the next commit includes each line of `hunks`.
    picks: []const bool,
    /// What a changed line is that a diff read again has and `hunks` hadn't.
    default: bool,
};

/// Whether `line` is a change: an added or a removed line, which can be picked.
pub fn isChange(line: t.DiffLine) bool {
    return line.kind != .context;
}

/// How many lines `hunks` hold.
pub fn lineCount(hunks: []const t.DiffHunk) usize {
    var n: usize = 0;
    for (hunks) |hunk| n += hunk.lines.len;
    return n;
}

/// A pick of every line of `hunks`, or of none.
pub fn filled(a: Allocator, hunks: []const t.DiffHunk, picked: bool) []bool {
    const out = must(a.alloc(bool, lineCount(hunks)));
    @memset(out, picked);
    return out;
}

/// How many of the changed lines of `lines` `picks` picks, out of how many.
fn counted(lines: []const t.DiffLine, picks: []const bool) struct { usize, usize } {
    // A pick has a flag for each line.
    Always.at(.a_pick_for_each_line, lines.len == picks.len);
    var picked: usize = 0;
    var changes: usize = 0;
    for (lines, picks) |line, pick| if (isChange(line)) {
        changes += 1;
        picked += @intFromBool(pick);
    };
    return .{ picked, changes };
}

/// How much of the changed lines of `lines` `picks` picks; `none` where there are none.
pub fn inclusionOf(lines: []const t.DiffLine, picks: []const bool) t.Inclusion {
    const picked, const changes = counted(lines, picks);
    return if (picked == 0) .none else if (picked == changes) .all else .some;
}

/// How much of the changed lines of all of `hunks` `picks` picks, a flag for each line of them in
/// their order.
pub fn inclusionOfAll(hunks: []const t.DiffHunk, picks: []const bool) t.Inclusion {
    Always.at(.a_pick_for_each_line, lineCount(hunks) == picks.len);
    var picked: usize = 0;
    var changes: usize = 0;
    var start: usize = 0;
    for (hunks) |hunk| {
        const end = start + hunk.lines.len;
        defer start = end;
        const of_hunk, const changes_of_hunk = counted(hunk.lines, picks[start..end]);
        picked += of_hunk;
        changes += changes_of_hunk;
    }
    return if (picked == 0) .none else if (picked == changes) .all else .some;
}

/// The lines of `hunks`, one after the other.
pub fn flat(a: Allocator, hunks: []const t.DiffHunk) []const t.DiffLine {
    var out: std.ArrayList(t.DiffLine) = .empty;
    for (hunks) |hunk| must(out.appendSlice(a, hunk.lines));
    return out.items;
}

/// A line as a diff read again knows it, wherever it moved: its kind, its text, and how many lines
/// of the same kind and text come before it.
const Key = struct {
    kind: t.DiffLineKind,
    text: []const u8,
    nth: u32 = 0,

    const Context = struct {
        pub fn hash(_: Context, key: Key) u64 {
            countLooked();
            var hasher: std.hash.Wyhash = .init(key.nth);
            hasher.update(std.mem.asBytes(&key.kind));
            hasher.update(key.text);
            return hasher.final();
        }

        pub fn eql(_: Context, x: Key, y: Key) bool {
            countLooked();
            return x.kind == y.kind and x.nth == y.nth and std.mem.eql(u8, x.text, y.text);
        }
    };

    fn Map(comptime V: type) type {
        return std.HashMapUnmanaged(Key, V, Context, std.hash_map.default_max_load_percentage);
    }
};

/// The keys hashed and compared, which a journey holds to a bound; nothing outside the tests.
pub var looked: if (builtin.is_test) usize else void = if (builtin.is_test) 0 else {};

fn countLooked() void {
    if (builtin.is_test) looked += 1;
}

/// The key of each line of `lines`, in their order.
fn keysOf(a: Allocator, lines: []const t.DiffLine) []Key {
    var seen: Key.Map(u32) = .empty;
    const out = must(a.alloc(Key, lines.len));
    for (lines, out) |line, *key| {
        const count = must(seen.getOrPut(a, .{ .kind = line.kind, .text = line.text }));
        if (!count.found_existing) count.value_ptr.* = 0;
        key.* = .{ .kind = line.kind, .text = line.text, .nth = count.value_ptr.* };
        count.value_ptr.* += 1;
    }
    return out;
}

/// The pick of the lines of `hunks`, a diff of the file of `old` read again: a line that `old` has
/// too, by its kind, its text and how many such lines come before it, keeps its pick, and another
/// one is `old.default`. That of a line of context is kept as any other, and read by nothing.
pub fn rekeyed(a: Allocator, old: PartialFile, hunks: []const t.DiffHunk) []bool {
    const before = flat(a, old.hunks);
    // The file's picks are of the lines of its hunks.
    Always.at(.a_pick_for_each_line, old.picks.len == before.len);
    var picked: Key.Map(bool) = .empty;
    for (keysOf(a, before), old.picks) |key, pick| must(picked.putNoClobber(a, key, pick));
    const now = flat(a, hunks);
    const out = filled(a, hunks, old.default);
    for (keysOf(a, now), out) |key, *pick| {
        if (picked.get(key)) |was_picked| pick.* = was_picked;
    }
    return out;
}

/// The lines the rows `from` to `to` of `hunks` show, in either order, the first row being 1, as
/// spans of indexes into their lines, one for each hunk they reach, downwards: a header shows no
/// line, and a row beyond the hunks none. Each hunk is walked once, however many rows the range
/// names.
const RowSpans = struct {
    hunks: []const t.DiffHunk,
    from: usize,
    to: usize,
    /// The hunk to look at next, the row of its header and the index of its first line.
    hunk: usize = 0,
    header: usize = 1,
    first: usize = 0,

    const Span = struct { start: usize, end: usize };

    fn of(hunks: []const t.DiffHunk, from: u32, to: u32) RowSpans {
        return .{ .hunks = hunks, .from = @min(from, to), .to = @max(from, to) };
    }

    fn next(spans: *RowSpans) ?Span {
        while (spans.hunk < spans.hunks.len and spans.header <= spans.to) {
            const count = spans.hunks[spans.hunk].lines.len;
            const header = spans.header;
            const first = spans.first;
            spans.hunk += 1;
            spans.header += 1 + count;
            spans.first += count;
            // The rows of this hunk's lines are `header + 1` to `header + count`.
            const low = @max(spans.from, header + 1);
            const high = @min(spans.to, header + count);
            if (low <= high) return .{ .start = first + (low - header - 1), .end = first + (high - header) };
        }
        return null;
    }
};

/// Where a row of the rows of `hunks` is: its hunk, and the index of its line in the hunk, null
/// for the hunk's header.
const RowPlace = struct { hunk: usize, line: ?usize };

/// Where the row `row` of the rows of `hunks` is, the first row being 1, each hunk a row of its
/// header and then one of each line; null for 0 and for a row beyond them.
pub fn rowPlace(hunks: []const t.DiffHunk, row: u32) ?RowPlace {
    if (row == 0) return null;
    var at: usize = 1;
    for (hunks, 0..) |hunk, index| {
        if (row <= at + hunk.lines.len) return .{ .hunk = index, .line = if (row == at) null else row - at - 1 };
        at += 1 + hunk.lines.len;
    }
    return null;
}

/// The lines of the hunk `index` of `hunks`, as indexes into their lines: `start` up to `end`.
fn hunkLines(hunks: []const t.DiffHunk, index: usize) ?struct { start: usize, end: usize } {
    if (index >= hunks.len) return null;
    var start: usize = 0;
    for (hunks[0..index]) |hunk| start += hunk.lines.len;
    return .{ .start = start, .end = start + hunks[index].lines.len };
}

/// How far a pick of rows reaches: the changed lines of the rows alone; with the changed lines
/// that stand next to them, up to a line of context or the edge of the hunk, as GitHub Desktop's
/// gutter takes a run of added and removed lines; or the whole hunk the first row is in.
pub const Reach = enum { rows, run, hunk };

/// How far the discard `params` reaches.
pub fn reachOf(params: t.DiscardParams) Reach {
    if (params.wholeHunk == true) return .hunk;
    if (params.wholeRun == true) return .run;
    return .rows;
}

/// The changed lines of the rows `from` to `to` of `hunks`, as far as `reach` takes them, as a
/// pick. Null if they hold no changed line.
pub fn pickedRows(a: Allocator, hunks: []const t.DiffHunk, from: u32, to: u32, reach: Reach) ?[]bool {
    const out = filled(a, hunks, false);
    const lines = flat(a, hunks);
    var any = false;
    if (reach == .hunk) {
        const hunk = hunkOfRow(hunks, from) orelse return null;
        const span = hunkLines(hunks, hunk).?;
        for (span.start..span.end) |i| if (isChange(lines[i])) {
            out[i] = true;
            any = true;
        };
        return if (any) out else null;
    }
    var spans: RowSpans = .of(hunks, from, to);
    while (spans.next()) |span| for (span.start..span.end) |i| if (isChange(lines[i])) {
        out[i] = true;
        any = true;
    };
    if (any and reach == .run) {
        var start: usize = 0;
        for (hunks) |hunk| {
            const end = start + hunk.lines.len;
            defer start = end;
            // A changed line next to a picked one in the same hunk is of its run: downwards, then
            // up.
            if (end - start < 2) continue;
            for (start + 1..end) |i| {
                if (out[i - 1] and isChange(lines[i])) out[i] = true;
            }
            var i = end - 1;
            while (i > start) : (i -= 1) {
                if (out[i] and isChange(lines[i - 1])) out[i - 1] = true;
            }
        }
    }
    return if (any) out else null;
}

/// What the changed lines picked in `picks` of `lines` are: all added, all removed, or some of
/// each; null for none.
pub fn pickedKind(lines: []const t.DiffLine, picks: []const bool) ?t.DiffRunKind {
    var added = false;
    var removed = false;
    for (lines, picks) |line, pick| if (pick) switch (line.kind) {
        .added => added = true,
        .removed => removed = true,
        .context => {},
    };
    if (added and removed) return .modified;
    if (added) return .added;
    if (removed) return .removed;
    return null;
}

/// The hunk the row `row` belongs to, its header or one of its lines; null beyond them.
pub fn hunkOfRow(hunks: []const t.DiffHunk, row: u32) ?usize {
    return if (rowPlace(hunks, row)) |place| place.hunk else null;
}

/// What decides a toggle of rows: the changed line nearest the row `from`, the one a drag starts
/// on, which is picked if it was not and left out if it was, as a drag over the gutter of GitHub
/// Desktop decides by the line it starts on (docs/decisions.md); or the run of changed lines it
/// starts towards `to`, which is picked whole unless it is, as the mark of a row of Words stands
/// for its run and a hunk's header for its hunk (docs/adr/0289-the-diff-compares-by-words.md).
const Decider = enum { line, run };

/// Toggles the changed lines of the rows `from` to `to` of `hunks` in `picks`, in either order:
/// each of them is picked, or each left out, as `decider` says of the one nearest `from`. Returns
/// whether the rows hold a changed line.
pub fn toggleRows(
    picks: []bool,
    hunks: []const t.DiffHunk,
    lines: []const t.DiffLine,
    from: u32,
    to: u32,
    decider: Decider,
) bool {
    // `lines` are those of `hunks`, and `picks` has a flag for each.
    Always.at(.a_pick_for_each_line, picks.len == lines.len);
    const run = startingRun(hunks, lines, from, to) orelse return false;
    const pick = switch (decider) {
        .line => !picks[run.first],
        .run => !std.mem.allEqual(bool, picks[run.start..run.end], true),
    };
    var spans: RowSpans = .of(hunks, from, to);
    while (spans.next()) |span| for (span.start..span.end) |i| if (isChange(lines[i])) {
        picks[i] = pick;
    };
    return true;
}

/// A run of changed lines among rows, as indexes into their lines: `start` up to `end`, and
/// `first`, the one of them nearest the row a toggle starts on.
const StartingRun = struct { start: usize, end: usize, first: usize };

/// The run of changed lines the rows `from` to `to` of `hunks` start with from the side of `from`,
/// within them. Null if the rows hold no changed line.
fn startingRun(hunks: []const t.DiffHunk, lines: []const t.DiffLine, from: u32, to: u32) ?StartingRun {
    var spans: RowSpans = .of(hunks, from, to);
    var last: ?StartingRun = null;
    while (spans.next()) |span| {
        if (from <= to) {
            // Downwards: the first changed line, and those after it.
            const start = for (span.start..span.end) |i| {
                if (isChange(lines[i])) break i;
            } else continue;
            var end = start + 1;
            while (end < span.end and isChange(lines[end])) end += 1;
            return .{ .start = start, .end = end, .first = start };
        }
        // Upwards: the last changed line of the last span that holds one, and those before it.
        var end = span.end;
        while (end > span.start and !isChange(lines[end - 1])) end -= 1;
        if (end == span.start) continue;
        var start = end - 1;
        while (start > span.start and isChange(lines[start - 1])) start -= 1;
        last = .{ .start = start, .end = end, .first = end - 1 };
    }
    return last;
}

/// Toggles the changed lines of the hunk `index` in `picks`: all of them are picked unless all
/// are, and then none is. Returns whether the hunk holds a changed line.
pub fn toggleHunk(picks: []bool, hunks: []const t.DiffHunk, lines: []const t.DiffLine, index: usize) bool {
    // `lines` are those of `hunks`, and `picks` has a flag for each.
    Always.at(.a_pick_for_each_line, picks.len == lines.len);
    const span = hunkLines(hunks, index) orelse return false;
    Always.at(.hunk_lines_within_the_diff, span.start <= span.end and span.end <= lines.len);
    const all = inclusionOf(lines[span.start..span.end], picks[span.start..span.end]);
    for (span.start..span.end) |i| {
        if (isChange(lines[i])) picks[i] = all != .all;
    }
    const picked, const changes = counted(lines[span.start..span.end], picks[span.start..span.end]);
    // The hunk's changed lines are picked alike after it: all of them, or none.
    Always.at(.hunk_toggled_all_or_none, picked == 0 or picked == changes);
    return changes != 0;
}

// ---- patches ----

/// The side of the diff a patch of picked lines leaves as it is: the old file, the last commit,
/// for the index; the new file, the working tree, for a discard.
const Kept = enum { old, new };

/// The patch that adds the picked lines of `hunks` to the index, which holds the last commit: a
/// removed line that is not picked stays as context, and an added one is left out.
pub fn stagePatch(a: Allocator, hunks: []const t.DiffHunk, picks: []const bool) []const t.DiffHunk {
    return patchOf(a, hunks, picks, .old);
}

/// The patch whose picked lines a discard takes back out of the working tree: an added line that
/// is not picked stays as context, and a removed one is left out.
pub fn discardPatch(a: Allocator, hunks: []const t.DiffHunk, picks: []const bool) []const t.DiffHunk {
    return patchOf(a, hunks, picks, .new);
}

fn patchOf(a: Allocator, hunks: []const t.DiffHunk, picks: []const bool, kept: Kept) []const t.DiffHunk {
    var out: std.ArrayList(t.DiffHunk) = .empty;
    // The lines of the other side less those of the kept side, of the hunks before.
    var delta: i64 = 0;
    var at: usize = 0;
    for (hunks) |hunk| {
        const flags = picks[at..][0..hunk.lines.len];
        at += hunk.lines.len;
        var lines: std.ArrayList(t.DiffLine) = .empty;
        var changes = false;
        // How many lines the hunk has on the kept side: the patch has as many there.
        var kept_side: u32 = 0;
        for (hunk.lines, flags) |line, picked| {
            kept_side += @intFromBool(line.kind != (if (kept == .old) t.DiffLineKind.added else .removed));
            const on_kept_side = switch (line.kind) {
                .context => {
                    must(lines.append(a, line));
                    continue;
                },
                .added => kept == .new,
                .removed => kept == .old,
            };
            if (picked) {
                must(lines.append(a, line));
                changes = true;
            } else if (on_kept_side) {
                must(lines.append(a, asContext(line)));
            }
        }
        if (!changes) continue;
        switch (kept) {
            .old => endsWithoutNewline(a, &lines),
            .new => removedGetsNewline(lines.items),
        }

        var old_lines: u32 = 0;
        var new_lines: u32 = 0;
        for (lines.items) |line| {
            old_lines += @intFromBool(line.kind != .added);
            new_lines += @intFromBool(line.kind != .removed);
        }
        // The kept side is left as it is, so the patch applies to it.
        Always.at(.patch_leaves_the_kept_side, (if (kept == .old) old_lines else new_lines) == kept_side);
        // A side without lines is named by the line before it, as git does.
        var patched: t.DiffHunk = hunk;
        patched.lines = lines.items;
        patched.oldLines = old_lines;
        patched.newLines = new_lines;
        switch (kept) {
            .old => {
                const first = @as(i64, if (hunk.oldLines == 0) hunk.oldStart + 1 else hunk.oldStart) + delta;
                patched.newStart = @intCast(if (new_lines == 0) first - 1 else first);
                delta += @as(i64, new_lines) - old_lines;
            },
            .new => {
                const first = @as(i64, if (hunk.newLines == 0) hunk.newStart + 1 else hunk.newStart) + delta;
                patched.oldStart = @intCast(if (old_lines == 0) first - 1 else first);
                delta += @as(i64, old_lines) - new_lines;
            },
        }
        patched.header = must(a.print("@@ -{d},{d} +{d},{d} @@", .{
            patched.oldStart, patched.oldLines, patched.newStart, patched.newLines,
        }));
        must(out.append(a, patched));
    }
    // The picks were of the lines of the hunks, each read once.
    Always.at(.a_pick_for_each_line, at == picks.len);
    Always.at(.patch_hunks_no_more_than_the_diffs, out.items.len <= hunks.len);
    return out.items;
}

/// `line` as a line of context: what it was, on both sides.
fn asContext(line: t.DiffLine) t.DiffLine {
    var context = line;
    context.kind = .context;
    return context;
}

/// The last line of the old file, without a line break, made context while added lines follow it:
/// on the new side it is no longer the last line, and needs its break. It becomes a removed line
/// without the break and an added one with it.
fn endsWithoutNewline(a: Allocator, lines: *std.ArrayList(t.DiffLine)) void {
    for (lines.items, 0..) |line, i| {
        if (line.kind != .context or !line.noNewline) continue;
        const followed = for (lines.items[i + 1 ..]) |after| {
            if (after.kind == .added or after.kind == .context) break true;
        } else false;
        if (!followed) return;
        var removed = line;
        removed.kind = .removed;
        var added = line;
        added.kind = .added;
        added.noNewline = false;
        lines.items[i] = removed;
        must(lines.insert(a, i + 1, added));
        return;
    }
}

/// The last line of the old file, without a line break, picked as removed while a line of context
/// follows it, an added line that is not picked: on the old side of the patch, the file after the
/// discard, it is no longer the last line, and gets its break. The mirror of `endsWithoutNewline`,
/// for a patch that keeps the new side.
fn removedGetsNewline(lines: []t.DiffLine) void {
    for (lines, 0..) |*line, i| {
        if (line.kind != .removed or !line.noNewline) continue;
        for (lines[i + 1 ..]) |after| {
            if (after.kind == .context) break;
        } else return;
        line.noNewline = false;
        return;
    }
}

// ---- tests ----

const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

/// `@@ -1,4 +1,5 @@`: one, two→2, three, +3a, four; then `@@ -9,2 +10,1 @@`: nine, -ten.
const sample: []const t.DiffHunk = &.{
    .{ .header = "@@ -1,4 +1,5 @@", .oldStart = 1, .oldLines = 4, .newStart = 1, .newLines = 5, .lines = &.{
        .{ .kind = .context, .oldLine = 1, .newLine = 1, .text = "one" },
        .{ .kind = .removed, .oldLine = 2, .text = "two" },
        .{ .kind = .added, .newLine = 2, .text = "2" },
        .{ .kind = .context, .oldLine = 3, .newLine = 3, .text = "three" },
        .{ .kind = .added, .newLine = 4, .text = "3a" },
        .{ .kind = .context, .oldLine = 4, .newLine = 5, .text = "four" },
    } },
    .{ .header = "@@ -9,2 +10,1 @@", .oldStart = 9, .oldLines = 2, .newStart = 10, .newLines = 1, .lines = &.{
        .{ .kind = .context, .oldLine = 9, .newLine = 10, .text = "nine" },
        .{ .kind = .removed, .oldLine = 10, .text = "ten" },
    } },
};

/// The lines the rows `from` to `to` of `sample` show, in order.
fn rowLines(a: Allocator, from: u32, to: u32) []const usize {
    var out: std.ArrayList(usize) = .empty;
    var spans: RowSpans = .of(sample, from, to);
    while (spans.next()) |span| for (span.start..span.end) |i| must(out.append(a, i));
    return out.items;
}

test "rows name lines, hunks and the header of each" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualSlices(usize, &.{}, rowLines(a, 1, 1)); // the first header
    try std.testing.expectEqualSlices(usize, &.{0}, rowLines(a, 2, 2));
    try std.testing.expectEqualSlices(usize, &.{5}, rowLines(a, 7, 7));
    try std.testing.expectEqualSlices(usize, &.{}, rowLines(a, 8, 8)); // the second header
    try std.testing.expectEqualSlices(usize, &.{7}, rowLines(a, 10, 10));
    try std.testing.expectEqualSlices(usize, &.{}, rowLines(a, 11, 11));
    try std.testing.expectEqualSlices(usize, &.{}, rowLines(a, 0, 0));
    try std.testing.expectEqualSlices(usize, &.{ 4, 5, 6 }, rowLines(a, 6, 9));
    try std.testing.expectEqualSlices(usize, &.{ 4, 5, 6 }, rowLines(a, 9, 6)); // upwards: the same
    // Rows up to the last a u32 names reach the last line, and no further.
    const all = rowLines(a, 0, std.math.maxInt(u32));
    try std.testing.expectEqualSlices(usize, &.{ 0, 1, 2, 3, 4, 5, 6, 7 }, all);
    try expectEqual(1, hunkOfRow(sample, 8));
    try expectEqual(0, hunkOfRow(sample, 7));
}

test "the run of a row is the changed lines next to it, up to context or the hunk's edge" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const lines = flat(a, sample);
    // "2": the line it changes, "two", is of its run, "3a" past "three" is not.
    const changed = pickedRows(a, sample, 4, 4, .run).?;
    try std.testing.expectEqualSlices(bool, &.{ false, true, true, false, false, false, false, false }, changed);
    try expectEqual(.modified, pickedKind(lines, changed));
    const added = pickedRows(a, sample, 6, 6, .run).?;
    try expectEqual(.added, pickedKind(lines, added));
    try expect(added[4] and !added[2]);
    try expectEqual(null, pickedRows(a, sample, 2, 2, .run)); // context alone
    // Rows over two hunks: the run of each changed line they hold, and no line of context.
    const both = pickedRows(a, sample, 3, 10, .run).?;
    try std.testing.expectEqualSlices(bool, &.{ false, true, true, false, true, false, false, true }, both);
    try expectEqual(.removed, pickedKind(lines[7..], both[7..]));
    try expectEqual(null, pickedKind(lines[0..1], both[0..1]));
}

test "toggling rows follows the first changed line of them, and a hunk all or none" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const lines = flat(a, sample);
    const picks = filled(a, sample, true);
    try expect(toggleRows(picks, sample, lines, 3, 4, .line)); // "two" and "2": both left out
    try expectEqual(.some, inclusionOfAll(sample, picks));
    try expect(!picks[1] and !picks[2] and picks[4]);
    try expectEqual(.some, inclusionOf(sample[0].lines, picks[0..6]));
    try expect(!toggleRows(picks, sample, lines, 1, 2, .line)); // a header and context
    // A run partly picked: its first line decides a drag, and the run is picked whole by its mark.
    picks[1] = true;
    try expect(toggleRows(picks, sample, lines, 3, 4, .line));
    try expect(!picks[1] and !picks[2]);
    picks[1] = true;
    try expect(toggleRows(picks, sample, lines, 3, 4, .run));
    try expect(picks[1] and picks[2]);
    try expect(toggleRows(picks, sample, lines, 3, 4, .run)); // all of it: none
    try expect(!picks[1] and !picks[2]);
    // Upwards the row a drag starts on decides: its line, or in Words the run it ends.
    picks[2] = true;
    try expect(toggleRows(picks, sample, lines, 4, 3, .line)); // "2" was picked: both left out
    try expect(!picks[1] and !picks[2]);
    picks[1] = true;
    try expect(toggleRows(picks, sample, lines, 4, 3, .line)); // "2" was not: both picked
    try expect(picks[1] and picks[2]);
    picks[7] = false;
    try expect(toggleRows(picks, sample, lines, 10, 3, .line)); // "ten", left out: all picked
    try expect(picks[1] and picks[2] and picks[4] and picks[7]);
    picks[1] = false;
    try expect(toggleRows(picks, sample, lines, 4, 2, .run)); // "two" and "2", partly picked: both
    try expect(picks[1] and picks[2]);
    picks[4] = false;
    try expect(toggleHunk(picks, sample, lines, 0)); // some: all of it
    try expectEqual(.all, inclusionOfAll(sample, picks));
    try expect(toggleHunk(picks, sample, lines, 1)); // all: none of it
    try expect(!picks[7]);
    try expect(!toggleHunk(picks, sample, lines, 2));
}

test "a pick survives a diff read again where its line moved, and a new line takes the default" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const picks = filled(a, sample, true);
    picks[4] = false; // "+3a" is left out
    const old: PartialFile = .{ .path = "f", .hunks = sample, .picks = picks, .default = true };
    // A line was added above: the hunk starts one line later, and has one more added line.
    const moved: []const t.DiffHunk = &.{.{
        .header = "",
        .oldStart = 1,
        .oldLines = 1,
        .newStart = 1,
        .newLines = 3,
        .lines = &.{
            .{ .kind = .added, .newLine = 1, .text = "zero" },
            .{ .kind = .context, .oldLine = 1, .newLine = 2, .text = "one" },
            .{ .kind = .added, .newLine = 3, .text = "3a" },
        },
    }};
    const again = rekeyed(a, old, moved);
    try expect(again[0]); // new: the default
    try expect(!again[2]); // still left out
}

/// A hunk of `lines`, whose bounds the picks don't read.
fn hunkOf(lines: []const t.DiffLine) t.DiffHunk {
    return .{ .header = "", .oldStart = 1, .oldLines = 0, .newStart = 1, .newLines = 0, .lines = lines };
}

test "lines alike keep their picks by their order, and the one more takes the default" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const brace: t.DiffLine = .{ .kind = .added, .text = "}" };
    const before: []const t.DiffHunk = &.{hunkOf(&.{ brace, brace, brace })};
    const old: PartialFile = .{ .path = "f", .hunks = before, .picks = &.{ true, false, true }, .default = false };
    const context: t.DiffLine = .{ .kind = .context, .text = "}" };
    const again = rekeyed(a, old, &.{hunkOf(&.{ context, brace, brace, brace, brace })});
    try expectEqual(5, again.len);
    try expect(again[1] and !again[2] and again[3] and !again[4]);
}

test "a patch for the index keeps the old side, and one for a discard the new side" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const picks = filled(a, sample, false);
    picks[4] = true; // "+3a"
    picks[7] = true; // "-ten"
    const staged = stagePatch(a, sample, picks);
    try expectEqual(2, staged.len);
    try expectEqualStrings("@@ -1,4 +1,5 @@", staged[0].header);
    // "-two" stays as context, "+2" is left out.
    try expectEqual(.context, staged[0].lines[1].kind);
    try expectEqualStrings("two", staged[0].lines[1].text);
    try expectEqual(5, staged[0].lines.len);
    // After a line was added, the second hunk starts one line later in the new file.
    try expectEqualStrings("@@ -9,2 +10,1 @@", staged[1].header);

    const discarded = discardPatch(a, sample, picks);
    try expectEqual(2, discarded.len);
    // "+2" stays as context, "-two" is left out: the old side is the file after the discard.
    try expectEqualStrings("@@ -1,4 +1,5 @@", discarded[0].header);
    try expectEqualStrings("2", discarded[0].lines[1].text);
    try expectEqualStrings("@@ -9,2 +10,1 @@", discarded[1].header);

    // A hunk without a picked line is left out.
    @memset(picks, false);
    picks[7] = true;
    try expectEqual(1, stagePatch(a, sample, picks).len);
    try expectEqualStrings("@@ -9,2 +9,1 @@", stagePatch(a, sample, picks)[0].header);
}

test "a last line without a break that lines follow on the other side gets its break there" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // "a\nb" became "a\nb\nc": git removes "b" without its break, and adds "b" and "c".
    const hunks: []const t.DiffHunk = &.{.{
        .header = "",
        .oldStart = 1,
        .oldLines = 2,
        .newStart = 1,
        .newLines = 3,
        .lines = &.{
            .{ .kind = .context, .oldLine = 1, .newLine = 1, .text = "a" },
            .{ .kind = .removed, .oldLine = 2, .text = "b", .noNewline = true },
            .{ .kind = .added, .newLine = 2, .text = "b" },
            .{ .kind = .added, .newLine = 3, .text = "c", .noNewline = true },
        },
    }};
    const picks: []const bool = &.{ false, false, false, true }; // "+c" alone
    const staged = stagePatch(a, hunks, picks);
    const lines = staged[0].lines;
    try expectEqual(4, lines.len);
    try expectEqual(.{ .removed, true }, .{ lines[1].kind, lines[1].noNewline });
    try expectEqual(.{ .added, false }, .{ lines[2].kind, lines[2].noNewline });
    try expectEqual(.{ .added, true }, .{ lines[3].kind, lines[3].noNewline });
    try expectEqualStrings("@@ -1,2 +1,3 @@", staged[0].header);
}

test "a removed last line without a break that a kept line follows gets its break in a discard" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // "a\nb" became "a\nB\n": git removes "b" without its break, and adds "B".
    const hunks: []const t.DiffHunk = &.{.{
        .header = "@@ -1,2 +1,2 @@",
        .oldStart = 1,
        .oldLines = 2,
        .newStart = 1,
        .newLines = 2,
        .lines = &.{
            .{ .kind = .context, .oldLine = 1, .newLine = 1, .text = "a" },
            .{ .kind = .removed, .oldLine = 2, .text = "b", .noNewline = true },
            .{ .kind = .added, .newLine = 2, .text = "B" },
        },
    }};
    // "-b" alone taken back: "B" stays as context after it, so "b" is no longer the last line.
    const discarded = discardPatch(a, hunks, &.{ false, true, false });
    const lines = discarded[0].lines;
    try expectEqual(3, lines.len);
    try expectEqual(.{ .removed, false }, .{ lines[1].kind, lines[1].noNewline });
    try expectEqual(.{ .context, false }, .{ lines[2].kind, lines[2].noNewline });
    try expectEqualStrings("@@ -1,3 +1,2 @@", discarded[0].header);
    // With "+B" taken back too, "b" is the last line again, and stays without its break.
    const both = discardPatch(a, hunks, &.{ false, true, true });
    try expectEqual(.{ .removed, true }, .{ both[0].lines[1].kind, both[0].lines[1].noNewline });
}

test "the patch of a hunk of one line on each side starts at that line" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A file of the one line "a" became "b".
    const hunks: []const t.DiffHunk = &.{.{
        .header = "@@ -1,1 +1,1 @@",
        .oldStart = 1,
        .oldLines = 1,
        .newStart = 1,
        .newLines = 1,
        .lines = &.{
            .{ .kind = .removed, .oldLine = 1, .text = "a" },
            .{ .kind = .added, .newLine = 1, .text = "b" },
        },
    }};
    const added: []const bool = &.{ false, true };
    // "+b" alone into the index: "a" stays, and "b" follows it.
    try expectEqualStrings("@@ -1,1 +1,2 @@", stagePatch(a, hunks, added)[0].header);
    // "-a" alone taken back: "b" stays, and "a" comes back before it.
    const removed: []const bool = &.{ true, false };
    try expectEqualStrings("@@ -1,2 +1,1 @@", discardPatch(a, hunks, removed)[0].header);
}

test "the patch of a new file starts after nothing" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const hunks: []const t.DiffHunk = &.{.{
        .header = "@@ -0,0 +1,3 @@",
        .oldStart = 0,
        .oldLines = 0,
        .newStart = 1,
        .newLines = 3,
        .lines = &.{
            .{ .kind = .added, .newLine = 1, .text = "x" },
            .{ .kind = .added, .newLine = 2, .text = "y" },
            .{ .kind = .added, .newLine = 3, .text = "z" },
        },
    }};
    const picks: []const bool = &.{ true, false, true };
    try expectEqualStrings("@@ -0,0 +1,2 @@", stagePatch(a, hunks, picks)[0].header);
    // Taking "x" and "z" back out of the working tree leaves "y".
    try expectEqualStrings("@@ -1,1 +1,3 @@", discardPatch(a, hunks, picks)[0].header);
    try expectEqual(null, pickedRows(a, hunks, 1, 1, .rows)); // the header alone
    const rows = pickedRows(a, hunks, 2, 3, .rows).?;
    try expect(rows[0] and rows[1] and !rows[2]);
    const whole = pickedRows(a, hunks, 3, 3, .hunk).?;
    try expect(whole[0] and whole[1] and whole[2]);
    // A range past the rows picks up to the last line, without walking the rows it names.
    const past = pickedRows(a, hunks, 3, std.math.maxInt(u32), .rows).?;
    try expect(!past[0] and past[1] and past[2]);
    var toggled = [_]bool{ false, false, false };
    try expect(toggleRows(&toggled, hunks, hunks[0].lines, 2, std.math.maxInt(u32), .line));
    try expect(toggled[0] and toggled[1] and toggled[2]);
}
