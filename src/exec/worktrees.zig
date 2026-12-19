//! The executors of worktrees: adding one that checks out a branch, moving
//! one, and removing one. Each runs in the working tree of the call's subject,
//! which may be the main one or a linked one, and fails with what git said: a
//! folder that isn't empty, a branch that is checked out elsewhere or not
//! there, a folder that is no worktree of the repository, a worktree that is
//! main or locked. A path and a name
//! are given to git after `--`, so none is read as an option.

const std = @import("std");
const shared = @import("shared.zig");
const Work = @import("work.zig").Work;
const t = shared.t;

/// Makes a worktree in the folder `request.path`, which git makes, with the
/// branch `request.branch` checked out. A branch only a remote has is made
/// here, tracking it, as git does.
pub fn add(work: *Work, request: t.AddWorktreeRequest) !void {
    try work.inSubject();
    _ = try work.run.out(&.{ "worktree", "add", "--quiet", "--", request.path, request.branch });
}

/// Moves the linked worktree whose folder is `request.worktree` to the folder
/// `request.path`, which is not there: git would move it into a folder that
/// is, so one that is there is refused before git is asked. git refuses a main
/// worktree and a locked one, in its words. The worktree the call is in may
/// be moved: git runs in it, and the calls after it run in the new folder.
/// git renames the folder before it writes where the worktree is now, and fails where that write
/// fails, the folder moved: the failure is named by what is at the new folder where the work was in
/// the worktree moved, which is not gone.
pub fn move(work: *Work, request: t.MoveWorktreeRequest) !void {
    try work.inSubject();
    const r = &work.run;
    const cwd = std.Io.Dir.cwd();
    if (cwd.access(work.io, request.path, .{})) |_| {
        return r.fail("{s} is there already, and the worktree is not moved into it", .{request.path});
    } else |_| {}
    _ = r.out(&.{ "worktree", "move", "--", request.worktree, request.path }) catch |e| {
        const tree = work.repository orelse return e;
        cwd.access(work.io, tree, .{}) catch {
            cwd.access(work.io, request.path, .{}) catch return e;
            work.repository = request.path;
        };
        return e;
    };
}

/// Removes the worktree whose folder is `request.worktree`, with any changes
/// in it, and the folder. The main worktree and the one the call is in are
/// not removed.
pub fn remove(work: *Work, request: t.Worktree) !void {
    try work.inSubject();
    const r = &work.run;
    const trim = std.mem.trimEnd;
    if (std.mem.eql(u8, trim(u8, request.worktree, "/"), trim(u8, work.repository.?, "/"))) {
        return r.fail("{s} is the worktree that is open, and is not removed", .{request.worktree});
    }
    _ = try r.out(&.{ "worktree", "remove", "--force", "--", request.worktree });
}
