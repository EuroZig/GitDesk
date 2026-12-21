//! The words of times and of who wrote a commit: a date in the author's zone,
//! how long ago something was, a row's byline, when the repository was last
//! fetched, and an author's initials. Their words in each language are in `src/words/en/times.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../../app.zig");
const t = core.t;
const must = uim.must;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const count = words.count;
const Language = t.Language;
const dotted = @import("words.zig").dotted;

/// When `author` wrote a commit, in their time zone: "2026-11-17 14:03", with the zone after it
/// if `zone`: "2026-11-17 14:03 +0100".
pub fn date(a: Allocator, author: t.Author, zone: bool) []const u8 {
    const shown = clock(a, author.time, minutes(author.offset));
    if (!zone) return shown;
    const east = author.offset >= 0;
    const offset: u16 = @abs(author.offset);
    return must(a.print("{s} {s}{d:0>2}{d:0>2}", .{ shown, if (east) "+" else "-", offset / 60, offset % 60 }));
}

/// The seconds of an offset of `offset` minutes, as git keeps a time zone.
fn minutes(offset: i16) i64 {
    return @as(i64, offset) * std.time.s_per_min;
}

/// The date and the time of day a clock `offset` seconds ahead of UTC shows at the time `at`, in
/// seconds since 1970-01-01 00:00 UTC: "2026-11-17 14:03". Any offset is worded; the far ends of
/// `at` and `offset` saturate.
pub fn clock(a: Allocator, at: i64, offset: i64) []const u8 {
    const there = at +| offset;
    const day_seconds = std.time.s_per_day;
    const seconds: u32 = @intCast(@mod(there, day_seconds));
    const shown = day(a, @divFloor(there, day_seconds));
    return must(a.print("{s} {d:0>2}:{d:0>2}", .{ shown, seconds / 3600, seconds % 3600 / 60 }));
}

/// The day `days` after 1970-01-01: "2026-03-02".
pub fn day(a: Allocator, days: i64) []const u8 {
    const year, const month, const of_month = civil(days);
    return must(a.print("{d}-{d:0>2}-{d:0>2}", .{ year, @as(u32, @intCast(month)), @as(u32, @intCast(of_month)) }));
}

/// The day the time `at`, in milliseconds since 1970-01-01 00:00 UTC, falls on in a time zone
/// `utc_offset` seconds ahead of UTC, counted from 1970-01-01.
pub fn daysAt(at: i64, utc_offset: i32) i64 {
    return @divFloor(@divFloor(at, std.time.ms_per_s) +| utc_offset, std.time.s_per_day);
}

/// The year, month and day of the day `days` after 1970-01-01, in the proleptic Gregorian
/// calendar (Howard Hinnant's `civil_from_days`). `std.time.epoch` counts unsigned seconds from
/// 1970 in a year of 16 bits, and a date in the author's zone can fall before 1970.
pub fn civil(days: i64) struct { i64, i64, i64 } {
    const z = days + 719468;
    const era = @divFloor(z, 146097);
    const of_era = z - era * 146097;
    const year_of_era = @divFloor(of_era - @divFloor(of_era, 1460) + @divFloor(of_era, 36524) -
        @divFloor(of_era, 146096), 365);
    const of_year = of_era - (365 * year_of_era + @divFloor(year_of_era, 4) - @divFloor(year_of_era, 100));
    const shifted = @divFloor(5 * of_year + 2, 153); // March is 0
    const of_month = of_year - @divFloor(153 * shifted + 2, 5) + 1;
    const month = if (shifted < 10) shifted + 3 else shifted - 9;
    const year = year_of_era + era * 400;
    return .{ if (month <= 2) year + 1 else year, month, of_month };
}

/// How long before a time `now` something was, as a time is worded by it
/// (docs/adr/index.md#0152): the whole minutes, hours or
/// days counted down, under a minute or after `now` none, and from seven days on no count.
const Age = union(enum) {
    justNow,
    minutes: u32,
    hours: u32,
    days: u32,
    /// Seven days or more: the date says it.
    dated,

    /// The age of the time `at`, in seconds since 1970-01-01 00:00 UTC as git keeps it, at the
    /// time `now` the model has, in milliseconds since then: a time after it is the present.
    fn of(at: i64, now: i64) Age {
        const ms_per_min = std.time.ms_per_min;
        const past = now -| (at *| std.time.ms_per_s);
        if (past < ms_per_min) return .justNow;
        if (past < std.time.ms_per_hour) return .{ .minutes = @intCast(@divFloor(past, ms_per_min)) };
        if (past < std.time.ms_per_day) return .{ .hours = @intCast(@divFloor(past, std.time.ms_per_hour)) };
        if (past < std.time.ms_per_week) return .{ .days = @intCast(@divFloor(past, std.time.ms_per_day)) };
        return .dated;
    }
};

/// The texts that say how long ago a time was, in sentences of their own: under a minute, and by
/// the whole minutes, hours or days.
const Ages = struct {
    just_now: words.PlainId,
    minutes: words.Id,
    hours: words.Id,
    days: words.Id,
};

/// What the times of the view models are worded against: their language, the time `now`, in
/// milliseconds since 1970-01-01 00:00 UTC, the person's time zone, `utc_offset` seconds ahead of
/// UTC, and whether a time is said by its date and time, as the settings' Prefer absolute dates
/// over relative has it, rather than by how long ago it was (docs/decisions.md).
pub const Clock = struct {
    language: Language,
    now: i64,
    utc_offset: i32 = 0,
    absolute: bool = false,
};

/// How long before the clock's time the time `at` was, in the sentences `ages`: "just now",
/// "1 minute ago", "3 hours ago", "6 days ago"; null from seven days on, and of a clock whose
/// dates are absolute, where a date says it (docs/adr/index.md#0158).
fn ago(a: Allocator, c: Clock, comptime ages: Ages, at: i64) ?[]const u8 {
    if (c.absolute) return null;
    return switch (Age.of(at, c.now)) {
        .justNow => plain(c.language, ages.just_now),
        .minutes => |n| say(a, c.language, ages.minutes, .{ .count = count(n) }),
        .hours => |n| say(a, c.language, ages.hours, .{ .count = count(n) }),
        .days => |n| say(a, c.language, ages.days, .{ .count = count(n) }),
        .dated => null,
    };
}

/// When `author` wrote a commit, an issue or a comment, by the clock `c`: how long ago, and from
/// seven days on, or where dates are absolute, the date in their time zone: "3 hours ago",
/// "2026-11-17 14:03".
pub fn when(a: Allocator, c: Clock, author: t.Author) []const u8 {
    return whenAt(a, c, author.time, minutes(author.offset));
}

/// When something happened at the time `at`, in seconds since 1970-01-01 00:00 UTC, by the clock
/// `c`, as `when` words it: from seven days on, or where dates are absolute, the date in the time
/// zone `offset` seconds ahead of UTC.
pub fn whenAt(a: Allocator, c: Clock, at: i64, offset: i64) []const u8 {
    const ages: Ages = .{ .just_now = .just_now, .minutes = .minutes_ago, .hours = .hours_ago, .days = .days_ago };
    return ago(a, c, ages, at) orelse clock(a, at, offset);
}

/// Who wrote a commit and when, as a row of the history says it by the clock `c`:
/// "Ada Lovelace · 3 hours ago", "Ada Lovelace · 2026-11-17 14:03".
pub fn byline(a: Allocator, c: Clock, author: t.Author) []const u8 {
    return dotted(a, author.name, when(a, c, author));
}

/// The year of the time `at`, in milliseconds since 1970-01-01 00:00 UTC, in a time zone
/// `utc_offset` seconds ahead of UTC: the year a new repository's license names
/// (docs/adr/0272-the-shell-passes-the-time-and-a-new-license-names-this-year.md).
pub fn yearOf(at: i64, utc_offset: i32) i64 {
    const shown, _, _ = civil(daysAt(at, utc_offset));
    return shown;
}

/// When the repository was last fetched, as the remote's button says it by the clock `c`: "Last
/// fetched 5 minutes ago", from seven days on, or where dates are absolute, the date in the
/// person's time zone: "Last fetched 2026-11-10 15:03"; "Never fetched" for `fetched` null.
/// `fetched` is in seconds since 1970-01-01 00:00 UTC.
pub fn lastFetched(a: Allocator, c: Clock, fetched: ?i64) []const u8 {
    const at = fetched orelse return plain(c.language, .never_fetched);
    const ages: Ages = .{
        .just_now = .fetched_just_now,
        .minutes = .fetched_minutes_ago,
        .hours = .fetched_hours_ago,
        .days = .fetched_days_ago,
    };
    return ago(a, c, ages, at) orelse say(a, c.language, .fetched_at, .{ .at = clock(a, at, c.utc_offset) });
}

/// When the tip of a branch was committed, as a row of the review of the branches says it by the
/// clock `c`, as `lastFetched` words its time: "Last commit 3 days ago", "Last commit 2026-03-10
/// 15:03". `committed` is in seconds since 1970-01-01 00:00 UTC.
pub fn tipCommitted(a: Allocator, c: Clock, committed: i64) []const u8 {
    const ages: Ages = .{
        .just_now = .committed_just_now,
        .minutes = .committed_minutes_ago,
        .hours = .committed_hours_ago,
        .days = .committed_days_ago,
    };
    const at = clock(a, committed, c.utc_offset);
    return ago(a, c, ages, committed) orelse say(a, c.language, .committed_at, .{ .at = at });
}

/// The initials of a name, for an avatar: the first letter of its first word and of its last,
/// in capitals: "AL" of "Ada Lovelace", "G" of "grace". A letter outside ASCII is kept as it is.
/// Null for a name without a word.
pub fn initials(a: Allocator, name: []const u8) ?[]const u8 {
    var parts = std.mem.tokenizeAny(u8, name, &std.ascii.whitespace);
    const first = parts.next() orelse return null;
    var last = first;
    while (parts.next()) |word| last = word;
    var out: std.ArrayList(u8) = .empty;
    must(out.appendSlice(a, initial(first)));
    if (last.ptr != first.ptr) must(out.appendSlice(a, initial(last)));
    for (out.items) |*c| c.* = std.ascii.toUpper(c.*);
    return out.items;
}

/// The first character of `word`, whole: the bytes of its first code point.
fn initial(word: []const u8) []const u8 {
    const len = std.unicode.utf8ByteSequenceLength(word[0]) catch 1;
    return word[0..@min(len, word.len)];
}

test "a date is the author's, in their time zone" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    // 2026-11-17 13:03 UTC, written at +0100.
    const ada: t.Author = .{ .name = "Ada Lovelace", .email = "ada@example.com", .time = 1794920580, .offset = 60 };
    try expectEqualStrings("2026-11-17 14:03", date(a, ada, false));
    try expectEqualStrings("2026-11-17 14:03 +0100", date(a, ada, true));
    // A row says the date from seven days on.
    const week_later: Clock = .{ .language = .english, .now = (ada.time + std.time.s_per_week) * std.time.ms_per_s };
    try expectEqualStrings("Ada Lovelace \u{00b7} 2026-11-17 14:03", byline(a, week_later, ada));
    const three_hours = (ada.time + 3 * std.time.s_per_hour) * std.time.ms_per_s;
    const hours_later: Clock = .{ .language = .english, .now = three_hours };
    try expectEqualStrings("Ada Lovelace \u{00b7} 3 hours ago", byline(a, hours_later, ada));
    const west: t.Author = .{ .name = "B", .email = "b@x", .time = 1794920580, .offset = -330 };
    try expectEqualStrings("2026-11-17 07:33 -0530", date(a, west, true));
    try expectEqualStrings("1969-12-31 23:59", date(a, .{ .name = "", .email = "", .time = -5 }, false));
    try expectEqualStrings("2000-02-29 00:00", date(a, .{ .name = "", .email = "", .time = 951782400 }, false));
}

test "a time is worded by how long ago it was, counted down, and from seven days on by its date" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    // 2026-11-17 13:03 UTC, written at +0100; `now` is in milliseconds.
    const at: i64 = 1794920580;
    const now = struct {
        fn after(seconds: i64) i64 {
            return (at + seconds) * std.time.ms_per_s;
        }
    }.after;
    // An English clock at `ms`, `zone` seconds ahead of UTC.
    const in = struct {
        fn english(ms: i64, zone: i32) Clock {
            return .{ .language = .english, .now = ms, .utc_offset = zone };
        }
    }.english;
    const ada: t.Author = .{ .name = "Ada", .email = "ada@example.com", .time = at, .offset = 60 };
    const cases = [_]struct { i64, []const u8 }{
        .{ 0, "just now" },
        .{ 59, "just now" },
        .{ 60, "1 minute ago" },
        .{ 119, "1 minute ago" },
        .{ 59 * 60, "59 minutes ago" },
        .{ 59 * 60 + 59, "59 minutes ago" },
        .{ 3600, "1 hour ago" },
        .{ 2 * 3600, "2 hours ago" },
        .{ 23 * 3600, "23 hours ago" },
        .{ 24 * 3600 - 1, "23 hours ago" },
        .{ 24 * 3600, "1 day ago" },
        .{ 2 * 24 * 3600, "2 days ago" },
        .{ 6 * 24 * 3600, "6 days ago" },
        .{ 7 * 24 * 3600 - 1, "6 days ago" },
        .{ 7 * 24 * 3600, "2026-11-17 14:03" },
        .{ 400 * 24 * 3600, "2026-11-17 14:03" },
        // A time after now, as a clock set wrong has it.
        .{ -1, "just now" },
        .{ -3 * 24 * 3600, "just now" },
    };
    for (cases) |case| try expectEqualStrings(case[1], when(a, in(now(case[0]), 0), ada));
    // A millisecond under the minute is not yet one.
    try expectEqualStrings("just now", when(a, in(now(60) - 1, 0), ada));
    try std.testing.expectEqual(Age{ .minutes = 1 }, Age.of(at, now(60)));
    // Times far apart don't overflow.
    try std.testing.expectEqual(Age.dated, Age.of(std.math.minInt(i64), std.math.maxInt(i64)));
    try std.testing.expectEqual(Age.justNow, Age.of(std.math.maxInt(i64), std.math.minInt(i64)));

    try expectEqualStrings("Never fetched", lastFetched(a, in(now(0), 0), null));
    try expectEqualStrings("Last fetched just now", lastFetched(a, in(now(30), 3600), at));
    try expectEqualStrings("Last fetched 1 hour ago", lastFetched(a, in(now(3600), 3600), at));
    // From seven days on, the date in the person's zone, whatever the zone of the fetch.
    try expectEqualStrings("Last fetched 2026-11-17 13:03", lastFetched(a, in(now(7 * 24 * 3600), 0), at));
    try expectEqualStrings("Last fetched 2026-11-17 14:03", lastFetched(a, in(now(7 * 24 * 3600), 3600), at));
    try expectEqualStrings("Last commit 3 days ago", tipCommitted(a, in(now(3 * 24 * 3600), 3600), at));
    try expectEqualStrings("Last commit 2026-11-17 14:03", tipCommitted(a, in(now(200 * 24 * 3600), 3600), at));
    const west = lastFetched(a, in(now(7 * 24 * 3600), -330 * 60), at);
    try expectEqualStrings("Last fetched 2026-11-17 07:33", west);
    // An hour ahead of midnight UTC, it is the next day.
    const next_day = lastFetched(a, in(now(8 * 24 * 3600), 3600), at + 37620);
    try expectEqualStrings("Last fetched 2026-11-18 00:30", next_day);
    try expectEqualStrings("Last fetched 2 days ago", lastFetched(a, in(now(2 * 24 * 3600), 0), at));
    // The far ends don't overflow.
    _ = lastFetched(a, in(std.math.maxInt(i64), std.math.minInt(i32)), std.math.minInt(i64));
    _ = lastFetched(a, in(std.math.maxInt(i64), std.math.maxInt(i32)), std.math.minInt(i64));
}

test "where dates are absolute, every time is worded by its date and time" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    // 2026-11-17 13:03 UTC, written at +0100, and the clock three hours later, an hour ahead of UTC.
    const at: i64 = 1794920580;
    const ada: t.Author = .{ .name = "Ada", .email = "ada@example.com", .time = at, .offset = 60 };
    const later = (at + 3 * 3600) * std.time.ms_per_s;
    const c: Clock = .{ .language = .english, .now = later, .utc_offset = 3600, .absolute = true };
    try expectEqualStrings("2026-11-17 14:03", when(a, c, ada));
    try expectEqualStrings("Ada \u{00b7} 2026-11-17 14:03", byline(a, c, ada));
    try expectEqualStrings("Last fetched 2026-11-17 14:03", lastFetched(a, c, at));
    try expectEqualStrings("Last commit 2026-11-17 14:03", tipCommitted(a, c, at));
    // Just now too, and a repository never fetched says so still.
    const just_now: Clock = .{ .language = .english, .now = at * std.time.ms_per_s, .absolute = true };
    try expectEqualStrings("2026-11-17 14:03", when(a, just_now, ada));
    try expectEqualStrings("Never fetched", lastFetched(a, c, null));
}

test "a time is worded from its seconds and its offset, whatever the offset" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    // 2026-11-17 13:03 UTC.
    const at: i64 = 1794920580;
    try expectEqualStrings("2026-11-17 14:03", clock(a, at, 3600));
    try expectEqualStrings("2026-11-17 07:33", clock(a, at, -330 * 60));
    // An offset of seconds, as the shell may pass one, is kept whole.
    try expectEqualStrings("2026-11-17 13:03", clock(a, at, 59));
    const old: Clock = .{ .language = .english, .now = (at + std.time.s_per_week) * std.time.ms_per_s };
    try expectEqualStrings("2026-11-17 14:03", whenAt(a, old, at, 3600));
    try expectEqualStrings("3 hours ago", whenAt(a, .{ .language = .english, .now = (at + 3 * 3600) * 1000 }, at, 0));
    // The far ends of an offset are worded: some 68 years ahead of UTC, and behind it.
    try expectEqualStrings("2094-12-05 16:17", clock(a, at, std.math.maxInt(i32)));
    try expectEqualStrings("1958-10-30 09:48", clock(a, at, std.math.minInt(i32)));
    _ = whenAt(a, old, at, std.math.maxInt(i32));
    _ = whenAt(a, old, at, std.math.minInt(i32));
    _ = clock(a, std.math.maxInt(i64), std.math.maxInt(i64));
    _ = clock(a, std.math.minInt(i64), std.math.minInt(i64));
}

test "the year of a time is the year of its time zone" {
    const expectEqual = std.testing.expectEqual;
    // 2026-12-31 23:30 UTC.
    const new_year_eve: i64 = 1798759800 * std.time.ms_per_s;
    try expectEqual(2026, yearOf(new_year_eve, 0));
    // An hour ahead it is New Year already, and an hour behind still the old one.
    try expectEqual(2027, yearOf(new_year_eve, 3600));
    try expectEqual(2026, yearOf(new_year_eve, -3600));
    // 2027-01-01 00:30 UTC, and an hour behind it is New Year's Eve still.
    const new_year: i64 = new_year_eve + std.time.ms_per_hour;
    try expectEqual(2027, yearOf(new_year, 0));
    try expectEqual(2026, yearOf(new_year, -3600));
    // A millisecond before 1970 is in 1969, and the far ends don't overflow.
    try expectEqual(1969, yearOf(-1, 0));
    _ = yearOf(std.math.maxInt(i64), std.math.maxInt(i32));
    _ = yearOf(std.math.minInt(i64), std.math.minInt(i32));
}

test "the initials of an author are those of the first and the last word of the name" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    try expectEqualStrings("AL", initials(a, "Ada Lovelace").?);
    try expectEqualStrings("AL", initials(a, " ada  augusta lovelace ").?);
    try expectEqualStrings("G", initials(a, "grace").?);
    try expectEqualStrings("\u{00e9}B", initials(a, "\u{00e9}mile Borel").?);
    try std.testing.expectEqual(null, initials(a, "  "));
}
