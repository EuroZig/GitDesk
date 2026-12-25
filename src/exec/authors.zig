//! The authors of a repository: who wrote the commits of every branch, its own and those of its
//! remotes, as git's mailmap joins them, and the commits of one counted by week
//! (docs/architecture-executors.md). Both read in the working tree their run is in.
//!
//! The list is `git shortlog`, which applies the mailmap and counts in git: its output has a line
//! for each name and address, however long the history. The weeks are the dates of one author's
//! commits alone, which `git log --use-mailmap --author` finds by the address the mailmap gives.

const std = @import("std");
const Allocator = std.mem.Allocator;
const gitdesk = @import("gitdesk_machine");
const git = @import("git.zig");
const history = @import("history.zig");
const t = gitdesk.types;
const Run = git.Run;

/// The commits both read: those of every branch, the remotes' among them. No tag, no stash and no
/// other ref, such as the issues' under `refs/issues/`, is a branch.
const branches = [_][]const u8{ "--branches", "--remotes" };

/// The names and addresses of the authors of every branch's commits, as the mailmap gives them,
/// each with its commits, one line each: `<count>\t<name> <<email>>`. With no branch, shortlog
/// reads the log from its input, which is empty.
const list_args = [_][]const u8{ "shortlog", "--summary", "--email" } ++ branches;

/// The authors of the commits of every branch (`t.Authors`).
pub fn read(r: *Run) git.Error!t.Authors {
    return .{ .authors = try parseShortlog(r.arena, try r.out(&list_args)) };
}

/// The commits of every branch whose author, as the mailmap gives them, has the address `email`,
/// whatever the case of its letters, as `read` joins the addresses, counted by week; and those of
/// `fixed_by` that name a commit of theirs.
pub fn weeks(r: *Run, request: t.AuthorWeeksRequest) git.Error!t.AuthorWeeks {
    const counted = try parseWeeks(r.arena, try r.out(try weeksArgs(r.arena, request.email)));
    return .{ .weeks = counted, .fixedBy = try fixes(r, request.email, request.fixedBy) };
}

/// Those of `named`, each a sha or a part of one as an issue's `Fixed-By` has it, that name a
/// commit whose author, as the mailmap gives them, has the address `email`, whatever the case of
/// its letters. One that is no sha, or names no commit, names none of theirs.
fn fixes(r: *Run, email: []const u8, named: []const []const u8) git.Error![]const []const u8 {
    const shas = try shaLike(r.arena, named);
    if (shas.len == 0) return &.{};
    const out = try r.out(try fixesArgs(r.arena, shas));
    return parseFixes(r.arena, out, email, shas);
}

/// Those of `named` that git can take as a sha or a part of one (`history.isShaLike`): anything
/// else, which git would read as a ref or an option, is left out.
fn shaLike(a: Allocator, named: []const []const u8) Allocator.Error![]const []const u8 {
    var out: std.ArrayList([]const u8) = .empty;
    for (named) |text| if (history.isShaLike(text)) try out.append(a, text);
    return out.items;
}

/// The arguments that list, for each of `shas` that names a commit, its sha and its author's
/// address as the mailmap gives it, one a line, `<sha>\t<email>`; a part of a sha that names no
/// commit, or more than one, is skipped.
fn fixesArgs(a: Allocator, shas: []const []const u8) Allocator.Error![]const []const u8 {
    const head = [_][]const u8{
        "log",        "--no-walk=unsorted", "--ignore-missing",    "--use-mailmap",
        "--no-color", "--format=%H%x09%aE", "--no-show-signature",
    };
    const args = try a.alloc([]const u8, head.len + shas.len + 1);
    @memcpy(args[0..head.len], &head);
    @memcpy(args[head.len..][0..shas.len], shas);
    args[args.len - 1] = "--";
    return args;
}

/// Reads the output of `fixesArgs`: those of `shas` that a line of a commit by `email`, whatever
/// the case of its letters, starts with, in their order.
fn parseFixes(
    a: Allocator,
    text: []const u8,
    email: []const u8,
    shas: []const []const u8,
) Allocator.Error![]const []const u8 {
    var theirs: std.ArrayList([]const u8) = .empty;
    var it = std.mem.tokenizeAny(u8, text, "\r\n");
    while (it.next()) |line| {
        const tab = std.mem.findScalar(u8, line, '\t') orelse continue;
        if (std.ascii.eqlIgnoreCase(line[tab + 1 ..], email)) try theirs.append(a, line[0..tab]);
    }
    var out: std.ArrayList([]const u8) = .empty;
    for (shas) |named| for (theirs.items) |sha| {
        if (std.ascii.startsWithIgnoreCase(sha, named)) {
            try out.append(a, named);
            break;
        }
    };
    return out.items;
}

/// The arguments that list the raw dates of the commits of every branch whose author, as the
/// mailmap gives them, has the address `email`, whatever the case of its letters, one a line.
/// `--author` matches the line `Name <email> time zone`: the address in its angle brackets, as a
/// fixed string, is matched whole, and no part of a longer one, nor of a name.
fn weeksArgs(a: Allocator, email: []const u8) Allocator.Error![]const []const u8 {
    const args = [_][]const u8{
        "log",                  "--use-mailmap",   try a.print("--author=<{s}>", .{email}),
        "--regexp-ignore-case", "--fixed-strings", "--format=%ad",
        "--date=raw",           "--no-color",      "--no-show-signature",
    } ++ branches;
    return a.dupe([]const u8, &args);
}

/// Reads the output of `list_args`: each address once, whatever the case of its letters, with the
/// commits of each of its lines, the name of the most of them, and the address so written of the
/// most; the most commits first, and of as many those by address. A line that is none is skipped.
fn parseShortlog(a: Allocator, text: []const u8) Allocator.Error![]const t.AuthorCount {
    var lines: std.ArrayList(t.AuthorCount) = .empty;
    var it = std.mem.tokenizeAny(u8, text, "\r\n");
    while (it.next()) |line| try lines.append(a, lineOf(line) orelse continue);
    // Stable: lines of one address keep the order shortlog gave them, which settles a tie.
    std.mem.sort(t.AuthorCount, lines.items, {}, byAddress);
    var authors: std.ArrayList(t.AuthorCount) = .empty;
    var start: usize = 0;
    while (start < lines.items.len) {
        var end = start + 1;
        while (end < lines.items.len and std.ascii.eqlIgnoreCase(lines.items[start].email, lines.items[end].email))
            end += 1;
        try authors.append(a, joined(lines.items[start..end]));
        start = end;
    }
    std.mem.sort(t.AuthorCount, authors.items, {}, byCommits);
    return authors.items;
}

/// A line of shortlog's output, `<count>\t<name> <<email>>`; null for one that is not.
fn lineOf(line: []const u8) ?t.AuthorCount {
    const tab = std.mem.findScalar(u8, line, '\t') orelse return null;
    const commits = std.fmt.parseInt(u32, std.mem.trim(u8, line[0..tab], " "), 10) catch return null;
    const who = line[tab + 1 ..];
    if (who.len == 0 or who[who.len - 1] != '>') return null;
    const open = std.mem.findScalarLast(u8, who, '<') orelse return null;
    const email = who[open + 1 .. who.len - 1];
    if (email.len == 0) return null;
    return .{ .name = std.mem.trimEnd(u8, who[0..open], " "), .email = email, .commits = commits };
}

/// One author of the lines of one address: their commits summed, the name and the address as
/// written of the most of them, the first of as many.
fn joined(group: []const t.AuthorCount) t.AuthorCount {
    var author: t.AuthorCount = .{ .name = group[0].name, .email = group[0].email, .commits = 0 };
    var name_most: u32 = 0;
    var email_most: u32 = 0;
    for (group) |line| {
        author.commits += line.commits;
        var by_name: u32 = 0;
        var by_email: u32 = 0;
        for (group) |other| {
            if (std.mem.eql(u8, other.name, line.name)) by_name += other.commits;
            if (std.mem.eql(u8, other.email, line.email)) by_email += other.commits;
        }
        if (by_name > name_most) {
            name_most = by_name;
            author.name = line.name;
        }
        if (by_email > email_most) {
            email_most = by_email;
            author.email = line.email;
        }
    }
    return author;
}

fn byAddress(_: void, a: t.AuthorCount, b: t.AuthorCount) bool {
    return std.ascii.lessThanIgnoreCase(a.email, b.email);
}

fn byCommits(_: void, a: t.AuthorCount, b: t.AuthorCount) bool {
    if (a.commits != b.commits) return a.commits > b.commits;
    return byAddress({}, a, b);
}

/// Reads the output of `weeksArgs`: the raw date of a commit a line, `<seconds> <zone>`, counted
/// by the week of the day its author wrote it on in their time zone, the oldest week first. A line
/// that holds no raw date is skipped, and so is one whose day in its zone is outside the calendar's
/// years (`first_day`, `last_day`): git takes a date as far as what an `i64` holds, and the chart
/// draws a bar for every week between its first and its last.
fn parseWeeks(a: Allocator, text: []const u8) Allocator.Error![]const t.WeekCount {
    var counts: std.AutoArrayHashMapUnmanaged(i64, u32) = .empty;
    var it = std.mem.tokenizeAny(u8, text, "\r\n");
    while (it.next()) |line| {
        const at = history.authorOf("", "", line) orelse continue;
        const monday = mondayOf(at.time, at.offset) orelse continue;
        const entry = try counts.getOrPut(a, monday);
        entry.value_ptr.* = if (entry.found_existing) entry.value_ptr.* + 1 else 1;
    }
    const out = try a.alloc(t.WeekCount, counts.count());
    for (out, counts.keys(), counts.values()) |*week, monday, commits|
        week.* = .{ .monday = monday, .commits = commits };
    std.mem.sort(t.WeekCount, out, {}, byMonday);
    return out;
}

/// The Monday of the week of the time `time` in the time zone `offset` minutes east of UTC, in
/// days since 1970-01-01, which was a Thursday; null where the day in that zone is outside the
/// calendar's years, and where the time in it is past what an `i64` holds.
fn mondayOf(time: i64, offset: i16) ?i64 {
    const local = std.math.add(i64, time, @as(i64, offset) * 60) catch return null;
    const day = @divFloor(local, std.time.s_per_day);
    if (day < first_day or day > last_day) return null;
    return day - @mod(day + 3, 7);
}

/// The first day of the calendar's years, Monday, 0001-01-01, and the last, 9999-12-31, in days
/// since 1970-01-01: the years of four digits.
const first_day: i64 = -719162;
const last_day: i64 = 2932896;

fn byMonday(_: void, a: t.WeekCount, b: t.WeekCount) bool {
    return a.monday < b.monday;
}

// ---- tests ----

const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

test "an author is an address, whatever the case of its letters, with the name of the most commits" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const text = "     2\tAnn B <ann@new.example>\n" ++
        "     1\tAnn Better <ann@new.example>\n" ++
        "     1\tBob <bob@x.example>\n" ++
        "     2\tbob <BOB@x.example>\n" ++
        "     3\tCy <cy@x.example>\n" ++
        "   12\t <nameless@x.example>\n" ++
        "not a line\n" ++
        "     1\tNo Address <>\n";
    const authors = try parseShortlog(arena.allocator(), text);
    try expectEqual(4, authors.len);
    try expectEqualStrings("nameless@x.example", authors[0].email);
    try expectEqualStrings("", authors[0].name);
    try expectEqual(12, authors[0].commits);
    // Three commits each: by address after that.
    try expectEqualStrings("Ann B", authors[1].name);
    try expectEqualStrings("ann@new.example", authors[1].email);
    try expectEqual(3, authors[1].commits);
    try expectEqualStrings("bob", authors[2].name);
    try expectEqualStrings("BOB@x.example", authors[2].email);
    try expectEqual(3, authors[2].commits);
    try expectEqualStrings("Cy", authors[3].name);
}

test "a tie of names is the one shortlog lists first" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const authors = try parseShortlog(arena.allocator(), "     1\tAda <a@x>\n     1\tAda L <a@x>\n");
    try expectEqual(1, authors.len);
    try expectEqualStrings("Ada", authors[0].name);
    try expectEqual(2, authors[0].commits);
    try expectEqual(0, (try parseShortlog(arena.allocator(), "")).len);
}

test "a commit is of the week of its author's day, which starts on a Monday" {
    // 1970-01-01 was a Thursday: its week starts on Monday, 1969-12-29.
    try expectEqual(-3, mondayOf(0, 0).?);
    // Monday, 1970-01-05, 00:00 UTC, and a minute before it.
    try expectEqual(4, mondayOf(4 * std.time.s_per_day, 0).?);
    try expectEqual(-3, mondayOf(4 * std.time.s_per_day - 60, 0).?);
    // Sunday 23:30 UTC is Monday 01:30 an hour and more east of it.
    try expectEqual(4, mondayOf(4 * std.time.s_per_day - 30 * 60, 120).?);
    try expectEqual(-10, mondayOf(-4 * std.time.s_per_day, 0).?);
    // The first day of the calendar's years, a Monday, and the last, a Friday, at their first and
    // last second; the second before the one and after the other.
    const first = first_day * std.time.s_per_day;
    const after_last = (last_day + 1) * std.time.s_per_day;
    try expectEqual(first_day, mondayOf(first, 0).?);
    try expectEqual(null, mondayOf(first - 1, 0));
    try expectEqual(first_day, mondayOf(first - 1, 1).?);
    try expectEqual(last_day - 4, mondayOf(after_last - 1, 0).?);
    try expectEqual(null, mondayOf(after_last, 0));
    try expectEqual(last_day - 4, mondayOf(after_last, -1).?);
    // The last second an `i64` holds, in UTC and an hour east of it; the first, an hour west.
    try expectEqual(null, mondayOf(std.math.maxInt(i64), 0));
    try expectEqual(null, mondayOf(std.math.maxInt(i64), 60));
    try expectEqual(null, mondayOf(std.math.minInt(i64), -60));
}

test "the dates of commits are counted by week, the oldest first" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    // 1701000000 is Sunday, 2023-11-26, 12:00 UTC: Monday, 2023-11-27, 00:00 at +1200.
    const text = "1701000000 +1200\n1701000000 +0000\n1700000000 -0500\n\nnot a date\n1700100000 +0100\n";
    const counted = try parseWeeks(arena.allocator(), text);
    try expectEqual(3, counted.len);
    try expectEqual(mondayOf(1700000000, -300).?, counted[0].monday);
    try expectEqual(2, counted[0].commits);
    try expectEqual(mondayOf(1701000000, 0).?, counted[1].monday);
    try expectEqual(1, counted[1].commits);
    try expectEqual(counted[1].monday + 7, counted[2].monday);
    try expect(counted[0].monday < counted[1].monday);
}

test "a date outside the calendar's years is left out, and the weeks are those of the rest" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    // A commit of the first passes `git fsck`, and `git log --date=raw` prints its date; the next
    // two are past what a number holds in their zones; then the first second of the year 10000 and
    // the last of the year 0.
    const text = "9223372036854775806 +0000\n9223372036854775806 +0100\n-9223372036854775807 -0100\n" ++
        "253402300800 +0000\n-62135596801 +0000\n1700000000 +0000\n1701000000 +0000\n";
    const counted = try parseWeeks(arena.allocator(), text);
    // Two weeks of 2023, and none for each week between them and the far dates.
    try expectEqual(2, counted.len);
    try expectEqual(t.WeekCount{ .monday = mondayOf(1700000000, 0).?, .commits = 1 }, counted[0]);
    try expectEqual(t.WeekCount{ .monday = mondayOf(1701000000, 0).?, .commits = 1 }, counted[1]);
}
