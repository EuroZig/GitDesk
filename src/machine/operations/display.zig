//! The operations on what the views show: the diff, the status, the comparison and the filter,
//! the issues, what writes them and what syncs them, and the options of the diff, the next commit and the merge.

const uim = @import("uim");
const t = @import("../../types.zig");
const kept = @import("../kept.zig");
const head_moves = @import("head_moves.zig");
const asked_by_git = @import("../views/questions.zig").asked_by_git;

/// The operations of the area, those with effects keeping what `kept.Of` gives between their
/// steps.
pub const operations: []const uim.def.Operation = &.{
    // Load the diff for the selected file, commit(s) or stash file; expand context.
    .{
        .name = .@"Op.LoadDiff",
        .then = .back,
        .mode = .concurrent,
        .request = t.DiffRequest,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{ .@"Git.Diff", .@"Git.Status" },
    },
    // Read the status of the repository again, the diff that is shown, the reflog where it was
    // read, what a change from outside that moved HEAD changed, and last the issues
    // (docs/adr/0286-issues-are-an-area-of-the-window.md).
    .{
        .name = .@"Op.RefreshStatus",
        .then = .stay,
        .mode = .concurrent,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = head_moves.effects(&.{
            .@"Git.Status", .@"Git.Diff", .@"Git.Compare", .@"Git.Issues",
        }),
    },
    // Read the issues and milestones the repository keeps, as a window opens a working tree, once
    // the status shows: the window shows its views at once, and a read that fails says nothing
    // (docs/adr/0286-issues-are-an-area-of-the-window.md).
    .{
        .name = .@"Op.ReadIssues",
        .then = .to(.@"App.Route"),
        .mode = .concurrent,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.Issues"},
    },
    // The same, once the window opened the worktree a request from outside GitDesk came from: the
    // window goes on to show what the request asks for
    // (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
    .{
        .name = .@"Op.ReadArrivedIssues",
        .then = .to(.@"Arrive.Route"),
        .mode = .concurrent,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.Issues"},
    },
    // Show the area Issues, of every milestone or of the one the sidebar selected; where no issues
    // were read in the working tree open, read them, and say why where that fails; beside them,
    // HEAD's files (`ReadHeadFiles`) and the commits that name the issues the graph shows
    // (`ReadNamingCommits`); then the commits related to the issue selected. A milestone the
    // issues read hold none of shows nothing, and says nothing
    // (docs/adr/0286-issues-are-an-area-of-the-window.md).
    .{
        .name = .@"Op.ShowIssues",
        .then = .to(.@"Op.ReadIssueCommits"),
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.Issues"},
        .starts = &.{ .ReadHeadFiles, .ReadNamingCommits },
    },
    // Read the files of HEAD's tree, which an issue's text completes after `\` and refers to as a
    // path, as the task `ReadHeadFiles`; a read that fails says nothing
    // (docs/adr/0308-an-operation-or-an-action-starts-and-stops-tasks-beside-its-target.md).
    .{
        .name = .@"Op.ReadHeadFiles",
        .then = .stay,
        .mode = .concurrent,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.Files"},
    },
    // Select an issue, of the list or one the detail names, or open a card of the board, which
    // shows the detail beside it again; one the issues read hold none of selects nothing, and
    // says nothing. Beside it, the commits that name the issues the graph shows, where HEAD moved
    // since they were read (`ReadNamingCommits`).
    .{
        .name = .@"Op.SelectIssue",
        .then = .to(.@"Op.ReadIssueCommits"),
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
        .starts = &.{.ReadNamingCommits},
    },
    // Read the commits of HEAD's history related to the issue selected, as it is selected and as
    // the area is shown, and as the detail shows again what it hid: one search of the whole
    // history, whose commits the detail lists. With no issue selected, no commit to search from,
    // or the detail hidden beside the board, it reads nothing, and says nothing
    // (docs/adr/0286-issues-are-an-area-of-the-window.md).
    .{
        .name = .@"Op.ReadIssueCommits",
        .then = .to(.IssuesView),
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .to(.IssuesView), .quiet = true }},
        .mode = .concurrent,
        .request = t.IssueCommitsRequest,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.IssueCommits"},
    },
    // Read the commits of HEAD's history whose messages name the issues the graph of the issues
    // shows, as the task `ReadNamingCommits`: one search of the whole history for all of them,
    // whose commits the graph shows beside the issues they name. A read that fails says nothing
    // (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md).
    .{
        .name = .@"Op.ReadNamingCommits",
        .then = .stay,
        .mode = .concurrent,
        .request = t.NamingCommitsRequest,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.NamingCommits"},
    },
    // A commit the detail of an issue or the graph of the issues lists, the blame of the file the
    // area Files shows names, or
    // a tag of the area Refs points at,
    // selected in the history of the branch checked out, with its diff: where the commits loaded
    // don't hold it, the history is searched by its sha, which lists it. One neither names selects
    // nothing, and says nothing.
    .{
        .name = .@"Op.ShowCommit",
        .then = .to(.HistoryView),
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
        .request = t.IssueCommitShown,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{ .@"Git.Log", .@"Git.Diff" },
    },
    // Set the search text of the issues, which of them the list shows, Open or Closed, the label
    // they have or the person who wrote them, lay them out as a list, a board or a graph, sort the
    // list or the board, show the graph's commits and people or hide them, or hide the detail
    // beside the board and the graph and show it again, which reads the commits of the issue
    // selected where the detail shows it again, and beside it the commits that name the issues the
    // graph shows where it shows more of them (`ReadNamingCommits`); a label or an author the
    // issues read have none of filters nothing, and a second criterion that is the first's sorts
    // by nothing, and says nothing.
    .{
        .name = .@"Op.FilterIssues",
        .then = .to(.@"Op.ReadIssueCommits"),
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
        .starts = &.{.ReadNamingCommits},
    },
    // Write the issue of the sheet New Issue, and read the issues again, whether the write failed
    // or not; the issue made is selected. The sheet stays open where its form is not valid, and
    // shows why. This and each write of the issues below read every ref between the write and the
    // issues, where the area Refs shows them: an issue is a ref under `refs/issues/`.
    .{
        .name = .@"Op.CreateIssue",
        .then = .back,
        .errors = &.{.{ .name = .@"Form.Invalid", .do = .stay }},
        .request = t.NewIssue,
        .keeps_of = kept.Of,
        .subject = true,
        .effects = &.{ .@"Git.CreateIssue", .@"Git.Issues", .@"Git.Refs" },
    },
    // Begin to edit the title or the description of the issue selected in place, or end it
    // unwritten. With no issue selected it does nothing, and says nothing.
    .{
        .name = .@"Op.EditIssueText",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
    },
    // Write a change of the issue selected: the title or the description edited, its labels, its
    // milestone, its parent or what blocks it; or move the issue of a card of the board to a place
    // in a column, which shows there while the call runs; then read the issues again, whether the
    // write failed or not. A title that is not valid stays in its field, which says why; a change
    // that names what the issues read hold none of, or changes nothing, and a move where the card
    // can't land or would land where it is, do nothing, and say nothing.
    .{
        .name = .@"Op.EditIssue",
        .then = .stay,
        .errors = &.{
            .{ .name = .@"Form.Invalid", .do = .stay },
            .{ .name = .@"Input.Invalid", .do = .stay, .quiet = true },
        },
        .request = t.IssueEdit,
        .keeps_of = kept.Of,
        .subject = true,
        .effects = &.{ .@"Git.EditIssue", .@"Git.Issues", .@"Git.Refs" },
    },
    // Make a milestone of the sidebar wait for another, or stop waiting for it; then read the issues
    // again, whether the write failed or not. A milestone the issues read hold none of, or one the
    // menu doesn't offer, does nothing, and says nothing.
    .{
        .name = .@"Op.EditMilestone",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .request = t.MilestoneEdit,
        .keeps_of = kept.Of,
        .subject = true,
        .effects = &.{ .@"Git.EditMilestone", .@"Git.Issues", .@"Git.Refs" },
    },
    // Add a row to the list of the dialog Edit Columns, remove one or move one; a row the list has
    // not, or a move where it is, does nothing, and says nothing.
    .{
        .name = .@"Op.EditColumns",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
    },
    // Write the workflow states the dialog Edit Columns holds to the work tree's `.gitissuez`, and
    // move the issues of a state renamed; then read the status, which lists the file, the diff
    // shown, and the issues again, whether the write failed or not. The dialog stays open where its
    // form is not valid, and shows why.
    .{
        .name = .@"Op.EditWorkflowStates",
        .then = .back,
        .errors = &.{.{ .name = .@"Form.Invalid", .do = .stay }},
        .request = t.WorkflowStatesEdit,
        .keeps_of = kept.Of,
        .subject = true,
        .effects = &.{ .@"Git.EditWorkflowStates", .@"Git.Status", .@"Git.Diff", .@"Git.Refs", .@"Git.Issues" },
    },
    // Add a row to the list of the dialog Edit Mirrors, remove one or pick the default; a row the
    // list has not, or the default picked again, does nothing, and says nothing.
    .{
        .name = .@"Op.EditMirrorRows",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
    },
    // Write the mirrors the dialog Edit Mirrors holds to the work tree's `.gitissuez`; then read the
    // status, which lists the file, the diff shown, and the issues again, whose ids on the forges
    // follow the file, whether the write failed or not. The dialog stays open where its form is not
    // valid, and where the executor refuses the list, with an error per reason of its refusal
    // (`refusals`), which the dialog says on the row it refuses, and nothing else shows: a mirror
    // has no name, a name or an alias is not one, a name or an alias names two mirrors, an address
    // names no repository, a host has no forge known and none picked, two mirrors are of one
    // repository, two are the default.
    .{
        .name = .@"Op.EditMirrors",
        .then = .back,
        .errors = &.{
            .{ .name = .@"Form.Invalid", .do = .stay },
            .{ .name = .@"Issue.MirrorUnnamed", .do = .stay, .quiet = true },
            .{ .name = .@"Issue.MirrorNameInvalid", .do = .stay, .quiet = true },
            .{ .name = .@"Issue.MirrorAliasInvalid", .do = .stay, .quiet = true },
            .{ .name = .@"Issue.MirrorRepeated", .do = .stay, .quiet = true },
            .{ .name = .@"Issue.MirrorAddressInvalid", .do = .stay, .quiet = true },
            .{ .name = .@"Issue.MirrorForgeUnknown", .do = .stay, .quiet = true },
            .{ .name = .@"Issue.MirrorRepositoryRepeated", .do = .stay, .quiet = true },
            .{ .name = .@"Issue.MirrorDefaults", .do = .stay, .quiet = true },
        },
        .request = t.MirrorsEdit,
        .keeps_of = kept.Of,
        .subject = true,
        .effects = &.{ .@"Git.EditMirrors", .@"Git.Status", .@"Git.Diff", .@"Git.Issues" },
    },
    // Write the comment "Add a comment" holds on the issue selected, and read the issues again;
    // done, the field is empty again.
    .{
        .name = .@"Op.CommentOnIssue",
        .then = .stay,
        .errors = &.{
            .{ .name = .@"Form.Invalid", .do = .stay },
            .{ .name = .@"Input.Invalid", .do = .stay, .quiet = true },
        },
        .request = t.IssueEdit,
        .keeps_of = kept.Of,
        .subject = true,
        .effects = &.{ .@"Git.EditIssue", .@"Git.Issues", .@"Git.Refs" },
    },
    // Close the issue selected, or open it again, and read the issues again.
    .{
        .name = .@"Op.CloseIssue",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .request = t.IssueEdit,
        .keeps_of = kept.Of,
        .subject = true,
        .effects = &.{ .@"Git.EditIssue", .@"Git.Issues", .@"Git.Refs" },
    },
    .{
        .name = .@"Op.ReopenIssue",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .request = t.IssueEdit,
        .keeps_of = kept.Of,
        .subject = true,
        .effects = &.{ .@"Git.EditIssue", .@"Git.Issues", .@"Git.Refs" },
    },
    // Merge the issues of the remote a fetch uses, and push them, as `git issue sync` does, then read
    // the issues again, whether the sync failed or not. It asks as a fetch does, and is cancelled
    // as one is.
    .{
        .name = .@"Op.SyncIssues",
        .effects = &.{ .@"Git.SyncIssues", .@"Git.Answer", .@"Git.GiveUp", .@"Git.Issues", .@"Git.Refs" },
        .asks = asked_by_git,
        .then = .back,
        .mode = .detached,
        .cancellable = true,
        .request = t.HeadBranch,
        .keeps_of = kept.Of,
        .subject = true,
    },
    // Compute ahead/behind commit lists against the compare branch, or clear them. A name that no
    // branch to compare with has compares nothing, and says nothing.
    .{
        .name = .@"Op.LoadCompare",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
        .params = t.MaybeBranch,
        .request = t.MaybeBranch,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{ .@"Git.Compare", .@"Git.Status" },
    },
    // Show the commits ahead or behind of the comparison, which holds both.
    .{ .name = .@"Op.ShowCompareTab", .then = .stay, .mode = .concurrent },
    // Show the description of the commit shown whole or collapse it, or take what the shell
    // measured of it collapsed.
    .{ .name = .@"Op.ShowDescription", .then = .stay, .mode = .concurrent },
    // Compare the two versions of the image shown otherwise: side by side, by a swipe, one over the
    // other, or by their difference. It writes the app's saved state, in that turn, as the layout of
    // a diff is written, and reads nothing
    // (docs/adr/0302-how-images-are-compared-is-kept-between-launches.md).
    .{
        .name = .@"Op.CompareImages",
        .then = .stay,
        .mode = .concurrent,
        .effects = &.{.@"State.ShowDiffs"},
        .request = t.DiffSettings,
        .keeps_of = kept.Of,
    },
    // Select text of the diff shown, or all of it; from its menu, the menu closes. A selection
    // of rows a diff read again no longer has selects nothing, and says nothing.
    .{
        .name = .@"Op.SelectDiffText",
        .then = .back,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
    },
    // Select changed files together, which reads no diff. Fewer than two, one named twice, or one
    // that a status since says is no change or the filter hides, selects nothing, and says
    // nothing.
    .{
        .name = .@"Op.SelectChangedFiles",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
    },
    // Update which files/hunks/lines are included in the next commit: the changed files of an item
    // that includes or leaves out several are its params (`ChangedFiles`).
    .{ .name = .@"Op.UpdatePartialSelection", .then = .stay, .mode = .concurrent, .params = t.ChangedFiles },
    // Set the text of the filter of the changed files, toggle one of its options, or clear it; where
    // it hides all but one of the changed files selected together, the diff of that one is read.
    .{
        .name = .@"Op.FilterChanges",
        .then = .to(.@"Op.ReadDiffLeft"),
        .mode = .concurrent,
        .params = t.FilterParams,
    },
    // Read the diff of the one changed file left selected alone of several, as its selection would.
    // Where no file is left so, it reads nothing, and says nothing.
    .{
        .name = .@"Op.ReadDiffLeft",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
        .request = t.DiffRequest,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.Diff"},
    },
    // Set the text of the filter of the list of repositories, which the window keeps, unsaved,
    // while it is open.
    .{ .name = .@"Op.FilterRepositories", .then = .stay, .mode = .concurrent },
    // Set the text of the filter of the branches to compare with, which the window keeps, unsaved,
    // while it is open.
    .{ .name = .@"Op.FilterCompareBranches", .then = .stay, .mode = .concurrent },
    // Hold what a field of the commit form, of an issue's detail or of the sheet New Issue has
    // before its caret, which the list of its view completes the word at the end of, or the
    // placeholder of the commit form selected, whose values the list offers; put a value picked in
    // its place; or close the list.
    .{ .name = .@"Op.Complete", .then = .stay, .mode = .concurrent, .params = t.CompletionParams },
    // Persist hide-whitespace and unified/split; white space hidden or shown reads the status and
    // the diff shown again, and a layout reads nothing. It changes no repository: it writes the
    // app's saved state, in that turn, and waits for no writer of the repository.
    .{
        .name = .@"Op.SaveDiffSettings",
        .effects = &.{ .@"State.ShowDiffs", .@"Git.Status", .@"Git.Diff" },
        .then = .stay,
        .params = t.SaveDiffSettingsParams,
        .request = t.DiffSettings,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
    },
    // Persist the history's graph on or off and the order of its commits, in every window; the
    // order reads the status again, with the commits loaded of HEAD's history in it, and the
    // first page of the branch shown, and the graph reads nothing. It writes the app's saved
    // state, in that turn, and waits for no writer of the repository
    // (docs/decisions.md, "The graph of the history").
    .{
        .name = .@"Op.SaveHistoryOptions",
        .effects = &.{ .@"State.HistoryOptions", .@"Git.Status", .@"Git.Log" },
        .then = .stay,
        .params = t.SaveHistoryOptionsParams,
        .request = t.HistoryOptions,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
    },
    // Toggle a commit option (bypass hooks, signed-off-by, allow empty).
    .{ .name = .@"Op.SetCommitOption", .then = .back, .mode = .concurrent, .params = t.SetCommitOptionParams },
    // Fill the commit form with a commit template, in place of what it held
    // (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
    .{ .name = .@"Op.PickCommitTemplate", .then = .back, .mode = .concurrent, .params = t.CommitTemplatePick },
    // Choose the strategy for the compare-view merge button.
    .{ .name = .@"Op.SetMergeStrategy", .then = .back, .mode = .concurrent, .params = t.SetMergeStrategyParams },
};
