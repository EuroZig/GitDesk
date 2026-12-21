//! The commands of the fake git that the areas of its effects share (`effects.zig`): the refusals
//! it makes, git's sequencer, `git am` and the pop of a stash, the fetches and the pushes, the
//! issues a repository keeps, its diffs, and what changes outside while an effect is in flight
//! (docs/adr/index.md#0159). The conflicts a command stops at and the checks every command makes
//! are the world's (`repository.zig`).

const std = @import("std");
const uim = @import("uim");
const Allocator = std.mem.Allocator;
const gitdesk_app = @import("gitdesk_app");
const M = gitdesk_app.M;
const t = gitdesk_app.t;
const eql = gitdesk_app.eql;
const optionalEql = gitdesk_app.optionalEql;
const repo_file = @import("repository.zig");
const World = repo_file.World;
const Failed = World.Failed;
const Error = World.Error;
const takeFile = repo_file.takeFile;
const Repo = repo_file.Repo;
const Commit = repo_file.Commit;
const Entry = repo_file.Entry;
const Edit = repo_file.Edit;
const Link = repo_file.Link;
const Remote = repo_file.Remote;
const Rewrite = repo_file.Rewrite;
const Leftover = repo_file.Leftover;
const conflictAt = repo_file.conflictAt;
const conflicted = repo_file.conflicted;
const detached = repo_file.detached;
const mainOf = repo_file.mainOf;
const changed = repo_file.changed;
const changeOf = repo_file.changeOf;
const unchange = repo_file.unchange;
const textIn = repo_file.textIn;
const setText = repo_file.setText;
const text_file = @import("text.zig");
const issues_file = @import("issues.zig");
const refusals = @import("gitdesk_machine").refusals;
const stashOfCommit = repo_file.stashOfCommit;
const specialOf = repo_file.specialOf;
const tipOf = repo_file.tipOf;
const refIn = repo_file.refIn;
const refName = repo_file.refName;
const setRef = repo_file.setRef;
const upstreamIn = repo_file.upstreamIn;
const edited = repo_file.edited;
const sameTree = repo_file.sameTree;
const diffTrees = repo_file.diffTrees;
const has = repo_file.has;
const byPath = repo_file.byPath;
const pathsOf = repo_file.pathsOf;
const hasChange = repo_file.hasChange;
const Patch = repo_file.Patch;
const mailbox_patch = repo_file.mailbox_patch;
const rebased_commit = repo_file.rebased_commit;
const indexIsHead = repo_file.indexIsHead;
const Pick = repo_file.Pick;
const stagesOf = repo_file.stagesOf;
const hookRefuses = repo_file.hookRefuses;
const hook_refused = repo_file.hook_refused;

/// A number for the command `effect` that names `named` in `repo`, by the
/// session's seed and the commit HEAD names: what such a command does at random it does again
/// until the history changes, in whatever order the effects of a session end.
pub fn chance(world: *const World, repo: *const Repo, effect: M.Effect, named: []const u8) u64 {
    var hasher: std.hash.Wyhash = .init(world.seed);
    hasher.update(@tagName(effect));
    hasher.update(named);
    hasher.update(tipOf(repo) orelse "");
    return hasher.final();
}

/// What git's markers call a commit picked: its sha, abbreviated, and its summary.
fn pickLabel(a: Allocator, c: *const Commit) ![]const u8 {
    return a.print("{s} ({s})", .{ c.sha[0..@min(7, c.sha.len)], c.summary });
}

/// What git keeps beside a `git am` of `after` once its `MERGE_HEAD`, `CHERRY_PICK_HEAD` or
/// `REVERT_HEAD` is gone, by a commit or a reset: the sequencer of a cherry-pick or a revert with
/// commits left, which waits once the am is over.
pub fn sequenceOnly(after: ?repo_file.AfterAm) ?repo_file.AfterAm {
    const waits = after orelse return null;
    if (waits.left.len == 0) return null;
    return .{
        .operation = waits.left_of orelse waits.operation,
        .left = waits.left,
        .orig_head = waits.orig_head,
        .abort_safety = waits.abort_safety,
    };
}

/// The cherry-pick or revert `operation` of `repo` stopped at `pick` beside a `git am`, and waits
/// once that is over, beside the commits a pick or a revert of several stopped there before left.
fn stopBesideAm(repo: *Repo, operation: t.Operation, pick: Pick) void {
    const before = repo.after_am orelse {
        repo.after_am = .{ .operation = operation, .pick = pick };
        return;
    };
    if (before.left.len == 0) {
        repo.after_am = .{ .operation = operation, .pick = pick };
        return;
    }
    // git's sequencer keeps where the pick left HEAD (`abort-safety`).
    repo.after_am = .{
        .operation = operation,
        .pick = pick,
        .left = before.left,
        .left_of = before.left_of orelse before.operation,
        .orig_head = before.orig_head,
        .abort_safety = tipOf(repo),
    };
}

/// The `REVERT_HEAD` of a revert that stopped beside the commits a cherry-pick left is gone: the
/// cherry-pick waits with them, naming no commit it stopped at.
pub fn leaveRevert(repo: *Repo) void {
    const sequence = repo.sequencer_of orelse return;
    repo.operation = sequence;
    repo.sequencer_of = null;
    repo.stopped_at = null;
}

/// The operation that waits in `repo` is over: git keeps nothing of it. A merge, a cherry-pick or
/// a revert that stopped beside a `git am` that is over waits then.
pub fn endOperation(repo: *Repo) void {
    const after = if (repo.operation == .am) repo.after_am else null;
    repo.after_am = null;
    defer if (after) |waits| {
        repo.operation = waits.operation;
        repo.stopped_at = waits.pick;
        repo.merge_head = waits.merge_head;
        repo.merge_msg = waits.merge_msg;
        repo.merge_log = waits.merge_log;
        repo.squashing = waits.squashing;
        if (waits.left.len != 0) {
            repo.todo = .fromOwnedSlice(waits.left);
            repo.orig_head = waits.orig_head;
            repo.abort_safety = waits.abort_safety;
        }
        if (waits.left_of) |of| if (of != waits.operation) {
            repo.sequencer_of = of;
        };
    };
    repo.operation = null;
    repo.applies_patches = false;
    repo.pending = 0;
    repo.patches.clearRetainingCapacity();
    repo.editing = false;
    repo.squashing = false;
    repo.merge_head = null;
    repo.todo.clearRetainingCapacity();
    repo.sequencer_of = null;
    repo.stopped_at = null;
    repo.restack = null;
    repo.orig_head = null;
    repo.head_name = null;
    repo.abort_safety = null;
    repo.merge_msg = "";
    repo.merge_log = "";
    repo.squash_onto = null;
    repo.patch_author = null;
}

/// The commit a pick of `repo` goes onto: HEAD, or none where HEAD is the empty commit a rebase
/// from the root started at, which the pick takes the place of.
fn pickedOnto(world: *const World, repo: *Repo) ?*const Commit {
    const head = world.headCommit(repo) orelse return null;
    if (repo.squash_onto) |empty| if (eql(empty, head.sha)) return null;
    return head;
}

/// `pick` is applied onto HEAD of `repo`, as a step of git's sequencer in `operation`: picked, or
/// its changes taken back, by a merge of three trees, and committed, with the commit's message
/// and author, git's message of a revert, or into the last commit for a squash. A pick of a
/// rebase whose parent HEAD names is taken as it is. It stops at a conflict, refuses to overwrite
/// a change, and a cherry-pick stops at one that brings nothing, which a rebase leaves out.
pub fn applyPick(world: *World, a: Allocator, repo: *Repo, operation: t.Operation, pick: Pick) Error!void {
    const c = pick.commit;
    // A pick or a revert starts from an index that holds what HEAD has (`do_pick_commit` of git's
    // sequencer.c).
    const command = if (operation == .revert) "revert" else "cherry-pick";
    if (operation != .rebase and !repo_file.indexIsHead(repo)) return world.fail(
        "error: your local changes would be overwritten by {s}.\nhint: commit your changes or stash them " ++
            "to proceed.\nfatal: {s} failed",
        .{ command, command },
    );
    if (c.merge()) return world.fail(
        "error: commit {s} is a merge but no -m option was given.\nfatal: {s} failed",
        .{ c.sha, if (operation == .revert) "revert" else "cherry-pick" },
    );
    const head = pickedOnto(world, repo);
    const head_tree: []const Entry = if (head) |h| h.tree else &.{};
    const parent_tree: []const Entry = if (c.parents.len != 0) world.commitOf(c.parents[0]).?.tree else &.{};
    // A rebase by the apply backend applies the commit as a patch, as `git am --rebasing` does,
    // which falls back to a three-way merge whose markers name the patch by its subject.
    const as_patch = operation == .rebase and repo.applies_patches;
    if (operation == .rebase and pick.how == .pick) {
        const on_head = if (head) |h| c.parents.len != 0 and eql(c.parents[0], h.sha) else c.parents.len == 0;
        if (on_head) {
            world.untouched(repo, try pathsOf(a, c.files), "merge") catch |e| {
                if (as_patch) return notApplied(world, repo, pick);
                return e;
            };
            world.dropHidden(repo, c.tree);
            const reworded = pick.message orelse return world.setTip(repo, c.sha);
            // A reword takes the commit as it is, then amends its message, which a hook may
            // refuse: the rebase waits at it, the commit with its own message, and goes on with
            // it once continued.
            if (hookRefuses(repo, reworded.summary, reworded.description)) {
                try world.setTip(repo, c.sha);
                return world.fail(hook_refused, .{});
            }
            return commitPick(world, a, repo, pick, c.tree);
        }
    }
    const label = if (as_patch) c.summary else try pickLabel(a, c);
    const merged = switch (pick.how) {
        .pick, .squash => try world.mergeTrees(a, parent_tree, head_tree, c.tree, .{ .ours = "HEAD", .theirs = label }),
        .revert => try world.mergeTrees(a, c.tree, head_tree, parent_tree, .{
            .ours = "HEAD",
            .theirs = try a.print("parent of {s}", .{label}),
        }),
    };
    var touched: std.ArrayList([]const u8) = .empty;
    try touched.appendSlice(a, try pathsOf(a, try diffTrees(a, head_tree, merged.tree)));
    for (merged.conflicts) |s| try touched.append(a, s.path);
    world.untouched(repo, touched.items, "merge") catch |e| {
        if (as_patch) return notApplied(world, repo, pick);
        return e;
    };
    // What a rebase or a `git am` that waits beside it stopped at stays.
    const beside = repo.operation != null and repo.operation != operation;
    if (merged.conflicts.len != 0) {
        if (!beside) repo.stopped_at = pick;
        // One that stops beside a `git am` waits once that is over.
        if (beside and repo.operation == .am) stopBesideAm(repo, operation, pick);
        if (as_patch) repo.patch = try world.keep(c.summary);
        return world.stop(repo, operation, head_tree, merged);
    }
    if (sameTree(merged.tree, head_tree) and pick.how != .squash) switch (operation) {
        // A commit whose changes the branch has brings nothing: git stops at it, with nothing to
        // commit, and the index the merge wrote holds no conflict resolved before it.
        // The status names a rebase or a `git am` that waits beside it.
        .cherryPick, .revert => {
            repo.resolved.clearRetainingCapacity();
            repo.stages.clearRetainingCapacity();
            // Undoing a commit whose changes the branch no longer has leaves nothing to commit,
            // which git refuses.
            if (operation == .revert) return world.fail("nothing to commit, working tree clean", .{});
            const empty = "The previous cherry-pick is now empty, possibly due to conflict resolution.";
            // Beside a `git am`, git keeps its `CHERRY_PICK_HEAD` all the same.
            if (beside) {
                if (repo.operation == .am) stopBesideAm(repo, operation, pick);
                return world.fail(empty, .{});
            }
            repo.operation = .cherryPick;
            repo.stopped_at = pick;
            return world.fail(empty, .{});
        },
        else => return,
    };
    try world.identified(repo);
    // git's sequencer commits a pick with `prepare-commit-msg` alone, which may refuse it: the
    // pick waits with its changes added and nothing conflicted. A cherry-pick names it by
    // `CHERRY_PICK_HEAD`, and goes on with it once continued; a rebase refuses to go on until the
    // changes are committed, as git before 2.56 does, which puts the pick back on its list (from
    // 2.56 git keeps it, and the continue commits it, as a cherry-pick's does: git's commit
    // 18f5750beb); a revert writes no `REVERT_HEAD`, and waits only where it picked one
    // before, as a sequencer of several does: continued, it takes the commit as made
    // (`test/exec_test.zig`, "a next commit a hook refuses").
    const message = try messageOf(a, pick);
    if (!as_patch and hookRefuses(repo, message.summary, message.description)) {
        try world.stopWith(repo, operation, head_tree, merged);
        if (!beside) switch (operation) {
            .revert => repo.operation = null,
            .rebase => {},
            else => repo.stopped_at = pick,
        } else if (operation == .cherryPick and repo.operation == .am) {
            stopBesideAm(repo, operation, pick);
        }
        return world.fail(hook_refused, .{});
    }
    try commitPick(world, a, repo, pick, merged.tree);
}

/// A rebase by the apply backend of `repo` stops at the patch of `pick`, which it doesn't apply
/// as it would overwrite a change or an untracked file: it changes nothing, and waits with no file
/// conflicted and the index as HEAD has it (`test/rebase_apply_stop_test.zig`).
fn notApplied(world: *World, repo: *Repo, pick: Pick) Error!void {
    repo.stopped_at = pick;
    repo.patch = try world.keep(pick.commit.summary);
    repo.abort_safety = tipOf(repo);
    repo.applied.clearRetainingCapacity();
    return world.fail("error: patch failed: the merge would overwrite a file\nPatch failed at {s}", .{
        pick.commit.summary,
    });
}

/// The message git commits `pick` with: the commit's own, git's of a revert, or the one a squash
/// or a reword was given.
pub fn messageOf(a: Allocator, pick: Pick) !Rewrite.Message {
    const c = pick.commit;
    return switch (pick.how) {
        .pick => pick.message orelse .{ .summary = c.summary, .description = c.description },
        // A revert of a revert reapplies the commit, but of one reverted twice already (git's
        // sequencer.c, `do_pick_commit`).
        .revert => .{
            .summary = if (std.mem.cutPrefix(u8, c.summary, "Revert \"")) |reverted|
                if (std.mem.startsWith(u8, reverted, "Revert \""))
                    try a.print("Revert \"{s}\"", .{c.summary})
                else
                    try a.print("Reapply \"{s}", .{reverted})
            else
                try a.print("Revert \"{s}\"", .{c.summary}),
            .description = try a.print("This reverts commit {s}.", .{c.sha}),
        },
        .squash => pick.message orelse .{ .summary = c.summary, .description = c.description },
    };
}

/// The commit of `pick` with the files `tree` is made on HEAD of `repo`, which names it.
pub fn commitPick(world: *World, a: Allocator, repo: *Repo, pick: Pick, tree: []const Entry) !void {
    const c = pick.commit;
    const head = pickedOnto(world, repo);
    const message = try messageOf(a, pick);
    const made: repo_file.Made = switch (pick.how) {
        .pick => .{
            .parents = if (head) |h| try a.dupe([]const u8, &.{h.sha}) else &.{},
            .tree = tree,
            .summary = message.summary,
            .description = message.description,
            .author = c.author,
        },
        .revert => .{
            .parents = if (head) |h| try a.dupe([]const u8, &.{h.sha}) else &.{},
            .tree = tree,
            .summary = message.summary,
            .description = message.description,
            .author = world.madeBy(repo),
        },
        .squash => .{
            .parents = if (head) |h| h.parents else &.{},
            .tree = tree,
            .summary = message.summary,
            .description = message.description,
            .author = if (head) |h| h.author else c.author,
        },
    };
    const commit = try world.makeCommit(made);
    world.dropHidden(repo, tree);
    try world.setTip(repo, commit.sha);
    // The index the merge wrote holds no conflict resolved before it; a patch applied writes none
    // that forgets them (`nextPatches`).
    if (repo.operation == .rebase and repo.applies_patches) return;
    repo.resolved.clearRetainingCapacity();
    repo.stages.clearRetainingCapacity();
}

/// The steps `repo` has left of `operation` are applied, oldest first, until one stops, and the
/// operation is over once none is left: a rebase sets the branch it rebases to the last commit,
/// and checks it out. Between two picks of a cherry-pick something outside may change the
/// repository (`midway`). Where a step fails, the operation waits, but where none was applied of
/// a cherry-pick or a revert, which git gives up; `went_on` says one was, by a continue.
pub fn runTodo(
    world: *World,
    a: Allocator,
    repo: *Repo,
    operation: t.Operation,
    effect: M.Effect,
    went_on: bool,
) Error!void {
    var done: u8 = 0;
    while (repo.todo.items.len != 0) : (done += 1) {
        if (done != 0 and operation == .cherryPick) try midway(world, a, repo, effect, done);
        const pick = repo.todo.orderedRemove(0);
        applyPick(world, a, repo, operation, pick) catch |e| {
            if (repo.operation == null and repo.conflicts.items.len == 0) {
                if (operation == .rebase or done != 0 or went_on) {
                    repo.operation = operation;
                } else endOperation(repo);
            }
            // Where a pick or a revert waits, git's sequencer keeps where it left HEAD, which an
            // abort rewinds from alone (`abort-safety`).
            if (operation != .rebase and repo.operation == operation) repo.abort_safety = tipOf(repo);
            return e;
        };
        try marked(world, repo, pick.marks);
    }
    finish(world, repo, operation) catch |e| return e;
}

/// The steps `marks` names were done, with the `update-ref` and the `label` after them: HEAD is
/// where those branches of the restack in progress go (`Restacking`).
pub fn marked(world: *World, repo: *Repo, marks: []const []const u8) !void {
    const restack = if (repo.restack) |*r| r else return;
    const head = tipOf(repo) orelse return;
    for (marks) |branch| try restack.at.append(world.w(), .{ .name = branch, .sha = head });
}

/// The rebase, cherry-pick or revert of `repo` applied its last step: a rebase sets the branch it
/// rebases to HEAD, and checks it out.
fn finish(world: *World, repo: *Repo, operation: t.Operation) !void {
    if (operation == .rebase) if (repo.restack) |restack| {
        // The refs of `update-ref`, which git writes once the rebase ends, and the `exec` at its
        // end, which keeps where each branch went onto its parent as its base.
        for (restack.branches, 0..) |branch, i| {
            const parent = if (repo_file.stackedOf(repo.git, branch)) |s| s.parent else continue;
            const base = if (i == 0) restack.onto else refIn(restack.at.items, restack.branches[i - 1]) orelse continue;
            try repo_file.keepParent(world, repo.git, branch, parent, base);
            if (i + 1 == restack.branches.len) continue;
            const at = refIn(restack.at.items, branch) orelse continue;
            try setRef(world.w(), &repo.git.branches, branch, at);
        }
    };
    if (operation == .rebase) if (repo.head_name) |branch| {
        if (tipOf(repo)) |tip| try setRef(world.w(), &repo.git.branches, branch, tip);
        repo.branch = branch;
        repo.detached_at = "";
    };
    endOperation(repo);
}

/// HEAD of `repo` names no branch, at `commit`, or at none: the working tree follows it, as no
/// tracked file is changed. A rebase begins so, keeping the branch it rebases in `head_name`.
pub fn detachAt(world: *World, repo: *Repo, commit: ?[]const u8) !void {
    try world.materialize(repo);
    if (!eql(repo.branch, detached)) repo.head_name = repo.branch;
    repo.branch = detached;
    repo.detached_at = commit orelse "";
}

/// A rebase of `repo` stopped at an `edit` step: it waits with no conflicted file for the commit
/// to be changed, and the changes of the working tree stay. With `pending` 1, a commit is left to
/// pick that conflicts with the one stopped at: both change the lines of `conflicted`, which the
/// last commit has. HEAD names no branch meanwhile.
pub fn stopToEdit(world: *World, repo: *Repo, pending: u32) !void {
    const tip = tipOf(repo) orelse return;
    try world.materialize(repo);
    resetIndex(repo);
    endOperation(repo);
    try detachAt(world, repo, tip);
    repo.orig_head = tip;
    if (pending != 0) if (try world.headText(world.w(), repo, conflicted)) |was| {
        const theirs = try world.makeCommit(.{
            .parents = &.{tip},
            .tree = try edited(world.w(), world.headTree(repo), &.{.{
                .path = conflicted,
                .blob = try world.text(try conflictingText(world, was, "elsewhere")),
            }}),
            .summary = "Change app.js elsewhere",
            .author = world.at(repo_file.other_author),
        });
        unchange(repo, conflicted);
        const ours: Edit = .{ .path = conflicted, .blob = try world.text(try conflictingText(world, was, "here")) };
        _ = try world.commitEdits(repo, "Change app.js here", &.{ours}, world.at(repo_file.other_author));
        try repo.todo.append(world.w(), .{ .commit = theirs });
    };
    repo.operation = .rebase;
    repo.editing = true;
}

/// `text` with one to three of its lines changed, eight lines apart, each with `tag` after it, or
/// lines with it added where it is too short: two texts of other tags made of one text conflict in
/// each of those lines. How many, the session's seed says.
pub fn conflictingText(world: *World, text: []const u8, tag: []const u8) ![]const u8 {
    const a = world.w();
    var lines: std.ArrayList(text_file.Line) = .empty;
    try lines.appendSlice(a, try text_file.split(a, text));
    const count = 1 + world.seed % 3;
    for (0..count) |n| {
        const place = 1 + 8 * n;
        if (place < lines.items.len) {
            lines.items[place].text = try a.print("{s} // {s}", .{ lines.items[place].text, tag });
        } else {
            if (lines.items.len != 0) lines.items[lines.items.len - 1].end = true;
            try lines.append(a, .{ .text = try a.print("{s} {d}", .{ tag, n + 1 }) });
        }
    }
    return text_file.join(a, lines.items);
}

/// A `git am` of `repo` run in a terminal, or a rebase that applies patches, `operation`, stops at
/// the patch of `subject`, which doesn't apply: it changes nothing, and waits with no file
/// conflicted and the index as HEAD has it. `left` are the patches of the mailbox after it, or the
/// commits the rebase has left to pick
/// (docs/adr/index.md#0177,
/// docs/adr/index.md#0181).
pub fn stopNotApplied(
    world: *World,
    repo: *Repo,
    operation: t.Operation,
    subject: []const u8,
    left: []const Patch,
) !void {
    std.debug.assert(operation == .am or operation == .rebase);
    if (repo.operation == null) {
        repo.orig_head = tipOf(repo);
        repo.todo.clearRetainingCapacity();
        repo.stopped_at = null;
        repo.head_name = null;
    }
    if (operation == .rebase and !eql(repo.branch, detached)) try detachAt(world, repo, tipOf(repo));
    repo.abort_safety = tipOf(repo);
    repo.operation = operation;
    repo.applies_patches = operation == .rebase;
    repo.pending = @intCast(left.len);
    repo.editing = false;
    repo.squashing = false;
    repo.merge_head = null;
    repo.conflicts.clearRetainingCapacity();
    repo.applied.clearRetainingCapacity();
    repo.patch = try world.keep(subject);
    repo.patch_author = null;
    repo.patches.clearRetainingCapacity();
    for (left) |patch| try repo.patches.append(world.w(), try keepPatch(world, patch));
}

/// `patch` with its texts kept by the world, as a patch that waits past the call is.
fn keepPatch(world: *World, patch: Patch) !Patch {
    return .{
        .subject = try world.keep(patch.subject),
        .does = patch.does,
        .path = try world.keep(patch.path),
        .before = if (patch.before) |text| try world.keep(text) else null,
        .after = if (patch.after) |text| try world.keep(text) else null,
        .author = patch.author,
    };
}

/// A `git am` of `patches` run in a terminal in `repo`, which is at rest with the index as HEAD
/// has it: each is applied in turn, until one stops, conflicted or not applied, and the am waits
/// there; it is over where each applied.
pub fn amIn(world: *World, repo: *Repo, patches: []const Patch) Error!void {
    std.debug.assert(repo.operation == null and patches.len != 0);
    endOperation(repo);
    repo.orig_head = tipOf(repo);
    repo.stopped_at = null;
    repo.operation = .am;
    repo.conflicts.clearRetainingCapacity();
    repo.applied.clearRetainingCapacity();
    for (patches) |patch| try repo.patches.append(world.w(), try keepPatch(world, patch));
    repo.pending = @intCast(patches.len);
    try nextPatches(world, repo);
}

/// The patch `patch` of a `git am` or a rebase that applies patches, which changes a file's
/// lines, applied to `repo` with a merge of three texts, as `--3way` does: committed where its
/// lines merge, else stopped at with the conflict in the file. One without texts changes the lines
/// of `conflicted` as HEAD has them another way. Whether it stopped; null where HEAD has no file
/// for it, where it doesn't apply.
fn applyConflicting(world: *World, a: Allocator, repo: *Repo, operation: t.Operation, patch: Patch) !?bool {
    const path = if (patch.path.len != 0) patch.path else conflicted;
    const ours = try world.headText(a, repo, path) orelse return null;
    const before = patch.before orelse try conflictingText(world, ours, "as it was");
    const after = patch.after orelse try conflictingText(world, ours, "by mail");
    const merged = try text_file.merge(a, before, ours, after, .{ .ours = "HEAD", .theirs = patch.subject });
    if (merged.conflicts == 0) {
        const edit: Edit = .{ .path = path, .blob = try world.text(merged.text) };
        _ = try world.commitEdits(repo, patch.subject, &.{edit}, patch.author orelse world.madeBy(repo));
        return false;
    }
    const head = world.headTree(repo);
    const stages: repo_file.Stages = .{
        .path = path,
        .base = before,
        .ours = ours,
        .theirs = after,
        .merged = merged.text,
    };
    try world.stopWith(repo, operation, head, .{ .tree = head, .conflicts = &.{stages} });
    repo.abort_safety = tipOf(repo);
    return true;
}

/// The `git am` or the rebase that applies patches of `repo` goes on past the patch it stopped at,
/// committed or skipped: each patch left comes in turn and is applied, until one stops, or none is
/// left and the operation is over. git stops at a patch that conflicts or is not applied, and the
/// command that went on to it has done what it was asked
/// (docs/adr/index.md#0187). A patch that
/// adds a file HEAD or the working tree has doesn't apply. The files resolved at the patch before
/// are kept where the next stops not applied, as git keeps them, and forgotten where it stops at a
/// conflict or none is left, where the status names none
/// (`test/fake_git_test.zig`, "a series continued past a conflict resolved").
pub fn nextPatches(world: *World, repo: *Repo) Error!void {
    const operation = repo.operation.?;
    while (repo.pending != 0) {
        const next: Patch = if (repo.patches.items.len != 0)
            repo.patches.orderedRemove(0)
        else
            .{ .subject = if (operation == .rebase) rebased_commit else mailbox_patch, .does = .conflicts };
        repo.pending -= 1;
        repo.patch = next.subject;
        repo.patch_author = next.author;
        const applies = switch (next.does) {
            .conflicts => if (try applyConflicting(world, world.w(), repo, operation, next)) |stopped| {
                if (stopped) return;
                continue;
            } else false,
            .notApplied => false,
            .adds => !changed(repo, next.path) and !world.inHead(repo, next.path),
        };
        if (!applies) {
            repo.applied.clearRetainingCapacity();
            repo.abort_safety = tipOf(repo);
            return;
        }
        const adds: Edit = .{ .path = next.path, .blob = try world.text(repo_file.patched) };
        _ = try world.commitEdits(repo, next.subject, &.{adds}, next.author orelse world.madeBy(repo));
    }
    // git keeps the conflicts resolved, which the status names where a merge, a pick or a revert
    // waits after a `git am`.
    if (repo.after_am == null) {
        repo.resolved.clearRetainingCapacity();
        repo.stages.clearRetainingCapacity();
    }
    try finish(world, repo, operation);
}

/// What a pop of a stash makes of one of its tracked files: the text the file holds after it,
/// none for a deletion, or its conflict.
const Popped = union(enum) { text: ?[]const u8, conflict: repo_file.Stages };

/// The stash at `place` of `repo` is popped, as git pops it. As in git, the stash's changes of
/// tracked files are merged with the index, from the commit the stash was made on, each file as
/// `mergeTrees` merges it, and its untracked files restored, each on its own. The merge is refused
/// where the working tree changed a file the stash holds beyond the index. A pop that merges
/// cleanly leaves the index as it was, with the stash's new files added; one that conflicts leaves
/// what it merged in the index, and the conflicted files with no operation, their markers naming
/// the index "Updated upstream" and the stash "Stashed changes". Untracked files are restored only
/// if none is in the way. A pop that fails in any of these keeps the stash, but for one that
/// conflicts with no untracked file in the way, which git says on stdout alone: the executor drops
/// it then, as GitHub Desktop's `popStashEntry` does, where `drops` says so, as a terminal's
/// doesn't.
pub fn popStash(world: *World, a: Allocator, repo: *Repo, place: usize, drops: bool) Error!void {
    const stash = &repo.git.stashes.items[place];
    const base: []const Entry = if (world.commitOf(stash.base)) |c| c.tree else &.{};
    const in_way = for (stash.files.items) |file| {
        if (file.kind == .new and (changed(repo, file.path) or hasChange(repo.hidden.items, file.path)))
            break file.path;
    } else null;
    const overwritten = for (stash.files.items) |file| {
        if (file.kind != .new and changed(repo, file.path) and !has(repo.staged.items, file.path))
            break file.path;
    } else null;
    // What each tracked file of the stash becomes, merged with what the index holds.
    const popped = try a.alloc(?Popped, stash.files.items.len);
    var stops = false;
    for (stash.files.items, popped) |file, *out| {
        out.* = null;
        if (overwritten != null) continue;
        if (file.kind == .new and !has(stash.added.items, file.path)) continue;
        const theirs: ?[]const u8 = if (file.kind == .deleted) null else textIn(stash.texts.items, file.path);
        const ours = try world.indexText(a, repo, file.path);
        const was = try world.treeText(a, base, file.path);
        if (optionalEql(ours, theirs) or optionalEql(was, theirs)) continue;
        if (optionalEql(ours, was)) {
            out.* = .{ .text = theirs };
            continue;
        }
        var stages: repo_file.Stages = .{
            .path = file.path,
            .base = was,
            .ours = ours,
            .theirs = theirs,
            .merged = "",
        };
        if (ours != null and theirs != null) {
            const merged = try text_file.merge(a, was orelse "", ours.?, theirs.?, .{
                .ours = "Updated upstream",
                .theirs = "Stashed changes",
            });
            if (merged.conflicts == 0) {
                out.* = .{ .text = merged.text };
                continue;
            }
            stages.merged = merged.text;
        } else stages.merged = (ours orelse theirs).?;
        out.* = .{ .conflict = stages };
        stops = true;
    }
    if (stops) {
        repo.conflicts.clearRetainingCapacity();
        repo.resolved.clearRetainingCapacity();
        repo.stages.clearRetainingCapacity();
        repo.applied.clearRetainingCapacity();
    }
    for (stash.files.items, popped) |file, out| {
        // A file git doesn't track comes back where nothing is in its way, though another is in
        // the way of one; the others where no change of the working tree would be overwritten.
        if (file.kind == .new and !has(stash.added.items, file.path)) {
            if (changed(repo, file.path) or hasChange(repo.hidden.items, file.path)) continue;
            try bringBack(world, repo, stash, file);
            continue;
        }
        const result = out orelse continue;
        const path = try world.keep(file.path);
        // Giving the conflicts up sets back what the merge changed, a change in the index before
        // it among them, and keeps the untracked files.
        if (stops) try repo.applied.append(world.w(), path);
        switch (result) {
            .conflict => |stages| {
                try repo.conflicts.append(world.w(), stages.conflict());
                repo.conflicts.items[repo.conflicts.items.len - 1].path = path;
                try world.keepStages(repo, stages);
                unchange(repo, path);
                try repo.changes.append(world.w(), .{ .path = path, .kind = .modified });
                try world.setWorking(repo, path, stages.merged);
            },
            .text => |text| {
                const index = try world.indexText(a, repo, path);
                try takeFile(world, repo, path, text, stops or has(stash.added.items, path));
                // A clean pop sets the index back to what it held.
                const now = try world.headText(a, repo, path);
                if (!stops and !has(stash.added.items, path) and !optionalEql(index, now) and changed(repo, path)) {
                    if (index) |held| try setText(world.w(), &repo.partly, path, try world.keep(held));
                }
            },
        }
        if (eql(file.path, ".gitignore")) try world.ignore(repo, stash.ignored);
    }
    if (overwritten == null and in_way == null) {
        if (stops and !drops) return world.fail("CONFLICT (content): Merge conflict", .{});
        _ = repo.git.stashes.orderedRemove(place);
        if (stops) return world.fail("The stash was restored with conflicts, and dropped.", .{});
        return;
    }
    return world.fail("{s}{s}The stash entry is kept in case you need it again.", .{
        if (overwritten) |path| try world.w().print(
            "error: Your local changes to the following files would be overwritten by merge:\n\t{s}\n" ++
                "Please commit your changes or stash them before you merge.\nAborting\n",
            .{path},
        ) else "",
        if (in_way) |path| try world.w().print(
            "{s} already exists, no checkout\nerror: could not restore untracked files from stash\n",
            .{path},
        ) else "",
    });
}

/// The change `file` of `stash` is one of the working tree of `repo` again, holding what the stash
/// holds of it.
pub fn bringBack(world: *World, repo: *Repo, stash: *const repo_file.Stash, file: t.ChangedFile) !void {
    try repo.changes.append(world.w(), file);
    if (textIn(stash.texts.items, file.path)) |text| try world.setWorking(repo, file.path, text);
}

/// The current branch of `repo` is rebased onto `branch`, as `rebaseOntoCommit` does. Changes git
/// tracks make it refuse, untracked files don't.
pub fn rebaseOnto(world: *World, a: Allocator, repo: *Repo, effect: M.Effect, branch: []const u8) Error!void {
    try world.noRebase(repo);
    try world.noTrackedChanges(repo, "rebase");
    const onto = refIn(repo.git.branches.items, branch) orelse
        return world.fail("there is no branch named {s}", .{branch});
    return rebaseOntoCommit(world, a, repo, effect, onto, branch);
}

/// The current branch of `repo` is rebased onto the commit `onto`, which `named` names, as git's
/// rebase does: HEAD goes to `onto`, naming no branch, and the commits the branch has that `onto`
/// lacks are picked onto it, oldest first, but merges and those whose changes it has; one may stop
/// at a conflict, and the rebase waits with the rest. Once each is picked, the branch names the
/// last, and is checked out. A branch that has no commit of its own is set to `onto`. A branch
/// that has `onto` is up to date where no merge is on the way from its tip to `onto`, and else
/// picked onto it all the same (`can_fast_forward` of git's builtin/rebase.c).
pub fn rebaseOntoCommit(
    world: *World,
    a: Allocator,
    repo: *Repo,
    effect: M.Effect,
    onto: []const u8,
    named: []const u8,
) Error!void {
    const ours = tipOf(repo) orelse return world.fail("fatal: invalid upstream '{s}'", .{named});
    // Up to date, though another git holds the lock of the index.
    if (try world.isAncestor(a, onto, ours) and linearTo(world, onto, ours)) return;
    try world.indexFree(a, repo);
    if (try world.isAncestor(a, ours, onto)) return world.moveTo(a, repo, onto, "rebase");
    try world.identified(repo);
    const theirs = try world.reach(a, &.{onto});
    const mine = try world.walk(a, &.{ours}, 0, std.math.maxInt(usize));
    var picks: std.ArrayList(Pick) = .empty;
    var i = mine.len;
    while (i > 0) {
        i -= 1;
        const c = mine[i];
        if (theirs.has(c) or c.merge()) continue;
        try picks.append(a, .{ .commit = c });
    }
    const branch = repo.branch;
    try world.checkout(a, repo, onto, null);
    endOperation(repo);
    repo.head_name = if (eql(branch, detached)) null else branch;
    repo.orig_head = ours;
    // With `rebase.backend = apply`, each commit is applied as a patch (`applyPick`).
    if (mainOf(repo).rebase_applies) {
        repo.operation = .rebase;
        repo.applies_patches = true;
    }
    try repo.todo.appendSlice(world.w(), picks.items);
    return runTodo(world, a, repo, .rebase, effect, false);
}

/// Whether the first parents from the commit `tip` reach `base` without passing a merge, as
/// `is_linear_history` of git's builtin/rebase.c walks them.
fn linearTo(world: *const World, base: []const u8, tip: []const u8) bool {
    var at = world.commitOf(tip);
    while (at) |c| : (at = world.commitOf(c.parents[0])) {
        if (eql(c.sha, base) or c.parents.len == 0) return true;
        if (c.merge()) return false;
    }
    return true;
}

/// What the worktrees of the repository of `repo` share may have changed: the status read
/// of each since is no longer its. Where `outside` says a change from outside made it, `repo`
/// reports its status; a command's call reads it after the command. The others are told by their
/// file watchers, which watch the git folder they share, whoever wrote it.
pub fn sharersChanged(world: *World, repo: *Repo, outside: bool) void {
    for (world.repos.items) |other| if (other.git == repo.git) {
        if (outside and other == repo) continue;
        other.read_at = null;
        // A command's own call reads the status of its working tree after it (ADR 0137).
        other.after_command = if (!outside and other == repo) .changed else .read;
        if (outside or other != repo) other.changed_outside = true;
    };
}

/// While an effect that changes things is in flight, between its stages, something outside
/// changes the repository now and then, as `disturb` of outside.zig does: one time in sixteen, by
/// the seed, the stage `stage` and how far the session went, as the effect in flight has it changed
/// (`World.in_flight`). The file watcher reports it.
pub fn midway(world: *World, a: Allocator, repo: *Repo, effect: M.Effect, stage: u8) !void {
    const changeOutside = world.in_flight orelse return;
    var hasher: std.hash.Wyhash = .init(world.seed);
    hasher.update(@tagName(effect));
    hasher.update(&.{stage});
    hasher.update(std.mem.asBytes(&world.version));
    hasher.update(std.mem.asBytes(&world.next_sha));
    const drawn = hasher.final();
    if (drawn % 16 != 0) return;
    var prng: std.Random.DefaultPrng = .init(drawn);
    try changeOutside(world, a, repo, prng.random());
    repo.changed_outside = true;
    sharersChanged(world, repo, true);
}

/// The folder at `path` went to the trash: it is gone from the disk, as a repository's folder moved
/// away is (`Away.gone`), and what reads it finds no folder; what a command left there goes with
/// it. The linked worktrees of a repository in it keep their folders, which hold no repository any
/// more, as their git folders were in it; a linked worktree in the trash is one the main one still
/// lists, as git does until it is pruned (`test/fake_git_test.zig`, "a repository's folder in the
/// trash is gone, and its linked worktrees hold no repository" and "a linked worktree's folder in
/// the trash is gone, and the main one lists it still").
pub fn trash(world: *World, path: []const u8) void {
    world.forgetLeftover(path);
    const repo = world.find(path) orelse return;
    repo.away = .gone;
    if (repo.main == null) for (repo.worktrees.items) |linked| {
        if (world.find(linked)) |tree| tree.away = .not_repository;
    };
}

/// A status read of the working tree at `path` failed: after a command that changed it, its
/// status is unread (`AfterCommand`).
pub fn unread(world: *World, path: []const u8) void {
    const repo = world.find(path) orelse return;
    if (repo.after_command == .changed) repo.after_command = .failed;
}

/// A folder at `path` holds no repository, but what a command left there.
pub fn leave(world: *World, path: []const u8, what: Leftover) !void {
    if (path.len == 0 or world.find(path) != null) return;
    for (world.leftovers.items) |*known| if (eql(known.path, path)) {
        known.what = what;
        return;
    };
    try world.leftovers.append(world.w(), .{ .path = try world.keep(path), .what = what });
}

/// What `.gitignore` of the repository of the call's subject holds follows the file (`settle`).
pub fn settleSubject(world: *World, subject: ?M.Subject) !void {
    const path = (subject orelse return).repository orelse return;
    try world.settle(world.find(path) orelse return);
}

/// The saved state names no worktree open in `repository`.
pub fn forgetOpenWorktree(world: *World, repository: []const u8) void {
    for (world.open_worktrees.items, 0..) |open, i| if (eql(open.repository, repository)) {
        _ = world.open_worktrees.orderedRemove(i);
        return;
    };
}

/// Whether the saved state keeps `tag` of `repository` as one that waits for a push.
pub fn waitsToPush(world: *const World, repository: []const u8, tag: []const u8) bool {
    for (world.tags_to_push.items) |held| if (eql(held.repository, repository)) return has(held.tags, tag);
    return false;
}

/// What `repo` keeps of its issues, which its worktrees share: an empty store where it keeps none
/// yet, which a write fills.
pub fn issuesOf(world: *World, repo: *Repo) !*issues_file.Store {
    if (repo.git.issues) |store| return store;
    const store = try issues_file.empty(world.w(), world.seed);
    repo.git.issues = store;
    return store;
}

/// What `repo` keeps of its issues, as `issuesOf` gives it, holding the `.gitissuez` of its working
/// tree, which the library reads there as it reads a real one's.
pub fn issuesAt(world: *World, a: Allocator, repo: *Repo) !*issues_file.Store {
    const store = try issuesOf(world, repo);
    try issues_file.holdConfig(world.w(), store, try world.workingText(a, repo, issues_file.config_file));
    return store;
}

/// The mirrors of `request` written to the `.gitissuez` of the working tree of `repo`, a change of
/// it git lists, and, where `trusts`, this clone's trust in those added, changed and removed, as the
/// executor of `Git.EditMirrors` writes them; or refused, with nothing written.
pub fn editMirrors(world: *World, a: Allocator, repo: *Repo, request: t.MirrorsEdit, trusts: bool) !void {
    const store = try issuesAt(world, a, repo);
    const was = issues_file.configOf(store);
    const refused = issues_file.editMirrors(world.w(), store, request, trusts) catch |e| switch (e) {
        error.OutOfMemory => return error.OutOfMemory,
        else => return world.refuse("{s}", .{@import("issuez").errors.describe(e) orelse @errorName(e)}),
    };
    if (refused) |refusal| return world.failAs(refusals.mirrorError(refusal.reason), "{s}", .{refusal.name});
    if (issues_file.configOf(store)) |now| {
        if (was == null or !eql(was.?, now)) try world.writeText(repo, issues_file.config_file, now);
    }
}

/// The remote a fetch of the current branch of `repo` uses, by its name, which a read of its issues
/// counts what is not pushed to; null where it has none.
pub fn issuesRemote(world: *const World, repo: *const Repo) ?[]const u8 {
    const branch: ?[]const u8 = if (eql(repo.branch, repo_file.detached)) null else repo.branch;
    return (world.remoteOf(repo.git, branch) orelse return null).name;
}

/// The branch `name` of `repo`, as the world keeps its name; one only a remote has is made
/// here, with its upstream there, as git's switch does for one remote that has it.
pub fn branchFor(world: *World, repo: *Repo, name: []const u8) !?[]const u8 {
    if (refName(repo.git.branches.items, name)) |kept| return kept;
    var found: ?struct { *Link, []const u8 } = null;
    for (repo.git.remotes.items) |*link| if (refIn(link.tracking.items, name)) |tip| {
        if (found != null) return null;
        found = .{ link, tip };
    };
    const link, const tip = found orelse return null;
    const kept = try world.keep(name);
    try setRef(world.w(), &repo.git.branches, kept, tip);
    try world.setUpstream(repo, kept, link.name, kept);
    return kept;
}

/// The signature of the commit `sha`, as git checks it (src/exec/signing.zig): good of a GPG key
/// gpg has, which names its owner and its long id; of one it lacks, the key is missing; of an SSH
/// key, unchecked, as git has no allowed signers file.
fn signatureOf(world: *World, sha: []const u8) ?t.Signature {
    const key = (world.commitOf(sha) orelse return null).signed orelse return null;
    if (key.format == .ssh) return .{ .sha = sha, .format = .ssh, .check = .unchecked };
    for (repo_file.installed_keys) |found| if (eql(found.key.id, key.id)) return .{
        .sha = sha,
        .format = .openpgp,
        .check = .good,
        .signer = found.name,
        .key = found.detail,
    };
    return .{ .sha = sha, .format = .openpgp, .check = .missingKey, .key = key.id };
}

/// Fails where a commit or a tag is to be signed with `key`, which is not there, as gpg and
/// ssh-keygen refuse to sign with it.
pub fn signable(world: *World, signed: ?t.SigningKeyId) Failed!void {
    const key = signed orelse return;
    for (repo_file.installed_keys) |found| if (eql(found.key.id, key.id)) return;
    return world.fail("error: gpg failed to sign the data", .{});
}

/// The diff `request` asks for of `repo`, as the executor reads git's patch of it
/// (src/exec/changes.zig), made from what the files hold (`text.diff`): of a file of the working
/// tree, as it is there against the last commit; of a file of the commits named, from before the
/// oldest to the newest; of a file of the current branch's stash, as the stash holds it against
/// the commit it was made on, one git didn't track against nothing. A file that is new or deleted
/// is shown whole, and no hunk of it grows; a diff of the whole file is one hunk, and an expanded
/// one is cut out of it. A conflicted file of the working tree has no lines. A binary says so, and
/// a file too long to read is none, where the two sides differ; a file not in UTF-8 says so where
/// its lines are, and so does one with a bidirectional control in a line or a header; hiding white
/// space, a file that changes nothing else says so. The diff of commits without a file names the
/// files they changed, by path, and the signature of one commit.
pub fn diffOf(world: *World, a: Allocator, repo: *Repo, request: t.DiffRequest) Error!t.LoadedDiff {
    const of = request.of();
    const path = of.path() orelse switch (of) {
        .commits => |picked| return .{
            .files = try filesBetween(world, a, picked.shas),
            .signature = if (picked.shas.len == 1) signatureOf(world, picked.shas[0]) else null,
        },
        else => unreachable,
    };
    const old: ?[]const u8, const new: ?[]const u8 = switch (of) {
        .commits => unreachable,
        .working => sides: {
            // A file with no change that neither the last commit nor the index has is read from
            // the folder, where it is not.
            if (!changed(repo, path) and !world.inHead(repo, path) and !world.inIndex(repo, path))
                return world.fail("error: Could not access '{s}'", .{path});
            if (!changed(repo, path)) return .{ .path = path };
            const head = try world.headText(a, repo, path);
            const working = try world.workingText(a, repo, path);
            // A conflicted file is diffed as the working tree has it where the last commit has it
            // too, its markers among its lines, and as a new file where HEAD deleted it; else git
            // names it unmerged, with no lines.
            if (conflictAt(repo.conflicts.items, path)) |i| {
                const c = repo.conflicts.items[i];
                if (working == null or c.incoming == .deleted or (head == null and c.head != .deleted))
                    return .{ .path = path };
            }
            break :sides .{ head, working };
        },
        .commit => |file| sides: {
            if (file.shas.len == 0) return world.fail("no commit is named", .{});
            for (file.shas) |named| if (world.commitOf(named) == null)
                return world.fail("fatal: bad revision '{s}'", .{named});
            const oldest = world.commitOf(file.shas[file.shas.len - 1]).?;
            const before: []const Entry = if (oldest.parents.len != 0)
                world.commitOf(oldest.parents[0]).?.tree
            else
                &.{};
            const newest = world.commitOf(file.shas[0]).?;
            break :sides .{ try world.treeText(a, before, path), try world.treeText(a, newest.tree, path) };
        },
        // The stash of the commit asked: one git doesn't have fails, as git's diff of it does
        // (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
        .stash => |asked| sides: {
            const place = stashOfCommit(repo, asked.sha) orelse
                return world.fail("fatal: bad object {s}", .{asked.sha});
            const stash = &repo.git.stashes.items[place];
            const base: []const Entry = if (world.commitOf(stash.base)) |c| c.tree else &.{};
            const held = for (stash.files.items) |file| {
                if (eql(file.path, path)) break file;
            } else null;
            const added = has(stash.added.items, path);
            const untracked = if (held) |file| file.kind == .new and !added else false;
            const before = if (untracked) null else try world.treeText(a, base, path);
            const after = if (held) |file|
                if (file.kind == .deleted) null else textIn(stash.texts.items, path)
            else
                before;
            break :sides .{ before, after };
        },
    };
    const differs = if (old) |o| if (new) |n| !eql(o, n) else true else new != null;
    const special = specialOf(path);
    // The executor reads no more than `diff_cap`.
    if (special == .tooLong and differs) return .{ .path = path, .content = .tooLong };
    if (special == .binary and differs) return .{ .path = path, .content = .binary };
    const whole = old == null or new == null;
    const options: text_file.Options = .{
        .context = if (request.extent == .plain or whole) t.DiffHunk.context else std.math.maxInt(u32),
        .ignore_whitespace = request.hideWhitespace,
    };
    const read = try text_file.diff(a, old orelse "", new orelse "", options);
    var loaded: t.LoadedDiff = .{ .path = path, .hunks = read.hunks, .notUtf8 = read.not_utf8 };
    // git names no file whose white space alone changed while it is hidden: the same diff showing
    // white space tells it from one that changed nothing.
    if (request.hideWhitespace and !whole and read.hunks.len == 0) {
        loaded.onlyWhitespace = (try text_file.diff(a, old.?, new.?, .{})).hunks.len != 0;
    }
    if (!whole) switch (request.extent) {
        .plain => text_file.grow(read.hunks, (try text_file.split(a, new.?)).len),
        .wholeFile => {},
        .expanded => |expanded| {
            var all: std.ArrayList(t.DiffLine) = .empty;
            for (read.hunks) |hunk| try all.appendSlice(a, hunk.lines);
            loaded.hunks = try t.DiffHunk.expanded(a, all.items, expanded.shown);
        },
    };
    // The fake keeps no line endings git converts: it warns of none.
    loaded.hiddenBidi = t.DiffHunk.hiddenBidi(loaded.hunks);
    return loaded;
}

/// A number for what `value`, a diff or a request of one, holds: two of one number hold the same,
/// but by a collision of a 64-bit hash.
pub fn diffKey(value: anytype) u64 {
    var h: std.hash.Wyhash = .init(0);
    uim.typed.hash(&h, value);
    return h.final();
}

/// `git switch` to the branch `name` of `repo`, or to one only a remote has, which is made.
pub fn switchTo(world: *World, a: Allocator, repo: *Repo, name: []const u8) Error!void {
    const branch = try branchFor(world, repo, name) orelse
        return world.fail("fatal: invalid reference: {s}", .{name});
    if (world.checkedOutAt(mainOf(repo), branch)) |at_| if (!eql(at_, repo.path))
        return world.fail("fatal: '{s}' is already used by worktree at '{s}'", .{ branch, at_ });
    try world.indexFree(a, repo);
    try world.checkout(a, repo, refIn(repo.git.branches.items, branch).?, branch);
}

/// A fetch of `repo` from the remote `link` reaches it, or fails as `reachRemote` says. git empties
/// `FETCH_HEAD` before it asks the remote (`cmd_fetch` of builtin/fetch.c), so the time of the last
/// fetch, which the status reads from the file, is now also where it fails.
pub fn reachFetching(world: *World, repo: *Repo, link: *const Link) Failed!void {
    world.reachRemote(link.url) catch |e| {
        repo.fetched = world.seconds();
        return e;
    };
}

/// The remotes of `git`, in the order of their names, as `git remote` lists them.
pub fn linksByName(a: Allocator, git: *repo_file.GitDir) ![]*Link {
    const links = try a.alloc(*Link, git.remotes.items.len);
    for (links, git.remotes.items) |*place, *link| place.* = link;
    std.mem.sort(*Link, links, {}, struct {
        fn before(_: void, l: *Link, r: *Link) bool {
            return std.mem.lessThan(u8, l.name, r.name);
        }
    }.before);
    return links;
}

/// `repo` fetches from the remote `link` now: what git knows of its branches is what it has,
/// its tags come along, and `FETCH_HEAD` is written.
pub fn fetchNow(world: *World, repo: *Repo, link: *Link) !void {
    try fetchFrom(world, repo, link);
    repo.fetched = world.seconds();
}

/// A fetch of `repo` from the remote `link` by its name, as the executor's fetch of one remote or
/// of every one runs it: that of the current branch's remote writes `FETCH_HEAD`, and that of any
/// other passes `--no-write-fetch-head`, which keeps the file as it was, where it fails too.
pub fn fetchOne(world: *World, repo: *Repo, link: *Link) !void {
    if (ownsFetchHead(world, repo, link)) {
        try reachFetching(world, repo, link);
        return fetchNow(world, repo, link);
    }
    try world.reachRemote(link.url);
    try fetchFrom(world, repo, link);
}

/// What `fetchOne` leaves where it went through, as of the failure of a later step.
pub fn fetchedOne(world: *World, repo: *Repo, link: *Link) !void {
    if (ownsFetchHead(world, repo, link)) return fetchNow(world, repo, link);
    try fetchFrom(world, repo, link);
}

/// Whether `link` is the remote of the branch HEAD is on, or of none where HEAD is detached: the
/// one remote whose fetch by its name writes `FETCH_HEAD`.
fn ownsFetchHead(world: *World, repo: *Repo, link: *const Link) bool {
    const branch: ?[]const u8 = if (eql(repo.branch, detached)) null else repo.branch;
    return world.remoteOf(repo.git, branch) == link;
}

/// `repo` fetches from the remote `link`, as `git fetch --prune` does: what it knows of the
/// remote's branches is what the remote has, the tags it lacks come along, and the remote's
/// HEAD is kept where it kept none.
pub fn fetchFrom(world: *World, repo: *Repo, link: *Link) !void {
    const remote = world.remoteAt(link.url) orelse return;
    const a = world.w();
    link.tracking.clearRetainingCapacity();
    try link.tracking.appendSlice(a, remote.branches.items);
    for (remote.tags.items) |tag| {
        if (refIn(repo.git.tags.items, tag.name) == null) try repo.git.tags.append(a, tag);
    }
    if (link.head == null and refIn(remote.branches.items, remote.head) != null) link.head = remote.head;
}

/// Whether the saved state keeps `branch` of `repository` pinned.
pub fn isPinned(world: *const World, repository: []const u8, branch: []const u8) bool {
    for (world.pinned_branches.items) |held| if (eql(held.repository, repository)) return has(held.branches, branch);
    return false;
}

/// Of the branches `pinned`, those `branches`, the local branches of a status, lacks, as the
/// executor names them.
pub fn gonePinned(a: Allocator, branches: []const []const u8, pinned: []const []const u8) ![]const []const u8 {
    var gone: std.ArrayList([]const u8) = .empty;
    for (pinned) |branch| if (!has(branches, branch)) try gone.append(a, branch);
    return gone.items;
}

/// The tags of `repo` on the commits of `tip` that `remote` lacks go there, as a push with
/// `--follow-tags` takes them. The first the remote has of a name on another commit, which it
/// refuses, if any.
pub fn sendTags(world: *World, a: Allocator, repo: *Repo, remote: *Remote, tip: []const u8) !?[]const u8 {
    const sent = try world.reach(a, &.{tip});
    var refused: ?[]const u8 = null;
    for (repo.git.tags.items) |tag| if (world.holds(sent, tag.sha)) {
        if (refIn(remote.tags.items, tag.name)) |theirs| {
            if (!eql(theirs, tag.sha) and refused == null) refused = tag.name;
        } else try remote.tags.append(world.w(), tag);
    };
    return refused;
}

/// `branch` of `repo` is pushed to the remote of `link`, with the tags of its commits and the tags
/// `tags`, as the executor pushes it, as GitHub Desktop does: a branch whose upstream is on that
/// remote to the upstream's branch, whatever its name, plainly, which the remote refuses where its
/// branch has commits this one lacks, or by force, which it refuses where its branch is not what
/// the last fetch saw; a branch without one, of any kind, plainly to its own name, which sets its
/// upstream there. A push Push Branch aimed at the branch `aimed` of that remote goes there, by
/// force where `kind` says so; a branch without an upstream tracks it from then on, and one with
/// an upstream keeps it. A tag named that `repo` lacks fails it before anything goes, as git finds
/// no ref for it; one the remote has on another commit fails it once the branch went, as one of
/// the remote (`rejected` of src/exec/remote.zig).
pub fn push(
    world: *World,
    a: Allocator,
    repo: *Repo,
    link: *Link,
    branch: []const u8,
    kind: t.PushKind,
    tags: []const []const u8,
    aimed: ?[]const u8,
) Error!void {
    const tip = refIn(repo.git.branches.items, branch) orelse
        return world.refuse("{s} has no commit to push", .{branch});
    try world.reachRemote(link.url);
    for (tags) |tag| if (refIn(repo.git.tags.items, tag) == null)
        return world.failAs(.@"Remote.Failed", "error: src refspec refs/tags/{s} does not match any", .{tag});
    const remote = world.remoteAt(link.url) orelse
        return world.failAs(.@"Remote.Failed", "fatal: '{s}' does not appear to be a git repository", .{link.url});
    const kept = refName(repo.git.branches.items, branch).?;
    const has_upstream = upstreamIn(repo.git, branch) != null;
    const upstream = if (upstreamIn(repo.git, branch)) |up| if (eql(up.remote, link.name)) up.merge else null else null;
    const to = if (aimed) |name| try world.keep(name) else upstream orelse kept;
    const forced = kind == .force and (aimed != null or upstream != null);
    if (refIn(remote.branches.items, to)) |theirs| {
        if (!forced) {
            if (!try world.isAncestor(a, theirs, tip)) return error.Rejected;
        } else if (refIn(link.tracking.items, to)) |seen| {
            if (!eql(seen, theirs)) return error.Rejected;
        } else return error.Rejected;
    }
    try setRef(world.w(), &remote.branches, to, tip);
    try setRef(world.w(), &link.tracking, to, tip);
    if (aimed != null) {
        if (!has_upstream) try world.setUpstream(repo, kept, link.name, to);
    } else if (upstream == null) try world.setUpstream(repo, kept, link.name, kept);
    const followed = try sendTags(world, a, repo, remote, tip);
    const named = try sendNamed(world, repo, remote, tags);
    // A tag the remote has on another commit is no commit the branch lacks: the push fails as one
    // of the remote, with git's words, and the branch has gone.
    if (followed orelse named) |tag| return world.failAs(
        .@"Remote.Failed",
        "error: failed to push some refs to '{s}'\n! [rejected] refs/tags/{s} -> refs/tags/{s} (already exists)",
        .{ link.url, tag, tag },
    );
}

/// The tags `names` of `repo` go to `remote`, whatever their commit, as a push that names them
/// takes them: the first the remote has of a name on another commit, which it refuses, if any
/// (docs/adr/0253-a-tag-made-in-gitdesk-waits-for-the-next-push.md).
fn sendNamed(world: *World, repo: *Repo, remote: *Remote, names: []const []const u8) !?[]const u8 {
    var refused: ?[]const u8 = null;
    for (repo.git.tags.items) |tag| if (has(names, tag.name)) {
        if (refIn(remote.tags.items, tag.name)) |theirs| {
            if (!eql(theirs, tag.sha) and refused == null) refused = tag.name;
        } else try remote.tags.append(world.w(), tag);
    };
    return refused;
}

/// The index of `repo` is set back to a commit, as `git reset` does: no file is conflicted,
/// and a merge, a cherry-pick or a revert that waited is given up. A rebase or a `git am` waits
/// as it did, at an `edit` step too, and so does a cherry-pick or a revert with commits left,
/// whose sequencer git keeps; the commit that stopped is left out.
pub fn resetIndex(repo: *Repo) void {
    repo.conflicts.clearRetainingCapacity();
    repo.resolved.clearRetainingCapacity();
    repo.stages.clearRetainingCapacity();
    repo.applied.clearRetainingCapacity();
    repo.staged.clearRetainingCapacity();
    repo.back.clearRetainingCapacity();
    repo.partly.clearRetainingCapacity();
    repo.stopped_at = null;
    // git's reset removes the `MERGE_HEAD`, `CHERRY_PICK_HEAD` and `REVERT_HEAD` it keeps beside a
    // `git am`, and keeps the sequencer of one with commits left.
    repo.after_am = sequenceOnly(repo.after_am);
    const keeps = if (repo.operation) |operation| switch (operation) {
        .rebase, .am => true,
        .cherryPick, .revert => repo.todo.items.len != 0,
        .merge, .conflictsLeft => false,
    } else false;
    if (!keeps) endOperation(repo) else leaveRevert(repo);
}

/// The conflicted file `conflicts[i]` of `repo` leaves the conflict as the working tree has it,
/// added to the index (`git add`) or with its entry set to the last commit's (`git reset --`):
/// either way it is no longer conflicted, and git keeps its conflict as resolved. The working
/// tree holds what the conflict left there: the head side where the incoming side deleted the
/// file, which is the last commit's; no file where both deleted it; else the markers, or the
/// incoming side where the head side deleted it, which the last commit has not
/// (docs/adr/index.md#0173,
/// `test/resolve_undo_test.zig`).
/// The file at `path` of `repo` merged again from the stages git keeps of it, as
/// `git checkout -m` writes it, its markers naming the sides "ours" and "theirs"; null where git
/// keeps no stages of it, or a side has no file.
pub fn remerged(world: *World, a: Allocator, repo: *const Repo, path: []const u8) !?[]const u8 {
    const stages = stagesOf(repo, path) orelse return null;
    const ours = stages.ours orelse return null;
    const theirs = stages.theirs orelse return null;
    if (specialOf(path) == .binary) return ours;
    _ = world;
    return (try text_file.merge(a, stages.base orelse "", ours, theirs, .{ .ours = "ours", .theirs = "theirs" })).text;
}

pub fn resolveAsIs(world: *World, repo: *Repo, i: usize, added: bool) !void {
    const taken = repo.conflicts.orderedRemove(i);
    const path = taken.path;
    try repo.resolved.append(world.w(), taken);
    // The status names a conflicted file as modified; resolved, it is a change of the kind the
    // working tree and the last commit make of it, or none.
    const both_deleted = taken.head == .deleted and taken.incoming == .deleted;
    const now = if (both_deleted) null else try world.workingText(world.w(), repo, path);
    try takeFile(world, repo, path, now, added);
}

/// The merge, rebase, cherry-pick, revert or `git am` of `repo` is over.
/// It is given up as git's `--abort` does: the files it changed, conflicted or resolved, are as
/// the last commit has them, and so are those the index held whole; the changes that were never
/// added stay.
pub fn over(repo: *Repo) void {
    endOperation(repo);
    for ([_][]const t.Conflict{ repo.conflicts.items, repo.resolved.items }) |files| {
        for (files) |c| unchange(repo, c.path);
    }
    for (repo.applied.items) |path| unchange(repo, path);
    while (repo.staged.items.len != 0) unchange(repo, repo.staged.items[0]);
    repo.resolved.clearRetainingCapacity();
    repo.conflicts.clearRetainingCapacity();
    repo.stages.clearRetainingCapacity();
    repo.applied.clearRetainingCapacity();
    repo.partly.clearRetainingCapacity();
}

/// What waits in `repo` is given up, as its `--abort` does: `over` it, and HEAD goes back to the
/// commit it named as the operation began, the branch a rebase rebases checked out again, and
/// the files git tracks as that commit has them after a rebase, whose abort resets them hard.
pub fn abandon(world: *World, repo: *Repo) !void {
    const operation = repo.operation;
    const orig = repo.orig_head;
    const branch = repo.head_name;
    try world.materialize(repo);
    over(repo);
    if (operation == .rebase) {
        var i: usize = 0;
        while (i < repo.changes.items.len) {
            const change = repo.changes.items[i];
            if (change.kind != .new or world.inIndex(repo, change.path)) unchange(repo, change.path) else i += 1;
        }
        if (branch) |name| {
            repo.branch = name;
            repo.detached_at = "";
            return;
        }
    }
    if (operation == .merge) return;
    if (orig) |commit| if (!eql(commit, tipOf(repo) orelse "")) try world.setTip(repo, commit);
}

/// The changes of `repo` go to the stash, named as `named` says, and the index and the working
/// tree are those of the last commit again, as after a hard reset, which ends what waits as
/// `resetIndex` does.
pub fn stashChanges(world: *World, repo: *Repo, named: repo_file.Named) !void {
    // Without a change there is nothing to put away, no stash is made and nothing is reset.
    if (repo.changes.items.len == 0) return;
    if (tipOf(repo) == null) return world.fail("You do not have the initial commit yet", .{});
    try world.putAway(repo, repo.changes.items, named);
    repo.changes.clearRetainingCapacity();
    resetIndex(repo);
}

/// The conflicts a command left that is over are given up, as `git reset --merge` does: the
/// index is that of the last commit, the files the command changed are set back, and the
/// changes that were never added stay.
pub fn giveUp(repo: *Repo) void {
    for (repo.applied.items) |path| unchange(repo, path);
    repo.conflicts.clearRetainingCapacity();
    repo.resolved.clearRetainingCapacity();
    repo.stages.clearRetainingCapacity();
    repo.applied.clearRetainingCapacity();
    repo.staged.clearRetainingCapacity();
    repo.partly.clearRetainingCapacity();
}

/// The files the commits `shas`, newest first, change, as git lists them: from before the
/// oldest to the newest, by path, so a file added and deleted between them is absent. Commits
/// of different lines of history list the files of each.
pub fn filesBetween(world: *World, a: Allocator, shas: []const []const u8) ![]const t.ChangedFile {
    if (shas.len == 0) return world.fail("no commit is named", .{});
    for (shas) |named| if (world.commitOf(named) == null) return world.fail("fatal: bad revision '{s}'", .{named});
    const history = try world.firstParents(a, shas[0]);
    const oldest = shas[shas.len - 1];
    const span: []const *const Commit = for (history, 0..) |c, i| {
        if (eql(c.sha, oldest)) break history[0 .. i + 1];
    } else &.{};
    var commits: std.ArrayList(*const Commit) = .empty;
    if (span.len != 0) try commits.appendSlice(a, span) else for (shas) |named| {
        try commits.append(a, world.commitOf(named).?);
    }
    // Whether each path was there before the oldest, and is after the newest.
    var listed: std.ArrayList(t.ChangedFile) = .empty;
    var before: std.ArrayList(bool) = .empty;
    var i = commits.items.len;
    while (i > 0) {
        i -= 1;
        for (commits.items[i].files) |file| {
            const at_ = for (listed.items, 0..) |known, n| {
                if (eql(known.path, file.path)) break n;
            } else at_: {
                try listed.append(a, file);
                try before.append(a, file.kind != .new);
                break :at_ listed.items.len - 1;
            };
            listed.items[at_].kind = file.kind;
        }
    }
    var changes: std.ArrayList(t.ChangedFile) = .empty;
    for (listed.items, before.items) |file, was| {
        const is = file.kind != .deleted;
        if (!was and !is) continue;
        try changes.append(a, .{ .path = file.path, .kind = if (!was) .new else if (!is) .deleted else .modified });
    }
    std.mem.sort(t.ChangedFile, changes.items, {}, byPath);
    return changes.items;
}

/// The changes of `repo` of the files at `paths`, in their order; a path of no change is none.
pub fn changesOf(world: *World, repo: *const Repo, paths: []const []const u8) ![]const t.ChangedFile {
    var some: std.ArrayList(t.ChangedFile) = .empty;
    for (paths) |path| if (changeOf(repo, path)) |change| try some.append(world.w(), change);
    return some.items;
}
