//! The commands of the fake git: how an effect the app core's steps ask for is run, the way its
//! executor runs it, which the function of its area performs (`effects.zig`), the questions git
//! asks, the refusals it makes, the conflicts a command stops at, git's sequencer, `git am` and the
//! pop of a stash, which the areas share, and what an effect the simulator fails or cancels left
//! (docs/adr/index.md#0159).

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const gitdesk_app = @import("gitdesk_app");
const M = gitdesk_app.M;
const t = gitdesk_app.t;
const eql = gitdesk_app.eql;
const optionalEql = gitdesk_app.optionalEql;
const world_file = @import("world.zig");
const World = world_file.World;
const S = world_file.S;
const Failed = World.Failed;
const Error = World.Error;
const repo_file = @import("repository.zig");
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
const dropRef = repo_file.dropRef;
const linkNamed = repo_file.linkNamed;
const upstreamIn = repo_file.upstreamIn;
const placeIn = repo_file.placeIn;
const blobIn = repo_file.blobIn;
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
const TreeMerge = repo_file.TreeMerge;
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

/// A command stopped at the conflicts of `merged`, a merge onto HEAD, whose files are `head`:
/// `repo` is in the middle of `operation`, or, for `conflictsLeft`, the command is over and git
/// keeps nothing of it but the conflicts. Each file the merge changed is in the working tree and
/// the index as it merged it; each conflicted file holds what the merge wrote, git's markers or
/// the side that kept the file, and git keeps its stages. The status names a conflicted file as
/// modified, whichever side deleted it. A rebase that applies patches and waits stops as one still.
pub fn stopWith(world: *World, repo: *Repo, operation: t.Operation, head: []const Entry, merged: TreeMerge) !void {
    const a = world.w();
    try world.materialize(repo);
    // A merge, a pick or a revert that stops while a rebase or a `git am` waits leaves it waiting,
    // as the status names it first; so does a revert beside a merge or a cherry-pick that names
    // the commit it stopped at, whose `MERGE_HEAD` or `CHERRY_PICK_HEAD` the status reads before
    // `REVERT_HEAD`.
    const before_revert = operation == .revert and ((repo.operation == .merge and !repo.squashing) or
        (repo.operation == .cherryPick and repo.stopped_at != null));
    const waits = repo.operation != null and repo.operation != operation and
        (repo.operation == .rebase or repo.operation == .am or before_revert);
    if (!waits) {
        repo.applies_patches = repo.applies_patches and operation == .rebase and repo.operation == .rebase;
        repo.operation = if (operation == .conflictsLeft) null else operation;
    }
    repo.editing = false;
    repo.conflicts.clearRetainingCapacity();
    repo.resolved.clearRetainingCapacity();
    repo.stages.clearRetainingCapacity();
    repo.applied.clearRetainingCapacity();
    for (try diffTrees(a, head, merged.tree)) |file| {
        if (conflictIn(merged.conflicts, file.path)) continue;
        const text = if (blobIn(merged.tree, file.path)) |blob| try world.blobText(a, file.path, blob) else null;
        try takeFile(world, repo, file.path, text, true);
        try repo.applied.append(a, try world.keep(file.path));
    }
    for (merged.conflicts) |stages| {
        const path = try world.keep(stages.path);
        try repo.conflicts.append(a, stages.conflict());
        repo.conflicts.items[repo.conflicts.items.len - 1].path = path;
        try world.keepStages(repo, stages);
        unchange(repo, path);
        try repo.changes.append(a, .{ .path = path, .kind = .modified });
        try world.setWorking(repo, path, stages.merged);
        try repo.applied.append(a, path);
    }
}

fn conflictIn(list: []const repo_file.Stages, path: []const u8) bool {
    for (list) |s| if (eql(s.path, path)) return true;
    return false;
}

/// The working tree and the index of `repo` hold `text` of the file at `path`, or no such file
/// for null, as a change where the last commit holds otherwise; the index the last commit's,
/// where `staged` says not.
pub fn takeFile(world: *World, repo: *Repo, path: []const u8, text: ?[]const u8, staged: bool) !void {
    const a = world.w();
    const kept = try world.keep(path);
    const head = try world.headText(a, repo, path);
    unchange(repo, kept);
    // Without `.gitignore`, nothing is left out.
    if (text == null and eql(path, ".gitignore")) try world.ignore(repo, "");
    const kind: t.ChangeKind = if (text == null)
        .deleted
    else if (head == null)
        .new
    else if (!eql(head.?, text.?))
        .modified
    else
        return;
    if (kind == .deleted and head == null) return;
    try repo.changes.append(a, .{ .path = kept, .kind = kind });
    if (text) |held| try world.setWorking(repo, kept, held);
    if (staged) try repo.staged.append(a, kept);
}

/// The command that runs stopped at the conflicts of `merged`, as `stopWith` leaves them, and
/// fails with git's words.
pub fn stop(world: *World, repo: *Repo, operation: t.Operation, head: []const Entry, merged: TreeMerge) Error {
    world.stopWith(repo, operation, head, merged) catch |e| return e;
    return world.fail("CONFLICT (content): Merge conflict in {s}", .{merged.conflicts[0].path});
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
        if (done != 0 and operation == .cherryPick) try world.midway(a, repo, effect, done);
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
    return world.rebaseOntoCommit(a, repo, effect, onto, branch);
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

/// Fails while `repo` has changes of files git tracks, in the index or beyond it, as a rebase
/// does.
pub fn noTrackedChanges(world: *World, repo: *const Repo, command: []const u8) Failed!void {
    for (repo.changes.items) |change| if (change.kind != .new or world.inIndex(repo, change.path)) {
        return world.fail("error: cannot {s}: You have unstaged changes.\nerror: Please commit or stash them.", .{
            command,
        });
    };
}

/// Fails while a rebase of `repo` waits or a file is conflicted: git starts no other rebase
/// then. A cherry-pick or a revert that waits with nothing conflicted is no hindrance.
pub fn noRebase(world: *World, repo: *const Repo) Failed!void {
    if (repo.operation == .rebase) return world.fail("fatal: It seems that there is already a {s} directory", .{
        if (repo.applies_patches) "rebase-apply" else "rebase-merge",
    });
    if (repo.operation == .am)
        return world.fail("fatal: It looks like 'git am' is in progress. Cannot rebase.", .{});
    try world.noneConflicted(repo);
}

/// Fails unless `repo` is at rest: git starts no merge, cherry-pick or revert while one of
/// them, or a rebase, waits or a file is conflicted.
pub fn atRest(world: *World, repo: *const Repo) Failed!void {
    if (repo.operation) |operation| return world.fail("a {t} is in progress", .{operation});
    try world.noneConflicted(repo);
}

/// Fails unless `repo` is at rest for a merge, a cherry-pick or a revert, which git starts while a
/// rebase or a `git am` waits, as it keeps no `MERGE_HEAD`, `CHERRY_PICK_HEAD` or `REVERT_HEAD`
/// then, but no file may be conflicted (`test/fake_git_test.zig`, "a merge, a pick and a revert
/// run while a rebase or a `git am` waits").
pub fn atRestFor(world: *World, repo: *const Repo) Failed!void {
    if (repo.operation) |operation| switch (operation) {
        .rebase, .am => {},
        else => return world.fail("a {t} is in progress", .{operation}),
    };
    try world.noneConflicted(repo);
}

/// Fails where git knows no one to write a commit of `repo` as: neither the repository's own
/// config nor git's global one names someone, by a name and an email, as git asks with
/// `user.useConfigOnly`.
pub fn identified(world: *World, repo: *Repo) Failed!void {
    const who = mainOf(repo).local_identity orelse world.identity;
    if (who == null or who.?.name.len == 0 or who.?.email.len == 0)
        return world.fail("Author identity unknown\n\n*** Please tell me who you are.", .{});
}

/// Fails where a command that changes the files `paths` of `repo` would overwrite a change of
/// one: git refuses, and changes nothing. `command` is the word git says it with.
pub fn untouched(world: *World, repo: *const Repo, paths: []const []const u8, command: []const u8) Failed!void {
    for (paths) |path| if (changeOf(repo, path)) |change| {
        const untracked = change.kind == .new and !world.inIndex(repo, path);
        const which = if (untracked)
            "The following untracked working tree files"
        else
            "Your local changes to the following files";
        return world.fail("error: {s} would be overwritten by {s}:\n\t{s}\nAborting", .{ which, command, path });
    };
}

/// Fails while `repo` has conflicted files: git leaves no index that holds them.
pub fn noneConflicted(world: *World, repo: *const Repo) Failed!void {
    if (repo.conflicts.items.len != 0) return world.fail("{s} needs merge", .{repo.conflicts.items[0].path});
}

/// The place in `chain`, the commits HEAD continues newest first, of the oldest of the commits
/// `named`, which a reorder or a squash writes again from: each must be a commit of it, and no
/// commit from it on a merge.
pub fn rewritable(world: *World, chain: []const *const Commit, named: []const []const u8) Failed!usize {
    var oldest: usize = 0;
    // git says a commit that is not there is none; the executor refuses one off the branch.
    for (named) |one_named| oldest = @max(oldest, placeIn(chain, one_named) orelse {
        if (world.commitOf(one_named) == null) return world.fail("fatal: Not a valid commit name {s}", .{one_named});
        return world.refuse("{s} is not a commit of the current branch that can be written again", .{one_named});
    });
    for (chain[0 .. oldest + 1]) |c| if (c.merge())
        return world.refuse("the commit {s} is a merge, and is not written again", .{c.sha});
    return oldest;
}

// ---- the executor ----

/// Runs the effect `job` waits for, the way its executor does.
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
    if (effect == .@"Git.Answer") if (world.commandAnswered(call)) |command| {
        if (command == .@"Git.Clone" or keepsStatus(command)) return;
    };
    const path = (subject orelse return).repository orelse return;
    if (world.find(path)) |repo| world.sharersChanged(repo, false);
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
        if (effect == .@"Git.Answer") world.dropWaiting(call);
        return job.fail(.Cancelled, cause);
    }
    // Giving up refuses the question and waits for git's end: it runs no git of its own.
    if (comptime effect == .@"Git.GiveUp") return world.dropWaiting(call);
    world.changing(effect, call, job.request.subject);
    if (try world.lasting(a, effect, request, job.request.subject, job)) |lasted| {
        if (effect == .@"Git.Status") world.unread(request.worktree);
        if (effect == .@"Git.Answer") world.dropWaiting(call);
        return job.fail(lasted.name, lasted.cause);
    }
    // git asks, and waits for the answer (ADR 0252).
    if (comptime M.ResultOf(effect) == t.RemoteEnd) {
        const asked = world.question(effect, request, call, job.aimedAt(Aim)) catch |e| return switch (e) {
            error.Failed => job.fail(world.failed_with, world.cause),
            error.Rejected => unreachable,
            else => |other| other,
        };
        if (asked) |prompt| {
            job.endAs(aimOf(prompt));
            return .{ .prompt = prompt };
        }
    }
    world.in_flight = true;
    defer world.in_flight = false;
    // Something outside may change the repository once the command started. A clone and a new
    // repository run in no repository: one their folder holds stays as it was (`changing`), and so
    // does the answer a clone goes on with. Nor does an effect that keeps the status, the answer
    // that goes on with one among them, which reads no status after it to see such a change.
    const makes = effect == .@"Git.Clone" or effect == .@"Git.Init";
    const goes_on: ?M.Effect = if (effect == .@"Git.Answer") world.commandAnswered(call) else null;
    const in_repository = goes_on != .@"Git.Clone";
    const keeps = keepsStatus(effect) or if (goes_on) |command| keepsStatus(command) else false;
    const of_subject = if (job.request.subject) |s| s.repository else null;
    if (!keeps and !makes) if (in_repository) if (of_subject) |path| {
        if (world.find(path)) |repo| try world.midway(a, repo, effect, 0);
    };
    const ran = if (comptime effect == .@"Git.Answer")
        world.answered(a, request, call, job.request.subject)
    else
        world.run(a, effect, request, job.request.subject);
    world.in_flight = false;
    try world.settleSubject(job.request.subject);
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

// ---- git's questions (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md) ----

/// A command that asked, and waits for the answer: what the executors keep by the id of its call.
pub const Waiting = struct {
    call: u64,
    /// The command, which runs once its question is answered.
    request: M.Request,
    /// What it asks now.
    prompt: t.GitPrompt,
    /// How many answers it was handed.
    answers: u8 = 0,
};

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
        const waiting = world.waitingOf(call) orelse return null;
        waiting.answers += 1;
        const drawn = drawFor(world, call, waiting.answers);
        switch (waiting.prompt) {
            .credentials => if (drawn % 4 == 0) {
                world.dropWaiting(call);
                const refused = "fatal: Authentication failed for 'https://{s}/'";
                return world.failAs(.@"Remote.Failed", refused, .{asked_host});
            },
            .passphrase => if (drawn % 3 == 0) {
                if (waiting.answers >= 3) {
                    world.dropWaiting(call);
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
    world.dropWaiting(call);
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
    const waiting = world.waitingOf(call) orelse return world.run(a, .@"Git.Answer", request, subject);
    const command = waiting.request;
    world.dropWaiting(call);
    switch (command) {
        inline else => |asked, effect| {
            if (comptime M.ResultOf(effect) != t.RemoteEnd or effect == .@"Git.Answer") unreachable;
            return world.run(a, effect, asked, subject);
        },
    }
}

/// The command the call `call` keeps waiting, if one does.
pub fn waitingOf(world: *World, call: u64) ?*Waiting {
    for (world.waiting.items) |*waiting| if (waiting.call == call) return waiting;
    return null;
}

/// The command an answer of the call `call` goes on with: the one it keeps waiting, if one does.
pub fn commandAnswered(world: *World, call: u64) ?M.Effect {
    return std.meta.activeTag((world.waitingOf(call) orelse return null).request);
}

/// The command the call `call` keeps waiting ends, if one does.
pub fn dropWaiting(world: *World, call: u64) void {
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
    try world.leaveWork(a, effect, job, .of(.Cancelled, cause), prng.random());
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
    world.changing(effect, job.request.call.id, subject);
    const repo: ?*Repo = if (subject) |s| if (s.repository) |path| world.find(path) else null else null;
    switch (effect) {
        // A read cancelled is one the user stopped, not one that failed.
        .@"Git.Status" => if (failure.name != .Cancelled) world.unread(request.worktree),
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
            _ = world.run(a, effect, request, subject) catch |e| switch (e) {
                error.Failed, error.Rejected => {},
                else => |other| return other,
            };
        },
        // The file is written, then the issues of a state renamed in one transaction of their refs:
        // nothing, the file alone, or all of it.
        .@"Git.EditWorkflowStates" => if (random.uintLessThan(u8, 3) != 0) {
            const left: t.WorkflowStatesEdit = if (random.boolean()) .{ .states = request.states } else request;
            _ = world.run(a, effect, left, subject) catch |e| switch (e) {
                error.Failed, error.Rejected => {},
                else => |other| return other,
            };
        },
        // The file is written, then this clone's trust in git's config: nothing, the file alone, or
        // all of it.
        .@"Git.EditMirrors" => if (repo) |r| if (random.uintLessThan(u8, 3) != 0) {
            world.editMirrors(a, r, request, random.boolean()) catch |e| switch (e) {
                error.Failed, error.Rejected => {},
                else => |other| return other,
            };
        },
        // A sync that did nothing, merged the remote's issues and pushed none, or did all of it.
        .@"Git.SyncIssues" => if (repo) |r| switch (random.uintLessThan(u8, 3)) {
            0 => {},
            1 => if (world.remoteOf(r.git, request.branch)) |link| if (world.remoteAt(link.url)) |remote| {
                if (remote.issues) |theirs| {
                    issues_file.merge(world.w(), try world.issuesOf(r), theirs, link.name) catch |e| switch (e) {
                        error.OutOfMemory => return error.OutOfMemory,
                        else => {},
                    };
                }
            },
            else => try world.allOf(a, effect, request, subject),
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
            1 => try world.leave(request.path, .empty),
            else => if (effect == .@"Git.Clone") try world.leave(request.path, .half),
        },
        // A worktree whose folder is there, which git doesn't list.
        .@"Git.WorktreeAdd" => if (random.boolean()) try world.leave(request.path, .half),
        // A fetch that got the commits of the remotes before the one it stopped at, and of that one
        // or not, and a pull that fetched and merged nothing.
        .@"Git.Fetch" => if (repo) |r| switch (request.remotes) {
            .ofBranch => if (world.remoteOf(r.git, request.branch)) |link| {
                if (random.boolean()) try world.fetchNow(r, link);
            },
            .named => |name| if (repo_file.linkNamed(r.git, name)) |link| {
                if (random.boolean()) try world.fetchedOne(r, link);
            },
            .all => {
                const links = try linksByName(a, r.git);
                const reached = random.uintAtMost(usize, links.len);
                for (links[0..reached]) |link| try world.fetchedOne(r, link);
            },
        },
        .@"Git.Pull" => if (repo) |r| if (world.remoteOf(r.git, request.branch)) |link| {
            if (random.boolean()) try world.fetchNow(r, link);
        },
        // A push that sent the tags and not the branch.
        .@"Git.Push" => if (repo) |r| if (if (request.to) |to|
            linkNamed(r.git, to.remote)
        else
            world.remoteOf(r.git, request.branch)) |link| if (random.boolean())
        {
            if (world.remoteAt(link.url)) |remote| if (refIn(r.git.branches.items, request.branch)) |tip| {
                _ = try world.sendTags(a, r, remote, tip);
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
            if (effect == .@"Git.ResetHard") resetIndex(r);
        },
        // A stash pop that brought back some of its files and kept the stash.
        .@"Git.StashPop" => if (repo) |r| if (stashOfCommit(r, request.sha)) |place| {
            const stash = &r.git.stashes.items[place];
            const brought_back = random.uintLessThan(usize, stash.files.items.len + 1);
            for (stash.files.items[0..brought_back]) |file| {
                if (!changed(r, file.path)) try bringBack(world, r, stash, file);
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
            const some = try changesOf(world, r, request.paths);
            const made = random.boolean() and some.len != 0 and tipOf(r) != null;
            if (made and !eql(r.branch, repo_file.detached)) try world.putAway(r, some, .{ .marked = r.branch });
        },
        // git applies a patch whole or not at all.
        .@"Git.StashRestoreFile" => {},
        // A cherry-pick that picked the first commit and waits with the rest.
        .@"Git.CherryPick" => if (repo) |r| if (random.boolean() and request.shas.len > 1) {
            const first: M.RequestOf(effect) = .{ .shas = request.shas[0..1], .branch = request.branch };
            const ended = world.run(a, effect, first, subject) catch |e| switch (e) {
                error.Failed, error.Rejected => return world.settleSubject(subject),
                else => |other| return other,
            };
            if (ended.inTheWay.len != 0) return world.settleSubject(subject);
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
            world.run(a, effect, request, subject) catch |e| switch (e) {
                error.Failed, error.Rejected => return world.settleSubject(subject),
                else => |other| return other,
            };
            // The branch names the commit it named until the rebase is done, and HEAD the last
            // commit picked.
            const now = tipOf(r);
            if (rebases and r.operation == null and r.conflicts.items.len == 0 and !optionalEql(was, now)) {
                if (!eql(branch, detached)) if (was) |sha| try setRef(world.w(), &r.git.branches, branch, sha);
                try detachAt(world, r, now);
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
            else => try world.allOf(a, effect, request, subject),
        },
        // The command that waited for the answer ends with it, having changed nothing: git asks
        // before it fetches or sends anything (ADR 0252).
        .@"Git.Answer", .@"Git.GiveUp" => world.dropWaiting(job.request.call.id),
        // Done whole, or not at all: the saved state is written whole or not at all.
        else => if (random.boolean()) try world.allOf(a, effect, request, subject),
    }
    try world.settleSubject(subject);
}

/// `effect` did all it does, though it is reported as failed.
pub fn allOf(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
) !void {
    _ = world.run(a, effect, request, subject) catch |e| switch (e) {
        error.Failed, error.Rejected => {},
        else => |other| return other,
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

/// What a command left in the folder at `path`, if it left one.
pub fn leftAt(world: *const World, path: []const u8) ?Leftover {
    for (world.leftovers.items) |known| if (eql(known.path, path)) return known.what;
    return null;
}

pub fn forgetLeftover(world: *World, path: []const u8) void {
    for (world.leftovers.items, 0..) |known, i| if (eql(known.path, path)) {
        _ = world.leftovers.orderedRemove(i);
        return;
    };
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
    const store = try world.issuesOf(repo);
    try issues_file.holdConfig(world.w(), store, try world.workingText(a, repo, issues_file.config_file));
    return store;
}

/// The mirrors of `request` written to the `.gitissuez` of the working tree of `repo`, a change of
/// it git lists, and, where `trusts`, this clone's trust in those added, changed and removed, as the
/// executor of `Git.EditMirrors` writes them; or refused, with nothing written.
pub fn editMirrors(world: *World, a: Allocator, repo: *Repo, request: t.MirrorsEdit, trusts: bool) !void {
    const store = try world.issuesAt(a, repo);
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

/// The repository of the call's subject, which must be on disk.
pub fn subjectRepo(world: *World, subject: ?M.Subject) Failed!*Repo {
    const path = (subject orelse return world.refuse("no repository is open", .{})).repository orelse
        return world.refuse("no repository is open", .{});
    return world.find(path) orelse world.fail("{s} is no longer there", .{path});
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
    for (world_file.installed_keys) |found| if (eql(found.key.id, key.id)) return .{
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
    for (world_file.installed_keys) |found| if (eql(found.key.id, key.id)) return;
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
            .files = try world.filesBetween(a, picked.shas),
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
    const branch = try world.branchFor(repo, name) orelse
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
    try world.fetchFrom(repo, link);
    repo.fetched = world.seconds();
}

/// A fetch of `repo` from the remote `link` by its name, as the executor's fetch of one remote or
/// of every one runs it: that of the current branch's remote writes `FETCH_HEAD`, and that of any
/// other passes `--no-write-fetch-head`, which keeps the file as it was, where it fails too.
pub fn fetchOne(world: *World, repo: *Repo, link: *Link) !void {
    if (ownsFetchHead(world, repo, link)) {
        try world.reachFetching(repo, link);
        return world.fetchNow(repo, link);
    }
    try world.reachRemote(link.url);
    try world.fetchFrom(repo, link);
}

/// What `fetchOne` leaves where it went through, as of the failure of a later step.
pub fn fetchedOne(world: *World, repo: *Repo, link: *Link) !void {
    if (ownsFetchHead(world, repo, link)) return world.fetchNow(repo, link);
    try world.fetchFrom(repo, link);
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
    const followed = try world.sendTags(a, repo, remote, tip);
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

/// The world's time, in seconds since 1970-01-01 00:00 UTC, as git keeps a time.
pub fn seconds(world: *const World) i64 {
    return @divFloor(world.now, std.time.ms_per_s);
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
