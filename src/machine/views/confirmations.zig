//! The dialog of an error, the confirmations asked before a change, and the alert that says the
//! command line tool is installed.

const uim = @import("uim");
const t = @import("../../types.zig");
const dialogs = @import("dialogs.zig");
const activated = dialogs.activated;
const cancel = dialogs.cancel;
const confirm = dialogs.confirm;

pub const views: []const uim.def.View = &.{
    // Generic error from an operation: it holds the error that opened it, which words it.
    .{
        .name = .ErrorDialog,
        .kind = .dialog,
        .view_model = t.ErrorModel,
        .actions = &.{
            .{ .name = .@"dialog.submit", .do = .back },
            cancel,
            activated,
            .{ .name = .@"error.openInTerminal", .do = .to(.@"Op.OpenExternal"), .when = .failedInGit },
            // The status after a command couldn't be read: it is read again
            // (docs/adr/index.md#0137).
            .{
                .name = .@"status.readAgain",
                .do = .to(.@"Op.RefreshStatus"),
                .then = .back,
                .when = .statusUnread,
            },
        },
    },
    // The alert Install Command Line Tool… ends with: the link it made, or the file there it left
    // as it was (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
    .{
        .name = .CommandLineToolInstalledDialog,
        .kind = .dialog,
        .view_model = t.ToolInstalledModel,
        .actions = &.{
            .{ .name = .@"dialog.submit", .do = .back },
            cancel,
            activated,
        },
    },
    // Confirm discarding the changes of a file, of lines or of a hunk.
    confirm(.ConfirmDiscardChangesDialog, t.DiscardParams, .@"Op.DiscardChanges", .dont_show_again),
    // Branch › Discard All Changes…
    confirm(.ConfirmDiscardAllChangesDialog, null, .@"Op.DiscardChanges", .none),
    // Confirm dropping the stash.
    confirm(.ConfirmDiscardStashDialog, null, .@"Op.DiscardStash", .dont_show_again),
    // A branch has one stash: stashing where it has one asks first, and overwrites it (params:
    // what the stash is made for, the branch a switch goes to, a drag's drop), as GitHub Desktop
    // does (ADR 0247).
    confirm(.ConfirmOverwriteStashDialog, t.OverwriteStashParams, .@"OverwriteStash.Route", .none),
    // Checking out a commit detaches HEAD.
    confirm(.ConfirmCheckoutCommitDialog, t.Commit, .@"Op.CheckoutCommit", .dont_show_again),
    // Are you sure you want to force push?
    confirm(.ConfirmForcePushDialog, null, .@"Op.ForcePush", .dont_show_again),
    // Confirm undoing the last commit.
    confirm(.ConfirmUndoCommitDialog, null, .@"Op.UndoCommit", .dont_show_again),
    // Confirm removing a linked worktree.
    confirm(.ConfirmRemoveWorktreeDialog, t.Worktree, .@"Op.RemoveWorktree", .dont_show_again),
    // Confirm removing the submodule of the menu it was opened from, as Tower's Delete Submodule
    // asks.
    confirm(.ConfirmRemoveSubmoduleDialog, t.Submodule, .@"Op.RemoveSubmodule", .none),
    // Remove the remote of the menu it was opened from, which names the local branches that track
    // it: they are left without an upstream.
    confirm(.ConfirmRemoveRemoteDialog, t.Remote, .@"Op.RemoveRemote", .none),
    // Some included changes are hidden by the filter.
    confirm(.ConfirmCommitFilteredChangesDialog, null, .@"Op.Commit", .dont_show_again),
    // A commit takes files over 100 MiB that Git LFS doesn't store, which the error it holds names:
    // Commit Anyway makes the commit it asked before, and Cancel leaves the form as it was, as
    // GitHub Desktop's `OversizedFiles` asks (docs/decisions.md).
    confirm(.ConfirmCommitLargeFilesDialog, t.LargeFilesParams, .@"CommitAnyway.Route", .none),
    // Reset the branch to the (unpushed) commit of the menu it was opened from.
    confirm(.ConfirmResetToCommitDialog, t.Commit, .@"Op.ResetToCommit", .none),
    // Reset the current branch, or a detached HEAD, to the commit of an entry of the reflog, which
    // keeps the changes of the working tree (docs/decisions.md).
    confirm(.ConfirmResetToEntryDialog, t.Commit, .@"Op.ResetToEntry", .none),
    // Delete a local tag.
    confirm(.ConfirmDeleteTagDialog, t.DeleteTagParams, .@"Op.DeleteTag", .none),
};
