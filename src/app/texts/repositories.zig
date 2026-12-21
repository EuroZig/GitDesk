//! The words of the repositories, their worktrees and their branches as the
//! lists, the sidebar and the Branch menu name them, and of a repository that
//! can't be found. Their words in each language are in `src/words/en/repositories.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const must = @import("uim").must;
const t = @import("../../app.zig").t;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const Language = t.Language;
const shortSha = @import("words.zig").shortSha;
const sentences = @import("words.zig").sentences;

/// The title of the view of a window whose repository, `name`, can't be found, as GitHub Desktop
/// words it.
pub fn missingTitle(a: Allocator, language: Language, name: []const u8) []const u8 {
    return say(a, language, .missing_title, .{ .name = name });
}

/// Where the repository that can't be found was, `path`.
pub fn lastSeenAt(a: Allocator, language: Language, path: []const u8) []const u8 {
    return say(a, language, .last_seen_at, .{ .path = path });
}

/// The title of the view of a window whose repository, `name`, git refuses as another user's, as
/// GitHub Desktop words it.
pub fn otherOwnerTitle(a: Allocator, language: Language, name: []const u8) []const u8 {
    return say(a, language, .other_owner_title, .{ .name = name });
}

/// Why git refuses the repository at `folder`, as git names it: another user owns it.
pub fn otherOwner(a: Allocator, language: Language, folder: []const u8) []const u8 {
    return say(a, language, .other_owner, .{ .path = folder });
}

/// What trusting a repository git refuses as another user's does.
pub fn trustToContinue(language: Language) []const u8 {
    return plain(language, .trust_to_continue);
}

/// Why an add of the folder `folder` that git refuses as another user's stopped, and what trusting
/// it does: what the dialog that adds a repository says under its field.
pub fn addsOtherOwners(a: Allocator, language: Language, folder: []const u8) []const u8 {
    return sentences(a, language, otherOwner(a, language, folder), trustToContinue(language));
}

/// The title of the open panel the folder of the repository `name`, which can't be found, is
/// located in.
pub fn locateTitle(a: Allocator, language: Language, name: []const u8) []const u8 {
    return say(a, language, .locate_title, .{ .name = name });
}

/// Why a folder located is refused: it holds the repository `name`, which the list holds.
pub fn listedAlready(a: Allocator, language: Language, name: []const u8) []const u8 {
    return say(a, language, .listed_already, .{ .name = name });
}

/// The item of the Branch menu that merges the default branch `branch` into the current one.
pub fn updateFrom(a: Allocator, language: Language, branch: []const u8) []const u8 {
    return say(a, language, .update_from, .{ .branch = branch });
}

/// Branch › Check Out, which names the branch the history shows: "Check Out feature/login", or
/// "Check Out Branch" for none
/// (docs/adr/index.md#0215).
pub fn checkOut(a: Allocator, language: Language, branch: ?[]const u8) []const u8 {
    return say(a, language, .check_out_named, .{ .branch = branch orelse return plain(language, .check_out_branch) });
}

/// The alternate of a repository's row of the list, which opens it in a window of its own, by the
/// repository's name.
pub fn inNewWindow(a: Allocator, language: Language, repository: []const u8) []const u8 {
    return say(a, language, .in_new_window, .{ .repository = repository });
}

/// The mark of a row of a branch another worktree has checked out, by the worktree's name.
pub fn inWorktree(a: Allocator, language: Language, worktree: []const u8) []const u8 {
    return say(a, language, .in_worktree, .{ .worktree = worktree });
}

/// The mark of a row of a remote's branch that a local branch tracks, by the local branch's name.
pub fn trackedBy(a: Allocator, language: Language, branch: []const u8) []const u8 {
    return say(a, language, .tracked_by, .{ .branch = branch });
}

/// What a worktree has checked out: its branch, or the commit `head` without one, by the first
/// characters of its sha: "Detached at 4e99f16".
pub fn checkedOut(a: Allocator, language: Language, branch: ?[]const u8, head: ?[]const u8) []const u8 {
    if (branch) |name| return name;
    const sha = head orelse return plain(language, .detached);
    return say(a, language, .detached_at, .{ .sha = shortSha(sha) });
}

/// The count beside the title of a row of the sidebar: "12"; null for 0.
pub fn areaBadge(a: Allocator, count: usize) ?[]const u8 {
    if (count == 0) return null;
    return must(a.print("{d}", .{count}));
}
