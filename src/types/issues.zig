//! What a repository keeps of its issues and milestones under `refs/issues/`, as git-native-issuez
//! writes them, and `Git.Issues` reads them
//! (docs/adr/0286-issues-are-an-area-of-the-window.md).

const std = @import("std");
const status = @import("status.zig");
const words = @import("../words.zig");
const Language = @import("settings.zig").Language;
const Author = status.Author;
const CommitInfo = status.CommitInfo;

/// The issues and milestones of the repository of the call's subject, and the labels and workflow
/// states they name. An issue names another, and a milestone, by its id; a label and a workflow
/// state by its place in the lists here.
pub const Issues = struct {
    /// Every issue that is not deleted, newest first, and by its id where two were made in the
    /// same second, as `git issue ls` lists them.
    issues: []const Issue = &.{},
    /// Every milestone, as `git issue milestone ls` lists them: by its due date, those with none
    /// last, then by its name, and each after those it waits for (`Milestone.blockedBy`).
    milestones: []const Milestone = &.{},
    /// The labels the issues have, by their names, each once.
    labels: []const []const u8 = &.{},
    /// The workflow states, in their order: those the settings name (`issue.workflowStates`), then
    /// those only an issue names, by their names.
    workflowStates: []const []const u8 = &.{},
    /// How many of `workflowStates`, the first, the settings name; the rest only an issue names,
    /// and a card is moved into none of them, as git-native-issuez's board moves none there.
    configuredStates: u32 = 0,
    /// Where the settings' workflow states come from.
    workflowSource: WorkflowSource = .defaults,
    /// How many issues are not pushed to the remote a fetch of the current branch uses, as
    /// git-native-issuez's status counts them (`git issue status`): written or changed here since
    /// they were last pushed there, or never pushed. Zero without a remote.
    notPushed: u32 = 0,
    /// How many issues git-native-issuez could not merge by itself, which `git issue` resolves:
    /// those a merge left with changes in conflict, and those of the remote a fetch of the current
    /// branch uses that it refused to merge (quarantined), unless one kept its own over them.
    unmerged: u32 = 0,
    /// The logins on the default mirror's forge of the people the issues name, their authors, the
    /// authors of their comments and their assignees, each e-mail once, as git-native-issuez
    /// mentions them in an issue's text (`@ada`): the login their `[person]` of `.gitissuez` has on
    /// that mirror, else the one the forge's noreply address names (`ada@users.noreply.github.com`).
    /// None without a default mirror, and none for a person neither gives one.
    logins: []const Login = &.{},
    /// The mirrors of the work tree's `.gitissuez`, the forges the issues are mirrored to, in the
    /// order the file names them; none without the file.
    mirrors: []const IssueMirror = &.{},
    /// The branches and tags of the repository as the issues were read, which an issue can be
    /// about: the local branches, then the remotes' branches (`origin/main`), then the tags, each
    /// by its name, and each name once, of the first kind it is. A remote's `HEAD` is none.
    refs: []const KnownRef = &.{},
};

/// A mirror of `.gitissuez`, `[mirror "<name>"]`: a forge the issues are mirrored to.
pub const IssueMirror = struct {
    /// Its name, which names it for good: its state, its trust and the people's logins on it.
    name: []const u8,
    /// Its repository, as the file has it: `github:acme/app`, `forgejo:git.example.com/acme/app`.
    address: []const u8,
    /// What its issues' ids are shown with (`gh` in `gh#40`); empty for none, its name then.
    alias: []const u8 = "",
    /// The issues go there where one forge has to be picked: the only mirror, or the one
    /// `[mirrors] default` names.
    isDefault: bool = false,
    /// This clone trusts its address, which a sync of the mirrors runs only then: git's config
    /// `issue.mirror.<name>.trusted` names its repository.
    trusted: bool = false,
};

/// The mirrors `Git.EditMirrors` leaves in the work tree's `.gitissuez`, the whole list, as
/// `git issue mirror add` and `remove` write them: a mirror of the file no row names is removed,
/// and this clone stops trusting it; a row whose name a mirror of the file has is that mirror,
/// kept, its address and alias as the row has them; any other row is a mirror added. A mirror
/// added, or kept with the address of another repository, is trusted in this clone. The rows of
/// mirrors kept stay in the file's order, and those added follow it in theirs.
pub const MirrorsEdit = struct {
    mirrors: []const MirrorRow = &.{},

    /// Why the edit is refused for what its rows hold alone, as the executor refuses it before it
    /// writes anything; null where they hold what they may. Their addresses the executor reads.
    pub fn refusal(edit: MirrorsEdit) ?MirrorRefusal {
        var defaults: u32 = 0;
        for (edit.mirrors, 0..) |row, i| {
            if (mirrorRefusal(edit.mirrors, i)) |refused| return refused;
            defaults += @intFromBool(row.isDefault);
        }
        return if (defaults > 1) .{ .reason = .defaults } else null;
    }
};

/// A mirror as the dialog Edit Mirrors leaves it.
pub const MirrorRow = struct {
    /// The name of a mirror of the file, kept, or the one a mirror added is given (`isMirrorName`).
    name: []const u8,
    /// Its repository, as `.gitissuez` names one or as it was pasted: a web or git URL
    /// (`https://codeberg.org/acme/app`, `git@github.com:acme/app.git`) or `forge:owner/repo`,
    /// `forge:host/owner/repo`.
    address: []const u8,
    /// Empty for none.
    alias: []const u8 = "",
    /// The forge that runs the host of a URL on an instance none is known for; null for none.
    forge: ?MirrorForge = null,
    /// The issues go there where there are several mirrors; the only one is without it.
    isDefault: bool = false,
};

/// A forge a mirror can be on.
pub const MirrorForge = enum { github, gitea, forgejo };

/// Why the row at `at` of `rows` is refused for what it holds: a name that is none of a mirror's,
/// an alias that is none, or one a row before it has as its name or alias, or the row's own name.
/// Null where it is one the list may hold there; its address the executor reads.
pub fn mirrorRefusal(rows: []const MirrorRow, at: usize) ?MirrorRefusal {
    const row = rows[at];
    if (row.name.len == 0) return .{ .reason = .unnamed };
    if (!isMirrorName(row.name)) return .{ .reason = .invalidName, .name = row.name };
    if (row.alias.len != 0 and !isMirrorName(row.alias)) return .{ .reason = .invalidAlias, .name = row.alias };
    if (std.ascii.eqlIgnoreCase(row.alias, row.name)) return .{ .reason = .repeated, .name = row.alias };
    for (rows[0..at]) |before| {
        for ([_][]const u8{ row.name, row.alias }) |mine| {
            if (mine.len == 0) continue;
            if (std.ascii.eqlIgnoreCase(mine, before.name) or std.ascii.eqlIgnoreCase(mine, before.alias))
                return .{ .reason = .repeated, .name = mine };
        }
    }
    return null;
}

/// Whether `name` is one of a mirror, and of an alias, as git-native-issuez takes it
/// (`validMirrorName`): a letter, then letters, digits and `-`, at most 64.
pub fn isMirrorName(name: []const u8) bool {
    if (name.len == 0 or name.len > 64 or !std.ascii.isAlphabetic(name[0])) return false;
    for (name) |c| if (!std.ascii.isAlphanumeric(c) and c != '-') return false;
    return true;
}

/// Why an edit of the mirrors is refused, before anything is written, with the name, the alias,
/// the address or the host it is refused for: the executor's refusal, which fails with an error
/// of the machine per reason and `name` as its cause, and the error of a row of the dialog Edit
/// Mirrors. The app core words it in the session's language.
pub const MirrorRefusal = struct {
    reason: Reason,
    name: []const u8 = "",

    pub const Reason = enum {
        /// A mirror has no name.
        unnamed,
        /// A name is not one of a mirror.
        invalidName,
        /// An alias is not one.
        invalidAlias,
        /// A name or an alias is another mirror's name or alias, or an alias the mirror's own name.
        repeated,
        /// An address names no repository.
        invalidAddress,
        /// A URL is on a host no forge is known for, and none was picked.
        unknownForge,
        /// Two mirrors are of one repository: `name` is the second's.
        sameRepository,
        /// Two mirrors are the default.
        defaults,
        /// The repository has no working tree, whose `.gitissuez` holds them.
        noWorkTree,
    };
};

/// Where the workflow states the settings name come from, as git-native-issuez reads them: git's
/// config overrides `.gitissuez`, which overrides the defaults.
pub const WorkflowSource = enum {
    /// Neither names any: git-native-issuez's own, `backlog,ready,in-progress,review`.
    defaults,
    /// `[issue] workflowStates` of the work tree's `.gitissuez`, which is committed and shared.
    file,
    /// `issue.workflowStates` of git's config.
    gitConfig,
};

/// The workflow states `Git.EditWorkflowStates` writes to `[issue] workflowStates` of the work
/// tree's `.gitissuez`, unset where they are the defaults, and the issues it moves, in one batch,
/// all or none, from a state renamed to its new name. A name is lowercase letters, digits and `-`,
/// a letter first, at most 64 (`isWorkflowState`).
pub const WorkflowStatesEdit = struct {
    /// The states, in their order, each once; at least one.
    states: []const []const u8,
    /// The states renamed, each once: an issue in one, its own or, open and naming none, the first
    /// the settings named, is moved to its new name, one of `states`.
    renames: []const WorkflowRename = &.{},

    /// Why the edit is refused for what it holds alone, as the executor refuses it before it writes
    /// anything; null where it holds what it may.
    pub fn refusal(edit: WorkflowStatesEdit) ?WorkflowRefusal {
        if (edit.states.len == 0) return .{ .reason = .none };
        for (0..edit.states.len) |i| if (stateRefusal(edit.states, i)) |refused| return refused;
        for (edit.renames, 0..) |rename, i| {
            if (!isWorkflowState(rename.from)) return .{ .reason = .invalid, .name = rename.from };
            // A state is renamed to one of the list.
            for (edit.states) |state| {
                if (std.mem.eql(u8, state, rename.to)) break;
            } else return .{ .reason = .unlisted, .name = rename.to };
            for (edit.renames[0..i]) |before| {
                if (std.mem.eql(u8, before.from, rename.from)) return .{ .reason = .repeated, .name = rename.from };
                if (std.mem.eql(u8, before.to, rename.to)) return .{ .reason = .repeated, .name = rename.to };
            }
        }
        return null;
    }
};

/// Why the state at `at` of `states` is refused: it has no name, its name is none of a workflow
/// state, or a state before it has that name. Null where it is one the list may hold there.
pub fn stateRefusal(states: []const []const u8, at: usize) ?WorkflowRefusal {
    const state = states[at];
    if (state.len == 0) return .{ .reason = .unnamed };
    if (!isWorkflowState(state)) return .{ .reason = .invalid, .name = state };
    for (states[0..at]) |before| {
        if (std.mem.eql(u8, before, state)) return .{ .reason = .repeated, .name = state };
    }
    return null;
}

/// Whether `name` is one of a workflow state, as git-native-issuez takes it (`isSlug`): lowercase
/// letters, digits and `-`, a letter first, at most 64.
pub fn isWorkflowState(name: []const u8) bool {
    if (name.len == 0 or name.len > 64 or !std.ascii.isLower(name[0])) return false;
    for (name) |c| if (!std.ascii.isLower(c) and !std.ascii.isDigit(c) and c != '-') return false;
    return true;
}

/// Why an edit of the workflow states is refused, before anything is written, with the name it is
/// refused for, where one is: the executor's refusal, which fails with an error of the machine per
/// reason and `name` as its cause, and the error of a row of the dialog Edit Columns. The app core
/// words it in the session's language.
pub const WorkflowRefusal = struct {
    reason: Reason,
    name: []const u8 = "",

    pub const Reason = enum {
        /// The list names no state.
        none,
        /// A state has no name.
        unnamed,
        /// A name is not one of a workflow state.
        invalid,
        /// A state is renamed to one the list doesn't hold.
        unlisted,
        /// A name is in the list twice, or two renames are of one state or to one.
        repeated,
        /// The repository has no working tree, whose `.gitissuez` holds them.
        noWorkTree,
        /// git's config sets them, which overrides `.gitissuez`.
        overridden,
    };
};

/// A workflow state in the list of the dialog Edit Columns: the name it is given, and the one it
/// had as the settings named it, which tells a rename, whose issues move with it, from a state
/// removed and another added; null for a state added.
pub const WorkflowColumn = struct {
    name: []const u8,
    was: ?[]const u8 = null,
};

/// A workflow state renamed: `from` is its name before, `to` its name in the new list.
pub const WorkflowRename = struct {
    from: []const u8,
    to: []const u8,
};

/// A person's login on the default mirror's forge.
pub const Login = struct {
    /// Their e-mail address, as an issue names them.
    email: []const u8,
    login: []const u8,
};

/// An issue is open work, or done: closed, or in a state git's config counts as done
/// (`issue.doneStates`, `wontfix` and `duplicate` where it names none).
pub const IssueState = enum {
    open,
    closed,

    /// Its words: "Open", "Closed", the list's choice of what it shows and the detail's state.
    pub fn text(state: IssueState, language: Language) []const u8 {
        return switch (language) {
            inline else => |in| words.word(IssueState, words.in(in).types.issues.issueStateText(IssueState), state),
        };
    }

    /// The help of its choice over the list: "Show the open issues".
    pub fn help(state: IssueState, language: Language) []const u8 {
        return switch (language) {
            inline else => |in| words.word(IssueState, words.in(in).types.issues.issueStateHelp(IssueState), state),
        };
    }
};

/// How the area Issues lays out the issues the filter shows: as a list, nested under their
/// parents; as a board, a column per workflow state and done work last; or as a graph on a grid,
/// with the commits and the people they name
/// (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md).
pub const IssuesLayout = enum {
    list,
    board,
    graph,

    /// Its words, as the toolbar's control names it: "List", "Board", "Graph".
    pub fn text(layout: IssuesLayout, language: Language) []const u8 {
        const Layout = IssuesLayout;
        return switch (language) {
            inline else => |in| words.word(Layout, words.in(in).types.issues.issuesLayoutText(Layout), layout),
        };
    }

    /// The title of its item of View: "Show as List", "Show as Board", "Show as Graph".
    pub fn item(layout: IssuesLayout, language: Language) []const u8 {
        const Layout = IssuesLayout;
        return switch (language) {
            inline else => |in| words.word(Layout, words.in(in).types.issues.issuesLayoutItem(Layout), layout),
        };
    }
};

/// What the list of the issues is sorted by, as `git issue ls --sort` sorts them, each in its
/// natural order, which `IssueSorting.reversed` turns around.
pub const IssueCriterion = enum {
    /// When it was written (`Issue.author`): the newest first.
    created,
    /// When it last changed (`Issue.updated`): the newest first.
    updated,
    /// Its priority (`Issue.priority`): the highest first, and those with none last.
    priority,
    /// Its state: open work first, by its workflow state in the order of `Issues.workflowStates`,
    /// then done work.
    state,
    /// The person's order (`Issue.rank`), as the board has it.
    rank,

    /// Its words, as a control names what the list is sorted by: "Date Created", "Manual".
    pub fn text(criterion: IssueCriterion, language: Language) []const u8 {
        const Criterion = IssueCriterion;
        return switch (language) {
            inline else => |in| {
                const cases = comptime words.in(in).types.issues.issueCriterionText(Criterion);
                return words.word(Criterion, cases, criterion);
            },
        };
    }

    /// The words of its natural order, as a control names that direction: "Newest First".
    pub fn natural(criterion: IssueCriterion, language: Language) []const u8 {
        const Criterion = IssueCriterion;
        return switch (language) {
            inline else => |in| {
                const cases = comptime words.in(in).types.issues.issueCriterionNatural(Criterion);
                return words.word(Criterion, cases, criterion);
            },
        };
    }

    /// The words of its order reversed (`IssueSorting.reversed`): "Oldest First".
    pub fn reversed(criterion: IssueCriterion, language: Language) []const u8 {
        const Criterion = IssueCriterion;
        return switch (language) {
            inline else => |in| {
                const cases = comptime words.in(in).types.issues.issueCriterionReversed(Criterion);
                return words.word(Criterion, cases, criterion);
            },
        };
    }
};

/// A criterion of the order of the list, in its natural order or reversed.
pub const IssueSorting = struct {
    criterion: IssueCriterion,
    reversed: bool = false,
};

/// The order of the list of the issues, or of each column of the board: by one criterion, and the
/// issues equal by it by a second, never the first's, as the views of git-native-issuez's terminal
/// UI sort them (`sort`, `reverse`, `then`, `thenReverse`). With a second, the times of `created`
/// and `updated` are equal on the same day where the window is, so it orders the issues of a day.
/// Two issues equal by both are in the order of their ids, as `git issue ls` lists them.
pub const IssueOrder = struct {
    first: IssueSorting = .{ .criterion = .created },
    then: ?IssueSorting = null,

    /// The board's order a window starts with: the person's.
    pub const manual: IssueOrder = .{ .first = .{ .criterion = .rank } };

    /// Whether the person orders the cards of the board by hand in it, as git-native-issuez's
    /// board lets them (`byHand`): sorted by Manual first, top first; or by Manual second, top
    /// first, among the cards equal by the first.
    pub fn byHand(order: IssueOrder) bool {
        if (order.first.criterion == .rank) return !order.first.reversed;
        const then = order.then orelse return false;
        return then.criterion == .rank and !then.reversed;
    }
};

/// An issue's priority, as git-native-issuez reads its field `Priority`: one of four levels, the
/// lowest first.
pub const IssuePriority = enum { low, medium, high, critical };

pub const Issue = struct {
    /// The id git-native-issuez gave it, whole: a UUID.
    id: []const u8,
    /// Its id as git-native-issuez shortens it, which `git issue` takes in its place: the first
    /// characters.
    shortId: []const u8,
    /// Its ids on the forges the repository's `.gitissuez` mirrors its issues to (`gh#40`), in the
    /// order it lists the mirrors: on each, the number the first of its `Provider-ID`s that names
    /// that mirror's repository gives, as git-native-issuez's `show` lists them.
    forgeIds: []const ForgeId = &.{},
    /// Its number on the default mirror's forge (the only mirror, or the one `[mirrors] default`
    /// names), which `#40` names; null where it is not there.
    number: ?u64 = null,
    /// Every `Provider-ID` of its history as it was written (`github:owner/repo#40`), its root's
    /// first.
    providerIds: []const []const u8 = &.{},
    title: []const u8,
    state: IssueState,
    /// Its labels, each by its place in `Issues.labels`, in the order of the names.
    labels: []const u32 = &.{},
    /// The branches and tags it is about, in their order, as git-native-issuez keeps them
    /// (`X-Refs`, which a writer before its 0.9 wrote as the one `X-Ref`).
    refs: []const AboutRef = &.{},
    /// The id of its milestone, one of `Issues.milestones`: its own, else its parent's, which a
    /// sub-issue is in unless it names another or none. Null for none, one that is not there, and
    /// one given up (`retired`).
    milestone: ?[]const u8 = null,
    /// The id of the issue it is a sub-issue of, one of `Issues.issues`; null for none, or one that
    /// is not there or would make a cycle.
    parent: ?[]const u8 = null,
    /// The ids of the issues that block it, each of `Issues.issues`, open or done.
    blockedBy: []const []const u8 = &.{},
    /// Its workflow state, by its place in `Issues.workflowStates`: the one it names, else the
    /// first. Null for an issue that is done.
    workflow: ?u32 = null,
    /// Its place in the order the person gave the issues of its column, its workflow state's or
    /// done work's, as git-native-issuez writes it (`X-Rank`): a key of digits and lowercase
    /// letters. Null for one with none, and for one that is not valid. The order is
    /// `git issue ls --sort rank`'s: those with a key first, by their keys' bytes, then those
    /// without, the oldest made first; by id where two are the same.
    rank: ?[]const u8 = null,
    /// Who wrote it, and when.
    author: Author,
    /// When it last changed: the time of the newest commit of its history, in seconds since
    /// 1970-01-01 00:00 UTC; null where that is the one it was written with, at `author.time`.
    updated: ?i64 = null,
    /// Its priority; null for none, and for a value that is none of the four levels.
    priority: ?IssuePriority = null,
    /// The e-mail addresses of the people it is assigned to, in their order, as git-native-issuez
    /// names them (`X-Assignees`).
    assignees: []const []const u8 = &.{},
    /// The text under the title; empty for none.
    description: []const u8 = "",
    /// How many times its description was edited after it was written, as git-native-issuez
    /// counts them: an edit of it fails where it was edited since (`DescriptionEdit.edits`).
    descriptionEdits: u32 = 0,
    /// What was written on it, oldest first: no change of a field or of its state alone, and no
    /// comment deleted.
    comments: []const IssueComment = &.{},
    /// The commit it was closed with, as its `Fixed-By` names it, as it was written (`git issue
    /// close --fixed-by`): a sha or a part of one; null for none.
    fixedBy: ?[]const u8 = null,
};

/// The commits of the history of a commit that may be related to an issue, which
/// `Git.IssueCommits` finds: the commit its `Fixed-By` names, and those whose message holds one of
/// the texts that name it (docs/adr/0286-issues-are-an-area-of-the-window.md). The app core keeps
/// those whose message names it as the links of a message resolve them.
pub const IssueCommitsRequest = struct {
    /// The id of the issue, one of `Issues.issues`.
    issue: []const u8,
    /// The sha of the newest commit of the history searched, the whole of it: HEAD's.
    from: []const u8,
    /// The issue's `Fixed-By`; null for none.
    fixedBy: ?[]const u8 = null,
    /// The first characters of the issue's id, which every text that names it by its id holds,
    /// whatever the case of its letters.
    prefix: []const u8,
    /// The numbers of the issue on the forges, each once: a message that holds `#` and one of them
    /// with no digit after it may name it (`gh#40`, `#40`, `github:owner/repo#40`).
    numbers: []const u64 = &.{},
};

/// The commits `Git.IssueCommits` found, newest first, each once.
pub const IssueCommits = struct {
    /// The commit of the history searched whose sha the `Fixed-By` starts with, as git finds a
    /// commit by a part of its sha; null where it names none of it.
    fixedBy: ?[]const u8 = null,
    /// That commit first, then those whose message, the summary or the description, holds the
    /// issue's prefix whatever the case of its letters, or `#` and one of its numbers with no digit
    /// after it.
    commits: []const CommitInfo = &.{},
};

/// The commits of the history of a commit whose message may name one of the issues the graph of
/// the issues shows, which `Git.NamingCommits` finds in one walk of the history: those whose
/// message holds one of the texts that name an issue, as `IssueCommitsRequest` holds them for one
/// (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md). The app core keeps those
/// whose message names an issue as the links of a message resolve them.
pub const NamingCommitsRequest = struct {
    /// The sha of the newest commit of the history searched, the whole of it: HEAD's.
    from: []const u8,
    /// The first characters of the ids of the issues, each once, whatever the case of their
    /// letters.
    prefixes: []const []const u8 = &.{},
    /// The numbers of the issues on the forges, each once, as `IssueCommitsRequest.numbers`.
    numbers: []const u64 = &.{},
};

/// The commits `Git.NamingCommits` found, newest first, each once: those whose message, the summary
/// or the description, holds one of the prefixes whatever the case of its letters, or `#` and one
/// of the numbers with no digit after it.
pub const NamingCommits = struct {
    commits: []const CommitInfo = &.{},
};

/// A branch or a tag an issue is about, as git-native-issuez names it: a name git takes for a ref
/// (`main`, `feature/rows`, `refs/tags/v1`).
pub const AboutRef = struct {
    name: []const u8,
    /// The repository had a branch or a tag of that name as the issues were read: a branch of its
    /// own, or of a remote's as its last fetch saw it (`origin/main` and `main` name
    /// `refs/remotes/origin/main`), or a tag; a name of `refs/` is that ref.
    there: bool = false,
};

/// A branch or a tag of the repository, which an issue can be about: by the name git takes for it.
pub const KnownRef = struct {
    /// `main`, `origin/main`, `v1.0`.
    name: []const u8,
    kind: RefKind,
};

/// What a name an issue is about names in the repository.
pub const RefKind = enum {
    /// A local branch.
    branch,
    /// A branch of a remote, as its last fetch saw it: `origin/main`.
    remoteBranch,
    tag,
};

/// An issue's id on a forge a mirror of `.gitissuez` names: `gh#40`.
pub const ForgeId = struct {
    /// The mirror's name in `.gitissuez`.
    mirror: []const u8,
    /// What the id is shown with: the mirror's alias, else its name.
    label: []const u8,
    /// The issue's number on that forge.
    number: u64,
};

pub const IssueComment = struct {
    /// Who wrote it, and when.
    author: Author,
    text: []const u8,
};

/// An issue `Git.CreateIssue` writes, by whom git's identity names, now: its labels and the branches
/// and tags it is about by their names, the milestone, the parent and the issues that block it by
/// their ids.
pub const NewIssue = struct {
    title: []const u8,
    /// The text under the title; empty for none.
    description: []const u8 = "",
    labels: []const []const u8 = &.{},
    /// The branches and tags it is about, in their order, each as git takes a ref's name and with
    /// no comma, which git-native-issuez refuses among several and reads back split alone.
    refs: []const []const u8 = &.{},
    /// An open milestone of `Issues.milestones`; null for none, and its parent's for a sub-issue.
    milestone: ?[]const u8 = null,
    parent: ?[]const u8 = null,
    blockedBy: []const []const u8 = &.{},
};

/// The issue `Git.CreateIssue` made.
pub const CreatedIssue = struct {
    /// The id git-native-issuez gave it, whole.
    id: []const u8,
};

/// A change of an issue `Git.EditIssue` writes, by whom git's identity names, now.
pub const IssueEdit = struct {
    /// The id of the issue, one of `Issues.issues`.
    issue: []const u8,
    change: IssueChange,
};

/// What a change of an issue changes. Labels, the branches and tags it is about and blockers are
/// given and taken away, so that those another gave or took meanwhile stay as they are.
pub const IssueChange = union(enum) {
    /// Its title, one line.
    title: []const u8,
    /// The text under its title, which fails where it was edited since it was read.
    description: DescriptionEdit,
    /// Labels, by their names.
    labels: Additions,
    /// The branches and tags it is about, by their names: those given after those it is about, in
    /// their order. None given has a comma, as `NewIssue.refs` has none.
    refs: Additions,
    /// An open milestone; none for none, not even its parent's.
    milestone: MaybeId,
    /// The issue it is a sub-issue of; none for none.
    parent: MaybeId,
    /// The issues that block it, by their ids.
    blockedBy: Additions,
    /// A comment on it, as it was written.
    comment: []const u8,
    /// Closed, or open again.
    state: IssueState,
    /// Closed, with the commit HEAD names as its `Fixed-By`, as `git issue close --fixed-by`
    /// writes it: the commit just made, whose message closes it. HEAD naming none, it is closed
    /// with none.
    closedByHead,
    /// To a workflow state or to done work, at a place in the person's order there.
    move: IssueMove,
};

/// An issue moved to a column, a workflow state's or done work's, and placed in the order there
/// (`Issue.rank`), as `git issue edit --workflow --before` writes it: its own change and the keys
/// of those the place needs keys for, in one write, all or none.
pub const IssueMove = struct {
    to: IssueColumn,
    place: IssuePlace,
};

/// A column of the issues: the open ones in a workflow state, or the done ones.
pub const IssueColumn = union(enum) {
    /// A workflow state of git's config, one of `Issues.workflowStates`, by its name. An issue that
    /// is done is open again in it.
    workflow: []const u8,
    /// Done work: an issue that is open is closed.
    done,
};

/// Where in its column's order an issue goes, among the others of the column. Those above it
/// that have no key get keys, as the order shows them.
pub const IssuePlace = union(enum) {
    /// Right before the issue of this id, in the order of that issue's column.
    before: []const u8,
    /// Right after the issue of this id, in the order of that issue's column.
    after: []const u8,
    /// After every other issue of the column.
    last,
};

/// A new description of an issue, written where it was edited as many times as `edits` says, as
/// the person read it; else `Git.EditIssue` fails with `Issue.Changed`, and writes nothing
/// (git-native-issuez's `expect_edits`).
pub const DescriptionEdit = struct {
    /// Empty for none.
    text: []const u8,
    edits: u32,
};

/// An issue or a milestone a change names, by its id; null for none.
pub const MaybeId = struct {
    id: ?[]const u8 = null,
};

/// Names or ids given, and taken away.
pub const Additions = struct {
    add: []const []const u8 = &.{},
    remove: []const []const u8 = &.{},
};

/// A text of an issue the detail edits in place.
pub const IssueText = enum { title, description };

/// Whether a milestone is worked on, done, or given up.
pub const MilestoneStatus = enum { open, completed, retired };

pub const Milestone = struct {
    /// The id git-native-issuez gave it, whole: a UUID.
    id: []const u8,
    name: []const u8,
    status: MilestoneStatus,
    /// Of the issues in it, those that have no sub-issue, its own and those of its issues':
    /// how many are done, and how many there are.
    done: u32,
    total: u32,
    /// The milestones it waits for, which are to be reached first, by their ids: those of
    /// `Issues.milestones`, as `git issue milestone edit --blocked-by` gave them.
    blockedBy: []const []const u8 = &.{},
    /// One of `blockedBy` is open, which `git issue milestone complete` refuses it for.
    blocked: bool = false,
};

/// A change of a milestone `Git.EditMilestone` writes, by whom git's identity names, now: the
/// milestones it waits for given and taken away, by their ids, as `git issue milestone edit
/// --blocked-by` and `--unblock` write them, so that those another gave or took meanwhile stay as
/// they are. One given is of `Issues.milestones`, not the milestone itself, and doesn't wait for it
/// through those it waits for; else the library refuses the change, and writes nothing.
pub const MilestoneEdit = struct {
    /// The id of the milestone, one of `Issues.milestones`.
    milestone: []const u8,
    blockedBy: Additions,
};
