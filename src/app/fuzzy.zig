//! The fuzzy match of what a person typed against a text: its characters stand in the text in their
//! order, though not side by side, its letters compared whatever their case. A match ranks closer
//! as the text starts with what was typed, then as it holds it whole at the start of a word, then
//! whole elsewhere, then as its characters stand nearer to each other, and in each of those the
//! earlier it starts. It is how a field finds an issue by some characters of its title
//! (`issues.zig`), and how the filters of lists and the completions rank what they show, the
//! closest first (`Ranked`).

const std = @import("std");
const Allocator = std.mem.Allocator;

/// How close a text is to what was typed: the less, the closer, compared as `closer` does.
pub const Score = struct {
    tier: Tier,
    /// How many characters of the text stand between those matched, of a match `apart`; 0 else.
    gaps: u32 = 0,
    /// Where the match starts in the text.
    start: u32 = 0,

    pub const Tier = enum(u2) {
        /// The text starts with what was typed.
        prefix,
        /// The text holds it whole, where a word starts.
        word,
        /// The text holds it whole, within a word.
        within,
        /// Its characters stand in the text in their order, apart.
        apart,
    };

    /// Whether `x` is closer than `y`.
    pub fn closer(x: Score, y: Score) bool {
        if (x.tier != y.tier) return @backingInt(x.tier) < @backingInt(y.tier);
        if (x.gaps != y.gaps) return x.gaps < y.gaps;
        return x.start < y.start;
    }
};

/// How close `text` is to `typed`; null where the characters of `typed` don't stand in `text` in
/// their order. Nothing typed is a prefix of every text.
pub fn score(text: []const u8, typed: []const u8) ?Score {
    if (typed.len == 0) return .{ .tier = .prefix };
    if (typed.len > text.len) return null;
    // Whole: the first place where a word starts, else the first place.
    var first: ?usize = null;
    var at: usize = 0;
    while (at + typed.len <= text.len) {
        const found = at + (std.ascii.findIgnoreCase(text[at..], typed) orelse break);
        if (found == 0) return .{ .tier = .prefix };
        if (wordStarts(text, found)) return .{ .tier = .word, .start = @intCast(found) };
        if (first == null) first = found;
        at = found + 1;
    }
    if (first) |found| return .{ .tier = .within, .start = @intCast(found) };
    // Apart: from each place its first character stands, the rest each as soon as it stands; the
    // match with the fewest characters between.
    var best: ?Score = null;
    for (text, 0..) |c, start| {
        if (!same(c, typed[0])) continue;
        var next: usize = 1;
        var end = start;
        for (text[start + 1 ..], start + 1..) |d, i| {
            if (next == typed.len) break;
            if (same(d, typed[next])) {
                next += 1;
                end = i;
            }
        }
        // From a later start the rest stands in no more of the text.
        if (next < typed.len) break;
        const gaps = end + 1 - start - typed.len;
        const found: Score = .{ .tier = .apart, .gaps = @intCast(gaps), .start = @intCast(start) };
        if (best == null or found.closer(best.?)) best = found;
    }
    return best;
}

/// The closer of two scores, either of which may be none.
pub fn closer(x: ?Score, y: ?Score) ?Score {
    const one = x orelse return y;
    const other = y orelse return one;
    return if (other.closer(one)) other else one;
}

/// Items of type `T`, each added with how close it is to what was typed, which `closest` lists.
pub fn Ranked(comptime T: type) type {
    return struct {
        rows: std.ArrayList(Row) = .empty,

        const Self = @This();
        const Row = struct { score: Score, item: T };

        pub fn add(r: *Self, a: Allocator, close: Score, item: T) Allocator.Error!void {
            try r.rows.append(a, .{ .score = close, .item = item });
        }

        /// The items, the closest first, those as close as each other in the order they were added,
        /// `most` of them at most where it is given.
        pub fn closest(r: *Self, a: Allocator, most: ?usize) Allocator.Error![]T {
            // Stable: those as close as each other stay in the order they were added.
            std.mem.sort(Row, r.rows.items, {}, before);
            const out = try a.alloc(T, @min(r.rows.items.len, most orelse r.rows.items.len));
            for (out, r.rows.items[0..out.len]) |*item, row| item.* = row.item;
            return out;
        }

        fn before(_: void, x: Row, y: Row) bool {
            return x.score.closer(y.score);
        }
    };
}

fn same(x: u8, y: u8) bool {
    return std.ascii.toLower(x) == std.ascii.toLower(y);
}

/// Whether a word starts at `at` of `text`: at its start, or after a character that is no letter
/// or digit.
fn wordStarts(text: []const u8, at: usize) bool {
    return at == 0 or !std.ascii.isAlphanumeric(text[at - 1]);
}

test "a match is closer as the text starts with it, holds it at a word, holds it, or holds it apart" {
    const expectEqual = std.testing.expectEqual;
    try expectEqual(Score{ .tier = .prefix }, score("Rows nest", "").?);
    try expectEqual(Score{ .tier = .prefix }, score("Rows nest", "rOW").?);
    try expectEqual(Score{ .tier = .word, .start = 5 }, score("Rows nest", "nest").?);
    try expectEqual(Score{ .tier = .word, .start = 8 }, score("The sub-issue", "issue").?);
    try expectEqual(Score{ .tier = .within, .start = 2 }, score("Rows nest", "ws").?);
    // A word start later is closer than a place within a word earlier.
    try expectEqual(Score{ .tier = .word, .start = 9 }, score("Sparse a parse", "parse").?);
    // Apart: the fewest characters between, then the earliest.
    try expectEqual(Score{ .tier = .apart, .gaps = 4, .start = 0 }, score("Rows nest", "rn").?);
    try expectEqual(Score{ .tier = .apart, .gaps = 1, .start = 4 }, score("lib list", "ls").?);
    try expectEqual(null, score("Rows nest", "nr"));
    try expectEqual(null, score("Rows", "rowss"));
    const order = [_]Score{
        score("Rows", "ro").?,
        score("The rows", "ro").?,
        score("Arrows", "ro").?,
        score("Recover", "ro").?,
        score("Readme, old", "ro").?,
    };
    for (order[0 .. order.len - 1], order[1..]) |x, y| try std.testing.expect(x.closer(y));
}

test "items are listed the closest first, those as close in the order they were added" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var ranked: Ranked([]const u8) = .{};
    for ([_][]const u8{ "Arrows", "Rows", "Recover", "Robe", "Bread" }) |text|
        if (score(text, "ro")) |s| try ranked.add(a, s, text);
    const all = try ranked.closest(a, null);
    try std.testing.expectEqual(4, all.len);
    for (all, [_][]const u8{ "Rows", "Robe", "Arrows", "Recover" }) |x, y| try std.testing.expectEqualStrings(y, x);
    try std.testing.expectEqual(2, (try ranked.closest(a, 2)).len);
    try std.testing.expectEqual(null, closer(null, null));
    try std.testing.expectEqual(score("Rows", "ro"), closer(score("Arrows", "ro"), score("Rows", "ro")));
    try std.testing.expectEqual(score("Arrows", "ro"), closer(score("Arrows", "ro"), null));
}
