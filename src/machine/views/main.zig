//! The main views of a repository open: its changes, its history, its stash, its reflog, its files,
//! its authors, its refs and its issues.

const uim = @import("uim");
const t = @import("../../types.zig");

/// What an item of one file or of one commit is given: in the menu bar the file selected and the
/// one commit selected, in a menu its file and its commit, and none where it is one of several
/// selected (docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md).
pub const file = t.MaybePath;
pub const commit = t.MaybeSha;
/// What the items that act on every changed file selected are given: the one selected, or the
/// several, of which a menu's file is one (docs/decisions.md).
pub const files = t.ChangedFiles;

/// The main views of `showsRepository` (src/machine/conditions.zig) are shown while a repository
/// is open. A call that ends while the app decides to quit follows no target, and a removal among
/// them leaves its window with no repository under the views of one: once the quit is withdrawn,
/// the main view gives way to the blank slate, where the removal leads
/// (docs/adr/0265-a-quit-runs-the-machines-quit-operation-whatever-blocks.md).
const of_repository: uim.def.Requires = .{ .holds = .repositoryOpen, .otherwise = .to(.NoRepositoriesView) };

/// The lists of a diff a view shows: its rows, those of its split layout and those of its layout
/// Words, the one a shell draws as the view model's `layout` says.
const diff_lists = [_]uim.def.Typed{
    .{ .name = .diffLines, .type = t.DiffRow },
    .{ .name = .diffPairs, .type = t.DiffPair },
    .{ .name = .diffWords, .type = t.DiffRow },
};

/// How the two versions of the image whose diff a view shows are compared, as GitHub Desktop's
/// tabs over them choose (docs/decisions.md).
const compare_images: uim.def.Action = .{
    .name = .@"diff.image.compare",
    .do = .to(.@"Op.CompareImages"),
    .when = .imagesCompared,
    .payload = t.ImageCompareChoice,
};

/// The text of the diff a view shows: the menu of a side of it, and the text selected in it.
const diff_text_actions = [_]uim.def.Action{
    .{
        .name = .@"diff.text.contextMenu",
        .do = .to(.DiffTextContextMenu),
        .when = .diffShown,
        .payload = t.DiffTextSide,
    },
    .{
        .name = .@"diff.text.select",
        .do = .to(.@"Op.SelectDiffText"),
        .when = .diffShown,
        .payload = t.DiffTextSelection,
    },
};

/// The diff grown to the whole file, and collapsed again, by the menu bar and the menu over its text.
pub const expand_actions = [_]uim.def.Action{
    .{ .name = .@"diff.expandWholeFile", .do = .to(.@"Op.LoadDiff"), .when = .diffCanExpand },
    .{ .name = .@"diff.collapseExpanded", .do = .to(.@"Op.LoadDiff"), .when = .diffExpandedWhole },
};

/// What acts on the diff of the Changes, the History and the Reflog: it grows to the whole file and
/// collapses again, its text, its settings, and the images it compares.
const diff_actions = expand_actions ++ diff_text_actions ++ [_]uim.def.Action{
    .{ .name = .@"diffSettings.open", .do = .to(.DiffSettingsPopover), .when = .diffShown },
    compare_images,
};

/// The items of one file, of the menu bar and of a file's menu: it shown in Finder, opened in the
/// editor and by its default app, and the commits that changed it, as Tower's menu of a file shows
/// them (docs/decisions.md).
pub const file_actions = [_]uim.def.Action{
    .{ .name = .@"file.reveal", .do = .to(.@"Op.OpenExternal"), .when = .hasPath, .given = file },
    .{ .name = .@"file.openInEditor", .do = .to(.@"Op.OpenExternal"), .when = .hasPath, .given = file },
    .{ .name = .@"file.openDefault", .do = .to(.@"Op.OpenExternal"), .when = .hasPath, .given = file },
    .{ .name = .@"file.history", .do = .to(.@"Op.ShowFileHistory"), .when = .hasPath, .given = file },
};

/// The file's two versions compared in the diff tool, of a file with a diff: a change and a file of
/// a commit.
pub const open_in_diff_tool: uim.def.Action = .{
    .name = .@"file.openInDiffTool",
    .do = .to(.@"Op.OpenInDiffTool"),
    .when = .fileForDiffTool,
    .given = file,
};

/// The path and the relative path copied: of every changed file selected, and of the one file of a
/// commit or of the tree.
pub const copy_paths = [_]uim.def.Action{
    .{ .name = .@"file.copyPath", .do = .to(.@"Op.CopyToClipboard"), .when = .hasFiles, .given = files },
    .{ .name = .@"file.copyRelativePath", .do = .to(.@"Op.CopyToClipboard"), .when = .hasFiles, .given = files },
};
const copy_path = [_]uim.def.Action{
    .{ .name = .@"file.copyPath", .do = .to(.@"Op.CopyToClipboard"), .when = .hasPath, .given = file },
    .{ .name = .@"file.copyRelativePath", .do = .to(.@"Op.CopyToClipboard"), .when = .hasPath, .given = file },
};

/// The items of one changed file, of the menu bar and of its menu: a folder that holds it ignored,
/// of the submenu Ignore Folder, as GitHub Desktop's menu has it, and the file, or every file of its
/// extension, tracked with Git LFS, or untracked where `.gitattributes` tracks it so, as Tower's
/// menu of a file of the working copy has them (docs/decisions.md).
pub const changed_file_actions = [_]uim.def.Action{
    .{
        .name = .@"changes.file.ignoreFolder",
        .do = .to(.@"Op.IgnorePath"),
        .when = .pathInFolder,
        .given = file,
        .payload = t.IgnoreFolder,
    },
    .{ .name = .@"changes.file.lfs", .do = .to(.@"Op.TrackWithLfs"), .when = .hasPath, .given = file },
    .{
        .name = .@"changes.file.lfsExtension",
        .do = .to(.@"Op.TrackWithLfs"),
        .when = .pathHasExtension,
        .given = file,
    },
};

/// The changed file stashed alone, the others left, as Tower's "Stash <file>": given as the file
/// the stash takes, it asks first where the branch has a stash, as Stash All Changes does
/// (docs/decisions.md).
pub const stash_file: uim.def.Action = .{
    .name = .@"changes.file.stash",
    .do = .to(.@"StashAll.Route"),
    .when = .fileStashable,
    .given = t.StashPath,
};

/// The items of one commit, of the menu bar and of a commit's menu, given the one commit selected
/// and the menu's commit, with the conditions of the menu
/// (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md, ADR 0267). Reorder and Save Patch are
/// each one's own: the menu bar's act on the commits selected, the menu's on its commit and those
/// selected with it.
pub fn commitActions(comptime reorder: uim.def.Action, comptime save_patch: uim.def.Action) [19]uim.def.Action {
    return .{
        .{ .name = .@"commit.amend", .do = .to(.@"Amend.Route"), .when = .commitIsHead, .given = commit },
        .{
            .name = .@"commit.reset",
            .do = .to(.ConfirmResetToCommitDialog),
            .when = .commitNotPushed,
            .given = commit,
        },
        .{
            .name = .@"commit.checkout",
            .do = .to(.@"Prompt.CheckoutCommit"),
            .when = .commitIsNotHead,
            .given = commit,
        },
        reorder,
        // Squash is given the commits selected and the oldest of them, or the menu's, which they
        // are squashed into, as a drop of them on it squashes them (docs/decisions.md).
        .{ .name = .@"commit.squash", .do = .to(.SquashDialog), .when = .canSquashSelected, .given = t.CommitsDrop },
        .{
            .name = .@"commit.editMessage",
            .do = .to(.EditCommitMessageDialog),
            .when = .canEditMessage,
            .given = commit,
        },
        // The changes included as a `fixup!` or a `squash!` of the commit, and the autosquash that
        // folds such commits of the current branch in (docs/decisions.md).
        .{
            .name = .@"commit.createFixup",
            .do = .to(.@"Op.CommitFixup"),
            .when = .canCommitFixup,
            .given = commit,
            .params = .of(.{ .fixup = .fixup }),
        },
        .{
            .name = .@"commit.createSquash",
            .do = .to(.@"Op.CommitFixup"),
            .when = .canCommitFixup,
            .given = commit,
            .params = .of(.{ .fixup = .squash }),
        },
        .{ .name = .@"history.autosquash", .do = .to(.@"Autosquash.Route"), .when = .canAutosquash },
        .{
            .name = .@"commit.revert",
            .do = .to(.@"Op.RevertCommit"),
            .when = .oneCommitOfCurrentSelected,
            .given = commit,
        },
        // The dialog picks the commit alone.
        .{ .name = .@"commit.cherryPick", .do = .to(.CherryPickDialog), .when = .canCherryPick, .given = commit },
        // It is given the commit as the start of the branch.
        .{
            .name = .@"commit.createBranch",
            .do = .to(.CreateBranchDialog),
            .when = .oneCommitSelected,
            .given = t.SelectedStart,
        },
        .{ .name = .@"commit.createTag", .do = .to(.CreateTagDialog), .when = .oneCommitSelected, .given = commit },
        .{ .name = .@"tag.delete", .do = .to(.ConfirmDeleteTagDialog), .when = .commitHasTag, .given = commit },
        // The files of the repository as they were at the commit, with nothing checked out, as
        // Tower's Historic File Trees shows them (docs/decisions.md).
        .{ .name = .@"commit.viewFiles", .do = .to(.@"Op.ShowFiles"), .when = .oneCommitSelected, .given = commit },
        // The files of the commit to a ZIP, and its patch, as Tower's menu of a commit offers them
        // (docs/decisions.md).
        .{
            .name = .@"commit.exportZip",
            .do = .to(.@"Op.ExportArchive"),
            .when = .oneCommitSelected,
            .given = commit,
        },
        save_patch,
        .{
            .name = .@"commit.copySha",
            .do = .to(.@"Op.CopyToClipboard"),
            .when = .oneCommitSelected,
            .given = commit,
        },
        .{ .name = .@"commit.copyTag", .do = .to(.@"Op.CopyToClipboard"), .when = .commitHasTag, .given = commit },
    };
}

pub const views: []const uim.def.View = &.{
    // The Changes of the sidebar: the files changed, the commit form, and the diff of the file
    // selected, or the suggestions while nothing changed (docs/ux/ui-catalog.md, sections 5.1
    // and 5.2).
    .{
        .name = .ChangesView,
        .kind = .main,
        .global = true,
        .requires = of_repository,
        .form = .CommitMessageForm,
        .view_model = t.ChangesModel,
        // The rows of the diff, and the rows of its split layout (docs/decisions.md) and of its
        // layout Words (docs/adr/0289-the-diff-compares-by-words.md).
        .lists = &diff_lists,
        .actions = &([_]uim.def.Action{
            .{
                .name = .@"changes.file.select",
                .do = .to(.@"Op.LoadDiff"),
                .when = .hasChanges,
                .payload = t.Path,
            },
            // Two changed files or more selected together, as ⇧ and ⌘ select them in the list:
            // the diff area says how many in place of a diff, as GitHub Desktop's does
            // (docs/decisions.md).
            .{
                .name = .@"changes.files.select",
                .do = .to(.@"Op.SelectChangedFiles"),
                .when = .hasChanges,
                .payload = t.Paths,
            },
            .{
                .name = .@"changes.file.toggleInclude",
                .do = .to(.@"Op.UpdatePartialSelection"),
                .when = .hasChanges,
                .payload = t.Path,
            },
            // The changed files selected, one or several, each toggled as its box toggles it, as
            // Space does in GitHub Desktop's list (docs/decisions.md).
            .{
                .name = .@"changes.files.toggleInclude",
                .do = .to(.@"Op.UpdatePartialSelection"),
                .when = .hasFiles,
                .given = files,
            },
            // Includes or leaves out the files that show (ADR 0153).
            .{
                .name = .@"changes.includeAll.toggle",
                .do = .to(.@"Op.UpdatePartialSelection"),
                .when = .changesShow,
            },
            .{
                .name = .@"changes.file.contextMenu",
                .do = .to(.ChangedFileContextMenu),
                .when = .hasChanges,
                .payload = t.Path,
            },
            // The items of the menu of a changed file, in the menu bar: those that act on every
            // file are given the changed files selected, one or several, and those of one file the
            // file selected, none while several are, which the menu's conditions read
            // (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md,
            // docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md).
            .{
                .name = .@"changes.file.discard",
                .do = .to(.@"Prompt.DiscardChanges"),
                .when = .hasFiles,
                .given = files,
            },
            .{ .name = .@"changes.file.ignore", .do = .to(.@"Op.IgnorePath"), .when = .hasFiles, .given = files },
            stash_file,
            .{
                .name = .@"changes.file.ignoreExtension",
                .do = .to(.@"Op.IgnorePath"),
                .when = .hasFiles,
                .given = files,
                .payload = t.IgnoreExtension,
            },
            .{
                .name = .@"changes.files.include",
                .do = .to(.@"Op.UpdatePartialSelection"),
                .when = .severalFiles,
                .given = files,
            },
            .{
                .name = .@"changes.files.exclude",
                .do = .to(.@"Op.UpdatePartialSelection"),
                .when = .severalFiles,
                .given = files,
            },
        } ++ changed_file_actions ++ file_actions ++ copy_paths ++ [_]uim.def.Action{
            open_in_diff_tool,
            .{ .name = .@"changesFilter.open", .do = .to(.ChangesFilterPopover), .when = .hasChanges },
            // The text of the filter of the changed files, its param: an action sent for a view
            // stack that is gone is stale, as an edit of a form is
            // (docs/adr/index.md#0153).
            .{ .name = .@"changes.filter", .do = .to(.@"Op.FilterChanges"), .payload = t.ChangesFilter },
            .{ .name = .@"changes.filter.clear", .do = .to(.@"Op.FilterChanges"), .when = .filterHidesEveryFile },
            // What a field of the commit form holds before its caret, with each keystroke, which
            // the model's `completion` completes; and the list closed by Escape or a click
            // elsewhere (docs/decisions.md).
            .{ .name = .@"commit.complete", .do = .to(.@"Op.Complete"), .payload = t.CompletionAt },
            .{ .name = .@"commit.completion.close", .do = .to(.@"Op.Complete") },
            // The placeholder a shell selected alone, whose values the model's `completion`
            // lists, and the row of them picked, which the core puts in its place before it
            // selects the next placeholder
            // (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
            .{ .name = .@"commit.placeholder.select", .do = .to(.@"Op.Complete"), .payload = t.PlaceholderAt },
            .{ .name = .@"commit.placeholder.fill", .do = .to(.@"Op.Complete"), .payload = t.ValuePick },
            // The field Co-Authors shown, or hidden with its people; what is typed in it after its
            // tokens, with each keystroke, whose people the model's `coAuthors` offers; a row of
            // them picked, or what is typed taken whole as a name and an e-mail; and a token
            // removed (docs/decisions.md).
            .{ .name = .@"commit.coAuthors.toggle", .do = .to(.@"Op.EditCoAuthors") },
            .{
                .name = .@"commit.coAuthors.type",
                .do = .to(.@"Op.EditCoAuthors"),
                .when = .coAuthorsShown,
                .payload = t.CoAuthorTyped,
            },
            .{
                .name = .@"commit.coAuthors.pick",
                .do = .to(.@"Op.EditCoAuthors"),
                .when = .coAuthorsShown,
                .payload = t.ValuePick,
            },
            .{ .name = .@"commit.coAuthors.take", .do = .to(.@"Op.EditCoAuthors"), .when = .coAuthorsShown },
            .{
                .name = .@"commit.coAuthors.remove",
                .do = .to(.@"Op.EditCoAuthors"),
                .when = .coAuthorsShown,
                .payload = t.CoAuthorPlace,
            },
            .{
                .name = .@"diff.expand",
                .do = .to(.@"Op.LoadDiff"),
                .when = .diffCanExpand,
                .payload = t.ExpandDiff,
            },
            // Rows of the diff, the first being 1, or a hunk by its index
            // (docs/adr/index.md#0112).
            .{
                .name = .@"diff.line.toggleInclude",
                .do = .to(.@"Op.UpdatePartialSelection"),
                .when = .diffSelectable,
                .payload = t.LineRange,
            },
            .{
                .name = .@"diff.hunk.toggleInclude",
                .do = .to(.@"Op.UpdatePartialSelection"),
                .when = .diffSelectable,
                .payload = t.Hunk,
            },
            .{
                .name = .@"diff.gutter.contextMenu",
                .do = .to(.DiffGutterContextMenu),
                .when = .diffSelectable,
                .payload = t.LineRange,
            },
        } ++ diff_actions ++ [_]uim.def.Action{
            .{ .name = .@"commitOptions.open", .do = .to(.CommitOptionsMenu) },
            .{ .name = .@"commitTemplates.open", .do = .to(.CommitTemplatesMenu) },
            .{ .name = .@"commit.submit", .do = .to(.@"Commit.Route"), .when = .canCommit, .valid_form = true },
            .{ .name = .@"commit.undo", .do = .to(.@"Prompt.UndoCommit"), .when = .canUndoCommit },
            .{ .name = .@"amend.stop", .do = .to(.@"Op.StopAmend"), .when = .amending },
        }),
    },
    // The History of the sidebar, or a branch of it: the commits, of a comparison with a branch
    // where one is asked for, and the commit selected with its files and its diff
    // (docs/ux/ui-catalog.md, sections 6.1 and 6.2).
    .{
        .name = .HistoryView,
        .kind = .main,
        .global = true,
        .requires = of_repository,
        .view_model = t.HistoryModel,
        .lists = &([_]uim.def.Typed{.{ .name = .commits, .type = t.CommitInfo }} ++ diff_lists),
        .actions = &([_]uim.def.Action{
            // The comparison is of the current branch's history: none while another shows, nor
            // with no other branch.
            .{
                .name = .@"compare.branch.select",
                .do = .to(.@"Op.LoadCompare"),
                .when = .canCompareBranch,
                .payload = t.Branch,
            },
            // The list of the branches to compare with, which picks one.
            .{ .name = .@"compareList.toggle", .do = .to(.CompareListFoldout), .when = .canCompareBranch },
            .{ .name = .@"compare.clear", .do = .to(.@"Op.LoadCompare"), .when = .comparing },
            .{ .name = .@"compare.tab.behind", .do = .to(.@"Op.ShowCompareTab"), .when = .comparing },
            .{ .name = .@"compare.tab.ahead", .do = .to(.@"Op.ShowCompareTab"), .when = .comparing },
            // Merges the compared branch into the current one, while it has commits to bring.
            .{ .name = .@"compare.merge", .do = .to(.@"CompareMerge.Route"), .when = .canMergeCompared },
            .{ .name = .@"mergeStrategyMenu.open", .do = .to(.MergeStrategyMenu), .when = .comparing },
            .{ .name = .@"commit.select", .do = .to(.@"Op.LoadDiff"), .payload = t.Shas },
            .{ .name = .@"commitFile.select", .do = .to(.@"Op.LoadDiff"), .payload = t.Path },
            .{
                .name = .@"diff.expand",
                .do = .to(.@"Op.LoadDiff"),
                .when = .diffCanExpand,
                .payload = t.ExpandDiff,
            },
            // Neither a commit's menu nor a drag while commits are moved by the keyboard (ADR 0184).
            .{
                .name = .@"commit.contextMenu",
                .do = .to(.CommitContextMenu),
                .when = .notMoving,
                .payload = t.Commit,
            },
            .{ .name = .@"commitFile.contextMenu", .do = .to(.CommittedFileContextMenu), .payload = t.Path },
            // The items of the menu of a file of a commit, in the menu bar: they are given the
            // file selected (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md,
            // docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md). Its history is of the
            // history listed, its renames followed; Show All Commits lists every commit again
            // (docs/decisions.md).
        } ++ file_actions ++ copy_path ++ [_]uim.def.Action{
            open_in_diff_tool,
            .{ .name = .@"fileHistory.end", .do = .to(.@"Op.ShowFileHistory"), .when = .showsFileHistory },
            // The commits of one person, by their e-mail address, with the search and a file's
            // history; Show Everyone's Commits ends it (docs/decisions.md).
            .{ .name = .@"history.author", .do = .to(.@"Op.ShowAuthorHistory"), .payload = t.AuthorChoice },
            .{
                .name = .@"history.author.clear",
                .do = .to(.@"Op.ShowAuthorHistory"),
                .when = .showsAuthorHistory,
            },
            // The items of the menu of a commit, in the menu bar, given the one commit selected;
            // Reorder acts on the commits selected, Save Patch on the commit selected.
        } ++ commitActions(
            .{ .name = .@"commit.reorder", .do = .to(.@"Op.BeginReorder"), .when = .selectedCommitsReorderable },
            .{ .name = .@"commit.savePatch", .do = .to(.@"Op.SavePatch"), .when = .commitNotMerge, .given = commit },
        ) ++ [_]uim.def.Action{
            // The menu of the gutter of a commit's diff, which names the commit (ADR 0166), over
            // the diff of one commit only (ADR 0190).
            .{
                .name = .@"commitDiff.gutter.contextMenu",
                .do = .to(.DiffGutterContextMenu),
                .when = .diffOfOneCommitShown,
                .payload = t.CommitLines,
            },
        } ++ diff_actions ++ [_]uim.def.Action{
            // A drag reorders, squashes or cherry-picks: not while something waits.
            .{ .name = .@"commit.drag", .do = .to(.@"Drag.Route"), .when = .dragsCommits, .payload = t.CommitDrag },
            // The description of the commit shown: its button shows it whole or collapses it, and
            // the shell reports whether it is longer than its box collapsed, which only it can
            // measure, and which the button shows for, as GitHub Desktop's expander
            // (`expandable-commit-summary.tsx`, docs/decisions.md).
            .{ .name = .@"commitDescription.toggle", .do = .to(.@"Op.ShowDescription"), .when = .descriptionToggles },
            .{
                .name = .@"commitDescription.measured",
                .do = .to(.@"Op.ShowDescription"),
                .when = .descriptionShown,
                .payload = t.DescriptionMeasured,
            },
            // A link of the summary or the description of the commit shown: an address opens in
            // the browser, an issue of the area Issues is selected there (docs/decisions.md). While
            // View hides the Issues, a message links none of them.
            .{ .name = .@"commit.link.open", .do = .to(.@"Op.OpenLink"), .payload = t.MessageLinkChoice },
            .{
                .name = .@"commit.link.issue",
                .do = .to(.@"Op.ShowIssues"),
                .when = .issuesShown,
                .payload = t.MessageLinkChoice,
            },
            // A commit or a file the message names, as an issue's text does (src/app/message.zig):
            // the history shows the commit selected, the area Files HEAD's tree with the file
            // selected. A person it names sends `history.author`.
            .{ .name = .@"commit.link.commit", .do = .to(.@"Op.ShowCommit"), .payload = t.Commit },
            .{ .name = .@"commit.link.path", .do = .to(.@"Op.ShowFiles"), .payload = t.Path },
            // The list scrolled near the end of the loaded commits.
            .{ .name = .@"history.loadMore", .do = .to(.@"Op.LoadHistory"), .when = .historyHasMore },
            // The text of the search field, sent as it is typed: the list shows the commits of the
            // history found by it, the whole history searched; an empty text shows the history
            // again. Not over a comparison, nor while commits are moved.
            .{
                .name = .@"history.search",
                .do = .to(.@"Op.SearchHistory"),
                .when = .canSearchHistory,
                .payload = t.HistorySearch,
            },
            // The options of the list, in View of the menu bar: the graph beside the commits shown
            // or hidden, and the order of the commits (docs/decisions.md, "The graph of the
            // history").
            .{ .name = .@"history.graph.toggle", .do = .to(.@"Op.SaveHistoryOptions") },
            .{ .name = .@"history.order.set", .do = .to(.@"Op.SaveHistoryOptions"), .payload = t.HistoryOrder },
            // Commits moved by the keyboard: the place goes one row towards the newest commit or
            // the oldest, the commits are dropped there as a drag drops them, or the move ends
            // (docs/adr/index.md#0184).
            .{ .name = .@"reorder.up", .do = .to(.@"Op.MoveReorderPlace"), .when = .placeCanGoUp },
            .{ .name = .@"reorder.down", .do = .to(.@"Op.MoveReorderPlace"), .when = .placeCanGoDown },
            .{ .name = .@"reorder.drop", .do = .to(.@"Drop.Route"), .when = .moving },
            .{ .name = .@"reorder.cancel", .do = .to(.@"Op.StopReorder"), .when = .moving },
        }),
    },
    // StashView: every stash of the repository, newest first, the current branch's marked, and the
    // stash selected with its files and the diff of the file selected; Restore and Discard act on
    // it (docs/adr/0309-every-stash-of-the-repository-is-listed.md). It is there while the
    // repository holds a stash.
    .{
        .name = .StashView,
        .kind = .main,
        .global = true,
        .view_model = t.StashModel,
        .lists = &diff_lists,
        .requires = .{ .holds = .hasStash, .otherwise = .to(.ChangesView) },
        .actions = &([_]uim.def.Action{
            .{ .name = .@"stash.entry.select", .do = .to(.@"Op.SelectStash"), .payload = t.Commit },
            .{ .name = .@"stashFile.select", .do = .to(.@"Op.LoadDiff"), .payload = t.Path },
            .{ .name = .@"stashFile.contextMenu", .do = .to(.StashFileContextMenu), .payload = t.Path },
            // The item of the menu of a file of the stash, in the menu bar: it is given the file of
            // the stash selected (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md).
            .{ .name = .@"stashFile.restore", .do = .to(.@"Op.RestoreStashFile"), .when = .hasPath, .given = file },
            // Its text is selected and copied as in the other views, by `diff_text_actions`; it
            // grows by nothing.
        } ++ diff_text_actions ++ [_]uim.def.Action{
            compare_images,
            // Of the stash selected, onto the branch checked out or a detached HEAD.
            .{ .name = .@"stash.restore", .do = .to(.@"Op.RestoreStash") },
            .{ .name = .@"stash.discard", .do = .to(.@"Prompt.DiscardStash") },
        }),
    },
    // The Reflog of the sidebar: where HEAD was, entry by entry, the newest first, each with its
    // commit, and the details of the entry selected, as Tower's Reflog lists them; an entry's menu
    // makes a branch at it or resets the current branch to it (docs/decisions.md). View hides it,
    // and a window on it shows the History.
    .{
        .name = .ReflogView,
        .kind = .main,
        .global = true,
        .requires = .{ .holds = .reflogShown, .otherwise = .to(.HistoryView) },
        .view_model = t.ReflogModel,
        .lists = &diff_lists,
        .actions = &([_]uim.def.Action{
            // A row selects its entry and its commit, whose files are read with their diff, as a
            // commit of the history is; a file of them shows its diff.
            .{ .name = .@"reflog.entry.select", .do = .to(.@"Op.LoadDiff"), .payload = t.ReflogChoice },
            .{ .name = .@"commitFile.select", .do = .to(.@"Op.LoadDiff"), .payload = t.Path },
            .{
                .name = .@"diff.expand",
                .do = .to(.@"Op.LoadDiff"),
                .when = .diffCanExpand,
                .payload = t.ExpandDiff,
            },
        } ++ diff_actions ++ [_]uim.def.Action{
            .{ .name = .@"reflog.entry.contextMenu", .do = .to(.ReflogEntryContextMenu), .payload = t.Commit },
            // The items of the menu of an entry, in the menu bar: they are given the commit of the
            // entry selected (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md, ADR 0267).
            .{
                .name = .@"reflog.createBranch",
                .do = .to(.CreateBranchDialog),
                .when = .entrySelected,
                .given = t.SelectedStart,
            },
            .{
                .name = .@"reflog.reset",
                .do = .to(.ConfirmResetToEntryDialog),
                .when = .canResetToEntry,
                .given = commit,
            },
        }),
    },
    // The Files of the sidebar: the files of the last commit, or of one a commit's menu named, as a
    // tree, and the file selected with its lines, each beside the commit that last changed it, as
    // Tower's Blame and Historic File Trees show them (docs/decisions.md). The rows of both are
    // long lists, which the shell reads in ranges.
    .{
        .name = .FilesView,
        .kind = .main,
        .global = true,
        .requires = of_repository,
        .view_model = t.FilesModel,
        .lists = &.{
            .{ .name = .fileTree, .type = t.FileTreeRow },
            .{ .name = .fileLines, .type = t.FileLineRow },
        },
        .actions = &([_]uim.def.Action{
            .{ .name = .@"files.file.select", .do = .to(.@"Op.ShowFile"), .payload = t.Path },
            .{ .name = .@"files.file.contextMenu", .do = .to(.TreeFileContextMenu), .payload = t.Path },
            // The commit of a line's gutter: the history shows it selected.
            .{ .name = .@"files.blame.select", .do = .to(.@"Op.ShowCommit"), .payload = t.Commit },
            // Hide Blame, or Show Blame while it is hidden (`FilesModel.blameItem`).
            .{ .name = .@"files.blame.toggle", .do = .to(.@"Op.ShowBlame") },
            // The bar over the files of a commit: HEAD's files again.
            .{ .name = .@"files.end", .do = .to(.@"Op.ShowFiles"), .when = .showsFilesAtCommit },
            // The items of the menu of a file of the tree, in the menu bar: they are given the file
            // selected (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md,
            // docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md).
        } ++ file_actions ++ copy_path),
    },
    // The Authors of the sidebar: the people who wrote the commits of every branch or worked on an
    // issue, each an e-mail address, the most commits first and narrowed by a search, and the page
    // of the one selected with how many issues they worked on and their commits by week
    // (docs/decisions.md). The rows are a long list, which the shell reads in ranges.
    .{
        .name = .AuthorsView,
        .kind = .main,
        .global = true,
        .requires = of_repository,
        .view_model = t.AuthorsModel,
        .lists = &.{.{ .name = .authors, .type = t.AuthorRow }},
        .actions = &.{
            .{ .name = .@"author.select", .do = .to(.@"Op.SelectAuthor"), .payload = t.AuthorPick },
            .{ .name = .@"authors.search", .do = .to(.@"Op.FilterAuthors"), .payload = t.AuthorSearch },
        },
    },
    // The Refs of the sidebar: every ref of the repository, HEAD first, grouped by the namespace
    // it is under, each with what it points at, as `tig refs --all` lists them, and narrowed by a
    // search (docs/decisions.md). A branch's row and a remote branch's show its history, as their
    // rows of the sidebar do (`branch.show`, `remoteBranch.show`), a tag's its commit, and a row's
    // menu copies its name and its SHA. The rows are a long list, which the shell reads in
    // ranges. View hides them, and a window on them shows the Changes.
    .{
        .name = .RefsView,
        .kind = .main,
        .global = true,
        .requires = .{ .holds = .refsShown, .otherwise = .to(.ChangesView) },
        .view_model = t.RefsModel,
        .lists = &.{.{ .name = .refs, .type = t.RefRow }},
        .actions = &.{
            .{ .name = .@"refs.search", .do = .to(.@"Op.FilterRefs"), .payload = t.RefSearch },
            // A tag's row: the history shows its commit selected.
            .{ .name = .@"ref.commit.select", .do = .to(.@"Op.ShowCommit"), .payload = t.Commit },
            .{ .name = .@"ref.contextMenu", .do = .to(.RefContextMenu), .payload = t.RefChoice },
        },
    },
    // The Issues of the sidebar, or a milestone of it: the issues the filter shows, nested under
    // their parents or on a board, and the issue selected
    // (docs/adr/0286-issues-are-an-area-of-the-window.md).
    // View hides them, and a window on them shows the Changes (docs/decisions.md).
    .{
        .name = .IssuesView,
        .kind = .main,
        .global = true,
        .requires = .{ .holds = .issuesShown, .otherwise = .to(.ChangesView) },
        .form = .IssueForm,
        .view_model = t.IssuesModel,
        .actions = &.{
            // A row, a card of the board or of the graph, or an issue the detail names or its text
            // refers to.
            .{ .name = .@"issue.select", .do = .to(.@"Op.SelectIssue"), .payload = t.IssueChoice },
            // A card of the board or of the graph double-clicked: selected, and the detail beside
            // it shown again where it was hidden.
            .{ .name = .@"issue.open", .do = .to(.@"Op.SelectIssue"), .payload = t.IssueChoice },
            // An arrow key on the board or the graph: the issue whose card is next to the selected
            // one's that way.
            .{ .name = .@"issue.step", .do = .to(.@"Op.SelectIssue"), .when = .issuesOnCards, .payload = t.IssueStep },
            .{ .name = .@"issues.search", .do = .to(.@"Op.FilterIssues"), .payload = t.IssueSearch },
            .{ .name = .@"issues.state", .do = .to(.@"Op.FilterIssues"), .payload = t.IssueStateChoice },
            .{ .name = .@"issues.label", .do = .to(.@"Op.FilterIssues"), .payload = t.LabelChoice },
            .{ .name = .@"issues.author", .do = .to(.@"Op.FilterIssues"), .payload = t.IssueAuthorChoice },
            // The toolbar's List | Board | Graph, and View's Show as List, Show as Board and Show as
            // Graph.
            .{ .name = .@"issues.layout", .do = .to(.@"Op.FilterIssues"), .payload = t.IssuesLayoutChoice },
            // View's Hide Issue Details and Show Issue Details, and the button over the board: the
            // board and the graph alone have a detail beside them to hide, the list shows its own.
            .{ .name = .@"issues.detail.toggle", .do = .to(.@"Op.FilterIssues"), .when = .issuesOnCards },
            // View's Show Commits and Show People, checked items of the graph: the commits and the
            // people the issues name stand beside them, or go
            // (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md).
            .{ .name = .@"issues.commits.toggle", .do = .to(.@"Op.FilterIssues"), .when = .issuesGraphed },
            .{ .name = .@"issues.people.toggle", .do = .to(.@"Op.FilterIssues"), .when = .issuesGraphed },
            // View's Zoom In, Zoom Out and Actual Size of the graph, which a pinch on its canvas does
            // too: the scale is the shell's, which zooms its canvas, and the machine stays.
            .{ .name = .@"issues.zoom.in", .do = .stay, .when = .issuesGraphed },
            .{ .name = .@"issues.zoom.out", .do = .stay, .when = .issuesGraphed },
            .{ .name = .@"issues.zoom.actual", .do = .stay, .when = .issuesGraphed },
            // The order of the layout shown, the list's or the board's, View's Sort Issues By and
            // the area's: the first criterion, the second, none or one but the first's, and the
            // direction of each.
            .{ .name = .@"issues.sort", .do = .to(.@"Op.FilterIssues"), .payload = t.IssueCriterionChoice },
            .{ .name = .@"issues.sort.reversed", .do = .to(.@"Op.FilterIssues"), .payload = t.IssueDirection },
            .{ .name = .@"issues.sort.then", .do = .to(.@"Op.FilterIssues"), .payload = t.IssueThenChoice },
            .{
                .name = .@"issues.sort.then.reversed",
                .do = .to(.@"Op.FilterIssues"),
                .when = .issuesSortedThen,
                .payload = t.IssueDirection,
            },
            // The toolbar's New Issue, and the button of "No issues yet".
            .{ .name = .@"issue.new.open", .do = .to(.NewIssueDialog) },
            // The board's Edit Columns…, and View's: the workflow states the settings name.
            .{ .name = .@"issues.columns.open", .do = .to(.EditColumnsDialog), .when = .canEditColumns },
            // Issue › Edit Mirrors… and the area's: the forges the issues are mirrored to.
            .{ .name = .@"issues.mirrors.open", .do = .to(.EditMirrorsDialog), .when = .canEditMirrors },
            // The toolbar's Sync Issues: merges the remote's issues and pushes them.
            .{ .name = .@"issues.sync", .do = .to(.@"Op.SyncIssues"), .when = .canSyncIssues },
            // The detail's title and description, edited in place in the form: begun, or ended
            // unwritten.
            .{ .name = .@"issue.text.edit", .do = .to(.@"Op.EditIssueText"), .payload = t.IssueTextChoice },
            .{ .name = .@"issue.text.cancel", .do = .to(.@"Op.EditIssueText"), .payload = t.IssueTextChoice },
            // Save of each, which writes what the form holds of it, the title's withheld while the
            // form says it is wrong.
            .{ .name = .@"issue.title.save", .do = .to(.@"Op.EditIssue"), .when = .titleSavable },
            .{ .name = .@"issue.description.save", .do = .to(.@"Op.EditIssue") },
            // The detail's milestone and parent, each written as it is picked.
            .{ .name = .@"issue.milestone", .do = .to(.@"Op.EditIssue"), .payload = t.IssueMilestone },
            .{ .name = .@"issue.parent", .do = .to(.@"Op.EditIssue"), .payload = t.IssueParent },
            // An item of a picker of the labels, the branches and tags of the repository's
            // (`IssueDetails.refPicker`) or the blockers: the issue has it no more where it has it,
            // and has it where not.
            .{ .name = .@"issue.label.toggle", .do = .to(.@"Op.EditIssue"), .payload = t.LabelToggle },
            .{ .name = .@"issue.ref.toggle", .do = .to(.@"Op.EditIssue"), .payload = t.RefToggle },
            .{ .name = .@"issue.blocker.toggle", .do = .to(.@"Op.EditIssue"), .payload = t.BlockerToggle },
            // A card of the board dropped in a column, at a place among its cards, or moved up or
            // down its own, which only an order by Manual lets it (`IssueCard.lands`); and the issue
            // selected moved to a column by Move to or its workflow state's pop-up, in the list as
            // on the board (`IssueDetails.workflowStates`).
            .{ .name = .@"issue.move", .do = .to(.@"Op.EditIssue"), .payload = t.IssueMoveChoice },
            // Move Up and Move Down: the card of the issue selected a place up or down its column,
            // as `IssueCard.up` and `IssueCard.down` move it, withheld where it has none to go to.
            .{ .name = .@"issue.move.up", .do = .to(.@"Op.EditIssue"), .when = .issueMovesUp },
            .{ .name = .@"issue.move.down", .do = .to(.@"Op.EditIssue"), .when = .issueMovesDown },
            // Comment, which writes the comment the form holds, and Close Issue, Reopen Issue on a
            // closed one.
            .{ .name = .@"issue.comment", .do = .to(.@"Op.CommentOnIssue"), .valid_form = true },
            // What the description edited or the comment holds before its caret, with each
            // keystroke, which the model's `completion` completes; and the list closed
            // (docs/decisions.md).
            .{ .name = .@"issue.complete", .do = .to(.@"Op.Complete"), .payload = t.CompletionAt },
            .{ .name = .@"issue.completion.close", .do = .to(.@"Op.Complete") },
            .{ .name = .@"issue.close", .do = .to(.@"Op.CloseIssue"), .when = .canCloseIssue },
            .{ .name = .@"issue.reopen", .do = .to(.@"Op.ReopenIssue"), .when = .canReopenIssue },
            // A commit the detail lists as related to the issue, or its text refers to, or a commit
            // of the graph: the history shows it selected.
            .{ .name = .@"issue.commit.select", .do = .to(.@"Op.ShowCommit"), .payload = t.Commit },
            // A person the description or a comment mentions, or a person of the graph, by their
            // address: the area Authors shows their page (src/app/references.zig).
            .{ .name = .@"issue.person.show", .do = .to(.@"Op.ShowAuthors"), .payload = t.AuthorChoice },
            // A file the text refers to: the area Files shows HEAD's tree with it selected
            // (src/app/references.zig).
            .{ .name = .@"issue.path.show", .do = .to(.@"Op.ShowFiles"), .payload = t.Path },
            // A link of the description or of a comment as read: its address opens in the browser.
            .{ .name = .@"issue.link.open", .do = .to(.@"Op.OpenLink"), .payload = t.IssueLinkChoice },
        },
    },
};
