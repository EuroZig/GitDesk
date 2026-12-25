//! Why an action of a control is not offered, in English: the control's help while it is dimmed, a
//! sentence of at most 75 characters, with no period, that says what to do where something can be
//! done (docs/adr/0230-the-ui-machine-and-its-format.md,
//! docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;

/// Reasons several actions share: no repository is open, shown only in the list of repositories
/// over the blank slate, which offers the actions of a repository with none open; a call of the
/// remote runs, the user's or one in the background; a rebase waits, which leaves HEAD on no
/// branch; the branch has no commit; files are conflicted; an operation waits, `operation`, or the
/// conflicts a command left that is over, which nothing continues; no issue is selected, shown
/// nowhere, as the detail of an issue shows only while one is selected; and nothing is included.
no_repository_open: []const u8,
remote_busy: []const u8,
rebase_waits: []const u8,
no_commits_yet: []const u8,
resolve_first: Plural,
continue_or_abort_first: []const u8,
resolve_conflicted_first: []const u8,
no_issue_selected: []const u8,
include_files: []const u8,

/// The remote's button: GitHub Desktop's words of its disabled button.
rebase_in_progress: []const u8,
cannot_publish_detached: []const u8,

/// Fetch, Pull and Push.
no_remote_to_fetch: []const u8,
no_remote_to_pull: []const u8,
detached_pull: []const u8,
unborn_pull: []const u8,
unpublished_pull: []const u8,
up_to_date_pull: []const u8,
ahead_pull: []const u8,
detached_push: []const u8,
up_to_date_push: []const u8,
behind_push: []const u8,
diverged_push: []const u8,
/// Push Branch….
no_remote_to_push_to: []const u8,

/// Stash All Changes, Create Patch… and Apply Patch…, and Stash Checked Files (docs/decisions.md).
no_changes_to_stash: []const u8,
stash_needs_branch: []const u8,
nothing_included_in_patch: []const u8,
none_checked: []const u8,
all_checked: []const u8,

/// New Branch…, and Create Branch from Entry… and Reset to Entry… of the menu bar.
unborn_new_branch: []const u8,
select_reflog_entry: []const u8,
/// Check Out of a menu, whose branch is the one checked out, or which has none.
select_other_branch: []const u8,

/// Close Issue and Reopen Issue (docs/adr/0286-issues-are-an-area-of-the-window.md), Sync Issues,
/// Edit Columns and Edit Mirrors.
issue_closed: []const u8,
open_sub_issues: []const u8,
issue_open: []const u8,
parent_closed: []const u8,
no_remote_to_sync: []const u8,
issues_unread: []const u8,
workflow_overridden: []const u8,

/// Rename… and Delete… of the current branch.
detached_rename: []const u8,
default_published: []const u8,
detached_delete: []const u8,
default_undeletable: []const u8,

/// Rename… of a worktree's menu: git moves no main worktree, and the list would name a folder
/// that is gone.
main_worktree_unrenamable: []const u8,
listed_worktree_unrenamable: []const u8,

/// Restack (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
stacked_on_none: []const u8,
stack_in_worktree: []const u8,
stack_up_to_date: []const u8,

/// A merge, a squash and merge or a rebase of the current branch.
detached_rebase: []const u8,
detached_merge: []const u8,

/// Continuing; at a patch not applied, a rebase's is a commit (docs/adr/index.md#0178).
nothing_waits: []const u8,
last_conflict_ends: []const u8,
changes_at_edit_stop: []const u8,
commit_not_applied_skip: []const u8,
patch_not_applied_skip: []const u8,

/// Merging the branch compared, and comparing the current branch with another.
choose_compared: []const u8,
nothing_behind: []const u8,
shows_other: []const u8,
no_other_branch: []const u8,
detached_compare: []const u8,

/// The items of the menu Commit, for a reason of any of the conditions of the commits selected,
/// whose cases share their names (`t.ReorderWithheld` and the others).
finish_moving: []const u8,
other_branch_commits: []const u8,
clear_comparison: []const u8,
clear_search: []const u8,
show_all_to_change: []const u8,
show_everyones_to_change: []const u8,
select_one_commit: []const u8,
select_to_reorder: []const u8,
select_to_squash: []const u8,
merge_before_squash: []const u8,
amend_latest_only: []const u8,
head_checked_out: []const u8,
reset_pushed: []const u8,
merge_before_reorder: []const u8,
merge_before_edit: []const u8,
untagged_commit: []const u8,
merge_has_no_patch: []const u8,
finish_amending: []const u8,
merge_before_fixup: []const u8,
no_fixups: []const u8,

/// The items of a file and of the changed files selected (`t.OneFileWithheld` and the others): one
/// file is to be selected, a file of the stash or of the area Files has nothing to compare with,
/// no diff tool is named, a changed file is to be selected, and several are.
select_one_file: []const u8,
nothing_to_compare: []const u8,
choose_diff_tool: []const u8,
select_changed_file: []const u8,
select_several_files: []const u8,

pub const en: @This() = .{
    .no_repository_open = "No repository is open",
    .remote_busy = "Wait for the operation with the remote to finish",
    .rebase_waits = "Continue or abort the rebase first",
    .no_commits_yet = "The branch has no commits yet: commit to it first",
    .resolve_first = .{
        .one = "Resolve {[count]d} conflicted file first",
        .other = "Resolve {[count]d} conflicted files first",
    },
    .continue_or_abort_first = "Continue or abort {[operation]s} first",
    .resolve_conflicted_first = "Resolve the conflicted files first",
    .no_issue_selected = "No issue is selected",
    .include_files = "Include one or more changed files to commit",

    .rebase_in_progress = "Rebase in progress",
    .cannot_publish_detached = "Cannot publish detached HEAD",

    .no_remote_to_fetch = "The repository has no remote to fetch from",
    .no_remote_to_pull = "The repository has no remote to pull from",
    .detached_pull = "HEAD is detached: check out a branch to pull into it",
    .unborn_pull = "The branch has no commits yet: commit to it and publish it first",
    .unpublished_pull = "The branch is not published: publish it first",
    .up_to_date_pull = "The branch is up to date: there is nothing to pull",
    .ahead_pull = "The remote has no commits to pull: push yours instead",
    .detached_push = "HEAD is detached: check out a branch to push it",
    .up_to_date_push = "The branch is up to date: there is nothing to push",
    .behind_push = "The remote has commits the branch doesn't: pull them first",
    .diverged_push = "The branch and its remote have diverged: pull first",
    .no_remote_to_push_to = "The repository has no remote to push to",

    .no_changes_to_stash = "There are no changes to stash",
    .stash_needs_branch = "Changes are stashed on a branch with a commit: check one out first",
    .nothing_included_in_patch = "No changes are included: check the files the patch is to hold",
    .none_checked = "No file is checked: check the files to stash",
    .all_checked = "Every file is checked: Stash All Changes stashes them",

    .unborn_new_branch = "The branch has no commits yet: a new branch starts at a commit",
    .select_reflog_entry = "Select an entry of the reflog",
    .select_other_branch = "Select a branch that is not checked out",

    .issue_closed = "The issue is closed",
    .open_sub_issues = "A sub-issue is open: close the sub-issues first",
    .issue_open = "The issue is open",
    .parent_closed = "Its parent is closed: reopen the parent first",
    .no_remote_to_sync = "The repository has no remote to sync the issues with",
    .issues_unread = "The issues are not read yet",
    .workflow_overridden = "git's config sets issue.workflowStates: edit the columns there",

    .detached_rename = "HEAD is detached: check out a branch to rename it",
    .default_published = "The default branch is published and can't be renamed",
    .detached_delete = "HEAD is detached: check out a branch to delete it",
    .default_undeletable = "The default branch can't be deleted",

    .main_worktree_unrenamable = "The main worktree can't be renamed",
    .listed_worktree_unrenamable = "GitDesk lists this worktree as a repository of its own",

    .stacked_on_none = "The branch is stacked on no other: pick its parent in Parent Branch first",
    .stack_in_worktree = "A branch of the stack is checked out in another worktree",
    .stack_up_to_date = "Each branch of the stack is on its parent already",

    .detached_rebase = "HEAD is detached: check out a branch to rebase it",
    .detached_merge = "HEAD is detached: check out a branch to merge into",

    .nothing_waits = "Nothing waits to be continued",
    .last_conflict_ends = "Nothing waits to be continued: resolving the last conflicted file ends this",
    .changes_at_edit_stop = "Commit or discard your changes to tracked files to continue the rebase",
    .commit_not_applied_skip = "None of the commit's changes are applied: skip it instead",
    .patch_not_applied_skip = "None of the patch's changes are applied: skip it instead",

    .choose_compared = "Choose a branch to compare first",
    .nothing_behind = "The current branch has every commit of the branch compared",
    .shows_other = "Check out the branch shown to compare it with another",
    .no_other_branch = "The repository has no other branch to compare with",
    .detached_compare = "HEAD is detached: check out a branch to compare it",

    .finish_moving = "Finish moving the commits first",
    .other_branch_commits = "Check out the branch shown to change its commits",
    .clear_comparison = "Clear the comparison to change the history's commits",
    .clear_search = "Clear the search to change the history's commits",
    .show_all_to_change = "Show all commits to change the history's commits",
    .show_everyones_to_change = "Show everyone's commits to change the history's commits",
    .select_one_commit = "Select one commit",
    .select_to_reorder = "Select the commits to reorder",
    .select_to_squash = "Select two or more commits to squash, then open the menu of one",
    .merge_before_squash = "A merge commit is in the way: squash commits after the last merge",
    .amend_latest_only = "Only the latest commit of the branch can be amended",
    .head_checked_out = "The latest commit of the branch is checked out already",
    .reset_pushed = "The remote has this commit: reset to one that is not pushed",
    .merge_before_reorder = "A merge commit is in the way: reorder commits after the last merge",
    .merge_before_edit = "A merge commit is in the way: edit a message after the last merge",
    .untagged_commit = "The commit has no tag",
    .merge_has_no_patch = "A merge commit has no patch to save",
    .finish_amending = "Finish amending the last commit first",
    .merge_before_fixup = "A merge commit is in the way: fix up a commit after the last merge",
    .no_fixups = "The branch has no fixup or squash commit to fold in",

    .select_one_file = "Select one file",
    .nothing_to_compare = "Only a changed file or a file of a commit opens in the diff tool",
    .choose_diff_tool = "Choose a diff tool in Settings first",
    .select_changed_file = "Select a changed file",
    .select_several_files = "Select two or more changed files, then open the menu of one",
};
