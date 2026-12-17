//! Journeys: the area Authors, the authors of the commits of every branch joined with the people
//! of the issues, the list narrowed by a search, the page of the author selected with the issues
//! they worked on and their commits by week, the page of a person an issue mentions, and the list
//! read again after a commit.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

/// The authors of every branch, the most commits first, as `Git.Authors` reads them.
const read: t.Authors = .{ .authors = &.{
    .{ .name = "Ada Lovelace", .email = "ada@example.com", .commits = 5 },
    .{ .name = "Grace Hopper", .email = "grace@example.com", .commits = 2 },
    .{ .name = "linus", .email = "Linus@example.com", .commits = 1 },
} };

const ada: t.Author = .{ .name = "Ada Lovelace", .email = "ada@example.com", .time = 1700000000 };
const grace: t.Author = .{ .name = "Grace Hopper", .email = "grace@example.com", .time = 1700000000 };
const edsger: t.Author = .{ .name = "Edsger Dijkstra", .email = "edsger@example.com", .time = 1700000000 };

/// Three issues: one of Ada's, assigned to Grace by her address in capitals and commented on by
/// Edsger, who wrote no commit; one of Grace's, closed by a commit its Fixed-By names; and one of
/// Ada's assigned to Margaret, whom no issue names otherwise.
const issues: t.Issues = .{ .issues = &.{
    .{
        .id = "11111111-0000-0000-0000-000000000000",
        .shortId = "1111111",
        .title = "The list of authors",
        .state = .open,
        .author = ada,
        .assignees = &.{"GRACE@example.com"},
        .comments = &.{.{ .author = edsger, .text = "Count the issues too." }},
    },
    .{
        .id = "22222222-0000-0000-0000-000000000000",
        .shortId = "2222222",
        .title = "The chart of the weeks",
        .state = .closed,
        .author = grace,
        .fixedBy = "c0ffee1",
    },
    .{
        .id = "33333333-0000-0000-0000-000000000000",
        .shortId = "3333333",
        .title = "The search of the authors",
        .state = .open,
        .author = ada,
        .assignees = &.{"margaret@example.com"},
    },
} };

/// Ada's commits by week: two in the week of Monday, 2023-11-13, none in the next, three in the
/// one after; the fix of Grace's issue is hers.
const ada_weeks: t.AuthorWeeks = .{
    .weeks = &.{ .{ .monday = 19674, .commits = 2 }, .{ .monday = 19688, .commits = 3 } },
    .fixedBy = &.{"c0ffee1"},
};

/// A window on the area Authors, its authors read.
fn shown() !*Journey {
    const j = try Journey.start(.{ .issues = issues });
    errdefer j.destroy();
    j.send(.@"area.select", .{ .area = .authors });
    try j.expectStack(&.{.AuthorsView});
    try j.answer(.@"Op.ShowAuthors", .{ .@"Git.Authors" = read });
    try expectEqual(0, j.unresolved());
    return j;
}

/// The rows the list `authors` has, from the first.
fn rows(j: *Journey, a: std.mem.Allocator) ![]const t.AuthorRow {
    const items = j.slice(a, .authors, 0, 100, null).?;
    const out = try a.alloc(t.AuthorRow, items.len);
    for (out, items) |*row, item| row.* = item.authors;
    return out;
}

test "the area Authors lists the authors of the commits, then the people of the issues alone" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const j = try Journey.start(.{ .issues = issues });
    defer j.destroy();
    try expectEqualStrings("Authors", t.Area.authors.text(.english));
    j.send(.@"area.select", .{ .area = .authors });
    try j.expectStack(&.{.AuthorsView});
    try expectEqualStrings("Loading\u{2026}", (try j.modelOf(.AuthorsView)).count);
    try expectEqual(null, (try j.modelOf(.AuthorsView)).rows);
    // With no author selected, the weeks of none are read.
    try expectEqual(null, (try j.request(.@"Op.ShowAuthors")).request.@"Op.ShowAuthors".weeks);
    try j.answer(.@"Op.ShowAuthors", .{ .@"Git.Authors" = read });
    try expectEqual(0, j.unresolved());

    const model = try j.modelOf(.AuthorsView);
    try expectEqualStrings("5 authors", model.count);
    try expectEqual(5, model.rows.?);
    try expectEqual(null, model.page);
    try expectEqualStrings("No author selected", model.placeholder);
    try expect(for (model.chrome.sidebar.areas) |item| {
        if (item.area == .authors) break item.selected;
    } else false);
    const listed = try rows(j, a);
    // Those of the commits in their order; Grace's capitals in an issue are her address still;
    // then by address those the issues alone name, Margaret by her address, which gives no name.
    const names = [_][]const u8{ "Ada Lovelace", "Grace Hopper", "linus", "Edsger Dijkstra", "margaret@example.com" };
    for (listed, names, 0..) |row, name, id| {
        try expectEqualStrings(name, row.name);
        try expectEqual(id, row.id);
    }
    try expectEqualStrings("5 commits", listed[0].commits);
    try expectEqualStrings("1 commit", listed[2].commits);
    try expectEqualStrings("No commits", listed[3].commits);
    try expectEqualStrings("AL", listed[0].initials.?);
    try expectEqual(null, listed[4].initials);
}

test "the search narrows the authors to those whose name or address holds it, and the page stays" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const j = try shown();
    defer j.destroy();
    j.send(.@"author.select", .{ .authorId = 0 });
    try j.answer(.@"Op.SelectAuthor", .{ .@"Git.AuthorWeeks" = ada_weeks });

    j.send(.@"authors.search", .{ .search = "  LINUS " });
    var model = try j.modelOf(.AuthorsView);
    try expectEqualStrings("LINUS", model.search);
    try expectEqualStrings("1 of 5 authors", model.count);
    try expectEqual(1, model.rows.?);
    try expectEqualStrings("Linus@example.com", (try rows(j, a))[0].email);
    // Ada, hidden, is still selected: her page shows, and her row is none of those listed.
    try expectEqual(null, model.selectedRow);
    try expectEqualStrings("Ada Lovelace", model.page.?.name);
    // An id is the place among every author, whatever the search shows.
    try expectEqual(2, (try rows(j, a))[0].id);

    j.send(.@"authors.search", .{ .search = "hopper" });
    try expectEqualStrings("Grace Hopper", (try rows(j, a))[0].name);
    j.send(.@"authors.search", .{ .search = "margaret@" });
    try expectEqualStrings("margaret@example.com", (try rows(j, a))[0].name);
    j.send(.@"authors.search", .{ .search = "zz" });
    model = try j.modelOf(.AuthorsView);
    try expectEqualStrings("0 of 5 authors", model.count);
    try expectEqualStrings("No authors match \u{201c}zz\u{201d}", model.noMatch.?);

    // An empty search shows them all again, Ada's row selected.
    j.send(.@"authors.search", .{ .search = "" });
    model = try j.modelOf(.AuthorsView);
    try expectEqualStrings("5 authors", model.count);
    try expectEqual(null, model.noMatch);
    try expectEqual(0, model.selectedRow.?);
    try expectEqual(0, j.unresolved());
}

test "the page of an author counts the issues they worked on and charts their commits by week" {
    const j = try shown();
    defer j.destroy();
    j.send(.@"author.select", .{ .authorId = 0 });
    // The page shows at once, and the chart and the issues once the weeks are read.
    var page = (try j.modelOf(.AuthorsView)).page.?;
    try expectEqualStrings("Ada Lovelace", page.name);
    try expectEqualStrings("ada@example.com", page.email);
    try expectEqualStrings("5 commits", page.commits);
    try expectEqual(.loading, std.meta.activeTag(page.chart));
    try expectEqual(null, page.issues);
    // Her commits, and of the issues she is in nothing else of, the fix Grace's names.
    const asked = try j.step(.@"Op.SelectAuthor", .@"Git.AuthorWeeks");
    try expectEqualStrings("ada@example.com", asked.email);
    try expectEqual(1, asked.fixedBy.len);
    try expectEqualStrings("c0ffee1", asked.fixedBy[0]);
    try j.answer(.@"Op.SelectAuthor", .{ .@"Git.AuthorWeeks" = ada_weeks });
    try expectEqual(0, j.unresolved());

    const model = try j.modelOf(.AuthorsView);
    try expectEqual(0, model.selectedRow.?);
    page = model.page.?;
    // Two she wrote, and the one her commit fixed.
    try expectEqualStrings("3 issues worked on", page.issues.?);
    const chart = page.chart.weeks;
    try expectEqual(3, chart.weeks.len);
    try expectEqual(.{ 2, 0, 3 }, .{ chart.weeks[0].commits, chart.weeks[1].commits, chart.weeks[2].commits });
    try expectEqual(19681, chart.weeks[1].monday);
    try expectEqualStrings("Week of 2023-11-20: No commits", chart.weeks[1].help);
    try expectEqual(3, chart.most);
    try expectEqualStrings("3 commits", chart.top);
    try expectEqual(1, chart.ticks.len);
    try expectEqual(0, chart.ticks[0].week);
    try expectEqualStrings("2023-11", chart.ticks[0].text);
    try expectEqualStrings("5 commits in 2 weeks, from 2023-11-13 to 2023-11-27", chart.summary);

    // Grace: an issue she wrote, its fix asked of no one, and one assigned to her address in
    // capitals; a week of hers.
    j.send(.@"author.select", .{ .authorId = 1 });
    const hers = try j.step(.@"Op.SelectAuthor", .@"Git.AuthorWeeks");
    try expectEqual(0, hers.fixedBy.len);
    try j.answer(.@"Op.SelectAuthor", .{ .@"Git.AuthorWeeks" = .{ .weeks = &.{.{ .monday = 19674, .commits = 2 }} } });
    page = (try j.modelOf(.AuthorsView)).page.?;
    try expectEqualStrings("2 issues worked on", page.issues.?);
    try expectEqualStrings("2 commits in the week of 2023-11-13", page.chart.weeks.summary);
    // An id the area lists none of selects nothing.
    j.send(.@"author.select", .{ .authorId = 9 });
    try expectEqual(0, j.unresolved());
    try expectEqualStrings("Grace Hopper", (try j.modelOf(.AuthorsView)).page.?.name);
}

test "an author of the issues alone has a page with no commits, and nothing is read for it" {
    const j = try shown();
    defer j.destroy();
    j.send(.@"author.select", .{ .authorId = 3 });
    try expectEqual(0, j.unresolved());
    const page = (try j.modelOf(.AuthorsView)).page.?;
    try expectEqualStrings("Edsger Dijkstra", page.name);
    try expectEqualStrings("No commits", page.commits);
    try expectEqualStrings("1 issue worked on", page.issues.?);
    try expectEqual(0, page.chart.weeks.weeks.len);
    try expectEqualStrings("No commits", page.chart.weeks.summary);
    // Margaret, assigned an issue, is named by her address.
    j.send(.@"author.select", .{ .authorId = 4 });
    try expectEqualStrings("margaret@example.com", (try j.modelOf(.AuthorsView)).page.?.name);
    try expectEqualStrings("1 issue worked on", (try j.modelOf(.AuthorsView)).page.?.issues.?);
}

test "commits by week that git can't read leave the page without its chart, and a read again shows it" {
    const j = try shown();
    defer j.destroy();
    j.send(.@"author.select", .{ .authorId = 0 });
    try j.fail(.@"Op.SelectAuthor", .{ .name = .@"Git.Failed", .cause = "fatal: bad revision" });
    try expectEqual(0, j.unresolved());
    try expectEqualStrings("Ada Lovelace", (try j.modelOf(.AuthorsView)).page.?.name);
    // Selected again, they are read again.
    j.send(.@"author.select", .{ .authorId = 0 });
    try j.answer(.@"Op.SelectAuthor", .{ .@"Git.AuthorWeeks" = ada_weeks });
    try expectEqualStrings("3 issues worked on", (try j.modelOf(.AuthorsView)).page.?.issues.?);
}

test "a refresh after HEAD moved outside reads the stash, the authors and their weeks again, each once" {
    const j = try shown();
    defer j.destroy();
    j.send(.@"author.select", .{ .authorId = 1 });
    const hers: t.AuthorWeeks = .{ .weeks = &.{.{ .monday = 19674, .commits = 2 }} };
    try j.answer(.@"Op.SelectAuthor", .{ .@"Git.AuthorWeeks" = hers });
    // Two stashes, the older selected in Stashed Changes.
    const older: t.StashEntry = .{
        .sha = "d1d1d1d1",
        .place = "refs/stash@{1}",
        .message = "Draft the list",
        .branch = "main",
        .date = journey.stashOf("main", true).date - 60,
    };
    const stashes: []const t.StashEntry = &.{ journey.stashOf("main", true), older };
    j.notify(.{ .status = j.status(.{ .stashes = stashes }) });
    try j.showStash(journey.app_js_modified);
    j.send(.@"stash.entry.select", .{ .sha = "d1d1d1d1" });
    try j.answer(.@"Op.SelectStash", .{ .@"Git.StashEntryFiles" = .{ .sha = "d1d1d1d1", .files = &.{} } });
    try expectEqual(0, j.unresolved());

    // A commit made and the older stash dropped in a terminal: the refresh reads the files of the
    // stash selected anew, the authors and Grace's weeks again after its status, then the issues.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{
        .stashes = stashes[0..1],
        .commits = &.{
            .{ .sha = "c3", .summary = "Add the list", .pushed = false, .tags = &.{} },
            .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{} },
        },
    }) });
    try expectEqualStrings("5a5a5a5a", (try j.step(.@"Op.RefreshStatus", .@"Git.StashEntryFiles")).sha);
    // A second report of each read comes late, and changes nothing.
    try j.answerTwice(.@"Op.RefreshStatus", .{ .@"Git.StashEntryFiles" = .{
        .sha = "5a5a5a5a",
        .files = journey.app_js_modified,
    } });
    try j.answerTwice(.@"Op.RefreshStatus", .{ .@"Git.Authors" = read });
    try expectEqualStrings("grace@example.com", (try j.step(.@"Op.RefreshStatus", .@"Git.AuthorWeeks")).email);
    try j.answerTwice(.@"Op.RefreshStatus", .{ .@"Git.AuthorWeeks" = hers });
    try j.finishWith(.@"Op.RefreshStatus", j.status(.{ .stashes = stashes[0..1] }));
    try expectEqual(0, j.unresolved());
    try expectEqualStrings("5a5a5a5a", j.app.selectedStash().?.sha);
}

/// An issue of Ada's whose description mentions Grace, and whose comment by Grace mentions Edsger,
/// who wrote no commit; each with a login on the default mirror's forge.
const mentioning: t.Issues = .{
    .issues = &.{.{
        .id = "44444444-0000-0000-0000-000000000000",
        .shortId = "4444444",
        .title = "Mention the people",
        .state = .open,
        .author = ada,
        .assignees = &.{"edsger@example.com"},
        .description = "Ask @grace first.",
        .comments = &.{.{ .author = grace, .text = "And **@Edsger** too." }},
    }},
    .logins = &.{
        .{ .email = "grace@example.com", .login = "grace" },
        .{ .email = "edsger@example.com", .login = "edsger" },
    },
};

/// The run of `document` that mentions a person, in its first block.
fn mentionIn(document: t.Document) !t.Run {
    for (document.blocks[0].runs) |run| if (run.reference == .person) return run;
    return error.TestExpectedMention;
}

/// The area Issues shown again, the issue that mentions selected, with the commits related to it.
fn mentioningShown(j: *Journey) !void {
    j.send(.@"area.select", .{ .area = .issues });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    // HEAD's files, read again where the status names no commit they were read at.
    try j.answer(.@"Op.ReadHeadFiles", .{ .@"Git.Files" = .{ .rev = "HEAD", .entries = &.{} } });
    try expectEqual(0, j.unresolved());
}

test "a person an issue's text or a comment mentions shows their page of the area Authors" {
    const j = try Journey.start(.{ .issues = mentioning });
    defer j.destroy();
    // The area Issues reads HEAD's files as it first shows, and the issue is selected.
    j.send(.@"area.select", .{ .area = .issues });
    try j.answer(.@"Op.ReadHeadFiles", .{ .@"Git.Files" = .{ .rev = "HEAD", .entries = &.{} } });
    j.send(.@"issue.select", .{ .issue = mentioning.issues[0].id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expectEqual(0, j.unresolved());

    // Grace, of the description, before the area read its authors: her commits by week are read
    // with them, as of anyone who wrote some.
    const detail = (try j.modelOf(.IssuesView)).issue.?;
    const grace_run = try mentionIn(detail.document);
    try expectEqualStrings("grace@example.com", grace_run.refersTo);
    j.send(.@"issue.person.show", .{ .author = grace_run.refersTo });
    try j.expectStack(&.{.AuthorsView});
    const asked = (try j.request(.@"Op.ShowAuthors")).request.@"Op.ShowAuthors";
    try expectEqualStrings("grace@example.com", asked.weeks.?.email);
    try j.answer(.@"Op.ShowAuthors", .{ .@"Git.Authors" = read });
    try j.answer(.@"Op.ShowAuthors", .{ .@"Git.AuthorWeeks" = .{ .weeks = &.{.{ .monday = 19674, .commits = 2 }} } });
    try expectEqual(0, j.unresolved());
    var model = try j.modelOf(.AuthorsView);
    try expectEqual(1, model.selectedRow.?);
    try expectEqualStrings("Grace Hopper", model.page.?.name);
    try expectEqualStrings("2 commits in the week of 2023-11-13", model.page.?.chart.weeks.summary);

    // Edsger, of the comment, whatever the case of the login: he wrote no commit, so none are read.
    try mentioningShown(j);
    const edsger_run = try mentionIn((try j.modelOf(.IssuesView)).issue.?.comments[0].document);
    try expectEqualStrings("@Edsger", edsger_run.text);
    try expect(edsger_run.bold);
    j.send(.@"issue.person.show", .{ .author = edsger_run.refersTo });
    try j.expectStack(&.{.AuthorsView});
    try expectEqual(null, (try j.request(.@"Op.ShowAuthors")).request.@"Op.ShowAuthors".weeks);
    try j.answer(.@"Op.ShowAuthors", .{ .@"Git.Authors" = read });
    try expectEqual(0, j.unresolved());
    model = try j.modelOf(.AuthorsView);
    // Assigned the issue alone, he is named by his address.
    try expectEqualStrings("edsger@example.com", model.page.?.name);
    try expectEqualStrings("No commits", model.page.?.commits);

    // A person the issue mentions not: the area Issues stays, and says nothing.
    try mentioningShown(j);
    j.send(.@"issue.person.show", .{ .author = "ada@example.com" });
    try j.expectStack(&.{.IssuesView});
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.modelOf(.IssuesView)).notice);
}

test "a commit by a new author lists them, the author selected staying, and a refresh reads nothing" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const j = try shown();
    defer j.destroy();
    j.send(.@"author.select", .{ .authorId = 1 });
    try j.answer(.@"Op.SelectAuthor", .{ .@"Git.AuthorWeeks" = .{ .weeks = &.{.{ .monday = 19674, .commits = 2 }} } });

    // A refresh that finds HEAD where it was reads no author.
    j.asked.clearRetainingCapacity();
    j.send(.@"app.activated", {});
    try j.finishWith(.@"Op.RefreshStatus", j.status(.{}));
    for (j.asked.items) |step| try expect(step.effect != .@"Git.Authors" and step.effect != .@"Git.AuthorWeeks");

    j.send(.@"area.select", .{ .area = .changes });
    j.edit(.{ .CommitMessageForm = .{ .summary = "Add the list" } });
    j.send(.@"commit.submit", {});
    try j.noLargeFiles(.@"Op.Commit");
    try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Add" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Commit" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = j.status(.{
        .ahead = 1,
        .commits = &.{
            .{ .sha = "c3", .summary = "Add the list", .pushed = false, .tags = &.{} },
            .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{} },
        },
    }) });
    // HEAD moved: the authors are read again, then the commits of the author selected.
    const after: t.Authors = .{ .authors = &.{
        read.authors[0],
        read.authors[1],
        .{ .name = "Alan Turing", .email = "alan@example.com", .commits = 1 },
        read.authors[2],
    } };
    try j.answer(.@"Op.Commit", .{ .@"Git.Authors" = after });
    try expectEqualStrings("grace@example.com", (try j.step(.@"Op.Commit", .@"Git.AuthorWeeks")).email);
    try j.answer(.@"Op.Commit", .{ .@"Git.AuthorWeeks" = .{ .weeks = &.{.{ .monday = 19674, .commits = 2 }} } });
    try expectEqual(0, j.unresolved());

    j.send(.@"area.select", .{ .area = .authors });
    try j.answer(.@"Op.ShowAuthors", .{ .@"Git.Authors" = after });
    try j.answer(.@"Op.ShowAuthors", .{ .@"Git.AuthorWeeks" = .{ .weeks = &.{.{ .monday = 19674, .commits = 2 }} } });
    const model = try j.modelOf(.AuthorsView);
    try expectEqualStrings("6 authors", model.count);
    try expectEqualStrings("Alan Turing", (try rows(j, a))[2].name);
    try expectEqualStrings("Grace Hopper", model.page.?.name);
    try expectEqual(1, model.selectedRow.?);
}
