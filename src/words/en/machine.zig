//! The machine's words in English: the machine's `texts`, a field per text, which the header
//! exports as the id `GD_TEXT_<name>` a shell reads with `gd_text(language, id)`, and `en`, their
//! English (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md). Words with values in
//! them are formatted by the app core (src/app/texts.zig), the words of a case and the label of a
//! field of a form are tables of their own (`types/`), and the words of a platform stay in its
//! shell.

// The onboarding.
welcome_title: []const u8,
welcome_explanation: []const u8,
name: []const u8,
email: []const u8,
finish: []const u8,
quit: []const u8,

// The windows: the title of the window that has no repository open
// (docs/adr/0236-a-machine-has-windows-and-a-repository-opens-in-its-own.md).
no_repository: []const u8,

// The blank slate.
no_repositories_title: []const u8,
no_repositories_explanation: []const u8,
add_local_repository_ellipsis: []const u8,

// A start that failed.
start_failed_title: []const u8,
try_again: []const u8,

// The alerts of a shell that has no core: one that can't be created, whose message says why by the
// kind the library's `create` gives (docs/adr/0275-the-librarys-create-says-why-it-made-no-core.md),
// and one that has ended with `failed`, whose message is the failure's `cause`. A shell reads them
// as the header's constants, with no core. Their button is the platform's OK
// (docs/adr/index.md#0189).
core_not_created_title: []const u8,
core_not_created_settings: []const u8,
core_not_created_memory: []const u8,
core_not_created_threads: []const u8,
core_not_created_project: []const u8,
core_not_created_routes: []const u8,
core_failed_title: []const u8,

// The item of the app's menu that links the command line tool (`commandLineTool.install`), in
// GitHub Desktop's words (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
install_command_line_tool_ellipsis: []const u8,

// A repository that can't be found, as GitHub Desktop words its buttons on macOS, and the button of
// it and of the dialog that adds one that trusts a repository git refuses as another user's. Its
// Locate… opens a panel whose button is Locate.
check_again: []const u8,
locate_ellipsis: []const u8,
locate: []const u8,
clone_again: []const u8,
remove: []const u8,
trust_repository: []const u8,

// The error dialog, whose title its model words by what failed. Its button opens another app, so
// it ends with an ellipsis, as an item of a menu that does so doesn't.
open_in_terminal: []const u8,
open_in_terminal_ellipsis: []const u8,

// Any dialog: the button of one with nothing to cancel, which closes it (`dialog.cancel`), and what
// a shell says on the placeholder of a view it doesn't draw. OK and Cancel are the platform's
// (docs/adr/index.md#0189).
close: []const u8,
view_not_built: []const u8,

// The changes view.
commit_summary: []const u8,
commit_description: []const u8,
// The help of the controls of a diff's hunk header and of the row after the last hunk
// (`HunkExpansion`): GitHub Desktop's words, in the sentence case of a help tag on macOS.
expand_up: []const u8,
expand_down: []const u8,
expand_all: []const u8,

// The filter of the changed files: the placeholder of its field (`changes.filter`), the help of
// the button that opens its options (`changesFilter.open`), and the button that empties it
// (`changes.filter.clear`), with what VoiceOver says of that button while an option is on
// (`filterOptionOn`) and while none is. An option's words are its case's (`FilterOption.text`),
// and its item in the popover counts its files (docs/adr/index.md#0153).
filter: []const u8,
filter_options_help: []const u8,
filter_options_on: []const u8,
filter_options_off: []const u8,
clear_filter: []const u8,

// Back and Forward, which go along the trail of the places the window showed
// (`window.back`, `window.forward`); their help names the place each goes to (`Chrome.back`,
// `Chrome.forward`), and is the word alone where it goes nowhere.
back: []const u8,
forward: []const u8,
// The area Reflog: the title of its list, which is the title of its row too (`Area.text`), what its
// list says with no entry, what its detail says while none is selected, and the items of an entry's
// menu (`reflog.createBranch`, `reflog.reset`), worded as Tower's are (docs/decisions.md).
reflog: []const u8,
no_reflog_entries: []const u8,
no_reflog_entry_selected: []const u8,
create_branch_from_entry_ellipsis: []const u8,
reset_to_entry_ellipsis: []const u8,
// The area Files: what its list says with no file (docs/decisions.md).
no_files: []const u8,
// The area Authors: the placeholder of its search field (`authors.search`), what its list says with
// no author, and what its detail says while none is selected (docs/decisions.md).
search_authors: []const u8,
no_authors: []const u8,
no_author_selected: []const u8,
// The area Refs: the placeholder of its search field (`refs.search`), what its list says with no
// ref, and the item of a ref's menu that copies its full name (`ref.copyName`); Copy SHA copies
// what it points at (docs/decisions.md).
search_refs: []const u8,
no_refs: []const u8,
copy_ref_name: []const u8,
// What the gutter of the file shown says while the commit of each line is read, and the item that
// hides the gutter and shows it again (`FilesModel.blameItem`).
loading_blame: []const u8,
hide_blame: []const u8,
show_blame: []const u8,
// The area Issues (docs/adr/0286-issues-are-an-area-of-the-window.md): the title of its list,
// which is the title of its row too (`Area.text`), the title of the sidebar's group of milestones
// (`Sidebar.milestones`), the placeholder of the list's search field (`issues.search`), the menu of
// its labels and its item of every label (`issues.label`), the menu of their authors and its item
// of everyone (`issues.author`), the mark of a row an open issue blocks (`IssueRow.blocked`), the
// titles of the detail's fields, and what the detail says while no issue is selected
// (`IssuesModel.placeholder`).
issues: []const u8,
milestones: []const u8,
// The submenu of a milestone's menu in the sidebar of the milestones it waits for, checked, and those
// it can wait for (`MilestoneItem.waitOptions`).
waits_for: []const u8,
search_issues: []const u8,
// The item of Edit › Find that takes the focus to the search field of the issues.
search_issues_item: []const u8,
label: []const u8,
all_labels: []const u8,
author: []const u8,
all_authors: []const u8,
blocked: []const u8,
// The word of the layout List of the issues (`IssuesLayout.text`), which a shell reads as a text
// too; and the board's column of done work (`IssueColumnItem`), what it says
// while the filter shows the open issues, what a workflow state's says while it shows the closed
// ones, and what a column says while the filter shows none of its issues.
issues_list: []const u8,
done_work: []const u8,
done_work_hidden: []const u8,
open_work_hidden: []const u8,
no_cards: []const u8,
// View's item that hides the detail of the issue selected beside the board and shows it again,
// and the help of the board's button that does (`IssuesModel.detailToggle`).
hide_issue_details: []const u8,
show_issue_details: []const u8,
// View's checked items that show the commits and the people the graph of the issues names
// (`IssuesModel.showCommits`, `showPeople`); the graph's heading over the issues no relation joins
// (`IssueGraphModel.notRelated`), and the words of its legend, a kind of line each
// (`IssueGraphModel.legend`).
show_commits: []const u8,
show_people: []const u8,
not_related: []const u8,
graph_blocks: []const u8,
graph_names: []const u8,
graph_commit: []const u8,
graph_person: []const u8,
// View's items that zoom the graph of the issues in and out and back to its own size
// (`issues.zoom.in`, `issues.zoom.out`, `issues.zoom.actual`).
zoom_in: []const u8,
zoom_out: []const u8,
actual_size: []const u8,
// The control of the order of the list of issues, in View and at the list: its criteria first
// (`IssuesModel.sortBy`), and its second (`IssuesModel.thenBy`), whose first item is `none`.
sort_issues_by: []const u8,
then_by: []const u8,
// Why a card of the board is not reordered within its column (`IssuesModel.reorderRefused`), as
// git-native-issuez's board says it: the board is sorted by Manual neither first nor second; by
// Manual bottom first; or by Manual second, and the card would leave those equal to it by the
// first criterion, of each that has such groups.
reorder_by_manual: []const u8,
reorder_top_first: []const u8,
reorder_same_day_created: []const u8,
reorder_same_day_updated: []const u8,
reorder_same_priority: []const u8,
// View › Edit Columns… and the board's button that opens the dialog Edit Columns, its title, and
// the button that writes the workflow states it holds (`EditColumnsModel`), and what + and − under
// its list do, their help.
edit_columns_item: []const u8,
edit_columns: []const u8,
save_columns: []const u8,
add_column: []const u8,
remove_column: []const u8,
// Issue › Edit Mirrors… and the area's button that opens the dialog Edit Mirrors, its title, the
// button that writes the mirrors it holds (`EditMirrorsModel`), what + and − under its list do,
// their help, the headings of its columns, and the forges a row is asked for, as git-native-issuez's
// terminal UI names them.
edit_mirrors_item: []const u8,
edit_mirrors: []const u8,
save_mirrors: []const u8,
add_mirror: []const u8,
remove_mirror: []const u8,
mirror_name: []const u8,
mirror_address: []const u8,
mirror_alias: []const u8,
mirror_forge: []const u8,
mirror_default: []const u8,
forge_forgejo: []const u8,
forge_gitea: []const u8,
forge_github: []const u8,
labels: []const u8,
// The detail's field of the branches and tags the issue is about (`IssueDetails.refs`).
issue_refs: []const u8,
milestone: []const u8,
parent_issue: []const u8,
blocked_by: []const u8,
blocks: []const u8,
// The detail's section of the commits related to the issue, and the mark of the one it was closed
// with (`IssueCommitItem.fixes`).
issue_commits: []const u8,
fixed_by: []const u8,
// The kind of what a reference of an issue's text read refers to (`Run.reference`), which a shell
// says before its words to accessibility and in its help: "Issue #40", "Commit 1a2b3c4".
reference_issue: []const u8,
reference_person: []const u8,
reference_path: []const u8,
reference_commit: []const u8,
no_issues_yet: []const u8,
no_issue_selected: []const u8,
// The toolbar's button that opens the sheet New Issue (`issue.new.open`), the sheet's title and
// its button that writes it; a menu's item and the button of "No issues yet" that open it end in
// an ellipsis.
new_issue: []const u8,
new_issue_ellipsis: []const u8,
create_issue: []const u8,
// The toolbar's button that syncs the issues with the remote (`issues.sync`), and its help.
sync_issues: []const u8,
sync_issues_help: []const u8,
// The detail's button that begins the edit of the title or of the description
// (`issue.text.edit`) and the one that writes it (`issue.title.save`, `issue.description.save`),
// and the choice of no milestone, no parent, no label and no blocker where one is picked.
edit: []const u8,
save: []const u8,
none: []const u8,
// The detail's buttons that write the comment "Add a comment" holds (`issue.comment`), close the
// issue selected (`issue.close`) and open a closed one again (`issue.reopen`).
comment: []const u8,
close_issue: []const u8,
reopen_issue: []const u8,
// The commands that format an issue's text edited as rich text, in the Format menu and the bar of
// controls over the text: the kinds of its paragraph, its styles and its link, the field of the
// link's address and the button that applies it, and the labels of the bar and its pop-up button
// (docs/adr/0303-an-issues-text-is-a-document-read-from-markdown.md).
body: []const u8,
heading_1: []const u8,
heading_2: []const u8,
heading_3: []const u8,
bulleted_list: []const u8,
numbered_list: []const u8,
checklist: []const u8,
quote: []const u8,
code_block: []const u8,
bold: []const u8,
italic: []const u8,
strikethrough: []const u8,
code: []const u8,
add_link_ellipsis: []const u8,
add_link: []const u8,
link_address: []const u8,
paragraph_style: []const u8,
// The title of the pop-up button of a paragraph's style where the selection's paragraphs are of
// several, or of one it doesn't list, as a pane of the system shows a value that is mixed.
mixed_paragraph_styles: []const u8,
format_bar: []const u8,
// The commands of a table of an issue's text edited as rich text, in the Format menu's Table and in
// a cell's context menu (docs/adr/0304-a-table-of-an-issues-text-is-cells-of-the-document.md).
table: []const u8,
insert_table: []const u8,
add_row_above: []const u8,
add_row_below: []const u8,
add_column_before: []const u8,
add_column_after: []const u8,
delete_row: []const u8,
delete_column: []const u8,
align_column_left: []const u8,
align_column_center: []const u8,
align_column_right: []const u8,
// The titles of the sidebar's sections of the local branches (`Sidebar.branches`) and of the
// remotes' (`Sidebar.remoteBranches`)
// (docs/adr/index.md#0215).
branches: []const u8,
remote_branches: []const u8,
// The title of the sidebar's group of the branches pinned (`Sidebar.pinnedBranches`), over Branches,
// and the items of a branch's menu that pin and unpin it (`branch.pin`, `branch.unpin`)
// (docs/adr/0293-a-branch-is-pinned-to-the-top-of-the-sidebar.md).
pinned: []const u8,
pin: []const u8,
unpin: []const u8,
// The submenu of a branch's menu and of the Branch menu that stacks it on another branch, whose
// first item is `none` (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
parent_branch: []const u8,
restack: []const u8,
// Branch › Git-Flow, a submenu: the setup of git-flow, a branch of each kind started, and one
// finished, which the model names while the branch checked out is of a kind
// (docs/adr/0300-branches-follow-a-workflow.md).
git_flow: []const u8,
set_up_git_flow_ellipsis: []const u8,
edit_git_flow_ellipsis: []const u8,
start_feature_ellipsis: []const u8,
start_bugfix_ellipsis: []const u8,
start_release_ellipsis: []const u8,
start_hotfix_ellipsis: []const u8,
finish_branch_ellipsis: []const u8,
// Branch › Push Branch…, where no main view's model names the branch checked out; the models word
// it "Push Branch main…".
push_branch_ellipsis: []const u8,

// The help of the toolbar's buttons: the current repository (`repositoryList.toggle`), the button of
// the remote's menu (`remoteMenu.toggle`) and the diff settings (`diffSettings.open`). The help of
// the remote's button names the remote and is its model's (`RemoteButton.help`).
current_repository_help: []const u8,
remote_menu_help: []const u8,
diff_settings_help: []const u8,
// What VoiceOver says of the toolbar's buttons that show a symbol alone: the button of the remote's
// menu and the diff settings, in GitHub Desktop's words on macOS.
remote_menu: []const u8,
diff_settings: []const u8,

// The changes view: undoing the commit just made (`commit.undo`), and leaving amend mode
// (`amend.stop`), which the model words as `ChangesModel.amending`.
undo: []const u8,
cancel_amend: []const u8,

// The help of the button by the commit button that opens the menu of the options of the next commit
// (`commitOptions.open`). Its items and how many options are on are the models'
// (docs/adr/index.md#0171).
commit_options_help: []const u8,

// The button under the commit's description that opens the menu of the commit templates
// (`commitTemplates.open`), its help, the item of git's template, which the menu lists first while
// git's `commit.template` names one, and the item that opens the settings at the pane Templates
// (`commitTemplates.edit`). GitDesk's templates are named by the settings
// (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
commit_templates: []const u8,
commit_templates_help: []const u8,
gits_template: []const u8,
edit_templates_ellipsis: []const u8,

// The button of the commit form that shows and hides the field Co-Authors
// (`commit.coAuthors.toggle`), its help while the field is hidden and while it shows, as GitHub
// Desktop's says each, the field's label, and what it says while nothing is typed in it.
add_co_authors: []const u8,
remove_co_authors: []const u8,
co_authors: []const u8,
co_authors_placeholder: []const u8,

// Commits moved by the keyboard in the history: the buttons drawn with the hint, which moves them
// to the place (`reorder.drop`) and which ends the move (`reorder.cancel`). The hint is the model's
// (`HistoryModel.moving`), and names no key
// (docs/adr/index.md#0184). The issue detail's button that ends the edit of a text unwritten
// (`issue.text.cancel`) is the same Cancel.
move_here: []const u8,
cancel: []const u8,

// The menus of the menu bar that are the app's (docs/adr/index.md#0098).
// The app menu, File, Edit, View, Window and Help are the platform's.
repository_menu: []const u8,
branch_menu: []const u8,
// The menu of the commit selected, after Branch, with the items of a commit's menu
// (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md).
commit_menu: []const u8,
// The menu of the card the board has selected, after Commit, and the items it and a card's menu
// have: Move to, a submenu of the board's columns, and Move Up and Move Down within its column,
// each sending `issue.move` (docs/ux/macos-conventions.md, "A board of cards"). Move to is also
// the menu of the workflow state in the detail, and Issue › Move to offers the columns for the
// issue the list has selected too (`IssueDetails.workflowStates`).
issue_menu: []const u8,
move_to: []const u8,
move_up: []const u8,
move_down: []const u8,

// Items of the menus that open a dialog.
// File › New Repository… and Clone Repository… (`repository.create.open`, `repository.clone.open`),
// and the blank slate's buttons.
new_repository_ellipsis: []const u8,
/// The button of the dialogs that create and add a repository where the folder holds one GitDesk
/// knows: it opens that one.
open_repository: []const u8,
clone_repository_ellipsis: []const u8,
new_branch_ellipsis: []const u8,
discard_all_changes_ellipsis: []const u8,
// Branch › … (`branch.rename.open`, `branch.delete.open`), and the menu of a branch.
rename_ellipsis: []const u8,
delete_ellipsis: []const u8,
// Branch › … (`branch.merge.open`, `branch.squashMerge.open`, `branch.rebase.open`).
merge_into_current_branch_ellipsis: []const u8,
squash_and_merge_into_current_branch_ellipsis: []const u8,
rebase_current_branch_ellipsis: []const u8,
// Repository › … (`repository.remove.open`, `worktree.new.open`, `repository.settings.open`).
remove_ellipsis: []const u8,
add_worktree_ellipsis: []const u8,
repository_settings_ellipsis: []const u8,
// The labels of how the repository settings say a repository connects to the host of origin over
// SSH, beside the values of `FormDialogModel.connection`: its host, the key it connects with, and the
// files of the keys ssh offers (docs/decisions.md).
ssh_host: []const u8,
ssh_connects_with: []const u8,
ssh_key_files: []const u8,
// Repository › Add Remote… and the button of the sidebar's group of the remotes (`remote.add.open`);
// the menu of a remote's row: Fetch {remote}, of its view model, Rename… (`rename_ellipsis`), Edit
// URL… and Remove…
// (`remove_ellipsis`) (`remote.rename.open`, `remote.editUrl.open`, `remote.remove.open`), which
// Repository › Remotes has for each remote.
add_remote_ellipsis: []const u8,
edit_url_ellipsis: []const u8,
remotes: []const u8,
// Repository › … for the repository open (`repository.alias.edit`, `repository.alias.remove`)
// (docs/adr/index.md#0172).
edit_alias_ellipsis: []const u8,
remove_alias: []const u8,
// The menu of a branch: checking the branch of the menu out (`branch.checkoutSelected`), which
// Branch › Check Out does with the words of the main views' models (`Chrome.checkoutSelected`), and
// checking it out in a new worktree (`branch.checkoutInWorktree`)
// (docs/adr/index.md#0215).
check_out: []const u8,
// Branch › Update from {default} while no main view's model words it (`Chrome.updateFromDefault`), as
// GitHub Desktop words it with no repository.
update_from_default_branch: []const u8,
// "Check Out" is a verb, as Apple's style writes it, where GitHub Desktop's menus write
// "Checkout" (docs/decisions.md).
checkout_in_new_worktree_ellipsis: []const u8,

// The toolbar's repository button (`repositoryList.toggle`): its caption, over the name of the
// repository open, which is the main views' model's (`Chrome.repository`)
// (docs/adr/index.md#0164).
current_repository: []const u8,
// What the list of repositories says while its filter (`repositoryList.filter`, whose
// placeholder is `filter`) matches none of them (`RepositoryListModel.noneFound`), in GitHub
// Desktop's words (docs/decisions.md).
no_repository_found: []const u8,
// The header of the section of the repositories of no group, last, as GitHub Desktop names its last
// group; and the item that ends the list and opens the settings at the pane Repositories
// (`repositoryList.editGroups`) (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
other_repositories: []const u8,
edit_groups_ellipsis: []const u8,

// The marks of a branch's row of the sidebar: the default branch (`BranchRow.isDefault`), and a
// branch the remote doesn't have, in a repository with one (`BranchRow.published` false)
// (docs/adr/index.md#0192).
default_branch: []const u8,
not_published: []const u8,
// The marks of a local branch's row against the default branch, as Tower marks a branch: fully
// merged into it (`BranchRow.merged`), and without a commit for six months (`BranchRow.stale`)
// (docs/decisions.md).
fully_merged: []const u8,
stale: []const u8,
// The mark of a local branch's row whose parent, not the default branch, has commits it lacks
// (`BranchRow.behindParent`) (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
behind_parent: []const u8,
// Branch › Review Branches… (`branch.review.open`): the dialog that lists the branches fully merged
// and stale, and deletes those picked, as Tower's Branches Review (docs/decisions.md).
review_branches_ellipsis: []const u8,
// What VoiceOver says of the checkmark in the place of the symbol of a row of the sidebar: the
// branch checked out (`BranchRow.current`), and the worktree open (`WorktreeItem.current`).
current_branch: []const u8,
current_worktree: []const u8,

// The worktrees: the marks of a row of the sidebar (`WorktreeItem.locked`, `WorktreeItem.prunable`).
// The button of the group that adds one is `add_worktree_ellipsis` (`worktree.new.open`), the item
// of a row's menu that renames it `rename_ellipsis` (`worktree.rename.open`), and the one that
// removes it `remove_ellipsis` (`worktree.remove`); the item that shows
// its folder names the platform's file manager (`worktree.showInFinder`).
locked: []const u8,
folder_missing: []const u8,
// The title of the sidebar's group of the worktrees (`Sidebar.worktrees`), and the first item of a
// row's menu, which switches to its worktree (`worktree.switch`)
// (docs/adr/index.md#0225).
worktrees: []const u8,
switch_to_worktree: []const u8,

// The title of the sidebar's group of the submodules (`Sidebar.submodules`), and the marks of a
// row where it has not the commit recorded checked out (`SubmoduleItem.state`), "New commits" as
// `git status` words a submodule at another commit (docs/decisions.md).
submodules: []const u8,
not_initialized: []const u8,
new_commits: []const u8,
submodule_conflicted: []const u8,
// The items of a submodule's menu: Update, as Tower's menu words it, which clones one not
// initialized and checks out the commit recorded (`submodule.update`), and the item that opens it
// in a window of its own (`submodule.open`).
update_submodule: []const u8,
open_in_new_window: []const u8,
// Repository › Add Submodule…, and the help of the button of the sidebar's group Submodules.
add_submodule_ellipsis: []const u8,

// Items of the menus that act at once.
// Repository › … (`remote.push`, `remote.pull`, `remote.fetch`, `remote.fetchAll`).
push: []const u8,
pull: []const u8,
fetch: []const u8,
fetch_all_remotes: []const u8,
// Branch › … (`changes.stashAll`, `branch.compare`), and the menu of a branch (`branch.copyName`).
stash_all_changes: []const u8,
// Branch › … that write the changes included to a patch and apply one to the working tree
// (`changes.createPatch`, `changes.applyPatch`): the save panel and the open panel each opens are
// titled by these, and the open panel's button is worded so.
create_patch_ellipsis: []const u8,
apply_patch_ellipsis: []const u8,
create_patch: []const u8,
apply_patch: []const u8,
apply_button: []const u8,
compare_to_branch: []const u8,
copy_branch_name: []const u8,
// Repository › … for the repository open (`repository.openInEditor`, `repository.openInTerminal`,
// `repository.copyName`, `repository.copyPath`), with `open_in_editor` and `open_in_terminal`; the
// item that shows its folder names the platform's file manager (`repository.showInFinder`). Open
// With… opens it with a program the person picks in the shell's chooser (`repository.openWith`),
// in GitHub Desktop's words. The button of an open panel, the chooser's and any other whose
// effect names no word of its own, opens what is picked.
copy_repository_name: []const u8,
copy_repository_path: []const u8,
open_with_ellipsis: []const u8,
open: []const u8,
// The chooser of Open With… is titled Choose Application. A field of a form that takes a path has
// a button Choose… beside it, which opens a panel whose button is Choose.
choose_application: []const u8,
choose_ellipsis: []const u8,
choose: []const u8,
// View › … (`repositoryList.open`, `diffSettings.open`). Its items of the areas are worded as the
// sidebar's rows are (`gd_Area_text`).
show_repository_list: []const u8,
diff_settings_ellipsis: []const u8,
// View › … of the history's options (`history.graph.toggle`, `history.order.set`), each checked
// while it is so, with Tower's words of its orders: by date, and the topology's, which keeps each
// branch's commits together.
show_commit_graph: []const u8,
sort_commits_by_date: []const u8,
sort_commits_by_topology: []const u8,

// The menu of a commit. The item that deletes its tags names them and is its model's, and so is
// the one that moves commits (`commit.reorder`), which counts them; `reorder_commit` words it
// for one.
amend_commit_ellipsis: []const u8,
reset_to_commit_ellipsis: []const u8,
checkout_commit: []const u8,
reorder_commit: []const u8,
// The item that squashes the commits selected (`commit.squash`), which counts them where they are
// two or more; `squash_commits_ellipsis` words it where they are not.
squash_commits_ellipsis: []const u8,
// Tower's item, "Edit Commit Message", which asks for the message (`commit.editMessage`).
edit_commit_message_ellipsis: []const u8,
// The changes included committed as a `fixup!` or a `squash!` of the commit (`commit.createFixup`,
// `commit.createSquash`), and those of the branch folded in, Tower's "Autosquash"
// (`history.autosquash`).
create_fixup_commit: []const u8,
create_squash_commit: []const u8,
autosquash: []const u8,
revert_changes_in_commit: []const u8,
create_branch_from_commit_ellipsis: []const u8,
create_tag_ellipsis: []const u8,
cherry_pick_commit_ellipsis: []const u8,
copy_sha: []const u8,
copy_tag: []const u8,
// What a commit's and a branch's menus write to a file: the files as a ZIP, the commits as a patch,
// each in the save panel, which these title and whose button they word; the item that exports a
// tag's files names it and is its model's.
export_as_zip_ellipsis: []const u8,
save_as_patch_ellipsis: []const u8,
export_as_zip: []const u8,
save_as_patch: []const u8,
export_button: []const u8,
save_button: []const u8,

// The stash view (`stash.restore`, `stash.discard`), and of its list the message of a stash
// GitDesk made, the branch of one made on a detached HEAD, and the mark of the current branch's
// (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
stashed_changes: []const u8,
detached_head: []const u8,
this_branch: []const u8,
restore: []const u8,
discard: []const u8,
restore_explanation: []const u8,
// The menu of a changed file (`changes.file.stash`) and of a file of the stash
// (`stashFile.restore`).
stash_file: []const u8,
restore_file: []const u8,
// The menu of a changed file and Branch › … (`changes.stashChecked`).
stash_checked_files: []const u8,

// The banner's button of an operation that waits, or of conflicted files a command left, and View
// › View Conflicts…: each opens the conflicts dialog.
view_conflicts_ellipsis: []const u8,

// The conflicts dialog. Its title, the count of the files, the items that take one side, its
// buttons and the line under its rows are its model's; undoing a choice is `undo`.
open_in_command_line_ellipsis: []const u8,

// The about dialog. Its name and version are its model's (`AboutModel`). Its buttons open the
// release notes and the third-party notices, each in a dialog titled as the button without its
// ellipsis.
about_title: []const u8,
release_notes: []const u8,
release_notes_ellipsis: []const u8,
third_party_notices: []const u8,
third_party_notices_ellipsis: []const u8,

// The items of the Help menu that open a page of the web (`help.open`): the help, which the
// guidelines make the menu's first item, and the issues, in GitHub Desktop's words on macOS. The
// addresses are the app core's (`requests.helpPage`).
gitdesk_help: []const u8,
report_issue_ellipsis: []const u8,
// The item of the Help menu that opens the window of the keyboard shortcuts, in GitHub Desktop's
// words on macOS, and the window's title. The shell lists the items of its menus with their keys
// in it, as its menus have them.
show_keyboard_shortcuts: []const u8,
keyboard_shortcuts: []const u8,
// The item of the Help menu that opens the window of the app's log, and the window's title; its
// button, which exports the log to a file the person names in the save panel, which the item's
// words without the ellipsis title, and whose button they word.
show_log: []const u8,
log_title: []const u8,
export_log_ellipsis: []const u8,
export_log: []const u8,

// The settings, whose panes are named by `SettingsPane.text`: the button that opens git's global
// config in another app, in title case and with its ellipsis, and the label of the confirmations'
// boxes. The choices of the editor and the terminal, with their words, are their model's
// (`FormDialogModel.editors`, `.terminals`, docs/adr/index.md#0207).
edit_git_config: []const u8,
show_confirmation_before: []const u8,
// The buttons + and − under the list of the pane Templates, by what VoiceOver says of them and their
// help (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
add_template: []const u8,
remove_template: []const u8,
// The buttons + and − under the list of the values of the placeholder selected in the Message, and
// the item of a value's context menu that removes it
// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
add_value: []const u8,
remove_value: []const u8,
// The pane Repositories: + and − under the list of the groups, the label of the repositories, and
// the item of a repository's pop-up button that puts it in no group
// (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
add_group: []const u8,
remove_group: []const u8,
group_repositories: []const u8,
no_group: []const u8,
// The button under the pop-ups of the diff and the merge tool that opens the sheet Custom Tools
// (`customTools.open`), and the buttons + and − under its list and Done, which closes it
// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md). Its title, which names its
// list too, is `custom_tools`.
custom_tools: []const u8,
custom_tools_ellipsis: []const u8,
add_tool: []const u8,
remove_tool: []const u8,
done: []const u8,

// The menu of a changed file. The item that ignores its extension is the view model's.
discard_changes: []const u8,
// Branch › the item that ignores the extension of the changed file selected, while none with one
// is: the changes' model names the extension otherwise (`ChangesModel.fileItems.ignoreExtensions`)
// (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md).
ignore_extension_of_selected: []const u8,
// Branch › the items that track the changed file selected with Git LFS, and every file of its
// extension, while none is, or none with an extension: the changes' model words them otherwise
// (`ChangesModel.lfs`, `ChangesModel.lfsExtension`).
track_with_git_lfs: []const u8,
lfs_extension_of_selected: []const u8,
// File › the item that opens the file selected in the editor, named apart from Repository › Open
// in Editor, which opens the repository's folder. Its neighbours that reveal the file and open it
// with the default program name the platform's file manager, and are the shell's words.
open_file_in_editor: []const u8,
// A file's menu and File: the items that compare the file in the diff tool the settings name
// (`file.openInDiffTool`); the button of a conflicted file of the conflicts dialog that merges it
// in the merge tool they name, which opens another app (`conflict.openInMergeTool`), in Tower's
// words (docs/decisions.md).
open_in_diff_tool: []const u8,
open_file_in_diff_tool: []const u8,
open_in_merge_tool_ellipsis: []const u8,
// Commit › the item that deletes the tags of the commit selected, while it has none or none is
// selected: `HistoryModel.deleteTag` names them otherwise.
delete_tag: []const u8,

// The menu of a diff's gutter: the item that discards the hunk (`diff.hunk.discard`). The one that
// discards the lines counts them, and the one that discards their run names what it holds: both
// are its model's.
discard_hunk_ellipsis: []const u8,

// The menu of a diff's text, and View in the menu bar: the items that show the whole file
// (`diff.expandWholeFile`) and hide again what it showed (`diff.collapseExpanded`), in GitHub
// Desktop's words. Copy and Select All are the platform's.
expand_whole_file: []const u8,
collapse_expanded_lines: []const u8,

// The history: the help of the mark of a merge commit (`CommitInfo.merge`), the help of the mark
// of a commit not pushed (`CommitInfo.unpushed`), in GitHub Desktop's words. What VoiceOver says
// of the button by a comparison's merge button that opens the menu of its strategies
// (`mergeStrategyMenu.open`), a symbol alone, is GitHub Desktop's. The item that ends a comparison
// (`compare.clear`) in the list of the branches to compare with, and in the submenu that stands
// for its button in the toolbar's overflow menu.
merge_commit_help: []const u8,
unpushed_commit_help: []const u8,
end_comparison_item: []const u8,
// What the list of the branches to compare with says while its filter (`compareList.filter`)
// matches none of them (`CompareListModel.noneFound`), in GitHub Desktop's words.
no_branch_found: []const u8,
merge_options: []const u8,
// The placeholder of the history's search field (`history.search`), which says what it searches.
search_history: []const u8,
// The item of a file's menu that lists the commits that changed it (`file.history`), and the
// button over that list that lists every commit again (`fileHistory.end`).
show_file_history: []const u8,
show_all_commits: []const u8,
// What ends the list of one person's commits (`history.author.clear`): the help and the label of
// the button of its filter.
show_everyones_commits: []const u8,
// The item of a commit's menu that shows the files as they were at it (`commit.viewFiles`), and
// the button over them that shows HEAD's again (`files.end`).
view_repository_at_commit: []const u8,
show_current_files: []const u8,
ignore_file: []const u8,
// A changed file's menu and Branch: the submenu of the folders that hold the file, whose items are
// the models' (`ChangedFileMenuModel.ignoreFolders`), in GitHub Desktop's words.
ignore_folder: []const u8,
open_in_editor: []const u8,
/// The button of a conflicted file of the conflicts dialog, which opens another app.
open_in_editor_ellipsis: []const u8,
copy_path: []const u8,
copy_relative_path: []const u8,
// A changed file's menu and Branch, while several are selected: the files included in the next
// commit, or left out (`changes.files.include`, `changes.files.exclude`), in GitHub Desktop's words.
include_selected_files: []const u8,
exclude_selected_files: []const u8,

// The diff settings. A layout's text is its case's (`Layout.text`).
whitespace: []const u8,
hide_whitespace: []const u8,
diff_display: []const u8,

const Machine = @This();
const Language = @import("../language.zig").Language;

/// The machine's words in `language`.
pub fn of(language: Language) Machine {
    return switch (language) {
        .english => en,
        // German's table takes the type, so that it imports nothing of English's.
        .german => @import("../de/machine.zig").de(Machine),
    };
}

/// The machine's words in English, the language every other is written from.
pub const en: Machine = .{
    .welcome_title = "Welcome to GitDesk",
    .welcome_explanation = "Git puts a name and an email address on every commit you make.",
    .name = "Name",
    .email = "Email",
    .finish = "Finish",
    .quit = "Quit",

    .no_repository = "No Repository",

    .no_repositories_title = "No repositories",
    .no_repositories_explanation = "Add a repository from your disk to see its changes and commit them.",
    .add_local_repository_ellipsis = "Add Local Repository\u{2026}",

    .start_failed_title = "GitDesk couldn't start",
    .try_again = "Try Again",

    .core_not_created_title = "GitDesk can't start",
    .core_not_created_settings = "GitDesk's settings could not be read.",
    .core_not_created_memory = "There is not enough memory to start GitDesk.",
    .core_not_created_threads = "GitDesk could not start the work it does in the background.",
    .core_not_created_project = "GitDesk could not be set up with its settings.",
    .core_not_created_routes = "GitDesk is put together wrongly.",
    .core_failed_title = "GitDesk stopped working",

    .install_command_line_tool_ellipsis = "Install Command Line Tool\u{2026}",

    .check_again = "Check Again",
    .locate_ellipsis = "Locate\u{2026}",
    .locate = "Locate",
    .clone_again = "Clone Again",
    .remove = "Remove",
    .trust_repository = "Trust Repository",

    .open_in_terminal = "Open in Terminal",
    .open_in_terminal_ellipsis = "Open in Terminal\u{2026}",

    .close = "Close",
    .view_not_built = "This view is not built yet.",

    .commit_summary = "Summary (required)",
    .commit_description = "Description",
    .expand_up = "Expand up",
    .expand_down = "Expand down",
    .expand_all = "Expand all",

    .filter = "Filter",
    .filter_options_help = "Show only some kinds of changed files",
    .filter_options_on = "on",
    .filter_options_off = "off",
    .clear_filter = "Clear Filter",

    .back = "Back",
    .forward = "Forward",
    .reflog = "Reflog",
    .no_reflog_entries = "No entries",
    .no_reflog_entry_selected = "No entry selected",
    .create_branch_from_entry_ellipsis = "Create Branch from Entry\u{2026}",
    .reset_to_entry_ellipsis = "Reset to Entry\u{2026}",
    .no_files = "No files",
    .search_authors = "Search",
    .no_authors = "No authors",
    .no_author_selected = "No author selected",
    .search_refs = "Search",
    .no_refs = "No refs",
    .copy_ref_name = "Copy Ref Name",
    .loading_blame = "Loading the blame\u{2026}",
    .hide_blame = "Hide Blame",
    .show_blame = "Show Blame",
    .issues = "Issues",
    .milestones = "Milestones",
    .waits_for = "Waits For",
    .search_issues = "Search",
    .search_issues_item = "Search Issues",
    .label = "Label",
    .all_labels = "All Labels",
    .author = "Author",
    .all_authors = "All Authors",
    .blocked = "Blocked",
    .issues_list = "List",
    .done_work = "Done",
    .done_work_hidden = "Done work is hidden",
    .open_work_hidden = "Open work is hidden",
    .no_cards = "No issues",
    .hide_issue_details = "Hide Issue Details",
    .show_issue_details = "Show Issue Details",
    .show_commits = "Show Commits",
    .show_people = "Show People",
    .not_related = "Not related",
    .graph_blocks = "Blocks",
    .graph_names = "Names",
    .graph_commit = "Commit",
    .graph_person = "Person",
    .zoom_in = "Zoom In",
    .zoom_out = "Zoom Out",
    .actual_size = "Actual Size",
    .sort_issues_by = "Sort Issues By",
    .then_by = "Then By",
    .reorder_by_manual = "Sort by Manual, first or then, to reorder cards",
    .reorder_top_first = "Sort Manual Top First to reorder cards",
    .reorder_same_day_created = "Cards are reordered among those created on the same day",
    .reorder_same_day_updated = "Cards are reordered among those updated on the same day",
    .reorder_same_priority = "Cards are reordered among those of the same priority",
    .edit_columns_item = "Edit Columns…",
    .edit_columns = "Edit Columns",
    .save_columns = "Save",
    .add_column = "Add Column",
    .remove_column = "Remove Column",
    .edit_mirrors_item = "Edit Mirrors…",
    .edit_mirrors = "Edit Mirrors",
    .save_mirrors = "Save",
    .add_mirror = "Add Mirror",
    .remove_mirror = "Remove Mirror",
    .mirror_name = "Name",
    .mirror_address = "Address",
    .mirror_alias = "Alias",
    .mirror_forge = "Forge",
    .mirror_default = "Default",
    .forge_forgejo = "Forgejo (Codeberg's)",
    .forge_gitea = "Gitea",
    .forge_github = "GitHub Enterprise",
    .labels = "Labels",
    .issue_refs = "Branches and tags",
    .milestone = "Milestone",
    .parent_issue = "Parent",
    .blocked_by = "Blocked by",
    .blocks = "Blocks",
    .issue_commits = "Commits",
    .fixed_by = "Fixed by",
    .reference_issue = "Issue",
    .reference_person = "Person",
    .reference_path = "File",
    .reference_commit = "Commit",
    .no_issues_yet = "No issues yet",
    .no_issue_selected = "No issue selected",
    .new_issue = "New Issue",
    .new_issue_ellipsis = "New Issue\u{2026}",
    .create_issue = "Create Issue",
    .sync_issues = "Sync Issues",
    .sync_issues_help = "Merge the issues of the remote, and push yours to it",
    .edit = "Edit",
    .save = "Save",
    .none = "None",
    .comment = "Comment",
    .close_issue = "Close Issue",
    .reopen_issue = "Reopen Issue",
    .body = "Body",
    .heading_1 = "Heading 1",
    .heading_2 = "Heading 2",
    .heading_3 = "Heading 3",
    .bulleted_list = "Bulleted List",
    .numbered_list = "Numbered List",
    .checklist = "Checklist",
    .quote = "Quote",
    .code_block = "Code Block",
    .bold = "Bold",
    .italic = "Italic",
    .strikethrough = "Strikethrough",
    .code = "Code",
    .add_link_ellipsis = "Add Link\u{2026}",
    .add_link = "Add Link",
    .link_address = "Address",
    .paragraph_style = "Paragraph Style",
    .mixed_paragraph_styles = "\u{2014}",
    .format_bar = "Format",
    .table = "Table",
    .insert_table = "Insert Table",
    .add_row_above = "Add Row Above",
    .add_row_below = "Add Row Below",
    .add_column_before = "Add Column Before",
    .add_column_after = "Add Column After",
    .delete_row = "Delete Row",
    .delete_column = "Delete Column",
    .align_column_left = "Align Column Left",
    .align_column_center = "Align Column Center",
    .align_column_right = "Align Column Right",
    .branches = "Branches",
    .remote_branches = "Remote Branches",
    .pinned = "Pinned",
    .pin = "Pin",
    .unpin = "Unpin",
    .parent_branch = "Parent Branch",
    .restack = "Restack",
    .git_flow = "Git-Flow",
    .set_up_git_flow_ellipsis = "Set Up Git-Flow\u{2026}",
    .edit_git_flow_ellipsis = "Edit Git-Flow\u{2026}",
    .start_feature_ellipsis = "Start Feature\u{2026}",
    .start_bugfix_ellipsis = "Start Bugfix\u{2026}",
    .start_release_ellipsis = "Start Release\u{2026}",
    .start_hotfix_ellipsis = "Start Hotfix\u{2026}",
    .finish_branch_ellipsis = "Finish Branch\u{2026}",
    .push_branch_ellipsis = "Push Branch\u{2026}",

    .current_repository_help = "Switch to another repository, or add one",
    .remote_menu_help = "More actions of the remote",
    .diff_settings_help = "Change how diffs are shown",
    .remote_menu = "Push, pull, fetch options",
    .diff_settings = "Diff Settings",

    .undo = "Undo",
    .cancel_amend = "Cancel Amend",

    .commit_options_help = "Options of the next commit",

    .commit_templates = "Templates",
    .commit_templates_help = "Fill the message from a template",
    .gits_template = "Git's Template",
    .edit_templates_ellipsis = "Edit Templates\u{2026}",

    .add_co_authors = "Add Co-Authors",
    .remove_co_authors = "Remove Co-Authors",
    .co_authors = "Co-Authors",
    .co_authors_placeholder = "Name or e-mail",

    .move_here = "Move Here",
    .cancel = "Cancel",

    .repository_menu = "Repository",
    .branch_menu = "Branch",
    .commit_menu = "Commit",
    .issue_menu = "Issue",
    .move_to = "Move to",
    .move_up = "Move Up",
    .move_down = "Move Down",

    .new_repository_ellipsis = "New Repository\u{2026}",
    .open_repository = "Open Repository",
    .clone_repository_ellipsis = "Clone Repository\u{2026}",
    .new_branch_ellipsis = "New Branch\u{2026}",
    .discard_all_changes_ellipsis = "Discard All Changes\u{2026}",
    .rename_ellipsis = "Rename\u{2026}",
    .delete_ellipsis = "Delete\u{2026}",
    .merge_into_current_branch_ellipsis = "Merge into Current Branch\u{2026}",
    .squash_and_merge_into_current_branch_ellipsis = "Squash and Merge into Current Branch\u{2026}",
    .rebase_current_branch_ellipsis = "Rebase Current Branch\u{2026}",
    .remove_ellipsis = "Remove\u{2026}",
    .add_worktree_ellipsis = "Add Worktree\u{2026}",
    .repository_settings_ellipsis = "Repository Settings\u{2026}",
    .ssh_host = "Host",
    .ssh_connects_with = "Connects with",
    .ssh_key_files = "Key files",
    .add_remote_ellipsis = "Add Remote\u{2026}",
    .edit_url_ellipsis = "Edit URL\u{2026}",
    .remotes = "Remotes",
    .edit_alias_ellipsis = "Edit Alias\u{2026}",
    .remove_alias = "Remove Alias",
    .check_out = "Check Out",
    .update_from_default_branch = "Update from Default Branch",
    .checkout_in_new_worktree_ellipsis = "Check Out in New Worktree\u{2026}",

    .current_repository = "Current Repository",
    .no_repository_found = "Sorry, I can't find that repository",
    .other_repositories = "Other",
    .edit_groups_ellipsis = "Edit Groups\u{2026}",

    .default_branch = "Default",
    .not_published = "Not published",
    .fully_merged = "Fully merged",
    .stale = "Stale",
    .behind_parent = "Behind parent",
    .review_branches_ellipsis = "Review Branches\u{2026}",
    .current_branch = "Current branch",
    .current_worktree = "Current worktree",

    .locked = "Locked",
    .folder_missing = "Folder missing",
    .worktrees = "Worktrees",
    .switch_to_worktree = "Switch to Worktree",

    .submodules = "Submodules",
    .not_initialized = "Not initialized",
    .new_commits = "New commits",
    .submodule_conflicted = "Conflicted",
    .update_submodule = "Update",
    .open_in_new_window = "Open in New Window",
    .add_submodule_ellipsis = "Add Submodule\u{2026}",

    .push = "Push",
    .pull = "Pull",
    .fetch = "Fetch",
    .fetch_all_remotes = "Fetch All Remotes",
    .stash_all_changes = "Stash All Changes",
    .create_patch_ellipsis = "Create Patch\u{2026}",
    .apply_patch_ellipsis = "Apply Patch\u{2026}",
    .create_patch = "Create Patch",
    .apply_patch = "Apply Patch",
    .apply_button = "Apply",
    .compare_to_branch = "Compare to Branch",
    .copy_branch_name = "Copy Branch Name",
    .copy_repository_name = "Copy Repository Name",
    .copy_repository_path = "Copy Repository Path",
    .open_with_ellipsis = "Open With\u{2026}",
    .open = "Open",
    .choose_application = "Choose Application",
    .choose_ellipsis = "Choose\u{2026}",
    .choose = "Choose",
    .show_repository_list = "Show Repository List",
    .diff_settings_ellipsis = "Diff Settings\u{2026}",
    .show_commit_graph = "Show Commit Graph",
    .sort_commits_by_date = "Sort Commits by Date",
    .sort_commits_by_topology = "Sort Commits by Topology",

    .amend_commit_ellipsis = "Amend Commit\u{2026}",
    .reset_to_commit_ellipsis = "Reset to Commit\u{2026}",
    .checkout_commit = "Check Out Commit",
    .reorder_commit = "Reorder Commit",
    .squash_commits_ellipsis = "Squash Commits\u{2026}",
    .edit_commit_message_ellipsis = "Edit Commit Message\u{2026}",
    .create_fixup_commit = "Create Fixup Commit",
    .create_squash_commit = "Create Squash Commit",
    .autosquash = "Autosquash",
    .revert_changes_in_commit = "Revert Changes in Commit",
    .create_branch_from_commit_ellipsis = "Create Branch from Commit\u{2026}",
    .create_tag_ellipsis = "Create Tag\u{2026}",
    .cherry_pick_commit_ellipsis = "Cherry-pick Commit\u{2026}",
    .copy_sha = "Copy SHA",
    .copy_tag = "Copy Tag",
    .export_as_zip_ellipsis = "Export as ZIP\u{2026}",
    .save_as_patch_ellipsis = "Save as Patch\u{2026}",
    .export_as_zip = "Export as ZIP",
    .save_as_patch = "Save as Patch",
    .export_button = "Export",
    .save_button = "Save",

    .stashed_changes = "Stashed Changes",
    .detached_head = "Detached HEAD",
    .this_branch = "This branch",
    .restore = "Restore",
    .discard = "Discard",
    .restore_explanation = "Restore will move your stashed files to the Changes list.",
    .stash_file = "Stash File",
    .restore_file = "Restore File",
    .stash_checked_files = "Stash Checked Files",

    .view_conflicts_ellipsis = "View Conflicts\u{2026}",

    .open_in_command_line_ellipsis = "Open in Command Line\u{2026}",

    .about_title = "About GitDesk",
    .release_notes = "Release Notes",
    .release_notes_ellipsis = "Release Notes\u{2026}",
    .third_party_notices = "Third-Party Notices",
    .third_party_notices_ellipsis = "Third-Party Notices\u{2026}",

    .gitdesk_help = "GitDesk Help",
    .report_issue_ellipsis = "Report Issue\u{2026}",
    .show_keyboard_shortcuts = "Show Keyboard Shortcuts",
    .keyboard_shortcuts = "Keyboard Shortcuts",
    .show_log = "Show Log",
    .log_title = "Log",
    .export_log_ellipsis = "Export Log\u{2026}",
    .export_log = "Export Log",

    .edit_git_config = "Edit Your Global Git Config File\u{2026}",
    .show_confirmation_before = "Show a confirmation dialog before",
    .add_template = "Add Template",
    .remove_template = "Remove Template",
    .add_value = "Add Value",
    .remove_value = "Remove Value",
    .add_group = "Add Group",
    .remove_group = "Remove Group",
    .group_repositories = "Repositories",
    .no_group = "None",
    .custom_tools = "Custom Tools",
    .custom_tools_ellipsis = "Custom Tools\u{2026}",
    .add_tool = "Add Tool",
    .remove_tool = "Remove Tool",
    .done = "Done",

    .discard_changes = "Discard Changes\u{2026}",
    .ignore_extension_of_selected = "Ignore All Files of Its Extension (Add to .gitignore)",
    .track_with_git_lfs = "Track with Git LFS",
    .lfs_extension_of_selected = "Track All Files of Its Extension with Git LFS",
    .open_file_in_editor = "Open File in Editor",
    .open_in_diff_tool = "Open in Diff Tool",
    .open_file_in_diff_tool = "Open File in Diff Tool",
    .open_in_merge_tool_ellipsis = "Open in Merge Tool\u{2026}",
    .delete_tag = "Delete Tag",

    .discard_hunk_ellipsis = "Discard Hunk\u{2026}",

    .expand_whole_file = "Expand Whole File",
    .collapse_expanded_lines = "Collapse Expanded Lines",

    .merge_commit_help = "A merge commit: it has more than one parent",
    .unpushed_commit_help = "This commit has not been pushed to the remote repository",
    .end_comparison_item = "End Comparison",
    .no_branch_found = "Sorry, I can't find that branch",
    .merge_options = "Merge options",
    .search_history = "Search by message or SHA",
    .show_file_history = "Show File History",
    .show_all_commits = "Show All Commits",
    .show_everyones_commits = "Show Everyone's Commits",
    .view_repository_at_commit = "View Repository at Commit",
    .show_current_files = "Show Current Files",
    .ignore_file = "Ignore File (Add to .gitignore)",
    .ignore_folder = "Ignore Folder (Add to .gitignore)",
    .open_in_editor = "Open in Editor",
    .open_in_editor_ellipsis = "Open in Editor\u{2026}",
    .copy_path = "Copy File Path",
    .copy_relative_path = "Copy Relative File Path",
    .include_selected_files = "Include Selected Files",
    .exclude_selected_files = "Exclude Selected Files",

    .whitespace = "Whitespace",
    .hide_whitespace = "Hide Whitespace",
    .diff_display = "Diff display",
};
