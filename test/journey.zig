//! Drives GitDesk's app core through `uim.Runtime(M)` with no host: a test
//! sends an action, checks each effect its call asks for, resolves it with a
//! prepared result, and checks the view, the view model and the state. The
//! test is the shell and the executors.
//!
//! A counter of the simulator's listens to each journey's runtime (`S.Counter`), and counts the
//! points of the machine the journey reaches: a journey adds them to `reached` as it ends, which
//! the coverage test of the exploration holds beside what the exploration reached
//! (test/simulation_test.zig), and the test of the journeys beside the machine's points
//! (test/rounds_alone.zig).

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const gitdesk_app = @import("gitdesk_app");
pub const App = gitdesk_app.App;
pub const Window = gitdesk_app.Window;
pub const M = gitdesk_app.M;
pub const t = gitdesk_app.t;
pub const Rt = gitdesk_app.Rt;
pub const S = uim.sim.Simulation(M);
const must = uim.must;
const invariants = @import("gitdesk_invariants.zig");

/// The points the journeys of this process reached, each added as it ends.
pub var reached: S.PointSet = .{};

/// What records the session of each journey while it is set (test/follow_test.zig).
pub var recording: ?Recording = null;

/// Told of a journey's runtime as it is made, before its first message, with what its app core
/// was created with; and as the journey ends, before its runtime goes.
pub const Recording = struct {
    ptr: *anyopaque,
    begin: *const fn (ptr: *anyopaque, rt: *Rt, given: App.Given) void,
    end: *const fn (ptr: *anyopaque, rt: *Rt) void,
};

/// Is the test `name` a journey: one of a file `journey_*.zig`?
pub fn isJourney(name: []const u8) bool {
    return std.mem.startsWith(u8, name, "journey_");
}

/// The points the journeys of the test binary reach, added to `out`, and how many journeys ran:
/// each journey is run (`run`). The points are those of the journeys of the same build, never of
/// a list another build left.
pub fn reachAll(out: *S.PointSet) !usize {
    const ran = try run(@import("builtin").test_functions, Unhooked{});
    out.add(&reached);
    return ran;
}

/// The hook of a run that follows no journey.
pub const Unhooked = struct {
    pub fn after(_: Unhooked, _: []const u8) !void {}
};

/// Runs each journey of `tests`, as its own test runs it, and fails, naming the first that
/// fails; its points go to `reached`. `hook.after(name)` is called after each journey that ran,
/// and may fail the run. How many ran.
pub fn run(tests: []const std.builtin.TestFn, hook: anytype) !usize {
    var ran: usize = 0;
    for (tests) |test_fn| {
        if (!isJourney(test_fn.name)) continue;
        test_fn.func() catch |e| switch (e) {
            error.SkipZigTest => continue,
            else => {
                std.debug.print("the journey {s} failed: {t}\n", .{ test_fn.name, e });
                return e;
            },
        };
        try hook.after(test_fn.name);
        ran += 1;
    }
    return ran;
}

/// A window of a repository, as a hook of a window's model is handed it: the model reads nothing
/// of it.
pub const window_ref: M.WindowRef = .{ .id = 1, .window = .{ .Repository = .{} } };

/// The live state as a journey reads it: the app's, and that of the window the journey follows.
pub const State = struct {
    app: t.App,
    settings: t.StateSettings,
    window: t.WindowState,
    repo: t.Repo,
    selection: t.Selection,
    history: t.History,
    filter: t.Filter,
};

/// The app's actions, which every view takes: the close of the window, and those of the machine's
/// `app`, as it lists them. `Journey.sendAppAction` sends each.
pub const app_actions = blk: {
    var list: [M.definition.app.len + 1]M.Action = undefined;
    list[0] = .@"window.close";
    for (M.definition.app, list[1..]) |action, *out| out.* = @field(M.Action, @tagName(action.name));
    break :blk list;
};

/// The repository the journeys start in.
pub const demo = "/r/demo";
/// The URL of `demo`'s origin.
pub const demo_url = "https://example.com/ada/demo.git";
/// The repository whose folder is gone that the saved state of `Journey.savedMissing` keeps.
pub const gone = "/r/gone";

/// A status's changes where the working tree is clean.
pub const no_changes: []const t.Change = &.{};

/// The conflict of a status where both sides modified `app.js`.
pub const app_js_conflicted: []const t.Conflict = &.{.{ .path = "app.js", .head = .modified, .incoming = .modified }};

/// The files of a stash or of commits that modify `app.js`.
pub const app_js_modified: []const t.ChangedFile = &.{.{ .path = "app.js", .kind = .modified }};

/// Two authors of commits and of issues.
pub const ada: t.Author = .{ .name = "Ada Lovelace", .email = "ada@example.com", .time = 1794839400, .offset = 60 };
pub const grace: t.Author = .{ .name = "Grace Hopper", .email = "grace@example.com", .time = 1794839500 };

/// `author` as writing at `time`, in the zone `offset`, in minutes east of UTC.
pub fn authoredAt(author: t.Author, time: i64, offset: i16) t.Author {
    return .{ .name = author.name, .email = author.email, .time = time, .offset = offset };
}

/// The published branches of a status while main is not on the remote.
pub const main_unpublished: []const []const u8 = &.{"feature-x"};

/// origin's branches: `feature-x` and `main`, each tracked by the local branch of its name, and
/// `topic`, which none tracks.
pub const with_topic: []const t.RemoteBranchInfo = &.{
    .{ .remote = "origin", .branch = "feature-x", .trackedBy = "feature-x" },
    .{ .remote = "origin", .branch = "main", .head = true, .trackedBy = "main" },
    .{ .remote = "origin", .branch = "topic" },
};

/// What the app core is created with where the app ships the command line tool.
pub const with_command_line_tool: App.Given = blk: {
    var given: App.Given = .every(started);
    given.command_line_tool = .{ .tool = "/Applications/GitDesk.app/Contents/Helpers/gitdesk", .link = "/x/gitdesk" };
    break :blk given;
};

/// The lines of `app.js`'s one hunk: a, then "let b = 1;" replaced by "let b = 3;", then d. Its
/// rows, from 1: the header, a, -let b = 1;, +let b = 3;, d.
pub const app_js_lines: []const t.DiffLine = &.{
    .{ .kind = .context, .oldLine = 1, .newLine = 1, .text = "a" },
    .{ .kind = .removed, .oldLine = 2, .text = "let b = 1;" },
    .{ .kind = .added, .newLine = 2, .text = "let b = 3;" },
    .{ .kind = .context, .oldLine = 3, .newLine = 3, .text = "d" },
};

/// The diff of the changed `app.js`, of one hunk of `app_js_lines`.
pub const app_js_diff: t.LoadedDiff = .{ .path = "app.js", .hunks = &.{.{
    .header = "@@ -1,3 +1,3 @@",
    .oldStart = 1,
    .oldLines = 3,
    .newStart = 1,
    .newLines = 3,
    .lines = app_js_lines,
}} };

/// The stashes of a repository where `main`, checked out, has the stash GitDesk made on it: an hour
/// before the journeys start.
pub const main_stash: []const t.StashEntry = &.{stashOf("main", true)};

/// The stashes of a repository where `feature-x`, checked out, has the stash GitDesk made on it.
pub const feature_x_stash: []const t.StashEntry = &.{stashOf("feature-x", true)};

/// The sha of the stash GitDesk makes in a journey, and what `git stash push` answers with it.
pub const stash_sha = "5a5a5a5a";
pub const made_stash: t.Stashed = .{ .made = stash_sha };

/// The stash GitDesk made on `branch`, the newest, an hour before the journeys start; `of_branch`
/// where `branch` is checked out.
pub fn stashOf(branch: []const u8, of_branch: bool) t.StashEntry {
    return .{
        .sha = stash_sha,
        .place = "refs/stash@{0}",
        .message = null,
        .branch = branch,
        .date = @divExact(started, std.time.ms_per_s) - std.time.s_per_hour,
        .ofBranch = of_branch,
    };
}

/// When the shell of a journey started the core, in UTC, in milliseconds since 1970-01-01 00:00
/// UTC: 2026-12-01 00:00, two weeks after the commits of the journeys, whose times it words by
/// their dates until a minute passes.
pub const started: i64 = 1796083200 * std.time.ms_per_s;

/// The git the journeys run, and a version of it new enough.
pub const git_program = "/usr/bin/git";
pub const new_git: t.Version = .{ .major = 2, .minor = 54, .patch = 0 };

/// Visual Studio Code, a program the shell finds, as a diff or a merge tool.
pub const vscode: t.Program = .{ .id = "vscode", .name = "Visual Studio Code" };

/// The diff the changes view shows with its rows: the case `lines` of its diff area.
pub fn linesOf(model: t.ChangesModel) !t.DiffView {
    return switch (model.diff) {
        .lines => |diff| diff,
        else => error.TestExpectedLines,
    };
}

pub const Options = struct {
    /// The version of `git_program`.
    git: t.Version = new_git,
    welcome_completed: bool = true,
    /// Start without a repository.
    blank: bool = false,
    /// The status of `demo`; `Journey.status(.{})` if null.
    status: ?t.Status = null,
    /// The issues `demo` keeps, which its window reads after its status.
    issues: t.Issues = .{},
    /// The settings the saved state holds.
    settings: t.StateSettings = .{},
    /// How the saved state says diffs are shown.
    diff: t.DiffSettings = .{ .layout = .unified, .hideWhitespace = false },
    /// How the saved state says the history lists its commits.
    history: t.HistoryOptions = .{},
    aliases: []const t.RepositoryAlias = &.{},
    /// The URLs of the default remotes the saved state keeps: that of `demo`'s origin, as its status
    /// reads it, so a start saves none.
    remote_urls: []const t.RepositoryUrl = &.{.{ .repository = demo, .url = demo_url }},
    /// The repositories the saved state keeps, `demo` among them; `demo` alone if null.
    repositories: ?[]const []const u8 = null,
    /// The repositories the saved state says have another of their worktrees open.
    worktrees: []const t.RepositoryWorktree = &.{},
    /// The tags the saved state says wait for a push.
    tags_to_push: []const t.RepositoryTags = &.{},
    /// The branches the saved state says are pinned.
    pinned_branches: []const t.RepositoryBranches = &.{},
    /// The groups of the repositories the saved state keeps.
    repository_groups: []const t.RepositoryGroup = &.{},
    /// How the saved state says the windows of its repositories lay out their issues.
    issues_layouts: []const t.WindowIssuesLayout = &.{},
    /// The branch a new repository starts on that git's global config names, if any.
    new_repository_branch: ?[]const u8 = null,
    /// How git's global config signs.
    signing: t.Signing = .{},
    /// What the app core is created with: a shell that can do every case, unless a journey of what
    /// a shell can do says otherwise (ADR 0175).
    given: App.Given = .every(started),
};

/// A status snapshot without its version: `demo` with two changed files and two pushed commits.
pub const Over = struct {
    repository: ?[]const u8 = demo,
    tip: t.Tip = .branch,
    branch: []const u8 = "main",
    defaultBranch: []const u8 = "main",
    branches: []const []const u8 = &.{ "main", "feature-x" },
    published: []const []const u8 = &.{ "main", "feature-x" },
    remote: bool = true,
    remoteName: ?[]const u8 = "origin",
    ahead: u32 = 0,
    behind: u32 = 0,
    unpushedTags: u32 = 0,
    tags: []const []const u8 = &.{},
    goneTags: []const []const u8 = &.{},
    gonePinned: []const []const u8 = &.{},
    branchTips: []const t.BranchTip = &.{},
    lastFetched: ?i64 = null,
    pullRebases: bool = false,
    changes: []const t.Change = &.{
        .{ .path = "app.js", .kind = .modified },
        .{ .path = "notes.txt", .kind = .untracked },
    },
    stashes: []const t.StashEntry = &.{},
    operation: ?t.Operation = null,
    editing: bool = false,
    patchNotApplied: bool = false,
    patch: ?[]const u8 = null,
    rebasedBranch: ?[]const u8 = null,
    mergedBranch: ?[]const u8 = null,
    conflicts: []const t.Conflict = &.{},
    resolved: []const []const u8 = &.{},
    commits: []const t.CommitInfo = &.{
        .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{} },
        .{ .sha = "a1", .summary = "Initial commit", .pushed = true, .tags = &.{} },
    },
    order: t.CommitOrder = .date,
    totalCommits: u32 = 2,
    worktrees: []const t.WorktreeInfo = &.{},
    submodules: []const t.SubmoduleInfo = &.{},
    /// origin's branches, each tracked by the local branch of its name, `main` its HEAD's.
    remoteBranches: []const t.RemoteBranchInfo = &.{
        .{ .remote = "origin", .branch = "feature-x", .trackedBy = "feature-x" },
        .{ .remote = "origin", .branch = "main", .head = true, .trackedBy = "main" },
    },
    /// origin, which `feature-x` and `main` track.
    remotes: []const t.RemoteInfo = &.{.{
        .name = "origin",
        .url = demo_url,
        .trackedBy = &.{ "feature-x", "main" },
    }},
    branchCounts: []const t.BranchCount = &.{},
    commitTemplate: ?[]const u8 = null,
    lfsPatterns: []const []const u8 = &.{},
    gitFlow: ?t.GitFlow = null,
};

/// An effect a call asked for.
const Asked = struct {
    id: u64,
    op: M.Operation,
    effect: M.Effect,
};

pub const Journey = struct {
    /// What the app core and the journey allocate with (`freedTraps`).
    safe: std.heap.SafeAllocator,
    gpa: Allocator,
    arena: std.heap.ArenaAllocator,
    /// The app core, of every window.
    core: *App,
    /// The model of the window the journey follows (`window`), or of no window.
    app: *Window,
    rt: *Rt,
    /// The window the journey follows: the one in front, as a person sees it; null with none.
    window: ?u64 = null,
    /// What the last message led to, as the event of the window in front reads it, the shape of
    /// the event of a machine of one window (`Rt.One`).
    ev: Rt.One.Event = .waiting,
    /// The last event shown, whole: every window.
    last: ?*const Rt.Shown = null,
    /// The effects asked for since `expectSteps` read them last.
    asked: std.ArrayList(Asked) = .empty,
    /// The step of the last effect each call asked for, by the id of the call: what an executor
    /// reports under.
    handed: std.AutoHashMapUnmanaged(u64, u32) = .empty,
    /// Counts the status snapshots, as an executor does.
    version: u64 = 0,
    /// Counts the points the journey reaches.
    counter: S.Counter,
    /// The rows of the diff each window showed last (`checkRows`).
    rows_shown: Kept(RowsShown) = .{},
    /// The commits of the history each window showed last (`checkLists`).
    commits_shown: Kept(CommitsShown) = .{},
    /// The sidebar each window showed last (`checkLists`).
    sidebars_shown: Kept(SidebarShown) = .{},
    /// Set by a journey that shows `Internal` or `Result.Invalid` on purpose: else an event that
    /// shows one, as the error of a window or in its notice, ends the journey (`checkShown`).
    expects_internal: bool = false,

    /// What each window showed last of `T`, by the window's id, each in an arena of its own: `T`'s
    /// `since(next, before)` holds what a window shows to what it showed before.
    fn Kept(comptime T: type) type {
        return struct {
            const Self = @This();
            const Entry = struct { arena: std.heap.ArenaAllocator, shown: T };

            windows: std.AutoHashMapUnmanaged(u64, Entry) = .empty,

            /// Keeps `next`, made in `arena`, as what the window `id` showed last, once `since`
            /// held it to what the window showed before; the arena of that is freed.
            fn keep(kept: *Self, gpa: Allocator, id: u64, arena: std.heap.ArenaAllocator, next: T) void {
                const entry = must(kept.windows.getOrPut(gpa, id));
                if (entry.found_existing) {
                    next.since(entry.value_ptr.shown);
                    entry.value_ptr.arena.deinit();
                }
                entry.value_ptr.* = .{ .arena = arena, .shown = next };
            }

            fn deinit(kept: *Self, gpa: Allocator) void {
                var each = kept.windows.valueIterator();
                while (each.next()) |entry| entry.arena.deinit();
                kept.windows.deinit(gpa);
            }
        };
    }

    /// The rows of both lists of the diff a window showed, in a view, and their `rowsKey`.
    const RowsShown = struct {
        view: M.View,
        key: u64,
        lines: []const M.Item,
        pairs: []const M.Item,
        words: []const M.Item,

        fn since(next: RowsShown, before: RowsShown) void {
            if (before.view != next.view or before.key != next.key) return;
            if (!uim.typed.eql(before.lines, next.lines) or !uim.typed.eql(before.pairs, next.pairs) or
                !uim.typed.eql(before.words, next.words))
            {
                std.debug.panic("the rows of the diff of {t} changed, and its rowsKey did not", .{next.view});
            }
        }
    };

    /// The rows of the list `commits` a window's history showed, every one loaded, and their
    /// `rowsKey`.
    const CommitsShown = struct {
        key: u64,
        items: []const M.Item,

        fn since(next: CommitsShown, before: CommitsShown) void {
            if (before.key == next.key and !uim.typed.eql(before.items, next.items)) {
                std.debug.panic("the commits of the history changed, and their rowsKey did not", .{});
            }
        }
    };

    /// The sidebar a window showed, with its `rowsKey`.
    const SidebarShown = struct {
        sidebar: t.Sidebar,

        fn since(next: SidebarShown, before: SidebarShown) void {
            if (before.sidebar.rowsKey == next.sidebar.rowsKey and !sameRows(before.sidebar, next.sidebar)) {
                std.debug.panic("the rows of the sidebar changed, and its rowsKey did not", .{});
            }
        }
    };

    /// A session that has loaded its state: in `ChangesView` of `demo`, unless `options` say otherwise.
    pub fn start(options: Options) !*Journey {
        const j = try beginWith(options.given);
        errdefer j.destroy();
        try j.load(options);
        j.asked.clearRetainingCapacity();
        return j;
    }

    /// A session whose first call, which loads the app's state, asks for its first step.
    pub fn begin() !*Journey {
        return beginWith(.every(started));
    }

    /// The options of a journey's allocator, under which a read of what the app core freed fails its
    /// journey: what is 192 bytes or more, as each buffer of an arena, is a mapping of its own on
    /// the page allocator, which its free unmaps, so that a read of it after ends the test at the
    /// read; what is smaller is overwritten as it is freed. Leaks are logged, which fails the test,
    /// as under `std.testing.allocator`, whose buckets keep a freed buffer of an arena readable.
    const freedTraps: std.heap.SafeAllocator.Options = .{
        .bucket_size_log2 = 8,
        .check_write_after_free = true,
    };

    fn beginWith(given: App.Given) !*Journey {
        // The journey is allocated apart from its allocator, which it holds.
        const j = try std.heap.page_allocator.create(Journey);
        j.* = .{
            .safe = .init(std.heap.page_allocator, freedTraps),
            .gpa = undefined,
            .arena = undefined,
            .core = undefined,
            .app = undefined,
            .rt = undefined,
            .counter = undefined,
        };
        const gpa = j.safe.allocator();
        j.gpa = gpa;
        j.arena = .init(gpa);
        j.core = App.create(gpa, given);
        j.app = j.core.none;
        j.counter = .init(gpa);
        j.rt = Rt.create(gpa, .of(j.core));
        if (recording) |r| r.begin(r.ptr, j.rt, given);
        j.counter.listen(j.rt);
        j.took(j.rt.start());
        return j;
    }

    /// `ev` as the window in front reads it, which the journey follows from now on.
    pub fn eventOf(j: *Journey, ev: Rt.Event) Rt.One.Event {
        return switch (ev) {
            .rejected => |r| .{ .rejected = r },
            .finished => .finished,
            .failed => |f| .{ .failed = f },
            .shown => |s| {
                j.last = s;
                j.checkShown(s);
                j.checkRows(s);
                j.checkLists(s);
                var front: ?*const Rt.OpenWindow = null;
                for (s.windows) |*w| {
                    if (front == null or w.front > front.?.front) front = w;
                }
                const w = front orelse {
                    j.window = null;
                    j.app = j.core.none;
                    return .waiting;
                };
                j.window = w.id;
                j.app = j.core.ofId(w.id);
                if (w.stack.len == 0) return .waiting;
                const out = must(j.arena.allocator().create(Rt.One.Shown));
                const on_top = w.top().?;
                out.* = .{
                    .stack = w.stack,
                    .@"error" = w.@"error",
                    .form = on_top.form,
                    .actions = w.actions,
                    .withheld = on_top.withheld,
                    .running = s.running,
                    .revision = w.revision,
                    .quit = s.quit,
                    .withdrawn = s.withdrawn,
                };
                return .{ .shown = out };
            },
        };
    }

    /// Holds every window that shows a view to GitDesk's invariants (test/gitdesk_invariants.zig),
    /// after every event of a journey, as the simulation does; and, unless the journey expects one
    /// (`expects_internal`), to showing no `Internal` and no `Result.Invalid`, as the error of the
    /// window or in its notice: each is a fault of the app core, or of the journey's answers.
    fn checkShown(j: *Journey, s: *const Rt.Shown) void {
        var arena: std.heap.ArenaAllocator = .init(j.gpa);
        defer arena.deinit();
        var problems: uim.sim.Problems = .{ .arena = arena.allocator() };
        for (s.windows) |*w| {
            const top_view = w.top() orelse continue;
            const window_state: t.WindowState = switch (j.rt.stateOfWindow(w.id).*) {
                inline else => |of_kind| of_kind,
            };
            must(invariants.check(window_state, top_view.view, w.closing or s.quit != .none, &problems));
            if (j.expects_internal) continue;
            if (w.@"error") |err| if (isFault(err.name))
                must(problems.add("{t} is shown: {s}", .{ err.name, err.cause }));
            const model = j.core.windows.get(w.id) orelse continue;
            const failure = model.notice.get() orelse continue;
            if (isFault(failure.err.name)) must(problems.add("a notice reports {t} of {t}: {s}", .{
                failure.err.name, failure.op, failure.err.cause,
            }));
        }
        if (problems.list.items.len == 0) return;
        for (problems.list.items) |problem| std.debug.print("  {s}\n", .{problem});
        std.debug.panic("the event broke what must hold after every event", .{});
    }

    /// Is `name` an error that shows a fault, of the app core or of what it was handed?
    fn isFault(name: M.Error) bool {
        return name == .Internal or name == .@"Result.Invalid";
    }

    /// Holds `DiffView.rowsKey` to what it says, after every event of a journey: where a window
    /// shows the diff of a view with the same key as the last event that showed one, in the same
    /// view, the rows of both lists, read whole as a shell reads them, are the same as then. A
    /// key that changed says nothing: the rows may be the same.
    fn checkRows(j: *Journey, s: *const Rt.Shown) void {
        for (s.windows) |*w| {
            const view, const diff = diffOfWindow(w) orelse continue;
            var arena: std.heap.ArenaAllocator = .init(j.gpa);
            const a = arena.allocator();
            const all = std.math.maxInt(u32);
            const lines = uim.typed.clone(a, j.rt.slice(a, w.id, .diffLines, 0, all, w.revision) orelse &.{});
            const pairs = uim.typed.clone(a, j.rt.slice(a, w.id, .diffPairs, 0, all, w.revision) orelse &.{});
            const words = uim.typed.clone(a, j.rt.slice(a, w.id, .diffWords, 0, all, w.revision) orelse &.{});
            // The arena moves into what is kept once nothing more is made in it.
            j.rows_shown.keep(j.gpa, w.id, arena, .{
                .view = view,
                .key = diff.rowsKey,
                .lines = lines,
                .pairs = pairs,
                .words = words,
            });
        }
    }

    /// Holds `CommitList.rowsKey` and `Sidebar.rowsKey` to what they say, after every event of a
    /// journey: where a window's history lists commits with the same key as the last event that
    /// listed some, every row loaded, read whole as a shell reads them, is the same as then; and
    /// where its sidebar has the same key as the last one it showed, so is every row of it but
    /// which area is selected. A key that changed says nothing: the rows may be the same.
    fn checkLists(j: *Journey, s: *const Rt.Shown) void {
        for (s.windows) |*w| {
            const history = mainModel(w, t.HistoryModel);
            if (history) |model| if (model.commits) |list| {
                var arena: std.heap.ArenaAllocator = .init(j.gpa);
                const a = arena.allocator();
                const read = j.rt.slice(a, w.id, .commits, 0, std.math.maxInt(u32), w.revision) orelse &.{};
                const items = uim.typed.clone(a, read);
                // The arena moves into what is kept once nothing more is made in it.
                j.commits_shown.keep(j.gpa, w.id, arena, .{ .key = list.rowsKey, .items = items });
            };
            const sidebar = (chromeOfWindow(w) orelse continue).sidebar;
            var arena: std.heap.ArenaAllocator = .init(j.gpa);
            const copy = uim.typed.clone(arena.allocator(), sidebar);
            j.sidebars_shown.keep(j.gpa, w.id, arena, .{ .sidebar = copy });
        }
    }

    /// Whether the sidebars `x` and `y` have the same rows, whichever area each selects.
    fn sameRows(x: t.Sidebar, y: t.Sidebar) bool {
        if (x.areas.len != y.areas.len) return false;
        for (x.areas, y.areas) |p, q| if (p.area != q.area or !uim.typed.eql(p.badge, q.badge)) return false;
        return uim.typed.eql(x.repository, y.repository) and uim.typed.eql(x.branches, y.branches) and
            uim.typed.eql(x.remoteBranches, y.remoteBranches) and uim.typed.eql(x.worktrees, y.worktrees);
    }

    /// The model of the type `Model` of the view of `w` nearest its bottom that has one.
    fn mainModel(w: *const Rt.OpenWindow, comptime Model: type) ?Model {
        for (w.stack) |*open| switch (open.view_model) {
            inline else => |model| if (comptime @TypeOf(model) == Model) return model,
        };
        return null;
    }

    /// The toolbar's frame of the view of `w` nearest its bottom that has one: that of its area.
    fn chromeOfWindow(w: *const Rt.OpenWindow) ?t.Chrome {
        for (w.stack) |*open| if (chromeOf(open.view_model)) |chrome_of| return chrome_of;
        return null;
    }

    /// The toolbar's frame of the view model `view_model`, a union of the models of the views,
    /// where its model has one.
    fn chromeOf(view_model: anytype) ?t.Chrome {
        switch (view_model) {
            inline else => |model| {
                const Model = @TypeOf(model);
                if (comptime @typeInfo(Model) == .@"struct" and @hasField(Model, "chrome") and
                    @FieldType(Model, "chrome") == t.Chrome) return model.chrome;
                return null;
            },
        }
    }

    /// The view of `w` nearest its top that shows the rows of a diff, and the diff.
    fn diffOfWindow(w: *const Rt.OpenWindow) ?struct { M.View, t.DiffView } {
        var i = w.stack.len;
        while (i > 0) {
            i -= 1;
            const open = &w.stack[i];
            switch (open.view_model) {
                inline else => |model| {
                    const Model = @TypeOf(model);
                    if (comptime @typeInfo(Model) == .@"struct" and @hasField(Model, "diff") and
                        @FieldType(Model, "diff") == t.DiffArea)
                    {
                        switch (model.diff) {
                            .lines => |diff| return .{ open.view, diff },
                            else => return null,
                        }
                    }
                },
            }
        }
        return null;
    }

    /// The windows the last event shown lists, in the order they opened.
    pub fn windows(j: *const Journey) []const Rt.OpenWindow {
        return (j.last orelse return &.{}).windows;
    }

    /// The window `id` of the last event, which the journey need not follow.
    pub fn windowOf(j: *const Journey, id: u64) !*const Rt.OpenWindow {
        for (j.windows()) |*w| if (w.id == id) return w;
        return error.TestExpectedWindow;
    }

    /// Closes the window the journey follows while a call of it runs, and returns its id: it waits
    /// for the call, closing.
    pub fn close(j: *Journey) !u64 {
        const id = j.window.?;
        j.sendIn(id, .@"window.close", {});
        try std.testing.expect((try j.windowOf(id)).closing);
        return id;
    }

    /// Ends the journey: the points it reached go to `reached`.
    pub fn destroy(j: *Journey) void {
        reached.add(&j.counter.reached);
        if (recording) |r| r.end(r.ptr, j.rt);
        j.rt.destroy();
        j.counter.deinit();
        j.core.destroy();
        j.asked.deinit(j.gpa);
        j.handed.deinit(j.gpa);
        j.rows_shown.deinit(j.gpa);
        j.commits_shown.deinit(j.gpa);
        j.sidebars_shown.deinit(j.gpa);
        j.arena.deinit();
        _ = j.safe.deinit();
        std.heap.page_allocator.destroy(j);
    }

    /// The steps of Op.LoadAppState, answered as the executors do with the state `options` say.
    pub fn load(j: *Journey, options: Options) !void {
        try j.loadAs(options, Journey.saved(options));
        // The window a quit saved opens, and reads its repository, then its issues.
        if (!options.blank) {
            try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = options.status orelse j.status(.{}) });
            try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = options.issues });
        }
    }

    /// The steps of Op.LoadAppState up to the windows it opens: git found, `read` as the saved
    /// state, and git's identity Ada's. The windows `read` names wait for their repositories.
    pub fn loadSaved(j: *Journey, read: t.SavedState) !void {
        try j.loadAs(.{}, read);
    }

    /// What `State.Read` reads at a start whose one window is of `gone`, a repository whose folder
    /// is gone, which the saved state keeps before `demo`.
    pub fn savedMissing() t.SavedState {
        var read = Journey.saved(.{});
        read.repositories = &.{ gone, demo };
        read.windows = &.{gone};
        return read;
    }

    /// The start of `read`, whose one window is of a repository whose folder is gone
    /// (`savedMissing`): the window reads its status, which fails as the executor finds the folder
    /// gone (ADR 0165), and shows `MissingRepositoryView`.
    pub fn startMissing(j: *Journey, read: t.SavedState) !void {
        try j.loadSaved(read);
        try std.testing.expectEqualStrings(read.windows[0], (try j.step(.@"Op.OpenWindow", .@"Git.Status")).worktree);
        try j.fail(.@"Op.OpenWindow", .{ .name = .@"Repository.Missing", .cause = "it doesn't exist" });
        try j.expectView(.MissingRepositoryView);
    }

    /// git found as `options` say, `read` as the saved state, and git's identity Ada's, with the
    /// branch and the signing of git's global config `options` say.
    fn loadAs(j: *Journey, options: Options, read: t.SavedState) !void {
        try j.gitFound(options.git);
        try j.answer(.@"Op.LoadAppState", .{ .@"State.Read" = read });
        const identity: t.Identity = .{ .name = "Ada", .email = "ada@example.com" };
        try j.answer(.@"Op.LoadAppState", .{ .@"Git.Identity" = .{
            .identity = identity,
            .defaultBranch = options.new_repository_branch,
            .signing = options.signing,
        } });
    }

    /// The first step of Op.LoadAppState, git's version, answered as `version` of `git_program`.
    pub fn gitFound(j: *Journey, version: t.Version) !void {
        try j.answer(.@"Op.LoadAppState", .{ .@"Git.Version" = .{ .program = git_program, .version = version } });
    }

    /// What `State.Read` reads at start.
    pub fn saved(options: Options) t.SavedState {
        return .{
            .welcomeCompleted = options.welcome_completed,
            .repositories = if (options.blank) &.{} else options.repositories orelse &.{demo},
            .windows = if (options.blank) &.{} else &.{demo},
            .aliases = options.aliases,
            .remoteUrls = options.remote_urls,
            .diff = options.diff,
            .history = options.history,
            .worktrees = options.worktrees,
            .settings = options.settings,
            .tagsToPush = options.tags_to_push,
            .pinnedBranches = options.pinned_branches,
            .repositoryGroups = options.repository_groups,
            .issuesLayouts = options.issues_layouts,
        };
    }

    /// A fresh status snapshot, newer than every one before it: that of
    /// `demo` as the journeys start in it, with the fields `over` names. A field of the status
    /// that `Over` doesn't name has its default, and one without a default fails to compile.
    pub fn status(j: *Journey, over: Over) t.Status {
        comptime for (@typeInfo(Over).@"struct".field_names) |name| {
            if (!@hasField(t.Status, name)) @compileError("Journey.Over." ++ name ++ " is no field of t.Status");
        };
        j.version += 1;
        var s: t.Status = undefined;
        const fields = @typeInfo(t.Status).@"struct";
        inline for (fields.field_names, fields.field_types, fields.field_attrs) |name, T, attrs| {
            @field(s, name) = if (comptime std.mem.eql(u8, name, "version"))
                j.version
            else if (@hasField(Over, name))
                @field(over, name)
            else if (comptime attrs.defaultValue(T)) |default|
                default
            else
                @compileError("t.Status." ++ name ++ " has no default: Journey.Over names it");
        }
        return s;
    }

    // ---- messages ----

    /// Sends `action` with the payload of its type, `{}` for none.
    pub fn send(j: *Journey, comptime action: M.Action, payload: M.PayloadOf(action)) void {
        j.sendIn(j.window, action, payload);
    }

    /// Sends `action` for the view stack of `revision`, as a shell that acted on it.
    pub fn sendAt(j: *Journey, comptime action: M.Action, payload: M.PayloadOf(action), revision: u64) void {
        j.took(j.rt.send(j.window, action, payload, revision));
    }

    /// Sends `action` in the window `window`, or to the app with none, as a shell of several
    /// windows does.
    pub fn sendIn(j: *Journey, window: ?u64, comptime action: M.Action, payload: M.PayloadOf(action)) void {
        j.took(j.rt.send(window, action, payload, null));
    }

    /// Sends `action`, one of `app_actions` or another the view on top takes with no payload, with
    /// a payload that names a page of the help and the demo: it fails where the view doesn't offer
    /// it or the machine rejects it.
    pub fn sendAppAction(j: *Journey, comptime action: M.Action) !void {
        if (!try j.can(action)) {
            std.debug.print("{t} is not offered over {t}\n", .{ action, (try j.top()).view });
            return error.TestExpectedOffered;
        }
        j.send(action, switch (action) {
            .@"help.open" => .{ .topic = .userGuides },
            .@"app.openRequest" => .{ .url = "x-gitdesk://open?path=" ++ demo },
            .@"app.openFolder" => .{ .path = demo },
            else => {},
        });
        if (j.ev == .rejected) {
            const r = j.ev.rejected;
            std.debug.print("{t} was rejected: {t} ({s})\n", .{ action, r.reason, r.detail });
            return error.TestOfferedRejected;
        }
    }

    /// A range of `list`, as a shell reads one (`Runtime.slice`).
    pub fn slice(
        j: *Journey,
        arena: Allocator,
        list: M.List,
        offset: usize,
        limit: usize,
        revision: ?u64,
    ) ?[]const M.Item {
        return j.rt.slice(arena, j.window orelse return null, list, offset, limit, revision);
    }

    pub fn edit(j: *Journey, fields: M.Fields) void {
        j.took(j.rt.edit(j.window.?, fields, null));
    }

    /// An issue's text as a shell that edits its Markdown as plain text reports it: one opaque
    /// block of `text`, or no block where it is empty
    /// (docs/adr/0303-an-issues-text-is-a-document-read-from-markdown.md).
    pub fn plain(j: *Journey, text: []const u8) t.Document {
        if (text.len == 0) return .{};
        const a = j.arena.allocator();
        const runs = must(a.dupe(t.Run, &.{.{ .text = must(a.dupe(u8, text)) }}));
        return .{ .blocks = must(a.dupe(t.Block, &.{.{ .kind = .@"opaque", .runs = runs }})) };
    }

    /// Picks a branch in the merge or the rebase dialog: the edit of its field, and the read of
    /// what a merge of it would do that the edit starts, where it starts one, which git can't
    /// say, so that the dialog words what the counts say (`Op.PreviewMerge`, ADR 0298). The read
    /// is left out of the steps `expectSteps` reads.
    pub fn pick(j: *Journey, fields: M.Fields) !void {
        j.edit(fields);
        for ((try j.shown()).running) |r| if (r.op == .@"Op.PreviewMerge") {
            try j.answer(.@"Op.PreviewMerge", .{ .@"Git.MergeTree" = .unknown });
            break;
        };
        var i: usize = 0;
        while (i < j.asked.items.len) {
            if (j.asked.items[i].op == .@"Op.PreviewMerge") _ = j.asked.orderedRemove(i) else i += 1;
        }
    }

    /// Opens the app's settings, which read the diff and merge tools installed and the programs the
    /// shell finds first: none, and `programs` (docs/adr/index.md#0207).
    pub fn openSettings(j: *Journey, programs: t.Programs) !void {
        try j.openSettingsWith(.{}, programs);
    }

    /// Opens the app's settings, which find no key that signs, the diff and merge tools `tools` and
    /// the programs `programs` (docs/decisions.md).
    pub fn openSettingsWith(j: *Journey, tools: t.CompareTools, programs: t.Programs) !void {
        try j.openSettingsKeys(.{}, tools, programs);
    }

    /// Opens the app's settings, which find the keys that sign `keys`, the diff and merge tools
    /// `tools` and the programs `programs` (docs/decisions.md).
    pub fn openSettingsKeys(j: *Journey, keys: t.SigningKeys, tools: t.CompareTools, programs: t.Programs) !void {
        j.send(.@"app.settings.open", {});
        try j.listPrograms(keys, tools, programs);
    }

    /// The settings that open find the keys that sign `keys`, the diff and merge tools `tools` and
    /// the programs `programs`.
    pub fn listPrograms(j: *Journey, keys: t.SigningKeys, tools: t.CompareTools, programs: t.Programs) !void {
        try j.answer(.@"Op.ListPrograms", .{ .@"Git.SigningKeys" = keys });
        try j.answer(.@"Op.ListPrograms", .{ .@"Git.CompareTools" = tools });
        try j.answer(.@"Op.ListPrograms", .{ .@"External.Programs" = programs });
    }

    /// The repository settings that opened read the keys that sign, none, and then what the
    /// repository has, `read`.
    pub fn loadRepositorySettings(j: *Journey, read: t.RepositorySettings) !void {
        try j.answer(.@"Op.LoadRepositorySettings", .{ .@"Git.SigningKeys" = .{} });
        try j.answer(.@"Op.LoadRepositorySettings", .{ .@"Git.RepositorySettings" = read });
    }

    /// The control of the field `field` of the settings changes to what `fields` holds, and applies
    /// it: a checkbox, a pop-up button or a radio button as it changes, a text field as it is left
    /// (docs/adr/0260-the-settings-apply-a-change-at-once-in-a-pane-per-region.md).
    pub fn applySetting(j: *Journey, fields: t.AppSettingsFields, field: t.SettingsField) void {
        j.edit(.{ .AppSettingsDialog = fields });
        j.send(.@"settings.apply", .{ .field = field });
    }

    /// The choices of a pop-up by name, `items` of a program or of a key: the mark of each that has
    /// one after a slash, and a star on the one chosen.
    pub fn itemNames(j: *Journey, items: anytype) ![]const u8 {
        var out: std.ArrayList(u8) = .empty;
        const a = j.arena.allocator();
        for (items, 0..) |item, i| {
            if (i != 0) try out.appendSlice(a, ", ");
            try out.appendSlice(a, item.name);
            if (item.mark) |mark| try out.print(a, "/{s}", .{mark});
            if (item.chosen) try out.append(a, '*');
        }
        return out.items;
    }

    pub fn notify(j: *Journey, notification: M.Notification) void {
        j.took(j.rt.notify(notification));
    }

    /// The run of the source that starts `task` starts it, as its runner does: an interval that
    /// is due, or the watcher of a working tree that changed. `error.SourceOff` while no run of
    /// the source is on.
    pub fn startTask(j: *Journey, task: M.Task) !void {
        const on = j.runOf(M.sourceOfTask(task).?) orelse return error.SourceOff;
        j.postTaskOn(on.id, task);
    }

    /// The run `run_id` starts `task`, whether it is on or not.
    pub fn postTaskOn(j: *Journey, run_id: u64, task: M.Task) void {
        j.took(j.rt.postTask(run_id, task));
    }

    /// The run of the source that posts `notification` posts it, as its runner does.
    /// `error.SourceOff` while no run of the source is on.
    pub fn post(j: *Journey, notification: M.Notification) !void {
        const on = j.runOf(M.sourceOfKind(std.meta.activeTag(notification)).?) orelse return error.SourceOff;
        j.took(j.rt.post(on.id, notification));
    }

    /// The run of `source` that is on, if one is.
    pub fn runOf(j: *Journey, source: M.Source) ?Rt.Run {
        const runs = j.rt.runsOn(j.gpa);
        defer j.gpa.free(runs);
        for (runs) |on| if (on.source == source) return on;
        return null;
    }

    /// An executor reports progress for the last effect the call `id` asked for, under its step.
    pub fn progress(j: *Journey, id: u64, data: M.Progress) void {
        j.took(j.rt.progress(id, j.stepOf(id), data));
    }

    /// The step of the last effect the call `id` asked for; 1 for a call that asked for none.
    pub fn stepOf(j: *const Journey, id: u64) u32 {
        return j.handed.get(id) orelse 1;
    }

    /// The user asks to cancel the call `id`.
    pub fn cancel(j: *Journey, id: u64) void {
        j.took(j.rt.cancel(id));
    }

    /// Shows the top view again.
    pub fn refresh(j: *Journey) void {
        j.took(j.rt.refresh());
    }

    /// The journey reads `ev`, what the runtime answered a message with (`eventOf`), and collects
    /// the effects the calls it started ask for.
    fn took(j: *Journey, ev: Rt.Event) void {
        j.ev = j.eventOf(ev);
        j.collect();
    }

    fn collect(j: *Journey) void {
        for (j.rt.takeStarted()) |r| {
            must(j.asked.append(j.gpa, .{ .id = r.call.id, .op = r.call.op, .effect = r.waitsFor().? }));
            must(j.handed.put(j.gpa, r.call.id, r.step));
        }
        // The runs of the sources are read from the runtime, when a journey asks for one.
        _ = j.rt.takeSources();
    }

    /// Switches to the repository `path`, whose status is `snapshot`.
    pub fn switchTo(j: *Journey, path: []const u8, snapshot: t.Status) !void {
        j.send(.@"repositoryList.toggle", {});
        try j.switchToFromList(path, snapshot);
    }

    /// Opens the repository `path`, which keeps no issues, from the list in a window of its own,
    /// which reads its status and its issues, and returns the new window's id.
    pub fn openSecondWindow(j: *Journey, path: []const u8) !u64 {
        j.send(.@"repositoryList.toggle", {});
        j.send(.@"repository.openInNewWindow", .{ .repository = path });
        try j.finishWith(.@"Op.OpenWindow", j.status(.{ .repository = path }));
        try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
        return j.window.?;
    }

    /// Picks the repository `path` from the list open, whose status is `snapshot` and which keeps
    /// no issues: it opens in the window, in place of the one it shows, and its issues are read.
    pub fn switchToFromList(j: *Journey, path: []const u8, snapshot: t.Status) !void {
        j.send(.@"repository.select", .{ .repository = path });
        try j.answer(.@"Op.SwitchRepository", .{ .@"Git.Status" = snapshot });
        try j.answer(.@"Op.SwitchRepository", .{ .@"State.Open" = {} });
        try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    }

    /// Whether the list of repositories, which every window shares, holds `path`.
    pub fn listed(j: *const Journey, path: []const u8) bool {
        for (j.core.none.repositoryList()) |known| if (std.mem.eql(u8, known, path)) return true;
        return false;
    }

    // ---- the history ----

    /// A session in the history of a repository with 70 commits, the first page loaded
    /// (`longStatus`).
    pub fn inLongHistory() !*Journey {
        const j = try start(.{});
        errdefer j.destroy();
        j.notify(.{ .status = j.longStatus() });
        j.send(.@"area.select", .{ .area = .history });
        return j;
    }

    /// The status of a history of 70 commits, the first page of them loaded: c70 down to c21.
    pub fn longStatus(j: *Journey) t.Status {
        return j.status(.{ .commits = j.commits(70, 21), .totalCommits = 70 });
    }

    /// The commits `newest` down to `oldest`, each with the sha "c<number>", as the history lists
    /// them.
    pub fn commits(j: *Journey, newest: u32, oldest: u32) []const t.CommitInfo {
        const out = j.arena.allocator().alloc(t.CommitInfo, newest - oldest + 1) catch @panic("out of memory");
        for (out, 0..) |*commit, i| commit.* = j.commitNamed("c", newest - i);
        return out;
    }

    /// The commits named by `prefix` and a number, `first` on, `count` of them, the oldest first.
    pub fn named(j: *Journey, prefix: []const u8, first: u32, count: u32) []const t.CommitInfo {
        const out = j.arena.allocator().alloc(t.CommitInfo, count) catch @panic("out of memory");
        for (out, first..) |*commit, number| commit.* = j.commitNamed(prefix, number);
        return out;
    }

    /// A pushed commit with the sha `prefix` and `number`.
    fn commitNamed(j: *Journey, prefix: []const u8, number: usize) t.CommitInfo {
        return .{
            .sha = j.arena.allocator().print("{s}{d}", .{ prefix, number }) catch @panic("out of memory"),
            .summary = "A commit",
            .pushed = true,
            .tags = &.{},
        };
    }

    // ---- calls and their steps ----

    /// Whether the runtime holds a call of `op`: a test that expects none asks this, which
    /// prints nothing, rather than `idOf`, which prints why it fails.
    pub fn holds(j: *Journey, op: M.Operation) bool {
        for (j.rt.calls(j.arena.allocator())) |held| if (held.request.call.op == op) return true;
        return false;
    }

    /// The newest call of `op` the runtime holds: in flight, waiting for its
    /// subject, or replaced with an effect in flight.
    pub fn idOf(j: *Journey, op: M.Operation) !u64 {
        const calls = j.rt.calls(j.arena.allocator());
        var i = calls.len;
        while (i > 0) {
            i -= 1;
            if (calls[i].request.call.op == op) return calls[i].request.call.id;
        }
        std.debug.print("expected a call of {t}; the last event was {t}\n", .{ op, j.ev });
        if (j.ev == .rejected) std.debug.print("  {t}: {s}\n", .{ j.ev.rejected.reason, j.ev.rejected.detail });
        return error.TestExpectedCall;
    }

    /// The newest call of `op`, which must be in flight. Its `request` is
    /// the operation's, its `effect` that of the step it waits for. It is
    /// valid until the next message.
    pub fn request(j: *Journey, op: M.Operation) !*const Rt.Request {
        return j.rt.request(try j.idOf(op)) orelse error.TestCallNotInFlight;
    }

    /// The request `prepare` made of the newest call of `op`, which must be in flight.
    pub fn params(j: *Journey, comptime op: M.Operation) !M.OpRequestOf(op) {
        const r = try j.request(op);
        const made = std.meta.activeTag(r.request);
        if (made != op) {
            std.debug.print("the call of {t} holds the request of {t}\n", .{ op, made });
            return error.TestExpectedRequest;
        }
        return @field(r.request, @tagName(op));
    }

    /// The request of the effect `effect` the newest call of `op` waits for.
    pub fn step(j: *Journey, op: M.Operation, comptime effect: M.Effect) !M.RequestOf(effect) {
        const r = try j.request(op);
        const waits = r.waitsFor() orelse {
            std.debug.print("{t} waits for a call of its subject, not for {t}\n", .{ op, effect });
            return error.TestExpectedStep;
        };
        if (waits != effect) {
            std.debug.print("{t} waits for {t}, not for {t}\n", .{ op, waits, effect });
            return error.TestExpectedStep;
        }
        return @field(r.effect.?, @tagName(effect));
    }

    /// The effects asked for since the last time, in their order, are `effects`.
    pub fn expectSteps(j: *Journey, effects: []const M.Effect) !void {
        defer j.asked.clearRetainingCapacity();
        const got = try j.arena.allocator().alloc(M.Effect, j.asked.items.len);
        for (got, j.asked.items) |*e, a| e.* = a.effect;
        std.testing.expectEqualSlices(M.Effect, effects, got) catch |e| {
            for (j.asked.items) |a| std.debug.print("  asked: {d} {t} {t}\n", .{ a.id, a.op, a.effect });
            return e;
        };
    }

    /// How many calls the runtime holds.
    pub fn unresolved(j: *Journey) usize {
        return j.rt.calls(j.arena.allocator()).len;
    }

    /// Resolves the last effect the call `id` asked for the way an executor reports its outcome,
    /// under its step.
    pub fn resolve(j: *Journey, id: u64, outcome: Rt.Outcome) void {
        j.resolveAt(id, j.stepOf(id), outcome);
    }

    /// Resolves the effect at `at`, a step of the call `id`: one of a step the call has left comes late.
    pub fn resolveAt(j: *Journey, id: u64, at: u32, outcome: Rt.Outcome) void {
        j.took(j.rt.resolve(id, at, outcome));
    }

    /// The area Issues shown, and HEAD's files it reads beside the issues read as none.
    pub fn showIssues(j: *Journey) !void {
        j.send(.@"area.select", .{ .area = .issues });
        try j.readHeadFiles(&.{});
    }

    /// A session whose window opened `demo`, which keeps `read`, with the area Issues shown, which
    /// read HEAD's files.
    pub fn showingIssues(read: t.Issues) !*Journey {
        const j = try start(.{ .issues = read });
        errdefer j.destroy();
        try j.showIssues();
        j.asked.clearRetainingCapacity();
        return j;
    }

    /// The model of the area Issues shown.
    pub fn issues(j: *const Journey) !t.IssuesModel {
        return j.modelOf(.IssuesView);
    }

    /// The ids of the rows of the list of issues shown.
    pub fn issueRows(j: *Journey) ![]const []const u8 {
        const rows = (try j.issues()).rows orelse return error.TestExpectedList;
        const ids = try j.arena.allocator().alloc([]const u8, rows.len);
        for (ids, rows) |*id, row| id.* = row.id;
        return ids;
    }

    /// The rows of the list of issues shown are those of `ids`, in order.
    pub fn expectIssueRows(j: *Journey, ids: []const []const u8) !void {
        try expectStrings(ids, try j.issueRows());
    }

    /// An arrow key in the area Issues, `way`, which selects the issue `id`, whose commits the
    /// detail reads.
    pub fn stepIssueTo(j: *Journey, way: t.StepWay, id: []const u8) !void {
        j.send(.@"issue.step", .{ .way = way });
        try std.testing.expectEqualStrings(id, (try j.issues()).issue.?.id);
        try std.testing.expectEqualStrings(id, (try j.step(.@"Op.ReadIssueCommits", .@"Git.IssueCommits")).issue);
        try j.answer(.@"Op.ReadIssueCommits", .{ .@"Git.IssueCommits" = .{} });
    }

    /// An arrow key in the area Issues, `way`, where no issue is that way of the one selected, `id`:
    /// it stays selected, nothing is read, and nothing is said.
    pub fn stepIssueNowhere(j: *Journey, way: t.StepWay, id: []const u8) !void {
        j.send(.@"issue.step", .{ .way = way });
        try std.testing.expectEqualStrings(id, (try j.issues()).issue.?.id);
        try std.testing.expectEqual(0, j.unresolved());
        try std.testing.expectEqual(null, (try j.issues()).notice);
    }

    /// The area Issues shown reads HEAD's files beside the issues, which an issue's text completes
    /// and refers to: the call of the task `ReadHeadFiles` reads `entries` as the files of HEAD as
    /// the status names it.
    pub fn readHeadFiles(j: *Journey, entries: []const t.TreeEntry) !void {
        const loaded = j.app.st().commits;
        const commit: ?[]const u8 = if (loaded.len != 0) loaded[0].sha else null;
        const read: t.FileTree = .{ .rev = "HEAD", .commit = commit, .entries = entries };
        try j.answer(.@"Op.ReadHeadFiles", .{ .@"Git.Files" = read });
    }

    /// The step the newest call of `op` waits for ends with `result`.
    /// `result` is of the effect the step waits for: a result of another is refused.
    pub fn answer(j: *Journey, op: M.Operation, result: M.Result) !void {
        const id = try j.idOf(op);
        if (!j.rt.awaits(id)) return error.TestCallWaitsForItsSubject;
        const waits = (j.rt.request(id) orelse return error.TestCallNotInFlight).waitsFor().?;
        if (!std.mem.eql(u8, @tagName(waits), @tagName(std.meta.activeTag(result)))) {
            std.debug.print("{t} waits for {t}, and is answered with a result of {t}\n", .{ op, waits, result });
            return error.TestResultOfAnotherEffect;
        }
        j.resolve(id, .{ .result = result });
    }

    /// The newest call of `op`, a commit, an amend or a fixup, read the sizes of the files it takes
    /// first: none is over 100 MiB.
    pub fn noLargeFiles(j: *Journey, op: M.Operation) !void {
        try j.answer(op, .{ .@"Git.LargeFiles" = .{ .paths = &.{} } });
    }

    /// The commit form is submitted, and the commit's steps run up to the commit itself: no file
    /// it takes is too large, the index is set back, and its files are added. The request of the
    /// `Git.Commit` it then waits for is returned.
    pub fn commitToMessage(j: *Journey) !M.RequestOf(.@"Git.Commit") {
        j.send(.@"commit.submit", {});
        try j.noLargeFiles(.@"Op.Commit");
        try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
        try j.answer(.@"Op.Commit", .{ .@"Git.Add" = {} });
        return j.step(.@"Op.Commit", .@"Git.Commit");
    }

    /// The step the newest call of `op` waits for ends with `result`, and its report comes again
    /// once the call went on, as an executor's may: the second is refused as stale. The call must
    /// go on to a step after it.
    pub fn answerTwice(j: *Journey, op: M.Operation, result: M.Result) !void {
        const id = try j.idOf(op);
        const at = j.stepOf(id);
        try j.answer(op, result);
        j.resolveAt(id, at, .{ .result = result });
        try j.expectRejected(.stale);
    }

    /// The area Stashed Changes is shown, and the files of the stash it selects read are `files`
    /// (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
    pub fn showStash(j: *Journey, files: []const t.ChangedFile) !void {
        j.send(.@"area.select", .{ .area = .stash });
        const read = try j.step(.@"Op.ShowStash", .@"Git.StashEntryFiles");
        try j.answer(.@"Op.ShowStash", .{ .@"Git.StashEntryFiles" = .{ .sha = read.sha, .files = files } });
    }

    /// The newest call of `op` reads `result`, then the status `after`: how a read ends.
    pub fn finishRead(j: *Journey, op: M.Operation, result: M.Result, after: t.Status) !void {
        try j.answer(op, result);
        _ = try j.step(op, .@"Git.Status");
        try j.answer(op, .{ .@"Git.Status" = after });
    }

    /// The newest call of Op.LoadDiff reads `diff`, then the status of `demo`, unchanged.
    pub fn showDiff(j: *Journey, diff: t.LoadedDiff) !void {
        try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = diff }, j.status(.{}));
    }

    /// The newest call of `op`, where one is held and it waits for the diff that is shown, as a
    /// call that read the status may, reads `diff`: `error.TestDiffAskedFor` where `diff` is null.
    pub fn answerDiffIfAsked(j: *Journey, op: M.Operation, diff: ?t.LoadedDiff) !void {
        if (!j.holds(op)) return;
        const asks = if (j.rt.request(try j.idOf(op))) |r| r.waitsFor() == .@"Git.Diff" else false;
        if (asks) try j.answer(op, .{ .@"Git.Diff" = diff orelse return error.TestDiffAskedFor });
    }

    /// The diff settings lay diffs out in `layout`, and are closed: the call saves it and reads
    /// nothing again.
    pub fn layoutDiffs(j: *Journey, layout: t.Layout) !void {
        j.send(.@"diffSettings.open", {});
        j.send(.@"diffSettings.layout.set", .{ .layout = layout });
        try std.testing.expectEqual(layout, (try j.params(.@"Op.SaveDiffSettings")).layout);
        try j.finishEmpty(.@"Op.SaveDiffSettings");
        j.send(.dismiss, {});
    }

    /// The text the newest call of Op.CopyToClipboard puts on the clipboard, which ends.
    pub fn copied(j: *Journey) ![]const u8 {
        const text = (try j.params(.@"Op.CopyToClipboard")).text;
        const kept = try j.arena.allocator().dupe(u8, text);
        try j.finishEmpty(.@"Op.CopyToClipboard");
        return kept;
    }

    /// The step the newest call of `op` waits for fails, with an error an effect can end with: one
    /// only the runtime or the app core raises is refused (`M.reportable`).
    pub fn fail(j: *Journey, op: M.Operation, err: Rt.OpError) !void {
        const id = try j.idOf(op);
        if (!j.rt.awaits(id)) return error.TestCallWaitsForItsSubject;
        if (!M.reportable(err.name)) {
            std.debug.print("{t} fails with {t}, which no effect ends with\n", .{ op, err.name });
            return error.TestErrorNoEffectEndsWith;
        }
        j.resolve(id, .{ .failure = err });
    }

    /// The step the newest call of `op` waits for fails, and the status it left is `left`.
    pub fn failWith(j: *Journey, op: M.Operation, err: Rt.OpError, left: t.Status) !void {
        try j.fail(op, err);
        _ = try j.step(op, .@"Git.Status");
        try j.answer(op, .{ .@"Git.Status" = left });
    }

    /// The newest call of `op` takes its steps to the end: `Git.Status` reads `snapshot`, an effect
    /// without a result ends, and the reads the window already holds, and a command's end with no
    /// question of git's, and git given up as it waits, are answered as `runToEnd` writes.
    pub fn finishWith(j: *Journey, op: M.Operation, snapshot: t.Status) !void {
        try j.runToEnd(op, snapshot);
    }

    /// The newest call of `op`, whose effects have no result and which reads no status, ends.
    pub fn finishEmpty(j: *Journey, op: M.Operation) !void {
        try j.runToEnd(op, null);
    }

    fn runToEnd(j: *Journey, op: M.Operation, snapshot: ?t.Status) !void {
        const id = try j.idOf(op);
        while (j.rt.awaits(id)) {
            const r = j.rt.request(id) orelse return error.TestCallNotInFlight;
            const result: M.Result = switch (r.waitsFor().?) {
                inline else => |effect| if (effect == .@"Git.Status")
                    .{ .@"Git.Status" = snapshot orelse return error.TestStatusNotExpected }
                else if (M.ResultOf(effect) == void)
                    @unionInit(M.Result, @tagName(effect), {})
                    // A command that talks to a remote ends with no question of git's.
                else if (M.ResultOf(effect) == t.RemoteEnd)
                    @unionInit(M.Result, @tagName(effect), .{})
                    // A revert or a cherry-pick goes through, as nothing is in its way.
                else if (M.ResultOf(effect) == t.PickEnd)
                    @unionInit(M.Result, @tagName(effect), .{})
                    // The issues read again after a fetch or a push are those the window holds.
                else if (effect == .@"Git.Issues")
                    .{ .@"Git.Issues" = uim.typed.clone(j.arena.allocator(), j.app.issues.get() orelse t.Issues{}) }
                    // So is the reflog read again after a command.
                else if (effect == .@"Git.Reflog")
                    .{ .@"Git.Reflog" = uim.typed.clone(j.arena.allocator(), j.app.reflog.get() orelse t.Reflog{}) }
                    // And every ref.
                else if (effect == .@"Git.Refs")
                    .{ .@"Git.Refs" = uim.typed.clone(j.arena.allocator(), j.app.refs.read.get() orelse t.Refs{}) }
                    // So are the authors, and the commits of the one selected by week.
                else if (effect == .@"Git.Authors")
                    .{ .@"Git.Authors" = uim.typed.clone(
                        j.arena.allocator(),
                        j.app.authors.read.get() orelse t.Authors{},
                    ) }
                else if (effect == .@"Git.AuthorWeeks")
                    .{ .@"Git.AuthorWeeks" = uim.typed.clone(
                        j.arena.allocator(),
                        j.app.authors.weeks.get() orelse t.AuthorWeeks{},
                    ) }
                    // The files of a stash selected anew after a command, which has none.
                else if (effect == .@"Git.StashEntryFiles")
                    .{ .@"Git.StashEntryFiles" = .{ .sha = (try j.step(op, effect)).sha } }
                    // A commit takes no file over 100 MiB.
                else if (effect == .@"Git.LargeFiles")
                    .{ .@"Git.LargeFiles" = .{ .paths = &.{} } }
                    // git is given up as it waits.
                else if (effect == .@"Git.GiveUp")
                    .{ .@"Git.GiveUp" = .{} }
                else {
                    std.debug.print("{t} has a result: answer it\n", .{effect});
                    return error.TestStepHasAResult;
                },
            };
            j.resolve(id, .{ .result = result });
        }
    }

    // ---- what is shown ----

    pub fn shown(j: *const Journey) !*const Rt.One.Shown {
        switch (j.ev) {
            .shown => |s| return s,
            .rejected => |r| std.debug.print("expected shown, got rejected: {t} ({s})\n", .{ r.reason, r.detail }),
            .failed => |f| std.debug.print("expected shown, got failed: {t} ({s})\n", .{ f.reason, f.cause }),
            else => std.debug.print("expected shown, got {t}\n", .{j.ev}),
        }
        return error.TestExpectedShown;
    }

    /// The top view of the event, which takes the input.
    pub fn top(j: *const Journey) !*const Rt.OpenView {
        return (try j.shown()).top();
    }

    /// The view model of the top view of the event, which must be `view`.
    pub fn topModel(j: *const Journey, comptime view: M.View) !M.ViewModelOf(view) {
        const open = try j.top();
        return open.modelOf(view) orelse {
            std.debug.print("expected {t} on top, the top view is {t}\n", .{ view, open.view });
            return error.TestExpectedView;
        };
    }

    /// The view model of `view` in the event, wherever it is in the stack.
    pub fn modelOf(j: *const Journey, comptime view: M.View) !M.ViewModelOf(view) {
        return (try j.shown()).modelOf(view) orelse {
            std.debug.print("expected {t} to be open, the top view is {t}\n", .{ view, (try j.top()).view });
            return error.TestExpectedView;
        };
    }

    /// The toolbar's frame of the main view on top: that of an area.
    pub fn chrome(j: *const Journey) !t.Chrome {
        return chromeOf((try j.top()).view_model) orelse error.TestExpectedMainView;
    }

    /// The rows the list `list` has, from the first, read whole as a shell reads them.
    pub fn listRows(j: *Journey, a: Allocator, comptime list: M.List) ![]const M.ItemOf(list) {
        const items = j.slice(a, list, 0, std.math.maxInt(u32), null) orelse return error.TestExpectedList;
        const out = try a.alloc(M.ItemOf(list), items.len);
        for (out, items) |*row, item| row.* = @field(item, @tagName(list));
        return out;
    }

    /// The diff the changes view on top shows with its rows.
    pub fn shownDiff(j: *const Journey) !t.DiffView {
        return linesOf(try j.topModel(.ChangesView));
    }

    pub fn expectView(j: *const Journey, view: M.View) !void {
        try std.testing.expectEqual(view, (try j.top()).view);
    }

    pub fn expectStack(j: *const Journey, views: []const M.View) !void {
        const stack = (try j.shown()).stack;
        var open: [16]M.View = undefined;
        for (open[0..stack.len], stack) |*view, entry| view.* = entry.view;
        try std.testing.expectEqualSlices(M.View, views, open[0..stack.len]);
    }

    pub fn expectRejected(j: *const Journey, reason: uim.runtime.RejectedReason) !void {
        if (j.ev != .rejected) {
            std.debug.print("expected rejected, got {t}\n", .{j.ev});
            return error.TestExpectedRejected;
        }
        try std.testing.expectEqual(reason, j.ev.rejected.reason);
    }

    /// The form `f` of the view shown nearest the top that has it, as the app core's `validate`
    /// said it last: its values, and an error and a hint per field. The form of a view under a
    /// popover is read from its entry, as a shell reads it.
    pub fn form(j: *const Journey, comptime f: M.Form) !Rt.Checked(f) {
        const stack = (try j.shown()).stack;
        var i = stack.len;
        while (i > 0) {
            i -= 1;
            const shown_form = stack[i].form orelse continue;
            if (shown_form.form() == f) return @field(shown_form.checked, @tagName(f));
        }
        std.debug.print("expected the form {t}, but no view shown has it\n", .{f});
        return error.TestExpectedForm;
    }

    /// What a shell's busy overlay says while the machine waits for a
    /// blocking call: the `doing` of that call in the event's `running`.
    /// Null while nothing blocks.
    pub fn busy(j: *const Journey) !?[]const u8 {
        const blocking = (try j.shown()).blocking() orelse return null;
        return blocking.doing;
    }

    /// Is `action` available in the view shown?
    pub fn can(j: *const Journey, action: M.Action) !bool {
        return std.mem.findScalar(M.Action, (try j.shown()).actions, action) != null;
    }

    /// The entry of `action` among the actions the view shown withholds for a reason of their
    /// condition, with the reason and its words; null while it is not withheld.
    pub fn withheld(j: *const Journey, action: M.Action) !?Rt.Withheld {
        for ((try j.shown()).withheld) |entry| if (entry.action == action) return entry;
        return null;
    }

    /// Each of `reasons` withholds an item of the view on top.
    pub fn expectWithheld(j: *const Journey, reasons: []const M.Reason) !void {
        const view = try j.shown();
        for (reasons) |reason| {
            for (view.withheld) |entry| {
                if (std.meta.eql(entry.reason, reason)) break;
            } else {
                std.debug.print("no item is withheld for {any}\n", .{reason});
                return error.TestExpectedWithheld;
            }
        }
    }

    /// The words of why the view shown withholds `action`; an error while it is offered or absent.
    pub fn why(j: *const Journey, action: M.Action) ![]const u8 {
        return ((try j.withheld(action)) orelse return error.NotWithheld).why;
    }

    /// `action` is offered in the view shown: an error that names the view where it isn't.
    pub fn expectOffered(j: *const Journey, action: M.Action) !void {
        if (try j.can(action)) return;
        std.debug.print("{t} is not offered in {t}\n", .{ action, (try j.top()).view });
        return error.TestExpectedOffered;
    }

    /// The live state of the app and of the window the journey follows, valid until the next
    /// message. A window of none, and no window, has none open.
    pub fn state(j: *Journey) State {
        const app = j.rt.state().*;
        const window: t.WindowState = if (j.window) |id| switch (j.rt.stateOfWindow(id).*) {
            inline else => |of_kind| of_kind,
        } else j.app.windowState(&.{});
        return .{
            .app = app.app,
            .settings = app.settings,
            .window = window,
            .repo = window.repo,
            .selection = window.selection,
            .history = window.history,
            .filter = window.filter,
        };
    }

    /// The operations of the calls in flight, as the view shown lists them.
    pub fn expectRunning(j: *const Journey, ops: []const M.Operation) !void {
        const running = (try j.shown()).running;
        try std.testing.expectEqual(ops.len, running.len);
        for (ops, running) |op, r| try std.testing.expectEqual(op, r.op);
    }

    /// What a tour does in each view it opens.
    const Act = *const fn (*Journey, M.View) anyerror!void;

    /// Opens each view of `toured` over the repository as `over` holds it, and does `act` there: the
    /// views of a repository that accept the global actions, the menus and the popovers among them.
    /// A repository without a submodule has no menu of one.
    pub fn tour(j: *Journey, over: Over, act: Act) !void {
        j.notify(.{ .status = j.status(over) });
        try j.settle(over);
        for (toured) |view| {
            if (view == .SubmoduleContextMenu and over.submodules.len == 0) continue;
            try j.openView(view, over);
            try act(j, view);
            try j.home(over);
        }
    }

    /// Each read that waits is answered as the repository `over` holds it (`TourAnswers`).
    pub fn settle(j: *Journey, over: Over) !void {
        try j.settleBy(TourAnswers{ .over = over });
    }

    /// Each read the calls in flight wait for ends with what `answers.answer(j, op, effect)` gives,
    /// and fails the test where it gives null. A fetch is left to run: a tour over a busy remote
    /// holds one all along.
    pub fn settleBy(j: *Journey, answers: anytype) !void {
        while (true) {
            const calls = j.rt.calls(j.arena.allocator());
            const call = for (calls) |c| {
                if (c.request.call.op == .@"Op.Fetch") continue;
                if (j.rt.awaits(c.request.call.id)) break c;
            } else return;
            const op = call.request.call.op;
            const effect = call.request.waitsFor().?;
            const result = try answers.answer(j, op, effect) orelse {
                std.debug.print("{t} waits for {t}\n", .{ op, effect });
                return error.TestUnexpectedStep;
            };
            j.resolve(call.request.call.id, .{ .result = result });
        }
    }

    /// The answers of a tour, as the repository `over` holds it: the diff of `app.js`
    /// (`app_js_diff`), the tree of HEAD, the reflog, the files of the stash, the authors, the
    /// status.
    const TourAnswers = struct {
        over: Over,

        pub fn answer(answers: TourAnswers, j: *Journey, _: M.Operation, effect: M.Effect) !?M.Result {
            const over = answers.over;
            return switch (effect) {
                .@"Git.Diff" => .{ .@"Git.Diff" = app_js_diff },
                .@"Git.Status" => .{ .@"Git.Status" = j.status(over) },
                .@"Git.Files" => .{ .@"Git.Files" = tour_tree },
                .@"Git.Reflog" => .{ .@"Git.Reflog" = tour_reflog },
                .@"Git.Issues" => .{ .@"Git.Issues" = .{} },
                .@"Git.Authors" => .{ .@"Git.Authors" = .{} },
                .@"Git.Refs" => .{ .@"Git.Refs" = .{} },
                // View showed or hid a part of the sidebar.
                .@"State.Settings" => .{ .@"State.Settings" = {} },
                .@"Git.StashEntryFiles" => .{ .@"Git.StashEntryFiles" = .{
                    .sha = over.stashes[0].sha,
                    .files = app_js_modified,
                } },
                .@"Git.Log" => .{ .@"Git.Log" = .{ .commits = over.commits, .total = over.totalCommits } },
                else => null,
            };
        }
    };

    /// Opens `view` from the changes, the repository as `over` holds it: the menus of its last
    /// branch, of origin, of `demo` among the worktrees and of its first submodule, of the
    /// commit `b2` and of its `app.js`. The gutter's menu picks lines of a change, which nothing
    /// does while an operation waits: then it is the menu of the gutter of `b2`'s diff.
    pub fn openView(j: *Journey, view: M.View, over: Over) !void {
        switch (view) {
            .ChangesView => {},
            .ChangesFilterPopover => j.send(.@"changesFilter.open", {}),
            .ChangedFileContextMenu => j.send(.@"changes.file.contextMenu", .{ .path = "notes.txt" }),
            .DiffGutterContextMenu => if (over.operation != null) {
                try j.selectCommit(over);
                j.send(.@"commitFile.select", .{ .path = "app.js" });
                try j.settle(over);
                j.send(.@"commitDiff.gutter.contextMenu", .{ .sha = "b2", .path = "app.js", .from = 3, .to = 4 });
            } else {
                j.send(.@"changes.file.select", .{ .path = "app.js" });
                try j.settle(over);
                j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 3, .to = 4 });
            },
            .DiffTextContextMenu, .DiffSettingsPopover => {
                j.send(.@"changes.file.select", .{ .path = "app.js" });
                try j.settle(over);
                if (view == .DiffTextContextMenu)
                    j.send(.@"diff.text.contextMenu", .{})
                else
                    j.send(.@"diffSettings.open", {});
            },
            .RemoteActionMenu => j.send(.@"remoteMenu.toggle", {}),
            .RepositoryListFoldout => j.send(.@"repositoryList.toggle", {}),
            .BranchContextMenu => j.send(.@"branch.contextMenu", .{ .branch = over.branches[over.branches.len - 1] }),
            .RemoteContextMenu => j.send(.@"remote.contextMenu", .{ .remote = "origin" }),
            .WorktreeContextMenu => j.send(.@"worktree.contextMenu", .{ .worktree = demo }),
            .SubmoduleContextMenu => {
                const path = over.submodules[0].path;
                j.send(.@"submodule.contextMenu", .{
                    .submodule = path,
                    .submoduleFolder = try std.mem.concat(j.arena.allocator(), u8, &.{ demo, "/", path }),
                });
            },
            .HistoryView, .CommitContextMenu => {
                j.send(.@"area.select", .{ .area = .history });
                try j.settle(over);
                if (view == .CommitContextMenu) j.send(.@"commit.contextMenu", .{ .sha = "b2" });
            },
            .CommittedFileContextMenu => {
                try j.selectCommit(over);
                j.send(.@"commitFile.contextMenu", .{ .path = "app.js" });
            },
            .StashView, .StashFileContextMenu => {
                j.send(.@"area.select", .{ .area = .stash });
                try j.settle(over);
                if (view == .StashFileContextMenu) j.send(.@"stashFile.contextMenu", .{ .path = "app.js" });
            },
            .ReflogView => j.send(.@"area.select", .{ .area = .reflog }),
            .FilesView, .TreeFileContextMenu => {
                j.send(.@"area.select", .{ .area = .files });
                try j.settle(over);
                if (view == .TreeFileContextMenu) j.send(.@"files.file.contextMenu", .{ .path = "app.js" });
            },
            .IssuesView => j.send(.@"area.select", .{ .area = .issues }),
            .AuthorsView => j.send(.@"area.select", .{ .area = .authors }),
            // Hidden at first, the area Refs is shown by View first.
            .RefsView => {
                if (!j.state().settings.showRefs) {
                    j.send(.@"sidebar.refs.toggle", {});
                    try j.settle(over);
                }
                j.send(.@"area.select", .{ .area = .refs });
            },
            else => unreachable,
        }
        try j.settle(over);
        const top_view = (j.top() catch |e| {
            std.debug.print("the tour could not open {t}\n", .{view});
            return e;
        }).view;
        std.testing.expectEqual(view, top_view) catch |e| {
            std.debug.print("the tour opened {t}, not {t}\n", .{ top_view, view });
            return e;
        };
    }

    /// The history, with `b2` selected and its files read: `app.js`, modified.
    pub fn selectCommit(j: *Journey, over: Over) !void {
        j.send(.@"area.select", .{ .area = .history });
        try j.settle(over);
        j.send(.@"commit.select", .{ .shas = &.{"b2"} });
        try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = .{ .files = app_js_modified } }, j.status(over));
    }

    /// Back to the changes from what an act left open: a dialog is cancelled, a menu dismissed.
    pub fn home(j: *Journey, over: Over) !void {
        for (0..4) |_| {
            if ((try j.top()).view == .ChangesView) return;
            if (try j.can(.@"dialog.cancel")) {
                j.send(.@"dialog.cancel", {});
            } else if (try j.can(.dismiss)) {
                j.send(.dismiss, {});
            } else {
                j.send(.@"area.select", .{ .area = .changes });
            }
            try j.settle(over);
        }
        try j.expectView(.ChangesView);
    }
};

/// The row of `area` in `sidebar`, if it lists one.
pub fn areaRow(sidebar: t.Sidebar, area: t.Area) ?t.AreaItem {
    for (sidebar.areas) |item| if (item.area == area) return item;
    return null;
}

/// The row of the branch `branch` among `rows`, the sidebar's branches or its pinned ones.
pub fn branchRow(rows: []const t.BranchRow, branch: []const u8) !t.BranchRow {
    for (rows) |row| if (row.branch) |name| if (std.mem.eql(u8, name, branch)) return row;
    return error.TestExpectedRow;
}

/// Whether `sidebar` has a row of `area`.
pub fn listsArea(sidebar: t.Sidebar, area: t.Area) bool {
    return areaRow(sidebar, area) != null;
}

/// Whether `sidebar` has a row of `area`, selected.
pub fn selectsArea(sidebar: t.Sidebar, area: t.Area) bool {
    const row = areaRow(sidebar, area) orelse return false;
    return row.selected;
}

/// Whether `sidebar` checks the item of View that shows `section`.
pub fn showsSection(sidebar: t.Sidebar, section: t.SidebarSection) !bool {
    for (sidebar.sections) |item| if (item.section == section) return item.shown;
    return error.TestExpectedSection;
}

/// That the strings `got` are `want`, in order.
pub fn expectStrings(want: []const []const u8, got: []const []const u8) !void {
    try std.testing.expectEqual(want.len, got.len);
    for (want, got) |w, g| try std.testing.expectEqualStrings(w, g);
}

/// That the rows `rows`, each of a `name`, are named `want`, in order.
pub fn expectRowNames(want: []const []const u8, rows: anytype) !void {
    try std.testing.expectEqual(want.len, rows.len);
    for (want, rows) |w, row| try std.testing.expectEqualStrings(w, row.name);
}

/// The views a tour opens, each from the changes, in the order it opens them: those that take the
/// global actions. The menu of a remote's branch takes none, and passes them to the view under it.
const toured = [_]M.View{
    .ChangesView,          .ChangesFilterPopover,  .ChangedFileContextMenu,   .DiffTextContextMenu,
    .DiffSettingsPopover,  .DiffGutterContextMenu, .RemoteActionMenu,         .RepositoryListFoldout,
    .BranchContextMenu,    .RemoteContextMenu,     .WorktreeContextMenu,      .SubmoduleContextMenu,
    .HistoryView,          .CommitContextMenu,     .CommittedFileContextMenu, .StashView,
    .StashFileContextMenu, .ReflogView,            .FilesView,                .TreeFileContextMenu,
    .IssuesView,           .AuthorsView,           .RefsView,
};

/// The files of HEAD the area Files lists on a tour.
const tour_tree: t.FileTree = .{ .rev = "HEAD", .commit = "b2", .entries = &.{
    .{ .path = "README.md" },
    .{ .path = "app.js" },
} };

/// Where HEAD was on a tour: the commit `b2`.
const tour_reflog: t.Reflog = .{ .entries = &.{.{
    .commit = .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{} },
    .subject = "checkout: moving from main to feature/ui",
    .time = 1794839400,
}} };
