//! The causes that make the fake git's effects fail each time they touch them, until a change
//! from outside ends them (docs/adr/index.md#0159):
//! a remote that can't be reached or refuses, another git's lock of the index, a folder that is
//! gone or no repository, a full disk, and a git that is not there or too old. Each fails with the
//! error an executor finds by what is there: `Remote.Failed`, `Repository.Locked`,
//! `Repository.Missing` and `Git.Missing`; a full disk and a git too old fail as `Git.Failed`
//! (docs/adr/index.md#0165). A git too old says
//! its version, which ends the start
//! (docs/adr/index.md#0162). The world holds which causes are on (`World.remote_trouble` and the
//! rest), the executor fails an effect one touches (`lasting` of executor.zig), and a command that
//! meets one at a stage of its own fails there (`indexFree` and `reachRemote` of repository.zig).

const std = @import("std");
const gitdesk_app = @import("gitdesk_app");
const t = gitdesk_app.t;
const repo_file = @import("repository.zig");
const World = repo_file.World;
const Repo = repo_file.Repo;

/// The git the fake is: where it is, and its version, new enough or too old.
pub const git_program = "/usr/bin/git";
const git_version: t.Version = .{ .major = 2, .minor = 54, .patch = 0 };
const old_git_version: t.Version = .{ .major = 2, .minor = 34, .patch = 1 };

/// What `Git.Version` answers while git is there.
pub fn version(world: *const World) t.GitVersion {
    const old = world.git_trouble == .too_old;
    return .{ .program = git_program, .version = if (old) old_git_version else git_version };
}

/// The causes that last, numbered as `toggleCause` takes them: a seed's histories hold the numbers,
/// so a cause is added at the end.
const Cause = enum(u8) {
    unreachable_host,
    refuses,
    locked,
    disk_full,
    git_missing,
    git_too_old,
    not_repository,
    gone,
};

/// How many causes that last there are.
pub const causes = std.enums.values(Cause).len;

/// Where no cause that lasts is on, the one numbered `which`, less than `causes`, begins, the
/// repository's of `repo`; where one is, it ends, and the folder that was gone comes back.
pub fn toggleCause(world: *World, repo: *Repo, which: u8) void {
    const on = world.remote_trouble != null or world.git_trouble != null or world.disk_full or
        repo.locked or repo.away != null;
    if (on) {
        world.remote_trouble = null;
        world.git_trouble = null;
        world.disk_full = false;
        repo.locked = false;
        repo.away = null;
        return;
    }
    switch (@as(Cause, @fromBackingInt(which))) {
        .unreachable_host => world.remote_trouble = .unreachable_host,
        .refuses => world.remote_trouble = .refuses,
        .locked => repo.locked = true,
        .disk_full => world.disk_full = true,
        .git_missing => world.git_trouble = .missing,
        .git_too_old => world.git_trouble = .too_old,
        .not_repository => repo.away = .not_repository,
        .gone => repo.away = .gone,
    }
}
