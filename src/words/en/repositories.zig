//! The words of the repositories, their worktrees and their branches in English, as the lists, the
//! sidebar and the Branch menu name them, and of a repository that can't be found
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// The title of the view of a window whose repository can't be found, as GitHub Desktop words it,
/// and where it was.
missing_title: []const u8,
last_seen_at: []const u8,
/// A repository git refuses as another user's, as GitHub Desktop words it: the title of the view of
/// a window that can't open it, why, which the dialog that adds one and an error say too, and what
/// trusting it does.
other_owner_title: []const u8,
other_owner: []const u8,
trust_to_continue: []const u8,
/// Locate… of a repository that can't be found: the title of the open panel its folder is picked
/// in, and why a folder picked is refused, as it holds a repository the list holds.
locate_title: []const u8,
listed_already: []const u8,

/// The item of the Branch menu that merges the default branch into the current one.
update_from: []const u8,
/// Branch › Check Out, which names the branch the history shows, or none
/// (docs/adr/index.md#0215).
check_out_named: []const u8,
check_out_branch: []const u8,

/// The alternate of a repository's row of the list, which opens it in a window of its own.
in_new_window: []const u8,
/// The mark of a row of a branch another worktree has checked out, by the worktree's name.
in_worktree: []const u8,
/// The mark of a row of a remote's branch that a local branch tracks, by the local branch's name.
tracked_by: []const u8,
/// What a worktree has checked out without a branch: the commit, by its short sha, or nothing known.
detached_at: []const u8,
detached: []const u8,

pub const en: @This() = .{
    .missing_title = "Can't find \u{201c}{[name]s}\u{201d}",
    .last_seen_at = "It was last seen at {[path]s}.",
    .other_owner_title = "{[name]s} is potentially unsafe",
    .other_owner = "The Git repository at {[path]s} appears to be owned by another user on your " ++
        "computer. Adding untrusted repositories may automatically run files in the repository.",
    .trust_to_continue = "If you trust the owner of the folder, you can add an exception for it to continue.",
    .locate_title = "Locate \u{201c}{[name]s}\u{201d}",
    .listed_already = "The folder holds \u{201c}{[name]s}\u{201d}, which GitDesk lists already.",

    .update_from = "Update from {[branch]s}",
    .check_out_named = "Check Out {[branch]s}",
    .check_out_branch = "Check Out Branch",

    .in_new_window = "{[repository]s} in New Window",
    .in_worktree = "In {[worktree]s}",
    .tracked_by = "Tracked by {[branch]s}",
    .detached_at = "Detached at {[sha]s}",
    .detached = "Detached",
};
