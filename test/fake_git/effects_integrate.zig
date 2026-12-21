//! The effects that integrate one history into another the fake git performs: a merge, a rebase,
//! a cherry-pick and a revert, the conflicts they stop at resolved, continued, skipped or
//! aborted, the resets to a commit, the commits written again by a rebase, and a stash popped.

const std = @import("std");
const Allocator = std.mem.Allocator;
const gitdesk_app = @import("gitdesk_app");
const M = gitdesk_app.M;
const t = gitdesk_app.t;
const eql = gitdesk_app.eql;
const World = @import("repository.zig").World;
const Failed = World.Failed;
const Error = World.Error;
const repo_file = @import("repository.zig");
const Repo = repo_file.Repo;
const Commit = repo_file.Commit;
const Rewrite = repo_file.Rewrite;
const Committed = repo_file.Committed;
const Pick = repo_file.Pick;
const conflictAt = repo_file.conflictAt;
const unchange = repo_file.unchange;
const foundStash = repo_file.foundStash;
const into = repo_file.into;
const tipOf = repo_file.tipOf;
const refIn = repo_file.refIn;
const placeIn = repo_file.placeIn;
const blobIn = repo_file.blobIn;
const has = repo_file.has;
const pathsOf = repo_file.pathsOf;
const indexIsHead = repo_file.indexIsHead;
const patchesWait = repo_file.patchesWait;
const patchNotApplied = repo_file.patchNotApplied;
const stagesOf = repo_file.stagesOf;
const hookRefuses = repo_file.hookRefuses;
const hook_refused = repo_file.hook_refused;
const commands = @import("commands.zig");
const takeFile = repo_file.takeFile;
const leaveRevert = commands.leaveRevert;
const sequenceOnly = commands.sequenceOnly;
const endOperation = commands.endOperation;
const applyPick = commands.applyPick;
const messageOf = commands.messageOf;
const commitPick = commands.commitPick;
const runTodo = commands.runTodo;
const marked = commands.marked;
const detachAt = commands.detachAt;
const nextPatches = commands.nextPatches;
const popStash = commands.popStash;
const resetIndex = commands.resetIndex;
const remerged = commands.remerged;
const resolveAsIs = commands.resolveAsIs;

pub fn perform(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
) Error!M.ResultOf(effect) {
    switch (effect) {
        // Each of these stops at a conflict now and then, and leaves the repository in the
        // middle of its merge, rebase or cherry-pick.
        .@"Git.Merge" => {
            const repo = try world.subjectRepo(subject);
            if (request.strategy == .rebase) return commands.rebaseOnto(world, a, repo, effect, request.branch);
            // `git merge` refuses beside `MERGE_HEAD` and `CHERRY_PICK_HEAD` alone: it runs while a
            // revert waits too (`cmd_merge` of git's builtin/merge.c).
            if (repo.operation == .revert) try world.noneConflicted(repo) else try world.atRestFor(repo);
            // Nor beside the `MERGE_HEAD` or `CHERRY_PICK_HEAD` git keeps beside a `git am`.
            if (repo.after_am) |kept| switch (kept.operation) {
                .merge => return world.fail("fatal: You have not concluded your merge (MERGE_HEAD exists).", .{}),
                .cherryPick => return world.fail(
                    "fatal: You have not concluded your cherry-pick (CHERRY_PICK_HEAD exists).",
                    .{},
                ),
                else => {},
            };
            const theirs = refIn(repo.git.branches.items, request.branch) orelse
                return world.fail("there is no branch named {s}", .{request.branch});
            const summary = try a.print("Merge branch '{s}'{s}", .{ request.branch, try into(a, repo) });
            // The executor names the branch by its full ref where a tag has its name.
            const label = if (refIn(repo.git.tags.items, request.branch) != null)
                try a.print("refs/heads/{s}", .{request.branch})
            else
                request.branch;
            try world.mergeIn(a, repo, theirs, label, request.strategy == .squash, false, summary, "");
        },
        .@"Git.Rebase" => {
            const repo = try world.subjectRepo(subject);
            try commands.rebaseOnto(world, a, repo, effect, request.branch);
        },
        // As the executor does: the commits are picked oldest first, each once, onto the branch
        // the request names, which is checked out first.
        .@"Git.CherryPick" => {
            const repo = try world.subjectRepo(subject);
            if (request.shas.len == 0) return world.refuse("no commit to pick is named", .{});
            var picks: std.ArrayList(*const Commit) = .empty;
            for (request.shas) |named| {
                const c = world.commitOf(named) orelse return world.fail("fatal: bad revision '{s}'", .{named});
                for (picks.items) |p| {
                    if (p == c) break;
                } else try picks.append(a, c);
            }
            const depths = try a.alloc(usize, picks.items.len);
            for (depths, picks.items) |*d, c| d.* = (try world.reach(a, &.{c.sha})).count();
            std.mem.sort(*const Commit, picks.items, Depths{ .picks = picks.items, .depths = depths }, Depths.less);
            try world.atRestFor(repo);
            try world.indexFree(a, repo);
            // `git switch` refuses while anything waits.
            if (!eql(request.branch, repo.branch)) {
                try world.atRest(repo);
                try commands.switchTo(world, a, repo, request.branch);
            }
            const each = try a.alloc(Pick, picks.items.len);
            for (each, picks.items) |*pick, picked| pick.* = .{ .commit = picked };
            const before = tipOf(repo);
            pickAll(world, a, repo, .cherryPick, each, effect) catch |e|
                return refusedPicks(world, a, repo, before, picks.items, e);
        },
        .@"Git.Revert" => {
            const repo = try world.subjectRepo(subject);
            // git reverts one commit beside whatever waits, once nothing is conflicted, and refuses
            // it where the index does not hold what HEAD has, which the executor ends with as
            // changes in the way (`refusedPicks`) (`test/exec_test.zig`, "while another waits").
            try world.noneConflicted(repo);
            const reverted = world.commitOf(request.sha) orelse
                return world.fail("fatal: bad revision '{s}'", .{request.sha});
            if (reverted.merge()) return world.fail(
                "error: commit {s} is a merge but no -m option was given.\nfatal: revert failed",
                .{reverted.sha},
            );
            try world.indexFree(a, repo);
            const before = tipOf(repo);
            const pick: Pick = .{ .commit = reverted, .how = .revert };
            // Beside a cherry-pick: one that names the commit it stopped at keeps it named while
            // the revert stops, and drops it once the revert is committed; commits it has left wait
            // beside the revert, and after it.
            const waited = repo.operation;
            const picking = waited == .cherryPick and repo.stopped_at != null;
            const sequence = (waited == .cherryPick or waited == .revert) and repo.todo.items.len != 0;
            defer if (sequence and repo.operation != null) {
                // git's sequencer keeps where the revert left HEAD (`abort-safety`).
                repo.abort_safety = tipOf(repo);
            };
            pickAll(world, a, repo, .revert, &.{pick}, effect) catch |e| {
                if (waited == .cherryPick and !picking and repo.operation == .revert) {
                    repo.stopped_at = pick;
                    repo.sequencer_of = .cherryPick;
                }
                return refusedPicks(world, a, repo, before, &.{reverted}, e);
            };
            if (picking) {
                repo.stopped_at = null;
                if (repo.todo.items.len == 0) endOperation(repo);
            }
        },
        // A side is taken and added, or the conflict made again from what git keeps of it, with
        // or without an operation that waits. The side of the last commit leaves the file as it
        // has it; a side that deleted the file removes it, as `git rm` does. Made again, the file
        // is conflicted, whatever the kind of conflict
        // (docs/adr/index.md#0173).
        .@"Git.ResolveFile" => {
            const repo = try world.subjectRepo(subject);
            // git takes a side only of a file that is conflicted, and makes the conflict again
            // only of one it keeps what it needs for; undoing one that is conflicted changes
            // nothing git tracks. A file that is neither conflicted nor resolved is not one the
            // app core names. Its undo changes nothing, and git says nothing; the executor fails
            // with its own words (`test/resolve_undo_test.zig`).
            const held = conflictAt(repo.conflicts.items, request.path);
            const kept = if (request.choice == .undo) conflictAt(repo.resolved.items, request.path) else null;
            const sides = if (held) |i|
                repo.conflicts.items[i]
            else if (kept) |i|
                repo.resolved.items[i]
            else if (request.choice == .undo)
                return world.refuse("git holds no conflict of {s} to make again", .{request.path})
            else
                return world.fail("error: pathspec '{s}' did not match any file(s) known to git", .{request.path});
            // An undo writes the index only where there is a conflict to make again, or where both
            // sides have the file it writes again with its markers, as `git checkout -m` does: the
            // lock of another git fails it there (`lasting` checks it first for a side taken).
            const both_sides = sides.head != .deleted and sides.incoming != .deleted;
            if (request.choice == .undo and (kept != null or both_sides)) try world.indexFree(a, repo);
            const removes = switch (request.choice) {
                .head => sides.head == .deleted,
                .incoming => sides.incoming == .deleted,
                .undo => false,
            };
            switch (request.choice) {
                .head, .incoming => if (conflictAt(repo.conflicts.items, request.path)) |i| {
                    const taken = repo.conflicts.orderedRemove(i);
                    const path = taken.path;
                    try repo.resolved.append(world.w(), taken);
                    if (removes) {
                        // The file goes: a deletion of the last commit's file, or nothing.
                        unchange(repo, path);
                        if (world.inHead(repo, path)) {
                            try repo.changes.append(world.w(), .{ .path = path, .kind = .deleted });
                            try repo.staged.append(world.w(), path);
                        }
                    } else {
                        // The side's text, as git keeps it; the last commit's for the head side of
                        // a conflict it keeps none of.
                        const stages = stagesOf(repo, path);
                        const side = if (stages) |s| (if (request.choice == .head) s.ours else s.theirs) else null;
                        const text = side orelse if (request.choice == .head)
                            try world.headText(a, repo, path)
                        else
                            try world.workingText(a, repo, path);
                        try takeFile(world, repo, path, text, true);
                    }
                },
                // The status names a conflicted file as modified, whichever side deleted it, also
                // one the resolution removed.
                // Where both sides have the file, git writes it again with its markers, as
                // `git checkout -m` merges the stages, also over a file whose markers were edited
                // out and is conflicted still.
                .undo => if (conflictAt(repo.resolved.items, request.path)) |i| {
                    const again = repo.resolved.orderedRemove(i);
                    const path = again.path;
                    try repo.conflicts.append(world.w(), again);
                    const now = try world.workingText(a, repo, path);
                    unchange(repo, path);
                    try repo.changes.append(world.w(), .{ .path = path, .kind = .modified });
                    if (try remerged(world, a, repo, path)) |text| {
                        try world.setWorking(repo, path, text);
                    } else if (now) |text| try world.setWorking(repo, path, text);
                } else if (held) |i| {
                    const path = repo.conflicts.items[i].path;
                    if (try remerged(world, a, repo, path)) |text| try world.setWorking(repo, path, text);
                },
            }
        },
        // The index is committed. A merge makes its commit whatever it brings; a cherry-pick,
        // a revert or a rebase by the sequencer skips a commit that brings nothing, a squash merge
        // that brings nothing ends without one, and a `git am` or a rebase that applies patches
        // whose patch is not applied is refused.
        .@"Git.Continue" => {
            const repo = try world.subjectRepo(subject);
            const operation = repo.operation orelse return world.refuse("nothing waits to be continued", .{});
            const patches = patchesWait(repo);
            // A `git am` and a rebase that applies patches are not skipped by continuing: the
            // executor asks first, and runs nothing
            // (docs/adr/index.md#0177,
            // docs/adr/index.md#0181).
            if (patchNotApplied(repo)) return world.refuse(
                "the patch {s} stopped at is not applied: there is nothing to continue with",
                .{if (operation == .am) "git am" else "the rebase"},
            );
            try amIdentified(world, repo);
            try world.indexFree(a, repo);
            // The executor adds each file whose markers were all edited out, as it is, as GitHub
            // Desktop's continue stages it.
            var i_conflict: usize = 0;
            while (i_conflict < repo.conflicts.items.len) {
                if (try world.markedOf(a, repo, repo.conflicts.items[i_conflict]) == 0)
                    try resolveAsIs(world, repo, i_conflict, true)
                else
                    i_conflict += 1;
            }
            try world.noneConflicted(repo);
            // A revert that stopped beside the commits a cherry-pick left: `git revert --continue`
            // refuses the cherry-pick's sequencer. With nothing to commit the executor's
            // `git revert --skip` refuses it too, once it dropped `REVERT_HEAD` and reset the
            // index, and the cherry-pick waits.
            if (repo.sequencer_of != null) {
                if (repo_file.indexIsHead(repo)) {
                    leaveRevert(repo);
                    repo.resolved.clearRetainingCapacity();
                    repo.stages.clearRetainingCapacity();
                    repo.applied.clearRetainingCapacity();
                }
                return world.fail("error: cannot revert during a cherry-pick.", .{});
            }
            // A rebase refuses a change git tracks that is not added, at an `edit` step too, in
            // words of a conflict though none is there (`cmd_rebase` of git's builtin/rebase.c).
            if (operation == .rebase) for (repo.changes.items) |change| {
                if (has(repo.staged.items, change.path)) continue;
                if (change.kind != .new or world.inIndex(repo, change.path)) return world.fail(
                    "You must edit all merge conflicts and then\nmark them as resolved using git add",
                    .{},
                );
            };
            const merging = operation == .merge and !repo.squashing;
            const staged_any = repo.staged.items.len != 0 or repo.partly.items.len != 0;
            if (merging or staged_any) try world.identified(repo);
            // A rebase by the sequencer whose pick a hook refused keeps no commit to make of the
            // changes added: git before 2.56 refuses to go on until they are committed (above).
            const rebase_merge = operation == .rebase and !patches and !repo.editing;
            if (rebase_merge and repo.stopped_at == null and staged_any) return world.fail(
                "error: you have staged changes in your working tree\nIf these changes are meant to be " ++
                    "squashed into the previous commit, run:\n\n  git commit --amend",
                .{},
            );
            // A cherry-pick or a revert of several that names no commit it stopped at, as one a hook
            // refused or a hard reset leaves it, takes the commit as made and picks the next, onto
            // an index that holds what HEAD has (`sequencer_continue` of git's sequencer.c).
            const picks_left = operation == .cherryPick or operation == .revert;
            if (picks_left and repo.stopped_at == null and staged_any) {
                const command = if (operation == .revert) "revert" else "cherry-pick";
                return world.fail(
                    "error: your local changes would be overwritten by {s}.\nhint: commit your changes or " ++
                        "stash them to proceed.\nfatal: {s} failed",
                    .{ command, command },
                );
            }
            // The commit a continue makes runs `prepare-commit-msg`, but of a patch, and nothing
            // changes where it refuses.
            if (!patches and (merging or staged_any)) {
                const message: Rewrite.Message = if (operation == .merge)
                    .{ .summary = repo.merge_msg, .description = repo.merge_log }
                else if (repo.stopped_at) |pick|
                    try messageOf(a, pick)
                else
                    .{ .summary = try a.print("Continued {t}", .{operation}), .description = "" };
                if (hookRefuses(repo, message.summary, message.description)) return world.fail(hook_refused, .{});
            }
            repo.editing = false;
            var committed: std.ArrayList(Committed) = .empty;
            var i: usize = 0;
            while (i < repo.changes.items.len) {
                const path = repo.changes.items[i].path;
                if (has(repo.staged.items, path)) {
                    try committed.append(a, try world.committedOf(a, repo, path));
                    _ = repo.changes.orderedRemove(i);
                } else i += 1;
            }
            repo.staged.clearRetainingCapacity();
            repo.partly.clearRetainingCapacity();
            // git keeps the conflicts of the files resolved past a continue, and forgets them at
            // the next stop at a conflict: continued, the operation stops again at one or nothing
            // waits, and the status names none. A series of patches can stop next at a patch it
            // doesn't apply, which writes no index: git keeps them there, and the status names
            // them (`nextPatches`).
            if (!patches) {
                repo.resolved.clearRetainingCapacity();
                repo.stages.clearRetainingCapacity();
            }
            repo.applied.clearRetainingCapacity();
            const stopped_at = repo.stopped_at;
            repo.stopped_at = null;
            if (operation == .merge) {
                // A merge commits with git's message of it, and a squash merge with nothing added
                // ends without a commit.
                if (merging or committed.items.len != 0) {
                    const message = if (repo.merge_msg.len != 0) repo.merge_msg else "Merge";
                    // The body of a merge's message, the message of a tag it merges.
                    const body = if (merging) repo.merge_log else "";
                    const head = if (merging) repo.merge_head else null;
                    _ = try world.record(a, repo, message, body, committed.items, head);
                }
                endOperation(repo);
                return;
            }
            if (committed.items.len != 0) {
                if (stopped_at) |pick| {
                    // The commit stopped at, with its message, or its changes squashed in; a
                    // rebase by the apply backend's patch with its commit's message.
                    try commitPick(world, a, repo, pick, try world.committedTree(a, repo, committed.items));
                } else if (patches) {
                    // A patch is committed with its own message, by whom its mail names.
                    const made = try world.makeCommit(.{
                        .parents = if (tipOf(repo)) |tip| try a.dupe([]const u8, &.{tip}) else &.{},
                        .tree = try world.committedTree(a, repo, committed.items),
                        .summary = repo.patch,
                        .author = repo.patch_author orelse world.madeBy(repo),
                    });
                    try world.setTip(repo, made.sha);
                } else {
                    const summary = try a.print("Continued {t}", .{operation});
                    _ = try world.record(a, repo, summary, "", committed.items, null);
                }
            }
            // The next patches of a `git am` or a rebase that applies patches are applied until one
            // stops; the next commits of a rebase, a cherry-pick or a revert likewise, those of a
            // rebase by the apply backend too. Either way the continue went past its step, and has
            // done what it was asked (ADR 0187).
            if (patches and stopped_at == null) return nextPatches(world, repo);
            if (stopped_at) |pick| try marked(world, repo, pick.marks);
            // A revert a hook refused names no commit it stopped at: the continue is not past it.
            runTodo(world, a, repo, operation, effect, true) catch |e| switch (e) {
                error.Failed => if (repo.operation == null or (operation == .revert and repo.stopped_at == null))
                    return e,
                else => |other| return other,
            };
        },
        // The patch a `git am` or a rebase that applies patches stopped at is left out, as
        // `git am --skip` and `git rebase --skip` do, once the executor asked whether the index
        // holds what HEAD has: the index and the files it holds are set back to HEAD, which leaves
        // the working tree as it is, and git forgets the files resolved. The next patches come as
        // after a continue, and one that stops ends the skip as done
        // (docs/adr/index.md#0177,
        // docs/adr/index.md#0181,
        // docs/adr/index.md#0187).
        .@"Git.Skip" => {
            const repo = try world.subjectRepo(subject);
            if (!patchesWait(repo))
                return world.refuse("no git am or rebase that applies patches waits at a patch to skip", .{});
            if (repo.conflicts.items.len != 0 or !indexIsHead(repo)) return world.refuse(
                "the patch {s} stopped at is applied, or a change was added: a skip would drop it",
                .{if (repo.operation == .am) "git am" else "the rebase"},
            );
            try amIdentified(world, repo);
            try world.indexFree(a, repo);
            repo.resolved.clearRetainingCapacity();
            repo.applied.clearRetainingCapacity();
            // The reset of the index removes what git keeps of a merge, a pick or a revert beside
            // the `git am` (`clean_index` of git's builtin/am.c), but the sequencer of one with
            // commits left.
            repo.after_am = sequenceOnly(repo.after_am);
            // A rebase by the apply backend leaves out the commit it stopped at, and goes on with
            // those left.
            const skipped = repo.stopped_at orelse return nextPatches(world, repo);
            repo.stopped_at = null;
            try marked(world, repo, skipped.marks);
            runTodo(world, a, repo, .rebase, effect, true) catch |e| switch (e) {
                error.Failed => if (repo.operation == null) return e,
                else => |other| return other,
            };
        },
        // As the executor does: without an operation that waits, the conflicts a command left
        // have nothing to abort (docs/adr/0248-the-conflicts-a-stash-pop-left-are-resolved-and-not-aborted.md).
        .@"Git.Abort" => {
            const repo = try world.subjectRepo(subject);
            if (repo.operation == null) return world.refuse("nothing is in progress", .{});
            try amIdentified(world, repo);
            // Where HEAD moved since the `git am` last stopped, git forgets the am and leaves the
            // index and HEAD as they are (`safe_to_abort` of git's builtin/am.c), and what it keeps
            // of a merge, a pick or a revert beside it, which waits then.
            if (repo.operation == .am) if (repo.abort_safety) |safe| if (!eql(safe, tipOf(repo) orelse "")) {
                return endOperation(repo);
            };
            // Where HEAD moved since a pick or a revert of several last stopped, by a commit, git
            // forgets it and leaves HEAD where it is ("You seem to have moved HEAD", `rollback_is_safe`
            // of git's sequencer.c).
            const picks = repo.operation == .cherryPick or repo.operation == .revert;
            if (picks) if (repo.abort_safety) |safe| if (!eql(safe, tipOf(repo) orelse "")) {
                return endOperation(repo);
            };
            try world.indexFree(a, repo);
            if (repo.operation == .rebase) if (repo.orig_head) |orig| try untrackedKept(world, repo, orig);
            // Else the reset of the index removes that too (`clean_index` of git's builtin/am.c),
            // but the sequencer of a pick or a revert with commits left, which waits then.
            if (repo.operation == .am) repo.after_am = sequenceOnly(repo.after_am);
            return commands.abandon(world, repo);
        },
        // The branch goes to the commit, and what differs between it and the last commit is in
        // the working tree, as changes not added. The index is reset, so what waits ends as on
        // any reset.
        .@"Git.ResetMixed" => {
            const repo = try world.subjectRepo(subject);
            const target = world.commitOf(request.sha) orelse
                return world.fail("there is no commit {s}", .{request.sha});
            try world.indexFree(a, repo);
            // A conflicted file is a change of the kind its text makes it once the index is reset.
            var was_conflicted: std.ArrayList(Committed) = .empty;
            for (repo.conflicts.items) |c| try was_conflicted.append(a, .{
                .path = c.path,
                .text = try world.workingText(a, repo, c.path),
            });
            // A mixed reset keeps the conflicts git holds, those of the files conflicted among them
            // (`test/resolve_undo_test.zig`).
            var kept: std.ArrayList(t.Conflict) = .empty;
            try kept.appendSlice(a, repo.resolved.items);
            try kept.appendSlice(a, repo.conflicts.items);
            const stages = try a.dupe(repo_file.Stages, repo.stages.items);
            try world.keepWorkingTree(repo, world.headTree(repo), target.tree);
            try world.setTip(repo, target.sha);
            resetIndex(repo);
            for (was_conflicted.items) |file| try takeFile(world, repo, file.path, file.text, false);
            try repo.resolved.appendSlice(world.w(), kept.items);
            try repo.stages.appendSlice(world.w(), stages);
            // A file added that the index no longer holds is untracked: `.gitignore` may leave it out.
            try world.ignore(repo, repo.ignored);
        },
        // HEAD, and its branch, go to the commit, and the working tree with it where a file
        // differs between the two: git refuses where such a file has a change, and in a merge.
        // The other changes stay, none of them added.
        .@"Git.ResetKeep" => {
            const repo = try world.subjectRepo(subject);
            const target = world.commitOf(request.sha) orelse
                return world.fail("fatal: Could not parse object '{s}'.", .{request.sha});
            if (repo.operation == .merge)
                return world.fail("fatal: Cannot do a keep reset in the middle of a merge.", .{});
            try world.noneConflicted(repo);
            try world.indexFree(a, repo);
            try world.moveTo(a, repo, target.sha, "reset");
            resetIndex(repo);
            try world.ignore(repo, repo.ignored);
        },
        // As the executor does: the commits move, in the order they have in the history, to right
        // before `before`, or to the newest end without one. The commits from the oldest named on
        // are written again, but for those that keep their place and their parent.
        .@"Git.Reorder" => {
            const repo = try world.subjectRepo(subject);
            if (request.shas.len == 0) return world.refuse("no commit to move is named", .{});
            if (request.before) |before| if (has(request.shas, before))
                return world.refuse("{s} is not moved next to itself", .{before});
            const named = try a.alloc([]const u8, request.shas.len + @intFromBool(request.before != null));
            @memcpy(named[0..request.shas.len], request.shas);
            if (request.before) |before| named[named.len - 1] = before;
            const chain = try world.firstParents(a, tipOf(repo));
            _ = try world.rewritable(chain, named);
            try world.indexFree(a, repo);
            // The executor runs a rebase whatever moves, which refuses while another waits.
            try world.noRebase(repo);
            try world.noTrackedChanges(repo, "rebase");
            var at_moved: std.ArrayList(usize) = .empty;
            for (request.shas) |wanted| {
                const i = placeIn(chain, wanted).?;
                if (std.mem.findScalar(usize, at_moved.items, i) == null) try at_moved.append(a, i);
            }
            std.mem.sort(usize, at_moved.items, {}, std.sort.asc(usize));
            var after: std.ArrayList(*const Commit) = .empty;
            try after.appendSlice(a, chain);
            var moved: std.ArrayList(*const Commit) = .empty;
            for (at_moved.items) |i| try moved.append(a, chain[i]);
            var n = at_moved.items.len;
            while (n > 0) {
                n -= 1;
                _ = after.orderedRemove(at_moved.items[n]);
            }
            // Newest first, the place right before `before` is just after it.
            const at_ = if (request.before) |before| for (after.items, 0..) |c, i| {
                if (eql(c.sha, before)) break i + 1;
            } else unreachable else 0;
            try after.insertSlice(a, at_, moved.items);
            // Commits that keep their order are not written again: git has nothing to do.
            const same = for (chain, after.items) |x, y| {
                if (x != y) break false;
            } else true;
            if (same) return;
            try world.identified(repo);
            const oldest = try world.rewritable(chain, named);
            var steps: std.ArrayList(Pick) = .empty;
            var walk = std.mem.reverseIterator(after.items[0 .. oldest + 1]);
            while (walk.next()) |c| try steps.append(a, .{ .commit = c });
            try rebaseSteps(world, a, repo, effect, chain, oldest, steps.items);
        },
        // As the executor does: the commits become part of `onto`, which keeps its place and
        // takes their changes; it and the commits after it are written again.
        .@"Git.Squash" => {
            const repo = try world.subjectRepo(subject);
            // As the executor does before it runs git.
            const summary = std.mem.trim(u8, request.summary, " \t\r\n");
            if (summary.len == 0) return world.refuse("the squash has no summary", .{});
            const named = try a.alloc([]const u8, request.shas.len + 1);
            @memcpy(named[0..request.shas.len], request.shas);
            named[named.len - 1] = request.onto;
            const chain = try world.firstParents(a, tipOf(repo));
            const oldest = try world.rewritable(chain, named);
            const others = for (request.shas) |wanted| {
                if (!eql(wanted, request.onto)) break true;
            } else false;
            if (!others) return world.refuse("no commit to squash into {s} is named", .{request.onto});
            // The steps left wait past the call, which keeps its request no longer.
            const message: Rewrite.Message = .{
                .summary = try world.keep(summary),
                .description = try world.keep(std.mem.trim(u8, request.description, " \t\r\n")),
            };
            try mayRewrite(world, a, repo);
            var squashed: std.ArrayList(Pick) = .empty;
            // From the oldest: the squashed commits are taken into `onto` in their order.
            var to_squash = std.mem.reverseIterator(chain[0 .. oldest + 1]);
            while (to_squash.next()) |c| if (has(request.shas, c.sha) and !eql(c.sha, request.onto))
                try squashed.append(a, .{ .commit = c, .how = .squash, .message = message });
            var steps: std.ArrayList(Pick) = .empty;
            var walk = std.mem.reverseIterator(chain[0 .. oldest + 1]);
            while (walk.next()) |c| {
                if (has(request.shas, c.sha) and !eql(c.sha, request.onto)) continue;
                try steps.append(a, .{ .commit = c });
                if (eql(c.sha, request.onto)) try steps.appendSlice(a, squashed.items);
            }
            try rebaseSteps(world, a, repo, effect, chain, oldest, steps.items);
        },
        // As the executor does: the commits of each fold follow the commit it is onto, oldest
        // first, each squashed into it; a fixup keeps its message, a squash adds its own, without
        // its summary that names the commit, as git writes it with no editor. Every other commit
        // keeps its place.
        .@"Git.Autosquash" => {
            const repo = try world.subjectRepo(subject);
            var named: std.ArrayList([]const u8) = .empty;
            for (request.folds) |fold| {
                try named.append(a, fold.onto);
                for (fold.commits) |folded| {
                    if (eql(folded.sha, fold.onto)) return world.refuse("{s} is not folded into itself", .{fold.onto});
                    try named.append(a, folded.sha);
                }
            }
            if (named.items.len == request.folds.len) return world.refuse("no commit to fold in is named", .{});
            const chain = try world.firstParents(a, tipOf(repo));
            const oldest = try world.rewritable(chain, named.items);
            for (request.folds) |fold| for (fold.commits) |folded| {
                if (placeIn(chain, folded.sha).? > placeIn(chain, fold.onto).?)
                    return world.refuse("{s} is older than {s}, which it is folded into", .{ folded.sha, fold.onto });
            };
            try mayRewrite(world, a, repo);
            var steps: std.ArrayList(Pick) = .empty;
            var walk = std.mem.reverseIterator(chain[0 .. oldest + 1]);
            while (walk.next()) |c| {
                if (has(named.items, c.sha) and !isOnto(request.folds, c.sha)) continue;
                try steps.append(a, .{ .commit = c });
                for (request.folds) |fold| if (eql(fold.onto, c.sha)) {
                    // The steps left wait past the call, which keeps its request no longer.
                    var message: Rewrite.Message = .{ .summary = c.summary, .description = c.description };
                    for (fold.commits) |folded| {
                        const added = chain[placeIn(chain, folded.sha).?];
                        if (folded.how == .squash) message = try withSquash(world, a, message, added);
                        try steps.append(a, .{ .commit = added, .how = .squash, .message = message });
                    }
                };
            }
            try rebaseSteps(world, a, repo, effect, chain, oldest, steps.items);
        },
        // As the executor does: HEAD's message is amended alone, and the index and the working
        // tree stay; an older commit is reworded by a rebase from its parent, which writes the
        // commits after it again.
        .@"Git.Reword" => {
            const repo = try world.subjectRepo(subject);
            // As the executor does before it runs git.
            const summary = std.mem.trim(u8, request.summary, " \t\r\n");
            if (summary.len == 0) return world.refuse("the message has no summary", .{});
            const message: Rewrite.Message = .{
                .summary = try world.keep(summary),
                .description = try world.keep(std.mem.trim(u8, request.description, " \t\r\n")),
            };
            const head = world.headCommit(repo) orelse return world.refuse("the branch has no commit", .{});
            if (request.sha.len >= 4 and std.mem.startsWith(u8, head.sha, request.sha)) {
                if (repo.operation) |operation| if (operation != .conflictsLeft)
                    return world.refuse("{t} waits: the last commit is not amended beside it", .{operation});
                try world.indexFree(a, repo);
                try world.identified(repo);
                if (hookRefuses(repo, message.summary, message.description)) return world.fail(hook_refused, .{});
                const made = try world.makeCommit(.{
                    .parents = head.parents,
                    .tree = head.tree,
                    .summary = message.summary,
                    .description = message.description,
                    .author = head.author,
                });
                return world.setTip(repo, made.sha);
            }
            const chain = try world.firstParents(a, tipOf(repo));
            const oldest = try world.rewritable(chain, &.{request.sha});
            try mayRewrite(world, a, repo);
            var steps: std.ArrayList(Pick) = .empty;
            var walk = std.mem.reverseIterator(chain[0 .. oldest + 1]);
            while (walk.next()) |c|
                try steps.append(a, .{ .commit = c, .message = if (c == chain[oldest]) message else null });
            try rebaseSteps(world, a, repo, effect, chain, oldest, steps.items);
        },
        // As git pops it (`popStash`), the stash of the commit asked, by its place on git's stack,
        // onto a branch or a detached HEAD (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
        .@"Git.StashPop" => {
            const repo = try world.subjectRepo(subject);
            // The executor finds the stash before git is asked.
            const place = try foundStash(world, repo, request.sha);
            try world.noneConflicted(repo);
            return popStash(world, a, repo, place, true);
        },
        else => @compileError(@tagName(effect) ++ " is no effect that integrates one history into another"),
    }
    // A revert or a cherry-pick went through.
    if (comptime M.ResultOf(effect) == t.PickEnd) return .{};
}

/// Whether a fold of `folds` is onto the commit `sha`.
fn isOnto(folds: []const t.Fold, sha: []const u8) bool {
    for (folds) |fold| if (eql(fold.onto, sha)) return true;
    return false;
}

/// `message` with the message of the squash `added` after it, as git writes it with no editor: its
/// summary left out where it is a `squash!`'s or a `fixup!`'s, which git comments out, and blank
/// lines between. Kept past the call, as the steps left wait past it.
fn withSquash(world: *World, a: Allocator, message: Rewrite.Message, added: *const Commit) !Rewrite.Message {
    const fixupish = std.mem.startsWith(u8, added.summary, "squash! ") or
        std.mem.startsWith(u8, added.summary, "fixup! ");
    var parts: std.ArrayList([]const u8) = .empty;
    for ([_][]const u8{ message.description, if (fixupish) "" else added.summary, added.description }) |part| {
        const trimmed = std.mem.trim(u8, part, " \t\r\n");
        if (trimmed.len != 0) try parts.append(a, trimmed);
    }
    return .{ .summary = message.summary, .description = try world.keep(try std.mem.join(a, "\n\n", parts.items)) };
}

/// The cherry-pick or revert `operation` of `picks` onto HEAD of `repo`, by git's sequencer
/// (`runTodo`). While a rebase or a `git am` waits, which git keeps beside it, each is applied in
/// turn, and what waits stays.
fn pickAll(
    world: *World,
    a: Allocator,
    repo: *Repo,
    operation: t.Operation,
    picks: []const Pick,
    effect: M.Effect,
) Error!void {
    if (repo.operation != null) {
        const began = tipOf(repo);
        for (picks, 0..) |pick, i| applyPick(world, a, repo, operation, pick) catch |e| {
            // Stopped beside a `git am`, git's sequencer keeps the commits left, where it began
            // and where it left HEAD.
            if (repo.after_am) |*waits| if (waits.pick) |at| if (at.commit == pick.commit and i + 1 < picks.len) {
                waits.left = try world.w().dupe(Pick, picks[i + 1 ..]);
                waits.left_of = null;
                waits.orig_head = began;
                waits.abort_safety = tipOf(repo);
            };
            return e;
        };
        return;
    }
    endOperation(repo);
    repo.orig_head = tipOf(repo);
    try repo.todo.appendSlice(world.w(), picks);
    try runTodo(world, a, repo, operation, effect, false);
}

/// Fails where the rebase that writes commits of `repo` again doesn't start, as the executors of
/// a squash, a fold and a reword find it: the index is locked, a rebase or a `git am` waits, a
/// file is conflicted or changed, or git knows no one to write the commits as.
fn mayRewrite(world: *World, a: Allocator, repo: *Repo) !void {
    try world.indexFree(a, repo);
    try world.noRebase(repo);
    try world.noTrackedChanges(repo, "rebase");
    try world.identified(repo);
}

/// Fails where a `git am` waits in `repo` and git knows no one to write a commit as: each run of
/// `git am`, a continue, a skip or an abort too, asks for a committer first (`cmd_am` of git's
/// builtin/am.c).
fn amIdentified(world: *World, repo: *Repo) Failed!void {
    if (repo.operation == .am) try world.identified(repo);
}

/// The commits of `chain`, the history HEAD of `repo` continues newest first, from the one at
/// `oldest` on are written again as `steps`, oldest first, as git's interactive rebase does: HEAD
/// goes to the parent of the oldest, naming no branch, and the steps are picked onto it, those
/// that keep their parent taken as they are, so that they keep their sha. One may stop at a
/// conflict, and the rebase waits with the rest; once each is picked, the branch names the last.
fn rebaseSteps(
    world: *World,
    a: Allocator,
    repo: *Repo,
    effect: M.Effect,
    chain: []const *const Commit,
    oldest: usize,
    steps: []const Pick,
) Error!void {
    // From the root, git starts at an empty commit with no parent (`squash-onto`), which the first
    // commit picked takes the place of.
    const base: []const u8 = if (oldest + 1 < chain.len) chain[oldest + 1].sha else (try world.makeCommit(.{
        .tree = &.{},
        .summary = "",
        .author = world.madeBy(repo),
    })).sha;
    const ours = tipOf(repo);
    endOperation(repo);
    try detachAt(world, repo, base);
    if (oldest + 1 == chain.len) repo.squash_onto = base;
    repo.orig_head = ours;
    try repo.todo.appendSlice(world.w(), steps);
    return runTodo(world, a, repo, .rebase, effect, false);
}

/// How a revert or a cherry-pick of `picks` in `repo` that failed with `err` ends, as the executor
/// tells it (`picked` of src/exec/integrate.zig): where git refused it, HEAD is still `before`, and
/// changes are in the way of the commits, it ends with them, and nothing waits of it; else it
/// fails with `err`. A change is in their way where a commit changed its file, or where it is
/// added, as each writes a commit.
fn refusedPicks(
    world: *World,
    a: Allocator,
    repo: *Repo,
    before: ?[]const u8,
    picks: []const *const Commit,
    err: Error,
) Error!t.PickEnd {
    if (err != error.Failed or world.failed_with != .@"Git.Failed") return err;
    const after = tipOf(repo);
    const moved = if (before) |b| after == null or !eql(b, after.?) else after != null;
    if (moved or repo.conflicts.items.len != 0) return err;
    var written: std.ArrayList([]const u8) = .empty;
    for (picks) |c| try written.appendSlice(a, try pathsOf(a, c.files));
    var in_the_way: std.ArrayList([]const u8) = .empty;
    for (repo.changes.items) |change| {
        const path = change.path;
        if (has(written.items, path) or has(repo.staged.items, path)) try in_the_way.append(a, path);
    }
    if (in_the_way.items.len == 0) return err;
    // The executor's `--quit` forgets what git keeps of a merge, a pick or a revert that waits
    // (`remove_branch_state` of git's branch.c), and leaves a rebase or a `git am` waiting.
    if (repo.operation == .cherryPick or repo.operation == .revert or repo.operation == .merge) endOperation(repo);
    return .{ .inTheWay = in_the_way.items };
}

/// Fails where the abort of a rebase of `repo` would write over an untracked file: git's hard
/// reset back to the commit `orig` the rebase began at keeps each untracked file that commit has,
/// refuses, and the rebase waits as it did (`reset_head` of git's reset.c protects them).
fn untrackedKept(world: *World, repo: *const Repo, orig: []const u8) Failed!void {
    const tree = (world.commitOf(orig) orelse return).tree;
    for (repo.changes.items) |change| {
        if (change.kind != .new or world.inIndex(repo, change.path) or blobIn(tree, change.path) == null) continue;
        return world.fail(
            "error: The following untracked working tree files would be overwritten by reset:\n\t{s}\n" ++
                "Please move or remove them before you reset.\nAborting\nfatal: could not move back to {s}",
            .{ change.path, orig },
        );
    }
}

/// Picks are ordered by how many commits lead to each: one a commit descends from first.
const Depths = struct {
    picks: []const *const Commit,
    depths: []const usize,

    fn of(d: Depths, c: *const Commit) usize {
        for (d.picks, d.depths) |p, depth| if (p == c) return depth;
        return 0;
    }

    fn less(d: Depths, x: *const Commit, y: *const Commit) bool {
        return d.of(x) < d.of(y);
    }
};
