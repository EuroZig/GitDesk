//! The words of the dialogs with a form and of the dialogs that pick a branch in English: their
//! titles and buttons, and what they say a submit does
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;

/// The titles and the primary buttons of the dialogs with a form, where they have no values in them.
create_new_repository: []const u8,
create_repository: []const u8,
add_local_repository: []const u8,
add_repository: []const u8,
clone_a_repository: []const u8,
clone: []const u8,
repository_settings: []const u8,
save: []const u8,
create_alias: []const u8,
add_worktree: []const u8,
create_worktree: []const u8,
rename_worktree: []const u8,
create_a_branch: []const u8,
create_branch: []const u8,
rename_branch: []const u8,
rename: []const u8,
add_remote: []const u8,
add_submodule: []const u8,
rename_remote: []const u8,
edit_remote_url: []const u8,
create_a_tag: []const u8,
create_tag: []const u8,
squash_commits: []const u8,
edit_commit_message: []const u8,
save_message: []const u8,
set_up_git_flow: []const u8,
set_up: []const u8,
start: []const u8,
finish: []const u8,

/// Which commit's message the dialog edits, by its name, and what saving it writes again: the
/// last commit alone, or that commit and those after it.
edit_last_message: []const u8,
edit_earlier_message: []const u8,

/// The title and the primary button of the dialog that squashes commits, the one they are squashed
/// into among them, as GitHub Desktop words its: "Squash 3 Commits".
squash_count_commits: []const u8,

/// The primary button of the dialog that renames a branch.
rename_named_branch: []const u8,

/// Where a new branch starts: at a commit, by its name, or at the current branch, which it is
/// stacked on (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
new_branch_at_commit: []const u8,
new_branch_on_current: []const u8,

/// The title of the setup of a repository set up for git-flow, and where the setup is kept and what
/// Set Up makes (docs/adr/0300-branches-follow-a-workflow.md).
edit_git_flow: []const u8,
git_flow_kept: []const u8,

/// A kind of git-flow's branches, in title case.
git_flow_feature: []const u8,
git_flow_bugfix: []const u8,
git_flow_release: []const u8,
git_flow_hotfix: []const u8,

/// The title and the primary button of a Start of a kind, `kind`: "Start Feature"; where the branch
/// is made, while the sheet names it and before; and what follows.
start_git_flow: []const u8,
git_flow_starts: []const u8,
git_flow_branch_starts: []const u8,

/// The primary button of a Finish of a kind: "Finish Feature"; the title of a Finish of a branch by
/// its name after its prefix, as Tower names it: "Finish Feature “login”"; and the item of a menu
/// that opens it.
finish_git_flow: []const u8,
finish_git_flow_branch: []const u8,
finish_git_flow_item: []const u8,

/// What a Finish does: the branch merged into its base; for a release and a hotfix, the base tagged
/// and the tag merged into another, `into`; and the branch deleted or not.
git_flow_merges: []const u8,
git_flow_merges_and_deletes: []const u8,
git_flow_merges_and_tags: []const u8,
git_flow_merges_tags_and_deletes: []const u8,

/// That renaming a published branch leaves the branch of the remote as it is; what renaming a
/// remote renames with it; which remote's URL a dialog edits; and which commit a new tag is added to.
rename_keeps_remote: []const u8,
rename_remote_follows: []const u8,

/// Push Branch, as Tower's menu of a branch names it: the title of its dialog, which names the
/// branch; the item of a menu that opens it, which the machine's `push_branch_ellipsis` words
/// where it names no branch; and what a push does to a branch without an upstream.
push_branch: []const u8,
push_named_branch: []const u8,
push_branch_item: []const u8,
push_tracks: []const u8,
remote_url_of: []const u8,
tag_at: []const u8,

/// Why the repository settings matter while the repository has no remote; and where they opened
/// from the remote's button or Push, that the branch is published once its URL is saved, with the
/// primary button that does so.
no_remote_to_push: []const u8,
no_remote_to_publish: []const u8,
save_and_publish: []const u8,

/// The choice of the repository settings that connects over SSH as ssh does on its own, with the
/// agent's keys and those of ssh's config (`FormDialogModel.sshKeys`, docs/decisions.md); and the key
/// a repository connects with where none is fixed: ssh offers the agent's keys, then its own files;
/// its own files alone; or nothing (`ConnectionModel.key`).
ssh_own_way: []const u8,
connects_with_agent: []const u8,
connects_with_files: []const u8,
connects_with_none: []const u8,

/// What the clone dialog says under its Local Path: the folder the clone makes.
clones_into: []const u8,

/// The title of the alias dialog, for a repository that has an alias (docs/adr/index.md#0172).
edit_alias: []const u8,

/// The titles of the dialogs that pick a branch for the current one, and the button of a rebase.
merge_into: []const u8,
rebase_branch: []const u8,
start_rebase: []const u8,
/// The title of the dialog that picks the commit of its menu onto a branch, and its button, in
/// title case as a dialog's title is in macOS, with GitHub Desktop's "Cherry-pick" of its macOS
/// menus.
cherry_pick_title: []const u8,
cherry_pick_button: []const u8,

/// What a merge of the branch picked into the current one does, or a squash and merge, without
/// counts, as GitHub Desktop's `MergeChooseBranchDialog` says it.
will_merge: []const u8,
will_squash: []const u8,
/// What a rebase of the current branch onto a base does, as GitHub Desktop's
/// `RebaseChooseBranchDialog` words it: without counts, with none of its own, and with its commits.
will_rebase: []const u8,
will_fast_forward: Plural,
will_rebase_commits: Plural,
/// A branch has every commit of another: "main is already up to date with feature".
up_to_date_with: []const u8,
/// What picking a commit, by its name, onto a branch does.
will_apply: []const u8,

/// The title of the dialog that reviews the branches, as Tower names its Branches Review, in the
/// words of the menu's item (docs/decisions.md); what it lists, and what deleting does: the branches
/// fully merged into the default branch, and those without a commit for six months; what it says
/// where it lists no branch; its primary button, with branches picked or none; and the warning under
/// its list while branches not fully merged are picked, as GitDesk's confirmation of a branch's
/// deletion says it can't be undone.
review_branches: []const u8,
review_message: []const u8,
review_empty: []const u8,
delete_branches: Plural,
delete_no_branches: []const u8,
review_unmerged: Plural,

pub const en: @This() = .{
    .create_new_repository = "Create a New Repository",
    .create_repository = "Create Repository",
    .add_local_repository = "Add Local Repository",
    .add_repository = "Add Repository",
    .clone_a_repository = "Clone a Repository",
    .clone = "Clone",
    .repository_settings = "Repository Settings",
    .save = "Save",
    .create_alias = "Create Alias",
    .add_worktree = "Add Worktree",
    .create_worktree = "Create Worktree",
    .rename_worktree = "Rename Worktree",
    .create_a_branch = "Create a Branch",
    .create_branch = "Create Branch",
    .rename_branch = "Rename Branch",
    .rename = "Rename",
    .add_remote = "Add Remote",
    .add_submodule = "Add Submodule",
    .rename_remote = "Rename Remote",
    .edit_remote_url = "Edit Remote URL",
    .create_a_tag = "Create a Tag",
    .create_tag = "Create Tag",
    .squash_commits = "Squash Commits",
    .edit_commit_message = "Edit Commit Message",
    .save_message = "Save Message",
    .set_up_git_flow = "Set Up Git-Flow",
    .set_up = "Set Up",
    .start = "Start",
    .finish = "Finish",

    .edit_last_message = "The message of {[commit]s}, the last commit, is amended.",
    .edit_earlier_message = "{[commit]s} and the commits after it are written again with the new message.",
    .squash_count_commits = "Squash {[count]d} Commits",
    .rename_named_branch = "Rename {[branch]s}",
    .new_branch_at_commit = "Your new branch will be based on the commit {[commit]s}.",
    .new_branch_on_current = "Your new branch will be based on your currently checked out branch ({[branch]s}), " ++
        "and stacked on it.",

    .edit_git_flow = "Edit Git-Flow",
    .git_flow_kept = "Kept in the repository's Git config, where git flow and other apps that know git-flow " ++
        "read it. Set Up makes the development branch from the production branch where it is missing.",
    .git_flow_feature = "Feature",
    .git_flow_bugfix = "Bugfix",
    .git_flow_release = "Release",
    .git_flow_hotfix = "Hotfix",
    .start_git_flow = "Start {[kind]s}",
    .git_flow_starts = "{[branch]s} will be made from {[base]s}, stacked on it, and checked out.",
    .git_flow_branch_starts = "The branch will be made from {[base]s}, stacked on it, and checked out.",
    .finish_git_flow = "Finish {[kind]s}",
    .finish_git_flow_branch = "Finish {[kind]s} \u{201c}{[name]s}\u{201d}",
    .finish_git_flow_item = "Finish {[kind]s} \u{201c}{[name]s}\u{201d}\u{2026}",
    .git_flow_merges = "Merges {[branch]s} into {[base]s}.",
    .git_flow_merges_and_deletes = "Merges {[branch]s} into {[base]s} and deletes it.",
    .git_flow_merges_and_tags = "Merges {[branch]s} into {[base]s} and tags it, merges the tag into {[into]s}.",
    .git_flow_merges_tags_and_deletes = "Merges {[branch]s} into {[base]s} and tags it, merges the tag into " ++
        "{[into]s}, and deletes the branch.",

    .rename_keeps_remote = "{[branch]s} is on the remote. Renaming it here doesn't rename the branch on the " ++
        "remote.",
    .rename_remote_follows = "The branches of {[remote]s}, and the local branches that track them, follow it to " ++
        "its new name.",
    .push_branch = "Push Branch",
    .push_named_branch = "Push Branch {[branch]s}",
    .push_branch_item = "Push Branch {[branch]s}\u{2026}",
    .push_tracks = "{[branch]s} has no upstream: it tracks the branch it is pushed to.",
    .remote_url_of = "The URL {[remote]s} is fetched from and pushed to.",
    .tag_at = "The tag will be added to {[commit]s}.",

    .no_remote_to_push = "This repository has no remote. Enter the URL of one to push and pull.",
    .no_remote_to_publish = "This repository has no remote. Enter the URL of one, and {[branch]s} is published " ++
        "to it once you save.",
    .save_and_publish = "Save and Publish Branch",

    .ssh_own_way = "SSH Agent and Config",
    .connects_with_agent = "The SSH agent's and ssh's own",
    .connects_with_files = "ssh's own",
    .connects_with_none = "No key",

    .clones_into = "Clones into {[folder]s}",
    .edit_alias = "Edit Alias",

    .merge_into = "Merge into {[branch]s}",
    .rebase_branch = "Rebase {[branch]s}",
    .start_rebase = "Start Rebase",
    .cherry_pick_title = "Cherry-pick 1 Commit to a Branch",
    .cherry_pick_button = "Cherry-pick 1 Commit",

    .will_merge = "This will merge {[picked]s} into {[current]s}",
    .will_squash = "This will squash the commits of {[picked]s} into one commit on {[current]s}",
    .will_rebase = "This will update {[current]s} by applying its commits on top of {[base]s}",
    .will_fast_forward = .{
        .one = "This will fast-forward {[current]s} by {[count]d} commit to match {[base]s}",
        .other = "This will fast-forward {[current]s} by {[count]d} commits to match {[base]s}",
    },
    .will_rebase_commits = .{
        .one = "This will update {[current]s} by applying its {[count]d} commit on top of {[base]s}",
        .other = "This will update {[current]s} by applying its {[count]d} commits on top of {[base]s}",
    },
    .up_to_date_with = "{[current]s} is already up to date with {[other]s}",
    .will_apply = "This will apply {[commit]s} to {[branch]s}",

    .review_branches = "Review Branches",
    .review_message = "These branches are fully merged into {[default]s}, or have had no commit for six months. " ++
        "The branches picked are deleted here; a branch of a remote stays.",
    .review_empty = "No branch is fully merged into {[default]s}, and none is stale.",
    .delete_branches = .{ .one = "Delete {[count]d} Branch", .other = "Delete {[count]d} Branches" },
    .delete_no_branches = "Delete Branches",
    .review_unmerged = .{
        .one = "{[branches]s} is not fully merged into {[default]s}: deleting it loses the commits {[default]s} " ++
            "doesn't have. This action cannot be undone.",
        .other = "{[branches]s} are not fully merged into {[default]s}: deleting them loses the commits " ++
            "{[default]s} doesn't have. This action cannot be undone.",
    },
};
