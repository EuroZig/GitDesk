//! The trail of a window: the places it showed, oldest first, and the one it stands at, along which
//! Back and Forward go. A place is an area shown, the History of a branch that was not checked out,
//! a commit selected in HEAD's history, a file's history, the file selected in the area Files with
//! the commit it shows, the issue selected in the area Issues with the milestone shown, and the
//! author selected; the area Refs, which selects no row, is a place alone. A move to a place cuts
//! the places ahead and adds it, one to the place the window stands at adds nothing, and the trail
//! holds `most` places, the oldest dropped. A
//! selection takes the place of the one the window stands at where that is its area alone, or a
//! selection of the same kind the last move made, so that a run of arrow keys adds one place. Back
//! and Forward go to the nearest place behind or ahead that still holds, a branch not deleted, an
//! area the sidebar shows, and is not the place shown; they move where the window stands, and add
//! nothing. A commit, file, issue or author no longer there shows its area alone. The places are of
//! the repository the window shows: another one opened empties the trail
//! (docs/architecture-state.md). The functions are the window's (`core.Window`), which names each.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../app.zig");
const texts = @import("texts.zig");
const must = uim.must;
const Always = uim.Always;
const t = core.t;
const M = core.M;
const Rt = core.Rt;
const eql = core.eql;
const optionalEql = core.optionalEql;
/// The model of the window whose trail it is.
const Window = core.Window;
const BranchOf = core.BranchOf;

/// The places a trail holds at most: a move past them drops the oldest.
pub const most = 100;

/// Back, along the places behind, or Forward, along those ahead.
pub const Way = enum { back, forward };

/// A place of the trail, which owns its names.
pub const Place = struct {
    kind: t.TrailPlace,
    /// The branch of a place of the kind `branch`, with its remote for a remote's branch.
    branch: ?BranchOf = null,
    /// The commit selected, of the kind `commit`; of `files`, the one whose files show, null for
    /// HEAD's.
    commit: ?[]const u8 = null,
    /// The file whose history shows, of `fileHistory`; of `files`, the file selected.
    path: ?[]const u8 = null,
    /// The issue selected and the milestone whose issues alone show, of `issues`.
    issue: ?[]const u8 = null,
    milestone: ?[]const u8 = null,
    /// The address of the author selected, of `authors`.
    author: ?[]const u8 = null,

    /// The names a place owns, beside its branch.
    const names = [_]std.meta.FieldEnum(Place){ .commit, .path, .issue, .milestone, .author };

    fn same(place: Place, other: Place) bool {
        if (place.kind != other.kind) return false;
        inline for (names) |name| {
            if (!optionalEql(@field(place, @tagName(name)), @field(other, @tagName(name)))) return false;
        }
        const mine = place.branch orelse return other.branch == null;
        const theirs = other.branch orelse return false;
        return eql(mine.branch, theirs.branch) and optionalEql(mine.remote, theirs.remote);
    }

    /// Whether the place is of the area `other` shows, as a view shows it: the History of HEAD for
    /// a commit selected in it, the same branch, the same file's history.
    fn within(place: Place, other: Place) bool {
        if (areaOf(place.kind) != areaOf(other.kind)) return false;
        return switch (place.kind) {
            .branch => same(place, other),
            .fileHistory => optionalEql(place.path, other.path),
            else => true,
        };
    }

    fn areaOf(kind: t.TrailPlace) t.TrailPlace {
        return if (kind == .commit) .history else kind;
    }

    /// Whether the place is its area alone, with nothing selected in it.
    fn alone(place: Place) bool {
        return switch (place.kind) {
            .history => true,
            .files => place.path == null,
            .issues => place.issue == null,
            .authors => place.author == null,
            else => false,
        };
    }

    fn copy(place: Place, gpa: Allocator) Place {
        var out = place;
        inline for (names) |name| if (@field(place, @tagName(name))) |text| {
            @field(out, @tagName(name)) = must(gpa.dupe(u8, text));
        };
        const of = place.branch orelse return out;
        out.branch = .{
            .branch = must(gpa.dupe(u8, of.branch)),
            .remote = if (of.remote) |remote| must(gpa.dupe(u8, remote)) else null,
        };
        return out;
    }

    fn free(place: Place, gpa: Allocator) void {
        inline for (names) |name| if (@field(place, @tagName(name))) |text| gpa.free(text);
        const of = place.branch orelse return;
        gpa.free(of.branch);
        if (of.remote) |remote| gpa.free(remote);
    }
};

pub const Trail = struct {
    places: std.ArrayList(Place) = .empty,
    /// The place the window stands at, among `places`; 0 while there are none.
    at: usize = 0,
    /// The last move was a selection, which the next one of the same kind takes the place of.
    selecting: bool = false,

    pub fn clear(trail: *Trail, gpa: Allocator) void {
        for (trail.places.items) |place| place.free(gpa);
        trail.places.clearAndFree(gpa);
        trail.at = 0;
        trail.selecting = false;
    }

    /// The trail holds `most` places at most, and stands at one of them while it holds any.
    fn consistent(trail: *const Trail) void {
        const count = trail.places.items.len;
        Always.at(.trail_holds_its_most, count <= most);
        Always.at(.trail_stands_at_a_place, if (count == 0) trail.at == 0 else trail.at < count);
    }
};

/// A move to a place shows it, or selects in it, which takes the place of a selection before.
const Move = enum { shown, selected };

/// The window shows the main view `view`: where it shows a place of the repository open, the trail
/// stands at it, or at a place of its area, which a move along the trail or a call that showed it
/// made so; else the place is added after the one it stood at, the places ahead cut.
pub fn visit(app: *Window, view: M.View) void {
    if (app.workTree() == null) return;
    const place = placeOf(app, view) orelse return;
    const places = app.trail.places.items;
    if (places.len != 0 and places[app.trail.at].within(place)) return;
    move(app, place, .shown);
}

/// A call starts that shows a place, or selects in one: the trail stands at it, as `move` says. A
/// call of Back or Forward moved the trail itself.
pub fn showsPlace(app: *Window, comptime op: M.Operation, call: Rt.StepCall(op)) void {
    if (wayOf(call.action) != null or app.workTree() == null) return;
    switch (op) {
        // One commit alone, of HEAD's history of every file, with no comparison.
        .@"Op.LoadDiff" => switch (call.action) {
            .@"commit.select" => |chosen| if (chosen.shas.len == 1 and listsHead(app)) {
                move(app, .{ .kind = .commit, .commit = chosen.shas[0] }, .selected);
            },
            else => {},
        },
        .@"Op.ShowCommit" => move(app, .{ .kind = .commit, .commit = Window.commitShownBy(app, call.action) }, .shown),
        // A file's history of HEAD's, or History again as it ends; one of a branch is the branch's.
        .@"Op.ShowFileHistory" => if (!app.showsOther()) {
            const path = app.fileHistory();
            move(app, .{ .kind = if (path == null) .history else .fileHistory, .path = path }, .shown);
        },
        .@"Op.ShowFiles" => move(app, filesPlace(app, call.request.path), .shown),
        .@"Op.ShowFile" => move(app, filesPlace(app, call.request.file.path), .selected),
        .@"Op.ShowIssues" => move(app, issuesPlace(app, app.issues_area.selected.get()), .shown),
        // The issue is selected once the call is done.
        .@"Op.SelectIssue" => move(app, issuesPlace(app, call.request.issue), .selected),
        .@"Op.ShowAuthors" => move(app, authorsPlace(app), .shown),
        .@"Op.SelectAuthor" => move(app, authorsPlace(app), .selected),
        else => {},
    }
}

/// The history lists HEAD's commits of every file, with no comparison.
fn listsHead(app: *const Window) bool {
    return !app.showsOther() and !app.history.comparing and app.fileHistory() == null;
}

fn filesPlace(app: *const Window, path: ?[]const u8) Place {
    return .{ .kind = .files, .commit = app.files.at.get(), .path = path };
}

fn issuesPlace(app: *const Window, issue: ?[]const u8) Place {
    return .{ .kind = .issues, .issue = issue, .milestone = app.issues_area.milestone.get() };
}

fn authorsPlace(app: *const Window) Place {
    return .{ .kind = .authors, .author = app.authors.selected.get() };
}

/// The trail stands at `place`: the places ahead are cut, and it is added after the place it stood
/// at, or a selection takes the place of that one where it is its area alone or a selection of the
/// same kind the last move made. A move to the place it stands at adds nothing.
fn move(app: *Window, place: Place, how: Move) void {
    const trail = &app.trail;
    defer trail.consistent();
    const places = &trail.places;
    if (places.items.len != 0) {
        const here = places.items[trail.at];
        if (here.same(place)) return;
        for (places.items[trail.at + 1 ..]) |ahead| ahead.free(app.gpa);
        places.shrinkRetainingCapacity(trail.at + 1);
        if (how == .selected and here.within(place) and (here.alone() or
            (trail.selecting and here.kind == place.kind)))
        {
            here.free(app.gpa);
            places.items[trail.at] = place.copy(app.gpa);
            trail.selecting = true;
            return;
        }
    }
    must(places.append(app.gpa, place.copy(app.gpa)));
    if (places.items.len > most) places.orderedRemove(0).free(app.gpa);
    trail.at = places.items.len - 1;
    trail.selecting = how == .selected;
}

/// The place the main view `view` shows, as the view shows it: its area, the branch or the file
/// whose history shows; null for one that shows no area of the repository.
fn placeOf(app: *const Window, view: M.View) ?Place {
    return switch (view) {
        .ChangesView => .{ .kind = .changes },
        .HistoryView => if (app.showsOther())
            .{ .kind = .branch, .branch = app.shownBranch() }
        else if (app.fileHistory()) |path|
            .{ .kind = .fileHistory, .path = path }
        else
            .{ .kind = .history },
        .IssuesView => .{ .kind = .issues },
        .StashView => .{ .kind = .stash },
        .ReflogView => .{ .kind = .reflog },
        .FilesView => .{ .kind = .files },
        .AuthorsView => .{ .kind = .authors },
        .RefsView => .{ .kind = .refs },
        else => null,
    };
}

/// Whether the window can show `place` now: its branch is there, its area is in the sidebar.
fn holds(app: *const Window, place: Place) bool {
    return switch (place.kind) {
        .changes, .history, .commit, .fileHistory, .files, .authors => true,
        .issues => app.shared.shows(.issues),
        .reflog => app.shared.shows(.reflog),
        .refs => app.shared.shows(.refs),
        .stash => app.st().stashes.len != 0,
        .branch => {
            const of = place.branch.?;
            const remote = of.remote orelse return core.forms.contains(app.st().branches, of.branch);
            return app.remoteBranchOf(remote, of.branch) != null;
        },
    };
}

/// The kind of the place as the window can show it now: History alone for a commit HEAD's history
/// loaded no longer holds.
fn shownKind(app: *const Window, place: Place) t.TrailPlace {
    if (place.kind == .commit and app.history.commits.of(place.commit.?) == null) return .history;
    return place.kind;
}

/// Where Back or Forward goes: the nearest place behind or ahead that holds and is not the place
/// the window stands at; null where none is.
fn goesTo(app: *const Window, way: Way) ?usize {
    const trail = &app.trail;
    const places = trail.places.items;
    if (places.len == 0) return null;
    const here = places[trail.at];
    var at = trail.at;
    while (true) {
        switch (way) {
            .back => at = std.math.sub(usize, at, 1) catch return null,
            .forward => {
                at += 1;
                if (at == places.len) return null;
            },
        }
        if (!places[at].same(here) and holds(app, places[at])) return at;
    }
}

/// What the conditions read of the trail: the kind of the place Back and Forward each go to, as
/// the window can show it, none while no repository is open.
pub fn trailLive(app: *const Window) t.Trail {
    if (app.workTree() == null) return .{};
    return .{ .back = kindAt(app, goesTo(app, .back)), .forward = kindAt(app, goesTo(app, .forward)) };
}

fn kindAt(app: *const Window, at: ?usize) ?t.TrailPlace {
    return shownKind(app, app.trail.places.items[at orelse return null]);
}

/// The way of a call that Back or Forward made, null for one another action made.
pub fn wayOf(action: anytype) ?Way {
    const A = @TypeOf(action);
    if (comptime @typeInfo(A) != .@"union" or !@hasField(A, "window.back")) return null;
    const tag = std.meta.activeTag(action);
    if (tag == .@"window.back") return .back;
    if (tag == .@"window.forward") return .forward;
    return null;
}

/// Whether `op` is one `Back.Route` and `Forward.Route` go to, whose call moves the window along its
/// trail; one that follows it, as `Op.ReadIssueCommits` follows `Op.ShowIssues`, has its action and
/// moves it no further.
pub fn goesAlong(comptime op: M.Operation) bool {
    return switch (op) {
        .@"Op.ShowChanges",
        .@"Op.ShowHistory",
        .@"Op.ShowCommit",
        .@"Op.ShowFileHistory",
        .@"Op.ShowIssues",
        .@"Op.ShowStash",
        .@"Op.ShowReflog",
        .@"Op.ShowFiles",
        .@"Op.ShowAuthors",
        .@"Op.ShowRefs",
        .@"Op.ShowBranch",
        => true,
        else => false,
    };
}

/// Back or Forward moves the window along its trail as its call starts, to the place it goes to,
/// whose view adds nothing as it opens.
pub fn goAlong(app: *Window, way: Way) void {
    // The route went where the conditions read the trail, in the message the call starts in.
    const to = goesTo(app, way);
    Always.at(.trail_goes_where_it_was_read, to != null);
    app.trail.at = to.?;
    app.trail.selecting = false;
    app.trail.consistent();
}

/// The place Back or Forward goes to, which the operation its route went to shows: what it selects
/// there, where it is still there.
pub fn trailPlace(app: *const Window, way: Way) Place {
    const at = goesTo(app, way);
    // The route went to the place the conditions read, in the message the request is made in.
    Always.at(.trail_goes_where_it_was_read, at != null);
    return app.trail.places.items[at.?];
}

/// The branch Back or Forward goes to, which `Op.ShowBranch` shows.
pub fn trailBranch(app: *const Window, way: Way) BranchOf {
    return trailPlace(app, way).branch.?;
}

/// The help of Back or Forward: "Back to History", "Forward to feature/login"; the word alone where
/// it goes nowhere.
pub fn trailHelp(a: Allocator, app: *const Window, way: Way) []const u8 {
    const language = app.shared.language;
    const word = switch (way) {
        .back => app.words().back,
        .forward => app.words().forward,
    };
    const at = goesTo(app, way) orelse return texts.goesTo(a, language, word, null);
    const place = app.trail.places.items[at];
    const name = switch (place.kind) {
        .changes => t.Area.changes.text(language),
        .history, .commit, .fileHistory => t.Area.history.text(language),
        .issues => t.Area.issues.text(language),
        .stash => t.Area.stash.text(language),
        .reflog => t.Area.reflog.text(language),
        .files => t.Area.files.text(language),
        .authors => t.Area.authors.text(language),
        .refs => t.Area.refs.text(language),
        .branch => place.branch.?.name(a),
    };
    return texts.goesTo(a, language, word, name);
}

test "the trail holds its most places, the oldest dropped, and a move to the place it stands at adds none" {
    const app = core.testApp(&.{}, 0);
    defer app.destroy();
    // The Changes, the Reflog, and so on, the Changes last.
    for (0..most + 1) |i| app.visit(if (i % 2 == 0) .ChangesView else .ReflogView);
    app.visit(.ChangesView);
    try std.testing.expectEqual(most, app.trail.places.items.len);
    try std.testing.expectEqual(most - 1, app.trail.at);
    // The first place, the Changes, went: the oldest is the Reflog the second move showed.
    try std.testing.expectEqual(.reflog, app.trail.places.items[0].kind);
    try std.testing.expectEqual(.reflog, app.trailLive().back);
    try std.testing.expectEqual(null, app.trailLive().forward);
}
