//! Journeys: git-flow set up in git-flow's keys, a branch of each kind started from its base, and
//! one finished into it (docs/adr/0300-branches-follow-a-workflow.md).

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

const branches: []const []const u8 = &.{ "main", "develop" };

/// git-flow set up with its defaults on `main` and `develop`.
const flow: t.GitFlow = .{ .production = "main", .development = "develop", .prefixes = .{} };

test "Set Up Git-Flow writes git-flow's defaults, the default branch as the production branch" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .branches = &.{"main"} }) });
    try expect(try j.can(.@"gitflow.setup.open"));
    try expect(!try j.can(.@"gitflow.edit.open"));
    try expect(!try j.can(.@"gitflow.start.open"));
    j.send(.@"gitflow.setup.open", {});
    const model = try j.topModel(.GitFlowSetupDialog);
    try expectEqualStrings("Set Up Git-Flow", model.title);
    try expectEqualStrings("Set Up", model.primary);
    const values = j.app.forms.get(.GitFlowSetupDialog).?;
    try expectEqualStrings("main", values.production.?);
    try expectEqualStrings("develop", values.development.?);
    try expectEqualStrings("feature/", values.feature.?);
    try expectEqualStrings("hotfix/", values.hotfix.?);
    try expectEqualStrings("", values.versionTag.?);
    j.edit(.{ .GitFlowSetupDialog = .{ .versionTag = " v " } });
    j.send(.@"dialog.submit", {});
    const set = try j.step(.@"Op.SetUpGitFlow", .@"Git.SetUpGitFlow");
    try expectEqualStrings("main", set.production);
    try expectEqualStrings("develop", set.development);
    try expectEqualStrings("bugfix/", set.prefixes.bugfix);
    // The prefix of support branches, which the sheet has no field for, as git-flow writes it.
    try expectEqualStrings("support/", set.prefixes.support);
    try expectEqualStrings("v", set.prefixes.versionTag);
    try j.finishWith(.@"Op.SetUpGitFlow", j.status(.{ .branches = branches, .gitFlow = flow }));
    try j.expectStack(&.{.ChangesView});
    try expect(!try j.can(.@"gitflow.setup.open"));
    try expect(try j.can(.@"gitflow.edit.open"));
    try expect(try j.can(.@"gitflow.start.open"));
}

test "the setup names a local branch to release from, and another to develop on, and a prefix of each kind" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .branches = &.{"main"} }) });
    j.send(.@"gitflow.setup.open", {});
    j.edit(.{ .GitFlowSetupDialog = .{ .production = "trunk", .development = "trunk", .feature = "" } });
    const checked = try j.form(.GitFlowSetupDialog);
    try expectEqualStrings("No local branch is named trunk", checked.errors.production.?);
    try expectEqualStrings("Required", checked.errors.feature.?);
    j.edit(.{ .GitFlowSetupDialog = .{ .production = "main", .development = "main", .feature = "f/" } });
    const same = try j.form(.GitFlowSetupDialog);
    try expectEqual(null, same.errors.production);
    try expectEqualStrings("Must be another branch than the production branch", same.errors.development.?);
    j.send(.@"dialog.submit", {});
    try expectEqual(0, j.unresolved());
}

// The production branch is sent as the name of the branch the form found, which git took when it
// made it; a development branch missing is made with a name git takes, which its hint says.
test "the setup sends the branches it checked, a missing development branch as it will be made" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .branches = &.{ "main", "release-" } }) });
    j.send(.@"gitflow.setup.open", {});
    j.edit(.{ .GitFlowSetupDialog = .{ .production = " release- ", .development = "dev.lock" } });
    const checked = try j.form(.GitFlowSetupDialog);
    try expectEqual(null, checked.errors.production);
    try expectEqual(null, checked.errors.development);
    try expectEqualStrings("Will be created as dev", checked.hints.development.?);
    j.edit(.{ .GitFlowSetupDialog = .{ .development = "release-" } });
    try expectEqualStrings(
        "Must be another branch than the production branch",
        (try j.form(.GitFlowSetupDialog)).errors.development.?,
    );
    j.edit(.{ .GitFlowSetupDialog = .{ .development = "develop" } });
    try expectEqual(null, (try j.form(.GitFlowSetupDialog)).hints.development);
    j.send(.@"dialog.submit", {});
    const set = try j.step(.@"Op.SetUpGitFlow", .@"Git.SetUpGitFlow");
    try expectEqualStrings("release-", set.production);
    try expectEqualStrings("develop", set.development);
    const kept: t.GitFlow = .{ .production = "release-", .development = "develop", .prefixes = .{} };
    const made = j.status(.{ .branches = &.{ "main", "release-", "develop" }, .gitFlow = kept });
    try j.finishWith(.@"Op.SetUpGitFlow", made);
}

// A prefix git can't start a name with is saved as one it can, as a branch's name is, which the
// hint says; its end, which the name goes on from, stays. Saved as typed, a feature prefix
// "two words" would make every feature's branch one git refuses.
test "a prefix is saved as the start of a name git takes, which its hint says" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .branches = &.{"main"} }) });
    j.send(.@"gitflow.setup.open", {});
    j.edit(.{ .GitFlowSetupDialog = .{ .feature = "two words", .release = "release-", .versionTag = "v 1" } });
    const checked = try j.form(.GitFlowSetupDialog);
    try expectEqualStrings("Will be saved as two-words", checked.hints.feature.?);
    try expectEqual(null, checked.hints.release);
    try expectEqual(null, checked.hints.bugfix);
    try expectEqualStrings("Will be saved as v-1", checked.hints.versionTag.?);
    j.edit(.{ .GitFlowSetupDialog = .{ .hotfix = "/" } });
    try expectEqualStrings("Required", (try j.form(.GitFlowSetupDialog)).errors.hotfix.?);
    j.edit(.{ .GitFlowSetupDialog = .{ .hotfix = "fix~/" } });
    j.send(.@"dialog.submit", {});
    const set = try j.step(.@"Op.SetUpGitFlow", .@"Git.SetUpGitFlow");
    try expectEqualStrings("two-words", set.prefixes.feature);
    try expectEqualStrings("release-", set.prefixes.release);
    try expectEqualStrings("fix-/", set.prefixes.hotfix);
    try expectEqualStrings("v-1", set.prefixes.versionTag);
    try j.finishWith(.@"Op.SetUpGitFlow", j.status(.{ .branches = branches, .gitFlow = flow }));
}

test "Edit Git-Flow opens with the setup the repository keeps" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const kept: t.GitFlow = .{
        .production = "master",
        .development = "dev",
        .prefixes = .{ .feature = "feat/", .support = "sup/", .versionTag = "v" },
    };
    j.notify(.{ .status = j.status(.{ .branches = &.{ "master", "dev" }, .gitFlow = kept }) });
    j.send(.@"gitflow.edit.open", {});
    const model = try j.topModel(.GitFlowSetupDialog);
    try expectEqualStrings("Edit Git-Flow", model.title);
    try expectEqualStrings("Save", model.primary);
    const values = j.app.forms.get(.GitFlowSetupDialog).?;
    try expectEqualStrings("master", values.production.?);
    try expectEqualStrings("dev", values.development.?);
    try expectEqualStrings("feat/", values.feature.?);
    try expectEqualStrings("v", values.versionTag.?);
    j.send(.@"dialog.submit", {});
    // The support branches keep the prefix the repository has.
    try expectEqualStrings("sup/", (try j.step(.@"Op.SetUpGitFlow", .@"Git.SetUpGitFlow")).prefixes.support);
}

test "Start Feature makes the branch from develop, after its prefix, keeps its base and checks it out" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .branches = branches, .gitFlow = flow }) });
    j.send(.@"gitflow.start.open", .{ .kind = .feature });
    const model = try j.topModel(.GitFlowStartDialog);
    try expectEqualStrings("Start Feature", model.title);
    try expectEqualStrings("Start Feature", model.primary);
    try expectEqualStrings("feature/", model.namePrefix.?);
    const unnamed = "The branch will be made from develop, stacked on it, and checked out.";
    try expectEqualStrings(unnamed, model.explanation.?);
    j.edit(.{ .GitFlowStartDialog = .{ .name = "log in" } });
    try expectEqualStrings("Will be started as feature/log-in", (try j.form(.GitFlowStartDialog)).hints.name.?);
    const named = (try j.topModel(.GitFlowStartDialog)).explanation.?;
    try expectEqualStrings("feature/log-in will be made from develop, stacked on it, and checked out.", named);
    j.send(.@"dialog.submit", {});
    const start = try j.step(.@"Op.StartGitFlowBranch", .@"Git.Branch");
    try expectEqualStrings("feature/log-in", start.name);
    try expectEqualStrings("develop", start.from.?);
    try expectEqualStrings("develop", start.parent.?);
    try expect(start.gitFlow);
    const started: []const []const u8 = &.{ "main", "develop", "feature/log-in" };
    const after = j.status(.{ .branches = started, .gitFlow = flow, .changes = &.{} });
    try j.finishWith(.@"Op.StartGitFlowBranch", after);
    // Then it is checked out, as after New Branch, with no changes to bring along.
    const checkout = try j.params(.@"Op.CheckoutBranch");
    try expectEqualStrings("feature/log-in", checkout.branch);
}

test "Start Hotfix makes the branch from the production branch, and refuses a name taken" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const taken: []const []const u8 = &.{ "main", "develop", "hotfix/1.2.1" };
    j.notify(.{ .status = j.status(.{ .branches = taken, .gitFlow = flow }) });
    j.send(.@"gitflow.start.open", .{ .kind = .hotfix });
    try expectEqualStrings("Start Hotfix", (try j.topModel(.GitFlowStartDialog)).title);
    j.edit(.{ .GitFlowStartDialog = .{ .name = "1.2.1" } });
    const refused = (try j.form(.GitFlowStartDialog)).errors.name.?;
    try expectEqualStrings("A branch named hotfix/1.2.1 already exists", refused);
    j.edit(.{ .GitFlowStartDialog = .{ .name = "1.2.2" } });
    j.send(.@"dialog.submit", {});
    const start = try j.step(.@"Op.StartGitFlowBranch", .@"Git.Branch");
    try expectEqualStrings("hotfix/1.2.2", start.name);
    try expectEqualStrings("main", start.from.?);
}

test "Finish Feature names the feature checked out, merges it into its base and deletes it, as the box says" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const started: []const []const u8 = &.{ "main", "develop", "feature/login", "feature/api" };
    // feature/api was started from another branch than develop, whose base git-flow kept.
    var kept = flow;
    kept.bases = &.{.{ .branch = "feature/api", .base = "main" }};
    j.notify(.{ .status = j.status(.{ .branch = "feature/login", .branches = started, .gitFlow = kept }) });
    try expect(try j.can(.@"gitflow.finish.open"));
    const chrome = (try j.topModel(.ChangesView)).chrome;
    try expectEqualStrings("Finish Feature \u{201c}login\u{201d}\u{2026}", chrome.gitFlowFinish.?);
    j.send(.@"gitflow.finish.open", {});
    var model = try j.topModel(.GitFlowFinishDialog);
    try expectEqualStrings("Finish Feature \u{201c}login\u{201d}", model.title);
    try expectEqualStrings("Finish Feature", model.primary);
    try expectEqualStrings("Merges feature/login into develop and deletes it.", model.message.?);
    j.edit(.{ .GitFlowFinishDialog = .{ .deleteBranch = false } });
    model = try j.topModel(.GitFlowFinishDialog);
    try expectEqualStrings("Merges feature/login into develop.", model.message.?);
    j.edit(.{ .GitFlowFinishDialog = .{ .deleteBranch = true } });
    j.send(.@"dialog.submit", {});
    const finish = try j.step(.@"Op.FinishGitFlowBranch", .@"Git.FinishGitFlowBranch");
    try expectEqualStrings("feature/login", finish.branch);
    try expectEqualStrings("develop", finish.base);
    try expect(finish.deleteBranch);
    const finished: []const []const u8 = &.{ "main", "develop", "feature/api" };
    const after = j.status(.{ .branch = "develop", .branches = finished, .gitFlow = kept });
    // A second report of the finish comes late, and changes nothing.
    try j.answerTwice(.@"Op.FinishGitFlowBranch", .{ .@"Git.FinishGitFlowBranch" = {} });
    try j.finishWith(.@"Op.FinishGitFlowBranch", after);
    try j.expectStack(&.{.ChangesView});
    // On develop, of no kind, the item names no branch and is dimmed.
    try expect(!try j.can(.@"gitflow.finish.open"));
    try expectEqual(null, (try j.topModel(.ChangesView)).chrome.gitFlowFinish);

    // A branch's menu has its Finish, into the base its Start kept.
    j.send(.@"branch.contextMenu", .{ .branch = "feature/api" });
    const menu = try j.topModel(.BranchContextMenu);
    try expectEqualStrings("Finish Feature \u{201c}api\u{201d}\u{2026}", menu.gitFlowFinish.?);
    j.send(.@"gitflow.finish.open", {});
    j.edit(.{ .GitFlowFinishDialog = .{ .deleteBranch = false } });
    j.send(.@"dialog.submit", {});
    const kept_branch = try j.step(.@"Op.FinishGitFlowBranch", .@"Git.FinishGitFlowBranch");
    try expectEqualStrings("feature/api", kept_branch.branch);
    try expectEqualStrings("main", kept_branch.base);
    try expect(!kept_branch.deleteBranch);
}

test "Finish Release names its tag by the version tag's prefix, merges into main, and the tag into develop" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const started: []const []const u8 = &.{ "main", "develop", "release/1.4", "feature/login" };
    var tagged = flow;
    tagged.prefixes.versionTag = "v";
    j.notify(.{ .status = j.status(.{ .branch = "feature/login", .branches = started, .gitFlow = tagged }) });
    // A feature's sheet has no tag.
    j.send(.@"gitflow.finish.open", {});
    try expectEqual(false, (try j.topModel(.GitFlowFinishDialog)).finishTags.?);
    try expect((try j.form(.GitFlowFinishDialog)).valid());
    j.send(.@"dialog.cancel", {});
    // The release's, from its row's menu, names v1.4.
    j.send(.@"branch.contextMenu", .{ .branch = "release/1.4" });
    const menu = try j.topModel(.BranchContextMenu);
    try expectEqualStrings("Finish Release \u{201c}1.4\u{201d}\u{2026}", menu.gitFlowFinish.?);
    j.send(.@"gitflow.finish.open", {});
    const model = try j.topModel(.GitFlowFinishDialog);
    try expectEqualStrings("Finish Release \u{201c}1.4\u{201d}", model.title);
    try expect(model.finishTags.?);
    try expectEqualStrings(
        "Merges release/1.4 into main and tags it, merges the tag into develop, and deletes the branch.",
        model.message.?,
    );
    try expectEqualStrings("v1.4", j.app.forms.get(.GitFlowFinishDialog).?.tagName.?);
    // Its name is required.
    j.edit(.{ .GitFlowFinishDialog = .{ .tagName = "" } });
    try expectEqualStrings("Required", (try j.form(.GitFlowFinishDialog)).errors.tagName.?);
    j.edit(.{ .GitFlowFinishDialog = .{ .tagName = "v1.4", .tagMessage = "The fourth" } });
    j.send(.@"dialog.submit", {});
    const finish = try j.step(.@"Op.FinishGitFlowBranch", .@"Git.FinishGitFlowBranch");
    try expectEqualStrings("release/1.4", finish.branch);
    try expectEqualStrings("main", finish.base);
    try expectEqualStrings("v1.4", finish.tag.?.name);
    try expectEqualStrings("The fourth", finish.tag.?.message);
    try expectEqualStrings("develop", finish.tag.?.into);
    try expect(finish.deleteBranch);
}

test "Finish Release says its tag is kept where a local tag of its name is on a commit not loaded" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const started: []const []const u8 = &.{ "main", "develop", "release/1.4" };
    var tagged = flow;
    tagged.prefixes.versionTag = "v";
    // A Finish stopped after its tag left `v1.4` on the release's branch, which the history of
    // `main` has not loaded.
    j.notify(.{ .status = j.status(.{ .branches = started, .gitFlow = tagged, .tags = &.{"v1.4"} }) });
    j.send(.@"branch.contextMenu", .{ .branch = "release/1.4" });
    j.send(.@"gitflow.finish.open", {});
    const checked = try j.form(.GitFlowFinishDialog);
    try expect(checked.valid());
    try expectEqualStrings("A tag named v1.4 already exists and is kept", checked.hints.tagName.?);
}

test "a Finish stopped by a conflict shows the conflicts, and a branch's menu finishes it once they are committed" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const started: []const []const u8 = &.{ "main", "develop", "bugfix/crash" };
    j.notify(.{ .status = j.status(.{ .branch = "bugfix/crash", .branches = started, .gitFlow = flow }) });
    j.send(.@"gitflow.finish.open", {});
    try expectEqualStrings("Finish Bugfix", (try j.topModel(.GitFlowFinishDialog)).primary);
    j.send(.@"dialog.submit", {});
    _ = try j.step(.@"Op.FinishGitFlowBranch", .@"Git.FinishGitFlowBranch");
    const stopped = j.status(.{
        .branch = "develop",
        .branches = started,
        .gitFlow = flow,
        .operation = .merge,
        .conflicts = journey.app_js_conflicted,
    });
    try j.failWith(.@"Op.FinishGitFlowBranch", .{ .name = .@"Git.Failed", .cause = "conflict" }, stopped);
    try j.expectStack(&.{ .ChangesView, .ConflictsDialog });
    j.send(.@"dialog.cancel", {});
    // While the merge waits, nothing finishes.
    j.send(.@"branch.contextMenu", .{ .branch = "bugfix/crash" });
    try expect(!try j.can(.@"gitflow.finish.open"));
    j.send(.dismiss, {});
    // Committed, the branch's menu finishes it again: the executor finds it merged, and deletes it.
    j.notify(.{ .status = j.status(.{ .branch = "develop", .branches = started, .gitFlow = flow }) });
    j.send(.@"branch.contextMenu", .{ .branch = "bugfix/crash" });
    j.send(.@"gitflow.finish.open", {});
    j.send(.@"dialog.submit", {});
    const again = try j.step(.@"Op.FinishGitFlowBranch", .@"Git.FinishGitFlowBranch");
    try expectEqualStrings("bugfix/crash", again.branch);
    try expectEqualStrings("develop", again.base);
}

test "Start Feature is withheld while a merge waits, which git refuses the switch to the new branch beside" {
    const j = try Journey.start(.{});
    defer j.destroy();
    // A merge waits for its commit, its conflicts resolved.
    j.notify(.{ .status = j.status(.{ .branches = branches, .gitFlow = flow, .operation = .merge }) });
    try expect(!try j.can(.@"gitflow.start.open"));
    // Once nothing waits, a feature starts again.
    j.notify(.{ .status = j.status(.{ .branches = branches, .gitFlow = flow }) });
    try expect(try j.can(.@"gitflow.start.open"));
    j.send(.@"gitflow.start.open", .{ .kind = .feature });
    try j.expectStack(&.{ .ChangesView, .GitFlowStartDialog });
}

test "Finish of the branch checked out refuses a branch checked out elsewhere meanwhile, and says why" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const started: []const []const u8 = &.{ "main", "develop", "feature/login" };
    j.notify(.{ .status = j.status(.{ .branch = "feature/login", .branches = started, .gitFlow = flow }) });
    j.send(.@"gitflow.finish.open", {});
    try j.expectStack(&.{ .ChangesView, .GitFlowFinishDialog });
    // develop is checked out from the command line while the sheet is open: it finishes nothing.
    j.notify(.{ .status = j.status(.{ .branch = "develop", .branches = started, .gitFlow = flow }) });
    j.send(.@"dialog.submit", {});
    try expectEqual(.@"Input.Invalid", (try j.shown()).@"error".?.name);
    try expectEqual(0, j.unresolved());
}
