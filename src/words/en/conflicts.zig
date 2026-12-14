//! The words of what waits in English: the banner of an operation that stopped, and the conflicts
//! dialog with its rows (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;

/// What the banner of an operation says: what is left to do, with the number of conflicted files,
/// and what waits for it, `operation`; with nothing that waits, what is left.
resolve_to_continue: Plural,
all_resolved_continue: []const u8,
conflicted_left: Plural,
no_conflicted_left: []const u8,
/// The banner of a rebase stopped at an `edit` step (docs/adr/index.md#0168,
/// docs/adr/index.md#0185).
edit_stop: []const u8,

/// The banner of a `git am` or a rebase that applies patches, stopped at a patch that is not
/// applied, named by its subject where it is known: for a rebase, the commit picked
/// (docs/adr/index.md#0177, docs/adr/index.md#0181).
patch_not_applied: []const u8,
current_patch_not_applied: []const u8,
commit_not_applied: []const u8,
current_commit_not_applied: []const u8,

/// The conflicts dialog at a patch not applied: its title, what it says of the patch, by its
/// subject in quotation marks or as the current one, and its button that skips it.
commit_not_applied_title: []const u8,
patch_not_applied_title: []const u8,
skip_commit: []const u8,
skip_patch: []const u8,
the_current_commit: []const u8,
the_current_patch: []const u8,
not_applied_summary: []const u8,

/// What the conflicts dialog says over its rows: how many files are conflicted, or that all are
/// resolved; and under them while a file is conflicted.
conflicted_files: Plural,
all_conflicted_resolved: []const u8,
resolve_elsewhere: []const u8,

/// The conflicts dialog's title, GitHub Desktop's "Resolve conflicts before Merge"
/// (docs/decisions.md), and its buttons, by the operation that waits, `operation`.
resolve_conflicts: []const u8,
resolve_conflicts_before: []const u8,
continue_operation: []const u8,
abort_operation: []const u8,

/// How the conflicts dialog names the sides of an operation: by a branch where GitHub Desktop
/// names one, and by GitDesk's words where git keeps none
/// (docs/adr/0246-the-sides-of-a-conflict-are-named-as-github-desktop-names-them.md).
the_detached_head: []const u8,
the_merged_branch: []const u8,
the_commit_applied: []const u8,
the_base: []const u8,
the_picked_commit: []const u8,
the_revert: []const u8,
the_patch: []const u8,
the_incoming_changes: []const u8,
/// A side in what a conflict is: what is on a branch, in a commit, or done by a revert.
on_side: []const u8,
in_side: []const u8,
by_side: []const u8,

/// What each side did to a conflicted file, the side of HEAD, `head`, first: "Modified on main,
/// deleted on the merged branch", "Added on main and on the merged branch".
conflict_modified_modified: []const u8,
conflict_modified_added: []const u8,
conflict_modified_deleted: []const u8,
conflict_added_modified: []const u8,
conflict_added_added: []const u8,
conflict_added_deleted: []const u8,
conflict_deleted_modified: []const u8,
conflict_deleted_added: []const u8,
conflict_deleted_deleted: []const u8,

/// How many conflicts the markers of a conflicted file mark, in GitHub Desktop's words
/// (docs/decisions.md).
marked_conflicts: Plural,

/// The choices of a row: the side that did a change to the file, and the file both deleted.
use_modified_from: []const u8,
use_added_from: []const u8,
delete_as_side_did: []const u8,
delete_the_file: []const u8,

/// What a file resolved by hand is, its markers all gone, in GitHub Desktop's words, and one git
/// holds resolved.
no_conflicts_remaining: []const u8,
resolved: []const u8,

pub const en: @This() = .{
    .resolve_to_continue = .{
        .one = "Resolve {[count]d} conflicted file to continue {[operation]s}",
        .other = "Resolve {[count]d} conflicted files to continue {[operation]s}",
    },
    .all_resolved_continue = "All conflicts are resolved: continue {[operation]s}",
    .conflicted_left = .{ .one = "{[count]d} conflicted file left", .other = "{[count]d} conflicted files left" },
    .no_conflicted_left = "No conflicted files are left",
    .edit_stop = "The rebase stopped so that you can change a commit. " ++
        "Commit or discard your changes to tracked files, then continue.",

    .patch_not_applied = "The patch \u{201c}{[subject]s}\u{201d} is not applied: skip it, or abort applying patches",
    .current_patch_not_applied = "The current patch is not applied: skip it, or abort applying patches",
    .commit_not_applied = "The commit \u{201c}{[subject]s}\u{201d} is not applied: skip it, or abort the rebase",
    .current_commit_not_applied = "The current commit is not applied: skip it, or abort the rebase",

    .commit_not_applied_title = "Commit Not Applied",
    .patch_not_applied_title = "Patch Not Applied",
    .skip_commit = "Skip Commit",
    .skip_patch = "Skip Patch",
    .the_current_commit = "the current commit",
    .the_current_patch = "the current patch",
    .not_applied_summary = "None of the changes of {[patch]s} are in {[branch]s}: they don't apply to its files, " ++
        "or each conflict was resolved to {[branch]s}'s side.",

    .conflicted_files = .{ .one = "{[count]d} conflicted file", .other = "{[count]d} conflicted files" },
    .all_conflicted_resolved = "All conflicted files have been resolved",
    .resolve_elsewhere = "Resolve the files with your tool of choice, or close this dialog to resolve them later.",

    .resolve_conflicts = "Resolve conflicts",
    .resolve_conflicts_before = "Resolve conflicts before {[operation]s}",
    .continue_operation = "Continue {[operation]s}",
    .abort_operation = "Abort {[operation]s}",

    .the_detached_head = "the detached HEAD",
    .the_merged_branch = "the merged branch",
    .the_commit_applied = "the commit applied",
    .the_base = "the base",
    .the_picked_commit = "the picked commit",
    .the_revert = "the revert",
    .the_patch = "the patch",
    .the_incoming_changes = "the incoming changes",
    .on_side = "on {[side]s}",
    .in_side = "in {[side]s}",
    .by_side = "by {[side]s}",

    .conflict_modified_modified = "Modified {[head]s} and {[incoming]s}",
    .conflict_modified_added = "Modified {[head]s}, added {[incoming]s}",
    .conflict_modified_deleted = "Modified {[head]s}, deleted {[incoming]s}",
    .conflict_added_modified = "Added {[head]s}, modified {[incoming]s}",
    .conflict_added_added = "Added {[head]s} and {[incoming]s}",
    .conflict_added_deleted = "Added {[head]s}, deleted {[incoming]s}",
    .conflict_deleted_modified = "Deleted {[head]s}, modified {[incoming]s}",
    .conflict_deleted_added = "Deleted {[head]s}, added {[incoming]s}",
    .conflict_deleted_deleted = "Deleted {[head]s} and {[incoming]s}",

    .marked_conflicts = .{ .one = "{[count]d} conflict", .other = "{[count]d} conflicts" },

    .use_modified_from = "Use the modified file from {[side]s}",
    .use_added_from = "Use the added file from {[side]s}",
    .delete_as_side_did = "Delete the file, as {[side]s} did",
    .delete_the_file = "Delete the file",

    .no_conflicts_remaining = "No conflicts remaining",
    .resolved = "Resolved",
};
