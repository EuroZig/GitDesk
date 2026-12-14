//! The area Authors: the people who wrote the commits of every branch or worked on an issue, each
//! an e-mail address, as the list shows them, and the page of the one selected with their commits
//! by week as a chart draws them (docs/decisions.md).

const models = @import("models.zig");
const Language = @import("settings.zig").Language;
const words = @import("../words.zig");

/// The area Authors: every author, the most commits first, narrowed by the search, and the page of
/// the author selected. A row of the list `authors` sends `author.select` with its id.
pub const AuthorsModel = struct {
    notice: ?models.Notice = null,
    chrome: models.Chrome,
    /// The text of the search field, as `authors.search` set it; empty for none.
    search: []const u8 = "",
    /// How many authors the list shows, in words: "12 authors", "3 of 12 authors" while a search
    /// narrows it; "Loading…" while the first read runs; "No authors" with none.
    count: []const u8,
    /// How many rows the list `authors` has; null until the authors were read.
    rows: ?u32 = null,
    /// What the rows are, as a number: rows that are the same have the same key, so a shell that
    /// read them reads them again only where they changed.
    rowsKey: u64 = 0,
    /// The place in `authors` of the author selected; null while none is, or the search hides them.
    selectedRow: ?u32 = null,
    /// The page of the author selected; null while none is.
    page: ?AuthorPage = null,
    /// What the detail says while no author is selected.
    placeholder: []const u8,
    /// What the list says while the search finds no author: "No authors match “ada”"; null else.
    noMatch: ?[]const u8 = null,
};

/// An author as a row of the list `authors` shows them.
pub const AuthorRow = struct {
    /// Their id, which `author.select` sends.
    id: u32,
    /// Their name; their address where no commit nor issue gives one.
    name: []const u8,
    email: []const u8,
    /// How many commits of every branch they wrote, in words: "12 commits", "No commits".
    commits: []const u8,
    /// Their initials, for an avatar; null where the name gives none.
    initials: ?[]const u8 = null,
};

/// The page of the author selected: who they are, how many issues they worked on, and their
/// commits by week.
pub const AuthorPage = struct {
    /// Their id, as their row has it.
    id: u32,
    name: []const u8,
    email: []const u8,
    initials: ?[]const u8 = null,
    /// How many commits of every branch they wrote, in words: "128 commits", "No commits".
    commits: []const u8,
    /// How many issues they worked on, in words: "4 issues worked on", "No issues worked on"; null
    /// while what tells it is read. An issue is worked on by its author, its assignees, those who
    /// commented on it and the author of the commit that fixed it.
    issues: ?[]const u8 = null,
    /// Their commits by week, or why none show.
    chart: WeekChartArea = .loading,
};

/// What the page shows of an author's commits by week.
pub const WeekChartArea = union(enum) {
    /// They are read.
    loading,
    /// A read of them failed: the error said why.
    unread,
    /// The weeks, or none for an author without a commit.
    weeks: WeekChart,

    /// What the page says in place of the chart: nothing for `weeks`.
    pub fn text(area: @import("std").meta.Tag(WeekChartArea), language: Language) []const u8 {
        const Area = @import("std").meta.Tag(WeekChartArea);
        return switch (language) {
            inline else => |in| words.word(Area, words.in(in).types.authors.weekChartAreaText(Area), area),
        };
    }
};

/// An author's commits by week as a chart of bars draws them: every week from the first with a
/// commit of theirs to the last, those without one among them, the words of its axes and what it
/// says in a sentence.
pub const WeekChart = struct {
    /// Every week from their first commit's to their last's, the oldest first; none without a
    /// commit.
    weeks: []const WeekBar = &.{},
    /// The most commits of a week, the top of the axis of the counts; 0 without a commit.
    most: u32 = 0,
    /// The words at the top of the axis of the counts: "12 commits"; empty without a commit.
    top: []const u8 = "",
    /// The weeks the axis of time names, in their order.
    ticks: []const WeekTick = &.{},
    /// What the chart shows, in a sentence: "128 commits in 23 weeks, from 2025-03-03 to
    /// 2026-12-07"; "No commits".
    summary: []const u8,
};

/// A week of `WeekChart`.
pub const WeekBar = struct {
    /// The Monday it starts with, in days since 1970-01-01.
    monday: i64,
    commits: u32,
    /// What the bar says when pointed at: "Week of 2026-03-02: 4 commits".
    help: []const u8,
};

/// A week the axis of time of `WeekChart` names.
pub const WeekTick = struct {
    /// Its place in `WeekChart.weeks`.
    week: u32,
    /// What the axis says there: "2026-03" at the first week of a month, "2026" at the first of a
    /// year where the chart spans more than two years.
    text: []const u8,
};
