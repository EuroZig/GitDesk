//! Between git-native-issuez's issues and the machine's types: the module `gitdesk_issues`, which
//! the executors of the issues read and write a repository's issues with over `GitProcess`, and
//! the fake git over `GitSim` (docs/adr/0286-issues-are-an-area-of-the-window.md). A request of a
//! write becomes the library's spec here alone, and a sync the library's sync. It does no IO of its
//! own: the backend it is handed does.

const std = @import("std");
const Allocator = std.mem.Allocator;
const issuez = @import("issuez");
const t = @import("gitdesk_machine").types;

const Projection = issuez.projection.Projection;
const LibraryIssue = issuez.Issue;
const LibraryMilestone = issuez.milestone.Milestone;
const Mirror = issuez.repo_config.Mirror;
const RepoConfig = issuez.repo_config.RepoConfig;
const Forge = issuez.import.contract.Forge;

/// The issues and milestones of the repository `backend` reads, in the machine's types, in `arena`,
/// with how many are not pushed to `remote`, by its name; none are counted without one.
pub fn read(comptime B: type, arena: Allocator, backend: *B, remote: ?[]const u8) !t.Issues {
    const h = try issuez.open(B, arena, backend);
    const all = try h.repo.loadAll(arena);
    const milestones = try h.milestones().list(arena);
    const projection = try h.milestones().project(arena, all, .{ .milestones = milestones });
    // The mirrors of `.gitissuez`, a file of the work tree, which give the issues' forge ids; none
    // where there is no such file, or it can't be read, as `git issue` reads it. A lack of memory
    // and a cancel are passed on.
    const config = issuez.repo_config.load(B, arena, backend) catch |e| switch (@as(anyerror, e)) {
        error.OutOfMemory, error.Canceled => return e,
        else => null,
    };
    const mirrors = if (config) |c| c.mirrors else &.{};
    const refs = try refsOf(B, arena, backend);
    var out = try issuesOf(arena, &projection, milestones, mirrors, &refs.there);
    out.refs = refs.known;
    out.logins = if (config) |c| try loginsOf(arena, c, out.issues) else &.{};
    out.mirrors = try mirrorsOf(B, arena, backend, mirrors);
    out.workflowSource = try sourceOf(B, arena, backend, config);
    // Those a merge left in conflict, and, of the remote, those it refused.
    var unmerged: Names = .empty;
    for (projection.issues) |issue| {
        if (!issue.deleted and issue.conflicts.len != 0) try unmerged.put(arena, issue.id, {});
    }
    if (remote) |name| {
        const status = try h.sync().status(arena, name);
        out.notPushed = @intCast(status.pending.len);
        for (status.quarantined) |refused| {
            if (refused.namespace == .issues and !refused.kept_local) try unmerged.put(arena, refused.id, {});
        }
    }
    out.unmerged = @intCast(unmerged.count());
    return out;
}

/// The branches and tags of the repository `backend` reads, as `t.Issues.refs` lists them, and the
/// names an issue may be about that it has a branch or a tag of (`t.AboutRef.there`): each by its
/// whole name (`refs/heads/main`) and by the name git takes for it (`main`, `v1`, `origin/main`), a
/// remote's branch by its name on the remote too (`main`). Three commands of git, the library's
/// listing of `refs/heads/`, `refs/remotes/` and `refs/tags/`.
fn refsOf(comptime B: type, arena: Allocator, backend: *B) !struct { known: []const t.KnownRef, there: Names } {
    var known: std.StringArrayHashMapUnmanaged(t.RefKind) = .empty;
    var there: Names = .empty;
    for (std.enums.values(t.RefKind)) |kind| {
        const prefix = t.refPrefix(kind);
        for (try backend.listRefs(arena, prefix)) |ref| {
            const short = ref.name[prefix.len..];
            // A remote's HEAD names its default branch, and is no branch.
            if (kind == .remoteBranch and std.mem.endsWith(u8, short, "/HEAD")) continue;
            _ = try known.getOrPutValue(arena, short, kind);
            try there.put(arena, ref.name, {});
            try there.put(arena, short, {});
            // `origin/main` is the remote's `main`.
            if (kind == .remoteBranch) if (std.mem.findScalar(u8, short, '/')) |at| {
                try there.put(arena, short[at + 1 ..], {});
            };
        }
    }
    const out = try arena.alloc(t.KnownRef, known.count());
    for (out, known.keys(), known.values()) |*ref, name, kind| ref.* = .{ .name = name, .kind = kind };
    return .{ .known = out, .there = there };
}

/// The branches and tags of `refs`, an issue's, in their order, each with whether `there` names it.
fn aboutRefsOf(arena: Allocator, refs: []const []const u8, there: *const Names) ![]const t.AboutRef {
    const out = try arena.alloc(t.AboutRef, refs.len);
    for (out, refs) |*about, name| about.* = .{ .name = name, .there = there.contains(name) };
    return out;
}

/// Where the workflow states the settings name come from, as git-native-issuez reads them
/// (`settings.read`): git's config, where it sets them, over `config`, the repository's
/// `.gitissuez`, over the defaults. git's config overrides the file even with a value that is
/// empty, which names the defaults; the file's names them too.
fn sourceOf(comptime B: type, arena: Allocator, backend: *B, config: ?RepoConfig) !t.WorkflowSource {
    if (try backend.configGet(arena, issuez.settings.workflow_states_key) != null) return .gitConfig;
    const c = config orelse return .defaults;
    const set = issuez.repo_config.IssueSetting.workflow_states.current(c) orelse return .defaults;
    return if (std.mem.trim(u8, set, " \t").len != 0) .file else .defaults;
}

/// Merges the issues and milestones of `remote`, by its name, into those of the repository
/// `backend` writes to, and pushes them there, as `git issue sync` does: what both sides changed is
/// merged, and an issue the library can't merge by itself is left as it is, which `git issue`
/// resolves. `progress` hears where the sync is.
pub fn sync(
    comptime B: type,
    arena: Allocator,
    backend: *B,
    remote: []const u8,
    progress: ?issuez.sync.Progress,
) !void {
    const h = try issuez.open(B, arena, backend);
    _ = try h.sync().sync(arena, remote, .{ .progress = progress });
}

/// Writes `request` as a new issue of the repository `backend` writes to, by whom git's identity
/// names, now: `error.IdentityUnknown` where git names no one.
pub fn create(comptime B: type, arena: Allocator, backend: *B, request: t.NewIssue) !t.CreatedIssue {
    const h = try issuez.open(B, arena, backend);
    const made = try h.repo.create(arena, .{
        .title = request.title,
        .body = request.description,
        .labels = request.labels,
        .refs = request.refs,
        .milestone = if (request.milestone) |id| issuez.MilestoneEdit.linked(id) else null,
        .parent = request.parent,
        .blocked_by = request.blockedBy,
    }, .{});
    return .{ .id = made.id };
}

/// Writes the change `request` of an issue of the repository `backend` writes to, by whom git's
/// identity names, now. `head` is the sha HEAD names, which a close by it names, where it names
/// one.
pub fn edit(comptime B: type, arena: Allocator, backend: *B, request: t.IssueEdit, head: ?[]const u8) !void {
    const h = try issuez.open(B, arena, backend);
    switch (request.change) {
        .move => |to| try move(B, arena, h.repo, request.issue, to),
        else => _ = try h.repo.update(arena, request.issue, .{ .edit = editOf(request.change, head) }, .{}),
    }
}

/// Writes the change `request` of a milestone of the repository `backend` writes to, by whom git's
/// identity names, now: the milestones it waits for given and taken away, as `git issue milestone
/// edit --blocked-by` and `--unblock` write them, which the library refuses for one that is not
/// there, is the milestone itself, or waits for it.
pub fn editMilestone(comptime B: type, arena: Allocator, backend: *B, request: t.MilestoneEdit) !void {
    const h = try issuez.open(B, arena, backend);
    _ = try h.milestones().edit(arena, request.milestone, .{
        .add_blocked_by = request.blockedBy.add,
        .remove_blocked_by = request.blockedBy.remove,
    }, .{});
}

/// Writes the workflow states of `request` to `[issue] workflowStates` of the work tree's
/// `.gitissuez` of the repository `backend` writes to, keeping its comments and order, and unset
/// where they are the defaults, as git-native-issuez's terminal UI writes them; then moves, in one
/// batch, all or none, every issue in a state renamed to its new name. Null where it wrote them,
/// else why it wrote nothing (`t.WorkflowRefusal`, whose words the dialog Edit Columns says too).
///
/// The file is written first: the library takes a workflow state for an issue only where the
/// settings name it, and the new names are there once the file is. Where the batch fails after
/// it, the issues are where they were, in states only they name, which the list shows apart, and
/// the same edit again moves them.
pub fn editWorkflowStates(
    comptime B: type,
    arena: Allocator,
    backend: *B,
    request: t.WorkflowStatesEdit,
) !?t.WorkflowRefusal {
    if (request.refusal()) |refusal| return refusal;
    if (try backend.configGet(arena, issuez.settings.workflow_states_key) != null) return .{ .reason = .overridden };
    const rc = issuez.repo_config;
    // The states the file names, git's config naming none, else the defaults.
    const set = try ((try rc.load(B, arena, backend)) orelse RepoConfig{}).issueSettings(arena);
    const before = set.workflow_states;
    const list = try std.mem.join(arena, ",", request.states);
    const setting = rc.issueSettingEdit(arena, .workflow_states, list) catch |e| switch (e) {
        error.InvalidValue => return .{ .reason = .invalid, .name = list },
        error.OutOfMemory => return error.OutOfMemory,
    };
    // Written where the states change: no file is made only to unset what it doesn't set.
    if (set.invalid_workflow_state != null or !sameNames(before, request.states)) {
        if (!try writeConfig(B, arena, backend, &.{setting})) return .{ .reason = .noWorkTree };
    }
    if (request.renames.len == 0) return null;

    // Opened again, the settings name the new states.
    const h = try issuez.open(B, arena, backend);
    const done = h.repo.doneStates();
    var edits: std.ArrayList(issuez.Repo(B).BatchEdit) = .empty;
    for (try h.repo.loadAll(arena)) |issue| {
        if (issue.deleted) continue;
        // An open issue that names none is in the first state the settings named.
        const current = issue.workflow orelse if (issue.state.isDone(done) or before.len == 0)
            continue
        else
            before[0];
        for (request.renames) |rename| {
            if (!std.mem.eql(u8, rename.from, current) or std.mem.eql(u8, rename.from, rename.to)) continue;
            try edits.append(arena, .{
                .ref_name = try refOf(arena, issue.id),
                .spec = .{ .workflow = .{ .set = rename.to } },
            });
            break;
        }
    }
    if (edits.items.len != 0) _ = try h.repo.editBatch(arena, edits.items, .{});
    return null;
}

/// `mirrors`, the mirrors of `.gitissuez`, in the machine's types, each with whether this clone of
/// `backend` trusts it.
fn mirrorsOf(comptime B: type, arena: Allocator, backend: *B, mirrors: []const Mirror) ![]const t.IssueMirror {
    const default = RepoConfig.defaultOf(mirrors);
    const out = try arena.alloc(t.IssueMirror, mirrors.len);
    for (out, mirrors) |*mirror, m| mirror.* = .{
        .name = m.name,
        .address = m.url,
        .alias = m.alias orelse "",
        .isDefault = if (default) |d| std.mem.eql(u8, d.name, m.name) else false,
        .trusted = try issuez.repo_config.trusted(B, arena, backend, m),
    };
    return out;
}

/// Leaves the mirrors of `request` in the work tree's `.gitissuez` of the repository `backend`
/// writes to, keeping its comments and order, with the edits and the checks of `git issue mirror
/// add` and `remove` and git-native-issuez's terminal UI: a mirror removed with what names it
/// (`removeMirror`), and this clone's trust in it; an address changed as Change its URL… sets it
/// (`urlEdit`), and an alias as the terminal UI sets it, with the `[mirrors]` settings that name
/// the mirror by its old alias (`aliasFree`, `aliasEdits`); a mirror added after them as
/// `git issue mirror add` adds it (`proposeMirror`, `checkNewMirror`, `addMirrorEdits`); then
/// `[mirrors] default`, where it names another mirror than the row's, unset with one mirror or none
/// (`settingEdits`). Each step is worked out on the file the steps before it left (`Draft`), and
/// the file is written once, after every check. A mirror added, or kept with the address of
/// another repository, is trusted in this clone (`trust`). Null where it wrote them, else why it
/// wrote nothing (`t.MirrorRefusal`): what the rows hold alone, or what the library refuses.
pub fn editMirrors(comptime B: type, arena: Allocator, backend: *B, request: t.MirrorsEdit) !?t.MirrorRefusal {
    if (request.refusal()) |refusal| return refusal;
    const rc = issuez.repo_config;
    const rows = request.mirrors;
    var draft: Draft(B) = .{ .backend = backend };
    var config = try rc.load(Draft(B), arena, &draft) orelse RepoConfig{};
    var edits: std.ArrayList(rc.Edit) = .empty;

    var removed: std.ArrayList([]const u8) = .empty;
    for (config.mirrors) |m| {
        for (rows) |row| {
            if (std.mem.eql(u8, row.name, m.name)) break;
        } else try removed.append(arena, m.name);
    }
    for (removed.items) |name| try draft.step(arena, &config, &edits, try rc.removeMirror(arena, config, name));

    // The rows whose mirror this clone trusts once it is written: those added, and those kept with
    // the address of another repository.
    const trusts = try arena.alloc(bool, rows.len);
    @memset(trusts, false);
    for (rows, trusts) |row, *trust| {
        const m = config.mirror(row.name) orelse continue;
        var kept: std.ArrayList(rc.Edit) = .empty;
        if (!std.mem.eql(u8, m.url, row.address)) {
            const address = switch (try addressOf(arena, row)) {
                .address => |address| address,
                .refused => |refused| return refused,
            };
            // Null for another spelling of the same repository, which is no change.
            const url = rc.urlEdit(arena, config, m.name, address) catch |e| switch (e) {
                // Of the mirror the config names.
                error.MirrorNotFound => unreachable,
                error.InvalidUrl, error.UnknownInstance => return .{ .reason = .invalidAddress, .name = row.address },
                error.RepositoryTaken => return .{ .reason = .sameRepository, .name = row.name },
                error.OutOfMemory => return error.OutOfMemory,
            };
            if (url) |set| {
                try kept.append(arena, set);
                trust.* = true;
            }
        }
        if (!std.mem.eql(u8, m.alias orelse "", row.alias)) {
            if (!rc.aliasFree(config, m.name, row.alias)) return aliasRefusal(row.alias);
            try kept.appendSlice(arena, try rc.aliasEdits(arena, config, m.name, row.alias));
        }
        try draft.step(arena, &config, &edits, kept.items);
    }

    // Each row's name is its own: one of a mirror of the file is a mirror kept.
    for (rows, trusts) |row, *trust| {
        if (config.mirror(row.name) != null) continue;
        const forge = forgeOf(row.forge);
        const proposal = rc.proposeMirror(arena, config, row.address, forge) catch |e| switch (e) {
            error.InvalidUrl => return .{ .reason = .invalidAddress, .name = row.address },
            error.OutOfMemory => return error.OutOfMemory,
        };
        const url = switch (proposal) {
            .mirror => |proposed| proposed.url,
            .which_forge => |host| return .{ .reason = .unknownForge, .name = host },
            .already => return .{ .reason = .sameRepository, .name = row.name },
        };
        const alias: ?[]const u8 = if (row.alias.len == 0) null else row.alias;
        rc.checkNewMirror(config, row.name, alias) catch |e| return switch (e) {
            error.InvalidName => .{ .reason = .invalidName, .name = row.name },
            error.InvalidAlias => aliasRefusal(row.alias),
            error.NameTaken => .{ .reason = .repeated, .name = row.name },
        };
        try draft.step(arena, &config, &edits, try rc.addMirrorEdits(arena, config, row.name, url, alias, false));
        trust.* = true;
    }

    // Written where it names another mirror than the row's: one it names by its alias stays so.
    const default: []const u8 = if (rows.len < 2) "" else for (rows) |row| {
        if (row.isDefault) break row.name;
    } else "";
    if (!std.mem.eql(u8, config.settings.default orelse "", default)) {
        const settings = rc.settingEdits(arena, config, .default_mirror, default) catch |e| switch (e) {
            // Every row is a mirror of the file by now.
            error.InvalidValue => unreachable,
            error.OutOfMemory => return error.OutOfMemory,
        };
        try draft.step(arena, &config, &edits, settings);
    }

    // Written where it changes: no file is made only to unset what it doesn't set.
    if (edits.items.len != 0 and !try writeConfig(B, arena, backend, edits.items)) return .{ .reason = .noWorkTree };
    for (removed.items) |name| try rc.untrust(B, arena, backend, name);
    for (rows, trusts) |row, trust| if (trust) {
        _ = try rc.trust(B, arena, backend, config.mirror(row.name).?);
    };
    return null;
}

/// `.gitissuez` as the steps of an edit of the mirrors leave it, before it is written: the file
/// `backend` reads until a step edits it, then the text the steps left, held here. Each step's
/// edits are applied with the library's `editFile`, and the config read again with its `load`, so
/// that the next step's edits and checks are worked out on the file the steps before it left.
fn Draft(comptime B: type) type {
    return struct {
        const Self = @This();
        pub const Error = B.Error;

        backend: *B,
        text: ?[]const u8 = null,

        pub fn repoFile(draft: *Self, arena: Allocator, path: []const u8) Error!?[]const u8 {
            std.debug.assert(std.mem.eql(u8, path, issuez.repo_config.file_name));
            return draft.text orelse draft.backend.repoFile(arena, path);
        }

        pub fn writeRepoFile(draft: *Self, _: Allocator, path: []const u8, data: []const u8) Error!bool {
            std.debug.assert(std.mem.eql(u8, path, issuez.repo_config.file_name));
            draft.text = data;
            return true;
        }

        /// `edits` applied to the draft, `config` read of it again, and `edits` added to `all`.
        fn step(
            draft: *Self,
            arena: Allocator,
            config: *RepoConfig,
            all: *std.ArrayList(issuez.repo_config.Edit),
            edits: []const issuez.repo_config.Edit,
        ) !void {
            if (edits.len == 0) return;
            try issuez.repo_config.editFile(Self, arena, draft, edits);
            config.* = (try issuez.repo_config.load(Self, arena, draft)).?;
            try all.appendSlice(arena, edits);
        }
    };
}

/// `row`'s address as `.gitissuez` writes one, read as `git issue mirror add` reads it, with the
/// forge the row picked for a host none is known for; or why it is refused.
fn addressOf(arena: Allocator, row: t.MirrorRow) Allocator.Error!union(enum) {
    address: []const u8,
    refused: t.MirrorRefusal,
} {
    const forge = forgeOf(row.forge);
    const address = issuez.repo_config.parseAddress(arena, row.address, forge) catch |e| switch (e) {
        error.InvalidUrl => return .{ .refused = .{ .reason = .invalidAddress, .name = row.address } },
        error.OutOfMemory => return error.OutOfMemory,
    };
    return switch (address) {
        .repository => |r| .{ .address = try std.fmt.allocPrint(arena, "{f}", .{std.fmt.alt(r, .formatAddress)}) },
        .which_forge => |web| .{ .refused = .{ .reason = .unknownForge, .name = web.host } },
    };
}

/// Why `alias` can't be a mirror's, as the library refuses it: none of a mirror's names, or
/// another mirror's name or alias.
fn aliasRefusal(alias: []const u8) t.MirrorRefusal {
    return .{ .reason = if (t.isMirrorName(alias)) .repeated else .invalidAlias, .name = alias };
}

/// Whether `a` and `b` name the same states in the same order.
fn sameNames(a: []const []const u8, b: []const []const u8) bool {
    if (a.len != b.len) return false;
    for (a, b) |x, y| if (!std.mem.eql(u8, x, y)) return false;
    return true;
}

/// The library's forge of `forge`; null for none.
fn forgeOf(forge: ?t.MirrorForge) ?Forge {
    return switch (forge orelse return null) {
        inline else => |f| @field(Forge, @tagName(f)),
    };
}

/// `edits` written to `.gitissuez` of the repository `backend` writes to; false where it has no
/// work tree to hold the file.
fn writeConfig(comptime B: type, arena: Allocator, backend: *B, edits: []const issuez.repo_config.Edit) !bool {
    issuez.repo_config.editFile(B, arena, backend, edits) catch |e| switch (e) {
        error.NoWorkTree => return false,
        else => |other| return other,
    };
    return true;
}

/// Moves the issue of `id` as `to` says, in one write, all or none, as git-native-issuez's board
/// writes a card dropped in a column: closed where it goes to done work, and open again where it
/// leaves it; its workflow state where it changes; its key, and the keys of those above it that
/// have none. Before or after another issue, the order is that issue's column's
/// (`Repo.reorderBeside`); last, after every other issue of the column it goes to.
fn move(comptime B: type, arena: Allocator, repo: issuez.Repo(B), id: []const u8, to: t.IssueMove) !void {
    const all = try repo.loadAll(arena);
    const moved = for (all) |issue| {
        if (!issue.deleted and std.mem.eql(u8, issue.id, id)) break issue;
    } else return error.IssueDisappeared;
    const columns: Columns = .{ .done = repo.doneStates(), .workflow = repo.settings.workflow_states };
    var spec: issuez.EditSpec = .{};
    const done = moved.state.isDone(columns.done);
    switch (to.to) {
        .done => if (!done) {
            spec.state = .closed;
        },
        .workflow => |name| {
            if (done) spec.state = .open;
            // A done issue keeps the state it had for when it is open again.
            const current = if (done) moved.workflow orelse "" else columns.workflowOf(moved);
            if (!std.mem.eql(u8, current, name)) spec.workflow = .{ .set = name };
        },
    }
    const ref = try refOf(arena, id);
    switch (to.place) {
        .before, .after => |anchor| _ = try repo.reorderBeside(
            arena,
            ref,
            spec,
            try refOf(arena, anchor),
            to.place == .after,
            .{},
        ),
        .last => {
            const Placed = issuez.Repo(B).Reorder.Placed;
            var others: std.ArrayList(LibraryIssue) = .empty;
            for (all) |issue| {
                if (issue.deleted or std.mem.eql(u8, issue.id, id) or !columns.holds(to.to, issue)) continue;
                try others.append(arena, issue);
            }
            std.mem.sort(LibraryIssue, others.items, {}, rankLess);
            const column = try arena.alloc(Placed, others.items.len);
            for (column, others.items) |*placed, issue| {
                placed.* = .{ .ref_name = try refOf(arena, issue.id), .rank = issue.rank, .expect = issue.tip };
            }
            _ = try repo.reorder(arena, .{ .ref_name = ref, .spec = spec, .column = column, .at = column.len }, .{});
        },
    }
}

/// What tells the columns of the issues apart, as git-native-issuez's board does: the states that
/// are done besides `closed`, and the workflow states of the settings, from git's config, the
/// `.gitissuez` file or the defaults.
const Columns = struct {
    done: []const []const u8,
    workflow: []const []const u8,

    /// The workflow state of `issue`, which is open: its own, else the first of the settings'.
    fn workflowOf(columns: Columns, issue: LibraryIssue) []const u8 {
        return issue.workflow orelse if (columns.workflow.len != 0) columns.workflow[0] else "";
    }

    /// Whether `issue` is in `column`.
    fn holds(columns: Columns, column: t.IssueColumn, issue: LibraryIssue) bool {
        const done = issue.state.isDone(columns.done);
        return switch (column) {
            .done => done,
            .workflow => |name| !done and std.mem.eql(u8, columns.workflowOf(issue), name),
        };
    }
};

/// The order of `git issue ls --sort rank` (`Issue.rank`).
fn rankLess(_: void, a: LibraryIssue, b: LibraryIssue) bool {
    return issuez.order.compare(.of(a), .of(b)) == .lt;
}

/// The ref of the issue of `id`.
fn refOf(arena: Allocator, id: []const u8) ![]const u8 {
    return std.fmt.allocPrint(arena, "{s}{s}", .{ issuez.engine.issue_ref_prefix, id });
}

/// The library's edit of `change`, which is no move.
fn editOf(change: t.IssueChange, head: ?[]const u8) issuez.EditSpec {
    return switch (change) {
        .title => |title| .{ .title = title },
        .description => |edit_of| .{ .description = edit_of.text, .expect_edits = edit_of.edits },
        .labels => |labels| .{ .add_labels = labels.add, .remove_labels = labels.remove },
        .refs => |refs| .{ .add_refs = refs.add, .remove_refs = refs.remove },
        .milestone => |milestone| .{ .milestone = if (milestone.id) |id|
            issuez.MilestoneEdit.linked(id)
        else
            .{ .link = .none } },
        .parent => |parent| .{ .parent = if (parent.id) |id| .{ .set = id } else .clear },
        .blockedBy => |blockers| .{ .add_blocked_by = blockers.add, .remove_blocked_by = blockers.remove },
        .comment => |text| .{ .comment = text },
        .state => |state| .{ .state = switch (state) {
            .open => .open,
            .closed => .closed,
        } },
        .closedByHead => .{ .state = .closed, .fixed_by = head },
        .move => unreachable,
    };
}

/// What `projection` holds of the issues that are not deleted, and of `milestones`, in the machine's
/// types, with the issues' ids on the forges of `mirrors`, and the branches and tags they are about
/// with whether `there` names them. `milestones` are as the library lists them (`Catalog.list`), in
/// the order of `git issue milestone ls`, each with whether an open one of those it waits for
/// blocks it.
fn issuesOf(
    arena: Allocator,
    projection: *const Projection,
    milestones: []const LibraryMilestone,
    mirrors: []const Mirror,
    there: *const Names,
) !t.Issues {
    const all = projection.issues;
    var kept: std.ArrayList(u32) = .empty;
    for (all, 0..) |issue, i| if (!issue.deleted) try kept.append(arena, @intCast(i));
    std.mem.sort(u32, kept.items, all, newestFirst);

    var named: Names = .empty;
    for (kept.items) |i| for (all[i].labels) |label| try named.put(arena, label, {});
    std.mem.sort([]const u8, named.keys(), {}, lessThan);
    const labels = try placesOf(arena, named.keys());

    // The states the settings name, else the library's, then those only an issue names.
    named = .empty;
    for (projection.options.workflow) |state| try named.put(arena, state, {});
    const configured = named.count();
    for (kept.items) |i| if (projection.workflow(i)) |state| try named.put(arena, state, {});
    std.mem.sort([]const u8, named.keys()[configured..], {}, lessThan);
    const states = try placesOf(arena, named.keys());

    const issues = try arena.alloc(t.Issue, kept.items.len);
    for (issues, kept.items) |*out, i| {
        const issue = all[i];
        const own = try arena.alloc(u32, issue.labels.len);
        for (own, issue.labels) |*place, label| place.* = @intCast(labels.getIndex(label).?);
        std.mem.sort(u32, own, {}, std.sort.asc(u32));
        var blockers: std.ArrayList([]const u8) = .empty;
        for (projection.blockers[i]) |b| if (!all[b].deleted) try blockers.append(arena, all[b].id);
        out.* = .{
            .id = issue.id,
            .shortId = issuez.shortId(issue.id),
            .forgeIds = try forgeIdsOf(arena, mirrors, issue.provider_ids),
            .number = issuez.forge_ids.numberOnDefault(mirrors, issue.provider_ids),
            .providerIds = issue.provider_ids,
            .title = issue.title,
            .state = if (projection.isDone(i)) .closed else .open,
            .labels = own,
            .refs = try aboutRefsOf(arena, issue.refs, there),
            .milestone = projection.milestone[i],
            .parent = parentOf(projection, i),
            .blockedBy = blockers.items,
            .workflow = if (projection.workflow(i)) |state| @intCast(states.getIndex(state).?) else null,
            .rank = issue.rank,
            .author = authorOf(issue.author),
            .updated = if (issue.commit_count > 1) issue.updated else null,
            .priority = if (issue.priority) |level| priorityOf(level) else null,
            .assignees = try assigneesOf(arena, issue),
            .description = issue.description,
            .descriptionEdits = editsOf(issue.description_history),
            .comments = try commentsOf(arena, issue),
            .fixedBy = fixedByOf(issue),
        };
    }

    // In the order the library lists them, which is `git issue milestone ls`'s.
    const out_milestones = try arena.alloc(t.Milestone, milestones.len);
    for (out_milestones, milestones) |*out, m| {
        const progress = try projection.milestoneProgress(arena, m.id);
        // Of those it waits for, those that are there.
        var blockers: std.ArrayList([]const u8) = .empty;
        for (m.blocked_by) |id| {
            if (issuez.milestone.findIn(milestones, id) != null) try blockers.append(arena, id);
        }
        out.* = .{
            .id = m.id,
            .name = m.name,
            .status = switch (m.status) {
                .open => .open,
                .completed => .completed,
                .retired => .retired,
            },
            .done = progress.closed,
            .total = progress.total,
            .blockedBy = blockers.items,
            .blocked = m.blocked,
        };
    }
    return .{
        .issues = issues,
        .milestones = out_milestones,
        .labels = labels.keys(),
        .workflowStates = states.keys(),
        .configuredStates = @intCast(configured),
    };
}

/// Names, each once, by their places.
const Names = std.StringArrayHashMapUnmanaged(void);

/// Each of `names` by its place in them.
fn placesOf(arena: Allocator, names: []const []const u8) Allocator.Error!Names {
    var places: Names = .empty;
    for (names) |name| try places.put(arena, name, {});
    return places;
}

fn lessThan(_: void, a: []const u8, b: []const u8) bool {
    return std.mem.lessThan(u8, a, b);
}

/// The order `git issue ls` lists issues in by default (`query.Order`): the newest made first, and
/// by id where two were made in the same second. `a` and `b` are places in `all`.
fn newestFirst(all: []const LibraryIssue, a: u32, b: u32) bool {
    if (all[a].created != all[b].created) return all[a].created > all[b].created;
    return std.mem.lessThan(u8, all[a].id, all[b].id);
}

/// The id of the parent the projection found for issue `i`: one that is there, makes no cycle and
/// is not deleted.
fn parentOf(projection: *const Projection, i: u32) ?[]const u8 {
    const p = projection.parent[i];
    if (p >= projection.issues.len) return null;
    const parent = projection.issues[p];
    return if (parent.deleted) null else parent.id;
}

/// The ids on the forges of `mirrors` an issue with `provider_ids` has, as the library finds them.
fn forgeIdsOf(arena: Allocator, mirrors: []const Mirror, provider_ids: []const []const u8) ![]const t.ForgeId {
    const found = try issuez.forge_ids.of(arena, mirrors, provider_ids);
    const out = try arena.alloc(t.ForgeId, found.len);
    for (out, found) |*id, f| id.* = .{ .mirror = f.mirror, .label = f.label, .number = f.number };
    return out;
}

/// The commit `issue` was closed with, as its field `Fixed-By` names it, without the white space
/// around it; null for none, and for one that is empty.
fn fixedByOf(issue: LibraryIssue) ?[]const u8 {
    const named = std.mem.trim(u8, issue.field("Fixed-By") orelse return null, " \t\r\n");
    return if (named.len == 0) null else named;
}

/// How many of `revisions` are edits, as the library counts them for `expect_edits`.
fn editsOf(revisions: []const issuez.model.issue.Revision) u32 {
    var edits: u32 = 0;
    for (revisions) |r| edits += @intFromBool(r.kind == .edit);
    return edits;
}

fn priorityOf(level: issuez.format.core.Priority) t.IssuePriority {
    return switch (level) {
        .low => .low,
        .medium => .medium,
        .high => .high,
        .critical => .critical,
    };
}

fn authorOf(who: issuez.Signature) t.Author {
    return .{ .name = who.name, .email = who.email, .time = who.time, .offset = who.tz_offset_minutes };
}

/// The e-mail addresses of the people `issue` is assigned to, in their order.
fn assigneesOf(arena: Allocator, issue: LibraryIssue) ![]const []const u8 {
    const out = try arena.alloc([]const u8, issue.assignees.len);
    for (out, issue.assignees) |*email, assignee| email.* = assignee.email;
    return out;
}

/// The logins on the default mirror's forge of `config` of the people `issues` name, each e-mail
/// once whatever its case, as git-native-issuez's mirror finds a person's login there: their
/// `[person]`'s, else the one the forge's noreply address names. None without a default mirror.
fn loginsOf(arena: Allocator, config: RepoConfig, issues: []const t.Issue) ![]const t.Login {
    const default = config.defaultMirror() orelse return &.{};
    const forge = default.repository() catch null;
    var emails: std.ArrayList([]const u8) = .empty;
    for (issues) |issue| {
        try emails.append(arena, issue.author.email);
        for (issue.comments) |comment| try emails.append(arena, comment.author.email);
        try emails.appendSlice(arena, issue.assignees);
    }
    var seen: Names = .empty;
    var out: std.ArrayList(t.Login) = .empty;
    for (emails.items) |email| {
        if ((try seen.getOrPut(arena, try std.ascii.allocLowerString(arena, email))).found_existing) continue;
        const by_person = if (config.personByEmail(email)) |person| person.loginOn(default.name) else null;
        const login = by_person orelse
            if (forge) |r| issuez.mirror.exporter.noreplyLogin(r, email) else null;
        if (login) |l| try out.append(arena, .{ .email = email, .login = l });
    }
    return out.items;
}

/// What was written on `issue`, oldest first: no change of a field or of the state alone, no merge
/// and no comment deleted.
fn commentsOf(arena: Allocator, issue: LibraryIssue) ![]const t.IssueComment {
    var out: std.ArrayList(t.IssueComment) = .empty;
    for (issue.comments) |c| {
        if (c.kind != .comment or c.deleted or c.is_merge) continue;
        try out.append(arena, .{ .author = authorOf(c.author), .text = try commentText(arena, c) });
    }
    return out.items;
}

/// A comment as it was written: its first paragraph, then the rest without git's trailers, as
/// git-native-issuez's own front end shows it.
fn commentText(arena: Allocator, c: issuez.model.issue.Comment) ![]const u8 {
    const rest = try std.mem.join(arena, "\n", c.body);
    if (std.mem.trim(u8, rest, " \n").len == 0) return c.head;
    return std.mem.trimEnd(u8, try std.mem.concat(arena, u8, &.{ c.head, "\n\n", rest }), "\n");
}
