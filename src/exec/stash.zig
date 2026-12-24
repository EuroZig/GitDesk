//! The executors of the stash: putting the changes of the working tree away, all of them or
//! some files', bringing one file's back, and dropping what was put away. Each runs in the working
//! tree of the call's subject and fails with what git said. Restoring the stash can stop at a
//! conflict, and is one of the executors of conflicts.zig.
//!
//! A stash is of the branch it was made on, as GitHub Desktop marks it, and git's stack of stashes
//! is read as `stash_entries.zig` reads it.

const std = @import("std");
const Io = std.Io;
const shared = @import("shared.zig");
const git = @import("git.zig");
const stash_entries = @import("stash_entries.zig");
const status = @import("status.zig");
const Work = @import("work.zig").Work;
const t = shared.t;
const Entry = t.StashEntry;
const messageOf = stash_entries.messageOf;
const ofBranch = stash_entries.ofBranch;
const bySha = stash_entries.bySha;

/// Every entry of git's stack, newest first, none marked as the current branch's; none without a
/// stash.
pub fn entries(r: *git.Run) ![]const Entry {
    if (try newest(r) == null) return &.{};
    return stash_entries.parseEntries(r.arena, try r.out(&stash_entries.list_args), null);
}

/// The branch HEAD is on, which a stash is made on and taken from; it fails while HEAD is detached.
fn stashingBranch(r: *git.Run) ![]const u8 {
    return try r.currentBranch() orelse r.fail("HEAD is detached: only a branch has a stash", .{});
}

/// The stash whose commit is `sha`, where it lies on git's stack now; it fails where the stack holds
/// it no more: another git dropped or popped it since it was listed
/// (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
pub fn ofCommit(r: *git.Run, sha: []const u8) !Entry {
    return bySha(try entries(r), sha) orelse r.fail("the stash is gone: git's stash holds no {s}", .{sha});
}

/// Puts every change of the working tree on the stash of the current branch, the files git doesn't
/// track too, and leaves the index and the working tree as the last commit has them. Ignored files
/// stay. Without a change there is nothing to put away, and no stash is made. Conflicted files make
/// it fail, and so does a detached HEAD, before git is asked. It names the stash it made by its
/// commit, where `refs/stash` names another commit after it than before, or is there after and not
/// before. A
/// stash another git pushes between the two reads is not told apart from its own
/// (docs/adr/index.md#0218,
/// `test/exec_test.zig`, "a stash push with nothing to put away leaves refs/stash as it was, and one
/// that stashes moves it").
///
/// A branch has one stash: the one it had before is dropped once the new one is made, as GitHub
/// Desktop's `createStashAndDropPreviousEntry` does; the app core asked first
/// (docs/adr/0247-a-stash-is-of-the-branch-it-was-made-on-as-github-desktop-marks-it.md).
pub fn push(work: *Work) !t.Stashed {
    return pushOf(work, null);
}

/// Puts the changes of the files at `paths` on the stash of the current branch, as `push` puts
/// every change, and leaves the others as they are, in the index and the working tree: files git
/// doesn't track too, as Stash All Changes takes those, as Tower's "Stash <file>" takes the files
/// selected alone (docs/decisions.md, `test/exec_test.zig`, "a stash of one file leaves the
/// others, and one file of a stash is brought back with the stash kept", "a stash of some files
/// leaves the others").
pub fn pushFiles(work: *Work, paths: []const []const u8) !t.Stashed {
    return pushOf(work, paths);
}

/// `push`, of every change or of those at `paths`.
fn pushOf(work: *Work, paths: ?[]const []const u8) !t.Stashed {
    try work.inSubject();
    const r = &work.run;
    const branch = try stashingBranch(r);
    const older = ofBranch(try entries(r), branch);
    const made = if (paths) |some| try pushAlone(work, branch, some) else try pushMarked(r, branch, null);
    const sha = made orelse return .{ .made = null };
    if (older) |entry| try dropListed(r, entry.sha);
    return .{ .made = sha };
}

/// Puts every change of the working tree, or of the files the pathspec file `from` names, as
/// `--pathspec-from-file=<file>` says, on a new stash marked for `branch`, as `push` does, and
/// drops none: the commit of the stash made, null where there was nothing to put away.
pub fn pushMarked(r: *git.Run, branch: []const u8, from: ?[]const u8) !?[]const u8 {
    const before = try newest(r);
    const message = try messageOf(r.arena, branch);
    const args = [_][]const u8{ "stash", "push", "--quiet", "--include-untracked", "-m", message };
    if (from) |option| {
        _ = try r.out(&(args ++ [_][]const u8{ option, "--pathspec-file-nul" }));
    } else _ = try r.out(&args);
    const after = try newest(r) orelse return null;
    if (before) |was| if (std.mem.eql(u8, was, after)) return null;
    return after;
}

/// Puts the changes of the files at `paths` on a new stash marked for `branch`, and drops none.
/// git records the whole index in a stash of some paths, so the changes the index holds of the
/// other files would be in the stash too, and come back with it: the index is set to the last
/// commit but for `paths` while the stash is made, and put back after it, with `paths` as the last
/// commit has them where a stash was made. The paths go to git in a file, as many as there are,
/// each named as it is by its magic: under `--literal-pathspecs` a stash of every change leaves a
/// change in the working tree (`test/exec_test.zig`, "a stash of one file leaves the others, and
/// one file of a stash is brought back with the stash kept", "a stash of some files leaves the
/// others").
fn pushAlone(work: *Work, branch: []const u8, paths: []const []const u8) !?[]const u8 {
    const r = &work.run;
    const file = try work.pathspecFile(git.paths_file, ":(literal)", paths);
    defer file.delete(work.io);
    const from = file.option;

    const index = try r.line(&.{"write-tree"});
    const made = pushOfIndex(r, branch, paths, from, index) catch |e| {
        // The index as it was, and the words of what failed.
        r.cleanUp(&.{ "read-tree", index });
        return e;
    };
    _ = try r.out(&.{ "read-tree", index });
    if (made != null) _ = try r.out(&.{ "reset", "--quiet", from, "--pathspec-file-nul" });
    return made;
}

/// `pushAlone` with the index of the last commit but for `paths`, which the pathspec file `from`
/// names, as `index`, the tree of the index, holds them, or not at all where it holds one git
/// tracks nothing of. A file the index deleted keeps the last commit's in it, and is put away as a
/// file deleted in the working tree: git's stash of paths refuses a path the index and the working
/// tree both lack (`test/exec_test.zig`, "a stash of some files leaves the others").
fn pushOfIndex(
    r: *git.Run,
    branch: []const u8,
    paths: []const []const u8,
    from: []const u8,
    index: []const u8,
) !?[]const u8 {
    _ = try r.out(&.{ "read-tree", "HEAD" });
    _ = try r.out(&.{ "reset", "--quiet", index, from, "--pathspec-file-nul" });
    const deleted = try r.out(&.{
        "diff-tree", "-r", "-z", "--name-only", "--no-renames", "--diff-filter=D", "HEAD", index, "--",
    });
    var back: std.ArrayList([]const u8) = .empty;
    try back.appendSlice(r.arena, &.{ "reset", "--quiet", "HEAD", "--" });
    var names = std.mem.splitScalar(u8, deleted, 0);
    while (names.next()) |name| for (paths) |path| if (std.mem.eql(u8, name, path)) {
        try back.append(r.arena, try r.arena.print(":(literal){s}", .{path}));
    };
    if (back.items.len > 4) _ = try r.out(back.items);
    return pushMarked(r, branch, from);
}

/// Brings the change the stash `file.sha` holds of the file `file.path` back into the working tree,
/// and keeps the stash, as Tower applies a file of a stash: the stash's patch of the
/// file, from the commit it was made on, or, for a file git didn't track, the file it put away, is
/// applied to the working tree alone, whole or not at all. A file the working tree changed where
/// the patch changes it, or a new one that is there, is refused with git's words, and nothing of
/// the working tree is lost (docs/decisions.md, `test/exec_test.zig`, "a stash of one file leaves
/// the others, and one file of a stash is brought back with the stash kept"). A stash that is gone
/// fails, and nothing runs.
pub fn restoreFile(work: *Work, file: t.StashFile) !void {
    try work.inSubject();
    const r = &work.run;
    const a = work.arena;
    const path = file.path;
    const entry = try ofCommit(r, file.sha);
    // Its third parent holds the files git didn't track, which its first doesn't have.
    const untracked = try r.succeeds(&.{ "cat-file", "-e", try a.print("{s}^3:{s}", .{ entry.sha, path }) });
    const base = try a.print("{s}^1", .{entry.sha});
    const tip = if (untracked) try a.print("{s}^3", .{entry.sha}) else entry.sha;
    const patch = try r.out(&.{
        git.literal,    "diff",            "--binary",        "--no-color", "--no-ext-diff", "--no-textconv",
        "--no-renames", "--src-prefix=a/", "--dst-prefix=b/", base,         tip,             "--",
        path,
    });
    if (patch.len == 0) return r.fail("the stash holds no change of {s}", .{path});
    const where = try work.writeInGitFolder(git.patch_file, "the patch", patch);
    defer Io.Dir.cwd().deleteFile(work.io, where) catch {};
    _ = try r.out(&.{ "apply", "--whitespace=nowarn", "--", where });
}

/// The files of a stash, before its commit and theirs, a commit a record each, which starts with
/// `P` and its parents: the stash, whose changes are against its first parent, the commit it was
/// made on; and its third parent if it has one, a commit without a parent of the untracked files
/// it took.
const files_args = [_][]const u8{
    "log",           "-z",     "--no-color",                 "--no-show-signature", "--no-renames",
    "--name-status", "--root", "--diff-merges=first-parent", "--format=P%P",        "--end-of-options",
};

/// The files of the stash whose commit is `sha`, its untracked ones among them, as `files_args`
/// lists them: `Git.StashEntryFiles`. A commit git doesn't have fails with git's words
/// (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
pub fn entryFiles(work: *Work, sha: []const u8) !t.StashContents {
    try work.inSubject();
    const r = &work.run;
    const a = work.arena;
    var args: std.ArrayList([]const u8) = .empty;
    try args.appendSlice(a, &files_args);
    try args.appendSlice(a, &.{ sha, try a.print("^{s}^1", .{sha}), try a.print("^{s}^2", .{sha}), "--" });
    return .{ .sha = sha, .files = try parseFiles(a, try r.out(args.items)) };
}

/// Reads the output of `files_args`: the changes of the stash, and the untracked files it took,
/// which are new. A record of a commit is `P` and its parents, then a status and a path for each
/// file; the commit of the untracked files has no parent.
fn parseFiles(a: std.mem.Allocator, text: []const u8) std.mem.Allocator.Error![]const t.ChangedFile {
    var changes: std.ArrayList(t.ChangedFile) = .empty;
    var untracked = false;
    var fields = std.mem.splitScalar(u8, text, 0);
    while (fields.next()) |raw| {
        // git puts a line end between a record's parents and its files.
        const field = std.mem.trimStart(u8, raw, "\r\n");
        if (field.len == 0) continue;
        if (field[0] == 'P') {
            untracked = field.len == 1;
            continue;
        }
        const path = fields.next() orelse break;
        try changes.append(a, .{ .path = path, .kind = if (untracked) .new else status.kindOfStatus(field[0]) });
    }
    return changes.items;
}

test "the files of a stash are its changes and the untracked files it took" {
    const expectEqual = std.testing.expectEqual;
    const expectEqualStrings = std.testing.expectEqualStrings;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const text = "Pc309 1143 c5ce\x00\nM\x00a\x00D\x00c\x00A\x00d\x00\x00P\x00\nA\x00u/x y\x00";
    const files = try parseFiles(arena.allocator(), text);
    const expected = [_]t.ChangedFile{
        .{ .path = "a", .kind = .modified },
        .{ .path = "c", .kind = .deleted },
        .{ .path = "d", .kind = .new },
        .{ .path = "u/x y", .kind = .new },
    };
    try expectEqual(expected.len, files.len);
    for (expected, files) |want, got| {
        try expectEqualStrings(want.path, got.path);
        try expectEqual(want.kind, got.kind);
    }
    // A stash of untracked files alone has no changes of its own.
    const untracked = try parseFiles(arena.allocator(), "Pc309 1143 c5ce\x00P\x00\nD\x00Pfile\x00");
    try expectEqual(1, untracked.len);
    try expectEqualStrings("Pfile", untracked[0].path);
    try expectEqual(.new, untracked[0].kind);
}

/// The commit `refs/stash` names, without the end of its line; null where there is none.
fn newest(r: *git.Run) !?[]const u8 {
    return r.configLine(&.{ "rev-parse", "--verify", "--quiet", "refs/stash" });
}

/// Drops the stash whose commit is `sha`, by its place on git's stack now. One that is gone fails,
/// and nothing runs (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
pub fn drop(work: *Work, sha: []const u8) !void {
    try work.inSubject();
    const r = &work.run;
    try dropAt(r, (try ofCommit(r, sha)).place);
}

/// Drops the stash at `place` on git's stack, `refs/stash@{<n>}` as `stash_entries.zig` names it.
pub fn dropAt(r: *git.Run, place: []const u8) git.Error!void {
    _ = try r.out(&.{ "stash", "drop", "--quiet", place });
}

/// Drops the stash whose commit is `sha` by its place on git's stack now; one that is gone is left.
fn dropListed(r: *git.Run, sha: []const u8) !void {
    if (bySha(try entries(r), sha)) |entry| try dropAt(r, entry.place);
}

/// Gives the stash of the branch `from`, renamed `to`, the new name: its commit is made again with
/// the same tree and parents and a message of `to`, stored on top of the stack, and the old entry
/// dropped, as GitHub Desktop's `moveStashEntry` does. A branch without a stash keeps none
/// (`test/exec_test.zig`, "git keeps the branch a stash names in its message, by place, and a
/// commit stored again").
pub fn move(work: *Work, from: []const u8, to: []const u8) !void {
    const r = &work.run;
    const a = work.arena;
    const entry = ofBranch(try entries(r), from) orelse return;
    const format = "--format=%T%x00%P";
    const read = try r.line(&.{ "log", "-1", "--no-show-signature", format, "--end-of-options", entry.sha });
    var parts = std.mem.splitScalar(u8, read, 0);
    const tree = parts.next() orelse "";
    var parents = std.mem.tokenizeScalar(u8, parts.next() orelse "", ' ');
    const message = try a.print("On {s}: {s}", .{ to, try messageOf(a, to) });
    var args: std.ArrayList([]const u8) = .empty;
    try args.append(a, "commit-tree");
    while (parents.next()) |parent| try args.appendSlice(a, &.{ "-p", parent });
    try args.appendSlice(a, &.{ "-m", message, "--no-gpg-sign", tree });
    const made = try r.line(args.items);
    _ = try r.out(&.{ "stash", "store", "-m", message, made });
    try dropListed(r, entry.sha);
}
