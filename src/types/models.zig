//! The view models: what each view renders, with the items of its lists and menus, as the app
//! core words them. The view models of a diff and its rows are the diff's (diff.zig).

const status = @import("status.zig");
const diff = @import("diff.zig");
const params = @import("params.zig");
const settings = @import("settings.zig");
const Language = settings.Language;
const issues = @import("issues.zig");
const IssueState = issues.IssueState;
const IssuesLayout = issues.IssuesLayout;
const IssueCriterion = issues.IssueCriterion;
const IssueOrder = issues.IssueOrder;
const MirrorForge = issues.MirrorForge;
const RefKind = issues.RefKind;
const issue_graph = @import("issue_graph.zig");
const IssueGraph = issue_graph.IssueGraph;
const IssueGraphNodeKind = issue_graph.IssueGraphNodeKind;
const IssueGraphEdgeKind = issue_graph.IssueGraphEdgeKind;
const Document = @import("documents.zig").Document;
const ReferenceKind = @import("documents.zig").ReferenceKind;
const CoAuthor = @import("forms.zig").CoAuthor;
const CommitInfo = status.CommitInfo;
const CommitOrder = status.CommitOrder;
const ChangeKind = status.ChangeKind;
const Inclusion = diff.Inclusion;
const DiffArea = diff.DiffArea;
const TextSpan = diff.TextSpan;
const FilterOption = params.FilterOption;
const Area = params.Area;
const MaybeSha = params.MaybeSha;
const CommitOption = params.CommitOption;
const CompletionField = params.CompletionField;
const MergeStrategy = params.MergeStrategy;
const LeaveOrBring = params.LeaveOrBring;
const SettingsPane = settings.SettingsPane;
const ProgramChoice = settings.ProgramChoice;
const SshKeyChoice = settings.SshKeyChoice;

/// A concurrent request failed, and no dialog says so. Which call failed, and
/// with which error, the app core keeps (`Failure`, src/app/notices.zig).
pub const Notice = struct {
    /// What failed and why, in the app's words: "Couldn't load the diff: …".
    text: []const u8,
};

/// What the remote's button does when it is clicked: the way `RemoteAction.Route` takes.
pub const RemoteAction = enum {
    /// Opens the repository settings, where the URL of a remote is entered.
    addRemote,
    publish,
    push,
    pull,
    fetch,
};

/// The remote's button of the toolbar, as the model of a main view carries it
/// (docs/adr/index.md#0096).
pub const RemoteButton = struct {
    /// What a click does once no call of the remote runs; `remote.primary` is offered while none does.
    action: RemoteAction,
    /// A call of the remote runs: the title says which.
    busy: bool,
    /// "Fetch origin", "Push origin", "Publish branch", "Pushing to origin".
    title: []const u8,
    /// When the repository was last fetched, in words, worded as a commit's time is: "Last fetched
    /// 5 minutes ago", "Never fetched"; null without a remote
    /// (docs/adr/index.md#0152).
    fetched: ?[]const u8 = null,
    /// The commits the branch has that its upstream hasn't, and its upstream has that the branch
    /// hasn't, in words: "2↑ 1↓"; null while both are 0, and in a repository with no remote.
    badge: ?[]const u8 = null,
    /// What a click does, as the button's help: "Push 2 commits to origin", "Publish this branch
    /// to origin"; "Hang on…" while a call of the remote runs.
    help: []const u8,
    /// The button of the menu under it is shown: false without a remote, where the menu has no
    /// item to offer (docs/adr/index.md#0104).
    hasMenu: bool,
};

/// An item of a menu whose words have values in them.
pub const MenuItem = struct {
    title: []const u8,
    /// What the item does, in words; null for nothing.
    description: ?[]const u8 = null,
};

/// The view model of the menu under the remote's button. An item is there while the event offers
/// its action: `remote.fetch`, `remote.forcePush`.
pub const RemoteMenuModel = struct {
    /// "Fetch origin", "Fetch the latest changes from origin".
    fetch: MenuItem,
    /// "Force push origin", "Overwrite any changes on origin with your local changes".
    forcePush: MenuItem,
};

/// The view model of the menu of a remote's row. Its other items are texts of the machine.
pub const RemoteContextMenuModel = struct {
    /// Its item that fetches the remote, which names it: "Fetch upstream" (`remote.fetchRemote`).
    fetch: []const u8,
};

/// A choice of the editor, the terminal or a diff or merge tool, as the settings list it: "Default",
/// or "None" of a tool, first, then the programs the shell or the executor of the tools found, and
/// a program the settings name that it didn't find.
pub const ProgramItem = struct {
    /// What picking it sets the field to.
    choice: ProgramChoice,
    /// "Default", "None", or what the system calls the program; for one that wasn't found, the
    /// name the settings kept with it.
    name: []const u8,
    /// The mark of a program the settings name that the shell didn't find, "Not found"; null for
    /// the others.
    mark: ?[]const u8 = null,
    /// The form holds it.
    chosen: bool = false,
};

/// A choice of the key a repository connects over SSH with, in its settings
/// (`FormDialogModel.sshKeys`, docs/decisions.md).
pub const SshKeyItem = struct {
    /// What picking it sets the field `sshKey` to.
    choice: SshKeyChoice,
    /// "SSH Agent and Config", the comment of a key's public key, or the command of a
    /// `core.sshCommand` GitDesk didn't write.
    name: []const u8,
    /// What tells it from the others: a key's file, "~/.ssh/id_ed25519", "Not found" of the key the
    /// repository's config names that none found is, "core.sshCommand" of a command; null for ssh's
    /// own way.
    mark: ?[]const u8 = null,
    /// The form holds it.
    chosen: bool = false,
};

/// How a repository connects to the host of origin over SSH, as its settings show it
/// (`FormDialogModel.connection`).
pub const ConnectionModel = struct {
    /// The host the remote's URL names: "github.com".
    host: []const u8,
    /// The key it connects with: the file of the one key ssh is held to, "~/.ssh/work"; "The SSH
    /// agent's and ssh's own" where none is fixed, "ssh's own" where no agent is asked, "No key"
    /// where ssh has none; or the `core.sshCommand` GitDesk didn't write, as it is.
    key: []const u8,
    /// The files of the keys ssh offers, in its order, after the agent's where it asks one, one a
    /// line: "~/.ssh/id_ed25519\n~/.ssh/work"; null where it offers none, under a
    /// `core.sshCommand` GitDesk didn't write too, when the row of the files is hidden.
    filesText: ?[]const u8 = null,
};

/// A changed file, as the list of the changes shows it. Its path is the folder and the name
/// (docs/adr/index.md#0103).
pub const FileChange = struct {
    path: []const u8,
    /// The folder it is in, with the slash after it: `docs/`; null at the top of the working tree.
    folder: ?[]const u8 = null,
    /// Its name without the folder: `notes.txt`.
    name: []const u8,
    kind: ChangeKind,
    /// How much of its changes the next commit includes, as its checkbox shows it: all, some
    /// lines, or none (docs/adr/index.md#0112,
    /// docs/adr/index.md#0194).
    inclusion: Inclusion = .all,
    /// It is selected, alone or among several selected together.
    selected: bool,
};

/// The items that act on every changed file an item is given (`ChangedFiles`), worded by their
/// count, as GitHub Desktop's menu of a changed file words them (docs/decisions.md).
pub const FilesItems = struct {
    /// "Discard Changes…", "Discard 3 Selected Changes…".
    discard: []const u8 = "",
    /// "Ignore File (Add to .gitignore)", "Ignore 3 Selected Files (Add to .gitignore)".
    ignore: []const u8 = "",
    /// An item per extension of the files, in their order, at most five, each of which sends
    /// `changes.file.ignoreExtension` with its extension: "Ignore All *.txt Files (Add to
    /// .gitignore)". None where no file has one.
    ignoreExtensions: []const ExtensionItem = &.{},
    /// "Copy File Path", "Copy Paths".
    copyPath: []const u8 = "",
    /// "Copy Relative File Path", "Copy Relative Paths".
    copyRelativePath: []const u8 = "",
};

/// An item of Ignore All … Files: an extension of the files, with its dot, which it sends, and the
/// item in words.
pub const ExtensionItem = struct {
    extension: []const u8,
    title: []const u8,
};

/// The view model of the menu of a changed file.
pub const ChangedFileMenuModel = struct {
    /// The items that act on its file, or on the files selected where it is one of several
    /// selected.
    fileItems: FilesItems = .{},
    /// The item that tracks the file with Git LFS, "Track with Git LFS", or "Untrack from Git LFS"
    /// where `.gitattributes` tracks it by its name.
    lfs: []const u8 = "",
    /// The item that tracks every file of its extension with Git LFS: "Track All *.psd Files with
    /// Git LFS", or "Untrack All *.psd Files from Git LFS" where `.gitattributes` tracks them. Null
    /// for a file without one.
    lfsExtension: ?[]const u8 = null,
    /// The items of its submenu Ignore Folder (Add to .gitignore), the deepest folder first; none
    /// for a file at the top of the working tree, which the menu doesn't offer it for.
    ignoreFolders: []const FolderItem = &.{},
};

/// An item of the submenu Ignore Folder (Add to .gitignore): one of the folders that hold the
/// file, which it sends `changes.file.ignoreFolder` with, as GitHub Desktop's submenu lists them
/// (docs/decisions.md).
pub const FolderItem = struct {
    folder: []const u8,
    /// The line it adds to `.gitignore`, which names the folder from the top of the working
    /// tree: "/docs/api".
    title: []const u8,
};

/// An operation that waits to be continued, or conflicted files a command left.
pub const Banner = struct {
    /// What waits and what is left to do, in words: "Resolve 2 conflicted
    /// files to continue the merge".
    text: []const u8,
};

/// Which changed files the next commit includes, as the checkbox that
/// includes them all shows it: every one whole, none, or some files or lines.
pub const IncludeAll = enum { on, off, mixed };

/// An option of the filter as its popover offers it.
pub const FilterChoice = struct {
    option: FilterOption,
    /// Its words with how many changed files of the working tree it holds for, counted without
    /// the filter: "New files (3)".
    title: []const u8,
    on: bool,
};

/// The view model of `ChangesFilterPopover`: the options of the filter, in the order of
/// `FilterOption`. The button under it that opens it reads `ChangesModel.filterOptionOn` of the
/// same event.
pub const ChangesFilterModel = struct {
    options: []const FilterChoice,
};

/// A row of the sidebar.
pub const AreaItem = struct {
    area: Area,
    /// The main view shown is this area's.
    selected: bool,
    /// The count beside the title, in words: "12" changed files, "2" stashes, "5" open issues;
    /// null for none.
    badge: ?[]const u8 = null,
};

/// The rows of the sidebar, in order; an area that is not listed has no row. A main view's model
/// carries it in its `Chrome`, beside the toolbar. While a repository is open, a row per area of
/// `Area`: Changes, History, Files and Authors always, Stashed Changes while the repository holds a
/// stash, and Issues, Reflog and Refs while View shows them; none while no repository is open.
pub const Sidebar = struct {
    areas: []const AreaItem,
    /// The repository open, by its path as the list of repositories holds it, whichever of its
    /// worktrees is open: what a shell keeps of the rows, the folders open, it keeps for it
    /// (docs/adr/index.md#0215). Null while none is open.
    repository: ?[]const u8 = null,
    /// The group Pinned (`texts.pinned`) over Branches: the local branches pinned, flat, each a row
    /// of kind `branch` titled by its whole name, in the order of their names; empty while the
    /// repository open has none pinned, and while none is open
    /// (docs/adr/0293-a-branch-is-pinned-to-the-top-of-the-sidebar.md).
    pinnedBranches: []const BranchRow = &.{},
    /// The section Branches (`texts.branches`): the local branches as a tree, a name split at each
    /// `/` into folders, but those pinned, and a folder that would hold only those; empty while no
    /// repository is open
    /// (docs/adr/index.md#0215).
    branches: []const BranchRow = &.{},
    /// The section Remote Branches (`texts.remote_branches`): a row for each remote, and under it
    /// its branches known as a tree, as `branches` has the local ones; empty while no repository is
    /// open (ADR 0215). A remote's row has a menu (`remote.contextMenu`).
    remoteBranches: []const BranchRow = &.{},
    /// The group Worktrees (`texts.worktrees`) under the branches: the worktrees of the repository
    /// open, in the status's order, the main one first, the one open `current`; empty while the
    /// repository has only the one it was opened in, and while none is open
    /// (docs/adr/index.md#0225).
    worktrees: []const WorktreeItem = &.{},
    /// The group Submodules (`texts.submodules`) under the worktrees: the submodules of the working
    /// tree open, in the status's order; empty while it has none, and while none is open, as
    /// Tower's sidebar lists them (docs/decisions.md).
    submodules: []const SubmoduleItem = &.{},
    /// The group Milestones (`texts.milestones`) under the areas: the open milestones of the
    /// repository open, as `git issue milestone ls` lists them, each after those it waits for
    /// (`Issues.milestones`), once its issues were read; empty before, and while none is open
    /// (docs/adr/0286-issues-are-an-area-of-the-window.md).
    milestones: []const MilestoneItem = &.{},
    /// The parts of the sidebar View shows or hides, each with whether it is shown, which checks
    /// its item there; empty while no repository is open (docs/decisions.md).
    sections: []const SidebarSectionItem = &.{},
    /// What the rows are, as a number: the same in two events of a window only where the
    /// repository, each area and its badge, the sections shown, every field of the rows of
    /// `pinnedBranches`, `branches`, `remoteBranches`, `worktrees` and `submodules`, and every
    /// field of `milestones` but `selected` are the same, so a shell that holds the rows reads them
    /// again only where it differs. Which area or milestone is selected is not in it: a shell reads
    /// the areas and the milestones, which are few, in every event (`view_models.sidebarKey`).
    rowsKey: u64,
};

/// A part of the sidebar View shows or hides, and whether it is shown, which checks its item.
pub const SidebarSectionItem = struct {
    section: settings.SidebarSection,
    shown: bool,
};

/// A milestone as a row of the sidebar shows it: a click sends `milestone.select` with its id.
pub const MilestoneItem = struct {
    id: []const u8,
    name: []const u8,
    /// How many of its issues are done, of how many, as `Milestone.done` and `Milestone.total`
    /// count them, and in words: "3/9".
    done: u32,
    total: u32,
    progress: []const u8,
    /// What it waits for, where an open milestone it waits for blocks it (`Milestone.blocked`): the
    /// names of the open ones, in words, which the row's help shows: "Waits for Pipeline"; null
    /// where it waits for none.
    waitsFor: ?[]const u8,
    /// The row's help: its name, and on the line after it what it waits for, where it waits for
    /// one: "1.0\nWaits for Pipeline".
    help: []const u8 = "",
    /// The items Waits For of its menu, in the order of `Issues.milestones`: each milestone it waits
    /// for, checked, which `milestone.stopWaiting` makes it stop waiting for, and each open one it
    /// could wait for, which `milestone.waitFor` makes it wait for: not itself, and none that waits
    /// for it, through those it waits for, as git-native-issuez's terminal UI offers them. Empty
    /// where there is none of either.
    waitOptions: []const MilestoneOption = &.{},
    /// The list of issues shows this milestone's alone.
    selected: bool,
};

pub const BranchRowKind = enum { remote, folder, branch };

/// A row of a section of branches, in the order they show, a remote or a folder before what it
/// holds. The rows of a section are in the order of their full refs, byte by byte, as git sorts
/// refs: a folder stands where its first branch would, and its branches follow it together.
pub const BranchRow = struct {
    kind: BranchRowKind,
    /// What names the row in the sidebar: its full ref, `refs/heads/feature/login`,
    /// `refs/remotes/origin/feature/login`; of a remote or a folder, with the slash after it,
    /// `refs/remotes/origin/`, `refs/heads/feature/`.
    id: []const u8,
    /// Its title, the last part of the name: `login`, `feature`, `origin`.
    name: []const u8,
    /// The row it is in, by its place in its section; null at the top.
    parent: ?u32 = null,
    /// A branch's name, which its actions carry: a local one's, `feature/login`, or the name a
    /// remote gives it; null for a remote and a folder.
    branch: ?[]const u8 = null,
    /// The remote of a remote's row and of its branches; null in Branches.
    remote: ?[]const u8 = null,
    /// The local branch is checked out in the working tree open: the row is marked. A detached
    /// HEAD marks no row.
    current: bool = false,
    /// Marked "Default" (`texts.default_branch`): the default branch, as `BranchItem.isDefault`;
    /// in Remote Branches, the branch the remote's HEAD names.
    isDefault: bool = false,
    /// Marked "Not published" (`texts.not_published`) where false; true for every other row, and
    /// for every row of a repository with no remote.
    published: bool = true,
    /// Marked "Fully merged" (`texts.fully_merged`): the local branch is fully merged into the
    /// default one (`BranchTip.merged`) (docs/decisions.md).
    merged: bool = false,
    /// Marked "Stale" (`texts.stale`): the local branch's tip was committed six months or more
    /// before the model's time, as Tower marks a branch stale (docs/decisions.md).
    stale: bool = false,
    /// Marked "Behind parent" (`texts.behind_parent`): the branch the local branch is stacked on, if
    /// not the default one, has commits it lacks (`BranchTip.behindParent`)
    /// (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
    behindParent: bool = false,
    /// Another worktree of the repository has the local branch checked out, in words: "In wt-1",
    /// the last part of its folder, as the worktree list names it.
    worktree: ?[]const u8 = null,
    /// The local branch that tracks the remote's branch, in words: "Tracked by feature".
    trackedBy: ?[]const u8 = null,
    /// The history shows this branch.
    selected: bool = false,
    /// Commits dragged from the history may be dropped on the row, which picks them onto its
    /// branch: a local branch's row; a remote's, its branches' and a folder's take none.
    takesCommits: bool = false,
};

/// What frames a main view of a repository, which the model of each main view of a repository
/// carries as its `chrome`: the rows of the sidebar, the toolbar's buttons and the items of the Branch menu that
/// name a branch (docs/adr/index.md#0096).
pub const Chrome = struct {
    /// The rows of the sidebar, the main view's own area among them.
    sidebar: Sidebar,
    /// The repository that is open, by the name the list of repositories gives it: its alias, or
    /// the last part of its path. The toolbar's repository button shows it
    /// (docs/adr/index.md#0164).
    /// Null while none is open: after the current one was removed, until another opens; the
    /// button is shown all the same, and opens the list.
    repository: ?[]const u8 = null,
    remote: RemoteButton,
    /// The item of the Branch menu that merges the default branch into the current one, which
    /// names it: "Update from main" (docs/adr/index.md#0123).
    updateFromDefault: []const u8,
    /// Branch › Check Out (`branch.checkoutSelected`), which names the branch the history shows:
    /// "Check Out feature/login", of a remote's "Check Out origin/feature/login", or "Check Out
    /// Branch" while it shows none
    /// (docs/adr/index.md#0215).
    checkoutSelected: []const u8 = "",
    /// The items of Branch › Parent Branch, for the branch checked out; none on no branch
    /// (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
    parentBranches: []const BranchParentItem = &.{},
    /// Branch › Git-Flow › Finish of the branch checked out, which names it: "Finish Feature
    /// “login”…"; null where it is of no kind of git-flow's
    /// (docs/adr/0300-branches-follow-a-workflow.md).
    gitFlowFinish: ?[]const u8 = null,
    /// Branch › Push Branch (`branch.push.open`), which names the branch checked out: "Push Branch
    /// main…", or "Push Branch…" on no branch.
    pushBranch: []const u8 = "",
    /// The items of Repository › Remotes: the remotes of the repository open, by their names, in
    /// the status's order, each of which `remote.rename.open`, `remote.editUrl.open` and
    /// `remote.remove.open` carry; empty while it has none, and while none is open.
    remotes: []const []const u8 = &.{},
    /// The help of Back and Forward (`window.back`, `window.forward`), with the place each goes
    /// to along the window's trail: "Back to History", "Forward to feature/login"; the word alone
    /// where it goes nowhere.
    back: []const u8 = "",
    forward: []const u8 = "",
};

pub const ChangesModel = struct {
    notice: ?Notice = null,
    chrome: Chrome,
    /// Branch › and File › the items that act on the changed files selected, one or several, as
    /// their menu words them (`ChangedFileMenuModel.fileItems`); while none is, the item of each
    /// extension is none, and Ignore All Files of Its Extension, `ignore_extension_of_selected`,
    /// stands for them (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md).
    fileItems: FilesItems = .{},
    /// Branch › the items that track the changed file selected with Git LFS, and every file of its
    /// extension, as its menu words them (`ChangedFileMenuModel`); null while no changed file is
    /// selected, or none with an extension, and the items say `track_with_git_lfs` and
    /// `lfs_extension_of_selected`.
    lfs: ?[]const u8 = null,
    lfsExtension: ?[]const u8 = null,
    /// Branch › Ignore Folder (Add to .gitignore), the items of its submenu for the changed file
    /// selected, as its menu has them (`ChangedFileMenuModel.ignoreFolders`); none while no changed
    /// file in a folder is selected.
    ignoreFolders: []const FolderItem = &.{},
    /// Which branch the changes are on, in words: "Branch: main", "Rebasing topic" while a rebase of
    /// it waits, "On 4e99f16" on no branch.
    branchLabel: ?[]const u8 = null,
    /// The changed files the filter shows.
    files: ?[]const FileChange = null,
    /// How many files changed, in words, and how many of them show while the filter hides some:
    /// "12 changed files", "3 of 12 changed files".
    filesLabel: []const u8,
    /// The text of the filter, which the field shows.
    filter: []const u8 = "",
    /// An option of the filter is on, as the button that opens its popover shows it.
    filterOptionOn: bool = false,
    /// Why no file shows while the working tree has changes and the filter hides them all, in
    /// words: "None of the 12 changed files matches the filter". `changes.filter.clear` is
    /// offered meanwhile.
    filterHidesAll: ?[]const u8 = null,
    /// Whether the next commit includes every changed file that shows, none or some; off
    /// when none shows.
    includeAll: IncludeAll,
    diff: DiffArea,
    /// The title of the commit button: what a click commits, and where to.
    commitButton: []const u8,
    /// The options of the next commit that are on, which the button of their menu shows by the
    /// commit button (docs/adr/index.md#0171).
    commitOptions: CommitOptionsOn = .{},
    /// What the commit form amends while amend mode is on, in words: "Amending: Fix it"; null
    /// otherwise. `amend.stop` is offered meanwhile, and its control is worded `cancel_amend`.
    amending: ?[]const u8 = null,
    /// The commit just made, while it can be undone, in words: "Committed: Fix it".
    lastCommit: ?[]const u8 = null,
    banner: ?Banner = null,
    /// The list under the caret of a field of the commit form, of what completes the word being
    /// typed there; null while none shows (docs/decisions.md).
    completion: ?Completion = null,
    /// What the summary and the description say of the prefixes they complete: an issue, a commit
    /// and a changed file.
    completionHelp: CompletionHelp,
    /// The placeholders of the summary and of the description as the form holds them, in their
    /// order, which a shell draws as pills
    /// (docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md).
    summaryPlaceholders: []const Placeholder = &.{},
    descriptionPlaceholders: []const Placeholder = &.{},
    /// The placeholder a shell selects, with the focus in its field, after a template that holds
    /// one was picked, or a value of a placeholder before another; null where none is to be.
    selectPlaceholder: ?PlaceholderSelection = null,
    /// The field Co-Authors, which `commit.coAuthors.toggle` shows and hides; null while it is
    /// hidden (docs/decisions.md).
    coAuthors: ?CoAuthorsField = null,
};

/// The field Co-Authors of the commit form, as GitHub Desktop's: the people the next commit names
/// in its `Co-Authored-By` trailers, each a token, and the people offered for what is typed after
/// them.
pub const CoAuthorsField = struct {
    /// The co-authors, in the order they were added, each once.
    people: []const CoAuthor = &.{},
    /// The people the issues and the history name that what the shell reported typed finds, the
    /// closest first, 25 at most, as GitHub Desktop lists them: those with a name, the person
    /// committing and the co-authors left out. Empty while nothing is typed, and where nobody is
    /// found; `commit.coAuthors.pick` adds a row.
    offered: []const CoAuthor = &.{},
};

/// A placeholder of a text, `<#name#>`: `<#` and `#>` on one line, with a name between them that
/// is not empty and holds neither, which the person fills in or removes, as Xcode's are
/// (docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md). After its name it
/// may name the values it takes, each behind a `|`: `<#type|feat|fix#>`
/// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
pub const Placeholder = struct {
    /// Its bytes in the text, from its `<#` to after its `#>`, as each span of a text the core
    /// sends counts them: a shell that counts in UTF-16 turns them into its own offsets.
    span: TextSpan,
    /// What is between its marks up to the first `|`, which a pill shows alone: "optional scope",
    /// "type".
    name: []const u8,
    /// What is after its name, each behind a `|`, in their order, without the white space either
    /// side, an empty one and one there twice left out: "feat", "fix". A pill with values tells
    /// them from one without, and the commit form's `completion` lists them while it is selected.
    values: []const []const u8 = &.{},
};

/// A field of the commit form that holds placeholders.
pub const CommitMessageField = enum { summary, description };

/// The placeholder a shell selects after a template was picked, or a value of a placeholder before
/// another: the field it is in, which takes the focus, and its place among that field's
/// placeholders. It stays while the form holds what the pick set; a shell follows it once, the
/// first time it sees its `pick`.
pub const PlaceholderSelection = struct {
    field: CommitMessageField,
    place: u32,
    /// Which pick of the window it follows: a later pick has a higher number, the same template
    /// picked again too.
    pick: u64,
};

/// What a row of a completion list stands for: `keyword` a closing word before an issue, "Closes #";
/// `value` a value of the placeholder selected in the commit form, which `commit.placeholder.fill`
/// puts in its place (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
pub const CompletionKind = enum { issue, commit, file, person, keyword, value };

/// What the fields of a view that complete a word say of the prefixes they take, each prefix of
/// the field's and no other: a legend the shell shows by the fields, and a sentence, its tooltip
/// and the fields' help for VoiceOver.
pub const CompletionHelp = struct {
    /// Each prefix with its word, in the order the fields take them: `#` issue, `c:` commit.
    legend: []const CompletionPrefix,
    /// "Type # to complete an issue, c: a commit or \ a changed file".
    sentence: []const u8,
};

/// A prefix of the legend of `CompletionHelp`, which the shell draws as a key, and its word.
pub const CompletionPrefix = struct {
    /// "#", "c:", "\".
    prefix: []const u8,
    /// What it completes: "issue".
    word: []const u8,
};

/// What completes the word at the caret of a field of a view's form, as the shell reported it last
/// (`commit.complete`, `issue.complete`, `issue.new.complete`): after `#` an issue, after `c:` a
/// commit of the current branch, in the commit form after `\` a changed file, and in an issue's
/// text after `@` a person, the word starting the text, a line, or after a space or a tab. In the
/// commit form, the values of the placeholder selected, by `commit.placeholder.select` or by the
/// core's `selectPlaceholder`, and then of what is typed in its place, before any other
/// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
pub const Completion = struct {
    /// The field the caret is in.
    completionField: CompletionField,
    /// The word at the end of the text before the caret, its trigger with it, which a row
    /// replaces: "#wor"; of values, what is typed in the placeholder's place, empty while it is
    /// selected.
    word: []const u8,
    /// What completes it, the closest first, 25 at most, as GitHub Desktop lists them; never
    /// empty.
    items: []const CompletionItem,
    /// What VoiceOver says as a list of a placeholder's values opens, which it can't reach: its
    /// values joined by the language's "and", "feat, fix and docs"; empty for a list of another
    /// kind.
    spoken: []const u8 = "",
};

pub const CompletionItem = struct {
    kind: CompletionKind,
    /// What the row inserts in place of the word: an issue as a commit's message links it ("#40",
    /// "gh#40", "#2c41cac"), a commit's short sha, a changed file's path, a person's login on the default
    /// mirror's forge ("@ada"), else their name, else their e-mail address, a closing word and its
    /// `#` ("Closes #"), a value ("fix"), which the core inserts in its place.
    insert: []const u8,
    /// What the row says after it: an issue's title, a commit's summary, what a closing word does;
    /// of a person what the insert doesn't say, their name and e-mail address after a login ("Ada
    /// Lovelace <ada@example.com>"), their e-mail address after their name; empty for a file, a
    /// person inserted by their e-mail address and a value.
    detail: []const u8,
    /// What VoiceOver says of the row as it is selected, worded by the core as it makes the list:
    /// the insert and the detail ("#40, The diff compares by words"), the insert alone where the
    /// detail is empty.
    spoken: []const u8 = "",
    /// Whether a space follows what the row inserts: none after a closing word, so that the list of
    /// the issues opens at once after its `#`, nor after a value.
    spaced: bool = true,
    /// Whether what the row inserts is code: a path in an issue's text, which the editor sets as a
    /// code span, the Markdown keeps byte for byte, whatever spaces or markup the path holds.
    code: bool = false,
};

pub const CommitList = struct {
    loaded: u32,
    /// The first page; slice reads the others.
    items: []const CommitInfo,
    /// What the rows of the list `commits` are made of, as a number: the same in two events of a
    /// window only where every row loaded is the same, so a shell that holds the rows read reads
    /// them again only where it differs. Rows that are the same may have another one, where a
    /// minute passed or the history of a comparison changed. It is made of what `listed` makes
    /// the rows of: the commits listed and those of the history, every field of each, the commits
    /// selected, whether the repository has a remote, the tags that wait for a push, whether a
    /// comparison or another branch is shown, and the model's time (`view_models.commitsKey`).
    rowsKey: u64,
};

pub const CompareTab = enum { ahead, behind };

/// The comparison of the current branch with another, as the history shows it
/// (docs/adr/index.md#0116). While one is shown, the
/// history's list `commits` holds the commits of the tab shown.
pub const Compare = struct {
    comparing: bool,
    /// The branch compared with.
    compareBranch: ?[]const u8 = null,
    tab: CompareTab,
    /// The branches to compare with, every one but the current, as the branch list has them.
    branches: []const BranchItem = &.{},
    /// The title of the button that opens the list of the branches to compare with
    /// (`compareList.toggle`): "Compare: topic" while the branch `topic` is compared, "Compare"
    /// while none is.
    title: []const u8 = "",
    /// The tabs, with their counts: "Ahead (1)", "Behind (2)"; null while nothing is compared.
    aheadLabel: ?[]const u8 = null,
    behindLabel: ?[]const u8 = null,
    /// What the tab shown says while it lists no commit: "Your branch is up to date with the
    /// compared branch (main)"; null while it lists some, or nothing is compared.
    empty: ?[]const u8 = null,
    /// The button that brings the compared branch into the current one, as the strategy picked
    /// says it: "Create a merge commit".
    mergeButton: []const u8 = "",
    /// What it does: "This will merge 2 commits from feature-x into main", or "There will be 1
    /// conflicted file when merging feature-x into main"; null while it would bring nothing, and
    /// `compare.merge` is not offered.
    mergeStatus: ?[]const u8 = null,
    /// What git foresees of it, which the symbol before `mergeStatus` shows; null where it
    /// foresees nothing.
    mergePreview: ?MergePreview = null,
};

/// The view model of the list of the branches to compare with, which the history's button of the
/// comparison opens (`compareList.toggle`).
pub const CompareListModel = struct {
    /// The branches to compare with the filter shows: every one but the current while it has no
    /// text, else those whose name it matches, the closest first.
    branches: []const BranchItem = &.{},
    /// The branch compared, while one is.
    compared: ?[]const u8 = null,
    /// The text of the filter, which `compareList.filter` sets; empty for none.
    filter: []const u8 = "",
    /// The filter has a text that matches no branch: the list says so in the machine's words,
    /// "Sorry, I can't find that branch" (`texts.no_branch_found`).
    noneFound: bool = false,
    /// The branch Return in the filter compares with, as `compare.branch.select` does: the first
    /// the list shows, where the filter has a text but white space; null where Return picks none.
    returnPicks: ?[]const u8 = null,
};

/// What git foresees of a merge or a rebase of a branch picked, before it starts, as GitHub
/// Desktop's `ComputedAction` (docs/decisions.md, "A merge says beforehand whether it conflicts").
pub const MergePreview = enum {
    /// git is working it out: "Checking for ability to merge automatically…".
    loading,
    /// It brings the commits without a conflict.
    clean,
    /// Files will conflict.
    conflicts,
    /// It can't be done: the branches have no commit in common.
    unrelated,
};

pub const HistoryModel = struct {
    notice: ?Notice = null,
    chrome: Chrome,
    /// The items of the menu Commit whose words have values, for the commits selected, as the
    /// menu of a commit words them for its commit: Reorder counts the commits it moves, "Reorder
    /// Commit" with none or one selected, "Reorder 3 Commits…"; the item that deletes the tags of
    /// the one commit selected names them, and is null while it has none, or none or several are
    /// selected (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md).
    reorder: []const u8,
    deleteTag: ?[]const u8 = null,
    /// Squash counts the commits selected, two or more, "Squash 3 Commits…", else "Squash
    /// Commits…", as the menu of a commit selected words it (`commit.squash`).
    squash: []const u8,
    /// What the list lists, by name: the branch the sidebar selected, or of History the current
    /// branch, or for a detached HEAD "Detached at 4e99f16"
    /// (docs/adr/index.md#0215).
    title: []const u8 = "",
    /// The commits the list shows: the history of the current branch, of the branch the sidebar
    /// selected, or while a comparison is shown the commits of its tab, or those a search found.
    /// Null while the first page of the branch selected loads, or of a search.
    commits: ?CommitList = null,
    /// The commits selected, dragged, may be dropped over the first row, at the newest end, which
    /// moves them there: each can be written again, as a commit's `takesDrop` says of a drop on or
    /// under its row.
    takesDropAtTop: bool = false,
    /// How many lanes the graph of the commits listed has, the most a row of it reaches: the
    /// width of the column a shell draws it in. 0 while no graph is drawn: the graph is off, or
    /// the list is no whole history, a search's, a file's or a comparison's.
    graphLanes: u32 = 0,
    /// The graph is on (View › Show Commit Graph), and the commits' order, as View has them
    /// (docs/decisions.md, "The graph of the history").
    showsGraph: bool = true,
    order: CommitOrder = .date,
    /// How many commits the list shows, in words: "70 commits" of the history, or of the tab of the
    /// comparison shown (docs/adr/index.md#0144);
    /// "Loading…" while the first page of the branch selected loads; of a search, how many commits
    /// it found, "2 commits found", or "No commits found"; while the list shows one person's
    /// commits, "2 commits by Ada Lovelace", or "No commits by Ada Lovelace".
    commitsLabel: []const u8,
    /// The text of the search field, which `history.search` sets: while it holds one, the list
    /// shows the commits the search found, of the whole history listed; empty for none.
    search: []const u8 = "",
    /// While the list shows the commits that changed a file, its renames followed (`file.history`),
    /// what it is the history of: "History of src/app.zig", over the button that ends it
    /// (`fileHistory.end`); null while it shows every commit. One commit selected shows the diff of
    /// that file alone, and no list of its files.
    fileHistory: ?[]const u8 = null,
    /// While the list shows the commits of one person, their author (`history.author`), who it
    /// names: "Commits by Ada Lovelace", by the name of their commits found or loaded, else by the
    /// e-mail address asked for, which `history.author.clear` ends; null while it shows everyone's. It
    /// holds with the search's text and a file's history, and lists the commits each finds.
    authorFilter: ?[]const u8 = null,
    compare: ?Compare = null,
    /// The commit selected, when it is one and the list shows it.
    commit: ?CommitDetails = null,
    /// The files the selected commits change, as their diff without a file read them; null while
    /// the list doesn't show every commit selected, as are `filesLabel` and the diff.
    files: ?[]const CommittedFile = null,
    /// How many, in words: "3 changed files"; null while no commit is selected.
    filesLabel: ?[]const u8 = null,
    /// The diff of the selected file of the selected commits, or why there is none.
    diff: DiffArea,
    /// The commits moved by the keyboard and where they would go, while a move goes on; null
    /// otherwise.
    moving: ?Moving = null,
    /// The bar over the commits while the history shows the current branch and it is behind its
    /// parent, with the button Restack (`branch.restack`); null otherwise.
    behindParent: ?BehindParentBar = null,
};

/// The bar over the history of a branch behind its parent
/// (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
pub const BehindParentBar = struct {
    /// "feature/ui is 2 commits behind its parent feature/api."
    text: []const u8,
};

/// Commits moved by the keyboard in the history: the app core holds which and where, and a shell
/// draws the place and the hint
/// (docs/adr/index.md#0184).
pub const Moving = struct {
    /// The commits moved, newest first.
    shas: []const []const u8,
    /// Where they would go, as a drop into the list has it: right before the commit `sha`, so just
    /// under its row, or at the newest end, over the first row, without one. A shell draws it as
    /// the line a drag shows.
    place: MaybeSha,
    /// What is moved, in words: "Moving: Fix it", "Moving 3 commits". The buttons drawn with it
    /// are worded `move_here` (`reorder.drop`) and `cancel` (`reorder.cancel`).
    hint: []const u8,
};

/// A file of the selected commits or of the stash.
pub const CommittedFile = struct {
    path: []const u8,
    /// The folder it is in, with the slash after it; null at the top of the working tree.
    folder: ?[]const u8 = null,
    /// Its name without the folder.
    name: []const u8,
    kind: ChangeKind,
    /// Its diff is the one shown.
    selected: bool,
};

/// The commit selected in the history, as its details show it.
pub const CommitDetails = struct {
    sha: []const u8,
    /// The first characters of the sha.
    shortSha: []const u8,
    summary: []const u8,
    description: ?[]const u8 = null,
    /// The summary and the description as a shell draws them: in parts, text and the links in it,
    /// which make the whole text but for an address of an issue shown as its number; the
    /// description's are empty where it has none (`MessagePart`).
    summaryParts: []const MessagePart = &.{},
    descriptionParts: []const MessagePart = &.{},
    /// The button that shows the whole description or collapses it again, as GitHub Desktop's
    /// expander does: null while the description, collapsed, fits the box it is drawn in, which a
    /// shell measures and reports with `commitDescription.measured`, and where there is none.
    /// Collapsed, a shell draws the description in a box of a few lines that scrolls; expanded,
    /// whole. Selecting other commits collapses it.
    toggle: ?DescriptionToggle = null,
    /// The author's name and email apart, and the initials of the name, for an avatar
    /// (docs/adr/index.md#0105); null where the
    /// history doesn't know the author, and the initials where the name is blank.
    authorName: ?[]const u8 = null,
    authorEmail: ?[]const u8 = null,
    initials: ?[]const u8 = null,
    /// When it was written, in the author's time zone: "2026-11-17 14:03 +0100".
    date: ?[]const u8 = null,
    tags: []const []const u8,
    /// Its signature, as git checked it; null for a commit that is not signed, and until the
    /// diff of the commit without a file was read (docs/decisions.md).
    signature: ?SignatureLine = null,
};

/// A commit's signature as its details show it: a mark of how it stands, and words.
pub const SignatureLine = struct {
    standing: SignatureStanding,
    /// What git says of it: "Good signature", "Signed with a key that is not trusted".
    text: []const u8,
    /// By whom and with what: "Ada Lovelace <ada@example.com> · SSH key SHA256:…"; empty where git
    /// names neither.
    detail: []const u8,
};

/// How a signature stands, which its mark shows as Tower's does: green, yellow or red.
pub const SignatureStanding = enum {
    /// Good, by a key that is trusted.
    good,
    /// Good but not trusted, expired, or not checked.
    doubtful,
    /// Bad, or by a key that was revoked.
    bad,
};

/// A part of a commit's summary or description, as the details draw it: text, an address, or a
/// reference to what the window knows, as a run of an issue's text names one
/// (src/app/message.zig, docs/decisions.md). A click on an address sends `commit.link.open`, on an
/// issue `commit.link.issue`, each with the field and the part's place among the field's parts; on
/// a person `history.author` with their e-mail address, on a commit `commit.link.commit` with its
/// sha, on a file `commit.link.path` with its path.
pub const MessagePart = struct {
    text: []const u8,
    /// The address of the web the part links to, which opens in the default browser; empty for
    /// none.
    link: []const u8 = "",
    /// What the part refers to: an issue of the area Issues, a person, a file of HEAD, a commit.
    reference: ReferenceKind = .none,
    /// What a click on the reference sends: the issue's id, the person's e-mail address, the
    /// path of the file, the commit's sha; empty for none.
    refersTo: []const u8 = "",
    /// Its help: the address, the title of the issue, the person's e-mail address, the commit's
    /// summary; null for text and a file.
    help: ?[]const u8 = null,
};

/// The button of a commit's description, which sends `commitDescription.toggle`.
pub const DescriptionToggle = struct {
    /// The description is shown whole.
    expanded: bool,
    /// Its help: "Expand", "Collapse".
    help: []const u8,
    /// What VoiceOver says of it: "Expand commit description", "Collapse commit description".
    label: []const u8,
};

/// The view model of the menu of a commit. Its other items are texts of the machine.
pub const CommitMenuModel = struct {
    /// The item that starts moving commits by the keyboard (`commit.reorder`): "Reorder Commit"
    /// for the commit of the menu, "Reorder 3 Commits…" for the commits selected where it is one
    /// of them and each can be written again.
    reorder: []const u8,
    /// The item that squashes the commits selected into the commit of the menu (`commit.squash`):
    /// "Squash 3 Commits…" where it is one of two or more selected, else "Squash Commits…".
    squash: []const u8,
    /// The item that deletes the commit's tags: "Delete Tag v1.0", "Delete Tags v1 and v2"; null for
    /// a commit without one. It sends `tag.delete`.
    deleteTag: ?[]const u8 = null,
    /// For a commit with more than one tag, an item per tag that deletes that one: it sends
    /// `tag.deleteOne` with the tag (docs/adr/index.md#0123).
    deleteTags: []const TagItem = &.{},
    /// An item per tag of the commit that exports the files of that tag: "Export v1.0 as ZIP…". It
    /// sends `tag.exportZip` with the tag.
    exportTags: []const TagItem = &.{},
    /// The item that lists the commits of the commit's author alone: "Show Commits by Ada
    /// Lovelace". It sends `history.author` with `author`. Null where the author is not known, and
    /// while the history lists that person's commits already.
    authorCommits: ?AuthorItem = null,
};

/// An item of a menu that shows the commits of one person: the e-mail address its action carries,
/// and the item's words.
pub const AuthorItem = struct {
    author: []const u8,
    /// "Show Commits by Ada Lovelace".
    title: []const u8,
};

/// The view model of the menu of a local branch. Its other items are texts of the machine.
pub const BranchMenuModel = struct {
    /// The items of its submenu Parent Branch (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
    parents: []const BranchParentItem = &.{},
    /// Its item Finish of git-flow, which names the branch: "Finish Feature “login”…"; null for a
    /// branch of no kind of git-flow's (docs/adr/0300-branches-follow-a-workflow.md).
    gitFlowFinish: ?[]const u8 = null,
    /// Its item Push Branch, which names the branch, as Tower's menu of a branch does: "Push Branch
    /// feature/login…" (`branch.push.open`).
    pushBranch: []const u8 = "",
};

/// An item of the submenu Parent Branch: None, then each local branch the branch can be stacked
/// on, the parent it is on checked. It sends `branch.parent.set` with the branch and `parent`.
pub const BranchParentItem = struct {
    /// The branch the item stacks.
    branch: []const u8,
    /// The branch the item stacks it on; null for None.
    parent: ?[]const u8 = null,
    /// "None", "feature/api".
    title: []const u8,
    checked: bool = false,
};

/// An item of a menu that acts on one tag: the tag its action carries, and the item's words.
pub const TagItem = struct {
    tag: []const u8,
    /// "Delete Tag v1.0", "Export v1.0 as ZIP…".
    title: []const u8,
};

/// The area Stashed Changes: every stash of the repository, newest first, as `git stash list`
/// has them, the current branch's marked, and the stash selected with its files and the diff of
/// the file selected (docs/adr/0309-every-stash-of-the-repository-is-listed.md). A row sends
/// `stash.entry.select` with its commit.
pub const StashModel = struct {
    notice: ?Notice = null,
    chrome: Chrome,
    /// The stashes, newest first.
    rows: []const StashRow = &.{},
    /// What the rows are, as a number: rows that are the same have the same key, so a shell that
    /// drew them draws them again only where it changed.
    rowsKey: u64 = 0,
    /// The stash selected, as its row says it, which the detail shows over Restore and Discard;
    /// null while the repository holds none.
    selected: ?StashRow = null,
    /// The files the stash selected holds, and how many in words, as the history says a commit's;
    /// null until they are read.
    files: ?[]const CommittedFile = null,
    filesLabel: ?[]const u8 = null,
    /// The diff of the selected file of the stash, or why there is none.
    diff: DiffArea,
};

/// A stash of the list of Stashed Changes.
pub const StashRow = struct {
    /// Its commit, which `stash.entry.select` sends.
    sha: []const u8,
    /// What it holds: the message it was made with, "Draft the menu"; the commit it was made on,
    /// "1234567 Add the menu", for a plain `git stash`; `texts.stashed_changes` for one GitDesk
    /// or GitHub Desktop made.
    message: []const u8,
    /// The branch it was made on, "main"; `texts.detached_head` for a detached HEAD.
    branch: []const u8,
    /// When it was made, as the history says when a commit was: "3 hours ago", from seven days on
    /// the date.
    date: []const u8,
    /// It is the current branch's stash, the one Stash All Changes made, which the row marks
    /// `texts.this_branch`.
    ofBranch: bool = false,
    selected: bool = false,
};

/// The area Reflog: where HEAD was, the newest entry first, and the entry selected
/// (docs/decisions.md). A row sends `reflog.entry.select` with its place, and its menu
/// `reflog.entry.contextMenu` with its commit.
pub const ReflogModel = struct {
    notice: ?Notice = null,
    chrome: Chrome,
    /// The entries, newest first; null until the reflog of the working tree open was read.
    rows: ?[]const ReflogRow = null,
    /// What the rows are, as a number: rows that are the same have the same key, so a shell that
    /// drew them draws them again only where it changed.
    rowsKey: u64 = 0,
    /// How many entries the list shows, in words: "12 entries"; "Loading…" while the first read
    /// runs; `texts.no_reflog_entries` with none.
    count: []const u8,
    /// The commit of the entry selected, as the history's details show one; null while none is.
    commit: ?CommitDetails = null,
    /// What moved HEAD to the entry selected, and when: "reset: moving to HEAD~1 · 3 hours ago";
    /// null while none is.
    moved: ?[]const u8 = null,
    /// The files the commit of the entry selected changes, as the history lists a commit's, and
    /// how many in words; null until its diff without a file is read, and while none is selected.
    files: ?[]const CommittedFile = null,
    filesLabel: ?[]const u8 = null,
    /// The diff of the file selected of the commit, or why there is none, as the history's.
    diff: DiffArea = .nothingSelected,
    /// What the detail says while no entry is selected: `texts.no_reflog_entry_selected`.
    placeholder: []const u8,
};

/// An entry of the reflog as its row shows it.
pub const ReflogRow = struct {
    /// Its place: 0 for the newest, `HEAD@{0}`, which `reflog.entry.select` sends.
    entry: u32,
    /// The commit HEAD was at, which its menu names.
    sha: []const u8,
    /// What moved HEAD there, in git's words: "checkout: moving from main to topic".
    subject: []const u8,
    /// The commit's short sha and summary, and how long ago HEAD moved there:
    /// "4e99f16 Fix it · 3 hours ago", in the words of the history's bylines (`texts.byline`).
    byline: []const u8,
    /// The initials of the commit's author, for an avatar; null where the name is not known.
    initials: ?[]const u8 = null,
    /// The tags of the commit.
    tags: []const []const u8 = &.{},
    selected: bool = false,
};

/// The area Refs: every ref read, HEAD first, then a group of each namespace the refs are under,
/// narrowed by the search (docs/decisions.md). A row of the list `refs` sends what its `shows`
/// says, and its menu `ref.contextMenu` with its full name.
pub const RefsModel = struct {
    notice: ?Notice = null,
    chrome: Chrome,
    /// The text of the search field, as `refs.search` set it; empty for none.
    search: []const u8 = "",
    /// How many refs the list shows, in words: "12 refs", "3 of 12 refs" while a search narrows
    /// it; "Loading…" while the first read runs; `texts.no_refs` with none.
    count: []const u8,
    /// How many rows the list `refs` has, the headings of the groups among them; null until the
    /// refs were read.
    rows: ?u32 = null,
    /// What the rows are, as a number: rows that are the same have the same key, so a shell that
    /// read them reads them again only where they changed.
    rowsKey: u64 = 0,
    /// What the list says while the search finds no ref: "No refs match “main”"; null else.
    noMatch: ?[]const u8 = null,
};

/// A row of the list `refs`: the heading of a group, or a ref of it.
pub const RefRow = struct {
    /// A heading's namespace, `refs/heads/`, which its refs are under; `refs/` for those right
    /// under it, as `refs/stash`. Null for a ref's row.
    group: ?[]const u8 = null,
    /// A heading's count of the refs it shows, in words: "3 refs"; empty for a ref's row.
    count: []const u8 = "",
    /// The row of a ref's heading, by its place in the rows; null for a heading and for HEAD.
    parent: ?u32 = null,
    /// A ref's full name, `refs/heads/main` or `HEAD`, which its menu sends; empty for a heading.
    ref: []const u8 = "",
    /// A ref's name under its group's namespace: `main`, `origin/main`, `HEAD`.
    name: []const u8 = "",
    /// The short SHA of the object it points at; empty where it points at none.
    sha: []const u8 = "",
    /// The kind of that object where it is no commit, as git names it: "tag", "tree" or "blob";
    /// empty for a commit and for none.
    kind: []const u8 = "",
    /// The ref a symbolic one names: `refs/heads/main`; empty for another.
    target: []const u8 = "",
    /// The subject of the commit it leads to, an annotated tag's through the tag; empty where it
    /// leads to none.
    subject: []const u8 = "",
    /// What a click on the row shows: a local branch's history (`branch.show` with `branch`), a
    /// remote's branch's (`remoteBranch.show` with `remote` and `branch`), a tag's commit selected in
    /// the history (`ref.commit.select` with `commit`); nothing for another ref and a heading.
    shows: RefShows = .nothing,
    branch: []const u8 = "",
    remote: []const u8 = "",
    /// The full SHA of the commit a tag leads to.
    commit: []const u8 = "",
};

/// What a click on a row of the area Refs shows (`RefRow.shows`).
pub const RefShows = enum { nothing, branch, remoteBranch, commit };

/// The area Issues: the list of the issues the filter shows, and the issue selected
/// (docs/adr/0286-issues-are-an-area-of-the-window.md). The list's controls send `issues.search`,
/// `issues.state`, `issues.label` and `issues.author`, a row and an issue the detail names
/// `issue.select`.
pub const IssuesModel = struct {
    notice: ?Notice = null,
    chrome: Chrome,
    /// What the list lists: "Issues" (`texts.issues`), or the name of the milestone the sidebar
    /// selected.
    title: []const u8,
    /// The text of the search field: a row shows an issue whose title holds it, whatever the case
    /// of its letters, or whose id starts with it, with a `#` before it or not.
    search: []const u8 = "",
    /// Which issues the list shows, Open or Closed (`IssueState.text`).
    state: IssueState = .open,
    /// How the issues the filter shows are laid out, as a list (`rows`), as a board (`columns`) or
    /// as a graph (`graph`), which `issues.layout` changes: a choice of the window, kept while it
    /// is open, whatever repository it opens, and saved with it at a quit, as the start opens it
    /// again; the item of View that names it is checked.
    layout: IssuesLayout = .list,
    /// Whether the detail of the issue selected is hidden beside the board or the graph, which
    /// then takes the whole width: a choice of the window that `issues.detail.toggle` changes and
    /// `issue.open` of a card ends, kept and saved as the layout is. The list shows its detail
    /// whatever it is.
    detailHidden: bool = false,
    /// The title of View's item that sends `issues.detail.toggle`, and the help of the board's
    /// button that does: "Hide Issue Details", "Show Issue Details" while it is hidden.
    detailToggle: []const u8,
    /// Whether the graph shows the commits and the people the issues name, View's checked items
    /// Show Commits and Show People (`texts.show_commits`, `texts.show_people`), which send
    /// `issues.commits.toggle` and `issues.people.toggle` while the graph is the layout: choices of
    /// the window, off in a new one, kept and saved as the layout is.
    showCommits: bool = false,
    showPeople: bool = false,
    /// The order of the layout shown: of the list's rows, a milestone's too, among the top ones and
    /// each parent's sub-issues among themselves, which the graph's issues follow; or of the cards
    /// of each column of the board, Manual until the person chooses another. The list and the
    /// board have their own, a choice of the window, kept and saved as the layout is. Its control
    /// checks the direction of each criterion, worded by `IssueCriterion.natural` and
    /// `IssueCriterion.reversed`, which `issues.sort.reversed` and `issues.sort.then.reversed`
    /// change, the second's while there is one.
    order: IssueOrder = .{},
    /// The criteria the layout shown is sorted by first, each, in their order, the one it is
    /// selected: `issues.sort` sends one.
    sortBy: []const IssueCriterionItem = &.{},
    /// The criteria the issues equal by the first are sorted by, each but the first's, the one
    /// they are selected: `issues.sort.then` sends one. Before them, `texts.none` sends it with
    /// none, and is checked while there is no second.
    thenBy: []const IssueCriterionItem = &.{},
    /// Why a card of the board lands not in a gap of its own column outside those of `IssueCard.lands`,
    /// as git-native-issuez's board says it: "Sort by Manual to reorder cards"; null where the
    /// board is sorted by Manual first, and a card lands in every gap of its column.
    reorderRefused: ?[]const u8 = null,
    /// The items of the menu Label (`texts.label`), the labels the issues have, by their names;
    /// a row names its labels by their places here. Its first item, `texts.all_labels`, sends
    /// `issues.label` with none, and is checked while no label is.
    labels: []const LabelItem = &.{},
    /// The items of the menu Author (`texts.author`), the people who wrote the issues, each
    /// e-mail address once, by their names and then their addresses. Its first item,
    /// `texts.all_authors`, sends `issues.author` with none, and is checked while no author is.
    authors: []const IssueAuthorItem = &.{},
    /// The issues the filter shows, a sub-issue under its parent where the filter shows that, and
    /// at the top where it doesn't; null until the issues of the working tree open were read.
    rows: ?[]const IssueRow = null,
    /// The board, while it is the layout and the issues of the working tree open were read: a
    /// column per workflow state, in their order, then done work; empty otherwise. The search, the
    /// state, the label and the author filter it as they filter the list. A card dropped sends `issue.move`.
    columns: []const IssueColumnItem = &.{},
    /// The graph, while it is the layout and the issues of the working tree open were read; null
    /// otherwise. The filter narrows it as it narrows the list.
    graph: ?IssueGraphModel = null,
    /// How many issues the list shows, in words: "3 open issues"; "Loading…" while the first read
    /// runs, and empty where it failed, which the notice says.
    rowsLabel: []const u8,
    /// What the list says while it shows no row, though the repository has issues: "No open
    /// issues", "No issue matches the filter"; null while it shows some, and while it has none.
    empty: ?[]const u8 = null,
    /// The line under the list of how many issues are not pushed to the remote, "3 issues not
    /// pushed"; null while all are, and where the repository has no remote.
    notPushed: ?[]const u8 = null,
    /// The line under it of how many issues git-native-issuez could not merge by itself, which
    /// `git issue` resolves: "2 issues could not be merged by themselves: resolve them with git
    /// issue"; null while there are none. The toolbar's Sync Issues (`issues.sync`) merges the
    /// remote's issues and pushes them.
    unmerged: ?[]const u8 = null,
    /// The issue selected, while the issues that were read hold it.
    issue: ?IssueDetails = null,
    /// The list under the caret of the description edited in the detail or of its comment, of
    /// what completes the word being typed there; null while none shows (docs/decisions.md).
    completion: ?Completion = null,
    /// What the description edited and the comment field say of the prefixes they complete: an
    /// issue, a commit, a changed file and a person.
    completionHelp: CompletionHelp,
    /// What the detail says while no issue is selected: "No issues yet" (`texts.no_issues_yet`)
    /// where the repository has none, else "No issue selected" (`texts.no_issue_selected`); null
    /// while one is, and while the issues are not read.
    placeholder: ?[]const u8 = null,
    /// The detail offers New Issue… (`issue.new.open`) under its placeholder: the issues were read
    /// and the repository has none.
    offersNewIssue: bool = false,
};

/// A criterion the control of the list's order offers (`IssuesModel.sortBy`,
/// `IssuesModel.thenBy`), worded by `IssueCriterion.text`.
pub const IssueCriterionItem = struct {
    criterion: IssueCriterion,
    /// The list is sorted by it there: the item is checked.
    selected: bool,
};

/// A label as a menu of labels lists it: the menu Label over the list, the picker of the labels of
/// the issue selected, and the field of New Issue.
pub const LabelItem = struct {
    name: []const u8,
    /// The list shows the issues with this label alone, the issue selected has it, or the field
    /// holds it: the item is checked.
    selected: bool,
};

/// A person who wrote issues, as the menu Author lists them: by their e-mail address, which tells
/// one from another, and the name the newest of their issues gives.
pub const IssueAuthorItem = struct {
    name: []const u8,
    email: []const u8,
    /// The list shows the issues this person wrote alone: the item is checked.
    selected: bool,
};

/// An issue as a row of the list shows it, in the order the rows show, a parent before its
/// sub-issues. A shell draws the rows under a parent as a folder of branches draws its own, and
/// keeps which are open as it keeps those (`Sidebar.repository`).
pub const IssueRow = struct {
    /// What `issue.select` names it by.
    id: []const u8,
    /// Its short id, which the row shows under its title: "a1b2c3d".
    shortId: []const u8,
    /// Its ids on the forges the repository mirrors its issues to, which the row shows after the
    /// short id: "gh#40, codeberg#7"; null where it has none.
    forgeIds: ?[]const u8 = null,
    title: []const u8,
    state: IssueState,
    /// Its labels, by their places in `IssuesModel.labels`.
    labels: []const u32 = &.{},
    /// The row of its parent, by its place in the rows; null for a row at the top.
    parent: ?u32 = null,
    /// How many rows it is under: 0 at the top.
    depth: u32 = 0,
    /// Rows of its sub-issues follow it: it opens and closes as a folder.
    folder: bool = false,
    /// How many of its sub-issues are done, of how many, the filter showing them or not: "1/3";
    /// null where it has none.
    progress: ?[]const u8 = null,
    /// An open issue blocks it: the row is marked "Blocked" (`texts.blocked`).
    blocked: bool = false,
    /// It is the issue selected.
    selected: bool = false,
};

/// A column of the board: the open issues in a workflow state, or done work, last.
pub const IssueColumnItem = struct {
    /// The workflow state's name, as git's config or an issue names it: "in-progress"; "Done"
    /// (`texts.done_work`) for done work.
    name: []const u8,
    /// It is done work's: a card dropped there is closed, and one taken out of it open again.
    done: bool = false,
    /// How many cards it shows.
    count: u32,
    /// The issues the filter shows in it, in the board's order (`IssuesModel.order`), where Manual
    /// is the order the person gave them (`Issue.rank`): those with a key by their keys, then those
    /// without, the oldest made first. A card moved shows at its place while its write runs, and
    /// where it was once the write failed.
    cards: []const IssueCard = &.{},
    /// What it says while it shows no card: "Done work is hidden" (`texts.done_work_hidden`) for
    /// done work while the filter shows the open issues, "Open work is hidden"
    /// (`texts.open_work_hidden`) for a workflow state while it shows the closed ones, and else
    /// "No issues" (`texts.no_cards`); null while it shows some.
    empty: ?[]const u8 = null,
    /// A card of another column lands in it: false for a workflow state git's config names not,
    /// which only an issue is in (past `Issues.configuredStates`), as git-native-issuez's board takes no
    /// card there; its own cards move within it all the same.
    takesCards: bool = true,
};

/// An issue as a card of the board shows it.
pub const IssueCard = struct {
    /// What `issue.select` and `issue.move` name it by.
    id: []const u8,
    /// Its short id, and its ids on the forges, as a row shows them.
    shortId: []const u8,
    forgeIds: ?[]const u8 = null,
    title: []const u8,
    state: IssueState,
    /// Its labels, by their places in `IssuesModel.labels`.
    labels: []const u32 = &.{},
    /// Who it is assigned to, in their order, in a line, as the card shows them, apart by the
    /// language's separator, each by the login of the default mirror's forge where the issues read
    /// know it, else by the part of the e-mail address before its `@`, as git-native-issuez's board
    /// names them: "@ada, @grace"; null where it is assigned to no one.
    assigned: ?[]const u8 = null,
    /// How many of its sub-issues are done, of how many, as a row says them.
    progress: ?[]const u8 = null,
    /// An open issue blocks it: the card is marked "Blocked" (`texts.blocked`).
    blocked: bool = false,
    /// It is the issue selected.
    selected: bool = false,
    /// Where it lands not, as git-native-issuez closes and opens issues: done work, while an
    /// issue under it is open; and a workflow state's column, while it is done and an issue above
    /// it is closed.
    staysOpen: bool = false,
    staysDone: bool = false,
    /// The gaps of its column a drop of it lands in, which reorders it, as git-native-issuez's
    /// board reorders cards: every gap where the board is sorted by Manual first; those around the
    /// cards of its group where it is sorted by Manual second, the cards equal to it by the first
    /// criterion; and none, null, where it is sorted by Manual in neither, or bottom first. A drop
    /// in another gap of the column is refused (`IssuesModel.reorderRefused`).
    lands: ?IssueGaps = null,
    /// The gaps of its column a drop of it in leaves it where it is, which moves nothing and is
    /// refused not: the one above it and the one under it, also where the filter hides cards
    /// between it and the card shown beside it.
    stays: IssueGaps,
    /// Move Up and Move Down: the `issue.move` that puts it right above the card over it, and
    /// right under the card under it, in its column; null where that gap is not one it lands in.
    up: ?params.IssueMoveChoice = null,
    down: ?params.IssueMoveChoice = null,
    /// The columns of the board it can be moved to, as Move to of its context menu offers them and
    /// a drag of it to another column lands: one per column, in the board's order, as
    /// `IssueDetails.workflowStates` has them for the issue selected, its own checked and with no
    /// move, and none for one it lands not in.
    targets: []const WorkflowOption = &.{},
};

/// Gaps of a column of the board, the first and the last, by their places: 0 above its first
/// card, and the number of its cards under its last.
pub const IssueGaps = struct {
    first: u32,
    last: u32,
};

/// The graph of the issues the filter shows, laid out on a grid by the core
/// (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md): the cells, the frames and the
/// lines of `layout`, and the card of each of its nodes, which a shell draws in its cell. The
/// core names no size: a shell gives a cell, a gap and a track their points.
pub const IssueGraphModel = struct {
    layout: IssueGraph,
    /// The card of each node of `layout.nodes`, at its place there.
    cards: []const IssueGraphCard = &.{},
    /// The heading over the issues no relation joins, from the row `layout.notRelated`: "Not
    /// related" (`texts.not_related`).
    notRelated: []const u8,
    /// The legend in the corner of the canvas: each kind of line the graph draws, with its words,
    /// the blockers and what a text names, then the commits and the people while they show.
    legend: []const IssueGraphLegendItem = &.{},
    /// What VoiceOver reads of each line of `layout.edges`, at its place there: the card it goes
    /// from, the legend's words of its kind and the card it goes to, each card by its title, or its
    /// short id where it has none, apart by the language's separator: "Read the relations, Blocks,
    /// Cards stand on a grid".
    spoken: []const []const u8 = &.{},
};

/// A node of the graph as its card shows it.
pub const IssueGraphCard = struct {
    kind: IssueGraphNodeKind,
    /// What a click on it sends: of an issue, its id, which `issue.select` and `issue.open` name;
    /// of a commit, its sha as `IssueGraphNode.id` has it, which `issue.commit.select` names and
    /// the history shows selected; of a person, their e-mail address, which `issue.person.show`
    /// names and the area Authors shows the page of.
    id: []const u8,
    /// Of an issue, its short id; of a commit, the first characters of its sha; of a person, their
    /// login on the default mirror's forge, "@grace", where the issues read know it, else empty.
    shortId: []const u8,
    /// Of an issue, its title; of a commit, its summary, empty where the window knows not the
    /// commit; of a person, their name, as the newest issue or comment they wrote gives it, else
    /// their e-mail address.
    title: []const u8,
    /// Of an issue: Open or Closed; its workflow state, which a card zoomed out shows beside its
    /// short id, null for one that is done; how many of its sub-issues are done, as a row says
    /// it; and whether an open issue blocks it. Of a commit and a person, open and none.
    state: IssueState = .open,
    workflow: ?[]const u8 = null,
    progress: ?[]const u8 = null,
    blocked: bool = false,
    /// It is the issue selected, whose lines show strong and the others dim.
    selected: bool = false,
    /// Of a person, the initials of their name, for an avatar, as an author's row has them: "GH"
    /// of "Grace Hopper"; null where no issue nor comment gives their name, and of an issue and a
    /// commit.
    initials: ?[]const u8 = null,
};

/// A kind of line as the legend of the graph names it: "Blocks", "Names", "Commit", "Person".
pub const IssueGraphLegendItem = struct {
    kind: IssueGraphEdgeKind,
    text: []const u8,
};

/// An issue the detail names, as Parent, Blocked by and Blocks list it: a link that sends
/// `issue.select` with its id.
pub const IssueLink = struct {
    id: []const u8,
    shortId: []const u8,
    title: []const u8,
    state: IssueState,
};

/// A comment on an issue, as the detail shows it, oldest first.
pub const IssueCommentItem = struct {
    author: []const u8,
    /// When it was written, as the history words a commit's time as of the model's time: "3 hours
    /// ago", and from seven days on the date in the author's time zone: "2026-11-17 14:03".
    date: []const u8,
    /// As it was written, in Markdown, for a shell that draws it as text.
    text: []const u8,
    /// `text` read as a document, for a shell that draws it styled
    /// (docs/adr/0303-an-issues-text-is-a-document-read-from-markdown.md).
    document: Document = .{},
};

/// A commit related to the issue selected, as the detail lists it.
pub const IssueCommitItem = struct {
    sha: []const u8,
    /// The first characters of the sha.
    shortSha: []const u8,
    summary: []const u8,
    /// Who wrote it, and when, as the history words a commit's time; empty where the history
    /// doesn't know the author.
    author: []const u8,
    date: []const u8,
    /// The issue was closed with it, as its `Fixed-By` says: the row says so (`fixed_by`).
    fixes: bool = false,
};

/// The detail's button that closes the issue selected or opens it again.
pub const IssueStateButton = struct {
    /// What a click does: `issue.close` while the issue is open, `issue.reopen` while it is closed,
    /// each offered as its condition says.
    action: IssueStateAction,
    /// "Close Issue", "Reopen Issue".
    title: []const u8,
};

/// What the detail's button of an issue's state does to it.
pub const IssueStateAction = enum { close, reopen };

/// The issue selected, as the detail shows it. The titles of its fields are the machine's texts:
/// `labels`, `issue_refs`, `milestone`, `parent_issue`, `blocked_by` and `blocks`.
pub const IssueDetails = struct {
    id: []const u8,
    shortId: []const u8,
    /// Its ids on the forges the repository mirrors its issues to, which the detail shows after the
    /// short id: "gh#40, codeberg#7"; null where it has none.
    forgeIds: ?[]const u8 = null,
    title: []const u8,
    /// Open or Closed (`IssueState.text`).
    state: IssueState,
    /// The button that closes it or opens it again, as its state has it.
    stateButton: IssueStateButton,
    /// Its workflow state, as git's config or the issue names it: "in-progress"; null for one that
    /// is done.
    workflow: ?[]const u8 = null,
    /// The columns of the board it can be moved to, in the board's order, the one it is in checked,
    /// as the pop-up of its workflow state and Issue › Move to offer them, in the list as on the
    /// board; a move of it that runs shows it in the column it goes to.
    workflowStates: []const WorkflowOption = &.{},
    /// The name of the column of `workflowStates` it is in, as the pop-up of its workflow state
    /// shows its choice: its workflow state, "Done" (`texts.done_work`) for one that is done.
    column: []const u8,
    /// Who wrote it, and when, as the history words a commit's time as of the model's time: "3
    /// hours ago", and from seven days on the date in their time zone: "2026-11-17 14:03".
    author: []const u8,
    date: []const u8,
    /// Its labels, by their places in `IssuesModel.labels`.
    labels: []const u32 = &.{},
    /// The items of the picker of its labels: every label of `IssuesModel.labels`, in its order,
    /// the issue's checked; `issue.label.toggle` sends one by its place.
    labelOptions: []const LabelItem = &.{},
    /// The branches and tags it is about, in their order, which a shell draws after its labels.
    refs: []const AboutRefItem = &.{},
    /// The name of its milestone; null for none.
    milestone: ?[]const u8 = null,
    parent: ?IssueLink = null,
    /// The issues that block it, and those it blocks, in the list's order.
    blockedBy: []const IssueLink = &.{},
    blocks: []const IssueLink = &.{},
    /// The text under its title, as it was written, in Markdown; empty for none.
    description: []const u8 = "",
    /// `description` read as a document, for a shell that draws it styled
    /// (docs/adr/0303-an-issues-text-is-a-document-read-from-markdown.md).
    document: Document = .{},
    comments: []const IssueCommentItem = &.{},
    /// The commits of the history of the branch checked out related to it: first the one its
    /// `Fixed-By` names, then, newest first, those whose message names it as a link of a commit's
    /// message does, by its id or its id on a forge. A shell draws them as the last of its fields,
    /// titled `issue_commits`, which it leaves out where there are none; a click on one sends
    /// `issue.commit.select` with its sha, which selects it in the history.
    commits: []const IssueCommitItem = &.{},
    /// The title and the description are edited in place: the form `IssueForm` holds the title
    /// typed and the description's document, `issue.title.save` and `issue.description.save` write
    /// it, and `issue.text.cancel` ends the edit. A title the form says is wrong is not saved:
    /// `issue.title.save` is withheld with the field's error as its reason.
    editingTitle: bool = false,
    editingDescription: bool = false,
    /// While the description is edited, after a write of it failed as another edited it since it
    /// was read: what the detail says over it, "The description changed since you began…".
    /// `description` is the text as it is now, and the field keeps the document edited; a save
    /// writes that over the text shown. A field whose document is as it was read, nothing in it
    /// edited, takes the description as it is now.
    descriptionChanged: ?[]const u8 = null,
    /// What its fields offer, each of which writes as it is picked: the open milestones, its own
    /// checked (`issue.milestone`); the issues it can be a sub-issue of, none under it, and none
    /// that is done or under one that is where it is open, that match the form's `parentSearch`
    /// (`issue.parent`); and the issues that can block it, none it blocks, itself or through
    /// others, that match `blockedBySearch` (`issue.blockedBy`). Its labels are picked of
    /// `IssuesModel.labels` (`issue.labels`), and the branches and tags it is about of those that
    /// match `refsSearch` (`issue.refs`).
    milestones: []const MilestoneOption = &.{},
    refPicker: RefPicker,
    parentPicker: IssuePicker,
    blockerPicker: IssuePicker,
};

/// A field that picks the branches and tags an issue is about by some characters of a name typed
/// in its search field, a field of the form of its view: the repository's that match what is
/// typed, the closest first, which a pick adds and takes away. The repository's are those the
/// issues were read with (`Issues.refs`): every local branch, remote's branch and tag. A name with
/// a comma is not offered: git-native-issuez refuses it among several, and reads it back alone as
/// the names between its commas.
pub const RefPicker = struct {
    /// The names it can take whose characters hold those typed in their order, the closest first, as
    /// a field that finds an issue ranks a title (`IssuePicker.matches`); every one, while nothing is
    /// typed: the local branches, then the remotes' branches, then the tags, each by its name, then
    /// the names picked the repository has none of.
    /// One picked is named as the field holds it: a name the issue gives as its whole ref,
    /// `refs/tags/v1`, is that ref's row.
    matches: []const RefMatch = &.{},
    /// What the list says while it lists nothing: "No branch or tag matches" where something is
    /// typed, else "No branch or tag can be picked"; null while it lists one.
    empty: ?[]const u8 = null,
};

/// A branch or a tag a field that picks them lists.
pub const RefMatch = struct {
    /// As git takes it: `main`, `origin/main`, `v1.0`; as the field holds it where it is picked.
    name: []const u8,
    /// What the repository has of that name; null for a name picked it has none of.
    kind: ?RefKind = null,
    /// The repository has no branch or tag of that name, a name picked: what its help says, as
    /// `AboutRefItem.missing` does; null where `kind` names what it has.
    missing: ?[]const u8 = null,
    /// The field holds it: the row is checked.
    picked: bool = false,
};

/// A branch or a tag the issue selected is about, as the detail shows it.
pub const AboutRefItem = struct {
    /// As the issue names it: `main`, `refs/tags/v1`.
    name: []const u8,
    /// The repository has no branch or tag of that name, as the issues were read
    /// (`AboutRef.there`): what its help says, "No branch or tag of this name is in the
    /// repository", and the shell draws it dimmed; null where it has one.
    missing: ?[]const u8 = null,
};

/// A field that finds an issue by some characters of its title or of its short id, typed in its
/// search field, a field of the form of its view: the issues it can take that match what is typed,
/// the closest first, which a pick sets or adds and takes away.
pub const IssuePicker = struct {
    /// The issues the field can take whose title holds the characters typed in their order, or
    /// whose id starts with them, with a `#` before them or not, the closest first: a title or an
    /// id that starts with them, then a title that holds them whole where a word starts, then
    /// whole elsewhere, then apart, those nearer each other first, and in each the earlier they
    /// start, then in the list's order; every one it can take, in the list's order, while
    /// nothing is typed.
    matches: []const IssueMatch = &.{},
    /// The list starts with None (`texts.none`), which takes away the issue the field holds: the
    /// field holds one issue at most, and nothing is typed.
    none: bool = false,
    /// What the list says while it lists nothing: "No issue matches" where something is typed,
    /// else "No issue can be picked"; null while it lists one, or None.
    empty: ?[]const u8 = null,
};

/// An issue a field that finds issues lists.
pub const IssueMatch = struct {
    id: []const u8,
    shortId: []const u8,
    title: []const u8,
    state: IssueState,
    /// The field holds it: the row is checked.
    picked: bool = false,
};

/// A milestone as a menu of milestones offers it: an open one an issue can be put in, or one a
/// milestone of the sidebar waits for or can wait for (`MilestoneItem.waitOptions`).
pub const MilestoneOption = struct {
    id: []const u8,
    name: []const u8,
    /// The issue is in it, or the milestone of the sidebar waits for it: the item is checked.
    selected: bool = false,
};

/// A column of the board as the issue selected can be moved to: a workflow state, or done work,
/// last.
pub const WorkflowOption = struct {
    /// The workflow state's name, as git's config or an issue names it: "in-progress"; "Done"
    /// (`texts.done_work`) for done work.
    name: []const u8,
    /// It is done work's: the issue moved there is closed, and one moved out of it open again.
    done: bool = false,
    /// The issue is in it: the item is checked.
    selected: bool = false,
    /// What a pick of it sends, `issue.move` with the issue last in that column; null, the item
    /// dimmed, for the column it is in and one it lands not in, as a card of the board lands not
    /// (`IssueColumnItem.takesCards`, `IssueCard.staysOpen`, `IssueCard.staysDone`).
    move: ?params.IssueMoveChoice = null,
    /// Of a card's target on the board (`IssueCard.targets`) with a move: the gaps of that column a
    /// drop of the card lands at, before the card under the gap, as git-native-issuez's board lands
    /// a card of another column: every gap where the board is sorted by Manual first; those around
    /// the cards equal to it by the first criterion where it is sorted by Manual second. Null
    /// where it lands where the order puts it, as a drop in any other gap does; and in the
    /// detail's menu.
    lands: ?IssueGaps = null,
};

/// The sheet New Issue, which `NewIssueFields` fills and `dialog.submit` writes
/// (docs/adr/0286-issues-are-an-area-of-the-window.md): what its fields offer to pick from.
pub const NewIssueModel = struct {
    notice: ?Notice = null,
    /// "New Issue".
    title: []const u8,
    /// The button that writes it: "Create Issue".
    primary: []const u8,
    /// The labels the issues have, by their names, those of the field `labels` checked; the field
    /// names them by their places here.
    labels: []const LabelItem = &.{},
    /// The open milestones, in the order of `Issues.milestones`, the one of the field `milestone`
    /// checked.
    milestones: []const MilestoneOption = &.{},
    /// The branches and tags of the field `refs`, in its order, as the button that opens their
    /// picker names them, each the repository has none of with the help that says so.
    refs: []const AboutRefItem = &.{},
    /// The issue of the field `parent`, and those of `blockedBy`, in the field's order, as the
    /// buttons that open their pickers name them; one the issues read hold none of is left out.
    parent: ?IssueLink = null,
    blockedBy: []const IssueLink = &.{},
    /// The branches and tags it can be about that match the field `refsSearch`; the issues it can be
    /// a sub-issue of, the open ones under no issue that is done, which an open issue can't be
    /// under, that match `parentSearch`; and those that can block it, every one, that match
    /// `blockedBySearch`.
    refPicker: RefPicker,
    parentPicker: IssuePicker,
    blockerPicker: IssuePicker,
    /// What the buttons of the fields `labels`, `refs`, `parent` and `blockedBy` are titled by: the
    /// names of the labels checked, of the branches and tags and the titles of the issues, in the
    /// field's order and apart by the language's separator, "bug, docs"; or "None" while the field
    /// holds none, or no issue the issues read hold.
    labelsHeld: []const u8,
    refsHeld: []const u8,
    parentHeld: []const u8,
    blockedByHeld: []const u8,
    /// The list under the caret of the field `description`, of what completes the word being typed
    /// there; null while none shows (docs/decisions.md).
    completion: ?Completion = null,
    /// What the field `description` says of the prefixes it completes: an issue, a commit, a
    /// changed file and a person.
    completionHelp: CompletionHelp,
};

/// The dialog Edit Columns, which `EditColumnsFields` fills and `dialog.submit` writes: the workflow
/// states the settings name, a column each of the board, written to the work tree's `.gitissuez`
/// with the issues of a state renamed (`Git.EditWorkflowStates`).
pub const EditColumnsModel = struct {
    notice: ?Notice = null,
    /// "Edit Columns".
    title: []const u8,
    /// The button that writes them: "Save".
    primary: []const u8,
    /// A row per state of the field `columns`, in its order.
    columns: []const ColumnRow = &.{},
    /// − removes the row selected (`issues.columns.remove`): false while the list has one row, as
    /// it names one state at least.
    removes: bool = false,
    /// Under the list: where a state removed has issues, how many, and that they show in a column
    /// of their own then, which takes no card; null while none has.
    note: ?[]const u8 = null,
};

/// A row of the dialog Edit Columns: the name of its state, and why it is refused, the executor's
/// refusal in words (`WorkflowRefusal`); null while it is not.
pub const ColumnRow = struct {
    name: []const u8,
    refused: ?[]const u8 = null,
};

/// The dialog Edit Mirrors, which `EditMirrorsFields` fills: the mirrors of the work tree's
/// `.gitissuez`, the forges the issues are mirrored to, as `git issue mirror add` and `remove`
/// write them (`Git.EditMirrors`).
pub const EditMirrorsModel = struct {
    notice: ?Notice = null,
    /// "Edit Mirrors".
    title: []const u8,
    /// The button that writes them: "Save".
    primary: []const u8,
    /// A row per mirror of the field `mirrors`, in its order.
    mirrors: []const MirrorItem = &.{},
    /// The forges a row whose host no forge is known for is asked for, in the order
    /// git-native-issuez's terminal UI offers them.
    forges: []const ForgeOption = &.{},
    /// A row is picked as the default (`issues.mirrors.default`): while the list has two rows at
    /// least, as the only one is the default.
    picksDefault: bool = false,
    /// Under the list: where mirrors of the file no row names show ids of issues, how many, and that
    /// the issues show those ids no more once the list is saved; null while none do.
    note: ?[]const u8 = null,
};

/// A row of the dialog Edit Mirrors.
pub const MirrorItem = struct {
    name: []const u8,
    /// A row added, whose name is edited: a mirror of the file keeps its name for good, which names
    /// its state, its trust and the people's logins on it.
    added: bool,
    address: []const u8,
    alias: []const u8,
    /// The issues go there where one forge has to be picked: the row picked, or the only one.
    isDefault: bool,
    /// The host of its URL where no forge is known for it, which the row asks which forge runs
    /// (`forge`); null where the address says.
    asksForge: ?[]const u8 = null,
    /// The forge picked for the host, one of `EditMirrorsModel.forges`; null for none.
    forge: ?MirrorForge = null,
    /// How many issues the list shows an id of its forge on (`gh#40`); none for a row added.
    issues: u32 = 0,
    /// Why it is refused, the executor's refusal in words (`MirrorRefusal`); null while it is not.
    refused: ?[]const u8 = null,
};

/// A forge a row of the dialog Edit Mirrors is asked for, and its title: "Forgejo (Codeberg's)".
pub const ForgeOption = struct {
    forge: MirrorForge,
    title: []const u8,
};

/// A repository of the list: its path, which tells two of one name apart, and its name, its alias
/// or the last part of its path, as `Chrome.repository` names the one open.
pub const RepositoryItem = struct {
    path: []const u8,
    name: []const u8,
    /// The row's alternate, with Option held, which opens it in a window of its own: "demo in New
    /// Window".
    inNewWindow: []const u8,
};

/// The view model of the list of repositories, which the toolbar's repository button opens
/// (docs/adr/index.md#0164).
pub const RepositoryListModel = struct {
    /// The repositories the filter shows, by section: the groups in their order, each with a
    /// header, then the repositories of none under "Other"; one section with no header while no
    /// group holds a repository. A section has all of its repositories, in the order they are
    /// kept, while the filter has no text, else those whose name or folder's name it matches, the
    /// closest first; a section with none is not listed
    /// (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
    sections: []const RepositorySection = &.{},
    /// The path of the repository that is open.
    current: ?[]const u8 = null,
    /// The text of the filter, which `repositoryList.filter` sets; empty for none.
    filter: []const u8 = "",
    /// The filter has a text that matches no repository: the list says so in the machine's
    /// words, "Sorry, I can't find that repository" (`texts.no_repository_found`).
    noneFound: bool = false,
    /// The path of the repository Return in the filter opens, as `repository.select` does: the
    /// first the list shows, where the filter has a text but white space; null where Return picks
    /// none.
    returnPicks: ?[]const u8 = null,
};

/// A section of the list of repositories: the name of its group, or "Other", over its rows; null
/// where the list has one section.
pub const RepositorySection = struct {
    header: ?[]const u8 = null,
    repositories: []const RepositoryItem,
};

/// A branch as the comparison lists it to compare with
/// (docs/adr/index.md#0116). Its marks are texts of the
/// machine, each shown where its bool says so, both where both hold
/// (docs/adr/index.md#0192).
pub const BranchItem = struct {
    name: []const u8,
    /// It is checked out: the row has the check mark.
    current: bool,
    /// It is the default branch the status names (`Status.defaultBranch`), marked "Default"
    /// (`texts.default_branch`).
    isDefault: bool,
    /// The remote has it (`Status.published`). A row whose `published` is false is marked "Not
    /// published" (`texts.not_published`); a published one has no mark, and no branch of a
    /// repository with no remote has.
    published: bool,
    /// The commits the current branch has that it hasn't, and it has that the current one hasn't,
    /// behind first, as GitHub Desktop's row counts and shows them: "0↓ 3↑"; null while they are
    /// not counted.
    badge: ?[]const u8 = null,
};

/// A worktree as a row of the sidebar shows it (docs/adr/index.md#0225).
pub const WorktreeItem = struct {
    /// The folder of the worktree, absolute: what `worktree.select` and the menu of the row name.
    path: []const u8,
    /// The name of its folder: `wt-1`.
    name: []const u8,
    /// What it has checked out, in words: the branch, or "Detached at 4e99f16".
    checkedOut: []const u8,
    /// It is the one that is open: the row has the check mark.
    current: bool,
    /// git keeps it from being removed until it is unlocked.
    locked: bool = false,
    /// Its folder is gone.
    prunable: bool = false,
};

/// A submodule as a row of the sidebar shows it (docs/decisions.md).
pub const SubmoduleItem = struct {
    /// Its folder, relative to the top of the working tree: its title, and what its actions name.
    path: []const u8,
    /// Its folder, absolute: its help, and the repository a window of its own opens.
    folder: []const u8,
    /// The commit it has checked out, or of one not initialized the commit recorded, short:
    /// `4e99f16`.
    commit: []const u8,
    /// Where it stands against the commit recorded, which a row marks but where it is `current`:
    /// "Not initialized" (`texts.not_initialized`), "New commits" (`texts.new_commits`),
    /// "Conflicted" (`texts.submodule_conflicted`).
    state: status.SubmoduleState,
};

/// An option of the next commit as its menu offers it.
pub const CommitOptionItem = struct {
    option: CommitOption,
    /// Its words: "Bypass Commit Hooks".
    label: []const u8,
    on: bool,
};

/// The view model of `CommitOptionsMenu`: an item for each option, in the order of
/// `CommitOption`.
pub const CommitOptionsModel = struct {
    items: []const CommitOptionItem,
};

/// The options of the next commit that are on, as the commit form shows them beside the button
/// that opens their menu.
pub const CommitOptionsOn = struct {
    /// The options that are on, in the order of the menu.
    options: []const CommitOption = &.{},
    /// How many are on, in words, while one is: "1 option", "2 options".
    label: ?[]const u8 = null,
};

/// A commit template the menu of the commit form offers: what a pick of it sends, and its name.
pub const CommitTemplateItem = struct {
    pick: params.CommitTemplatePick,
    /// "Git's Template" for git's, else the name the settings give it.
    name: []const u8,
};

/// The view model of `CommitTemplatesMenu`: git's template while the status read one, then
/// GitDesk's in the settings' order; Edit Templates… is the shell's item after them
/// (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
pub const CommitTemplatesModel = struct {
    items: []const CommitTemplateItem,
};

/// A strategy the menu under the comparison's button offers, and whether it is the one picked.
pub const MergeStrategyItem = struct {
    strategy: MergeStrategy,
    selected: bool,
    /// What it does with the branches of the comparison: "The commits of feature-x are combined
    /// into one commit on main" (docs/adr/index.md#0142).
    description: []const u8 = "",
};

/// The view model of the menu that picks how the comparison's button brings the compared branch in.
pub const MergeStrategyModel = struct {
    /// Every strategy, in the order the menu offers them; one is selected.
    strategies: []const MergeStrategyItem,
};

/// The view model of a dialog with a form. The label of a field is what `label` of the form's
/// fields type says, which the header has as `gd_<Form>_label(field)`.
pub const FormDialogModel = struct {
    notice: ?Notice = null,
    title: []const u8,
    /// The text of the primary button, which submits the form.
    primary: []const u8,
    /// What the dialog says between its title and its fields, as an alert's informative text over
    /// its text field: the question of git's it asks; null for nothing.
    message: ?[]const u8 = null,
    /// What the dialog says under its fields, such as where a new branch
    /// starts; null for nothing.
    explanation: ?[]const u8 = null,
    /// The prefix the dialog puts before its field `name`, which a shell shows as text before the
    /// field: git-flow's prefix of the kind a Start makes, "feature/"; null for none
    /// (docs/adr/0300-branches-follow-a-workflow.md).
    namePrefix: ?[]const u8 = null,
    /// Where the form finishes a branch of git-flow, whether the finish tags: true for a release and
    /// a hotfix, whose fields `tagName` and `tagMessage` a shell shows only while it is true. Null
    /// for another dialog (docs/adr/0300-branches-follow-a-workflow.md).
    finishTags: ?bool = null,
    /// The branches its field `branch` offers to pick from, where the form has one: those of
    /// `AddWorktreeDialog` that no worktree has checked out. Null for a dialog that offers none.
    branches: ?[]const []const u8 = null,
    /// The remotes its field `remote` offers to pick from, by their names in the status's order:
    /// those of the repository, of `PushBranchDialog`. Null for a dialog that offers none.
    remotes: ?[]const []const u8 = null,
    /// Of the clone dialog, the line under its Local Path that names the folder the clone makes,
    /// from the URL and the Local Path as typed: "Clones into /Users/ada/Documents/GitDesk/engine".
    /// Null while either field holds nothing or the URL names no folder, and for another dialog.
    clonesInto: ?[]const u8 = null,
    /// Where the form has the name and the email of a repository's own config, whether they and
    /// the fields of its signing can be edited: false while git's global config is picked, whose
    /// values they show read-only. Null for a dialog without them
    /// (docs/adr/index.md#0143).
    identityEditable: ?bool = null,
    /// Where the form picks the license of a new repository, whether the license picked names a
    /// year (`License.namesHolder`): a shell shows the field `year` only while it is true. Null for
    /// a dialog without a license
    /// (docs/adr/index.md#0193).
    licenseNamesYear: ?bool = null,
    /// Where the form signs in to a remote for git, whether it asks for the username: false where
    /// the URL names it, which git asks no more for, and a shell leaves the field out, as GitHub
    /// Desktop does. Null for a dialog that signs in to none
    /// (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md).
    asksUsername: ?bool = null,
    /// Whether the dialog opens with the focus in its first empty field that shows, as one of git's
    /// question does, a sign-in, a passphrase or another answer; false where the platform starts it
    /// (docs/ux/macos-conventions.md, "Dialogs that ask for a password").
    focusesFirstEmpty: bool = false,
    /// The panes of the app's settings, every one in their order, each a button of the window's
    /// toolbar; null for another dialog.
    panes: ?[]const SettingsPane = null,
    /// The pane of the app's settings shown, which titles the window; null for another dialog
    /// (docs/adr/0260-the-settings-apply-a-change-at-once-in-a-pane-per-region.md).
    pane: ?SettingsPane = null,
    /// The choices of the app's settings for the editor and for the terminal, "Default" first;
    /// null for another dialog
    /// (docs/adr/index.md#0207).
    editors: ?[]const ProgramItem = null,
    terminals: ?[]const ProgramItem = null,
    /// The choices of the diff tool and of the merge tool, "None" first; null for another dialog
    /// (docs/decisions.md).
    diffTools: ?[]const ProgramItem = null,
    mergeTools: ?[]const ProgramItem = null,
    /// The choices of the key that signs, of the app's settings and of the repository settings:
    /// "None" first, then the keys found, each with its kind and what tells it from the others as
    /// its mark, "GPG · 4AEE18F83AFDEB23"; the key the config names where none found is it, marked
    /// "Not found". Null for another dialog (docs/decisions.md).
    signingKeys: ?[]const ProgramItem = null,
    /// Of the repository settings, how the repository connects to the host of origin over SSH, as
    /// ssh resolves it; null for another dialog, and where origin is not reached over SSH: a remote
    /// over HTTPS, a path, or none (docs/decisions.md).
    connection: ?ConnectionModel = null,
    /// The choices of the key the repository connects with, while `connection` is there: the
    /// `core.sshCommand` GitDesk didn't write, where one is in force, first, chosen as the form
    /// opens; ssh's own way, but where that command is of git's global config; then the keys found;
    /// and the key the repository's config names where none found is it, marked "Not found".
    sshKeys: ?[]const SshKeyItem = null,
    /// The names of GitDesk's commit templates, a row each of the pane Templates in their order;
    /// null for another dialog (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
    templates: ?[]const []const u8 = null,
    /// The place of the template selected, whose name and message the pane shows; null while none
    /// is, when the two fields can't be edited.
    selectedTemplate: ?u32 = null,
    /// The placeholders of the message of the template selected as the form holds it, in their
    /// order, which a shell draws as pills as soon as one's `#>` is typed; null for another dialog
    /// (docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md).
    templatePlaceholders: ?[]const Placeholder = null,
    /// The place among `templatePlaceholders` of the placeholder selected in the Message, whose
    /// values the list under it shows, with + and −; null while none is, when the list is dimmed
    /// and says `valuesNote` (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
    selectedPlaceholder: ?u32 = null,
    /// The place among the values of the placeholder selected of the one the list selects, which
    /// the field `templateValue` renames and − removes; null while none is.
    selectedValue: ?u32 = null,
    /// What the list of the values says while no placeholder is selected; null while one is, and
    /// for another dialog.
    valuesNote: ?[]const u8 = null,
    /// The names of the groups of the repositories, a row each of the pane Repositories in their
    /// order, and an item each of a repository's pop-up button after "None"; null for another dialog
    /// (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
    groups: ?[]const []const u8 = null,
    /// The place of the group selected, whose name the pane shows; null while none is, when the
    /// name can't be edited.
    selectedGroup: ?u32 = null,
    /// The repositories GitDesk keeps, in the order they were added, each with the group it is in;
    /// null for another dialog.
    groupedRepositories: ?[]const GroupedRepository = null,
    /// The names of the tools the person added, a row each of the sheet Custom Tools in their
    /// order; null for another dialog
    /// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
    customTools: ?[]const []const u8 = null,
    /// The place of the tool selected, whose fields the sheet shows; null while none is, when they
    /// can't be edited.
    selectedCustomTool: ?u32 = null,
};

/// A repository of the pane Repositories: its path, which its help shows, its name, and the place
/// of its group, null for none.
pub const GroupedRepository = struct {
    path: []const u8,
    name: []const u8,
    group: ?u32 = null,
};

/// The view model of `MissingRepositoryView`: the repository of the window that can't be found,
/// or that git refused as another user's, as GitHub Desktop says it.
pub const MissingRepositoryModel = struct {
    /// "Can't find "demo"", or "demo is potentially unsafe".
    title: []const u8,
    /// "It was last seen at /r/demo.", or that git's repository at its folder appears to be
    /// owned by another user.
    details: []const u8,
    /// Where git refused it as another user's, that trusting it lets it open, which
    /// `missing.trust` does; null otherwise.
    trust: ?[]const u8 = null,
};

/// The view model of `AboutDialog`: the app's name and its version, as `build.zig.zon` states it
/// (`src/shipped.zig`), which the app core words. It offers the release notes
/// and the third-party notices, and no check for updates
/// (docs/adr/0254-gitdesk-checks-for-no-updates.md).
pub const AboutModel = struct {
    /// "GitDesk".
    name: []const u8 = "",
    /// "Version 0.1.0".
    version: []const u8 = "",
};

/// The view model of `KeyboardShortcutsDialog`, the view of the window Keyboard Shortcuts: its
/// title. The shell lists in it the items of its menus that have a key, by the titles and with
/// the keys its menus are made with: the keys are the shell's, and the core holds none of them.
pub const KeyboardShortcutsModel = struct {
    /// "Keyboard Shortcuts".
    title: []const u8 = "",
};

/// What an entry of the app's log tells of: an action the person sent, a step or the end of an
/// operation, a command of git with how it ended, an error, or a notice.
pub const LogKind = enum {
    action,
    operation,
    git,
    @"error",
    notice,

    /// The kind as the window Log names it, as the log exported does: "action", "git", its name
    /// in every language.
    pub fn text(kind: LogKind, language: Language) []const u8 {
        _ = language;
        return @tagName(kind);
    }
};

/// An entry of the app's log as the window Log lists it: when it happened, as a clock shows it
/// where the person is ("2026-11-17 14:03"), its kind, and what happened, in the core's words.
pub const LogEntry = struct {
    time: []const u8,
    kind: LogKind,
    text: []const u8,
};

/// The view model of `LogDialog`, the view of the window Log: its title and the entries of the
/// app's log, the oldest first, which its button exports to a file the person names
/// (`log.export`). The log keeps the newest entries only, as many as `kept` of src/app/log.zig.
pub const LogModel = struct {
    /// "Log".
    title: []const u8 = "",
    entries: []const LogEntry = &.{},
};

/// The view model of a dialog that shows a text the app ships, `ReleaseNotesDialog` and
/// `ThirdPartyNoticesDialog`: its title, and the text, Markdown the shell shows as plain text
/// (`src/shipped.zig`).
pub const ShippedTextModel = struct {
    /// "Release Notes".
    title: []const u8 = "",
    text: []const u8 = "",
};

/// The view model of `ErrorDialog`, worded from the error the dialog holds: its title says what
/// failed, as "Couldn't Push", and its message why, the error's cause.
pub const ErrorModel = struct {
    notice: ?Notice = null,
    title: []const u8 = "",
    message: []const u8 = "",
};

/// The model of the alert Install Command Line Tool… ends with: its title, and what it made or
/// what it left as it was (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
pub const ToolInstalledModel = struct {
    title: []const u8,
    message: []const u8,
};

/// The model of the app's error, which no window shows: an alert's title, which says what failed,
/// as "Couldn't Open the Page", and its informative text, the error's cause
/// (docs/adr/0270-the-apps-error-has-a-model-the-app-core-builds.md).
pub const AppErrorModel = struct {
    title: []const u8,
    text: []const u8,
};

/// The view model of a dialog that picks a branch: to merge into the current
/// one, to rebase it onto, or to pick a commit onto.
pub const BranchPickModel = struct {
    notice: ?Notice = null,
    /// "Merge into main".
    title: []const u8,
    /// The text of the primary button, which submits the form.
    primary: []const u8,
    /// The branches to pick from: every branch but the current one.
    branches: []const []const u8,
    /// What a submit does with the branch picked: "This will merge
    /// feature-x into main". Null while no branch to pick is picked.
    status: ?[]const u8 = null,
    /// What git foresees of a merge or a rebase of the branch picked, which the symbol before
    /// `status` shows; null for a cherry-pick, while none is picked, and where git foresees
    /// nothing.
    preview: ?MergePreview = null,
};

/// What a dialog that asks before it acts says, and how its primary button
/// looks. Cancel is the shell's word.
pub const Confirmation = struct {
    title: []const u8,
    /// What the dialog asks or warns of, with what it names in it: a path,
    /// lines, a commit, a tag, a worktree, a branch or the operation.
    message: []const u8,
    /// The text of the primary button, which submits.
    primary: []const u8,
    /// The primary button destroys what can't be got back: no button is the
    /// default, so people read before they confirm. Otherwise the primary
    /// button is the default.
    destructive: bool,
};

/// The view model of a dialog that asks before it acts. The submit of
/// `RemoveRepositoryDialog` carries whether the repository goes to the trash,
/// the state of the box `moveToTrash` words (ADR 0256).
pub const ConfirmModel = struct {
    notice: ?Notice = null,
    confirmation: Confirmation,
    /// The box of `RemoveRepositoryDialog` that also moves the folder to the trash: "Also move this
    /// repository to the Trash", with the name of the trash of the platform the core is built for;
    /// null for any other confirmation (ADR 0256). A confirmation that has it submits with
    /// `repository.remove.submit` and the box's state, any other with `dialog.submit`.
    moveToTrash: ?[]const u8 = null,
    /// The box "Do not show this message again", for a confirmation a setting can turn off; null
    /// for one that has no setting
    /// (docs/adr/index.md#0119).
    dontShowAgain: ?DontShowAgain = null,
    /// The files the confirmation lists under its message, by their paths in the working tree:
    /// those over 100 MiB of `ConfirmCommitLargeFilesDialog`; none for any other.
    files: []const []const u8 = &.{},
};

/// The box of a confirmation that turns its prompt off once the dialog is confirmed.
pub const DontShowAgain = struct {
    /// "Do not show this message again".
    text: []const u8,
    /// The box is ticked: `prompt.dontShowAgain.toggle` ticks it and clears it.
    checked: bool,
};

/// The view model of the dialog that deletes a branch.
pub const DeleteBranchModel = struct {
    notice: ?Notice = null,
    confirmation: Confirmation,
    /// The remote has a branch of the name: only then the dialog shows the
    /// box whose state the submit carries as `deleteRemote`.
    remoteBranchExists: bool,
    /// The text of that box.
    deleteRemote: []const u8,
};

/// The view model of the review of the branches, as Tower's Branches Review: the local branches
/// fully merged into the default one or stale, each with a box, and a button that deletes those
/// picked (docs/decisions.md).
pub const BranchesReviewModel = struct {
    notice: ?Notice = null,
    /// "Review Branches".
    title: []const u8,
    /// What the review lists, and what deleting does.
    message: []const u8,
    /// The branches, in git's order: neither the default one, nor one checked out in a working
    /// tree, which git deletes not.
    rows: []const ReviewedBranch,
    /// What the review says where `rows` is empty; null while it lists a branch.
    empty: ?[]const u8 = null,
    /// Under the list, after a warning symbol, while a branch not fully merged is picked: deleting
    /// it loses commits, and can't be undone. Null while none is.
    warning: ?[]const u8 = null,
    /// "Delete 2 Branches", which `branchesReview.delete` sends while a branch is picked.
    primary: []const u8,
    /// A branch not fully merged is picked: the primary button is not the default one, so Return
    /// deletes nothing, as a confirmation of a deletion that can't be undone has it.
    destructive: bool,
};

/// A row of the review of the branches: a box that `branchesReview.toggle` ticks and clears, the
/// branch's name, its marks, and when its tip was committed.
pub const ReviewedBranch = struct {
    branch: []const u8,
    /// Marked "Fully merged" (`texts.fully_merged`), as `BranchRow.merged`.
    merged: bool,
    /// Marked "Stale" (`texts.stale`), as `BranchRow.stale`.
    stale: bool,
    /// "Last commit 7 months ago", "Last commit 2026-03-10 15:03".
    lastCommit: []const u8,
    /// The box is ticked: the branch is deleted by the primary button. The review opens with the
    /// branches fully merged picked.
    picked: bool,
};

/// A choice of the dialog that switches branches with changes, in words
/// that name the branches.
pub const LeaveOrBringChoice = struct {
    changes: LeaveOrBring,
    /// "Leave my changes on main", "Bring my changes to feature-x".
    text: []const u8,
    /// What the choice overwrites, shown under it while it is chosen: the branch's stash, which
    /// leaving the changes overwrites; null where it overwrites nothing
    /// (docs/adr/0247-a-stash-is-of-the-branch-it-was-made-on-as-github-desktop-marks-it.md).
    warning: ?[]const u8 = null,
};

/// The view model of the dialog that asks where the changes go when the
/// branch is switched.
pub const SwitchBranchModel = struct {
    notice: ?Notice = null,
    confirmation: Confirmation,
    /// What the submit can carry as `changes`, in the order the dialog
    /// offers them; the first is chosen when it opens.
    changes: []const LeaveOrBringChoice,
};

/// A conflicted file, as a row of the conflicts dialog shows it: what the conflict is, and the
/// choices of a side, each worded by what that side did to the file
/// (docs/adr/index.md#0167).
pub const ConflictedFile = struct {
    path: []const u8,
    /// The folder it is in, with the slash after it; null at the top of the working tree.
    folder: ?[]const u8 = null,
    /// Its name without the folder.
    name: []const u8,
    /// What each side did to it: "Modified on main, deleted on the merged branch".
    conflict: []const u8,
    /// How many conflicts git's markers mark in it, as GitHub Desktop says it: "1 conflict",
    /// "3 conflicts". Null where it has none to count: a side deleted it, or it is binary
    /// (`Conflict.marked`). Once its markers are all gone, it is a resolved row.
    marked: ?[]const u8 = null,
    /// The choice that takes the head side (`conflict.useHead`): "Use the modified file from
    /// main", "Use the added file from main", "Delete the file, as main did". Where both sides
    /// deleted the file, the one choice the row offers: "Delete the file"
    /// (docs/adr/0246-the-sides-of-a-conflict-are-named-as-github-desktop-names-them.md).
    useHead: []const u8,
    /// The choice that takes the incoming side (`conflict.useIncoming`), worded as `useHead`;
    /// null where both sides deleted the file, and `useHead` is the one choice.
    useIncoming: ?[]const u8 = null,
    /// The button that opens it in the merge tool the settings name (`conflict.openInMergeTool`),
    /// "Open in Merge Tool…"; null where they name none, or a side deleted the file, which git
    /// asks about on a terminal and hands no tool (docs/decisions.md).
    openInMergeTool: ?[]const u8 = null,
};

/// A file whose conflict was resolved, as a row of the conflicts dialog shows it under the
/// conflicted ones: it offers `conflict.undo` with its path where `undo` says so, and nothing else
/// (docs/adr/index.md#0173).
pub const ResolvedFile = struct {
    path: []const u8,
    /// The folder it is in, with the slash after it; null at the top of the working tree.
    folder: ?[]const u8 = null,
    /// Its name without the folder.
    name: []const u8,
    /// What it is: "Resolved", or "No conflicts remaining" for a file whose markers were all
    /// edited out (`Conflict.resolvedByHand`), as GitHub Desktop says it.
    resolution: []const u8,
    /// It offers `conflict.undo`: git holds it resolved. False for a file resolved by hand, which
    /// git holds conflicted still and a continue adds, as GitHub Desktop offers no undo of it.
    undo: bool = true,
};

/// The view model of the conflicts dialog: the conflicted files, the files resolved, and the
/// words that name the operation.
pub const ConflictsModel = struct {
    notice: ?Notice = null,
    /// The files that are still conflicted, a row each: all but those resolved by hand.
    conflicts: []const ConflictedFile = &.{},
    /// The files whose conflict was resolved while the operation waits, a row each under the
    /// conflicted ones: those resolved by hand first, then those git holds resolved.
    resolved: []const ResolvedFile = &.{},
    /// "Resolve conflicts before Merge".
    title: []const u8,
    /// How many files are left: "2 conflicted files", "All conflicted files have been resolved"
    /// where files were and all are, as `resolved` lists them, by hand or by git; what a patch not
    /// applied is. Null
    /// where no file was conflicted and no patch is not applied: at an `edit` step, and at a pick
    /// that brings nothing
    /// (docs/adr/index.md#0188).
    summary: ?[]const u8 = null,
    /// "Resolve the files with your tool of choice, or close this dialog to resolve them later.",
    /// while `conflicts` has a row; null otherwise.
    elsewhere: ?[]const u8 = null,
    /// The button that aborts: "Abort Merge"; null where nothing waits, and for the conflicts a
    /// command left that is over, which have nothing to abort
    /// (docs/adr/0248-the-conflicts-a-stash-pop-left-are-resolved-and-not-aborted.md).
    abortButton: ?[]const u8 = null,
    /// The button that continues: "Continue Merge"; null where nothing waits
    /// to be continued, and while the patch a `git am` stopped at is not applied.
    continueButton: ?[]const u8 = null,
    /// The button that skips the patch a `git am` or a rebase that applies patches stopped at
    /// (`operation.skip`): "Skip Patch", or "Skip Commit" for a rebase, while it is not applied;
    /// null otherwise
    /// (docs/adr/index.md#0177,
    /// docs/adr/index.md#0181).
    skipButton: ?[]const u8 = null,
};
