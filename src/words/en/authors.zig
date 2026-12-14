//! The words of the area Authors in English: how many authors the list shows, how many commits and
//! issues one has, and the words of the chart of their commits by week
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;

/// How many authors the list shows, and while a search narrows it, how many of them.
author_count: Plural,
authors_shown: Plural,
/// What the list says while the search `text` finds no author.
no_author_matches: []const u8,

/// How many commits an author has: none, or their count.
no_commits: []const u8,
commit_count: Plural,
/// How many issues an author worked on: none, or their count.
no_issues_worked_on: []const u8,
issues_worked_on: Plural,

/// What a bar of the chart says when pointed at: its week, by its Monday, and its commits, as
/// `commit_count` or `no_commits` says them.
week_help: []const u8,
/// What the chart shows, in a sentence: the commits of one week, by its Monday, or of the weeks
/// that have one, from the first to the last.
chart_one_week: Plural,
chart_weeks: Plural,

pub const en: @This() = .{
    .author_count = .{ .one = "{[count]d} author", .other = "{[count]d} authors" },
    .authors_shown = .{ .one = "{[shown]d} of {[count]d} author", .other = "{[shown]d} of {[count]d} authors" },
    .no_author_matches = "No authors match \u{201c}{[text]s}\u{201d}",

    .no_commits = "No commits",
    .commit_count = .{ .one = "{[count]d} commit", .other = "{[count]d} commits" },
    .no_issues_worked_on = "No issues worked on",
    .issues_worked_on = .{ .one = "{[count]d} issue worked on", .other = "{[count]d} issues worked on" },

    .week_help = "Week of {[day]s}: {[commits]s}",
    .chart_one_week = .{
        .one = "{[count]d} commit in the week of {[day]s}",
        .other = "{[count]d} commits in the week of {[day]s}",
    },
    .chart_weeks = .{
        .one = "{[count]d} commit in {[weeks]d} weeks, from {[first]s} to {[last]s}",
        .other = "{[count]d} commits in {[weeks]d} weeks, from {[first]s} to {[last]s}",
    },
};
