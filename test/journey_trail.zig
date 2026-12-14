//! Journeys: the trail of the places a window showed, the areas, the History of a branch not
//! checked out, and the commit, file's history, file, issue and author selected, which Back and
//! Forward go along (src/app/trail.zig): back to the Changes and forward again, each place selected
//! again, a new move that cuts the places ahead, a run of arrow keys that adds one place, a commit
//! gone that shows the History alone, a branch deleted and an area hidden passed over, and Back
//! withheld at the trail's start and of another repository opened.

const std = @import("std");
const uim = @import("uim");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const M = journey.M;
const t = journey.t;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

/// The tree of HEAD, which the area Files and the files of HEAD read.
const tree: t.FileTree = .{
    .rev = "HEAD",
    .commit = "b2",
    .entries = &.{ .{ .path = "app.js" }, .{ .path = "notes.md" } },
};

const ada: t.Author = .{ .name = "Ada Lovelace", .email = "ada@example.com", .time = 1794839400 };

/// The milestone 1.0, which holds the first issue.
const milestone_id = "99999999-0000-0000-0000-000000000000";
const first_id = "11111111-0000-0000-0000-000000000000";
const second_id = "22222222-0000-0000-0000-000000000000";

/// Two issues, the first of the milestone 1.0.
const issues: t.Issues = .{
    .issues = &.{
        .{
            .id = first_id,
            .shortId = "1111111",
            .title = "The trail",
            .state = .open,
            .author = ada,
            .milestone = milestone_id,
        },
        .{ .id = second_id, .shortId = "2222222", .title = "Back and Forward", .state = .open, .author = ada },
    },
    .milestones = &.{.{ .id = milestone_id, .name = "1.0", .status = .open, .done = 0, .total = 1 }},
};

/// The authors of every branch, as `Git.Authors` reads them.
const authors: t.Authors = .{ .authors = &.{
    .{ .name = "Ada Lovelace", .email = "ada@example.com", .commits = 2 },
    .{ .name = "Grace Hopper", .email = "grace@example.com", .commits = 1 },
} };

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
        const op = call.request.call.op;
        const result: M.Result = switch (call.request.waitsFor().?) {
            .@"Git.Files" => .{ .@"Git.Files" = .{
                .rev = (try j.step(op, .@"Git.Files")).rev,
                .commit = tree.commit,
                .entries = tree.entries,
            } },
            .@"Git.FileContent" => content: {
                const asked = try j.step(op, .@"Git.FileContent");
                break :content .{ .@"Git.FileContent" = .{ .rev = asked.rev, .path = asked.path } };
            },
            .@"Git.Blame" => blame: {
                const asked = try j.step(op, .@"Git.Blame");
                break :blame .{ .@"Git.Blame" = .{ .rev = asked.rev, .path = asked.path } };
            },
            .@"Git.Reflog" => .{ .@"Git.Reflog" = reflog },
            .@"Git.Refs" => .{ .@"Git.Refs" = .{} },
            .@"Git.Issues" => .{ .@"Git.Issues" = issues },
            .@"Git.IssueCommits" => .{ .@"Git.IssueCommits" = .{} },
            .@"Git.Authors" => .{ .@"Git.Authors" = authors },
            .@"Git.AuthorWeeks" => .{ .@"Git.AuthorWeeks" = .{} },
            .@"Git.StashEntryFiles" => .{ .@"Git.StashEntryFiles" = .{
                .sha = j.status(over).stashes[0].sha,
                .files = journey.app_js_modified,
            } },
            .@"Git.Log" => .{ .@"Git.Log" = .{ .commits = &.{}, .total = 0 } },
            .@"Git.Diff" => .{ .@"Git.Diff" = .{} },
            // The status as it is, newer than the one before.
            .@"Git.Status" => status: {
                var now = uim.typed.clone(j.arena.allocator(), j.app.st());
                j.version += 1;
                now.version = j.version;
                break :status .{ .@"Git.Status" = now };
            },
            else => |effect| {
                std.debug.print("{t} waits for {t}\n", .{ call.request.call.op, effect });
                return error.TestUnexpectedStep;
            },
        };
        j.resolve(call.request.call.id, .{ .result = result });
    }
}

/// A window on the Changes of the repository `over` holds, which keeps `issues`.
fn begin() !*Journey {
    return beginWith(over);
}

/// The same, of the repository `of` holds.
fn beginWith(of: journey.Over) !*Journey {
    const j = try Journey.start(.{ .issues = issues });
    j.notify(.{ .status = j.status(of) });
    try j.expectStack(&.{.ChangesView});
    return j;
}

/// The commit `sha` alone is selected in the history shown, as a click or an arrow key selects it.
fn selectCommit(j: *Journey, sha: []const u8) !void {
    j.send(.@"commit.select", .{ .shas = &.{sha} });
    try settle(j);
}

/// What the area `view` shows selected: the commit alone, the file, the author's address or the
/// issue; null where it shows none.
fn selectedIn(j: *Journey, view: M.View) ?[]const u8 {
    const app = j.app;
    return switch (view) {
        .HistoryView => if (app.selection.commits.get()) |shas| if (shas.len == 1) shas[0] else null else null,
        .FilesView => app.files.selected.get(),
        .AuthorsView => app.authors.selected.get(),
        .IssuesView => app.issues_area.selected.get(),
        else => null,
    };
}

/// A place Back or Forward goes to: the view that shows it, and what it shows selected.
const Place = struct { view: M.View, selected: ?[]const u8 = null };

/// Back, or Forward, to each of `places` in turn, which shows what it had selected.
fn goEach(j: *Journey, comptime action: M.Action, places: []const Place) !void {
    for (places) |place| {
        try go(j, action, place.view);
        const selected = selectedIn(j, place.view);
        if (place.selected) |expected| try expectEqualStrings(expected, selected orelse return error.TestNoneSelected);
    }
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
        .RefsView,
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

test "Back and Forward reach the area Refs, and pass over it once View hides it" {
    const j = try Journey.start(.{ .issues = issues, .settings = .{ .showRefs = true } });
    defer j.destroy();
    j.notify(.{ .status = j.status(over) });
    try show(j, .refs);
    try j.expectStack(&.{.RefsView});
    try expectEqualStrings("Back to Changes", (try chrome(j)).back);
    try show(j, .history);
    try expectEqualStrings("Back to Refs", (try chrome(j)).back);

    // Back to the Refs, their refs read again, and on to the Changes; then Forward again.
    try go(j, .@"window.back", .RefsView);
    try expectEqualStrings("Forward to History", (try chrome(j)).forward);
    try go(j, .@"window.back", .ChangesView);
    try expectEqualStrings("Forward to Refs", (try chrome(j)).forward);
    try go(j, .@"window.forward", .RefsView);
    try go(j, .@"window.forward", .HistoryView);

    // View hides the Refs: Back and Forward pass over them.
    j.send(.@"sidebar.refs.toggle", {});
    try j.finishEmpty(.@"Op.SaveSettings");
    try expectEqualStrings("Back to Changes", (try chrome(j)).back);
    try go(j, .@"window.back", .ChangesView);
    try expectEqualStrings("Forward to History", (try chrome(j)).forward);
}

test "back from an issue selected to an author's page, a file of the area Files and a commit selected, and forward" {
    const j = try begin();
    defer j.destroy();
    // A commit, a file, an author and an issue of the milestone 1.0, each selected in its area,
    // which takes the place of the area alone.
    try show(j, .history);
    try selectCommit(j, "a1");
    try show(j, .files);
    j.send(.@"files.file.select", .{ .path = "notes.md" });
    try settle(j);
    try show(j, .authors);
    j.send(.@"author.select", .{ .authorId = 0 });
    try settle(j);
    j.send(.@"milestone.select", .{ .milestone = milestone_id });
    try settle(j);
    j.send(.@"issue.select", .{ .issue = first_id });
    try settle(j);
    // Then another of each: an area shown again is a place with what it shows selected.
    try show(j, .history);
    try selectCommit(j, "b2");
    try show(j, .files);
    j.send(.@"files.file.select", .{ .path = "app.js" });
    try settle(j);
    try show(j, .authors);
    j.send(.@"author.select", .{ .authorId = 1 });
    try settle(j);
    try show(j, .issues);
    j.send(.@"issue.select", .{ .issue = second_id });
    try settle(j);
    try expectEqual(null, j.app.issues_area.milestone.get());
    try expectEqualStrings("Back to Issues", (try chrome(j)).back);

    // Back along each place, each selected again, to the Changes.
    try goEach(j, .@"window.back", &.{
        .{ .view = .IssuesView, .selected = first_id },
        .{ .view = .AuthorsView, .selected = "grace@example.com" },
        .{ .view = .AuthorsView, .selected = "ada@example.com" },
        .{ .view = .FilesView, .selected = "app.js" },
        .{ .view = .FilesView, .selected = "notes.md" },
        .{ .view = .HistoryView, .selected = "b2" },
        .{ .view = .IssuesView, .selected = first_id },
    });
    // The issue of the milestone 1.0 shows with its milestone's issues alone.
    try expectEqualStrings(milestone_id, j.app.issues_area.milestone.get().?);
    try goEach(j, .@"window.back", &.{
        .{ .view = .AuthorsView, .selected = "ada@example.com" },
        .{ .view = .FilesView, .selected = "notes.md" },
        .{ .view = .HistoryView, .selected = "a1" },
        .{ .view = .ChangesView },
    });
    try expect(!try j.can(.@"window.back"));

    // Forward again, to the issue selected last: the moves added no place.
    try goEach(j, .@"window.forward", &.{
        .{ .view = .HistoryView, .selected = "a1" },
        .{ .view = .FilesView, .selected = "notes.md" },
        .{ .view = .AuthorsView, .selected = "ada@example.com" },
        .{ .view = .IssuesView, .selected = first_id },
        .{ .view = .HistoryView, .selected = "b2" },
        .{ .view = .FilesView, .selected = "notes.md" },
        .{ .view = .FilesView, .selected = "app.js" },
        .{ .view = .AuthorsView, .selected = "ada@example.com" },
        .{ .view = .AuthorsView, .selected = "grace@example.com" },
        .{ .view = .IssuesView, .selected = first_id },
        .{ .view = .IssuesView, .selected = second_id },
    });
    try expectEqual(null, j.app.issues_area.milestone.get());
    try expect(!try j.can(.@"window.forward"));
}

test "a run of arrow keys in the history adds one place, and a selection after Back adds one" {
    const commits: []const t.CommitInfo = &.{
        .{ .sha = "c3", .summary = "Add notes.md", .pushed = true, .tags = &.{} },
        .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{} },
        .{ .sha = "a1", .summary = "Initial commit", .pushed = true, .tags = &.{} },
    };
    const j = try beginWith(.{ .stashes = over.stashes, .commits = commits, .totalCommits = 3 });
    defer j.destroy();
    try show(j, .history);
    for ([_][]const u8{ "c3", "b2", "a1" }) |sha| try selectCommit(j, sha);
    try show(j, .changes);
    // The Changes, the commit selected last, the Changes.
    try expectEqual(3, j.app.trail.places.items.len);
    try goEach(j, .@"window.back", &.{.{ .view = .HistoryView, .selected = "a1" }});

    // A selection after Back is a place of its own, after the one the window stands at.
    try selectCommit(j, "c3");
    try selectCommit(j, "b2");
    try expect(!try j.can(.@"window.forward"));
    try goEach(j, .@"window.back", &.{
        .{ .view = .HistoryView, .selected = "a1" },
        .{ .view = .ChangesView },
    });
    try expect(!try j.can(.@"window.back"));
    try goEach(j, .@"window.forward", &.{
        .{ .view = .HistoryView, .selected = "a1" },
        .{ .view = .HistoryView, .selected = "b2" },
    });
}

test "Back to a commit HEAD's history holds no more shows the History alone" {
    const j = try begin();
    defer j.destroy();
    try show(j, .history);
    try selectCommit(j, "a1");
    try show(j, .changes);
    try expectEqual(.commit, j.state().window.trail.back);

    // HEAD moved outside GitDesk: its history holds another commit alone.
    const moved: []const t.CommitInfo = &.{.{ .sha = "d4", .summary = "Start again", .pushed = true, .tags = &.{} }};
    j.notify(.{ .status = j.status(.{ .stashes = over.stashes, .commits = moved, .totalCommits = 1 }) });
    try expectEqual(.history, j.state().window.trail.back);
    try expectEqualStrings("Back to History", (try chrome(j)).back);
    j.asked.clearRetainingCapacity();
    try go(j, .@"window.back", .HistoryView);
    // The History is shown, and no commit is read.
    for (j.asked.items) |asked| try expect(asked.effect != .@"Git.Diff" and asked.effect != .@"Git.Log");
    try go(j, .@"window.forward", .ChangesView);
}

test "back and forward between a file's history and the Changes" {
    const j = try begin();
    defer j.destroy();
    j.send(.@"changes.file.contextMenu", .{ .path = "app.js" });
    j.send(.@"file.history", {});
    try settle(j);
    try j.expectStack(&.{.HistoryView});
    try expectEqualStrings("app.js", j.app.fileHistory().?);
    try show(j, .changes);
    try expectEqual(.fileHistory, j.state().window.trail.back);

    try go(j, .@"window.back", .HistoryView);
    try expectEqualStrings("app.js", j.app.fileHistory().?);
    try go(j, .@"window.back", .ChangesView);
    try go(j, .@"window.forward", .HistoryView);
    try expectEqualStrings("app.js", j.app.fileHistory().?);

    // Show All Commits: the History of every file is a place of its own.
    j.send(.@"fileHistory.end", {});
    try settle(j);
    try expectEqual(null, j.app.fileHistory());
    try expectEqual(.fileHistory, j.state().window.trail.back);
    try go(j, .@"window.back", .HistoryView);
    try expectEqualStrings("app.js", j.app.fileHistory().?);
    try go(j, .@"window.forward", .HistoryView);
    try expectEqual(null, j.app.fileHistory());
}
