//! The effects of the remotes the fake git performs: a clone, a remote set, renamed and
//! removed, and a fetch, a pull and a push.

const std = @import("std");
const Allocator = std.mem.Allocator;
const gitdesk_app = @import("gitdesk_app");
const M = gitdesk_app.M;
const t = gitdesk_app.t;
const eql = gitdesk_app.eql;
const World = @import("repository.zig").World;
const Error = World.Error;
const repo_file = @import("repository.zig");
const Repo = repo_file.Repo;
const Entry = repo_file.Entry;
const detached = repo_file.detached;
const mainOf = repo_file.mainOf;
const into = repo_file.into;
const tipOf = repo_file.tipOf;
const refIn = repo_file.refIn;
const linkNamed = repo_file.linkNamed;
const upstreamIn = repo_file.upstreamIn;
const diffTrees = repo_file.diffTrees;
const has = repo_file.has;
const pathsOf = repo_file.pathsOf;
const commands = @import("commands.zig");
const linksByName = commands.linksByName;

pub fn perform(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
) Error!M.ResultOf(effect) {
    switch (effect) {
        // A step of Git LFS that fails after git made the clone leaves it, and the end names the
        // step and git-lfs's words, as `lfs.installInClone` does.
        .@"Git.Clone" => {
            _ = try world.addNew(request.path, request.source);
            const step = world.remoteAt(request.source).?.lfs_fails orelse return .{};
            return .{ .lfsFailed = .{ .step = step, .cause = switch (step) {
                .install => "Hook already exists: pre-push\n\nTo resolve this, either:\n" ++
                    "  1: run `git lfs update --manual` for instructions on how to merge hooks.\n" ++
                    "  2: run `git lfs update --force` to overwrite your hook.",
                .pull => "batch response: Repository or object not found",
            } } };
        },
        // A URL gives the repository the remote of the request's name there, or sets the URL of
        // the one it has; no branch is published to it yet.
        .@"Git.SetRemote" => if (request.remoteUrl) |url| {
            const repo = try world.subjectRepo(subject);
            _ = try world.remoteOrNew(url);
            if (linkNamed(repo.git, request.remote)) |link| {
                link.url = try world.keep(url);
            } else _ = try world.linkFor(repo, request.remote, url);
        },
        // The remote takes its new name, with what git knew of its branches and the upstreams on
        // it; git refuses a name another remote has.
        .@"Git.RenameRemote" => {
            const repo = try world.subjectRepo(subject);
            const link = linkNamed(repo.git, request.remote) orelse
                return world.fail("error: No such remote: '{s}'", .{request.remote});
            if (linkNamed(repo.git, request.name) != null)
                return world.fail("error: remote {s} already exists.", .{request.name});
            repo_file.renameLink(repo.git, link, try world.keep(request.name));
        },
        // The remote goes, with what git knew of its branches and the upstreams on it.
        .@"Git.RemoveRemote" => {
            const repo = try world.subjectRepo(subject);
            if (!repo_file.removeLink(repo.git, request.remote))
                return world.fail("error: No such remote: '{s}'", .{request.remote});
        },
        // The remote of the branch, one by its name, which git doesn't find where the repository
        // has none of the name, or every one in the order of their names, as `git remote` lists
        // them, until one fails.
        .@"Git.Fetch" => {
            const repo = try world.subjectRepo(subject);
            switch (request.remotes) {
                .ofBranch => {
                    const link = world.remoteOf(repo.git, request.branch) orelse
                        return world.refuse("the repository has no remote", .{});
                    try commands.reachFetching(world, repo, link);
                    try commands.fetchNow(world, repo, link);
                },
                // git takes a name it doesn't know for the path of a repository, which is no
                // remote of the current branch: its fetch keeps `FETCH_HEAD`, as `fetchOne` says.
                .named => |name| {
                    const link = repo_file.linkNamed(repo.git, name) orelse return world.failAs(
                        .@"Remote.Failed",
                        "fatal: '{s}' does not appear to be a git repository",
                        .{name},
                    );
                    try commands.fetchOne(world, repo, link);
                },
                .all => for (try linksByName(a, repo.git)) |link| try commands.fetchOne(world, repo, link),
            }
        },
        // As the executor pulls, in two commands: the fetch, and then the merge of the upstream of
        // the current branch, which refuses without one, and may stop at a conflict.
        .@"Git.Pull" => {
            const repo = try world.subjectRepo(subject);
            const link = world.remoteOf(repo.git, request.branch) orelse
                return world.refuse("the repository has no remote", .{});
            const upstream = if (eql(repo.branch, detached)) null else upstreamIn(repo.git, repo.branch);
            const on_link = if (upstream) |up| eql(up.remote, link.name) else false;
            try commands.reachFetching(world, repo, link);
            try commands.fetchNow(world, repo, link);
            if (!on_link) {
                if (eql(repo.branch, detached)) return world.refuse("HEAD is on no branch", .{});
                return world.refuse("{s} has no upstream on {s} to pull from", .{ repo.branch, link.name });
            }
            // What the fetch brought, which the merge takes as FETCH_HEAD: a change from outside
            // between the two, which may remove the remote, leaves it.
            const fetched = refIn(link.tracking.items, upstream.?.merge);
            const url = link.url;
            // Between the fetch and the merge, which another git's lock fails where it brings
            // something (`mergeIn`).
            try commands.midway(world, a, repo, effect, 1);
            if (mainOf(repo).pull_rebases) try world.atRest(repo) else try world.atRestFor(repo);
            const theirs = fetched orelse return world.fail(
                "Your configuration specifies to merge with the ref 'refs/heads/{s}'\n" ++
                    "from the remote, but no such ref was fetched.",
                .{upstream.?.merge},
            );
            // Where the repository's config asks for a rebase, onto what was fetched, which git
            // refuses over a change of a file it tracks.
            if (mainOf(repo).pull_rebases) {
                try world.noTrackedChanges(repo, "rebase");
                try commands.rebaseOntoCommit(world, a, repo, effect, theirs, upstream.?.merge);
            } else {
                // A merge git would refuse over changes is not run: the pull ends with them, as
                // the executor's does.
                const in_the_way = try inTheWayOfMerge(world, a, repo, theirs);
                if (in_the_way.len != 0) return .{ .inTheWay = in_the_way };
                const summary = try a.print("Merge branch '{s}' of {s}{s}", .{
                    upstream.?.merge, url, try into(a, repo),
                });
                try world.mergeIn(a, repo, theirs, theirs, false, false, summary, "");
            }
        },
        .@"Git.Push" => {
            const repo = try world.subjectRepo(subject);
            // A push aimed by Push Branch goes to the remote it names, which the repository may
            // have lost since; another to the branch's own.
            const link = if (request.to) |to|
                linkNamed(repo.git, to.remote) orelse return world.refuse("the repository has no remote {s}", .{
                    to.remote,
                })
            else
                world.remoteOf(repo.git, request.branch) orelse return world.refuse("{s} has no remote", .{repo.path});
            const aimed = if (request.to) |to| to.branch else null;
            try commands.push(world, a, repo, link, request.branch, request.kind, request.tags, aimed);
        },
        else => @compileError(@tagName(effect) ++ " is no effect of the remotes"),
    }
    // A command that talks to a remote ended, and asked nothing.
    if (comptime M.ResultOf(effect) == t.RemoteEnd) return .{};
}

/// The changes of `repo` in the way of the merge of the commit `theirs`, as the executor tells
/// them (`inTheWayOfMerge` of src/exec/branches.zig): a change of a file that differs between the
/// commit the two have in common and `theirs`, and, for a merge that is no fast-forward, a change
/// in the index. On a branch with no commit, every file of `theirs` is written. None where HEAD
/// has `theirs`. Each file `mergeIn` would refuse to overwrite is among them, so a merge that runs
/// refuses none.
fn inTheWayOfMerge(world: *World, a: Allocator, repo: *Repo, theirs: []const u8) ![]const []const u8 {
    const to = world.commitOf(theirs) orelse return &.{};
    const ours = tipOf(repo);
    if (ours) |tip| if (try world.isAncestor(a, theirs, tip)) return &.{};
    const fast_forward = if (ours) |tip| try world.isAncestor(a, tip, theirs) else true;
    const from: []const Entry = if (ours) |tip|
        if (fast_forward) world.commitOf(tip).?.tree else if (try world.mergeBase(a, tip, theirs)) |b| b.tree else &.{}
    else
        world.headTree(repo);
    const written = try pathsOf(a, try diffTrees(a, from, to.tree));
    var in_the_way: std.ArrayList([]const u8) = .empty;
    for (repo.changes.items) |change| {
        const path = change.path;
        if (has(written, path) or (!fast_forward and has(repo.staged.items, path))) try in_the_way.append(a, path);
    }
    return in_the_way.items;
}
