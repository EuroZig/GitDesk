//! The effects of the changes the fake git performs: the diff, the history and the files of a
//! commit, the files of the working tree written, added and committed, the resets that take them
//! back, the stash, and the commits and patches written to a file.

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
const Entry = repo_file.Entry;
const Committed = repo_file.Committed;
const conflictAt = repo_file.conflictAt;
const detached = repo_file.detached;
const changed = repo_file.changed;
const changeOf = repo_file.changeOf;
const unchange = repo_file.unchange;
const textIn = repo_file.textIn;
const setText = repo_file.setText;
const stashOfBranch = repo_file.stashOfBranch;
const stashOfCommit = repo_file.stashOfCommit;
const foundStash = repo_file.foundStash;
const infoOf = repo_file.infoOf;
const tipOf = repo_file.tipOf;
const refIn = repo_file.refIn;
const dropRef = repo_file.dropRef;
const blobIn = repo_file.blobIn;
const has = repo_file.has;
const byPath = repo_file.byPath(t.ChangedFile);
const remove = repo_file.remove;
const forget = repo_file.forget;
const hookRefuses = repo_file.hookRefuses;
const hook_refused = repo_file.hook_refused;
const text_file = @import("text.zig");
const commands = @import("commands.zig");
const takeFile = repo_file.takeFile;
const sequenceOnly = commands.sequenceOnly;
const leaveRevert = commands.leaveRevert;
const endOperation = commands.endOperation;
const bringBack = commands.bringBack;
const signable = commands.signable;
const keyOf = repo_file.keyOf;
const resetIndex = commands.resetIndex;
const resolveAsIs = commands.resolveAsIs;
const changesOf = commands.changesOf;

pub fn perform(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
) Error!M.ResultOf(effect) {
    switch (effect) {
        // ---- the diff, the history and the files of a commit ----
        .@"Git.Diff" => {
            const read = try commands.diffOf(world, a, try world.subjectRepo(subject), request);
            try world.diffs_given.put(world.w(), keyOf(read), {});
            return read;
        },
        // The history of a commit by its sha, or of a branch by its full ref, a remote's too.
        .@"Git.Log" => {
            const git = (try world.subjectRepo(subject)).git;
            const from = world.commitOf(fullRefIn(git, request.from) orelse request.from) orelse
                return world.fail("fatal: bad revision '{s}'", .{request.from});
            const pushed = try world.reach(a, try world.trackingTips(a, git));
            if (request.searches()) {
                const found = try world.searched(a, from, request.search, request.file, request.author);
                const start = @min(request.offset, found.len);
                const page = found[start..@min(found.len, start +| request.limit)];
                const commits = try a.alloc(t.CommitInfo, page.len);
                for (commits, page) |*info, c| info.* = try infoOf(a, git, c, pushed.has(c));
                // The fake renames no file: it has its one path in each commit.
                const paths = try a.alloc([]const u8, if (request.file != null) page.len else 0);
                for (paths) |*path| path.* = request.file.?;
                return .{ .commits = commits, .total = @intCast(found.len), .paths = paths };
            }
            const page = try world.walkIn(a, &.{from.sha}, request.offset, request.limit, request.order);
            const commits = try a.alloc(t.CommitInfo, page.len);
            for (commits, page) |*info, c| info.* = try infoOf(a, git, c, pushed.has(c));
            return .{ .commits = commits, .total = (try world.reach(a, &.{from.sha})).count() };
        },
        // Where HEAD was, newest first, each entry with the time of its commit.
        .@"Git.Reflog" => {
            const repo = try world.subjectRepo(subject);
            const pushed = try world.reach(a, try world.trackingTips(a, repo.git));
            const held = repo.reflog.items;
            const oldest = held.len - @min(held.len, t.reflog_limit);
            var entries: std.ArrayList(t.ReflogEntry) = .empty;
            var i = held.len;
            while (i > oldest) {
                i -= 1;
                const c = world.commitOf(held[i].sha) orelse continue;
                try entries.append(a, .{
                    .commit = try infoOf(a, repo.git, c, pushed.has(c)),
                    .subject = held[i].subject,
                    .time = c.author.time,
                    .offset = c.author.offset,
                });
            }
            return .{ .entries = entries.items };
        },
        // The files of a commit's tree, by path; none where HEAD has no commit.
        .@"Git.Files" => {
            const repo = try world.subjectRepo(subject);
            const sha = world.revisionIn(repo, request.rev) orelse {
                if (eql(request.rev, "HEAD")) return .{ .rev = request.rev };
                return world.fail("fatal: Not a valid object name {s}", .{request.rev});
            };
            const c = world.commitOf(sha).?;
            const entries = try a.alloc(t.TreeEntry, c.tree.len);
            for (entries, c.tree) |*entry, held| entry.* = .{ .path = held.path };
            return .{ .rev = request.rev, .commit = sha, .entries = entries };
        },
        // A file of a commit's tree, its lines without colours: the fake knows no language.
        .@"Git.FileContent" => {
            const repo = try world.subjectRepo(subject);
            const c = try commitNamed(world, repo, request.rev);
            const read = try world.treeText(a, c.tree, request.path) orelse
                return .{ .rev = request.rev, .path = request.path, .content = .missing };
            var lines: std.ArrayList(t.TextLine) = .empty;
            for (try text_file.split(a, read)) |line| try lines.append(a, .{ .text = line.text });
            return .{ .rev = request.rev, .path = request.path, .lines = lines.items };
        },
        // Every line of a file of a commit is the last commit's that changed the file, of the
        // history of that commit: the fake keeps no line's own.
        .@"Git.Blame" => {
            const repo = try world.subjectRepo(subject);
            const c = try commitNamed(world, repo, request.rev);
            const read = try world.treeText(a, c.tree, request.path) orelse
                return .{ .rev = request.rev, .path = request.path };
            const last = for (try world.walk(a, &.{c.sha}, 0, std.math.maxInt(usize))) |older| {
                if (touches(older, request.path)) break older;
            } else c;
            const lines = try a.alloc(u32, (try text_file.split(a, read)).len);
            @memset(lines, 0);
            const commits = try a.dupe(t.BlameCommit, &.{.{
                .sha = last.sha,
                .summary = last.summary,
                .author = last.author,
            }});
            return .{ .rev = request.rev, .path = request.path, .commits = commits, .lines = lines };
        },
        // The authors of the commits of every branch and of those of the remotes as the last fetch
        // saw them, each address once whatever the case of its letters, with the name and the
        // address of the most commits, the most commits first and of as many by address, as the
        // executor joins shortlog's lines. The fake knows no mailmap.
        .@"Git.Authors" => {
            const repo = try world.subjectRepo(subject);
            const reached = try world.reach(a, try branchTips(world, a, repo));
            return .{ .authors = try authorsOf(a, world, reached) };
        },
        // One author's commits of the same, by the week of their day in their time zone, the
        // oldest first, a date outside the calendar's years left out, and those of the Fixed-Bys
        // that name a commit of theirs: four hex digits or more that one commit's sha alone starts
        // with, as git finds one.
        .@"Git.AuthorWeeks" => {
            const repo = try world.subjectRepo(subject);
            const reached = try world.reach(a, try branchTips(world, a, repo));
            var counts: std.AutoArrayHashMapUnmanaged(i64, u32) = .empty;
            for (world.made.items) |c| if (reached.has(c) and std.ascii.eqlIgnoreCase(c.author.email, request.email)) {
                const entry = try counts.getOrPut(a, mondayOf(c.author.time, c.author.offset) orelse continue);
                entry.value_ptr.* = if (entry.found_existing) entry.value_ptr.* + 1 else 1;
            };
            const weeks = try a.alloc(t.WeekCount, counts.count());
            for (weeks, counts.keys(), counts.values()) |*week, monday, commits|
                week.* = .{ .monday = monday, .commits = commits };
            std.mem.sort(t.WeekCount, weeks, {}, struct {
                fn before(_: void, x: t.WeekCount, y: t.WeekCount) bool {
                    return x.monday < y.monday;
                }
            }.before);
            var fixed: std.ArrayList([]const u8) = .empty;
            for (request.fixedBy) |text| {
                if (text.len < 4 or text.len > 64) continue;
                const hex = for (text) |ch| {
                    if (!std.ascii.isHex(ch)) break false;
                } else true;
                if (!hex) continue;
                var named: ?*Commit = null;
                var count: usize = 0;
                for (world.made.items) |c| if (std.ascii.startsWithIgnoreCase(c.sha, text)) {
                    count += 1;
                    named = c;
                };
                if (count == 1 and std.ascii.eqlIgnoreCase(named.?.author.email, request.email))
                    try fixed.append(a, text);
            }
            return .{ .weeks = weeks, .fixedBy = fixed.items };
        },

        // ---- the working tree and commits ----
        .@"File.Write" => try world.writeText(try world.subjectRepo(subject), request.path, request.text),
        // The lines go after what the file holds, or make it.
        .@"File.AppendLines" => {
            const repo = try world.subjectRepo(subject);
            const now = try world.workingText(a, repo, request.path) orelse "";
            var text: std.ArrayList(u8) = .empty;
            try text.appendSlice(a, now);
            if (now.len != 0 and now[now.len - 1] != '\n') try text.append(a, '\n');
            for (request.lines) |line| try text.print(a, "{s}\n", .{line});
            try world.writeText(repo, request.path, text.items);
        },
        // Git LFS's line of the pattern goes after what `.gitattributes` holds, where it holds none
        // yet; or its lines are taken out, which fails where there are none. The fake's git has
        // git-lfs, and keeps no filter or hook of it.
        .@"Git.LfsTrack" => {
            const repo = try world.subjectRepo(subject);
            const now = try world.workingText(a, repo, ".gitattributes") orelse "";
            const there = for (try t.lfsPatternsOf(a, now)) |p| {
                if (eql(p, request.pattern)) break true;
            } else false;
            if (request.untrack) {
                if (!there) return world.refuse("{s} is not tracked with Git LFS", .{request.pattern});
                var kept: std.ArrayList(u8) = .empty;
                var lines = std.mem.splitScalar(u8, now, '\n');
                var first = true;
                while (lines.next()) |line| {
                    if (eql(t.lfsPatternOf(line) orelse "", request.pattern)) continue;
                    if (!first) try kept.append(a, '\n');
                    first = false;
                    try kept.appendSlice(a, line);
                }
                try world.writeText(repo, ".gitattributes", kept.items);
            } else if (!there) {
                const ends = now.len == 0 or now[now.len - 1] == '\n';
                const text = try a.print("{s}{s}{s} filter=lfs diff=lfs merge=lfs -text\n", .{
                    now, if (ends) "" else "\n", request.pattern,
                });
                try world.writeText(repo, ".gitattributes", text);
            }
        },
        // Of the files asked for, the fake's one over any size, `large_file`, where the working
        // tree has it and Git LFS doesn't store it.
        .@"Git.LargeFiles" => {
            const repo = try world.subjectRepo(subject);
            const attributes = try world.workingText(a, repo, ".gitattributes") orelse "";
            const patterns = try t.lfsPatternsOf(a, attributes);
            var large: std.ArrayList([]const u8) = .empty;
            for (request.paths) |path| {
                if (!eql(path, repo_file.large_file) or repo_file.storedInLfs(patterns, path)) continue;
                if (try world.workingText(a, repo, path) == null) continue;
                try large.append(a, try a.dupe(u8, path));
            }
            return .{ .paths = large.items };
        },
        // A conflicted file is resolved as the working tree has it, its entry the last commit's.
        .@"Git.ResetIndex" => {
            const repo = try world.subjectRepo(subject);
            if (request.paths) |paths| {
                for (paths) |path| if (conflictAt(repo.conflicts.items, path)) |i| {
                    try resolveAsIs(world, repo, i, false);
                } else {
                    remove(&repo.staged, path);
                    forget(&repo.partly, path);
                };
            } else {
                while (repo.conflicts.items.len != 0) try resolveAsIs(world, repo, 0, false);
                repo.staged.clearRetainingCapacity();
                repo.partly.clearRetainingCapacity();
            }
            // A file added that the index no longer holds is untracked: `.gitignore` may leave it out.
            try world.ignore(repo, repo.ignored);
        },
        // A patch of lines: added to what the index holds of a file, or taken back out of what the
        // working tree holds, as `git apply --cached` and `git apply --reverse` apply it. git
        // applies all of it or nothing, and refuses a patch whose lines are not where it looks for
        // them, as lines the index already holds are not.
        .@"Git.Apply" => {
            const repo = try world.subjectRepo(subject);
            if (request.files.len == 0) return world.refuse("the patch names no file", .{});
            const results = try a.alloc([]const u8, request.files.len);
            for (request.files, results) |file, *result| {
                const refused = world.fail("error: patch failed: {s}\nerror: {s}: patch does not apply", .{
                    file.path, file.path,
                });
                const change = changeOf(repo, file.path) orelse
                    return world.fail("error: {s}: does not match index", .{file.path});
                if (change.kind == .deleted or conflictAt(repo.conflicts.items, file.path) != null) return refused;
                // A file git doesn't track is added to the index first, with nothing in it.
                const before = switch (request.action) {
                    .stage => try world.indexText(a, repo, file.path),
                    .discard => try world.workingText(a, repo, file.path),
                } orelse "";
                result.* = try text_file.apply(a, before, file.hunks, request.action == .discard) orelse return refused;
            }
            for (request.files, results) |file, result| {
                // As the world holds it, which outlives the request.
                const path = changeOf(repo, file.path).?.path;
                switch (request.action) {
                    .stage => {
                        remove(&repo.staged, path);
                        try setText(world.w(), &repo.partly, path, try world.keep(result));
                    },
                    .discard => try world.writeText(repo, path, result),
                }
            }
        },
        // A path git neither tracks nor finds in the working tree is refused, and nothing is added.
        // A conflicted file is resolved as the working tree has it. No path is every change, as
        // `git add --all` adds them.
        .@"Git.Add" => {
            const repo = try world.subjectRepo(subject);
            if (request.paths.len == 0) {
                while (repo.conflicts.items.len != 0) try resolveAsIs(world, repo, 0, true);
                for (repo.changes.items) |change| if (!has(repo.staged.items, change.path))
                    try repo.staged.append(world.w(), change.path);
                repo.partly.clearRetainingCapacity();
                return;
            }
            // A file neither the index nor the working tree has, a deletion added among them, git
            // finds nothing of.
            for (request.paths) |path| {
                const added_deletion = if (changeOf(repo, path)) |change|
                    change.kind == .deleted and has(repo.staged.items, path) and !has(repo.back.items, path)
                else
                    false;
                if ((!changed(repo, path) and !world.inHead(repo, path)) or added_deletion)
                    return world.fail("fatal: pathspec '{s}' did not match any files", .{path});
            }
            for (request.paths) |path| {
                if (has(repo.back.items, path)) {
                    // The file back beside its deletion is added in its place.
                    const text = if (eql(path, ".gitignore")) repo.ignored else textIn(repo.worktree.items, path).?;
                    unchange(repo, path);
                    try takeFile(world, repo, path, text, true);
                } else if (conflictAt(repo.conflicts.items, path)) |i| {
                    try resolveAsIs(world, repo, i, true);
                } else if (changed(repo, path) and !has(repo.staged.items, path)) {
                    // The index holds the file whole: what it held of it before goes.
                    forget(&repo.partly, path);
                    try repo.staged.append(world.w(), try world.keep(path));
                }
            }
        },
        .@"Git.Commit" => {
            const repo = try world.subjectRepo(subject);
            const head = world.headCommit(repo);
            if (request.amend and head == null)
                return world.fail("there is no commit to amend", .{});
            if (repo.conflicts.items.len != 0)
                return world.fail("error: Committing is not possible because you have unmerged files.", .{});
            // A `fixup!` or a `squash!` has git's summary, of the commit it names, and a squash's
            // message of its own after it, as the executor asks git.
            var summary = request.summary;
            var description = request.description;
            if (request.fixup) |of| {
                const named = world.commitOf(of.sha) orelse
                    return world.fail("fatal: could not lookup commit '{s}'", .{of.sha});
                summary = try world.keep(try std.fmt.allocPrint(a, "{t}! {s}", .{ of.how, named.summary }));
                description = if (request.summary.len == 0)
                    ""
                else if (request.description.len == 0)
                    request.summary
                else
                    try std.fmt.allocPrint(a, "{s}\n\n{s}", .{ request.summary, request.description });
                description = try world.keep(description);
            }
            if (request.coAuthors.len != 0)
                description = try world.keep(try withTrailers(a, description, request.coAuthors));
            try world.identified(repo);
            // git commits the index: with nothing added it makes no commit, but where it is
            // allowed to be empty, amends one, or ends a merge.
            const staged_any = repo.staged.items.len != 0 or repo.partly.items.len != 0;
            const merge_waits = repo.operation == .merge and !repo.squashing;
            if (!staged_any and !request.amend and !request.allowEmpty and !merge_waits)
                return world.fail("no changes added to commit", .{});
            // An amend that would leave the last commit empty is refused just the same.
            if (!staged_any and request.amend and !request.allowEmpty and head.?.files.len == 0)
                return world.fail("You asked to amend the most recent commit, but it would be empty.", .{});
            // `prepare-commit-msg` runs with `--no-verify` too, and its refusal changes nothing.
            if (hookRefuses(repo, summary, description)) return world.fail(hook_refused, .{});
            try signable(world, world.signsCommits(repo));
            // The commit ends a merge, and a cherry-pick or a revert with no commit left; git's
            // sequencer keeps one with commits left waiting, and a rebase waits as it did. git
            // keeps the conflicts of the files resolved past the commit.
            repo.applied.clearRetainingCapacity();
            // What git keeps of a merge, a pick or a revert beside a `git am` goes with the
            // commit, which merges the one, and is the pick's, as below; the sequencer of one with
            // commits left stays.
            const beside_am = repo.after_am;
            repo.after_am = sequenceOnly(beside_am);
            const merging_from = if (merge_waits)
                repo.merge_head
            else if (beside_am) |b| (if (b.operation == .merge) b.merge_head else null) else null;
            // A commit while a cherry-pick waits at a commit, by `CHERRY_PICK_HEAD`, is by the author
            // of that commit, but an amend's (`determine_author_info` of git's builtin/commit.c).
            const picked: ?*const Commit = if (beside_am) |b|
                (if (b.operation == .cherryPick) if (b.pick) |p| p.commit else null else null)
            else if (repo.operation == .cherryPick) if (repo.stopped_at) |p| p.commit else null else null;
            if (repo.operation) |operation| switch (operation) {
                .merge => endOperation(repo),
                // Continuing goes on with the commits left.
                .cherryPick, .revert => if (repo.todo.items.len == 0) endOperation(repo) else {
                    repo.stopped_at = null;
                    leaveRevert(repo);
                },
                // A rebase and a `git am` wait as they did; at an `edit` step, the commit is made
                // after the one that stopped.
                .rebase, .am, .conflictsLeft => repo.stopped_at = null,
            };
            var committed: std.ArrayList(Committed) = .empty;
            var i: usize = 0;
            while (i < repo.changes.items.len) {
                const change = repo.changes.items[i];
                if (has(repo.staged.items, change.path)) {
                    try committed.append(a, try world.committedOf(a, repo, change.path));
                    // A file back beside its deletion is one git doesn't track once that is
                    // committed.
                    if (change.kind == .deleted and repo_file.deletedAndBack(repo, change.path)) {
                        repo.changes.items[i].kind = .new;
                        repo_file.remove(&repo.back, change.path);
                        i += 1;
                        continue;
                    }
                    _ = repo.changes.orderedRemove(i);
                    forget(&repo.worktree, change.path);
                    continue;
                }
                i += 1;
                // Some of its lines: the rest is a change of the file the commit has.
                const taken = textIn(repo.partly.items, change.path) orelse continue;
                try committed.append(a, .{ .path = change.path, .text = taken });
                const working = (try world.workingText(world.w(), repo, change.path)).?;
                if (eql(working, taken)) {
                    i -= 1;
                    _ = repo.changes.orderedRemove(i);
                    forget(&repo.worktree, change.path);
                } else {
                    repo.changes.items[i - 1].kind = .modified;
                    try setText(world.w(), &repo.worktree, change.path, working);
                }
            }
            repo.staged.clearRetainingCapacity();
            repo.partly.clearRetainingCapacity();
            if (request.amend) {
                // A new commit takes the place of the last one, on its parents, by its author.
                const old = head.?;
                const made = try world.makeCommit(.{
                    .parents = old.parents,
                    .tree = try world.committedTree(a, repo, committed.items),
                    .summary = request.summary,
                    .description = request.description,
                    .author = old.author,
                });
                made.signed = world.signsCommits(repo);
                try world.setTip(repo, made.sha);
            } else if (picked) |c| {
                const made = try world.makeCommit(.{
                    .parents = if (tipOf(repo)) |tip| try a.dupe([]const u8, &.{tip}) else &.{},
                    .tree = try world.committedTree(a, repo, committed.items),
                    .summary = summary,
                    .description = description,
                    .author = c.author,
                });
                made.signed = world.signsCommits(repo);
                try world.setTip(repo, made.sha);
            } else {
                const made = try world.record(a, repo, summary, description, committed.items, merging_from);
                made.signed = world.signsCommits(repo);
            }
        },
        // Every file the index or the last commit has is as the last commit has it: a new file
        // the index held is gone. The files git doesn't track stay.
        .@"Git.ResetHard" => {
            const repo = try world.subjectRepo(subject);
            // On a branch without a commit, as the executor does: the index is emptied, and the
            // files it held stay, untracked.
            var i: usize = 0;
            while (tipOf(repo) != null and i < repo.changes.items.len) {
                const change = repo.changes.items[i];
                if (change.kind != .new or world.inIndex(repo, change.path)) {
                    unchange(repo, change.path);
                } else i += 1;
            }
            resetIndex(repo);
        },
        // The files git doesn't track go, but those the index holds, of a patch among them.
        .@"Git.Clean" => {
            const repo = try world.subjectRepo(subject);
            var i: usize = 0;
            while (i < repo.changes.items.len) {
                const change = repo.changes.items[i];
                const named = if (request.paths) |paths| has(paths, change.path) else true;
                if (named and change.kind == .new and !world.inIndex(repo, change.path)) {
                    unchange(repo, change.path);
                } else i += 1;
            }
        },
        // The files as the last commit has them: where it doesn't have one, all are refused, as
        // git checks every pathspec before it writes. A conflicted one is resolved so, and git keeps
        // its conflict to make again, as for a side taken.
        .@"Git.RestoreFiles" => {
            const repo = try world.subjectRepo(subject);
            for (request.paths) |path| if (!world.inHead(repo, path))
                return world.fail("error: pathspec '{s}' did not match any file(s) known to git", .{path});
            for (request.paths) |path| {
                if (conflictAt(repo.conflicts.items, path)) |i|
                    try repo.resolved.append(world.w(), repo.conflicts.orderedRemove(i));
                unchange(repo, path);
            }
        },
        // HEAD goes back to the first parent, and the changes of the commit are those of the
        // index again.
        .@"Git.ResetSoft" => {
            const repo = try world.subjectRepo(subject);
            const head = world.headCommit(repo) orelse return world.fail("there is no commit before HEAD", .{});
            if (head.parents.len == 0) return world.fail("there is no commit before HEAD", .{});
            // `git reset --soft` refuses while a file is conflicted or a merge waits (`cmd_reset`).
            if (repo.conflicts.items.len != 0 or repo.merge_head != null)
                return world.fail("fatal: Cannot do a soft reset in the middle of a merge.", .{});
            const parent = world.commitOf(head.parents[0]).?;
            try world.keepWorkingTree(repo, head.tree, parent.tree);
            for (head.files) |file| if (changed(repo, file.path) and !has(repo.staged.items, file.path))
                try repo.staged.append(world.w(), changeOf(repo, file.path).?.path);
            try world.setTip(repo, parent.sha);
            // As every reset of no path, it removes `CHERRY_PICK_HEAD` and `REVERT_HEAD`, those
            // kept beside a `git am` too, and the sequencer's state where no pick is left
            // (`remove_branch_state` of git's branch.c): the pick or revert is over, and the status
            // names no file resolved.
            repo.after_am = sequenceOnly(repo.after_am);
            if (repo.operation == .cherryPick or repo.operation == .revert) {
                repo.stopped_at = null;
                leaveRevert(repo);
                if (repo.todo.items.len == 0) {
                    endOperation(repo);
                    repo.resolved.clearRetainingCapacity();
                    repo.stages.clearRetainingCapacity();
                }
            }
        },
        // The branch of the first commit goes, with HEAD on it: the files the working tree lacks
        // come back from the commit, and every file is one git doesn't track, as the executor
        // leaves them. Another git's lock fails the restore and the emptied index, the deleted ref
        // then left (docs/adr/0271-the-first-commit-of-a-branch-is-undone-by-deleting-its-ref.md).
        .@"Git.UndoFirstCommit" => {
            const repo = try world.subjectRepo(subject);
            if (repo.operation) |operation| return world.refuse("a {t} is in progress", .{operation});
            if (repo.conflicts.items.len != 0) return world.refuse("a file is conflicted", .{});
            if (eql(repo.branch, detached)) return world.refuse("HEAD is on no branch", .{});
            const head = world.headCommit(repo) orelse return world.refuse("the branch has no commit", .{});
            if (!eql(head.sha, request.sha)) return world.refuse("HEAD is not the commit {s}", .{request.sha});
            if (head.parents.len != 0) return world.refuse("the commit {s} has a parent", .{request.sha});
            var restored = false;
            var i: usize = 0;
            while (i < repo.changes.items.len) {
                const change = repo.changes.items[i];
                if (change.kind != .deleted) {
                    i += 1;
                    continue;
                }
                if (!restored) try world.indexFree(a, repo);
                restored = true;
                unchange(repo, change.path);
            }
            try world.keepWorkingTree(repo, head.tree, &.{});
            // The index holds the files of the commit until it is emptied.
            for (head.tree) |entry| if (changed(repo, entry.path) and !has(repo.staged.items, entry.path))
                try repo.staged.append(world.w(), changeOf(repo, entry.path).?.path);
            dropRef(&repo.git.branches, repo.branch);
            try world.indexFree(a, repo);
            // Every change is a new file now, which holds what the working tree held.
            repo.staged.clearRetainingCapacity();
            repo.partly.clearRetainingCapacity();
            // A file `.gitignore` leaves out, which the commit had, is one git ignores now.
            i = 0;
            while (i < repo.changes.items.len) {
                if (repo_file.ignoredBy(repo.ignored, repo.changes.items[i].path)) {
                    try repo.hidden.append(world.w(), repo.changes.orderedRemove(i));
                } else i += 1;
            }
            std.mem.sort(t.ChangedFile, repo.changes.items, {}, byPath);
        },

        // ---- the stash ----
        // As the executor finds it from `refs/stash`: a stash is made where there is a change (ADR 0218).
        // It is the current branch's, and a stash the branch had is dropped once it is made; a
        // detached HEAD has none (ADR 0247).
        .@"Git.StashPush" => {
            const repo = try world.subjectRepo(subject);
            if (eql(repo.branch, repo_file.detached))
                return world.refuse("HEAD is detached: only a branch has a stash", .{});
            try world.noneConflicted(repo);
            // git stashes nothing on a branch without a commit, whatever changed.
            if (tipOf(repo) == null) return world.fail("You do not have the initial commit yet", .{});
            const made = repo.changes.items.len != 0;
            const older = stashOfBranch(repo, repo.branch);
            try commands.stashChanges(world, repo, .{ .marked = repo.branch });
            if (!made) return .{ .made = null };
            const sha = repo.git.stashes.items[repo.git.stashes.items.len - 1].sha;
            if (older) |i| _ = repo.git.stashes.orderedRemove(i);
            return .{ .made = sha };
        },
        // As `Git.StashPush` does, of the files named: the others stay as they are, in the index
        // and the working tree. Files of no change make no stash, files git doesn't know neither.
        .@"Git.StashFiles" => {
            const repo = try world.subjectRepo(subject);
            if (eql(repo.branch, repo_file.detached))
                return world.refuse("HEAD is detached: only a branch has a stash", .{});
            try world.noneConflicted(repo);
            const some = try changesOf(world, repo, request.paths);
            if (some.len == 0) return .{ .made = null };
            if (tipOf(repo) == null) return world.fail("You do not have the initial commit yet", .{});
            const older = stashOfBranch(repo, repo.branch);
            try world.putAway(repo, some, .{ .marked = repo.branch });
            for (some) |change| unchange(repo, change.path);
            const sha = repo.git.stashes.items[repo.git.stashes.items.len - 1].sha;
            if (older) |i| _ = repo.git.stashes.orderedRemove(i);
            return .{ .made = sha };
        },
        // The stash's change of one file applied to the working tree, as `git apply` applies the
        // patch, whole or not at all, and the stash kept: the fake refuses it where the working
        // tree changed the file, or the last commit holds another version of it than the one the
        // stash was made on. The stash is found by its commit, and one that is gone is refused
        // (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
        .@"Git.StashRestoreFile" => {
            const repo = try world.subjectRepo(subject);
            const stash = &repo.git.stashes.items[try foundStash(world, repo, request.sha)];
            const file = for (stash.files.items) |file| {
                if (eql(file.path, request.path)) break file;
            } else return world.fail("the stash holds no change of {s}", .{request.path});
            const base: []const Entry = if (world.commitOf(stash.base)) |c| c.tree else &.{};
            const moved = !std.meta.eql(blobIn(base, file.path), blobIn(world.headTree(repo), file.path));
            if (changed(repo, file.path) or moved) {
                return world.fail("error: patch failed: {s}:1\nerror: {s}: patch does not apply", .{
                    file.path, file.path,
                });
            }
            try bringBack(world, repo, stash, file);
        },
        // The stash of the commit asked, by its place on git's stack; one that is gone is refused.
        .@"Git.StashDrop" => {
            const repo = try world.subjectRepo(subject);
            _ = repo.git.stashes.orderedRemove(try foundStash(world, repo, request.sha));
        },
        // The files of the stash of the commit asked, as the status listed the current branch's;
        // a commit that is no stash fails, as git's log of a commit it doesn't have.
        .@"Git.StashEntryFiles" => {
            const repo = try world.subjectRepo(subject);
            const place = stashOfCommit(repo, request.sha) orelse
                return world.fail("fatal: bad object {s}", .{request.sha});
            return .{
                .sha = request.sha,
                .files = try a.dupe(t.ChangedFile, repo.git.stashes.items[place].files.items),
            };
        },

        // ---- commits written to a file the save panel picked, which the world doesn't hold ----
        .@"Git.Archive" => {
            const repo = try world.subjectRepo(subject);
            const rev = request.rev;
            const found = if (std.mem.startsWith(u8, rev, "refs/tags/"))
                refIn(repo.git.tags.items, rev["refs/tags/".len..]) != null
            else if (std.mem.startsWith(u8, rev, "refs/heads/"))
                refIn(repo.git.branches.items, rev["refs/heads/".len..]) != null
            else
                world.commitOf(rev) != null;
            if (!found) return world.fail("fatal: not a valid object name: {s}", .{rev});
        },
        .@"Git.FormatPatch" => {
            _ = try world.subjectRepo(subject);
            for (request.shas) |sha| if (world.commitOf(sha) == null)
                return world.fail("fatal: bad revision '{s}'", .{sha});
        },

        // The log goes to a file the save panel picked outside the world, which holds no file there.
        .@"Log.Write" => {},

        // ---- a patch of the changes written to a file, and one read from a file applied ----
        // The changes it names that the working tree still has; none makes no patch.
        .@"Git.ChangesPatch" => {
            const repo = try world.subjectRepo(subject);
            const some = for (request.paths) |path| {
                if (changed(repo, path)) break true;
            } else for (request.lines) |file| {
                if (changed(repo, file.path)) break true;
            } else false;
            if (!some) return world.fail("the changes included are no change of the last commit", .{});
        },
        // The file the open panel picked is outside the world, which holds no file there: git reads
        // none, and applies nothing.
        .@"Git.ApplyPatch" => {
            _ = try world.subjectRepo(subject);
            return world.fail("error: can't open patch '{s}': No such file or directory", .{request.path});
        },
        else => @compileError(@tagName(effect) ++ " is no effect of the changes"),
    }
}

/// `description` with a `Co-Authored-By` trailer for each of `co_authors`, as `git commit
/// --trailer` adds them: after the trailers its last paragraph is made of, else in a paragraph of
/// their own.
fn withTrailers(a: Allocator, description: []const u8, co_authors: []const t.CoAuthor) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    const text = std.mem.trimEnd(u8, description, " \t\n");
    try out.appendSlice(a, text);
    const last = text[if (std.mem.findLast(u8, text, "\n\n")) |at| at + 2 else 0..];
    const trailers = last.len != 0 and allTrailers: {
        var lines = std.mem.splitScalar(u8, last, '\n');
        while (lines.next()) |line| {
            const colon = std.mem.findScalar(u8, line, ':') orelse break :allTrailers false;
            if (colon == 0) break :allTrailers false;
            for (line[0..colon]) |c| if (!std.ascii.isAlphanumeric(c) and c != '-') break :allTrailers false;
        }
        break :allTrailers true;
    };
    if (text.len != 0) try out.appendSlice(a, if (trailers) "\n" else "\n\n");
    for (co_authors, 0..) |who, i| {
        if (i != 0) try out.append(a, '\n');
        try out.print(a, "Co-Authored-By: {s} <{s}>", .{ who.name, who.email });
    }
    return out.items;
}

/// Whether commit `c` changed the file at `path` against its first parent.
fn touches(c: *const Commit, path: []const u8) bool {
    for (c.files) |file| if (eql(file.path, path)) return true;
    return false;
}

/// The commits the branches of `repo` name, and those of its remotes as the last fetch saw them:
/// what `--branches --remotes` walks from.
fn branchTips(world: *const World, a: Allocator, repo: *const Repo) ![]const []const u8 {
    var tips: std.ArrayList([]const u8) = .empty;
    for (repo.git.branches.items) |branch| try tips.append(a, branch.sha);
    try tips.appendSlice(a, try world.trackingTips(a, repo.git));
    return tips.items;
}

/// The authors of the commits `reached` holds, as `Git.Authors` answers them.
fn authorsOf(a: Allocator, world: *const World, reached: repo_file.Reached) ![]const t.AuthorCount {
    // A line of shortlog's: one name and one address as written, with its commits.
    var lines: std.ArrayList(t.AuthorCount) = .empty;
    for (world.made.items) |c| if (reached.has(c)) {
        for (lines.items) |*line| {
            if (eql(line.name, c.author.name) and eql(line.email, c.author.email)) {
                line.commits += 1;
                break;
            }
        } else try lines.append(a, .{ .name = c.author.name, .email = c.author.email, .commits = 1 });
    };
    // The lines of one address, whatever the case of its letters, are one author.
    var authors: std.ArrayList(t.AuthorCount) = .empty;
    for (lines.items, 0..) |line, i| {
        const first = for (lines.items[0..i]) |before| {
            if (std.ascii.eqlIgnoreCase(before.email, line.email)) break false;
        } else true;
        if (!first) continue;
        var author: t.AuthorCount = .{ .name = line.name, .email = line.email, .commits = 0 };
        var name_most: u32 = 0;
        var email_most: u32 = 0;
        for (lines.items) |one| if (std.ascii.eqlIgnoreCase(one.email, line.email)) {
            author.commits += one.commits;
            var by_name: u32 = 0;
            var by_email: u32 = 0;
            for (lines.items) |other| if (std.ascii.eqlIgnoreCase(other.email, line.email)) {
                if (eql(other.name, one.name)) by_name += other.commits;
                if (eql(other.email, one.email)) by_email += other.commits;
            };
            if (by_name > name_most) {
                name_most = by_name;
                author.name = one.name;
            }
            if (by_email > email_most) {
                email_most = by_email;
                author.email = one.email;
            }
        };
        try authors.append(a, author);
    }
    std.mem.sort(t.AuthorCount, authors.items, {}, struct {
        fn before(_: void, x: t.AuthorCount, y: t.AuthorCount) bool {
            if (x.commits != y.commits) return x.commits > y.commits;
            return std.ascii.lessThanIgnoreCase(x.email, y.email);
        }
    }.before);
    return authors.items;
}

/// The Monday of the week of the time `time` in the time zone `offset` minutes east of UTC, in
/// days since 1970-01-01, which was a Thursday; null where the day in that zone is outside the
/// calendar's years, 0001-01-01 to 9999-12-31, and where the time in it is past what an `i64`
/// holds, as the executor leaves such a date out.
fn mondayOf(time: i64, offset: i16) ?i64 {
    const local = std.math.add(i64, time, @as(i64, offset) * 60) catch return null;
    const day = @divFloor(local, std.time.s_per_day);
    if (day < -719162 or day > 2932896) return null;
    return day - @mod(day + 3, 7);
}

/// The commit `rev` names in `repo`, as `git cat-file` reads `<rev>:<path>`.
fn commitNamed(world: *World, repo: *const Repo, rev: []const u8) Failed!*Commit {
    const sha = world.revisionIn(repo, rev) orelse return world.fail("fatal: Not a valid object name {s}", .{rev});
    return world.commitOf(sha).?;
}

/// The commit the full ref `name` names in `git`: a branch's, `refs/heads/<name>`, or a remote's
/// as the last fetch saw it, `refs/remotes/<remote>/<name>`; null for a name that is no such ref,
/// such as a sha.
fn fullRefIn(git: *const repo_file.GitDir, name: []const u8) ?[]const u8 {
    const heads = "refs/heads/";
    if (std.mem.startsWith(u8, name, heads)) return refIn(git.branches.items, name[heads.len..]);
    const remotes = "refs/remotes/";
    if (!std.mem.startsWith(u8, name, remotes)) return null;
    const rest = name[remotes.len..];
    for (git.remotes.items) |link| {
        if (rest.len <= link.name.len or rest[link.name.len] != '/') continue;
        if (!std.mem.startsWith(u8, rest, link.name)) continue;
        if (refIn(link.tracking.items, rest[link.name.len + 1 ..])) |tip| return tip;
    }
    return null;
}
