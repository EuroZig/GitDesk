//! The trail of a window: the places it showed, oldest first, and the one it stands at, along which
//! Back and Forward go. A place is an area shown, or the History of a branch that was not checked
//! out. A move to a place cuts the places ahead and adds it, one to the place the window stands at
//! adds nothing, and the trail holds `most` places, the oldest dropped. Back and Forward go to the
//! nearest place behind or ahead that still holds, a branch not deleted, an area the sidebar
//! shows, and is not the place shown; they move where the window stands, and add nothing. The
//! places are of the repository the window shows: another one opened empties the trail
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
const eql = core.eql;
const optionalEql = core.optionalEql;
/// The model of the window whose trail it is.
const Window = core.Window;
const BranchOf = core.BranchOf;

/// The places a trail holds at most: a move past them drops the oldest.
pub const most = 100;

/// Back, along the places behind, or Forward, along those ahead.
pub const Way = enum { back, forward };

/// A place of the trail, which owns the names of its branch.
const Place = struct {
    kind: t.TrailPlace,
    /// The branch of a place of the kind `branch`, with its remote for a remote's branch.
    branch: ?BranchOf = null,

    fn same(place: Place, other: Place) bool {
        if (place.kind != other.kind) return false;
        const mine = place.branch orelse return other.branch == null;
        const theirs = other.branch orelse return false;
        return eql(mine.branch, theirs.branch) and optionalEql(mine.remote, theirs.remote);
    }

    fn copy(place: Place, gpa: Allocator) Place {
        const of = place.branch orelse return place;
        return .{ .kind = place.kind, .branch = .{
            .branch = must(gpa.dupe(u8, of.branch)),
            .remote = if (of.remote) |remote| must(gpa.dupe(u8, remote)) else null,
        } };
    }

    fn free(place: Place, gpa: Allocator) void {
        const of = place.branch orelse return;
        gpa.free(of.branch);
        if (of.remote) |remote| gpa.free(remote);
    }
};

pub const Trail = struct {
    places: std.ArrayList(Place) = .empty,
    /// The place the window stands at, among `places`; 0 while there are none.
    at: usize = 0,

    pub fn clear(trail: *Trail, gpa: Allocator) void {
        for (trail.places.items) |place| place.free(gpa);
        trail.places.clearAndFree(gpa);
        trail.at = 0;
    }

    /// The trail holds `most` places at most, and stands at one of them while it holds any.
    fn consistent(trail: *const Trail) void {
        const count = trail.places.items.len;
        Always.at(.trail_holds_its_most, count <= most);
        Always.at(.trail_stands_at_a_place, if (count == 0) trail.at == 0 else trail.at < count);
    }
};

/// The window shows the main view `view`: where it shows a place of the repository open, the trail
/// stands at it, which a move along the trail made so, or which is added after the place it stood
/// at, the places ahead cut.
pub fn visit(app: *Window, view: M.View) void {
    if (app.workTree() == null) return;
    const place = placeOf(app, view) orelse return;
    const trail = &app.trail;
    defer trail.consistent();
    const places = &trail.places;
    if (places.items.len != 0) {
        if (places.items[trail.at].same(place)) return;
        for (places.items[trail.at + 1 ..]) |ahead| ahead.free(app.gpa);
        places.shrinkRetainingCapacity(trail.at + 1);
    }
    must(places.append(app.gpa, place.copy(app.gpa)));
    if (places.items.len > most) places.orderedRemove(0).free(app.gpa);
    trail.at = places.items.len - 1;
}

/// The place the main view `view` shows; null for one that shows no area of the repository.
fn placeOf(app: *const Window, view: M.View) ?Place {
    return switch (view) {
        .ChangesView => .{ .kind = .changes },
        .HistoryView => if (app.showsOther())
            .{ .kind = .branch, .branch = app.shownBranch() }
        else
            .{ .kind = .history },
        .IssuesView => .{ .kind = .issues },
        .StashView => .{ .kind = .stash },
        .ReflogView => .{ .kind = .reflog },
        .FilesView => .{ .kind = .files },
        .AuthorsView => .{ .kind = .authors },
        else => null,
    };
}

/// Whether the window can show `place` now: its branch is there, its area is in the sidebar.
fn holds(app: *const Window, place: Place) bool {
    return switch (place.kind) {
        .changes, .history, .files, .authors => true,
        .issues => app.shared.shows(.issues),
        .reflog => app.shared.shows(.reflog),
        .stash => app.st().stashes.len != 0,
        .branch => {
            const of = place.branch.?;
            const remote = of.remote orelse return core.forms.contains(app.st().branches, of.branch);
            return app.remoteBranchOf(remote, of.branch) != null;
        },
    };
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

/// What the conditions read of the trail: the kind of the place Back and Forward each go to, none
/// while no repository is open.
pub fn trailLive(app: *const Window) t.Trail {
    if (app.workTree() == null) return .{};
    return .{ .back = kindAt(app, goesTo(app, .back)), .forward = kindAt(app, goesTo(app, .forward)) };
}

fn kindAt(app: *const Window, at: ?usize) ?t.TrailPlace {
    return app.trail.places.items[at orelse return null].kind;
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

/// Back or Forward moves the window along its trail as its call starts, to the place it goes to,
/// whose view adds nothing as it opens.
pub fn goAlong(app: *Window, way: Way) void {
    // The route went where the conditions read the trail, in the message the call starts in.
    const to = goesTo(app, way);
    Always.at(.trail_goes_where_it_was_read, to != null);
    app.trail.at = to.?;
    app.trail.consistent();
}

/// The branch Back or Forward goes to, which `Op.ShowBranch` shows.
pub fn trailBranch(app: *const Window, way: Way) BranchOf {
    const at = goesTo(app, way);
    // The route went to the branch the conditions read, in the message the request is made in.
    Always.at(.trail_goes_where_it_was_read, at != null);
    return app.trail.places.items[at.?].branch.?;
}

/// The help of Back or Forward: "Back to History", "Forward to feature/login"; the word alone where
/// it goes nowhere.
pub fn trailHelp(a: Allocator, app: *const Window, way: Way) []const u8 {
    const word = switch (way) {
        .back => M.texts.back,
        .forward => M.texts.forward,
    };
    const at = goesTo(app, way) orelse return texts.goesTo(a, word, null);
    const place = app.trail.places.items[at];
    const name = switch (place.kind) {
        .changes => t.Area.changes.text(),
        .history => t.Area.history.text(),
        .issues => t.Area.issues.text(),
        .stash => t.Area.stash.text(),
        .reflog => t.Area.reflog.text(),
        .files => t.Area.files.text(),
        .authors => t.Area.authors.text(),
        .branch => place.branch.?.name(a),
    };
    return texts.goesTo(a, word, name);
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
