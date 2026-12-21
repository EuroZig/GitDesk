//! The effects of the issues the fake git performs, which the library of the issues reads and
//! writes (`issues.zig`): the issues read, the commits that may be related to one, an issue made
//! and changed, the milestones, the workflow states, the mirrors, and the sync with a remote.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const gitdesk_app = @import("gitdesk_app");
const M = gitdesk_app.M;
const t = gitdesk_app.t;
const eql = gitdesk_app.eql;
const World = @import("repository.zig").World;
const commands = @import("commands.zig");
const Error = World.Error;
const repo_file = @import("repository.zig");
const Repo = repo_file.Repo;
const mainOf = repo_file.mainOf;
const infoOf = repo_file.infoOf;
const tipOf = repo_file.tipOf;
const issues_file = @import("issues.zig");
const refusals = @import("gitdesk_machine").refusals;
const issuez = @import("issuez");

pub fn perform(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
) Error!M.ResultOf(effect) {
    switch (effect) {
        // The issues the worktrees of the repository share, which the library reads.
        .@"Git.Issues" => {
            const repo = try world.subjectRepo(subject);
            const store = repo.git.issues orelse try issues_file.empty(a, world.seed);
            try issues_file.holdConfig(world.w(), store, try world.workingText(a, repo, issues_file.config_file));
            const read = issues_file.read(a, store, commands.issuesRemote(world, repo), repo.git) catch |e| switch (e) {
                error.OutOfMemory => return error.OutOfMemory,
                else => return world.fail("the issues of {s} can't be read: {s}", .{
                    repo.path,
                    issuez.errors.describe(e) orelse @errorName(e),
                }),
            };
            const before = &repo.git.issues_answered;
            const known = for (before.items) |was| {
                if (uim.typed.eql(was, read)) break true;
            } else false;
            if (!known) try before.append(world.w(), uim.typed.clone(world.w(), read));
            return read;
        },
        // The commits of the history of a commit by its sha that may be related to an issue.
        .@"Git.IssueCommits" => {
            const git = (try world.subjectRepo(subject)).git;
            const from = world.commitOf(request.from) orelse
                return world.fail("fatal: bad revision '{s}'", .{request.from});
            const found = try world.related(a, from, request);
            const commits = try a.alloc(t.CommitInfo, found.commits.len);
            for (commits, found.commits) |*info, c| info.* = try infoOf(a, git, c, false);
            if (commits.len == 0) return .{};
            return .{ .fixedBy = if (found.fixed) |c| c.sha else null, .commits = commits };
        },
        // The commits of the history of a commit by its sha whose messages may name the issues the
        // graph shows; a request that names nothing to find runs no git.
        .@"Git.NamingCommits" => {
            const git = (try world.subjectRepo(subject)).git;
            if (request.prefixes.len == 0 and request.numbers.len == 0) return .{};
            const from = world.commitOf(request.from) orelse
                return world.fail("fatal: bad revision '{s}'", .{request.from});
            const found = try world.naming(a, from, request);
            const commits = try a.alloc(t.CommitInfo, found.len);
            for (commits, found) |*info, c| info.* = try infoOf(a, git, c, false);
            return .{ .commits = commits };
        },
        // A new issue of the repository, by whom git's identity names: where it names no one, git
        // says so, as for a commit, once the library asks for it, after what it checks first.
        .@"Git.CreateIssue" => {
            const repo = try world.subjectRepo(subject);
            const store = try commands.issuesAt(world, a, repo);
            // What the library refuses is said in its words, which the executor fails with as its
            // own, so that another git's lock of the index doesn't make it `Repository.Locked`.
            const made = issues_file.create(world.w(), store, request, issueWriter(world, repo)) catch |e| switch (e) {
                error.OutOfMemory => return error.OutOfMemory,
                error.IdentityUnknown => {
                    try world.identified(repo);
                    unreachable;
                },
                else => return world.refuse("{s}", .{issuez.errors.describe(e) orelse @errorName(e)}),
            };
            return .{ .id = try a.dupe(u8, made.id) };
        },
        .@"Git.EditIssue" => {
            const repo = try world.subjectRepo(subject);
            const store = try commands.issuesAt(world, a, repo);
            const head = if (request.change == .closedByHead) tipOf(repo) else null;
            issues_file.edit(world.w(), store, request, issueWriter(world, repo), head) catch |e| switch (e) {
                error.OutOfMemory => return error.OutOfMemory,
                error.IdentityUnknown => {
                    try world.identified(repo);
                    unreachable;
                },
                error.VersionMismatch => return world.failAs(.@"Issue.Changed", "{s}", .{
                    issuez.errors.describe(e).?,
                }),
                else => return world.refuse("{s}", .{issuez.errors.describe(e) orelse @errorName(e)}),
            };
        },
        // The milestones a milestone waits for; or refused in the library's words, with nothing
        // written.
        .@"Git.EditMilestone" => {
            const repo = try world.subjectRepo(subject);
            const store = try commands.issuesAt(world, a, repo);
            issues_file.editMilestone(world.w(), store, request, issueWriter(world, repo)) catch |e| switch (e) {
                error.OutOfMemory => return error.OutOfMemory,
                error.IdentityUnknown => {
                    try world.identified(repo);
                    unreachable;
                },
                else => return world.refuse("{s}", .{issuez.errors.describe(e) orelse @errorName(e)}),
            };
        },
        // The workflow states written to the working tree's `.gitissuez`, a change of it git lists,
        // and the issues of a state renamed moved; or refused, with nothing written.
        .@"Git.EditWorkflowStates" => {
            const repo = try world.subjectRepo(subject);
            const store = try commands.issuesAt(world, a, repo);
            const was = issues_file.configOf(store);
            const wrote = issues_file.editWorkflowStates(world.w(), store, request, issueWriter(world, repo));
            // The file is written first, and stays where the issues' write fails after it.
            if (issues_file.configOf(store)) |now| {
                if (was == null or !eql(was.?, now)) try world.writeText(repo, issues_file.config_file, now);
            }
            const refused = wrote catch |e| switch (e) {
                error.OutOfMemory => return error.OutOfMemory,
                error.IdentityUnknown => {
                    try world.identified(repo);
                    unreachable;
                },
                else => return world.refuse("{s}", .{issuez.errors.describe(e) orelse @errorName(e)}),
            };
            if (refused) |refusal| return world.failAs(refusals.workflowError(refusal.reason), "{s}", .{refusal.name});
        },
        // The mirrors written to the working tree's `.gitissuez`, a change of it git lists, and this
        // clone's trust in them; or refused, with nothing written.
        .@"Git.EditMirrors" => try commands.editMirrors(world, a, try world.subjectRepo(subject), request, true),
        // The issues synced with the remote a fetch of the request's branch uses, as the library
        // syncs them: the remote's merged, and the repository's pushed there.
        .@"Git.SyncIssues" => {
            const repo = try world.subjectRepo(subject);
            const link = world.remoteOf(repo.git, request.branch) orelse
                return world.refuse("the repository has no remote", .{});
            try world.reachRemote(link.url);
            const remote = world.remoteAt(link.url) orelse return world.failAs(
                .@"Remote.Failed",
                "fatal: '{s}' does not appear to be a git repository",
                .{link.url},
            );
            const local = try commands.issuesOf(world, repo);
            const theirs = remote.issues orelse try issues_file.empty(world.w(), world.seed);
            remote.issues = theirs;
            issues_file.sync(world.w(), local, theirs, link.name) catch |e| switch (e) {
                error.OutOfMemory => return error.OutOfMemory,
                else => return world.refuse("{s}", .{issuez.errors.describe(e) orelse @errorName(e)}),
            };
            return .{};
        },
        else => @compileError(@tagName(effect) ++ " is no effect of the issues"),
    }
}

/// Who writes an issue of `repo`, now: whom git's identity names, or no one, with no name and no
/// email, which the library finds when it asks for an identity, as it asks git.
fn issueWriter(world: *World, repo: *Repo) t.Author {
    var who = world.madeBy(repo);
    const named = mainOf(repo).local_identity orelse world.identity;
    if (named == null or named.?.name.len == 0 or named.?.email.len == 0) {
        who.name = "";
        who.email = "";
    }
    return who;
}
