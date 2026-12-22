//! What a dialog that asks before it acts says in English, and the boxes and choices beside its
//! words (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;

/// What the dialog that switches branches says under the choice that leaves the changes where the
/// branch has a stash: GitHub Desktop's words, in `stash-and-switch-branch-dialog.tsx` (ADR 0247).
stash_overwritten: []const u8,
/// The box of the dialog that deletes a branch, which deletes it on the remote too.
delete_remote_branch: []const u8,
/// The choices of the dialog that switches from the branch `current` to `target` with changes.
leave_changes_on: []const u8,
bring_changes_to: []const u8,
/// The box of a confirmation that a setting can turn off.
dont_show_again: []const u8,
/// The box of the dialog that removes a repository, which also moves its folder to the trash, as
/// GitHub Desktop words it in `confirm-remove-repository.tsx` (ADR 0256), by the trash's name on
/// Windows and on any other system, as GitHub Desktop's `TrashNameLabel`.
move_to_recycle_bin: []const u8,
move_to_trash: []const u8,

/// Discarding changes: of a file named or not, of files selected together, of lines, of a hunk,
/// and of the whole repository.
discard_changes: []const u8,
discard_file_message: []const u8,
discard_these_message: []const u8,
discard_files_message: Plural,
discard_lines_message: Plural,
discard_hunk_message: []const u8,
discard_all_changes: []const u8,
discard_all_message: Plural,

/// Discarding a stash: the current branch's by the branch, another by its message
/// (docs/adr/0309-every-stash-of-the-repository-is-listed.md); its button is the machine's
/// `discard`.
discard_stash: []const u8,
discard_branch_stash_message: []const u8,
discard_named_stash_message: []const u8,

/// Overwriting a branch's stash, as GitHub Desktop's `overwrite-stashed-changes-dialog.tsx`, with
/// the branch named (ADR 0247).
overwrite_stash: []const u8,
overwrite_stash_message: []const u8,
overwrite: []const u8,

/// Checking out a commit, by its name; its title and button are the machine's `checkout_commit`.
check_out_commit_message: []const u8,

/// A force push: GitHub Desktop's title, a whole question (`confirm-force-push.tsx`), and the
/// button that says what it does.
force_push_question: []const u8,
force_push_message: []const u8,
force_push: []const u8,

/// Undoing the last commit, by its summary where it is known; its button is the machine's `undo`.
undo_commit: []const u8,
undo_commit_message: []const u8,
undo_last_commit_message: []const u8,

/// Removing a worktree by its path, a submodule by its path in the working tree, and a remote by
/// its name, with the local branches that track it; their button, and that of removing a
/// repository, is the machine's `remove`.
remove_worktree: []const u8,
remove_worktree_message: []const u8,
remove_submodule: []const u8,
remove_submodule_message: []const u8,
remove_remote: []const u8,
remove_remote_message: []const u8,
remove_tracked_remote_message: Plural,

/// A commit of included files to a branch, some of which the filter hides.
commit_hidden_changes: []const u8,
commit_hidden_message: Plural,
commit_hidden_button: []const u8,

/// A commit that takes files over 100 MiB that Git LFS doesn't store, as GitHub Desktop's
/// `OversizedFiles` asks, naming no host (docs/decisions.md); and why it failed, which no dialog
/// shows.
large_files: []const u8,
large_files_message: Plural,
large_files_button: []const u8,
large_files_cause: Plural,

/// Resetting a branch to a commit; to the commit of an entry of the reflog, which keeps the changes
/// of the working tree, as Tower's Reset of an entry does (docs/decisions.md).
reset_to_commit: []const u8,
reset_to_commit_message: []const u8,
reset_to_entry: []const u8,
reset_to_entry_message: []const u8,
reset: []const u8,

/// Deleting the tags of a commit.
delete_tags_title: Plural,
delete_these_tags_message: []const u8,
delete_tags_message: Plural,
delete: []const u8,

/// A rewrite of a published branch: GitHub Desktop's title and button on macOS, by the operation
/// (`warn-force-push-dialog.tsx`), onto a base where one is picked.
rebase_force_push: []const u8,
rebase_onto_force_push_message: []const u8,
rebase_force_push_message: []const u8,
begin_rebase: []const u8,
reorder_force_push: []const u8,
reorder_force_push_message: []const u8,
begin_reorder: []const u8,
squash_force_push: []const u8,
squash_force_push_message: []const u8,
begin_squash: []const u8,
edit_force_push: []const u8,
edit_force_push_message: []const u8,
begin_edit: []const u8,
autosquash_force_push: []const u8,
autosquash_force_push_message: []const u8,
begin_autosquash: []const u8,
/// As a rebase's, of the line of branches it rewrites (ADR 0299).
restack_force_push: []const u8,
restack_force_push_message: []const u8,
begin_restack: []const u8,
amend_force_push: []const u8,
amend_force_push_message: []const u8,
begin_amend: []const u8,

/// A push the remote rejected; a rejected publish, where the remote kept a branch of the name,
/// which a fetch brings as the remote's branch, not as the upstream of this one
/// (docs/adr/index.md#0109); its button is the machine's `fetch`.
newer_commits_on_remote: []const u8,
push_rejected_message: []const u8,
publish_rejected_message: []const u8,

/// Aborting the operation that waits, `operation`; patches are applied one by one, so the sentence
/// of `git am` names when; and where nothing waits.
abort: []const u8,
nothing_to_abort: []const u8,
abort_message: []const u8,
abort_patches_message: []const u8,

/// Removing a repository from GitDesk, by its name and its path; one that couldn't be opened, as
/// its folder is gone or holds no repository (docs/adr/index.md#0223).
remove_repository: []const u8,
remove_repository_message: []const u8,
repository_not_found: []const u8,
remove_missing_message: []const u8,

/// Deleting a branch, and switching from a branch with changes.
delete_branch: []const u8,
delete_branch_message: []const u8,
switch_branch: []const u8,
switch_branch_message: []const u8,

/// Stashing the changes of a branch before what is asked, by what is asked (docs/adr/index.md#0210):
/// its title and its button, and what it does in a sentence, `what`.
stash_and_rebase: []const u8,
stash_and_reorder: []const u8,
stash_and_squash: []const u8,
stash_and_edit_message: []const u8,
stash_and_autosquash: []const u8,
stash_and_restack: []const u8,
stash_and_pull: []const u8,
stash_and_revert: []const u8,
stash_and_cherry_pick: []const u8,
what_rebase: []const u8,
what_reorder: []const u8,
what_squash: []const u8,
what_edit: []const u8,
what_autosquash: []const u8,
what_restack: []const u8,
what_pull: []const u8,
what_revert: []const u8,
what_cherry_pick: []const u8,
stash_before_message: []const u8,
/// Why a pull that fetched merged nothing, or a revert or a cherry-pick git refused did nothing, as
/// GitHub Desktop names the files that would be overwritten (`local-changes-overwritten-dialog.tsx`).
stash_before_refused_message: []const u8,
/// The files in the way, the first two and how many more.
files_and_others: Plural,
/// What git refused, `what`, over the changes in the way, as the cause of its failure.
in_the_way: []const u8,
what_merge: []const u8,

/// ssh's question of a host seen for the first time, in GitHub Desktop's words of it
/// (`add-ssh-host.tsx`), with the key's type and fingerprint as ssh prints them
/// (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md).
trust_host: []const u8,
trust_host_message: []const u8,
trust: []const u8,

pub const en: @This() = .{
    .stash_overwritten = "Your current stash will be overwritten by creating a new stash",
    .delete_remote_branch = "Yes, delete this branch on the remote",
    .leave_changes_on = "Leave my changes on {[branch]s}",
    .bring_changes_to = "Bring my changes to {[branch]s}",
    .dont_show_again = "Do not show this message again",
    .move_to_recycle_bin = "Also move this repository to the Recycle Bin",
    .move_to_trash = "Also move this repository to the Trash",

    .discard_changes = "Discard Changes",
    .discard_file_message = "Are you sure you want to discard all changes to {[path]s}?",
    .discard_these_message = "Are you sure you want to discard these changes?",
    .discard_files_message = .{
        .one = "Are you sure you want to discard all changes to {[count]d} changed file?",
        .other = "Are you sure you want to discard all changes to {[count]d} changed files?",
    },
    .discard_lines_message = .{
        .one = "Are you sure you want to discard {[count]d} changed line of {[path]s}?",
        .other = "Are you sure you want to discard {[count]d} changed lines of {[path]s}?",
    },
    .discard_hunk_message = "Are you sure you want to discard the changes of the hunk at line {[line]d} " ++
        "of {[path]s}?",
    .discard_all_changes = "Discard All Changes",
    .discard_all_message = .{
        .one = "Are you sure you want to discard all changes to {[count]d} file in {[name]s}?",
        .other = "Are you sure you want to discard all changes to {[count]d} files in {[name]s}?",
    },

    .discard_stash = "Discard Stash",
    .discard_branch_stash_message = "Are you sure you want to discard the stash of {[branch]s}? Its changes are lost.",
    .discard_named_stash_message = "Are you sure you want to discard the stash \u{201C}{[message]s}\u{201D}? " ++
        "Its changes are lost.",

    .overwrite_stash = "Overwrite Stash?",
    .overwrite_stash_message = "Are you sure you want to proceed? This will overwrite the stash of {[branch]s} " ++
        "with your current changes.",
    .overwrite = "Overwrite",

    .check_out_commit_message = "Checking out {[commit]s} leaves you on no branch. Commits you make there belong " ++
        "to no branch until you create one.",

    .force_push_question = "Are you sure you want to force push?",
    .force_push_message = "A force push rewrites the history of {[branch]s} on the remote. Anyone who has its " ++
        "commits will need to reset their branch to match it.",
    .force_push = "Force Push",

    .undo_commit = "Undo Commit",
    .undo_commit_message = "Undo the commit \u{201c}{[summary]s}\u{201d}? Its changes stay in your files, and its " ++
        "summary goes back into the commit message.",
    .undo_last_commit_message = "Undo the last commit? Its changes stay in your files.",

    .remove_worktree = "Remove Worktree",
    .remove_worktree_message = "Are you sure you want to remove the worktree at {[path]s}? Its folder is deleted, " ++
        "with any changes in it.",
    .remove_submodule = "Remove Submodule",
    .remove_submodule_message = "Are you sure you want to remove the submodule {[path]s}? Its folder is deleted, " ++
        "with any changes in it, and the removal is left to commit.",
    .remove_remote = "Remove Remote",
    .remove_remote_message = "Are you sure you want to remove the remote {[remote]s}? Its branches are removed " ++
        "from this repository, and nothing on the remote is deleted.",
    .remove_tracked_remote_message = .{
        .one = "Are you sure you want to remove the remote {[remote]s}? Its branches are removed from this " ++
            "repository, and nothing on the remote is deleted. The branch {[branches]s}, which tracks it, is " ++
            "left with no upstream.",
        .other = "Are you sure you want to remove the remote {[remote]s}? Its branches are removed from this " ++
            "repository, and nothing on the remote is deleted. The branches {[branches]s}, which track it, are " ++
            "left with no upstream.",
    },

    .commit_hidden_changes = "Commit Hidden Changes",
    .commit_hidden_message = .{
        .one = "Some of the {[count]d} file this commit includes are hidden by the filter. " ++
            "Commit them all to {[branch]s}?",
        .other = "Some of the {[count]d} files this commit includes are hidden by the filter. " ++
            "Commit them all to {[branch]s}?",
    },
    .commit_hidden_button = "Commit",

    .large_files = "Files Too Large",
    .large_files_message = .{
        .one = "This file is over 100 MiB, and Git LFS doesn't store it. A host that limits the size of " ++
            "files refuses a push of a commit that holds it. Leave it out of the commit, or track it " ++
            "with Git LFS.",
        .other = "These {[count]d} files are over 100 MiB, and Git LFS doesn't store them. A host that " ++
            "limits the size of files refuses a push of a commit that holds them. Leave them out of the " ++
            "commit, or track them with Git LFS.",
    },
    .large_files_button = "Commit Anyway",
    .large_files_cause = .{
        .one = "{[files]s} is over 100 MiB, and Git LFS doesn't store it",
        .other = "{[files]s} are over 100 MiB, and Git LFS doesn't store them",
    },

    .reset_to_commit = "Reset to Commit",
    .reset_to_commit_message = "Reset {[branch]s} to {[commit]s}? The commits after it are undone, and their " ++
        "changes stay in your files.",
    .reset_to_entry = "Reset to Entry",
    .reset_to_entry_message = "Reset {[branch]s} to {[commit]s}? Your changes stay in your files, and the commits " ++
        "it leaves stay in the reflog. Where a change is in the way, nothing is reset.",
    .reset = "Reset",

    .delete_tags_title = .{ .one = "Delete Tag", .other = "Delete Tags" },
    .delete_these_tags_message = "Are you sure you want to delete the tags of this commit?",
    .delete_tags_message = .{
        .one = "Are you sure you want to delete the tag {[tags]s}?",
        .other = "Are you sure you want to delete the tags {[tags]s}?",
    },
    .delete = "Delete",

    .rebase_force_push = "Rebase Will Require Force Push",
    .rebase_onto_force_push_message = "{[branch]s} is on the remote. Rebasing it onto {[base]s} rewrites its " ++
        "commits, so you will need to force push it afterwards.",
    .rebase_force_push_message = "{[branch]s} is on the remote. Rebasing it rewrites its commits, so you will need " ++
        "to force push it afterwards.",
    .begin_rebase = "Begin Rebase",
    .reorder_force_push = "Reorder Will Require Force Push",
    .reorder_force_push_message = "{[branch]s} is on the remote. Reordering its commits rewrites them, so you will " ++
        "need to force push it afterwards.",
    .begin_reorder = "Begin Reorder",
    .squash_force_push = "Squash Will Require Force Push",
    .squash_force_push_message = "{[branch]s} is on the remote. Squashing its commits rewrites them, so you will " ++
        "need to force push it afterwards.",
    .begin_squash = "Begin Squash",
    .edit_force_push = "Edit Will Require Force Push",
    .edit_force_push_message = "{[branch]s} is on the remote. Editing the message of one of its commits rewrites " ++
        "it, so you will need to force push it afterwards.",
    .begin_edit = "Begin Edit",
    .autosquash_force_push = "Autosquash Will Require Force Push",
    .autosquash_force_push_message = "{[branch]s} is on the remote. Folding its fixup and squash commits in " ++
        "rewrites its commits, so you will need to force push it afterwards.",
    .begin_autosquash = "Begin Autosquash",
    .restack_force_push = "Restack Will Require Force Push",
    .restack_force_push_message = "{[branch]s} or a branch under it is on the remote. Restacking rewrites their " ++
        "commits, so you will need to force push them afterwards.",
    .begin_restack = "Begin Restack",
    .amend_force_push = "Amend Will Require Force Push",
    .amend_force_push_message = "The last commit of {[branch]s} is on the remote already. If you amend it, you " ++
        "will need to force push the branch, which rewrites its history there.",
    .begin_amend = "Begin Amend",

    .newer_commits_on_remote = "Newer Commits on Remote",
    .push_rejected_message = "The remote has commits that {[branch]s} doesn't have. Fetch them, then push again.",
    .publish_rejected_message = "The remote already has a branch {[branch]s}, with commits this one doesn't have. " ++
        "Fetch them, or rename this branch and publish it under another name.",

    .abort = "Abort",
    .nothing_to_abort = "Nothing waits to be aborted.",
    .abort_message = "Aborting {[operation]s} puts the branch and its files back as they were before it. " ++
        "What you resolved is lost.",
    .abort_patches_message = "Aborting puts the branch and its files back as they were before the patches were " ++
        "applied. What you resolved is lost.",

    .remove_repository = "Remove Repository",
    .remove_repository_message = "Are you sure you want to remove {[name]s} ({[path]s}) from GitDesk?",
    .repository_not_found = "Repository Not Found",
    .remove_missing_message = "{[name]s} can't be opened: its folder {[path]s} is not there any more, or holds no " ++
        "repository. Do you want to remove it from GitDesk?",

    .delete_branch = "Delete Branch",
    .delete_branch_message = "Delete the branch {[branch]s}? This action cannot be undone.",
    .switch_branch = "Switch Branch",
    .switch_branch_message = "You have changes on {[branch]s}. What would you like to do with them?",

    .stash_and_rebase = "Stash Changes and Rebase",
    .stash_and_reorder = "Stash Changes and Reorder",
    .stash_and_squash = "Stash Changes and Squash",
    .stash_and_edit_message = "Stash Changes and Edit Message",
    .stash_and_autosquash = "Stash Changes and Autosquash",
    .stash_and_restack = "Stash Changes and Restack",
    .stash_and_pull = "Stash Changes and Pull",
    .stash_and_revert = "Stash Changes and Revert",
    .stash_and_cherry_pick = "Stash Changes and Cherry-Pick",
    .what_rebase = "rebase",
    .what_reorder = "reorder",
    .what_squash = "squash",
    .what_edit = "edit",
    .what_autosquash = "autosquash",
    .what_restack = "restack",
    .what_pull = "pull",
    .what_revert = "revert",
    .what_cherry_pick = "cherry-pick",
    .stash_before_message = "Your changes are stashed on {[branch]s} before the {[what]s}, and restored after it. " ++
        "If the {[what]s} stops at a conflict, they stay stashed: restore them from the stashed changes once it " ++
        "is done.",
    .stash_before_refused_message = "The {[what]s} would overwrite your changes to {[files]s}. Your changes are " ++
        "stashed on {[branch]s} before the {[what]s}, and restored after it. If the {[what]s} stops at a " ++
        "conflict, they stay stashed: restore them from the stashed changes once it is done.",
    .files_and_others = .{
        .one = "{[first]s}, {[second]s} and {[count]d} other file",
        .other = "{[first]s}, {[second]s} and {[count]d} other files",
    },
    .in_the_way = "The {[what]s} would overwrite your changes to {[files]s}. Commit or stash them first.",
    .what_merge = "merge",

    .trust_host = "Trust {[host]s}?",
    .trust_host_message = "The authenticity of host '{[host]s}' can't be established. {[key_type]s} key " ++
        "fingerprint is {[fingerprint]s}. Are you sure you want to continue connecting?",
    .trust = "Trust",
};
