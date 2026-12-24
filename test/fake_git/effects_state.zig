//! The effects of the saved state, of git's config and of the platform the fake git performs:
//! what the state keeps, git's identity and signing, the status of a repository and the folder it
//! is in, a repository's own config, its worktrees and its submodules, and the panels, the tools
//! and the programs of the platform.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const gitdesk_app = @import("gitdesk_app");
const M = gitdesk_app.M;
const t = gitdesk_app.t;
const eql = gitdesk_app.eql;
const World = @import("repository.zig").World;
const causes = @import("causes.zig");
const Error = World.Error;
const repo_file = @import("repository.zig");
const Repo = repo_file.Repo;
const conflictAt = repo_file.conflictAt;
const mainOf = repo_file.mainOf;
const changed = repo_file.changed;
const tipOf = repo_file.tipOf;
const refIn = repo_file.refIn;
const linkNamed = repo_file.linkNamed;
const has = repo_file.has;
const remove = repo_file.remove;
const commands = @import("commands.zig");
const gonePinned = commands.gonePinned;
const trash = commands.trash;
const integrate = @import("effects_integrate.zig");

pub fn perform(
    world: *World,
    a: Allocator,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    subject: ?M.Subject,
) Error!M.ResultOf(effect) {
    switch (effect) {
        // ---- the saved state and git's global config ----
        .@"State.Read" => return .{
            .welcomeCompleted = world.welcome_completed,
            .repositories = try a.dupe([]const u8, world.known.items),
            .windows = try a.dupe([]const u8, world.windows.items),
            .issuesLayouts = try a.dupe(t.WindowIssuesLayout, world.issues_layouts.items),
            .aliases = try a.dupe(t.RepositoryAlias, world.aliases.items),
            .remoteUrls = try a.dupe(t.RepositoryUrl, world.remote_urls.items),
            .diff = world.diff,
            .history = world.history_options,
            .worktrees = try a.dupe(t.RepositoryWorktree, world.open_worktrees.items),
            .settings = world.settings,
            .tagsToPush = try a.dupe(t.RepositoryTags, world.tags_to_push.items),
            .pinnedBranches = try a.dupe(t.RepositoryBranches, world.pinned_branches.items),
            .repositoryGroups = world.repository_groups,
        },
        .@"State.Welcomed" => world.welcome_completed = true,
        .@"Git.Version" => return causes.version(world),
        .@"State.Open" => {
            const repo = world.find(request.repository) orelse
                return world.fail("{s} is not a repository", .{request.repository});
            if (!has(world.known.items, repo.path)) try world.known.append(world.w(), repo.path);
            commands.forgetOpenWorktree(world, repo.path);
            if (request.worktree) |worktree| try world.open_worktrees.append(world.w(), .{
                .repository = repo.path,
                .worktree = try world.keep(worktree),
            });
            try keepUrl(world, repo.path, request.url);
        },
        // The repository whose folder is gone is at the folder located, with what the state keeps of
        // it, and none of its worktrees open. A folder the state knows already keeps what it has,
        // with none of its worktrees open either, and the repository located is forgotten.
        .@"State.Relocate" => {
            const repo = world.find(request.to) orelse return world.fail("{s} is not a repository", .{request.to});
            if (eql(request.repository, repo.path)) {
                // It stays where it is.
            } else if (has(world.known.items, repo.path)) {
                try forget(world, request.repository);
                commands.forgetOpenWorktree(world, repo.path);
            } else {
                commands.forgetOpenWorktree(world, request.repository);
                for (world.known.items) |*path| if (eql(path.*, request.repository)) {
                    path.* = repo.path;
                };
                for (world.aliases.items) |*alias| if (eql(alias.repository, request.repository)) {
                    alias.repository = repo.path;
                };
                for (world.tags_to_push.items) |*held| if (eql(held.repository, request.repository)) {
                    held.repository = repo.path;
                };
                for (world.pinned_branches.items) |*held| if (eql(held.repository, request.repository)) {
                    held.repository = repo.path;
                };
                const groups = try world.w().dupe(t.RepositoryGroup, world.repository_groups);
                for (groups) |*group| {
                    const paths = try world.w().dupe([]const u8, group.repositories);
                    for (paths) |*path| if (eql(path.*, request.repository)) {
                        path.* = repo.path;
                    };
                    group.repositories = paths;
                }
                world.repository_groups = groups;
                try keepUrl(world, request.repository, null);
            }
            try keepUrl(world, repo.path, request.url);
        },
        .@"State.Forget" => try forget(world, request.repository),
        // Every group of the repositories (ADR 0296).
        .@"State.RepositoryGroups" => world.repository_groups = uim.typed.clone(world.w(), request.groups),
        // The tags of a repository that wait for its next push: none of it is kept without one.
        .@"State.TagsToPush" => try saveTagsToPush(world, request),
        // The branches of a repository pinned: none of it is kept without one.
        .@"State.PinnedBranches" => try savePinnedBranches(world, request),
        // What a quit saves: the repositories open in windows (ADR 0235), and how their Issues
        // are laid out.
        .@"State.Windows" => {
            world.windows.clearRetainingCapacity();
            for (request.windows) |path| try world.windows.append(world.w(), try world.keep(path));
            world.issues_layouts.clearRetainingCapacity();
            for (request.issuesLayouts) |kept| try world.issues_layouts.append(world.w(), .{
                .repository = try world.keep(kept.repository),
                .layout = kept.layout,
                .detailHidden = kept.detailHidden,
                .order = kept.order,
                .boardOrder = kept.boardOrder,
            });
        },
        // Without an alias, the state holds none of the repository.
        .@"State.Rename" => {
            for (world.aliases.items, 0..) |known, i| if (eql(known.repository, request.repository)) {
                _ = world.aliases.orderedRemove(i);
                break;
            };
            const alias = request.alias orelse return;
            try world.aliases.append(world.w(), .{
                .repository = try world.keep(request.repository),
                .alias = try world.keep(alias),
            });
        },
        .@"State.ShowDiffs" => world.diff = request,
        .@"State.HistoryOptions" => world.history_options = request,
        .@"State.Settings" => world.settings = uim.typed.clone(world.w(), request),
        .@"State.PromptOff" => switch (request.prompt) {
            inline else => |prompt| @field(world.settings.prompts, @tagName(prompt)) = false,
        },
        .@"Git.Identity" => return .{
            .identity = world.identity,
            .defaultBranch = world.default_branch,
            .signing = world.signing,
        },
        .@"Git.SetGlobalConfig" => {
            var identity: t.Identity = world.identity orelse .{ .name = "", .email = "" };
            const signing = &world.signing;
            switch (request.key) {
                .userName => identity.name = try world.keep(request.value),
                .userEmail => identity.email = try world.keep(request.value),
                .initDefaultBranch => world.default_branch = try world.keep(request.value),
                .commitGpgSign => signing.commits = eql(request.value, "true"),
                .tagGpgSign => signing.tags = eql(request.value, "true"),
                // An id without a kind is GPG's, as git takes it without `gpg.format`.
                .userSigningKey => signing.key = if (request.value.len == 0) null else .{
                    .id = try world.keep(request.value),
                },
                .gpgFormat => if (signing.key) |*key| {
                    key.format = std.meta.stringToEnum(t.SigningFormat, request.value) orelse .openpgp;
                },
                .gpgSshAllowedSignersFile => signing.allowedSigners =
                    if (request.value.len == 0) null else try world.keep(request.value),
            }
            if (request.key == .userName or request.key == .userEmail) world.identity = identity;
        },
        .@"Git.SigningKeys" => return world.signing_keys,
        // No folder of the world is another user's, but where the simulator fails a read with
        // `Repository.OtherOwner` (`GitDeskWorld.fail`): git's config trusting one changes nothing
        // the world reads.
        .@"Git.Trust" => {},

        // ---- the status of a repository, and the folder it is in ----
        .@"Git.Status" => {
            // A folder the world has no repository at is gone: git can't be started in it, which the
            // executor finds as `Repository.Missing` (test/exec_test.zig, "a repository whose folder
            // is gone, or holds no repository, is Repository.Missing").
            // Its folders have no links on the way to them, so git's names of the worktrees are the
            // list's, and `request.repository` names none otherwise.
            const repo = world.find(request.worktree) orelse return world.failAs(
                .@"Repository.Missing",
                "git could not be started in {s}: it doesn't exist",
                .{request.worktree},
            );
            var read = try world.status(a, repo);
            // As many commits of HEAD's history as the read asks for, the first page at least, in
            // the order it asks for.
            if (request.commits > t.page_size or request.order != .date)
                read.commits = try world.headCommits(a, repo, @max(t.page_size, request.commits), request.order);
            read.order = request.order;
            // Of the tags asked about, those the repository lacks are gone (ADR 0253).
            var gone: std.ArrayList([]const u8) = .empty;
            for (request.tags) |tag| if (refIn(repo.git.tags.items, tag) == null) try gone.append(a, tag);
            read.goneTags = gone.items;
            // And of the branches pinned, those it lacks (ADR 0293).
            read.gonePinned = try gonePinned(a, read.branches, request.pinned);
            // The branches whose tips the read names with HEAD are not counted again: they have the
            // counts it names, as the executor answers them.
            if (request.counted.head) |head| if (read.commits.len != 0 and eql(read.commits[0].sha, head)) {
                const counts = try a.dupe(t.BranchCount, read.branchCounts);
                for (counts) |*branch| for (request.counted.tips) |known| {
                    if (eql(known.tip, branch.tip) and !eql(branch.tip, head)) branch.counts = known.counts;
                };
                read.branchCounts = counts;
            };
            return read;
        },
        .@"Git.TopLevel" => {
            if (request.path.len == 0) return world.fail("no folder is named", .{});
            // A folder the world holds no repository at is none git finds: one that is not there,
            // or one a clone, a new repository or a worktree left, empty or half filled.
            const not_repository = "fatal: not a git repository (or any of the parent directories): .git";
            const repo = world.find(request.path) orelse return world.fail(not_repository, .{});
            if (repo.away) |away| return switch (away) {
                .gone => world.fail("git could not be started in {s}: it doesn't exist", .{request.path}),
                .not_repository => world.fail(not_repository, .{}),
            };
            return .{ .path = repo.path };
        },
        // A folder in no repository of the world, or in one that is away, is found in none, as
        // the executor finds it (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
        .@"Git.Locate" => {
            const repo = world.holding(request.path) orelse return .{};
            if (repo.away != null) return .{};
            var found: t.Located = .{ .top = repo.path, .main = if (repo.main) |main| main.path else null };
            // The world's paths are as git names them: a file's is the rest of its path, where it
            // is no folder of HEAD's files.
            if (request.look == .file and request.path.len > repo.path.len) {
                const rest = request.path[repo.path.len + 1 ..];
                if (!holdsFolder(world, repo, rest)) found.file = rest;
            }
            const ref = request.ref orelse return found;
            switch (request.look) {
                .folder, .file => {},
                .branch => found.branch = refIn(repo.git.branches.items, ref) != null,
                .commit => {
                    const sha = world.revisionIn(repo, ref) orelse return found;
                    found.sha = sha;
                    found.inHead = if (tipOf(repo)) |head| try world.isAncestor(a, sha, head) else false;
                    if (!found.inHead) {
                        var holders: std.ArrayList([]const u8) = .empty;
                        for (repo.git.branches.items) |branch| {
                            if (try world.isAncestor(a, sha, branch.sha)) try holders.append(a, branch.name);
                        }
                        found.holders = holders.items;
                    }
                },
            }
            return found;
        },
        // The world holds no file where the link goes: the link is made. A file of another's there
        // is the executor's, which test/exec_test.zig tries.
        .@"CommandLineTool.Install" => return .{ .installed = true },

        // ---- a repository, its own config, its worktrees and its submodules ----
        .@"Git.Init" => return .{ .path = (try world.addNew(request.path, null)).path },
        .@"Git.RepositorySettings" => {
            const repo = try world.subjectRepo(subject);
            return .{
                .remoteUrl = if (linkNamed(repo.git, "origin")) |link| link.url else null,
                .ignored = repo.ignored,
                // The worktrees of a repository share its config.
                .identity = mainOf(repo).local_identity,
                .signing = mainOf(repo).local_signing,
                .sshKey = mainOf(repo).ssh_key,
            };
        },
        .@"Git.SetLocalConfig" => {
            const repo = mainOf(try world.subjectRepo(subject));
            repo.local_identity = if (request.identity) |who| .{
                .name = try world.keep(who.name),
                .email = try world.keep(who.email),
            } else null;
        },
        .@"Git.SetLocalSigning" => {
            const repo = mainOf(try world.subjectRepo(subject));
            repo.local_signing = if (request.signing) |signing| .{
                .commits = signing.commits,
                .tags = signing.tags,
                .key = if (signing.key) |key| .{ .format = key.format, .id = try world.keep(key.id) } else null,
                .allowedSigners = if (signing.allowedSigners) |path| try world.keep(path) else null,
            } else null;
        },
        // The worktrees of a repository share its config.
        .@"Git.SetSshKey" => {
            const repo = mainOf(try world.subjectRepo(subject));
            repo.ssh_key = if (request.key) |file| try world.keep(file) else null;
        },
        // A worktree is added from any worktree of the repository, with a branch no worktree has
        // checked out.
        .@"Git.WorktreeAdd" => {
            const main = mainOf(try world.subjectRepo(subject));
            if (has(main.worktrees.items, request.path) or world.find(request.path) != null or
                world.leftAt(request.path) == .half)
                return world.fail("fatal: '{s}' already exists", .{request.path});
            world.forgetLeftover(request.path);
            const branch = try commands.branchFor(world, main, request.branch) orelse
                return world.fail("fatal: invalid reference: {s}", .{request.branch});
            if (world.checkedOutAt(main, branch)) |at_|
                return world.fail("fatal: '{s}' is already used by worktree at '{s}'", .{ branch, at_ });
            _ = try world.addWorktree(main, request.path, branch);
        },
        // Neither the worktree the call is in nor the main one is removed.
        .@"Git.WorktreeRemove" => {
            const repo = try world.subjectRepo(subject);
            const main = mainOf(repo);
            if (eql(request.worktree, repo.path))
                return world.refuse("{s} is the worktree that is open, and is not removed", .{request.worktree});
            if (eql(request.worktree, main.path))
                return world.fail("fatal: '{s}' is a main working tree", .{request.worktree});
            if (!has(main.worktrees.items, request.worktree))
                return world.fail("fatal: '{s}' is not a working tree", .{request.worktree});
            world.dropWorktree(main, request.worktree);
        },
        // A linked worktree is moved from any worktree of the repository, the one the call is in
        // too, to a folder that is not there, which the executor refuses before git is asked.
        .@"Git.WorktreeMove" => {
            const main = mainOf(try world.subjectRepo(subject));
            if (world.find(request.path) != null or world.leftAt(request.path) != null)
                return world.refuse("{s} is there already, and the worktree is not moved into it", .{request.path});
            if (eql(request.worktree, main.path))
                return world.fail("fatal: '{s}' is a main working tree", .{request.worktree});
            if (!has(main.worktrees.items, request.worktree))
                return world.fail("fatal: '{s}' is not a working tree", .{request.worktree});
            try world.moveWorktree(main, request.worktree, request.path);
        },
        // A submodule the working tree records is cloned where it is not, and checks out the
        // commit recorded; a path that is none updates nothing, as git does.
        .@"Git.SubmoduleUpdate" => {
            const repo = try world.subjectRepo(subject);
            for (repo.submodules.items) |*submodule| if (eql(submodule.path, request.path)) {
                submodule.state = .current;
            };
            return .{};
        },
        // The submodule is cloned at its path, at a commit of its own; a path taken is refused. A
        // remove takes it out, and refuses a path that is none.
        .@"Git.SubmoduleAdd" => {
            const repo = try world.subjectRepo(subject);
            for (repo.submodules.items) |listed| if (eql(listed.path, request.path))
                return world.refuse("'{s}' already exists in the index", .{request.path});
            try repo.submodules.append(world.w(), .{
                .path = try world.keep(request.path),
                .sha = try world.newSha(),
                .state = .current,
            });
            return .{};
        },
        .@"Git.SubmoduleRemove" => {
            const repo = try world.subjectRepo(subject);
            for (repo.submodules.items, 0..) |listed, i| if (eql(listed.path, request.path)) {
                _ = repo.submodules.orderedRemove(i);
                return;
            };
            return world.refuse("error: pathspec '{s}' did not match any file(s) known to git", .{request.path});
        },

        // ---- the platform ----
        .@"Folder.Trash" => trash(world, request.path),
        // The person picks a file of the name proposed, in a folder of no repository.
        .@"External.SaveAs" => return .{ .path = try std.fmt.allocPrint(a, "/saved/{s}", .{request.name}) },
        // The person picks a file in a folder of no repository.
        .@"External.PickFile" => return .{ .path = "/picked/changes.patch" },
        // The person picks the folder of a repository the world holds, the last; one GitDesk lists
        // is refused.
        .@"External.PickFolder" => return .{ .path = world.repos.items[world.repos.items.len - 1].path },
        // Nothing the world holds changes.
        .@"Clipboard.Copy" => {},
        // The editors and the terminals installed; an editor or a terminal that is not opens
        // nothing (docs/adr/index.md#0207).
        .@"External.Programs" => return world.programs,
        // The diff and merge tools installed; one that is not opens nothing (docs/decisions.md).
        .@"Git.CompareTools" => return world.compare_tools,
        // The tool opens beside the app on a file that changed, and git ends with it.
        .@"Git.DiffTool" => {
            const repo = try world.subjectRepo(subject);
            try toolInstalled(world, world.compare_tools.diffTools, request.tool);
            const path = request.of.path();
            switch (request.of) {
                .working => if (!changed(repo, path)) return world.fail("{s} has no change to compare", .{path}),
                .commit => |commits| if (commits.shas.len == 0) return world.fail("no commit is named", .{}),
            }
        },
        // The person merges the file in the tool and saves it with the head side's text, and git
        // adds it, as Use the head side does; of a file a side deleted, no tool opens.
        .@"Git.MergeTool" => {
            const repo = try world.subjectRepo(subject);
            try toolInstalled(world, world.compare_tools.mergeTools, request.tool);
            const i = conflictAt(repo.conflicts.items, request.path) orelse
                return world.fail("{s} is not conflicted", .{request.path});
            const sides = repo.conflicts.items[i];
            if (sides.head == .deleted or sides.incoming == .deleted)
                return world.fail("{s} was deleted on one side, and has nothing to merge", .{request.path});
            const head_side: M.RequestOf(.@"Git.ResolveFile") = .{ .path = request.path, .choice = .head };
            return integrate.perform(world, a, .@"Git.ResolveFile", head_side, subject);
        },
        .@"External.Open" => {
            const installed: []const t.Program, const id = switch (request) {
                .editor => |in| .{ world.programs.editors, in.program orelse return },
                .terminal => |in| .{ world.programs.terminals, in.program orelse return },
                .gitConfig => |in| .{ world.programs.editors, in.program orelse return },
                else => return,
            };
            for (installed) |program| if (eql(program.id, id)) return;
            return world.failAs(.@"Program.Missing", "", .{});
        },
        // The world's git asks nothing: no command waits for an answer, and none is given up.
        .@"Git.Answer" => return world.fail("no command of git waits for an answer", .{}),
        .@"Git.GiveUp" => return .{},
        else => @compileError(@tagName(effect) ++ " is no effect of the state, git's config or the platform"),
    }
}

/// Whether HEAD of `repo` has files in the folder `path`.
fn holdsFolder(world: *World, repo: *const Repo, path: []const u8) bool {
    const head = world.commitOf(tipOf(repo) orelse return false) orelse return false;
    for (head.tree) |entry| {
        if (entry.path.len > path.len and std.mem.startsWith(u8, entry.path, path) and entry.path[path.len] == '/')
            return true;
    }
    return false;
}

/// Fails as the executor of the tools does where `id` is no tool of `installed`.
/// A tool the person added runs its command, which the world's git runs as it is
/// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
fn toolInstalled(world: *World, installed: []const t.Program, tool: t.CompareTool) Error!void {
    const id = switch (tool) {
        .custom => return,
        .known => |id| id,
    };
    for (installed) |program| if (eql(program.id, id)) return;
    return world.fail("{s} was not found: its program is not installed", .{id});
}

/// The tags of `waiting.repository` that wait for its next push are `waiting.tags`, as the store
/// saves them.
fn saveTagsToPush(world: *World, waiting: t.RepositoryTags) !void {
    for (world.tags_to_push.items, 0..) |held, i| if (eql(held.repository, waiting.repository)) {
        _ = world.tags_to_push.orderedRemove(i);
        break;
    };
    if (waiting.tags.len == 0) return;
    const tags = try world.w().alloc([]const u8, waiting.tags.len);
    for (tags, waiting.tags) |*kept, tag| kept.* = try world.keep(tag);
    try world.tags_to_push.append(world.w(), .{ .repository = try world.keep(waiting.repository), .tags = tags });
}

/// The saved state forgets `repository`, as the store does: its place in the list, its alias, the
/// worktree it has open, the URL of its remote, its tags that wait, its pins and its group.
fn forget(world: *World, repository: []const u8) !void {
    remove(&world.known, repository);
    for (world.aliases.items, 0..) |known, i| if (eql(known.repository, repository)) {
        _ = world.aliases.orderedRemove(i);
        break;
    };
    commands.forgetOpenWorktree(world, repository);
    try keepUrl(world, repository, null);
    try saveTagsToPush(world, .{ .repository = repository });
    try savePinnedBranches(world, .{ .repository = repository });
    // It leaves its group, which stays (ADR 0296).
    const groups = try world.w().dupe(t.RepositoryGroup, world.repository_groups);
    for (groups) |*group| {
        var kept: std.ArrayList([]const u8) = .empty;
        for (group.repositories) |path| if (!eql(path, repository)) try kept.append(world.w(), path);
        group.repositories = kept.items;
    }
    world.repository_groups = groups;
}

/// The saved state keeps `url` as the URL of the default remote of `repository`, or none for null.
fn keepUrl(world: *World, repository: []const u8, url: ?[]const u8) !void {
    for (world.remote_urls.items, 0..) |held, i| if (eql(held.repository, repository)) {
        _ = world.remote_urls.orderedRemove(i);
        break;
    };
    const kept = url orelse return;
    try world.remote_urls.append(world.w(), .{ .repository = try world.keep(repository), .url = try world.keep(kept) });
}

/// The branches of `pinned.repository` pinned are `pinned.branches`, as the store saves them.
fn savePinnedBranches(world: *World, pinned: t.RepositoryBranches) !void {
    for (world.pinned_branches.items, 0..) |held, i| if (eql(held.repository, pinned.repository)) {
        _ = world.pinned_branches.orderedRemove(i);
        break;
    };
    if (pinned.branches.len == 0) return;
    const branches = try world.w().alloc([]const u8, pinned.branches.len);
    for (branches, pinned.branches) |*kept, branch| kept.* = try world.keep(branch);
    const repository = try world.keep(pinned.repository);
    try world.pinned_branches.append(world.w(), .{ .repository = repository, .branches = branches });
}
