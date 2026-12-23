//! One effect on its way through its executor: where its git commands run, what it shares with
//! the others, and the error of the machine a failure of it is
//! (docs/architecture-executors.md).

const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const shared = @import("shared.zig");
const git = @import("git.zig");
const store = @import("store.zig");
const disk = @import("disk.zig");
const askpass = @import("askpass.zig");
const watcher = @import("watcher.zig");
const lfs_patterns = @import("lfs_patterns.zig");
const M = shared.M;
const t = shared.t;
const Job = shared.Job;

/// The git folder of the working tree at `tree`, as its `.git` says: that folder, or the one a
/// `.git` file names, as a linked worktree's does (`gitdir: <path>`). Null where there is none.
fn gitFolder(io: Io, arena: Allocator, tree: []const u8) ?[]const u8 {
    const cwd = Io.Dir.cwd();
    const dot_git = std.fs.path.join(arena, &.{ tree, ".git" }) catch return null;
    const stat = cwd.statFile(io, dot_git, .{}) catch return null;
    if (stat.kind == .directory) return dot_git;
    const text = cwd.readFileAlloc(io, dot_git, arena, .limited(64 * 1024)) catch return null;
    const prefix = "gitdir: ";
    const line = std.mem.trimEnd(u8, text, "\r\n");
    if (!std.mem.startsWith(u8, line, prefix)) return null;
    const named = line[prefix.len..];
    const folder = if (std.fs.path.isAbsolute(named)) named else std.fs.path.join(arena, &.{ tree, named }) catch
        return null;
    cwd.access(io, folder, .{}) catch return null;
    return folder;
}

/// A file of the git folder that names paths to git (`Work.pathspecFile`).
pub const PathspecFile = struct {
    path: []const u8,
    /// `--pathspec-from-file=<path>`, which names it to git, with `--pathspec-file-nul` after it.
    option: []const u8,

    pub fn delete(file: PathspecFile, io: Io) void {
        Io.Dir.cwd().deleteFile(io, file.path) catch {};
    }
};

/// One effect on its way through its executor.
pub const Work = struct {
    x: *shared.Shared,
    /// The runs of `Folder.Watch`, which a status read is counted for.
    watcher: *watcher.Watcher,
    job: *Job,
    io: Io,
    /// Lives as long as the job; the result is allocated here.
    arena: Allocator,
    /// The git commands of the work. Once the work is in a repository, they run there.
    run: git.Run,
    /// The working tree the work is in.
    repository: ?[]const u8 = null,
    /// The command the work is, where it may ask: its git asks the person through the helper.
    command: ?*askpass.Command = null,
    /// The error of the machine the work refused its request with (`refuse`).
    refused: ?M.Error = null,
    /// The folder of the repository, as git names it, that git refused as another user's
    /// (`otherOwner`).
    other_owner: ?[]const u8 = null,

    /// What the work ends with where `e` ended it: `error.OtherOwner` where a command of git
    /// failed as git refuses the repository of the folder the commands run in as another user's,
    /// else `e`. It is found by what git does there, not by its words (docs/adr/index.md#0165):
    /// git finds the top of the working tree with every folder trusted, and not without.
    pub fn otherOwner(work: *Work, e: anyerror) anyerror {
        if (e != error.GitFailed or !work.run.git_failed) return e;
        var r = work.run;
        const refused = r.exec(&.{ "rev-parse", "--show-toplevel" }) catch return e;
        if (refused.code == 0) return e;
        const trusted = r.exec(&.{ "-c", "safe.directory=*", "rev-parse", "--show-toplevel" }) catch return e;
        if (trusted.code != 0) return e;
        const folder = std.mem.trimEnd(u8, trusted.stdout, "\r\n");
        if (folder.len == 0) return e;
        work.other_owner = folder;
        return error.OtherOwner;
    }

    /// The work refuses its request, before it wrote anything, with the error `name` of the
    /// machine, whose cause is `what`, the name it refuses: the app core words the refusal.
    pub fn refuse(work: *Work, name: M.Error, what: []const u8) error{Refused} {
        work.refused = name;
        work.run.cause = what;
        work.run.git_failed = false;
        return error.Refused;
    }

    /// The git commands of the work run in the working tree at `path`, and
    /// nowhere else: git looks for no repository above it, and they fail where
    /// it is no working tree.
    pub fn in(work: *Work, path: []const u8) !void {
        try work.inNew(path);
        if (!git.ceilingHolds(path)) try work.run.atTop();
    }

    /// The git commands of the work run in the folder `path`, which may hold no repository yet, as
    /// in its working tree: git looks for no repository above it.
    pub fn inNew(work: *Work, path: []const u8) !void {
        work.run = work.run.confined(path, try work.environmentOf(path));
        work.repository = path;
    }

    /// The environment of git in the repository whose working tree is `path`: with the askpass
    /// helper, where the work may ask.
    pub fn environmentOf(work: *Work, path: []const u8) !*const std.process.Environ.Map {
        const base = try work.x.environments.of(work.io, path);
        const command = work.command orelse return base;
        return command.environment(base);
    }

    /// The work talks to the remote `name` of the repository it is in: a question of ssh of a host
    /// names the host of its URL.
    pub fn talksTo(work: *Work, name: []const u8) !void {
        const command = work.command orelse return;
        const output = try work.run.exec(&.{ "remote", "get-url", "--", name });
        if (output.code == 0) command.talksTo(std.mem.trimEnd(u8, output.stdout, "\r\n"));
    }

    /// The error of the machine an error of the work of `effect` is, and why; null for an error
    /// that is none of them, which `Executors.run` words as `Internal`, or a cancel.
    pub fn failure(
        work: *Work,
        comptime effect: M.Effect,
        e: anyerror,
    ) ?struct { name: M.Error, cause: []const u8, data: ?M.Failure = null } {
        return switch (e) {
            error.OtherOwner => .{
                .name = .@"Repository.OtherOwner",
                .cause = work.run.cause,
                .data = .{ .@"Repository.OtherOwner" = .{ .path = work.other_owner.? } },
            },
            error.GitNotFound => .{ .name = .@"Git.Missing", .cause = work.run.cause },
            error.LfsNotFound => .{ .name = .@"Lfs.Missing", .cause = work.run.cause },
            error.GitFailed => .{ .name = work.failureOf(effect, false), .cause = work.run.cause },
            error.RemoteFailed => .{ .name = work.failureOf(effect, true), .cause = work.run.cause },
            error.StateUnreadable => .{ .name = .@"Git.Failed", .cause = "the file of GitDesk's state can't be read" },
            error.Rejected => .{ .name = .@"Git.PushRejected", .cause = work.run.cause },
            error.IssueChanged => .{ .name = .@"Issue.Changed", .cause = work.run.cause },
            error.Refused => .{ .name = work.refused.?, .cause = work.run.cause },
            // A write of the saved state the disk refused fails as `run` fails any other error, with
            // `Internal`, and says which file and why in words (`store.whyNotWritten`).
            else => if (comptime writesState(effect)) written: {
                const why = store.whyNotWritten(e) orelse break :written null;
                const path = std.fs.path.join(work.arena, &.{ work.x.store.dir, store.file_name }) catch
                    break :written null;
                const cause = work.arena.print(disk.not_written, .{ path, why }) catch
                    break :written null;
                break :written .{ .name = .Internal, .cause = cause };
            } else null,
        };
    }

    /// Whether `effect` writes the saved state.
    fn writesState(comptime effect: M.Effect) bool {
        const name = @tagName(effect);
        return std.mem.startsWith(u8, name, "State.") and effect != .@"State.Read";
    }

    /// The error a failure of the work of `effect` ends with, as what is there after it says
    /// (docs/adr/index.md#0165): `Repository.Missing`
    /// where the working tree it runs in is not there or holds no repository; `Remote.Failed` where
    /// it failed in a command that talks to a remote (`talked`); `Repository.Locked` where a
    /// command git ran failed and the git folder holds `index.lock`; else `Git.Failed`. `Git.Init`
    /// makes the repository it runs in. Before a remote's and the lock, `Lfs.Missing` where the
    /// working tree stores files with Git LFS and the search path holds no `git-lfs`: git runs it
    /// as their filter and its hooks run it, in a clone's checkout and a push too.
    fn failureOf(work: *Work, comptime effect: M.Effect, talked: bool) M.Error {
        const tree = if (effect == .@"Git.Init") null else work.repository;
        const folder = if (tree) |path| gitFolder(work.io, work.arena, path) else null;
        if (tree != null and folder == null) return .@"Repository.Missing";
        if (tree) |path| if (work.run.git_failed and work.lfsMissing(path)) return .@"Lfs.Missing";
        if (talked) return .@"Remote.Failed";
        if (folder) |git_folder| if (work.run.git_failed and work.lockedIn(git_folder)) return .@"Repository.Locked";
        return .@"Git.Failed";
    }

    /// The git folder of the working tree the work is in holds `index.lock`, which makes git refuse
    /// what writes the index.
    pub fn indexLocked(work: *Work) bool {
        const tree = work.repository orelse return false;
        return work.lockedIn(gitFolder(work.io, work.arena, tree) orelse return false);
    }

    fn lockedIn(work: *Work, git_folder: []const u8) bool {
        const lock = std.fs.path.join(work.arena, &.{ git_folder, "index.lock" }) catch return false;
        Io.Dir.cwd().access(work.io, lock, .{}) catch return false;
        return true;
    }

    /// Git LFS is missing where the working tree `tree` needs it (`lfs_patterns.missingIn`); a
    /// working tree that can't be told of is taken not to.
    pub fn lfsMissing(work: *Work, tree: []const u8) bool {
        return lfs_patterns.missingIn(work.io, work.arena, work.run.git, tree) catch false;
    }

    /// The git commands of the work run in the working tree of the call's subject.
    pub fn inSubject(work: *Work) !void {
        const subject = work.job.subject orelse return work.run.fail("no repository is open", .{});
        try work.in(subject.repository orelse return work.run.fail("no repository is open", .{}));
    }

    /// The git commands of the work read and write git's global config: they
    /// run in the folder of the app's state, in no repository.
    pub fn inGlobalConfig(work: *Work) !void {
        const folder = work.x.store.dir;
        try work.makeFolder(folder);
        work.run = work.run.in(folder);
    }

    /// Makes the folder `path`, with the folders on the way to it, where they are missing; one the
    /// disk refuses fails with words that name it.
    pub fn makeFolder(work: *Work, path: []const u8) !void {
        Io.Dir.cwd().createDirPath(work.io, path) catch |e| {
            const why = disk.why(e, .make) orelse return e;
            return work.run.fail("the folder {s} can't be created, as {s}", .{ path, why });
        };
    }

    /// Writes `data` to the file at `path`, in place of what it held; one the disk refuses fails
    /// with words that name it as `named`, the path the person knows it by.
    pub fn write(work: *Work, path: []const u8, named: []const u8, data: []const u8) !void {
        Io.Dir.cwd().writeFile(work.io, .{ .sub_path = path, .data = data }) catch |e|
            return work.run.fail(disk.not_written, .{ named, disk.why(e, .write) orelse return e });
    }

    /// Writes `data` to the file `name` of the git folder, and returns its path, which the caller
    /// deletes; one the disk refuses fails with words that name `what` it holds.
    pub fn writeInGitFolder(work: *Work, name: []const u8, what: []const u8, data: []const u8) ![]const u8 {
        const r = &work.run;
        const where = try r.gitPath(name);
        Io.Dir.cwd().writeFile(work.io, .{ .sub_path = where, .data = data }) catch |e|
            return r.fail("{s} can't be written to {s}, as {s}", .{ what, where, disk.why(e, .write) orelse return e });
        return where;
    }

    /// Writes `paths` to the file `name` of the git folder, each after `magic` and ended by a NUL,
    /// as git reads a pathspec file with `--pathspec-file-nul`; the caller deletes it. git reads
    /// the paths from a file, so their number is not held to what the system takes as the
    /// arguments of a program.
    pub fn pathspecFile(work: *Work, name: []const u8, magic: []const u8, paths: []const []const u8) !PathspecFile {
        var text: std.Io.Writer.Allocating = .init(work.arena);
        for (paths) |path| try text.writer.print("{s}{s}\x00", .{ magic, path });
        const where = try work.writeInGitFolder(name, "the paths", text.written());
        return .{ .path = where, .option = try work.arena.print("--pathspec-from-file={s}", .{where}) };
    }

    /// What git printed of `args` run over `paths`, which it reads from the pathspec file `name` of
    /// the git folder (`pathspecFile`), deleted once git has run.
    pub fn outOverPaths(
        work: *Work,
        name: []const u8,
        args: []const []const u8,
        paths: []const []const u8,
    ) ![]const u8 {
        const file = try work.pathspecFile(name, "", paths);
        defer file.delete(work.io);
        const named = [_][]const u8{ file.option, "--pathspec-file-nul" };
        return work.run.out(try std.mem.concat(work.arena, []const u8, &.{ args, &named }));
    }

    /// The program `name` in the first folder of git's search path that has one that runs; null
    /// where none has.
    pub fn onSearchPath(work: *Work, name: []const u8) !?[]const u8 {
        return work.run.git.searched(work.io, work.arena, name);
    }

    /// What the program `argv` names printed, run with git's environment; null where it could not
    /// start or failed.
    pub fn printed(work: *Work, argv: []const []const u8) !?[]const u8 {
        const program: git.Program = .{ .argv = argv, .env = &work.run.git.env, .limit = 4 * 1024 * 1024 };
        return (try git.runProgram(work.arena, work.io, program) orelse return null).succeeded();
    }

    /// Stops the commands of the work when its call is cancelled, and
    /// reports the progress git prints.
    pub fn watch(work: *Work) void {
        work.run.stop = .{ .ctx = work.job, .ask = isCancelled };
        work.run.progress = .{ .ctx = work.job, .tell = tellProgress };
    }

    pub fn isCancelled(ctx: *anyopaque) bool {
        const job: *Job = @ptrCast(@alignCast(ctx));
        return job.isCancelled();
    }

    fn tellProgress(ctx: *anyopaque, progress: git.Progress) void {
        const job: *Job = @ptrCast(@alignCast(ctx));
        shared.tellProgress(job, .{ .phase = progress.phase, .percent = progress.percent });
    }
};
