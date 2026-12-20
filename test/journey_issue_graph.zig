//! Journeys: the graph of the area Issues, its third layout beside the list and the board
//! (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md). The issues the filter shows,
//! in the list's order, laid out on a grid, and beside them, where View shows them, the commits and
//! the people their texts name; the issues stand in the same cells whether these show or not. A
//! card selected is the issue selected, its detail beside the graph and hidden as the board's; a
//! commit is shown in the history, and a person's page in the area Authors. The commits whose
//! messages name the issues shown are read in one search of the history, beside the graph. The
//! graph is laid out again only where what it is made of changed, and kept between messages.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;
const expectEqualDeep = std.testing.expectEqualDeep;
const expectError = std.testing.expectError;

const ada: t.Author = .{ .name = "Ada Lovelace", .email = "ada@example.com", .time = 1794839400 };
const grace: t.Author = .{ .name = "Grace Hopper", .email = "grace@example.com", .time = 1794839500 };

const parent_id = "d1000000-0000-4000-8000-000000000001";
const sub_id = "d2000000-0000-4000-8000-000000000002";
const blocker_id = "d3000000-0000-4000-8000-000000000003";
const alone_id = "d4000000-0000-4000-8000-000000000004";

const head_sha = "b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1";

const commits = [_]t.CommitInfo{
    .{ .sha = head_sha, .summary = "Add the grid", .pushed = true, .tags = &.{}, .author = ada },
};

/// Ada, `seconds` after her first issue.
fn at(seconds: i64) t.Author {
    var author = ada;
    author.time += seconds;
    return author;
}

/// Ada's issues, the newest made first: a parent whose description names HEAD's commit and Grace,
/// in progress; its sub-issue, which another blocks; that blocker; and one no relation joins, on
/// which Grace commented.
const example: t.Issues = .{
    .issues = &.{
        .{
            .id = parent_id,
            .shortId = "d100000",
            .title = "The issues show as a graph",
            .state = .open,
            .workflow = 1,
            .author = at(400),
            .description = "Begun in b2c3d4e, as @grace asked.",
        },
        .{
            .id = sub_id,
            .shortId = "d200000",
            .title = "Cards stand on a grid",
            .state = .open,
            .parent = parent_id,
            .blockedBy = &.{blocker_id},
            .author = at(100),
        },
        .{ .id = blocker_id, .shortId = "d300000", .title = "Read the relations", .state = .open, .author = at(300) },
        .{
            .id = alone_id,
            .shortId = "d400000",
            .title = "A legend",
            .state = .open,
            .author = at(200),
            .comments = &.{.{ .author = grace, .text = "Small, in a corner." }},
        },
    },
    .workflowStates = &.{ "backlog", "in-progress" },
    .configuredStates = 2,
    .logins = &.{.{ .email = "grace@example.com", .login = "grace" }},
};

/// The kinds of the cards of the graph of `example` with its commits and its people.
const all_kinds = [_]t.IssueGraphNodeKind{ .issue, .issue, .issue, .issue, .commit, .person };

/// A session whose status lists `commits`, showing the area Issues of `example`, which read HEAD's
/// files at HEAD's commit, laid out as the graph.
fn graphed() !*Journey {
    return graphedOf(example);
}

/// A session whose status lists `commits`, showing the area Issues of `read`, which read HEAD's
/// files at HEAD's commit, laid out as the graph.
fn graphedOf(read: t.Issues) !*Journey {
    const j = try Journey.start(.{ .issues = read });
    errdefer j.destroy();
    j.notify(.{ .status = j.status(.{ .commits = &commits }) });
    j.send(.@"area.select", .{ .area = .issues });
    try j.answer(.@"Op.ReadHeadFiles", .{ .@"Git.Files" = .{ .rev = "HEAD", .commit = head_sha, .entries = &.{} } });
    try expect(!try j.can(.@"issues.commits.toggle"));
    j.send(.@"issues.layout", .{ .issuesLayout = .graph });
    try expectEqual(0, j.unresolved());
    return j;
}

/// The graph of the area shown.
fn graphOf(j: *Journey) !t.IssueGraphModel {
    return (try j.modelOf(.IssuesView)).graph orelse error.TestExpectedGraph;
}

/// The card of `id` of `graph`, and its node.
fn cardOf(graph: t.IssueGraphModel, id: []const u8) !struct { t.IssueGraphCard, t.IssueGraphNode } {
    for (graph.cards, graph.layout.nodes) |card, node| if (std.mem.eql(u8, card.id, id)) return .{ card, node };
    return error.TestExpectedCard;
}

/// The kinds of the cards of `graph`, in their order.
fn kindsOf(j: *Journey, graph: t.IssueGraphModel) ![]const t.IssueGraphNodeKind {
    const out = try j.arena.allocator().alloc(t.IssueGraphNodeKind, graph.cards.len);
    for (out, graph.cards) |*kind, card| kind.* = card.kind;
    return out;
}

/// The cells of the issues of `graph`, in the order of its nodes.
fn issueCells(j: *Journey, graph: t.IssueGraphModel) ![]const [2]u32 {
    var out: std.ArrayList([2]u32) = .empty;
    for (graph.layout.nodes) |node| if (node.kind == .issue)
        try out.append(j.arena.allocator(), .{ node.column, node.row });
    return out.items;
}

test "the graph shows the issues in the list's order, then their commits and their people, each hidden" {
    const j = try graphed();
    defer j.destroy();
    var model = try j.modelOf(.IssuesView);
    try expectEqual(.graph, model.layout);
    try expect(!model.showCommits and !model.showPeople);
    // The issues alone, top to bottom: the parent with its sub-issue, the blocker, and the one no
    // relation joins under the heading.
    var graph = model.graph.?;
    try expectEqualDeep(&[_]t.IssueGraphNodeKind{ .issue, .issue, .issue, .issue }, try kindsOf(j, graph));
    const parent, const parent_node = try cardOf(graph, parent_id);
    try expectEqualStrings("d100000", parent.shortId);
    try expectEqualStrings("The issues show as a graph", parent.title);
    try expectEqualStrings("in-progress", parent.workflow.?);
    try expectEqualStrings("0/1", parent.progress.?);
    try expectEqual(0, parent_node.row);
    const sub, const sub_node = try cardOf(graph, sub_id);
    try expect(sub.blocked);
    // Right of its blocker, under its parent.
    try expectEqual(1, sub_node.column);
    try expectEqual(1, sub_node.row);
    _, const alone_node = try cardOf(graph, alone_id);
    try expectEqual(graph.layout.notRelated.?, alone_node.row);
    try expectEqualStrings("Not related", graph.notRelated);
    try expectEqual(2, graph.legend.len);
    try expectEqualStrings("Blocks", graph.legend[0].text);
    try expectEqual(.blocks, graph.layout.edges[0].kind);
    // VoiceOver reads a line as its cards and the legend's words of its kind.
    try expectEqual(graph.layout.edges.len, graph.spoken.len);
    try expectEqualStrings("Read the relations, Blocks, Cards stand on a grid", graph.spoken[0]);
    const cells = try issueCells(j, graph);

    // Show Commits: HEAD's commit the parent names, beside it, by its summary; the issues stay. The
    // commits whose messages name the issues are read beside it, none here.
    try expect(try j.can(.@"issues.commits.toggle"));
    j.send(.@"issues.commits.toggle", {});
    try j.answer(.@"Op.ReadNamingCommits", .{ .@"Git.NamingCommits" = .{} });
    try expectEqual(0, j.unresolved());
    model = try j.modelOf(.IssuesView);
    try expect(model.showCommits);
    graph = model.graph.?;
    const commit, const commit_node = try cardOf(graph, head_sha);
    try expectEqual(.commit, commit.kind);
    try expectEqualStrings("b2c3d4e", commit.shortId);
    try expectEqualStrings("Add the grid", commit.title);
    try expectEqual(parent_node.row, commit_node.row);
    try expectEqualDeep(cells, try issueCells(j, graph));
    try expectEqual(.commit, graph.legend[2].kind);
    const to_commit = graph.spoken[graph.spoken.len - 1];
    try expectEqual(.commit, graph.layout.edges[graph.spoken.len - 1].kind);
    try expectEqualStrings("The issues show as a graph, Commit, Add the grid", to_commit);

    // Show People: Grace, by her login and the name of her comment, with its initials for her
    // avatar.
    j.send(.@"issues.people.toggle", {});
    graph = try graphOf(j);
    const person, _ = try cardOf(graph, "grace@example.com");
    try expectEqual(.person, person.kind);
    try expectEqualStrings("@grace", person.shortId);
    try expectEqualStrings("Grace Hopper", person.title);
    try expectEqualStrings("GH", person.initials.?);
    try expectEqual(null, (try cardOf(graph, parent_id))[0].initials);
    try expectEqualDeep(cells, try issueCells(j, graph));
    try expectEqualDeep(&all_kinds, try kindsOf(j, graph));

    // Each hidden again: the issues alone.
    j.send(.@"issues.commits.toggle", {});
    j.send(.@"issues.people.toggle", {});
    model = try j.modelOf(.IssuesView);
    try expect(!model.showCommits and !model.showPeople);
    try expectEqualDeep(&[_]t.IssueGraphNodeKind{ .issue, .issue, .issue, .issue }, try kindsOf(j, model.graph.?));

    // The filter narrows it as it narrows the list; the list and the board have none.
    j.send(.@"issues.search", .{ .search = "legend" });
    try expectEqualDeep(&[_]t.IssueGraphNodeKind{.issue}, try kindsOf(j, try graphOf(j)));
    j.send(.@"issues.layout", .{ .issuesLayout = .list });
    try expectEqual(null, (try j.modelOf(.IssuesView)).graph);
    try expect(!try j.can(.@"issues.people.toggle"));
}

test "a person of the graph has the name of what they wrote whatever the case of their address's letters" {
    // The forge knows Grace by her address in capitals, which `@grace` names; her comment is
    // signed by it in small letters.
    var read = example;
    read.logins = &.{.{ .email = "Grace@Example.com", .login = "grace" }};
    const j = try graphedOf(read);
    defer j.destroy();
    j.send(.@"issues.people.toggle", {});
    const person, _ = try cardOf(try graphOf(j), "Grace@Example.com");
    try expectEqualStrings("@grace", person.shortId);
    try expectEqualStrings("Grace Hopper", person.title);
    try expectEqualStrings("GH", person.initials.?);
}

test "View zooms the graph in and out while it shows, and the machine stays as it is" {
    const texts = journey.M.texts.en;
    try expectEqualStrings("Zoom In", texts.zoom_in);
    try expectEqualStrings("Zoom Out", texts.zoom_out);
    try expectEqualStrings("Actual Size", texts.actual_size);
    try expectEqualStrings("Originalgröße", journey.M.texts.of(.german).actual_size);

    const j = try graphed();
    defer j.destroy();
    const laid = j.app.issues_area.graph.changes;
    const zooms = [_]journey.M.Action{ .@"issues.zoom.in", .@"issues.zoom.out", .@"issues.zoom.actual" };
    // The scale is the shell's: each item leaves the graph as it was laid out, and the area shown.
    inline for (zooms) |zoom| {
        try expect(try j.can(zoom));
        j.send(zoom, {});
        try expectEqual(0, j.unresolved());
        try expectEqual(.graph, (try j.modelOf(.IssuesView)).layout);
        try expectEqual(laid, j.app.issues_area.graph.changes);
    }

    // The list and the board are not zoomed.
    j.send(.@"issues.layout", .{ .issuesLayout = .board });
    inline for (zooms) |zoom| try expect(!try j.can(zoom));
}

test "a card of the graph selects its issue, its commit or its person's page, and the graph stays as laid out" {
    const j = try graphed();
    defer j.destroy();
    j.send(.@"issues.commits.toggle", {});
    try j.answer(.@"Op.ReadNamingCommits", .{ .@"Git.NamingCommits" = .{} });
    j.send(.@"issues.people.toggle", {});
    const laid = j.app.issues_area.graph.changes;

    // An issue: selected, with its detail beside the graph, which reads its related commits; the
    // graph is not laid out again.
    j.send(.@"issue.select", .{ .issue = parent_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    var model = try j.modelOf(.IssuesView);
    try expectEqualStrings(parent_id, model.issue.?.id);
    const parent, _ = try cardOf(model.graph.?, parent_id);
    try expect(parent.selected);
    try expectEqual(laid, j.app.issues_area.graph.changes);
    // Hidden as the board's: another card selected reads nothing, and opened shows it again.
    j.send(.@"issues.detail.toggle", {});
    try expect((try j.modelOf(.IssuesView)).detailHidden);
    j.send(.@"issue.select", .{ .issue = sub_id });
    try expectEqual(0, j.unresolved());
    j.send(.@"issue.open", .{ .issue = sub_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    model = try j.modelOf(.IssuesView);
    try expect(!model.detailHidden);
    try expectEqualStrings(sub_id, model.issue.?.id);
    try expectEqual(laid, j.app.issues_area.graph.changes);

    // A commit, which the issue selected names not: the history shows it selected.
    j.send(.@"issue.commit.select", .{ .sha = head_sha });
    try j.expectStack(&.{.HistoryView});
    try expectEqual(null, (try j.request(.@"Op.ShowCommit")).request.@"Op.ShowCommit".page);
    try j.answer(.@"Op.ShowCommit", .{ .@"Git.Diff" = .{} });
    try expectEqualStrings(head_sha, (try j.modelOf(.HistoryView)).commit.?.sha);

    // A person: the area Authors shows Grace's page, with her commits by week.
    j.send(.@"area.select", .{ .area = .issues });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expectEqual(0, j.unresolved());
    j.send(.@"issue.person.show", .{ .author = "grace@example.com" });
    try j.expectStack(&.{.AuthorsView});
    const asked = (try j.request(.@"Op.ShowAuthors")).request.@"Op.ShowAuthors";
    try expectEqualStrings("grace@example.com", asked.weeks.?.email);
    try j.answer(.@"Op.ShowAuthors", .{ .@"Git.Authors" = .{} });
    try j.answer(.@"Op.ShowAuthors", .{ .@"Git.AuthorWeeks" = .{} });
    try expectEqual(0, j.unresolved());

    // Hidden, the graph names her not, nor the commit: the area Issues stays, and says nothing.
    j.send(.@"area.select", .{ .area = .issues });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    j.send(.@"issues.people.toggle", {});
    j.send(.@"issues.commits.toggle", {});
    j.send(.@"issue.person.show", .{ .author = "grace@example.com" });
    j.send(.@"issue.commit.select", .{ .sha = head_sha });
    try j.expectStack(&.{.IssuesView});
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.modelOf(.IssuesView)).notice);
}

test "a window quit on the graph opens on it, with the commits and the people it showed" {
    const j = try graphed();
    defer j.destroy();
    j.send(.@"issues.commits.toggle", {});
    try j.answer(.@"Op.ReadNamingCommits", .{ .@"Git.NamingCommits" = .{} });
    j.send(.@"issues.people.toggle", {});
    j.send(.@"app.quit", {});
    const quit = try j.step(.@"Op.SaveWindows", .@"State.Windows");
    try expectEqual(1, quit.issuesLayouts.len);
    try expectEqual(.graph, quit.issuesLayouts[0].layout);
    try expect(quit.issuesLayouts[0].showCommits and quit.issuesLayouts[0].showPeople);

    const k = try Journey.begin();
    defer k.destroy();
    try k.loadSaved(k.saved(.{ .issues_layouts = quit.issuesLayouts }));
    try k.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = k.status(.{ .commits = &commits }) });
    try k.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = example });
    try k.showIssues();
    try k.answer(.@"Op.ReadNamingCommits", .{ .@"Git.NamingCommits" = .{} });
    try expectEqual(0, k.unresolved());
    const model = try k.modelOf(.IssuesView);
    try expect(model.showCommits and model.showPeople);
    try expectEqualDeep(&all_kinds, try kindsOf(k, model.graph.?));
}

/// Commits of HEAD's history whose messages name the issues of `example`: one names the sub-issue
/// in its description, one the blocker and the issue no relation joins, and one holds the parent's
/// prefix in a longer word, which names no issue.
const naming = [_]t.CommitInfo{
    .{
        .sha = "c1000000a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2",
        .summary = "Draw the cards",
        .description = "Issue: d200000",
        .pushed = true,
        .tags = &.{},
    },
    .{
        .sha = "c2000000a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2",
        .summary = "Read #d300000 and d400000",
        .pushed = true,
        .tags = &.{},
    },
    .{ .sha = "c3000000a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2", .summary = "Not d1000009", .pushed = true, .tags = &.{} },
};

test "the graph shows the commits whose messages name its issues, read once for all of them" {
    const j = try graphed();
    defer j.destroy();
    const cells = try issueCells(j, try graphOf(j));
    j.send(.@"issues.commits.toggle", {});
    // One read of HEAD's history for what names any of the issues shown.
    const asked = try j.step(.@"Op.ReadNamingCommits", .@"Git.NamingCommits");
    try expectEqualStrings(head_sha, asked.from);
    try expectEqualDeep(&[_][]const u8{ "d100000", "d200000", "d300000", "d400000" }, asked.prefixes);
    const laid = j.app.issues_area.graph.changes;
    try j.answer(.@"Op.ReadNamingCommits", .{ .@"Git.NamingCommits" = .{ .commits = &naming } });
    try expectEqual(0, j.unresolved());
    try expect(laid != j.app.issues_area.graph.changes);

    // Each commit whose message names an issue stands beside the first it names, by its summary,
    // with a line from each issue it names; the one that names none stands nowhere, and the issues
    // stay where they stood.
    const graph = try graphOf(j);
    const drawn, const drawn_node = try cardOf(graph, naming[0].sha);
    try expectEqualStrings("Draw the cards", drawn.title);
    _, const sub_node = try cardOf(graph, sub_id);
    try expectEqual(sub_node.row, drawn_node.row);
    _, const read_node = try cardOf(graph, naming[1].sha);
    _, const blocker_node = try cardOf(graph, blocker_id);
    try expectEqual(blocker_node.row, read_node.row);
    try expectError(error.TestExpectedCard, cardOf(graph, naming[2].sha));
    try expectEqualDeep(cells, try issueCells(j, graph));
    var lines: usize = 0;
    for (graph.layout.edges) |edge| if (edge.kind == .commit and edge.to == indexOf(graph, naming[1].sha)) {
        lines += 1;
    };
    try expectEqual(2, lines);

    // A filter that narrows the graph reads nothing, nor one that widens it back; a card selected
    // reads nothing while HEAD stays.
    j.send(.@"issues.search", .{ .search = "legend" });
    j.send(.@"issues.search", .{ .search = "" });
    j.send(.@"issue.select", .{ .issue = alone_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expectEqual(0, j.unresolved());

    // A commit found so is shown in the history, searched by its sha.
    j.send(.@"issue.commit.select", .{ .sha = naming[0].sha });
    try j.expectStack(&.{.HistoryView});
    try expect((try j.request(.@"Op.ShowCommit")).request.@"Op.ShowCommit".page != null);
}

test "the commits that name the issues are read again for another HEAD, and a read that fails says nothing" {
    const j = try graphed();
    defer j.destroy();
    j.send(.@"issues.commits.toggle", {});
    try j.answer(.@"Op.ReadNamingCommits", .{ .@"Git.NamingCommits" = .{ .commits = &naming } });

    // HEAD moved: the next card selected reads them again, from the new HEAD.
    const moved = "e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4";
    const newer = [_]t.CommitInfo{ .{ .sha = moved, .summary = "Later", .pushed = false, .tags = &.{} }, commits[0] };
    j.notify(.{ .status = j.status(.{ .commits = &newer }) });
    j.send(.@"issue.select", .{ .issue = parent_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expectEqualStrings(moved, (try j.step(.@"Op.ReadNamingCommits", .@"Git.NamingCommits")).from);
    // It fails: the graph keeps the commits read before, and nothing says so.
    try j.fail(.@"Op.ReadNamingCommits", .{ .name = .@"Git.Failed", .cause = "fatal: bad object" });
    try expectEqual(0, j.unresolved());
    const model = try j.modelOf(.IssuesView);
    try expectEqual(null, model.notice);
    _ = try cardOf(model.graph.?, naming[0].sha);
    try j.expectStack(&.{.IssuesView});

    // Hidden, the graph reads none.
    j.send(.@"issues.commits.toggle", {});
    j.send(.@"issue.select", .{ .issue = sub_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expectEqual(0, j.unresolved());
}

test "a read of the commits that name the issues that HEAD moved under reads them once more" {
    const j = try graphed();
    defer j.destroy();
    j.send(.@"issues.commits.toggle", {});
    const reading = try j.idOf(.@"Op.ReadNamingCommits");
    // HEAD moves while they are read, and a card is selected: the read goes on.
    const moved = "e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4";
    const newer = [_]t.CommitInfo{ .{ .sha = moved, .summary = "Later", .pushed = false, .tags = &.{} }, commits[0] };
    j.notify(.{ .status = j.status(.{ .commits = &newer }) });
    j.send(.@"issue.select", .{ .issue = parent_id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expectEqual(reading, try j.idOf(.@"Op.ReadNamingCommits"));
    // It ends with the commits of HEAD as it was: they are read once more, of HEAD as it is.
    try j.answer(.@"Op.ReadNamingCommits", .{ .@"Git.NamingCommits" = .{ .commits = &naming } });
    try expect(reading != try j.idOf(.@"Op.ReadNamingCommits"));
    try expectEqualStrings(moved, (try j.step(.@"Op.ReadNamingCommits", .@"Git.NamingCommits")).from);
    try j.answer(.@"Op.ReadNamingCommits", .{ .@"Git.NamingCommits" = .{ .commits = &naming } });
    try expectEqual(0, j.unresolved());
}

/// The place of the card of `id` among the nodes of `graph`.
fn indexOf(graph: t.IssueGraphModel, id: []const u8) u32 {
    for (graph.layout.nodes, 0..) |node, i| if (std.mem.eql(u8, node.id, id)) return @intCast(i);
    unreachable;
}

/// An arrow key on the graph, `way`, which selects the card of `id`, whose commits the detail
/// reads.
fn stepTo(j: *Journey, way: t.StepWay, id: []const u8) !void {
    j.send(.@"issue.step", .{ .way = way });
    const model = try j.modelOf(.IssuesView);
    try expectEqualStrings(id, model.issue.?.id);
    try expect((try cardOf(model.graph.?, id))[0].selected);
    try expectEqualStrings(id, (try j.step(.@"Op.ReadIssueCommits", .@"Git.IssueCommits")).issue);
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
}

/// An arrow key on the graph, `way`, where no issue's card is that way of the one selected, `id`:
/// it stays selected, and nothing is read.
fn stepNowhere(j: *Journey, way: t.StepWay, id: []const u8) !void {
    j.send(.@"issue.step", .{ .way = way });
    try expectEqualStrings(id, (try j.modelOf(.IssuesView)).issue.?.id);
    try expectEqual(0, j.unresolved());
}

test "the arrow keys step to the nearest issue's card that way, past the commits and the people" {
    const j = try graphed();
    defer j.destroy();
    j.send(.@"issues.commits.toggle", {});
    try j.answer(.@"Op.ReadNamingCommits", .{ .@"Git.NamingCommits" = .{} });
    j.send(.@"issues.people.toggle", {});
    const laid = j.app.issues_area.graph.changes;
    // The parent with its sub-issue right of the blocker, under it; the blocker; the one alone.
    const graph = try graphOf(j);
    try expectEqualDeep(&[_][2]u32{ .{ 0, 0 }, .{ 1, 1 }, .{ 0, 2 }, .{ 0, 3 } }, try issueCells(j, graph));
    // HEAD's commit stands right of the parent, on its row, nearer than the sub-issue.
    _, const commit_node = try cardOf(graph, head_sha);
    try expectEqual(0, commit_node.row);

    // With no card selected, the first issue, top to bottom and left to right.
    try stepTo(j, .right, parent_id);
    try stepNowhere(j, .up, parent_id);
    try stepNowhere(j, .left, parent_id);
    try stepTo(j, .right, sub_id);
    try stepTo(j, .left, parent_id);
    // Down: the nearest row, then the nearest column.
    try stepTo(j, .down, sub_id);
    try stepTo(j, .down, blocker_id);
    try stepTo(j, .down, alone_id);
    try stepNowhere(j, .down, alone_id);
    try stepNowhere(j, .left, alone_id);
    // Right: the nearest column, then the nearest row.
    try stepTo(j, .right, sub_id);
    try stepTo(j, .down, blocker_id);
    // Up: the nearest row, then the nearest column, the left first.
    try stepTo(j, .up, sub_id);
    try stepTo(j, .up, parent_id);
    // The graph stays as it was laid out.
    try expectEqual(laid, j.app.issues_area.graph.changes);
}
