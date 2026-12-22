//! The words of the dialogs with a form and of the dialogs that pick a branch: their titles and
//! buttons, and what they say a submit does. Their words in each language are in
//! `src/words/en/form_dialogs.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../../app.zig");
const M = core.M;
const t = core.t;
const must = uim.must;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const count = words.count;
const Language = t.Language;
const listed = @import("words.zig").listed;
const compareMerge = @import("history.zig").compareMerge;

/// The title and the primary button of a dialog with a form, where they
/// have no values in them.
pub fn formDialog(language: Language, comptime view: M.View) struct { []const u8, []const u8 } {
    const title: words.PlainId, const button: words.PlainId = switch (view) {
        .CreateRepositoryDialog => .{ .create_new_repository, .create_repository },
        .AddLocalRepositoryDialog => .{ .add_local_repository, .add_repository },
        .CloneRepositoryDialog => .{ .clone_a_repository, .clone },
        .RepositorySettingsDialog => return .{ plain(language, .repository_settings), M.texts.of(language).save },
        .CreateAliasDialog => .{ .create_alias, .create_alias },
        .AddWorktreeDialog => .{ .add_worktree, .create_worktree },
        .RenameWorktreeDialog => .{ .rename_worktree, .rename },
        .CreateBranchDialog => .{ .create_a_branch, .create_branch },
        .RenameBranchDialog => .{ .rename_branch, .rename },
        .AddRemoteDialog => .{ .add_remote, .add_remote },
        .AddSubmoduleDialog => .{ .add_submodule, .add_submodule },
        .RenameRemoteDialog => .{ .rename_remote, .rename },
        .PushBranchDialog => .{ .push_branch, .push_button },
        .EditRemoteUrlDialog => return .{ plain(language, .edit_remote_url), M.texts.of(language).save },
        .CreateTagDialog => .{ .create_a_tag, .create_tag },
        .SquashDialog => .{ .squash_commits, .squash_commits },
        .EditCommitMessageDialog => .{ .edit_commit_message, .save_message },
        .GitFlowSetupDialog => .{ .set_up_git_flow, .set_up },
        .GitFlowStartDialog => .{ .start, .start },
        .GitFlowFinishDialog => .{ .finish, .finish },
        // Each change applies at once: no button saves.
        .CustomToolsDialog => return .{ M.texts.of(language).custom_tools, "" },
        else => @compileError(@tagName(view) ++ " is no dialog with a form"),
    };
    return .{ plain(language, title), plain(language, button) };
}

/// The title of Push Branch, which names the branch, as Tower's item does: "Push Branch main".
pub fn pushBranch(a: Allocator, language: Language, branch: []const u8) []const u8 {
    return say(a, language, .push_named_branch, .{ .branch = branch });
}

/// The item of a menu that opens Push Branch for `branch`: "Push Branch main…"; "Push Branch…" for
/// none.
pub fn pushBranchItem(a: Allocator, language: Language, branch: ?[]const u8) []const u8 {
    const named = branch orelse return M.texts.of(language).push_branch_ellipsis;
    return say(a, language, .push_branch_item, .{ .branch = named });
}

/// What Push Branch does to a branch without an upstream: it tracks the branch it is pushed to.
pub fn pushTracks(a: Allocator, language: Language, branch: []const u8) []const u8 {
    return say(a, language, .push_tracks, .{ .branch = branch });
}

/// Which commit's message the dialog edits, by its name, and what saving it writes again: the
/// last commit alone, or that commit and those after it.
pub fn editMessageOf(a: Allocator, language: Language, commit: []const u8, head: bool) []const u8 {
    if (head) return say(a, language, .edit_last_message, .{ .commit = commit });
    return say(a, language, .edit_earlier_message, .{ .commit = commit });
}

/// The title and the primary button of the dialog that squashes `commits` commits, the one they are
/// squashed into among them, as GitHub Desktop words its: "Squash 3 Commits".
pub fn squashCommits(a: Allocator, language: Language, commits: usize) []const u8 {
    return say(a, language, .squash_count_commits, .{ .count = count(commits) });
}

/// The primary button of the dialog that renames `branch`.
pub fn renameBranch(a: Allocator, language: Language, branch: []const u8) []const u8 {
    return say(a, language, .rename_named_branch, .{ .branch = branch });
}

/// Where a new branch starts: at `commit`, by its name, or at the current branch, which it is
/// stacked on (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
pub fn newBranchBase(a: Allocator, language: Language, branch: []const u8, commit: ?[]const u8) []const u8 {
    if (commit) |name| return say(a, language, .new_branch_at_commit, .{ .commit = name });
    return say(a, language, .new_branch_on_current, .{ .branch = branch });
}

// ---- git-flow (docs/adr/0300-branches-follow-a-workflow.md) ----

/// A kind of git-flow's branches, in title case: "Feature".
fn gitFlowKind(language: Language, kind: t.GitFlowKind) []const u8 {
    return switch (kind) {
        .feature => plain(language, .git_flow_feature),
        .bugfix => plain(language, .git_flow_bugfix),
        .release => plain(language, .git_flow_release),
        .hotfix => plain(language, .git_flow_hotfix),
    };
}

/// The title and the primary button of a Start of `kind`: "Start Feature".
pub fn startGitFlow(a: Allocator, language: Language, kind: t.GitFlowKind) []const u8 {
    return say(a, language, .start_git_flow, .{ .kind = gitFlowKind(language, kind) });
}

/// Where a branch git-flow starts is made, `branch` while the sheet names it, and what follows.
pub fn gitFlowStarts(a: Allocator, language: Language, branch: ?[]const u8, base: []const u8) []const u8 {
    const named = branch orelse return say(a, language, .git_flow_branch_starts, .{ .base = base });
    return say(a, language, .git_flow_starts, .{ .branch = named, .base = base });
}

/// The primary button of a Finish of `kind`: "Finish Feature".
pub fn finishGitFlow(a: Allocator, language: Language, kind: t.GitFlowKind) []const u8 {
    return say(a, language, .finish_git_flow, .{ .kind = gitFlowKind(language, kind) });
}

/// The title of a Finish of the branch of `kind` named `name` after its prefix: "Finish Feature
/// “login”", as Tower names it.
pub fn finishGitFlowBranch(a: Allocator, language: Language, kind: t.GitFlowKind, name: []const u8) []const u8 {
    return say(a, language, .finish_git_flow_branch, .{ .kind = gitFlowKind(language, kind), .name = name });
}

/// The item of a menu that opens that Finish: "Finish Feature “login”…".
pub fn finishGitFlowItem(a: Allocator, language: Language, kind: t.GitFlowKind, name: []const u8) []const u8 {
    return say(a, language, .finish_git_flow_item, .{ .kind = gitFlowKind(language, kind), .name = name });
}

/// What a Finish does: `branch` merged into `base`; for a release and a hotfix, `base` tagged and
/// the tag merged into `tagInto`; and the branch deleted where `deletes` says so.
pub fn gitFlowFinishes(
    a: Allocator,
    language: Language,
    branch: []const u8,
    base: []const u8,
    tagInto: ?[]const u8,
    deletes: bool,
) []const u8 {
    const into = tagInto orelse {
        if (deletes) return say(a, language, .git_flow_merges_and_deletes, .{ .branch = branch, .base = base });
        return say(a, language, .git_flow_merges, .{ .branch = branch, .base = base });
    };
    const values = .{ .branch = branch, .base = base, .into = into };
    if (deletes) return say(a, language, .git_flow_merges_tags_and_deletes, values);
    return say(a, language, .git_flow_merges_and_tags, values);
}

/// That renaming the published `branch` leaves the branch of the remote as it is.
pub fn renameKeepsRemote(a: Allocator, language: Language, branch: []const u8) []const u8 {
    return say(a, language, .rename_keeps_remote, .{ .branch = branch });
}

/// What renaming the remote `remote` renames with it.
pub fn renameRemote(a: Allocator, language: Language, remote: []const u8) []const u8 {
    return say(a, language, .rename_remote_follows, .{ .remote = remote });
}

/// Which remote's URL the dialog edits, and what uses it.
pub fn remoteUrlOf(a: Allocator, language: Language, remote: []const u8) []const u8 {
    return say(a, language, .remote_url_of, .{ .remote = remote });
}

/// Which commit a new tag is added to, by its name.
pub fn tagAt(a: Allocator, language: Language, commit: []const u8) []const u8 {
    return say(a, language, .tag_at, .{ .commit = commit });
}

/// Why the repository settings opened from the remote's button or Push, where the repository has
/// no remote: `branch` is published once its URL is saved.
pub fn noRemoteToPublish(a: Allocator, language: Language, branch: []const u8) []const u8 {
    return say(a, language, .no_remote_to_publish, .{ .branch = branch });
}

/// The mark of the choice that keeps a `core.sshCommand` GitDesk didn't write: the key of git's
/// config, which no language translates.
pub const ssh_command_mark = "core.sshCommand";

/// `path` as the settings and git's questions show it: with `~` for the home `home` it is in.
pub fn underHome(a: Allocator, home: ?[]const u8, path: []const u8) []const u8 {
    const folder = std.mem.trimEnd(u8, home orelse return path, "/");
    if (folder.len == 0 or !std.mem.startsWith(u8, path, folder)) return path;
    const rest = path[folder.len..];
    if (rest.len == 0) return "~";
    if (rest[0] != '/') return path;
    return must(std.mem.concat(a, u8, &.{ "~", rest }));
}

test underHome {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("~/.ssh/id", underHome(a, "/Users/ada", "/Users/ada/.ssh/id"));
    try std.testing.expectEqualStrings("~/.ssh/id", underHome(a, "/Users/ada/", "/Users/ada/.ssh/id"));
    try std.testing.expectEqualStrings("/Users/adam/id", underHome(a, "/Users/ada", "/Users/adam/id"));
    try std.testing.expectEqualStrings("/keys/id", underHome(a, null, "/keys/id"));
}

/// What the clone dialog says under its Local Path: the folder the clone makes, `folder`.
pub fn clonesInto(a: Allocator, language: Language, folder: []const u8) []const u8 {
    return say(a, language, .clones_into, .{ .folder = folder });
}

/// The title of a dialog that picks a branch for `current`.
pub fn mergeInto(a: Allocator, language: Language, current: []const u8) []const u8 {
    return say(a, language, .merge_into, .{ .branch = current });
}

pub fn rebaseTitle(a: Allocator, language: Language, current: []const u8) []const u8 {
    return say(a, language, .rebase_branch, .{ .branch = current });
}

/// What a merge of `picked` into `current` does, as `how` says, with the commits `counts` says
/// `picked` brings, as GitHub Desktop's `MergeChooseBranchDialog` counts them; without counts, what
/// it does alone.
pub fn mergeStatus(
    a: Allocator,
    language: Language,
    how: t.MergeOrSquash,
    picked: []const u8,
    current: []const u8,
    counts: ?t.AheadBehind,
) []const u8 {
    const counted = counts orelse return switch (how) {
        .merge => say(a, language, .will_merge, .{ .picked = picked, .current = current }),
        .squash => say(a, language, .will_squash, .{ .picked = picked, .current = current }),
    };
    if (counted.behind == 0) return upToDate(a, language, current, picked);
    return compareMerge(a, language, switch (how) {
        .merge => .merge,
        .squash => .squash,
    }, counted.behind, counted.ahead, picked, current);
}

/// What a rebase of `current` onto `base` does, with the commits `counts` says each has, as GitHub
/// Desktop's `RebaseChooseBranchDialog` words it; without counts, what it does alone.
pub fn rebaseStatus(
    a: Allocator,
    language: Language,
    current: []const u8,
    base: []const u8,
    counts: ?t.AheadBehind,
) []const u8 {
    const counted = counts orelse return say(a, language, .will_rebase, .{ .current = current, .base = base });
    if (counted.behind == 0) return upToDate(a, language, current, base);
    if (counted.ahead == 0) return say(a, language, .will_fast_forward, .{
        .current = current,
        .count = count(counted.behind),
        .base = base,
    });
    return say(a, language, .will_rebase_commits, .{ .current = current, .count = count(counted.ahead), .base = base });
}

/// `current` has every commit of `other`: "main is already up to date with feature".
pub fn upToDate(a: Allocator, language: Language, current: []const u8, other: []const u8) []const u8 {
    return say(a, language, .up_to_date_with, .{ .current = current, .other = other });
}

/// What picking `commit`, by its name, onto `branch` does.
pub fn cherryPickStatus(a: Allocator, language: Language, commit: []const u8, branch: []const u8) []const u8 {
    return say(a, language, .will_apply, .{ .commit = commit, .branch = branch });
}

// ---- the review of the branches ----

/// What the review lists, and what deleting does: the branches fully merged into `default`, and
/// those without a commit for six months; a branch is deleted here, and its branch on a remote
/// stays.
pub fn reviewMessage(a: Allocator, language: Language, default: []const u8) []const u8 {
    return say(a, language, .review_message, .{ .default = default });
}

/// What the review says where it lists no branch.
pub fn reviewEmpty(a: Allocator, language: Language, default: []const u8) []const u8 {
    return say(a, language, .review_empty, .{ .default = default });
}

/// The primary button of the review, with `picked` branches picked: "Delete 2 Branches".
pub fn deleteBranches(a: Allocator, language: Language, picked: usize) []const u8 {
    if (picked == 0) return plain(language, .delete_no_branches);
    return say(a, language, .delete_branches, .{ .count = count(picked) });
}

/// The warning under the review's list while branches not fully merged into `default`,
/// `unmerged`, are picked: deleting them loses what `default` lacks of them, as GitDesk's
/// confirmation of a branch's deletion says it can't be undone.
pub fn reviewUnmerged(a: Allocator, language: Language, unmerged: []const []const u8, default: []const u8) []const u8 {
    return say(a, language, .review_unmerged, .{
        .count = count(unmerged.len),
        .branches = listed(a, language, unmerged),
        .default = default,
    });
}
