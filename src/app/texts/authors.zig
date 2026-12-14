//! The words of the area Authors: how many authors the list shows, how many commits and issues
//! one has, and the words of the chart of their commits by week, its axes and its summary. Their
//! words in each language are in `src/words/en/authors.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../../app.zig");
const M = core.M;
const must = uim.must;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const count = words.count;
const Language = core.t.Language;
const civil = @import("times.zig").civil;

/// How many authors the list shows of `all`: "No authors", "1 author", "12 authors", and while a
/// search narrows it "3 of 12 authors".
pub fn authorCount(a: Allocator, language: Language, shown: usize, all: usize, searched: bool) []const u8 {
    if (all == 0) return M.texts.of(language).no_authors;
    if (!searched) return say(a, language, .author_count, .{ .count = count(all) });
    return say(a, language, .authors_shown, .{ .shown = count(shown), .count = count(all) });
}

/// What the list says while the search `text` finds no author: "No authors match “ada”".
pub fn noAuthorMatches(a: Allocator, language: Language, text: []const u8) []const u8 {
    return say(a, language, .no_author_matches, .{ .text = text });
}

/// How many commits: "No commits", "1 commit", "128 commits".
pub fn authorCommits(a: Allocator, language: Language, commits: usize) []const u8 {
    if (commits == 0) return plain(language, .no_commits);
    return say(a, language, .commit_count, .{ .count = count(commits) });
}

/// How many issues an author worked on: "No issues worked on", "1 issue worked on".
pub fn issuesWorkedOn(a: Allocator, language: Language, issues: usize) []const u8 {
    if (issues == 0) return plain(language, .no_issues_worked_on);
    return say(a, language, .issues_worked_on, .{ .count = count(issues) });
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
pub fn weekHelp(a: Allocator, language: Language, monday: i64, commits: u32) []const u8 {
    return say(a, language, .week_help, .{ .day = day(a, monday), .commits = authorCommits(a, language, commits) });
}

/// What the chart of an author's commits by week shows, in a sentence: "4 commits in the week of
/// 2026-03-02"; "128 commits in 23 weeks, from 2025-03-03 to 2026-12-07", the `active` weeks that
/// have one, two or more as the first and the last differ.
pub fn chartSummary(
    a: Allocator,
    language: Language,
    total: usize,
    active: usize,
    first: i64,
    last: i64,
) []const u8 {
    if (first == last) return say(a, language, .chart_one_week, .{ .count = count(total), .day = day(a, first) });
    return say(a, language, .chart_weeks, .{
        .count = count(total),
        .weeks = count(active),
        .first = day(a, first),
        .last = day(a, last),
    });
}
