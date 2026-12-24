//! Journeys: worktrees. The sidebar lists the worktrees of the current
//! repository; one opens in place of the repository's folder, which keeps it
//! open across a switch and a restart; one that is gone gives way to the
//! repository's own folder; a worktree is added with a branch no other has
//! checked out, removed if it is linked and no window shows it, and renamed if
//! it is linked, the one open going on at its new folder, also where git said
//! the move failed after it moved the folder (docs/adr/index.md#0115).

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const Rt = journey.Rt;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

const review = "/r/demo-review";
const old = "/r/old/demo-old";

/// The worktrees of `demo`: itself on main, `review` on feature-x, and `old` without a branch,
/// locked and with its folder gone.
const worktrees = [_]t.WorktreeInfo{
    .{ .path = journey.demo, .branch = "main", .head = "b2", .main = true },
    .{ .path = review, .branch = "feature-x", .head = "f1" },
    .{ .path = old, .head = "a1b2c3d4e5", .locked = true, .prunable = true },
};

/// A session in `demo`, whose status lists its worktrees.
fn withWorktrees() !*Journey {
    const j = try Journey.start(.{});
    errdefer j.destroy();
    j.notify(.{ .status = j.status(.{ .worktrees = &worktrees }) });
    return j;
}

/// The status of the worktree `review`, read in it.
fn reviewStatus(j: *Journey) t.Status {
    return j.status(.{ .repository = review, .branch = "feature-x", .changes = &.{}, .worktrees = &worktrees });
}

test "the sidebar names each worktree, what it has checked out, and which one is open" {
    const j = try withWorktrees();
    defer j.destroy();
    const items = (try j.modelOf(.ChangesView)).chrome.sidebar.worktrees;
    try expectEqual(3, items.len);
    try expectEqualStrings(journey.demo, items[0].path);
    try expect(items[0].current);
    try expectEqualStrings("main", items[0].checkedOut);
    try expectEqualStrings("demo-review", items[1].name);
    try expectEqualStrings("feature-x", items[1].checkedOut);
    try expect(!items[1].current);
    try expectEqualStrings("Detached at a1b2c3d", items[2].checkedOut);
    try expect(items[2].locked and items[2].prunable);

    // The menu of the main worktree removes nothing; that of a linked one does.
    j.send(.@"worktree.contextMenu", .{ .worktree = journey.demo });
    try expect(!try j.can(.@"worktree.remove"));
    try expect(try j.can(.@"worktree.showInFinder"));
    j.send(.dismiss, {});
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    try expect(try j.can(.@"worktree.remove"));
    // Its folder is shown in the file manager, the worktree the params name.
    j.send(.@"worktree.showInFinder", {});
    const shown = try j.params(.@"Op.OpenExternal");
    try expectEqualStrings(review, shown.fileManager);
}

test "the sidebar lists the worktrees under the branches, and its rows switch and open their menu" {
    // docs/adr/index.md#0225
    const j = try withWorktrees();
    defer j.destroy();
    const rows = (try j.modelOf(.ChangesView)).chrome.sidebar.worktrees;
    try expectEqual(3, rows.len);
    try expectEqualStrings(journey.demo, rows[0].path);
    try expect(rows[0].current);
    try expectEqualStrings("demo-review", rows[1].name);
    try expectEqualStrings("feature-x", rows[1].checkedOut);
    try expect(!rows[1].current);
    try expect(rows[2].locked and rows[2].prunable);
    // The three main views carry them.
    j.send(.@"area.select", .{ .area = .history });
    try expectEqual(3, (try j.modelOf(.HistoryView)).chrome.sidebar.worktrees.len);

    // A row's menu is global. Its first item is withheld on the worktree open, and offered on one
    // whose folder is missing.
    j.send(.@"worktree.contextMenu", .{ .worktree = journey.demo });
    try expect(!try j.can(.@"worktree.switch"));
    j.send(.dismiss, {});
    j.send(.@"worktree.contextMenu", .{ .worktree = old });
    try expect(try j.can(.@"worktree.switch"));
    j.send(.dismiss, {});
    // It switches to the row's worktree.
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    try j.expectStack(&.{ .HistoryView, .WorktreeContextMenu });
    try expect(try j.can(.@"worktree.switch") and try j.can(.@"worktree.remove"));
    j.send(.@"worktree.switch", {});
    const to = try j.params(.@"Op.SwitchWorktree");
    try expectEqualStrings(journey.demo, to.repository);
    try expectEqualStrings(review, to.worktree.?);
    try j.answer(.@"Op.SwitchWorktree", .{ .@"Git.Status" = reviewStatus(j) });
    try j.answer(.@"Op.SwitchWorktree", .{ .@"State.Open" = {} });
    try j.expectStack(&.{.ChangesView});
    // Then the issues are read, of the worktree open (docs/adr/0286-issues-are-an-area-of-the-window.md).
    try expectEqualStrings(review, (try j.request(.@"Op.ReadIssues")).subject.?.repository.?);
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    const switched = (try j.modelOf(.ChangesView)).chrome.sidebar.worktrees;
    try expect(!switched[0].current and switched[1].current);
    // The sidebar names the repository by its path in the list, whichever worktree is open: the
    // shell keeps the folders open by it (docs/adr/index.md#0215).
    try expectEqualStrings(journey.demo, (try j.modelOf(.ChangesView)).chrome.sidebar.repository.?);

    // A double click on the row of the worktree open changes nothing, as the area shown stays.
    j.asked.clearRetainingCapacity();
    j.send(.@"worktree.select", .{ .worktree = review });
    try expectEqual(0, j.unresolved());
    try j.expectSteps(&.{});
    try j.expectStack(&.{.ChangesView});

    // A double click on a row of the sidebar switches, with no list open.
    j.send(.@"worktree.select", .{ .worktree = journey.demo });
    const back = try j.params(.@"Op.SwitchWorktree");
    try expectEqual(null, back.worktree);
    try j.answer(.@"Op.SwitchWorktree", .{ .@"Git.Status" = j.status(.{ .worktrees = &worktrees }) });
    try j.answer(.@"Op.SwitchWorktree", .{ .@"State.Open" = {} });
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    try expectEqualStrings(journey.demo, j.app.workTree().?);
}

test "the sidebar shows no worktrees while the repository has only its own, nor without one open" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .worktrees = worktrees[0..1] }) });
    try expectEqual(0, (try j.modelOf(.ChangesView)).chrome.sidebar.worktrees.len);
    j.notify(.{ .status = j.status(.{ .worktrees = worktrees[0..2] }) });
    try expectEqual(2, (try j.modelOf(.ChangesView)).chrome.sidebar.worktrees.len);

    const blank = try Journey.start(.{ .blank = true });
    defer blank.destroy();
    try expect(!try blank.can(.@"worktree.select") and !try blank.can(.@"worktree.contextMenu"));
}

test "a worktree opens in place of the repository's folder, and the repository keeps it" {
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"worktree.select", .{ .worktree = review });
    const request = try j.request(.@"Op.SwitchWorktree");
    const to = request.request.@"Op.SwitchWorktree";
    try expectEqualStrings(journey.demo, to.repository);
    try expectEqualStrings(review, to.worktree.?);
    // It acts on the worktree it opens, which the saved state names with the repository.
    try expectEqualStrings(review, request.subject.?.repository.?);
    // The status is read in the worktree, of the repository of the list (ADR 0244).
    const read = try j.step(.@"Op.SwitchWorktree", .@"Git.Status");
    try expectEqualStrings(review, read.worktree);
    try expectEqualStrings(journey.demo, read.repository);
    try j.answer(.@"Op.SwitchWorktree", .{ .@"Git.Status" = reviewStatus(j) });
    try expectEqualStrings(review, (try j.step(.@"Op.SwitchWorktree", .@"State.Open")).worktree.?);
    try j.answer(.@"Op.SwitchWorktree", .{ .@"State.Open" = {} });
    try j.expectView(.ChangesView);
    try expectEqualStrings("feature-x", j.app.st().branch);

    // The repository is the one of the list; the calls act on the worktree.
    j.send(.@"repositoryList.toggle", {});
    try expectEqualStrings(journey.demo, (try j.topModel(.RepositoryListFoldout)).current.?);
    j.send(.dismiss, {});
    j.send(.@"remote.fetch", {});
    try expectEqualStrings(review, (try j.request(.@"Op.Fetch")).subject.?.repository.?);
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    // The issues are synced with the worktree's remote too.
    try expectEqualStrings(review, (try j.request(.@"Op.Fetch")).subject.?.repository.?);
    try j.answer(.@"Op.Fetch", .{ .@"Git.SyncIssues" = .{} });
    const fetched = try j.step(.@"Op.Fetch", .@"Git.Status");
    try expectEqualStrings(review, fetched.worktree);
    try expectEqualStrings(journey.demo, fetched.repository);
    try j.finishWith(.@"Op.Fetch", reviewStatus(j));
    j.send(.@"repository.showInFinder", {});
    try expectEqualStrings(review, (try j.params(.@"Op.OpenExternal")).fileManager);
    try j.finishEmpty(.@"Op.OpenExternal");
    j.send(.@"repository.copyPath", {});
    try expectEqualStrings(review, try j.copied());
    j.send(.@"repository.copyName", {});
    try expectEqualStrings("demo", try j.copied());

    // Another repository and back: the repository opens with its worktree.
    try j.switchTo("/r/other", j.status(.{ .repository = "/r/other", .changes = &.{} }));
    try expectEqual(null, j.app.worktree.get());
    j.send(.@"repositoryList.toggle", {});
    j.send(.@"repository.select", .{ .repository = journey.demo });
    const back = try j.params(.@"Op.SwitchRepository");
    try expectEqualStrings(review, back.worktree.?);
    const again = try j.step(.@"Op.SwitchRepository", .@"Git.Status");
    try expectEqualStrings(review, again.worktree);
    try expectEqualStrings(journey.demo, again.repository);
    try j.answer(.@"Op.SwitchRepository", .{ .@"Git.Status" = reviewStatus(j) });
    try j.answer(.@"Op.SwitchRepository", .{ .@"State.Open" = {} });
    try expectEqualStrings(review, j.app.workTree().?);

    // The main worktree is the repository's own folder: none takes its place.
    j.send(.@"worktree.select", .{ .worktree = journey.demo });
    const home = try j.params(.@"Op.SwitchWorktree");
    try expectEqual(null, home.worktree);
    try j.finishWith(.@"Op.SwitchWorktree", j.status(.{ .worktrees = &worktrees }));
    try expectEqualStrings(journey.demo, j.app.workTree().?);
    try expectEqual(null, j.app.openWorktreeOf(journey.demo));
}

test "another worktree opened shows no comparison, no commit and no filter of the one before" {
    // docs/adr/index.md#0153
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"changesFilter.open", {});
    j.send(.@"changesFilter.toggle", .{ .filterOption = .new });
    j.send(.dismiss, {});
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.select", .{ .shas = &.{"b2"} });
    const files: t.LoadedDiff = .{ .files = journey.app_js_modified };
    try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = files }, j.status(.{ .worktrees = &worktrees }));
    j.send(.@"compare.branch.select", .{ .branch = "feature-x" });
    const compared: t.Compared = .{ .ahead = &.{}, .behind = j.status(.{}).commits[0..1] };
    try j.finishRead(.@"Op.LoadCompare", .{ .@"Git.Compare" = compared }, j.status(.{ .worktrees = &worktrees }));
    try expect((try j.modelOf(.HistoryView)).compare.?.comparing);

    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    try expect(!(try j.modelOf(.ChangesView)).filterOptionOn);
    j.send(.@"area.select", .{ .area = .history });
    const model = try j.modelOf(.HistoryView);
    try expect(!model.compare.?.comparing);
    try expectEqual(null, model.files);
    try expect(!j.state().history.comparing);
    try expectEqual(null, j.app.selection.commit_files.get());
    // None is asked for: one that arrives is dropped.
    try expectEqual(null, j.app.history.compare_asked.get());
}

test "a switch whose save fails leaves the window the status it read of the worktree it shows" {
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"worktree.select", .{ .worktree = review });
    try j.answer(.@"Op.SwitchWorktree", .{ .@"Git.Status" = reviewStatus(j) });
    // A change from outside comes while the saved state is made to name the worktree: the
    // status the watcher read is of the folder still open, and the worktree's changed too.
    const outside = j.status(.{ .worktrees = &worktrees });
    try j.answer(.@"Op.SwitchWorktree", .{ .@"State.Open" = {} });
    j.notify(.{ .status = outside });
    try expectEqualStrings(review, j.app.workTree().?);
    const before = j.app.status.get().?.version;

    // The repository picked again from the list reads the worktree it keeps open, which is the
    // one shown, and the saved state can't be made to name it.
    j.send(.@"repositoryList.toggle", {});
    j.send(.@"repository.select", .{ .repository = journey.demo });
    try expectEqualStrings(review, (try j.step(.@"Op.SwitchRepository", .@"Git.Status")).worktree);
    const read = j.status(.{ .repository = review, .branch = "feature-x", .ahead = 2, .worktrees = &worktrees });
    try j.answer(.@"Op.SwitchRepository", .{ .@"Git.Status" = read });
    _ = try j.step(.@"Op.SwitchRepository", .@"State.Open");
    try j.fail(.@"Op.SwitchRepository", .{ .name = .@"Repository.Missing", .cause = "/r/demo is gone" });
    // The window shows the worktree it showed, with the status read of it since.
    try expectEqualStrings(review, j.app.workTree().?);
    try expect(j.app.status.get().?.version > before);
    try expectEqual(read.version, j.app.status.get().?.version);
    try expectEqual(.ahead, j.state().repo.remoteStatus);
}

test "the row of the main worktree, read in a linked one, opens the repository itself" {
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    try expectEqualStrings(review, j.app.workTree().?);
    // The status read in the worktree names the main one as the list names the repository
    // (ADR 0244), and its row is that of the repository's own folder.
    const items = (try j.modelOf(.ChangesView)).chrome.sidebar.worktrees;
    try expectEqualStrings(journey.demo, items[0].path);
    try expect(!items[0].current);
    j.send(.@"worktree.select", .{ .worktree = items[0].path });
    const home = try j.request(.@"Op.SwitchWorktree");
    try expectEqualStrings(journey.demo, home.request.@"Op.SwitchWorktree".repository);
    try expectEqual(null, home.request.@"Op.SwitchWorktree".worktree);
    const read = try j.step(.@"Op.SwitchWorktree", .@"Git.Status");
    try expectEqualStrings(journey.demo, read.worktree);
    try expectEqualStrings(journey.demo, read.repository);
    try j.answer(.@"Op.SwitchWorktree", .{ .@"Git.Status" = j.status(.{ .worktrees = &worktrees }) });
    const saved = try j.step(.@"Op.SwitchWorktree", .@"State.Open");
    try expectEqualStrings(journey.demo, saved.repository);
    try expectEqual(null, saved.worktree);
    try j.answer(.@"Op.SwitchWorktree", .{ .@"State.Open" = {} });
    try expectEqualStrings(journey.demo, j.app.workTree().?);
    try expectEqual(null, j.app.worktree.get());
    try expectEqual(null, j.app.openWorktreeOf(journey.demo));
}

test "a read of the worktree left behind is dropped" {
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    const id = try j.idOf(.@"Op.LoadDiff");
    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    j.resolve(id, .{ .result = .{ .@"Git.Diff" = .{ .path = "app.js" } } });
    j.resolve(id, .{ .result = .{ .@"Git.Status" = j.status(.{ .worktrees = &worktrees }) } });
    try expectEqual(null, j.app.selection.file.get());
    try expectEqualStrings("feature-x", j.app.st().branch); // the status of demo is not taken
    try j.expectRunning(&.{});
}

test "the next start opens the worktree the repository had open, or its own folder if it is gone" {
    const kept = try Journey.begin();
    defer kept.destroy();
    try kept.loadSaved(Journey.saved(.{ .worktrees = &.{.{ .repository = journey.demo, .worktree = review }} }));
    try expectEqualStrings(review, (try kept.step(.@"Op.OpenWindow", .@"Git.Status")).worktree);
    try kept.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = reviewStatus(kept) });
    try expectEqualStrings(journey.demo, kept.app.current.get().?);
    try expectEqualStrings(review, kept.app.workTree().?);

    const gone = try Journey.begin();
    defer gone.destroy();
    try gone.loadSaved(Journey.saved(.{ .worktrees = &.{.{ .repository = journey.demo, .worktree = "/r/gone" }} }));
    try expectEqualStrings("/r/gone", (try gone.step(.@"Op.OpenWindow", .@"Git.Status")).worktree);
    try gone.fail(.@"Op.OpenWindow", .{ .name = .@"Git.Failed", .cause = "not a git repository" });
    try expectEqualStrings(journey.demo, (try gone.step(.@"Op.OpenWindow", .@"Git.Status")).worktree);
    try gone.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = gone.status(.{}) });
    // The saved state names its own folder from now on, so no start tries the worktree again
    // (docs/adr/index.md#0138).
    const own = try gone.step(.@"Op.OpenWindow", .@"State.Open");
    try expectEqualStrings(journey.demo, own.repository);
    try expectEqual(null, own.worktree);
    try gone.answer(.@"Op.OpenWindow", .{ .@"State.Open" = {} });
    try gone.expectView(.ChangesView);
    try expectEqualStrings(journey.demo, gone.app.workTree().?);
    try expectEqual(null, gone.app.openWorktreeOf(journey.demo));
}

test "a switch to a repository whose worktree is gone opens its own folder" {
    const j = try Journey.start(.{ .worktrees = &.{.{ .repository = "/r/other", .worktree = "/r/gone" }} });
    defer j.destroy();
    j.send(.@"repositoryList.toggle", {});
    j.send(.@"repository.select", .{ .repository = "/r/other" });
    try expectEqualStrings("/r/gone", (try j.step(.@"Op.SwitchRepository", .@"Git.Status")).worktree);
    try j.fail(.@"Op.SwitchRepository", .{ .name = .@"Git.Failed", .cause = "not a git repository" });
    try expectEqualStrings("/r/other", (try j.step(.@"Op.SwitchRepository", .@"Git.Status")).worktree);
    try j.answer(.@"Op.SwitchRepository", .{ .@"Git.Status" = j.status(.{ .repository = "/r/other" }) });
    // The saved state names its own folder from now on, so no start tries the worktree again
    // (docs/adr/index.md#0138).
    const saved = try j.step(.@"Op.SwitchRepository", .@"State.Open");
    try expectEqualStrings("/r/other", saved.repository);
    try expectEqual(null, saved.worktree);
    try j.answer(.@"Op.SwitchRepository", .{ .@"State.Open" = {} });
    try expectEqual(null, (try j.shown()).@"error");
    try expectEqualStrings("/r/other", j.app.workTree().?);
    try expectEqual(null, j.app.openWorktreeOf("/r/other"));
    // A worktree picked that is gone fails, and the one open stays, in the model and the saved state.
    j.asked.clearRetainingCapacity();
    j.send(.@"worktree.select", .{ .worktree = "/r/gone" });
    try j.fail(.@"Op.SwitchWorktree", .{ .name = .@"Git.Failed", .cause = "not a git repository" });
    try j.expectView(.ErrorDialog);
    try j.expectSteps(&.{.@"Git.Status"});
    try expectEqualStrings("/r/other", j.app.workTree().?);
}

test "a worktree is added with a branch no worktree has checked out" {
    const j = try withWorktrees();
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .branches = &.{ "main", "feature-x", "topic" }, .worktrees = &worktrees }) });
    j.send(.@"worktree.new.open", {});
    const model = try j.topModel(.AddWorktreeDialog);
    try expectEqual(1, model.branches.?.len);
    try expectEqualStrings("topic", model.branches.?[0]);
    j.edit(.{ .AddWorktreeDialog = .{ .name = "fix", .path = "/r", .branch = "feature-x" } });
    try expectEqualStrings("Checked out in /r/demo-review", (try j.form(.AddWorktreeDialog)).errors.branch.?);
    j.edit(.{ .AddWorktreeDialog = .{ .branch = "main" } });
    try expectEqualStrings("Checked out in /r/demo", (try j.form(.AddWorktreeDialog)).errors.branch.?);
    j.edit(.{ .AddWorktreeDialog = .{ .branch = "topic" } });
    try expect((try j.form(.AddWorktreeDialog)).valid());
    j.send(.@"dialog.submit", {});
    const added = try j.params(.@"Op.AddWorktree");
    try expectEqualStrings("topic", added.branch);
    // A second report of the worktree added comes late, and changes nothing.
    try j.answerTwice(.@"Op.AddWorktree", .{ .@"Git.WorktreeAdd" = {} });
    try j.finishWith(.@"Op.AddWorktree", j.status(.{ .worktrees = &worktrees }));
}

// Removed, the window that shows it would show a folder that is gone.
test "a worktree another window shows is not removed, until that window closes" {
    const j = try withWorktrees();
    defer j.destroy();
    const first = j.window.?;
    j.send(.@"repositoryList.toggle", {});
    j.send(.@"repository.openInNewWindow", .{ .repository = review });
    try j.finishWith(.@"Op.OpenWindow", reviewStatus(j));
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    const second = j.window.?;
    try expect(second != first);
    j.window = first;
    j.send(.@"repositoryList.toggle", {});
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    try expect(!try j.can(.@"worktree.remove"));
    j.send(.dismiss, {});
    j.sendIn(second, .@"window.close", {});
    j.window = first;
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    try expect(try j.can(.@"worktree.remove"));
}

// Another window located its repository at the worktree while Remove Worktree asked: the removal
// would leave it on a folder that is gone.
test "a worktree another window came to show while its removal asked is not removed, and says why" {
    const j = try withWorktrees();
    defer j.destroy();
    const first = j.window.?;
    // A second window opens a repository whose folder is gone.
    j.send(.@"repositoryList.toggle", {});
    j.send(.@"repository.openInNewWindow", .{ .repository = journey.gone });
    const second = j.window.?;
    try expect(second != first);
    _ = try j.step(.@"Op.OpenWindow", .@"Git.Status");
    try j.fail(.@"Op.OpenWindow", .{ .name = .@"Repository.Missing", .cause = "it doesn't exist" });
    try j.expectView(.MissingRepositoryView);
    // The first window asks whether to remove the worktree no window shows yet.
    j.sendIn(first, .@"repositoryList.toggle", {});
    j.sendIn(first, .@"worktree.contextMenu", .{ .worktree = review });
    j.sendIn(first, .@"worktree.remove", {});
    const asking = (try j.windowOf(first)).stack;
    try expectEqual(2, asking.len);
    try expectEqual(.ConfirmRemoveWorktreeDialog, asking[1].view);
    // Meanwhile the second window locates its repository at that worktree.
    j.sendIn(second, .@"missing.locate", {});
    try j.answer(.@"Op.RelocateRepository", .{ .@"External.PickFolder" = .{ .path = review } });
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.TopLevel" = .{ .path = review } });
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.Status" = reviewStatus(j) });
    try j.answer(.@"Op.RelocateRepository", .{ .@"State.Relocate" = {} });
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    try expectEqual(0, j.unresolved());
    try expectEqualStrings(review, j.core.ofId(second).workTree().?);
    // The removal is refused as it starts: git is asked for nothing, and the first window says why.
    j.sendIn(first, .@"dialog.submit", {});
    try expectEqual(0, j.unresolved());
    const shown = (try j.windowOf(first)).top().?;
    try expectEqual(.ErrorDialog, shown.view);
    try expectEqualStrings(
        "another window shows this worktree: close it or open another there first",
        shown.view_model.ErrorDialog.message,
    );
    try expectEqualStrings(review, j.core.ofId(second).workTree().?);
}

test "a worktree is removed by its own menu, after another's menu and as the list changes" {
    const j = try withWorktrees();
    defer j.destroy();
    // The menu of a linked worktree opened and closed leaves nothing of it to the next menu
    // (docs/adr/index.md#0166).
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    try expect(try j.can(.@"worktree.remove"));
    j.send(.dismiss, {});
    j.send(.@"worktree.contextMenu", .{ .worktree = journey.demo });
    try expect(!try j.can(.@"worktree.remove"));
    j.send(.dismiss, {});
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    j.send(.@"worktree.remove", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmRemoveWorktreeDialog });
    // The list changes while it asks: it removes the worktree of its menu.
    const reordered = [_]t.WorktreeInfo{ worktrees[0], worktrees[2], worktrees[1] };
    j.notify(.{ .status = j.status(.{ .worktrees = &reordered }) });
    j.send(.@"dialog.submit", {});
    const removed = try j.params(.@"Op.RemoveWorktree");
    try expectEqualStrings(review, removed.worktree);
    // A second report of the removal comes late, and changes nothing.
    try j.answerTwice(.@"Op.RemoveWorktree", .{ .@"Git.WorktreeRemove" = {} });
    try j.finishWith(.@"Op.RemoveWorktree", j.status(.{ .worktrees = &.{ worktrees[0], worktrees[2] } }));
}

test "a linked worktree is removed by what its row names it, after the prompt" {
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    j.send(.@"worktree.remove", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmRemoveWorktreeDialog }); // Settings › Prompts asks first
    j.send(.@"dialog.submit", {});
    const removed = try j.params(.@"Op.RemoveWorktree");
    try expectEqualStrings(review, removed.worktree);
    try j.finishWith(.@"Op.RemoveWorktree", j.status(.{ .worktrees = worktrees[0..1] }));
    try expectEqual(0, (try j.modelOf(.ChangesView)).chrome.sidebar.worktrees.len);
}

test "a linked worktree is removed at once where Settings › Prompts asks nothing" {
    const j = try Journey.start(.{ .settings = .{ .prompts = .{ .removingWorktrees = false } } });
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .worktrees = &worktrees }) });
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    j.send(.@"worktree.remove", {});
    const removed = try j.params(.@"Op.RemoveWorktree");
    try expectEqualStrings(review, removed.worktree);
    try j.finishWith(.@"Op.RemoveWorktree", j.status(.{ .worktrees = worktrees[0..1] }));
    try j.expectStack(&.{.ChangesView});
    try expectEqual(0, (try j.modelOf(.ChangesView)).chrome.sidebar.worktrees.len);
}

// ---- a worktree renamed ----

/// The worktrees of `demo` once `review` was renamed `renamed`.
const renamed = "/r/renamed";
const after_rename = [_]t.WorktreeInfo{
    worktrees[0],
    .{ .path = renamed, .branch = "feature-x", .head = "f1" },
    worktrees[2],
};

test "a linked worktree is renamed by its menu to a folder beside it, the main one not" {
    const j = try withWorktrees();
    defer j.destroy();
    // git moves no main worktree, which the item says.
    j.send(.@"worktree.contextMenu", .{ .worktree = journey.demo });
    try expectEqual(.main, (try j.withheld(.@"worktree.rename.open")).?.reason.worktreeRenamable);
    try expectEqualStrings("The main worktree can't be renamed", (try j.withheld(.@"worktree.rename.open")).?.why);
    j.send(.dismiss, {});

    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    j.send(.@"worktree.rename.open", {});
    try j.expectStack(&.{ .ChangesView, .RenameWorktreeDialog });
    const model = try j.topModel(.RenameWorktreeDialog);
    try expectEqualStrings("Rename Worktree", model.title);
    // It opens with the name of its folder, which is to be another.
    try expectEqualStrings("demo-review", (try j.form(.RenameWorktreeDialog)).fields.name.?);
    j.edit(.{ .RenameWorktreeDialog = .{ .name = "demo-revie" } });
    j.edit(.{ .RenameWorktreeDialog = .{ .name = "demo-review" } });
    try expectEqualStrings("Enter a new name", (try j.form(.RenameWorktreeDialog)).errors.name.?);
    j.edit(.{ .RenameWorktreeDialog = .{ .name = "" } });
    try expectEqualStrings("Required", (try j.form(.RenameWorktreeDialog)).errors.name.?);
    j.edit(.{ .RenameWorktreeDialog = .{ .name = "trees/review" } });
    const path = try j.form(.RenameWorktreeDialog);
    try expectEqualStrings("Must be the name of one folder, without /", path.errors.name.?);
    // A folder another worktree is, which git would move it into, is refused.
    j.edit(.{ .RenameWorktreeDialog = .{ .name = "demo" } });
    try expectEqualStrings("/r/demo is a worktree already", (try j.form(.RenameWorktreeDialog)).errors.name.?);
    j.edit(.{ .RenameWorktreeDialog = .{ .name = " renamed " } });
    const checked = try j.form(.RenameWorktreeDialog);
    try expect(checked.valid());
    try expectEqualStrings("The worktree will be moved to /r/renamed", checked.hints.name.?);

    j.send(.@"dialog.submit", {});
    const request = try j.request(.@"Op.RenameWorktree");
    const moved = request.request.@"Op.RenameWorktree";
    try expectEqualStrings(review, moved.worktree);
    try expectEqualStrings(renamed, moved.path);
    // The window shows another: the saved state is left as it is.
    try expectEqual(null, moved.keptOpenBy);
    const move = try j.step(.@"Op.RenameWorktree", .@"Git.WorktreeMove");
    try expectEqualStrings(renamed, move.path);
    // Its report that comes again once the call went on is stale.
    try j.answerTwice(.@"Op.RenameWorktree", .{ .@"Git.WorktreeMove" = {} });
    try expectEqualStrings(journey.demo, (try j.step(.@"Op.RenameWorktree", .@"Git.Status")).worktree);
    try j.answer(.@"Op.RenameWorktree", .{ .@"Git.Status" = j.status(.{ .worktrees = &after_rename }) });
    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings(renamed, (try j.modelOf(.ChangesView)).chrome.sidebar.worktrees[1].path);
}

test "the dialog Rename Worktree is cancelled, and takes the app's actions" {
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    j.send(.@"worktree.rename.open", {});
    j.send(.@"dialog.cancel", {});
    try j.expectStack(&.{.ChangesView});
    try expectEqual(0, j.unresolved());
    inline for (journey.app_actions ++ [_]journey.M.Action{.@"app.activated"}) |action| {
        const k = try withWorktrees();
        defer k.destroy();
        k.send(.@"worktree.contextMenu", .{ .worktree = review });
        k.send(.@"worktree.rename.open", {});
        try k.expectStack(&.{ .ChangesView, .RenameWorktreeDialog });
        try k.sendAppAction(action);
    }
}

test "a worktree the list holds as a repository of its own is not renamed" {
    const j = try Journey.start(.{ .repositories = &.{ journey.demo, review } });
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .worktrees = &worktrees }) });
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    const withheld = (try j.withheld(.@"worktree.rename.open")).?;
    try expectEqual(.listed, withheld.reason.worktreeRenamable);
    try expectEqualStrings("GitDesk lists this worktree as a repository of its own", withheld.why);
}

test "the worktree open is renamed, and its window goes on at its new folder with its draft" {
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    j.edit(.{ .CommitMessageForm = .{ .summary = "Review" } });

    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    try expectEqual(null, try j.withheld(.@"worktree.rename.open"));
    j.send(.@"worktree.rename.open", {});
    j.edit(.{ .RenameWorktreeDialog = .{ .name = "renamed" } });
    j.send(.@"dialog.submit", {});
    const request = try j.request(.@"Op.RenameWorktree");
    // git runs in the worktree it moves; the repository keeps it open.
    try expectEqualStrings(review, request.subject.?.repository.?);
    try expectEqualStrings(journey.demo, request.request.@"Op.RenameWorktree".keptOpenBy.?);
    try j.answer(.@"Op.RenameWorktree", .{ .@"Git.WorktreeMove" = {} });
    // The window goes on there at once, reads it there, and the saved state names it there.
    try expectEqualStrings(renamed, j.app.workTree().?);
    const read = try j.step(.@"Op.RenameWorktree", .@"Git.Status");
    try expectEqualStrings(renamed, read.worktree);
    try expectEqualStrings(journey.demo, read.repository);
    try j.answer(.@"Op.RenameWorktree", .{ .@"Git.Status" = j.status(.{
        .repository = renamed,
        .branch = "feature-x",
        .changes = &.{},
        .worktrees = &after_rename,
    }) });
    const saved = try j.step(.@"Op.RenameWorktree", .@"State.Open");
    try expectEqualStrings(journey.demo, saved.repository);
    try expectEqualStrings(renamed, saved.worktree.?);
    try j.answer(.@"Op.RenameWorktree", .{ .@"State.Open" = {} });
    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings("feature-x", j.app.st().branch);
    try expectEqualStrings(renamed, j.app.openWorktreeOf(journey.demo).?);
    // Its draft went with it.
    try expectEqualStrings("Review", (try j.form(.CommitMessageForm)).fields.summary.?);
    try expectEqualStrings("Review", j.core.shared.draftOf(renamed).?.summary);
    try expectEqual(null, j.core.shared.draftOf(review));
}

// The window goes on at the new folder as the move ends, whatever the read there says: the saved
// state names the worktree there too, as after a read there that went through.
test "a worktree renamed whose status can't be read at its new folder is saved there, its status unread" {
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    j.send(.@"worktree.rename.open", {});
    j.edit(.{ .RenameWorktreeDialog = .{ .name = "renamed" } });
    j.send(.@"dialog.submit", {});
    try j.answer(.@"Op.RenameWorktree", .{ .@"Git.WorktreeMove" = {} });
    const unreadable: Rt.OpError = .{ .name = .@"Git.Failed", .cause = "fatal: index file corrupt" };
    // The status is read at the new folder, and once more after it failed.
    for (0..2) |_| {
        try expectEqualStrings(renamed, (try j.step(.@"Op.RenameWorktree", .@"Git.Status")).worktree);
        try j.fail(.@"Op.RenameWorktree", unreadable);
    }
    const saved = try j.step(.@"Op.RenameWorktree", .@"State.Open");
    try expectEqualStrings(journey.demo, saved.repository);
    try expectEqualStrings(renamed, saved.worktree.?);
    try j.answer(.@"Op.RenameWorktree", .{ .@"State.Open" = {} });
    try expect(!j.holds(.@"Op.RenameWorktree"));
    try expectEqualStrings(renamed, j.app.workTree().?);
    try expectEqualStrings(renamed, j.app.openWorktreeOf(journey.demo).?);
    try expect(j.app.status_unread);
}

test "a worktree git refuses to move, as it is locked, is said in git's words and stays open" {
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    j.send(.@"worktree.rename.open", {});
    j.edit(.{ .RenameWorktreeDialog = .{ .name = "renamed" } });
    j.send(.@"dialog.submit", {});
    const refused = "fatal: cannot move a locked working tree;\nuse 'move -f -f' to override or unlock first";
    try j.fail(.@"Op.RenameWorktree", .{ .name = .@"Git.Failed", .cause = refused });
    // The status is read where it still is.
    try expectEqualStrings(review, (try j.step(.@"Op.RenameWorktree", .@"Git.Status")).worktree);
    try j.answer(.@"Op.RenameWorktree", .{ .@"Git.Status" = reviewStatus(j) });
    try j.expectStack(&.{ .ChangesView, .RenameWorktreeDialog, .ErrorDialog });
    try expectEqualStrings("Couldn't Rename the Worktree", (try j.topModel(.ErrorDialog)).title);
    try expect(std.mem.find(u8, (try j.shown()).@"error".?.cause, "cannot move a locked working tree") != null);
    try expectEqualStrings(review, j.app.workTree().?);
    try expectEqualStrings(review, j.app.openWorktreeOf(journey.demo).?);
}

/// What git says where it moved the folder of the worktree, and couldn't write where it is now.
const not_written = "fatal: could not open '/r/demo/.git/worktrees/demo-review/gitdir' for writing: Permission denied";

/// The status of `review` read at its old folder once it is gone.
const review_gone: Rt.OpError = .{
    .name = .@"Repository.Missing",
    .cause = "git could not be started in /r/demo-review: it doesn't exist",
};

/// The open worktree `review` renamed `renamed` in its window, whose move git said failed: the call
/// waits for the status of its old folder.
fn renamedAndFailed() !*Journey {
    const j = try withWorktrees();
    errdefer j.destroy();
    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    j.edit(.{ .CommitMessageForm = .{ .summary = "Review" } });
    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    j.send(.@"worktree.rename.open", {});
    j.edit(.{ .RenameWorktreeDialog = .{ .name = "renamed" } });
    j.send(.@"dialog.submit", {});
    try j.fail(.@"Op.RenameWorktree", .{ .name = .@"Git.Failed", .cause = not_written });
    return j;
}

// git renames the folder before it writes where the worktree is now, and says it failed where that
// write fails, with the folder moved (`move_worktree` of git's builtin/worktree.c).
test "a worktree git said it failed to move, whose folder moved all the same, is followed there" {
    const j = try renamedAndFailed();
    defer j.destroy();
    try expectEqualStrings(review, (try j.step(.@"Op.RenameWorktree", .@"Git.Status")).worktree);
    try j.fail(.@"Op.RenameWorktree", review_gone);
    // Its old folder is gone: the status is read at the new one.
    const read = try j.step(.@"Op.RenameWorktree", .@"Git.Status");
    try expectEqualStrings(renamed, read.worktree);
    try expectEqualStrings(journey.demo, read.repository);
    try expectEqualStrings(review, j.app.workTree().?);
    try j.answer(.@"Op.RenameWorktree", .{ .@"Git.Status" = j.status(.{
        .repository = renamed,
        .branch = "feature-x",
        .changes = &.{},
        .worktrees = &after_rename,
    }) });
    // The window goes on there, and the saved state names it there.
    try expectEqualStrings(renamed, j.app.workTree().?);
    const saved = try j.step(.@"Op.RenameWorktree", .@"State.Open");
    try expectEqualStrings(journey.demo, saved.repository);
    try expectEqualStrings(renamed, saved.worktree.?);
    try j.answer(.@"Op.RenameWorktree", .{ .@"State.Open" = {} });
    // The call fails with what git said.
    try j.expectStack(&.{ .ChangesView, .RenameWorktreeDialog, .ErrorDialog });
    try expectEqualStrings(not_written, (try j.shown()).@"error".?.cause);
    try expectEqualStrings(renamed, j.app.workTree().?);
    try expectEqualStrings(renamed, j.app.openWorktreeOf(journey.demo).?);
    try expectEqualStrings("feature-x", j.app.st().branch);
    try expectEqualStrings("Review", j.core.shared.draftOf(renamed).?.summary);
    try expectEqual(false, j.app.status_unread);
}

test "a worktree git said it failed to move, at neither folder, stays where it was with its status unread" {
    const j = try renamedAndFailed();
    defer j.destroy();
    try j.fail(.@"Op.RenameWorktree", review_gone);
    try expectEqualStrings(renamed, (try j.step(.@"Op.RenameWorktree", .@"Git.Status")).worktree);
    try j.fail(.@"Op.RenameWorktree", .{
        .name = .@"Repository.Missing",
        .cause = "git could not be started in /r/renamed: it doesn't exist",
    });
    // The old folder is read once more, and the window says it couldn't be.
    try expectEqualStrings(review, (try j.step(.@"Op.RenameWorktree", .@"Git.Status")).worktree);
    try j.fail(.@"Op.RenameWorktree", review_gone);
    try j.expectStack(&.{ .ChangesView, .RenameWorktreeDialog, .ErrorDialog });
    try expectEqualStrings(not_written, (try j.shown()).@"error".?.cause);
    try expectEqualStrings(review, j.app.workTree().?);
    try expectEqualStrings(review, j.app.openWorktreeOf(journey.demo).?);
    try expect(j.app.status_unread);
}

// The old folder is gone, and the read at the new one failed for another cause: the folder is
// there, and the window goes on there as after a move that went through.
test "a worktree git said it failed to move, unreadable at its new folder, is followed there unread" {
    const j = try renamedAndFailed();
    defer j.destroy();
    try j.fail(.@"Op.RenameWorktree", review_gone);
    const unreadable: Rt.OpError = .{ .name = .@"Git.Failed", .cause = "fatal: index file corrupt" };
    try expectEqualStrings(renamed, (try j.step(.@"Op.RenameWorktree", .@"Git.Status")).worktree);
    try j.fail(.@"Op.RenameWorktree", unreadable);
    // The window is there already, and reads it once more.
    try expectEqualStrings(renamed, j.app.workTree().?);
    try expectEqualStrings(renamed, (try j.step(.@"Op.RenameWorktree", .@"Git.Status")).worktree);
    try j.fail(.@"Op.RenameWorktree", unreadable);
    const saved = try j.step(.@"Op.RenameWorktree", .@"State.Open");
    try expectEqualStrings(journey.demo, saved.repository);
    try expectEqualStrings(renamed, saved.worktree.?);
    try j.answer(.@"Op.RenameWorktree", .{ .@"State.Open" = {} });
    // The call fails with what git said, and the window says the status is unread.
    try j.expectStack(&.{ .ChangesView, .RenameWorktreeDialog, .ErrorDialog });
    try expectEqualStrings(not_written, (try j.shown()).@"error".?.cause);
    try expectEqualStrings(renamed, j.app.workTree().?);
    try expectEqualStrings(renamed, j.app.openWorktreeOf(journey.demo).?);
    try expectEqualStrings("Review", j.core.shared.draftOf(renamed).?.summary);
    try expect(j.app.status_unread);
}

// ---- the commit form of a worktree ----

test "the commit form is of the worktree it was written in, and comes back with it" {
    const j = try withWorktrees();
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Fix the main", .description = "Why." } });
    j.send(.@"commitOptions.open", {});
    j.send(.@"commitOptions.toggle", .{ .option = .bypassHooks });
    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    // The worktree opened has a form of its own: empty at first, with no option on.
    try expectEqualStrings("", (try j.form(.CommitMessageForm)).fields.summary.?);
    try expectEqual(0, (try j.modelOf(.ChangesView)).commitOptions.options.len);
    // A summary emptied by hand says it is required, and says so again once it is back.
    j.edit(.{ .CommitMessageForm = .{ .summary = "", .description = "In review." } });
    try expectEqual(.@"error", (try j.form(.CommitMessageForm)).state(.summary));

    j.send(.@"worktree.select", .{ .worktree = journey.demo });
    try j.finishWith(.@"Op.SwitchWorktree", j.status(.{ .worktrees = &worktrees }));
    const back = try j.form(.CommitMessageForm);
    try expectEqualStrings("Fix the main", back.fields.summary.?);
    try expectEqualStrings("Why.", back.fields.description.?);
    try expectEqual(.bypassHooks, (try j.modelOf(.ChangesView)).commitOptions.options[0]);

    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    const again = try j.form(.CommitMessageForm);
    try expectEqualStrings("In review.", again.fields.description.?);
    try expectEqual(.@"error", again.state(.summary));
    try expectEqual(0, (try j.modelOf(.ChangesView)).commitOptions.options.len);
}

test "amend mode is of the worktree it began in, and comes back with its message" {
    const head: t.CommitInfo = .{ .sha = "c3", .summary = "Add notes", .pushed = false, .tags = &.{} };
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .ahead = 1, .commits = &.{head}, .totalCommits = 1, .worktrees = &worktrees }) });
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "c3" });
    j.send(.@"commit.amend", {});
    try expect(j.state().repo.amending);

    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    // The other worktree amends nothing, and offers no message of the commit amended.
    try expect(!j.state().repo.amending);
    try expectEqual(null, (try j.modelOf(.ChangesView)).amending);
    try expectEqualStrings("", (try j.form(.CommitMessageForm)).fields.summary.?);

    j.send(.@"worktree.select", .{ .worktree = journey.demo });
    const status = j.status(.{ .ahead = 1, .commits = &.{head}, .totalCommits = 1, .worktrees = &worktrees });
    try j.finishWith(.@"Op.SwitchWorktree", status);
    try expect(j.state().repo.amending);
    try expectEqualStrings("Amending: Add notes", (try j.modelOf(.ChangesView)).amending.?);
    try expectEqualStrings("Add notes", (try j.form(.CommitMessageForm)).fields.summary.?);
    // Left, the draft keeps the message, as GitHub Desktop keeps it, and amends nothing.
    j.send(.@"amend.stop", {});
    try expectEqualStrings("Add notes", j.core.shared.draftOf(journey.demo).?.summary);
    try expectEqual(null, j.core.shared.draftOf(journey.demo).?.amends);
}

test "a working tree whose HEAD moved while its draft waited comes back out of amend mode" {
    const head: t.CommitInfo = .{ .sha = "c3", .summary = "Add notes", .pushed = false, .tags = &.{} };
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .ahead = 1, .commits = &.{head}, .totalCommits = 1, .worktrees = &worktrees }) });
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "c3" });
    j.send(.@"commit.amend", {});
    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    // The draft left behind amends the commit it began on.
    try expectEqualStrings("c3", j.core.shared.draftOf(journey.demo).?.amends.?);

    // A commit made in a terminal there meanwhile.
    const newer: t.CommitInfo = .{ .sha = "c4", .summary = "Made in a terminal", .pushed = false, .tags = &.{} };
    j.send(.@"worktree.select", .{ .worktree = journey.demo });
    const status = j.status(.{ .ahead = 2, .commits = &.{ newer, head }, .totalCommits = 2, .worktrees = &worktrees });
    try j.finishWith(.@"Op.SwitchWorktree", status);
    try expect(!j.state().repo.amending);
    try expectEqual(null, (try j.modelOf(.ChangesView)).amending);
    // The message stays, and the draft amends nothing.
    try expectEqualStrings("Add notes", (try j.form(.CommitMessageForm)).fields.summary.?);
    try expectEqual(null, j.core.shared.draftOf(journey.demo).?.amends);
}

test "a worktree removed takes its commit form with it" {
    const j = try withWorktrees();
    defer j.destroy();
    j.send(.@"worktree.select", .{ .worktree = review });
    try j.finishWith(.@"Op.SwitchWorktree", reviewStatus(j));
    j.edit(.{ .CommitMessageForm = .{ .summary = "Review" } });
    j.send(.@"worktree.select", .{ .worktree = journey.demo });
    try j.finishWith(.@"Op.SwitchWorktree", j.status(.{ .worktrees = &worktrees }));
    try expectEqualStrings("Review", j.core.shared.draftOf(review).?.summary);

    j.send(.@"worktree.contextMenu", .{ .worktree = review });
    j.send(.@"worktree.remove", {});
    j.send(.@"dialog.submit", {});
    try j.finishWith(.@"Op.RemoveWorktree", j.status(.{ .worktrees = worktrees[0..1] }));
    try expectEqual(null, j.core.shared.draftOf(review));
}
