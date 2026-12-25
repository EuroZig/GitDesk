//! Journeys: the area Issues (docs/adr/0286-issues-are-an-area-of-the-window.md). Its row of the
//! sidebar counts the open issues, its milestones show their issues alone, the list nests a
//! sub-issue under its parent and is filtered, and the detail shows the issue selected, whose
//! links select the issues they name. The issues are read as a window opens a working tree, after
//! its status, and again by every refresh, last; the area reads them only where none were read.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const M = journey.M;
const Rt = journey.Rt;
const t = journey.t;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;
const expectEqualDeep = std.testing.expectEqualDeep;
const plain = @import("gitdesk_machine").words.plain;
const shows = journey.showsSection;

const ada = journey.ada;
const grace = journey.authoredAt(journey.grace, 1794843000, -300);
/// Grace as she wrote her issues of the example, in the second Ada wrote hers.
const grace_writing: t.Author = .{ .name = grace.name, .email = grace.email, .time = ada.time, .offset = grace.offset };

const parent_id = "a1000000-0000-4000-8000-000000000001";
const sub_id = "a2000000-0000-4000-8000-000000000002";
const done_sub_id = "a3000000-0000-4000-8000-000000000003";
const blocker_id = "a4000000-0000-4000-8000-000000000004";
const closed_id = "a5000000-0000-4000-8000-000000000005";
const next_id = "m1000000-0000-4000-8000-000000000001";
const old_id = "m0000000-0000-4000-8000-000000000000";

/// The issues of the journeys, newest first, all written in one second and so by their ids: an open
/// parent in the milestone 1.0 with two sub-issues, one open and blocked by an open issue, one
/// closed; the blocker; and a closed issue of 1.0. The labels are `bug` and `ui`, by their places.
const example: t.Issues = .{
    .issues = &.{
        .{
            .id = parent_id,
            .shortId = "a100000",
            .title = "The list shows every issue",
            .state = .open,
            .labels = &.{1},
            .milestone = next_id,
            .workflow = 1,
            .author = ada,
            .description = "Each row is an issue.",
            .comments = &.{.{ .author = grace, .text = "Seen in the second window too." }},
        },
        .{
            .id = sub_id,
            .shortId = "a200000",
            .title = "Rows nest under their parents",
            .state = .open,
            .labels = &.{0},
            .milestone = next_id,
            .parent = parent_id,
            .blockedBy = &.{blocker_id},
            .workflow = 0,
            .author = grace_writing,
        },
        .{
            .id = done_sub_id,
            .shortId = "a300000",
            .title = "A sub-issue that is done",
            .state = .closed,
            .milestone = next_id,
            .parent = parent_id,
            .author = ada,
        },
        .{
            .id = blocker_id,
            .shortId = "a400000",
            .title = "The library reads the issues",
            .state = .open,
            .workflow = 0,
            .author = ada,
        },
        .{
            .id = closed_id,
            .shortId = "a500000",
            .title = "A milestone shows its progress",
            .state = .closed,
            .milestone = next_id,
            .author = grace_writing,
        },
    },
    .milestones = &.{
        .{ .id = old_id, .name = "0.9", .status = .completed, .done = 0, .total = 0 },
        .{ .id = next_id, .name = "1.0", .status = .open, .done = 2, .total = 4 },
    },
    .labels = &.{ "bug", "ui" },
    .workflowStates = &.{ "backlog", "in-progress" },
    .refs = &.{
        .{ .name = "feature-x", .kind = .branch },
        .{ .name = "main", .kind = .branch },
        .{ .name = "origin/feature-x", .kind = .remoteBranch },
        .{ .name = "origin/main", .kind = .remoteBranch },
        .{ .name = "a,b", .kind = .tag },
        .{ .name = "v0.9", .kind = .tag },
        .{ .name = "v1.0", .kind = .tag },
    },
};

/// A session whose window read the status of `demo` as it opened, and waits for its issues.
fn opening() !*Journey {
    const j = try Journey.begin();
    errdefer j.destroy();
    try j.loadSaved(Journey.saved(.{}));
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(.{}) });
    return j;
}

/// The row Issues of `sidebar`.
fn issuesRow(sidebar: t.Sidebar) t.AreaItem {
    return journey.areaRow(sidebar, .issues).?;
}

test "a window reads the issues after its status, and the row Issues counts them from the start" {
    const j = try opening();
    defer j.destroy();
    // The changes show once the status is read; the issues are read after it, beside them.
    try j.expectSteps(&.{ .@"Git.Version", .@"State.Read", .@"Git.Identity", .@"Git.Status", .@"Git.Issues" });
    try j.expectView(.ChangesView);
    try j.expectRunning(&.{.@"Op.ReadIssues"});
    try expectEqualStrings("Reading the issues\u{2026}", (try j.shown()).running[0].doing);
    // Before they were read, the row has no count and no milestone is listed.
    const before = (try j.modelOf(.ChangesView)).chrome.sidebar;
    try expectEqual(null, issuesRow(before).badge);
    try expectEqual(0, before.milestones.len);
    try expectEqualStrings("Issues", t.Area.issues.text(.english));
    try expectEqualStrings("Show the issues the repository keeps", t.Area.issues.help(.english));
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());

    // The row counts the open issues, and the open milestones are listed under it, with no click.
    const sidebar = (try j.modelOf(.ChangesView)).chrome.sidebar;
    try expectEqualStrings("3", issuesRow(sidebar).badge.?);
    try expect(!issuesRow(sidebar).selected);
    try expectEqual(1, sidebar.milestones.len);
    try expectEqualStrings("1.0", sidebar.milestones[0].name);
    try expectEqualStrings("2/4", sidebar.milestones[0].progress);
    try expect(!sidebar.milestones[0].selected);
    // A milestone shows its issues without reading them again; HEAD's files are read.
    j.send(.@"milestone.select", .{ .milestone = next_id });
    try j.expectView(.IssuesView);
    try j.readHeadFiles(&.{});
    try expectEqual(0, j.unresolved());
    try j.expectIssueRows(&.{ parent_id, sub_id });
}

test "Issues shows the issues read at once, and reads none again" {
    const j = try Journey.start(.{ .issues = example });
    defer j.destroy();
    j.asked.clearRetainingCapacity();
    j.send(.@"area.select", .{ .area = .issues });
    try j.expectView(.IssuesView);
    // HEAD's files alone are read, the list shown without them.
    try j.expectSteps(&.{.@"Git.Files"});
    try expect((try j.issues()).rows != null);
    try j.readHeadFiles(&.{});
    try expectEqual(0, j.unresolved());
    // Shown again with HEAD as it was, the area reads nothing.
    j.send(.@"area.select", .{ .area = .changes });
    j.send(.@"area.select", .{ .area = .issues });
    try expectEqual(0, j.unresolved());
    try j.expectSteps(&.{});

    const model = try j.issues();
    try expectEqualStrings("Issues", model.title);
    try expectEqual(.open, model.state);
    try expectEqualStrings("3 open issues", model.rowsLabel);
    try expectEqual(null, model.empty);
    // The parent, with its open sub-issue under it, and the blocker; the closed ones are hidden.
    try j.expectIssueRows(&.{ parent_id, sub_id, blocker_id });
    const rows = model.rows.?;
    try expect(rows[0].folder and rows[0].depth == 0 and rows[0].parent == null);
    try expectEqualStrings("1/2", rows[0].progress.?);
    try expectEqualStrings("a100000", rows[0].shortId);
    try expectEqualDeep(@as([]const u32, &.{1}), rows[0].labels);
    try expect(!rows[1].folder and rows[1].depth == 1 and rows[1].parent.? == 0);
    try expect(rows[1].blocked and !rows[0].blocked and !rows[2].blocked);
    try expectEqual(null, rows[1].progress);
    try expect(!rows[2].folder and rows[2].depth == 0);
    // The menu Label lists the labels by their names, none checked.
    try expectEqual(2, model.labels.len);
    try expectEqualStrings("bug", model.labels[0].name);
    try expect(!model.labels[0].selected and !model.labels[1].selected);
    // No issue is selected.
    try expectEqual(null, model.issue);
    try expectEqualStrings("No issue selected", model.placeholder.?);

    // The row counts the open issues, selected; the open milestones are listed under it.
    const sidebar = model.chrome.sidebar;
    try expectEqualStrings("3", issuesRow(sidebar).badge.?);
    try expect(issuesRow(sidebar).selected);
    try expectEqual(1, sidebar.milestones.len);
    try expectEqualStrings("1.0", sidebar.milestones[0].name);
    try expectEqualStrings("2/4", sidebar.milestones[0].progress);
    try expect(!sidebar.milestones[0].selected);
    // In every area.
    j.send(.@"area.select", .{ .area = .changes });
    const in_changes = (try j.modelOf(.ChangesView)).chrome.sidebar;
    try expectEqualStrings("3", issuesRow(in_changes).badge.?);
    try expect(!issuesRow(in_changes).selected);
    try expectEqual(1, in_changes.milestones.len);
    try expect(!in_changes.milestones[0].selected);
}

test "a milestone shows its issues alone, and Issues every one" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.send(.@"milestone.select", .{ .milestone = next_id });
    try expectEqualStrings("1.0", (try j.issues()).title);
    try j.expectIssueRows(&.{ parent_id, sub_id });
    const sidebar = (try j.issues()).chrome.sidebar;
    try expect(sidebar.milestones[0].selected and !issuesRow(sidebar).selected);
    // From another area too.
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"milestone.select", .{ .milestone = next_id });
    try j.expectView(.IssuesView);
    try j.expectIssueRows(&.{ parent_id, sub_id });

    // A milestone the issues read have none of shows nothing, and says nothing.
    j.send(.@"milestone.select", .{ .milestone = "m-gone" });
    try j.expectView(.IssuesView);
    try expectEqual(0, j.unresolved());
    try expectEqualStrings("1.0", (try j.issues()).title);

    // Issues shows every milestone's.
    j.send(.@"area.select", .{ .area = .issues });
    try expectEqual(0, j.unresolved());
    try expectEqualStrings("Issues", (try j.issues()).title);
    try j.expectIssueRows(&.{ parent_id, sub_id, blocker_id });
    const all = (try j.issues()).chrome.sidebar;
    try expect(!all.milestones[0].selected and issuesRow(all).selected);
}

test "a milestone that waits for another is listed after it, and says what it waits for" {
    // As the read lists them: 1.0 after Pipeline and 0.9, which it waits for, Pipeline open.
    const pipeline_id = "m2000000-0000-4000-8000-000000000002";
    const waits_for: []const []const u8 = &.{ pipeline_id, old_id };
    var milestones = [_]t.Milestone{
        example.milestones[0],
        .{ .id = pipeline_id, .name = "Pipeline", .status = .open, .done = 0, .total = 0 },
        .{
            .id = next_id,
            .name = "1.0",
            .status = .open,
            .done = 2,
            .total = 4,
            .blockedBy = waits_for,
            .blocked = true,
        },
    };
    const first = milestones;
    var waiting = example;
    waiting.milestones = &first;
    const j = try Journey.start(.{ .issues = waiting });
    defer j.destroy();
    const rows = (try j.modelOf(.ChangesView)).chrome.sidebar.milestones;
    try expectEqual(2, rows.len);
    try expectEqualStrings("Pipeline", rows[0].name);
    try expectEqual(null, rows[0].waitsFor);
    try expectEqualStrings("Pipeline", rows[0].help);
    // Of those it waits for, the open one alone, which the row's help says under its name.
    try expectEqualStrings("1.0", rows[1].name);
    try expectEqualStrings("Waits for Pipeline", rows[1].waitsFor.?);
    try expectEqualStrings("1.0\nWaits for Pipeline", rows[1].help);

    // A refresh reads Pipeline completed: 1.0 waits no more, and its row says so.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    var reached = waiting;
    milestones[1].status = .completed;
    milestones[2].blocked = false;
    reached.milestones = &milestones;
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = reached });
    try expectEqual(0, j.unresolved());
    const after = (try j.modelOf(.ChangesView)).chrome.sidebar.milestones;
    try expectEqual(1, after.len);
    try expectEqualStrings("1.0", after[0].name);
    try expectEqual(null, after[0].waitsFor);
}

test "View hides the Issues with their milestones: a window on them shows the Changes, and nothing leads there" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    try expectEqualStrings("Show Issues in Sidebar", t.SidebarSection.issues.text(.english));
    try expectEqualStrings("Show Milestones in Sidebar", t.SidebarSection.milestones.text(.english));
    j.send(.@"milestone.select", .{ .milestone = next_id });
    try j.expectView(.IssuesView);
    var sidebar = (try j.issues()).chrome.sidebar;
    try expect(try shows(sidebar, .issues) and try shows(sidebar, .milestones) and try shows(sidebar, .reflog));

    // Hidden, at once: the row goes with its count and the milestones, and the window shows the
    // Changes. The settings are saved with it.
    j.send(.@"sidebar.issues.toggle", {});
    try j.expectView(.ChangesView);
    sidebar = (try j.modelOf(.ChangesView)).chrome.sidebar;
    try expect(!journey.listsArea(sidebar, .issues));
    try expectEqual(0, sidebar.milestones.len);
    try expect(!try shows(sidebar, .issues) and try shows(sidebar, .milestones));
    const saved = (try j.params(.@"Op.SaveSettings")).settings.?;
    try expect(!saved.showIssues and saved.showMilestones and saved.showReflog);
    try j.finishEmpty(.@"Op.SaveSettings");
    try expect(!j.state().settings.showIssues);

    // Nothing leads there: the area's item stays in the Changes, and a milestone and the item of
    // the milestones are withheld.
    j.send(.@"area.select", .{ .area = .issues });
    try j.expectView(.ChangesView);
    try expect(!try j.can(.@"milestone.select"));
    try expect(!try j.can(.@"sidebar.milestones.toggle"));
    try expect(try j.can(.@"sidebar.issues.toggle"));

    // Shown again, the row is back with its count and the milestones, and selects the area.
    j.send(.@"sidebar.issues.toggle", {});
    try j.finishEmpty(.@"Op.SaveSettings");
    sidebar = (try j.modelOf(.ChangesView)).chrome.sidebar;
    try expectEqualStrings("3", issuesRow(sidebar).badge.?);
    try expectEqual(1, sidebar.milestones.len);
    try expect(try shows(sidebar, .issues));
    j.send(.@"area.select", .{ .area = .issues });
    try j.expectView(.IssuesView);

    // The milestones hidden alone: the Issues stay, with their count, and the group goes; a window
    // on a milestone stays on its issues, the row Issues selected.
    j.send(.@"milestone.select", .{ .milestone = next_id });
    j.send(.@"sidebar.milestones.toggle", {});
    try j.finishEmpty(.@"Op.SaveSettings");
    try j.expectView(.IssuesView);
    sidebar = (try j.issues()).chrome.sidebar;
    try expectEqual(0, sidebar.milestones.len);
    try expect(issuesRow(sidebar).selected);
    try expect(try shows(sidebar, .issues) and !try shows(sidebar, .milestones));
    try expect(!try j.can(.@"milestone.select"));
}

test "a save of the sidebar's parts that fails shows them as they were saved, and says so" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.send(.@"sidebar.issues.toggle", {});
    try j.expectView(.ChangesView);
    try j.fail(.@"Op.SaveSettings", .{ .name = .@"Git.Failed", .cause = "The disk is full." });
    const sidebar = (try j.modelOf(.ChangesView)).chrome.sidebar;
    try expect(journey.listsArea(sidebar, .issues) and try shows(sidebar, .issues));
    try expect(j.state().settings.showIssues);
}

test "Closed, a label and the search filter the list, and a sub-issue whose parent is hidden stands at the top" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    // Each of Open and Closed has its words and its help.
    try expectEqualStrings("Show the open issues", t.IssueState.open.help(.english));
    try expectEqualStrings("Show the closed issues", t.IssueState.closed.help(.english));
    j.send(.@"issues.state", .{ .state = .closed });
    try expectEqual(.closed, (try j.issues()).state);
    try j.expectIssueRows(&.{ done_sub_id, closed_id });
    try expectEqualStrings("2 closed issues", (try j.issues()).rowsLabel);
    const closed_rows = (try j.issues()).rows.?;
    try expect(closed_rows[0].depth == 0 and closed_rows[0].parent == null);

    j.send(.@"issues.state", .{ .state = .open });
    j.send(.@"issues.label", .{ .label = 0 });
    try expect((try j.issues()).labels[0].selected);
    try j.expectIssueRows(&.{sub_id});
    try expectEqual(0, (try j.issues()).rows.?[0].depth);
    try expectEqualStrings("1 open issue", (try j.issues()).rowsLabel);

    // The search holds in the title, whatever the case, or starts the id, with a `#` or not.
    j.send(.@"issues.label", .{ .label = null });
    j.send(.@"issues.search", .{ .search = "  LIBRARY " });
    try expectEqualStrings("LIBRARY", (try j.issues()).search);
    try j.expectIssueRows(&.{blocker_id});
    j.send(.@"issues.search", .{ .search = "#a2" });
    try j.expectIssueRows(&.{sub_id});
    j.send(.@"issues.search", .{ .search = "a1" });
    try j.expectIssueRows(&.{parent_id});

    // Nothing matches: the list says so.
    j.send(.@"issues.label", .{ .label = 0 });
    try j.expectIssueRows(&.{});
    try expectEqualStrings("No issue matches the filter", (try j.issues()).empty.?);
    j.send(.@"issues.search", .{ .search = "" });
    j.send(.@"issues.label", .{ .label = null });
    try expectEqualStrings("", (try j.issues()).search);
    try j.expectIssueRows(&.{ parent_id, sub_id, blocker_id });

    // A label the issues read have none of filters nothing, and says nothing.
    j.send(.@"issues.label", .{ .label = 9 });
    try expectEqual(0, j.unresolved());
    try j.expectIssueRows(&.{ parent_id, sub_id, blocker_id });

    // With no closed issue, which a refresh read, the list says that none is closed.
    const open_only: t.Issues = .{ .issues = example.issues[0..2], .milestones = example.milestones };
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = open_only });
    j.send(.@"issues.state", .{ .state = .closed });
    try expectEqualStrings("No closed issues", (try j.issues()).empty.?);
}

/// The e-mail addresses of the menu Author's items, and the one checked.
fn expectAuthors(j: *Journey, emails: []const []const u8, picked: ?usize) !void {
    const authors = (try j.issues()).authors;
    const got = try j.arena.allocator().alloc([]const u8, authors.len);
    for (got, authors) |*email, author| email.* = author.email;
    try expectEqualDeep(emails, got);
    for (authors, 0..) |author, place| try expectEqual(picked == place, author.selected);
}

test "an author shows the issues they wrote alone, with the state, a label and the search, and none shows all" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    // The people who wrote the issues, each e-mail address once, by their names.
    try expectAuthors(j, &.{ ada.email, grace.email }, null);
    try expectEqualStrings("Ada Lovelace", (try j.issues()).authors[0].name);
    try expectEqualStrings("Grace Hopper", (try j.issues()).authors[1].name);

    // Grace's open issue, whose parent, Ada's, the list doesn't show, stands at the top.
    j.send(.@"issues.author", .{ .issueAuthor = 1 });
    try expectAuthors(j, &.{ ada.email, grace.email }, 1);
    try j.expectIssueRows(&.{sub_id});
    try expectEqual(0, (try j.issues()).rows.?[0].depth);
    try expectEqualStrings("1 open issue", (try j.issues()).rowsLabel);
    j.send(.@"issues.state", .{ .state = .closed });
    try j.expectIssueRows(&.{closed_id});

    // With a label: `bug` is on Grace's, `ui` on Ada's alone.
    j.send(.@"issues.state", .{ .state = .open });
    j.send(.@"issues.label", .{ .label = 0 });
    try j.expectIssueRows(&.{sub_id});
    j.send(.@"issues.label", .{ .label = 1 });
    try j.expectIssueRows(&.{});
    try expectEqualStrings("No issue matches the filter", (try j.issues()).empty.?);
    j.send(.@"issues.label", .{ .label = null });

    // With the search: the library's issue is Ada's.
    j.send(.@"issues.search", .{ .search = "rows" });
    try j.expectIssueRows(&.{sub_id});
    j.send(.@"issues.search", .{ .search = "library" });
    try j.expectIssueRows(&.{});
    j.send(.@"issues.search", .{ .search = "" });

    // Ada's: the parent, and the blocker.
    j.send(.@"issues.author", .{ .issueAuthor = 0 });
    try expectAuthors(j, &.{ ada.email, grace.email }, 0);
    try j.expectIssueRows(&.{ parent_id, blocker_id });
    try expectEqualStrings("2 open issues", (try j.issues()).rowsLabel);

    // None shows everyone's.
    j.send(.@"issues.author", .{ .issueAuthor = null });
    try expectAuthors(j, &.{ ada.email, grace.email }, null);
    try j.expectIssueRows(&.{ parent_id, sub_id, blocker_id });

    // An author no issue has filters nothing, and says nothing.
    j.send(.@"issues.author", .{ .issueAuthor = 9 });
    try expectEqual(0, j.unresolved());
    try j.expectIssueRows(&.{ parent_id, sub_id, blocker_id });
}

test "one address in two cases is one author, who filters to all their issues" {
    // Ada wrote the blocker with her address in capitals.
    var shouting = ada;
    shouting.email = "Ada@Example.com";
    const issues = try std.testing.allocator.dupe(t.Issue, example.issues);
    defer std.testing.allocator.free(issues);
    issues[3].author = shouting;
    var read = example;
    read.issues = issues;
    const j = try Journey.showingIssues(read);
    defer j.destroy();
    // One Ada, by the address of her newest issue.
    try expectAuthors(j, &.{ ada.email, grace.email }, null);
    j.send(.@"issues.author", .{ .issueAuthor = 0 });
    try expectAuthors(j, &.{ ada.email, grace.email }, 0);
    try j.expectIssueRows(&.{ parent_id, blocker_id });

    // A refresh that reads her newest issue in capitals keeps her checked, and her issues shown.
    const capitals = try j.arena.allocator().dupe(t.Issue, issues);
    capitals[0].author = shouting;
    capitals[3].author = ada;
    read.issues = capitals;
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = read });
    try expectAuthors(j, &.{ shouting.email, grace.email }, 0);
    try j.expectIssueRows(&.{ parent_id, blocker_id });
}

test "a read that moves an author's place keeps them, named by their newest issue, and one with none filters nothing" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.send(.@"issues.author", .{ .issueAuthor = 1 });
    try j.expectIssueRows(&.{sub_id});

    // A refresh reads a new issue of Alan's, and one of Grace's, who calls herself otherwise now.
    const alan: t.Author = .{ .name = "alan Turing", .email = "alan@example.com", .time = 1794850000 };
    var renamed = grace;
    renamed.name = "Grace B. Hopper";
    const new_ids = [_][]const u8{ "a7000000-0000-4000-8000-000000000007", "a8000000-0000-4000-8000-000000000008" };
    const more = try j.arena.allocator().alloc(t.Issue, example.issues.len + 2);
    more[0] = .{ .id = new_ids[0], .shortId = "a700000", .title = "By Grace", .state = .open, .author = renamed };
    more[1] = .{ .id = new_ids[1], .shortId = "a800000", .title = "By Alan", .state = .open, .author = alan };
    @memcpy(more[2..], example.issues);
    var read = example;
    read.issues = more;
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = read });
    // By their names whatever the case of their letters.
    try expectAuthors(j, &.{ ada.email, alan.email, grace.email }, 2);
    try expectEqualStrings("Grace B. Hopper", (try j.issues()).authors[2].name);
    try j.expectIssueRows(&.{ new_ids[0], sub_id });

    // Grace's issues gone, the list shows everyone's.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = .{ .issues = more[1..2] } });
    try expectAuthors(j, &.{alan.email}, null);
    try j.expectIssueRows(&.{new_ids[1]});
}

test "the detail shows the issue selected, and an issue it names selects it" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    // Two hours after Grace commented, three after Ada wrote the issue.
    try j.post(.{ .minute = .{ .milliseconds = (grace.time + 2 * std.time.s_per_hour) * std.time.ms_per_s } });
    j.send(.@"issue.select", .{ .issue = parent_id });
    const model = try j.issues();
    try expect(model.rows.?[0].selected and !model.rows.?[1].selected);
    try expectEqual(null, model.placeholder);
    const parent = model.issue.?;
    try expectEqualStrings("The list shows every issue", parent.title);
    try expectEqualStrings("a100000", parent.shortId);
    try expectEqual(.open, parent.state);
    try expectEqualStrings("Open", parent.state.text(.english));
    try expectEqualStrings("in-progress", parent.workflow.?);
    try expectEqualStrings("in-progress", parent.column);
    try expectEqualStrings("Ada Lovelace", parent.author);
    try expectEqualStrings("3 hours ago", parent.date);
    try expectEqualDeep(@as([]const u32, &.{1}), parent.labels);
    // Its labels' picker lists every label, its own checked.
    try expectEqualDeep(@as([]const t.LabelItem, &.{
        .{ .name = "bug", .selected = false },
        .{ .name = "ui", .selected = true },
    }), parent.labelOptions);
    try expect(!model.offersNewIssue);
    try expectEqualStrings("1.0", parent.milestone.?);
    try expectEqual(null, parent.parent);
    try expectEqual(0, parent.blockedBy.len);
    try expectEqual(0, parent.blocks.len);
    try expectEqualStrings("Each row is an issue.", parent.description);
    try expectEqual(1, parent.comments.len);
    try expectEqualStrings("Grace Hopper", parent.comments[0].author);
    try expectEqualStrings("2 hours ago", parent.comments[0].date);
    try expectEqualStrings("Seen in the second window too.", parent.comments[0].text);

    // From seven days on, the date in the author's time zone, as a commit's row says it.
    try j.post(.{ .minute = .{ .milliseconds = (grace.time + std.time.s_per_week) * std.time.ms_per_s } });
    const later = (try j.issues()).issue.?;
    try expectEqualStrings("2026-11-16 15:30", later.date);
    try expectEqualStrings("2026-11-16 10:30", later.comments[0].date);

    // The sub-issue names its parent and its blocker, each a link.
    j.send(.@"issue.select", .{ .issue = sub_id });
    const sub = (try j.issues()).issue.?;
    try expectEqualStrings(parent_id, sub.parent.?.id);
    try expectEqualStrings("a100000", sub.parent.?.shortId);
    try expectEqual(1, sub.blockedBy.len);
    try expectEqualStrings(blocker_id, sub.blockedBy[0].id);
    try expectEqualStrings("backlog", sub.workflow.?);
    j.send(.@"issue.select", .{ .issue = sub.blockedBy[0].id });
    const blocker = (try j.issues()).issue.?;
    try expectEqual(1, blocker.blocks.len);
    try expectEqualStrings(sub_id, blocker.blocks[0].id);

    // An issue the filter hides is shown too, as a link selects it; a closed one has no workflow,
    // and is in the column of done work.
    j.send(.@"issue.select", .{ .issue = closed_id });
    const closed = (try j.issues()).issue.?;
    try expectEqual(.closed, closed.state);
    try expectEqual(null, closed.workflow);
    try expectEqualStrings(M.texts.en.done_work, closed.column);
    for ((try j.issues()).rows.?) |row| try expect(!row.selected);

    // An issue the issues read hold none of selects nothing, and says nothing.
    j.send(.@"issue.select", .{ .issue = "gone" });
    try expectEqualStrings(closed_id, (try j.issues()).issue.?.id);
}

test "a repository with no issues shows the row without a count, an empty list and how to start" {
    const j = try Journey.showingIssues(.{ .workflowStates = &.{ "backlog", "in-progress" } });
    defer j.destroy();
    const model = try j.issues();
    try expectEqual(0, model.rows.?.len);
    try expectEqual(null, model.empty);
    try expectEqualStrings("0 open issues", model.rowsLabel);
    try expectEqualStrings("No issues yet", model.placeholder.?);
    try expect(model.offersNewIssue);
    try expectEqual(null, issuesRow(model.chrome.sidebar).badge);
    try expectEqual(0, model.chrome.sidebar.milestones.len);
}

test "a read as the window opens that fails says nothing, and the area says why once it is shown" {
    const j = try opening();
    defer j.destroy();
    try j.fail(.@"Op.ReadIssues", .{ .name = .@"Git.Failed", .cause = "git issue said no" });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.modelOf(.ChangesView)).notice);
    try expectEqual(null, issuesRow((try j.modelOf(.ChangesView)).chrome.sidebar).badge);

    // None were read: the area reads them as it shows, and a read that fails says so there; the list
    // is not loading.
    j.send(.@"area.select", .{ .area = .issues });
    try j.expectRunning(&.{ .@"Op.ShowIssues", .@"Op.ReadHeadFiles" });
    try expectEqual(null, (try j.issues()).rows);
    try expectEqualStrings("Loading\u{2026}", (try j.issues()).rowsLabel);
    try expectEqual(null, (try j.issues()).placeholder);
    try expect(!(try j.issues()).offersNewIssue);
    // The order's control lists its criteria before any issue is read.
    try expectEqual(std.enums.values(t.IssueCriterion).len, (try j.issues()).sortBy.len);
    try expectEqual(std.enums.values(t.IssueCriterion).len - 1, (try j.issues()).thenBy.len);
    try j.fail(.@"Op.ShowIssues", .{ .name = .@"Git.Failed", .cause = "git issue said no" });
    try j.readHeadFiles(&.{});
    try expectEqualStrings("Couldn't read the issues: git issue said no", (try j.issues()).notice.?.text);
    try expectEqual(null, (try j.issues()).rows);
    try expectEqualStrings("", (try j.issues()).rowsLabel);

    // A refresh reads them still, last, and the list shows them.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());
    try j.expectIssueRows(&.{ parent_id, sub_id, blocker_id });
    try expectEqualStrings("3", issuesRow((try j.issues()).chrome.sidebar).badge.?);
}

test "the area shown with no issues read reads them, and HEAD's files beside them, which may come first" {
    const j = try opening();
    defer j.destroy();
    try j.fail(.@"Op.ReadIssues", .{ .name = .@"Git.Failed", .cause = "git issue said no" });
    j.asked.clearRetainingCapacity();
    j.send(.@"area.select", .{ .area = .issues });
    // Both reads begin in the message that shows the area.
    try j.expectSteps(&.{ .@"Git.Issues", .@"Git.Files" });
    try expectEqual(M.Task.ReadHeadFiles, (try j.request(.@"Op.ReadHeadFiles")).call.task.?);
    try expectEqualStrings("HEAD", (try j.step(.@"Op.ReadHeadFiles", .@"Git.Files")).rev);
    try j.readHeadFiles(&.{.{ .path = "app.js" }});
    try expectEqualStrings("app.js", j.app.files.head.get().?.entries[0].path);
    try expectEqual(null, (try j.issues()).rows);
    try j.expectRunning(&.{.@"Op.ShowIssues"});
    try j.answer(.@"Op.ShowIssues", .{ .@"Git.Issues" = example });
    try j.expectIssueRows(&.{ parent_id, sub_id, blocker_id });
    try expectEqual(0, j.unresolved());
}

test "showing the area again while HEAD's files are read leaves that read running" {
    const j = try Journey.start(.{ .issues = example });
    defer j.destroy();
    j.send(.@"area.select", .{ .area = .issues });
    const reading = try j.idOf(.@"Op.ReadHeadFiles");
    // A milestone, then Issues once more: the issues are held, and the read of the files goes on.
    j.asked.clearRetainingCapacity();
    j.send(.@"milestone.select", .{ .milestone = next_id });
    j.send(.@"area.select", .{ .area = .issues });
    try j.expectSteps(&.{});
    try expectEqual(reading, try j.idOf(.@"Op.ReadHeadFiles"));
    try j.expectRunning(&.{.@"Op.ReadHeadFiles"});
    // HEAD did not move meanwhile: the read ends, and none follows it.
    try j.readHeadFiles(&.{.{ .path = "app.js" }});
    try expectEqual(0, j.unresolved());
    try j.expectSteps(&.{});
}

test "a read of HEAD's files that HEAD moved under reads them once more where the area was shown again" {
    const j = try Journey.start(.{ .issues = example });
    defer j.destroy();
    j.send(.@"area.select", .{ .area = .issues });
    const reading = try j.idOf(.@"Op.ReadHeadFiles");
    const before = try j.arena.allocator().dupe(u8, j.app.st().commits[0].sha);
    // HEAD moves while the files are read, and the area is shown again.
    const moved = "c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2";
    const commits = try j.arena.allocator().dupe(t.CommitInfo, j.app.st().commits);
    commits[0].sha = moved;
    j.notify(.{ .status = j.status(.{ .commits = commits }) });
    j.send(.@"area.select", .{ .area = .issues });
    try expectEqual(reading, try j.idOf(.@"Op.ReadHeadFiles"));
    // The read ends with the files of HEAD as it was: they are read once more, of HEAD as it is.
    j.asked.clearRetainingCapacity();
    try j.answer(.@"Op.ReadHeadFiles", .{ .@"Git.Files" = .{ .rev = "HEAD", .commit = before } });
    try j.expectSteps(&.{.@"Git.Files"});
    try expect(reading != try j.idOf(.@"Op.ReadHeadFiles"));
    try j.readHeadFiles(&.{});
    try expectEqualStrings(moved, j.app.files.head.get().?.commit.?);
    try expectEqual(0, j.unresolved());
}

test "every refresh reads the issues again, last, and a read that fails keeps what was read" {
    const j = try Journey.start(.{ .issues = example });
    defer j.destroy();
    // A refresh reads them again, last, in every area, the area Issues shown or not: `git issue`
    // closed the blocker.
    j.asked.clearRetainingCapacity();
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    _ = try j.step(.@"Op.RefreshStatus", .@"Git.Issues");
    try j.expectSteps(&.{ .@"Git.Status", .@"Git.Issues" });
    try expectEqualStrings("Reading the issues\u{2026}", (try j.shown()).running[0].doing);
    var closed = example;
    var changed = example.issues[0..].*;
    changed[3].state = .closed;
    closed.issues = &changed;
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = closed });
    try expectEqual(0, j.unresolved());
    try expectEqualStrings("2", issuesRow((try j.modelOf(.ChangesView)).chrome.sidebar).badge.?);

    // A read again that fails keeps what was read, and says nothing.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.fail(.@"Op.RefreshStatus", .{ .name = .@"Git.Failed", .cause = "git issue said no" });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.modelOf(.ChangesView)).notice);
    try expectEqualStrings("2", issuesRow((try j.modelOf(.ChangesView)).chrome.sidebar).badge.?);
}

test "another repository forgets the issues read, the filter and the issue selected, and reads its own" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.send(.@"issue.select", .{ .issue = parent_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    j.send(.@"issues.state", .{ .state = .closed });
    j.send(.@"milestone.select", .{ .milestone = next_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    j.send(.@"repositoryList.toggle", {});
    j.send(.@"repository.select", .{ .repository = "/r/other" });
    try j.answer(.@"Op.SwitchRepository", .{ .@"Git.Status" = j.status(.{ .repository = "/r/other" }) });
    try j.answer(.@"Op.SwitchRepository", .{ .@"State.Open" = {} });
    try j.expectView(.ChangesView);
    const sidebar = (try j.modelOf(.ChangesView)).chrome.sidebar;
    try expectEqual(null, issuesRow(sidebar).badge);
    try expectEqual(0, sidebar.milestones.len);
    // The window reads the issues of the repository it opened.
    try expectEqualStrings("/r/other", (try j.request(.@"Op.ReadIssues")).subject.?.repository.?);
    const own: t.Issues = .{ .issues = example.issues[3..4] };
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = own });
    try expectEqualStrings("1", issuesRow((try j.modelOf(.ChangesView)).chrome.sidebar).badge.?);
    j.send(.@"area.select", .{ .area = .issues });
    // It forgot HEAD's files of the other, and reads its own.
    try expectEqualStrings("/r/other", (try j.request(.@"Op.ReadHeadFiles")).subject.?.repository.?);
    try j.readHeadFiles(&.{});
    try expectEqual(0, j.unresolved());
    const model = try j.issues();
    try expectEqualStrings("Issues", model.title);
    try expectEqual(.open, model.state);
    try expectEqual(null, model.issue);
    try j.expectIssueRows(&.{blocker_id});
}

// ---- writing the issues ----

const new_id = "a6000000-0000-4000-8000-000000000006";

/// `read` with `issue` first, the newest.
fn withNew(j: *Journey, read: t.Issues, issue: t.Issue) !t.Issues {
    const all = try j.arena.allocator().alloc(t.Issue, read.issues.len + 1);
    all[0] = issue;
    @memcpy(all[1..], read.issues);
    var out = read;
    out.issues = all;
    return out;
}

/// The ids of `links`, the issues of the detail's fields or the matches of a picker.
fn linkIds(j: *Journey, links: anytype) ![]const []const u8 {
    const ids = try j.arena.allocator().alloc([]const u8, links.len);
    for (ids, links) |*id, link| id.* = link.id;
    return ids;
}

/// The ids of the matches of `picker` the field holds.
fn pickedIds(j: *Journey, picker: t.IssuePicker) ![]const []const u8 {
    var ids: std.ArrayList([]const u8) = .empty;
    for (picker.matches) |match| if (match.picked) try ids.append(j.arena.allocator(), match.id);
    return ids.items;
}

test "New Issue opens a sheet whose title is needed, and the issue it writes is read again and selected" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.send(.@"issue.new.open", {});
    try j.expectStack(&.{ .IssuesView, .NewIssueDialog });
    const sheet = try j.modelOf(.NewIssueDialog);
    try expectEqualStrings("New Issue", sheet.title);
    try expectEqualStrings("Create Issue", sheet.primary);
    try expectEqual(2, sheet.labels.len);
    try expect(!sheet.labels[0].selected and !sheet.labels[1].selected);
    // The open milestones; the open issues under none that is done can be its parent, and every
    // issue can block it.
    try expectEqual(1, sheet.milestones.len);
    try expectEqualStrings("1.0", sheet.milestones[0].name);
    try expectEqualDeep(
        @as([]const []const u8, &.{ parent_id, sub_id, blocker_id }),
        try linkIds(j, sheet.parentPicker.matches),
    );
    try expectEqual(example.issues.len, sheet.blockerPicker.matches.len);
    // A field that holds none says so on its button.
    try expectEqualStrings("None", sheet.labelsHeld);
    try expectEqualStrings("None", sheet.refsHeld);
    try expectEqualStrings("None", sheet.parentHeld);
    try expectEqualStrings("None", sheet.blockedByHeld);

    // The title is needed: quiet while it was never typed, said once it was.
    var form = try j.form(.NewIssueDialog);
    try expect(!form.valid());
    try expectEqual(null, form.errors.title);
    j.edit(.{ .NewIssueDialog = .{ .title = "  " } });
    try expectEqualStrings("Required", (try j.form(.NewIssueDialog)).errors.title.?);
    j.edit(.{ .NewIssueDialog = .{ .title = "One\nTwo" } });
    try expectEqualStrings("Write the title on one line", (try j.form(.NewIssueDialog)).errors.title.?);
    // A new label has no comma; a milestone is an open one; a parent is no closed issue.
    j.edit(.{ .NewIssueDialog = .{
        .title = "  Rows show their labels ",
        .description = .{ .blocks = &.{
            .{ .kind = .heading, .level = 2, .runs = &.{.{ .text = "How" }} },
            .{ .kind = .paragraph, .runs = &.{
                .{ .text = "As " },
                .{ .text = "tokens", .bold = true },
                .{ .text = "." },
            } },
        } },
        .newLabels = &.{"a,b"},
        .milestone = old_id,
        .parent = closed_id,
        .blockedBy = &.{"gone"},
    } });
    form = try j.form(.NewIssueDialog);
    try expectEqualStrings("A label has no comma or line break", form.errors.newLabels.?);
    try expectEqualStrings("Not an open milestone", form.errors.milestone.?);
    try expectEqualStrings("An open issue can't be under a closed one", form.errors.parent.?);
    try expectEqualStrings("No such issue", form.errors.blockedBy.?);
    j.edit(.{ .NewIssueDialog = .{
        .labels = &.{1},
        .newLabels = &.{ "design", " ", "ui" },
        .milestone = next_id,
        .parent = parent_id,
        .blockedBy = &.{ blocker_id, blocker_id },
    } });
    try expect((try j.form(.NewIssueDialog)).valid());
    const picked = try j.modelOf(.NewIssueDialog);
    try expect(!picked.labels[0].selected and picked.labels[1].selected);
    try expect(picked.milestones[0].selected);
    // A button names what its field holds, in the field's order, apart by the language's separator.
    try expectEqualStrings("ui", picked.labelsHeld);
    j.edit(.{ .NewIssueDialog = .{ .labels = &.{ 0, 1 }, .refs = &.{ "main", "v0.9" }, .blockedBy = &.{blocker_id} } });
    const held = try j.modelOf(.NewIssueDialog);
    try expectEqualStrings("bug, ui", held.labelsHeld);
    try expectEqualStrings("main, v0.9", held.refsHeld);
    try expectEqualStrings("The list shows every issue", held.parentHeld);
    try expectEqualStrings("The library reads the issues", held.blockedByHeld);
    // A parent the issues read hold none of is none.
    j.edit(.{ .NewIssueDialog = .{ .parent = "gone" } });
    try expectEqualStrings("None", (try j.modelOf(.NewIssueDialog)).parentHeld);
    j.edit(.{ .NewIssueDialog = .{ .labels = &.{1}, .refs = &.{}, .parent = parent_id } });

    // The labels by their names, each once; a blank one is none.
    j.send(.@"dialog.submit", {});
    const request = try j.params(.@"Op.CreateIssue");
    try expectEqualStrings("Rows show their labels", request.title);
    // The description is written as Markdown, in the editor's spelling.
    try expectEqualStrings("## How\n\nAs **tokens**.", request.description);
    try expectEqualDeep(@as([]const []const u8, &.{ "design", "ui" }), request.labels);
    try expectEqualStrings(next_id, request.milestone.?);
    try expectEqualStrings(parent_id, request.parent.?);
    try expectEqualDeep(@as([]const []const u8, &.{blocker_id}), request.blockedBy);
    try expectEqualStrings("Creating the issue\u{2026}", (try j.busy()).?);
    try j.answer(.@"Op.CreateIssue", .{ .@"Git.CreateIssue" = .{ .id = new_id } });
    // The issues are read again, and the issue made is selected.
    try expectEqualStrings("Reading the issues\u{2026}", (try j.busy()).?);
    try j.expectStack(&.{ .IssuesView, .NewIssueDialog });
    const made: t.Issue = .{
        .id = new_id,
        .shortId = "a600000",
        .title = "Rows show their labels",
        .state = .open,
        .labels = &.{1},
        .milestone = next_id,
        .parent = parent_id,
        .blockedBy = &.{blocker_id},
        // Written after the issues of the example, it is the newest.
        .author = .{ .name = ada.name, .email = ada.email, .time = grace.time, .offset = ada.offset },
        .description = "As tokens.",
    };
    try j.answer(.@"Op.CreateIssue", .{ .@"Git.Issues" = try withNew(j, example, made) });
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{.IssuesView});
    const model = try j.issues();
    try expectEqualStrings(new_id, model.issue.?.id);
    try expectEqualStrings("4", issuesRow(model.chrome.sidebar).badge.?);
    try j.expectIssueRows(&.{ parent_id, new_id, sub_id, blocker_id });

    // Cancel closes the sheet, which writes nothing.
    j.send(.@"issue.new.open", {});
    j.send(.@"dialog.cancel", {});
    try j.expectStack(&.{.IssuesView});
    try expectEqual(0, j.unresolved());
}

test "a parent and a blocker are found by typing some of a title or of an id, the closest first" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.send(.@"issue.new.open", {});
    // Nothing typed: every issue the field can take, in the list's order, Parent's after None.
    var sheet = try j.modelOf(.NewIssueDialog);
    try expect(sheet.parentPicker.none and !sheet.blockerPicker.none);
    try expectEqual(null, sheet.parentPicker.empty);
    try expectEqual(0, (try pickedIds(j, sheet.parentPicker)).len);
    try expectEqualStrings("None", sheet.parentHeld);
    // The characters of a title in their order: one that starts with them, then one that holds them
    // where a word starts, earlier, then later, then one that holds them apart.
    j.edit(.{ .NewIssueDialog = .{ .parentSearch = " rows " } });
    sheet = try j.modelOf(.NewIssueDialog);
    try expectEqualDeep(@as([]const []const u8, &.{sub_id}), try linkIds(j, sheet.parentPicker.matches));
    try expect(!sheet.parentPicker.none);
    j.edit(.{ .NewIssueDialog = .{ .parentSearch = "IS" } });
    try expectEqualDeep(
        @as([]const []const u8, &.{ parent_id, blocker_id, sub_id }),
        try linkIds(j, (try j.modelOf(.NewIssueDialog)).parentPicker.matches),
    );
    // An id that starts with them, with a `#` or not; nothing that matches says so.
    j.edit(.{ .NewIssueDialog = .{ .blockedBySearch = "#A5" } });
    sheet = try j.modelOf(.NewIssueDialog);
    try expectEqualDeep(@as([]const []const u8, &.{closed_id}), try linkIds(j, sheet.blockerPicker.matches));
    j.edit(.{ .NewIssueDialog = .{ .parentSearch = "zzz" } });
    sheet = try j.modelOf(.NewIssueDialog);
    try expectEqual(0, sheet.parentPicker.matches.len);
    try expectEqualStrings("No issue matches", sheet.parentPicker.empty.?);
    // What the fields hold is checked, and named for the buttons that open the pickers.
    j.edit(.{ .NewIssueDialog = .{
        .parentSearch = "",
        .blockedBySearch = "",
        .parent = sub_id,
        .blockedBy = &.{ blocker_id, "gone" },
    } });
    sheet = try j.modelOf(.NewIssueDialog);
    try expectEqualDeep(@as([]const []const u8, &.{sub_id}), try pickedIds(j, sheet.parentPicker));
    try expectEqualDeep(@as([]const []const u8, &.{blocker_id}), try pickedIds(j, sheet.blockerPicker));
    try expectEqualStrings("Rows nest under their parents", sheet.parentHeld);
    try expectEqualStrings("The library reads the issues", sheet.blockedByHeld);
    j.send(.@"dialog.cancel", {});

    // The detail finds them the same way, of what it can take, and another issue selected
    // empties its search fields.
    j.send(.@"issue.select", .{ .issue = sub_id });
    j.edit(.{ .IssueForm = .{ .parentSearch = "lib", .blockedBySearch = "done" } });
    var detail = (try j.issues()).issue.?;
    try expectEqualDeep(@as([]const []const u8, &.{blocker_id}), try linkIds(j, detail.parentPicker.matches));
    try expectEqualDeep(@as([]const []const u8, &.{done_sub_id}), try linkIds(j, detail.blockerPicker.matches));
    // It can't be its own parent, nor that of what is under it.
    j.edit(.{ .IssueForm = .{ .parentSearch = "rows" } });
    detail = (try j.issues()).issue.?;
    try expectEqual(0, detail.parentPicker.matches.len);
    try expectEqualStrings("No issue matches", detail.parentPicker.empty.?);
    j.send(.@"issue.select", .{ .issue = parent_id });
    const form = (try j.form(.IssueForm)).fields;
    try expectEqual(null, form.parentSearch);
    try expectEqual(null, form.blockedBySearch);
}

test "a write that fails reads the issues again, and says why; with no identity, as git says it" {
    const j = try Journey.showingIssues(.{ .workflowStates = &.{"backlog"} });
    defer j.destroy();
    // The detail's button of "No issues yet" opens the sheet as the toolbar's does.
    try expectEqualStrings("No issues yet", (try j.issues()).placeholder.?);
    j.send(.@"issue.new.open", {});
    j.edit(.{ .NewIssueDialog = .{ .title = "The first issue" } });
    j.send(.@"dialog.submit", {});
    const unknown = "Author identity unknown\n\n*** Please tell me who you are.";
    try j.fail(.@"Op.CreateIssue", .{ .name = .@"Git.Failed", .cause = unknown });
    // Another may have written one meanwhile: the issues are read again, and the call fails then.
    _ = try j.step(.@"Op.CreateIssue", .@"Git.Issues");
    try j.answer(.@"Op.CreateIssue", .{ .@"Git.Issues" = example });
    try j.expectStack(&.{ .IssuesView, .NewIssueDialog, .ErrorDialog });
    const shown = try j.modelOf(.ErrorDialog);
    try expectEqualStrings("Couldn't Create the Issue", shown.title);
    try expectEqualStrings(unknown, shown.message);
    try expectEqualStrings("3", issuesRow((try j.issues()).chrome.sidebar).badge.?);
    // The sheet keeps what was typed.
    j.send(.@"dialog.cancel", {});
    try j.expectStack(&.{ .IssuesView, .NewIssueDialog });
    try expectEqualStrings("The first issue", (try j.form(.NewIssueDialog)).fields.title.?);

    // A read after a write that failed fails with the write's error.
    j.send(.@"dialog.submit", {});
    try j.fail(.@"Op.CreateIssue", .{ .name = .@"Git.Failed", .cause = "the referenced issue doesn't exist" });
    try j.fail(.@"Op.CreateIssue", .{ .name = .@"Git.Failed", .cause = "git issue said no" });
    try expectEqualStrings("the referenced issue doesn't exist", (try j.modelOf(.ErrorDialog)).message);
    j.send(.@"dialog.cancel", {});
    // A read after a write that ended that fails ends the call: the sheet closes, and the issues
    // read stay. The write's report comes again once the call reads, and is refused as stale.
    j.send(.@"dialog.submit", {});
    try j.answerTwice(.@"Op.CreateIssue", .{ .@"Git.CreateIssue" = .{ .id = new_id } });
    try j.fail(.@"Op.CreateIssue", .{ .name = .@"Git.Failed", .cause = "git issue said no" });
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{.IssuesView});
    try expectEqualStrings("3", issuesRow((try j.issues()).chrome.sidebar).badge.?);
}

test "a read while the sheet is open keeps its labels by their names" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.send(.@"issue.new.open", {});
    j.edit(.{ .NewIssueDialog = .{ .title = "Labels move", .labels = &.{ 0, 1 } } });
    // `git issue` gave an issue the label `api`, before the others, and took `bug` off every one.
    var changed = example.issues[0..].*;
    changed[0].labels = &.{ 0, 1 };
    changed[1].labels = &.{};
    const moved: t.Issues = .{
        .issues = &changed,
        .milestones = example.milestones,
        .labels = &.{ "api", "ui" },
        .workflowStates = example.workflowStates,
    };
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = moved });
    const form = (try j.form(.NewIssueDialog)).fields;
    try expectEqualDeep(@as([]const u32, &.{1}), form.labels.?);
    try expectEqualDeep(@as([]const []const u8, &.{"bug"}), form.newLabels.?);
    const sheet = try j.modelOf(.NewIssueDialog);
    try expect(!sheet.labels[0].selected and sheet.labels[1].selected);
    j.send(.@"dialog.submit", {});
    try expectEqualDeep(
        @as([]const []const u8, &.{ "bug", "ui" }),
        (try j.params(.@"Op.CreateIssue")).labels,
    );
}

/// A session with the area Issues shown and `id` selected, which no commit names.
fn selected(id: []const u8) !*Journey {
    const j = try Journey.showingIssues(example);
    errdefer j.destroy();
    j.send(.@"issue.select", .{ .issue = id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    return j;
}

/// The change the newest call of `Op.EditIssue` writes.
fn change(j: *Journey) !t.IssueChange {
    return changeOf(j, .@"Op.EditIssue");
}

/// The change the newest call of `op`, which writes one, writes.
fn changeOf(j: *Journey, comptime op: M.Operation) !t.IssueChange {
    return (try j.params(op)).change;
}

test "the title and the description are edited in place, and the title is needed" {
    const j = try selected(parent_id);
    defer j.destroy();
    try expect(!(try j.issues()).issue.?.editingTitle);
    // Begun, the field holds the title as it is.
    j.send(.@"issue.text.edit", .{ .issueText = .title });
    try expect((try j.issues()).issue.?.editingTitle);
    try expectEqualStrings("The list shows every issue", (try j.form(.IssueForm)).fields.title.?);
    try expect(try j.can(.@"issue.title.save"));
    j.edit(.{ .IssueForm = .{ .title = " " } });
    try expectEqualStrings("Required", (try j.form(.IssueForm)).errors.title.?);
    // Save of a title that is not valid is withheld, with the field's error as its reason: the
    // title stays in its field, and nothing is written.
    try expectEqualStrings("Required", (try j.withheld(.@"issue.title.save")).?.why);
    try expectEqual(0, j.unresolved());
    try expect((try j.issues()).issue.?.editingTitle);
    j.edit(.{ .IssueForm = .{ .title = "One\nline" } });
    try expectEqualStrings((try j.form(.IssueForm)).errors.title.?, (try j.withheld(.@"issue.title.save")).?.why);
    j.edit(.{ .IssueForm = .{ .title = "  Every issue is a row " } });
    try expect(try j.can(.@"issue.title.save"));
    j.send(.@"issue.title.save", {});
    try expectEqualStrings(parent_id, (try j.params(.@"Op.EditIssue")).issue);
    try expectEqualStrings("Every issue is a row", (try change(j)).title);
    try expectEqualStrings("Changing the issue\u{2026}", (try j.busy()).?);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    var renamed = example.issues[0..].*;
    renamed[0].title = "Every issue is a row";
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = .{
        .issues = &renamed,
        .milestones = example.milestones,
        .labels = example.labels,
        .workflowStates = example.workflowStates,
    } });
    try expectEqual(0, j.unresolved());
    // Written, the edit ends, and the detail shows what was read.
    const detail = (try j.issues()).issue.?;
    try expect(!detail.editingTitle);
    try expectEqualStrings("Every issue is a row", detail.title);
    try expectEqual(null, (try j.form(.IssueForm)).fields.title);

    // The description, which Cancel ends unwritten; another issue selected ends an edit too.
    j.send(.@"issue.text.edit", .{ .issueText = .description });
    const read = (try j.form(.IssueForm)).fields.description.?.blocks;
    try expectEqual(1, read.len);
    try expectEqual(.paragraph, read[0].kind);
    try expectEqual(0, read[0].readFrom.?);
    try expectEqualStrings("Each row is an issue.", read[0].runs[0].text);
    j.edit(.{ .IssueForm = .{ .description = j.plain("Rows.") } });
    j.send(.@"issue.text.cancel", .{ .issueText = .description });
    try expect(!(try j.issues()).issue.?.editingDescription);
    try expectEqual(null, (try j.form(.IssueForm)).fields.description);
    j.send(.@"issue.text.edit", .{ .issueText = .description });
    j.send(.@"issue.select", .{ .issue = sub_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expect(!(try j.issues()).issue.?.editingDescription);
    try expectEqual(null, (try j.form(.IssueForm)).fields.description);
    // A save of a text not edited does nothing, and says nothing.
    j.send(.@"issue.description.save", {});
    try expectEqual(0, j.unresolved());
    j.send(.@"issue.title.save", {});
    try expectEqual(0, j.unresolved());
    j.send(.@"issue.text.edit", .{ .issueText = .description });
    j.edit(.{ .IssueForm = .{ .description = j.plain("Under its parent.") } });
    // The title edited beside it and wrong withholds no Save of the description.
    j.send(.@"issue.text.edit", .{ .issueText = .title });
    j.edit(.{ .IssueForm = .{ .title = "" } });
    try expectEqualStrings("Required", (try j.withheld(.@"issue.title.save")).?.why);
    try expect(try j.can(.@"issue.description.save"));
    j.send(.@"issue.description.save", {});
    try expectEqualStrings("Under its parent.", (try change(j)).description.text);
}

test "the labels, the milestone, the parent and the blockers are changed as they are picked" {
    const j = try selected(sub_id);
    defer j.destroy();
    // What the menus offer: the open milestones; no parent under it or done; no blocker it blocks.
    const detail = (try j.issues()).issue.?;
    try expectEqual(1, detail.milestones.len);
    try expect(detail.milestones[0].selected);
    try expectEqualDeep(
        @as([]const []const u8, &.{ parent_id, blocker_id }),
        try linkIds(j, detail.parentPicker.matches),
    );
    try expectEqualDeep(
        @as([]const []const u8, &.{ parent_id, done_sub_id, blocker_id, closed_id }),
        try linkIds(j, detail.blockerPicker.matches),
    );
    try expectEqualDeep(@as([]const []const u8, &.{parent_id}), try pickedIds(j, detail.parentPicker));
    try expectEqualDeep(@as([]const []const u8, &.{blocker_id}), try pickedIds(j, detail.blockerPicker));
    // A label given, by its name: `ui` on.
    j.send(.@"issue.label.toggle", .{ .label = 1 });
    const labels = (try change(j)).labels;
    try expectEqualDeep(@as([]const []const u8, &.{"ui"}), labels.add);
    try expectEqual(0, labels.remove.len);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = example });
    // A milestone, none, a parent, none.
    j.send(.@"issue.milestone", .{ .milestone = null });
    try expectEqual(null, (try change(j)).milestone.id);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = example });
    j.send(.@"issue.parent", .{ .parent = blocker_id });
    try expectEqualStrings(blocker_id, (try change(j)).parent.id.?);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = example });
    // The blockers: the one it has stays, another is added.
    j.send(.@"issue.blocker.toggle", .{ .blocker = closed_id });
    const blockers = (try change(j)).blockedBy;
    try expectEqualDeep(@as([]const []const u8, &.{closed_id}), blockers.add);
    try expectEqual(0, blockers.remove.len);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = example });

    // What can't be written does nothing, and says nothing: a label that is not there, a milestone
    // that is done, a parent under it, and a blocker it blocks.
    j.send(.@"issue.label.toggle", .{ .label = 9 });
    j.send(.@"issue.milestone", .{ .milestone = old_id });
    j.send(.@"issue.parent", .{ .parent = sub_id });
    j.send(.@"issue.select", .{ .issue = blocker_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    j.send(.@"issue.blocker.toggle", .{ .blocker = sub_id });
    try expectEqual(0, j.unresolved());
}

/// The names the matches of `picker` give, and those of them the field holds.
fn refNames(j: *Journey, picker: t.RefPicker) ![2][]const []const u8 {
    var all: std.ArrayList([]const u8) = .empty;
    var picked: std.ArrayList([]const u8) = .empty;
    for (picker.matches) |match| {
        try all.append(j.arena.allocator(), match.name);
        if (match.picked) try picked.append(j.arena.allocator(), match.name);
    }
    return .{ all.items, picked.items };
}

/// The example's issues with the open sub-issue about the branch `feature-x`, the tag `v1.0` by its
/// whole ref, and a name the repository has none of.
const about_refs: t.Issues = .{
    .issues = &.{
        example.issues[0],
        about: {
            var sub = example.issues[1];
            sub.refs = &.{
                .{ .name = "feature-x", .there = true },
                .{ .name = "refs/tags/v1.0", .there = true },
                .{ .name = "old-idea" },
            };
            break :about sub;
        },
        example.issues[2],
        example.issues[3],
        example.issues[4],
    },
    .milestones = example.milestones,
    .labels = example.labels,
    .workflowStates = example.workflowStates,
    .refs = example.refs,
};

test "the branches and tags an issue is about are picked of the repository's, and given and taken away" {
    const j = try Journey.showingIssues(about_refs);
    defer j.destroy();
    j.send(.@"issue.select", .{ .issue = sub_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });

    // The local branches, the remotes', the tags, then a name it is about the repository has none
    // of; those it is about by the names it gives, and no name with a comma.
    var detail = (try j.issues()).issue.?;
    var names = try refNames(j, detail.refPicker);
    try expectEqualDeep(@as([]const []const u8, &.{
        "feature-x",      "main",     "origin/feature-x", "origin/main", "v0.9",
        "refs/tags/v1.0", "old-idea",
    }), names[0]);
    try expectEqualDeep(@as([]const []const u8, &.{ "feature-x", "refs/tags/v1.0", "old-idea" }), names[1]);
    try expectEqual(t.RefKind.remoteBranch, detail.refPicker.matches[3].kind.?);
    try expectEqual(t.RefKind.tag, detail.refPicker.matches[4].kind.?);
    try expectEqual(null, detail.refPicker.matches[6].kind);
    // Each names its kind in words, which VoiceOver reads; the one the repository has none of, none.
    try expectEqualStrings("Branch", detail.refPicker.matches[0].kindLabel.?);
    try expectEqualStrings("Remote branch", detail.refPicker.matches[3].kindLabel.?);
    try expectEqualStrings("Tag", detail.refPicker.matches[4].kindLabel.?);
    try expectEqual(null, detail.refPicker.matches[6].kindLabel);
    // That one says the repository has none of it, as the detail's does; the others say nothing.
    try expectEqualStrings(plain(.english, .about_ref_missing), detail.refPicker.matches[6].missing.?);
    try expectEqual(null, detail.refPicker.matches[3].missing);
    try expectEqual(null, detail.refPicker.empty);
    // Some characters of a name narrow them, the closest first; none that matches says so.
    j.edit(.{ .IssueForm = .{ .refsSearch = " origin " } });
    names = try refNames(j, (try j.issues()).issue.?.refPicker);
    try expectEqualDeep(@as([]const []const u8, &.{ "origin/feature-x", "origin/main" }), names[0]);
    j.edit(.{ .IssueForm = .{ .refsSearch = "zzz" } });
    detail = (try j.issues()).issue.?;
    try expectEqual(0, detail.refPicker.matches.len);
    try expectEqualStrings("No branch or tag matches", detail.refPicker.empty.?);

    // Given and taken away by their names: a remote's branch comes; a tag it is about by its whole
    // ref goes by the name the picker gives it.
    j.send(.@"issue.ref.toggle", .{ .ref = "origin/main" });
    try expectEqualDeep(@as([]const []const u8, &.{"origin/main"}), (try change(j)).refs.add);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = about_refs });
    j.send(.@"issue.ref.toggle", .{ .ref = "refs/tags/v1.0" });
    const refs = (try change(j)).refs;
    try expectEqual(0, refs.add.len);
    try expectEqualDeep(@as([]const []const u8, &.{"refs/tags/v1.0"}), refs.remove);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = about_refs });

    // What can't be written does nothing, and says nothing: a name the repository has none of, and
    // a name with a comma.
    j.send(.@"issue.ref.toggle", .{ .ref = "nope" });
    j.send(.@"issue.ref.toggle", .{ .ref = "a,b" });
    try expectEqual(0, j.unresolved());

    // An issue about none is offered every one, and another issue selected empties the search.
    j.send(.@"issue.select", .{ .issue = blocker_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expectEqual(null, (try j.form(.IssueForm)).fields.refsSearch);
    names = try refNames(j, (try j.issues()).issue.?.refPicker);
    try expectEqualDeep(@as([]const []const u8, &.{
        "feature-x", "main", "origin/feature-x", "origin/main", "v0.9", "v1.0",
    }), names[0]);
    try expectEqual(0, names[1].len);
    j.send(.@"issue.ref.toggle", .{ .ref = "v1.0" });
    try expectEqualDeep(@as([]const []const u8, &.{"v1.0"}), (try change(j)).refs.add);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = about_refs });
    try expectEqual(0, j.unresolved());
}

test "a new issue is about the branches and tags its sheet picks of the repository's" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.send(.@"issue.new.open", {});
    var sheet = try j.modelOf(.NewIssueDialog);
    const offered = try refNames(j, sheet.refPicker);
    try expectEqualDeep(@as([]const []const u8, &.{
        "feature-x", "main", "origin/feature-x", "origin/main", "v0.9", "v1.0",
    }), offered[0]);
    try expectEqual(0, offered[1].len);
    // A name the repository has none of, and a name with a comma, are refused.
    j.edit(.{ .NewIssueDialog = .{ .title = "Rows", .refs = &.{"nope"} } });
    try expectEqualStrings("No such branch or tag", (try j.form(.NewIssueDialog)).errors.refs.?);
    j.edit(.{ .NewIssueDialog = .{ .refs = &.{"a,b"} } });
    try expectEqualStrings("A name with a comma can't be written", (try j.form(.NewIssueDialog)).errors.refs.?);
    // Those picked are named for the button that opens the picker, and checked in it.
    j.edit(.{ .NewIssueDialog = .{ .refs = &.{ "origin/main", "main", "origin/main" }, .refsSearch = "main" } });
    try expect((try j.form(.NewIssueDialog)).valid());
    sheet = try j.modelOf(.NewIssueDialog);
    try expectEqualStrings("origin/main, main", sheet.refsHeld);
    for (sheet.refPicker.matches) |match| if (match.picked) try expectEqual(null, match.missing);
    const names = try refNames(j, sheet.refPicker);
    try expectEqualDeep(@as([]const []const u8, &.{ "main", "origin/main" }), names[0]);
    try expectEqualDeep(@as([]const []const u8, &.{ "main", "origin/main" }), names[1]);
    // Written in the field's order, each once.
    j.send(.@"dialog.submit", {});
    try expectEqualDeep(
        @as([]const []const u8, &.{ "origin/main", "main" }),
        (try j.params(.@"Op.CreateIssue")).refs,
    );
}

/// The items of the change the newest call of `Op.EditIssue` writes, given and taken away.
fn toggledItems(j: *Journey) !t.Additions {
    return switch (try change(j)) {
        .labels, .refs, .blockedBy => |both| both,
        else => error.TestUnexpectedResult,
    };
}

/// The newest call of `Op.EditIssue` is done, and read the issues `read`.
fn wrote(j: *Journey, read: t.Issues) !void {
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = read });
}

test "an item picked of the labels, the branches and tags or the blockers of an issue is given or taken away alone" {
    const j = try Journey.showingIssues(about_refs);
    defer j.destroy();
    j.send(.@"issue.select", .{ .issue = sub_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });

    // The sub-issue has `bug`: picked, it goes; `ui` comes.
    j.send(.@"issue.label.toggle", .{ .label = 0 });
    var items = try toggledItems(j);
    try expectEqualDeep(@as([]const []const u8, &.{"bug"}), items.remove);
    try expectEqual(0, items.add.len);
    try expect((try change(j)) == .labels);
    try wrote(j, about_refs);
    j.send(.@"issue.label.toggle", .{ .label = 1 });
    items = try toggledItems(j);
    try expectEqualDeep(@as([]const []const u8, &.{"ui"}), items.add);
    try expectEqual(0, items.remove.len);
    try wrote(j, about_refs);
    // A name it is about goes, though the repository has none of it; another comes.
    j.send(.@"issue.ref.toggle", .{ .ref = "old-idea" });
    items = try toggledItems(j);
    try expect((try change(j)) == .refs);
    try expectEqualDeep(@as([]const []const u8, &.{"old-idea"}), items.remove);
    try wrote(j, about_refs);
    j.send(.@"issue.ref.toggle", .{ .ref = "v0.9" });
    try expectEqualDeep(@as([]const []const u8, &.{"v0.9"}), (try toggledItems(j)).add);
    try wrote(j, about_refs);
    // The issue that blocks it no more, and another that blocks it.
    j.send(.@"issue.blocker.toggle", .{ .blocker = blocker_id });
    try expect((try change(j)) == .blockedBy);
    try expectEqualDeep(@as([]const []const u8, &.{blocker_id}), (try toggledItems(j)).remove);
    try wrote(j, about_refs);
    j.send(.@"issue.blocker.toggle", .{ .blocker = closed_id });
    try expectEqualDeep(@as([]const []const u8, &.{closed_id}), (try toggledItems(j)).add);
    try wrote(j, about_refs);

    // What can't be written does nothing, and says nothing: a label that is not there, a name the
    // repository has none of, a name with a comma, the issue itself, and one that is not there.
    j.send(.@"issue.label.toggle", .{ .label = 9 });
    j.send(.@"issue.ref.toggle", .{ .ref = "nope" });
    j.send(.@"issue.ref.toggle", .{ .ref = "a,b" });
    j.send(.@"issue.blocker.toggle", .{ .blocker = sub_id });
    j.send(.@"issue.blocker.toggle", .{ .blocker = "gone" });
    try expectEqual(0, j.unresolved());
}

test "an item picked of the labels, the branches and tags or the blockers of the sheet New Issue toggles alone" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.send(.@"issue.new.open", {});
    j.edit(.{ .NewIssueDialog = .{ .title = "Rows" } });

    // A label picked is held, last; picked again, it is held no more.
    j.send(.@"issue.new.label.toggle", .{ .label = 1 });
    j.send(.@"issue.new.label.toggle", .{ .label = 0 });
    try expectEqualDeep(@as([]const u32, &.{ 1, 0 }), (try j.form(.NewIssueDialog)).fields.labels.?);
    try expectEqualStrings("bug, ui", (try j.modelOf(.NewIssueDialog)).labelsHeld);
    j.send(.@"issue.new.label.toggle", .{ .label = 1 });
    try expectEqualDeep(@as([]const u32, &.{0}), (try j.form(.NewIssueDialog)).fields.labels.?);
    // So is a branch or a tag, by its name.
    j.send(.@"issue.new.ref.toggle", .{ .ref = "main" });
    j.send(.@"issue.new.ref.toggle", .{ .ref = "v0.9" });
    try expectEqualStrings("main, v0.9", (try j.modelOf(.NewIssueDialog)).refsHeld);
    j.send(.@"issue.new.ref.toggle", .{ .ref = "main" });
    try expectEqualDeep(@as([]const []const u8, &.{"v0.9"}), (try j.form(.NewIssueDialog)).fields.refs.?);
    // And an issue that blocks it, by its id; one the field holds twice goes, every time, and comes
    // back once.
    j.edit(.{ .NewIssueDialog = .{ .blockedBy = &.{ blocker_id, blocker_id } } });
    j.send(.@"issue.new.blocker.toggle", .{ .blocker = blocker_id });
    try expectEqual(0, (try j.form(.NewIssueDialog)).fields.blockedBy.?.len);
    j.send(.@"issue.new.blocker.toggle", .{ .blocker = closed_id });
    j.send(.@"issue.new.blocker.toggle", .{ .blocker = blocker_id });
    try expectEqualDeep(
        @as([]const []const u8, &.{ closed_id, blocker_id }),
        (try j.form(.NewIssueDialog)).fields.blockedBy.?,
    );
    try expectEqualStrings(
        "A milestone shows its progress, The library reads the issues",
        (try j.modelOf(.NewIssueDialog)).blockedByHeld,
    );

    // What the issue can't take changes nothing, and says nothing: a label that is not there, a
    // name the repository has none of, a name with a comma, and an issue that is not there.
    j.send(.@"issue.new.label.toggle", .{ .label = 9 });
    j.send(.@"issue.new.ref.toggle", .{ .ref = "nope" });
    j.send(.@"issue.new.ref.toggle", .{ .ref = "a,b" });
    j.send(.@"issue.new.blocker.toggle", .{ .blocker = "gone" });
    const form = try j.form(.NewIssueDialog);
    try expectEqualDeep(@as([]const u32, &.{0}), form.fields.labels.?);
    try expectEqualDeep(@as([]const []const u8, &.{"v0.9"}), form.fields.refs.?);
    try expectEqual(2, form.fields.blockedBy.?.len);
    try expect(form.valid());

    // The names of new labels typed are held without the white space around them, once, and none
    // blank.
    j.edit(.{ .NewIssueDialog = .{ .newLabels = &.{ " design ", "", "  ", "ui", "design" } } });
    try expectEqualDeep(
        @as([]const []const u8, &.{ "design", "ui" }),
        (try j.form(.NewIssueDialog)).fields.newLabels.?,
    );
    j.send(.@"dialog.submit", {});
    const request = try j.params(.@"Op.CreateIssue");
    try expectEqualDeep(@as([]const []const u8, &.{ "bug", "design", "ui" }), request.labels);
    try expectEqualDeep(@as([]const []const u8, &.{"v0.9"}), request.refs);
    try expectEqualDeep(@as([]const []const u8, &.{ closed_id, blocker_id }), request.blockedBy);
}

test "a tag on a commit that is not loaded is picked, as the issues are read with every tag" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    // The commits loaded are HEAD's alone, tagged `v1.0`; `v0.9` is on an older one.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{ .commits = &.{
        .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{"v1.0"} },
    } }) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = example });
    j.send(.@"issue.select", .{ .issue = blocker_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    j.edit(.{ .IssueForm = .{ .refsSearch = "v0.9" } });
    const matches = (try j.issues()).issue.?.refPicker.matches;
    try expectEqual(1, matches.len);
    try expectEqualStrings("v0.9", matches[0].name);
    try expectEqual(t.RefKind.tag, matches[0].kind.?);
    j.send(.@"issue.ref.toggle", .{ .ref = "v0.9" });
    try expectEqualDeep(@as([]const []const u8, &.{"v0.9"}), (try change(j)).refs.add);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = example });

    // Issues read after the tag was deleted offer it no more, and a pick of it does nothing.
    var kept: std.ArrayList(t.KnownRef) = .empty;
    for (example.refs) |ref| if (!std.mem.eql(u8, ref.name, "v0.9")) try kept.append(j.arena.allocator(), ref);
    var untagged = example;
    untagged.refs = kept.items;
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = untagged });
    try expectEqual(0, (try j.issues()).issue.?.refPicker.matches.len);
    j.send(.@"issue.ref.toggle", .{ .ref = "v0.9" });
    try expectEqual(0, j.unresolved());
}

/// The workflow state the detail of the issue selected offers by `name`.
fn workflowOption(j: *Journey, name: []const u8) !t.WorkflowOption {
    for ((try j.issues()).issue.?.workflowStates) |option| if (std.mem.eql(u8, option.name, name)) return option;
    return error.TestUnexpectedResult;
}

/// `read` with the issue `id` in the workflow state at `workflow`.
fn inState(j: *Journey, read: t.Issues, id: []const u8, workflow: u32) !t.Issues {
    const all = try j.arena.allocator().dupe(t.Issue, read.issues);
    for (all) |*issue| if (std.mem.eql(u8, issue.id, id)) {
        issue.workflow = workflow;
    };
    var out = read;
    out.issues = all;
    return out;
}

test "the issue selected in the list moves to another workflow state by Move to and by its detail's pop-up" {
    var read = example;
    read.configuredStates = 2;
    const j = try Journey.showingIssues(read);
    defer j.destroy();
    j.send(.@"issue.select", .{ .issue = blocker_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expectEqual(.list, (try j.issues()).layout);
    // The board's columns, its own checked: each other one moves it there, last.
    const states = (try j.issues()).issue.?.workflowStates;
    try expectEqual(3, states.len);
    for (states, [_][]const u8{ "backlog", "in-progress", M.texts.en.done_work }) |option, name|
        try expectEqualStrings(name, option.name);
    try expect(states[0].selected and states[0].move == null);
    try expect(!states[1].selected and !states[1].done);
    try expect(states[2].done);
    try expectEqualDeep(t.IssueMoveChoice{ .issue = blocker_id, .column = 2 }, states[2].move.?);

    // Issue › Move to › in-progress: the move its item sends.
    j.send(.@"issue.move", (try workflowOption(j, "in-progress")).move.?);
    const to = (try change(j)).move;
    try expectEqualStrings("in-progress", to.to.workflow);
    try expectEqual(.last, to.place);
    // While it is written, the detail shows it where it goes, its pop-up's choice too.
    try expect((try workflowOption(j, "in-progress")).selected);
    try expect((try workflowOption(j, "backlog")).move != null);
    try expectEqualStrings("backlog", (try j.issues()).issue.?.workflow.?);
    try expectEqualStrings("in-progress", (try j.issues()).issue.?.column);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    read = try inState(j, read, blocker_id, 1);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = read });
    try expectEqualStrings("in-progress", (try j.issues()).issue.?.workflow.?);
    try expectEqual(0, j.unresolved());

    // The pop-up of the state of another issue in the backlog, in its detail.
    j.send(.@"issue.select", .{ .issue = sub_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    j.send(.@"issue.move", (try workflowOption(j, "in-progress")).move.?);
    try expectEqualStrings(sub_id, (try j.params(.@"Op.EditIssue")).issue);
    try expectEqualStrings("in-progress", (try change(j)).move.to.workflow);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = try inState(j, read, sub_id, 1) });
    try expectEqualStrings("in-progress", (try j.issues()).issue.?.workflow.?);
    try expectEqual(0, j.unresolved());

    // A parent with an open sub-issue is not done: Done offers it nothing.
    j.send(.@"issue.select", .{ .issue = parent_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expectEqual(null, (try workflowOption(j, M.texts.en.done_work)).move);
}

test "a description another edited since it was read is not written over, and the field keeps mine" {
    var edited_once = example.issues[0..].*;
    edited_once[0].descriptionEdits = 1;
    const j = try Journey.showingIssues(.{
        .issues = &edited_once,
        .milestones = example.milestones,
        .labels = example.labels,
        .workflowStates = example.workflowStates,
    });
    defer j.destroy();
    j.send(.@"issue.select", .{ .issue = parent_id });
    j.send(.@"issue.text.edit", .{ .issueText = .description });
    // Another edits it meanwhile, which a refresh reads: the edit expects it as it was begun.
    var edited_twice = edited_once;
    edited_twice[0].description = "Theirs.";
    edited_twice[0].descriptionEdits = 2;
    const theirs: t.Issues = .{
        .issues = &edited_twice,
        .milestones = example.milestones,
        .labels = example.labels,
        .workflowStates = example.workflowStates,
    };
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = theirs });
    j.edit(.{ .IssueForm = .{ .description = j.plain("Mine.") } });
    j.send(.@"issue.description.save", {});
    try expectEqual(1, (try change(j)).description.edits);
    try j.fail(.@"Op.EditIssue", .{ .name = .@"Issue.Changed", .cause = "the issue changed since it was read" });
    // The issues are read again, and the call fails then, worded for the person.
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = theirs });
    const said = try j.modelOf(.ErrorDialog);
    try expectEqualStrings("Couldn't Change the Issue", said.title);
    try expectEqualStrings(plain(.english, .description_changed), said.message);
    j.send(.@"dialog.cancel", {});
    // The detail shows their text, says why, and the field keeps mine.
    const detail = (try j.issues()).issue.?;
    try expect(detail.editingDescription);
    try expectEqualStrings("Theirs.", detail.description);
    try expectEqualStrings(plain(.english, .description_changed), detail.descriptionChanged.?);
    try expectEqualStrings("Mine.", (try j.form(.IssueForm)).fields.description.?.blocks[0].runs[0].text);
    // Saved again, it writes mine over theirs, which the person has seen.
    j.send(.@"issue.description.save", {});
    try expectEqual(2, (try change(j)).description.edits);
    try expectEqualStrings("Mine.", (try change(j)).description.text);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = theirs });
    const done = (try j.issues()).issue.?;
    try expect(!done.editingDescription);
    try expectEqual(null, done.descriptionChanged);

    // A change of the labels applies as it is, whatever changed meanwhile: it expects nothing.
    j.send(.@"issue.label.toggle", .{ .label = 0 });
    try expectEqualDeep(@as([]const []const u8, &.{"bug"}), (try change(j)).labels.add);
}

/// The issues of `example`, the parent's description `text`, edited `edits` times.
fn describedAs(issues_of: *[example.issues.len]t.Issue, text: []const u8, edits: u32) t.Issues {
    issues_of.* = example.issues[0..].*;
    issues_of[0].description = text;
    issues_of[0].descriptionEdits = edits;
    return .{
        .issues = issues_of,
        .milestones = example.milestones,
        .labels = example.labels,
        .workflowStates = example.workflowStates,
    };
}

test "a description is edited as a document: a block edited is written anew, the others as they were" {
    const as_read = "First _one_.\n\n* a\n* b\n\nLast _one_.\n";
    var issues_of: [example.issues.len]t.Issue = undefined;
    const j = try Journey.showingIssues(describedAs(&issues_of, as_read, 0));
    defer j.destroy();
    j.send(.@"issue.select", .{ .issue = parent_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    // The model has the Markdown and its document.
    const detail = (try j.issues()).issue.?;
    try expectEqualStrings(as_read, detail.description);
    try expectEqual(4, detail.document.blocks.len);
    try expectEqual(.listItem, detail.document.blocks[1].kind);

    // Begun, the form holds the document read, each block naming its place.
    j.send(.@"issue.text.edit", .{ .issueText = .description });
    const read = (try j.form(.IssueForm)).fields.description.?.blocks;
    try expectEqual(4, read.len);
    for (read, 0..) |block, i| try expectEqual(i, block.readFrom.?);
    // Cancelled, nothing is written, and the form holds nothing.
    j.edit(.{ .IssueForm = .{ .description = j.plain("Gone.") } });
    j.send(.@"issue.text.cancel", .{ .issueText = .description });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.form(.IssueForm)).fields.description);

    // The first paragraph edited: it alone is written anew, in the editor's spelling.
    j.send(.@"issue.text.edit", .{ .issueText = .description });
    const a = j.arena.allocator();
    const blocks = try a.dupe(t.Block, (try j.form(.IssueForm)).fields.description.?.blocks);
    blocks[0].runs = &.{ .{ .text = "First " }, .{ .text = "two", .italic = true }, .{ .text = "." } };
    j.edit(.{ .IssueForm = .{ .description = .{ .blocks = blocks } } });
    j.send(.@"issue.description.save", {});
    try expectEqualStrings("First *two*.\n\n* a\n* b\n\nLast _one_.\n", (try change(j)).description.text);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());
}

test "a link of the description or of a comment as read opens its page, and one of no page opens nothing" {
    // The links of the description, in their order: one whose runs differ in style but not in
    // address, one of mail, a bare address, one relative and one of a program's scheme. A link of
    // no page of the web opens nothing, as GitHub Desktop opens one of its Markdown.
    const description =
        \\Read [the **guide**](https://example.com/guide) or <mailto:ada@example.com>.
        \\
        \\- See https://example.com/list and [here](docs/notes.md).
        \\
        \\```
        \\[not](https://example.com/code)
        \\```
        \\
        \\[Run](file:///Applications/Calculator.app)
    ;
    var issues_of: [example.issues.len]t.Issue = undefined;
    var read = describedAs(&issues_of, description, 0);
    issues_of[0].comments = &.{
        .{ .author = grace, .text = "No link." },
        .{ .author = ada, .text = "[One](https://example.com/one) and [two](https://example.com/two)" },
    };
    read.issues = &issues_of;
    const j = try Journey.showingIssues(read);
    defer j.destroy();
    j.send(.@"issue.select", .{ .issue = parent_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    const opened = [_]struct { comment: ?u32, link: u32, web: []const u8 }{
        .{ .comment = null, .link = 0, .web = "https://example.com/guide" },
        .{ .comment = null, .link = 2, .web = "https://example.com/list" },
        .{ .comment = 1, .link = 1, .web = "https://example.com/two" },
    };
    for (opened) |link| {
        j.send(.@"issue.link.open", .{ .comment = link.comment, .link = link.link });
        try expectEqualStrings(link.web, (try j.params(.@"Op.OpenLink")).web);
        try j.finishEmpty(.@"Op.OpenLink");
        try j.expectStack(&.{.IssuesView});
    }

    // A link of no page of the web, a place past the links, a comment with none, and a comment
    // past the thread open nothing, and say nothing.
    const calls = j.unresolved();
    j.send(.@"issue.link.open", .{ .link = 1 });
    j.send(.@"issue.link.open", .{ .link = 3 });
    j.send(.@"issue.link.open", .{ .link = 4 });
    j.send(.@"issue.link.open", .{ .link = 5 });
    j.send(.@"issue.link.open", .{ .comment = 0, .link = 0 });
    j.send(.@"issue.link.open", .{ .comment = 2, .link = 0 });
    try j.expectStack(&.{.IssuesView});
    try expectEqual(calls, j.unresolved());
    try expectEqual(null, (try j.shown()).@"error");
}

test "a description begun and not edited takes the text another wrote since" {
    var once: [example.issues.len]t.Issue = undefined;
    const j = try Journey.showingIssues(describedAs(&once, "Mine.", 1));
    defer j.destroy();
    j.send(.@"issue.select", .{ .issue = parent_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    j.send(.@"issue.text.edit", .{ .issueText = .description });
    // Another writes it meanwhile; a save of the document as read fails, as it expects the text
    // as it was begun.
    var twice: [example.issues.len]t.Issue = undefined;
    const theirs = describedAs(&twice, "Theirs.", 2);
    j.send(.@"issue.description.save", {});
    try expectEqualStrings("Mine.", (try change(j)).description.text);
    try j.fail(.@"Op.EditIssue", .{ .name = .@"Issue.Changed", .cause = "the issue changed since it was read" });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = theirs });
    j.send(.@"dialog.cancel", {});
    // Nothing was typed: the field takes theirs, which a save writes as it is.
    try expectEqualStrings(plain(.english, .description_changed), (try j.issues()).issue.?.descriptionChanged.?);
    const now = (try j.form(.IssueForm)).fields.description.?.blocks;
    try expectEqualStrings("Theirs.", now[0].runs[0].text);
    j.send(.@"issue.description.save", {});
    try expectEqual(2, (try change(j)).description.edits);
    try expectEqualStrings("Theirs.", (try change(j)).description.text);
}

test "a comment of known blocks is written as Markdown in the editor's spelling" {
    const j = try selected(blocker_id);
    defer j.destroy();
    j.edit(.{ .IssueForm = .{ .comment = .{ .blocks = &.{
        .{ .kind = .paragraph, .runs = &.{
            .{ .text = "Seen " },
            .{ .text = "here", .bold = true },
            .{ .text = ":" },
        } },
        .{ .kind = .listItem, .listDepth = 1, .runs = &.{.{ .text = "one" }} },
        .{ .kind = .listItem, .listDepth = 1, .runs = &.{.{ .text = "two", .code = true }} },
    } } } });
    try expect(try j.can(.@"issue.comment"));
    j.send(.@"issue.comment", {});
    try expectEqualStrings("Seen **here**:\n\n- one\n- `two`", (try changeOf(j, .@"Op.CommentOnIssue")).comment);
}

test "Comment writes the comment typed, which is needed, and the field is empty again" {
    const j = try selected(blocker_id);
    defer j.destroy();
    // An empty field says nothing, and Comment is not offered.
    try expect(!(try j.can(.@"issue.comment")));
    try expectEqual(null, (try j.form(.IssueForm)).fields.comment);
    j.edit(.{ .IssueForm = .{ .comment = j.plain("  ") } });
    try expectEqualStrings("Required", (try j.form(.IssueForm)).errors.comment.?);
    try expect(!(try j.can(.@"issue.comment")));
    // A document of no block, and of an empty paragraph, is as empty.
    j.edit(.{ .IssueForm = .{ .comment = .{} } });
    try expectEqualStrings("Required", (try j.form(.IssueForm)).errors.comment.?);
    j.edit(.{ .IssueForm = .{ .comment = .{ .blocks = &.{.{ .kind = .paragraph }} } } });
    try expectEqualStrings("Required", (try j.form(.IssueForm)).errors.comment.?);
    try expect(!(try j.can(.@"issue.comment")));
    j.edit(.{ .IssueForm = .{ .comment = j.plain(" Seen here too.\n") } });
    try expect(try j.can(.@"issue.comment"));
    j.send(.@"issue.comment", {});
    try expectEqualStrings("Seen here too.", (try changeOf(j, .@"Op.CommentOnIssue")).comment);
    try expectEqualStrings("Commenting\u{2026}", (try j.busy()).?);
    try j.answer(.@"Op.CommentOnIssue", .{ .@"Git.EditIssue" = {} });
    var commented = example.issues[0..].*;
    commented[3].comments = &.{.{ .author = ada, .text = "Seen here too." }};
    try j.answer(.@"Op.CommentOnIssue", .{ .@"Git.Issues" = .{
        .issues = &commented,
        .milestones = example.milestones,
        .labels = example.labels,
        .workflowStates = example.workflowStates,
    } });
    try expectEqual(0, j.unresolved());
    try expectEqual(1, (try j.issues()).issue.?.comments.len);
    // Written, the field is empty again, and says nothing.
    const form = try j.form(.IssueForm);
    try expectEqual(null, form.fields.comment);
    try expect(!(try j.can(.@"issue.comment")));

    // A comment that fails stays in its field; one typed for another issue goes with it.
    j.edit(.{ .IssueForm = .{ .comment = j.plain("Again.") } });
    j.send(.@"issue.comment", {});
    try j.fail(.@"Op.CommentOnIssue", .{ .name = .@"Git.Failed", .cause = "git issue said no" });
    try j.answer(.@"Op.CommentOnIssue", .{ .@"Git.Issues" = example });
    try expectEqualStrings("Couldn't Comment", (try j.modelOf(.ErrorDialog)).title);
    j.send(.@"dialog.cancel", {});
    try expectEqualStrings("Again.", (try j.form(.IssueForm)).fields.comment.?.blocks[0].runs[0].text);
    j.send(.@"issue.select", .{ .issue = parent_id });
    try expectEqual(null, (try j.form(.IssueForm)).fields.comment);
}

test "Close Issue closes an open issue with no open sub-issue, and Reopen Issue one under no closed issue" {
    const j = try selected(blocker_id);
    defer j.destroy();
    // An open issue: Close, and no Reopen.
    try expect(try j.can(.@"issue.close"));
    try expectEqualStrings("The issue is open", (try j.withheld(.@"issue.reopen")).?.why);
    // The detail's one button of its state closes it.
    const open_button = (try j.issues()).issue.?.stateButton;
    try expectEqual(.close, open_button.action);
    try expectEqualStrings("Close Issue", open_button.title);
    j.send(.@"issue.close", {});
    try expectEqual(.closed, (try changeOf(j, .@"Op.CloseIssue")).state);
    try expectEqualStrings("Closing the issue\u{2026}", (try j.busy()).?);
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.EditIssue" = {} });
    var closed = example.issues[0..].*;
    closed[3].state = .closed;
    closed[3].workflow = null;
    const after: t.Issues = .{
        .issues = &closed,
        .milestones = example.milestones,
        .labels = example.labels,
        .workflowStates = example.workflowStates,
    };
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.Issues" = after });
    try expectEqual(0, j.unresolved());
    // The list and the count follow: the issue is closed, and the area shows the open ones.
    try expectEqual(.closed, (try j.issues()).issue.?.state);
    try expectEqualStrings("2", issuesRow((try j.issues()).chrome.sidebar).badge.?);
    try j.expectIssueRows(&.{ parent_id, sub_id });
    try expectEqualStrings("The issue is closed", (try j.withheld(.@"issue.close")).?.why);
    // Closed, the button opens it again.
    const closed_button = (try j.issues()).issue.?.stateButton;
    try expectEqual(.reopen, closed_button.action);
    try expectEqualStrings("Reopen Issue", closed_button.title);
    j.send(.@"issue.reopen", {});
    try expectEqual(.open, (try changeOf(j, .@"Op.ReopenIssue")).state);
    try expectEqualStrings("Reopening the issue\u{2026}", (try j.busy()).?);
    try j.answer(.@"Op.ReopenIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.ReopenIssue", .{ .@"Git.Issues" = example });

    // A parent with an open sub-issue is not closed; a sub-issue under a closed one not reopened.
    j.send(.@"issue.select", .{ .issue = parent_id });
    try expectEqualStrings(
        "A sub-issue is open: close the sub-issues first",
        (try j.withheld(.@"issue.close")).?.why,
    );
    var under_closed = example.issues[0..].*;
    under_closed[0].state = .closed;
    under_closed[1].state = .closed;
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = .{
        .issues = &under_closed,
        .milestones = example.milestones,
        .labels = example.labels,
        .workflowStates = example.workflowStates,
    } });
    j.send(.@"issue.select", .{ .issue = sub_id });
    try expectEqualStrings(
        "Its parent is closed: reopen the parent first",
        (try j.withheld(.@"issue.reopen")).?.why,
    );
    try expect(try j.can(.@"issue.reopen") == false);
}

test "a report of the write of an issue that comes once the call read the issues again is refused as stale" {
    const j = try selected(blocker_id);
    defer j.destroy();
    j.send(.@"issue.close", {});
    const id = try j.idOf(.@"Op.CloseIssue");
    _ = try j.step(.@"Op.CloseIssue", .@"Git.EditIssue");
    const writing = j.stepOf(id);
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.EditIssue" = {} });
    // The close reads the issues after it; a second report of the write comes late, as an
    // executor's may, and changes nothing.
    _ = try j.step(.@"Op.CloseIssue", .@"Git.Issues");
    j.resolveAt(id, writing, .{ .result = .{ .@"Git.EditIssue" = {} } });
    try j.expectRejected(.stale);
    j.resolveAt(id, writing, .{ .failure = .{ .name = .@"Git.Failed", .cause = "late" } });
    try j.expectRejected(.stale);
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.Issues" = example });
    try expectEqual(null, (try j.shown()).@"error");
    try expectEqual(0, j.unresolved());
}

test "an issue written while View shows the Refs reads them, then the issues, whether the write failed or not" {
    const j = try Journey.start(.{ .issues = example, .settings = .{ .showRefs = true } });
    defer j.destroy();
    j.send(.@"area.select", .{ .area = .refs });
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = .{} });
    try j.showIssues();
    j.send(.@"issue.select", .{ .issue = blocker_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    const written: t.Refs = .{ .refs = &.{.{
        .name = "refs/issues/" ++ blocker_id,
        .object = "1551e5e5",
        .kind = .commit,
        .subject = "Close issue",
        .committed = 1,
    }} };

    // The issue's ref moved: every ref is read after the write, then the issues.
    j.send(.@"issue.close", {});
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.Refs" = written });
    try expectEqualStrings(written.refs[0].name, j.app.refs.read.get().?.refs[0].name);
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());

    // A read of the refs that fails says nothing, and the issues follow.
    j.send(.@"issue.close", {});
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.EditIssue" = {} });
    try j.fail(.@"Op.CloseIssue", .{ .name = .@"Git.Failed", .cause = "fatal: bad object" });
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.shown()).@"error");

    // A write that fails reads the refs and the issues, then says why.
    j.send(.@"issue.close", {});
    try j.fail(.@"Op.CloseIssue", .{ .name = .@"Git.Failed", .cause = "git issue said no" });
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.Refs" = written });
    try expectEqual(null, (try j.shown()).@"error");
    try j.answer(.@"Op.CloseIssue", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());
    try expect((try j.shown()).@"error" != null);
}

// ---- a commit that closes issues ----

/// `read` with the issues `ids` closed.
fn closing(j: *Journey, read: t.Issues, ids: []const []const u8) !t.Issues {
    const all = try j.arena.allocator().dupe(t.Issue, read.issues);
    for (all) |*issue| for (ids) |id| if (std.mem.eql(u8, issue.id, id)) {
        issue.state = .closed;
    };
    var out = read;
    out.issues = all;
    return out;
}

/// The form's message committed, the files of `demo` taken whole: the call waits for its first
/// command after `Git.Commit`.
fn committed(j: *Journey, summary: []const u8, description: []const u8) !t.CommitRequest {
    j.edit(.{ .CommitMessageForm = .{ .summary = summary, .description = description } });
    _ = try j.commitToMessage();
    const request = try j.params(.@"Op.Commit");
    try j.answer(.@"Op.Commit", .{ .@"Git.Commit" = {} });
    return request;
}

const after_commit: journey.Over = .{
    .ahead = 1,
    .changes = &.{},
    .commits = &.{.{ .sha = "c3", .summary = "Closes", .pushed = false, .tags = &.{} }},
};

test "a commit whose message says Closes, Fixes or Resolves before an issue closes it after the commit" {
    // The parent is numbered 40 on the default mirror's forge, GitHub's.
    var all = example.issues[0..].*;
    all[0].number = 40;
    all[0].forgeIds = &.{.{ .mirror = "github", .label = "gh", .number = 40 }};
    var read = example;
    read.issues = &all;
    const j = try Journey.start(.{ .issues = read });
    defer j.destroy();
    // A closing word before each, any case, a `:` or not; a mention, and a closed issue, are left.
    const request = try committed(
        j,
        "Closes #40",
        "FIXES: #a200000, see #a400000, and resolves #a500000.\nFixes gh#40 again.",
    );
    try expectEqualDeep(@as([]const []const u8, &.{ parent_id, sub_id }), request.closes);
    // Each is closed after the commit, with the commit HEAD names as its Fixed-By.
    const first = try j.step(.@"Op.Commit", .@"Git.EditIssue");
    try expectEqualStrings(parent_id, first.issue);
    try expectEqual(.closedByHead, std.meta.activeTag(first.change));
    try j.answer(.@"Op.Commit", .{ .@"Git.EditIssue" = {} });
    try expectEqualStrings(sub_id, (try j.step(.@"Op.Commit", .@"Git.EditIssue")).issue);
    try j.answer(.@"Op.Commit", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = j.status(after_commit) });
    // The issues are read again, last: the count of the sidebar follows.
    try j.answer(.@"Op.Commit", .{ .@"Git.Issues" = try closing(j, read, &.{ parent_id, sub_id }) });
    try j.expectSteps(&.{
        .@"Git.LargeFiles", .@"Git.ResetIndex", .@"Git.Add",    .@"Git.Commit", .@"Git.EditIssue",
        .@"Git.EditIssue",  .@"Git.Status",     .@"Git.Issues",
    });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.shown()).@"error");
    try expectEqualStrings("", (try j.form(.CommitMessageForm)).fields.summary.?);
    for (j.app.issues.get().?.issues) |issue| if (std.mem.eql(u8, issue.id, parent_id)) {
        try expectEqual(.closed, issue.state);
    };
}

test "a commit that only mentions an issue, or closes one that is closed, closes nothing" {
    const j = try Journey.start(.{ .issues = example });
    defer j.destroy();
    for ([_][]const u8{ "See #a100000", "Fixes #a500000", "Fixing #a100000", "Fixes 9" }) |summary| {
        const request = try committed(j, summary, "");
        try expectEqual(0, request.closes.len);
        try j.answer(.@"Op.Commit", .{ .@"Git.Status" = j.status(.{}) });
        try expectEqual(0, j.unresolved());
        try j.expectSteps(&.{ .@"Git.LargeFiles", .@"Git.ResetIndex", .@"Git.Add", .@"Git.Commit", .@"Git.Status" });
        try expectEqual(null, (try j.shown()).@"error");
    }
}

test "a close that fails leaves the commit done, and a notice says which issue was not closed" {
    const j = try Journey.start(.{ .issues = example });
    defer j.destroy();
    _ = try committed(j, "Closes #a100000", "Fixes #a400000");
    try j.fail(.@"Op.Commit", .{ .name = .@"Git.Failed", .cause = "fatal: cannot lock ref" });
    // The next close follows, and the commit ends as one that went through.
    try expectEqualStrings(blocker_id, (try j.step(.@"Op.Commit", .@"Git.EditIssue")).issue);
    try j.answer(.@"Op.Commit", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = j.status(after_commit) });
    try j.answer(.@"Op.Commit", .{ .@"Git.Issues" = try closing(j, example, &.{blocker_id}) });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.shown()).@"error");
    try expectEqualStrings("", (try j.form(.CommitMessageForm)).fields.summary.?);
    const changes = try j.topModel(.ChangesView);
    try expectEqualStrings("Couldn't close the issue #a100000: fatal: cannot lock ref", changes.notice.?.text);
}

test "the line under the list says how many issues are not pushed, while there are any and a remote" {
    var unpushed = example;
    unpushed.notPushed = 3;
    const j = try Journey.showingIssues(unpushed);
    defer j.destroy();
    try expectEqualStrings("3 issues not pushed", (try j.issues()).notPushed.?);
    // Without a remote, nothing is pushed anywhere, and the line says nothing.
    j.notify(.{ .status = j.status(.{ .remote = false, .remoteName = null, .published = &.{} }) });
    try expectEqual(null, (try j.issues()).notPushed);
    // With a remote again, and one issue left after a refresh read them.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    unpushed.notPushed = 1;
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = unpushed });
    try expectEqualStrings("1 issue not pushed", (try j.issues()).notPushed.?);
    // All pushed: no line.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = example });
    try expectEqual(null, (try j.issues()).notPushed);
}

test "Sync Issues syncs with the remote a fetch uses, reads the issues again, and says what it left" {
    var unpushed = example;
    unpushed.notPushed = 2;
    const j = try Journey.showingIssues(unpushed);
    defer j.destroy();
    try expect(try j.can(.@"issues.sync"));
    j.send(.@"issues.sync", {});
    // Of the current branch, whose remote a fetch uses; the person synced, so git may ask.
    const asked = try j.step(.@"Op.SyncIssues", .@"Git.SyncIssues");
    try expectEqualStrings("main", asked.branch.?);
    try expect(asked.mayAsk);
    try expectEqualStrings("Syncing the issues\u{2026}", (try j.shown()).running[0].doing);
    // It talks to the remote, whose actions wait for it, and holds the window's slot as a fetch does.
    try expectEqual(.busy, j.state().repo.remoteStatus);
    try expect(!try j.can(.@"issues.sync"));
    // Where the library is, as the progress says it, worded by the core.
    const id = try j.idOf(.@"Op.SyncIssues");
    j.progress(id, .{ .@"Git.SyncIssues" = .{ .phase = .pushing } });
    try expectEqualStrings("Pushing the issues\u{2026}", (try j.shown()).running[0].doing);
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.SyncIssues" = .{} });
    try expectEqualStrings("Reading the issues\u{2026}", (try j.shown()).running[0].doing);
    var synced = example;
    synced.unmerged = 2;
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.Issues" = synced });
    try j.expectSteps(&.{ .@"Git.SyncIssues", .@"Git.Issues" });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.shown()).@"error");
    // All pushed, and two the library couldn't merge by itself, which `git issue` resolves.
    const model = try j.issues();
    try expectEqual(null, model.notPushed);
    try expectEqualStrings(
        "2 issues could not be merged by themselves: resolve them with git issue",
        model.unmerged.?,
    );
}

test "A sync of the issues says each phase its progress reports in the language of the app" {
    var given: journey.App.Given = .every(journey.started);
    given.language = .german;
    const j = try Journey.start(.{ .issues = example, .given = given });
    defer j.destroy();
    try j.showIssues();
    j.send(.@"issues.sync", {});
    _ = try j.step(.@"Op.SyncIssues", .@"Git.SyncIssues");
    try expectEqualStrings("Issues werden synchronisiert\u{a0}…", (try j.shown()).running[0].doing);
    const id = try j.idOf(.@"Op.SyncIssues");
    const said: []const struct { t.IssuesSyncPhase, []const u8 } = &.{
        .{ .fetching, "Issues werden abgerufen\u{a0}…" },
        .{ .merging, "Issues werden zusammengeführt\u{a0}…" },
        .{ .sending, "Issues werden über die Forge gesendet\u{a0}…" },
        .{ .mirroring, "Issues werden gespiegelt\u{a0}…" },
        .{ .pushing, "Issues werden gepusht\u{a0}…" },
    };
    for (said) |phase| {
        j.progress(id, .{ .@"Git.SyncIssues" = .{ .phase = phase[0] } });
        try expectEqualStrings(phase[1], (try j.shown()).running[0].doing);
    }
    // The issues read after the sync are no phase of it.
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.SyncIssues" = .{} });
    try expectEqualStrings("Issues werden gelesen\u{a0}…", (try j.shown()).running[0].doing);
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());
    // The next sync starts with no phase.
    j.send(.@"issues.sync", {});
    _ = try j.step(.@"Op.SyncIssues", .@"Git.SyncIssues");
    try expectEqualStrings("Issues werden synchronisiert\u{a0}…", (try j.shown()).running[0].doing);
}

test "Sync Issues is withheld without a remote, asks as a fetch does, and fails in a fetch's words" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .remote = false, .remoteName = null, .published = &.{} }) });
    try expectEqualStrings(
        "The repository has no remote to sync the issues with",
        (try j.withheld(.@"issues.sync")).?.why,
    );
    j.notify(.{ .status = j.status(.{}) });
    j.send(.@"issues.sync", {});
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.SyncIssues" = .{ .prompt = .{ .credentials = .{
        .host = "example.com",
        .username = "ada",
    } } } });
    try j.expectStack(&.{ .IssuesView, .SignInDialog });
    j.edit(.{ .SignInDialog = .{ .password = .{ .text = "secret" } } });
    j.send(.@"dialog.submit", {});
    try expectEqualStrings("ada", (try j.step(.@"Op.SyncIssues", .@"Git.Answer")).credentials.username);
    // A password the remote refuses fails the sync, in a fetch's words, once the issues are read.
    try j.fail(.@"Op.SyncIssues", .{
        .name = .@"Remote.Failed",
        .cause = "fatal: Authentication failed for 'https://example.com/'",
    });
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.Issues" = example });
    try j.expectSteps(&.{ .@"Git.SyncIssues", .@"Git.Answer", .@"Git.Issues" });
    const failed = (try j.shown()).@"error".?;
    try expectEqual(.@"Remote.Failed", failed.name);
    try expectEqualStrings(
        "Syncing the issues with the remote origin failed. Git said: " ++
            "fatal: Authentication failed for 'https://example.com/'",
        failed.cause,
    );

    // Cancelled as git asks, git is given up, the issues are read again, and nothing is said.
    j.send(.@"dialog.submit", {});
    j.send(.@"issues.sync", {});
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.SyncIssues" = .{ .prompt = .{ .passphrase = .{
        .key = "/Users/ada/.ssh/id_ed25519",
    } } } });
    j.send(.@"dialog.cancel", {});
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.GiveUp" = .{} });
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.Issues" = example });
    try j.expectSteps(&.{ .@"Git.SyncIssues", .@"Git.GiveUp", .@"Git.Issues" });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.shown()).@"error");
    try j.expectStack(&.{.IssuesView});
    // Answered, the passphrase goes to git, and the sync goes on.
    j.send(.@"issues.sync", {});
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.SyncIssues" = .{ .prompt = .{ .passphrase = .{
        .key = "/Users/ada/.ssh/id_ed25519",
    } } } });
    j.edit(.{ .PassphraseDialog = .{ .passphrase = .{ .text = "pass phrase" } } });
    j.send(.@"dialog.submit", {});
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.Answer" = .{} });
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());
    // A new host trusted, the sync goes on.
    j.send(.@"issues.sync", {});
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.SyncIssues" = .{ .prompt = .{ .host = .{
        .host = "example.com",
        .keyType = "ED25519",
        .fingerprint = "SHA256:abcDEF+12/x",
    } } } });
    try j.expectStack(&.{ .IssuesView, .TrustHostDialog });
    j.send(.@"dialog.submit", {});
    try expectEqual(.trust, (try j.step(.@"Op.SyncIssues", .@"Git.Answer")));
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.Answer" = .{} });
    try j.answer(.@"Op.SyncIssues", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.shown()).@"error");
    j.asked.clearRetainingCapacity();

    // While a fetch in the background talks to the remote, Sync Issues waits for it, and says so.
    try j.startTask(.AutoFetch);
    try expectEqualStrings("Wait for the operation with the remote to finish", (try j.withheld(.@"issues.sync")).?.why);
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try j.expectSteps(&.{ .@"Git.Fetch", .@"Git.SyncIssues", .@"Git.Status", .@"Git.Issues" });
}

test "a fetch, a pull and a push of the branch sync the issues with their remote, and read them again" {
    var unpushed = example;
    unpushed.notPushed = 2;
    const j = try Journey.showingIssues(unpushed);
    defer j.destroy();
    j.send(.@"remote.fetch", {});
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    // Of the branch the fetch was of, whose remote it fetched; asking as the fetch does.
    const synced = try j.step(.@"Op.Fetch", .@"Git.SyncIssues");
    try expectEqualStrings("main", synced.branch.?);
    try expect(synced.mayAsk);
    try expectEqualStrings("Syncing the issues\u{2026}", (try j.shown()).running[0].doing);
    try j.answer(.@"Op.Fetch", .{ .@"Git.SyncIssues" = .{} });
    try j.answer(.@"Op.Fetch", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.Fetch", .{ .@"Git.Issues" = example });
    try j.expectSteps(&.{ .@"Git.Fetch", .@"Git.SyncIssues", .@"Git.Status", .@"Git.Issues" });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.issues()).notPushed);

    // A pull syncs them after it, and says so while it does.
    j.notify(.{ .status = j.status(.{ .behind = 1 }) });
    j.send(.@"remote.pull", {});
    try j.answer(.@"Op.Pull", .{ .@"Git.Pull" = .{} });
    try expectEqualStrings("main", (try j.step(.@"Op.Pull", .@"Git.SyncIssues")).branch.?);
    try expectEqualStrings("Syncing the issues\u{2026}", (try j.shown()).running[0].doing);
    try j.answer(.@"Op.Pull", .{ .@"Git.SyncIssues" = .{} });
    try j.answer(.@"Op.Pull", .{ .@"Git.Status" = j.status(.{}) });
    _ = try j.step(.@"Op.Pull", .@"Git.Issues");
    try expectEqualStrings("Reading the issues\u{2026}", (try j.shown()).running[0].doing);
    try j.answer(.@"Op.Pull", .{ .@"Git.Issues" = example });
    try j.expectSteps(&.{ .@"Git.Pull", .@"Git.SyncIssues", .@"Git.Status", .@"Git.Issues" });
    try expectEqual(0, j.unresolved());

    // A push syncs them after it, once the tags that wait are taken.
    j.notify(.{ .status = j.status(.{ .ahead = 1 }) });
    j.send(.@"remote.push", {});
    try j.answer(.@"Op.Push", .{ .@"Git.Push" = .{} });
    try expectEqualStrings("main", (try j.step(.@"Op.Push", .@"Git.SyncIssues")).branch.?);
    try j.finishWith(.@"Op.Push", j.status(.{}));
    try j.expectSteps(&.{ .@"Git.Push", .@"Git.SyncIssues", .@"Git.Status", .@"Git.Issues" });

    // A push that failed syncs nothing, and reads no issues.
    j.notify(.{ .status = j.status(.{ .ahead = 1 }) });
    j.send(.@"remote.push", {});
    try j.failWith(.@"Op.Push", .{ .name = .@"Remote.Failed", .cause = "fatal: no" }, j.status(.{ .ahead = 1 }));
    try j.expectSteps(&.{ .@"Git.Push", .@"Git.Status" });
    try expectEqual(0, j.unresolved());
}

test "the background's fetch syncs the issues asking nothing, and a sync that fails says so once" {
    var unpushed = example;
    unpushed.notPushed = 2;
    const j = try Journey.showingIssues(unpushed);
    defer j.destroy();
    try j.startTask(.AutoFetch);
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try expect(!(try j.step(.@"Op.Fetch", .@"Git.SyncIssues")).mayAsk);
    try j.answer(.@"Op.Fetch", .{ .@"Git.SyncIssues" = .{} });
    try j.answer(.@"Op.Fetch", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.Fetch", .{ .@"Git.Issues" = example });
    try j.expectSteps(&.{ .@"Git.Fetch", .@"Git.SyncIssues", .@"Git.Status", .@"Git.Issues" });
    try expectEqual(null, (try j.issues()).notPushed);

    // Its sync fails as a background fetch fails: the notice says so, and no dialog.
    try j.startTask(.AutoFetch);
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try j.fail(.@"Op.Fetch", .{ .name = .@"Remote.Failed", .cause = "remote: Permission denied." });
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try expectEqual(null, (try j.shown()).@"error");
    const said = "The issues were not synced: Syncing the issues with the remote origin failed. " ++
        "Git said: remote: Permission denied.";
    try expectEqualStrings(said, (try j.issues()).notice.?.text);
    // The next that fails the same way says nothing new, as the background's fetch does; the
    // notice it said stays.
    try j.startTask(.AutoFetch);
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try j.fail(.@"Op.Fetch", .{ .name = .@"Remote.Failed", .cause = "remote: Permission denied." });
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try expectEqualStrings(said, (try j.issues()).notice.?.text);

    // One that syncs ends it.
    try j.startTask(.AutoFetch);
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try expectEqual(null, (try j.issues()).notice);

    // A question of its sync's git is given up: the fetch is done, and the notice says what git
    // asked.
    try j.startTask(.AutoFetch);
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try j.answer(.@"Op.Fetch", .{ .@"Git.SyncIssues" = .{ .prompt = .{ .credentials = .{ .host = "example.com" } } } });
    try j.expectStack(&.{.IssuesView});
    _ = try j.step(.@"Op.Fetch", .@"Git.GiveUp");
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try j.expectRunning(&.{});
    try expectEqual(null, (try j.shown()).@"error");
    try expectEqualStrings(
        "The issues were not synced: Syncing the issues with the remote origin failed. Git said: it asked " ++
            "for a username and a password for example.com, and nothing answered.",
        (try j.issues()).notice.?.text,
    );
}

test "a pull syncs the issues after it, and a sync that fails leaves the pull done with a notice" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .behind = 1 }) });
    j.send(.@"remote.pull", {});
    try j.answer(.@"Op.Pull", .{ .@"Git.Pull" = .{} });
    const synced = try j.step(.@"Op.Pull", .@"Git.SyncIssues");
    try expectEqualStrings("main", synced.branch.?);
    try expect(synced.mayAsk);
    try j.fail(.@"Op.Pull", .{ .name = .@"Remote.Failed", .cause = "remote: Permission denied." });
    try j.finishWith(.@"Op.Pull", j.status(.{}));
    try j.expectSteps(&.{ .@"Git.Pull", .@"Git.SyncIssues", .@"Git.Status", .@"Git.Issues" });
    try expectEqual(null, (try j.shown()).@"error");
    try expectEqual(.upToDate, j.state().repo.remoteStatus);
    try expect(std.mem.startsWith(u8, (try j.issues()).notice.?.text, "The issues were not synced: "));
}

test "a fetch whose sync of the issues fails is done, and a notice says the issues were not synced" {
    var unpushed = example;
    unpushed.notPushed = 2;
    const j = try Journey.showingIssues(unpushed);
    defer j.destroy();
    j.send(.@"remote.fetch", {});
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try j.fail(.@"Op.Fetch", .{ .name = .@"Remote.Failed", .cause = "remote: Permission denied." });
    // The fetch is done: its status and the issues are read, and no dialog says anything.
    try j.answer(.@"Op.Fetch", .{ .@"Git.Status" = j.status(.{ .behind = 1 }) });
    try j.answer(.@"Op.Fetch", .{ .@"Git.Issues" = unpushed });
    try j.expectSteps(&.{ .@"Git.Fetch", .@"Git.SyncIssues", .@"Git.Status", .@"Git.Issues" });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.shown()).@"error");
    try expectEqual(.behind, j.state().repo.remoteStatus);
    const model = try j.issues();
    try expectEqualStrings(
        "The issues were not synced: Syncing the issues with the remote origin failed. " ++
            "Git said: remote: Permission denied.",
        model.notice.?.text,
    );
    // What is not pushed stays said.
    try expectEqualStrings("2 issues not pushed", model.notPushed.?);

    // The answer to a question of the sync that fails leaves the fetch done the same way; one that
    // syncs ends the notice.
    j.send(.@"remote.fetch", {});
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try j.answer(.@"Op.Fetch", .{ .@"Git.SyncIssues" = .{ .prompt = .{ .other = .{ .text = "Code: " } } } });
    j.edit(.{ .GitQuestionDialog = .{ .answer = .{ .text = "1234" } } });
    j.send(.@"dialog.submit", {});
    try j.fail(.@"Op.Fetch", .{ .name = .@"Remote.Failed", .cause = "fatal: wrong code" });
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try expectEqual(null, (try j.shown()).@"error");
    try expect(std.mem.endsWith(u8, (try j.issues()).notice.?.text, "Git said: fatal: wrong code"));
    j.send(.@"remote.fetch", {});
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try expectEqual(null, (try j.issues()).notice);
}

test "the repository picked again opens its window anew, with no notice of a sync that failed" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    j.send(.@"remote.fetch", {});
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try j.fail(.@"Op.Fetch", .{ .name = .@"Issue.Changed", .cause = "the issues changed meanwhile" });
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try expect(std.mem.startsWith(u8, (try j.issues()).notice.?.text, "The issues were not synced: "));
    // The window reopens on the repository it shows: its model is new, and says nothing of before.
    try j.switchTo(journey.demo, j.status(.{}));
    j.send(.@"area.select", .{ .area = .issues });
    try expectEqual(null, (try j.issues()).notice);
}

test "a sync that goes through ends the notice that the issues were not synced, whatever call made it" {
    const j = try Journey.showingIssues(example);
    defer j.destroy();
    const denied: Rt.OpError = .{ .name = .@"Remote.Failed", .cause = "remote: Permission denied." };
    const not_synced = "The issues were not synced: ";
    j.send(.@"remote.fetch", {});
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try j.fail(.@"Op.Fetch", denied);
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try expect(std.mem.startsWith(u8, (try j.issues()).notice.?.text, not_synced));
    // A push whose sync goes through ends it, though the fetch made it.
    j.notify(.{ .status = j.status(.{ .ahead = 1 }) });
    j.send(.@"remote.push", {});
    try j.answer(.@"Op.Push", .{ .@"Git.Push" = .{} });
    try j.finishWith(.@"Op.Push", j.status(.{}));
    try expectEqual(null, (try j.issues()).notice);

    // The background's sync fails, and then its fetch: the notice says the fetch failed.
    try j.startTask(.AutoFetch);
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try j.fail(.@"Op.Fetch", denied);
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try expect(std.mem.startsWith(u8, (try j.issues()).notice.?.text, not_synced));
    try j.startTask(.AutoFetch);
    try j.failWith(.@"Op.Fetch", denied, j.status(.{}));
    try expect(!std.mem.startsWith(u8, (try j.issues()).notice.?.text, not_synced));
    // A fetch that goes through ends that notice, though its sync fails as the last did, which says
    // nothing new.
    try j.startTask(.AutoFetch);
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try j.fail(.@"Op.Fetch", denied);
    try j.finishWith(.@"Op.Fetch", j.status(.{}));
    try expectEqual(null, (try j.issues()).notice);
}
