//! GitDesk's `World` for the simulator (uim's docs/architecture.md, section
//! 5.1): a fake git that answers the effects the app core's steps ask for
//! from repositories in memory, the values a user could pick right now,
//! changes from outside the app, and the invariants that need the world.
//!
//! The fake git stands in for the executors. It answers each effect, each
//! about one git command, one read or one change of the saved state, and
//! acts on the repository of the call's subject or the one the effect
//! names, never on the current one. Like an executor, it reads what to do
//! from the effect's request alone, never from the call's request, params or
//! payload, and decides nothing that follows: which step comes next is the
//! app core's. It reads neither the runtime nor the app core as it executes,
//! which in a session through a host it does on an executor's thread: what a
//! switch or a relocation opens, which a change from outside spares, it reads from the calls
//! the simulator hands it (`calls`). `candidates`, `disturb` and `check` read
//! the app core, on the core thread.
//!
//! It keeps git's graph (docs/adr/index.md#0159):
//! a commit names its parents and holds a tree of files, each with a number for its content, whose
//! text it holds or makes up of the number; a branch, a tag and a branch of a remote as the last
//! fetch saw it name a commit; a remote is a repository elsewhere with branches of its own. What
//! git shows of a history, how far a branch is ahead of its upstream and which commits a remote
//! has are read from the graph, and a diff from the text of its files.
//!
//! What the fake does at random comes from the seed the simulator starts the
//! session with (`begin`): the state it starts in, and whether a command
//! stops at a conflict, which it works out from the seed and what the command
//! names. So the steps of a session replay to the same course, in whatever
//! order its effects end. `disturb` draws from the generator of its step.
//!
//! The fake is the folder `fake_git/`: its repositories (`repository.zig`), the text of their
//! files (`text.zig`), its commands (`commands.zig`), each effect performed by the function of its
//! area (`effects.zig` and the `effects_*.zig` beside it), what changes outside (`outside.zig`), the
//! causes that last (`causes.zig`), the issues a repository keeps (`issues.zig`), the syncs of the
//! issues and the notice they leave (`syncs.zig`) and the world that holds them (`world.zig`). This
//! file is what the simulation is given.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const gitdesk_app = @import("gitdesk_app");
const App = gitdesk_app.App;
const M = gitdesk_app.M;
const Rt = gitdesk_app.Rt;
const world_file = @import("fake_git/world.zig");
const repo_file = @import("fake_git/repository.zig");
const commands_file = @import("fake_git/commands.zig");
const outside_file = @import("fake_git/outside.zig");
const executor = @import("fake_git/executor.zig");
const syncs_file = @import("fake_git/syncs.zig");
const invariants = @import("gitdesk_invariants.zig");
pub const S = world_file.S;
pub const EnglishAlone = invariants.EnglishAlone;

/// The language the app core of a session speaks, and in German the words English's texts have and
/// German's lack, which a German session shows nowhere but in a value the world made
/// (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md, "A text of no language").
pub const Speaks = union(Language) {
    english,
    german: *const EnglishAlone,

    /// `language`, held to `alone` in German.
    fn of(language: Language, alone: *const EnglishAlone) Speaks {
        return switch (language) {
            .english => .english,
            .german => .{ .german = alone },
        };
    }
};
const Language = gitdesk_app.t.Language;

/// The language of a session of a maker that explores in every language, by the seed its world
/// begins with: German for an odd seed, English for an even one. So every round of an exploration
/// speaks one language, at no cost of its own, and replays in it from its seed.
fn languageOf(seed: u64) Language {
    return if (seed % 2 == 1) .german else .english;
}

/// The language of the session that began last on this thread, which a core made after it speaks
/// from its start: the replay of a session through its message log makes a core of the maker after
/// the session, on its thread, and begins no world (uim's `Options.replay_log`).
threadlocal var begun_in: Language = .english;
pub const World = world_file.World;
pub const started = world_file.started;
pub const Histories = world_file.Histories;
pub const Repo = repo_file.Repo;
pub const Patch = repo_file.Patch;

/// The kinds of point, in their order.
pub const kinds = std.enums.values(std.meta.Tag(S.Point));

/// Every point of the machine.
pub const all_points: S.PointSet = all: {
    @setEvalBranchQuota(S.points.len * 100);
    var set: S.PointSet = .{};
    for (S.points) |p| set.put(p);
    break :all set;
};

/// How many points of each kind `reached` holds.
pub fn countKinds(reached: *const S.PointSet) [kinds.len]usize {
    var out: [kinds.len]usize = @splat(0);
    for (S.points, reached.at) |p, yes| out[@backingInt(std.meta.activeTag(p))] += @intFromBool(yes);
    return out;
}

/// A fresh GitDesk for the simulator: the app core, its runtime and the world.
pub const Core = struct {
    gpa: Allocator,
    /// What the app core allocates with, which counts the bytes it holds.
    counted: Counted,
    app: *App,
    git: World,
    runtime: *Rt,
    world: S.World,
    /// The language the app core speaks, which `begin` sets by the world's seed where `alone`
    /// holds the words a German session holds it to.
    speaks: Speaks,
    alone: ?*const EnglishAlone,
    /// In German, the texts a check found to hold no word English's texts have and German's lack.
    clean: EnglishAlone.Clean = .empty,
    /// The rows the views of the last check showed (`rowsOf`), and the commits each window's
    /// history kept loaded and the rows of the diff its selection holds (`windowsAndRows`).
    rows: u64 = 0,

    /// What the app core of the simulation is created with: a shell that can do every case, so
    /// every action is explored (ADR 0175), and that ships the command line tool, as an app in
    /// its bundle does, so Install Command Line Tool… is offered.
    pub const given: App.Given = given: {
        var g: App.Given = .every(world_file.started);
        g.command_line_tool = .{
            .tool = "/Applications/GitDesk.app/Contents/Helpers/gitdesk",
            .link = "/usr/local/bin/gitdesk",
        };
        break :given g;
    };

    /// A core whose world takes the ordinary history from `histories`, and keeps it there. It
    /// speaks English, or, given `alone`, the language of the session that began last on its
    /// thread until its own begins.
    pub fn createSharing(
        gpa: Allocator,
        histories: ?*world_file.Histories,
        alone: ?*const EnglishAlone,
    ) !*Core {
        const core = try gpa.create(Core);
        errdefer gpa.destroy(core);
        core.counted = .{ .parent = gpa };
        const speaks: Speaks = if (alone) |words| .of(begun_in, words) else .english;
        var in_language = given;
        in_language.language = speaks;
        const app = App.create(core.counted.allocator(), in_language);
        errdefer app.destroy();
        const git: World = try .init(gpa, app, histories);
        core.* = .{
            .gpa = gpa,
            .counted = core.counted,
            .app = app,
            .git = git,
            .runtime = undefined,
            .world = .of(core),
            .speaks = speaks,
            .alone = alone,
        };
        core.runtime = Rt.create(gpa, .of(app));
        return core;
    }

    /// The bytes the app core holds, of the app and of every window: what a session that keeps
    /// showing as much may not grow. And per view, the rows the view models of an event hold, held
    /// to the rows that changed in them (`workOf`).
    pub const measures = [_]uim.sim.Measure(Core){.{
        .name = "the bytes the app core holds",
        .read = bytesHeld,
        .against = "its windows, and the rows their views show and their histories keep",
        .shown = windowsAndRows,
    }} ++ workOf();
    /// A session of an exploration holds a few hundred checks; the first 96, the start of the app
    /// and of its repository, fill what the app core holds before it shows it. Past them, the bytes
    /// may not double and grow by 16 KiB over 96 checks while the rows shown stay as many.
    pub const growth: uim.sim.Growth = .{ .window = 96, .percent = 100, .by = 16 << 10, .after = 96 };

    /// The views whose work is not held to what changed, each with the issue that says why: their
    /// view models hold more rows than a dialog shows, built again with each event though none of
    /// them changed.
    const unbound = [_]M.View{
        // f0ae552 "Every view model of every window is built with each event": its first page of
        // commits, the files of the commits selected and the diff of one.
        .HistoryView,
        // ada8229 "A long list of changes costs each event what grows with it": every changed
        // file, with no range.
        .ChangesView,
        // f0ae552: the files of the stash and the diff of one.
        .StashView,
        // f0ae552: a row of every entry of the reflog read, up to 500, with no range.
        .ReflogView,
        // f0ae552: the rows of the sidebar its chrome holds, every branch, remote's branch and
        // worktree, as each main view's does; the tree and the lines of a file are read in ranges.
        .FilesView,
        // f0ae552: the rows of the sidebar its chrome holds, and a bar of each week of the chart of
        // the author selected, with no range; the authors are read in ranges.
        .AuthorsView,
        // f0ae552: the rows of the sidebar its chrome holds; the refs are read in ranges.
        .RefsView,
        // 1d4a815 "A dialog that picks a branch builds every branch with each event": every
        // branch, with no range, in the three views of its model, and the branches no worktree
        // has checked out in the dialog of a new worktree.
        .MergeDialog,
        .RebaseDialog,
        .CherryPickDialog,
        .AddWorktreeDialog,
        // 1d4a815 too: the sheet Review Branches, a row of every local branch but the default and
        // those checked out, with no range.
        .BranchesReviewDialog,
        // 1d4a815 too: the submenu Parent Branch of a branch's menu, an item of every other local
        // branch it can be stacked on, with no range.
        .BranchContextMenu,
        // 1d4a815 too: the list of the branches to compare with, every branch but the current its
        // filter keeps, with no range, built with each event of any window while it is open.
        .CompareListFoldout,
        // 3c445a8 "The area Issues and the sheet New Issue build every issue with each event": a
        // row of every issue the filter shows, and every label, milestone and issue the sheet can
        // pick, with no range.
        .IssuesView,
        .NewIssueDialog,
        // 9a8a236 "The settings and the menu of templates build every template with each event":
        // the name of every commit template, with no range; and the sheet Custom Tools, the name
        // of every tool the person added, which the pop-ups of the settings list too.
        .AppSettingsDialog,
        .CommitTemplatesMenu,
        .CustomToolsDialog,
        // 929b02d "The window Log builds every entry of the log with each event": a row of every
        // entry the log keeps, up to 2000, with no range.
        .LogDialog,
        // 24ef612 "The dialog Edit Mirrors builds every mirror with each event": a row of every
        // mirror of its form, with no range.
        .EditMirrorsDialog,
        // 01740a8 "The dialog Edit Columns builds every column with each event": a row of every
        // workflow state of its form, with no range.
        .EditColumnsDialog,
    };

    /// Per view but those `unbound` names: the rows its view models held in the events since the
    /// last check may be those that changed and `rows_besides` more, as many as a dialog shows of
    /// its own. The view models built are not held to those that changed: every view model of
    /// every window is built with each event (f0ae552), as the runtime asks for each.
    fn workOf() [@typeInfo(M.View).@"enum".field_names.len - unbound.len]uim.sim.Measure(Core) {
        @setEvalBranchQuota(4000);
        const views = std.enums.values(M.View);
        var out: [views.len - unbound.len]uim.sim.Measure(Core) = undefined;
        var at: usize = 0;
        inline for (views) |view| {
            if (comptime std.mem.findScalar(M.View, &unbound, view) != null) continue;
            const Of = struct {
                fn built(_: *Core, work: *const uim.sim.Work) u64 {
                    return work.of(view).rows;
                }
                fn changed(_: *Core, work: *const uim.sim.Work) u64 {
                    return work.of(view).changed_rows;
                }
            };
            out[at] = .{
                .name = "the rows the view models of " ++ @tagName(view) ++ " held",
                .read = Of.built,
                .against = "the rows that changed in them",
                .shown = Of.changed,
                .bound = .{ .by = rows_besides },
            };
            at += 1;
        }
        return out;
    }
    const rows_besides = 16;

    /// What the whole app holds, and not a window's share of it: most of it is the app's own, its
    /// settings and its list of repositories, which a share would grow by as a window closes.
    fn bytesHeld(core: *Core, _: *const uim.sim.Work) u64 {
        return core.counted.held;
    }

    /// Held against the bytes, the windows open and their rows: a window that opens is more
    /// shown, as a row is. A window's history holds every commit it loaded, past the first page
    /// its list's model carries, which the shell reads in slices, and keeps them while another
    /// area is shown, to show them again as they are: they count as rows of the window whatever
    /// it shows, and its lists of commits count none. So do the rows of the diff a window's
    /// selection holds: its model carries a page of them, and the selection keeps the diff of
    /// the commits selected while a tab of the comparison that doesn't list them shows nothing of
    /// them, to show it again as the history lists them (ADR 0144). The entries of the app's log
    /// count as rows too, which it keeps whatever is shown, and the window Log's model counts
    /// none.
    fn windowsAndRows(core: *Core, _: *const uim.sim.Work) u64 {
        return core.rows + core.app.windows.count();
    }

    /// Does a view of `stack` list the file at `path` among the files of the commits selected?
    fn listsCommitted(stack: []const Rt.OpenView, path: []const u8) bool {
        for (stack) |*open| switch (open.view_model) {
            inline else => |model| {
                const Model = @TypeOf(model);
                if (comptime @typeInfo(Model) != .@"struct" or !@hasField(Model, "files")) continue;
                if (comptime @FieldType(Model, "files") != ?[]const gitdesk_app.t.CommittedFile) continue;
                for (model.files orelse &.{}) |file| if (std.mem.eql(u8, file.path, path)) return true;
            },
        };
        return false;
    }

    /// Does a view of `stack` show the rows of `rows`: the diff of its file up to its last row, of
    /// a change in the changes where it names no commit, and else of its commit in the history?
    fn showsRows(stack: []const Rt.OpenView, rows: gitdesk_app.t.GutterParams) bool {
        for (stack) |*open| {
            const area, const commit: ?[]const u8 = switch (open.view_model) {
                .ChangesView => |model| .{ model.diff, null },
                .HistoryView => |model| .{ model.diff, if (model.commit) |details| details.sha else null },
                else => continue,
            };
            if ((open.view == .HistoryView) != (rows.sha != null)) continue;
            if (rows.sha) |sha| if (!std.mem.eql(u8, commit orelse continue, sha)) continue;
            const diff = switch (area) {
                .lines => |shown| shown,
                else => continue,
            };
            if (std.mem.eql(u8, diff.path, rows.path) and rows.to <= diff.lines.total) return true;
        }
        return false;
    }

    /// The menu of a row open in `window` is of a row its list shows: a file, a commit or rows of
    /// a diff.
    fn rowMenus(core: *const Core, window: *const Rt.OpenWindow, problems: *uim.sim.Problems) !void {
        for (window.stack) |*open| switch (open.view) {
            .CommitContextMenu => {
                const sha = open.params.CommitContextMenu.sha;
                const model = core.app.windows.get(window.id) orelse continue;
                const listed = for (model.listedCommits()) |commit| {
                    if (std.mem.eql(u8, commit.sha, sha)) break true;
                } else false;
                if (!listed) try problems.add(
                    "the menu of the commit {s} is open, and the history lists no such commit",
                    .{sha},
                );
            },
            .DiffGutterContextMenu => {
                const rows = open.params.DiffGutterContextMenu;
                if (!showsRows(window.stack, rows)) try problems.add(
                    "the menu of the rows {d} to {d} of {s} (commit {?s}) is open, and no view under it shows them",
                    .{ rows.from, rows.to, rows.path, rows.sha },
                );
            },
            .CommittedFileContextMenu => {
                const path = open.params.CommittedFileContextMenu.path;
                if (!listsCommitted(window.stack, path)) try problems.add(
                    "the menu of the file {s} of commits is open, and no view under it lists the file",
                    .{path},
                );
            },
            .ChangedFileContextMenu => {
                const path = open.params.ChangedFileContextMenu.path;
                const model = core.app.windows.get(window.id) orelse continue;
                const status = model.status.get();
                const changed = for (if (status) |s| s.changes else &.{}) |change| {
                    if (std.mem.eql(u8, change.path, path)) break true;
                } else false;
                if (!changed) try problems.add(
                    "the menu of the changed file {s} is open, and the status holds no change of it",
                    .{path},
                );
            },
            else => {},
        };
    }

    pub fn destroy(core: *Core) void {
        core.clean.deinit(core.gpa);
        core.runtime.destroy();
        core.git.deinit();
        core.app.destroy();
        core.gpa.destroy(core);
    }

    /// The fake runs the effect, and hears how it ended (`heard` of fake_git/world.zig).
    pub fn execute(core: *Core, a: Allocator, comptime effect: M.Effect, job: *S.Job) !M.ResultOf(effect) {
        const request = @field(job.request.effect.?, @tagName(effect));
        const call = job.request.call.id;
        const result = executor.execute(&core.git, a, effect, job) catch |e| {
            if (e == error.OpFailed) {
                try world_file.heard(&core.git, effect, call, job.request.subject, request, null);
                try core.heardSync(effect, job.request, .{ .failed = job.failure.?.name });
            }
            return e;
        };
        try world_file.heard(&core.git, effect, call, job.request.subject, request, result);
        if (comptime M.ResultOf(effect) == gitdesk_app.t.RemoteEnd)
            try core.heardSync(effect, job.request, if (result.prompt != null) .asked else .through);
        return result;
    }

    /// The data of an error of `error_data` the simulator fails a step with: the folder git refuses
    /// as another user's, of a status and of the top of a working tree, whose executors find it;
    /// null for another effect, which fails with none.
    pub fn fail(_: *Core, _: Allocator, comptime err: M.DataError, request: *const Rt.Request) !?M.DataOf(err) {
        if (comptime err != .@"Repository.OtherOwner") return null;
        return switch (request.effect orelse return null) {
            .@"Git.Status" => |read| .{ .path = read.worktree },
            .@"Git.TopLevel" => |folder| .{ .path = folder.path },
            else => null,
        };
    }

    /// A sync of the issues, or an answer that may be one's, ended so (`syncs.zig`).
    fn heardSync(core: *Core, comptime effect: M.Effect, request: *const Rt.Request, ended: syncs_file.Ended) !void {
        if (comptime effect != .@"Git.SyncIssues" and effect != .@"Git.Answer") return;
        try core.git.syncs.heard(core.git.w(), .{ .call = request.call.id, .step = request.step }, ended);
    }

    /// The question of each kind, which a round of an exploration may aim a command that talks
    /// to a remote at (`commands.Aim`).
    pub const Aim = executor.Aim;
    pub const aims = executor.aims;

    pub fn calls(core: *Core, held: []const Rt.InTurn) !void {
        return world_file.handCalls(&core.git, held);
    }

    /// The world begins from `seed`, and where the core speaks every language, the app core speaks
    /// the seed's from its first message.
    pub fn begin(core: *Core, seed: u64) !void {
        if (core.alone) |alone| {
            const language = languageOf(seed);
            begun_in = language;
            core.speaks = .of(language, alone);
            core.app.shared.language = language;
        }
        return world_file.begin(&core.git, seed);
    }

    pub fn left(
        core: *Core,
        a: Allocator,
        comptime effect: M.Effect,
        job: *S.Job,
        failure: S.Rt.OpError,
        random: std.Random,
    ) !void {
        const request = @field(job.request.effect.?, @tagName(effect));
        try world_file.heard(&core.git, effect, job.request.call.id, job.request.subject, request, null);
        try core.heardSync(effect, job.request, .{ .failed = failure.name });
        return executor.leaveWork(&core.git, a, effect, job, failure, random);
    }

    pub fn candidates(
        core: *Core,
        a: Allocator,
        place: S.Place,
        field: []const u8,
        window: ?*const Rt.OpenWindow,
    ) !?uim.sim.Candidates {
        return world_file.candidates(&core.git, a, place, field, if (window) |w| w.id else null);
    }

    pub fn disturb(core: *Core, a: Allocator, random: std.Random) !S.Disturbed {
        return outside_file.disturb(&core.git, a, random);
    }

    /// The changes from outside a script names (`outside.Change`).
    pub const Change = outside_file.Change;

    pub fn disturbAs(core: *Core, a: Allocator, change: Change) !S.Disturbed {
        return outside_file.disturbAs(&core.git, a, change);
    }

    pub fn post(
        core: *Core,
        a: Allocator,
        comptime source: M.Source,
        request: M.SourceRequestOf(source),
        run: u64,
        random: std.Random,
    ) !?S.Posted {
        return outside_file.post(&core.git, a, source, request, run, random);
    }

    /// GitDesk's properties of a step, from the picture the check before saw to this one: a
    /// history of a branch not checked out, a comparison and a diff show what they showed before,
    /// or what git gave since (`checkStep` of fake_git/world.zig).
    pub fn checkStep(
        core: *Core,
        sim: *const S.Simulator,
        before: *const Rt.Shown,
        after: *const Rt.Shown,
        problems: *uim.sim.Problems,
    ) !void {
        return world_file.checkStep(&core.git, sim.quiet(), before, after, problems);
    }

    /// Each window that shows a view is held to the world, with the model of its own.
    pub fn check(core: *Core, sim: *const S.Simulator, shown: *const Rt.Shown, problems: *uim.sim.Problems) !void {
        // What the measures are held against, which the simulator reads after this check.
        core.rows = 0;
        for (shown.windows) |*window| for (window.stack) |*open| {
            core.rows += rowsOf(open.view_model);
        };
        // The app's log keeps its entries, up to its bound, whatever is shown, to list them as the
        // window Log opens: each counts as a row (src/app/log.zig).
        core.rows += core.app.shared.log.len();
        for (core.app.windows.values()) |model| {
            const h = &model.history;
            for ([_]*const gitdesk_app.CommitList{ &h.commits, &h.branch_commits, &h.ahead, &h.behind }) |list| {
                if (list.get()) |commits| core.rows += commits.len;
            }
            if (model.selection.diff.get()) |diff| for (diff.hunks) |hunk| {
                core.rows += 1 + hunk.lines.len;
            };
        }
        // Once every message was handled, the newest time the world gave reached the core where
        // the run it was posted for is on still: the runtime refuses a post only for a run that is
        // off, and turns no run on again under its id.
        const delivered: outside_file.Delivered = if (!sim.settled())
            .waiting
        else if (core.git.minute_run) |run|
            if (core.runtime.runOf(run) != null) .newest else .handled
        else
            .handled;
        const in_turn = core.runtime.calls(problems.arena);
        // What the last message did to the notice that the issues were not synced (`syncs.zig`).
        try core.git.syncs.take(core.git.w(), core.app, core.runtime, in_turn, &core.git.superseded);
        for (shown.windows) |*window| {
            if (window.top() == null) continue;
            const state = switch (core.runtime.stateOfWindow(window.id).*) {
                inline else => |of_kind| of_kind,
            };
            // GitDesk's quit asks nothing, so one the app decides is never withdrawn: a call
            // that ends meanwhile follows no target, as one the quit stops follows none.
            const ending = window.closing or shown.quit != .none;
            try world_file.check(
                &core.git,
                sim.quiet(),
                delivered,
                ending,
                window,
                shown.running,
                state,
                in_turn,
                core.runtime,
                problems,
            );
            // A window that closes, or an app that quits, gives up a sync's question unasked.
            if (ending) continue;
            if (core.app.windows.get(window.id)) |model| try core.git.syncs.check(window.id, model, problems);
        }
        // The menu of a row is of a row that is there: a file of commits that a view under it
        // lists, a change the status the window holds has, a commit the history lists, or rows of
        // the diff a view under it shows. Nothing moves while the window waits for a blocking
        // call, such as the one an item of the menu started, which closes it as it ends, nor in a
        // window that closes or while the app quits.
        for (shown.windows) |*window| {
            if (shown.blocking(window.id) != null or window.closing or shown.quit != .none) continue;
            try core.rowMenus(window, problems);
        }
        // A window that shows a repository shows the one its params name: what a clone, a create or
        // an add made, its window takes for its own (ADR 0239).
        for (shown.windows) |*window| if (window.kind == .Repository) {
            const model = core.app.windows.get(window.id) orelse continue;
            const shows = model.current.get() orelse continue;
            const named = window.params.Repository.repository orelse "none";
            if (!std.mem.eql(u8, shows, named)) try problems.add("a window of {s} shows {s}", .{ named, shows });
        };
        // A tag that waits for a push in the model waits in the saved state too, which keeps one
        // deleted outside until its next write, while no effect is in flight (ADR 0253).
        if (sim.quiet()) for (core.app.shared.tags_to_push.get() orelse &.{}) |held| for (held.tags) |tag| {
            if (!commands_file.waitsToPush(&core.git, held.repository, tag)) try problems.add(
                "the tag {s} of {s} waits for a push, which the saved state lacks",
                .{ tag, held.repository },
            );
        };
        // A branch pinned in the model is pinned in the saved state too, which keeps one deleted
        // outside until its next write, while no effect is in flight (ADR 0293).
        if (sim.quiet()) for (core.app.shared.pinned_branches.get() orelse &.{}) |held| for (held.branches) |branch| {
            if (!commands_file.isPinned(&core.git, held.repository, branch)) try problems.add(
                "the branch {s} of {s} is pinned, which the saved state lacks",
                .{ branch, held.repository },
            );
        };
        // Two windows never show one repository (ADR 0236).
        const open = core.app.windows.values();
        for (open, 0..) |w, i| for (open[i + 1 ..]) |other| {
            const mine = w.current.get() orelse continue;
            const theirs = other.current.get() orelse continue;
            if (std.mem.eql(u8, mine, theirs)) try problems.add("two windows show {s}", .{mine});
        };
        // A German session shows no word English's texts have and German's lack, but in a value the
        // world made.
        switch (core.speaks) {
            .english => {},
            .german => |alone| try alone.check(core.gpa, &core.clean, core.runtime, shown, problems),
        }
    }
};

/// An allocator that counts the bytes it holds of its parent's. It resizes nothing in place, so
/// that what it holds is what the messages asked for, whatever its parent can do: an arena of the
/// app core (`Held`) that can't grow its block in place takes another, half again as large, and
/// whether its parent can grow a block depends on what else it holds, the pages mapped beside a
/// large block among them, which the threads of other seeds change.
const Counted = struct {
    parent: Allocator,
    held: u64 = 0,

    fn allocator(c: *Counted) Allocator {
        return .{ .ptr = c, .vtable = &vtable };
    }

    const vtable: Allocator.VTable = .{
        .alloc = alloc,
        .resize = Allocator.noResize,
        .remap = Allocator.noRemap,
        .free = free,
    };

    fn of(p: *anyopaque) *Counted {
        return @ptrCast(@alignCast(p));
    }

    fn alloc(p: *anyopaque, len: usize, alignment: std.mem.Alignment, ret: usize) ?[*]u8 {
        const c = of(p);
        const out = c.parent.rawAlloc(len, alignment, ret) orelse return null;
        c.held += len;
        return out;
    }

    fn free(p: *anyopaque, memory: []u8, alignment: std.mem.Alignment, ret: usize) void {
        const c = of(p);
        c.parent.rawFree(memory, alignment, ret);
        c.held -= memory.len;
    }
};

/// The rows a value of a view model shows: the items of each list it holds, every slice but a
/// text, and the rows of each item. A list of commits, a diff and the entries of the log count
/// none: they are counted where the window's history keeps the commits, its selection the diff
/// and the app its log (`Core.windowsAndRows`), once whether a window shows them or not.
fn rowsOf(x: anytype) u64 {
    const T = @TypeOf(x);
    const t = gitdesk_app.t;
    if (T == t.CommitList or T == t.DiffView or T == t.LogModel) return 0;
    switch (@typeInfo(T)) {
        .pointer => |p| switch (p.size) {
            .slice => {
                if (p.child == u8) return 0;
                var n: u64 = x.len;
                for (x) |item| n += rowsOf(item);
                return n;
            },
            .one => return switch (@typeInfo(p.child)) {
                .@"fn", .@"opaque" => 0,
                else => rowsOf(x.*),
            },
            else => return 0,
        },
        .optional => return if (x) |value| rowsOf(value) else 0,
        .@"struct" => |s| {
            var n: u64 = 0;
            inline for (s.field_names) |name| n += rowsOf(@field(x, name));
            return n;
        },
        .@"union" => |u| {
            if (u.tag_type == null) return 0;
            switch (x) {
                inline else => |value| return rowsOf(value),
            }
        },
        .array => {
            var n: u64 = 0;
            for (x) |item| n += rowsOf(item);
            return n;
        },
        else => return 0,
    }
}

/// Makes the cores of a simulation, each with the allocator the simulator hands it.
pub const Maker = struct {
    /// The points no round can reach, by what the app core does: an exploration takes them as
    /// settled, and a round that reaches one is a violation
    /// (docs/adr/index.md#0205).
    /// A merge, a cherry-pick, a finish of git-flow, a save of the board's columns and a save of the
    /// mirrors check their form again as their request is built, but each is made from its dialog
    /// only by a submit that needs the form valid, in the same message and on the same model, or by
    /// an action that submits no form: no confirmation comes between. So is a
    /// new issue, made from its sheet by a submit that needs the form valid, and a comment, written
    /// by an action that needs it valid; a close and a reopen of an issue are offered only while the
    /// issue selected is in the other state, which their request checks again in the same message.
    /// The identity is the last step of the start, which reads no status: its call ends with it, so
    /// no report of it comes once the call went on. So is the look for the repository of a folder
    /// or a URL from outside the one step of its call, and the trust of a folder git refused as
    /// another user's
    /// (docs/adr/0236-a-machine-has-windows-and-a-repository-opens-in-its-own.md).
    /// The windows About and Keyboard Shortcuts start with their view and offer only to close it,
    /// and an app action acts in no window: no call of them runs, so no close of them waits for one.
    /// A commit's menu shares its conditions with the menu bar
    /// (docs/adr/0267-an-action-takes-what-the-app-core-gives-it.md): it opens only while no commit
    /// is being moved, and no move starts under it, so the reasons the menu bar gives for a move are
    /// never the menu's. Those for no commit selected are, where the menu is of one of several
    /// commits selected (test/journey_history.zig, "a commit's menu offers the items of one commit
    /// alone while one is selected"), but that of Save as Patch…, which acts on the selection and
    /// reads the menu's own commit, which it always has. The menu of an entry of the reflog shares
    /// the menu bar's conditions of Reset to Entry and Create Branch from Entry too, and holds its
    /// entry's commit as its param, so it never says no entry is named.
    /// The machine's relations rule out the reasons of HEAD off a branch in Stashed Changes, and
    /// that of no change in the menu of a changed file, which are no points
    /// (docs/adr/0284-a-machine-says-how-values-of-its-state-go-together.md). The menu of a file
    /// of commits requires a file of a commit the history lists, and a comparison lists another
    /// branch's on a branch without a commit, so it gives that branch's reasons
    /// (test/journey_history.zig, "on a branch without a commit, the menu of a file of a compared
    /// commit …"). Open in Diff Tool is a global action whose condition holds only where a file of
    /// the working tree or of a commit is selected, so it is never sent under the menu of a file of a
    /// stash or of a tree, which has nothing to be compared with (test/journey_menu_bar.zig, "compare").
    /// The conditions of the items of files, `hasPath`, `fileForDiffTool` and `hasFiles`, read a
    /// path, which the machine can't try, so it counts each of their reasons as given in each view
    /// that has such an item; but every one of those views shows a repository, which is open there;
    /// a menu of a file of the stash, of a commit or of a tree and the gutter's menu hold their file
    /// as their param, which their items act on; a changed file's menu is never of no file; and the
    /// changes, the history, their files' menus and the gutter's, which shows a diff of the working
    /// tree or of a commit alone, have something to compare, where a menu of a file of the stash or
    /// of a tree, which has nothing, says so before any other reason.
    pub const never = [_]S.Point{
        .{ .reason = .{ .view = .ChangesView, .reason = .{ .hasPath = .noRepository } } },
        .{ .reason = .{ .view = .ChangesView, .reason = .{ .fileForDiffTool = .noRepository } } },
        .{ .reason = .{ .view = .ChangesView, .reason = .{ .fileForDiffTool = .notCompared } } },
        .{ .reason = .{ .view = .ChangesView, .reason = .{ .hasFiles = .noRepository } } },
        .{ .reason = .{ .view = .HistoryView, .reason = .{ .hasPath = .noRepository } } },
        .{ .reason = .{ .view = .HistoryView, .reason = .{ .fileForDiffTool = .noRepository } } },
        .{ .reason = .{ .view = .HistoryView, .reason = .{ .fileForDiffTool = .notCompared } } },
        .{ .reason = .{ .view = .StashView, .reason = .{ .hasPath = .noRepository } } },
        .{ .reason = .{ .view = .FilesView, .reason = .{ .hasPath = .noRepository } } },
        .{ .reason = .{ .view = .ChangedFileContextMenu, .reason = .{ .hasPath = .noRepository } } },
        .{ .reason = .{ .view = .ChangedFileContextMenu, .reason = .{ .fileForDiffTool = .noRepository } } },
        .{ .reason = .{ .view = .ChangedFileContextMenu, .reason = .{ .fileForDiffTool = .notCompared } } },
        .{ .reason = .{ .view = .ChangedFileContextMenu, .reason = .{ .hasFiles = .noRepository } } },
        .{ .reason = .{ .view = .ChangedFileContextMenu, .reason = .{ .hasFiles = .noFile } } },
        .{ .reason = .{ .view = .StashFileContextMenu, .reason = .{ .hasPath = .noRepository } } },
        .{ .reason = .{ .view = .StashFileContextMenu, .reason = .{ .hasPath = .notOne } } },
        .{ .reason = .{ .view = .StashFileContextMenu, .reason = .{ .fileForDiffTool = .noRepository } } },
        .{ .reason = .{ .view = .StashFileContextMenu, .reason = .{ .fileForDiffTool = .notOne } } },
        .{ .reason = .{ .view = .StashFileContextMenu, .reason = .{ .fileForDiffTool = .noTool } } },
        .{ .reason = .{ .view = .CommittedFileContextMenu, .reason = .{ .hasPath = .noRepository } } },
        .{ .reason = .{ .view = .CommittedFileContextMenu, .reason = .{ .hasPath = .notOne } } },
        .{ .reason = .{ .view = .CommittedFileContextMenu, .reason = .{ .fileForDiffTool = .noRepository } } },
        .{ .reason = .{ .view = .CommittedFileContextMenu, .reason = .{ .fileForDiffTool = .notOne } } },
        .{ .reason = .{ .view = .CommittedFileContextMenu, .reason = .{ .fileForDiffTool = .notCompared } } },
        .{ .reason = .{ .view = .TreeFileContextMenu, .reason = .{ .hasPath = .noRepository } } },
        .{ .reason = .{ .view = .TreeFileContextMenu, .reason = .{ .hasPath = .notOne } } },
        .{ .reason = .{ .view = .TreeFileContextMenu, .reason = .{ .fileForDiffTool = .noRepository } } },
        .{ .reason = .{ .view = .TreeFileContextMenu, .reason = .{ .fileForDiffTool = .notOne } } },
        .{ .reason = .{ .view = .TreeFileContextMenu, .reason = .{ .fileForDiffTool = .noTool } } },
        .{ .reason = .{ .view = .DiffGutterContextMenu, .reason = .{ .hasPath = .noRepository } } },
        .{ .reason = .{ .view = .DiffGutterContextMenu, .reason = .{ .hasPath = .notOne } } },
        .{ .reason = .{ .view = .DiffGutterContextMenu, .reason = .{ .fileForDiffTool = .noRepository } } },
        .{ .reason = .{ .view = .DiffGutterContextMenu, .reason = .{ .fileForDiffTool = .notOne } } },
        .{ .reason = .{ .view = .DiffGutterContextMenu, .reason = .{ .fileForDiffTool = .notCompared } } },
        .{ .reason = .{ .view = .ReflogEntryContextMenu, .reason = .{ .canResetToEntry = .noEntry } } },
        .{ .reason = .{ .view = .ReflogEntryContextMenu, .reason = .{ .canBranchFromEntry = .noEntry } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .oneCommitSelected = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .oneCommitOfCurrentSelected = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .canCherryPick = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .commitHasTag = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .commitIsHead = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .canResetToCommit = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .commitIsNotHead = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .canBranchFromCommit = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .canEditMessage = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .canCommitFixup = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .canAutosquash = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .canSquashSelected = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .commitNotMerge = .moving } } },
        .{ .reason = .{ .view = .CommitContextMenu, .reason = .{ .commitNotMerge = .notOne } } },
        .{ .action = .{ .view = .StashFileContextMenu, .action = .@"file.openInDiffTool" } },
        .{ .action = .{ .view = .TreeFileContextMenu, .action = .@"file.openInDiffTool" } },
        .{ .op_error = .{ .op = .@"Op.Merge", .@"error" = .@"Form.Invalid" } },
        .{ .op_error = .{ .op = .@"Op.CherryPick", .@"error" = .@"Form.Invalid" } },
        .{ .op_error = .{ .op = .@"Op.FinishGitFlowBranch", .@"error" = .@"Form.Invalid" } },
        .{ .op_error = .{ .op = .@"Op.EditWorkflowStates", .@"error" = .@"Form.Invalid" } },
        .{ .op_error = .{ .op = .@"Op.EditMirrors", .@"error" = .@"Form.Invalid" } },
        .{ .op_error = .{ .op = .@"Op.CreateIssue", .@"error" = .@"Form.Invalid" } },
        .{ .op_error = .{ .op = .@"Op.CommentOnIssue", .@"error" = .@"Form.Invalid" } },
        .{ .op_error = .{ .op = .@"Op.CloseIssue", .@"error" = .@"Input.Invalid" } },
        .{ .op_error = .{ .op = .@"Op.ReopenIssue", .@"error" = .@"Input.Invalid" } },
        .{ .stale = .@"Git.Identity" },
        .{ .stale = .@"Git.Locate" },
        .{ .stale = .@"Git.Trust" },
        .{ .closing = .About },
        .{ .closing = .KeyboardShortcuts },
    };

    /// The places the exploration goes on from beside those its rounds find (test/scripts.zig).
    pub const scripts = @import("scripts.zig").all;

    /// The histories of the ordinary state its cores share, if they share them: each core then
    /// makes a history no core of the maker made before.
    histories: ?*world_file.Histories = null,
    /// The words English's texts have and German's lack, given which its cores speak the language
    /// of their world's seed, and a German one is held to them; English alone without.
    alone: ?*const EnglishAlone = null,

    pub fn make(maker: *const Maker, gpa: Allocator) !*Core {
        return Core.createSharing(gpa, maker.histories, maker.alone);
    }
};
