//! Journeys: the order of the list of the area Issues, a milestone's too, and of the board's
//! columns, which the person chooses by a criterion and a second for the issues equal by it, each
//! in its direction, as the views of git-native-issuez's terminal UI sort them. The board has its
//! own, Manual until the person chooses another, and its cards are reordered by hand only where
//! Manual is first, or second among the cards equal by the first, as git-native-issuez's board
//! reorders them. Each order is the window's, kept and saved as the layout of the area is.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;
const expectEqualDeep = std.testing.expectEqualDeep;

const time = 1794839400;

fn madeAt(seconds: i64) t.Author {
    return .{ .name = "Ada Lovelace", .email = "ada@example.com", .time = time + seconds, .offset = 60 };
}

const early_id = "c0000000-0000-4000-8000-000000000000";
const parent_id = "c1000000-0000-4000-8000-000000000001";
const urgent_sub_id = "c2000000-0000-4000-8000-000000000002";
const plain_sub_id = "c3000000-0000-4000-8000-000000000003";
const late_id = "c4000000-0000-4000-8000-000000000004";
const milestone_id = "m2000000-0000-4000-8000-000000000002";

/// The issues of the journeys, all open and made on one day, newest first: one of high priority
/// made last; two sub-issues of a parent, the first of high priority, the second of none; one of
/// high priority made right after the parent; and the parent, of low priority, made first, in the
/// milestone 2.0 with its sub-issues.
const example: t.Issues = .{
    .issues = &.{
        .{
            .id = late_id,
            .shortId = "c400000",
            .title = "Made last",
            .state = .open,
            .workflow = 0,
            .priority = .high,
            .author = madeAt(4000),
        },
        .{
            .id = urgent_sub_id,
            .shortId = "c200000",
            .title = "An urgent sub-issue",
            .state = .open,
            .workflow = 0,
            .milestone = milestone_id,
            .parent = parent_id,
            .priority = .high,
            .author = madeAt(3000),
        },
        .{
            .id = plain_sub_id,
            .shortId = "c300000",
            .title = "A sub-issue of no priority",
            .state = .open,
            .workflow = 0,
            .milestone = milestone_id,
            .parent = parent_id,
            .author = madeAt(2000),
        },
        .{
            .id = early_id,
            .shortId = "c000000",
            .title = "Made right after the parent",
            .state = .open,
            .workflow = 0,
            .priority = .high,
            .author = madeAt(100),
        },
        .{
            .id = parent_id,
            .shortId = "c100000",
            .title = "The parent",
            .state = .open,
            .workflow = 0,
            .milestone = milestone_id,
            .priority = .low,
            .author = madeAt(0),
        },
    },
    .milestones = &.{.{ .id = milestone_id, .name = "2.0", .status = .open, .done = 0, .total = 2 }},
    .workflowStates = &.{"backlog"},
};

fn issues(j: *Journey) !t.IssuesModel {
    return j.modelOf(.IssuesView);
}

fn expectRows(j: *Journey, ids: []const []const u8) !void {
    const rows = (try issues(j)).rows.?;
    const listed = try j.arena.allocator().alloc([]const u8, rows.len);
    for (listed, rows) |*id, row| id.* = row.id;
    try expectEqualDeep(ids, @as([]const []const u8, listed));
}

/// The criteria of `items`, and the one selected.
fn expectItems(
    items: []const t.IssueCriterionItem,
    criteria: []const t.IssueCriterion,
    selected: ?t.IssueCriterion,
) !void {
    try expectEqual(criteria.len, items.len);
    for (items, criteria) |item, criterion| {
        try expectEqual(criterion, item.criterion);
        try expectEqual(selected == criterion, item.selected);
    }
}

/// A session whose window opened `demo`, which keeps the example, with the area Issues shown.
fn shown() !*Journey {
    const j = try Journey.start(.{ .issues = example });
    errdefer j.destroy();
    try j.showIssues();
    j.asked.clearRetainingCapacity();
    return j;
}

test "the list is sorted by the criterion chosen in its direction, and the issues equal by it by a second" {
    const j = try shown();
    defer j.destroy();
    // The newest made first, each parent's sub-issues among themselves too.
    try expectRows(j, &.{ late_id, early_id, parent_id, urgent_sub_id, plain_sub_id });
    var model = try issues(j);
    try expectEqual(t.IssueOrder{}, model.order);
    try expectItems(model.sortBy, &.{ .created, .updated, .priority, .state, .rank }, .created);
    try expectItems(model.thenBy, &.{ .updated, .priority, .state, .rank }, null);
    try expect(try j.can(.@"issues.sort"));
    try expect(!try j.can(.@"issues.sort.then.reversed"));
    // Each direction has its words, by what comes first.
    try expectEqualStrings("Newest First", t.IssueCriterion.created.natural(.english));
    try expectEqualStrings("Lowest First", t.IssueCriterion.priority.reversed(.english));

    // By priority, the highest first and those with none last; two equal by it by their ids.
    j.send(.@"issues.sort", .{ .criterion = .priority });
    try expectRows(j, &.{ early_id, late_id, parent_id, urgent_sub_id, plain_sub_id });
    model = try issues(j);
    try expectItems(model.sortBy, &.{ .created, .updated, .priority, .state, .rank }, .priority);
    try expectItems(model.thenBy, &.{ .created, .updated, .state, .rank }, null);
    // Reversed, the lowest first, and those with none before them.
    j.send(.@"issues.sort.reversed", .{ .reversed = true });
    try expect((try issues(j)).order.first.reversed);
    try expectRows(j, &.{ parent_id, plain_sub_id, urgent_sub_id, early_id, late_id });
    j.send(.@"issues.sort.reversed", .{ .reversed = false });

    // Those of one priority by a second criterion, in its direction.
    j.send(.@"issues.sort.then", .{ .criterion = .created });
    try expectRows(j, &.{ late_id, early_id, parent_id, urgent_sub_id, plain_sub_id });
    model = try issues(j);
    try expectItems(model.thenBy, &.{ .created, .updated, .state, .rank }, .created);
    try expect(try j.can(.@"issues.sort.then.reversed"));
    j.send(.@"issues.sort.then.reversed", .{ .reversed = true });
    try expectRows(j, &.{ early_id, late_id, parent_id, urgent_sub_id, plain_sub_id });
    try expectEqual(t.IssueOrder{
        .first = .{ .criterion = .priority },
        .then = .{ .criterion = .created, .reversed = true },
    }, (try issues(j)).order);

    // The first's criterion is no second: it sorts by nothing, and says nothing.
    j.send(.@"issues.sort.then", .{ .criterion = .priority });
    try expectEqual(0, j.unresolved());
    try expectEqual(t.IssueCriterion.created, (try issues(j)).order.then.?.criterion);

    // The first changed to the second's criterion: the second goes, as it would be the first's.
    j.send(.@"issues.sort", .{ .criterion = .created });
    model = try issues(j);
    try expectEqual(t.IssueOrder{}, model.order);
    try expectItems(model.thenBy, &.{ .updated, .priority, .state, .rank }, null);
    try expect(!try j.can(.@"issues.sort.then.reversed"));
    try expectRows(j, &.{ late_id, early_id, parent_id, urgent_sub_id, plain_sub_id });

    // A second, then none again.
    j.send(.@"issues.sort.then", .{ .criterion = .priority });
    j.send(.@"issues.sort.then", .{ .criterion = null });
    try expectEqual(null, (try issues(j)).order.then);
}

test "a milestone's list is in the one order, and the board has its own" {
    const j = try shown();
    defer j.destroy();
    j.send(.@"issues.sort", .{ .criterion = .priority });
    j.send(.@"milestone.select", .{ .milestone = milestone_id });
    try expectEqualStrings("2.0", (try issues(j)).title);
    try expectRows(j, &.{ parent_id, urgent_sub_id, plain_sub_id });
    j.send(.@"issues.sort.reversed", .{ .reversed = true });
    try expectRows(j, &.{ parent_id, plain_sub_id, urgent_sub_id });
    // Every milestone's keeps it.
    j.send(.@"area.select", .{ .area = .issues });
    try expectRows(j, &.{ parent_id, plain_sub_id, urgent_sub_id, early_id, late_id });

    // The board is in the person's order until they choose another, which the list keeps not.
    j.send(.@"issues.sort.then", .{ .criterion = .created });
    j.send(.@"issues.layout", .{ .issuesLayout = .board });
    var board = try issues(j);
    try expectEqual(t.IssueOrder.manual, board.order);
    try expectItems(board.sortBy, &.{ .created, .updated, .priority, .state, .rank }, .rank);
    try expectItems(board.thenBy, &.{ .created, .updated, .priority, .state }, null);
    try expect(try j.can(.@"issues.sort"));
    try expect(!try j.can(.@"issues.sort.then.reversed"));
    try expectCards(j, &.{ parent_id, early_id, plain_sub_id, urgent_sub_id, late_id });
    j.send(.@"issues.sort", .{ .criterion = .priority });
    j.send(.@"issues.sort.then", .{ .criterion = .created });
    try expect(try j.can(.@"issues.sort.then.reversed"));
    j.send(.@"issues.sort.then.reversed", .{ .reversed = true });
    board = try issues(j);
    try expectEqual(t.IssueOrder{
        .first = .{ .criterion = .priority },
        .then = .{ .criterion = .created, .reversed = true },
    }, board.order);
    try expectCards(j, &.{ early_id, urgent_sub_id, late_id, parent_id, plain_sub_id });
    // Back on the list, in the order it had.
    j.send(.@"issues.layout", .{ .issuesLayout = .list });
    try expectEqual(t.IssueOrder{
        .first = .{ .criterion = .priority, .reversed = true },
        .then = .{ .criterion = .created },
    }, (try issues(j)).order);
}

/// The ids of the cards of the backlog, the first column of the board shown.
fn expectCards(j: *Journey, ids: []const []const u8) !void {
    const cards = (try issues(j)).columns[0].cards;
    const shown_ids = try j.arena.allocator().alloc([]const u8, cards.len);
    for (shown_ids, cards) |*id, card| id.* = card.id;
    try expectEqualDeep(ids, @as([]const []const u8, shown_ids));
}

/// The card of the issue `id` in the backlog.
fn cardOf(j: *Journey, id: []const u8) !t.IssueCard {
    for ((try issues(j)).columns[0].cards) |card| if (std.mem.eql(u8, card.id, id)) return card;
    return error.NoSuchCard;
}

/// The place the newest call of `Op.EditIssue` moves its issue to.
fn movedTo(j: *Journey) !t.IssuePlace {
    const r = (try j.request(.@"Op.EditIssue")).request;
    return r.@"Op.EditIssue".change.move.place;
}

/// A session whose window opened `demo`, which keeps `read`, with the area Issues shown as a board
/// sorted by priority, then by Manual: the highest first, and those of one priority in the person's
/// order, the oldest made first while none has a key.
fn byPriorityThenManual(read: t.Issues) !*Journey {
    const j = try Journey.start(.{ .issues = read });
    errdefer j.destroy();
    try j.showIssues();
    j.send(.@"issues.layout", .{ .issuesLayout = .board });
    j.send(.@"issues.sort", .{ .criterion = .priority });
    j.send(.@"issues.sort.then", .{ .criterion = .rank });
    j.asked.clearRetainingCapacity();
    return j;
}

test "the board sorted by priority then Manual reorders a card within its priority, and refuses it out of it" {
    const j = try byPriorityThenManual(example);
    defer j.destroy();
    try expectCards(j, &.{ early_id, urgent_sub_id, late_id, parent_id, plain_sub_id });
    const model = try issues(j);
    try expectEqualStrings("Cards are reordered among those of the same priority", model.reorderRefused.?);
    // Each card lands in the gaps around those of its priority, and moves up and down within them.
    const early = try cardOf(j, early_id);
    try expectEqual(t.IssueGaps{ .first = 0, .last = 3 }, early.lands.?);
    try expectEqual(null, early.up);
    try expectEqualStrings(late_id, early.down.?.before.?);
    const late = try cardOf(j, late_id);
    try expectEqualStrings(urgent_sub_id, late.up.?.before.?);
    try expectEqual(null, late.down);
    const parent = try cardOf(j, parent_id);
    try expectEqual(t.IssueGaps{ .first = 3, .last = 4 }, parent.lands.?);
    try expectEqual(null, parent.up);
    try expectEqual(null, parent.down);

    // Out of its group, or where it is, a move writes nothing and says nothing.
    j.send(.@"issue.move", .{ .issue = early_id, .column = 0, .before = plain_sub_id });
    j.send(.@"issue.move", .{ .issue = early_id, .column = 0 });
    j.send(.@"issue.move", .{ .issue = parent_id, .column = 0, .before = late_id });
    j.send(.@"issue.move", .{ .issue = late_id, .column = 0, .before = parent_id });
    try expectEqual(0, j.unresolved());

    // Down to the gap under its group: after the last card of its priority.
    j.send(.@"issue.move", (try cardOf(j, urgent_sub_id)).down.?);
    try expectEqualStrings(late_id, (try movedTo(j)).after);
    try expectCards(j, &.{ early_id, late_id, urgent_sub_id, parent_id, plain_sub_id });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = example });

    // Before a card of its priority: right before it.
    j.send(.@"issue.move", .{ .issue = late_id, .column = 0, .before = early_id });
    try expectEqualStrings(early_id, (try movedTo(j)).before);
    try expectCards(j, &.{ late_id, early_id, urgent_sub_id, parent_id, plain_sub_id });
}

/// The card `id` selected, and whether Move Up and Move Down are offered for it, in that order.
fn expectMoves(j: *Journey, id: []const u8, up: bool, down: bool) !void {
    j.send(.@"issue.select", .{ .issue = id });
    try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    try expectEqual(up, try j.can(.@"issue.move.up"));
    try expectEqual(down, try j.can(.@"issue.move.down"));
}

test "Move Up and Move Down stop at the ends of the card's group, and where the order reorders no card" {
    const j = try byPriorityThenManual(example);
    defer j.destroy();
    // early, urgent sub, late: one priority; parent alone in its own.
    try expectMoves(j, early_id, false, true);
    try expectMoves(j, late_id, true, false);
    try expectMoves(j, parent_id, false, false);

    // Down within its group: after the last card of its priority, as the card's own move is.
    try expectMoves(j, urgent_sub_id, true, true);
    j.send(.@"issue.move.down", {});
    try expectEqualStrings(late_id, (try movedTo(j)).after);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = example });

    // Sorted by Date Created alone, no card is reordered.
    j.send(.@"issues.sort.then", .{ .criterion = null });
    j.send(.@"issues.sort", .{ .criterion = .created });
    try expect(!try j.can(.@"issue.move.up"));
    try expect(!try j.can(.@"issue.move.down"));
    try expectEqual(0, j.unresolved());
}

test "a card dropped into another column lands where the board's order puts it" {
    var read = example;
    read.workflowStates = &.{ "backlog", "doing" };
    read.configuredStates = 2;
    const all = try std.testing.allocator.dupe(t.Issue, example.issues);
    defer std.testing.allocator.free(all);
    all[0].workflow = 1;
    read.issues = all;
    const j = try byPriorityThenManual(read);
    defer j.destroy();
    // Among those of its priority, before the card it is dropped on.
    j.send(.@"issue.move", .{ .issue = early_id, .column = 1, .before = late_id });
    try expectEqualStrings(early_id, (try j.params(.@"Op.EditIssue")).issue);
    try expectEqualStrings(late_id, (try movedTo(j)).before);
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = read });
    // Of a priority the column has none of: last, where the order puts it.
    j.send(.@"issue.move", .{ .issue = parent_id, .column = 1, .before = late_id });
    try expectEqual(.last, try movedTo(j));
    try j.answer(.@"Op.EditIssue", .{ .@"Git.EditIssue" = {} });
    try j.answer(.@"Op.EditIssue", .{ .@"Git.Issues" = read });

    // Sorted by Date Created alone, a card is reordered not, and goes last into another column.
    j.send(.@"issues.sort.then", .{ .criterion = null });
    j.send(.@"issues.sort", .{ .criterion = .created });
    j.send(.@"issue.move", .{ .issue = urgent_sub_id, .column = 1, .before = late_id });
    try expectEqual(.last, try movedTo(j));
}

test "the board sorted by Date Created alone, or by Manual bottom first, refuses a reorder and says why" {
    const j = try byPriorityThenManual(example);
    defer j.destroy();
    j.send(.@"issues.sort.then", .{ .criterion = null });
    j.send(.@"issues.sort", .{ .criterion = .created });
    try expectCards(j, &.{ late_id, urgent_sub_id, plain_sub_id, early_id, parent_id });
    var model = try issues(j);
    try expectEqualStrings("Sort by Manual, first or then, to reorder cards", model.reorderRefused.?);
    for (model.columns[0].cards) |card| {
        try expectEqual(null, card.lands);
        try expectEqual(null, card.up);
        try expectEqual(null, card.down);
    }
    j.send(.@"issue.move", .{ .issue = parent_id, .column = 0, .before = late_id });
    j.send(.@"issue.move", .{ .issue = late_id, .column = 0 });
    try expectEqual(0, j.unresolved());

    // By Manual, bottom first: reordered not either.
    j.send(.@"issues.sort", .{ .criterion = .rank });
    j.send(.@"issues.sort.reversed", .{ .reversed = true });
    model = try issues(j);
    try expectEqualStrings("Sort Manual Top First to reorder cards", model.reorderRefused.?);
    try expectCards(j, &.{ late_id, urgent_sub_id, plain_sub_id, early_id, parent_id });
    j.send(.@"issue.move", .{ .issue = parent_id, .column = 0, .before = late_id });
    try expectEqual(0, j.unresolved());

    // Top first: every card lands anywhere in its column, and nothing is refused.
    j.send(.@"issues.sort.reversed", .{ .reversed = false });
    model = try issues(j);
    try expectEqual(null, model.reorderRefused);
    try expectEqual(t.IssueGaps{ .first = 0, .last = 5 }, (try cardOf(j, late_id)).lands.?);
    j.send(.@"issue.move", .{ .issue = late_id, .column = 0, .before = parent_id });
    try expectEqualStrings(parent_id, (try movedTo(j)).before);
}

test "the order is kept as the layout is: the repository opened again takes it, and a quit saves it" {
    const j = try shown();
    defer j.destroy();
    const order: t.IssueOrder = .{
        .first = .{ .criterion = .state },
        .then = .{ .criterion = .updated, .reversed = true },
    };
    const board_order: t.IssueOrder = .{ .first = .{ .criterion = .priority }, .then = .{ .criterion = .rank } };
    j.send(.@"issues.layout", .{ .issuesLayout = .board });
    j.send(.@"issues.sort", .{ .criterion = .priority });
    j.send(.@"issues.sort.then", .{ .criterion = .rank });
    j.send(.@"issues.layout", .{ .issuesLayout = .list });
    j.send(.@"issues.sort", .{ .criterion = .state });
    j.send(.@"issues.sort.then", .{ .criterion = .updated });
    j.send(.@"issues.sort.then.reversed", .{ .reversed = true });
    // Another repository opened in the window has its own, and this one opened again its order,
    // as the layout is kept.
    try j.switchTo("/r/other", j.status(.{ .repository = "/r/other" }));
    try j.showIssues();
    try expectEqual(t.IssueOrder{}, (try issues(j)).order);
    try j.switchTo(journey.demo, j.status(.{}));
    try j.showIssues();
    try expectEqual(order, (try issues(j)).order);

    // The list in its order, laid out as the list, is saved with the window.
    j.send(.@"app.quit", {});
    const quit = try j.step(.@"Op.SaveWindows", .@"State.Windows");
    try expectEqual(1, quit.issuesLayouts.len);
    try expectEqual(t.IssuesLayout.list, quit.issuesLayouts[0].layout);
    try expectEqual(order, quit.issuesLayouts[0].order);
    try expectEqual(board_order, quit.issuesLayouts[0].boardOrder);

    // The next start reads it, and the window of the repository sorts its list and its board so.
    const k = try Journey.start(.{ .issues = example, .issues_layouts = quit.issuesLayouts });
    defer k.destroy();
    try k.showIssues();
    try expectEqual(order, (try issues(k)).order);
    k.send(.@"issues.layout", .{ .issuesLayout = .board });
    try expectEqual(board_order, (try issues(k)).order);

    // The board by Manual and the list the newest first again, the window says nothing of its
    // issues at the quit.
    k.send(.@"issues.sort.then", .{ .criterion = null });
    k.send(.@"issues.sort", .{ .criterion = .rank });
    k.send(.@"issues.layout", .{ .issuesLayout = .list });
    k.send(.@"issues.sort.then", .{ .criterion = null });
    k.send(.@"issues.sort", .{ .criterion = .created });
    k.send(.@"app.quit", {});
    try expectEqual(0, (try k.step(.@"Op.SaveWindows", .@"State.Windows")).issuesLayouts.len);
}

test "a window closed with its list in an order opens again in it" {
    const j = try shown();
    defer j.destroy();
    const first = j.window.?;
    j.send(.@"issues.sort", .{ .criterion = .rank });
    j.send(.@"repositoryList.toggle", {});
    j.send(.@"repository.openInNewWindow", .{ .repository = "/r/other" });
    try j.finishWith(.@"Op.OpenWindow", j.status(.{ .repository = "/r/other" }));
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    const other = j.window.?;
    j.sendIn(first, .@"window.close", {});

    // The next window of the repository sorts its list as the one closed did.
    j.sendIn(other, .@"repositoryList.toggle", {});
    j.send(.@"repository.openInNewWindow", .{ .repository = journey.demo });
    try j.finishWith(.@"Op.OpenWindow", j.status(.{}));
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = example });
    try j.showIssues();
    try expectEqual(t.IssueOrder{ .first = .{ .criterion = .rank } }, (try issues(j)).order);
}
