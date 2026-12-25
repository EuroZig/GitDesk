//! Why an action of a control is not offered, the control's help while it is dimmed: a sentence of
//! at most 75 characters, with no period, that says what to do where something can be done
//! (docs/adr/0230-the-ui-machine-and-its-format.md). Their words in each language are in
//! `src/words/en/withheld.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const core = @import("../../app.zig");
const M = core.M;
const t = core.t;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const count = words.count;
const Language = t.Language;
const operationWords = @import("words.zig").operationWords;

/// Why the remote's button is not offered: while a call of the remote runs it says what its help
/// says then, and on a detached HEAD GitHub Desktop's words of its disabled button.
pub fn remoteActionWithheld(language: Language, reason: t.RemoteActionWithheld) []const u8 {
    return switch (reason) {
        .noRepository => plain(language, .no_repository_open),
        .busy => plain(language, .hang_on),
        .rebasing => plain(language, .rebase_in_progress),
        .detached => plain(language, .cannot_publish_detached),
    };
}

/// Why Fetch is not offered.
pub fn fetchWithheld(language: Language, reason: t.FetchWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noRepository => .no_repository_open,
        .noRemote => .no_remote_to_fetch,
        .busy => .remote_busy,
    });
}

/// Why Pull is not offered, with the `operation` that waits.
pub fn pullWithheld(a: Allocator, language: Language, reason: t.PullWithheld, operation: ?t.Operation) []const u8 {
    return plain(language, switch (reason) {
        .noRepository => .no_repository_open,
        .noRemote => .no_remote_to_pull,
        .busy => .remote_busy,
        .rebasing => .rebase_waits,
        .detached => .detached_pull,
        .unborn => .unborn_pull,
        .waiting => return continueOrAbortFirst(a, language, operation),
        .unpublished => .unpublished_pull,
        .upToDate => .up_to_date_pull,
        .ahead => .ahead_pull,
    });
}

/// Why Push is not offered.
pub fn pushWithheld(language: Language, reason: t.PushWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noRepository => .no_repository_open,
        .rebasing => .rebase_waits,
        .detached => .detached_push,
        .unborn => .no_commits_yet,
        .busy => .remote_busy,
        .upToDate => .up_to_date_push,
        .behind => .behind_push,
        .diverged => .diverged_push,
    });
}

/// Why Push Branch… is not offered.
pub fn pushBranchWithheld(language: Language, reason: t.PushBranchWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noRepository => .no_repository_open,
        .noRemote => .no_remote_to_push_to,
        .busy => .remote_busy,
        .rebasing => .rebase_waits,
        .detached => .detached_push,
        .unborn => .no_commits_yet,
    });
}

/// Why Stash All Changes is not offered, with the operation that waits and the number of files
/// still `conflicted`.
pub fn stashWithheld(
    a: Allocator,
    language: Language,
    reason: t.StashWithheld,
    operation: ?t.Operation,
    conflicted: u32,
) []const u8 {
    return switch (reason) {
        .noRepository => plain(language, .no_repository_open),
        .noChanges => plain(language, .no_changes_to_stash),
        .conflicted => resolveFirst(a, language, conflicted),
        .waiting => continueOrAbortFirst(a, language, operation),
        .notOnBranch => plain(language, .stash_needs_branch),
    };
}

/// Why Create Patch… or Apply Patch… is not offered, the reasons of Apply Patch… being some of
/// those of Create Patch…, with the operation that waits and the number of files still `conflicted`.
pub fn patchFilesWithheld(
    a: Allocator,
    language: Language,
    reason: t.ChangesPatchWithheld,
    operation: ?t.Operation,
    conflicted: u32,
) []const u8 {
    return switch (reason) {
        .noRepository => plain(language, .no_repository_open),
        .nothingIncluded => plain(language, .nothing_included_in_patch),
        .conflicted => resolveFirst(a, language, conflicted),
        .waiting => continueOrAbortFirst(a, language, operation),
    };
}

/// Why Apply Patch is not offered, as `patchFilesWithheld` says it.
pub fn applyPatchWithheld(
    a: Allocator,
    language: Language,
    reason: t.ApplyPatchWithheld,
    operation: ?t.Operation,
    conflicted: u32,
) []const u8 {
    return patchFilesWithheld(a, language, widened(t.ChangesPatchWithheld, reason), operation, conflicted);
}

/// `reason`, a case of a reason whose cases are some of `Wide`'s, as the case of `Wide` of its name.
/// It is inline so that a case known at compile time, one of the cases a reason shares with `Wide`
/// beside its own, is widened alone.
pub inline fn widened(comptime Wide: type, reason: anytype) Wide {
    return switch (reason) {
        inline else => |same| @field(Wide, @tagName(same)),
    };
}

/// Why Stash Checked Files is not offered, as `stashWithheld` says it, or no box is checked, or
/// every one is (docs/decisions.md).
pub fn stashCheckedWithheld(
    a: Allocator,
    language: Language,
    reason: t.StashCheckedWithheld,
    operation: ?t.Operation,
    conflicted: u32,
) []const u8 {
    return switch (reason) {
        .noneChecked => plain(language, .none_checked),
        .allChecked => plain(language, .all_checked),
        inline else => |same| stashWithheld(a, language, widened(t.StashWithheld, same), operation, conflicted),
    };
}

/// That `operation`, which waits, is to be continued or aborted first: "Continue or abort the
/// merge first". The conflicts a command left that is over, which nothing continues, are resolved.
fn continueOrAbortFirst(a: Allocator, language: Language, operation: ?t.Operation) []const u8 {
    const named = operationWords(language, operation orelse .conflictsLeft) orelse
        return plain(language, .resolve_conflicted_first);
    return say(a, language, .continue_or_abort_first, .{ .operation = named.object });
}

/// Why New Branch… is not offered, with the `operation` that waits.
pub fn createBranchWithheld(
    a: Allocator,
    language: Language,
    reason: t.CreateBranchWithheld,
    operation: ?t.Operation,
) []const u8 {
    return switch (reason) {
        .noRepository => plain(language, .no_repository_open),
        .waiting => continueOrAbortFirst(a, language, operation),
        .unborn => plain(language, .unborn_new_branch),
    };
}

/// Why a checkout of a branch is not offered, with the `operation` that waits. The reasons of a
/// row's checkout are among those of Check Out of a menu.
pub fn checkoutWithheld(
    a: Allocator,
    language: Language,
    reason: t.CheckoutSelectedWithheld,
    operation: ?t.Operation,
) []const u8 {
    return switch (reason) {
        .noRepository => plain(language, .no_repository_open),
        .notOther => plain(language, .select_other_branch),
        .waiting => continueOrAbortFirst(a, language, operation),
    };
}

/// Why Create Branch from Entry… and Reset to Entry… are not offered, with the `operation` that
/// waits.
pub fn entryWithheld(
    a: Allocator,
    language: Language,
    reason: t.EntryWithheld,
    operation: ?t.Operation,
) []const u8 {
    return switch (reason) {
        .waiting => continueOrAbortFirst(a, language, operation),
        .noEntry => plain(language, .select_reflog_entry),
    };
}

/// Why Close Issue is not offered (docs/adr/0286-issues-are-an-area-of-the-window.md). The detail
/// shows it for an open issue alone.
pub fn closeIssueWithheld(language: Language, reason: t.CloseIssueWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noIssue => .no_issue_selected,
        .closed => .issue_closed,
        .openSubIssues => .open_sub_issues,
    });
}

/// Why Reopen Issue is not offered. The detail shows it for a closed issue alone.
pub fn reopenIssueWithheld(language: Language, reason: t.ReopenIssueWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noIssue => .no_issue_selected,
        .open => .issue_open,
        .closedAbove => .parent_closed,
    });
}

/// Why Sync Issues is not offered.
pub fn syncIssuesWithheld(language: Language, reason: t.SyncIssuesWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noRemote => .no_remote_to_sync,
        .busy => .remote_busy,
    });
}

/// Why Edit Columns is not offered.
pub fn editColumnsWithheld(language: Language, reason: t.EditColumnsWithheld) []const u8 {
    return plain(language, switch (reason) {
        .unread => .issues_unread,
        .overridden => .workflow_overridden,
    });
}

/// Why Edit Mirrors is not offered.
pub fn editMirrorsWithheld(language: Language, reason: t.EditMirrorsWithheld) []const u8 {
    return plain(language, switch (reason) {
        .unread => .issues_unread,
    });
}

/// Why Rename… of the current branch is not offered.
pub fn renameBranchWithheld(language: Language, reason: t.RenameBranchWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noRepository => .no_repository_open,
        .rebasing => .rebase_waits,
        .detached => .detached_rename,
        .unborn => .no_commits_yet,
        .defaultPublished => .default_published,
    });
}

/// Why Rename… of a worktree's menu is not offered.
pub fn worktreeRenameWithheld(language: Language, reason: t.WorktreeRenameWithheld) []const u8 {
    return plain(language, switch (reason) {
        .main => .main_worktree_unrenamable,
        .listed => .listed_worktree_unrenamable,
    });
}

/// Why Delete… of the current branch is not offered, with the `operation` that waits.
pub fn deleteBranchWithheld(
    a: Allocator,
    language: Language,
    reason: t.DeleteBranchWithheld,
    operation: ?t.Operation,
) []const u8 {
    return switch (reason) {
        .noRepository => plain(language, .no_repository_open),
        .rebasing => plain(language, .rebase_waits),
        .detached => plain(language, .detached_delete),
        .unborn => plain(language, .no_commits_yet),
        .defaultBranch => plain(language, .default_undeletable),
        .waiting => continueOrAbortFirst(a, language, operation),
    };
}

/// Why Restack is not offered, with the `operation` that waits
/// (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
pub fn restackWithheld(
    a: Allocator,
    language: Language,
    reason: t.RestackWithheld,
    operation: ?t.Operation,
) []const u8 {
    return switch (reason) {
        .noRepository => plain(language, .no_repository_open),
        .waiting => continueOrAbortFirst(a, language, operation),
        .noParent => plain(language, .stacked_on_none),
        .inWorktree => plain(language, .stack_in_worktree),
        .upToDate => plain(language, .stack_up_to_date),
    };
}

/// Why `action`, a merge, a squash and merge or a rebase of the current branch, is not offered,
/// with the `operation` that waits.
pub fn mergeWithheld(
    a: Allocator,
    language: Language,
    reason: t.MergeWithheld,
    action: M.Action,
    operation: ?t.Operation,
) []const u8 {
    return switch (reason) {
        .noRepository => plain(language, .no_repository_open),
        .rebasing => plain(language, .rebase_waits),
        .detached => if (action == .@"branch.rebase.open")
            plain(language, .detached_rebase)
        else
            plain(language, .detached_merge),
        .unborn => plain(language, .no_commits_yet),
        .waiting => continueOrAbortFirst(a, language, operation),
    };
}

/// Why the commit is not offered, with the number of files still `conflicted`.
pub fn commitWithheld(a: Allocator, language: Language, reason: t.CommitWithheld, conflicted: u32) []const u8 {
    return switch (reason) {
        .nothingIncluded => plain(language, .include_files),
        .conflicted => resolveFirst(a, language, conflicted),
    };
}

/// Why continuing is not offered, for `reason`, with the number of files still `conflicted`; at a
/// patch not applied, a rebase's is a commit, as `operation` says
/// (docs/adr/index.md#0178).
pub fn continueWithheld(
    a: Allocator,
    language: Language,
    reason: t.ContinueWithheld,
    operation: ?t.Operation,
    conflicted: u32,
) []const u8 {
    return switch (reason) {
        .nothingWaits => plain(language, .nothing_waits),
        .conflictsLeft => plain(language, .last_conflict_ends),
        .conflicted => resolveFirst(a, language, conflicted),
        .changesAtEditStop => plain(language, .changes_at_edit_stop),
        .patchNotApplied => if (operation == .rebase)
            plain(language, .commit_not_applied_skip)
        else
            plain(language, .patch_not_applied_skip),
    };
}

/// That the `conflicted` files are to be resolved first.
fn resolveFirst(a: Allocator, language: Language, conflicted: u32) []const u8 {
    return say(a, language, .resolve_first, .{ .count = count(conflicted) });
}

/// Why merging the branch compared is not offered, with the `strategy` picked and the `operation`
/// that waits.
pub fn mergeComparedWithheld(
    a: Allocator,
    language: Language,
    reason: t.MergeComparedWithheld,
    strategy: t.MergeStrategy,
    operation: ?t.Operation,
) []const u8 {
    return switch (reason) {
        .notComparing => plain(language, .choose_compared),
        .rebasing => plain(language, .rebase_waits),
        .detached => if (strategy == .rebase)
            plain(language, .detached_rebase)
        else
            plain(language, .detached_merge),
        .unborn => plain(language, .no_commits_yet),
        .waiting => continueOrAbortFirst(a, language, operation),
        .nothingBehind => plain(language, .nothing_behind),
        .unrelated => plain(language, .unrelated_histories),
    };
}

/// Why comparing the current branch with another is not offered.
pub fn compareWithheld(language: Language, reason: t.CompareWithheld) []const u8 {
    return plain(language, switch (reason) {
        .showsOther => .shows_other,
        .noOtherBranch => .no_other_branch,
    });
}

/// Why Branch › Compare to Branch is not offered.
pub fn compareToBranchWithheld(language: Language, reason: t.CompareToBranchWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noRepository => .no_repository_open,
        .rebasing => .rebase_waits,
        .detached => .detached_compare,
    });
}

/// Why an item of one file is not offered: no file is selected, or several are.
pub fn oneFileWithheld(language: Language, reason: t.OneFileWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noRepository => .no_repository_open,
        .notOne => .select_one_file,
    });
}

/// Why Open in Diff Tool is not offered.
pub fn diffToolWithheld(language: Language, reason: t.DiffToolWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noRepository => .no_repository_open,
        .notOne => .select_one_file,
        .notCompared => .nothing_to_compare,
        .noTool => .choose_diff_tool,
    });
}

/// Why an item that acts on the changed files selected is not offered.
pub fn filesWithheld(language: Language, reason: t.FilesWithheld) []const u8 {
    return plain(language, switch (reason) {
        .noRepository => .no_repository_open,
        .noFile => .select_changed_file,
    });
}

/// Why Include and Exclude Selected Files are not offered.
pub fn severalFilesWithheld(language: Language, reason: t.SeveralFilesWithheld) []const u8 {
    return plain(language, switch (reason) {
        .notSeveral => .select_several_files,
    });
}

/// Why an item of the menu Commit is not offered, for a reason of any of the conditions of the
/// commits selected, whose cases share their names (`t.ReorderWithheld` and the others), with the
/// `operation` that waits.
pub fn selectedCommitsWithheld(
    a: Allocator,
    language: Language,
    comptime Reason: type,
    reason: Reason,
    operation: ?t.Operation,
) []const u8 {
    comptime {
        for (selected_commits_reasons) |Listed| {
            if (Listed == Reason) break;
        } else @compileError("not a reason of the commits selected: " ++ @typeName(Reason));
    }
    return switch (reason) {
        inline else => |r| switch (comptime @field(SelectedCommitsReason, @tagName(r))) {
            .waiting => continueOrAbortFirst(a, language, operation),
            inline else => |same| plain(language, comptime selectedCommitsText(same)),
        },
    };
}

/// The reasons of the conditions of the commits selected, each of them one case or more of
/// `SelectedCommitsReason`.
const selected_commits_reasons = [_]type{
    t.OneCommitWithheld,  t.RevertWithheld,           t.CherryPickWithheld,
    t.AmendWithheld,      t.CheckoutCommitWithheld,   t.ResetWithheld,
    t.TagWithheld,        t.PatchWithheld,            t.ReorderWithheld,
    t.SquashWithheld,     t.EditMessageWithheld,      t.FixupWithheld,
    t.AutosquashWithheld, t.BranchFromCommitWithheld,
};

/// The cases of the reasons of the commits selected, which share their names: each is a case of
/// one of `selected_commits_reasons` or more.
const SelectedCommitsReason = enum {
    waiting,
    moving,
    otherBranch,
    comparing,
    searching,
    fileHistory,
    byAuthor,
    notOne,
    noneSelected,
    notSeveral,
    mergeInTheWay,
    notHead,
    head,
    pushed,
    notRewritable,
    afterMerge,
    untagged,
    merge,
    amending,
    nothingIncluded,
    pastMerge,
    noFixups,
};

comptime {
    for (std.meta.tags(SelectedCommitsReason)) |case| {
        for (selected_commits_reasons) |Reason| {
            if (@hasField(Reason, @tagName(case))) break;
        } else @compileError("no reason of the commits selected is " ++ @tagName(case));
    }
}

/// The text of a reason of the conditions of the commits selected, but `waiting`, whose text
/// names the operation.
fn selectedCommitsText(comptime reason: SelectedCommitsReason) words.PlainId {
    return switch (reason) {
        .waiting => @compileError("the text of waiting names the operation"),
        .moving => .finish_moving,
        .otherBranch => .other_branch_commits,
        .comparing => .clear_comparison,
        .searching => .clear_search,
        .fileHistory => .show_all_to_change,
        .byAuthor => .show_everyones_to_change,
        .notOne => .select_one_commit,
        .noneSelected => .select_to_reorder,
        .notSeveral => .select_to_squash,
        .mergeInTheWay => .merge_before_squash,
        .notHead => .amend_latest_only,
        .head => .head_checked_out,
        .pushed => .reset_pushed,
        .notRewritable => .merge_before_reorder,
        .afterMerge => .merge_before_edit,
        .untagged => .untagged_commit,
        .merge => .merge_has_no_patch,
        .amending => .finish_amending,
        .nothingIncluded => .include_files,
        .pastMerge => .merge_before_fixup,
        .noFixups => .no_fixups,
    };
}

test "why continuing is not offered is worded for each reason, with the files still conflicted" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const en: Language = .english;
    const expectEqualStrings = std.testing.expectEqualStrings;
    try expectEqualStrings("Nothing waits to be continued", continueWithheld(a, en, .nothingWaits, null, 0));
    try expectEqualStrings(
        "Nothing waits to be continued: resolving the last conflicted file ends this",
        continueWithheld(a, en, .conflictsLeft, .conflictsLeft, 1),
    );
    try expectEqualStrings("Resolve 1 conflicted file first", continueWithheld(a, en, .conflicted, .merge, 1));
    try expectEqualStrings("Resolve 3 conflicted files first", continueWithheld(a, en, .conflicted, .merge, 3));
    try expectEqualStrings(
        "Commit or discard your changes to tracked files to continue the rebase",
        continueWithheld(a, en, .changesAtEditStop, .rebase, 0),
    );
    try expectEqualStrings(
        "None of the patch's changes are applied: skip it instead",
        continueWithheld(a, en, .patchNotApplied, .am, 0),
    );
    try expectEqualStrings(
        "None of the commit's changes are applied: skip it instead",
        continueWithheld(a, en, .patchNotApplied, .rebase, 0),
    );
}
