//! The effects of the branches and the tags the fake git performs: the refs, what two branches
//! have that the other hasn't, a branch made, switched to, renamed and deleted, a detached HEAD,
//! the tags, the stacks of branches and git-flow.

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
const Pick = repo_file.Pick;
const detached = repo_file.detached;
const mainOf = repo_file.mainOf;
const changeOf = repo_file.changeOf;
const stashOfBranch = repo_file.stashOfBranch;
const into = repo_file.into;
const tipOf = repo_file.tipOf;
const refIn = repo_file.refIn;
const refName = repo_file.refName;
const setRef = repo_file.setRef;
const dropRef = repo_file.dropRef;
const linkNamed = repo_file.linkNamed;
const upstreamIn = repo_file.upstreamIn;
const dropUpstream = repo_file.dropUpstream;
const diffTrees = repo_file.diffTrees;
const commands = @import("commands.zig");
const endOperation = commands.endOperation;
const runTodo = commands.runTodo;
const marked = commands.marked;
const popStash = commands.popStash;
const signable = commands.signable;

pub fn perform(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
) Error!M.ResultOf(effect) {
    switch (effect) {
        // Every ref, HEAD first, then by its full name, as git sorts them: the branches, those of
        // the remotes with the HEAD of each, the tags, all light, the newest stash, and the refs
        // the library of the issues keeps, each at a commit of its own. The fake keeps no note.
        .@"Git.Refs" => {
            const repo = try world.subjectRepo(subject);
            const git = repo.git;
            var rows: std.ArrayList(t.Ref) = .empty;
            for (git.branches.items) |ref| try rows.append(a, try refRow(world, a, "refs/heads/", ref.name, ref.sha));
            for (git.remotes.items) |link| {
                const under = try a.print("refs/remotes/{s}/", .{link.name});
                for (link.tracking.items) |ref| try rows.append(a, try refRow(world, a, under, ref.name, ref.sha));
                const named = link.head orelse continue;
                var head = try refRow(world, a, under, "HEAD", refIn(link.tracking.items, named) orelse "");
                head.symref = try std.mem.concat(a, u8, &.{ under, named });
                try rows.append(a, head);
            }
            for (git.tags.items) |ref| try rows.append(a, try refRow(world, a, "refs/tags/", ref.name, ref.sha));
            const stashes = git.stashes.items;
            if (stashes.len != 0) {
                const newest = stashes[stashes.len - 1];
                var stash = try refRow(world, a, "refs/", "stash", newest.sha);
                stash.committed = newest.date;
                try rows.append(a, stash);
            }
            if (git.issues) |store| for (store.clones[0].refs) |ref| {
                try rows.append(a, .{ .name = ref.name, .object = ref.oid, .kind = .commit });
            };
            std.mem.sortUnstable(t.Ref, rows.items, {}, byName);
            var head = try refRow(world, a, "", "HEAD", tipOf(repo) orelse "");
            if (!eql(repo.branch, detached)) head.symref = try std.mem.concat(a, u8, &.{ "refs/heads/", repo.branch });
            return .{ .refs = try std.mem.concat(a, t.Ref, &.{ &.{head}, rows.items }) };
        },
        // The commits each branch has that the other hasn't, each newest first, as one log of
        // both shows them.
        .@"Git.Compare" => {
            const repo = try world.subjectRepo(subject);
            const theirs = refIn(repo.git.branches.items, request.branch) orelse
                return world.fail("fatal: bad revision 'HEAD...{s}'", .{request.branch});
            const ours = tipOf(repo);
            const of_ours = try world.reach(a, if (ours) |s| try a.dupe([]const u8, &.{s}) else &.{});
            const of_theirs = try world.reach(a, &.{theirs});
            const tips: []const []const u8 = if (ours) |s| try a.dupe([]const u8, &.{ s, theirs }) else &.{theirs};
            const pushed = try world.reach(a, try world.trackingTips(a, repo.git));
            var ahead: std.ArrayList(t.CommitInfo) = .empty;
            var behind: std.ArrayList(t.CommitInfo) = .empty;
            for (try world.walk(a, tips, 0, std.math.maxInt(usize))) |c| {
                const mine = of_ours.has(c);
                if (mine == of_theirs.has(c)) continue;
                try (if (mine) &ahead else &behind).append(a, try repo_file.infoOf(a, repo.git, c, pushed.has(c)));
            }
            const merge: t.Mergeability = if (behind.items.len == 0)
                .unknown
            else
                try mergeability(world, a, repo, theirs);
            return .{ .ahead = ahead.items, .behind = behind.items, .merge = merge };
        },
        .@"Git.MergeTree" => {
            const repo = try world.subjectRepo(subject);
            // A name that is no branch foresees nothing, as the executor's git says nothing of it.
            const theirs = refIn(repo.git.branches.items, request.branch) orelse return .unknown;
            return mergeability(world, a, repo, theirs);
        },
        .@"Git.Branch" => {
            const repo = try world.subjectRepo(subject);
            if (refIn(repo.git.branches.items, request.name) != null)
                return world.fail("a branch named {s} already exists", .{request.name});
            const named = request.from orelse repo.branch;
            const at_ = if (request.from) |from| if (world.commitOf(from)) |c| c.sha else null else tipOf(repo);
            if (at_ == null) return world.fail("fatal: not a valid object name: '{s}'", .{named});
            try setRef(world.w(), &repo.git.branches, try world.keep(request.name), at_.?);
            // Stacked on the branch it is based on, at its first commit (ADR 0299).
            if (request.parent) |parent| try repo_file.keepParent(world, repo.git, request.name, parent, at_.?);
            // A branch git-flow starts keeps its base (ADR 0300).
            if (request.gitFlow) if (request.from) |base| try repo.git.flow_bases.append(world.w(), .{
                .branch = try world.keep(request.name),
                .base = try world.keep(base),
            });
        },
        // `git switch` refuses while a file is conflicted or an operation waits. Where git refuses
        // to carry a change, the executor stashes, switches and restores (`switchBringing`).
        .@"Git.Switch" => {
            const repo = try world.subjectRepo(subject);
            return switchBringing(world, a, repo, request);
        },
        .@"Git.BranchRename" => {
            const repo = try world.subjectRepo(subject);
            const from = request.branch;
            // The branch HEAD names before its first commit has no ref, and is renamed too, as
            // git's `copy_or_rename_branch` does.
            const tip = refIn(repo.git.branches.items, from);
            if (tip == null and !eql(repo.branch, from))
                return world.fail("there is no branch named {s}", .{from});
            if (world.rebasedAt(mainOf(repo), from)) |at_|
                return world.fail("fatal: branch refs/heads/{s} is being rebased at {s}", .{ from, at_ });
            // A branch renamed to its own name keeps it, and leaves its upstream as any does.
            if (eql(from, request.name)) return dropUpstream(repo.git, from);
            if (refIn(repo.git.branches.items, request.name) != null)
                return world.fail("a branch named {s} already exists", .{request.name});
            const to = try world.keep(request.name);
            if (tip) |sha| for (repo.git.branches.items) |*ref| if (eql(ref.name, from)) {
                ref.* = .{ .name = to, .sha = sha };
            };
            // The worktree that has it checked out, this one or another, has it under its new name.
            const main = mainOf(repo);
            if (eql(main.branch, from)) main.branch = to;
            for (main.worktrees.items) |path| if (world.find(path)) |linked| {
                if (eql(linked.branch, from)) linked.branch = to;
            };
            dropUpstream(repo.git, from);
            const from_ref = try std.fmt.allocPrint(a, "refs/heads/{s}", .{from});
            try world.readsRenamed(main, from_ref, try std.fmt.allocPrint(a, "refs/heads/{s}", .{to}));
            // Its parent goes with it, as git moves its section, and the branches stacked on it
            // are stacked on its new name (ADR 0299).
            for (repo.git.parents.items) |*s| {
                if (eql(s.branch, from)) s.branch = to;
                if (eql(s.parent, from)) s.parent = to;
            }
            // The base git-flow kept of it is kept of its new name, as the executor moves it
            // (ADR 0300).
            for (repo.git.flow_bases.items) |*b| if (eql(b.branch, from)) {
                b.branch = to;
            };
            // Its stash, the newest of its name, is stored again with the new name, on top of the
            // stack (ADR 0247).
            if (stashOfBranch(repo, from)) |i| {
                var moved = repo.git.stashes.orderedRemove(i);
                moved.branch = to;
                try repo.git.stashes.append(world.w(), moved);
            }
        },
        // As the executor does: the current branch is left for the default branch first. With
        // `deleteRemote` the remote's branch goes next, if the branch has one, and a remote
        // whose hook declines, one time in three, keeps it and the local branch. Without it the
        // remote keeps its branch.
        .@"Git.BranchDelete" => {
            const repo = try world.subjectRepo(subject);
            const branch = request.branch;
            const default = try world.defaultOf(a, repo);
            if (eql(branch, default))
                return world.refuse("{s} is the default branch, and is not deleted", .{branch});
            if (refIn(repo.git.branches.items, branch) == null)
                return world.fail("error: branch '{s}' not found", .{branch});
            if (world.checkedOutAt(mainOf(repo), branch)) |at_| {
                const rebased = world.rebasedAt(mainOf(repo), branch) != null;
                if (rebased or !eql(at_, repo.path))
                    return world.fail("error: cannot delete branch '{s}' used by worktree at '{s}'", .{ branch, at_ });
            }
            if (eql(repo.branch, branch)) {
                try world.atRest(repo);
                try commands.switchTo(world, a, repo, default);
            }
            if (request.deleteRemote) if (upstreamIn(repo.git, branch)) |up| {
                if (linkNamed(repo.git, up.remote)) |link| if (refIn(link.tracking.items, up.merge) != null) {
                    try world.reachRemote(link.url);
                    const remote = world.remoteAt(link.url);
                    if (remote != null and remote.?.declines and commands.chance(world, repo, effect, branch) % 3 == 0)
                        return world.failAs(
                            .@"Remote.Failed",
                            " ! [remote rejected] {s} (pre-receive hook declined)\n" ++
                                "error: failed to push some refs to '{s}'",
                            .{ branch, link.name },
                        );
                    if (remote) |r| dropRef(&r.branches, up.merge);
                    dropRef(&link.tracking, up.merge);
                };
            };
            try deleteBranch(world, a, repo, branch);
        },
        // `git switch` refuses while an operation waits, as for a branch.
        .@"Git.CheckoutDetached" => {
            const repo = try world.subjectRepo(subject);
            try world.atRest(repo);
            const target = world.commitOf(request.sha) orelse
                return world.fail("there is no commit {s}", .{request.sha});
            try world.indexFree(a, repo);
            try world.checkout(a, repo, target.sha, null);
        },
        .@"Git.Tag" => {
            const repo = try world.subjectRepo(subject);
            const target = world.commitOf(request.sha) orelse
                return world.fail("there is no commit {s}", .{request.sha});
            if (refIn(repo.git.tags.items, request.name) != null)
                return world.fail("fatal: tag '{s}' already exists", .{request.name});
            // A tag with a message, which names who made it.
            try world.identified(repo);
            try signable(world, world.signsTags(repo));
            try setRef(world.w(), &repo.git.tags, try world.keep(request.name), target.sha);
        },
        .@"Git.TagDelete" => {
            const repo = try world.subjectRepo(subject);
            // A tag that is not there makes it fail, once the others are deleted.
            var missing: ?[]const u8 = null;
            for (request.tags) |tag| {
                if (refIn(repo.git.tags.items, tag) != null) {
                    dropRef(&repo.git.tags, tag);
                } else missing = missing orelse tag;
            }
            if (missing) |tag| return world.fail("error: tag '{s}' not found.", .{tag});
        },
        // The parent a branch is stacked on, as `stack.setParent` writes it: the base kept where it
        // is in the branch's history, else the commit the two last shared (ADR 0299).
        .@"Git.SetParent" => {
            const repo = try world.subjectRepo(subject);
            const parent = request.parent orelse
                return repo_file.keepParent(world, repo.git, request.branch, null, "");
            const tip = refIn(repo.git.branches.items, request.branch) orelse
                return world.refuse("the repository has no branch {s}", .{request.branch});
            const parent_tip = refIn(repo.git.branches.items, parent) orelse
                return world.refuse("the repository has no branch {s}", .{parent});
            if (repo_file.stackedOf(repo.git, request.branch)) |s| {
                if (s.base.len != 0 and try world.isAncestor(a, s.base, tip)) {
                    return repo_file.keepParent(world, repo.git, request.branch, parent, s.base);
                }
            }
            const shared = try world.mergeBase(a, parent_tip, tip);
            try repo_file.keepParent(world, repo.git, request.branch, parent, if (shared) |c| c.sha else "");
        },
        // A restack, as `stack.restack` writes its rebase: each branch's own commits picked onto
        // the lowest one's parent, with where each goes marked after them; the branch checked out
        // before is checked out again where it doesn't stop (ADR 0299).
        .@"Git.Restack" => {
            const repo = try world.subjectRepo(subject);
            if (request.steps.len == 0) return world.refuse("no branch to restack is named", .{});
            const branches = repo.git.branches.items;
            const onto = refIn(branches, request.steps[0].parent) orelse
                return world.refuse("the branch {s} has no commit", .{request.steps[0].parent});
            const last = request.steps[request.steps.len - 1].branch;
            const last_tip = refIn(branches, last) orelse
                return world.fail("fatal: invalid upstream 'refs/heads/{s}'", .{last});
            try world.noRebase(repo);
            try world.noTrackedChanges(repo, "rebase");
            try world.identified(repo);
            var picks: std.ArrayList(Pick) = .empty;
            var leading: std.ArrayList([]const u8) = .empty;
            const names = try world.w().alloc([]const u8, request.steps.len);
            for (request.steps, names) |step, *name| {
                name.* = try world.keep(step.branch);
                const tip = refIn(branches, step.branch) orelse
                    return world.fail("fatal: bad revision 'refs/heads/{s}'", .{step.branch});
                const parent_tip = refIn(branches, step.parent) orelse
                    return world.fail("fatal: bad revision '^refs/heads/{s}'", .{step.parent});
                if (step.base) |base| if (world.commitOf(base) == null)
                    return world.fail("fatal: bad revision '^{s}'", .{base});
                const theirs = try world.reach(a, if (step.base) |base| &.{ parent_tip, base } else &.{parent_tip});
                const mine = try world.walk(a, &.{tip}, 0, std.math.maxInt(usize));
                var i = mine.len;
                while (i > 0) {
                    i -= 1;
                    if (theirs.has(mine[i]) or mine[i].merge()) continue;
                    try picks.append(a, .{ .commit = mine[i] });
                }
                if (picks.items.len == 0) {
                    try leading.append(a, name.*);
                } else {
                    const after = &picks.items[picks.items.len - 1];
                    after.marks = try std.mem.concat(world.w(), []const u8, &.{ after.marks, &.{name.*} });
                }
            }
            // git's rebase checks out the last branch, and goes to `onto` naming none.
            try world.indexFree(a, repo);
            try world.checkout(a, repo, onto, null);
            endOperation(repo);
            repo.head_name = names[names.len - 1];
            repo.orig_head = last_tip;
            repo.restack = .{ .onto = onto, .branches = names };
            try marked(world, repo, leading.items);
            try repo.todo.appendSlice(world.w(), picks.items);
            try runTodo(world, a, repo, .rebase, effect, false);
            if (request.back) |back| {
                // HEAD names the branch by the name its ref keeps: the request's is gone with the call.
                const at = refIn(repo.git.branches.items, back) orelse back;
                try world.checkout(a, repo, at, refName(repo.git.branches.items, back));
            }
        },
        // git-flow's keys, and its development branch made from its production branch where the
        // repository lacks it, as `git_flow.setUp` does (ADR 0300).
        .@"Git.SetUpGitFlow" => {
            const repo = try world.subjectRepo(subject);
            const production = refIn(repo.git.branches.items, request.production) orelse
                return world.refuse("the repository has no branch {s}", .{request.production});
            if (refIn(repo.git.branches.items, request.development) == null) {
                try setRef(world.w(), &repo.git.branches, try world.keep(request.development), production);
            }
            const p = request.prefixes;
            repo.git.git_flow = .{
                .production = try world.keep(request.production),
                .development = try world.keep(request.development),
                .prefixes = .{
                    .feature = try world.keep(p.feature),
                    .bugfix = try world.keep(p.bugfix),
                    .release = try world.keep(p.release),
                    .hotfix = try world.keep(p.hotfix),
                    .support = try world.keep(p.support),
                    .versionTag = try world.keep(p.versionTag),
                },
            };
        },
        // As the executor does: the base checked out, the branch merged into it where it is not
        // yet, fast-forwarded where it brings one commit, then deleted (ADR 0300).
        .@"Git.FinishGitFlowBranch" => {
            const repo = try world.subjectRepo(subject);
            const tip = refIn(repo.git.branches.items, request.branch) orelse return;
            if (!eql(repo.branch, request.base)) {
                try world.atRest(repo);
                try commands.switchTo(world, a, repo, request.base);
            }
            const merged = if (tipOf(repo)) |ours| try world.isAncestor(a, tip, ours) else false;
            if (!merged) {
                // `git merge` refuses beside what waits, as of `Git.Merge`.
                if (repo.operation == .revert) try world.noneConflicted(repo) else try world.atRestFor(repo);
                // The commits the base lacks: those of both tips but those of the base.
                const lacked = if (tipOf(repo)) |ours|
                    (try world.reach(a, &.{ tip, ours })).count() - (try world.reach(a, &.{ours})).count()
                else
                    1;
                const summary = try a.print("Merge branch '{s}'{s}", .{ request.branch, try into(a, repo) });
                // The executor names the branch by its full ref where a tag has its name.
                const label = if (refIn(repo.git.tags.items, request.branch) != null)
                    try a.print("refs/heads/{s}", .{request.branch})
                else
                    request.branch;
                // A release and a hotfix are merged with a merge commit always.
                const no_ff = request.tag != null or lacked != 1;
                try world.mergeIn(a, repo, tip, label, false, no_ff, summary, "");
            }
            if (request.tag) |tag| {
                // The production branch is tagged where the tag is not there, as of `Git.Tag`, with
                // the message the merge of the tag takes as its body.
                if (refIn(repo.git.tags.items, tag.name) == null) {
                    const head = tipOf(repo) orelse return world.fail("fatal: Failed to resolve 'HEAD'", .{});
                    try world.identified(repo);
                    try signable(world, world.signsTags(repo));
                    try setRef(world.w(), &repo.git.tags, try world.keep(tag.name), head);
                }
                const tagged = refIn(repo.git.tags.items, tag.name).?;
                if (!eql(repo.branch, tag.into)) {
                    try world.atRest(repo);
                    try commands.switchTo(world, a, repo, tag.into);
                }
                const done = if (tipOf(repo)) |ours| try world.isAncestor(a, tagged, ours) else false;
                if (!done) {
                    if (repo.operation == .revert) try world.noneConflicted(repo) else try world.atRestFor(repo);
                    const summary = try a.print("Merge tag '{s}'{s}", .{ tag.name, try into(a, repo) });
                    // The executor names the tag by its full ref where a branch has its name.
                    const label = if (refIn(repo.git.branches.items, tag.name) != null)
                        try a.print("refs/tags/{s}", .{tag.name})
                    else
                        tag.name;
                    const body = std.mem.trim(u8, tag.message, "\n");
                    try world.mergeIn(a, repo, tagged, label, false, true, summary, body);
                }
            }
            if (!request.deleteBranch) return;
            // git deletes no branch a worktree has checked out.
            if (world.checkedOutAt(mainOf(repo), request.branch)) |at_| return world.fail(
                "error: cannot delete branch '{s}' used by worktree at '{s}'",
                .{ request.branch, at_ },
            );
            try deleteBranch(world, a, repo, request.branch);
        },
        else => @compileError(@tagName(effect) ++ " is no effect of the branches or the tags"),
    }
    // A command that talks to a remote ended, and asked nothing.
    if (comptime M.ResultOf(effect) == t.RemoteEnd) return .{};
}

/// The ref `prefix` and `name` make, at the commit `sha`, with its subject and when it was
/// committed where the world holds it; at nothing where `sha` is empty.
fn refRow(world: *const World, a: Allocator, prefix: []const u8, name: []const u8, sha: []const u8) !t.Ref {
    const full = try std.mem.concat(a, u8, &.{ prefix, name });
    if (sha.len == 0) return .{ .name = full };
    const c = world.commitOf(sha) orelse return .{ .name = full, .object = sha, .kind = .commit };
    return .{ .name = full, .object = sha, .kind = .commit, .subject = c.summary, .committed = c.time };
}

/// Orders refs by their full names, as git sorts them.
fn byName(_: void, x: t.Ref, y: t.Ref) bool {
    return std.mem.lessThan(u8, x.name, y.name);
}

/// What a merge of the commit `theirs` into HEAD of `repo` would do, as `git merge-tree
/// --write-tree` works it out: clean where either has the other, refused where they have no
/// commit in common, else the files the merge of their trees conflicts in. A HEAD without a commit
/// foresees nothing, nor does a git that can't write the objects of the merge on a disk that is
/// full, as the executor's git fails then.
fn mergeability(world: *World, a: Allocator, repo: *const Repo, theirs: []const u8) !t.Mergeability {
    const ours = tipOf(repo) orelse return .unknown;
    if (world.disk_full) return .unknown;
    if (try world.isAncestor(a, theirs, ours) or try world.isAncestor(a, ours, theirs)) return .clean;
    const base = try world.mergeBase(a, ours, theirs) orelse return .unrelated;
    const head = world.commitOf(ours).?;
    const merged = try world.mergeTrees(a, base.tree, head.tree, world.commitOf(theirs).?.tree, .{
        .ours = "HEAD",
        .theirs = theirs,
    });
    const files: u32 = @intCast(merged.conflicts.len);
    return if (files == 0) .clean else .{ .conflicts = files };
}

/// Deletes the branch `branch`, which is not checked out, as the executors do: the branches stacked
/// on it are stacked on its parent, or on none, each with the commit it and the branch deleted last
/// shared as its base; its own entry goes (ADR 0299), and so does its section of git's config and
/// the base git-flow kept of it (ADR 0300).
fn deleteBranch(world: *World, a: Allocator, repo: *Repo, branch: []const u8) Error!void {
    const deleted_tip = refIn(repo.git.branches.items, branch).?;
    const grandparent: ?[]const u8 = if (repo_file.stackedOf(repo.git, branch)) |s| s.parent else null;
    var children: std.ArrayList([]const u8) = .empty;
    for (repo.git.parents.items) |s| if (eql(s.parent, branch)) try children.append(a, s.branch);
    for (children.items) |child| {
        const stacked = repo_file.stackedOf(repo.git, child).?;
        const child_tip = refIn(repo.git.branches.items, child) orelse stacked.base;
        const shared = try world.mergeBase(a, deleted_tip, child_tip);
        const base = if (shared) |c| c.sha else stacked.base;
        try repo_file.keepParent(world, repo.git, child, grandparent, base);
    }
    try repo_file.keepParent(world, repo.git, branch, null, "");
    dropRef(&repo.git.branches, branch);
    dropUpstream(repo.git, branch);
    var i: usize = 0;
    while (i < repo.git.flow_bases.items.len) {
        if (eql(repo.git.flow_bases.items[i].branch, branch)) _ = repo.git.flow_bases.orderedRemove(i) else i += 1;
    }
}

/// The switch of `request`, as the executor runs it: where git refuses to carry a change of the
/// working tree, which the switch would overwrite, the changes are stashed for the branch switched
/// to, the switch runs again, and the stash is restored there, as GitHub Desktop's
/// `checkoutAndBringChanges` does; a switch that fails again restores it on the branch left, and
/// fails as it did. One refused for another reason, or without a commit to stash on, fails as git
/// does. git refuses a switch while anything waits, and the executor stashes then too.
fn switchBringing(world: *World, a: Allocator, repo: *Repo, request: t.SwitchRequest) Error!void {
    // Named before the switch, which makes a branch only a remote has, where git makes none that
    // fails.
    const named = switchTarget(repo, request);
    switchOnce(world, a, repo, request) catch |refused| {
        if (refused != error.Failed) return refused;
        const target = named orelse return refused;
        if (tipOf(repo) == null or !try overwritesChange(world, a, repo, target)) return refused;
        // git stashes no conflicted file; the stash ends a merge, a cherry-pick or a revert that
        // waits, as a hard reset does, and a rebase or a `git am` waits on and refuses the switch
        // again.
        if (repo.conflicts.items.len != 0) return refused;
        // The stash is refused where another git holds the lock of the index.
        try world.indexFree(a, repo);
        try commands.stashChanges(world, repo, .{ .marked = request.branch });
        // The newest of git's stack, which nothing moves until it is popped.
        const place = repo.git.stashes.items.len - 1;
        switchOnce(world, a, repo, request) catch |again| {
            if (again != error.Failed) return again;
            const cause = world.cause;
            const failed_with = world.failed_with;
            const refused_before = world.refused;
            try popStash(world, a, repo, place, true);
            world.cause = cause;
            world.failed_with = failed_with;
            world.refused = refused_before;
            return again;
        };
        return popStash(world, a, repo, place, true);
    };
}

/// `git switch` to the branch of `request`, made from a remote's where it names one.
fn switchOnce(world: *World, a: Allocator, repo: *Repo, request: t.SwitchRequest) Error!void {
    try world.atRest(repo);
    if (request.track) |track| return switchTrack(world, a, repo, request.branch, track);
    try commands.switchTo(world, a, repo, request.branch);
}

/// The commit the switch of `request` checks out, as the executor names it by its full ref: the
/// remote's branch it is made from, or the local branch; null where there is none.
fn switchTarget(repo: *Repo, request: t.SwitchRequest) ?[]const u8 {
    if (request.track) |track| {
        const link = linkNamed(repo.git, track.remote) orelse return null;
        return refIn(link.tracking.items, track.branch);
    }
    return refIn(repo.git.branches.items, request.branch);
}

/// Whether a checkout of the commit `target` in `repo` would overwrite a change: a file that
/// differs between HEAD and it has one, as `checkout` refuses.
fn overwritesChange(world: *World, a: Allocator, repo: *Repo, target: []const u8) !bool {
    const to = world.commitOf(target) orelse return false;
    const differing = try diffTrees(a, world.headTree(repo), to.tree);
    for (differing) |file| if (changeOf(repo, file.path) != null) return true;
    return false;
}

/// `git switch --create <name> --track refs/remotes/<remote>/<branch>`: the branch `name` made of
/// the remote's branch as the last fetch saw it, checked out, with it as its upstream. git refuses
/// a name that is taken, a remote's branch that is not there, and a checkout that would overwrite a
/// change, and makes no branch then
/// (docs/adr/index.md#0215).
fn switchTrack(world: *World, a: Allocator, repo: *Repo, name: []const u8, track: t.RemoteBranch) Error!void {
    if (refIn(repo.git.branches.items, name) != null)
        return world.fail("fatal: a branch named '{s}' already exists", .{name});
    const link = linkNamed(repo.git, track.remote);
    const tip = (if (link) |l| refIn(l.tracking.items, track.branch) else null) orelse
        return world.fail("fatal: invalid reference: refs/remotes/{s}/{s}", .{ track.remote, track.branch });
    try world.indexFree(a, repo);
    const kept = try world.keep(name);
    try setRef(world.w(), &repo.git.branches, kept, tip);
    world.checkout(a, repo, tip, kept) catch |e| {
        dropRef(&repo.git.branches, kept);
        return e;
    };
    try world.setUpstream(repo, kept, link.?.name, track.branch);
}
