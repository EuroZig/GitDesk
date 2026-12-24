//! The words of a call: what it is doing, and why it failed, from a notice
//! and the title of the error dialog to a failure of the platform and one
//! whose cause lasts. Their words in each language are in `src/words/en/calls.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const core = @import("../../app.zig");
const M = core.M;
const t = core.t;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const Language = t.Language;
const questions = @import("questions.zig");
const operationWords = @import("words.zig").operationWords;
const because = @import("words.zig").because;
const sentences = @import("words.zig").sentences;

/// Why a call fails whose commands happened, but whose status couldn't be read after them, twice
/// (docs/adr/index.md#0137).
pub fn statusUnread(a: Allocator, language: Language, cause: []const u8) []const u8 {
    return say(a, language, .status_unread, .{ .cause = cause });
}

/// Why the start ended with `Git.TooOld`: which git was found, where, and which version GitDesk
/// needs (docs/adr/index.md#0162). The text is allocated in `a`.
pub fn gitTooOld(a: Allocator, language: Language, found: t.GitVersion, needed: t.Version) []const u8 {
    return say(a, language, .git_too_old, .{ .program = found.program, .found = found.version, .needed = needed });
}

/// The operations whose failure can set a notice, by their names among `M.Operation`'s: those the
/// machine runs concurrently, as it runs each one a task starts, and those that restore a stash,
/// whose restore may leave conflicts (ADR 0248); never the one a quit runs first.
pub const Noticed = Noticing.Enum;

const Noticing = struct {
    const names = blk: {
        @setEvalBranchQuota(1_000_000);
        var found: []const []const u8 = &.{};
        for (std.enums.values(M.Operation)) |op| if (sets(op)) {
            found = found ++ .{@tagName(op)};
        };
        const done = found[0..found.len].*;
        break :blk done;
    };

    const Enum = blk: {
        var values: [names.len]u16 = undefined;
        for (&values, 0..) |*value, i| value.* = i;
        break :blk @Enum(u16, .exhaustive, &names, &values);
    };

    fn sets(comptime op: M.Operation) bool {
        if (op == M.at_quit) return false;
        if (core.restoresStash(op)) return true;
        const def = M.definition.operations[@backingInt(op)];
        if (def.mode == .concurrent) return true;
        for (M.definition.tasks) |task| {
            if (std.mem.eql(u8, @tagName(task.op), @tagName(op))) return true;
        }
        return false;
    }
};

/// `op` as one of the operations whose failure can set a notice, null for another.
pub fn noticed(comptime op: M.Operation) ?Noticed {
    if (comptime !@hasField(Noticed, @tagName(op))) return null;
    return @field(Noticed, @tagName(op));
}

/// The operation `op` is.
pub fn operationOf(op: Noticed) M.Operation {
    return switch (op) {
        inline else => |known| @field(M.Operation, @tagName(known)),
    };
}

/// What a notice says: that a request of `op` failed, and why if `cause` says it. The text is
/// allocated in `a`.
pub fn notice(a: Allocator, language: Language, op: Noticed, cause: []const u8) []const u8 {
    const what: words.PlainId = switch (op) {
        .@"Op.LoadDiff", .@"Op.ReadDiffLeft" => .notice_load_diff,
        .@"Op.RefreshStatus" => .notice_read_changes,
        .@"Op.LoadHistory" => .notice_load_history,
        .@"Op.ShowBranch" => .notice_show_branch,
        .@"Op.SearchHistory" => .notice_search_history,
        .@"Op.ShowFileHistory" => .notice_show_file_history,
        .@"Op.ShowAuthorHistory" => .notice_show_persons_commits,
        .@"Op.LoadCompare" => .notice_compare_branches,
        // A read of the issues, of HEAD's files and of the commits that name the issues ends
        // quietly where git fails it, and sets a notice only where its call couldn't be made.
        .@"Op.ReadIssues", .@"Op.ReadArrivedIssues", .@"Op.ShowIssues" => .notice_read_issues,
        .@"Op.ShowReflog" => .notice_read_reflog,
        .@"Op.ShowRefs" => .notice_read_refs,
        .@"Op.ShowStash", .@"Op.SelectStash" => .notice_read_stash,
        .@"Op.ReadIssueCommits" => .notice_read_issue_commits,
        .@"Op.ReadNamingCommits" => .notice_read_issues_commits,
        .@"Op.ShowCommit" => .notice_show_commit,
        .@"Op.ShowFiles", .@"Op.ReadHeadFiles" => .notice_read_files,
        .@"Op.ShowFile" => .notice_read_file,
        .@"Op.ShowBlame" => .notice_read_blame,
        .@"Op.ShowAuthors" => .notice_read_authors,
        .@"Op.SelectAuthor" => .notice_read_authors_commits,
        .@"Op.Fetch" => .notice_fetch,
        .@"Op.PreviewMerge" => .notice_check_conflicts,
        // A change of the settings, which applies at once (ADR 0260).
        .@"Op.SaveSettings", .@"Op.CompareImages" => .notice_save_settings,
        // A command that failed, whose restore of the stash left conflicts (ADR 0248).
        .@"Op.StashAndCheckout" => .notice_switch_branch,
        .@"Op.StashAndRebase" => .notice_rebase,
        .@"Op.StashAndReorder" => .notice_reorder_commits,
        .@"Op.StashAndSquash" => .notice_squash_commits,
        .@"Op.StashAndEditMessage" => .notice_edit_commit_message,
        .@"Op.StashAndAutosquash" => .notice_autosquash,
        .@"Op.StashAndRestack" => .notice_restack,
        .@"Op.StashAndPull" => .notice_pull,
        .@"Op.StashAndRevert" => .notice_revert_commit,
        .@"Op.StashAndCherryPick" => .notice_cherry_pick,
        // An operation without effects ends in the message that starts it: it fails only where its
        // call couldn't be made, as its input is invalid or what it acts on is gone.
        .@"Op.ApplySetting",
        .@"Op.ShowSettingsPane",
        .@"Op.ToggleSidebarSection",
        .@"Op.SelectTemplate",
        .@"Op.SelectCustomTool",
        .@"Op.EditTemplates",
        .@"Op.SelectGroup",
        .@"Op.EditGroups",
        .@"Op.PickCommitTemplate",
        .@"Op.ToggleDontShowAgain",
        .@"Op.ToggleReviewPick",
        .@"Op.BeginAmend",
        .@"Op.StopAmend",
        .@"Op.ShowCompareTab",
        .@"Op.ShowDescription",
        .@"Op.SelectDiffText",
        .@"Op.UpdatePartialSelection",
        .@"Op.SelectChangedFiles",
        .@"Op.FilterChanges",
        .@"Op.FilterRepositories",
        .@"Op.FilterCompareBranches",
        .@"Op.Complete",
        .@"Op.EditCoAuthors",
        .@"Op.SetCommitOption",
        .@"Op.SetMergeStrategy",
        .@"Op.BeginReorder",
        .@"Op.MoveReorderPlace",
        .@"Op.StopReorder",
        .@"Op.ShowChanges",
        .@"Op.ShowHistory",
        .@"Op.CompareToBranch",
        .@"Op.SelectIssue",
        .@"Op.FilterIssues",
        .@"Op.FilterAuthors",
        .@"Op.FilterRefs",
        .@"Op.EditColumns",
        .@"Op.EditNewIssue",
        .@"Op.EditMirrorRows",
        .@"Op.EditIssueText",
        => .notice_something_went_wrong,
    };
    return because(a, language, plain(language, what), cause);
}

/// What the notice says where a fetch or a push went through and the sync of the issues after it
/// failed for `cause`. The text is allocated in `a`.
pub fn issuesNotSynced(a: Allocator, language: Language, cause: []const u8) []const u8 {
    return because(a, language, plain(language, .issues_not_synced), cause);
}

/// What the notice says where a commit went through and the close of the issue `short_id` its
/// message closes failed for `cause`. The text is allocated in `a`.
pub fn issueNotClosed(a: Allocator, language: Language, short_id: []const u8, cause: []const u8) []const u8 {
    const what = say(a, language, .issue_not_closed, .{ .id = short_id });
    if (cause.len == 0) return what;
    defer a.free(what);
    return because(a, language, what, cause);
}

/// What the notice says where git made a clone and the step of Git LFS `failure` names failed after
/// it, with git-lfs's words of why. The text is allocated in `a`.
pub fn lfsFailed(a: Allocator, language: Language, failure: t.LfsFailure) []const u8 {
    const what: words.PlainId = switch (failure.step) {
        .install => .lfs_install_failed,
        .pull => .lfs_pull_failed,
    };
    return because(a, language, plain(language, what), failure.cause);
}

/// The title of the alert of the app's error, which no window shows: what failed, the call of
/// `op`, one of the operations whose error can stay the app's, as `errorTitle` titles the error
/// dialog.
pub fn appErrorTitle(language: Language, op: M.FailedInTheApp) []const u8 {
    return plain(language, switch (op) {
        .@"Op.OpenHelp" => .error_open_page,
        .@"Op.OpenFromOutside" => .error_open_in_gitdesk,
    });
}

/// The title of the error dialog: what failed, the call of `op`, one of the operations whose
/// errors open it, as GitHub Desktop titles its errors by what failed ("Failed to push") and
/// Apple's guidelines ask, never "Error".
pub fn errorTitle(language: Language, op: M.FailedInto(.ErrorDialog)) []const u8 {
    return plain(language, switch (op) {
        .@"Op.AbortOperation" => .error_abort,
        .@"Op.AddLocalRepository" => .error_add_repository,
        .@"Op.TrustRepository", .@"Op.TrustMissingRepository" => .error_trust_repository,
        .@"Op.RelocateRepository" => .error_locate_repository,
        .@"Op.AddWorktree" => .error_add_worktree,
        .@"Op.Arrive" => .error_show_history,
        .@"Op.InstallCommandLineTool" => .error_install_tool,
        .@"Op.AmendCommit" => .error_amend_commit,
        .@"Op.BeginAmend" => .error_begin_amend,
        .@"Op.BeginReorder",
        .@"Op.MoveReorderPlace",
        .@"Op.ReorderCommits",
        .@"Op.StopReorder",
        .@"Op.StashAndReorder",
        => .error_reorder_commits,
        .@"Op.CheckoutBranch", .@"Op.StashAndCheckout" => .error_switch_branch,
        .@"Op.CheckoutCommit" => .error_check_out_commit,
        .@"Op.CherryPick", .@"Op.CreateBranchAndCherryPick", .@"Op.StashAndCherryPick" => .error_cherry_pick,
        .@"Op.CloneRepository" => .error_clone_repository,
        .@"Op.Commit" => .error_commit,
        .@"Op.CompleteWelcome" => .error_save_name_and_email,
        .@"Op.ContinueOperation" => .error_continue,
        .@"Op.CopyToClipboard" => .error_copy,
        .@"Op.ExportArchive" => .error_export_files,
        .@"Op.SavePatch" => .error_save_patch,
        .@"Op.ExportLog" => .error_export_log,
        .@"Op.CreatePatch" => .error_create_patch,
        .@"Op.ApplyPatch" => .error_apply_patch,
        .@"Op.CreateBranch" => .error_create_branch,
        .@"Op.CreateIssue", .@"Op.EditNewIssue" => .error_create_issue,
        .@"Op.EditIssue", .@"Op.EditIssueText" => .error_change_issue,
        .@"Op.EditMilestone" => .error_change_milestone,
        .@"Op.EditColumns", .@"Op.EditWorkflowStates" => .error_save_columns,
        .@"Op.EditMirrorRows", .@"Op.EditMirrors" => .error_save_mirrors,
        .@"Op.CommentOnIssue" => .error_comment,
        .@"Op.CloseIssue" => .error_close_issue,
        .@"Op.ReopenIssue" => .error_reopen_issue,
        .@"Op.SyncIssues" => .error_sync_issues,
        .@"Op.CreateRepository" => .error_create_repository,
        .@"Op.CreateTag" => .error_create_tag,
        .@"Op.DeleteBranch" => .error_delete_branch,
        .@"Op.DeleteBranches" => .error_delete_branches,
        .@"Op.ToggleReviewPick" => .error_pick_branch,
        .@"Op.DeleteTag" => .error_delete_tag,
        .@"Op.DiscardChanges" => .error_discard_changes,
        .@"Op.DiscardStash" => .error_discard_stash,
        .@"Op.Fetch", .@"Op.FetchRemote", .@"Op.FetchAllRemotes" => .error_fetch,
        .@"Op.FilterChanges", .@"Op.SelectChangedFiles", .@"Op.RefreshStatus" => .error_read_changes,
        .@"Op.FilterRepositories" => .error_filter_repositories,
        .@"Op.FilterCompareBranches" => .error_filter_branches,
        .@"Op.Complete" => .error_complete_word,
        .@"Op.EditCoAuthors" => .error_edit_co_authors,
        .@"Op.ForcePush" => .error_force_push,
        .@"Op.IgnorePath" => .error_ignore_file,
        .@"Op.TrackWithLfs" => .error_change_lfs,
        .@"Op.ListPrograms" => .error_list_programs,
        .@"Op.OpenInDiffTool" => .error_open_diff_tool,
        .@"Op.OpenInMergeTool" => .error_open_merge_tool,
        .@"Op.LoadCompare", .@"Op.ShowCompareTab" => .error_compare_branches,
        .@"Op.ShowDescription" => .error_show_description,
        .@"Op.LoadDiff", .@"Op.ReadDiffLeft" => .error_load_diff,
        .@"Op.LoadHistory", .@"Op.ShowHistory", .@"Op.CompareToBranch" => .error_load_history,
        .@"Op.ShowChanges" => .error_show_changes,
        .@"Op.LoadRepositorySettings" => .error_load_repository_settings,
        .@"Op.ReadIssues",
        .@"Op.ReadArrivedIssues",
        .@"Op.ShowIssues",
        .@"Op.SelectIssue",
        .@"Op.FilterIssues",
        => .error_read_issues,
        .@"Op.ReadIssueCommits" => .error_read_issue_commits,
        .@"Op.ShowCommit" => .error_show_commit,
        .@"Op.ShowFiles" => .error_read_files,
        .@"Op.ShowFile" => .error_read_file,
        .@"Op.ShowBlame" => .error_read_blame,
        .@"Op.ShowAuthors", .@"Op.FilterAuthors" => .error_read_authors,
        .@"Op.ShowRefs", .@"Op.FilterRefs" => .error_read_refs,
        .@"Op.SelectAuthor" => .error_read_authors_commits,
        .@"Op.Merge" => .error_merge,
        .@"Op.OpenConflictExternally", .@"Op.OpenExternal" => .error_open_it,
        .@"Op.OpenLink" => .error_open_link,
        .@"Op.SwitchRepository" => .error_open_repository,
        .@"Op.PublishBranch" => .error_publish_branch,
        .@"Op.Pull", .@"Op.StashAndPull" => .error_pull,
        .@"Op.Push", .@"Op.PushBranch" => .error_push,
        .@"Op.Rebase", .@"Op.StashAndRebase" => .error_rebase,
        .@"Op.RemoveAlias", .@"Op.SetRepositoryAlias" => .error_change_alias,
        .@"Op.RemoveRepository" => .error_remove_repository,
        .@"Op.RemoveWorktree" => .error_remove_worktree,
        .@"Op.RenameWorktree" => .error_rename_worktree,
        .@"Op.UpdateSubmodule" => .error_update_submodule,
        .@"Op.AddSubmodule" => .error_add_submodule,
        .@"Op.RemoveSubmodule" => .error_remove_submodule,
        .@"Op.RenameBranch" => .error_rename_branch,
        .@"Op.PinBranch" => .error_pin_branch,
        .@"Op.UnpinBranch" => .error_unpin_branch,
        .@"Op.SetParentBranch" => .error_change_parent_branch,
        .@"Op.SetUpGitFlow" => .error_set_up_git_flow,
        .@"Op.StartGitFlowBranch" => .error_start_branch,
        .@"Op.FinishGitFlowBranch" => .error_finish_branch,
        .@"Op.AddRemote" => .error_add_remote,
        .@"Op.RenameRemote" => .error_rename_remote,
        .@"Op.EditRemoteUrl" => .error_save_url,
        .@"Op.RemoveRemote" => .error_remove_remote,
        .@"Op.ResetToCommit" => .error_reset_to_commit,
        .@"Op.ResetToEntry" => .error_reset_to_entry,
        .@"Op.ShowReflog" => .error_read_reflog,
        .@"Op.ShowStash", .@"Op.SelectStash" => .error_read_stash,
        .@"Op.ResolveConflictedFile" => .error_resolve_file,
        .@"Op.RestoreStash" => .error_restore_stash,
        .@"Op.RestoreStashFile" => .error_restore_file,
        .@"Op.RevertCommit", .@"Op.StashAndRevert" => .error_revert_commit,
        .@"Op.ApplySetting",
        .@"Op.ShowSettingsPane",
        .@"Op.ToggleSidebarSection",
        .@"Op.SelectTemplate",
        .@"Op.SelectCustomTool",
        .@"Op.EditTemplates",
        .@"Op.SelectGroup",
        .@"Op.EditGroups",
        .@"Op.PickCommitTemplate",
        .@"Op.SaveSettings",
        .@"Op.SaveDiffSettings",
        .@"Op.CompareImages",
        .@"Op.SaveHistoryOptions",
        .@"Op.SetCommitOption",
        .@"Op.SetMergeStrategy",
        .@"Op.ToggleDontShowAgain",
        .@"Op.BeginRewrite",
        .@"Op.ConfirmAmend",
        => .error_save_settings,
        .@"Op.SaveRepositorySettings" => .error_save_repository_settings,
        .@"Op.ShowBranch" => .error_show_branch,
        .@"Op.SearchHistory" => .error_search_history,
        .@"Op.ShowFileHistory" => .error_show_file_history,
        .@"Op.ShowAuthorHistory" => .error_show_persons_commits,
        .@"Op.SkipPatch" => .error_skip_patch,
        .@"Op.SquashCommits", .@"Op.StashAndSquash" => .error_squash_commits,
        .@"Op.EditCommitMessage", .@"Op.StashAndEditMessage" => .error_edit_commit_message,
        .@"Op.CommitFixup" => .error_commit,
        .@"Op.Autosquash", .@"Op.StashAndAutosquash" => .error_autosquash,
        .@"Op.Restack", .@"Op.StashAndRestack" => .error_restack,
        .@"Op.StashAll" => .error_stash_changes,
        .@"Op.StopAmend" => .error_stop_amend,
        .@"Op.SwitchWorktree", .@"Op.ArriveInWorktree" => .error_switch_worktree,
        .@"Op.UndoCommit" => .error_undo_commit,
        .@"Op.UpdatePartialSelection" => .error_select_lines,
        .@"Op.SelectDiffText" => .error_select_text,
    });
}

/// Why the effect `request` asked for failed with `err`, where a shell failed it because of the
/// platform: what couldn't be done and why, then what the platform said, if `said` is not empty;
/// null for an error of another cause. `program` is the name of the editor or the terminal the
/// request names, where the model knows it. The text is allocated in `a`.
pub fn shellFailure(
    a: Allocator,
    language: Language,
    err: M.Error,
    request: M.Request,
    program: ?[]const u8,
    said: []const u8,
) ?[]const u8 {
    const why = switch (err) {
        // The shell named the case and fails it, or the effect needs no case and this shell
        // doesn't run it yet (docs/adr/index.md#0175).
        .@"Shell.Unsupported" => plain(language, .shell_unsupported),
        .@"Path.Missing" => plain(language, .shell_path_missing),
        .@"Shell.Refused" => plain(language, .shell_refused),
        // The program the settings name is gone, and nothing opens in its place
        // (docs/adr/index.md#0207).
        .@"Program.Missing" => programMissing(a, language, request, program),
        else => return null,
    };
    const what = switch (request) {
        .@"External.Open" => |open| switch (open) {
            .editor => |in| if (program) |name|
                say(a, language, .couldnt_open_in, .{ .path = in.path, .program = name })
            else
                say(a, language, .couldnt_open_in_editor, .{ .path = in.path }),
            .terminal => |in| if (program) |name|
                say(a, language, .couldnt_open_in, .{ .path = in.path, .program = name })
            else
                say(a, language, .couldnt_open_in_terminal, .{ .path = in.path }),
            .fileManager => |path| say(a, language, .couldnt_show, .{ .path = path }),
            .defaultProgram => |path| say(a, language, .couldnt_open, .{ .path = path }),
            .chooser => |path| say(a, language, .couldnt_open_with_another, .{ .path = path }),
            .web => |address| say(a, language, .couldnt_open, .{ .path = address }),
            .gitConfig => if (program) |name|
                say(a, language, .couldnt_open_git_config_in, .{ .program = name })
            else
                plain(language, .couldnt_open_git_config),
        },
        .@"Clipboard.Copy" => plain(language, .couldnt_copy),
        .@"Folder.Trash" => |folder| say(a, language, .couldnt_remove_folder, .{ .path = folder.path }),
        .@"External.SaveAs" => |save| say(a, language, .couldnt_ask_where_to_save, .{ .name = save.name }),
        .@"External.PickFile" => plain(language, .couldnt_ask_which_file),
        else => plain(language, .couldnt_do_this),
    };
    return because(a, language, what, sentences(a, language, why, said));
}

/// Why a request failed with `Program.Missing`: the program is not there, by its name where the
/// model knows it, and another of its kind is chosen in the settings.
fn programMissing(a: Allocator, language: Language, request: M.Request, program: ?[]const u8) []const u8 {
    const name = program orelse plain(language, .the_program_it_opens_with);
    return switch (request) {
        .@"External.Open" => |open| switch (open) {
            .editor, .gitConfig => say(a, language, .editor_missing, .{ .name = name }),
            .terminal => say(a, language, .terminal_missing, .{ .name = name }),
            else => say(a, language, .program_missing, .{ .name = name }),
        },
        else => say(a, language, .program_missing, .{ .name = name }),
    };
}

/// `err` as a failure whose cause lasts, which `lastingFailure` words, null for another
/// (docs/adr/index.md#0165).
pub fn lasts(err: M.Error) ?Lasting.Error {
    return switch (err) {
        inline else => |name| if (@hasField(Lasting.Error, @tagName(name)))
            @field(Lasting.Error, @tagName(name))
        else
            null,
    };
}

/// What a failure whose cause lasts is about, as far as the call knows it.
pub const Lasting = struct {
    /// The working tree the command ran in.
    repository: ?[]const u8 = null,
    /// The remote it talked to: its name, or the URL a clone names.
    remote: ?Remote = null,
    /// The command that talked to the remote, where it is one.
    command: ?RemoteCommand = null,
    /// The branch a push or a deletion on the remote is of.
    branch: ?[]const u8 = null,

    /// The errors whose cause lasts, by their names among `M.Error`'s.
    pub const Error = enum {
        @"Git.Missing",
        @"Repository.Locked",
        @"Repository.Missing",
        @"Remote.Failed",
        @"Lfs.Missing",
    };

    pub const Remote = union(enum) { name: []const u8, url: []const u8 };

    /// A command that talks to a remote, which `Remote.Failed` is known by.
    pub const RemoteCommand = enum { fetch, push, clone, deletion, syncIssues };
};

/// Why an effect failed with `err`, one that `lasts` names: what is wrong, what ends it, and that
/// the same happens until then; then what git said, if `said` is not empty. `Remote.Failed` says
/// which command failed, with the remote and the branch it was of, and git's words as its cause:
/// why it failed is git's to say. The text is allocated in `a`.
pub fn lastingFailure(
    a: Allocator,
    language: Language,
    err: Lasting.Error,
    about: Lasting,
    said: []const u8,
) []const u8 {
    const why = switch (err) {
        .@"Remote.Failed" => return remoteFailure(a, language, about, said),
        .@"Git.Missing" => plain(language, .git_missing),
        .@"Repository.Locked" => if (about.repository) |path|
            say(a, language, .repository_locked_at, .{ .path = path })
        else
            plain(language, .repository_locked),
        .@"Lfs.Missing" => if (about.repository) |path|
            say(a, language, .lfs_missing_at, .{ .path = path })
        else
            plain(language, .lfs_missing),
        .@"Repository.Missing" => if (about.repository) |path|
            say(a, language, .repository_gone_at, .{ .path = path })
        else
            plain(language, .repository_gone),
    };
    return sentences(a, language, why, said);
}

/// What git asked of a command that waited for an answer and was given up, as the cause of its
/// `Remote.Failed` says it after "Git said:" (ADR 0252), with the key and the question as their
/// dialogs show them, a key from `~` where it is in the person's folder `home`. The text is
/// allocated in `a`.
pub fn askedOf(a: Allocator, language: Language, prompt: t.GitPrompt, home: ?[]const u8) []const u8 {
    return switch (prompt) {
        .credentials => |asked| if (asked.username) |name|
            say(a, language, .asked_password, .{ .user = name, .host = asked.host })
        else
            say(a, language, .asked_credentials, .{ .host = asked.host }),
        .passphrase => |asked| say(a, language, .asked_passphrase, .{
            .key = questions.keyPath(a, asked.key, home),
        }),
        .host => |asked| say(a, language, .asked_trust, .{
            .host = asked.host,
            .kind = asked.keyType,
            .fingerprint = asked.fingerprint,
        }),
        .other => |asked| say(a, language, .asked_other, .{ .question = questions.gitQuestion(a, asked.text) }),
    };
}

test "what nothing answered names the key and the question as their dialogs do" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    try expectEqualStrings(
        "it asked for the passphrase of the key ~/.ssh/id_ed25519, and nothing answered.",
        askedOf(a, .english, .{ .passphrase = .{ .key = "/Users/ada/.ssh/id_ed25519" } }, "/Users/ada"),
    );
    try expectEqualStrings(
        "it asked for the passphrase of the key /opt/keys/id_rsa, and nothing answered.",
        askedOf(a, .english, .{ .passphrase = .{ .key = "/opt/keys/id_rsa" } }, "/Users/ada"),
    );
    const folder = "/Users/ada/keys/";
    const name: []const u8 = &@as([questions.ssh_key_path_max - folder.len]u8, @splat('k'));
    try expectEqualStrings(
        "it asked for the passphrase of the key ~/keys/" ++ name ++ "\u{2026}, and nothing answered.",
        askedOf(a, .english, .{ .passphrase = .{ .key = folder ++ name } }, "/Users/ada"),
    );
    try expectEqualStrings(
        "it asked \"Verification code\nfor ada:\", and nothing answered.",
        askedOf(a, .english, .{ .other = .{ .text = " Verification code\r\nfor ada: \r\n" } }, null),
    );
}

/// Why a command that talks to a remote failed: the command, and the remote it talked to as far as
/// `about` knows it, then "Git said:" and `said`, or that git said nothing of why.
fn remoteFailure(a: Allocator, language: Language, about: Lasting, said: []const u8) []const u8 {
    const remote = remoteName(a, language, about.remote);
    const branch = about.branch orelse plain(language, .the_branch);
    const what = if (about.command) |command| switch (command) {
        .fetch => say(a, language, .fetching_from, .{ .remote = remote }),
        .push => say(a, language, .pushing_branch_to, .{ .branch = branch, .remote = remote }),
        .clone => say(a, language, .cloning_remote, .{ .remote = remote }),
        .deletion => say(a, language, .deleting_on_remote, .{ .branch = branch }),
        .syncIssues => say(a, language, .syncing_issues_with, .{ .remote = remote }),
    } else say(a, language, .talking_to, .{ .remote = remote });
    if (said.len == 0) return say(a, language, .remote_failed_silently, .{ .what = what });
    return say(a, language, .remote_failed, .{ .what = what, .said = said });
}

/// The remote a failure names, within a sentence.
fn remoteName(a: Allocator, language: Language, remote: ?Lasting.Remote) []const u8 {
    const known = remote orelse return plain(language, .the_remote);
    return switch (known) {
        .name => |name| say(a, language, .the_remote_named, .{ .name = name }),
        .url => |url| say(a, language, .the_remote_at, .{ .url = url }),
    };
}

/// What a call of `op` is doing while it waits for `effect`, null while it
/// waits for a call of its subject: the `doing` of its entry in the event's
/// `running`, which a shell shows while the machine waits for it. `waiting` is the operation that
/// waits, whose patch a skip leaves out: a rebase's is a commit
/// (docs/adr/index.md#0181).
pub fn doing(
    a: Allocator,
    language: Language,
    op: M.Operation,
    effect: ?M.Effect,
    waiting: ?t.Operation,
) []const u8 {
    const waits_for = effect orelse return plain(language, .doing_waiting);
    switch (op) {
        .@"Op.ContinueOperation" => return named(a, language, .doing_continuing, .doing_continuing_operation, waiting),
        .@"Op.AbortOperation" => return named(a, language, .doing_aborting, .doing_aborting_operation, waiting),
        else => {},
    }
    return plain(language, doingId(op, waits_for, waiting));
}

/// What a sync of the issues is doing in `phase`, the latest its progress reported: the `doing` of
/// a call that waits for `Git.SyncIssues` once it reported one.
pub fn syncingIssues(language: Language, phase: t.IssuesSyncPhase) []const u8 {
    return plain(language, switch (phase) {
        .fetching => .doing_fetching_issues,
        .merging => .doing_merging_issues,
        .sending => .doing_sending_issues,
        .mirroring => .doing_mirroring_issues,
        .pushing => .doing_pushing_issues,
    });
}

/// What a call of `op` is doing while it waits for `waits_for`, as `doing` says, where it names no
/// operation that waits.
fn doingId(op: M.Operation, waits_for: M.Effect, waiting: ?t.Operation) words.PlainId {
    // The status read after the commands of an operation that changes the repository.
    if (waits_for == .@"Git.Status") switch (op) {
        .@"Op.LoadAppState",
        .@"Op.OpenWindow",
        .@"Op.AddLocalRepository",
        .@"Op.CreateRepository",
        .@"Op.CloneRepository",
        .@"Op.SwitchRepository",
        .@"Op.SwitchWorktree",
        .@"Op.ArriveInWorktree",
        .@"Op.LoadDiff",
        .@"Op.LoadHistory",
        .@"Op.LoadCompare",
        => {},
        else => return .doing_reading_changes,
    };
    // A fetch, a pull and a push sync the issues after them, and read them again last.
    switch (op) {
        .@"Op.Fetch",
        .@"Op.Pull",
        .@"Op.StashAndPull",
        .@"Op.Push",
        .@"Op.ForcePush",
        .@"Op.PublishBranch",
        => switch (waits_for) {
            .@"Git.SyncIssues" => return .doing_syncing_issues,
            .@"Git.Issues" => return .doing_reading_issues,
            else => {},
        },
        else => {},
    }
    // Each write of the issues reads them again after it.
    const reads_issues = waits_for == .@"Git.Issues";
    // A command that stashes the changes first, and restores them after it (docs/adr/index.md#0210).
    const stashed: ?words.PlainId = switch (waits_for) {
        .@"Git.StashPush" => .doing_stashing,
        .@"Git.StashPop" => .doing_restoring_stashed,
        else => null,
    };
    return switch (op) {
        .@"Op.Commit" => .doing_committing,
        .@"Op.AmendCommit" => .doing_amending,
        .@"Op.UndoCommit" => .doing_undoing,
        .@"Op.CompleteWelcome" => .doing_saving_name,
        .@"Op.LoadAppState" => .doing_starting,
        .@"Op.AddLocalRepository" => .doing_adding_repository,
        .@"Op.TrustRepository", .@"Op.TrustMissingRepository" => .doing_trusting_repository,
        .@"Op.RelocateRepository" => .doing_locating_repository,
        .@"Op.CreateRepository" => .doing_creating_repository,
        .@"Op.CloneRepository" => .doing_cloning,
        .@"Op.SwitchRepository", .@"Op.OpenWindow" => .doing_opening_repository,
        .@"Op.SaveWindows" => .doing_quitting,
        .@"Op.SwitchWorktree", .@"Op.ArriveInWorktree" => .doing_opening_worktree,
        .@"Op.AddWorktree" => .doing_adding_worktree,
        .@"Op.RemoveWorktree" => .doing_removing_worktree,
        .@"Op.RenameWorktree" => .doing_renaming_worktree,
        .@"Op.UpdateSubmodule" => .doing_updating_submodule,
        .@"Op.AddSubmodule" => .doing_adding_submodule,
        .@"Op.RemoveSubmodule" => .doing_removing_submodule,
        .@"Op.RefreshStatus" => switch (waits_for) {
            .@"Git.Issues" => .doing_reading_issues,
            .@"Git.Reflog" => .doing_reading_reflog,
            .@"Git.Refs" => .doing_reading_refs,
            .@"Git.Authors", .@"Git.AuthorWeeks" => .doing_reading_authors,
            else => .doing_reading_changes,
        },
        .@"Op.ShowReflog" => .doing_reading_reflog,
        .@"Op.ShowRefs" => .doing_reading_refs,
        .@"Op.ShowStash", .@"Op.SelectStash" => .doing_reading_stash,
        .@"Op.ResetToEntry" => if (waits_for == .@"Git.Reflog") .doing_reading_reflog else .doing_resetting_to_entry,
        .@"Op.LoadDiff", .@"Op.ReadDiffLeft" => .doing_loading_diff,
        .@"Op.ShowBranch" => .doing_loading_history,
        .@"Op.SearchHistory" => .doing_searching_history,
        .@"Op.ShowFileHistory" => .doing_loading_file_history,
        .@"Op.ShowAuthorHistory" => .doing_loading_persons_commits,
        .@"Op.Fetch", .@"Op.FetchRemote", .@"Op.FetchAllRemotes" => .doing_fetching,
        .@"Op.Pull" => .doing_pulling,
        .@"Op.Push", .@"Op.ForcePush", .@"Op.PushBranch" => .doing_pushing,
        .@"Op.PublishBranch" => .doing_publishing_branch,
        .@"Op.CheckoutBranch" => .doing_switching_branches,
        // A switch that failed restores the changes it stashed (ADR 0218).
        .@"Op.StashAndCheckout" => stashed orelse .doing_switching_branches,
        .@"Op.Merge" => .doing_merging,
        .@"Op.Rebase" => .doing_rebasing,
        .@"Op.StashAndRebase" => stashed orelse .doing_rebasing,
        .@"Op.StashAndReorder" => stashed orelse .doing_reordering,
        .@"Op.StashAndSquash" => stashed orelse .doing_squashing,
        .@"Op.StashAndEditMessage" => stashed orelse .doing_editing_message,
        .@"Op.StashAndAutosquash" => stashed orelse .doing_folding_fixups,
        .@"Op.StashAndRestack" => stashed orelse .doing_restacking,
        .@"Op.StashAndPull" => stashed orelse .doing_pulling,
        .@"Op.StashAndRevert" => stashed orelse .doing_reverting,
        .@"Op.StashAndCherryPick" => stashed orelse .doing_cherry_picking,
        .@"Op.CherryPick" => .doing_cherry_picking,
        .@"Op.CreateBranchAndCherryPick" => if (waits_for == .@"Git.Branch")
            .doing_creating_branch
        else
            .doing_cherry_picking,
        .@"Op.SkipPatch" => if (waiting == .rebase) .doing_skipping_commit else .doing_skipping_patch,
        .@"Op.StashAll" => .doing_stashing,
        .@"Op.DiscardChanges" => .doing_discarding_changes,
        .@"Op.RemoveRepository" => .doing_removing_repository,
        .@"Op.LoadRepositorySettings" => .doing_reading_repository_settings,
        .@"Op.ReadIssues", .@"Op.ReadArrivedIssues", .@"Op.ShowIssues" => .doing_reading_issues,
        .@"Op.ReadIssueCommits" => .doing_reading_issue_commits,
        .@"Op.ReadNamingCommits" => .doing_reading_issues_commits,
        .@"Op.ReadHeadFiles" => .doing_reading_files,
        .@"Op.ShowFiles" => switch (waits_for) {
            .@"Git.FileContent" => .doing_reading_file,
            .@"Git.Blame" => .doing_reading_blame,
            else => .doing_reading_files,
        },
        .@"Op.ShowFile" => if (waits_for == .@"Git.Blame") .doing_reading_blame else .doing_reading_file,
        .@"Op.ShowBlame" => .doing_reading_blame,
        .@"Op.ShowAuthors" => if (waits_for == .@"Git.AuthorWeeks")
            .doing_reading_authors_commits
        else
            .doing_reading_authors,
        .@"Op.SelectAuthor" => .doing_reading_authors_commits,
        .@"Op.ShowCommit" => if (waits_for == .@"Git.Log") .doing_searching_history else .doing_loading_diff,
        .@"Op.CreateIssue" => if (reads_issues) .doing_reading_issues else .doing_creating_issue,
        .@"Op.EditIssue" => if (reads_issues) .doing_reading_issues else .doing_changing_issue,
        .@"Op.EditMilestone" => if (reads_issues) .doing_reading_issues else .doing_changing_milestone,
        .@"Op.EditWorkflowStates" => if (reads_issues) .doing_reading_issues else .doing_saving_columns,
        .@"Op.EditMirrors" => if (reads_issues) .doing_reading_issues else .doing_saving_mirrors,
        .@"Op.CommentOnIssue" => if (reads_issues) .doing_reading_issues else .doing_commenting,
        .@"Op.CloseIssue" => if (reads_issues) .doing_reading_issues else .doing_closing_issue,
        .@"Op.ReopenIssue" => if (reads_issues) .doing_reading_issues else .doing_reopening_issue,
        .@"Op.SyncIssues" => if (reads_issues) .doing_reading_issues else .doing_syncing_issues,
        .@"Op.SaveRepositorySettings" => if (waits_for == .@"Git.Push")
            .doing_publishing_branch
        else
            .doing_saving_repository_settings,
        .@"Op.SaveSettings", .@"Op.BeginRewrite", .@"Op.ConfirmAmend" => .doing_saving_settings,
        .@"Op.ListPrograms" => .doing_opening_settings,
        .@"Op.OpenExternal", .@"Op.OpenConflictExternally" => .doing_opening,
        .@"Op.OpenInDiffTool" => .doing_opening_diff_tool,
        // The window waits while the tool is open, until it closes or the wait is cancelled.
        .@"Op.OpenInMergeTool" => if (waits_for == .@"Git.MergeTool")
            .doing_waiting_for_merge_tool
        else
            .doing_reading_changes,
        .@"Op.OpenHelp" => .doing_opening_help,
        .@"Op.OpenLink" => .doing_opening_link,
        .@"Op.CopyToClipboard" => .doing_copying,
        .@"Op.CreateBranch" => .doing_creating_branch,
        .@"Op.RenameBranch" => .doing_renaming_branch,
        .@"Op.DeleteBranch" => .doing_deleting_branch,
        .@"Op.DeleteBranches" => .doing_deleting_branches,
        .@"Op.PinBranch" => .doing_pinning_branch,
        .@"Op.UnpinBranch" => .doing_unpinning_branch,
        .@"Op.SetParentBranch" => .doing_changing_parent_branch,
        .@"Op.SetUpGitFlow" => .doing_setting_up_git_flow,
        .@"Op.StartGitFlowBranch" => .doing_starting_branch,
        .@"Op.FinishGitFlowBranch" => .doing_finishing_branch,
        .@"Op.AddRemote" => .doing_adding_remote,
        .@"Op.RenameRemote" => .doing_renaming_remote,
        .@"Op.EditRemoteUrl" => .doing_saving_url,
        .@"Op.RemoveRemote" => .doing_removing_remote,
        .@"Op.IgnorePath" => .doing_adding_to_gitignore,
        .@"Op.TrackWithLfs" => .doing_changing_gitattributes,
        .@"Op.RestoreStash" => .doing_restoring_stashed,
        .@"Op.RestoreStashFile" => .doing_restoring_file,
        .@"Op.DiscardStash" => .doing_discarding_stashed,
        .@"Op.ResolveConflictedFile" => .doing_resolving_file,
        .@"Op.LoadCompare" => .doing_loading_comparison,
        .@"Op.PreviewMerge" => .doing_checking_conflicts,
        .@"Op.SaveDiffSettings", .@"Op.CompareImages" => .doing_saving_diff_settings,
        .@"Op.SaveHistoryOptions" => .doing_saving_history_options,
        .@"Op.ResetToCommit" => .doing_resetting_to_commit,
        .@"Op.CheckoutCommit" => .doing_checking_out_commit,
        .@"Op.RevertCommit" => .doing_reverting,
        .@"Op.ReorderCommits" => .doing_reordering,
        .@"Op.SquashCommits" => .doing_squashing,
        .@"Op.EditCommitMessage" => .doing_editing_message,
        .@"Op.CommitFixup" => .doing_committing,
        .@"Op.Autosquash" => .doing_folding_fixups,
        .@"Op.Restack" => .doing_restacking,
        .@"Op.CreateTag" => .doing_creating_tag,
        .@"Op.DeleteTag" => .doing_deleting_tag,
        .@"Op.ExportArchive" => .doing_exporting_files,
        .@"Op.SavePatch" => .doing_saving_patch,
        .@"Op.ExportLog" => .doing_exporting_log,
        .@"Op.CreatePatch" => .doing_creating_patch,
        .@"Op.ApplyPatch" => .doing_applying_patch,
        .@"Op.LoadHistory" => .doing_loading_history,
        .@"Op.OpenFromOutside" => .doing_opening,
        .@"Op.Arrive" => .doing_loading_history,
        .@"Op.InstallCommandLineTool" => .doing_installing_tool,
        .@"Op.SetRepositoryAlias" => .doing_saving_alias,
        .@"Op.RemoveAlias" => .doing_removing_alias,
        // `doing` words them by the operation that waits.
        .@"Op.ContinueOperation", .@"Op.AbortOperation" => unreachable,
        // An operation without effects ends in the message that starts it: it never waits for one.
        .@"Op.ApplySetting",
        .@"Op.ShowSettingsPane",
        .@"Op.ToggleSidebarSection",
        .@"Op.SelectTemplate",
        .@"Op.SelectCustomTool",
        .@"Op.EditTemplates",
        .@"Op.SelectGroup",
        .@"Op.EditGroups",
        .@"Op.PickCommitTemplate",
        .@"Op.ToggleDontShowAgain",
        .@"Op.ToggleReviewPick",
        .@"Op.BeginAmend",
        .@"Op.StopAmend",
        .@"Op.ShowCompareTab",
        .@"Op.ShowDescription",
        .@"Op.SelectDiffText",
        .@"Op.UpdatePartialSelection",
        .@"Op.SelectChangedFiles",
        .@"Op.FilterChanges",
        .@"Op.FilterRepositories",
        .@"Op.FilterCompareBranches",
        .@"Op.Complete",
        .@"Op.EditCoAuthors",
        .@"Op.SetCommitOption",
        .@"Op.SetMergeStrategy",
        .@"Op.BeginReorder",
        .@"Op.MoveReorderPlace",
        .@"Op.StopReorder",
        .@"Op.ShowChanges",
        .@"Op.ShowHistory",
        .@"Op.CompareToBranch",
        .@"Op.SelectIssue",
        .@"Op.FilterIssues",
        .@"Op.FilterAuthors",
        .@"Op.FilterRefs",
        .@"Op.EditColumns",
        .@"Op.EditNewIssue",
        .@"Op.EditMirrorRows",
        .@"Op.EditIssueText",
        => unreachable,
    };
}

/// What continuing or aborting `waiting`, the operation that waits, is doing: `with` its words in a
/// sentence, or `without` them where none waits or it has none.
fn named(
    a: Allocator,
    language: Language,
    without: words.PlainId,
    comptime with: words.Id,
    waiting: ?t.Operation,
) []const u8 {
    const said = operationWords(language, waiting orelse return plain(language, without)) orelse
        return plain(language, without);
    return say(a, language, with, .{ .operation = said.object });
}

test "a notice says what failed in the app's words, and why if it is known" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    try expectEqualStrings("Couldn't load the diff: unreadable", notice(a, .english, .@"Op.LoadDiff", "unreadable"));
    try expectEqualStrings("Couldn't fetch", notice(a, .english, .@"Op.Fetch", ""));
    try expectEqualStrings("Couldn't read the authors", notice(a, .english, .@"Op.ShowAuthors", ""));
    try expectEqualStrings("Something went wrong: no", notice(a, .english, .@"Op.SetCommitOption", "no"));
}

test "a notice is of a concurrent call, a task's, or a restore of a stash, and never of the save at quit" {
    const expectEqual = std.testing.expectEqual;
    try expectEqual(Noticed.@"Op.Fetch", comptime noticed(.@"Op.Fetch").?);
    try expectEqual(Noticed.@"Op.StashAndPull", comptime noticed(.@"Op.StashAndPull").?);
    try expectEqual(Noticed.@"Op.ShowAuthors", comptime noticed(.@"Op.ShowAuthors").?);
    try expectEqual(null, comptime noticed(.@"Op.Commit"));
    try expectEqual(null, comptime noticed(.@"Op.SaveWindows"));
    try expectEqual(M.Operation.@"Op.ShowAuthors", operationOf(.@"Op.ShowAuthors"));
}

test "a call that stashes first says so while it stashes and while it restores" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    const en: Language = .english;
    const checkout: M.Operation = .@"Op.StashAndCheckout";
    try expectEqualStrings("Stashing the changes\u{2026}", doing(a, en, checkout, .@"Git.StashPush", null));
    try expectEqualStrings("Switching branches\u{2026}", doing(a, en, checkout, .@"Git.Switch", null));
}

test "an error whose cause lasts is known by its name, and another is not" {
    try std.testing.expectEqual(Lasting.Error.@"Lfs.Missing", lasts(.@"Lfs.Missing").?);
    try std.testing.expectEqual(null, lasts(.@"Git.Failed"));
}

test "a failure of the platform says what couldn't be done, why, and what the platform said" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    const en: Language = .english;
    const shown: M.Request = .{ .@"External.Open" = .{ .fileManager = "/r/demo/notes.txt" } };
    try expectEqualStrings(
        "Couldn't show /r/demo/notes.txt: it is not there any more.",
        shellFailure(a, en, .@"Path.Missing", shown, null, "").?,
    );
    // An error of another cause is not the platform's.
    try std.testing.expectEqual(null, shellFailure(a, en, .@"Git.Failed", shown, null, ""));
    const copy: M.Request = .{ .@"Clipboard.Copy" = .{ .text = "main" } };
    try expectEqualStrings(
        "Couldn't copy to the clipboard: the system didn't do it. The pasteboard is locked.",
        shellFailure(a, en, .@"Shell.Refused", copy, null, "The pasteboard is locked.").?,
    );
    const help: M.Request = .{ .@"External.Open" = .{ .web = "https://github.com/EuroZig/GitDesk" } };
    try expectEqualStrings(
        "Couldn't open https://github.com/EuroZig/GitDesk: this version of GitDesk can't do it.",
        shellFailure(a, en, .@"Shell.Unsupported", help, null, "").?,
    );
    // The editor or the terminal the settings name, by its name (ADR 0207).
    const zed: M.Request = .{ .@"External.Open" = .{ .editor = .{ .path = "/r/demo", .program = "dev.zed.Zed" } } };
    try expectEqualStrings(
        "Couldn't open /r/demo in Zed: Zed is not there any more. Choose another editor in the settings.",
        shellFailure(a, en, .@"Program.Missing", zed, "Zed", "").?,
    );
    const config: M.Request = .{ .@"External.Open" = .{ .gitConfig = .{} } };
    try expectEqualStrings("Couldn't open git's config file: it is not there any more.", shellFailure(
        a,
        en,
        .@"Path.Missing",
        config,
        null,
        "",
    ).?);
}

test "a git too old is named by its path and version, beside the version GitDesk needs" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const found: t.GitVersion = .{ .program = "/usr/bin/git", .version = .{ .major = 2, .minor = 34, .patch = 1 } };
    try std.testing.expectEqualStrings(
        "The git at /usr/bin/git is version 2.34.1, and GitDesk needs git 2.38.0 or newer. " ++
            "Update git, then try again.",
        gitTooOld(arena.allocator(), .english, found, core.oldest_git),
    );
}

test "what a call is doing is its operation's, its status read's, or the wait for its subject" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    const en: Language = .english;
    try expectEqualStrings("Committing\u{2026}", doing(a, en, .@"Op.Commit", .@"Git.Add", null));
    try expectEqualStrings("Reading the changes\u{2026}", doing(a, en, .@"Op.Commit", .@"Git.Status", null));
    try expectEqualStrings("Starting\u{2026}", doing(a, en, .@"Op.LoadAppState", .@"Git.Status", null));
    try expectEqualStrings("Waiting for another operation\u{2026}", doing(a, en, .@"Op.Fetch", null, null));
    try expectEqualStrings("Skipping the patch\u{2026}", doing(a, en, .@"Op.SkipPatch", .@"Git.Skip", .am));
    try expectEqualStrings("Skipping the commit\u{2026}", doing(a, en, .@"Op.SkipPatch", .@"Git.Skip", .rebase));
    try expectEqualStrings(
        "Continuing the merge\u{2026}",
        doing(a, en, .@"Op.ContinueOperation", .@"Git.Continue", .merge),
    );
    try expectEqualStrings("Aborting\u{2026}", doing(a, en, .@"Op.AbortOperation", .@"Git.Abort", null));
}

// `doing` switches over every operation, so each has words; this runs each one with effects at
// each of them, beside each operation that may wait, so none reaches the arm of the operations
// without effects, and each says it as something going on.
test "every operation with effects says what it does at each of them, as something going on" {
    @setEvalBranchQuota(100_000);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const waiting = [_]?t.Operation{null} ++ comptime std.enums.values(t.Operation)[0..].*;
    inline for (comptime std.enums.values(M.Operation)) |op| {
        inline for (@typeInfo(M.EffectOf(op)).@"enum".field_names) |name| {
            for (waiting) |w| {
                const said = doing(arena.allocator(), .english, op, @field(M.Effect, name), w);
                try std.testing.expect(std.mem.endsWith(u8, said, "\u{2026}"));
            }
        }
    }
}

test "a command that talks to a remote and fails says which, and gives git's words as its cause" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    const en: Language = .english;
    const failed: Lasting.Error = .@"Remote.Failed";
    const origin: Lasting.Remote = .{ .name = "origin" };
    try expectEqualStrings(
        "Fetching from the remote origin failed. Git said: fatal: Could not resolve host",
        lastingFailure(a, en, failed, .{ .remote = origin, .command = .fetch }, "fatal: Could not resolve host"),
    );
    try expectEqualStrings(
        "Pushing feature to the remote origin failed. Git said: denied",
        lastingFailure(a, en, failed, .{ .remote = origin, .command = .push, .branch = "feature" }, "denied"),
    );
    try expectEqualStrings(
        "Pushing feature to the remote failed. Git said: denied",
        lastingFailure(a, en, failed, .{ .command = .push, .branch = "feature" }, "denied"),
    );
    const url: Lasting.Remote = .{ .url = "https://example.com/ada/engine.git" };
    try expectEqualStrings(
        "Cloning the remote at https://example.com/ada/engine.git failed. Git said: fatal: repository " ++
            "'nota' does not exist",
        lastingFailure(a, en, failed, .{ .remote = url, .command = .clone }, "fatal: repository 'nota' does not exist"),
    );
    try expectEqualStrings(
        "Deleting feature on its remote failed. Git said: ! [remote rejected] feature (deletion prohibited)",
        lastingFailure(a, en, failed, .{ .command = .deletion, .branch = "feature" }, "! [remote rejected] feature " ++
            "(deletion prohibited)"),
    );
    try expectEqualStrings(
        "Fetching from the remote failed, and git said nothing of why.",
        lastingFailure(a, en, failed, .{ .command = .fetch }, ""),
    );
    try expectEqualStrings(
        "The repository at /r/demo is not there any more, or its folder holds no repository. Bring it back, " ++
            "or remove it from GitDesk. Until then, everything in it fails this way.",
        lastingFailure(a, en, .@"Repository.Missing", .{ .repository = "/r/demo" }, ""),
    );
}
