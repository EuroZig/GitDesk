//! What the fields of a form say of their values in English: their errors and their hints
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// A field that is required and holds nothing, and a rename's name that is the one it renames,
/// which is no fault of the name but says it is not changed yet.
required: []const u8,
enter_new_name: []const u8,

/// A name that is cleaned as git takes it, as GitHub Desktop's `RefNameTextBox` says: what it will
/// be saved, started, created, renamed or added as.
will_be_saved_as: []const u8,
will_be_started_as: []const u8,
will_be_created_as: []const u8,
will_be_renamed_as: []const u8,
will_be_added_as: []const u8,
will_be_pushed_as: []const u8,

/// A name another of its kind has: a group of repositories, whatever the case (ADR 0296), a branch,
/// a tag, one that a Finish of git-flow keeps (docs/adr/0300-branches-follow-a-workflow.md), and a
/// remote.
group_exists: []const u8,
branch_exists: []const u8,
tag_exists: []const u8,
tag_exists_kept: []const u8,
remote_exists: []const u8,

/// What the field of the allowed signers says under it, in the settings and the repository
/// settings: GitDesk writes none of the file's lines (docs/decisions.md).
allowed_signers_hint: []const u8,
/// How a pick reads a commit template's message: its first line is the summary, a comment is taken
/// out, and a placeholder is the person's to fill (ADR 0307).
template_text_hint: []const u8,
/// A value of a placeholder that holds what ends the placeholder or starts another, or is one of
/// its values already (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
value_no_bar: []const u8,
value_no_marks: []const u8,
value_one_line: []const u8,
value_exists: []const u8,
/// A program the settings name that was not found (ADR 0207).
program_not_found_error: []const u8,

/// A license with a line of copyright names its year (ADR 0120, ADR 0272).
enter_license_year: []const u8,
not_a_year: []const u8,

/// Where a new repository is created, a repository GitDesk has already, and a folder that holds one.
created_at: []const u8,
repository_known: []const u8,
holds_repository: []const u8,
/// The new name of a worktree renamed: the folder of that name beside it, which another worktree
/// is, where it moves, and a name that is no folder's.
holds_worktree: []const u8,
moved_to: []const u8,
one_folder_name: []const u8,
/// What the source of a clone says where it names no folder the clone could make.
names_no_folder: []const u8,
/// A URL that was there and is emptied removes the remote (ADR 0121).
saving_removes_remote: []const u8,

/// A branch that a worktree has checked out, the one open or another by its path, as git checks a
/// branch out in one worktree at a time; and where every branch is.
checked_out_here: []const u8,
checked_out_in: []const u8,
every_branch_checked_out: []const u8,

/// The production and the development branch of git-flow's setup
/// (docs/adr/0300-branches-follow-a-workflow.md).
no_local_branch_named: []const u8,
other_than_production: []const u8,

/// The path of a submodule, which git adds within the working tree, where none is yet.
path_within_repository: []const u8,
submodule_there: []const u8,

/// What a tool's commands say git hands them
/// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
diff_tool_hint: []const u8,
merge_tool_hint: []const u8,

/// A commit's summary that is long, and a placeholder left in a message, the first by its name
/// (docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md).
summary_too_long: []const u8,
fill_in_placeholder: []const u8,

/// The branch of a dialog that picks one: none picked, one gone, and the one it brings onto.
choose_branch: []const u8,
branch_gone: []const u8,
already_on: []const u8,

/// The remote of a dialog that picks one: none picked, and one gone.
choose_remote: []const u8,
remote_gone: []const u8,

/// The folder of a clone, a new repository or a new worktree, written from `~`: another person's
/// home, as `~ada` names it, and the person's where the shell names no home.
other_home: []const u8,
no_home: []const u8,

/// A field that holds an email address.
not_an_email: []const u8,

/// What git-native-issuez refuses to write, as the issues read say it would
/// (docs/adr/0286-issues-are-an-area-of-the-window.md).
no_such_label: []const u8,
not_open_milestone: []const u8,
no_such_issue: []const u8,
title_one_line: []const u8,
label_no_comma: []const u8,
under_itself: []const u8,
open_under_closed: []const u8,
blocks_itself: []const u8,
waits_for_this: []const u8,
/// A branch or a tag an issue is to be about that the repository has none of, and a name with a
/// comma, which git-native-issuez refuses among several and reads back split alone.
no_such_ref: []const u8,
ref_no_comma: []const u8,

pub const en: @This() = .{
    .required = "Required",
    .enter_new_name = "Enter a new name",

    .will_be_saved_as = "Will be saved as {[name]s}",
    .will_be_started_as = "Will be started as {[name]s}",
    .will_be_created_as = "Will be created as {[name]s}",
    .will_be_renamed_as = "Will be renamed as {[name]s}",
    .will_be_added_as = "Will be added as {[name]s}",
    .will_be_pushed_as = "Will be pushed as {[name]s}",

    .group_exists = "A group named {[name]s} already exists",
    .branch_exists = "A branch named {[name]s} already exists",
    .tag_exists = "A tag named {[name]s} already exists",
    .tag_exists_kept = "A tag named {[name]s} already exists and is kept",
    .remote_exists = "A remote named {[name]s} already exists",

    .allowed_signers_hint = "Lists the SSH keys git checks a signature with, a line per signer. " ++
        "Without it, git checks no SSH signature.",
    .template_text_hint = "The first line is the summary. Lines that start with # are left out. " ++
        "Type <#name#> for what is yours to replace.",
    .value_no_bar = "A value can't hold |",
    .value_no_marks = "A value can't hold <# or #>",
    .value_one_line = "A value can't hold a line break",
    .value_exists = "The placeholder has the value {[name]s} already",
    .program_not_found_error = "GitDesk didn't find this program",

    .enter_license_year = "Enter the year the license names",
    .not_a_year = "Not a year",

    .created_at = "The repository will be created at {[path]s}",
    .repository_known = "GitDesk has this repository already",
    .holds_repository = "{[path]s} already holds a repository",
    .holds_worktree = "{[path]s} is a worktree already",
    .moved_to = "The worktree will be moved to {[path]s}",
    .one_folder_name = "Must be the name of one folder, without /",
    .names_no_folder = "Names no folder to clone into",
    .saving_removes_remote = "Saving removes the remote origin",

    .checked_out_here = "Checked out here",
    .checked_out_in = "Checked out in {[path]s}",
    .every_branch_checked_out = "Every branch is checked out in a worktree. Create a branch first.",

    .no_local_branch_named = "No local branch is named {[name]s}",
    .other_than_production = "Must be another branch than the production branch",

    .path_within_repository = "Must be a path within the repository",
    .submodule_there = "A submodule is there already",

    .diff_tool_hint = "A line of sh, in which $LOCAL and $REMOTE are the files compared.",
    .merge_tool_hint = "A line of sh, in which $LOCAL and $REMOTE are the two sides, $BASE their base, " ++
        "and $MERGED the file to save.",

    .summary_too_long = "Summary is longer than 50 characters",
    .fill_in_placeholder = "Fill in or remove {[name]s}",

    .choose_branch = "Choose a branch",
    .branch_gone = "Branch {[branch]s} no longer exists",
    .already_on = "Already on {[branch]s}",

    .choose_remote = "Choose a remote",
    .remote_gone = "Remote {[remote]s} no longer exists",

    .other_home = "Enter the whole path: GitDesk reads ~ as your home folder alone",
    .no_home = "Enter the whole path: GitDesk doesn't know your home folder",

    .not_an_email = "Not an email address",

    .no_such_label = "No such label",
    .not_open_milestone = "Not an open milestone",
    .no_such_issue = "No such issue",
    .title_one_line = "Write the title on one line",
    .label_no_comma = "A label has no comma or line break",
    .under_itself = "Can't be under itself",
    .open_under_closed = "An open issue can't be under a closed one",
    .blocks_itself = "Can't block itself",
    .waits_for_this = "It waits for this issue",
    .no_such_ref = "No such branch or tag",
    .ref_no_comma = "A name with a comma can't be written",
};
