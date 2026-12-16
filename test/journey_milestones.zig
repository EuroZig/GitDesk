//! Journeys: a milestone of the sidebar is made to wait for another, and stops waiting, from the
//! items Waits For of its menu, as git-native-issuez's terminal UI makes it
//! (docs/adr/0286-issues-are-an-area-of-the-window.md). The menu offers each milestone it waits
//! for, checked, and each open one it can wait for: not itself, and none that waits for it, itself
//! or through others. A write reads the issues again after it, whether it failed or not.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;
const expectEqualDeep = std.testing.expectEqualDeep;

const old_id = "m0000000-0000-4000-8000-000000000000";
const pipeline_id = "m2000000-0000-4000-8000-000000000002";
const launch_id = "m3000000-0000-4000-8000-000000000003";
const next_id = "m1000000-0000-4000-8000-000000000001";

/// The milestones as the library lists them: 0.9 completed; Pipeline; Launch, which waits for
/// Pipeline, open, and so after it; and 1.0, which waits for none.
const listed = [_]t.Milestone{
    .{ .id = old_id, .name = "0.9", .status = .completed, .done = 0, .total = 0 },
    .{ .id = pipeline_id, .name = "Pipeline", .status = .open, .done = 0, .total = 1 },
    .{
        .id = launch_id,
        .name = "Launch",
        .status = .open,
        .done = 0,
        .total = 0,
        .blockedBy = &.{pipeline_id},
        .blocked = true,
    },
    .{ .id = next_id, .name = "1.0", .status = .open, .done = 2, .total = 4 },
};
const read: t.Issues = .{ .milestones = &listed };

/// `read`, with 1.0 waiting for Launch too, which waits for Pipeline.
const next_waits = [_]t.Milestone{
    listed[0],
    listed[1],
    listed[2],
    .{
        .id = next_id,
        .name = "1.0",
        .status = .open,
        .done = 2,
        .total = 4,
        .blockedBy = &.{launch_id},
        .blocked = true,
    },
};
const read_waiting: t.Issues = .{ .milestones = &next_waits };

/// The row of the sidebar of the milestone `id`.
fn row(j: *Journey, id: []const u8) !t.MilestoneItem {
    for ((try j.modelOf(.ChangesView)).chrome.sidebar.milestones) |item| if (std.mem.eql(u8, item.id, id)) return item;
    return error.TestExpectedRow;
}

/// The items Waits For of the menu of the milestone `id`, each its name, checked with a `✓`.
fn offered(j: *Journey, id: []const u8) ![]const []const u8 {
    const options = (try row(j, id)).waitOptions;
    const names = try j.arena.allocator().alloc([]const u8, options.len);
    for (names, options) |*name, option| {
        name.* = if (option.selected) try j.arena.allocator().print("✓ {s}", .{option.name}) else option.name;
    }
    return names;
}

fn expectOffered(j: *Journey, id: []const u8, names: []const []const u8) !void {
    try expectEqualDeep(names, try offered(j, id));
}

/// The change of the milestone the newest call of `Op.EditMilestone` writes.
fn edited(j: *Journey) !t.MilestoneEdit {
    return (try j.request(.@"Op.EditMilestone")).request.@"Op.EditMilestone";
}

test "a milestone waits for one its menu offers, and stops waiting for it" {
    const j = try Journey.start(.{ .issues = read });
    defer j.destroy();
    // Each its open ones: not itself, not the completed 0.9, and not Launch for Pipeline, which waits
    // for it; Launch's Pipeline checked.
    try expectOffered(j, pipeline_id, &.{"1.0"});
    try expectOffered(j, launch_id, &.{ "✓ Pipeline", "1.0" });
    try expectOffered(j, next_id, &.{ "Pipeline", "Launch" });

    // 1.0 waits for Launch: written, then the issues read again, and its row says so.
    j.send(.@"milestone.waitFor", .{ .milestone = next_id, .waitsFor = launch_id });
    const waits = try edited(j);
    try expectEqualStrings(next_id, waits.milestone);
    try expectEqualDeep(@as([]const []const u8, &.{launch_id}), waits.blockedBy.add);
    try expectEqual(0, waits.blockedBy.remove.len);
    // The write's report comes again once the call went on, as an executor's may: refused as stale.
    try j.answerTwice(.@"Op.EditMilestone", .{ .@"Git.EditMilestone" = {} });
    try j.answer(.@"Op.EditMilestone", .{ .@"Git.Issues" = read_waiting });
    try expectEqual(0, j.unresolved());
    try expectEqualStrings("Waits for Launch", (try row(j, next_id)).waitsFor.?);
    try expectOffered(j, next_id, &.{ "Pipeline", "✓ Launch" });
    // Pipeline can't wait for 1.0 any more, which waits for it through Launch.
    try expectOffered(j, pipeline_id, &.{});

    // Launch stops waiting for Pipeline.
    j.send(.@"milestone.stopWaiting", .{ .milestone = launch_id, .waitsFor = pipeline_id });
    const stops = try edited(j);
    try expectEqualStrings(launch_id, stops.milestone);
    try expectEqual(0, stops.blockedBy.add.len);
    try expectEqualDeep(@as([]const []const u8, &.{pipeline_id}), stops.blockedBy.remove);
    try j.answer(.@"Op.EditMilestone", .{ .@"Git.EditMilestone" = {} });
    try j.answer(.@"Op.EditMilestone", .{ .@"Git.Issues" = read });
    try expectEqual(0, j.unresolved());
}

test "what a milestone's menu doesn't offer does nothing, and says nothing" {
    const j = try Journey.start(.{ .issues = read_waiting });
    defer j.destroy();
    // Itself; a completed one; Pipeline for 1.0, which waits for it through Launch; Launch again;
    // one it doesn't wait for, stopped; a milestone that is not there, and one that is completed.
    j.send(.@"milestone.waitFor", .{ .milestone = next_id, .waitsFor = next_id });
    j.send(.@"milestone.waitFor", .{ .milestone = next_id, .waitsFor = old_id });
    j.send(.@"milestone.waitFor", .{ .milestone = pipeline_id, .waitsFor = next_id });
    j.send(.@"milestone.waitFor", .{ .milestone = next_id, .waitsFor = launch_id });
    j.send(.@"milestone.stopWaiting", .{ .milestone = next_id, .waitsFor = pipeline_id });
    j.send(.@"milestone.waitFor", .{ .milestone = "no-such-id", .waitsFor = pipeline_id });
    j.send(.@"milestone.waitFor", .{ .milestone = old_id, .waitsFor = pipeline_id });
    try expectEqual(0, j.unresolved());
    try j.expectView(.ChangesView);
}

test "a milestone that can't be made to wait says why, and its issues are read again" {
    const j = try Journey.start(.{ .issues = read });
    defer j.destroy();
    j.send(.@"milestone.waitFor", .{ .milestone = pipeline_id, .waitsFor = next_id });
    // Another made 1.0 wait for Launch meanwhile, which the library refuses as a loop.
    try j.fail(.@"Op.EditMilestone", .{ .name = .@"Git.Failed", .cause = "git issue said no" });
    try j.answer(.@"Op.EditMilestone", .{ .@"Git.Issues" = read_waiting });
    try expectEqual(0, j.unresolved());
    try expectEqualStrings("Couldn't Change the Milestone", (try j.modelOf(.ErrorDialog)).title);
    j.send(.@"dialog.cancel", {});
    // What was read again shows: Pipeline can't wait for 1.0.
    try expectOffered(j, pipeline_id, &.{});
    try expect(try j.can(.@"milestone.waitFor"));
}
