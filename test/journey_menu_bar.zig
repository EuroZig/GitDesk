//! Journeys: the menu bar's items of a stack, of git-flow, of the files checked, of the file
//! selected, of the repository open, Back and Forward, and the items of a milestone's menu in the
//! sidebar act from every view of a repository that accepts the global actions, the menus and the
//! popovers among them, and say there why they are not offered
//! (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md).

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const Over = journey.Over;
const t = journey.t;
const M = journey.M;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;

/// `feature/ui` stacked on `feature/api`, stacked on `main`, beside git-flow's `develop`.
const branches: []const []const u8 = &.{ "main", "develop", "feature/api", "feature/ui" };
const flow: t.GitFlow = .{ .production = "main", .development = "develop", .prefixes = .{} };

/// The tips of the stack, whose middle moved on: `feature/ui` was made on `feature/api` at `a1`,
/// which is at `a2` now.
const behind_tips: []const t.BranchTip = &.{
    .{ .branch = "main", .committed = 0 },
    .{ .branch = "feature/api", .committed = 0, .parent = "main", .base = "m1" },
    .{ .branch = "feature/ui", .committed = 0, .parent = "feature/api", .base = "a1", .behindParent = 1 },
};
/// Each branch of the stack on its parent's tip.
const restacked_tips: []const t.BranchTip = &.{
    .{ .branch = "main", .committed = 0 },
    .{ .branch = "feature/api", .committed = 0, .parent = "main", .base = "m1" },
    .{ .branch = "feature/ui", .committed = 0, .parent = "feature/api", .base = "a2" },
};
const counts: []const t.BranchCount = &.{
    .{ .branch = "main", .tip = "m1" },
    .{ .branch = "feature/api", .tip = "a2" },
    .{ .branch = "feature/ui", .tip = "u1" },
};
const submodules = [_]t.SubmoduleInfo{
    .{ .path = "libs/core", .sha = "1eaabe34fc6f486367a176207420378f587d3b48", .state = .current },
};

/// The repository the views open over: the feature `feature/ui` checked out, behind its parent,
/// published nowhere, with the changes of `app.js` and `notes.txt`, a stash and a submodule.
const behind: Over = .{
    .branch = "feature/ui",
    .branches = branches,
    .published = &.{"main"},
    .branchTips = behind_tips,
    .branchCounts = counts,
    .gitFlow = flow,
    .stashes = &.{journey.stashOf("feature/ui", true)},
    .submodules = &submodules,
};

/// Sends `action` where it is offered, and cancels the dialog it opens: an error where it isn't.
fn sendAndCancel(j: *Journey, comptime action: M.Action, payload: M.PayloadOf(action)) !void {
    try j.expectOffered(action);
    j.send(action, payload);
    try expect(try j.can(.@"dialog.cancel"));
    j.send(.@"dialog.cancel", {});
}

fn restackAndGitFlow(j: *Journey, view: M.View) !void {
    // The changes are stashed first, which the dialog asks.
    try sendAndCancel(j, .@"branch.restack", {});
    try j.home(behind);
    try j.openView(view, behind);
    try sendAndCancel(j, .@"gitflow.finish.open", {});
    try j.home(behind);
    try j.openView(view, behind);
    try sendAndCancel(j, .@"gitflow.start.open", .{ .kind = .feature });
    try j.home(behind);
    try j.openView(view, behind);
    try sendAndCancel(j, .@"gitflow.edit.open", {});
}

fn stashChecked(j: *Journey, _: M.View) !void {
    // The branch has a stash: the files checked are stashed once the person says so.
    try sendAndCancel(j, .@"changes.stashChecked", {});
}

/// View › Show Refs in Sidebar, chosen twice: the area Refs is shown or hidden, and back as it was.
fn toggleRefs(j: *Journey, _: M.View) !void {
    const was = j.state().settings.showRefs;
    try j.expectOffered(.@"sidebar.refs.toggle");
    j.send(.@"sidebar.refs.toggle", {});
    try j.settle(behind);
    try expectEqual(!was, j.state().settings.showRefs);
    j.send(.@"sidebar.refs.toggle", {});
    try j.settle(behind);
    try expectEqual(was, j.state().settings.showRefs);
}

test "View › Show Refs in Sidebar acts from every view of a repository" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try j.tour(behind, toggleRefs);
}

/// View › Back, then Forward: the window goes to the place behind on its trail, and to the one it
/// came from again, which shows without the menu or popover. Another area shown and Back again put
/// a place ahead, and `view` opened again, Forward goes there from it.
fn backAndForward(j: *Journey, view: M.View) !void {
    // The area `view` is of, and the other the trail holds beside it: the History beside the
    // Changes, the Changes beside every other area.
    const of_view: M.View = switch (view) {
        .HistoryView, .CommitContextMenu, .CommittedFileContextMenu => .HistoryView,
        .StashView, .StashFileContextMenu => .StashView,
        .FilesView, .TreeFileContextMenu => .FilesView,
        .ReflogView, .IssuesView, .AuthorsView, .RefsView => view,
        else => .ChangesView,
    };
    const away: t.Area, const of_away: M.View = if (of_view == .ChangesView)
        .{ .history, .HistoryView }
    else
        .{ .changes, .ChangesView };
    try sendOffered(j, .@"window.back", of_away);
    try sendOffered(j, .@"window.forward", of_view);
    j.send(.@"area.select", .{ .area = away });
    try j.settle(behind);
    try sendOffered(j, .@"window.back", of_view);
    try j.openView(view, behind);
    try sendOffered(j, .@"window.forward", of_away);
}

/// Sends `action`, which takes no payload, where it is offered, and expects `shown` on top after
/// it: an error where it isn't offered.
fn sendOffered(j: *Journey, comptime action: M.Action, shown: M.View) !void {
    try j.expectOffered(action);
    j.send(action, {});
    try j.settle(behind);
    j.expectView(shown) catch |e| {
        std.debug.print("{t} showed {t}, not {t}\n", .{ action, (try j.top()).view, shown });
        return e;
    };
}

test "View › Back and Forward act from every view of a repository" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(behind) });
    try j.settle(behind);
    // The History behind the Changes, so that each view opened from the Changes has a place behind.
    j.send(.@"area.select", .{ .area = .history });
    try j.settle(behind);
    j.send(.@"area.select", .{ .area = .changes });
    try j.settle(behind);
    try j.tour(behind, backAndForward);
}

test "Restack and the items of git-flow act from every view of a repository" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try j.tour(behind, restackAndGitFlow);
}

test "Stash Checked Files acts from every view of a repository, and says there why not" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(behind) });
    j.send(.@"changes.file.toggleInclude", .{ .path = "notes.txt" });
    try j.tour(behind, stashChecked);
    // No file checked.
    j.send(.@"changes.file.toggleInclude", .{ .path = "app.js" });
    try j.tour(behind, struct {
        fn act(o: *Journey, _: M.View) !void {
            const held = (try o.withheld(.@"changes.stashChecked")) orelse return error.TestExpectedWithheld;
            try expectEqual(M.Reason{ .checkedStashable = .noneChecked }, held.reason);
        }
    }.act);
}

/// Restack is withheld for `reason` in the view on top.
fn restackWithheld(j: *Journey, reason: t.RestackWithheld) !void {
    const held = (try j.withheld(.@"branch.restack")) orelse return error.TestExpectedWithheld;
    try expectEqual(M.reasonOf(.canRestack, reason), held.reason);
}

test "Restack says why not in every view of a repository: a branch of the stack elsewhere, or none behind" {
    const j = try Journey.start(.{});
    defer j.destroy();
    var elsewhere = behind;
    elsewhere.worktrees = &.{
        .{ .path = journey.demo, .branch = "feature/ui", .main = true },
        .{ .path = "/r/demo-api", .branch = "feature/api" },
    };
    try j.tour(elsewhere, struct {
        fn act(o: *Journey, _: M.View) !void {
            try restackWithheld(o, .inWorktree);
        }
    }.act);
    var restacked = behind;
    restacked.branchTips = restacked_tips;
    try j.tour(restacked, struct {
        fn act(o: *Journey, _: M.View) !void {
            try restackWithheld(o, .upToDate);
        }
    }.act);
}

test "Push says why not in every view of a repository whose branch is behind its upstream" {
    const j = try Journey.start(.{});
    defer j.destroy();
    var pulled = behind;
    pulled.published = &.{ "main", "feature/ui" };
    pulled.behind = 1;
    try j.tour(pulled, struct {
        fn act(o: *Journey, _: M.View) !void {
            const held = (try o.withheld(.@"remote.push")) orelse return error.TestExpectedWithheld;
            try expectEqual(M.reasonOf(.canPush, .behind), held.reason);
        }
    }.act);
}

/// The items Waits For of a milestone's menu in the sidebar, which is beside every view: offered,
/// and, with no milestone read, refused in the message that sends them, quietly.
fn waitForMilestone(j: *Journey, _: M.View) !void {
    const choice: t.MilestoneWaitChoice = .{ .milestone = "m1", .waitsFor = "m2" };
    inline for (.{ .@"milestone.waitFor", .@"milestone.stopWaiting" }) |action| {
        try j.expectOffered(action);
        j.send(action, choice);
        try expectEqual(0, j.unresolved());
    }
}

test "The items Waits For of a milestone's menu act from every view of a repository" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try j.tour(behind, waitForMilestone);
}

const vscode: t.Program = .{ .id = "vscode", .name = "Visual Studio Code" };

/// Open in Diff Tool, offered where a file of the changes or of the commits selected is: the menu
/// of a changed file, of a commit's file and of the gutter of the changes' diff. The changes and
/// the history the tour opens have no file selected; everywhere else, a file of the stash or of a
/// tree among them, there is nothing to be compared with.
fn compare(j: *Journey, view: M.View) !void {
    const reason: ?t.DiffToolWithheld = switch (view) {
        .ChangedFileContextMenu, .CommittedFileContextMenu, .DiffGutterContextMenu => null,
        .ChangesView, .HistoryView => .notOne,
        else => .notCompared,
    };
    if (reason) |why| {
        if (try j.can(.@"file.openInDiffTool")) {
            std.debug.print("Open in Diff Tool is offered in {t}\n", .{view});
            return error.TestExpectedNotOffered;
        }
        const held = try j.withheld(.@"file.openInDiffTool");
        // A view that holds no file of its own, as a popover, may not list the item at all.
        if (held == null and why == .notCompared) return;
        if (held == null) {
            std.debug.print("Open in Diff Tool is not withheld in {t}\n", .{view});
            return error.TestExpectedWithheld;
        }
        expectEqual(M.reasonOf(.fileForDiffTool, why), held.?.reason) catch |e| {
            std.debug.print("Open in Diff Tool in {t}\n", .{view});
            return e;
        };
        return;
    }
    try j.expectOffered(.@"file.openInDiffTool");
    j.send(.@"file.openInDiffTool", {});
    const call = try j.params(.@"Op.OpenInDiffTool");
    switch (view) {
        .ChangedFileContextMenu => try std.testing.expectEqualStrings("notes.txt", call.of.working.path),
        .CommittedFileContextMenu => try std.testing.expectEqualStrings("app.js", call.of.commit.path),
        // The gutter of the changes' diff compares the change of the working tree.
        .DiffGutterContextMenu => try std.testing.expectEqualStrings("app.js", call.of.working.path),
        else => unreachable,
    }
    try j.answer(.@"Op.OpenInDiffTool", .{ .@"Git.DiffTool" = {} });
}

test "Open in Diff Tool acts from the views of a file of the changes or of the commits selected" {
    const j = try Journey.start(.{ .settings = .{ .diffTool = vscode } });
    defer j.destroy();
    try j.tour(behind, compare);
    // The changes with a file selected: its change of the working tree.
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try j.settle(behind);
    try j.expectView(.ChangesView);
    try j.expectOffered(.@"file.openInDiffTool");
    j.send(.@"file.openInDiffTool", {});
    try std.testing.expectEqualStrings("app.js", (try j.params(.@"Op.OpenInDiffTool")).of.working.path);
    try j.answer(.@"Op.OpenInDiffTool", .{ .@"Git.DiffTool" = {} });
    // The history with a file of its commit selected.
    j.send(.@"area.select", .{ .area = .history });
    try j.settle(behind);
    j.send(.@"commit.select", .{ .shas = &.{"b2"} });
    try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = .{ .files = journey.app_js_modified } }, j.status(behind));
    j.send(.@"commitFile.select", .{ .path = "app.js" });
    try j.settle(behind);
    try j.expectView(.HistoryView);
    try j.expectOffered(.@"file.openInDiffTool");
    j.send(.@"file.openInDiffTool", {});
    const call = try j.params(.@"Op.OpenInDiffTool");
    try std.testing.expectEqualStrings("app.js", call.of.commit.path);
    try j.answer(.@"Op.OpenInDiffTool", .{ .@"Git.DiffTool" = {} });
}

test "Force Push acts from the menu of a diff's gutter of a branch that diverged from its upstream" {
    const j = try Journey.start(.{});
    defer j.destroy();
    var diverged = behind;
    diverged.published = branches;
    diverged.ahead = 1;
    diverged.behind = 1;
    j.notify(.{ .status = j.status(diverged) });
    try j.settle(diverged);
    try j.openView(.DiffGutterContextMenu, diverged);
    try sendAndCancel(j, .@"remote.forcePush", {});
}

test "Pull and Force Push act from the menu of a stashed file of a branch that diverged, and Push says why not" {
    const j = try Journey.start(.{});
    defer j.destroy();
    var diverged = behind;
    diverged.published = branches;
    diverged.ahead = 1;
    diverged.behind = 1;
    j.notify(.{ .status = j.status(diverged) });
    try j.settle(diverged);
    try j.openView(.StashFileContextMenu, diverged);
    try expect(!try j.can(.@"remote.push"));
    try sendAndCancel(j, .@"remote.forcePush", {});
    try j.home(diverged);
    try j.openView(.StashFileContextMenu, diverged);
    try expect(try j.can(.@"remote.pull"));
    j.send(.@"remote.pull", {});
    try expect(j.unresolved() != 0);
}

test "Remove Alias acts from the stash, the area Files, the changes' filter and the menus of their files" {
    const views = [_]M.View{
        .StashView,
        .StashFileContextMenu,
        .CommittedFileContextMenu,
        .TreeFileContextMenu,
        .ChangesFilterPopover,
    };
    for (views) |view| {
        const j = try Journey.start(.{ .aliases = &.{.{ .repository = journey.demo, .alias = "Demo app" }} });
        defer j.destroy();
        j.notify(.{ .status = j.status(behind) });
        try j.settle(behind);
        try j.openView(view, behind);
        try expect(try j.can(.@"repository.alias.remove"));
        j.send(.@"repository.alias.remove", {});
        try j.finishWith(.@"Op.RemoveAlias", j.status(behind));
        try expectEqual(0, j.app.shared.aliases.get().?.len);
    }
}

test "Delete Branch and Update from Default Branch act from the menu of a stashed file" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(behind) });
    try j.settle(behind);
    try j.openView(.StashFileContextMenu, behind);
    try sendAndCancel(j, .@"branch.delete.open", {});
    try j.home(behind);
    try j.openView(.StashFileContextMenu, behind);
    try expect(try j.can(.@"branch.updateFromDefault"));
    j.send(.@"branch.updateFromDefault", {});
    try expect(j.unresolved() != 0);
}

test "Check Out of the branch the history shows acts from the stash, Files, the changes' filter, the diff, menus" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(behind) });
    const views = [_]M.View{
        .StashView,
        .StashFileContextMenu,
        .FilesView,
        .TreeFileContextMenu,
        .DiffGutterContextMenu,
        .DiffSettingsPopover,
        .ChangesFilterPopover,
        .RefsView,
    };
    for (views) |view| {
        j.send(.@"branch.show", .{ .branch = "develop" });
        try j.settle(behind);
        try j.home(behind);
        try j.openView(view, behind);
        try j.expectOffered(.@"branch.checkoutSelected");
        j.send(.@"branch.checkoutSelected", {});
        try j.home(behind);
    }
}

/// Over a remote's branch's menu, which names no local branch, Push Branch… can't hold: it is
/// neither offered there nor withheld, as Rename Branch… is not.
fn absentOverRemoteBranch(j: *Journey) !void {
    try expect(!try j.can(.@"branch.push.open"));
    try expectEqual(null, try j.withheld(.@"branch.push.open"));
}

/// Push Branch… opens its dialog where it is offered: everywhere but over a remote's branch's menu.
fn pushBranch(j: *Journey, view: M.View) !void {
    if (view == .RemoteBranchContextMenu) return absentOverRemoteBranch(j);
    try sendAndCancel(j, .@"branch.push.open", {});
}

test "Push Branch opens from every view of a repository" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try j.tour(behind, pushBranch);
}

/// Push Branch is withheld for `reason` in the view on top, but over a local branch's menu, which
/// names a branch with a commit, for a reason of HEAD's, and over a remote's branch's menu, where it
/// is absent.
fn pushBranchWithheld(j: *Journey, view: M.View, reason: t.PushBranchWithheld) !void {
    if (view == .RemoteBranchContextMenu) return absentOverRemoteBranch(j);
    const of_head = reason == .rebasing or reason == .detached or reason == .unborn;
    if (view == .BranchContextMenu and of_head) return expect(try j.can(.@"branch.push.open"));
    const held = (try j.withheld(.@"branch.push.open")) orelse {
        std.debug.print("Push Branch is not withheld in {t} for {t}\n", .{ view, reason });
        return error.TestExpectedWithheld;
    };
    expectEqual(M.reasonOf(.canPushBranch, reason), held.reason) catch |e| {
        std.debug.print("Push Branch in {t}\n", .{view});
        return e;
    };
}

test "Push Branch says why not in every view of a repository" {
    const Case = struct { over: Over, reason: t.PushBranchWithheld };
    const cases = comptime cases: {
        var no_remote = behind;
        no_remote.remotes = &.{};
        no_remote.remoteBranches = &.{};
        no_remote.remote = false;
        no_remote.remoteName = null;
        // A detached HEAD names no branch.
        var detached = behind;
        detached.tip = .detached;
        detached.branch = "";
        var unborn = behind;
        unborn.tip = .unborn;
        var rebasing = detached;
        rebasing.operation = .rebase;
        break :cases [_]Case{
            .{ .over = no_remote, .reason = .noRemote },
            .{ .over = detached, .reason = .detached },
            .{ .over = unborn, .reason = .unborn },
            .{ .over = rebasing, .reason = .rebasing },
        };
    };
    inline for (cases) |case| {
        const j = try Journey.start(.{});
        defer j.destroy();
        try j.tour(case.over, struct {
            fn act(o: *Journey, view: M.View) !void {
                try pushBranchWithheld(o, view, case.reason);
            }
        }.act);
    }
    // A fetch runs all along: the remote is busy.
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(behind) });
    try j.settle(behind);
    j.send(.@"remote.fetch", {});
    try j.tour(behind, struct {
        fn act(o: *Journey, view: M.View) !void {
            try pushBranchWithheld(o, view, .busy);
        }
    }.act);
}
