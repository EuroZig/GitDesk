//! Journeys: the order of the list of the area Issues, a milestone's too, which the person chooses
//! by a criterion and a second for the issues equal by it, each in its direction, as the views of
//! git-native-issuez's terminal UI sort them; the board is in the person's order, and offers none.
//! The order is the window's, kept and saved as the layout of the area is.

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
    j.send(.@"area.select", .{ .area = .issues });
    try j.readHeadFiles(&.{});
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

test "a milestone's list is in the one order, and the board offers none" {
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

    // The board is in the person's order: no control of the order, nor its actions.
    j.send(.@"issues.sort.then", .{ .criterion = .created });
    j.send(.@"issues.layout", .{ .issuesLayout = .board });
    const board = try issues(j);
    try expectEqual(0, board.sortBy.len);
    try expectEqual(0, board.thenBy.len);
    const actions = [_]journey.M.Action{
        .@"issues.sort",
        .@"issues.sort.reversed",
        .@"issues.sort.then",
        .@"issues.sort.then.reversed",
    };
    for (actions) |action| try expect(!try j.can(action));
    // Back on the list, in the order it had.
    j.send(.@"issues.layout", .{ .issuesLayout = .list });
    try expectEqual(t.IssueOrder{
        .first = .{ .criterion = .priority, .reversed = true },
        .then = .{ .criterion = .created },
    }, (try issues(j)).order);
}

test "the order is kept as the layout is: the repository opened again takes it, and a quit saves it" {
    const j = try shown();
    defer j.destroy();
    const order: t.IssueOrder = .{
        .first = .{ .criterion = .state },
        .then = .{ .criterion = .updated, .reversed = true },
    };
    j.send(.@"issues.sort", .{ .criterion = .state });
    j.send(.@"issues.sort.then", .{ .criterion = .updated });
    j.send(.@"issues.sort.then.reversed", .{ .reversed = true });
    // Another repository opened in the window has its own, and this one opened again its order,
    // as the layout is kept.
    try j.switchTo("/r/other", j.status(.{ .repository = "/r/other" }));
    j.send(.@"area.select", .{ .area = .issues });
    try j.readHeadFiles(&.{});
    try expectEqual(t.IssueOrder{}, (try issues(j)).order);
    try j.switchTo(journey.demo, j.status(.{}));
    j.send(.@"area.select", .{ .area = .issues });
    try j.readHeadFiles(&.{});
    try expectEqual(order, (try issues(j)).order);

    // The list in its order, laid out as the list, is saved with the window.
    j.send(.@"app.quit", {});
    const quit = try j.step(.@"Op.SaveWindows", .@"State.Windows");
    try expectEqual(1, quit.issuesLayouts.len);
    try expectEqual(t.IssuesLayout.list, quit.issuesLayouts[0].layout);
    try expectEqual(order, quit.issuesLayouts[0].order);

    // The next start reads it, and the window of the repository sorts its list so.
    const k = try Journey.begin();
    defer k.destroy();
    try k.gitFound(journey.new_git);
    var saved = k.saved(.{});
    saved.issuesLayouts = quit.issuesLayouts;
    try k.answer(.@"Op.LoadAppState", .{ .@"State.Read" = saved });
    try k.answer(.@"Op.LoadAppState", .{ .@"Git.Identity" = .{} });
    try k.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = k.status(.{}) });
    try k.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = example });
    k.send(.@"area.select", .{ .area = .issues });
    try k.readHeadFiles(&.{});
    try expectEqual(order, (try issues(k)).order);

    // Sorted the newest first again, the window says nothing of its issues at the quit.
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
    j.send(.@"area.select", .{ .area = .issues });
    try j.readHeadFiles(&.{});
    try expectEqual(t.IssueOrder{ .first = .{ .criterion = .rank } }, (try issues(j)).order);
}
