//! The operations on what the views show: the diff, the status, the comparison and the filter,
//! the issues, what writes them and what syncs them, the completion of a field, and the options
//! of the diff, the history, the next commit (its templates too) and the merge.

const std = @import("std");
const uim = @import("uim");
const t = @import("../../types.zig");
const refusals = @import("../refusals.zig");
const head_moves = @import("head_moves.zig");
const errors = @import("errors.zig");
const asked_by_git = @import("../views/questions.zig").asked_by_git;

/// The operations of the area.
pub const operations: []const uim.def.Operation = &.{
    // Load the diff for the selected file, commit(s) or stash file; expand context.
    .{
        .name = .@"Op.LoadDiff",
        .then = .back,
        .mode = .concurrent,
        .request = t.DiffRequest,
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
        .errors = errors.invalid_input_stays,
        .mode = .concurrent,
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
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.Files"},
    },
    // Select an issue, of the list or one the detail names, or open a card of the board, which
    // shows the detail beside it again, or step from the card selected to the one next to it, of
    // the board or the graph; one the issues read hold none of, or a step that finds no card that
    // way, selects nothing, and says nothing. Beside it, the commits that name the issues the
    // graph shows, where HEAD moved since they were read (`ReadNamingCommits`).
    .{
        .name = .@"Op.SelectIssue",
        .then = .to(.@"Op.ReadIssueCommits"),
        .errors = errors.invalid_input_stays,
        .mode = .concurrent,
        .request = t.IssueChoice,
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
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.NamingCommits"},
    },
    // A commit the detail of an issue or the graph of the issues lists, a commit's message names,
    // the blame of the file the area Files shows names, or a tag of the area Refs points at,
    // selected in the history of the branch checked out, with its diff: where the commits loaded
    // don't hold it, the history is searched by its sha, which lists it. One none of them names
    // selects nothing, and says nothing.
    .{
        .name = .@"Op.ShowCommit",
        .then = .to(.HistoryView),
        .errors = errors.invalid_input_stays,
        .mode = .concurrent,
        .request = t.CommitShown,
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
        .errors = errors.invalid_input_stays,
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
        .subject = true,
        .effects = &.{ .@"Git.CreateIssue", .@"Git.Issues", .@"Git.Refs" },
    },
    // Toggle a label, a branch or a tag, or a blocker of the sheet New Issue in or out of its
    // field; one the issues read hold none of, or one the issue can't take, does nothing, and says
    // nothing.
    .{
        .name = .@"Op.EditNewIssue",
        .then = .stay,
        .errors = errors.invalid_input_stays,
        .mode = .concurrent,
    },
    // Begin to edit the title or the description of the issue selected in place, or end it
    // unwritten. With no issue selected it does nothing, and says nothing.
    .{
        .name = .@"Op.EditIssueText",
        .then = .stay,
        .errors = errors.invalid_input_stays,
        .mode = .concurrent,
    },
    // Write a change of the issue selected: the title or the description edited, a label, a branch
    // or a tag, or a blocker given or taken away, its milestone or its parent; or move the issue of
    // a card of the board to a place in a column, which shows there while the call runs; then read
    // the issues again, whether the write failed or not. A change that names what the issues read
    // hold none of, or a text not edited, and a move where the card can't land or would land where
    // it is, do nothing, and say nothing.
    issueEdit(.@"Op.EditIssue"),
    // Make a milestone of the sidebar wait for another, or stop waiting for it; then read the issues
    // again, whether the write failed or not. A milestone the issues read hold none of, or one the
    // menu doesn't offer, does nothing, and says nothing.
    .{
        .name = .@"Op.EditMilestone",
        .then = .stay,
        .errors = errors.invalid_input_stays,
        .request = t.MilestoneEdit,
        .subject = true,
        .effects = &.{ .@"Git.EditMilestone", .@"Git.Issues", .@"Git.Refs" },
    },
    // Add a row to the list of the dialog Edit Columns, remove one or move one; a row the list has
    // not, or a move where it is, does nothing, and says nothing.
    .{
        .name = .@"Op.EditColumns",
        .then = .stay,
        .errors = errors.invalid_input_stays,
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
        .subject = true,
        .effects = &.{ .@"Git.EditWorkflowStates", .@"Git.Status", .@"Git.Diff", .@"Git.Refs", .@"Git.Issues" },
    },
    // Add a row to the list of the dialog Edit Mirrors, remove one or pick the default; a row the
    // list has not, or the default picked again, does nothing, and says nothing.
    .{
        .name = .@"Op.EditMirrorRows",
        .then = .stay,
        .errors = errors.invalid_input_stays,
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
        .errors = &[_]uim.def.ErrorRoute{.{ .name = .@"Form.Invalid", .do = .stay }} ++ refused_rows,
        .request = t.MirrorsEdit,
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
        .subject = true,
        .effects = issue_edited,
    },
    // Close the issue selected, or open it again, and read the issues again.
    issueEdit(.@"Op.CloseIssue"),
    issueEdit(.@"Op.ReopenIssue"),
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
        .subject = true,
    },
    // Compute ahead/behind commit lists against the compare branch, or clear them. A name that no
    // branch to compare with has compares nothing, and says nothing.
    .{
        .name = .@"Op.LoadCompare",
        .then = .stay,
        .errors = errors.invalid_input_stays,
        .mode = .concurrent,
        .params = t.MaybeBranch,
        .request = t.MaybeBranch,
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
    },
    // Select text of the diff shown, or all of it; from its menu, the menu closes. A selection
    // of rows a diff read again no longer has selects nothing, and says nothing.
    .{
        .name = .@"Op.SelectDiffText",
        .then = .back,
        .errors = errors.invalid_input_stays,
        .mode = .concurrent,
    },
    // Select changed files together, which reads no diff. Fewer than two, one named twice, or one
    // that a status since says is no change or the filter hides, selects nothing, and says
    // nothing.
    .{
        .name = .@"Op.SelectChangedFiles",
        .then = .stay,
        .errors = errors.invalid_input_stays,
        .mode = .concurrent,
    },
    // Update which files/hunks/lines are included in the next commit: the changed files of an item
    // that includes or leaves out several are its params (`ChangedFiles`). Where the filter then
    // hides all but one of the changed files selected together, the diff of that one is read.
    .{
        .name = .@"Op.UpdatePartialSelection",
        .then = .to(.@"Op.ReadDiffLeft"),
        .mode = .concurrent,
        .params = t.ChangedFiles,
    },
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
        .errors = errors.invalid_input_stays,
        .mode = .concurrent,
        .request = t.DiffRequest,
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
    // Persist hide-whitespace and the layout (unified, split or words); white space hidden or
    // shown reads the status and the diff shown again, and a layout reads nothing. It changes no
    // repository: it writes the app's saved state, in that turn, and waits for no writer of the
    // repository.
    .{
        .name = .@"Op.SaveDiffSettings",
        .effects = &.{ .@"State.ShowDiffs", .@"Git.Status", .@"Git.Diff" },
        .then = .stay,
        .params = t.SaveDiffSettingsParams,
        .request = t.DiffSettings,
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
        .subject = true,
        .reads = true,
    },
    // Toggle a commit option (bypass hooks, signed-off-by, allow empty).
    .{ .name = .@"Op.SetCommitOption", .then = .back, .mode = .concurrent, .params = t.CommitOptionToggle },
    // Fill the commit form with a commit template, in place of what it held
    // (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
    .{ .name = .@"Op.PickCommitTemplate", .then = .back, .mode = .concurrent, .params = t.CommitTemplatePick },
    // Choose the strategy for the compare-view merge button.
    .{ .name = .@"Op.SetMergeStrategy", .then = .back, .mode = .concurrent, .params = t.MergeStrategyChoice },
};

/// What a write of a change of the issue selected runs, then reads again.
const issue_edited: []const uim.def.Name = &.{ .@"Git.EditIssue", .@"Git.Issues", .@"Git.Refs" };

/// A write of a change of the issue selected that names what the issues read hold none of does
/// nothing, and says nothing: an edit, a close, and an open again.
fn issueEdit(comptime name: uim.def.Name) uim.def.Operation {
    return .{
        .name = name,
        .then = .stay,
        .errors = errors.invalid_input_stays,
        .request = t.IssueEdit,
        .subject = true,
        .effects = issue_edited,
    };
}

/// The errors of the executor's refusal of the mirrors, which the dialog Edit Mirrors says on the
/// row it refuses: one per reason of the refusal, which stays, quiet. A reason added to
/// `t.MirrorRefusal.Reason` is of a row, unless it is named here: `noWorkTree` refuses the whole
/// list, and shows as the app's error, as it does for the workflow states.
const refused_rows = rows: {
    var routes: []const uim.def.ErrorRoute = &.{};
    for (std.enums.values(t.MirrorRefusal.Reason)) |reason| switch (reason) {
        .noWorkTree => {},
        else => routes = routes ++ &[_]uim.def.ErrorRoute{
            .{ .name = refusals.mirrorErrorName(reason), .do = .stay, .quiet = true },
        },
    };
    break :rows routes;
};
