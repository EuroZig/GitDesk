//! The words of the changes view and of the commit in English: the commit button, the labels over
//! the files, the counts and the filter, the diff of an image, the options of the next commit, and
//! the gutter's menu (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;
const machine = @import("machine.zig").en;

/// The title of the commit button: amending the last commit, committing on no branch, as GitHub
/// Desktop's says, committing nothing included yet to a branch, and committing the files included.
amend_last_commit: []const u8,
commit_alone: []const u8,
commit_to: []const u8,
commit_files: Plural,

/// Which branch the changes are on: while a rebase waits, the branch it rebases, as GitHub
/// Desktop's toolbar names it; the branch; on no branch, the commit HEAD is at, or none.
rebasing_branch: []const u8,
branch_label: []const u8,
on_commit: []const u8,
detached_head: []const u8,

/// The commit just made, and what amend mode amends, by its summary or not.
committed: []const u8,
amending_commit: []const u8,
amending_last_commit: []const u8,

/// The items of a changed file's menu that ignore every file of its extension, and that untrack it,
/// or track or untrack every file of its extension, with Git LFS; the item that tracks it is the
/// machine's `track_with_git_lfs`.
ignore_extension: []const u8,
/// The items of a changed file's menu, and of the menu bar, that act on the files selected where
/// they are several, in GitHub Desktop's words of `getDefaultContextMenu`; of one, the machine's
/// words of the items (`discard_changes`, `ignore_file`, `copy_path`, `copy_relative_path`).
discard_selected_changes: Plural,
ignore_selected_files: Plural,
copy_paths: []const u8,
copy_relative_paths: []const u8,
untrack_lfs_file: []const u8,
track_lfs_extension: []const u8,
untrack_lfs_extension: []const u8,

/// The item of the gutter's menu that discards changed lines, and those that discard a run of them
/// of a kind, in GitHub Desktop's words of `getDiscardLabel` in `side-by-side-diff.tsx`.
discard_lines: Plural,
discard_added_lines: Plural,
discard_removed_lines: Plural,
discard_modified_lines: Plural,

/// How many files changed, of them how many the changes view lists, and why it lists none.
changed_files: Plural,
shown_files: Plural,
filter_hides_all: Plural,
/// An option of the filter with how many changed files it holds for: "New files (3)".
filter_option: []const u8,
/// How many changed files are selected together, in place of a diff, in GitHub Desktop's words of
/// `MultipleSelection`.
files_selected: Plural,

/// The diff of an image, in GitHub Desktop's words of its 2-up: the titles of its old and its new
/// version, the size under each, with the width and the height where the image's header gives
/// them, and the change of the size under both, with its share of the old size where the old has
/// bytes.
image_deleted: []const u8,
image_added: []const u8,
image_size: []const u8,
image_measures: []const u8,
image_same_size: []const u8,
image_size_change: []const u8,
image_size_share: []const u8,

/// What a diff warns of over its rows, in GitHub Desktop's words of `DiffContentsWarning`: a line
/// that holds a bidirectional control of Unicode, and the line endings of the file, `from`, that
/// git converts to `to`, each named as git names it.
diff_hidden_bidi: []const u8,
diff_line_endings: []const u8,

/// The options of the next commit as their menu offers them, and how many are on.
bypass_hooks: []const u8,
signed_off_by: []const u8,
allow_empty: []const u8,
options_on: Plural,

pub const en: @This() = .{
    .amend_last_commit = "Amend last commit",
    .commit_alone = "Commit",
    .commit_to = "Commit to {[branch]s}",
    .commit_files = .{
        .one = "Commit {[count]d} file to {[branch]s}",
        .other = "Commit {[count]d} files to {[branch]s}",
    },

    .rebasing_branch = "Rebasing {[branch]s}",
    .branch_label = "Branch: {[branch]s}",
    .on_commit = "On {[sha]s}",
    .detached_head = "Detached HEAD",

    .committed = "Committed: {[summary]s}",
    .amending_commit = "Amending: {[summary]s}",
    .amending_last_commit = "Amending the last commit",

    .ignore_extension = "Ignore All *{[extension]s} Files (Add to .gitignore)",
    .discard_selected_changes = .{
        .one = machine.discard_changes,
        .other = "Discard {[count]d} Selected Changes\u{2026}",
    },
    .ignore_selected_files = .{
        .one = machine.ignore_file,
        .other = "Ignore {[count]d} Selected Files (Add to .gitignore)",
    },
    .copy_paths = "Copy Paths",
    .copy_relative_paths = "Copy Relative Paths",
    .untrack_lfs_file = "Untrack from Git LFS",
    .track_lfs_extension = "Track All *{[extension]s} Files with Git LFS",
    .untrack_lfs_extension = "Untrack All *{[extension]s} Files from Git LFS",

    .discard_lines = .{ .one = "Discard Line\u{2026}", .other = "Discard {[count]d} Lines\u{2026}" },
    .discard_added_lines = .{ .one = "Discard Added Line\u{2026}", .other = "Discard Added Lines\u{2026}" },
    .discard_removed_lines = .{ .one = "Discard Removed Line\u{2026}", .other = "Discard Removed Lines\u{2026}" },
    .discard_modified_lines = .{ .one = "Discard Modified Line\u{2026}", .other = "Discard Modified Lines\u{2026}" },

    .changed_files = .{ .one = "{[count]d} changed file", .other = "{[count]d} changed files" },
    .shown_files = .{
        .one = "{[shown]d} of {[count]d} changed file",
        .other = "{[shown]d} of {[count]d} changed files",
    },
    .filter_hides_all = .{
        .one = "The changed file doesn't match the filter",
        .other = "None of the {[count]d} changed files matches the filter",
    },
    .filter_option = "{[option]s} ({[count]d})",
    .files_selected = .{ .one = "{[count]d} file selected", .other = "{[count]d} files selected" },

    .image_deleted = "Deleted",
    .image_added = "Added",
    .image_size = "Size: {[size]s}",
    .image_measures = "W: {[width]d}px | H: {[height]d}px | Size: {[size]s}",
    .image_same_size = "Diff: No size difference",
    .image_size_change = "Diff: {[change]s}",
    .image_size_share = "Diff: {[change]s} ({[share]d}%)",

    .diff_hidden_bidi = "This diff contains bidirectional Unicode text that may be interpreted or compiled " ++
        "differently than what appears below. To review, open the file in an editor that reveals hidden " ++
        "Unicode characters.",
    .diff_line_endings = "This file uses '{[from]s}' line endings, but Git is configured to convert them to " ++
        "'{[to]s}' the next time the file is checked out.",

    .bypass_hooks = "Bypass Commit Hooks",
    .signed_off_by = "Add Signed-off-by",
    .allow_empty = "Allow Empty Commit",
    .options_on = .{ .one = "{[count]d} option", .other = "{[count]d} options" },
};
