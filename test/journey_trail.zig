//! Journeys: the trail of the places a window showed, the areas and the History of a branch not
//! checked out, which Back and Forward go along (src/app/trail.zig): back to the Changes and
//! forward again, a new move that cuts the places ahead, a branch deleted and an area hidden passed
//! over, and Back withheld at the trail's start and of another repository opened.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const M = journey.M;
const t = journey.t;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

/// The tree of HEAD, which the area Files and the files of HEAD read.
const tree: t.FileTree = .{ .rev = "HEAD", .commit = "b2", .entries = &.{.{ .path = "app.js" }} };

/// Where HEAD was: the commit of `main` it is on.
const reflog: t.Reflog = .{ .entries = &.{.{
    .commit = .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{} },
    .subject = "checkout: moving from feature-x to main",
    .time = 1794839400,
}} };

/// The repository of the journeys, with a stash, so that each area of the sidebar is shown.
const over: journey.Over = .{ .stashes = journey.main_stash };

/// Each read the calls in flight wait for ends, with what the repository holds.
fn settle(j: *Journey) !void {
    while (true) {
        const calls = j.rt.calls(j.arena.allocator());
        const call = for (calls) |c| {
            if (j.rt.awaits(c.request.call.id)) break c;
        } else return;
        const result: M.Result = switch (call.request.waitsFor().?) {
            .@"Git.Files" => .{ .@"Git.Files" = tree },
            .@"Git.Reflog" => .{ .@"Git.Reflog" = reflog },
            .@"Git.Issues" => .{ .@"Git.Issues" = .{} },
            .@"Git.Authors" => .{ .@"Git.Authors" = .{} },
            .@"Git.StashEntryFiles" => .{ .@"Git.StashEntryFiles" = .{
                .sha = j.status(over).stashes[0].sha,
                .files = journey.app_js_modified,
            } },
            .@"Git.Log" => .{ .@"Git.Log" = .{ .commits = &.{}, .total = 0 } },
            else => |effect| {
                std.debug.print("{t} waits for {t}\n", .{ call.request.call.op, effect });
                return error.TestUnexpectedStep;
            },
        };
        j.resolve(call.request.call.id, .{ .result = result });
    }
}

/// A window on the Changes of the repository `over` holds.
fn begin() !*Journey {
    const j = try Journey.start(.{});
    j.notify(.{ .status = j.status(over) });
    try j.expectStack(&.{.ChangesView});
    return j;
}

/// The window shows the area `area`, from its row of the sidebar.
fn show(j: *Journey, area: t.Area) !void {
    j.send(.@"area.select", .{ .area = area });
    try settle(j);
}

/// The window shows the history of the branch `branch`, from its row of the sidebar.
fn showBranch(j: *Journey, branch: []const u8) !void {
    j.send(.@"branch.show", .{ .branch = branch });
    try settle(j);
    try j.expectStack(&.{.HistoryView});
}

/// Back, or Forward, from the view shown: `view` shows after it.
fn go(j: *Journey, comptime action: M.Action, view: M.View) !void {
    try expect(try j.can(action));
    j.send(action, {});
    try settle(j);
    try j.expectStack(&.{view});
}

/// The branch the sidebar selected whose history is shown, null for HEAD's.
fn branchShown(j: *Journey) ?[]const u8 {
    const history = j.state().history;
    return if (history.showsBranch) history.branch else null;
}

/// The toolbar's frame of the view shown.
fn chrome(j: *Journey) !t.Chrome {
    return switch ((try j.top()).view_model) {
        inline .ChangesView,
        .HistoryView,
        .IssuesView,
        .StashView,
        .ReflogView,
        .FilesView,
        .AuthorsView,
        => |model| model.chrome,
        else => error.TestExpectedMainView,
    };
}

test "from the Changes to the History, the Issues and a branch's history, back to the Changes and forward again" {
    const j = try begin();
    defer j.destroy();
    try show(j, .history);
    try j.expectStack(&.{.HistoryView});
    try expectEqualStrings("Back to Changes", (try chrome(j)).back);
    try show(j, .issues);
    try j.expectStack(&.{.IssuesView});
    try showBranch(j, "feature-x");
    try expectEqualStrings("feature-x", branchShown(j).?);
    try expectEqualStrings("Back to Issues", (try chrome(j)).back);
    try expectEqualStrings("Forward", (try chrome(j)).forward);
    try expect(!try j.can(.@"window.forward"));

    // Back along each place, to the Changes, where Back is withheld.
    try go(j, .@"window.back", .IssuesView);
    try expectEqualStrings("Back to History", (try chrome(j)).back);
    try expectEqualStrings("Forward to feature-x", (try chrome(j)).forward);
    try go(j, .@"window.back", .HistoryView);
    // History is HEAD's: the branch shown before is so no more.
    try expectEqual(null, branchShown(j));
    try go(j, .@"window.back", .ChangesView);
    try expect(!try j.can(.@"window.back"));
    try expectEqualStrings("Back", (try chrome(j)).back);
    try expectEqualStrings("Forward to History", (try chrome(j)).forward);

    // Forward again, to the branch's history, where Forward is withheld: the moves added no place.
    try go(j, .@"window.forward", .HistoryView);
    try expectEqual(null, branchShown(j));
    try go(j, .@"window.forward", .IssuesView);
    try go(j, .@"window.forward", .HistoryView);
    try expectEqualStrings("feature-x", branchShown(j).?);
    try expect(!try j.can(.@"window.forward"));
    try go(j, .@"window.back", .IssuesView);
}

test "a move to a new place cuts the places ahead, and one to the place shown adds none" {
    const j = try begin();
    defer j.destroy();
    try show(j, .history);
    try show(j, .issues);
    try go(j, .@"window.back", .HistoryView);
    try expect(try j.can(.@"window.forward"));
    // The History again: the window stands where it stood, with the Issues ahead.
    try show(j, .history);
    try expectEqualStrings("Forward to Issues", (try chrome(j)).forward);
    // The Files: the Issues ahead are cut.
    try show(j, .files);
    try j.expectStack(&.{.FilesView});
    try expect(!try j.can(.@"window.forward"));
    try go(j, .@"window.back", .HistoryView);
    try expectEqualStrings("Forward to Files", (try chrome(j)).forward);
    try go(j, .@"window.back", .ChangesView);
    try expect(!try j.can(.@"window.back"));
}

test "Back and Forward pass over a branch deleted and an area hidden" {
    const j = try begin();
    defer j.destroy();
    try showBranch(j, "feature-x");
    try show(j, .issues);
    try show(j, .history);
    try expectEqualStrings("Back to Issues", (try chrome(j)).back);

    // View hides the Issues: Back passes over them, to the branch.
    j.send(.@"sidebar.issues.toggle", {});
    try j.finishEmpty(.@"Op.SaveSettings");
    try expectEqualStrings("Back to feature-x", (try chrome(j)).back);

    // The branch is deleted outside GitDesk: Back passes over it too, to the Changes.
    j.notify(.{ .status = j.status(.{ .stashes = over.stashes, .branches = &.{"main"} }) });
    try expectEqualStrings("Back to Changes", (try chrome(j)).back);
    try go(j, .@"window.back", .ChangesView);
    try expectEqualStrings("Forward to History", (try chrome(j)).forward);
    try go(j, .@"window.forward", .HistoryView);
    try expect(!try j.can(.@"window.forward"));
}

test "Back is withheld at the trail's start, and once another repository is opened" {
    const j = try begin();
    defer j.destroy();
    try expect(!try j.can(.@"window.back"));
    try expect(!try j.can(.@"window.forward"));
    try expectEqualStrings("Back", (try chrome(j)).back);
    // The Changes again add no place.
    try show(j, .changes);
    try expect(!try j.can(.@"window.back"));
    try show(j, .history);
    try expect(try j.can(.@"window.back"));

    // Another repository opens in the window: its trail starts with the view it shows.
    try j.switchTo("/r/other", j.status(.{ .repository = "/r/other" }));
    try expect(!try j.can(.@"window.back"));
    try expect(!try j.can(.@"window.forward"));
}

test "Back and Forward go from each area to each other, and to a branch's history" {
    const j = try begin();
    defer j.destroy();
    for ([_]t.Area{ .history, .issues, .stash, .reflog, .files, .authors }) |area| try show(j, area);
    try showBranch(j, "feature-x");

    // Back from each, to the Changes.
    const behind = [_]M.View{ .AuthorsView, .FilesView, .ReflogView, .StashView, .IssuesView, .HistoryView };
    for (behind) |view| try go(j, .@"window.back", view);
    try go(j, .@"window.back", .ChangesView);

    // Forward from each, to the branch's history.
    for ([_]M.View{ .HistoryView, .IssuesView, .StashView, .ReflogView, .FilesView, .AuthorsView }) |view| {
        try go(j, .@"window.forward", view);
    }
    try go(j, .@"window.forward", .HistoryView);
    try expectEqualStrings("feature-x", branchShown(j).?);

    // The Changes after it: Back goes to the branch, and Forward to the Changes again.
    try show(j, .changes);
    try go(j, .@"window.back", .HistoryView);
    try expectEqualStrings("feature-x", branchShown(j).?);
    try go(j, .@"window.forward", .ChangesView);
}
