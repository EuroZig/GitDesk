//! Each effect the fake git performs, by the function of its area, cut as the executors of
//! src/exec/ are: the saved state, git's config and the platform (`effects_state.zig`), the
//! working tree, the commits and the stash (`effects_changes.zig`), the branches and the tags
//! (`effects_branches.zig`), what integrates one history into another (`effects_integrate.zig`),
//! the remotes (`effects_remote.zig`) and the issues (`effects_issues.zig`). Each runs the way its
//! executor runs it, and HEAD's reflog follows what it moved.

const std = @import("std");
const Allocator = std.mem.Allocator;
const gitdesk_app = @import("gitdesk_app");
const M = gitdesk_app.M;
const eql = gitdesk_app.eql;
const optionalEql = gitdesk_app.optionalEql;
const world_file = @import("world.zig");
const World = world_file.World;
const Error = World.Error;
const repo_file = @import("repository.zig");
const Repo = repo_file.Repo;
const tipOf = repo_file.tipOf;
const state = @import("effects_state.zig");
const changes = @import("effects_changes.zig");
const branches = @import("effects_branches.zig");
const integrate = @import("effects_integrate.zig");
const remote = @import("effects_remote.zig");
const issues = @import("effects_issues.zig");

pub fn run(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
) Error!M.ResultOf(effect) {
    const path = if (subject) |s| s.repository else null;
    const before = if (path) |p| if (world.find(p)) |r| headOf(r) else null else null;
    const ran = perform(world, a, effect, request, subject);
    if (path) |p| if (world.find(p)) |r| try headMoved(world, r, before, @tagName(effect));
    return ran;
}

/// Where HEAD names, and how many entries its reflog had then.
const Head = struct { branch: []const u8, tip: ?[]const u8, entries: usize };

fn headOf(repo: *const Repo) Head {
    return .{ .branch = repo.branch, .tip = tipOf(repo), .entries = repo.reflog.items.len };
}

/// HEAD of `repo` was at `before`: where the command `by` moved it, the reflog gains an entry, as
/// git's does. A command that ran another, which wrote the entry, adds none of its own.
fn headMoved(world: *World, repo: *Repo, before: ?Head, by: []const u8) !void {
    const now = tipOf(repo) orelse return;
    if (before) |was| {
        if (eql(was.branch, repo.branch) and optionalEql(was.tip, now)) return;
        if (repo.reflog.items.len > was.entries) return;
    }
    const name = by[(std.mem.findScalar(u8, by, '.') orelse 0) + 1 ..];
    try repo.reflog.append(world.w(), .{ .sha = now, .subject = name });
}

fn perform(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
) Error!M.ResultOf(effect) {
    return switch (effect) {
        .@"State.Read",
        .@"State.Welcomed",
        .@"State.Open",
        .@"State.Relocate",
        .@"State.Forget",
        .@"State.RepositoryGroups",
        .@"State.TagsToPush",
        .@"State.PinnedBranches",
        .@"State.Windows",
        .@"State.Rename",
        .@"State.ShowDiffs",
        .@"State.HistoryOptions",
        .@"State.Settings",
        .@"State.PromptOff",
        .@"Git.Version",
        .@"Git.Identity",
        .@"Git.SetGlobalConfig",
        .@"Git.SigningKeys",
        .@"Git.Trust",
        .@"Git.Status",
        .@"Git.TopLevel",
        .@"Git.Locate",
        .@"CommandLineTool.Install",
        .@"Git.Init",
        .@"Git.RepositorySettings",
        .@"Git.SetLocalConfig",
        .@"Git.SetLocalSigning",
        .@"Git.SetSshKey",
        .@"Git.WorktreeAdd",
        .@"Git.WorktreeRemove",
        .@"Git.WorktreeMove",
        .@"Git.SubmoduleUpdate",
        .@"Git.SubmoduleAdd",
        .@"Git.SubmoduleRemove",
        .@"Folder.Trash",
        .@"External.SaveAs",
        .@"External.PickFile",
        .@"External.PickFolder",
        .@"Clipboard.Copy",
        .@"External.Programs",
        .@"External.Open",
        .@"Git.CompareTools",
        .@"Git.DiffTool",
        .@"Git.MergeTool",
        .@"Git.Answer",
        .@"Git.GiveUp",
        => state.perform(world, a, effect, request, subject),
        .@"Git.Diff",
        .@"Git.Log",
        .@"Git.Reflog",
        .@"Git.Files",
        .@"Git.FileContent",
        .@"Git.Blame",
        .@"Git.Authors",
        .@"Git.AuthorWeeks",
        .@"File.Write",
        .@"File.AppendLines",
        .@"Git.LfsTrack",
        .@"Git.LargeFiles",
        .@"Git.ResetIndex",
        .@"Git.Apply",
        .@"Git.Add",
        .@"Git.Commit",
        .@"Git.ResetHard",
        .@"Git.Clean",
        .@"Git.RestoreFiles",
        .@"Git.ResetSoft",
        .@"Git.UndoFirstCommit",
        .@"Git.StashPush",
        .@"Git.StashFiles",
        .@"Git.StashRestoreFile",
        .@"Git.StashDrop",
        .@"Git.StashEntryFiles",
        .@"Git.Archive",
        .@"Git.FormatPatch",
        .@"Log.Write",
        .@"Git.ChangesPatch",
        .@"Git.ApplyPatch",
        => changes.perform(world, a, effect, request, subject),
        .@"Git.Refs",
        .@"Git.Compare",
        .@"Git.MergeTree",
        .@"Git.Branch",
        .@"Git.Switch",
        .@"Git.BranchRename",
        .@"Git.BranchDelete",
        .@"Git.CheckoutDetached",
        .@"Git.Tag",
        .@"Git.TagDelete",
        .@"Git.SetParent",
        .@"Git.SetUpGitFlow",
        .@"Git.FinishGitFlowBranch",
        .@"Git.Restack",
        => branches.perform(world, a, effect, request, subject),
        .@"Git.Merge",
        .@"Git.Rebase",
        .@"Git.CherryPick",
        .@"Git.Revert",
        .@"Git.ResolveFile",
        .@"Git.Continue",
        .@"Git.Skip",
        .@"Git.Abort",
        .@"Git.ResetMixed",
        .@"Git.ResetKeep",
        .@"Git.Reorder",
        .@"Git.Squash",
        .@"Git.Autosquash",
        .@"Git.Reword",
        .@"Git.StashPop",
        => integrate.perform(world, a, effect, request, subject),
        .@"Git.Clone",
        .@"Git.SetRemote",
        .@"Git.RenameRemote",
        .@"Git.RemoveRemote",
        .@"Git.Fetch",
        .@"Git.Pull",
        .@"Git.Push",
        => remote.perform(world, a, effect, request, subject),
        .@"Git.Issues",
        .@"Git.IssueCommits",
        .@"Git.NamingCommits",
        .@"Git.CreateIssue",
        .@"Git.EditIssue",
        .@"Git.EditMilestone",
        .@"Git.EditWorkflowStates",
        .@"Git.EditMirrors",
        .@"Git.SyncIssues",
        => issues.perform(world, a, effect, request, subject),
    };
}
