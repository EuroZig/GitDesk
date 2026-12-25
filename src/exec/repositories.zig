//! The executors of the app's state and its repositories: the saved state
//! (store.zig), git's version, the identity and the signing in git's global config, the
//! status of a repository, where the top of a working tree is and what a branch or a revision
//! names there, and a new repository.

const std = @import("std");
const Io = std.Io;
const shared = @import("shared.zig");
const disk = @import("disk.zig");
const status_of = @import("status.zig");
const git = @import("git.zig");
const signing = @import("signing.zig");
const Work = @import("work.zig").Work;
const t = shared.t;

/// The state of the last session.
pub fn readState(work: *Work) !t.SavedState {
    const saved = try work.x.store.read(work.arena, work.io);
    return .{
        .welcomeCompleted = saved.welcomeCompleted,
        .repositories = saved.repositories,
        .windows = try saved.windowsToOpen(work.arena),
        .issuesLayouts = saved.issuesLayouts,
        .aliases = saved.aliases,
        .remoteUrls = saved.remoteUrls,
        .diff = saved.diff,
        .history = saved.history,
        .worktrees = saved.worktrees,
        .settings = saved.settings,
        .tagsToPush = saved.tagsToPush,
        .pinnedBranches = saved.pinnedBranches,
        .repositoryGroups = saved.repositoryGroups,
    };
}

/// The git the settings name, and its version as `git --version` prints it. It decides nothing
/// of it: whether it is new enough is the app core's
/// (docs/adr/index.md#0162).
pub fn readVersion(work: *Work) !t.GitVersion {
    try work.inGlobalConfig();
    const said = try work.run.line(&.{"--version"});
    const program = work.x.git.program;
    const version = git.parseVersion(said) orelse
        return work.run.fail("the version of the git at {s} can't be read: it says \"{s}\"", .{ program, said });
    return .{ .program = try work.arena.dupe(u8, program), .version = version };
}

/// The name and the email of git's global config, none if it has neither, the branch a new
/// repository starts on, if it names one, and how it signs.
pub fn readIdentity(work: *Work) !t.MaybeIdentity {
    try work.inGlobalConfig();
    const name = try configValue(work, .userName);
    const email = try configValue(work, .userEmail);
    const branch = try configValue(work, .initDefaultBranch);
    return .{
        .identity = if (name.len == 0 and email.len == 0) null else .{ .name = name, .email = email },
        .defaultBranch = if (branch.len == 0) null else branch,
        .signing = try signing.configured(&work.run, .global) orelse .{},
    };
}

/// A value of git's global config, empty if it is not set.
fn configValue(work: *Work, key: t.ConfigKey) ![]const u8 {
    return try work.run.configLine(&.{ "config", "--global", "--get", signing.nameOf(key) }) orelse "";
}

/// Writes a value of git's global config; an empty key to sign with, or kind of it, is unset.
pub fn setGlobalConfig(work: *Work, value: t.ConfigValue) !void {
    try work.inGlobalConfig();
    try signing.write(&work.run, .global, value.key, value.value);
}

/// Adds the folder `folder` to those git trusts though another user owns them, `safe.directory` of
/// git's global config: a value more, beside those it holds.
pub fn trust(work: *Work, folder: []const u8) !void {
    try work.inGlobalConfig();
    _ = try work.run.out(&.{ "config", "--global", "--add", "safe.directory", folder });
}

/// A fresh status of the working tree `read.worktree`. A folder that is not the top of a working
/// tree has none. The folder of `read.repository`, as git names it, is named as the list names it
/// (docs/adr/0244-the-main-worktree-is-named-as-the-list-names-it.md). A repository git refuses
/// as another user's has none either (`Work.otherOwner`).
pub fn readStatus(work: *Work, read: t.StatusRead) !t.Status {
    return snapshotOf(work, read) catch |e| return work.otherOwner(e);
}

fn snapshotOf(work: *Work, read: t.StatusRead) !t.Status {
    const path = read.worktree;
    try work.in(path);
    // What a run watching this working tree saw so far is in this read.
    work.watcher.reading(work.io, path);
    // The folder as git names it, without the links on the way to it; none where it can't be
    // resolved, as where it is gone.
    const real = if (!std.fs.path.isAbsolute(read.repository))
        null
    else
        disk.realPath(work.arena, work.io, read.repository) catch |e| switch (e) {
            error.OutOfMemory => return e,
            else => null,
        };
    const listed: status_of.Named = .{ .git = real, .named = read.repository };
    const version = work.x.nextVersion();
    const commits: @import("history.zig").Span = .{ .limit = read.commits, .order = read.order };
    const totals = &work.x.totals;
    var status = try status_of.snapshot(&work.run, version, path, listed, commits, read.tags, read.counted, totals);
    // Of the branches pinned, those the repository lacks are gone (ADR 0293).
    status.gonePinned = try status_of.gonePinned(work.arena, status.branches, read.pinned);
    return status;
}

/// The top of the working tree that holds the folder `path`; none where git refuses its repository
/// as another user's (`Work.otherOwner`).
pub fn topLevel(work: *Work, path: []const u8) !t.Path {
    // The folder may be inside the working tree: git looks above it.
    work.run = work.run.in(path);
    const top = work.run.line(&.{ "rev-parse", "--show-toplevel" }) catch |e| return work.otherOwner(e);
    return .{ .path = top };
}

/// The working tree that holds the folder or the file `asked.path`, and in it the branch or the
/// commit `asked.ref` (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md). A
/// path in no working tree, or one that is not there, is found in none and fails nothing; so is
/// one in a repository git refuses as another user's, which the dialog that adds it then says.
pub fn locate(work: *Work, asked: t.LocateRequest) !t.Located {
    const folder = folderOf(work, asked.path) orelse return .{};
    const top = (topLevel(work, folder) catch |e| switch (e) {
        error.GitFailed, error.OtherOwner => return .{},
        else => return e,
    }).path;
    if (top.len == 0) return .{};
    // A file is named from the top by the folder that holds it, as git names that folder.
    const prefix = if (asked.look == .file and folder.len != asked.path.len)
        try work.run.line(&.{ "rev-parse", "--show-prefix" })
    else
        null;
    work.run = work.run.in(top);
    var found: t.Located = .{ .top = top, .main = try mainOf(work) };
    if (prefix) |from_top| {
        const typed = try std.mem.concat(work.arena, u8, &.{ from_top, std.fs.path.basename(asked.path) });
        found.file = try trackedName(work, typed);
    }
    const ref = asked.ref orelse return found;
    switch (asked.look) {
        .folder, .file => {},
        .branch => {
            const name = try std.mem.concat(work.arena, u8, &.{ "refs/heads/", ref });
            found.branch = try work.run.hasRef(name);
        },
        .commit => {
            const sha = try work.run.commitOf(ref) orelse return found;
            found.sha = sha;
            found.inHead = try work.run.succeeds(&.{ "merge-base", "--is-ancestor", sha, "HEAD" });
            if (!found.inHead) found.holders = try holdersOf(work, sha);
        },
    }
    return found;
}

/// The file `typed`, named from the top, as git's index names it: on a disk that ignores case the
/// name typed may differ in case from the one git tracks, whose blob a blame asks for. The name
/// typed where git tracks it as typed, tracks no file of that name in any case, or tracks several.
fn trackedName(work: *Work, typed: []const u8) ![]const u8 {
    // The folders of `typed` are git's already (`--show-prefix`); its last part is as typed.
    const spec = try std.mem.concat(work.arena, u8, &.{ ":(top,literal,icase)", typed });
    const listed = try work.run.out(&.{ "ls-files", "-z", "--full-name", "--", spec });
    var names = std.mem.tokenizeScalar(u8, listed, 0);
    const first = names.next() orelse return typed;
    if (names.next() != null) return typed;
    return first;
}

/// The folder git is to look in for `path`: the path itself where it is a folder, else the folder
/// of the file; null where nothing is there.
fn folderOf(work: *Work, path: []const u8) ?[]const u8 {
    if (!std.fs.path.isAbsolute(path)) return null;
    const stat = Io.Dir.cwd().statFile(work.io, path, .{}) catch return null;
    if (stat.kind == .directory) return path;
    return std.fs.path.dirname(path);
}

/// The folder of the main worktree, where the working tree the commands run in is a linked
/// worktree of it; null where it is the main one, or the repository has no working tree of its
/// own.
fn mainOf(work: *Work) !?[]const u8 {
    // git prints a line for each, in the order they are asked for.
    const named = try work.run.out(&.{ "rev-parse", "--path-format=absolute", "--git-common-dir", "--git-dir" });
    var lines = std.mem.tokenizeAny(u8, named, "\r\n");
    const common = lines.next() orelse return null;
    const own = lines.next() orelse common;
    if (std.mem.eql(u8, common, own)) return null;
    if (!std.mem.eql(u8, std.fs.path.basename(common), ".git")) return null;
    return std.fs.path.dirname(common);
}

/// The local branches that hold the commit `sha`, by their names.
fn holdersOf(work: *Work, sha: []const u8) ![]const []const u8 {
    return work.run.lines(&.{ "branch", "--format=%(refname:short)", "--contains", sha });
}

/// Makes the folder `path` a repository, on the branch `init.defaultBranch` of the global config
/// names, else on `t.new_repository_branch`; the top of its working tree as git names it.
pub fn initialize(work: *Work, path: []const u8) !t.Path {
    const cwd = Io.Dir.cwd();
    const dot_git = try std.fs.path.join(work.arena, &.{ path, ".git" });
    if (cwd.access(work.io, dot_git, .{})) |_| {
        return work.run.fail("{s} already holds a repository", .{path});
    } else |_| {}
    try work.inGlobalConfig();
    const configured = try configValue(work, .initDefaultBranch);
    const branch = if (configured.len == 0) t.new_repository_branch else configured;
    try work.makeFolder(path);
    try work.inNew(path);
    const setting = try std.mem.concat(work.arena, u8, &.{ signing.nameOf(.initDefaultBranch), "=", branch });
    _ = try work.run.out(&.{ "-c", setting, "init", "--quiet" });
    return .{ .path = try work.run.line(&.{ "rev-parse", "--show-toplevel" }) };
}
