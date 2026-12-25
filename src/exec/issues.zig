//! The executors of the issues a repository keeps under `refs/issues/`: git-native-issuez's module
//! `issuez` reads and writes them, over `GitProcess`, which runs the git of the settings with the
//! environment of the working tree of the call's subject
//! (docs/adr/0286-issues-are-an-area-of-the-window.md). A read and a sync stop once the call is
//! told to; a write runs to its end. A sync talks to the remote as a fetch and a push do, and asks
//! through the askpass helper as they do. The module `gitdesk_issues` (src/issues.zig) turns what
//! was read into the machine's types and a request into the library's write, and nothing of the
//! library's leaves this file.

const std = @import("std");
const issuez = @import("issuez");
const gitdesk_issues = @import("gitdesk_issues");
const shared = @import("shared.zig");
const remote_file = @import("remote.zig");
const Work = @import("work.zig").Work;
const t = shared.t;
const refusals = @import("gitdesk_machine").refusals;

const GitProcess = issuez.GitProcess;

/// The issues and milestones of the repository of the call's subject (`t.Issues`), with how many
/// are not pushed to the remote a fetch of the current branch uses.
pub fn read(work: *Work) !t.Issues {
    var git = try open(work, .read);
    defer git.close();
    const remote = try remote_file.remoteNamed(work, try work.run.currentBranch());
    return gitdesk_issues.read(GitProcess, work.arena, &git, remote) catch |e|
        failed(work, e, git.lastStderr(), .read);
}

/// A new issue of the repository of the call's subject, by whom git's identity names (`t.NewIssue`).
pub fn create(work: *Work, request: t.NewIssue) !t.CreatedIssue {
    var git = try open(work, .write);
    defer git.close();
    return gitdesk_issues.create(GitProcess, work.arena, &git, request) catch |e|
        failed(work, e, git.lastStderr(), .write);
}

/// A change of an issue of the repository of the call's subject, by whom git's identity names
/// (`t.IssueEdit`). A close by HEAD names the commit HEAD names, by its sha.
pub fn edit(work: *Work, request: t.IssueEdit) !void {
    var git = try open(work, .write);
    defer git.close();
    const head = if (request.change == .closedByHead) try work.run.commitOf("HEAD") else null;
    return gitdesk_issues.edit(GitProcess, work.arena, &git, request, head) catch |e|
        failed(work, e, git.lastStderr(), .write);
}

/// A change of a milestone of the repository of the call's subject, by whom git's identity names
/// (`t.MilestoneEdit`): the milestones it waits for.
pub fn editMilestone(work: *Work, request: t.MilestoneEdit) !void {
    var git = try open(work, .write);
    defer git.close();
    return gitdesk_issues.editMilestone(GitProcess, work.arena, &git, request) catch |e|
        failed(work, e, git.lastStderr(), .write);
}

/// The workflow states of the work tree's `.gitissuez` of the repository of the call's subject, and
/// the issues of a state renamed moved to its new name, by whom git's identity names
/// (`t.WorkflowStatesEdit`). What it refuses, it refuses before it writes anything, with the error
/// of its reason and the name it refuses as its cause (`refusals`).
pub fn editWorkflowStates(work: *Work, request: t.WorkflowStatesEdit) !void {
    var git = try open(work, .write);
    defer git.close();
    const refused = gitdesk_issues.editWorkflowStates(GitProcess, work.arena, &git, request) catch |e|
        return failed(work, e, git.lastStderr(), .write);
    const refusal = refused orelse return;
    return work.refuse(refusals.workflowError(refusal.reason), refusal.name);
}

/// The mirrors of the work tree's `.gitissuez` of the repository of the call's subject, as
/// `git issue mirror add` and `remove` write them, and this clone's trust in those added, changed
/// and removed (`t.MirrorsEdit`). What it refuses, it refuses before it writes anything, with the
/// error of its reason and the name it refuses as its cause (`refusals`).
pub fn editMirrors(work: *Work, request: t.MirrorsEdit) !void {
    var git = try open(work, .write);
    defer git.close();
    const refused = gitdesk_issues.editMirrors(GitProcess, work.arena, &git, request) catch |e|
        return failed(work, e, git.lastStderr(), .write);
    const refusal = refused orelse return;
    return work.refuse(refusals.mirrorError(refusal.reason), refusal.name);
}

/// Syncs the issues of the repository of the call's subject with the remote a fetch of
/// `request.branch` uses, as `git issue sync` does: it merges what the remote has, and pushes
/// (`t.FetchRequest`). git runs with the environment a fetch has, the askpass helper among it where
/// the call may ask, in a session of its own, and is killed with what it started, ssh among it, once
/// the call is told to stop. Its progress is the phase the library is in, which the core words.
pub fn sync(work: *Work, request: t.FetchRequest) !void {
    var git = try open(work, .sync);
    defer git.close();
    const remote = try remote_file.remoteOf(work, request.branch);
    try work.talksTo(remote);
    var told: Told = .{ .work = work };
    const progress: issuez.sync.Progress = .{ .context = &told, .phase = Told.phase };
    return gitdesk_issues.sync(GitProcess, work.arena, &git, remote, progress) catch |e|
        failed(work, e, git.lastStderr(), .sync);
}

/// Where a sync is, as its progress says it: the library's phase is the machine's of the same name.
const Told = struct {
    work: *Work,

    fn phase(context: *anyopaque, at: issuez.sync.Phase) void {
        const told: *Told = @ptrCast(@alignCast(context));
        const phase_of: t.IssuesSyncPhase = switch (at) {
            inline else => |p| @field(t.IssuesSyncPhase, @tagName(p)),
        };
        told.work.job.progress(.{ .@"Git.SyncIssues" = .{ .phase = phase_of } });
    }
};

const Access = enum { read, write, sync };

/// The library's backend over the working tree of the call's subject; a read's and a sync's stop
/// once the call is told to, and a sync's git runs in a session of its own, whose processes a kill
/// ends with it.
fn open(work: *Work, access: Access) !GitProcess {
    try work.inSubject();
    const cancel = if (access == .write) null else &work.job.cancelled;
    var git = GitProcess.open(work.io, work.x.git.gpa, .{
        .path = work.repository.?,
        .environ_map = work.run.env.?,
        .git = work.x.git.program,
        .timeouts = timeoutsOf(access),
        .cancel = cancel,
        .no_terminal = access == .sync,
    }) catch |e| return failed(work, e, "", access);
    // Open checks the flag and keeps it not: each request of git after it does.
    git.cancel = cancel;
    return git;
}

/// The library's limits on git, its defaults but for a sync's fetch and push: those end by Cancel
/// alone, as a fetch and a push of GitDesk's do, for they may wait on the person's answer or a slow
/// remote.
/// A limit of centuries is none, and its deadline, which the library adds to the clock's now, is
/// far from overflowing.
fn timeoutsOf(access: Access) GitProcess.Timeouts {
    return switch (access) {
        .read, .write => .{},
        .sync => .{ .network = .fromNanoseconds(std.math.maxInt(i64)) },
    };
}

/// The error of the work a failure of the library is: one of git, which `Work.failure` makes the
/// machine's by what is there after it, or one the library words. Where git names no one to write
/// as, git said so, and that is the failure, as a commit's is.
fn failed(work: *Work, e: anyerror, said: []const u8, access: Access) anyerror {
    const r = &work.run;
    switch (e) {
        error.OutOfMemory, error.Canceled => return e,
        error.GitSpawnFailed => return r.notFound(),
        // A description edited since it was read (`expect_edits`).
        error.VersionMismatch => {
            r.cause = issuez.errors.describe(e).?;
            r.git_failed = false;
            return error.IssueChanged;
        },
        error.GitFailed, error.IdentityUnknown => if (said.len != 0) {
            r.cause = try work.arena.dupe(u8, std.mem.trim(u8, said, " \t\r\n"));
            r.git_failed = true;
            return error.GitFailed;
        },
        // A fetch or a push of the sync failed: git says why, as for a fetch of GitDesk's.
        error.FetchFailed, error.PushFailed => {
            r.cause = try work.arena.dupe(u8, std.mem.trim(u8, said, " \t\r\n"));
            r.git_failed = true;
            return error.RemoteFailed;
        },
        error.GitTimedOut => if (access == .sync) {
            r.cause = issuez.errors.describe(e) orelse "git took too long, and was stopped";
            r.git_failed = false;
            return error.RemoteFailed;
        },
        else => {},
    }
    const why = issuez.errors.describe(e) orelse return e;
    return switch (access) {
        .read => r.fail("the issues of {s} can't be read: {s}", .{ work.repository.?, why }),
        .write, .sync => r.fail("{s}", .{why}),
    };
}

// A sync's fetch and push wait as long as the call goes on, and the rest keep the library's limits.
// A sync that runs for ten minutes is not waited for here: the library stops git at the deadline of
// the limit it is handed, which this holds.
test "a sync's fetch and push have no limit but Cancel, and the rest the library's" {
    const defaults: GitProcess.Timeouts = .{};
    const century: std.Io.Duration = .fromSeconds(100 * 365 * 24 * 60 * 60);
    const synced = timeoutsOf(.sync);
    try std.testing.expect(synced.network.nanoseconds > century.nanoseconds);
    // The deadline the library takes of it, the clock's now and the limit, holds in its integer.
    const now: std.Io.Timestamp = .{ .nanoseconds = std.math.maxInt(i64) };
    try std.testing.expect(now.addDuration(synced.network).nanoseconds > now.nanoseconds);
    try std.testing.expectEqual(defaults.command, synced.command);
    try std.testing.expectEqual(defaults.request, synced.request);
    try std.testing.expectEqual(defaults.transfer, synced.transfer);
    for ([_]Access{ .read, .write }) |access| try std.testing.expectEqual(defaults, timeoutsOf(access));
}

// The machine's check of a workflow state's name and its English words are the library's: what the
// dialog Edit Columns refuses on a row, the executor refuses as the library would.
test "a workflow state's name is one the library takes, in the library's words" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const words = @import("gitdesk_machine").words;
    const said = words.say(arena.allocator(), .english, .workflow_state_invalid, .{ .name = "x" });
    try std.testing.expect(std.mem.find(u8, said, issuez.settings.workflow_states_rule) != null);
    const long: [65]u8 = @splat('x');
    const names = [_][]const u8{
        "",    "ready", "in-progress", "a1",      "1a",        "-a",        "Ready", "in progress",
        "a_b", "done",  "review-2",    "ready\n", long[0..64], long[0..65],
    };
    for (names) |name| try std.testing.expectEqual(issuez.format.fields.isSlug(name), t.isWorkflowState(name));
}

// What the dialog Edit Mirrors refuses of a row's name and alias, the executor refuses as the library
// would, and a forge picked is one of the library's.
test "a mirror's name is one the library takes, and its forges the library's" {
    const long: [65]u8 = @splat('x');
    const names = [_][]const u8{
        "", "github", "gh", "Codeberg", "my-forge2", "2forge", "-x", "a_b", "a b", "a.b", long[0..64], long[0..65],
    };
    for (names) |name| try std.testing.expectEqual(issuez.repo_config.validMirrorName(name), t.isMirrorName(name));
    const Forge = issuez.import.contract.Forge;
    const names_of = @typeInfo(t.MirrorForge).@"enum".field_names;
    try std.testing.expectEqual(@typeInfo(Forge).@"enum".field_names.len, names_of.len);
    inline for (names_of) |name| _ = @field(Forge, name);
}
