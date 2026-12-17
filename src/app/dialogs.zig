//! The view models of the dialogs: their words, with what they name in them,
//! so a shell draws each kind of dialog with one piece of code
//! (docs/adr/index.md#0075). The
//! words are formatted by texts.zig; this file finds the values they name in
//! the view's params and the model.

const std = @import("std");
const Allocator = std.mem.Allocator;
const core = @import("../app.zig");
const uim = @import("uim");
const texts = @import("texts.zig");
const plain = @import("gitdesk_machine").words.plain;
const forms = @import("forms.zig");
const lines = @import("lines.zig");
const diffs = @import("diffs.zig");
/// The model of the window a view is shown in (`core.Window`).
const Window = core.Window;
const M = core.M;
const t = core.t;
const must = uim.must;

/// How many changed lines the rows `from` to `to` of the diff shown hold, as the gutter names them,
/// as far as `reach` takes them: the lines a discard of them takes back. Rows past the diff's are
/// none of its.
pub fn changedLines(a: Allocator, app: *const Window, from: u32, to: u32, reach: lines.Reach) usize {
    const picked = pickedOfShown(a, app, from, to, reach) orelse return 0;
    var count: usize = 0;
    for (picked) |pick| count += @intFromBool(pick);
    return count;
}

/// The item of the gutter's menu that discards the run of changed lines the rows `from` to `to`
/// of the diff shown stand in; null where the run holds no changed line the rows don't.
pub fn discardRunItem(a: Allocator, app: *const Window, from: u32, to: u32) ?[]const u8 {
    const run = pickedOfShown(a, app, from, to, .run) orelse return null;
    const count = changedLines(a, app, from, to, .run);
    if (count == changedLines(a, app, from, to, .rows)) return null;
    const kind = lines.pickedKind(lines.flat(a, app.shownHunks()), run).?;
    return texts.discardRun(a, app.shared.language, kind, count);
}

/// The changed lines of the rows `from` to `to` of the diff shown, as far as `reach` takes them.
fn pickedOfShown(a: Allocator, app: *const Window, from: u32, to: u32, reach: lines.Reach) ?[]bool {
    const hunks = app.shownHunks();
    return lines.pickedRows(a, hunks, from, @min(to, diffs.rowCount(hunks)), reach);
}

/// What the confirmation `view` says, with `params` its params.
pub fn confirmation(
    a: Allocator,
    comptime view: M.View,
    params: M.ViewParamsOf(view),
    app: *const Window,
) t.Confirmation {
    const s = app.st();
    const asked: texts.Asked = switch (view) {
        .ConfirmDiscardChangesDialog => discard: {
            // The files selected together, by their count, as GitHub Desktop's dialog counts them.
            if (params.paths) |paths| break :discard .{ .discardFiles = paths.len };
            const path = params.path orelse break :discard .{ .discardFile = null };
            const from = params.from orelse break :discard .{ .discardFile = path };
            // The rows of the diff shown, as the gutter named them.
            const hunks = app.shownHunks();
            if (params.wholeHunk == true) {
                const hunk = lines.hunkOfRow(hunks, from);
                const line = if (hunk) |i| hunks[i].newStart else 0;
                break :discard .{ .discardHunk = .{ .path = path, .line = line } };
            }
            const count = changedLines(a, app, from, params.to orelse from, lines.reachOf(params));
            break :discard .{ .discardLines = .{ .path = path, .lines = count } };
        },
        .ConfirmDiscardAllChangesDialog => .{ .discardAll = .{
            .name = app.repositoryName(app.current.get() orelse ""),
            .files = s.changes.len,
        } },
        // The stash selected: one GitDesk made by its branch, another by its message
        // (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
        .ConfirmDiscardStashDialog => .{ .discardStash = if (app.selectedStash()) |entry|
            if (entry.message) |message| .{ .message = message } else .{ .branch = entry.branch orelse s.branch }
        else
            .{ .branch = s.branch } },
        .ConfirmOverwriteStashDialog => .{ .overwriteStash = s.branch },
        .ConfirmCheckoutCommitDialog => .{ .checkoutCommit = commitName(a, app, params.sha) },
        .ConfirmForcePushDialog => .{ .forcePush = s.branch },
        .ConfirmUndoCommitDialog => .{ .undoCommit = if (s.commits.len != 0) s.commits[0].summary else null },
        .ConfirmRemoveWorktreeDialog => .{ .removeWorktree = params.worktree },
        .ConfirmRemoveSubmoduleDialog => .{ .removeSubmodule = params.submodule },
        // The local branches that track it lose their upstream.
        .ConfirmRemoveRemoteDialog => .{ .removeRemote = .{
            .remote = params.remote,
            .trackedBy = if (forms.remoteOf(s.remotes, params.remote)) |known| known.trackedBy else &.{},
        } },
        .ConfirmCommitFilteredChangesDialog => .{ .commitHidden = .{
            .files = app.includedCount(),
            .branch = s.branch,
        } },
        .ConfirmResetToCommitDialog => .{ .resetToCommit = .{
            .branch = s.branch,
            .commit = commitName(a, app, params.sha),
        } },
        .ConfirmResetToEntryDialog => .{ .resetToEntry = .{
            .branch = if (s.tip == .detached) null else s.branch,
            .commit = entryName(a, app, params.sha),
        } },
        // The one tag named, or all of them.
        .ConfirmDeleteTagDialog => .{ .deleteTag = if (params.tag) |tag|
            must(a.dupe([]const u8, &.{tag}))
        else
            app.tagsOf(params.sha) },
        // The base the rebase dialog under it holds, or the compared branch.
        // A restack's is of the branch of a branch's menu, else of the current one.
        .ConfirmRebaseForcePushDialog => .{ .rebaseForcePush = .{
            .branch = if (params.stashFor == .restack) params.branch orelse s.branch else s.branch,
            .base = switch (params.stashFor) {
                .rebase => if (app.forms.get(.RebaseDialog)) |picked| picked.branch else null,
                .rebaseOntoCompared => app.history.compare_branch.get(),
                .reorder,
                .squash,
                .editMessage,
                .autosquash,
                .restack,
                .pull,
                .pullMerge,
                .revert,
                .cherryPick,
                .stash,
                .checkout,
                => null,
            },
            .rewrite = params.stashFor,
        } },
        .AmendRequiresForcePushDialog => .{ .amendForcePush = s.branch },
        // A Push Branch's names the branch it pushed, which the remote holds.
        .PushRejectedDialog => if (app.branch_pushed.get()) |pushed| .{ .pushRejected = .{
            .branch = pushed.branch,
            .published = true,
        } } else .{ .pushRejected = .{
            .branch = s.branch,
            .published = forms.contains(s.published, s.branch),
        } },
        .ConfirmAbortOperationDialog => .{ .abort = s.operation },
        .RemoveRepositoryDialog => remove: {
            const path = app.current.get() orelse "";
            break :remove .{ .removeRepository = .{ .name = app.repositoryName(path), .path = path } };
        },
        .RemoveMissingRepositoryDialog => .{ .removeMissingRepository = .{
            .name = app.repositoryName(params.repository),
            .path = params.repository,
        } },
        .DeleteBranchDialog => .{ .deleteBranch = params.branch orelse s.branch },
        .SwitchBranchDialog => .{ .switchBranch = s.branch },
        .StashBeforeRebaseDialog => .{ .stashBeforeRebase = .{
            .branch = s.branch,
            .stashFor = params.stashFor,
            .inTheWay = app.in_the_way.get() orelse &.{},
        } },
        .TrustHostDialog => .{ .trustHost = params },
        else => @compileError(@tagName(view) ++ " asks nothing before it acts"),
    };
    return texts.confirmation(a, app.shared.language, asked);
}

/// The model of the confirmation `view`: what it asks, the box of the dialog that removes a
/// repository that moves it to the trash (ADR 0256), and its box "Do not show this message
/// again" where a setting can turn it off
/// (docs/adr/index.md#0119).
pub fn confirm(a: Allocator, comptime view: M.View, params: M.ViewParamsOf(view), app: *const Window) t.ConfirmModel {
    return .{
        .confirmation = confirmation(a, view, params, app),
        .moveToTrash = if (view == .RemoveRepositoryDialog) texts.moveToTrashHere(app.shared.language) else null,
        .dontShowAgain = if (comptime promptOf(view) != null) .{
            .text = plain(app.shared.language, .dont_show_again),
            .checked = app.dont_show_again,
        } else null,
    };
}

/// The question before a commit that takes files over 100 MiB that Git LFS doesn't store: those
/// the error it holds came with, which it lists.
pub fn largeFiles(a: Allocator, held: M.ErrorHeld(.ConfirmCommitLargeFilesDialog), app: *const Window) t.ConfirmModel {
    const files: []const []const u8 = if (held.data) |data| switch (data) {
        .@"Commit.LargeFiles" => |large| large.paths,
        else => &.{},
    } else &.{};
    return .{
        .confirmation = texts.confirmation(a, app.shared.language, .{ .commitLarge = files.len }),
        .files = files,
    };
}

/// The setting of Settings › Prompts that turns the confirmation `view` off; null for a view that
/// is no such confirmation.
pub fn promptOf(view: M.View) ?t.Prompt {
    return switch (view) {
        .RemoveRepositoryDialog => .removingRepositories,
        .ConfirmDiscardChangesDialog => .discardingChanges,
        .ConfirmDiscardStashDialog => .discardingStash,
        .ConfirmCheckoutCommitDialog => .checkingOutCommit,
        .ConfirmForcePushDialog, .ConfirmRebaseForcePushDialog, .AmendRequiresForcePushDialog => .forcePushing,
        .ConfirmUndoCommitDialog => .undoCommit,
        .ConfirmRemoveWorktreeDialog => .removingWorktrees,
        .ConfirmCommitFilteredChangesDialog => .committingHiddenChanges,
        else => null,
    };
}

/// The dialog that deletes the branch of `params`, or the current one.
pub fn deleteBranch(a: Allocator, params: t.MaybeBranch, app: *const Window) t.DeleteBranchModel {
    const s = app.st();
    const branch = params.branch orelse s.branch;
    return .{
        .confirmation = confirmation(a, .DeleteBranchDialog, params, app),
        .remoteBranchExists = s.remote and forms.contains(s.published, branch),
        .deleteRemote = plain(app.shared.language, .delete_remote_branch),
    };
}

/// The review of the branches: those fully merged into the default branch and those stale, each
/// with its box, and the warning while one not fully merged is picked, which makes its button no
/// default one, as a confirmation of a deletion that can't be undone has it (docs/decisions.md).
pub fn branchesReview(a: Allocator, app: *const Window) t.BranchesReviewModel {
    const s = app.st();
    const listed = app.reviewedBranches(a);
    const picks = app.review_picks.get() orelse &.{};
    const rows = must(a.alloc(t.ReviewedBranch, listed.len));
    var picked: usize = 0;
    var unmerged: std.ArrayList([]const u8) = .empty;
    for (rows, listed) |*row, tip| {
        const ticked = forms.contains(picks, tip.branch);
        row.* = .{
            .branch = tip.branch,
            .merged = tip.merged,
            .stale = app.isStale(tip),
            .lastCommit = texts.tipCommitted(a, app.shared.clock(), tip.committed),
            .picked = ticked,
        };
        picked += @intFromBool(ticked);
        if (ticked and !tip.merged) must(unmerged.append(a, tip.branch));
    }
    const in = app.shared.language;
    return .{
        .title = plain(in, .review_branches),
        .message = texts.reviewMessage(a, in, s.defaultBranch),
        .rows = rows,
        .empty = if (rows.len == 0) texts.reviewEmpty(a, in, s.defaultBranch) else null,
        .warning = if (unmerged.items.len != 0) texts.reviewUnmerged(a, in, unmerged.items, s.defaultBranch) else null,
        .primary = texts.deleteBranches(a, in, picked),
        .destructive = unmerged.items.len != 0,
    };
}

/// The dialog that asks where the changes go when the current branch is switched to the one of
/// `params`, the one just created, or the one the history shows, which Branch › Check Out names:
/// of a remote's branch, the local branch that is checked out or made (ADR 0215).
pub fn switchBranch(a: Allocator, params: t.CheckoutParams, app: *const Window) t.SwitchBranchModel {
    const current = app.st().branch;
    const target = app.checkoutOf(params).branch;
    const choices = std.enums.values(t.LeaveOrBring);
    const changes = must(a.alloc(t.LeaveOrBringChoice, choices.len));
    for (changes, choices) |*option, choice| option.* = .{
        .changes = choice,
        .text = texts.leaveOrBring(a, app.shared.language, choice, current, target),
        // Leaving them overwrites the branch's stash, as GitHub Desktop warns (ADR 0247).
        .warning = if (choice == .leave and app.st().branchHasStash())
            plain(app.shared.language, .stash_overwritten)
        else
            null,
    };
    return .{ .confirmation = confirmation(a, .SwitchBranchDialog, params, app), .changes = changes };
}

/// What the dialog `view` with a form says beside its fields.
pub fn formDialog(
    a: Allocator,
    comptime view: M.View,
    params: M.ViewParamsOf(view),
    app: *const Window,
) t.FormDialogModel {
    if (comptime asksForGit(view)) return question(a, view, params, app);
    if (comptime view == .AppSettingsDialog) return settings(a, app);
    if (comptime view == .CustomToolsDialog) return customTools(a, app);
    const s = app.st();
    const in = app.shared.language;
    const title, const primary = texts.formDialog(in, view);
    return switch (view) {
        .CreateBranchDialog => .{ .title = title, .primary = primary, .explanation = texts.newBranchBase(
            a,
            in,
            s.branch,
            if (params.startPoint) |sha| commitName(a, app, sha) else null,
        ) },
        .RenameBranchDialog => renamed: {
            const branch = params.branch orelse s.branch;
            break :renamed .{
                .title = title,
                .primary = texts.renameBranch(a, in, branch),
                .explanation = if (forms.contains(s.published, branch))
                    texts.renameKeepsRemote(a, in, branch)
                else
                    null,
            };
        },
        // The branch by its name, the remotes to pick from, and what the push does to a branch
        // without an upstream (docs/decisions.md).
        .PushBranchDialog => pushed: {
            const branch = params.branch orelse s.branch;
            const names = must(a.alloc([]const u8, s.remotes.len));
            for (names, s.remotes) |*name, remote| name.* = remote.name;
            break :pushed .{
                .title = texts.pushBranch(a, in, branch),
                .primary = primary,
                .remotes = names,
                .explanation = if (forms.contains(s.published, branch)) null else texts.pushTracks(a, in, branch),
            };
        },
        .RenameRemoteDialog => .{
            .title = title,
            .primary = primary,
            .explanation = texts.renameRemote(a, in, params.remote),
        },
        .EditRemoteUrlDialog => .{
            .title = title,
            .primary = primary,
            .explanation = texts.remoteUrlOf(a, in, params.remote),
        },
        .CreateTagDialog => .{
            .title = title,
            .primary = primary,
            .explanation = texts.tagAt(a, in, commitName(a, app, params.sha)),
        },
        // Which commit's message it edits, and what is written again with it.
        .EditCommitMessageDialog => .{
            .title = title,
            .primary = primary,
            .explanation = texts.editMessageOf(a, in, commitName(a, app, params.sha), app.commitIsHead(params.sha)),
        },
        // Set Up, or Edit where the repository is set up already
        // (docs/adr/0300-branches-follow-a-workflow.md).
        .GitFlowSetupDialog => if (s.gitFlow != null) .{
            .title = plain(in, .edit_git_flow),
            .primary = plain(in, .save),
            .explanation = plain(in, .git_flow_kept),
        } else .{ .title = title, .primary = primary, .explanation = plain(in, .git_flow_kept) },
        // The kind's prefix before the name, and the branch it makes from its base.
        .GitFlowStartDialog => start: {
            const worded = texts.startGitFlow(a, in, params.kind);
            const flow = s.gitFlow orelse break :start .{ .title = worded, .primary = worded };
            const prefix = flow.prefixes.of(params.kind);
            const values = app.forms.get(.GitFlowStartDialog) orelse t.NameFields{};
            const typed = forms.sanitizeRef(a, values.name orelse "");
            break :start .{
                .title = worded,
                .primary = worded,
                .namePrefix = prefix,
                .explanation = texts.gitFlowStarts(
                    a,
                    in,
                    if (typed.len == 0) null else must(std.mem.concat(a, u8, &.{ prefix, typed })),
                    flow.baseOf(params.kind),
                ),
            };
        },
        // The branch of the menu, else the one checked out, by its kind and its name after the
        // prefix, and what the finish does with it, as the box says; a release and a hotfix are
        // tagged, and their sheet has the tag's fields.
        .GitFlowFinishDialog => finish: {
            const branch = params.branch orelse s.branch;
            const flow = s.gitFlow orelse break :finish .{ .title = title, .primary = primary };
            const kind = flow.kindOf(branch) orelse break :finish .{ .title = title, .primary = primary };
            const values = app.forms.get(.GitFlowFinishDialog) orelse t.GitFlowFinishFields.initial;
            break :finish .{
                .title = texts.finishGitFlowBranch(a, in, kind, branch[flow.prefixes.of(kind).len..]),
                .primary = texts.finishGitFlow(a, in, kind),
                .message = texts.gitFlowFinishes(
                    a,
                    in,
                    branch,
                    flow.finishesInto(branch),
                    if (kind.released()) flow.development else null,
                    values.deleteBranch orelse true,
                ),
                .finishTags = kind.released(),
            };
        },
        // The commits dropped and the one they were dropped on, each once.
        .SquashDialog => squash: {
            const target = params.dropTarget orelse break :squash .{ .title = title, .primary = primary };
            if (target != .commit) break :squash .{ .title = title, .primary = primary };
            const onto = target.commit.sha;
            const shas = params.shas orelse &.{};
            var count: usize = 1;
            for (shas, 0..) |sha, i| {
                if (core.eql(sha, onto)) continue;
                if (forms.contains(shas[0..i], sha)) continue;
                count += 1;
            }
            const worded = texts.squashCommits(a, in, count);
            break :squash .{ .title = worded, .primary = worded };
        },
        // Why it opened: to give the repository a remote, which the branch is published to once
        // it is saved (docs/adr/index.md#0121).
        // The name and the email are the repository's own while a local config is picked (ADR 0143).
        .RepositorySettingsDialog => settings: {
            var model: t.FormDialogModel = if (s.remote)
                .{ .title = title, .primary = primary }
            else if (publishes(params, app)) .{
                .title = title,
                .primary = plain(in, .save_and_publish),
                .explanation = texts.noRemoteToPublish(a, in, s.branch),
            } else .{ .title = title, .primary = primary, .explanation = plain(in, .no_remote_to_push) };
            const form = comptime M.formOf(view).?;
            const values = app.forms.get(form) orelse uim.FormStore(M).initial(form);
            model.identityEditable = values.gitConfig == .local;
            // The key the repository's own config names, else the global one's.
            const read = app.repository_settings.get() orelse t.RepositorySettings{};
            const named = if (read.signing) |own| own.key else app.shared.globalSigning().key;
            model.signingKeys = keyItems(a, app, values.signingKey, named);
            // The key it connects with over SSH, while origin is reached over SSH (docs/decisions.md).
            if (read.connection) |connection| {
                model.connection = connectionOf(a, app, read, connection);
                model.sshKeys = sshKeyItems(a, app, read, values.sshKey orelse forms.sshKeyChoiceOf(read));
            }
            break :settings model;
        },
        // The year's field applies where the license picked names one (ADR 0193).
        .CreateRepositoryDialog => {
            const form = comptime M.formOf(view).?;
            const values = app.forms.get(form) orelse uim.FormStore(M).initial(form);
            const license: t.License = values.license orelse .none;
            return .{ .title = title, .primary = primary, .licenseNamesYear = license.namesHolder() };
        },
        // Add only opens a repository GitDesk knows already, and its button says so. Where git
        // refused the folder as another user's, the dialog says so under its field, and that
        // trusting it adds it.
        .AddLocalRepositoryDialog => {
            const values = app.forms.get(.AddLocalRepositoryDialog) orelse t.PathFields.initial;
            const known = forms.addsKnown(app.shared.home.get(), app.repositoryList(), values.path);
            return .{
                .title = title,
                .primary = if (known) app.words().open_repository else primary,
                .explanation = if (app.addsUntrusted()) |folder| texts.addsOtherOwners(a, in, folder) else null,
            };
        },
        // The folder the clone makes, named under the Local Path as the fields change.
        .CloneRepositoryDialog => {
            const values = app.forms.get(.CloneRepositoryDialog) orelse t.CloneFields.initial;
            const folder = forms.cloneFolder(a, app.shared.home.get(), values) orelse
                return .{ .title = title, .primary = primary };
            return .{ .title = title, .primary = primary, .clonesInto = texts.clonesInto(a, in, folder) };
        },
        // git checks a branch out in one worktree at a time.
        .AddWorktreeDialog => free: {
            var free: std.ArrayList([]const u8) = .empty;
            for (s.branches) |branch| if (forms.checkedOutIn(s.worktrees, s.branch, branch) == null) {
                must(free.append(a, branch));
            };
            break :free .{ .title = title, .primary = primary, .branches = free.items };
        },
        // The repository open that has an alias edits it; one without creates it
        // (docs/adr/index.md#0172).
        .CreateAliasDialog => worded: {
            const creates: t.FormDialogModel = .{ .title = title, .primary = primary };
            const repository = app.current.get() orelse break :worded creates;
            if (app.aliasOf(repository) == null) break :worded creates;
            break :worded .{ .title = plain(in, .edit_alias), .primary = plain(in, .save) };
        },
        else => .{ .title = title, .primary = primary },
    };
}

/// The settings: their panes, the one shown, which titles the window, and no primary button, as a
/// change applies at once (docs/adr/0260-the-settings-apply-a-change-at-once-in-a-pane-per-region.md).
/// The editor and the terminal list the programs the shell found (ADR 0207), and the diff and the
/// merge tool those the executor of the tools found (docs/decisions.md).
fn settings(a: Allocator, app: *const Window) t.FormDialogModel {
    const pane = app.shared.pane;
    const templates = app.shared.templates();
    const names = must(a.alloc([]const u8, templates.len));
    for (names, templates) |*name, template| name.* = template.name;
    // The groups of the repositories, and the repositories each with its group (ADR 0296).
    const groups = app.shared.repositoryGroups();
    const group_names = must(a.alloc([]const u8, groups.len));
    for (group_names, groups) |*name, group| name.* = group.name;
    const kept = app.repositoryList();
    // The placeholder selected in the Message as it is typed, and its value selected (ADR 0315).
    const placeholders = forms.placeholders(a, settingsValues(app).templateText orelse "");
    const placeholder = if (app.shared.placeholderSelected()) |place|
        (if (place < placeholders.len) place else null)
    else
        null;
    const value = if (placeholder) |place| (if (app.shared.valueSelected()) |selected|
        (if (selected < placeholders[place].values.len) selected else null)
    else
        null) else null;
    const grouped = must(a.alloc(t.GroupedRepository, kept.len));
    for (grouped, kept) |*row, path| row.* = .{
        .path = path,
        .name = app.repositoryName(path),
        .group = app.shared.groupOf(path),
    };
    return .{
        .title = pane.text(app.shared.language),
        .primary = "",
        .panes = std.enums.values(t.SettingsPane),
        .pane = pane,
        .editors = programItems(a, app, .editor),
        .terminals = programItems(a, app, .terminal),
        .diffTools = programItems(a, app, .diffTool),
        .mergeTools = programItems(a, app, .mergeTool),
        .signingKeys = keyItems(a, app, settingsValues(app).signingKey, app.shared.globalSigning().key),
        .templates = names,
        .selectedTemplate = if (app.shared.template) |place| (if (place < templates.len) place else null) else null,
        // The placeholders of the message as it is typed (ADR 0307).
        .templatePlaceholders = placeholders,
        .selectedPlaceholder = placeholder,
        .selectedValue = value,
        .valuesNote = if (placeholder == null) plain(app.shared.language, .values_note) else null,
        .groups = group_names,
        .selectedGroup = if (app.shared.group) |place| (if (place < groups.len) place else null) else null,
        .groupedRepositories = grouped,
    };
}

/// The sheet Custom Tools: the tools the person added, by name, and the one selected; no primary
/// button, as each change applies at once, and Done, the shell's, closes it
/// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
fn customTools(a: Allocator, app: *const Window) t.FormDialogModel {
    const tools = app.shared.customTools();
    const names = must(a.alloc([]const u8, tools.len));
    for (names, tools) |*name, tool| name.* = tool.name;
    const title, const primary = texts.formDialog(app.shared.language, .CustomToolsDialog);
    return .{
        .title = title,
        .primary = primary,
        .customTools = names,
        .selectedCustomTool = app.shared.customToolSelected(),
    };
}

/// Whether `view` is a dialog with a form that asks a question of git's.
fn asksForGit(view: M.View) bool {
    return switch (view) {
        .SignInDialog, .PassphraseDialog, .GitQuestionDialog => true,
        else => false,
    };
}

/// What the dialog `view`, which asks a question of git's, says over its fields: nothing is under
/// the last one, where macOS draws its AutoFill button under a password field
/// (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md, docs/ux/macos-conventions.md). Each
/// opens with the focus in its first empty field.
fn question(a: Allocator, comptime view: M.View, params: M.ViewParamsOf(view), app: *const Window) t.FormDialogModel {
    const in = app.shared.language;
    return switch (view) {
        // A username the URL names is git's already: the field is left out, as GitHub Desktop does.
        .SignInDialog => .{
            .title = texts.signIn(a, in, params.host),
            .primary = plain(in, .sign_in),
            .message = plain(in, .sign_in_token),
            .asksUsername = params.username == null,
            .focusesFirstEmpty = true,
        },
        // The title names no path, as GitHub Desktop's; the message names the key from `~`.
        .PassphraseDialog => .{
            .title = plain(in, .passphrase_title),
            .primary = plain(in, .unlock),
            .message = texts.passphraseMessage(a, in, params.key, app.shared.home.get()),
            .focusesFirstEmpty = true,
        },
        .GitQuestionDialog => .{
            .title = plain(in, .git_asks),
            .primary = plain(in, .answer_ok),
            .message = texts.gitQuestion(a, params.text),
            .focusesFirstEmpty = true,
        },
        else => @compileError(@tagName(view) ++ " asks no question of git's"),
    };
}

/// What the dialog `view` that picks a branch says: the branches to pick
/// from, and what a submit does with the one its form holds, with the commits it brings where the
/// status counted them. Where they say it brings none, the status line says so, and the form keeps
/// the submit off (`forms.quietBringsNothing`).
pub fn branchPick(
    a: Allocator,
    comptime view: M.View,
    params: M.ViewParamsOf(view),
    app: *const Window,
) t.BranchPickModel {
    const s = app.st();
    const in = app.shared.language;
    var others: std.ArrayList([]const u8) = .empty;
    // A cherry-pick lists every branch but the one the history shows: of a branch not checked out,
    // the current one first, if HEAD is on one; of a remote's, every local branch
    // (docs/adr/index.md#0215).
    const other = view == .CherryPickDialog and app.showsOther();
    const shown: ?[]const u8 = if (other) app.shownLocal() else s.branch;
    const current_first = if (shown) |name| !core.eql(name, s.branch) else true;
    if (current_first and forms.contains(s.branches, s.branch)) must(others.append(a, s.branch));
    for (s.branches) |branch| {
        const is_shown = if (shown) |name| core.eql(branch, name) else false;
        if (!is_shown and !core.eql(branch, s.branch)) must(others.append(a, branch));
    }
    const form = comptime M.formOf(view).?;
    const values = app.forms.get(form) orelse uim.FormStore(M).initial(form);
    // A branch to pick from, or none.
    const picked: ?[]const u8 = if (values.branch) |branch|
        (if (forms.contains(others.items, branch)) branch else null)
    else
        null;
    return switch (view) {
        .MergeDialog => merge: {
            const how = values.mergeOrSquash orelse params.mergeOrSquash orelse .merge;
            const strategy: t.MergeStrategy = switch (how) {
                .merge => .merge,
                .squash => .squash,
            };
            const branch = picked orelse break :merge .{
                .title = texts.mergeInto(a, in, s.branch),
                .primary = how.text(in),
                .branches = others.items,
            };
            const counts = forms.countsOf(s.branchCounts, branch);
            const foreseen = foreseenOf(app, strategy, branch, counts);
            break :merge .{
                .title = texts.mergeInto(a, in, s.branch),
                .primary = how.text(in),
                .branches = others.items,
                .status = foreseenText(a, app.shared.language, foreseen, strategy, branch, s.branch) orelse
                    texts.mergeStatus(a, in, how, branch, s.branch, counts),
                .preview = if (foreseen) |f| f.preview else null,
            };
        },
        .RebaseDialog => rebase: {
            const base = picked orelse break :rebase .{
                .title = texts.rebaseTitle(a, in, s.branch),
                .primary = plain(in, .start_rebase),
                .branches = others.items,
            };
            const counts = forms.countsOf(s.branchCounts, base);
            const foreseen = foreseenOf(app, .rebase, base, counts);
            break :rebase .{
                .title = texts.rebaseTitle(a, in, s.branch),
                .primary = plain(in, .start_rebase),
                .branches = others.items,
                .status = foreseenText(a, app.shared.language, foreseen, .rebase, base, s.branch) orelse
                    texts.rebaseStatus(a, in, s.branch, base, counts),
                .preview = if (foreseen) |f| f.preview else null,
            };
        },
        .CherryPickDialog => .{
            .title = plain(in, .cherry_pick_title),
            .primary = plain(in, .cherry_pick_button),
            .branches = others.items,
            .status = if (picked) |branch|
                texts.cherryPickStatus(a, in, commitName(a, app, params.sha), branch)
            else
                null,
        },
        else => @compileError(@tagName(view) ++ " picks no branch"),
    };
}

/// What git foresees of bringing a branch into the current one, and in how many files it would
/// conflict.
pub const Foreseen = struct {
    preview: t.MergePreview,
    files: u32 = 0,
};

/// What git foresees of bringing `branch`, which the dialog of a merge or of a rebase picked, in
/// by `strategy`: that it checks while `Op.PreviewMerge` reads it, then what it read. Nothing
/// where the counts say it brings no commit, which the status words, nor where the dialog picked
/// another since.
fn foreseenOf(app: *const Window, strategy: t.MergeStrategy, branch: []const u8, counts: ?t.AheadBehind) ?Foreseen {
    if (counts) |counted| if (counted.behind == 0) return null;
    const asked = app.merge_preview.get() orelse return null;
    if (!core.eql(asked.branch, branch)) return null;
    const merge = asked.merge orelse return .{ .preview = .loading };
    return previewOf(merge, strategy);
}

/// What `merge`, what a merge of a branch into HEAD would do, foresees of bringing the branch in by
/// `strategy`: nothing where git couldn't say, nor of a rebase onto a branch with no commit in
/// common, which git does.
pub fn previewOf(merge: t.Mergeability, strategy: t.MergeStrategy) ?Foreseen {
    return switch (merge) {
        .clean => .{ .preview = .clean },
        .conflicts => |files| .{ .preview = .conflicts, .files = files },
        .unrelated => if (strategy == .rebase) null else .{ .preview = .unrelated },
        .unknown => null,
    };
}

/// What `foreseen` says of bringing `branch` into `current` by `strategy`, where it says more than
/// the commits brought.
pub fn foreseenText(
    a: Allocator,
    language: t.Language,
    foreseen: ?Foreseen,
    strategy: t.MergeStrategy,
    branch: []const u8,
    current: []const u8,
) ?[]const u8 {
    const said = foreseen orelse return null;
    return texts.foreseen(a, language, strategy, said.preview, said.files, branch, current);
}

/// Whether the repository settings of `params` publish the current branch once a URL is saved: they
/// were opened for that, and the branch is one the remote doesn't have.
fn publishes(params: t.RepositorySettingsParams, app: *const Window) bool {
    const s = app.st();
    return params.publishBranch == true and forms.contains(s.branches, s.branch) and
        !forms.contains(s.published, s.branch);
}

/// The choices of the settings for the program of `kind`: "Default", or "None" of a tool, the
/// programs that were found, and the one the settings name where none of that id was, by the name
/// kept with it, and marked where the list was read; the one the form holds is chosen
/// (docs/adr/index.md#0207, docs/decisions.md).
fn programItems(a: Allocator, app: *const Window, kind: forms.ProgramKind) []const t.ProgramItem {
    const values = app.forms.get(.AppSettingsDialog) orelse uim.FormStore(M).initial(.AppSettingsDialog);
    const held: ?t.ProgramChoice = switch (kind) {
        inline else => |k| @field(values, @tagName(k)),
    };
    // False where the read of the list failed: nothing says a program is gone.
    const read = switch (kind) {
        .editor, .terminal => app.shared.programs.get() != null,
        .diffTool, .mergeTool => app.shared.compare_tools.get() != null,
    };
    const found = forms.listed(app.shared.found(), kind);
    var items: std.ArrayList(t.ProgramItem) = .empty;
    const default_held = if (held) |choice| choice == .default else false;
    const first = switch (kind) {
        .editor, .terminal => plain(app.shared.language, .default_program),
        .diffTool, .mergeTool => plain(app.shared.language, .no_tool),
    };
    must(items.append(a, .{ .choice = .default, .name = first, .chosen = default_held }));
    for (found) |program| must(items.append(a, .{
        .choice = .{ .program = program.id },
        .name = program.name,
        .chosen = chosen(held, program.id),
    }));
    // The tools the person added that have a command of the kind, after those found
    // (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
    const custom = app.shared.customTools();
    for (custom) |tool| if (forms.commandOf(tool, kind) != null) must(items.append(a, .{
        .choice = .{ .program = tool.id },
        .name = tool.name,
        .chosen = chosen(held, tool.id),
    }));
    if (forms.named(app.shared.settings, kind)) |kept| {
        for (found) |program| if (core.eql(program.id, kept.id)) return items.items;
        for (custom) |tool| if (core.eql(tool.id, kept.id) and forms.commandOf(tool, kind) != null) return items.items;
        must(items.append(a, .{
            .choice = .{ .program = kept.id },
            .name = kept.name,
            .mark = if (read) plain(app.shared.language, .program_not_found) else null,
            .chosen = chosen(held, kept.id),
        }));
    }
    return items.items;
}

/// The values of the settings' form.
fn settingsValues(app: *const Window) t.AppSettingsFields {
    return app.forms.get(.AppSettingsDialog) orelse uim.FormStore(M).initial(.AppSettingsDialog);
}

/// The choices of the key that signs: "None", the keys found, each marked with its kind and what
/// tells it from the others, and the key the config names, `named`, where none found is it, by
/// its id, marked "Not found" where the keys were read; the one the form holds, `held`, is chosen
/// (docs/decisions.md).
fn keyItems(a: Allocator, app: *const Window, held: ?t.ProgramChoice, named: ?t.SigningKeyId) []const t.ProgramItem {
    const read = app.shared.signing_keys.get();
    const found = if (read) |keys| keys.keys else &.{};
    var items: std.ArrayList(t.ProgramItem) = .empty;
    const none_held = if (held) |choice| choice == .default else false;
    must(items.append(a, .{ .choice = .default, .name = plain(app.shared.language, .no_tool), .chosen = none_held }));
    for (found) |key| must(items.append(a, .{
        .choice = .{ .program = key.key.id },
        .name = key.name,
        .mark = texts.keyMark(a, app.shared.language, key),
        .chosen = chosen(held, key.key.id),
    }));
    const kept = named orelse return items.items;
    for (found) |key| if (core.eql(key.key.id, kept.id)) return items.items;
    must(items.append(a, .{
        .choice = .{ .program = kept.id },
        .name = texts.keyName(a, app.shared.language, kept),
        .mark = if (read != null) plain(app.shared.language, .program_not_found) else null,
        .chosen = chosen(held, kept.id),
    }));
    return items.items;
}

/// Whether the form holds the program `id`.
fn chosen(held: ?t.ProgramChoice, id: []const u8) bool {
    const choice = held orelse return false;
    return switch (choice) {
        .default => false,
        .program => |program| core.eql(program, id),
    };
}

/// How the repository connects to the host of origin, as the repository settings show it: the key
/// ssh is held to, else what it offers, or the `core.sshCommand` GitDesk didn't write, as it is.
fn connectionOf(a: Allocator, app: *const Window, read: t.RepositorySettings, c: t.SshConnection) t.ConnectionModel {
    if (read.sshCommand) |command| return .{ .host = c.host, .key = command.command };
    const home = app.shared.home.get();
    const files = must(a.alloc([]const u8, c.files.len));
    for (files, c.files) |*shown, file| shown.* = texts.underHome(a, home, file);
    const key = if (c.identitiesOnly and files.len == 1)
        files[0]
    else if (c.agent)
        plain(app.shared.language, .connects_with_agent)
    else if (files.len != 0)
        plain(app.shared.language, .connects_with_files)
    else
        plain(app.shared.language, .connects_with_none);
    return .{ .host = c.host, .key = key, .files = files };
}

/// The choices of the key to connect over SSH with: the `core.sshCommand` GitDesk didn't write
/// where one is in force; ssh's own way, but where that command is of git's global config, which
/// that way would leave in force; the keys found; and the key the repository's config names where
/// none found is it. The one `held` is chosen.
fn sshKeyItems(
    a: Allocator,
    app: *const Window,
    read: t.RepositorySettings,
    held: t.SshKeyChoice,
) []const t.SshKeyItem {
    var items: std.ArrayList(t.SshKeyItem) = .empty;
    if (read.sshCommand) |command| must(items.append(a, .{
        .choice = .command,
        .name = command.command,
        .mark = texts.ssh_command_mark,
        .chosen = held == .command,
    }));
    const global = if (read.sshCommand) |command| !command.local else false;
    if (!global) must(items.append(a, .{
        .choice = .ssh,
        .name = plain(app.shared.language, .ssh_own_way),
        .chosen = held == .ssh,
    }));
    const picked: ?[]const u8 = switch (held) {
        .key => |file| file,
        .ssh, .command => null,
    };
    for (read.sshKeys) |key| must(items.append(a, .{
        .choice = .{ .key = key.file },
        .name = key.name,
        .mark = key.detail,
        .chosen = if (picked) |file| core.eql(file, key.file) else false,
    }));
    const kept = read.sshKey orelse return items.items;
    for (read.sshKeys) |key| if (core.eql(key.file, kept)) return items.items;
    must(items.append(a, .{
        .choice = .{ .key = kept },
        .name = texts.underHome(a, app.shared.home.get(), kept),
        .mark = plain(app.shared.language, .program_not_found),
        .chosen = if (picked) |file| core.eql(file, kept) else false,
    }));
    return items.items;
}

/// The commit `sha` by its name, with its summary if the history or the comparison has it.
fn commitName(a: Allocator, app: *const Window, sha: []const u8) []const u8 {
    const in = app.shared.language;
    return texts.commitName(a, in, sha, if (app.commitOf(sha)) |commit| commit.summary else null);
}

/// The commit `sha` of an entry of the reflog, by its name: its summary as the reflog read it.
fn entryName(a: Allocator, app: *const Window, sha: []const u8) []const u8 {
    const in = app.shared.language;
    const read = app.reflog.get() orelse return texts.commitName(a, in, sha, null);
    for (read.entries) |entry| {
        if (core.eql(entry.commit.sha, sha)) return texts.commitName(a, in, sha, entry.commit.summary);
    }
    return texts.commitName(a, in, sha, null);
}
