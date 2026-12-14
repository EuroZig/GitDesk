//! The words of the area Authors: how many authors the list shows, how many commits and issues
//! one has, and the words of the chart of their commits by week, its axes and its summary.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../../app.zig");
const M = core.M;
const must = uim.must;
const plural = @import("words.zig").plural;
const civil = @import("times.zig").civil;

/// How many authors the list shows of `all`: "No authors", "1 author", "12 authors", and while a
/// search narrows it "3 of 12 authors".
pub fn authorCount(a: Allocator, shown: usize, all: usize, searched: bool) []const u8 {
    if (all == 0) return M.texts.en.no_authors;
    if (!searched) return must(a.print("{d} {s}", .{ all, plural(all, "author", "authors") }));
    return must(a.print("{d} of {d} {s}", .{ shown, all, plural(all, "author", "authors") }));
}

/// What the list says while the search `text` finds no author: "No authors match “ada”".
pub fn noAuthorMatches(a: Allocator, text: []const u8) []const u8 {
    return must(a.print("No authors match \u{201c}{s}\u{201d}", .{text}));
}

/// How many commits: "No commits", "1 commit", "128 commits".
pub fn authorCommits(a: Allocator, count: usize) []const u8 {
    if (count == 0) return "No commits";
    return must(a.print("{d} {s}", .{ count, plural(count, "commit", "commits") }));
}

/// How many issues an author worked on: "No issues worked on", "1 issue worked on".
pub fn issuesWorkedOn(a: Allocator, count: usize) []const u8 {
    if (count == 0) return "No issues worked on";
    return must(a.print("{d} {s} worked on", .{ count, plural(count, "issue", "issues") }));
}

/// The day `days` after 1970-01-01: "2026-03-02".
pub fn day(a: Allocator, days: i64) []const u8 {
    const year, const month, const of_month = civil(days);
    return must(a.print("{d}-{d:0>2}-{d:0>2}", .{ year, @as(u32, @intCast(month)), @as(u32, @intCast(of_month)) }));
}

/// The month of the day `days` after 1970-01-01, as a number counted from year 0, which tells one
/// month from the next.
pub fn monthOf(days: i64) i64 {
    const year, const month, _ = civil(days);
    return year * 12 + month - 1;
}

/// The year of the day `days` after 1970-01-01.
pub fn yearOf(days: i64) i64 {
    const year, _, _ = civil(days);
    return year;
}

/// What the axis of time says at a week: its month, "2026-03", or its year, "2026".
pub fn tick(a: Allocator, days: i64, years: bool) []const u8 {
    const year, const month, _ = civil(days);
    if (years) return must(a.print("{d}", .{year}));
    return must(a.print("{d}-{d:0>2}", .{ year, @as(u32, @intCast(month)) }));
}

/// What a bar of the chart says when pointed at: "Week of 2026-03-02: 4 commits".
pub fn weekHelp(a: Allocator, monday: i64, commits: u32) []const u8 {
    return must(a.print("Week of {s}: {s}", .{ day(a, monday), authorCommits(a, commits) }));
}

/// What the chart of an author's commits by week shows, in a sentence: "4 commits in the week of
/// 2026-03-02"; "128 commits in 23 weeks, from 2025-03-03 to 2026-12-07", the weeks that have one.
pub fn chartSummary(a: Allocator, total: usize, active: usize, first: i64, last: i64) []const u8 {
    if (first == last) return must(a.print("{s} in the week of {s}", .{ authorCommits(a, total), day(a, first) }));
    return must(a.print("{s} in {d} {s}, from {s} to {s}", .{
        authorCommits(a, total), active, plural(active, "week", "weeks"), day(a, first), day(a, last),
    }));
}
