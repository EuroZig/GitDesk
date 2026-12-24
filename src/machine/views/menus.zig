//! The foldouts, the menus and the popovers over the main views of a repository open.

const uim = @import("uim");
const t = @import("../../types.zig");
const main = @import("main.zig");
const commit = main.commit;
const files = main.files;

/// The menus and the popovers of `showsRepository` (src/machine/conditions.zig) are shown while a
/// repository is open, and close where it is gone, as the main view under them gives way to the
/// blank slate (`of_repository`, src/machine/views/main.zig).
const over_repository: uim.def.Requires = .{ .holds = .repositoryOpen, .otherwise = .back };

/// The foldout, the menu or the popover closed with nothing picked.
const dismiss: uim.def.Action = .{ .name = .dismiss, .do = .back };

pub const views: []const uim.def.View = &.{
    // Repository picker under RepositoryButton: a row switches to its repository, and has no menu
    // (docs/adr/index.md#0223).
    .{
        .name = .RepositoryListFoldout,
        .kind = .foldout,
        .global = true,
        .view_model = t.RepositoryListModel,
        .actions = &.{
            // The repository opens in this window, in place of the one it shows; one open in
            // another window comes to the front
            // (docs/adr/0236-a-machine-has-windows-and-a-repository-opens-in-its-own.md).
            .{ .name = .@"repository.select", .do = .to(.@"Select.Route"), .payload = t.Repository },
            // The repository opens in a window of its own.
            .{ .name = .@"repository.openInNewWindow", .do = .open(.Repository), .payload = t.Repository },
            // The text of its filter, which keeps the repositories whose name it matches, as
            // GitHub Desktop's list does (docs/decisions.md).
            .{
                .name = .@"repositoryList.filter",
                .do = .to(.@"Op.FilterRepositories"),
                .payload = t.RepositoryFilter,
            },
            // Edit Groups…, its last item: the settings show the pane Repositories, where the
            // groups its sections show are made
            // (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
            .{ .name = .@"repositoryList.editGroups", .do = .replace(.@"Op.EditGroups") },
            .{ .name = .@"repositoryList.toggle", .do = .back },
            dismiss,
        },
    },
    // The list of the branches to compare with, under the history's button of the comparison. Its
    // rows and End Comparison send the history's `compare.branch.select` and `compare.clear`, which
    // close it first; its filter keeps the branches whose name it matches, as GitHub Desktop's
    // list of branches does.
    .{
        .name = .CompareListFoldout,
        .kind = .foldout,
        .requires = over_repository,
        .view_model = t.CompareListModel,
        .actions = &.{
            .{
                .name = .@"compareList.filter",
                .do = .to(.@"Op.FilterCompareBranches"),
                .payload = t.CompareFilter,
            },
            .{ .name = .@"compareList.toggle", .do = .back },
            dismiss,
        },
    },
    // Drop-down under RemoteActionMenuButton: Fetch, Force push (when diverged), both global.
    .{
        .name = .RemoteActionMenu,
        .kind = .menu,
        .global = true,
        .requires = over_repository,
        .view_model = t.RemoteMenuModel,
        .actions = &.{
            dismiss,
        },
    },
    // Right-click on a BranchRow (params: branch).
    .{
        .name = .BranchContextMenu,
        .kind = .menu,
        .global = true,
        .requires = over_repository,
        .params = t.Branch,
        .view_model = t.BranchMenuModel,
        .actions = &.{
            .{ .name = .@"branch.checkoutInWorktree", .do = .to(.AddWorktreeDialog) },
            // Pin and Unpin, one of the two, keep the branch at the top of the sidebar or not
            // (docs/adr/0293-a-branch-is-pinned-to-the-top-of-the-sidebar.md).
            .{ .name = .@"branch.pin", .do = .to(.@"Op.PinBranch"), .when = .branchNotPinned },
            .{ .name = .@"branch.unpin", .do = .to(.@"Op.UnpinBranch"), .when = .branchPinned },
            // The files of the branch's tip, as Tower's menu of a branch exports them
            // (docs/decisions.md).
            .{ .name = .@"branch.exportZip", .do = .to(.@"Op.ExportArchive") },
            dismiss,
        },
    },
    // Right-click on a row of a remote's branch (params: remote, branch): Check Out and Copy Branch
    // Name, which act on its branch while it is open (ADR 0215). It takes no global action, as
    // those of a local branch have none of it to act on.
    .{
        .name = .RemoteBranchContextMenu,
        .kind = .menu,
        .requires = over_repository,
        .params = t.RemoteBranch,
        .actions = &.{
            .{ .name = .@"branch.checkoutSelected", .do = .to(.@"Checkout.Route"), .when = .canCheckOutSelected },
            .{ .name = .@"branch.copyName", .do = .to(.@"Op.CopyToClipboard"), .when = .repositoryOpen },
            dismiss,
        },
    },
    // Right-click on a remote's row (params: remote): fetch it, rename it, edit its URL, remove it, as
    // Tower's menu of a remote offers them (docs/decisions.md).
    .{
        .name = .RemoteContextMenu,
        .kind = .menu,
        .global = true,
        .requires = over_repository,
        .params = t.Remote,
        .view_model = t.RemoteContextMenuModel,
        .actions = &.{
            // Fetch upstream, while a fetch can be made, as Tower's menu of a remote fetches it
            // (docs/decisions.md).
            .{ .name = .@"remote.fetchRemote", .do = .to(.@"Op.FetchRemote"), .when = .canFetch },
            // Each carries the remote, its params, as Repository › Remotes sends it.
            .{ .name = .@"remote.rename.open", .do = .to(.RenameRemoteDialog), .payload = t.Remote },
            .{ .name = .@"remote.editUrl.open", .do = .to(.EditRemoteUrlDialog), .payload = t.Remote },
            .{ .name = .@"remote.remove.open", .do = .to(.ConfirmRemoveRemoteDialog), .payload = t.Remote },
            dismiss,
        },
    },
    // Right-click on a WorktreeRow (params: worktree).
    .{
        .name = .WorktreeContextMenu,
        .kind = .menu,
        .global = true,
        .requires = over_repository,
        .params = t.Worktree,
        .actions = &.{
            // Switch to Worktree, as a double click on the row (ADR 0225).
            .{ .name = .@"worktree.switch", .do = .to(.@"Op.SwitchWorktree"), .when = .worktreeNotOpen },
            // Rename… moves the folder of a linked worktree to a name of its own beside it, the one
            // open too, as GitHub Desktop's menu does (docs/decisions.md).
            .{ .name = .@"worktree.rename.open", .do = .to(.RenameWorktreeDialog), .when = .worktreeRenamable },
            // Neither the main worktree nor the one that is open is removed
            // (docs/adr/index.md#0117).
            .{ .name = .@"worktree.remove", .do = .to(.@"Prompt.RemoveWorktree"), .when = .worktreeRemovable },
            .{ .name = .@"worktree.showInFinder", .do = .to(.@"Op.OpenExternal") },
            dismiss,
        },
    },
    // Right-click on a row of the sidebar's submodules (params: submodule, submoduleFolder): Update
    // clones it where it is not initialized and checks out the commit recorded, Open in New
    // Window, offered where it is initialized, opens its folder as a repository of its own, and
    // Remove… asks before it removes it, as Tower's menu of a submodule does (docs/decisions.md).
    .{
        .name = .SubmoduleContextMenu,
        .kind = .menu,
        .global = true,
        .requires = over_repository,
        .params = t.Submodule,
        .actions = &.{
            .{ .name = .@"submodule.update", .do = .to(.@"Op.UpdateSubmodule") },
            .{ .name = .@"submodule.remove", .do = .to(.ConfirmRemoveSubmoduleDialog) },
            // The menu closes, and the window of the submodule opens or comes to the front.
            .{ .name = .@"submodule.open", .do = .replace(.@"Submodule.Route"), .when = .submoduleInitialized },
            dismiss,
        },
    },
    // Right-click on a ChangedFileRow (params: path). It is of a change the status holds: a
    // click on a row that is gone opens none, and it closes as its file is no change any more.
    //
    // Its items that act on the files are given its file, or the files selected where it is one
    // of several selected, `files`; its items of one file are given its file, `file`
    // (src/machine/views/main.zig), none where it is one of several, as GitHub Desktop's menu
    // (`getDefaultContextMenu`) acts on the files selected, with the conditions the menu bar's
    // items dim by (docs/decisions.md).
    .{
        .name = .ChangedFileContextMenu,
        .kind = .menu,
        .global = true,
        .requires = .{ .holds = .changedFileListed, .otherwise = .back },
        .params = t.Path,
        .view_model = t.ChangedFileMenuModel,
        .actions = &([_]uim.def.Action{
            .{ .name = .@"changes.file.discard", .do = .to(.@"Prompt.DiscardChanges"), .given = files },
            .{ .name = .@"changes.file.ignore", .do = .to(.@"Op.IgnorePath"), .given = files },
            // An extension of the files, an item each, as GitHub Desktop's menu has them.
            .{
                .name = .@"changes.file.ignoreExtension",
                .do = .to(.@"Op.IgnorePath"),
                .given = files,
                .payload = t.IgnoreExtension,
            },
            // The files included in the next commit, or left out, while several are selected.
            .{
                .name = .@"changes.files.include",
                .do = .to(.@"Op.UpdatePartialSelection"),
                .when = .severalFiles,
                .given = files,
                .then = .back,
            },
            .{
                .name = .@"changes.files.exclude",
                .do = .to(.@"Op.UpdatePartialSelection"),
                .when = .severalFiles,
                .given = files,
                .then = .back,
            },
        } ++ main.changed_file_actions ++ main.copy_paths ++ main.file_actions ++ [_]uim.def.Action{
            main.open_in_diff_tool,
            main.stash_file,
            // The files whose boxes are checked, as Tower's stash of the files selected
            // (docs/decisions.md).
            .{
                .name = .@"changes.stashChecked",
                .do = .to(.@"StashAll.Route"),
                .when = .checkedStashable,
                .params = .of(.{ .stashChecked = true }),
            },
            dismiss,
        }),
    },
    // Right-click on a file of the stash (params: path): its change brought back into the working
    // tree, the stash kept, as Tower applies a file of a stash (docs/decisions.md).
    .{
        .name = .StashFileContextMenu,
        .kind = .menu,
        .global = true,
        .requires = .{ .holds = .hasStash, .otherwise = .back },
        .params = t.Path,
        .actions = &.{
            .{ .name = .@"stashFile.restore", .do = .to(.@"Op.RestoreStashFile") },
            dismiss,
        },
    },
    // Right-click on a CommittedFileRow (params: path). It is of a file the history lists of the
    // commits selected, as the menu of a changed file is of a change.
    .{
        .name = .CommittedFileContextMenu,
        .kind = .menu,
        .global = true,
        .requires = .{ .holds = .commitFileListed, .otherwise = .back },
        .params = t.Path,
        .actions = &.{
            dismiss,
        },
    },
    // Right-click on a file of the tree of the area Files (params: path): the global actions of a
    // file, which copy its path, open it and show its history, as Tower's menu of a file of its
    // tree does (docs/decisions.md). It closes as the tree holds it no more.
    .{
        .name = .TreeFileContextMenu,
        .kind = .menu,
        .global = true,
        .requires = .{ .holds = .treeFileListed, .otherwise = .back },
        .params = t.Path,
        .actions = &.{
            dismiss,
        },
    },
    // Right-click in the gutter of a diff (params: path, the rows from, to, and the sha over the
    // diff of a commit). The lines of a change of the working tree are discarded; a commit's
    // tag is copied (ADR 0166). Its rows are of the diff shown: a click on rows that are gone opens
    // none, and it closes as the diff shows them no more.
    .{
        .name = .DiffGutterContextMenu,
        .kind = .menu,
        .global = true,
        .requires = .{ .holds = .gutterRowsShown, .otherwise = .back },
        .params = t.GutterParams,
        .view_model = t.DiffGutterMenuModel,
        .actions = &.{
            .{ .name = .@"diff.line.discard", .do = .to(.@"Prompt.DiscardChanges"), .when = .linesOfWorkingTree },
            // The run of changed lines the rows stand in, as GitHub Desktop's gutter offers it
            // (docs/decisions.md).
            .{
                .name = .@"diff.run.discard",
                .do = .to(.@"Prompt.DiscardChanges"),
                .when = .linesOfWorkingTree,
                .params = .of(.{ .wholeRun = true }),
            },
            .{
                .name = .@"diff.hunk.discard",
                .do = .to(.@"Prompt.DiscardChanges"),
                .when = .linesOfWorkingTree,
                .params = .of(.{ .wholeHunk = true }),
            },
            dismiss,
        },
    },
    // Right-click on diff text (params: the side clicked in the split layout): Copy and Select
    // All, global; Expand Whole File, or Collapse Expanded Lines once it is, as GitHub Desktop
    // offers them (docs/decisions.md).
    .{
        .name = .DiffTextContextMenu,
        .kind = .menu,
        .global = true,
        .requires = over_repository,
        .params = t.DiffTextSide,
        .actions = &(main.expand_actions ++ [_]uim.def.Action{dismiss}),
    },
    // Right-click on a CommitRow (params: sha). It is of a commit the history lists: a click on a
    // row that is gone opens none, and it closes as its commit leaves the list.
    //
    // Its items of one commit are given its commit, `commit`, and none where it is one of several
    // the history has selected: the menu of several holds the items that act on the selection, as
    // GitHub Desktop's (`getContextMenuMultipleCommits`), with the conditions the menu bar's
    // items dim by while several are selected (docs/decisions.md).
    .{
        .name = .CommitContextMenu,
        .kind = .menu,
        .global = true,
        .requires = .{ .holds = .commitListed, .otherwise = .back },
        .params = t.Commit,
        .view_model = t.CommitMenuModel,
        // The conditions of its items read the menu's commit
        // (docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md). Reorder starts a move of
        // commits by the keyboard in the history (ADR 0184), a merge from the commit up to HEAD not
        // written again (ADR 0108); Save Patch writes the patch of the commit, or of the commits
        // selected with it but merges, as Tower's menu of a commit offers it (docs/decisions.md).
        .actions = &(main.commitActions(
            .{ .name = .@"commit.reorder", .do = .to(.@"Op.BeginReorder"), .when = .commitReorderable },
            .{ .name = .@"commit.savePatch", .do = .to(.@"Op.SavePatch"), .when = .commitNotMerge },
        ) ++ [_]uim.def.Action{
            // One tag of a commit with several (docs/adr/index.md#0123): deleted, or its files
            // exported to a ZIP.
            .{
                .name = .@"tag.deleteOne",
                .do = .to(.ConfirmDeleteTagDialog),
                .when = .commitHasTag,
                .payload = t.Tag,
                .given = commit,
            },
            .{
                .name = .@"tag.exportZip",
                .do = .to(.@"Op.ExportArchive"),
                .when = .commitHasTag,
                .payload = t.Tag,
                .given = commit,
            },
            dismiss,
        }),
    },
    // Right-click on an entry of the reflog (params: its commit): a branch made at it, or the
    // current branch reset to it, as Tower's menu of an entry offers them (docs/decisions.md). It
    // closes as its entry goes.
    .{
        .name = .ReflogEntryContextMenu,
        .kind = .menu,
        .requires = .{ .holds = .entryListed, .otherwise = .back },
        .params = t.Commit,
        .actions = &.{
            // It is given its commit as the start of the branch.
            .{
                .name = .@"reflog.createBranch",
                .do = .to(.CreateBranchDialog),
                .when = .canBranchFromEntry,
                .given = t.StartPoint,
            },
            .{ .name = .@"reflog.reset", .do = .to(.ConfirmResetToEntryDialog), .when = .canResetToEntry },
            dismiss,
        },
    },
    // Right-click on a ref of the area Refs (params: its full name): its name copied, or the SHA of
    // what it points at. It closes as the refs read hold it no more.
    .{
        .name = .RefContextMenu,
        .kind = .menu,
        .requires = .{ .holds = .refListed, .otherwise = .back },
        .params = t.RefChoice,
        .actions = &.{
            .{ .name = .@"ref.copyName", .do = .to(.@"Op.CopyToClipboard") },
            .{ .name = .@"ref.copySha", .do = .to(.@"Op.CopyToClipboard"), .when = .refPointsAtObject },
            dismiss,
        },
    },
    // The options of the filter of the changed files: included, excluded, new, modified and
    // deleted, which the app core keeps. A toggle leaves the popover open
    // (docs/adr/index.md#0153).
    .{
        .name = .ChangesFilterPopover,
        .kind = .popover,
        .global = true,
        .requires = over_repository,
        .view_model = t.ChangesFilterModel,
        .actions = &.{
            .{ .name = .@"changesFilter.toggle", .do = .to(.@"Op.FilterChanges"), .payload = t.FilterOptionToggle },
            .{ .name = .@"changes.filter.clear", .do = .to(.@"Op.FilterChanges"), .when = .filterOptionOn },
            dismiss,
        },
    },
    // Diff settings: hide whitespace, and the layout, unified, split or words.
    .{
        .name = .DiffSettingsPopover,
        .kind = .popover,
        .global = true,
        .requires = over_repository,
        .view_model = t.DiffSettingsModel,
        .actions = &.{
            .{ .name = .@"diffSettings.hideWhitespace.toggle", .do = .to(.@"Op.SaveDiffSettings") },
            .{ .name = .@"diffSettings.layout.set", .do = .to(.@"Op.SaveDiffSettings"), .payload = t.DiffLayout },
            dismiss,
        },
    },
    // The options of the next commit: bypass hooks, signed-off-by trailer, allow empty commit,
    // each with whether it is on, which the app core keeps
    // (docs/adr/index.md#0171).
    .{
        .name = .CommitOptionsMenu,
        .kind = .menu,
        .requires = over_repository,
        .view_model = t.CommitOptionsModel,
        .actions = &.{
            .{
                .name = .@"commitOptions.toggle",
                .do = .to(.@"Op.SetCommitOption"),
                .payload = t.CommitOptionToggle,
            },
            dismiss,
        },
    },
    // The button Templates under the commit's description: git's template while the status read
    // one, GitDesk's by name, and Edit Templates…, which opens the settings at the pane Templates
    // in place of the menu. A pick replaces the message
    // (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
    .{
        .name = .CommitTemplatesMenu,
        .kind = .menu,
        .requires = over_repository,
        .view_model = t.CommitTemplatesModel,
        .actions = &.{
            .{
                .name = .@"commitTemplate.pick",
                .do = .to(.@"Op.PickCommitTemplate"),
                .payload = t.CommitTemplatePick,
            },
            .{ .name = .@"commitTemplates.edit", .do = .replace(.@"Op.EditTemplates") },
            dismiss,
        },
    },
    // Merge commit / Squash and merge / Rebase (History compare footer).
    .{
        .name = .MergeStrategyMenu,
        .kind = .menu,
        .requires = over_repository,
        .view_model = t.MergeStrategyModel,
        .actions = &.{
            .{
                .name = .@"merge.strategy.select",
                .do = .to(.@"Op.SetMergeStrategy"),
                .payload = t.MergeStrategyChoice,
            },
            dismiss,
        },
    },
};
