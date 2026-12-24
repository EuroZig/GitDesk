//! Journeys: starting the app. The state loads, and the first view is the
//! onboarding, the blank slate or the changes of the last repository.

const std = @import("std");
const gitdesk_app = @import("gitdesk_app");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const Rt = journey.Rt;
const demo = journey.demo;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

test "the first run shows the onboarding, then the blank slate" {
    const j = try Journey.start(.{ .welcome_completed = false, .blank = true });
    defer j.destroy();
    try j.expectView(.WelcomeConfigureGit);
    const form = try j.form(.WelcomeConfigureGit);
    try expectEqualStrings("Ada", form.fields.name.?); // git's config fills the step
    try expectEqualStrings("ada@example.com", form.fields.email.?);
    try expect((try j.shown()).form.?.valid);

    // Completing it writes the name, then the email, to git's global config, and saves that it is done.
    j.send(.@"dialog.submit", {});
    const request = try j.request(.@"Op.CompleteWelcome");
    try expect(request.subject.?.globalConfig);
    const name = try j.step(.@"Op.CompleteWelcome", .@"Git.SetGlobalConfig");
    try expectEqual(.userName, name.key);
    try expectEqualStrings("Ada", name.value); // what the form holds
    try expectEqual(.@"Op.CompleteWelcome", (try j.shown()).blocking().?.op);
    try expectEqualStrings("Saving your name and email\u{2026}", (try j.busy()).?);
    try j.answer(.@"Op.CompleteWelcome", .{ .@"Git.SetGlobalConfig" = {} });
    const email = try j.step(.@"Op.CompleteWelcome", .@"Git.SetGlobalConfig");
    try expectEqual(.userEmail, email.key);
    try expectEqualStrings("ada@example.com", email.value);
    try j.answer(.@"Op.CompleteWelcome", .{ .@"Git.SetGlobalConfig" = {} });
    try j.answer(.@"Op.CompleteWelcome", .{ .@"State.Welcomed" = {} });
    try j.expectSteps(&.{ .@"Git.SetGlobalConfig", .@"Git.SetGlobalConfig", .@"State.Welcomed" });
    try j.expectView(.NoRepositoriesView);
    try expect(j.state().app.welcomeCompleted);
    try expect(!j.state().app.hasRepositories);
}

test "a name of one letter is a name: the welcome and the settings write it" {
    const j = try Journey.start(.{ .welcome_completed = false, .blank = true });
    defer j.destroy();
    j.edit(.{ .WelcomeConfigureGit = .{ .name = "A" } });
    j.send(.@"dialog.submit", {});
    const name = try j.step(.@"Op.CompleteWelcome", .@"Git.SetGlobalConfig");
    try expectEqual(.userName, name.key);
    try expectEqualStrings("A", name.value);
    try j.finishEmpty(.@"Op.CompleteWelcome");
    try j.openSettings(.{});
    j.applySetting(.{ .name = "B" }, .name);
    const again = try j.step(.@"Op.SaveSettings", .@"Git.SetGlobalConfig");
    try expectEqual(.userName, again.key);
    try expectEqualStrings("B", again.value);
}

test "a form that is not valid can't be submitted, and says why" {
    const j = try Journey.start(.{ .welcome_completed = false, .blank = true });
    defer j.destroy();
    j.edit(.{ .WelcomeConfigureGit = .{ .email = "ada" } });
    const form = try j.form(.WelcomeConfigureGit);
    try expectEqualStrings("Not an email address", form.errors.email.?);
    try expectEqualStrings("Ada", form.fields.name.?); // an edit sends only what changed
    try expect(!try j.can(.@"dialog.submit"));
    const shown_form = (try j.shown()).form.?;
    try expect(!shown_form.valid); // the library decides it from the errors
    try expectEqual(1, shown_form.edits);

    // A submit sent all the same is the form's to refuse: nothing runs, and the form counts it.
    j.send(.@"dialog.submit", {});
    try j.expectView(.WelcomeConfigureGit);
    try expectEqual(1, (try j.shown()).form.?.refused);
    try expectEqual(0, j.unresolved());
    j.edit(.{ .WelcomeConfigureGit = .{ .email = "ada@example.com" } });
    j.send(.@"dialog.submit", {});
    try j.finishEmpty(.@"Op.CompleteWelcome");
    try j.expectView(.NoRepositoriesView);
    try expectEqual(null, (try j.shown()).form); // the blank slate has no form
    try expectEqual(null, j.app.forms.get(.WelcomeConfigureGit)); // a closed form is forgotten
}

test "starting reads git's version, the saved state, the identity, and the status and issues of the last repository" {
    const j = try Journey.begin();
    defer j.destroy();
    try j.load(.{});
    try j.expectSteps(&.{ .@"Git.Version", .@"State.Read", .@"Git.Identity", .@"Git.Status", .@"Git.Issues" });
    try j.expectView(.ChangesView);
    const state = j.state();
    try expect(state.app.hasRepositories and state.repo.hasChanges and state.repo.hasIncludedChanges);
    try expectEqual(.upToDate, state.repo.remoteStatus);
    try expect(state.repo.branchIsDefault and state.repo.branchPublished);
    try expectEqual(.CommitMessageForm, (try j.shown()).form.?.form());
    try expectEqualStrings(demo, j.app.current.get().?);
    try expectEqual(0, j.unresolved());
}

test "a window whose repository is gone says it can't find it, and the repository stays in the list" {
    const j = try Journey.begin();
    defer j.destroy();
    // git's config names no identity.
    try j.gitFound(journey.new_git);
    try j.answer(.@"Op.LoadAppState", .{ .@"State.Read" = Journey.savedMissing() });
    try j.answer(.@"Op.LoadAppState", .{ .@"Git.Identity" = .{} });
    try expectEqualStrings("/r/gone", (try j.step(.@"Op.OpenWindow", .@"Git.Status")).worktree);
    // The executor finds the folder gone (ADR 0165): the window says it can't find it, as GitHub
    // Desktop does, and saves nothing.
    try j.fail(.@"Op.OpenWindow", .{ .name = .@"Repository.Missing", .cause = "it doesn't exist" });
    try expectEqual(0, j.unresolved());
    try j.expectView(.MissingRepositoryView);
    const missing = try j.modelOf(.MissingRepositoryView);
    try expectEqualStrings("Can't find \u{201c}gone\u{201d}", missing.title);
    try expectEqualStrings("It was last seen at /r/gone.", missing.details);
    try expectEqual(null, (try j.shown()).@"error");
    try expectEqual(null, j.app.current.get());
    try expectEqual(2, j.app.repositoryList().len);
    try expectEqual(null, j.app.shared.identity.get()); // git's config has none
    // Nothing is refused as another user's: there is nothing to trust.
    try expectEqual(null, missing.trust);
    try expect(!try j.can(.@"missing.trust"));

    // Check Again opens the window anew: its folder back, it opens.
    j.send(.@"missing.checkAgain", {});
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(.{ .repository = "/r/gone" }) });
    // The saved state kept no URL of it: it saves the one the status read.
    try j.answer(.@"Op.OpenWindow", .{ .@"State.Open" = {} });
    try j.expectView(.ChangesView);
    try expectEqualStrings("/r/gone", j.app.current.get().?);
}

test "Remove forgets the repository a window can't find, which then shows none" {
    const j = try Journey.begin();
    defer j.destroy();
    try j.startMissing(Journey.savedMissing());
    j.send(.@"missing.remove", {});
    const forget = try j.step(.@"Op.RemoveRepository", .@"State.Forget");
    try expectEqualStrings("/r/gone", forget.repository);
    try expect(!(try j.params(.@"Op.RemoveRepository")).moveToTrash);
    try j.answer(.@"Op.RemoveRepository", .{ .@"State.Forget" = {} });
    try j.expectView(.NoRepositoriesView);
    try expectEqual(1, j.app.repositoryList().len);
}

/// A start whose window is of the repository at `/r/gone`, whose folder is gone, which the saved
/// state keeps beside `demo` with `saved_urls` and the alias "Gone app": the window shows
/// `MissingRepositoryView`.
fn startGone(j: *Journey, saved_urls: []const t.RepositoryUrl) !void {
    var saved = Journey.savedMissing();
    saved.aliases = &.{.{ .repository = "/r/gone", .alias = "Gone app" }};
    saved.remoteUrls = saved_urls;
    saved.pinnedBranches = &.{.{ .repository = "/r/gone", .branches = &.{"main"} }};
    saved.repositoryGroups = &.{.{ .name = "Work", .repositories = &.{"/r/gone"} }};
    try j.startMissing(saved);
}

test "a status that opens saves the URL of its default remote, without a password, where it changed" {
    const j = try Journey.begin();
    defer j.destroy();
    try j.loadSaved(Journey.saved(.{ .remote_urls = &.{} }));
    const with_password = "https://ada:s3cret@example.com/ada/demo.git";
    const secret: []const t.RemoteInfo = &.{.{ .name = "origin", .url = with_password }};
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(.{ .remotes = secret }) });
    const open = try j.step(.@"Op.OpenWindow", .@"State.Open");
    try expectEqualStrings(demo, open.repository);
    try expectEqualStrings(journey.demo_url, open.url.?);
    try j.answer(.@"Op.OpenWindow", .{ .@"State.Open" = {} });
    try j.expectView(.ChangesView);
    try expectEqualStrings(journey.demo_url, j.app.shared.remoteUrlOf(demo).?);
}

test "Locate… keeps a repository whose folder is gone at the folder picked, with what it had, and opens it" {
    const j = try Journey.begin();
    defer j.destroy();
    try startGone(j, &.{.{ .repository = demo, .url = journey.demo_url }});
    // No URL is kept of it: it can't be cloned again.
    try expect(try j.can(.@"missing.locate"));
    try expect(!try j.can(.@"missing.cloneAgain"));
    try expect(!j.state().window.clonable);
    j.send(.@"missing.locate", {});
    try expectEqualStrings("/r/gone", (try j.request(.@"Op.RelocateRepository")).subject.?.repository.?);
    const pick = try j.step(.@"Op.RelocateRepository", .@"External.PickFolder");
    try expectEqualStrings("Locate \u{201c}Gone app\u{201d}", pick.title);
    try expectEqualStrings("Locate", pick.prompt);
    try j.answer(.@"Op.RelocateRepository", .{ .@"External.PickFolder" = .{ .path = "/m/gone/src" } });
    // A folder inside the working tree is located at its top.
    try expectEqualStrings("/m/gone/src", (try j.step(.@"Op.RelocateRepository", .@"Git.TopLevel")).path);
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.TopLevel" = .{ .path = "/m/gone" } });
    try expectEqualStrings("/m/gone", (try j.step(.@"Op.RelocateRepository", .@"Git.Status")).worktree);
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.Status" = j.status(.{ .repository = "/m/gone" }) });
    // Its status read, the saved state keeps it there, with the URL that status read.
    const move = try j.step(.@"Op.RelocateRepository", .@"State.Relocate");
    try expectEqualStrings("/r/gone", move.repository);
    try expectEqualStrings("/m/gone", move.to);
    try expectEqualStrings(journey.demo_url, move.url.?);
    try j.answer(.@"Op.RelocateRepository", .{ .@"State.Relocate" = {} });
    try j.expectView(.ChangesView);
    try expectEqualStrings("/m/gone", j.app.current.get().?);
    // At its place in the list, by its alias, in its group, with its pins.
    try expectEqualStrings("/m/gone", j.app.repositoryList()[0]);
    try expectEqual(2, j.app.repositoryList().len);
    try expectEqualStrings("Gone app", j.app.aliasOf("/m/gone").?);
    try expectEqual(0, j.app.shared.groupOf("/m/gone").?);
    try expectEqual(1, j.app.shared.pinnedOf("/m/gone").len);
    try expectEqualStrings(journey.demo_url, j.app.shared.remoteUrlOf("/m/gone").?);
    try expectEqual(null, j.app.shared.remoteUrlOf("/r/gone"));
}

test "Locate… asks which of the tags that wait and the branches pinned of the repository are gone" {
    const j = try Journey.begin();
    defer j.destroy();
    var saved = Journey.savedMissing();
    saved.tagsToPush = &.{.{ .repository = "/r/gone", .tags = &.{ "v1", "v2" } }};
    saved.pinnedBranches = &.{.{ .repository = "/r/gone", .branches = &.{ "main", "old" } }};
    try j.startMissing(saved);
    j.send(.@"missing.locate", {});
    try j.answer(.@"Op.RelocateRepository", .{ .@"External.PickFolder" = .{ .path = "/m/gone" } });
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.TopLevel" = .{ .path = "/m/gone" } });
    // The read asks of those the repository had at its old folder, which go with it.
    const read = try j.step(.@"Op.RelocateRepository", .@"Git.Status");
    try expectEqual(2, read.tags.len);
    try expectEqual(2, read.pinned.len);
    // A tag deleted while its folder was gone, and a branch, leave them.
    const gone = j.status(.{ .repository = "/m/gone", .goneTags = &.{"v1"}, .gonePinned = &.{"old"} });
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.Status" = gone });
    try j.answer(.@"Op.RelocateRepository", .{ .@"State.Relocate" = {} });
    try j.expectView(.ChangesView);
    try expectEqualStrings("/m/gone", j.app.current.get().?);
    // The rest go with it to its new folder, by their names.
    try expectEqual(1, j.app.status.get().?.unpushedTags);
    try expectEqual(1, j.app.shared.tagsWaiting("/m/gone").len);
    try expectEqualStrings("v2", j.app.shared.tagsWaiting("/m/gone")[0]);
    try expectEqual(1, j.app.shared.pinnedOf("/m/gone").len);
    try expectEqualStrings("main", j.app.shared.pinnedOf("/m/gone")[0]);
    try expectEqual(0, j.app.shared.tagsWaiting("/r/gone").len);
}

test "Locate… of a folder another window located as it ran keeps what that one has, and forgets its own" {
    const j = try Journey.begin();
    defer j.destroy();
    var saved = Journey.saved(.{});
    saved.repositories = &.{ "/r/gone", "/r/lost", demo };
    saved.windows = &.{ "/r/gone", "/r/lost" };
    saved.aliases = &.{
        .{ .repository = "/r/gone", .alias = "Gone app" },
        .{ .repository = "/r/lost", .alias = "Lost app" },
    };
    saved.tagsToPush = &.{
        .{ .repository = "/r/gone", .tags = &.{"v1"} },
        .{ .repository = "/r/lost", .tags = &.{"v2"} },
    };
    saved.pinnedBranches = &.{
        .{ .repository = "/r/gone", .branches = &.{"main"} },
        .{ .repository = "/r/lost", .branches = &.{"old"} },
    };
    saved.repositoryGroups = &.{
        .{ .name = "Work", .repositories = &.{"/r/gone"} },
        .{ .name = "Home", .repositories = &.{"/r/lost"} },
    };
    try j.loadSaved(saved);
    // Both folders are gone, and each window says so.
    const missing: Rt.Outcome = .{ .failure = .{ .name = .@"Repository.Missing", .cause = "it doesn't exist" } };
    const of_lost = try j.idOf(.@"Op.OpenWindow");
    j.resolve(of_lost, missing);
    j.resolve(of_lost - 1, missing);
    try expectEqual(2, j.windows().len);
    const windows = [2]u64{ j.windows()[0].id, j.windows()[1].id };
    // Each locates the same folder, which the list doesn't hold as either picks it.
    var calls: [2]u64 = undefined;
    for (windows, &calls) |window, *call| {
        j.sendIn(window, .@"missing.locate", {});
        call.* = try j.idOf(.@"Op.RelocateRepository");
        j.resolve(call.*, .{ .result = .{ .@"External.PickFolder" = .{ .path = "/m/found" } } });
        j.resolve(call.*, .{ .result = .{ .@"Git.TopLevel" = .{ .path = "/m/found" } } });
    }
    try expect(calls[0] != calls[1]);
    // The first keeps its repository there, with what it had.
    j.resolve(calls[0], .{ .result = .{ .@"Git.Status" = j.status(.{ .repository = "/m/found" }) } });
    j.resolve(calls[0], .{ .result = .{ .@"State.Relocate" = {} } });
    try expectEqualStrings("v1", j.app.shared.tagsWaiting("/m/found")[0]);
    // The second finds the folder known: the saved state keeps the one it knows, and forgets the
    // one located, and so does the model.
    j.resolve(calls[1], .{ .result = .{ .@"Git.Status" = j.status(.{ .repository = "/m/found" }) } });
    const move = (j.rt.request(calls[1]) orelse return error.TestCallNotInFlight).effect.?.@"State.Relocate";
    try expectEqualStrings("/r/lost", move.repository);
    try expectEqualStrings("/m/found", move.to);
    j.resolve(calls[1], .{ .result = .{ .@"State.Relocate" = {} } });
    const shared = j.app.shared;
    try expectEqual(2, j.app.repositoryList().len);
    try expectEqualStrings("/m/found", j.app.repositoryList()[0]);
    try expectEqualStrings(demo, j.app.repositoryList()[1]);
    try expectEqualStrings("Gone app", j.app.aliasOf("/m/found").?);
    try expectEqual(null, j.app.aliasOf("/r/lost"));
    try expectEqual(1, shared.tagsWaiting("/m/found").len);
    try expectEqualStrings("v1", shared.tagsWaiting("/m/found")[0]);
    try expectEqual(0, shared.tagsWaiting("/r/lost").len);
    try expectEqual(1, shared.pinnedOf("/m/found").len);
    try expectEqualStrings("main", shared.pinnedOf("/m/found")[0]);
    try expectEqual(0, shared.pinnedOf("/r/lost").len);
    try expectEqual(0, shared.groupOf("/m/found").?);
    try expectEqual(null, shared.groupOf("/r/lost"));
    // The group it left stays, empty.
    try expectEqual(0, shared.repositoryGroups()[1].repositories.len);
    try expectEqual(null, shared.remoteUrlOf("/r/lost"));
}

test "Locate… refuses a folder that holds a repository GitDesk lists, and a cancel of its panel ends it" {
    const j = try Journey.begin();
    defer j.destroy();
    try startGone(j, &.{});
    j.send(.@"missing.locate", {});
    try j.fail(.@"Op.RelocateRepository", .{ .name = .Cancelled, .cause = "" });
    try j.expectStack(&.{.MissingRepositoryView});
    try expectEqual(null, (try j.shown()).@"error");

    j.send(.@"missing.locate", {});
    try j.answer(.@"Op.RelocateRepository", .{ .@"External.PickFolder" = .{ .path = demo } });
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.TopLevel" = .{ .path = demo } });
    try j.expectStack(&.{ .MissingRepositoryView, .ErrorDialog });
    try expectEqualStrings("Couldn't Locate the Repository", (try j.modelOf(.ErrorDialog)).title);
    try expectEqualStrings(
        "The folder holds \u{201c}demo\u{201d}, which GitDesk lists already.",
        (try j.shown()).@"error".?.cause,
    );
    try expectEqual(0, j.unresolved());
    try expectEqualStrings("/r/gone", j.app.repositoryList()[0]);

    // One that holds no repository is refused as git refuses it.
    j.send(.@"dialog.cancel", {});
    j.send(.@"missing.locate", {});
    try j.answer(.@"Op.RelocateRepository", .{ .@"External.PickFolder" = .{ .path = "/m/empty" } });
    try j.fail(.@"Op.RelocateRepository", .{ .name = .@"Git.Failed", .cause = "fatal: not a git repository" });
    try j.expectStack(&.{ .MissingRepositoryView, .ErrorDialog });
    try expectEqual(2, j.app.repositoryList().len);

    // A second report of the panel comes late, as an executor's may, and changes nothing; a save
    // that fails leaves the list as it was.
    j.send(.@"dialog.cancel", {});
    j.send(.@"missing.locate", {});
    const id = try j.idOf(.@"Op.RelocateRepository");
    _ = try j.step(.@"Op.RelocateRepository", .@"External.PickFolder");
    const picking = j.stepOf(id);
    try j.answer(.@"Op.RelocateRepository", .{ .@"External.PickFolder" = .{ .path = "/m/gone" } });
    j.resolveAt(id, picking, .{ .result = .{ .@"External.PickFolder" = .{ .path = "/m/other" } } });
    try j.expectRejected(.stale);
    try expectEqualStrings("/m/gone", (try j.step(.@"Op.RelocateRepository", .@"Git.TopLevel")).path);
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.TopLevel" = .{ .path = "/m/gone" } });
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.Status" = j.status(.{ .repository = "/m/gone" }) });
    try j.fail(.@"Op.RelocateRepository", .{ .name = .@"Git.Failed", .cause = "the state can't be written" });
    try j.expectStack(&.{ .MissingRepositoryView, .ErrorDialog });
    try expectEqualStrings("/r/gone", j.app.repositoryList()[0]);
    try expectEqual(null, j.app.current.get());
}

test "Clone Again clones the URL kept into the folder the repository was in, and opens it" {
    const j = try Journey.begin();
    defer j.destroy();
    const gone_url = "https://example.com/ada/gone.git";
    try startGone(j, &.{
        .{ .repository = demo, .url = journey.demo_url },
        .{ .repository = "/r/gone", .url = gone_url },
    });
    try expect(try j.can(.@"missing.cloneAgain"));
    j.send(.@"missing.cloneAgain", {});
    try expectEqualStrings("Cloning\u{2026}", (try j.busy()).?);
    const clone = try j.step(.@"Op.CloneRepository", .@"Git.Clone");
    try expectEqualStrings(gone_url, clone.source);
    try expectEqualStrings("/r/gone", clone.path);
    try j.answer(.@"Op.CloneRepository", .{ .@"Git.Clone" = .{} });
    const remotes: []const t.RemoteInfo = &.{.{ .name = "origin", .url = gone_url }};
    const cloned: journey.Over = .{ .repository = "/r/gone", .remotes = remotes };
    try j.answer(.@"Op.CloneRepository", .{ .@"Git.Status" = j.status(cloned) });
    // The list keeps it as it held it, and the window opens it anew.
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(cloned) });
    try j.expectView(.ChangesView);
    try expectEqualStrings("/r/gone", j.app.current.get().?);
    try expectEqual(2, j.app.repositoryList().len);
}

test "Clone Again is not offered for a repository git refuses as another user's, nor Locate…" {
    const j = try Journey.begin();
    defer j.destroy();
    var saved = Journey.saved(.{});
    saved.repositories = &.{ "/r/theirs", demo };
    saved.windows = &.{"/r/theirs"};
    saved.remoteUrls = &.{.{ .repository = "/r/theirs", .url = journey.demo_url }};
    try j.loadSaved(saved);
    try j.fail(.@"Op.OpenWindow", otherOwners("/r/theirs"));
    try expect(!try j.can(.@"missing.cloneAgain"));
    try expect(!try j.can(.@"missing.locate"));
}

/// What an executor fails a read of the repository at `folder` with where git refuses it as
/// another user's.
fn otherOwners(folder: []const u8) journey.Rt.OpError {
    return .{
        .name = .@"Repository.OtherOwner",
        .cause = "fatal: detected dubious ownership in repository",
        .data = .{ .@"Repository.OtherOwner" = .{ .path = folder } },
    };
}

test "a window whose repository is another owner's says so, and Trust Repository trusts it and opens it" {
    const j = try Journey.begin();
    defer j.destroy();
    var saved = Journey.saved(.{});
    saved.repositories = &.{ "/r/theirs", demo };
    saved.windows = &.{"/r/theirs"};
    try j.loadSaved(saved);
    // git refuses it, and names its folder as it names it: the window says so, as GitHub Desktop's
    // view of a repository that is potentially unsafe does, and shows no error beside it.
    try j.fail(.@"Op.OpenWindow", otherOwners("/Volumes/Backup/theirs"));
    try j.expectView(.MissingRepositoryView);
    const missing = try j.modelOf(.MissingRepositoryView);
    try expectEqualStrings("theirs is potentially unsafe", missing.title);
    try expectEqualStrings("The Git repository at /Volumes/Backup/theirs appears to be owned by another user on " ++
        "your computer. Adding untrusted repositories may automatically run files in the repository.", missing.details);
    try expectEqualStrings(
        "If you trust the owner of the folder, you can add an exception for it to continue.",
        missing.trust.?,
    );
    try expectEqual(null, (try j.shown()).@"error");
    try expect(j.state().window.untrusted);

    // Trust Repository adds the folder git named to those git's global config trusts, and the
    // window opens it anew.
    j.send(.@"missing.trust", {});
    try expect((try j.request(.@"Op.TrustMissingRepository")).subject.?.globalConfig);
    try expectEqualStrings("/Volumes/Backup/theirs", (try j.step(.@"Op.TrustMissingRepository", .@"Git.Trust")).path);
    try j.answer(.@"Op.TrustMissingRepository", .{ .@"Git.Trust" = {} });
    try expectEqualStrings("/r/theirs", (try j.step(.@"Op.OpenWindow", .@"Git.Status")).worktree);
    try expect(!j.state().window.untrusted); // what was refused is said no more as it opens again
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(.{ .repository = "/r/theirs" }) });
    try j.answer(.@"Op.OpenWindow", .{ .@"State.Open" = {} });
    try j.expectView(.ChangesView);
    try expectEqualStrings("/r/theirs", j.app.current.get().?);
}

test "the dialog that adds a folder of another owner says so, and Trust Repository trusts it and adds it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repository.addLocal.open", {});
    try expect(!try j.can(.@"repository.trust"));
    j.edit(.{ .AddLocalRepositoryDialog = .{ .path = " /r/theirs/src " } });
    j.send(.@"dialog.submit", {});
    try expectEqualStrings("/r/theirs/src", (try j.step(.@"Op.AddLocalRepository", .@"Git.TopLevel")).path);
    try j.fail(.@"Op.AddLocalRepository", otherOwners("/r/theirs"));
    // The dialog stays, and says why under its field, as GitHub Desktop's does; no error shows.
    try j.expectStack(&.{ .ChangesView, .AddLocalRepositoryDialog });
    try expectEqual(null, (try j.shown()).@"error");
    const said = "The Git repository at /r/theirs appears to be owned by another user on your computer. Adding " ++
        "untrusted repositories may automatically run files in the repository. If you trust the owner of the " ++
        "folder, you can add an exception for it to continue.";
    try expectEqualStrings(said, (try j.modelOf(.AddLocalRepositoryDialog)).explanation.?);
    try expect(try j.can(.@"repository.trust"));
    // Another path is another folder, which git didn't refuse; the one asked is again.
    j.edit(.{ .AddLocalRepositoryDialog = .{ .path = "/r/other" } });
    try expectEqual(null, (try j.modelOf(.AddLocalRepositoryDialog)).explanation);
    try expect(!try j.can(.@"repository.trust"));
    j.edit(.{ .AddLocalRepositoryDialog = .{ .path = "/r/theirs/src" } });
    try expectEqualStrings(said, (try j.modelOf(.AddLocalRepositoryDialog)).explanation.?);

    // Trust Repository trusts the folder git named, then adds the path the dialog holds.
    j.send(.@"repository.trust", {});
    try expect((try j.request(.@"Op.TrustRepository")).subject.?.globalConfig);
    try expectEqualStrings("/r/theirs", (try j.step(.@"Op.TrustRepository", .@"Git.Trust")).path);
    try j.answer(.@"Op.TrustRepository", .{ .@"Git.Trust" = {} });
    try expectEqualStrings("/r/theirs/src", (try j.step(.@"Op.AddLocalRepository", .@"Git.TopLevel")).path);
    try expect(!try j.can(.@"repository.trust")); // the add asks again
    try j.answer(.@"Op.AddLocalRepository", .{ .@"Git.TopLevel" = .{ .path = "/r/theirs" } });
    try j.answer(.@"Op.AddLocalRepository", .{ .@"Git.Status" = j.status(.{ .repository = "/r/theirs" }) });
    try j.answer(.@"Op.AddLocalRepository", .{ .@"State.Open" = {} });
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings("/r/theirs", j.app.current.get().?);
}

test "a trust git's global config refuses shows why, and the dialog that adds the folder stays" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repository.addLocal.open", {});
    j.edit(.{ .AddLocalRepositoryDialog = .{ .path = "/r/theirs" } });
    j.send(.@"dialog.submit", {});
    try j.fail(.@"Op.AddLocalRepository", otherOwners("/r/theirs"));
    j.send(.@"repository.trust", {});
    try expectEqualStrings("Trusting the repository\u{2026}", (try j.busy()).?);
    try j.fail(.@"Op.TrustRepository", .{ .name = .@"Git.Failed", .cause = "error: could not lock config file" });
    try j.expectStack(&.{ .ChangesView, .AddLocalRepositoryDialog, .ErrorDialog });
    try expectEqualStrings("Couldn't Trust the Repository", (try j.modelOf(.ErrorDialog)).title);
    j.send(.@"dialog.cancel", {});
    try j.expectStack(&.{ .ChangesView, .AddLocalRepositoryDialog });
    try expect(try j.can(.@"repository.trust"));
}

test "a known repository of another owner opened from the dialog that creates one shows the error" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repository.create.open", {});
    j.edit(.{ .CreateRepositoryDialog = .{ .name = "demo", .path = "/r" } });
    j.send(.@"repository.openKnown", {});
    try j.fail(.@"Op.AddLocalRepository", otherOwners(demo));
    // No dialog that adds it is open to say it: the error dialog says it, with what git said.
    try j.expectStack(&.{ .ChangesView, .CreateRepositoryDialog, .ErrorDialog });
    const shown = (try j.modelOf(.ErrorDialog)).message;
    try expectEqualStrings("The Git repository at /r/demo appears to be owned by another user on your computer. " ++
        "Adding untrusted repositories may automatically run files in the repository. " ++
        "fatal: detected dubious ownership in repository", shown);
}

test "the first call acts on git's global config, and waits without a view" {
    const j = try Journey.begin();
    defer j.destroy();
    try expect(j.ev == .waiting);
    const request = try j.request(.@"Op.LoadAppState");
    try expectEqual(null, request.subject.?.repository);
    try expect(request.subject.?.globalConfig);
}

test "a quit while the start loads the app's state saves no windows, and waits for the start" {
    const j = try Journey.begin();
    defer j.destroy();
    try expect(j.ev == .waiting);
    try expect(j.rt.isAvailable(null, .@"app.quit"));
    j.send(.@"app.quit", {});
    // The save is done at once: no state was read, so none is written over the windows saved.
    try expectEqual(.waiting, j.rt.quitPhase());
    try expectEqual(1, j.unresolved());
    // Its next step is told to stop.
    try j.gitFound(journey.new_git);
    try expect((try j.request(.@"Op.LoadAppState")).stopping);
    try j.answer(.@"Op.LoadAppState", .{ .@"State.Read" = Journey.saved(.{}) });
    try j.answer(.@"Op.LoadAppState", .{ .@"Git.Identity" = .{} });
    // The start stops: it opens no window, and the session ends.
    try expect(j.ev == .finished);
    try j.expectSteps(&.{ .@"Git.Version", .@"State.Read", .@"Git.Identity" });
}

test "a failed start shows the error and can be tried again" {
    const j = try Journey.begin();
    defer j.destroy();
    try j.gitFound(journey.new_git);
    try j.fail(.@"Op.LoadAppState", .{ .name = .@"Git.Failed", .cause = "the settings can't be read" });
    try j.expectView(.StartErrorView);
    const shown = try j.shown();
    try expectEqual(.@"Git.Failed", shown.@"error".?.name);
    try expectEqualStrings("the settings can't be read", shown.@"error".?.cause);
    try expectEqual(0, shown.running.len);

    j.send(.@"start.retry", {});
    try expectEqual(.@"Op.LoadAppState", (try j.shown()).blocking().?.op);
    try expectEqual(1, (try j.shown()).running.len);
    try j.load(.{});
    try j.expectView(.ChangesView);
}

test "a git older than GitDesk runs with ends the start, which says so, and starts once git is updated" {
    const j = try Journey.begin();
    defer j.destroy();
    try j.gitFound(.{ .major = 2, .minor = 37, .patch = 9 });
    // Nothing else is asked of git.
    try j.expectSteps(&.{.@"Git.Version"});
    try expectEqual(0, j.unresolved());
    try j.expectView(.StartErrorView);
    const shown = try j.shown();
    try expectEqual(.@"Git.TooOld", shown.@"error".?.name);
    try expectEqualStrings(
        "The git at /usr/bin/git is version 2.37.9, and GitDesk needs git 2.38.0 or newer. " ++
            "Update git, then try again.",
        shown.@"error".?.cause,
    );
    try expect(!j.state().app.hasRepositories);
    try expect(try j.can(.@"start.retry"));

    // Trying again asks for the version again, and takes the git updated since.
    j.send(.@"start.retry", {});
    try j.load(.{});
    try j.expectSteps(&.{ .@"Git.Version", .@"State.Read", .@"Git.Identity", .@"Git.Status", .@"Git.Issues" });
    try j.expectView(.ChangesView);
    try expectEqualStrings(demo, j.app.current.get().?);
}

test "git 2.38.0, the oldest GitDesk runs with, starts" {
    const oldest: t.Version = .{ .major = 2, .minor = 38, .patch = 0 };
    try expectEqual(oldest, gitdesk_app.oldest_git);
    const j = try Journey.begin();
    defer j.destroy();
    try j.load(.{ .git = oldest });
    try j.expectView(.ChangesView);
    // A newer minor version with a lower patch, and a newer major one, are newer.
    const minor: t.Version = .{ .major = 2, .minor = 39, .patch = 0 };
    const major: t.Version = .{ .major = 3, .minor = 0, .patch = 0 };
    try expectEqual(.gt, minor.order(.{ .major = 2, .minor = 38, .patch = 5 }));
    try expectEqual(.gt, major.order(oldest));
    try expectEqual(.lt, oldest.order(.{ .major = 2, .minor = 38, .patch = 1 }));
}

test "a git that is not there ends the start with Git.Missing, which says what ends it, on the same view" {
    const j = try Journey.begin();
    defer j.destroy();
    try j.fail(.@"Op.LoadAppState", .{ .name = .@"Git.Missing", .cause = "git was not found at /usr/bin/git" });
    try j.expectSteps(&.{.@"Git.Version"});
    try expectEqual(0, j.unresolved());
    try j.expectView(.StartErrorView);
    const shown = try j.shown();
    try expectEqual(.@"Git.Missing", shown.@"error".?.name);
    try expectEqualStrings(
        "Git can't be started: GitDesk finds no git it can run. Install git, then try again. Until git is " ++
            "there, everything that needs it fails this way. git was not found at /usr/bin/git",
        shown.@"error".?.cause,
    );
    j.send(.@"start.retry", {});
    try j.load(.{});
    try j.expectView(.ChangesView);
}

test "a git whose version can't be read fails the start as git that failed, on the same view" {
    const j = try Journey.begin();
    defer j.destroy();
    const unread = "the version of the git at /usr/bin/git can't be read: it says \"hub\"";
    try j.fail(.@"Op.LoadAppState", .{ .name = .@"Git.Failed", .cause = unread });
    try j.expectView(.StartErrorView);
    try expectEqual(.@"Git.Failed", (try j.shown()).@"error".?.name);
    try expectEqualStrings(unread, (try j.shown()).@"error".?.cause);
}

test "a status that fails as a repository locked as its window opens leaves it with none, as one gone" {
    const j = try Journey.begin();
    defer j.destroy();
    var saved = Journey.saved(.{});
    saved.repositories = &.{ "/r/busy", demo };
    saved.windows = &.{ "/r/busy", demo };
    try j.loadSaved(saved);
    // Each window reads its own repository; the one of the other window opens.
    const of_demo = try j.idOf(.@"Op.OpenWindow");
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(.{}) });
    // The call of the window opened first is the one before.
    j.resolve(of_demo - 1, .{ .failure = .{ .name = .@"Repository.Locked", .cause = "index.lock" } });
    // The window that opened reads its issues; the one with none reads none.
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    try expectEqual(0, j.unresolved());
    try expectEqual(2, j.windows().len);
    try expectEqual(null, j.core.ofId(j.windows()[0].id).current.get());
    try expectEqualStrings(demo, j.core.ofId(j.windows()[1].id).current.get().?);
    try expectEqual(2, j.app.repositoryList().len);
}

test "the windows a quit saved open once each, those of repositories the list doesn't hold not at all" {
    const j = try Journey.begin();
    defer j.destroy();
    var saved = Journey.saved(.{});
    saved.repositories = &.{ "/r/busy", demo };
    saved.windows = &.{ "/r/forgotten", demo, "/r/busy", demo };
    try j.loadSaved(saved);
    try expectEqual(2, j.windows().len);
    try expectEqualStrings(demo, j.core.ofId(j.windows()[0].id).opened_for.get().?);
    try expectEqualStrings("/r/busy", j.core.ofId(j.windows()[1].id).opened_for.get().?);
}

test "git missing as a window reads its repository leaves the window with none, and says why" {
    const j = try Journey.begin();
    defer j.destroy();
    try j.loadSaved(Journey.saved(.{}));
    try expectEqualStrings(demo, (try j.step(.@"Op.OpenWindow", .@"Git.Status")).worktree);
    try j.fail(.@"Op.OpenWindow", .{ .name = .@"Git.Missing", .cause = "git was not found at /usr/bin/git" });
    try expectEqual(0, j.unresolved());
    try j.expectView(.NoRepositoriesView);
    try expectEqual(.@"Git.Missing", (try j.shown()).@"error".?.name);
}

test "a result that holds what its type can't rule out is refused, and goes the way of a failure" {
    const j = try Journey.begin();
    defer j.destroy();
    j.expects_internal = true;
    var saved = Journey.saved(.{});
    saved.repositories = &.{""};
    try j.gitFound(journey.new_git);
    try j.answer(.@"Op.LoadAppState", .{ .@"State.Read" = saved });
    try expect(!j.state().app.hasRepositories);
    try j.expectView(.StartErrorView);
    const shown = try j.shown();
    try expectEqual(.@"Result.Invalid", shown.@"error".?.name);
    try expectEqualStrings("an item of repositories must not be empty", shown.@"error".?.cause);
}

test "a refused result of a concurrent call is a notice" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.expects_internal = true;
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{ .branch = "" }) });
    try j.expectView(.ChangesView);
    try expectEqualStrings("main", j.app.st().branch); // the status is not taken
    const failure = j.app.notice.get().?;
    try expectEqual(.@"Op.RefreshStatus", failure.op);
    try expectEqual(.@"Result.Invalid", failure.err.name);
    try expectEqualStrings("branch must not be empty", failure.err.cause);
    const notice = (try j.topModel(.ChangesView)).notice.?;
    try expectEqualStrings("Couldn't read the changes: branch must not be empty", notice.text);
}

test "a status snapshot older than the one held is ignored" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const old = j.status(.{ .branch = "old" });
    const new = j.status(.{ .branch = "new" });
    j.notify(.{ .status = new });
    j.notify(.{ .status = old }); // a watcher that reported late
    try expectEqualStrings("new", j.app.st().branch);
}

test "a status snapshot of another repository is ignored" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .repository = "/r/other", .branch = "theirs" }) });
    try expectEqualStrings("main", j.app.st().branch);
    j.notify(.{ .status = j.status(.{ .repository = null }) });
    j.notify(.{ .status = j.status(.{ .branch = "" }) }); // not a status at all
    try expectEqualStrings("main", j.app.st().branch);
}

test "the settings come with the saved state, and a first start has the defaults" {
    const j = try Journey.start(.{ .settings = .{
        .prompts = .{ .forcePushing = false },
        .branchSwitchBehavior = .stash,
    } });
    defer j.destroy();
    const settings = j.state().settings;
    try expect(!settings.prompts.forcePushing and settings.prompts.undoCommit);
    try expectEqual(.stash, settings.branchSwitchBehavior);

    const first = try Journey.start(.{ .blank = true });
    defer first.destroy();
    // every prompt shown, a switch asks, no template
    try std.testing.expectEqualDeep(t.StateSettings{}, first.state().settings);
    try expect(first.state().settings.prompts.removingRepositories);
}

test "creating the first repository opens its changes" {
    const j = try Journey.start(.{ .blank = true });
    defer j.destroy();
    const id = j.window.?;
    try j.expectView(.NoRepositoriesView);
    j.send(.@"repository.create.open", {});
    try j.expectStack(&.{ .NoRepositoriesView, .CreateRepositoryDialog });
    try expect(!try j.can(.@"dialog.submit")); // it has no name yet

    j.edit(.{ .CreateRepositoryDialog = .{ .name = "notes", .path = "/r", .readme = true } });
    const form = try j.form(.CreateRepositoryDialog);
    try expectEqualStrings("The repository will be created at /r/notes", form.hints.path.?);
    j.send(.@"dialog.submit", {});
    const request = try j.request(.@"Op.CreateRepository");
    try expectEqualStrings("/r/notes", request.subject.?.repository.?); // the call acts on the new one
    try expectEqualStrings("/r/notes", request.request.@"Op.CreateRepository".path);
    try expectEqualStrings("/r/notes", (try j.step(.@"Op.CreateRepository", .@"Git.Init")).path);
    try j.answer(.@"Op.CreateRepository", .{ .@"Git.Init" = .{ .path = "/r/notes" } });
    // A README, which the app core writes, and its first commit.
    const readme = try j.step(.@"Op.CreateRepository", .@"File.Write");
    try expectEqualStrings("README.md", readme.path);
    try expectEqualStrings("# notes\n", readme.text);
    try j.answer(.@"Op.CreateRepository", .{ .@"File.Write" = {} });
    try j.answer(.@"Op.CreateRepository", .{ .@"Git.Add" = {} });
    try expectEqualStrings("Initial commit", (try j.step(.@"Op.CreateRepository", .@"Git.Commit")).summary);
    try j.answer(.@"Op.CreateRepository", .{ .@"Git.Commit" = {} });
    // Its status is read, and the saved state names it once that worked (ADR 0138).
    try expectEqualStrings("/r/notes", (try j.step(.@"Op.CreateRepository", .@"Git.Status")).worktree);
    const created = j.status(.{ .repository = "/r/notes", .remote = false, .changes = &.{}, .published = &.{} });
    try j.answer(.@"Op.CreateRepository", .{ .@"Git.Status" = created });
    try expectEqualStrings("/r/notes", (try j.step(.@"Op.CreateRepository", .@"State.Open")).repository);
    try j.answer(.@"Op.CreateRepository", .{ .@"State.Open" = {} });
    // The window opens it with that status, and reads its issues after it.
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    try j.expectSteps(&.{
        .@"Git.Init", .@"File.Write", .@"Git.Add", .@"Git.Commit", .@"Git.Status", .@"State.Open", .@"Git.Issues",
    });

    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings("/r/notes", j.app.current.get().?);
    try expectEqual(.noRemote, j.state().repo.remoteStatus);
    // It opened in the window of none it was made in, which keeps its id and takes it for its own,
    // with the status read: nothing more is read than its issues
    // (docs/adr/0239-a-window-takes-the-params-a-call-found.md).
    try expectEqual(0, j.unresolved());
    try expectEqual(1, j.windows().len);
    try expectEqual(id, j.window.?);
    try expectEqualStrings("/r/notes", j.windows()[0].params.Repository.repository.?);
    try expectEqual(null, j.app.forms.get(.CreateRepositoryDialog));
}

test "a description of one letter goes into the README" {
    const j = try Journey.start(.{ .blank = true });
    defer j.destroy();
    j.send(.@"repository.create.open", {});
    j.edit(.{ .CreateRepositoryDialog = .{ .name = "notes", .path = "/r", .readme = true, .description = "A" } });
    j.send(.@"dialog.submit", {});
    try j.answer(.@"Op.CreateRepository", .{ .@"Git.Init" = .{ .path = "/r/notes" } });
    try expectEqualStrings("# notes\n\nA\n", (try j.step(.@"Op.CreateRepository", .@"File.Write")).text);
}

test "a new repository starts with the .gitignore and the license picked, in its first commit" {
    const j = try Journey.start(.{ .blank = true });
    defer j.destroy();
    j.send(.@"repository.create.open", {});
    j.edit(.{ .CreateRepositoryDialog = .{ .name = "notes", .path = "/r", .gitIgnore = .zig, .license = .mit } });
    // A license names its year, which the form holds: it opens with this year
    // (test/journey_dialogs.zig), and a year cleared is asked for.
    j.edit(.{ .CreateRepositoryDialog = .{ .year = "" } });
    var form = try j.form(.CreateRepositoryDialog);
    try expectEqualStrings("Enter the year the license names", form.errors.license.?);
    try expect(!try j.can(.@"dialog.submit"));
    j.edit(.{ .CreateRepositoryDialog = .{ .year = "26" } });
    form = try j.form(.CreateRepositoryDialog);
    try expectEqualStrings("Not a year", form.errors.year.?);
    j.edit(.{ .CreateRepositoryDialog = .{ .year = " 2026 " } });
    try expectEqualStrings("MIT License", t.License.text(.mit, .english));
    try expectEqualStrings("Git Ignore", journey.M.labelOf(.CreateRepositoryDialog, .gitIgnore, .english).?);
    j.send(.@"dialog.submit", {});
    try j.answer(.@"Op.CreateRepository", .{ .@"Git.Init" = .{ .path = "/r/notes" } });
    const ignored = try j.step(.@"Op.CreateRepository", .@"File.Write");
    try expectEqualStrings(".gitignore", ignored.path);
    try expectEqualStrings("# Zig\n.zig-cache/\nzig-out/\n", ignored.text);
    try j.answer(.@"Op.CreateRepository", .{ .@"File.Write" = {} });
    const license = try j.step(.@"Op.CreateRepository", .@"File.Write");
    try expectEqualStrings("LICENSE", license.path);
    // The author of git's identity holds the copyright.
    try expect(std.mem.startsWith(u8, license.text, "MIT License\n\nCopyright (c) 2026 Ada\n"));
    try j.answer(.@"Op.CreateRepository", .{ .@"File.Write" = {} });
    const added = (try j.step(.@"Op.CreateRepository", .@"Git.Add")).paths;
    try expectEqual(2, added.len);
    try expectEqualStrings("LICENSE", added[1]);
    try j.answer(.@"Op.CreateRepository", .{ .@"Git.Add" = {} });
    try expectEqualStrings("Initial commit", (try j.step(.@"Op.CreateRepository", .@"Git.Commit")).summary);
}

test "a license without a line of copyright asks for no year, and is written as its official text" {
    const j = try Journey.start(.{ .blank = true });
    defer j.destroy();
    j.send(.@"repository.create.open", {});
    // Six licenses, each offered by its name.
    const offered = [_][]const u8{
        "None",                       "MIT License",        "ISC License",
        "BSD 2-Clause License",       "Apache License 2.0", "GNU General Public License v3.0",
        "Mozilla Public License 2.0",
    };
    for (std.enums.values(t.License), offered) |which, name| try expectEqualStrings(name, which.text(.english));
    // The model says whether the license picked names a year, which the year's field asks for, and
    // the form keeps the year while it names none
    // (docs/adr/index.md#0193).
    try expectEqual(false, (try j.topModel(.CreateRepositoryDialog)).licenseNamesYear);
    j.edit(.{ .CreateRepositoryDialog = .{ .license = .mit, .year = "2026" } });
    try expectEqual(true, (try j.topModel(.CreateRepositoryDialog)).licenseNamesYear);
    for ([_]t.License{ .apache2, .gpl3, .mpl2 }) |which| {
        j.edit(.{ .CreateRepositoryDialog = .{ .name = "notes", .path = "/r", .license = which } });
        const form = try j.form(.CreateRepositoryDialog);
        try expectEqual(null, form.errors.license);
        try expect(try j.can(.@"dialog.submit"));
        try expectEqual(false, (try j.topModel(.CreateRepositoryDialog)).licenseNamesYear);
        try expectEqualStrings("2026", form.fields.year.?);
    }
    j.send(.@"dialog.submit", {});
    try j.answer(.@"Op.CreateRepository", .{ .@"Git.Init" = .{ .path = "/r/notes" } });
    const license = try j.step(.@"Op.CreateRepository", .@"File.Write");
    try expectEqualStrings("LICENSE", license.path);
    try expect(std.mem.startsWith(u8, license.text, "Mozilla Public License Version 2.0\n"));
    try expect(std.mem.find(u8, license.text, "Ada") == null); // it names no one
}

test "New Repository in the dialog that adds one takes that dialog's place" {
    const j = try Journey.start(.{ .given = .{ .can = .full, .home = "/Users/ada", .started = journey.started } });
    defer j.destroy();
    j.send(.@"repository.addLocal.open", {});
    try j.expectStack(&.{ .ChangesView, .AddLocalRepositoryDialog });
    j.send(.@"repository.create.open", {});
    try j.expectStack(&.{ .ChangesView, .CreateRepositoryDialog });
    // Cancel leaves no dialog of the two behind.
    j.send(.@"dialog.cancel", {});
    try j.expectStack(&.{.ChangesView});
    // Without a path, the dialog that creates one starts as File › New Repository… starts it.
    j.send(.@"repository.addLocal.open", {});
    j.send(.@"repository.create.open", {});
    const form = try j.form(.CreateRepositoryDialog);
    try expectEqualStrings("", form.fields.name.?);
    try expectEqualStrings("/Users/ada/Documents/GitDesk", form.fields.path.?);
}

test "New Repository in the dialog that adds one is given the path, as name and folder" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repository.addLocal.open", {});
    j.edit(.{ .AddLocalRepositoryDialog = .{ .path = " /Users/ada/notes/ " } });
    j.send(.@"repository.create.open", {});
    try j.expectStack(&.{ .ChangesView, .CreateRepositoryDialog });
    const form = try j.form(.CreateRepositoryDialog);
    try expectEqualStrings("notes", form.fields.name.?);
    try expectEqualStrings("/Users/ada", form.fields.path.?);
    try expectEqualStrings("The repository will be created at /Users/ada/notes", form.hints.path.?);
    try expect(try j.can(.@"dialog.submit"));
    // Given once: the dialog opened again by the menu starts empty.
    j.send(.@"dialog.cancel", {});
    j.send(.@"repository.create.open", {});
    try expectEqualStrings("", (try j.form(.CreateRepositoryDialog)).fields.name.?);
}

test "a repository can't be created where GitDesk already has one" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repository.create.open", {});
    j.edit(.{ .CreateRepositoryDialog = .{ .name = "demo", .path = "/r" } });
    const form = try j.form(.CreateRepositoryDialog);
    try expectEqualStrings("/r/demo already holds a repository", form.errors.name.?);
    try expect(!try j.can(.@"dialog.submit"));
}

test "the dialog that creates a repository offers to open the one GitDesk knows in its folder" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repository.create.open", {});
    // Offered while the folder holds the repository, and not before or after.
    try expect(!try j.can(.@"repository.openKnown"));
    j.edit(.{ .CreateRepositoryDialog = .{ .name = "dem", .path = "/r" } });
    try expect(!try j.can(.@"repository.openKnown"));
    j.edit(.{ .CreateRepositoryDialog = .{ .name = " demo ", .path = "/r/" } });
    try expect(try j.can(.@"repository.openKnown"));
    try expect(!try j.can(.@"dialog.submit"));
    // It opens the folder named, as Add opens a repository GitDesk knows: here, in this window.
    j.send(.@"repository.openKnown", {});
    try expectEqualStrings(demo, (try j.step(.@"Op.AddLocalRepository", .@"Git.TopLevel")).path);
    try j.answer(.@"Op.AddLocalRepository", .{ .@"Git.TopLevel" = .{ .path = demo } });
    try j.answer(.@"Op.AddLocalRepository", .{ .@"Git.Status" = j.status(.{}) });
    // The window opens it again, as one picked from the list, with its status read.
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(.{}) });
    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings(demo, j.app.current.get().?);
    try expectEqual(null, j.app.forms.get(.CreateRepositoryDialog));
}

test "Add, for a repository GitDesk knows, says that it opens it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repository.addLocal.open", {});
    try expectEqualStrings("Add Repository", (try j.topModel(.AddLocalRepositoryDialog)).primary);
    j.edit(.{ .AddLocalRepositoryDialog = .{ .path = " /r/demo/ " } });
    try expectEqualStrings("Open Repository", (try j.topModel(.AddLocalRepositoryDialog)).primary);
    try expectEqualStrings("GitDesk has this repository already", (try j.form(.AddLocalRepositoryDialog)).hints.path.?);
    j.edit(.{ .AddLocalRepositoryDialog = .{ .path = "/r/other" } });
    try expectEqualStrings("Add Repository", (try j.topModel(.AddLocalRepositoryDialog)).primary);
    try expectEqual(null, (try j.form(.AddLocalRepositoryDialog)).hints.path);
}

test "removing the last repository leads to the blank slate" {
    const j = try Journey.start(.{ .settings = .{ .prompts = .{ .removingRepositories = false } } });
    defer j.destroy();
    j.send(.@"repository.remove.open", {});
    const request = try j.request(.@"Op.RemoveRepository");
    try expectEqualStrings(demo, request.subject.?.repository.?);
    const forget = try j.step(.@"Op.RemoveRepository", .@"State.Forget");
    try expectEqualStrings(demo, forget.repository);
    try j.answer(.@"Op.RemoveRepository", .{ .@"State.Forget" = {} });
    try j.expectSteps(&.{.@"State.Forget"}); // no status: no repository is current
    try j.expectView(.NoRepositoriesView);
    try expectEqual(null, j.app.current.get());
    try expectEqual(null, j.app.status.get());
}

test "removing the repository of a window leaves it with none, and the other window as it is" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const first = j.window.?;
    // A new window, of none, where the repository is added.
    j.send(.@"window.new", {});
    const second = j.window.?;
    try expect(second != first);
    j.send(.@"repository.addLocal.open", {});
    j.edit(.{ .AddLocalRepositoryDialog = .{ .path = " /r/other/src " } });
    j.send(.@"dialog.submit", {});
    // git says where the top of the working tree around the folder is.
    try expectEqualStrings("/r/other/src", (try j.step(.@"Op.AddLocalRepository", .@"Git.TopLevel")).path);
    try j.answer(.@"Op.AddLocalRepository", .{ .@"Git.TopLevel" = .{ .path = "/r/other" } });
    try expectEqualStrings("/r/other", (try j.step(.@"Op.AddLocalRepository", .@"Git.Status")).worktree);
    const other = j.status(.{ .repository = "/r/other", .changes = &.{} });
    try j.answer(.@"Op.AddLocalRepository", .{ .@"Git.Status" = other });
    try expectEqualStrings("/r/other", (try j.step(.@"Op.AddLocalRepository", .@"State.Open")).repository);
    try j.answer(.@"Op.AddLocalRepository", .{ .@"State.Open" = {} });
    // It opens in the window it was added in, with the status read, and its issues are read
    // (docs/adr/0239-a-window-takes-the-params-a-call-found.md).
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    try expectEqual(2, j.windows().len);
    try expectEqual(second, j.window.?);
    try expectEqualStrings("/r/other", j.app.current.get().?);
    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings(demo, j.core.ofId(first).current.get().?);

    j.asked.clearRetainingCapacity();
    j.send(.@"repository.remove.open", {});
    try j.expectStack(&.{ .ChangesView, .RemoveRepositoryDialog }); // Settings › Prompts asks first
    // The shell moves the folder to the trash first; a folder it can't move keeps the repository
    // (docs/adr/index.md#0122).
    j.send(.@"repository.remove.submit", .{ .moveToTrash = true });
    try expectEqualStrings("/r/other", (try j.step(.@"Op.RemoveRepository", .@"Folder.Trash")).path);
    try j.fail(.@"Op.RemoveRepository", .{ .name = .@"Shell.Refused", .cause = "The folder is in use." });
    const refused = (try j.shown()).@"error".?;
    const why = "Couldn't remove the folder /r/other: the system didn't do it. The folder is in use.";
    try expectEqualStrings(why, refused.cause);
    try j.expectSteps(&.{.@"Folder.Trash"}); // nothing is forgotten, and no status is read
    try expectEqual(2, j.app.repositoryList().len);
    j.send(.@"dialog.submit", {});
    try j.expectStack(&.{ .ChangesView, .RemoveRepositoryDialog });
    j.send(.@"repository.remove.submit", .{ .moveToTrash = true });
    try j.answer(.@"Op.RemoveRepository", .{ .@"Folder.Trash" = {} });
    // The saved state forgets it, and no status is read: the window shows none.
    const forget = try j.step(.@"Op.RemoveRepository", .@"State.Forget");
    try expectEqualStrings("/r/other", forget.repository);
    try expectEqualStrings("/r/other", j.app.current.get().?); // until the saved state forgot it
    try j.answer(.@"Op.RemoveRepository", .{ .@"State.Forget" = {} });
    try j.expectStack(&.{.NoRepositoriesView});
    try expectEqual(null, j.app.current.get());
    try expectEqual(1, j.app.repositoryList().len);
    try expectEqualStrings(demo, j.core.ofId(first).current.get().?);
    try expectEqual(0, j.unresolved());
}

test "a removal of the repository of a window saves its window with none" {
    const j = try Journey.begin();
    defer j.destroy();
    var saved = Journey.saved(.{});
    saved.repositories = &.{ demo, "/r/gone" };
    try j.loadSaved(saved);
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });

    j.asked.clearRetainingCapacity();
    j.send(.@"repository.remove.open", {});
    // A choice that doesn't say to move the folder to the trash leaves it where it is.
    j.send(.@"repository.remove.submit", .{});
    try expect(!(try j.params(.@"Op.RemoveRepository")).moveToTrash);
    const none = try j.step(.@"Op.RemoveRepository", .@"State.Forget");
    try expectEqualStrings(demo, none.repository);
    try j.answer(.@"Op.RemoveRepository", .{ .@"State.Forget" = {} });
    try j.expectSteps(&.{.@"State.Forget"});
    try expectEqual(0, j.unresolved());
    try expectEqual(null, j.app.current.get());
    try expectEqual(1, j.app.repositoryList().len);
    // The blank slate shows while none is open, and offers the list of the one kept
    // (docs/adr/index.md#0191).
    try j.expectStack(&.{.NoRepositoriesView});
    try expect(!j.state().app.repositoryOpen and j.state().app.hasRepositories);
    try expect(try j.can(.@"repositoryList.open"));
    try expect(!try j.can(.@"repositoryList.toggle")); // the blank slate is no global view
}

/// The global actions that act on the repository open.
const of_the_repository_open = [_]journey.M.Action{
    .@"app.activated",            .@"repository.settings.open",  .@"repository.alias.edit",
    .@"repository.alias.remove",  .@"area.select",               .@"branch.compare",
    .@"remoteMenu.toggle",        .@"remote.primary",            .@"remote.fetch",
    .@"remote.pull",              .@"remote.push",               .@"remote.forcePush",
    .@"branch.new.open",          .@"branch.rename.open",        .@"branch.delete.open",
    .@"branch.merge.open",        .@"branch.squashMerge.open",   .@"branch.rebase.open",
    .@"branch.updateFromDefault", .@"changes.discardAll",        .@"changes.stashAll",
    .@"worktree.new.open",        .@"conflicts.view",            .@"repository.openInEditor",
    .@"repository.showInFinder",  .@"repository.openInTerminal", .@"repository.openWith",
    .@"repository.copyName",      .@"repository.copyPath",       .@"branch.copyName",
    .@"diff.copy",                .@"repository.remove.open",    .@"changes.stashChecked",
};

/// The global actions offered whether a repository is open or not: the app's own, the list and the
/// help.
const of_the_app = [_]journey.M.Action{
    .@"app.settings.open",          .@"app.about.open",        .@"app.quit",
    .@"repository.create.open",     .@"repository.clone.open", .@"repository.addLocal.open",
    .@"repositoryList.toggle",      .@"repositoryList.open",   .@"help.open",
    .@"app.keyboardShortcuts.open", .@"app.log.open",
};

test "a start whose saved window doesn't open shows the blank slate" {
    const j = try Journey.begin();
    defer j.destroy();
    var saved = Journey.savedMissing();
    saved.repositories = &.{ "/r/gone", "/r/lost" };
    try j.startMissing(saved);
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{.MissingRepositoryView});
    // Both stay in the saved state, and in the list the window offers: one whose folder is back
    // opens at the next start.
    try expectEqual(2, j.app.repositoryList().len);
    try expect(try j.can(.@"repositoryList.open"));
}

/// The repository at `path` is picked from the list open, and its status fails as one whose folder
/// is gone: the dialog that asks whether to remove it is on top
/// (docs/adr/index.md#0223).
fn pickGone(j: *Journey, path: []const u8) !void {
    j.send(.@"repository.select", .{ .repository = path });
    try expectEqualStrings(path, (try j.step(.@"Op.SwitchRepository", .@"Git.Status")).worktree);
    try j.fail(.@"Op.SwitchRepository", .{ .name = .@"Repository.Missing", .cause = "it doesn't exist" });
    try j.expectView(.RemoveMissingRepositoryDialog);
    // The route is quiet: the dialog says what failed, and the event carries no error (ADR 0208).
    try expectEqual(null, (try j.shown()).@"error");
    const asked = (try j.modelOf(.RemoveMissingRepositoryDialog)).confirmation;
    try expectEqualStrings("Repository Not Found", asked.title);
    const message = try std.fmt.allocPrint(j.arena.allocator(), "{s} can't be opened: its folder {s} is not " ++
        "there any more, or holds no repository. Do you want to remove it from GitDesk?", .{
        std.fs.path.basename(path), path,
    });
    try expectEqualStrings(message, asked.message);
    try expectEqualStrings("Remove", asked.primary);
    try expect(try j.can(.@"dialog.submit") and try j.can(.@"dialog.cancel"));
}

test "the blank slate opens the list, where a repository whose folder is gone asks to be removed" {
    const j = try Journey.begin();
    defer j.destroy();
    var saved = Journey.saved(.{});
    saved.repositories = &.{"/r/gone"};
    saved.windows = &.{};
    try j.loadSaved(saved);
    try j.expectStack(&.{.NoRepositoriesView});

    j.send(.@"repositoryList.open", {});
    try j.expectStack(&.{ .NoRepositoriesView, .RepositoryListFoldout });
    const list = try j.modelOf(.RepositoryListFoldout);
    try expectEqual(null, list.current);
    try expectEqualStrings("/r/gone", list.sections[0].repositories[0].path);
    // The list is global: over the blank slate, it offers the menu bar's actions but those that act
    // on the repository open.
    for (of_the_repository_open) |action| if (try j.can(action)) {
        std.debug.print("offered over the blank slate: {t}\n", .{action});
        return error.TestUnexpectedResult;
    };
    for (of_the_app) |action| if (!try j.can(action)) {
        std.debug.print("not offered over the blank slate: {t}\n", .{action});
        return error.TestUnexpectedResult;
    };

    // Picked, it fails to open, and asks; Remove forgets it, with nothing to move to the trash.
    try pickGone(j, "/r/gone");
    try expect(!try j.can(.@"repository.copyPath") and !try j.can(.@"area.select"));
    j.send(.@"dialog.submit", {});
    const removing = try j.params(.@"Op.RemoveRepository");
    try expect(!removing.moveToTrash);
    const forget = try j.step(.@"Op.RemoveRepository", .@"State.Forget");
    try expectEqualStrings("/r/gone", forget.repository);
    try j.answer(.@"Op.RemoveRepository", .{ .@"State.Forget" = {} });
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{.NoRepositoriesView});
    try expectEqual(0, j.app.repositoryList().len);
    try expect(!try j.can(.@"repositoryList.open"));
}

test "a repository whose folder is gone is kept by Cancel, and the one open stays" {
    const j = try Journey.begin();
    defer j.destroy();
    var saved = Journey.saved(.{});
    saved.repositories = &.{ demo, "/r/gone" };
    try j.loadSaved(saved);
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(.{ .ahead = 2 }) });
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    try j.expectStack(&.{.ChangesView});
    j.send(.@"repositoryList.toggle", {});
    try pickGone(j, "/r/gone");
    j.send(.@"dialog.cancel", {});
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings(demo, j.app.current.get().?);
    try expectEqual(.ahead, j.state().repo.remoteStatus);
    try expectEqual(2, j.app.repositoryList().len);
    try expect(j.listed("/r/gone"));
}

test "with a repository open, the global actions that act on it are offered" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try expect(j.state().app.repositoryOpen);
    j.send(.@"repositoryList.toggle", {});
    for ([_]journey.M.Action{
        .@"app.activated",           .@"repository.settings.open", .@"repository.alias.edit", .@"area.select",
        .@"remote.primary",          .@"branch.new.open",          .@"changes.discardAll",    .@"repository.copyName",
        .@"repository.openInEditor",
    }) |action| if (!try j.can(action)) {
        std.debug.print("not offered with a repository open: {t}\n", .{action});
        return error.TestUnexpectedResult;
    };
}

test "removing a repository whose folder is gone leaves the current one" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repositoryList.toggle", {});
    try pickGone(j, "/r/gone");
    j.send(.@"dialog.submit", {});
    const forget = try j.step(.@"Op.RemoveRepository", .@"State.Forget");
    try expectEqualStrings("/r/gone", forget.repository);
    try j.finishWith(.@"Op.RemoveRepository", j.status(.{ .ahead = 3 }));
    try expectEqualStrings(demo, j.app.current.get().?);
    try expectEqual(.ahead, j.state().repo.remoteStatus);
}

test "the dialogs that make, add, clone and remove a repository read the status of the one open on activation" {
    for ([_]journey.M.View{
        .CreateRepositoryDialog,
        .AddLocalRepositoryDialog,
        .CloneRepositoryDialog,
        .RemoveMissingRepositoryDialog,
    }) |dialog| {
        const j = try Journey.start(.{});
        defer j.destroy();
        switch (dialog) {
            .CreateRepositoryDialog => j.send(.@"repository.create.open", {}),
            .AddLocalRepositoryDialog => j.send(.@"repository.addLocal.open", {}),
            .CloneRepositoryDialog => j.send(.@"repository.clone.open", {}),
            .RemoveMissingRepositoryDialog => {
                j.send(.@"repositoryList.toggle", {});
                try pickGone(j, "/r/gone");
            },
            else => unreachable,
        }
        try j.expectStack(&.{ .ChangesView, dialog });
        try expect(try j.can(.@"app.activated"));
        j.send(.@"app.activated", {});
        const request = try j.request(.@"Op.RefreshStatus");
        try expectEqualStrings(demo, request.subject.?.repository.?);
        try j.expectStack(&.{ .ChangesView, dialog });
    }
}

test "over the blank slate, the dialog that makes a repository reads no status on activation" {
    const j = try Journey.start(.{ .blank = true });
    defer j.destroy();
    try j.expectStack(&.{.NoRepositoriesView});
    j.send(.@"repository.create.open", {});
    try j.expectStack(&.{ .NoRepositoriesView, .CreateRepositoryDialog });
    try expect(!try j.can(.@"app.activated"));
}

test "the menus of the commit's options, of its templates and of the merge's strategy leave with the repository" {
    for ([_]journey.M.View{ .CommitOptionsMenu, .CommitTemplatesMenu, .MergeStrategyMenu }) |menu| {
        const j = try Journey.start(.{ .settings = .{ .prompts = .{ .removingRepositories = false } } });
        defer j.destroy();
        const base: journey.M.View = switch (menu) {
            .CommitOptionsMenu => base: {
                j.send(.@"commitOptions.open", {});
                break :base .ChangesView;
            },
            .CommitTemplatesMenu => base: {
                j.send(.@"commitTemplates.open", {});
                break :base .ChangesView;
            },
            .MergeStrategyMenu => base: {
                const two = j.status(.{ .branches = &.{ "main", "feature-x" }, .changes = &.{} });
                j.notify(.{ .status = two });
                j.send(.@"area.select", .{ .area = .history });
                j.send(.@"compare.branch.select", .{ .branch = "feature-x" });
                try j.finishRead(.@"Op.LoadCompare", .{ .@"Git.Compare" = .{ .ahead = &.{}, .behind = &.{} } }, two);
                j.send(.@"mergeStrategyMenu.open", {});
                break :base .HistoryView;
            },
            else => unreachable,
        };
        try j.expectStack(&.{ base, menu });
        // The menu bar's Remove Repository, which asks nothing, forgets the repository under it.
        j.send(.@"repository.remove.open", {});
        try j.answer(.@"Op.RemoveRepository", .{ .@"State.Forget" = {} });
        try j.expectStack(&.{.NoRepositoriesView});
        try expectEqual(null, j.app.current.get());
    }
}

test "a report of the forgetting of a repository that comes once the removal went on is refused as stale" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repositoryList.toggle", {});
    try pickGone(j, "/r/gone");
    j.send(.@"dialog.submit", {});
    const id = try j.idOf(.@"Op.RemoveRepository");
    _ = try j.step(.@"Op.RemoveRepository", .@"State.Forget");
    const forgetting = j.stepOf(id);
    try j.answer(.@"Op.RemoveRepository", .{ .@"State.Forget" = {} });
    // The removal reads the status of the current repository after it; a second report of the
    // forgetting comes late, as an executor's may, and changes nothing.
    _ = try j.step(.@"Op.RemoveRepository", .@"Git.Status");
    j.resolveAt(id, forgetting, .{ .result = .{ .@"State.Forget" = {} } });
    try j.expectRejected(.stale);
    j.resolveAt(id, forgetting, .{ .failure = .{ .name = .@"Git.Failed", .cause = "late" } });
    try j.expectRejected(.stale);
    try j.answer(.@"Op.RemoveRepository", .{ .@"Git.Status" = j.status(.{ .ahead = 3 }) });
    try expectEqual(null, (try j.shown()).@"error");
    try expectEqual(0, j.unresolved());
    try expectEqualStrings(demo, j.app.current.get().?);
    try expect(!j.listed("/r/gone"));
    try expectEqual(.ahead, j.state().repo.remoteStatus);
}
