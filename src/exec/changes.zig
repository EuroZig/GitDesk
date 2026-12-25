//! The executors of the working tree and of commits: the diff of a file,
//! the pages of the history, the index, a commit, throwing changes away and
//! writing a file. Each runs in the working tree of the call's subject.

const std = @import("std");
const Io = std.Io;
const Always = @import("uim").Always;
const shared = @import("shared.zig");
const git = @import("git.zig");
const disk = @import("disk.zig");
const status_of = @import("status.zig");
const history_of = @import("history.zig");
const what_waits = @import("waiting.zig");
const patch_of = @import("patch.zig");
const submodules = @import("submodules.zig");
const diff_syntax = @import("diff_syntax.zig");
const images = @import("images.zig");
const signing = @import("signing.zig");
const Work = @import("work.zig").Work;
const t = shared.t;

const literal = git.literal;

// ---- diffs ----

/// How much of a diff is read. A diff that is longer is capped: it is
/// reported as one that can't be expanded.
pub const diff_cap = 4 * 1024 * 1024;

/// The lines of context around a change, the same with a line more, and a patch that holds the
/// whole file.
const context = "-U3";
const more_context = "-U4";
const whole_file = "-U1000000";

/// What a patch asks for beside its command and what it compares: `lines` of context, and white
/// space hidden or not.
const PatchOptions = struct {
    lines: []const u8,
    hide_whitespace: bool,
};

/// Adds the command `command` for a patch as `options` say, then `what` to compare, and returns
/// the place of its lines of context among `args`. Every patch is asked for without a diff program
/// of the user's, without the text a textconv driver of theirs makes of a file, whose lines are
/// not the file's, and without colours.
fn patch(
    a: std.mem.Allocator,
    args: *std.ArrayList([]const u8),
    command: []const []const u8,
    options: PatchOptions,
    what: []const []const u8,
) !usize {
    try args.appendSlice(a, command);
    // The blobs of its `index` line whole, which the colours read (`diff_syntax.zig`).
    try args.appendSlice(a, &.{ "--no-ext-diff", "--no-textconv", "--no-color", "--full-index" });
    // A change of white space alone is no change (docs/decisions.md, "Hide Whitespace").
    if (options.hide_whitespace) try args.append(a, "-w");
    try args.append(a, options.lines);
    const at = args.items.len - 1;
    try args.appendSlice(a, what);
    return at;
}

/// Reads the diff the request names: the hunks of its file, each of which says whether it can
/// still grow up and down. A diff of commits without a file has no hunks: it is of several
/// files, which it lists.
///
/// An expanded diff is cut out of the patch of the whole file: the changes,
/// the context around them and the lines the request names. Where that patch is longer than
/// `diff_cap`, an expanded diff and the whole file are the plain diff, with no hunk that grows.
///
/// While the request hides white space, every patch is read with `-w`, the one with a line more
/// of context too; a file that changes nothing but white space has a patch that names no file.
///
/// A diff whose lines hold a bidirectional control says so, and a diff of the working tree the
/// line endings git warns on stderr that it converts.
pub fn diff(work: *Work, request: t.DiffRequest) !t.LoadedDiff {
    try work.inSubject();
    const r = &work.run;
    const lines: PatchOptions = .{
        .lines = if (request.extent == .plain) context else whole_file,
        .hide_whitespace = request.hideWhitespace,
    };
    const of = request.of();
    const file = of.path();

    var args: std.ArrayList([]const u8) = .empty;
    const a = work.arena;
    // A patch of a file that is not tracked ends with exit code 1: it differs from nothing.
    var differs_from_nothing = false;
    const lines_at = switch (of) {
        .working => |working| at: {
            const path = working.path;
            const head = try hasHead(r);
            if (!try tracked(r, head, path)) {
                if (try untrackedOther(work, path)) |other| return other;
                differs_from_nothing = true;
                break :at try patch(a, &args, &.{ "diff", "--no-index" }, lines, &.{ "--", "/dev/null", path });
            }
            // The file as the working tree has it, against the last commit, or against nothing
            // on a branch without one. The plumbing command: `git diff` refreshes the index,
            // and writes it under its lock.
            const base = if (head) "HEAD" else try emptyTree(r);
            break :at try patch(a, &args, &.{ literal, "diff-index", "-p" }, lines, &.{ base, "--", path });
        },
        // The files, and the signature of one commit (docs/decisions.md).
        .commits => |commits| {
            var listed = try filesOf(r, commits.shas);
            if (commits.shas.len == 1) listed.signature = try signing.signatureOf(r, commits.shas[0]);
            return listed;
        },
        .commit => |commits| at: {
            const shas = commits.shas;
            if (shas.len == 0) return r.fail("no commit is named", .{});
            // One commit as the list of its files has it (docs/adr/index.md#0146). Several commits
            // as the history lists them, newest first: from before the oldest to the newest.
            const at = if (shas.len == 1)
                try patch(a, &args, &([_][]const u8{literal} ++ show_one), lines, &.{ "--end-of-options", shas[0] })
            else several: {
                const before = try beforeOldest(r, shas);
                const what = [_][]const u8{ "--end-of-options", before, shas[0] };
                break :several try patch(a, &args, &.{ literal, "diff" }, lines, &what);
            };
            try args.appendSlice(a, &.{ "--", commits.path });
            break :at at;
        },
        .stash => |stash| at: {
            // The stash selected, by its commit
            // (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
            // It is a commit of the working tree on the commit it was made on, and the files it took
            // untracked are in its third parent, a commit of them alone: such a file is new, against
            // nothing.
            const sha = stash.sha;
            const untracked_of_stash = try a.print("{s}^3", .{sha});
            const untracked_file = try a.print("{s}:{s}", .{ untracked_of_stash, stash.path });
            const at = if (try r.succeeds(&.{ "cat-file", "-e", untracked_file }))
                try patch(a, &args, &.{ literal, "diff" }, lines, &.{ try emptyTree(r), untracked_of_stash })
            else
                try patch(a, &args, &.{ literal, "diff" }, lines, &.{ try a.print("{s}^1", .{sha}), sha });
            try args.appendSlice(a, &.{ "--", stash.path });
            break :at at;
        },
    };

    // Where the patch of the whole file is too long to read, the diff is the plain one, and no
    // hunk of it grows.
    var whole_too_long = false;
    const output = r.execLimited(args.items, diff_cap) catch |e| switch (e) {
        error.OutputTooLong => if (request.extent == .plain)
            return .{ .path = file, .content = .tooLong }
        else plain: {
            whole_too_long = true;
            args.items[lines_at] = context;
            break :plain r.execLimited(args.items, diff_cap) catch |plain_e| switch (plain_e) {
                error.OutputTooLong => return .{ .path = file, .content = .tooLong },
                else => |other| return other,
            };
        },
        else => |other| return other,
    };
    // `git diff --no-index` says that the file differs with exit code 1, and that it couldn't
    // read it with exit code 1 too, and words on stderr: words that warn of the line endings it
    // converts are no failure.
    const differs = differs_from_nothing and output.code == 1 and patch_of.onlyLineEndings(output.stderr);
    if (output.code != 0 and !differs) return r.failed(args.items, output);
    // Where Git LFS is missing, git can't run the filter of a file it stores to compare it: it says
    // so, and exits with 0 and no patch.
    if (output.stdout.len == 0 and output.stderr.len != 0) if (work.repository) |tree| if (work.lfsMissing(tree)) {
        // git's words are the cause.
        return switch (r.failed(args.items, output)) {
            error.OutOfMemory => error.OutOfMemory,
            else => error.LfsNotFound,
        };
    };
    const read = try patch_of.parse(a, output.stdout);
    var loaded: t.LoadedDiff = .{
        .path = file,
        .content = if (read.binary) .binary else .text,
        .notUtf8 = read.not_utf8,
        .fileKind = read.kind,
        // git warns of them as it reads a file of the working tree, as GitHub Desktop reads them
        // (docs/decisions.md).
        .lineEndings = if (of == .working) patch_of.lineEndings(output.stderr) else null,
    };
    // The hunks of several files are no diff of one.
    if (file == null or read.files > 1) return loaded;
    // A binary that is an image shows its versions, as GitHub Desktop shows them (docs/decisions.md).
    if (read.binary) return if (images.formatOf(file.?)) |format|
        imageDiff(work, of, format, read) catch |e| switch (e) {
            error.OutputTooLong => .{ .path = file, .content = .tooLong },
            else => |other| return other,
        }
    else
        loaded;
    // A file stored with Git LFS is a pointer in git, whose lines say nothing to read: its sizes are
    // shown in their place.
    if (patch_of.lfsSizes(read.hunks)) |sizes| return .{ .path = file, .content = .lfs, .lfsSizes = sizes };
    // git leaves a file out of the patch where white space alone changed, and where nothing did: a
    // new file, even an empty one, and a change of its mode alone are named. The same patch
    // showing white space tells which.
    loaded.onlyWhitespace = request.hideWhitespace and read.files == 0 and
        try namedShowingWhitespace(r, args.items, lines_at);
    loaded.hunks = read.hunks;
    // A file that is new or deleted is shown whole, and so is the whole file: no hunk grows.
    if (!read.whole and !whole_too_long) switch (request.extent) {
        .plain => {
            // Where the lines of the last hunk can't tell whether the file goes on after it, the
            // same patch with a line more of context can.
            const ends = patch_of.lastEndsFile(read.hunks) orelse
                !try linesAfter(r, args.items, lines_at, read.hunks);
            t.DiffHunk.grow(read.hunks, ends);
        },
        .wholeFile => {},
        .expanded => |expanded| {
            // The patch of the whole file is one hunk.
            var all: std.ArrayList(t.DiffLine) = .empty;
            for (read.hunks) |hunk| try all.appendSlice(a, hunk.lines);
            loaded.hunks = try t.DiffHunk.expanded(a, all.items, expanded.shown);
        },
    };
    loaded.hiddenBidi = t.DiffHunk.hiddenBidi(loaded.hunks);
    // A line that is not UTF-8 has text in place of its bytes, which no colour of its file fits.
    if (loaded.notUtf8 or loaded.hunks.len == 0) return loaded;
    loaded.hunks = try diff_syntax.colour(r, work.x.colouring(), .{
        .path = file.?,
        .old = blobSide(read.old_blob),
        .new = try newSide(work, of, file.?, read.new_blob),
        .context_of_new = request.hideWhitespace,
    }, loaded.hunks);
    return loaded;
}

/// The side of a diff that is the blob `id` its patch names; none where it names none, as of a
/// diff that adds or deletes the file.
fn blobSide(id: ?[]const u8) diff_syntax.Source {
    return if (id) |blob| .{ .blob = blob } else .none;
}

/// The new side of the diff `of` of `path`: of a change, the working tree's file; of any other,
/// the blob `id` its patch names (`blobSide`).
fn newSide(work: *Work, of: t.DiffOf, path: []const u8, id: ?[]const u8) !diff_syntax.Source {
    return switch (of) {
        .working => .{ .tree = try std.fs.path.join(work.arena, &.{ work.repository.?, path }) },
        else => blobSide(id),
    };
}

/// The diff of the image of `format` that `read`, its patch, says is binary: its old version and
/// its new one, the sides `blobSide` and `newSide` name. A version longer than `diff_cap` fails as
/// `OutputTooLong`, and a diff without either side, such as of a file the working tree no longer
/// has, is that of a binary.
fn imageDiff(work: *Work, of: t.DiffOf, format: t.ImageFormat, read: patch_of.Patch) !t.LoadedDiff {
    const r = &work.run;
    const path = of.path().?;
    const old = try images.read(r, format, blobSide(read.old_blob), diff_cap);
    const new = try images.read(r, format, try newSide(work, of, path, read.new_blob), diff_cap);
    if (old == null and new == null) return .{ .path = path, .content = .binary };
    return .{ .path = path, .content = .image, .oldImage = old, .newImage = new };
}

/// The diff of `path`, which git doesn't track, where it is no file `git diff --no-index` reads:
/// a link, which shows its target as git shows a link's, as a line without a line end, whether it
/// names a file or a folder, which `git diff --no-index` would read through; and a folder, which
/// the status names where it holds a repository of its own, and has no diff. Null for any other.
fn untrackedOther(work: *Work, path: []const u8) !?t.LoadedDiff {
    const r = &work.run;
    const on_disk = try std.fs.path.join(work.arena, &.{ work.repository.?, path });
    const cwd = Io.Dir.cwd();
    const stat = try disk.statFile(work.io, on_disk, .{ .follow_symlinks = false }) orelse return null;
    switch (stat.kind) {
        .directory => return r.fail("{s} is a repository of its own, which has no diff", .{path}),
        .sym_link => {
            var buffer: [std.fs.max_path_bytes]u8 = undefined;
            const len = cwd.readLink(work.io, on_disk, &buffer) catch |e| {
                const why = disk.why(e, .read) orelse return e;
                return r.fail("the link {s} can't be read, as {s}", .{ path, why });
            };
            const text = try work.arena.print(
                "diff --git a/{0s} b/{0s}\nnew file mode 120000\n--- /dev/null\n+++ b/{0s}\n" ++
                    "@@ -0,0 +1 @@\n+{1s}\n\\ No newline at end of file\n",
                .{ path, buffer[0..len] },
            );
            const read = try patch_of.parse(work.arena, text);
            return .{
                .path = path,
                .content = .text,
                .notUtf8 = read.not_utf8,
                .fileKind = read.kind,
                .hunks = read.hunks,
                .hiddenBidi = t.DiffHunk.hiddenBidi(read.hunks),
            };
        },
        else => return null,
    }
}

/// Whether the file of the patch `args` asks for, with `hunks`, has a line after the last of
/// them: the same patch with a line more of context, the argument at `lines_at`, reaches further.
/// One too long to read is taken to.
fn linesAfter(r: *git.Run, args: []const []const u8, lines_at: usize, hunks: []const t.DiffHunk) !bool {
    const more = try r.arena.dupe([]const u8, args);
    more[lines_at] = more_context;
    const output = r.execLimited(more, diff_cap) catch |e| switch (e) {
        error.OutputTooLong => return true,
        else => |other| return other,
    };
    if (output.code != 0) return r.failed(more, output);
    return patch_of.linesAfter(hunks, (try patch_of.parse(r.arena, output.stdout)).hunks);
}

/// Whether the patch `args` asks for hiding white space, with `-w` right before its lines of
/// context at `lines_at`, names a file once it shows white space. One too long to read is taken to.
fn namedShowingWhitespace(r: *git.Run, args: []const []const u8, lines_at: usize) !bool {
    Always.at(.whitespace_hidden_right_before_the_context, std.mem.eql(u8, args[lines_at - 1], "-w"));
    const showing = try std.mem.concat(r.arena, []const u8, &.{ args[0 .. lines_at - 1], args[lines_at..] });
    const output = r.execLimited(showing, diff_cap) catch |e| switch (e) {
        error.OutputTooLong => return true,
        else => |other| return other,
    };
    if (output.code != 0) return r.failed(showing, output);
    return (try patch_of.parse(r.arena, output.stdout)).files != 0;
}

/// The diff of the commits `shas` without a file: the files they change, in git's order, with
/// a renamed file as a deleted and a new one. One commit is diffed against its first parent, the
/// first commit of a repository against nothing; several, newest first as the history lists them,
/// from before the oldest to the newest.
fn filesOf(r: *git.Run, shas: []const []const u8) !t.LoadedDiff {
    if (shas.len == 0) return r.fail("no commit is named", .{});
    const a = r.arena;
    const listed = [_][]const u8{ "--no-ext-diff", "--no-color", "--no-renames", "--name-status", "-z" };
    var args: std.ArrayList([]const u8) = .empty;
    if (shas.len == 1) {
        try args.appendSlice(a, &show_one);
        try args.appendSlice(a, &listed);
        try args.appendSlice(a, &.{ "--end-of-options", shas[0], "--" });
    } else {
        try args.append(a, "diff");
        try args.appendSlice(a, &listed);
        try args.appendSlice(a, &.{ "--end-of-options", try beforeOldest(r, shas), shas[0], "--" });
    }
    const listing = r.execLimited(args.items, diff_cap) catch |e| switch (e) {
        error.OutputTooLong => return .{ .content = .tooLong },
        else => |other| return other,
    };
    if (listing.code != 0) return r.failed(args.items, listing);
    var files: std.ArrayList(t.ChangedFile) = .empty;
    var fields = std.mem.splitScalar(u8, listing.stdout, 0);
    while (fields.next()) |status| {
        if (status.len == 0) continue;
        const path = fields.next() orelse break;
        try files.append(a, .{ .path = path, .kind = status_of.kindOfStatus(status[0]) });
    }
    return .{ .files = files.items };
}

/// The command that shows what one commit changes, the list of its files and the patch of one of
/// them: without its message or a signature's check, a merge commit against its first parent and
/// the first commit of a repository against nothing, whatever git's config says.
const show_one = [_][]const u8{ "show", "--format=", "--no-show-signature", "--diff-merges=first-parent", "--root" };

/// What the commits `shas`, newest first, are diffed from: the parent of the oldest, or the empty
/// tree where that is the first commit of the repository.
pub fn beforeOldest(r: *git.Run, shas: []const []const u8) ![]const u8 {
    const parent = try r.arena.print("{s}~1", .{shas[shas.len - 1]});
    return if (try r.commitOf(parent) != null) parent else emptyTree(r);
}

/// Whether the branch has a commit.
pub fn hasHead(r: *git.Run) !bool {
    return try r.commitOf("HEAD") != null;
}

/// Whether the index has the file `path`, or the last commit where `head` says the branch has one
/// (`hasHead`): one `git rm`, `git rm --cached` or the old path of a `git mv` took from the index is
/// a deletion the status names.
pub fn tracked(r: *git.Run, head: bool, path: []const u8) !bool {
    return r.succeeds(if (head)
        &.{ literal, "ls-files", "--error-unmatch", "--with-tree=HEAD", "--", path }
    else
        &.{ literal, "ls-files", "--error-unmatch", "--", path });
}

/// The id of the tree with nothing in it, in the hash of the repository. git knows that tree
/// without its being stored, and hashing it writes nothing.
pub fn emptyTree(r: *git.Run) ![]const u8 {
    return std.mem.trim(u8, try r.out(&.{ "hash-object", "-t", "tree", "/dev/null" }), " \r\n");
}

// ---- history ----

/// A page of the history of the commit `request.from`, whatever HEAD is now, or of the commits of
/// it a search finds: by a text, those that changed a file, with the file's path in each, or those
/// of one author.
pub fn log(work: *Work, request: t.HistoryPage) !t.HistoryResult {
    try work.inSubject();
    const r = &work.run;
    const remote_refs = try r.out(&.{ "for-each-ref", "--count=1", "--format=%(refname)", "refs/remotes" });
    const has_remote_refs = std.mem.trim(u8, remote_refs, " \r\n").len != 0;
    if (request.searches()) {
        const found = try history_of.Search.read(
            r,
            request.from,
            .{ .text = request.search, .file = request.file, .author = request.author },
            has_remote_refs,
            request.offset,
            request.limit,
        );
        return .{ .commits = found.commits, .total = found.total, .paths = found.paths };
    }
    const span: history_of.Span = .{ .offset = request.offset, .limit = request.limit, .order = request.order };
    const history = try history_of.History.read(r, request.from, has_remote_refs, span, null);
    return .{ .commits = history.commits, .total = history.total };
}

/// The newest entries of HEAD's reflog of the subject (`t.reflog_limit`).
pub fn reflog(work: *Work) !t.Reflog {
    try work.inSubject();
    return history_of.Reflog.read(&work.run, t.reflog_limit);
}

/// The commits of HEAD's history that may be related to an issue (`t.IssueCommitsRequest`).
pub fn issueCommits(work: *Work, request: t.IssueCommitsRequest) !t.IssueCommits {
    try work.inSubject();
    return history_of.related(&work.run, request);
}

/// The commits of HEAD's history whose message may name one of the issues the graph of the issues
/// shows (`t.NamingCommitsRequest`).
pub fn namingCommits(work: *Work, request: t.NamingCommitsRequest) !t.NamingCommits {
    try work.inSubject();
    return history_of.naming(&work.run, request);
}

// ---- the index and commits ----

/// Sets the index of the files at `paths`, or of every file, back to what the last
/// commit has: nothing, on a branch without one. The files are named to git in a file
/// (`Work.pathspecFile`).
pub fn resetIndex(work: *Work, paths: ?[]const []const u8) !void {
    try work.inSubject();
    const r = &work.run;
    if (!try hasHead(r)) return untrack(work, paths);
    // Every file is the pathspec `.`; a file is named as it is, not as a pattern.
    const files = paths orelse {
        _ = try r.out(&.{ "reset", "--quiet", "--", "." });
        return;
    };
    _ = try work.outOverPaths(git.paths_file, &.{ literal, "reset", "--quiet" }, files);
}

/// Takes the files at `paths`, or every file, out of the index, and leaves them in the working
/// tree, where git tracks none of them after it. The files are named to git in a file
/// (`Work.pathspecFile`).
fn untrack(work: *Work, paths: ?[]const []const u8) !void {
    const r = &work.run;
    // Every file is the pathspec `.`; a file is named as it is, not as a pattern.
    const files = paths orelse {
        _ = try r.out(&.{ "rm", "-r", "--cached", "--force", "--quiet", "--ignore-unmatch", "--", "." });
        return;
    };
    const args = [_][]const u8{ literal, "rm", "-r", "--cached", "--force", "--quiet", "--ignore-unmatch" };
    _ = try work.outOverPaths(git.paths_file, &args, files);
}

/// The files of `request.paths` over `request.over` bytes in the working tree that Git LFS doesn't
/// store: those to which `git check-attr` gives no `filter` of `lfs`, as GitHub Desktop's
/// `getLargeFilePaths` and `filesNotTrackedByLFS` find them (docs/decisions.md). A file not there,
/// a link and a folder are none of them. Only the files over the size are named to git, as
/// arguments: few are.
pub fn largeFiles(work: *Work, request: t.LargeFilesRequest) !t.Paths {
    try work.inSubject();
    const a = work.arena;
    var over: std.ArrayList([]const u8) = .empty;
    for (request.paths) |path| {
        const on_disk = try std.fs.path.join(a, &.{ work.repository.?, path });
        const stat = try disk.statFile(work.io, on_disk, .{ .follow_symlinks = false }) orelse continue;
        if (stat.kind == .file and stat.size > request.over) try over.append(a, path);
    }
    if (over.items.len == 0) return .{ .paths = &.{} };
    var args: std.ArrayList([]const u8) = .empty;
    try args.appendSlice(a, &.{ "check-attr", "-z", "filter", "--" });
    try args.appendSlice(a, over.items);
    // `<path> NUL filter NUL <value> NUL` for each path asked, once each and in the order asked, as
    // `git check-attr` answers with one attribute: each answer is read with the path asked at its
    // place, and a path past the last answer is one Git LFS doesn't store.
    var fields = std.mem.splitScalar(u8, try work.run.out(args.items), 0);
    var large: std.ArrayList([]const u8) = .empty;
    for (over.items) |path| {
        // Its path and the attribute's name, then its value.
        _ = fields.next();
        _ = fields.next();
        const value = fields.next() orelse "";
        if (!std.mem.eql(u8, value, "lfs")) try large.append(a, path);
    }
    return .{ .paths = large.items };
}

/// Adds the files of `paths` to the index as they are in the working tree, deleted ones too, named
/// to git in a file (`Work.pathspecFile`).
pub fn add(work: *Work, paths: []const []const u8) !void {
    try work.inSubject();
    try addPaths(work, paths, git.paths_file);
}

/// `add` in the working tree the work's commands run in, with the paths in the file `paths_file` of
/// the git folder while git reads them.
pub fn addPaths(work: *Work, paths: []const []const u8, paths_file: []const u8) !void {
    const r = &work.run;
    if (paths.len == 0) {
        _ = try r.out(&.{ literal, "add", "--all", "--" });
        return;
    }
    _ = try work.outOverPaths(paths_file, &.{ literal, "add", "--all" }, paths);
}

/// Applies the patch of picked lines `request` names: to the index, the lines a commit takes,
/// or taken back out of the working tree, the lines a discard throws away
/// (docs/adr/index.md#0113). A file git
/// doesn't track is added to the index as one it is to track first, with no lines, so that its
/// lines are added as those of any file. git applies the whole patch or none of it, and refuses
/// one whose lines are not those of the file any more.
pub fn apply(work: *Work, request: t.Patch) !void {
    try work.inSubject();
    switch (request.action) {
        .stage => try stage(work, request.files, git.patch_file),
        .discard => {
            if (request.files.len == 0) return work.run.fail(no_file, .{});
            const where = try writtenPatch(work, request.files, git.patch_file);
            defer Io.Dir.cwd().deleteFile(work.io, where) catch {};
            _ = try work.run.out(&.{ "apply", "--reverse", "--whitespace=nowarn", "--", where });
        },
    }
}

/// Adds the patch of picked lines `files` to the index the work's commands use, as `apply` stages
/// it, with the paths of `files` and then the patch in the file `patch_file` of the git folder while
/// git reads them: the paths are named to git in a file (`Work.pathspecFile`).
pub fn stage(work: *Work, files: []const t.FilePatch, patch_file: []const u8) !void {
    const r = &work.run;
    if (files.len == 0) return r.fail(no_file, .{});
    const paths = try work.arena.alloc([]const u8, files.len);
    for (files, paths) |file, *path| path.* = file.path;
    _ = try work.outOverPaths(patch_file, &.{ literal, "add", "--intent-to-add" }, paths);
    const where = try writtenPatch(work, files, patch_file);
    defer Io.Dir.cwd().deleteFile(work.io, where) catch {};
    _ = try r.out(&.{ "apply", "--cached", "--whitespace=nowarn", "--", where });
}

/// Why a patch of picked lines fails that names no file.
const no_file = "the patch names no file";

/// The patch of `files`, which are some, written to the file `name` of the git folder, whose path
/// it returns, which the caller deletes.
fn writtenPatch(work: *Work, files: []const t.FilePatch, name: []const u8) ![]const u8 {
    var text: std.Io.Writer.Allocating = .init(work.arena);
    for (files) |file| try writePatch(&text.writer, file);
    return work.writeInGitFolder(name, "the patch", text.written());
}

/// Writes the patch of `file`: its headers, which name it on both sides, and its hunks.
fn writePatch(w: *std.Io.Writer, file: t.FilePatch) !void {
    try w.writeAll("diff --git ");
    try quoted(w, "a/", file.path);
    try w.writeByte(' ');
    try quoted(w, "b/", file.path);
    try w.writeAll("\n--- ");
    try quoted(w, "a/", file.path);
    try w.writeAll("\n+++ ");
    try quoted(w, "b/", file.path);
    try w.writeByte('\n');
    for (file.hunks) |hunk| {
        try w.print("@@ -{d},{d} +{d},{d} @@\n", .{ hunk.oldStart, hunk.oldLines, hunk.newStart, hunk.newLines });
        for (hunk.lines) |line| {
            try w.writeByte(switch (line.kind) {
                .context => ' ',
                .added => '+',
                .removed => '-',
            });
            try w.writeAll(line.text);
            try w.writeByte('\n');
            if (line.noNewline) try w.writeAll("\\ No newline at end of file\n");
        }
    }
}

/// `prefix` and `path` as git reads a quoted name of a patch: in double quotes, with a backslash
/// before a quote and a backslash, and an escape for a control character. Any other byte is
/// itself, so a path is taken as it is.
fn quoted(w: *std.Io.Writer, prefix: []const u8, path: []const u8) !void {
    try w.writeByte('"');
    try w.writeAll(prefix);
    for (path) |c| switch (c) {
        '"', '\\' => {
            try w.writeByte('\\');
            try w.writeByte(c);
        },
        '\n' => try w.writeAll("\\n"),
        '\t' => try w.writeAll("\\t"),
        0...8, 11...31, 127 => try w.print("\\{o:0>3}", .{c}),
        else => try w.writeByte(c),
    };
    try w.writeByte('"');
}

/// Commits the index with the message, or replaces the last commit with it. The message is kept as
/// it is but for the white space around its lines, its lines that start with `#` too, whatever
/// `commit.cleanup` says, as a squash keeps it (`rewrite.zig`).
pub fn commit(work: *Work, request: t.CommitMessage) !void {
    try work.inSubject();
    const a = work.arena;
    var args: std.ArrayList([]const u8) = .empty;
    try args.appendSlice(a, &.{ "commit", "--quiet", "--cleanup=whitespace" });
    // A `fixup!` or a `squash!` has git's summary, of the commit it names; a squash's message of
    // its own follows it, where it has one, else git writes it with no editor.
    if (request.fixup) |of| try args.append(a, try a.print("--{t}={s}", .{ of.how, of.sha }));
    if (request.fixup == null or request.summary.len != 0) {
        try args.appendSlice(a, &.{ "-m", request.summary });
        if (request.description.len != 0) try args.appendSlice(a, &.{ "-m", request.description });
    } else if (request.fixup.?.how == .squash) try args.append(a, "--no-edit");
    if (request.amend) try args.append(a, "--amend");
    if (request.allowEmpty) try args.append(a, "--allow-empty");
    for (request.options) |option| try args.append(a, switch (option) {
        .bypassHooks => "--no-verify",
        .signedOffBy => "--signoff",
    });
    // A trailer for each co-author, which git adds to those the message ends with, else after it,
    // as GitHub Desktop's `git interpret-trailers` does.
    for (request.coAuthors) |who|
        try args.append(a, try a.print("--trailer=Co-Authored-By: {s} <{s}>", .{ who.name, who.email }));
    _ = try work.run.out(args.items);
}

/// Takes back the last commit: its changes are changes of the working tree again.
pub fn resetSoft(work: *Work) !void {
    try work.inSubject();
    _ = try work.run.out(&.{ "reset", "--quiet", "--soft", "HEAD~1" });
}

/// Takes back the first commit of the branch HEAD is on, `sha`, as GitHub Desktop does: the files
/// of it the working tree lacks are put back, the branch's ref is deleted where it still names
/// `sha`, so HEAD is on the branch without a commit, and the index is emptied, so every file is
/// one git doesn't track
/// (docs/adr/0271-the-first-commit-of-a-branch-is-undone-by-deleting-its-ref.md). It refuses
/// while something waits or a file is conflicted, on a detached HEAD, and where HEAD is not
/// `sha` or has a parent.
pub fn undoFirstCommit(work: *Work, sha: []const u8) !void {
    try work.inSubject();
    const r = &work.run;
    if (try what_waits.waiting(r)) |waiting|
        return r.fail("a {t} is in progress", .{waiting.operation()});
    if ((try r.out(&what_waits.unmerged_args)).len != 0) return r.fail("a file is conflicted", .{});
    const branch = try r.headRef() orelse return r.fail("HEAD is on no branch", .{});
    const head = try r.commitOf("HEAD") orelse return r.fail("the branch has no commit", .{});
    if (!std.mem.eql(u8, head, sha))
        return r.fail("HEAD is not the commit {s}", .{sha});
    if (try r.commitOf("HEAD^") != null)
        return r.fail("the commit {s} has a parent", .{sha});

    // The files the commit has that the working tree lacks, deleted in it or in the index too.
    // The plumbing command: `git diff` refreshes the index, and writes it under its lock.
    const a = work.arena;
    const deleted = try r.out(&.{ "diff-index", "--name-only", "-z", "--no-renames", "--diff-filter=D", "HEAD", "--" });
    var lacking: std.ArrayList([]const u8) = .empty;
    var paths = std.mem.tokenizeScalar(u8, deleted, 0);
    while (paths.next()) |path| {
        const on_disk = try std.fs.path.join(a, &.{ work.repository.?, path });
        if (Io.Dir.cwd().statFile(work.io, on_disk, .{ .follow_symlinks = false })) |_| continue else |_| {}
        try lacking.append(a, path);
    }
    if (lacking.items.len != 0)
        _ = try work.outOverPaths(git.paths_file, &.{ literal, "checkout", "HEAD" }, lacking.items);
    _ = try r.out(&.{ "update-ref", "-m", "Reverting first commit", "-d", branch, sha });
    try untrack(work, null);
}

// ---- discarding ----

/// Sets the index and the tracked files back to the last commit, and the submodules to the commits
/// it records: nothing is tracked on a branch without one.
pub fn resetHard(work: *Work) !void {
    try work.inSubject();
    const r = &work.run;
    if (try hasHead(r)) {
        _ = try r.out(&.{ "reset", "--quiet", "--hard", "HEAD", "--" });
        try submodules.reset(r, null);
    } else try untrack(work, null);
}

/// Deletes the files git doesn't track: those at `paths`, or all of them. git clean reads no file
/// of paths, so they are named in as many commands as hold them (`Run.overPaths`), and none of
/// no path. git deletes on past a file it can't, and so do the commands after its own: the clean
/// then fails as the first that failed. git leaves a folder that holds a repository of its own,
/// whose commits may be found nowhere else, and says nothing of it: the clean then fails, naming
/// each such folder of `paths` as `git ls-files` lists it after the clean.
pub fn clean(work: *Work, paths: ?[]const []const u8) !void {
    try work.inSubject();
    const r = &work.run;
    const left = if (paths) |files| left: {
        _ = try r.overPaths(&.{ literal, "clean", "--force", "-d", "--quiet", "--" }, files, 0);
        break :left try r.overPaths(&.{ literal, "ls-files", "-z", "--others", "--exclude-standard", "--" }, files, 0);
    } else left: {
        _ = try r.out(&.{ "clean", "--force", "-d", "--quiet" });
        break :left try r.out(&.{ "ls-files", "-z", "--others", "--exclude-standard" });
    };
    if (left.len == 0) return;
    // What git lists after its clean is the folders it skipped, each as `nested/`.
    var folders: std.ArrayList([]const u8) = .empty;
    var each = std.mem.tokenizeScalar(u8, left, 0);
    while (each.next()) |folder| try folders.append(work.arena, folder);
    const last = folders.items[folders.items.len - 1];
    if (folders.items.len == 1)
        return r.fail("{s} is a repository of its own, which a discard doesn't delete", .{last});
    const rest = try std.mem.join(work.arena, ", ", folders.items[0 .. folders.items.len - 1]);
    return r.fail("{s} and {s} are repositories of their own, which a discard doesn't delete", .{ rest, last });
}

/// The files at `paths` as the last commit has them; a submodule among them checks out the commit
/// it records. git refuses them all where the last commit has one of them not. The files are named
/// to git in a file (`Work.pathspecFile`).
pub fn restoreFiles(work: *Work, paths: []const []const u8) !void {
    try work.inSubject();
    _ = try work.outOverPaths(git.paths_file, &.{ literal, "checkout", "--quiet", "HEAD" }, paths);
    try submodules.reset(&work.run, paths);
}

// ---- files ----

/// Writes the file `request.path` of the working tree.
pub fn writeFile(work: *Work, request: t.FileText) !void {
    try work.inSubject();
    const path = try std.fs.path.join(work.arena, &.{ work.repository.?, request.path });
    try work.write(path, request.path, request.text);
}

/// Adds the lines `request.lines` at the end of the file `request.path` of the working tree.
pub fn appendLines(work: *Work, request: t.FileLines) !void {
    try work.inSubject();
    const path = try std.fs.path.join(work.arena, &.{ work.repository.?, request.path });
    const old = Io.Dir.cwd().readFileAlloc(work.io, path, work.arena, disk.read_limit) catch |e| switch (e) {
        error.FileNotFound => "",
        else => {
            const why = disk.why(e, .read) orelse return e;
            return work.run.fail("{s} can't be read, as {s}", .{ request.path, why });
        },
    };
    var text: std.ArrayList(u8) = .empty;
    try text.appendSlice(work.arena, old);
    if (old.len != 0 and old[old.len - 1] != '\n') try text.append(work.arena, '\n');
    for (request.lines) |line| try text.print(work.arena, "{s}\n", .{line});
    try work.write(path, request.path, text.items);
}
