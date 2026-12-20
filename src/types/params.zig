//! The params of a view or a window, the payloads of actions, and what an action is given: what
//! a person picks, names or drops, by the path, the sha, the branch or the choice it carries. The
//! params of a diff's actions are the diff's (diff.zig).

const std = @import("std");
const words = @import("../words.zig");
const Language = @import("settings.zig").Language;
const forms = @import("forms.zig");
const issues = @import("issues.zig");
const MergeOrSquash = forms.MergeOrSquash;
const CommitOrder = @import("status.zig").CommitOrder;
const GitFlowKind = @import("status.zig").GitFlowKind;
const IssueState = issues.IssueState;
const IssuesLayout = issues.IssuesLayout;
const IssueCriterion = issues.IssueCriterion;

pub const Path = struct {
    path: []const u8,

    /// The extension of the file, with its dot: `.txt` of `docs/notes.txt`. A
    /// file without a dot, or whose only dot starts or ends its name, has none.
    pub fn extension(p: Path) ?[]const u8 {
        const whole = std.mem.trimEnd(u8, p.path, "/");
        const file = if (std.mem.findScalarLast(u8, whole, '/')) |slash| whole[slash + 1 ..] else whole;
        const dot = std.mem.findScalarLast(u8, file, '.') orelse return null;
        return if (dot == 0 or dot + 1 == file.len) null else file[dot..];
    }

    /// The folder the file is in, with the slash after it: `docs/api/` of `docs/api/notes.txt`.
    /// A file at the top of the working tree has none. The folder and the name make the path.
    pub fn folder(p: Path) ?[]const u8 {
        const slash = std.mem.findScalarLast(u8, p.path, '/') orelse return null;
        return p.path[0 .. slash + 1];
    }

    /// The name of the file, without its folder: `notes.txt` of `docs/api/notes.txt`.
    pub fn name(p: Path) []const u8 {
        const slash = std.mem.findScalarLast(u8, p.path, '/') orelse return p.path;
        return p.path[slash + 1 ..];
    }

    /// The folders that hold the file, the deepest first, each without a slash at either end:
    /// `docs/api` and `docs` of `docs/api/notes.txt`. A folder the status lists, `build/`, is
    /// held by those above it. A file at the top of the working tree has none.
    pub fn folders(a: std.mem.Allocator, p: Path) error{OutOfMemory}![]const []const u8 {
        const whole = std.mem.trimEnd(u8, p.path, "/");
        var out: std.ArrayList([]const u8) = .empty;
        var end = whole.len;
        while (std.mem.findScalarLast(u8, whole[0..end], '/')) |slash| {
            if (slash != 0) try out.append(a, whole[0..slash]);
            end = slash;
        }
        return out.items;
    }

    /// `holder` is one of the folders that hold the file (`folders`).
    pub fn inFolder(p: Path, holder: []const u8) bool {
        const whole = std.mem.trimEnd(u8, p.path, "/");
        if (holder.len == 0 or holder[0] == '/' or holder[holder.len - 1] == '/') return false;
        return whole.len > holder.len and std.mem.startsWith(u8, whole, holder) and whole[holder.len] == '/';
    }
};

/// The folder an item of the submenu Ignore Folder carries, one of those that hold the file of
/// the menu (`Path.folders`), as GitHub Desktop's submenu lists them (docs/decisions.md).
pub const IgnoreFolder = struct {
    folder: []const u8,
};

/// An item of Ignore All … Files of a changed file's menu: an extension of the files it acts on,
/// with its dot, `.txt`, as GitHub Desktop's menu has an item for each (docs/decisions.md).
pub const IgnoreExtension = struct {
    extension: []const u8,
};

/// What Ignore writes to `.gitignore`: the file or the files (`ChangedFiles`), the folder of the
/// file an item of Ignore Folder names (`IgnoreFolder`), or the extension of theirs an item of
/// Ignore All … Files names (`IgnoreExtension`).
pub const IgnoreParams = struct {
    path: ?[]const u8 = null,
    paths: ?[]const []const u8 = null,
    folder: ?[]const u8 = null,
    extension: ?[]const u8 = null,
};

/// What kind of file a diff is of, and so which main view shows it: a change of the working
/// tree in `ChangesView`, a file of the selected commits in `HistoryView`, a file of the stash in
/// `StashView`.
pub const FileOf = enum { working, commit, stash };

pub const Branch = struct {
    branch: []const u8,
};

/// A local branch and the branch it is to be stacked on, its parent, or none
/// (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
pub const BranchParentPick = struct {
    branch: []const u8,
    parent: ?[]const u8 = null,
};

/// The branch HEAD is on when a fetch is made, whose remote it fetches; null while HEAD is on no
/// branch, where it fetches the remote a repository has without one
/// (docs/adr/0277-the-status-says-what-head-is-on.md).
pub const HeadBranch = struct {
    branch: ?[]const u8,
};

/// What Fetch fetches: the remote of the branch HEAD is on when it is made, as `HeadBranch` says,
/// or the remote `remote` names: from the dialog that says a Push Branch was rejected, the remote
/// it pushed to.
pub const FetchOf = struct {
    branch: ?[]const u8,
    remote: ?[]const u8 = null,
};

/// A branch of a remote, as a row of the sidebar's Remote Branches names it: the remote, and the
/// name the remote gives it, `feature/login` of `refs/remotes/origin/feature/login`
/// (docs/adr/index.md#0215).
pub const RemoteBranch = struct {
    remote: []const u8,
    branch: []const u8,
};

/// A remote of the repository, by its name, as a remote's row of the sidebar names it.
pub const Remote = struct {
    remote: []const u8,
};

pub const Commit = struct {
    sha: []const u8,
};

/// A file of a stash, by the stash's commit, which doesn't move as other stashes come and go
/// (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
pub const StashFile = struct {
    sha: []const u8,
    path: []const u8,
};

/// The params of the repository settings: they were opened to give the repository a remote, and
/// publish the current branch to it once it is saved.
pub const RepositorySettingsParams = struct {
    publishBranch: ?bool = null,
};

/// Which window of the kind `Repository` it is: the one of the repository at `repository`, by its
/// path in the list, or the one with none, the welcome and the blank slate
/// (docs/adr/0236-a-machine-has-windows-and-a-repository-opens-in-its-own.md).
pub const RepositoryWindow = struct {
    repository: ?[]const u8 = null,
};

/// What `help.open` opens: the help is the repository of GitDesk on the web. The keyboard
/// shortcuts are a window of the app (`app.keyboardShortcuts.open`).
pub const HelpTopic = enum {
    /// Help › Report Issue…: the issues of the repository.
    reportIssue,
    /// Help › GitDesk Help: the repository.
    userGuides,
};

pub const HelpOpen = struct {
    topic: HelpTopic,
};

/// What the command line tool asks of the app, as the URL it sends it through the shell
/// (`app.openRequest`): `x-gitdesk://open?path=…&show=history|commit&ref=…` or
/// `x-gitdesk://clone?url=…`, its values percent-encoded
/// (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
pub const OutsideRequest = struct {
    url: []const u8,
};

/// An option of the filter of the changed files. A file passes a kind of options none of whose
/// options is on, or one of whose options that are on holds for it: `included` and `excluded`
/// are one kind, `new`, `modified` and `deleted` the other
/// (docs/adr/index.md#0153).
pub const FilterOption = enum {
    /// The next commit includes the file, whole or in part.
    included,
    /// The next commit leaves the file out.
    excluded,
    new,
    modified,
    deleted,

    /// The option as the popover offers it, before its count.
    pub fn text(option: FilterOption, language: Language) []const u8 {
        const Option = FilterOption;
        return switch (language) {
            inline else => |in| words.word(Option, words.in(in).types.params.filterOptionText(Option), option),
        };
    }
};

/// The text of the filter of the changed files: what `changes.filter` sets it to.
pub const ChangesFilter = struct {
    filter: []const u8,
};

/// The text of the filter of the list of repositories: what `repositoryList.filter` sets it to.
pub const RepositoryFilter = struct {
    filter: []const u8,
};

/// The text of the filter of the branches to compare with: what `compareList.filter` sets it to.
pub const CompareFilter = struct {
    filter: []const u8,
};

/// `changesFilter.toggle`: the option it turns on or off.
pub const FilterOptionToggle = struct {
    filterOption: FilterOption,
};

/// A text field that completes a word as it is typed, by its name in the form of its view: the
/// summary and the description of the commit form, the description edited in an issue's detail
/// and its comment, and the description of the sheet New Issue. A view takes those of its form: a
/// field its form has not completes nothing.
pub const CompletionField = enum { summary, description, comment };

/// `commit.complete`, `issue.complete` and `issue.new.complete`: what a field of the view's form
/// holds before its caret, as the shell reports it with each keystroke, which the view's
/// `completion` completes the word at the end of.
pub const CompletionAt = struct {
    completionField: CompletionField,
    beforeCaret: []const u8,
};

/// `commit.placeholder.select`: the placeholder a shell selected alone in a field of the commit
/// form, by a click or Tab, by its place among the placeholders the model names in that field
/// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
pub const PlaceholderAt = struct {
    completionField: CompletionField,
    place: u32,
};

/// `commit.placeholder.fill`: the row of the commit form's `completion` picked, a value of the
/// placeholder selected, which the core puts in the placeholder's place, or in place of what was
/// typed there, and selects the next placeholder
/// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
pub const ValuePick = struct {
    row: u32,
};

/// What `Op.Complete` reads of its action: where the caret is, the placeholder selected or the row
/// of its values picked, or nothing for the list closed.
pub const CompletionParams = struct {
    completionField: ?CompletionField = null,
    beforeCaret: ?[]const u8 = null,
    place: ?u32 = null,
    row: ?u32 = null,
};

/// `commit.coAuthors.type`: what the field Co-Authors holds after its tokens, as the shell reports
/// it with each keystroke, which the model's `coAuthors` lists the people of.
pub const CoAuthorTyped = struct {
    typed: []const u8,
};

/// `commit.coAuthors.remove`: a co-author by their place among the tokens of the field Co-Authors.
pub const CoAuthorPlace = struct {
    coAuthor: u32,
};

/// What `Op.EditCoAuthors` reads of its action: what is typed, the row of the people offered
/// picked, or the place of the co-author removed; nothing for the field shown or hidden, or what is
/// typed taken whole.
pub const CoAuthorParams = struct {
    typed: ?[]const u8 = null,
    row: ?u32 = null,
    coAuthor: ?u32 = null,
};

/// What `Op.FilterChanges` reads of its action: the text, or the option to toggle.
pub const FilterParams = struct {
    filter: ?[]const u8 = null,
    filterOption: ?FilterOption = null,
};

/// An area of the repository open, a row of the sidebar, in the order of the rows: Issues is the
/// third, which is always there, the stash's comes and goes under it, the Reflog follows, as Tower
/// lists it under its others, then Files, Authors, and Refs is the last, each its key the next of
/// the View menu. Its title is `text`
/// (docs/adr/index.md#0213, docs/adr/0286-issues-are-an-area-of-the-window.md, docs/decisions.md).
pub const Area = enum {
    changes,
    history,
    issues,
    stash,
    reflog,
    files,
    authors,
    refs,

    /// The title of its row and of its item of the View menu.
    pub fn text(area: Area, language: Language) []const u8 {
        return switch (language) {
            inline else => |in| words.word(Area, words.in(in).types.params.areaText(Area), area),
        };
    }

    /// The help of its row.
    pub fn help(area: Area, language: Language) []const u8 {
        return switch (language) {
            inline else => |in| words.word(Area, words.in(in).types.params.areaHelp(Area), area),
        };
    }
};

/// The text of the search field of the area Refs, which `refs.search` sets; empty for none.
pub const RefSearch = struct {
    search: []const u8,
};

/// A ref the area Refs lists, by its full name, `refs/heads/main` or `HEAD`, which the menu of
/// its row is of.
pub const RefChoice = struct {
    ref: []const u8,
};

/// The text of the search field of the area Authors, which `authors.search` sets; empty for none.
pub const AuthorSearch = struct {
    search: []const u8,
};

/// An author of the area Authors, by its id, which a row names and `author.select` selects: its
/// place among every author the area lists, whatever the search shows.
pub const AuthorPick = struct {
    authorId: u32,
};

/// The area `area.select` goes to.
pub const AreaChoice = struct {
    area: Area,
};

/// An entry of the reflog the area Reflog lists, by its place: 0 is the newest, `HEAD@{0}`.
pub const ReflogChoice = struct {
    entry: u32,
};

/// An issue, by its id: the row of the list, or an issue the detail names, that `issue.select`
/// selects (docs/adr/0286-issues-are-an-area-of-the-window.md).
pub const IssueChoice = struct {
    issue: []const u8,
};

/// Which way an arrow key steps among the cards.
pub const StepWay = enum { up, down, left, right };

/// An arrow key on the board or the graph (`issue.step`): the issue whose card is next to the
/// selected one's that way, or the first card where no issue the cards show is selected.
pub const IssueStep = struct {
    way: StepWay,
};

/// The title or the description of the issue selected, which the detail edits in place:
/// `issue.text.edit` begins, `issue.text.save` writes what the form `IssueForm` holds of it, and
/// `issue.text.cancel` ends without writing.
pub const IssueTextChoice = struct {
    issueText: issues.IssueText,
};

/// The labels the issue selected is to have (`issue.labels`): those the issues have, by their
/// places in `IssuesModel.labels`, and new ones by their names.
pub const IssueLabels = struct {
    labels: []const u32 = &.{},
    newLabels: []const []const u8 = &.{},
};

/// The branches and tags the issue selected is to be about (`issue.refs`), by their names as
/// `IssueDetails.refPicker` offers them, in their order.
pub const IssueRefs = struct {
    refs: []const []const u8 = &.{},
};

/// The milestone the issue selected is to be in (`issue.milestone`): an open one, by its id; null
/// for none.
pub const IssueMilestone = struct {
    milestone: ?[]const u8 = null,
};

/// The issue the issue selected is to be a sub-issue of (`issue.parent`), by its id; null for none.
pub const IssueParent = struct {
    parent: ?[]const u8 = null,
};

/// The issues that are to block the issue selected (`issue.blockedBy`), by their ids.
pub const IssueBlockers = struct {
    blockedBy: []const []const u8 = &.{},
};

/// A label the issues have, by its place in `IssuesModel.labels`, which the issue selected
/// (`issue.label.toggle`) or the sheet New Issue (`issue.new.label.toggle`) takes away where it
/// has it, and is given where not.
pub const LabelToggle = struct {
    label: u32,
};

/// A branch or a tag, by its name as a picker of them offers it (`IssueDetails.refPicker`,
/// `NewIssueModel.refPicker`), which the issue selected (`issue.ref.toggle`) or the sheet New Issue
/// (`issue.new.ref.toggle`) is about no more where it is about it, and is about where not.
pub const RefToggle = struct {
    ref: []const u8,
};

/// An issue, by its id, which blocks the issue selected (`issue.blocker.toggle`) or the one the
/// sheet New Issue writes (`issue.new.blocker.toggle`) no more where it blocks it, and blocks it
/// where not.
pub const BlockerToggle = struct {
    blocker: []const u8,
};

/// A milestone of the sidebar, by its id, whose issues `milestone.select` shows.
pub const MilestoneChoice = struct {
    milestone: []const u8,
};

/// A milestone of the sidebar and one of the items Waits For of its menu, both by their ids
/// (`MilestoneItem.waitOptions`): `milestone.waitFor` makes the first wait for the other, and
/// `milestone.stopWaiting` makes it stop.
pub const MilestoneWaitChoice = struct {
    milestone: []const u8,
    waitsFor: []const u8,
};

/// The text of the issues' search field, which `issues.search` sets; empty for none.
pub const IssueSearch = struct {
    search: []const u8,
};

/// The text of the history's search field, which `history.search` sets; empty for none.
pub const HistorySearch = struct {
    search: []const u8,
};

/// The person whose commits the history lists (`history.author`), by their e-mail address, as a
/// commit's author has it (docs/decisions.md).
pub const AuthorChoice = struct {
    author: []const u8,
};

/// What the list of issues shows: the open ones or the closed ones (`issues.state`).
pub const IssueStateChoice = struct {
    state: IssueState,
};

/// How the area Issues lays out the issues (`issues.layout`): as a list, a board or a graph.
pub const IssuesLayoutChoice = struct {
    issuesLayout: IssuesLayout,
};

/// What the list of issues is sorted by first (`issues.sort`), in the direction it was; a second
/// criterion that is this one goes.
pub const IssueCriterionChoice = struct {
    criterion: IssueCriterion,
};

/// What the issues equal by the first criterion are sorted by (`issues.sort.then`): one but the
/// first's; null for none.
pub const IssueThenChoice = struct {
    criterion: ?IssueCriterion = null,
};

/// The direction of a criterion of the list's order (`issues.sort.reversed`,
/// `issues.sort.then.reversed`): its natural order, or reversed.
pub const IssueDirection = struct {
    reversed: bool,
};

/// A card of the board moved (`issue.move`), or the issue selected by its workflow state's pop-up
/// or Issue › Move to (`WorkflowOption.move`): the issue, by its id, the column it goes to, by its
/// place among the board's columns, as `IssuesModel.columns` lists them, and the card it lands
/// right before there, by its id; none for after every other card of the column.
pub const IssueMoveChoice = struct {
    issue: []const u8,
    column: u32,
    before: ?[]const u8 = null,
};

/// A row of the dialog Edit Columns, by its place in `EditColumnsFields.columns`, which
/// `issues.columns.remove` removes.
pub const ColumnChoice = struct {
    column: u32,
};

/// A row of the dialog Edit Columns moved (`issues.columns.move`), by Move Up, Move Down or a drag:
/// the row, by its place, and the row it lands right before, by its place among the rows as they
/// are; none for after every other row.
pub const ColumnMove = struct {
    column: u32,
    beforeColumn: ?u32 = null,
};

/// A row of the dialog Edit Mirrors, by its place in `EditMirrorsFields.mirrors`, which
/// `issues.mirrors.remove` removes and `issues.mirrors.default` makes the default.
pub const MirrorChoice = struct {
    mirror: u32,
};

/// The label the list of issues is filtered by (`issues.label`): its place in the repository's
/// labels, as `IssuesModel.labels` lists them; null for every label.
pub const LabelChoice = struct {
    label: ?u32 = null,
};

/// The person the list of issues is filtered by (`issues.author`), the author of the issues it
/// shows: their place in the issues' authors, as `IssuesModel.authors` lists them; null for
/// everyone.
pub const IssueAuthorChoice = struct {
    issueAuthor: ?u32 = null,
};

/// A tag of a commit, by its name.
pub const Tag = struct {
    tag: []const u8,
};

/// The params of the confirmation that deletes tags: the commit, and the one tag of it to delete,
/// or null for all of them.
pub const DeleteTagParams = struct {
    sha: []const u8,
    tag: ?[]const u8 = null,
};

pub const Shas = struct {
    shas: []const []const u8,
};

/// What a shell measured of the description of the commit the history shows, collapsed: it is
/// longer than the box it is drawn in, which shows the rest as it scrolls.
pub const DescriptionMeasured = struct {
    overflows: bool,
};

/// A link of the commit the history shows, clicked: the field it is in and its place among the
/// field's parts (`CommitDetails.summaryParts`, `descriptionParts`).
pub const MessageLinkChoice = struct {
    message: MessageField,
    part: u32,
};

pub const MessageField = enum { summary, description };

/// A link of the text of the issue selected, clicked (`issue.link.open`): of its description, or of
/// the comment at this place in the thread, and the link's place among the links of that text, in
/// their order. A link is the runs of a block, one after another, that link to the same address.
pub const IssueLinkChoice = struct {
    comment: ?u32 = null,
    link: u32,
};

/// Where dragged commits were dropped.
pub const DropTarget = union(enum) {
    /// Into the list of commits: right before the commit `sha`, the one of the row above the place,
    /// so under it, or at the newest end, over the first row, without one.
    commitList: MaybeSha,
    /// On a commit, which they are squashed into.
    commit: Commit,
    /// On a branch, which they are picked onto.
    branch: Branch,
};

pub const CommitDrag = struct {
    shas: []const []const u8,
    dropTarget: DropTarget,
};

/// What a confirmation that stashes the changes of the working tree was opened for: the rewrite of
/// the current branch that runs once they are stashed
/// (docs/adr/index.md#0210), a pull that rebases among them, a pull whose merge they are in the way
/// of, and, for the one that overwrites the branch's stash, the stash alone or the switch that
/// leaves the changes
/// (docs/adr/0247-a-stash-is-of-the-branch-it-was-made-on-as-github-desktop-marks-it.md).
pub const StashFor = enum {
    /// The rebase of the rebase dialog, onto the base its form holds.
    rebase,
    /// The rebase onto the compared branch, which the comparison's button starts with the strategy
    /// `rebase`.
    rebaseOntoCompared,
    /// A reorder: of the commits a drag dropped into the list, or of those moved by the keyboard.
    reorder,
    /// A squash of the commits a drag dropped on a commit.
    squash,
    /// The message of an older commit edited, which writes it and those after it again.
    editMessage,
    /// The autosquash of the current branch's `fixup!` and `squash!` commits.
    autosquash,
    /// The restack of a branch and those under it onto their parents
    /// (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
    restack,
    /// Stash All Changes: the stash and nothing after it.
    stash,
    /// A switch of branches that leaves the changes on the branch left.
    checkout,
    /// A pull that rebases the current branch (`Status.pullRebases`).
    pull,
    /// A pull that merges, which fetched and merged nothing: changes are in the way of its merge
    /// (`RemoteEnd.inTheWay`).
    pullMerge,
    /// A revert of a commit, which git refused over changes in its way (`PickEnd.inTheWay`).
    revert,
    /// A cherry-pick, which git refused over changes in its way once it switched to the branch the
    /// commits go onto (`PickEnd.inTheWay`).
    cherryPick,
};

/// The params of `ConfirmOverwriteStashDialog`: what the stash is made for, the branch a switch
/// goes to, the commits a drag dropped and where, and the commit whose message is edited
/// (docs/adr/0247-a-stash-is-of-the-branch-it-was-made-on-as-github-desktop-marks-it.md).
pub const OverwriteStashParams = struct {
    stashFor: StashFor,
    branch: ?[]const u8 = null,
    remote: ?[]const u8 = null,
    shas: ?[]const []const u8 = null,
    dropTarget: ?DropTarget = null,
    sha: ?[]const u8 = null,
    /// The file a stash of `stash` takes alone.
    stashPath: ?[]const u8 = null,
    /// A stash of `stash` takes the files whose boxes are checked alone, where it is true.
    stashChecked: ?bool = null,
};

/// The params of `StashBeforeRebaseDialog`: what it was opened for, the commits a drag dropped
/// and where, for a reorder or a squash a drag asked for, the commit whose message is edited, and
/// the branch a restack is of, that of a branch's menu, null for the current branch. A move by the
/// keyboard is the app core's, and names neither. `ConfirmRebaseForcePushDialog` holds them too, of
/// the rewrite it warns of, one of the rebases, a reorder, a squash, an edit of a message or a
/// restack, which hands them to the question that follows it.
pub const StashBeforeRebaseParams = struct {
    stashFor: StashFor,
    shas: ?[]const []const u8 = null,
    dropTarget: ?DropTarget = null,
    sha: ?[]const u8 = null,
    branch: ?[]const u8 = null,
};

/// The params of `Op.Restack` and `Op.StashAndRestack`: the branch of a branch's menu, null for
/// the current branch (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
pub const RestackParams = struct {
    branch: ?[]const u8 = null,
};

/// The kind of git-flow's branch Start makes: the payload of `gitflow.start.open` and the params of
/// `GitFlowStartDialog` (docs/adr/0300-branches-follow-a-workflow.md).
pub const GitFlowStart = struct {
    kind: GitFlowKind,
};

/// The params of `Op.StashAndRebase`: whether its base is the rebase dialog's or the compared branch.
pub const StashForParams = struct {
    stashFor: StashFor,
};

/// The params of `Op.Rebase`: its base is the compared branch for `rebaseOntoCompared`, which the
/// warning of a force push confirmed; else the rebase dialog's.
pub const RebaseParams = struct {
    stashFor: ?StashFor = null,
};

/// The params of `Op.ReorderCommits`, `Op.StashAndReorder` and `Op.StashAndSquash`: the commits a
/// drag dropped and where; neither for commits moved by the keyboard.
pub const StashedDrop = struct {
    shas: ?[]const []const u8 = null,
    dropTarget: ?DropTarget = null,
};

/// The params of `SquashDialog` and `Op.SquashCommits`: the commits a drag dropped and the commit
/// it dropped them on, which every way to them gives; what `commit.squash` is given: the commits
/// selected and the one they are squashed into, null where fewer than two are selected or the
/// commit of the menu is not one of them.
pub const SquashDrop = struct {
    shas: ?[]const []const u8 = null,
    dropTarget: ?DropTarget = null,
};

pub const Repository = struct {
    repository: []const u8,
};

/// The repository a view or a call is about, or none for the current one.
pub const MaybeRepository = struct {
    repository: ?[]const u8 = null,
};

/// A worktree of the current repository, named by the absolute path of its folder, as
/// `git worktree list` names it and `WorktreeInfo.path` has it: the main one or a linked one
/// (docs/adr/index.md#0115).
pub const Worktree = struct {
    worktree: []const u8,
};

/// A submodule of the working tree open, as a row of the sidebar names it (`SubmoduleItem`): its
/// folder relative to the top of the working tree, and the same folder absolute, the repository a
/// window of its own opens. The folder is no `repository`, which names the repository of the
/// window.
pub const Submodule = struct {
    submodule: []const u8,
    submoduleFolder: []const u8,
};

/// An option of the next commit, which `commitOptions.toggle` turns on or off, in the order of
/// the menu that offers them
/// (docs/adr/index.md#0171).
pub const CommitOption = enum { bypassHooks, signedOffBy, allowEmpty };

pub const CommitOptionToggle = struct {
    option: CommitOption,
};

/// Whose a commit template is: git's, the file `commit.template` names, or GitDesk's, kept with the
/// settings (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
pub const CommitTemplateSource = enum { git, gitdesk };

/// A commit template the menu of the commit form offers, which `commitTemplate.pick` fills the form
/// with: git's, or GitDesk's by its place in the settings' list.
pub const CommitTemplatePick = struct {
    source: CommitTemplateSource,
    /// The place of GitDesk's in the settings' list; 0 for git's.
    place: u32 = 0,
};

pub const MergeStrategy = enum {
    merge,
    squash,
    rebase,

    /// The strategy as the menu under the comparison's button offers it, and the button while it
    /// is picked.
    pub fn text(strategy: MergeStrategy, language: Language) []const u8 {
        const Strategy = MergeStrategy;
        return switch (language) {
            inline else => |in| words.word(Strategy, words.in(in).types.params.mergeStrategyText(Strategy), strategy),
        };
    }
};

pub const MergeStrategyChoice = struct {
    strategy: MergeStrategy,
};

pub const RemoveRepositoryChoice = struct {
    moveToTrash: ?bool = null,
};

pub const MaybeBranch = struct {
    branch: ?[]const u8 = null,
};

/// The branch a checkout goes to, as the action or the menu that asked for it names it: a local
/// one, or with `remote` a remote's, whose local branch is checked out or made; neither for the
/// one the history shows, or the one just created
/// (docs/adr/index.md#0215).
pub const CheckoutParams = struct {
    branch: ?[]const u8 = null,
    remote: ?[]const u8 = null,
};

/// A commit that may be named; what the menu bar's items of a commit are given: the one commit
/// the history has selected, null while none or several are
/// (docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md).
pub const MaybeSha = struct {
    sha: ?[]const u8 = null,
};

/// How a commit made of the changes is folded into an older one by an autosquash: its changes
/// alone (`fixup!`, the older commit's message kept), or its changes and its message (`squash!`).
pub const FixupKind = enum { fixup, squash };

/// The params of `Op.CommitFixup`: the commit of the menu, else the one commit selected, and how the
/// changes are folded into it, which Create Fixup Commit and Create Squash Commit set; both of
/// `ConfirmCommitLargeFilesDialog` where it asked before the commit.
pub const FixupParams = struct {
    sha: ?[]const u8 = null,
    fixup: ?FixupKind = null,
};

/// The commit a question on files over 100 MiB asked before: of the changes included, an amend of
/// the last commit, or a `fixup!` or a `squash!` of an older one (`Op.Commit`, `Op.AmendCommit`,
/// `Op.CommitFixup`).
pub const CommitKind = enum { commit, amend, fixup };

/// The params of `ConfirmCommitLargeFilesDialog`: the commit it asked before, which Commit Anyway
/// makes, with the commit a fixup or a squash is folded into and how.
pub const LargeFilesParams = struct {
    commitKind: CommitKind,
    sha: ?[]const u8 = null,
    fixup: ?FixupKind = null,
};

/// The commit a new branch starts at.
pub const StartPoint = struct {
    startPoint: []const u8,
};

/// The commit a new branch starts at, or none for the current branch.
pub const MaybeStartPoint = struct {
    startPoint: ?[]const u8 = null,
};

/// What the dialog that creates a branch holds: the commit it starts at, or none for the current
/// branch; and opened from the cherry-pick dialog (`picksCommit`), the commit that dialog picks,
/// which the branch made takes, as GitHub Desktop's `startCherryPickWithBranchName` does.
pub const NewBranchParams = struct {
    startPoint: ?[]const u8 = null,
    sha: ?[]const u8 = null,
    picksCommit: ?bool = null,
};

/// What Commit › Create Branch from Commit… is given: the one commit the history has selected,
/// which its condition reads, as the start of the branch; null while none or several are
/// (docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md).
pub const SelectedStart = struct {
    sha: ?[]const u8 = null,
    startPoint: ?[]const u8 = null,
};

/// Where the changes go when the branch is switched: they stay on the
/// branch, stashed, or come along.
pub const LeaveOrBring = enum {
    leave,
    bring,

    /// The choice without the branches it names, which the dialog's model words.
    pub fn text(choice: LeaveOrBring, language: Language) []const u8 {
        const Choice = LeaveOrBring;
        return switch (language) {
            inline else => |in| words.word(Choice, words.in(in).types.params.leaveOrBringText(Choice), choice),
        };
    }
};

pub const SwitchBranchChoice = struct {
    changes: LeaveOrBring,
};

pub const DeleteBranchChoice = struct {
    deleteRemote: ?bool = null,
};

/// What the merge dialog opens with: each fills the field of its name.
pub const MergeParams = struct {
    branch: ?[]const u8 = null,
    mergeOrSquash: ?MergeOrSquash = null,
};

pub const OpenExternalParams = struct {
    path: ?[]const u8 = null,
    worktree: ?[]const u8 = null,
};

pub const CopyParams = struct {
    path: ?[]const u8 = null,
    /// The changed files Copy Paths and Copy Relative Paths copy, a line each (`ChangedFiles`).
    paths: ?[]const []const u8 = null,
    sha: ?[]const u8 = null,
    branch: ?[]const u8 = null,
    /// The remote of the branch of a remote's row menu: its name is copied as `origin/feature`.
    remote: ?[]const u8 = null,
    /// The full name of the ref of a menu of the area Refs.
    ref: ?[]const u8 = null,
};

/// What Export as ZIP… writes the files of: the tag an item of a commit's menu carries, else the
/// branch of a branch's menu, else the commit of a commit's menu.
pub const ExportParams = struct {
    sha: ?[]const u8 = null,
    branch: ?[]const u8 = null,
    tag: ?[]const u8 = null,
};

pub const CherryPickParams = struct {
    sha: ?[]const u8 = null,
    shas: ?[]const []const u8 = null,
};

/// A file that may be named; what the menu bar's items of a file are given: the changed file
/// selected in the changes, the file of a commit selected in the history, null while none is
/// (docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md).
pub const MaybePath = struct {
    path: ?[]const u8 = null,
};

/// The changed files an item acts on, as GitHub Desktop's menu of a changed file does
/// (docs/decisions.md): one alone (`path`), or two or more (`paths`), never both. Of the menu, its
/// file, or the files selected where it is one of several selected; of the menu bar, the file
/// selected or the files selected together; neither while none is
/// (docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md).
pub const ChangedFiles = struct {
    path: ?[]const u8 = null,
    paths: ?[]const []const u8 = null,
};

/// The file a stash takes alone, the changed file whose menu stashes it, as Tower's "Stash
/// <file>" does, or the files whose boxes are checked; neither where a stash takes every change
/// (docs/decisions.md).
pub const StashPath = struct {
    stashPath: ?[]const u8 = null,
    stashChecked: ?bool = null,
};

/// The files a stash takes alone, the others left; null where it takes every change
/// (docs/decisions.md).
pub const StashFiles = struct {
    paths: ?[]const []const u8 = null,
};

/// Where the dialog that creates a repository starts, its folder and its name, from the path the
/// dialog that adds one holds, which its "create a repository" takes the place of; and what that
/// action is given (docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md).
pub const NewRepositoryAt = struct {
    name: ?[]const u8 = null,
    path: ?[]const u8 = null,
};

pub const SetCommitOptionParams = struct {
    option: CommitOption,
};

pub const SetMergeStrategyParams = struct {
    strategy: MergeStrategy,
};

/// The order of the commits of the history picked, which `history.order.set` carries.
pub const HistoryOrder = struct {
    order: CommitOrder,
};

/// What `Op.SaveHistoryOptions` changes: the order it names, or with none the graph shown or
/// hidden.
pub const SaveHistoryOptionsParams = struct {
    order: ?CommitOrder = null,
};
