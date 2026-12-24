//! GitDesk's app core as the runtime calls it (`App`): the hooks of the machine, each handed to the
//! model of the window it is about.

const std = @import("std");
const Allocator = std.mem.Allocator;
const ArenaAllocator = std.heap.ArenaAllocator;
const uim = @import("uim");
const core = @import("../app.zig");
const forms = @import("forms.zig");
const texts = @import("texts.zig");
const outside = @import("outside.zig");
const M = core.M;
const t = core.t;
const Rt = core.Rt;
const OpError = core.OpError;
const Running = core.Running;
const Shared = core.Shared;
const Window = core.Window;
const Kept = @import("gitdesk_machine").Kept;
const must = uim.must;
const Always = uim.Always;
const eql = core.eql;
const plain = @import("gitdesk_machine").words.plain;

/// The app core, `Rt.App.of(&app)`: one for every window of the app. It keeps what is no window's
/// (`Shared`) and the model of each open window by its id, and hands each hook to the model of the
/// window it is about, or of no window
/// (docs/adr/0236-a-machine-has-windows-and-a-repository-opens-in-its-own.md).
pub const App = struct {
    gpa: Allocator,
    shared: *Shared,
    /// The model of each open window, by its id, in the order they opened.
    windows: std.AutoArrayHashMapUnmanaged(u64, *Window) = .empty,
    /// The model of what runs in no window: the start and the quit.
    none: *Window,
    /// How many times the user acted in a window, as the app core hears of it: a view opened or
    /// closed, a form edited, a window opened.
    acts: u64 = 0,

    /// What the app core is created with: what it uses of the settings a shell creates the core
    /// with. The core's project hands it to `create`, made from those settings by `of`, and so does
    /// a replay from the settings of a log's first line
    /// (docs/adr/index.md#0160).
    pub const Given = struct {
        /// What the shell can do (ADR 0175).
        can: std.EnumSet(t.ShellCan),
        /// The person's folder, which a dialog names a path in from `~`; null for none. The app core
        /// copies it.
        home: ?[]const u8 = null,
        /// The other place of git's global config, `XDG_CONFIG_HOME`; null for none. The app core
        /// copies it.
        config_home: ?[]const u8 = null,
        /// When the shell started the core, in milliseconds since 1970-01-01 00:00 UTC, and how
        /// many seconds its time zone was ahead of UTC then
        /// (docs/adr/0272-the-shell-passes-the-time-and-a-new-license-names-this-year.md).
        started: i64,
        utc_offset: i32 = 0,
        /// The command line tool the shell ships, and where its link goes; null for none. The app
        /// core copies it.
        command_line_tool: ?t.CommandLineTool = null,
        /// The language the shell's platform picked for the app
        /// (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).
        language: t.Language = .english,

        /// What the app core uses of `settings`. It keeps nothing of them that it doesn't copy.
        pub fn of(settings: t.CoreSettings) Given {
            const git = settings.gitEnvironment;
            return .{
                .can = .initMany(settings.can),
                .home = git.home,
                .config_home = git.xdgConfigHome,
                .started = settings.started,
                .utc_offset = settings.utcOffset,
                .command_line_tool = settings.commandLineTool,
                .language = settings.language,
            };
        }

        /// A shell that can do every case, started at `started` in UTC: the one the simulation
        /// explores, so it reaches every action, and the one of the tests that don't look at what
        /// a shell can do.
        pub fn every(started: i64) Given {
            return .{ .can = .full, .started = started };
        }
    };

    pub fn create(gpa: Allocator, settings: Given) *App {
        const app = must(gpa.create(App));
        const shared = must(gpa.create(Shared));
        shared.* = .{
            .gpa = gpa,
            .can = settings.can,
            .now = settings.started,
            .utc_offset = settings.utc_offset,
            .language = settings.language,
        };
        if (settings.home) |home| if (home.len != 0) shared.home.set(gpa, home);
        if (settings.config_home) |home| if (home.len != 0) shared.config_home.set(gpa, home);
        if (settings.command_line_tool) |tool| shared.command_line_tool.set(gpa, tool);
        app.* = .{ .gpa = gpa, .shared = shared, .none = Window.create(gpa, shared, 0) };
        return app;
    }

    pub fn destroy(app: *App) void {
        for (app.windows.values()) |w| w.destroy();
        app.windows.deinit(app.gpa);
        app.none.destroy();
        app.shared.deinit();
        const gpa = app.gpa;
        gpa.destroy(app.shared);
        gpa.destroy(app);
    }

    /// The model of `window`, or of no window for null.
    pub fn of(app: *const App, window: ?M.WindowRef) *Window {
        return app.ofId(if (window) |w| w.id else null);
    }

    /// The model of the window `id`, or of no window for null. The runtime hands a hook only a
    /// window it told the app core of.
    pub fn ofId(app: *const App, id: ?u64) *Window {
        const w = app.windows.get(id orelse return app.none).?;
        // A window's model is kept by the window's id, and shares what every window does.
        Always.at(.window_model_by_its_id, w.id == id.? and w.shared == app.shared);
        return w;
    }

    /// The calls of `running` made in the window `id`, in `a`.
    fn callsOf(a: Allocator, running: []const Running, id: u64) []const Running {
        var out: std.ArrayList(Running) = .empty;
        for (running) |r| if (r.window == id) must(out.append(a, r));
        return out.items;
    }

    /// The window of the repository `repository` among the windows, other than `but`: its params
    /// name it.
    fn windowOf(app: *const App, repository: []const u8, but: ?u64) ?*Window {
        for (app.windows.values()) |w| {
            if (but == w.id) continue;
            if (w.opened_for.get()) |of_window| if (eql(of_window, repository)) return w;
        }
        return null;
    }

    /// The repositories open in windows, the window acted in last last: what a quit saves. A
    /// window that shows none names the one it opens, which its start records once it opens, and
    /// the one it can't find while GitDesk knows it. With them, how the Issues of each are laid
    /// out, of those not laid out as by default (`t.WindowIssuesLayout.isDefault`).
    fn openWindows(app: *const App, a: Allocator) t.OpenWindows {
        const open = must(a.dupe(*Window, app.windows.values()));
        std.mem.sort(*Window, open, {}, struct {
            fn before(_: void, x: *Window, y: *Window) bool {
                return x.acted < y.acted;
            }
        }.before);
        var out: std.ArrayList([]const u8) = .empty;
        var layouts: std.ArrayList(t.WindowIssuesLayout) = .empty;
        for (open) |w| {
            const repository = must(a.dupe(u8, w.current.get() orelse opening: {
                const of_window = w.opened_for.get() orelse continue;
                if (!w.opening and !forms.contains(app.none.repositoryList(), of_window)) continue;
                break :opening of_window;
            }));
            must(out.append(a, repository));
            const kept = w.issues_area.keptAs(repository);
            if (!kept.isDefault()) must(layouts.append(a, kept));
        }
        return .{ .windows = out.items, .issuesLayouts = layouts.items };
    }

    /// What `w` did to its commit form is the draft of its working tree, which every other window
    /// that shows that working tree shows too: a working tree has one form, whichever window shows
    /// it. Each window shows the draft of its working tree after it.
    fn shareDraft(app: *App, w: *const Window) void {
        w.keepDraft();
        for (app.windows.values()) |other| if (other != w) other.takeDraft();
        if (app.none != w) app.none.takeDraft();
        for (app.windows.values()) |each| Always.at(.window_shows_its_draft, each.showsItsDraft());
        // A draft is of a repository the list holds: one removed took its drafts.
        const known = app.none.repositoryList();
        for (app.shared.drafts.get() orelse &.{}) |kept| {
            Always.at(.draft_of_a_repository_listed, forms.contains(known, kept.repository));
        }
    }

    /// The fields of the settings as they are applied, copied into `a`, where a window shows the
    /// settings' form; null where none does.
    fn settingsShown(app: *const App, a: Allocator) ?t.AppSettingsFields {
        for (app.windows.values()) |w| if (w.forms.get(.AppSettingsDialog) != null) {
            return uim.typed.clone(a, app.shared.appliedFields());
        };
        return null;
    }

    /// Each field of the settings whose value applied is no longer what it was `before` a step, as
    /// a confirmation's box "Do not show this message again" turns its prompt off in another
    /// window, is set in every window that shows the settings' form; the fields that stayed, and
    /// what was typed in them, are left as they are.
    fn shareSettings(app: *App, before: ?t.AppSettingsFields) void {
        const was = before orelse return;
        const now = app.shared.appliedFields();
        var changed: t.AppSettingsFields = .{};
        var any = false;
        inline for (@typeInfo(t.AppSettingsFields).@"struct".field_names) |name| {
            if (!uim.typed.eql(@field(now, name).?, @field(was, name).?)) {
                @field(changed, name) = @field(now, name);
                any = true;
            }
        }
        if (!any) return;
        for (app.windows.values()) |w| if (w.forms.get(.AppSettingsDialog) != null) {
            w.forms.edit(.AppSettingsDialog, changed);
        };
    }

    fn acted(app: *App, w: *Window) void {
        // No window was acted in after the last act the app core counted.
        Always.at(.acts_counted_in_order, w.acted <= app.acts);
        app.acts += 1;
        w.acted = app.acts;
    }

    // ---- hooks: the live state ----

    pub fn state(app: *const App, _: Allocator, _: []const Running) t.State {
        const shared = app.shared;
        const any_open = for (app.windows.values()) |w| {
            if (w.workTree() != null) break true;
        } else false;
        return .{
            .app = .{
                .welcomeCompleted = shared.welcome_completed,
                .hasRepositories = app.none.repositoryList().len != 0,
                .repositoryOpen = any_open,
                .startFailed = shared.start_failed,
                .can = shellCans(shared.can),
                .templateSelected = shared.templateSelected() != null,
                .placeholderSelected = shared.placeholderSelected() != null,
                .valueSelected = shared.valueSelected() != null,
                .groupSelected = shared.repository_groups.placeIn(shared.repositoryGroups()) != null,
                .customToolSelected = shared.customToolSelected() != null,
                .commandLineTool = shared.command_line_tool.get() != null,
            },
            .settings = shared.liveSettings(),
        };
    }

    pub fn windowState(
        app: *const App,
        a: Allocator,
        comptime _: M.WindowKind,
        window: M.WindowRef,
        running: []const Running,
    ) t.WindowState {
        var live = app.of(window).windowState(callsOf(a, running, window.id));
        // What a request from outside GitDesk found for the window of its repository, by its params.
        live.arrival = switch (window.window) {
            .Repository => |params| outside.shownIn(
                app.shared.arrival.get(),
                params.repository,
                app.of(window).workTree(),
            ),
            else => .none,
        };
        return live;
    }

    /// The windows `.openEach` opens: the repositories a quit saved, at the start; with none, the
    /// window of no repository.
    pub fn opens(app: *const App, a: Allocator, comptime kind: M.WindowKind) []const M.WindowParamsOf(kind) {
        if (comptime kind != .Repository) return &.{};
        const repositories = app.shared.opens.get() orelse &.{};
        if (repositories.len == 0) return must(a.dupe(t.RepositoryWindow, &.{.{}}));
        const out = must(a.alloc(t.RepositoryWindow, repositories.len));
        for (out, repositories) |*o, repository| o.* = .{ .repository = must(a.dupe(u8, repository)) };
        return out;
    }

    /// The repository the window of a clone, a create or an add takes once the call is done: what
    /// it made or added, which a window elsewhere may have open; else the one the window has
    /// (docs/adr/0239-a-window-takes-the-params-a-call-found.md). The window a request from
    /// outside GitDesk goes on in: that of the repository of the list it found, else that of none
    /// (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
    pub fn reopens(_: *const App, a: Allocator, comptime op: M.Operation, call: Rt.Call(op)) M.ReopensOf(op) {
        if (call.kept.?.opens) |repository| return .{ .repository = must(a.dupe(u8, repository)) };
        if (comptime op == .@"Op.OpenFromOutside") return .{};
        return uim.typed.clone(a, call.window.?.window.Repository);
    }

    /// What the model says of the commit, the worktree or the repository a view or a route names,
    /// in its window (docs/adr/index.md#0196).
    pub fn project(
        app: *const App,
        _: Allocator,
        comptime projection: M.Projection,
        window: ?M.WindowRef,
        argument: M.ArgumentOf(projection),
        _: []const Running,
    ) M.AnswerOf(projection) {
        if (comptime projection == .repositoryElsewhere) {
            return app.windowOf(argument, if (window) |w| w.id else null) != null;
        }
        // Nor is a worktree another window shows removed: that window would show a folder that is
        // gone.
        if (comptime projection == .worktreeRemovable) {
            if (app.shownElsewhere(app.of(window), argument)) return false;
        }
        return app.of(window).project(projection, argument);
    }

    /// Whether a window other than `own` shows the working tree at `path`.
    fn shownElsewhere(app: *const App, own: *const Window, path: []const u8) bool {
        for (app.windows.values()) |other| if (other != own) if (other.workTree()) |shown| {
            if (eql(shown, path)) return true;
        };
        return false;
    }

    /// Why the app core refuses a call of `op` as it starts, for what another window shows: a
    /// removal of a worktree that a window came to show since the removal was asked, as one that
    /// located its repository there, or opened it, while the dialog asked or the call waited for
    /// its turn (`worktreeRemovable`). Null for a call it doesn't refuse.
    fn refusalAtItsTurn(app: *const App, comptime op: M.Operation, call: Rt.StepCall(op), started: bool) ?[]const u8 {
        if (comptime op != .@"Op.RemoveWorktree") return null;
        if (!started or !app.shownElsewhere(app.of(call.window), call.request.worktree)) return null;
        return plain(app.shared.language, .worktree_shown_elsewhere);
    }

    /// What an action is given, of the model of its window (`Window.given`).
    pub fn given(
        app: *const App,
        _: Allocator,
        comptime view: ?M.View,
        comptime action: M.Action,
        window: ?M.WindowRef,
        params: M.GivenParamsOf(view),
        _: []const Running,
    ) M.GivenOf(view, action) {
        return app.of(window).given(view, action, params);
    }

    pub fn sources(
        app: *const App,
        _: Allocator,
        comptime source: M.Source,
        window: ?M.WindowRef,
    ) M.SourceRequestsOf(source) {
        return app.of(window).sourceOf(source);
    }

    // ---- hooks: the windows ----

    /// A window opens: its model, which takes what a call read for it.
    pub fn onOpenWindow(app: *App, window: M.WindowRef) void {
        // The window is one the app core holds no model of yet, and not the model of no window.
        Always.at(.window_model_made_once, window.id != app.none.id and !app.windows.contains(window.id));
        const w = Window.create(app.gpa, app.shared, window.id);
        switch (window.window) {
            .Repository => |params| if (params.repository) |repository| {
                w.opened_for.set(app.gpa, repository);
                w.opening = true;
                // The window a start opens again lays out and sorts its Issues as at the quit, and
                // one of a repository whose window closed as that one did, once.
                for (app.shared.issues_layouts.get() orelse &.{}) |kept| if (eql(kept.repository, repository)) {
                    w.issues_area.take(kept);
                    app.shared.issues_layouts.setAllBut(app.gpa, &.{.repository}, repository, null);
                    break;
                };
                if (app.shared.handoff.get()) |handed| if (eql(handed.open.repository, repository)) {
                    w.handed.set(app.gpa, handed);
                };
            },
            else => {},
        }
        app.shared.handoff.clear();
        must(app.windows.put(app.gpa, window.id, w));
        app.acted(w);
        // What was read for a window is the window's, of the repository it was opened for.
        if (w.handed.get()) |handed| {
            Always.at(.read_for_a_window_of_its_repository, eql(handed.open.repository, w.opened_for.get().?));
        }
    }

    /// A window closed: its model goes, and how its Issues are laid out stays for the next window
    /// of its repository, in memory alone: the saved state names the layouts of the windows open
    /// at the quit.
    pub fn onCloseWindow(app: *App, window: M.WindowRef) void {
        const w = (app.windows.fetchOrderedRemove(window.id) orelse return).value;
        if (w.current.get() orelse w.opened_for.get()) |repository| {
            const kept = w.issues_area.keptAs(repository);
            const held: ?t.WindowIssuesLayout = if (kept.isDefault()) null else kept;
            app.shared.issues_layouts.setAllBut(app.gpa, &.{.repository}, repository, held);
        }
        w.destroy();
    }

    // ---- hooks: actions ----

    /// The log takes each action the runtime takes, before what it does: one of a window, of a
    /// view in it, and of the app, in no window. Its payload is named, and a secret in it never
    /// (`texts.log.sent`).
    pub fn onAction(
        app: *App,
        comptime action: M.Action,
        _: ?M.WindowRef,
        _: ?M.View,
        payload: M.PayloadOf(action),
    ) void {
        var arena: ArenaAllocator = .init(app.gpa);
        defer arena.deinit();
        app.shared.logged(.action, texts.log.sent(arena.allocator(), app.shared.language, action, payload));
    }

    // ---- hooks: forms and views ----

    pub fn edit(app: *App, comptime form: M.Form, window: M.WindowRef, fields: M.FieldsOf(form)) void {
        const w = app.of(window);
        app.acted(w);
        w.edit(form, window, fields);
        if (comptime form == .CommitMessageForm) app.shareDraft(w);
    }

    pub fn onRefused(app: *App, comptime form: M.Form, window: M.WindowRef) void {
        const w = app.of(window);
        w.onRefused(form, window);
        if (comptime form == .CommitMessageForm) app.shareDraft(w);
    }

    pub fn validate(app: *const App, a: Allocator, comptime form: M.Form, window: M.WindowRef) Rt.Checked(form) {
        return app.of(window).validate(a, form, window);
    }

    pub fn onOpen(
        app: *App,
        comptime view: M.View,
        window: M.WindowRef,
        params: M.ViewParamsOf(view),
        _: M.ErrorHeld(view),
    ) void {
        const w = app.of(window);
        app.acted(w);
        w.onOpen(view, window, params);
        // The main view of an area is a place of the window's trail.
        w.visit(view);
    }

    pub fn onClose(app: *App, comptime view: M.View, window: M.WindowRef, params: M.ViewParamsOf(view)) void {
        const w = app.of(window);
        app.acted(w);
        w.onClose(view, window, params);
    }

    pub fn viewModel(
        app: *const App,
        a: Allocator,
        comptime view: M.View,
        window: M.WindowRef,
        params: M.ViewParamsOf(view),
        held: M.ErrorHeld(view),
        running: []const Running,
    ) M.ViewModelOf(view) {
        return app.of(window).viewModel(a, view, window, params, held, callsOf(a, running, window.id));
    }

    /// The alert of the app's error, which no window shows: titled by what failed, the cause its
    /// informative text.
    pub fn appErrorModel(app: *const App, _: Allocator, err: M.AppError) t.AppErrorModel {
        return .{ .title = texts.appErrorTitle(app.shared.language, err.op), .text = err.cause };
    }

    pub fn slice(
        app: *const App,
        a: Allocator,
        comptime view: M.View,
        comptime list: M.List,
        window: M.WindowRef,
        params: M.ViewParamsOf(view),
        _: M.ErrorHeld(view),
        offset: usize,
        limit: usize,
    ) ?[]const M.ItemOf(list) {
        return app.of(window).slice(a, view, list, window, params, offset, limit);
    }

    pub fn whyNot(
        app: *const App,
        a: Allocator,
        comptime condition: M.Condition,
        window: M.WindowRef,
        reason: M.ReasonOf(condition),
        action: M.Action,
    ) []const u8 {
        return app.of(window).whyNot(a, condition, window, reason, action);
    }

    // ---- hooks: calls ----

    /// The request of a call; that of the quit is the windows open, of every window's model.
    pub fn prepare(app: *const App, a: Allocator, comptime op: M.Operation, call: Rt.Call(op)) Rt.Prepared(op) {
        if (comptime op == .@"Op.SaveWindows") return .{ .request = app.openWindows(a) };
        return app.of(call.window).prepare(a, op, call);
    }

    pub fn subject(app: *const App, a: Allocator, comptime op: M.Operation, call: Rt.Call(op)) t.Subject {
        return app.of(call.window).subject(a, op, call);
    }

    pub fn step(
        app: *App,
        a: Allocator,
        comptime op: M.Operation,
        call: Rt.StepCall(op),
        last: ?M.Last(op),
    ) M.Next(op) {
        const w = app.of(call.window);
        app.logStep(a, op, call, last);
        // A worktree moved: every window that shows it goes on at its new folder, before the call's
        // own reads its status there. One git said it failed to move, whose old folder was gone
        // after it, is followed once its status at the new folder is read, or failed for a cause
        // other than a folder that is gone: it is read there once more.
        if (comptime op == .@"Op.RenameWorktree") if (last) |ended| switch (ended) {
            .@"Git.WorktreeMove" => |how| if (how == .result) {
                app.worktreeMoved(call.request.worktree, call.request.path);
            },
            .@"Git.Status" => |how| if (Window.readWhereMoved(op, call)) {
                const there = switch (how) {
                    .result => true,
                    .failure => |failed| failed.name != .@"Repository.Missing",
                };
                if (there) app.worktreeMoved(call.request.worktree, call.request.path);
            },
            else => {},
        };
        const before = app.settingsShown(a);
        const asked = if (app.refusalAtItsTurn(op, call, last == null)) |why|
            w.refusedAtItsTurn(op, call, why)
        else
            w.step(a, op, call, last);
        if (comptime core.isRepositoryOp(op)) app.catchUp(w);
        if (asked == .done) app.shared.logged(.operation, texts.log.done(a, app.shared.language, op));
        // A call `step` fails ends with no `applyError`, which hears of the others alone.
        if (asked == .fail) app.logFailed(a, op, asked.fail);
        app.shareSettings(before);
        // A worktree removed has no form left, whether its window stayed or closed.
        if (comptime op == .@"Op.RemoveWorktree") if (asked == .done) app.shared.dropDraft(call.request.worktree);
        app.shareDraft(w);
        // The other windows take the status after the draft the step left, which they show.
        if (comptime @hasField(M.Last(op), "Git.Status")) if (last) |ended| switch (ended) {
            .@"Git.Status" => |how| switch (how) {
                .result => |read| app.shareStatus(w, read),
                .failure => {},
            },
            else => {},
        };
        // The status after the call's command couldn't be read, which its window says: so does
        // every other window that shows that working tree.
        if (comptime @TypeOf(call.kept.*) == Kept) if (asked == .fail and w.status_unread) {
            if (call.kept.status_unread) |cause| app.shareUnread(w, call.id, cause);
        };
        return asked;
    }

    /// The status after a command a call of `w` ran couldn't be read, as `cause` says: every other
    /// window that shows its working tree says so too. The executors count the read that failed
    /// for the watcher of each window, which then reads nothing of the change
    /// (`src/exec/watcher.zig`).
    fn shareUnread(app: *App, w: *const Window, call: u64, cause: []const u8) void {
        const tree = w.workTree() orelse return;
        for (app.windows.values()) |other| if (other != w) {
            if (eql(other.workTree() orelse continue, tree)) other.statusNotReadShared(call, cause);
        };
    }

    /// A status a call of `w` read is of its working tree, whichever window shows it: every other
    /// window that shows that working tree takes it, as one from outside, and none holds a status
    /// older than a read that ended. The executors count a read of a working tree for each run
    /// watching it, so a change the read covers starts no read in another window
    /// (`src/exec/watcher.zig`).
    fn shareStatus(app: *App, w: *const Window, s: t.Status) void {
        for (app.windows.values()) |other| if (other != w) {
            other.statusShared(s);
            app.shareDraft(other);
        };
    }

    /// A window that opened a working tree took the status its call read before it opened it. A
    /// status of that working tree read since, as a change from outside that the watcher of
    /// another window on it reported, went to every window while `w` still showed the one it
    /// left, and was not its: `w` takes the newest status another window that shows the working
    /// tree holds, as each of them took that one. A window's own watcher starts once it shows the
    /// working tree, and reads no change from before
    /// (docs/adr/0236-a-machine-has-windows-and-a-repository-opens-in-its-own.md).
    fn catchUp(app: *App, w: *Window) void {
        const tree = w.workTree() orelse return;
        const mine = if (w.status.get()) |held| held.version else 0;
        var newest: ?t.Status = null;
        for (app.windows.values()) |other| if (other != w) {
            if (!eql(other.workTree() orelse continue, tree)) continue;
            const theirs = other.status.get() orelse continue;
            if (theirs.version > (if (newest) |n| n.version else mine)) newest = theirs;
        };
        w.statusShared(newest orelse return);
        app.shareDraft(w);
    }

    /// The worktree whose folder was `from` is at `to`, in what every window shares and in each
    /// window that shows it.
    fn worktreeMoved(app: *App, from: []const u8, to: []const u8) void {
        app.shared.worktreeMoved(from, to);
        for (app.windows.values()) |w| w.worktreeMoved(from, to);
        app.none.worktreeMoved(from, to);
    }

    /// The log takes what a step of a call tells of: the first, the call that started, after the
    /// action that started it (`onAction`); any other, the effect that ended, with how it ended.
    fn logStep(app: *App, a: Allocator, comptime op: M.Operation, call: Rt.StepCall(op), last: ?M.Last(op)) void {
        const ended = last orelse {
            app.shared.logged(.operation, texts.log.started(a, app.shared.language, op, call.task));
            return;
        };
        // A step after a question is handed no effect.
        const of_step = call.step orelse return;
        const err: ?OpError = switch (ended) {
            inline else => |how| switch (how) {
                .result => null,
                .failure => |failure| failure,
            },
        };
        switch (of_step) {
            inline else => |request, tag| {
                const effect = comptime @field(M.Effect, @tagName(tag));
                const kind: t.LogKind = if (comptime texts.log.isGit(effect)) .git else .operation;
                app.shared.logged(kind, texts.log.stepEnded(a, app.shared.language, op, effect, request, err));
            },
        }
    }

    /// The log takes the error a call of `op` failed with; a cancel is no error, and is the call's.
    fn logFailed(app: *App, a: Allocator, op: M.Operation, err: OpError) void {
        const kind: t.LogKind = if (err.name == .Cancelled) .operation else .@"error";
        app.shared.logged(kind, texts.log.failed(a, app.shared.language, op, err));
    }

    pub fn applyError(app: *App, comptime op: M.Operation, call: Rt.Call(op), err: OpError) void {
        const w = app.of(call.window);
        var arena: ArenaAllocator = .init(app.gpa);
        defer arena.deinit();
        const before = app.settingsShown(arena.allocator());
        app.logFailed(arena.allocator(), op, err);
        w.applyError(op, call, err);
        app.shareSettings(before);
        app.shareDraft(w);
    }

    pub fn doing(app: *const App, a: Allocator, comptime op: M.Operation, call: Rt.Call(op)) []const u8 {
        return app.of(call.window).doing(a, op, call);
    }

    pub fn onProgress(app: *App, comptime op: M.Operation, call: Rt.Call(op), data: M.StepProgress(op)) void {
        app.of(call.window).onProgress(op, call, data);
    }

    /// A change from outside: a status, which the window of its working tree takes, or the time.
    pub fn onExternal(
        app: *App,
        comptime kind: M.NotificationKind,
        _: ?M.WindowRef,
        data: M.NotificationOf(kind),
    ) void {
        switch (kind) {
            // A status that ends amend mode changes the draft of its working tree.
            .status => for (app.windows.values()) |w| {
                w.statusShared(data);
                app.shareDraft(w);
            },
            // A minute passed: the model keeps the time it carries, and the views shown again
            // after it word their times by it
            // (docs/adr/index.md#0152).
            .minute => app.shared.now = data.milliseconds,
        }
    }
};

/// Whether the shell can, case by case, as the live state says it.
fn shellCans(can: std.EnumSet(t.ShellCan)) t.ShellCans {
    var cans: t.ShellCans = .{};
    inline for (comptime std.enums.values(t.ShellCan)) |case| @field(cans, @tagName(case)) = can.contains(case);
    return cans;
}

test "a shell that names a case can, and one that names none can't" {
    const twice: []const t.ShellCan = &.{ .chooseProgram, .chooseProgram };
    const named = App.Given.of(.{
        .stateDir = "/s",
        .git = "/g",
        .gitEnvironment = .{},
        .started = 0,
        .utcOffset = 0,
        .can = twice,
    });
    try std.testing.expect(shellCans(named.can).chooseProgram);
    try std.testing.expectEqual(1, named.can.count());
    const none = App.Given.of(.{ .stateDir = "/s", .git = "/g", .gitEnvironment = .{}, .started = 0, .utcOffset = 0 });
    try std.testing.expectEqual(0, none.can.count());
    try std.testing.expect(!shellCans(none.can).chooseProgram);
}
