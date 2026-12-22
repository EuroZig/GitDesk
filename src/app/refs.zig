//! The area Refs of a window: every ref read of the working tree open, HEAD first, the list of them
//! grouped by the namespace each is under and narrowed by a search (docs/decisions.md). The
//! functions are the window's (`core.Window`), which names each.
//!
//! A ref's group is its namespace, what its full name has up to the slash after `refs/`:
//! `refs/heads/`, `refs/notes/`; `refs/` for one right under it, as `refs/stash`; none for HEAD,
//! which is the first row. The groups of the branches, of the remotes' branches and of the tags
//! come first, in that order, then the others as git sorts their names, and `refs/` last; the refs
//! of a group are in the order git read them, by their full names.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../app.zig");
const texts = @import("texts.zig");
const words = @import("gitdesk_machine").words;
const Held = @import("held.zig").Held;
const M = core.M;
const t = core.t;
const must = uim.must;
const eql = core.eql;
/// The model of the window whose refs they are.
const Window = core.Window;

/// What the area Refs holds: the refs read, the rows the search shows of them, and the search.
pub const RefsArea = struct {
    /// Every ref, as `Git.Refs` read them last; none until the area was shown.
    read: Held(t.Refs) = .{},
    /// The rows the search shows, in their order.
    shown: Held([]const Line) = .{},
    rows_key: u64 = 0,
    /// The text of the search field, without the white space around it; none while it is empty.
    search: Held([]const u8) = .{},

    pub fn clear(area: *RefsArea) void {
        area.read.clear();
        area.shown.clear();
        area.rows_key = 0;
        area.search.clear();
    }
};

/// A row of the list: a ref, by its place among those read, or the heading of the group of the
/// ref at that place, the first the search shows of it, with how many of its refs it shows; a
/// ref's with the place of its heading among the rows.
pub const Line = struct {
    ref: u32,
    heading: bool = false,
    count: u32 = 0,
    parent: ?u32 = null,
};

/// The refs read take the place of those read before, and the search shows what it finds of them.
pub fn takeRefs(app: *Window, read: t.Refs) void {
    app.refs.read.set(app.gpa, read);
    narrow(app);
}

/// The search text the action `refs.search` sets narrows the list.
pub fn filterRefs(app: *Window, action: M.CallAction(.@"Op.FilterRefs")) void {
    const area = &app.refs;
    switch (action) {
        .@"refs.search" => |typed| area.search.setText(app.gpa, core.forms.trimmed(typed.search)),
    }
    narrow(app);
}

/// The ref read named `name`, its full name; null where none is.
pub fn refNamed(app: *const Window, name: []const u8) ?t.Ref {
    const read = app.refs.read.get() orelse return null;
    for (read.refs) |ref| if (eql(ref.name, name)) return ref;
    return null;
}

/// Whether the refs read hold one named `name`, which the menu of its row is of.
pub fn refsHold(app: *const Window, name: []const u8) bool {
    return refNamed(app, name) != null;
}

/// Whether the ref read named `name` points at an object, whose SHA its menu copies.
pub fn refHasObject(app: *const Window, name: []const u8) bool {
    const ref = refNamed(app, name) orelse return false;
    return ref.object.len != 0;
}

/// Whether a tag read leads to the commit `sha`, which a click on its row shows.
pub fn tagLeadsTo(app: *const Window, sha: []const u8) bool {
    const read = app.refs.read.get() orelse return false;
    for (read.refs) |ref| {
        if (!std.mem.startsWith(u8, ref.name, tags)) continue;
        if (tagCommit(ref)) |commit| if (eql(commit, sha)) return true;
    }
    return false;
}

/// The rows from `offset` up to `end` of those the search shows.
pub fn refRows(a: Allocator, app: *const Window, offset: usize, end: usize) []const t.RefRow {
    const area = &app.refs;
    const read = area.read.get() orelse return &.{};
    const shown = area.shown.get() orelse return &.{};
    const from = @min(offset, shown.len);
    const to = @min(end, shown.len);
    const out = must(a.alloc(t.RefRow, to - from));
    for (out, shown[from..to]) |*row, line| {
        const ref = read.refs[line.ref];
        const space = namespace(ref.name);
        row.* = if (line.heading)
            .{ .group = space, .count = texts.refsCounted(a, app.shared.language, line.count) }
        else
            refRow(app, ref, space, line.parent);
    }
    return out;
}

/// The model of the area Refs, with `chrome`: how many refs the list shows, and how many rows.
pub fn refsModel(a: Allocator, app: *const Window, chrome: t.Chrome, running: []const core.Running) t.RefsModel {
    const area = &app.refs;
    var out: t.RefsModel = .{
        .chrome = chrome,
        .search = area.search.get() orelse "",
        .count = app.words().no_refs,
    };
    const read = area.read.get() orelse {
        if (core.runs(running, .@"Op.ShowRefs")) out.count = words.plain(app.shared.language, .loading);
        return out;
    };
    const shown = area.shown.get() orelse &.{};
    var refs: usize = 0;
    for (shown) |line| refs += @intFromBool(!line.heading);
    const search = area.search.get();
    out.count = texts.refCount(a, app.shared.language, refs, read.refs.len, search != null);
    if (search) |text| if (refs == 0 and read.refs.len != 0) {
        out.noMatch = texts.noRefMatches(a, app.shared.language, text);
    };
    out.rows = @intCast(shown.len);
    // What a remote's branch's row shows is of the remotes' branches the status lists.
    var h: std.hash.Wyhash = .init(area.rows_key);
    uim.typed.hash(&h, app.st().remoteBranches);
    out.rowsKey = h.final();
    return out;
}

const heads = core.BranchOf.heads;
const remotes = core.BranchOf.remotes;
const tags = core.BranchOf.tags;

/// The row of `ref`, which is under `space` and its heading's row `parent`.
fn refRow(app: *const Window, ref: t.Ref, space: []const u8, parent: ?u32) t.RefRow {
    var row: t.RefRow = .{
        .parent = parent,
        .ref = ref.name,
        .name = ref.name[space.len..],
        .sha = texts.shortSha(ref.object),
        .kind = objectKind(ref.kind),
        .target = ref.symref,
        .subject = ref.subject,
    };
    // A symbolic ref, as `refs/remotes/origin/HEAD`, names a branch and is none.
    if (ref.symref.len != 0) return row;
    if (eql(space, heads)) {
        row.shows = .branch;
        row.branch = row.name;
    } else if (eql(space, remotes)) {
        // A remote's name may hold a slash: the status names the remote of each of its branches.
        for (app.st().remoteBranches) |branch| {
            const rest = row.name;
            if (!std.mem.startsWith(u8, rest, branch.remote) or rest.len <= branch.remote.len) continue;
            if (rest[branch.remote.len] != '/' or !eql(rest[branch.remote.len + 1 ..], branch.branch)) continue;
            row.shows = .remoteBranch;
            row.remote = branch.remote;
            row.branch = branch.branch;
            break;
        }
    } else if (eql(space, tags)) {
        if (tagCommit(ref)) |commit| {
            row.shows = .commit;
            row.commit = commit;
        }
    }
    return row;
}

/// The kind a ref's row says, as git names it: the row says it where what the ref points at is
/// no commit, as an annotated tag or a tree, and is empty for a commit and for none.
fn objectKind(kind: ?t.ObjectKind) []const u8 {
    return switch (kind orelse return "") {
        .commit => "",
        .tag, .tree, .blob => |other| @tagName(other),
    };
}

/// The commit a tag leads to: the one it points at, or an annotated tag's through it; null where
/// it leads to none.
fn tagCommit(ref: t.Ref) ?[]const u8 {
    const kind = ref.kind orelse return null;
    return switch (kind) {
        .commit => ref.object,
        // Only a commit has a time it was committed.
        .tag => if (ref.committed != 0 and ref.peeled.len != 0) ref.peeled else null,
        .tree, .blob => null,
    };
}

/// The namespace the ref `name` is under: what it has up to the slash after `refs/`; `refs/` for
/// one right under it; empty for HEAD.
fn namespace(name: []const u8) []const u8 {
    const root = "refs/";
    if (!std.mem.startsWith(u8, name, root)) return "";
    const slash = std.mem.findScalar(u8, name[root.len..], '/') orelse return root;
    return name[0 .. root.len + slash + 1];
}

/// Where the group of `space` is among the groups: HEAD's first, the branches, the remotes'
/// branches and the tags, then the others, and the refs right under `refs/` last.
fn rank(space: []const u8) u8 {
    if (space.len == 0) return 0;
    if (eql(space, heads)) return 1;
    if (eql(space, remotes)) return 2;
    if (eql(space, tags)) return 3;
    if (eql(space, "refs/")) return 5;
    return 4;
}

/// Orders refs, by their places in `refs`, by the groups they are under, and within a group as
/// they were read.
fn byGroup(refs: []const t.Ref, x: u32, y: u32) bool {
    const of_x = namespace(refs[x].name);
    const of_y = namespace(refs[y].name);
    if (rank(of_x) != rank(of_y)) return rank(of_x) < rank(of_y);
    if (!eql(of_x, of_y)) return std.mem.lessThan(u8, of_x, of_y);
    return x < y;
}

/// The rows of the refs the search finds are made again: the refs whose full name or subject holds
/// it, whatever the case of its letters, each group under its heading.
fn narrow(app: *Window) void {
    const area = &app.refs;
    const read = area.read.get() orelse return;
    const search = area.search.get();
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    var found: std.ArrayList(u32) = .empty;
    for (read.refs, 0..) |ref, place| {
        if (search) |text| if (std.ascii.findIgnoreCase(ref.name, text) == null and
            std.ascii.findIgnoreCase(ref.subject, text) == null) continue;
        must(found.append(a, @intCast(place)));
    }
    std.mem.sort(u32, found.items, read.refs, byGroup);
    var lines: std.ArrayList(Line) = .empty;
    var heading: ?usize = null;
    for (found.items) |place| {
        const space = namespace(read.refs[place].name);
        const same = if (heading) |at| eql(namespace(read.refs[lines.items[at].ref].name), space) else false;
        if (space.len != 0 and !same) {
            heading = lines.items.len;
            must(lines.append(a, .{ .ref = place, .heading = true }));
        }
        if (space.len == 0) {
            must(lines.append(a, .{ .ref = place }));
            continue;
        }
        lines.items[heading.?].count += 1;
        must(lines.append(a, .{ .ref = place, .parent = @intCast(heading.?) }));
    }
    area.shown.set(app.gpa, lines.items);
    var h: std.hash.Wyhash = .init(0);
    uim.typed.hash(&h, lines.items);
    for (lines.items) |line| uim.typed.hash(&h, read.refs[line.ref]);
    area.rows_key = h.final();
}
