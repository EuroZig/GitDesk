//! The area Stashed Changes of a window: the stash selected, by its commit, and the files read of a
//! stash (docs/adr/0309-every-stash-of-the-repository-is-listed.md). The functions are the
//! window's (`core.Window`), which names each.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../app.zig");
const Held = @import("held.zig").Held;
const must = uim.must;
const t = core.t;
const Rt = core.Rt;
const eql = core.eql;
const invalid = core.invalid;
/// The model of the window whose area it is.
const Window = core.Window;

pub const StashArea = struct {
    /// The commit of the stash selected; null until the area was shown in the working tree open.
    selected: Held([]const u8) = .{},
    /// The files of the stash read last, with its commit.
    files: Held(t.StashContents) = .{},

    pub fn clear(area: *StashArea) void {
        area.selected.clear();
        area.files.clear();
    }
};

/// The stash whose commit is `sha` is selected. A file of another stash selected is so no more.
pub fn selectStash(app: *Window, sha: []const u8) void {
    if (app.stash_area.selected.get()) |was| if (eql(was, sha)) return;
    app.stash_area.selected.set(app.gpa, sha);
    unselectStashFile(app);
}

/// A file of a stash selected is so no more.
fn unselectStashFile(app: *Window) void {
    if (app.selection.file_of == .stash) app.clearFileSelection();
}

/// The stash selected: the one of the commit the area selected while git's stack holds it, the
/// newest once it went; before the area was shown, the current branch's, else the newest. Null
/// while the repository holds no stash.
pub fn selectedStash(app: *const Window) ?t.StashEntry {
    const s = app.st();
    if (s.stashes.len == 0) return null;
    if (app.stash_area.selected.get()) |sha| return s.stashOf(sha) orelse s.stashes[0];
    return opened(s);
}

/// The stash the area selects as it is shown: the current branch's, else the newest; null while the
/// repository holds none.
fn opened(s: t.Status) ?t.StashEntry {
    for (s.stashes) |entry| if (entry.ofBranch) return entry;
    return if (s.stashes.len != 0) s.stashes[0] else null;
}

/// The stash selected follows its commit as the status lists the stashes: where it went, the
/// newest is selected, and none once there is no stash.
pub fn followStash(app: *Window) void {
    const sha = app.stash_area.selected.get() orelse return;
    const s = app.st();
    if (s.stashOf(sha) != null) return;
    if (s.stashes.len == 0) {
        app.stash_area.selected.clear();
    } else {
        app.stash_area.selected.set(app.gpa, s.stashes[0].sha);
    }
    unselectStashFile(app);
}

/// The files of the stash selected, where they are read; null while they are not.
pub fn selectedStashFiles(app: *const Window) ?[]const t.ChangedFile {
    const entry = selectedStash(app) orelse return null;
    const read = app.stash_area.files.get() orelse return null;
    return if (eql(read.sha, entry.sha)) read.files else null;
}

/// Whether the stash selected changes the file at `path`, as its files read say.
pub fn stashChanges(app: *const Window, path: []const u8) bool {
    for (selectedStashFiles(app) orelse &.{}) |file| if (eql(file.path, path)) return true;
    return false;
}

/// The commit of the stash whose files are to be read after a status: the one selected, while the
/// area was shown, where they are not read.
pub fn stashFilesWanted(app: *const Window) ?[]const u8 {
    if (app.stash_area.selected.get() == null) return null;
    if (selectedStashFiles(app) != null) return null;
    const entry = selectedStash(app) orelse return null;
    return entry.sha;
}

/// The files of the stash selected read take the place of those read before. Those of another,
/// read late, after a click selected the next, are dropped: the selected one's are read too, and
/// may have arrived first.
pub fn takeStashFiles(app: *Window, read: t.StashContents) void {
    const entry = selectedStash(app) orelse return;
    if (!eql(entry.sha, read.sha)) return;
    app.stash_area.files.set(app.gpa, read);
}

/// `prepare` of `Op.ShowStash` and `Op.SelectStash`: the stash a row selects, one git's stack
/// holds; the area shown selects the current branch's, else the newest.
pub fn showRequest(
    a: Allocator,
    comptime op: core.M.Operation,
    app: *const Window,
    call: Rt.Call(op),
) Rt.Prepared(op) {
    const s = app.st();
    const sha = if (comptime op == .@"Op.SelectStash")
        (s.stashOf(call.action.@"stash.entry.select".sha) orelse
            return invalid(op, "the repository holds no such stash")).sha
    else
        (opened(s) orelse return invalid(op, "the repository holds no stash")).sha;
    return .{ .request = .{ .sha = must(a.dupe(u8, sha)) } };
}

/// `prepare` of `Op.RestoreStash` and `Op.DiscardStash`: the stash selected.
pub fn selectedRequest(a: Allocator, comptime op: core.M.Operation, app: *const Window) Rt.Prepared(op) {
    const entry = selectedStash(app) orelse return invalid(op, "the repository holds no stash");
    return .{ .request = .{ .sha = must(a.dupe(u8, entry.sha)) } };
}
