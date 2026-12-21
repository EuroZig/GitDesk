//! The executor of the fake git: how an effect the simulator asks for is run, the way its executor
//! runs it, which the function of its area performs (`effects.zig`); how a cause that lasts fails it
//! first (`causes.zig`), the questions git asks, and what an effect the simulator fails or cancels
//! left (docs/adr/index.md#0159).

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const gitdesk_app = @import("gitdesk_app");
const M = gitdesk_app.M;
const t = gitdesk_app.t;
const eql = gitdesk_app.eql;
const optionalEql = gitdesk_app.optionalEql;
const repo_file = @import("repository.zig");
const World = repo_file.World;
const S = repo_file.S;
const Error = World.Error;
const Repo = repo_file.Repo;
const conflictAt = repo_file.conflictAt;
const detached = repo_file.detached;
const mainOf = repo_file.mainOf;
const changed = repo_file.changed;
const unchange = repo_file.unchange;
const stashOfCommit = repo_file.stashOfCommit;
const tipOf = repo_file.tipOf;
const refIn = repo_file.refIn;
const setRef = repo_file.setRef;
const dropRef = repo_file.dropRef;
const linkNamed = repo_file.linkNamed;
const upstreamIn = repo_file.upstreamIn;
const has = repo_file.has;
const issues_file = @import("issues.zig");
const commands = @import("commands.zig");
const effects = @import("effects.zig");
const causes = @import("causes.zig");
const outside = @import("outside.zig");

/// Whether `effect` reads the repository, or changes nothing a status holds: the saved state,
/// git's config and the platform.
pub fn keepsStatus(effect: M.Effect) bool {
    return switch (effect) {
        .@"Git.Status", .@"Git.Diff", .@"Git.Log", .@"Git.Compare", .@"Git.TopLevel", .@"Git.Locate" => true,
        // The link to the command line tool is outside every repository.
        .@"CommandLineTool.Install" => true,
        // It writes the objects of the merge it works out, which no status reads.
        .@"Git.MergeTree" => true,
        .@"Git.Reflog", .@"Git.Refs" => true,
        // The objects of a commit, which no status reads.
        .@"Git.Files", .@"Git.FileContent", .@"Git.Blame", .@"Git.StashEntryFiles" => true,
        // The sizes of the files a commit takes, read before it changes anything.
        .@"Git.LargeFiles" => true,
        .@"Git.Authors", .@"Git.AuthorWeeks" => true,
        .@"Git.Version", .@"Git.RepositorySettings", .@"Git.Identity", .@"Git.SetGlobalConfig" => true,
        .@"Git.Trust" => true,
        // The keys are outside every repository.
        .@"Git.SigningKeys" => true,
        // The issues are kept apart from the working tree, the index and the refs a status reads. A
        // sync fetches their refs alone, with `--no-tags --no-write-fetch-head`, as git-native-issuez
        // does: no tag, no branch of a remote and no time of a fetch changes.
        .@"Git.Issues", .@"Git.CreateIssue", .@"Git.EditIssue", .@"Git.EditMilestone", .@"Git.SyncIssues" => true,
        .@"Git.IssueCommits" => true,
        .@"Git.NamingCommits" => true,
        .@"State.Read", .@"State.Welcomed", .@"State.Open", .@"State.Forget", .@"State.Rename" => true,
        .@"State.Relocate" => true,
        .@"State.ShowDiffs", .@"State.Settings", .@"State.PromptOff", .@"State.Windows" => true,
        .@"State.HistoryOptions" => true,
        .@"State.TagsToPush", .@"State.PinnedBranches", .@"State.RepositoryGroups" => true,
        .@"Clipboard.Copy", .@"External.Open", .@"Folder.Trash", .@"External.Programs" => true,
        // A diff tool reads the versions it compares.
        .@"Git.CompareTools", .@"Git.DiffTool" => true,
        // The file a commit is written to is one the save panel picked outside the world's
        // repositories.
        .@"External.SaveAs", .@"Git.Archive", .@"Git.FormatPatch" => true,
        // So is the file the log is written to.
        .@"Log.Write" => true,
        // So are the changes, which a temporary index of its own takes; the file a patch is read
        // from is one the open panel picked there, which the world doesn't hold.
        .@"External.PickFile", .@"Git.ChangesPatch" => true,
        // So is the folder the open panel picked as the one a repository was moved to.
        .@"External.PickFolder" => true,
        else => false,
    };
}

/// An effect that changes what a status holds is about to change the repository of the
/// call's subject: the status read since is no longer its.
pub fn changing(world: *World, effect: M.Effect, call: u64, subject: ?M.Subject) void {
    if (keepsStatus(effect)) return;
    // A clone and a new repository make one where none is: in a folder that holds one, git refuses
    // them, and the repository stays as it was, its status read since with it. So does the answer
    // to a clone's question, which the clone goes on with, and to a question of a command that
    // changes nothing a status holds, a sync of the issues.
    if (effect == .@"Git.Clone" or effect == .@"Git.Init") return;
    if (effect == .@"Git.Answer") if (commandAnswered(world, call)) |command| {
        if (command == .@"Git.Clone" or keepsStatus(command)) return;
    };
    const path = (subject orelse return).repository orelse return;
    if (world.find(path)) |repo| commands.sharersChanged(world, repo, false);
}

/// Runs the effect `job` waits for, the way its executor does.
pub fn execute(world: *World, a: Allocator, comptime effect: M.Effect, job: *S.Job) !M.ResultOf(effect) {
    const request = @field(job.request.effect.?, @tagName(effect));
    world.changes += 1;
    // Told to stop, a read or a command that talks to a remote is killed, as the executors kill it;
    // a command that writes runs to its end
    // (docs/adr/0237-a-call-of-a-window-that-closes-hears-how-its-effect-ended.md). A transfer may
    // be killed halfway, and leaves what one the simulator cancels leaves (`leaveWork`).
    const call = job.request.call.id;
    if (job.told_to_stop and killedWhenStopped(effect)) {
        const cause = @tagName(effect) ++ " was told to stop";
        if (comptime transfers(effect)) try leaveKilled(world, a, effect, job, cause);
        // The answer's git is killed with the command that waited for it.
        if (effect == .@"Git.Answer") dropWaiting(world, call);
        return job.fail(.Cancelled, cause);
    }
    // Giving up refuses the question and waits for git's end: it runs no git of its own.
    if (comptime effect == .@"Git.GiveUp") return dropWaiting(world, call);
    changing(world, effect, call, job.request.subject);
    if (try lasting(world, a, effect, request, job.request.subject, job)) |lasted| {
        if (effect == .@"Git.Status") commands.unread(world, request.worktree);
        if (effect == .@"Git.Answer") dropWaiting(world, call);
        return job.fail(lasted.name, lasted.cause);
    }
    // git asks, and waits for the answer (ADR 0252).
    if (comptime M.ResultOf(effect) == t.RemoteEnd) {
        const asked = question(world, effect, request, call, job.aimedAt(Aim)) catch |e| return switch (e) {
            error.Failed => job.fail(world.failed_with, world.cause),
            error.Rejected => unreachable,
            else => |other| other,
        };
        if (asked) |prompt| {
            job.endAs(aimOf(prompt));
            return .{ .prompt = prompt };
        }
    }
    world.in_flight = &outside.changeOutside;
    defer world.in_flight = null;
    // Something outside may change the repository once the command started. A clone and a new
    // repository run in no repository: one their folder holds stays as it was (`changing`), and so
    // does the answer a clone goes on with. Nor does an effect that keeps the status, the answer
    // that goes on with one among them, which reads no status after it to see such a change.
    const makes = effect == .@"Git.Clone" or effect == .@"Git.Init";
    const goes_on: ?M.Effect = if (effect == .@"Git.Answer") commandAnswered(world, call) else null;
    const in_repository = goes_on != .@"Git.Clone";
    const keeps = keepsStatus(effect) or if (goes_on) |command| keepsStatus(command) else false;
    const of_subject = if (job.request.subject) |s| s.repository else null;
    if (!keeps and !makes) if (in_repository) if (of_subject) |path| {
        if (world.find(path)) |repo| try commands.midway(world, a, repo, effect, 0);
    };
    const ran = if (comptime effect == .@"Git.Answer")
        answered(world, a, request, call, job.request.subject)
    else
        effects.run(world, a, effect, request, job.request.subject);
    world.in_flight = null;
    try commands.settleSubject(world, job.request.subject);
    return ran catch |e| return switch (e) {
        error.Failed => job.fail(
            world.lockedAfter(if (job.request.subject) |s| s.repository else null),
            world.cause,
        ),
        error.Rejected => job.fail(.@"Git.PushRejected", "the remote has newer commits"),
        else => |other| other,
    };
}

/// Whether the executor of `effect` kills its git when it is told to stop, by a cancel, a close or
/// a quit: a read, and a command that talks to a remote. The others run to their end. The
/// executors say the same (`stoppingOf` of src/exec/executors.zig), which fake_git_test.zig holds.
pub fn killedWhenStopped(effect: M.Effect) bool {
    return switch (effect) {
        .@"State.Read",
        .@"Git.Version",
        .@"Git.Identity",
        .@"Git.Status",
        .@"Git.TopLevel",
        .@"Git.Locate",
        .@"Git.Diff",
        .@"Git.Log",
        .@"Git.Compare",
        .@"Git.MergeTree",
        .@"Git.Reflog",
        .@"Git.Refs",
        .@"Git.Files",
        .@"Git.FileContent",
        .@"Git.Blame",
        .@"Git.Authors",
        .@"Git.AuthorWeeks",
        .@"Git.RepositorySettings",
        .@"Git.SigningKeys",
        .@"Git.Issues",
        .@"Git.IssueCommits",
        .@"Git.NamingCommits",
        .@"Git.Clone",
        .@"Git.Fetch",
        .@"Git.Push",
        .@"Git.Pull",
        .@"Git.SubmoduleUpdate",
        .@"Git.SubmoduleAdd",
        .@"Git.SyncIssues",
        .@"Git.Answer",
        .@"Git.CompareTools",
        .@"Git.DiffTool",
        .@"Git.MergeTool",
        => true,
        else => false,
    };
}

// ---- the causes that last (docs/adr/index.md#0159) ----

/// How `effect` with `request` fails where a cause that lasts touches it: the error an executor
/// finds by what is there, and git's words; null where none does
/// (docs/adr/index.md#0165). A write the full disk
/// fails leaves what it did, as one the simulator fails does (`leaveWork`), by the seed, where it
/// is the effect of the simulator's `job`.
pub fn lasting(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
    job: ?*S.Job,
) !?S.Rt.OpError {
    const repo: ?*Repo = if (subject) |s| if (s.repository) |path| world.find(path) else null else null;
    const name = @tagName(effect);
    const of_git = comptime std.mem.startsWith(u8, name, "Git.");
    if (of_git) if (world.git_trouble) |trouble| switch (trouble) {
        .missing => return .{ .name = .@"Git.Missing", .cause = "git was not found at " ++ causes.git_program },
        // An old git tells its version, and knows no option of a newer one.
        .too_old => if (effect != .@"Git.Version")
            return .{ .name = .@"Git.Failed", .cause = "error: unknown option `end-of-options'" },
    };
    // The repository the effect runs in: the subject's, or the one a status reads. A clone, a new
    // repository and the top of a working tree are about a folder, which need hold none: what is
    // there decides how they go (`run`), as the executors find no working tree of theirs.
    const in: ?*Repo = switch (effect) {
        .@"Git.Status" => world.find(request.worktree),
        .@"Git.Init", .@"Git.Clone", .@"Git.TopLevel", .@"Git.Locate" => null,
        else => repo,
    };
    const in_folder = of_git or comptime std.mem.startsWith(u8, name, "File.");
    if (in_folder) if (in) |r| if (r.away) |away| {
        if (away == .gone) return .{
            .name = .@"Repository.Missing",
            .cause = try a.print("git could not be started in {s}: it doesn't exist", .{r.path}),
        };
        if (of_git) return .{
            .name = .@"Repository.Missing",
            .cause = "fatal: not a git repository (or any of the parent directories): .git",
        };
    };
    // These take the lock of the index first. The others that write it find it at the stage
    // they write it, once what they refuse before is refused and where they have something to
    // do: a switch, a checkout, a reset, a merge and a pull's merge, a rebase, a pick, a revert,
    // a reorder, a squash, a continue, giving up and a branch deletion's switch (`indexFree`).
    // Any command of git that fails while the lock is held is `Repository.Locked`, as the
    // executor finds it (`World.lockedAfter`), and the commands that
    // talk to a remote find one that fails (`reachRemote`).
    const writes_index = switch (effect) {
        .@"Git.Add", .@"Git.ResetIndex", .@"Git.Commit", .@"Git.ResetHard" => true,
        // Lines staged are applied to the index; lines discarded to the working tree alone.
        .@"Git.Apply" => request.action == .stage,
        .@"Git.RestoreFiles" => true,
        // A stash only on a branch (ADR 0247), and a pop only of a stash git's stack holds: the
        // executor refuses the others before git is asked
        // (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
        .@"Git.StashPush", .@"Git.StashFiles" => if (repo) |r|
            !std.mem.eql(u8, r.branch, repo_file.detached)
        else
            true,
        .@"Git.StashPop" => if (repo) |r| repo_file.stashOfCommit(r, request.sha) != null else true,
        // An undo of a file git holds no conflict of changes nothing, and takes no lock.
        .@"Git.ResolveFile" => request.choice != .undo,
        // git adds the file the tool saved.
        .@"Git.MergeTool" => true,
        else => false,
    };
    if (writes_index) if (repo) |r| if (r.locked) return try repo_file.locked(a, r);
    const writes = switch (effect) {
        .@"State.Read", .@"Git.Version", .@"Git.Identity", .@"Git.RepositorySettings" => false,
        .@"Git.Issues", .@"Git.IssueCommits", .@"Git.NamingCommits" => false,
        .@"Clipboard.Copy", .@"External.Open", .@"Folder.Trash", .@"External.Programs" => false,
        .@"External.SaveAs", .@"External.PickFile", .@"External.PickFolder" => false,
        .@"Git.CompareTools", .@"Git.DiffTool" => false,
        .@"Git.Status", .@"Git.Diff", .@"Git.Log", .@"Git.Compare", .@"Git.TopLevel" => false,
        .@"Git.Locate" => false,
        // It writes the objects of its merge, and a disk that is full makes it foresee nothing, as
        // any failure of its git does (`fake_git/commands.zig`).
        .@"Git.MergeTree" => false,
        .@"Git.Reflog", .@"Git.Refs", .@"Git.Files", .@"Git.FileContent", .@"Git.Blame" => false,
        .@"Git.Authors", .@"Git.AuthorWeeks" => false,
        else => true,
    };
    // A full disk is told from another failure by git's words alone: it stays `Git.Failed`.
    if (writes and world.disk_full) {
        var hasher: std.hash.Wyhash = .init(world.seed);
        hasher.update(name);
        hasher.update(std.mem.asBytes(&world.version));
        var prng: std.Random.DefaultPrng = .init(hasher.final());
        const failure: S.Rt.OpError = .{ .name = .@"Git.Failed", .cause = "No space left on device" };
        if (job) |j| try leaveWork(world, a, effect, j, failure, prng.random());
        return failure;
    }
    return null;
}

// ---- git's questions (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md) ----

/// The key ssh asks the passphrase of, and the host it asks whether to trust, in the world's
/// questions.
const asked_key = "/Users/ada/.ssh/id_ed25519";
const asked_host = "example.com";

/// The ends of a command that talks to a remote that a round of an exploration may aim it at:
/// git's question of each kind (`S.World.of`). A command aimed at one asks it where its request
/// says its call can, in a session that asks or not.
pub const Aim = enum { credentials, passphrase, host, other };

/// The ends `effect` may be aimed at: a question of each kind for a command that talks to a
/// remote, none for the others and for the answer, which asks again as ssh does.
pub fn aims(comptime effect: M.Effect) []const Aim {
    if (comptime M.ResultOf(effect) != t.RemoteEnd or effect == .@"Git.Answer") return &.{};
    return comptime std.enums.values(Aim);
}

/// The end of a question `prompt` is.
fn aimOf(prompt: t.GitPrompt) Aim {
    return switch (prompt) {
        .credentials => .credentials,
        .passphrase => .passphrase,
        .host => .host,
        .other => .other,
    };
}

/// What git asks of the command `effect` with `request`, of the call `call`, and then waits: null
/// where it asks nothing. It asks only where the request says its call can (`mayAsk`), as the
/// executors give a command the helper, and there the question `aim` names, or, in a session that
/// asks (`World.asks`), one drawn by the seed and the call: none, or one of each kind. Handed an
/// answer (`Git.Answer`), the command asks again where ssh does: a passphrase that is wrong, three
/// times in all, and the passphrase of the key after a host trusted; a refused password and a
/// third wrong passphrase fail it as `Remote.Failed`, with git's words.
pub fn question(
    world: *World,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    call: u64,
    aim: ?Aim,
) Error!?t.GitPrompt {
    if (comptime effect == .@"Git.Answer") {
        const waiting = waitingOf(world, call) orelse return null;
        waiting.answers += 1;
        const drawn = drawFor(world, call, waiting.answers);
        switch (waiting.prompt) {
            .credentials => if (drawn % 4 == 0) {
                dropWaiting(world, call);
                const refused = "fatal: Authentication failed for 'https://{s}/'";
                return world.failAs(.@"Remote.Failed", refused, .{asked_host});
            },
            .passphrase => if (drawn % 3 == 0) {
                if (waiting.answers >= 3) {
                    dropWaiting(world, call);
                    return world.failAs(.@"Remote.Failed", "git@{s}: Permission denied (publickey).", .{asked_host});
                }
                return waiting.prompt;
            },
            // ssh asks for the passphrase of the key once the host is trusted, now and then.
            .host => if (drawn % 2 == 0) {
                waiting.prompt = .{ .passphrase = .{ .key = asked_key } };
                waiting.answers = 0;
                return waiting.prompt;
            },
            .other => {},
        }
        return null;
    }
    const may_ask = switch (effect) {
        .@"Git.BranchDelete" => request.deleteRemote and request.mayAsk,
        else => request.mayAsk,
    };
    if (!may_ask) return null;
    const drawn = drawFor(world, call, 0) ^ std.hash.Wyhash.hash(world.seed, @tagName(effect));
    const kind: Aim = aim orelse if (!world.asks) return null else switch (drawn % 5) {
        0 => return null,
        1 => .credentials,
        2 => .passphrase,
        3 => .host,
        else => .other,
    };
    const prompt: t.GitPrompt = switch (kind) {
        .credentials => .{ .credentials = .{
            .host = asked_host,
            .username = if (drawn / 5 % 2 == 0) "ada" else null,
        } },
        .passphrase => .{ .passphrase = .{ .key = asked_key } },
        .host => .{ .host = .{ .host = asked_host, .keyType = "ED25519", .fingerprint = "SHA256:abcDEF+12/x" } },
        .other => .{ .other = .{ .text = "Verification code: " } },
    };
    // A command of the call that still waited was given up as this one began.
    dropWaiting(world, call);
    const w = world.w();
    try world.waiting.append(w, .{
        .call = call,
        .request = uim.typed.clone(w, @unionInit(M.Request, @tagName(effect), request)),
        .prompt = prompt,
    });
    return prompt;
}

/// The command of the call `call` that waited for `request`, an answer, runs: it ends as it does
/// where nothing asks. With none waiting, the answer fails as the executors fail it.
pub fn answered(world: *World, a: Allocator, request: t.Answer, call: u64, subject: ?M.Subject) Error!t.RemoteEnd {
    const waiting = waitingOf(world, call) orelse return effects.run(world, a, .@"Git.Answer", request, subject);
    const command = waiting.request;
    dropWaiting(world, call);
    switch (command) {
        inline else => |asked, effect| {
            if (comptime M.ResultOf(effect) != t.RemoteEnd or effect == .@"Git.Answer") unreachable;
            return effects.run(world, a, effect, asked, subject);
        },
    }
}

/// The command the call `call` keeps waiting, if one does.
fn waitingOf(world: *World, call: u64) ?*repo_file.Asking {
    for (world.waiting.items) |*waiting| if (waiting.call == call) return waiting;
    return null;
}

/// The command an answer of the call `call` goes on with: the one it keeps waiting, if one does.
fn commandAnswered(world: *World, call: u64) ?M.Effect {
    return std.meta.activeTag((waitingOf(world, call) orelse return null).request);
}

/// The command the call `call` keeps waiting ends, if one does.
fn dropWaiting(world: *World, call: u64) void {
    for (world.waiting.items, 0..) |waiting, i| if (waiting.call == call) {
        _ = world.waiting.swapRemove(i);
        return;
    };
}

/// A number for the question of the call `call` after `answers` answers, by the session's seed.
fn drawFor(world: *const World, call: u64, answers: u8) u64 {
    var hasher: std.hash.Wyhash = .init(world.seed);
    hasher.update(std.mem.asBytes(&call));
    hasher.update(std.mem.asBytes(&answers));
    return hasher.final();
}

// ---- what an effect the simulator fails or cancels left ----

/// A command that talks to a remote: a clone, a fetch, a pull, a push or a sync of the issues.
fn transfers(effect: M.Effect) bool {
    return switch (effect) {
        .@"Git.Clone", .@"Git.Fetch", .@"Git.Pull", .@"Git.Push", .@"Git.SyncIssues" => true,
        else => false,
    };
}

/// A transfer of `job` told to stop was killed at a stage drawn by the seed, the effect and how far
/// the session went: it leaves what one the simulator cancels leaves (`leaveWork`), nothing, all
/// of it or what it did halfway. Where a cause that lasts fails it before it reaches the remote,
/// as a git that is not there, a folder that is gone, a remote that can't be reached or a full
/// disk, it leaves nothing.
fn leaveKilled(world: *World, a: Allocator, comptime effect: M.Effect, job: *S.Job, cause: []const u8) !void {
    if (world.git_trouble != null or world.remote_trouble != null or world.disk_full) return;
    if (job.request.subject) |s| if (s.repository) |path| if (world.find(path)) |repo| {
        if (repo.away != null) return;
    };
    var hasher: std.hash.Wyhash = .init(world.seed);
    hasher.update(@tagName(effect));
    hasher.update(std.mem.asBytes(&world.version));
    hasher.update(std.mem.asBytes(&world.next_sha));
    var prng: std.Random.DefaultPrng = .init(hasher.final());
    try leaveWork(world, a, effect, job, .of(.Cancelled, cause), prng.random());
}

/// What the effect `job` waits for left, which the simulator fails with `failure` or whose call
/// it cancels (docs/adr/index.md#0159). An
/// effect that changes things has stages, and what it left is drawn among them: nothing, all
/// of it, or what a command that stops halfway leaves. One that only reads leaves nothing.
pub fn leaveWork(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    job: *S.Job,
    failure: S.Rt.OpError,
    random: std.Random,
) !void {
    const request = @field(job.request.effect.?, @tagName(effect));
    const subject = job.request.subject;
    world.changes += 1;
    changing(world, effect, job.request.call.id, subject);
    const repo: ?*Repo = if (subject) |s| if (s.repository) |path| world.find(path) else null else null;
    switch (effect) {
        // A read cancelled is one the user stopped, not one that failed.
        .@"Git.Status" => if (failure.name != .Cancelled) commands.unread(world, request.worktree),
        .@"Git.Diff", .@"Git.Log", .@"Git.Compare", .@"Git.MergeTree", .@"Git.TopLevel", .@"Git.Locate" => {},
        .@"Git.Reflog", .@"Git.Refs", .@"Git.Files", .@"Git.FileContent", .@"Git.Blame" => {},
        .@"Git.StashEntryFiles" => {},
        .@"Git.Authors", .@"Git.AuthorWeeks" => {},
        // The link is made, or not at all.
        .@"CommandLineTool.Install" => {},
        .@"Git.Version", .@"Git.RepositorySettings", .@"Git.Identity", .@"State.Read" => {},
        .@"Git.SigningKeys" => {},
        .@"Git.Issues", .@"Git.IssueCommits" => {},
        .@"Git.NamingCommits" => {},
        // The library writes an issue or a milestone in one transaction of its refs: none, or all of
        // it.
        .@"Git.CreateIssue", .@"Git.EditIssue", .@"Git.EditMilestone" => if (random.boolean()) {
            _ = effects.run(world, a, effect, request, subject) catch |e| switch (e) {
                error.Failed, error.Rejected => {},
                else => |other| return other,
            };
        },
        // The file is written, then the issues of a state renamed in one transaction of their refs:
        // nothing, the file alone, or all of it.
        .@"Git.EditWorkflowStates" => if (random.uintLessThan(u8, 3) != 0) {
            const left: t.WorkflowStatesEdit = if (random.boolean()) .{ .states = request.states } else request;
            _ = effects.run(world, a, effect, left, subject) catch |e| switch (e) {
                error.Failed, error.Rejected => {},
                else => |other| return other,
            };
        },
        // The file is written, then this clone's trust in git's config: nothing, the file alone, or
        // all of it.
        .@"Git.EditMirrors" => if (repo) |r| if (random.uintLessThan(u8, 3) != 0) {
            commands.editMirrors(world, a, r, request, random.boolean()) catch |e| switch (e) {
                error.Failed, error.Rejected => {},
                else => |other| return other,
            };
        },
        // A sync that did nothing, merged the remote's issues and pushed none, or did all of it.
        .@"Git.SyncIssues" => if (repo) |r| switch (random.uintLessThan(u8, 3)) {
            0 => {},
            1 => if (world.remoteOf(r.git, request.branch)) |link| if (world.remoteAt(link.url)) |remote| {
                if (remote.issues) |theirs| {
                    const ours = try commands.issuesOf(world, r);
                    issues_file.merge(world.w(), ours, theirs, link.name) catch |e| switch (e) {
                        error.OutOfMemory => return error.OutOfMemory,
                        else => {},
                    };
                }
            },
            else => try allOf(world, a, effect, request, subject),
        },
        .@"Clipboard.Copy", .@"External.Open", .@"Folder.Trash", .@"External.Programs" => {},
        // git, ended while the merge tool is open, puts the file back as the conflict left it, and
        // adds nothing.
        .@"Git.CompareTools", .@"Git.DiffTool", .@"Git.MergeTool" => {},
        // A file written halfway is outside the world.
        .@"External.SaveAs", .@"Git.Archive", .@"Git.FormatPatch", .@"Log.Write" => {},
        .@"External.PickFile", .@"External.PickFolder", .@"Git.ChangesPatch" => {},
        // git applies a patch to the working tree whole or not at all, and `git am` that stops is
        // given up.
        .@"Git.ApplyPatch" => {},
        // The saved state takes the place of the old one only once it is written whole, as
        // the store renames it into place: a write that failed leaves the old one.
        .@"State.Welcomed", .@"State.Open", .@"State.Forget", .@"State.Rename", .@"State.Relocate" => {},
        .@"State.ShowDiffs", .@"State.Settings", .@"State.PromptOff", .@"State.Windows" => {},
        .@"State.HistoryOptions" => {},
        .@"State.TagsToPush", .@"State.PinnedBranches", .@"State.RepositoryGroups" => {},
        // The repository's own name set, and not its email: git sets one at a time.
        .@"Git.SetLocalConfig" => if (repo) |r| if (request.identity) |who| if (random.boolean()) {
            const main = mainOf(r);
            // The email is read before the identity is set, which a literal assigned to it sets first.
            const email = if (main.local_identity) |was| was.email else "";
            main.local_identity = .{ .name = try world.keep(who.name), .email = email };
        },
        // Whether commits are signed set, and not the rest: git sets one key at a time.
        .@"Git.SetLocalSigning" => if (repo) |r| if (request.signing) |signing| if (random.boolean()) {
            const main = mainOf(r);
            var was = main.local_signing orelse t.Signing{};
            was.commits = signing.commits;
            main.local_signing = was;
        },
        // A commit a hook refused: the index stays as it was. git applies a patch whole or not
        // at all.
        .@"Git.Commit", .@"Git.Apply", .@"Git.ResolveFile" => {},
        // Files restored that reached some of them, those the last commit has.
        .@"Git.RestoreFiles" => if (repo) |r| for (request.paths) |path| {
            if (world.inHead(r, path) and conflictAt(r.conflicts.items, path) == null and random.boolean())
                unchange(r, path);
        },
        // A clone or a new repository whose folder is there, empty or half filled. A cancelled
        // clone's folder goes, as the executor deletes it.
        .@"Git.Clone", .@"Git.Init" => if (failure.name != .Cancelled) switch (random.uintLessThan(u8, 3)) {
            0 => {},
            1 => try commands.leave(world, request.path, .empty),
            else => if (effect == .@"Git.Clone") try commands.leave(world, request.path, .half),
        },
        // A worktree whose folder is there, which git doesn't list.
        .@"Git.WorktreeAdd" => if (random.boolean()) try commands.leave(world, request.path, .half),
        // A fetch that got the commits of the remotes before the one it stopped at, and of that one
        // or not, and a pull that fetched and merged nothing.
        .@"Git.Fetch" => if (repo) |r| switch (request.remotes) {
            .ofBranch => if (world.remoteOf(r.git, request.branch)) |link| {
                if (random.boolean()) try commands.fetchNow(world, r, link);
            },
            .named => |name| if (repo_file.linkNamed(r.git, name)) |link| {
                if (random.boolean()) try commands.fetchedOne(world, r, link);
            },
            .all => {
                const links = try commands.linksByName(a, r.git);
                const reached = random.uintAtMost(usize, links.len);
                for (links[0..reached]) |link| try commands.fetchedOne(world, r, link);
            },
        },
        .@"Git.Pull" => if (repo) |r| if (world.remoteOf(r.git, request.branch)) |link| {
            if (random.boolean()) try commands.fetchNow(world, r, link);
        },
        // A push that sent the tags and not the branch.
        .@"Git.Push" => if (repo) |r| if (if (request.to) |to|
            linkNamed(r.git, to.remote)
        else
            world.remoteOf(r.git, request.branch)) |link| if (random.boolean())
        {
            if (world.remoteAt(link.url)) |remote| if (refIn(r.git.branches.items, request.branch)) |tip| {
                _ = try commands.sendTags(world, a, r, remote, tip);
            };
        },
        // A discard that reached some of its files: the index is that of the last commit.
        .@"Git.ResetHard", .@"Git.Clean" => if (repo) |r| {
            var i: usize = 0;
            while (i < r.changes.items.len) {
                const change = r.changes.items[i];
                const untracked = change.kind == .new and !world.inIndex(r, change.path);
                const named = if (effect == .@"Git.Clean")
                    untracked and (request.paths == null or has(request.paths.?, change.path))
                else
                    !untracked;
                if (named and random.boolean()) unchange(r, change.path) else i += 1;
            }
            if (effect == .@"Git.ResetHard") commands.resetIndex(r);
        },
        // A stash pop that brought back some of its files and kept the stash.
        .@"Git.StashPop" => if (repo) |r| if (stashOfCommit(r, request.sha)) |place| {
            const stash = &r.git.stashes.items[place];
            const brought_back = random.uintLessThan(usize, stash.files.items.len + 1);
            for (stash.files.items[0..brought_back]) |file| {
                if (!changed(r, file.path)) try commands.bringBack(world, r, stash, file);
            }
        },
        // A stash made, with the changes still in the working tree, and the branch's older one
        // not dropped yet.
        .@"Git.StashPush" => if (repo) |r| {
            const made = random.boolean() and r.changes.items.len != 0 and tipOf(r) != null;
            if (made and !eql(r.branch, repo_file.detached))
                try world.putAway(r, r.changes.items, .{ .marked = r.branch });
        },
        // The same, of the files named.
        .@"Git.StashFiles" => if (repo) |r| {
            const some = try commands.changesOf(world, r, request.paths);
            const made = random.boolean() and some.len != 0 and tipOf(r) != null;
            if (made and !eql(r.branch, repo_file.detached)) try world.putAway(r, some, .{ .marked = r.branch });
        },
        // git applies a patch whole or not at all.
        .@"Git.StashRestoreFile" => {},
        // A cherry-pick that picked the first commit and waits with the rest.
        .@"Git.CherryPick" => if (repo) |r| if (random.boolean() and request.shas.len > 1) {
            const first: M.RequestOf(effect) = .{ .shas = request.shas[0..1], .branch = request.branch };
            const ended = effects.run(world, a, effect, first, subject) catch |e| switch (e) {
                error.Failed, error.Rejected => return commands.settleSubject(world, subject),
                else => |other| return other,
            };
            if (ended.inTheWay.len != 0) return commands.settleSubject(world, subject);
            if (r.operation == null) r.operation = .cherryPick;
        },
        // A rebase that applied its commits and waits, for a continue to end it.
        .@"Git.Rebase", .@"Git.Reorder", .@"Git.Squash", .@"Git.Merge" => if (repo) |r| if (random.boolean()) {
            const rebases = switch (effect) {
                .@"Git.Merge" => request.strategy == .rebase,
                else => true,
            };
            const was = tipOf(r);
            const branch = r.branch;
            effects.run(world, a, effect, request, subject) catch |e| switch (e) {
                error.Failed, error.Rejected => return commands.settleSubject(world, subject),
                else => |other| return other,
            };
            // The branch names the commit it named until the rebase is done, and HEAD the last
            // commit picked.
            const now = tipOf(r);
            if (rebases and r.operation == null and r.conflicts.items.len == 0 and !optionalEql(was, now)) {
                if (!eql(branch, detached)) if (was) |sha| try setRef(world.w(), &r.git.branches, branch, sha);
                try commands.detachAt(world, r, now);
                r.orig_head = was;
                r.operation = .rebase;
            }
        },
        // The remote's branch deleted, and the local one kept.
        .@"Git.BranchDelete" => if (repo) |r| switch (random.uintLessThan(u8, 3)) {
            0 => {},
            1 => if (request.deleteRemote) if (upstreamIn(r.git, request.branch)) |up| {
                if (linkNamed(r.git, up.remote)) |link| if (world.remoteAt(link.url)) |remote| {
                    dropRef(&remote.branches, up.merge);
                    dropRef(&link.tracking, up.merge);
                };
            },
            else => try allOf(world, a, effect, request, subject),
        },
        // The command that waited for the answer ends with it, having changed nothing: git asks
        // before it fetches or sends anything (ADR 0252).
        .@"Git.Answer", .@"Git.GiveUp" => dropWaiting(world, job.request.call.id),
        // Done whole, or not at all: the saved state is written whole or not at all.
        else => if (random.boolean()) try allOf(world, a, effect, request, subject),
    }
    try commands.settleSubject(world, subject);
}

/// `effect` did all it does, though it is reported as failed.
fn allOf(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
) !void {
    _ = effects.run(world, a, effect, request, subject) catch |e| switch (e) {
        error.Failed, error.Rejected => {},
        else => |other| return other,
    };
}
