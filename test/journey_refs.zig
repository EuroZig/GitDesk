//! Journeys: the area Refs, hidden at first and shown by View, every ref of the repository grouped
//! by its namespace with what it points at, a note, a stash and an issue's ref among them, the list
//! narrowed by a search, a branch's, a remote branch's and a tag's row showing the history, a
//! ref's menu copying its name and its SHA, the refs read again after a commit, a tag made and
//! deleted on a branch shown and not checked out, and the area hidden.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const M = journey.M;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

const no_changes = journey.no_changes;

/// Every ref of `demo` as `Git.Refs` reads them: HEAD on `main`, then by full name as git sorts
/// them, an annotated tag, a note, the stash and an issue's ref among them.
const read: t.Refs = .{ .refs = &.{
    .{
        .name = "HEAD",
        .object = "a1a1a1a1",
        .kind = .commit,
        .symref = "refs/heads/main",
        .subject = "Add the parser",
        .committed = 1794839400,
    },
    .{ .name = "refs/heads/feature-x", .object = "b2b2b2b2", .kind = .commit, .subject = "Start x", .committed = 1 },
    .{ .name = "refs/heads/main", .object = "a1a1a1a1", .kind = .commit, .subject = "Add the parser", .committed = 1 },
    .{ .name = "refs/issues/0b3c", .object = "1551e5e5", .kind = .commit, .subject = "Create issue", .committed = 1 },
    .{ .name = "refs/notes/commits", .object = "40e5e5e5", .kind = .commit, .subject = "Notes added", .committed = 1 },
    .{
        .name = "refs/remotes/origin/HEAD",
        .object = "a1a1a1a1",
        .kind = .commit,
        .symref = "refs/remotes/origin/main",
        .subject = "Add the parser",
        .committed = 1,
    },
    .{
        .name = "refs/remotes/origin/main",
        .object = "a1a1a1a1",
        .kind = .commit,
        .subject = "Add the parser",
        .committed = 1,
    },
    .{ .name = "refs/stash", .object = "5ea5e5e5", .kind = .commit, .subject = "On main: Draft", .committed = 1 },
    .{
        .name = "refs/tags/v1",
        .object = "7a97a97a",
        .kind = .tag,
        .peeled = "a1a1a1a1",
        .subject = "Add the parser",
        .committed = 1,
    },
} };

/// A window on the area Refs, shown by View, its refs read.
fn shown() !*Journey {
    const j = try Journey.start(.{ .settings = .{ .showRefs = true } });
    errdefer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = no_changes }) });
    j.send(.@"area.select", .{ .area = .refs });
    try j.expectStack(&.{.RefsView});
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = read });
    try expectEqual(0, j.unresolved());
    return j;
}

/// What each row is: a heading by its namespace, a ref by its full name.
fn labels(a: std.mem.Allocator, of: []const t.RefRow) ![]const []const u8 {
    const out = try a.alloc([]const u8, of.len);
    for (out, of) |*label, row| label.* = row.group orelse row.ref;
    return out;
}

/// Whether the sidebar of the main view on top lists the area Refs, and View checks its item.
fn listed(j: *Journey) !bool {
    const sidebar = (try j.chrome()).sidebar;
    const row = journey.listsArea(sidebar, .refs);
    try expectEqual(row, try journey.showsSection(sidebar, .refs));
    return row;
}

/// View › Show Refs in Sidebar is chosen, and the settings are saved with it.
fn showRefs(j: *Journey, shown_after: bool) !void {
    j.send(.@"sidebar.refs.toggle", {});
    try expectEqual(shown_after, j.state().settings.showRefs);
    const saved = (try j.params(.@"Op.SaveSettings")).settings.?;
    try expectEqual(shown_after, saved.showRefs);
    try expect(saved.showIssues and saved.showMilestones and saved.showReflog);
    try j.finishEmpty(.@"Op.SaveSettings");
    try expectEqual(shown_after, try listed(j));
}

test "the area Refs is hidden at first, and View shows it after Authors, its refs read" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = no_changes }) });
    try expectEqualStrings("Refs", t.Area.refs.text(.english));
    try expectEqualStrings("Show Refs in Sidebar", t.SidebarSection.refs.text(.english));
    try expect(!j.state().settings.showRefs);
    try expect(!try listed(j));
    // Hidden, the area is no area: the changes stay.
    j.send(.@"area.select", .{ .area = .refs });
    try j.expectStack(&.{.ChangesView});
    try expectEqual(0, j.unresolved());

    try showRefs(j, true);
    const areas = (try j.chrome()).sidebar.areas;
    try expectEqual(t.Area.refs, areas[areas.len - 1].area);
    try expectEqual(t.Area.authors, areas[areas.len - 2].area);
    j.send(.@"area.select", .{ .area = .refs });
    try j.expectStack(&.{.RefsView});
    try expectEqualStrings("Loading\u{2026}", (try j.modelOf(.RefsView)).count);
    try expectEqual(null, (try j.modelOf(.RefsView)).rows);
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = read });
    try expectEqual(0, j.unresolved());
    const model = try j.modelOf(.RefsView);
    try expectEqualStrings("9 refs", model.count);
    try expect(journey.selectsArea(model.chrome.sidebar, .refs));
}

test "every ref is listed under its namespace, a note, a stash and an issue's ref with what they point at" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const j = try shown();
    defer j.destroy();
    const listed_rows = try j.listRows(a, .refs);
    try expectEqual(listed_rows.len, (try j.modelOf(.RefsView)).rows.?);
    // HEAD first with no heading, then the branches, those of the remotes and the tags, then the
    // other namespaces as git sorts them, and the refs right under `refs/` last.
    try journey.expectStrings(&.{
        "HEAD",
        "refs/heads/",
        "refs/heads/feature-x",
        "refs/heads/main",
        "refs/remotes/",
        "refs/remotes/origin/HEAD",
        "refs/remotes/origin/main",
        "refs/tags/",
        "refs/tags/v1",
        "refs/issues/",
        "refs/issues/0b3c",
        "refs/notes/",
        "refs/notes/commits",
        "refs/",
        "refs/stash",
    }, try labels(a, listed_rows));
    // Each ref names the row of its heading; HEAD and the headings are at the top.
    const parents = [_]?u32{ null, null, 1, 1, null, 4, 4, null, 7, null, 9, null, 11, null, 13 };
    for (listed_rows, parents) |row, parent| try expectEqual(parent, row.parent);
    // A page of the rows names them by their places among all of them.
    const page = j.slice(a, .refs, 12, 1, null) orelse return error.TestExpectedList;
    try expectEqual(11, page[0].refs.parent);

    const head = listed_rows[0];
    try expectEqualStrings("HEAD", head.name);
    try expectEqualStrings("a1a1a1a", head.sha);
    // A ref's row says the kind of what it points at where that is no commit alone.
    try expectEqualStrings("", head.kind);
    try expectEqualStrings("refs/heads/main", head.target);
    try expectEqualStrings("Add the parser", head.subject);
    try expectEqual(t.RefShows.nothing, head.shows);
    try expectEqualStrings("2 refs", listed_rows[1].count);
    try expectEqualStrings("", listed_rows[1].ref);

    const issue = listed_rows[10];
    try expectEqualStrings("0b3c", issue.name);
    try expectEqualStrings("1551e5e", issue.sha);
    try expectEqualStrings("", issue.kind);
    try expectEqual(t.RefShows.nothing, issue.shows);
    const note = listed_rows[12];
    try expectEqualStrings("commits", note.name);
    try expectEqualStrings("40e5e5e", note.sha);
    try expectEqualStrings("Notes added", note.subject);
    const stash = listed_rows[14];
    try expectEqualStrings("stash", stash.name);
    try expectEqualStrings("On main: Draft", stash.subject);
    try expectEqualStrings("1 ref", listed_rows[13].count);

    // A branch's row shows its history, a remote's branch's too, by its remote, and a tag's its
    // commit, through an annotated tag; a symbolic ref, as a remote's HEAD, shows nothing.
    try expectEqual(t.RefShows.branch, listed_rows[2].shows);
    try expectEqualStrings("feature-x", listed_rows[2].branch);
    try expectEqual(t.RefShows.nothing, listed_rows[5].shows);
    try expectEqualStrings("refs/remotes/origin/main", listed_rows[5].target);
    try expectEqual(t.RefShows.remoteBranch, listed_rows[6].shows);
    try expectEqualStrings("origin", listed_rows[6].remote);
    try expectEqualStrings("main", listed_rows[6].branch);
    const tag = listed_rows[8];
    try expectEqualStrings("v1", tag.name);
    try expectEqualStrings("tag", tag.kind);
    try expectEqual(t.RefShows.commit, tag.shows);
    try expectEqualStrings("a1a1a1a1", tag.commit);
    for (listed_rows, 0..) |row, i| if (i != 8) try expectEqualStrings("", row.kind);
}

test "the search narrows the refs to those whose name or subject holds it, each under its heading" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const j = try shown();
    defer j.destroy();
    j.send(.@"refs.search", .{ .search = "  MAIN " });
    var model = try j.modelOf(.RefsView);
    try expectEqualStrings("MAIN", model.search);
    // HEAD names main in its target alone, which the search doesn't read; the stash's subject
    // names it.
    try expectEqualStrings("3 of 9 refs", model.count);
    try journey.expectStrings(&.{
        "refs/heads/",
        "refs/heads/main",
        "refs/remotes/",
        "refs/remotes/origin/main",
        "refs/",
        "refs/stash",
    }, try labels(a, try j.listRows(a, .refs)));
    try expectEqual(null, model.noMatch);

    j.send(.@"refs.search", .{ .search = "parser" });
    try expectEqualStrings("5 of 9 refs", (try j.modelOf(.RefsView)).count);
    j.send(.@"refs.search", .{ .search = "nothing like it" });
    model = try j.modelOf(.RefsView);
    try expectEqualStrings("0 of 9 refs", model.count);
    try expectEqual(0, model.rows.?);
    try expectEqualStrings("No refs match \u{201c}nothing like it\u{201d}", model.noMatch.?);
    j.send(.@"refs.search", .{ .search = " " });
    model = try j.modelOf(.RefsView);
    try expectEqualStrings("", model.search);
    try expectEqualStrings("9 refs", model.count);
}

test "a branch's row shows its history, a remote branch's too, and a tag's row its commit" {
    const j = try shown();
    defer j.destroy();
    j.send(.@"branch.show", .{ .branch = "feature-x" });
    try expectEqualStrings("refs/heads/feature-x", (try j.params(.@"Op.ShowBranch")).from);
    try j.answer(.@"Op.ShowBranch", .{ .@"Git.Log" = .{ .commits = j.status(.{}).commits, .total = 2 } });
    try j.expectStack(&.{.HistoryView});

    j.send(.@"area.select", .{ .area = .refs });
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = read });
    j.send(.@"remoteBranch.show", .{ .remote = "origin", .branch = "main" });
    try expectEqualStrings(
        "refs/remotes/origin/main",
        (try j.params(.@"Op.ShowBranch")).from,
    );
    try j.answer(.@"Op.ShowBranch", .{ .@"Git.Log" = .{ .commits = j.status(.{}).commits, .total = 2 } });
    try j.expectStack(&.{.HistoryView});

    // The commit of a tag read; one no tag leads to shows nothing, and says nothing.
    j.send(.@"area.select", .{ .area = .refs });
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = read });
    j.send(.@"ref.commit.select", .{ .sha = "b2b2b2b2" });
    try j.expectStack(&.{.RefsView});
    try expectEqual(0, j.unresolved());
    try expectEqual(null, (try j.shown()).@"error");
    j.send(.@"ref.commit.select", .{ .sha = "a1a1a1a1" });
    try expect(j.holds(.@"Op.ShowCommit"));
}

test "the menu of a ref copies its full name and the SHA of what it points at" {
    const j = try shown();
    defer j.destroy();
    j.send(.@"ref.contextMenu", .{ .ref = "refs/tags/v1" });
    try j.expectStack(&.{ .RefsView, .RefContextMenu });
    j.send(.@"ref.copyName", {});
    try expectEqualStrings("refs/tags/v1", try j.copied());
    try j.expectStack(&.{.RefsView});
    j.send(.@"ref.contextMenu", .{ .ref = "refs/tags/v1" });
    j.send(.@"ref.copySha", {});
    // An annotated tag's own object, not its commit's.
    try expectEqualStrings("7a97a97a", try j.copied());

    // HEAD on a branch without a commit points at nothing: its menu copies no SHA.
    var unborn = read;
    unborn.refs = &.{.{ .name = "HEAD", .symref = "refs/heads/main" }};
    j.send(.@"area.select", .{ .area = .refs });
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = unborn });
    j.send(.@"ref.contextMenu", .{ .ref = "HEAD" });
    try j.expectStack(&.{ .RefsView, .RefContextMenu });
    try expect(try j.can(.@"ref.copyName"));
    try expect(!try j.can(.@"ref.copySha"));
    // The menu opens on no ref the refs read don't hold.
    j.send(.dismiss, {});
    j.send(.@"area.select", .{ .area = .refs });
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = read });
    j.send(.@"ref.contextMenu", .{ .ref = "refs/heads/gone" });
    try j.expectStack(&.{.RefsView});
}

/// HEAD after a commit: the new one, `c3`, on the two of the journeys' status.
const committed_commits: []const t.CommitInfo = &.{
    .{ .sha = "c3", .summary = "Update notes", .pushed = false, .tags = &.{} },
    .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{} },
    .{ .sha = "a1", .summary = "Initial commit", .pushed = true, .tags = &.{} },
};

test "a commit made while the refs were read reads them again, and one before it was read reads none" {
    const j = try Journey.start(.{ .settings = .{ .showRefs = true } });
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update app.js" } });
    j.asked.clearRetainingCapacity();
    j.send(.@"commit.submit", {});
    try j.finishWith(.@"Op.Commit", j.status(.{}));
    try j.expectSteps(&.{ .@"Git.LargeFiles", .@"Git.ResetIndex", .@"Git.Add", .@"Git.Commit", .@"Git.Status" });

    j.send(.@"area.select", .{ .area = .refs });
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = read });
    j.send(.@"area.select", .{ .area = .changes });
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update notes" } });
    j.send(.@"commit.submit", {});
    try j.noLargeFiles(.@"Op.Commit");
    _ = try j.step(.@"Op.Commit", .@"Git.ResetIndex");
    j.asked.clearRetainingCapacity();
    try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Add" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Commit" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = j.status(.{ .changes = no_changes }) });
    var committed = read;
    committed.refs = read.refs[0..3];
    try j.answer(.@"Op.Commit", .{ .@"Git.Refs" = committed });
    try j.expectSteps(&.{ .@"Git.Add", .@"Git.Commit", .@"Git.Status", .@"Git.Refs" });
    try expectEqual(0, j.unresolved());
    j.send(.@"area.select", .{ .area = .refs });
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = committed });
    try expectEqualStrings("3 refs", (try j.modelOf(.RefsView)).count);
}

/// `read` with `made` after its refs: every ref once a call made `made`.
fn readWith(a: std.mem.Allocator, of: t.Refs, made: t.Ref) !t.Refs {
    const refs = try a.alloc(t.Ref, of.refs.len + 1);
    @memcpy(refs[0..of.refs.len], of.refs);
    refs[of.refs.len] = made;
    return .{ .refs = refs };
}

/// Whether the list of the area Refs has the row of the ref named `name`.
fn listsRef(j: *Journey, a: std.mem.Allocator, name: []const u8) !bool {
    for (try j.listRows(a, .refs)) |row| if (row.group == null and std.mem.eql(u8, row.ref, name)) return true;
    return false;
}

test "a fetch and a tag made while View shows the Refs read them again, with the ref each made" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const j = try shown();
    defer j.destroy();

    // A fetch brings a remote's branch: it is listed once the fetch ends.
    const fetched = try readWith(a, read, .{
        .name = "refs/remotes/origin/feature-y",
        .object = "c3c3c3c3",
        .kind = .commit,
        .subject = "Start y",
        .committed = 1,
    });
    j.send(.@"remote.fetch", {});
    try j.answer(.@"Op.Fetch", .{ .@"Git.Fetch" = .{} });
    try j.answer(.@"Op.Fetch", .{ .@"Git.SyncIssues" = .{} });
    try j.answer(.@"Op.Fetch", .{ .@"Git.Status" = j.status(.{ .changes = no_changes }) });
    try j.answer(.@"Op.Fetch", .{ .@"Git.Refs" = fetched });
    try j.finishWith(.@"Op.Fetch", j.status(.{ .changes = no_changes }));
    try expectEqual(0, j.unresolved());
    try j.expectView(.RefsView);
    try expectEqualStrings("10 refs", (try j.modelOf(.RefsView)).count);
    try expect(try listsRef(j, a, "refs/remotes/origin/feature-y"));

    // A tag made from the history is listed as the area shows again, before the area's own read.
    const tagged = try readWith(a, fetched, .{
        .name = "refs/tags/v2",
        .object = "b2b2b2b2",
        .kind = .commit,
        .subject = "Add app.js",
        .committed = 1,
    });
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "b2" });
    j.send(.@"commit.createTag", {});
    j.edit(.{ .CreateTagDialog = .{ .name = "v2" } });
    j.send(.@"dialog.submit", {});
    try j.answer(.@"Op.CreateTag", .{ .@"Git.Tag" = {} });
    try j.answer(.@"Op.CreateTag", .{ .@"State.TagsToPush" = {} });
    try j.answer(.@"Op.CreateTag", .{ .@"Git.Status" = j.status(.{ .changes = no_changes }) });
    try j.answer(.@"Op.CreateTag", .{ .@"Git.Refs" = tagged });
    try expectEqual(0, j.unresolved());
    j.send(.@"area.select", .{ .area = .refs });
    try expectEqualStrings("11 refs", (try j.modelOf(.RefsView)).count);
    try expect(try listsRef(j, a, "refs/tags/v2"));
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = tagged });
    try expectEqual(0, j.unresolved());
}

/// The commits "f2" and "b2" of feature-x, "f2" with the tags `tags`.
fn featureCommits(comptime tags: []const []const u8) []const t.CommitInfo {
    return comptime &.{
        .{ .sha = "f2", .summary = "Start x", .pushed = false, .tags = tags },
        .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{} },
    };
}

test "a tag made and deleted on a commit of a branch shown and not checked out shows at once" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = no_changes }) });
    j.send(.@"branch.show", .{ .branch = "feature-x" });
    try j.answer(.@"Op.ShowBranch", .{ .@"Git.Log" = .{ .commits = featureCommits(&.{}), .total = 2 } });
    try expectEqual(0, j.unresolved());

    // The tag made reads the branch shown again after the status, with as many commits as are loaded.
    j.send(.@"commit.contextMenu", .{ .sha = "f2" });
    j.send(.@"commit.createTag", {});
    j.edit(.{ .CreateTagDialog = .{ .name = "v2" } });
    j.send(.@"dialog.submit", {});
    try j.answer(.@"Op.CreateTag", .{ .@"Git.Tag" = {} });
    try j.answer(.@"Op.CreateTag", .{ .@"State.TagsToPush" = {} });
    try j.answer(.@"Op.CreateTag", .{ .@"Git.Status" = j.status(.{ .changes = no_changes }) });
    const made = try j.step(.@"Op.CreateTag", .@"Git.Log");
    try expectEqualStrings("refs/heads/feature-x", made.from);
    try expectEqual(0, made.offset);
    try j.answer(.@"Op.CreateTag", .{ .@"Git.Log" = .{ .commits = featureCommits(&.{"v2"}), .total = 2 } });
    try expectEqual(0, j.unresolved());
    var model = try j.topModel(.HistoryView);
    try expectEqualStrings("feature-x", model.title);
    try expectEqualStrings("v2", model.commits.?.items[0].tags[0]);

    // The tag deleted there is gone from its row as the call ends, and offered no more.
    j.send(.@"commit.contextMenu", .{ .sha = "f2" });
    try expectEqualStrings("Delete Tag v2", (try j.topModel(.CommitContextMenu)).deleteTag.?);
    j.send(.@"tag.delete", {});
    j.send(.@"dialog.submit", {});
    try expectEqualStrings("v2", (try j.step(.@"Op.DeleteTag", .@"Git.TagDelete")).tags[0]);
    try j.answer(.@"Op.DeleteTag", .{ .@"Git.TagDelete" = {} });
    try j.answer(.@"Op.DeleteTag", .{ .@"State.TagsToPush" = {} });
    try j.answer(.@"Op.DeleteTag", .{ .@"Git.Status" = j.status(.{ .changes = no_changes }) });
    try expectEqualStrings("refs/heads/feature-x", (try j.step(.@"Op.DeleteTag", .@"Git.Log")).from);
    try j.answer(.@"Op.DeleteTag", .{ .@"Git.Log" = .{ .commits = featureCommits(&.{}), .total = 2 } });
    try expectEqual(0, j.unresolved());
    model = try j.topModel(.HistoryView);
    try expectEqual(0, model.commits.?.items[0].tags.len);
    j.send(.@"commit.contextMenu", .{ .sha = "f2" });
    try expectEqual(null, (try j.topModel(.CommitContextMenu)).deleteTag);
}

test "a fetch while View hides the Refs reads none, and the area shown again reads them" {
    const j = try shown();
    defer j.destroy();
    try showRefs(j, false);
    j.asked.clearRetainingCapacity();
    j.send(.@"remote.fetch", {});
    try j.finishWith(.@"Op.Fetch", j.status(.{ .changes = no_changes }));
    try expectEqual(0, j.unresolved());
    for (j.asked.items) |asked| try expect(asked.effect != .@"Git.Refs");

    try showRefs(j, true);
    j.send(.@"area.select", .{ .area = .refs });
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = read });
    try expectEqual(0, j.unresolved());
}

test "a read of the refs that fails says so, and what was read before stays" {
    const j = try shown();
    defer j.destroy();
    j.send(.@"area.select", .{ .area = .changes });
    j.send(.@"area.select", .{ .area = .refs });
    try j.fail(.@"Op.ShowRefs", .{ .name = .@"Git.Failed", .cause = "fatal: bad object" });
    try expectEqual(0, j.unresolved());
    try j.expectView(.RefsView);
    try expectEqualStrings("9 refs", (try j.modelOf(.RefsView)).count);
}

test "a report of the refs that comes once the call read on is refused as stale" {
    const j = try Journey.start(.{ .settings = .{ .showRefs = true } });
    defer j.destroy();
    j.send(.@"area.select", .{ .area = .refs });
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = read });
    // The authors are read too, so a commit that moves HEAD reads them after the refs.
    j.send(.@"area.select", .{ .area = .authors });
    try j.answer(.@"Op.ShowAuthors", .{ .@"Git.Authors" = .{} });
    j.send(.@"area.select", .{ .area = .changes });
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update notes" } });
    _ = try j.commitToMessage();
    const id = try j.idOf(.@"Op.Commit");
    try j.answer(.@"Op.Commit", .{ .@"Git.Commit" = {} });
    const after = j.status(.{ .changes = no_changes, .commits = committed_commits });
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = after });
    _ = try j.step(.@"Op.Commit", .@"Git.Refs");
    const reading = j.stepOf(id);
    try j.answer(.@"Op.Commit", .{ .@"Git.Refs" = read });
    _ = try j.step(.@"Op.Commit", .@"Git.Authors");
    j.resolveAt(id, reading, .{ .result = .{ .@"Git.Refs" = read } });
    try j.expectRejected(.stale);
    try j.answer(.@"Op.Commit", .{ .@"Git.Authors" = .{} });
    try expectEqual(0, j.unresolved());
}

test "View hides the Refs: the sidebar lists them no more, and a window on them shows the Changes" {
    const j = try shown();
    defer j.destroy();
    try expect(try listed(j));
    try showRefs(j, false);
    try j.expectStack(&.{.ChangesView});
    try expect(!try listed(j));
    try expect(!try j.can(.@"refs.search"));
}

/// A value of `T` for a payload: the first of an enum and of a union, an empty list, a name for a
/// text, nothing for an optional, a field's default where it has one.
fn sample(comptime T: type) T {
    return switch (@typeInfo(T)) {
        .void => {},
        .bool => false,
        .int, .float => 0,
        .@"enum" => |e| @field(T, e.field_names[0]),
        .optional => null,
        .pointer => |p| if (p.child == u8) "main" else &.{},
        .@"struct" => |s| out: {
            var value: T = undefined;
            inline for (s.field_names, s.field_types, s.field_attrs) |name, F, attrs| {
                @field(value, name) = attrs.defaultValue(F) orelse sample(F);
            }
            break :out value;
        },
        .@"union" => |u| @unionInit(T, u.field_names[0], sample(u.field_types[0])),
        else => @compileError("no sample of " ++ @typeName(T)),
    };
}

/// The repositories the area Refs is shown over, for what each offers: as `shown` has it; on a
/// branch not the default one, ahead of its upstream; on a branch ahead of and behind its
/// upstream, with a stash, worktrees and a submodule; a rebase that waits.
const states = [_]journey.Over{
    .{ .changes = no_changes },
    .{ .branch = "feature-x", .ahead = 1 },
    .{
        .ahead = 1,
        .behind = 1,
        .stashes = journey.main_stash,
        .worktrees = &.{
            .{ .path = journey.demo, .branch = "main", .main = true },
            .{ .path = "/r/demo-x", .branch = "feature-x" },
        },
        .submodules = &.{.{ .path = "libs/core", .sha = "1eaabe3", .state = .current }},
    },
    .{ .tip = .detached, .branch = "", .operation = .rebase },
};

/// The area Refs over `over`, its refs read, with the menu of a tag open where `menu` says.
fn shownOver(over: journey.Over, menu: bool) !*Journey {
    const j = try Journey.start(.{
        .given = journey.with_command_line_tool,
        .settings = .{ .showRefs = true },
        .aliases = &.{.{ .repository = journey.demo, .alias = "Demo app" }},
    });
    errdefer j.destroy();
    j.notify(.{ .status = j.status(over) });
    j.send(.@"area.select", .{ .area = .refs });
    try j.answer(.@"Op.ShowRefs", .{ .@"Git.Refs" = read });
    if (menu) j.send(.@"ref.contextMenu", .{ .ref = "refs/tags/v1" });
    try j.expectView(if (menu) .RefContextMenu else .RefsView);
    return j;
}

/// Each action the view on top offers in a window over one of `states` is sent there, in a window
/// of its own, and taken: what it does is the journeys' of its area.
fn sendEachOffered(menu: bool) !void {
    @setEvalBranchQuota(1_000_000);
    var sent: std.EnumSet(M.Action) = .empty;
    for (states, 0..) |over, i| {
        var offered: std.EnumSet(M.Action) = .empty;
        {
            const probe = try shownOver(over, menu);
            defer probe.destroy();
            for (std.enums.values(M.Action)) |action| {
                if (!sent.contains(action) and try probe.can(action)) offered.insert(action);
            }
        }
        inline for (comptime std.enums.values(M.Action)) |action| if (offered.contains(action)) {
            const j = try shownOver(over, menu);
            defer j.destroy();
            j.send(action, sample(M.PayloadOf(action)));
            if (j.ev == .rejected) {
                const r = j.ev.rejected;
                std.debug.print("{t}, offered over states[{d}], was rejected: {t} ({s})\n", .{
                    action,
                    i,
                    r.reason,
                    r.detail,
                });
                return error.TestOfferedRejected;
            }
            sent.insert(action);
        };
    }
}

test "every action the area Refs offers is taken there, the global ones and the app's among them" {
    try sendEachOffered(false);
}

test "every action the menu of a ref offers is taken there, the app's among them" {
    try sendEachOffered(true);
}
