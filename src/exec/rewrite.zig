//! The executors that write commits of the current branch again: moving
//! commits to another place in its history, squashing commits into one,
//! giving a commit another message, and folding `fixup!` and `squash!`
//! commits into the commits they name.
//! Each is an interactive rebase whose steps GitDesk writes
//! (docs/adr/index.md#0090):
//! git hands the list of steps to its sequence editor, which is a shell
//! function that copies the steps over it from a file of the git folder,
//! which a variable of the command's environment names: the file holds a
//! list of any length, which a variable of the environment does not, and it
//! goes once git has run. A step that stops at a conflict leaves the rebase
//! waiting, as `Git.Rebase` does, for `Git.Continue` or `Git.Abort`. Changes
//! of the working tree make git refuse, and nothing changes; so does a merge
//! among the commits that would be written again.

const std = @import("std");
const shared = @import("shared.zig");
const Work = @import("work.zig").Work;
const waiting = @import("waiting.zig");
const t = shared.t;

/// The file of the git folder the steps of the rebase are written to, and the variable of the
/// environment that holds its path. The calls of a repository that change it run one at a time,
/// so one name serves them all.
const steps_file = @import("git.zig").steps_file;

/// The sequence editor, with git's file of the steps after it, which copies the steps over it.
const sequence_editor = "f() { cat \"$" ++ steps_file ++ "\" > \"$1\"; }; f";

/// The variable of the environment that holds the message of a squash.
const message_variable = "GITDESK_SQUASH_MESSAGE";

/// The editor of a commit's message, with the file of the message after it: the squash's message
/// is written over git's, as GitHub Desktop writes its file over it.
const message_editor = overwriting(message_variable);

/// An editor git runs with a shell, with the file to edit after it, that writes the variable
/// `variable` of the environment over that file.
fn overwriting(comptime variable: []const u8) []const u8 {
    return "f() { printf '%s' \"$" ++ variable ++ "\" > \"$1\"; }; f";
}

/// Moves the commits `request.shas` to right before the commit
/// `request.before` in the history of the current branch, so that it is the
/// child of the newest of them, or to its newest end without one. The
/// commits that move keep the order they have in the history; every other
/// commit keeps its place. The rebase starts at the parent of the oldest
/// commit named, and at the first commit where that one has none.
pub fn reorder(work: *Work, request: t.CommitsBefore) !void {
    try work.inSubject();
    const r = &work.run;
    if (request.shas.len == 0) return r.fail("no commit to move is named", .{});
    if (request.before) |before| for (request.shas) |sha| {
        if (sameCommit(sha, before)) return r.fail("{s} is not moved next to itself", .{sha});
    };
    const named = try work.arena.alloc([]const u8, request.shas.len + @intFromBool(request.before != null));
    @memcpy(named[0..request.shas.len], request.shas);
    if (request.before) |before| named[named.len - 1] = before;
    var plan = try planOf(work, named);
    const history = plan.history;
    const moves = plan.marked;
    for (request.shas) |sha| moves[try indexOf(work, history, sha)] = true;
    const before_at: ?usize = if (request.before) |before| try indexOf(work, history, before) else null;

    const w = &plan.steps.writer;
    for (history, moves, 0..) |sha, moving, i| {
        if (moving) continue;
        if (before_at == i) try moved(w, history, moves, "pick");
        try w.print("pick {s}\n", .{sha});
    }
    if (request.before == null) try moved(w, history, moves, "pick");
    try plan.rebase(.none);
}

/// Squashes the commits `request.shas` into the commit `request.onto`: it
/// keeps its place in the history of the current branch and takes their
/// changes, and has the message of the request, kept as it is written but
/// for white space at the ends of its lines and blank lines around it, as a
/// commit's. Every other commit keeps its place.
pub fn squash(work: *Work, request: t.SquashRequest) !void {
    try work.inSubject();
    const r = &work.run;
    const message = try messageOf(work, request.summary, request.description) orelse
        return r.fail("the squash has no summary", .{});
    const named = try work.arena.alloc([]const u8, request.shas.len + 1);
    @memcpy(named[0..request.shas.len], request.shas);
    named[named.len - 1] = request.onto;
    var plan = try planOf(work, named);
    const history = plan.history;
    const target = try indexOf(work, history, request.onto);
    const squashed = plan.marked;
    for (request.shas) |sha| {
        if (sameCommit(sha, request.onto)) continue;
        squashed[try indexOf(work, history, sha)] = true;
    }
    if (std.mem.findScalar(bool, squashed, true) == null) {
        return r.fail("no commit to squash into {s} is named", .{request.onto});
    }

    const w = &plan.steps.writer;
    for (history, squashed, 0..) |sha, gone, i| {
        if (gone) continue;
        try w.print("pick {s}\n", .{sha});
        if (i == target) try moved(w, history, squashed, "squash");
    }
    try plan.rebase(.{ .written = message });
}

/// Folds each commit of a fold of the request into the commit the fold is onto, as git's
/// `--autosquash` orders them: they follow it, oldest first, as `fixup` and `squash` steps, and
/// every other commit keeps its place. A fixup leaves the message as it is; a squash adds its own
/// message to it, git's summary that names the commit left out, as git writes it with no editor.
pub fn autosquash(work: *Work, request: t.AutosquashRequest) !void {
    try work.inSubject();
    const r = &work.run;
    var named: std.ArrayList([]const u8) = .empty;
    var squashes = false;
    for (request.folds) |fold| {
        try named.append(work.arena, fold.onto);
        for (fold.commits) |folded| {
            if (sameCommit(folded.sha, fold.onto)) return r.fail("{s} is not folded into itself", .{fold.onto});
            try named.append(work.arena, folded.sha);
            squashes = squashes or folded.how == .squash;
        }
    }
    if (named.items.len == request.folds.len) return r.fail("no commit to fold in is named", .{});
    var plan = try planOf(work, named.items);
    const history = plan.history;
    const folded = plan.marked;
    for (request.folds) |fold| {
        const onto = try indexOf(work, history, fold.onto);
        for (fold.commits) |commit| {
            const at = try indexOf(work, history, commit.sha);
            if (at < onto) return r.fail("{s} is older than {s}, which it is folded into", .{ commit.sha, fold.onto });
            folded[at] = true;
        }
    }
    const w = &plan.steps.writer;
    for (history, folded) |sha, gone| {
        if (gone) continue;
        try w.print("pick {s}\n", .{sha});
        for (request.folds) |fold| if (sameCommit(sha, fold.onto)) for (fold.commits) |commit| {
            try w.print("{t} {s}\n", .{ commit.how, commit.sha });
        };
    }
    try plan.rebase(if (squashes) .gits else .none);
}

/// Gives the commit `request.sha` of the current branch the message of the request, kept as a
/// squash's is. HEAD's message is amended alone, as Amend Commit… amends it: the changes of the
/// index and the working tree stay where they are. An older commit is reworded by a rebase from
/// its parent, which writes the commits after it again and refuses over changes, as a reorder
/// does; a hook that refuses the message leaves it waiting at that commit, as a squash's.
pub fn reword(work: *Work, request: t.MessageEdit) !void {
    try work.inSubject();
    const r = &work.run;
    const message = try messageOf(work, request.summary, request.description) orelse
        return r.fail("the message has no summary", .{});
    const head = try r.commitOf("HEAD") orelse return r.fail("the branch has no commit", .{});
    if (request.sha.len >= 4 and std.mem.startsWith(u8, head, request.sha)) {
        // git amends beside a revert that waits and refuses beside a merge or a pick; GitDesk
        // amends beside none, as it rewords no older commit beside one.
        if (try waiting.waiting(r)) |what| {
            return r.fail("{t} waits: the last commit is not amended beside it", .{what.operation()});
        }
        // `--only` with no path amends the commit without what the index holds; an empty commit
        // stays one.
        _ = try r.out(&.{
            "-c",        "commit.cleanup=whitespace", "commit", "--amend", "--only", "--allow-empty", "--quiet",
            "--message", message,
        });
        return;
    }
    var plan = try planOf(work, &.{request.sha});
    const target = try indexOf(work, plan.history, request.sha);
    const w = &plan.steps.writer;
    for (plan.history, 0..) |sha, i| try w.print("{s} {s}\n", .{ if (i == target) "reword" else "pick", sha });
    try plan.rebase(.{ .written = message });
}

/// The message of a commit of `summary` and `description`, kept as they are written but for white
/// space around each and blank lines around them; null for a blank summary.
fn messageOf(work: *Work, summary: []const u8, description: []const u8) !?[]const u8 {
    const subject = std.mem.trim(u8, summary, " \t\r\n");
    if (subject.len == 0) return null;
    const body = std.mem.trim(u8, description, " \t\r\n");
    if (body.len == 0) return subject;
    return try work.arena.print("{s}\n\n{s}", .{ subject, body });
}

/// Writes a step `command` for each commit of `history` that `marked` says.
fn moved(w: *std.Io.Writer, history: []const []const u8, marked: []const bool, command: []const u8) !void {
    for (history, marked) |sha, is| if (is) try w.print("{s} {s}\n", .{ command, sha });
}

/// The messages of the commits the squash and reword steps of a rebase make: none are made, the
/// one message `written`, or git's own, which it writes with no editor.
const Messages = union(enum) {
    none,
    written: []const u8,
    gits,
};

/// A rebase of the current branch from the parent of the oldest of the commits it names, with the
/// list of its steps as they are written (`planOf`).
const Plan = struct {
    work: *Work,
    /// The parent of the oldest commit named; null where that is the first commit.
    base: ?[]const u8,
    /// The commits after `base` up to HEAD, oldest first, by their full shas (`historyAfter`).
    history: []const []const u8,
    /// A mark of each commit of `history`, none set: those the rebase moves, squashes or folds.
    marked: []bool,
    /// The list of the steps.
    steps: std.Io.Writer.Allocating,

    /// Rebases from after `base`, or from the first commit, with the steps written, and `messages`
    /// as the messages of the commits its squash and reword steps make.
    fn rebase(plan: *Plan, messages: Messages) !void {
        return rebaseWith(plan.work, &.{plan.base orelse "--root"}, plan.steps.written(), messages);
    }
};

/// The rebase from the parent of the oldest of the commits `named`, with no step written yet. It
/// fails where they have no history in common, or one of the commits after it is a merge.
fn planOf(work: *Work, named: []const []const u8) !Plan {
    const base = try parentOf(work, try oldestOf(work, named));
    const history = try historyAfter(work, base);
    const marked = try work.arena.alloc(bool, history.len);
    @memset(marked, false);
    return .{ .work = work, .base = base, .history = history, .marked = marked, .steps = .init(work.arena) };
}

/// Rebases with `steps` as its list of steps, and `target` what `git rebase` is given after its
/// options: the base, or `--onto` with its commit, its upstream and the branch it checks out.
pub fn rebaseOf(work: *Work, target: []const []const u8, steps: []const u8) !void {
    return rebaseWith(work, target, steps, .none);
}

fn rebaseWith(work: *Work, target: []const []const u8, steps: []const u8, messages: Messages) !void {
    const r = &work.run;
    const confined = r.env orelse return r.fail("no repository is open", .{});
    const steps_path = try work.writeInGitFolder(steps_file, "the steps of the rebase", steps);
    defer std.Io.Dir.cwd().deleteFile(work.io, steps_path) catch {};
    var env = try confined.clone(work.arena);
    try env.put("GIT_SEQUENCE_EDITOR", sequence_editor);
    try env.put(steps_file, steps_path);
    switch (messages) {
        .none => {},
        .written => |text| {
            try env.put("GIT_EDITOR", message_editor);
            try env.put(message_variable, text);
        },
        // git starts no editor named `:`, and takes the message it wrote.
        .gits => try env.put("GIT_EDITOR", ":"),
    }
    r.env = &env;
    defer r.env = confined;
    // A message written in the editor loses its lines that start with `#` to git's clean-up of
    // comments; the squash's is kept as a commit's from the changes is, given with `-m`. git's own
    // loses its comments, the summary of a `squash!` among them, whatever the user's config says.
    const cleanup: []const []const u8 = switch (messages) {
        .none => &.{},
        .written => &.{ "-c", "commit.cleanup=whitespace" },
        .gits => &.{ "-c", "commit.cleanup=strip" },
    };
    // The user's `rebase.autoStash` would take changes of the working tree along; they make it refuse.
    const rebasing: []const []const u8 = &.{ "rebase", "--interactive", "--no-autostash" };
    _ = try r.out(try std.mem.concat(work.arena, []const u8, &.{ cleanup, rebasing, target }));
}

/// Whether `a` and `b` name the same commit: one is the other, or begins it.
fn sameCommit(a: []const u8, b: []const u8) bool {
    return std.mem.startsWith(u8, a, b) or std.mem.startsWith(u8, b, a);
}

/// Where the commit `sha` is in `history`; it fails unless it is there.
fn indexOf(work: *Work, history: []const []const u8, sha: []const u8) !usize {
    if (sha.len >= 4) for (history, 0..) |full, i| {
        if (std.mem.startsWith(u8, full, sha)) return i;
    };
    return work.run.fail("{s} is not a commit of the current branch that can be written again", .{sha});
}

/// The oldest of the commits `named`, by its full sha: the one the others
/// descend from. Commits of different lines of history have none.
fn oldestOf(work: *Work, named: []const []const u8) ![]const u8 {
    return try work.run.mergeBase(named) orelse work.run.fail("the commits named have no history in common", .{});
}

/// The parent of the commit `sha`, by its full sha; null for a first commit.
fn parentOf(work: *Work, sha: []const u8) !?[]const u8 {
    return work.run.commitOf(try work.arena.print("{s}^", .{sha}));
}

/// The commits after `base` up to HEAD, or all of them up to HEAD, oldest
/// first, by their full shas. It fails if one of them is a merge, which a
/// rebase would leave out.
fn historyAfter(work: *Work, base: ?[]const u8) ![]const []const u8 {
    const r = &work.run;
    const range = if (base) |from| try work.arena.print("{s}..HEAD", .{from}) else "HEAD";
    const text = try r.out(&.{ "rev-list", "--reverse", "--parents", range, "--" });
    var commits: std.ArrayList([]const u8) = .empty;
    var lines = std.mem.tokenizeAny(u8, text, "\r\n");
    while (lines.next()) |line| {
        var fields = std.mem.tokenizeScalar(u8, line, ' ');
        const sha = fields.next() orelse continue;
        _ = fields.next();
        if (fields.next() != null) return r.fail("the commit {s} is a merge, and is not written again", .{sha});
        try commits.append(work.arena, sha);
    }
    return commits.items;
}

test "commits of a history are named by their full sha or the start of it" {
    try std.testing.expect(sameCommit("0123456789abcdef", "0123456"));
    try std.testing.expect(sameCommit("0123456", "0123456789abcdef"));
    try std.testing.expect(!sameCommit("0123456789abcdef", "0123457"));
}
