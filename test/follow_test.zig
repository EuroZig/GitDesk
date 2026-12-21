//! The journeys' sessions, followed as their logs grow, as the debug window follows the log a
//! running GitDesk writes (docs/adr/0314-the-debug-tools-list-the-machine-once-and-follow-the-log.md):
//! each journey of this binary runs again with its runtime recording its session as a log in memory
//! (`uim.MessageLog` as its recorder), and, as it ends, `uim.Follow` follows the log a line at a
//! time on a fresh app core made from the log's settings, as `tools/replay.zig` makes one. Each step
//! holds the effects the journey's message handed out with their requests, each with the outcome
//! and the reports of progress the journey handed back for it, and the runs it turned on and off;
//! the last holds the windows and the state the journey ended with.

const std = @import("std");
const builtin = @import("builtin");
const Allocator = std.mem.Allocator;
const ArenaAllocator = std.heap.ArenaAllocator;
const uim = @import("uim");
const journey = @import("journey.zig");
const App = journey.App;
const M = journey.M;
const Rt = journey.Rt;
const t = journey.t;
const must = uim.must;
const gpa = std.testing.allocator;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

const Follow = uim.Follow(M);
const Log = uim.MessageLog(M);

/// The folder of the app's state a log of a journey names: no journey reads one.
const state_dir = "/journey/state";

test "each journey's log, followed a line at a time, holds the effects it handed out and their outcomes" {
    var following: Following = .{};
    defer following.deinit();
    journey.recording = following.recording();
    defer journey.recording = null;
    var ran: usize = 0;
    var otherwise: usize = 0;
    for (builtin.test_functions) |test_fn| {
        if (!journey.isJourney(test_fn.name)) continue;
        test_fn.func() catch |err| switch (err) {
            error.SkipZigTest => continue,
            else => {
                std.debug.print("the journey {s} failed while it was recorded: {t}\n", .{ test_fn.name, err });
                return err;
            },
        };
        if (following.failed) |err| {
            std.debug.print("the log of the journey {s} was followed otherwise: {t}\n", .{ test_fn.name, err });
            following.failed = null;
            otherwise += 1;
        }
        ran += 1;
    }
    if (otherwise != 0) return error.TestFollowedOtherwise;
    try expect(ran != 0);
    // Each journey makes one session or more.
    try expect(following.followed >= ran);
    try expect(following.effects != 0);
    try expect(following.outcomes != 0);
    try expect(following.reports != 0);
}

/// The sessions of the journeys being recorded, each followed as its journey ends.
const Following = struct {
    sessions: std.ArrayList(*Session) = .empty,
    /// How many sessions were followed, and how many effects, outcomes and reports of progress
    /// their steps held.
    followed: usize = 0,
    effects: usize = 0,
    outcomes: usize = 0,
    reports: usize = 0,
    /// Why the first log of the journey that runs followed otherwise, cleared as the next starts.
    failed: ?anyerror = null,

    fn deinit(f: *Following) void {
        for (f.sessions.items) |s| s.destroy();
        f.sessions.deinit(gpa);
    }

    fn recording(f: *Following) journey.Recording {
        return .{ .ptr = f, .begin = begin, .end = end };
    }

    fn begin(ptr: *anyopaque, rt: *Rt, given: App.Given) void {
        const f: *Following = @ptrCast(@alignCast(ptr));
        must(f.sessions.append(gpa, Session.create(rt, given)));
    }

    fn end(ptr: *anyopaque, rt: *Rt) void {
        const f: *Following = @ptrCast(@alignCast(ptr));
        const at = for (f.sessions.items, 0..) |s, i| {
            if (s.rt == rt) break i;
        } else unreachable;
        const s = f.sessions.orderedRemove(at);
        defer s.destroy();
        s.expectFollowed(f) catch |err| if (f.failed == null) {
            f.failed = err;
        };
        f.followed += 1;
    }
};

/// A journey's session: its log, and what its runtime told its recorder of each message.
const Session = struct {
    arena: ArenaAllocator,
    out: std.Io.Writer.Allocating,
    log: Log,
    rt: *Rt,
    given: App.Given,
    settings: M.Settings,
    had: std.ArrayList(Had) = .empty,
    /// What the message at hand handed back: a result or a failure, or a report of progress.
    resolved: ?Resolved = null,
    reported: ?Call = null,

    const Call = struct { id: u64, step: u32 };
    const Had = struct {
        effects: []const Handed,
        runs: []const Ran,
        resolved: ?Resolved,
        reported: ?Call,
    };
    const Handed = struct {
        id: u64,
        step: u32,
        op: M.Operation,
        effect: M.Effect,
        window: ?u64,
        stopping: bool,
        request: []const u8,
    };
    const Ran = struct { on: bool, id: u64, source: M.Source, window: ?u64, request: []const u8 };
    const Resolved = struct { call: Call, outcome: []const u8, failure: ?M.Error };

    /// Records the session of `rt`, whose app core was created with `given`: its recorder, set
    /// before its first message, writes the log and keeps what each message led to.
    fn create(rt: *Rt, given: App.Given) *Session {
        const s = must(gpa.create(Session));
        s.* = .{
            .arena = .init(gpa),
            .out = .init(gpa),
            .log = undefined,
            .rt = rt,
            .given = given,
            .settings = undefined,
        };
        s.settings = settingsOf(s.arena.allocator(), given);
        s.log = .init(&s.out.writer, s.settings, null);
        rt.recorder = .{ .ptr = s, .heard = heard, .led = led };
        return s;
    }

    fn destroy(s: *Session) void {
        s.out.deinit();
        s.arena.deinit();
        gpa.destroy(s);
    }

    fn heard(ptr: *anyopaque, input: Rt.Input) void {
        const s: *Session = @ptrCast(@alignCast(ptr));
        const log = s.log.recorder();
        log.heard(log.ptr, input);
        s.resolved = switch (input) {
            .resolve => |r| .{
                .call = .{ .id = r.id, .step = r.step },
                .outcome = jsonOf(s.arena.allocator(), r.outcome),
                .failure = switch (r.outcome) {
                    .result => null,
                    .failure => |err| err.name,
                },
            },
            else => null,
        };
        s.reported = switch (input) {
            .progress => |p| .{ .id = p.id, .step = p.step },
            else => null,
        };
    }

    fn led(ptr: *anyopaque, to: Rt.Led) void {
        const s: *Session = @ptrCast(@alignCast(ptr));
        const log = s.log.recorder();
        log.led(log.ptr, to);
        const a = s.arena.allocator();
        var effects: std.ArrayList(Handed) = .empty;
        for (to.started) |r| {
            const effect = r.effect orelse continue;
            must(effects.append(a, .{
                .id = r.call.id,
                .step = r.step,
                .op = r.call.op,
                .effect = std.meta.activeTag(effect),
                .window = if (r.call.window) |w| w.id else null,
                .stopping = r.stopping,
                .request = jsonOf(a, effect),
            }));
        }
        const runs = must(a.alloc(Ran, to.switched.len));
        for (runs, to.switched) |*ran, switched| {
            const on, const run = switch (switched) {
                .on => |run| .{ true, run },
                .off => |run| .{ false, run },
            };
            ran.* = .{
                .on = on,
                .id = run.id,
                .source = run.source,
                .window = run.window,
                .request = jsonOf(a, run.request),
            };
        }
        must(s.had.append(a, .{
            .effects = effects.items,
            .runs = runs,
            .resolved = s.resolved,
            .reported = s.reported,
        }));
    }

    /// Follows the log a line at a time, and holds each step to what the session had.
    fn expectFollowed(s: *Session, f: *Following) !void {
        s.rt.recorder = null;
        // The app core made from the log's settings is the one the journey made.
        try expect(std.meta.eql(s.given, App.Given.of(s.settings)));
        var maker: Maker = .{};
        var follow: Follow = .init(gpa, .of(&maker));
        defer follow.deinit();
        const text = s.out.written();
        // Each whole line after the first is a step, once it is whole.
        var lines: usize = 0;
        var end: usize = 0;
        while (std.mem.findScalarPos(u8, text, end, '\n')) |newline| {
            end = newline + 1;
            try follow.more(text[0..end]);
            if (follow.differed) |d| {
                std.debug.print("  message {d} led otherwise in {t}: {s}\n", .{
                    d.index, d.part, follow.steps.items[d.index].message,
                });
                return error.TestLogDiffered;
            }
            try expectEqual(lines, follow.steps.items.len);
            lines += 1;
        }
        try expectEqual(text.len, end);
        try expectEqual(null, follow.differed);
        try expectEqual(null, follow.unread);
        try s.expectAsHad(&follow, f);
        try s.expectEndedAs(&follow);
    }

    /// Does each step hold what the session had at its message: the effects it handed out, each
    /// with its request, the runs it turned on and off, and the outcome or the report of progress
    /// beside the effect it was handed back for?
    fn expectAsHad(s: *const Session, follow: *const Follow, f: *Following) !void {
        try expectEqual(s.had.items.len, follow.steps.items.len);
        for (follow.steps.items, s.had.items, 0..) |step, had, index| {
            try expectEqual(index, step.index);
            try expectEqual(had.effects.len, step.effects.len);
            for (step.effects, had.effects) |place, handed| {
                const effect = follow.effects.items[place];
                try expectEqual(index, effect.at);
                try expectEqual(handed.id, effect.id);
                try expectEqual(handed.step, effect.step);
                try expectEqual(handed.op, effect.op);
                try expectEqual(handed.effect, effect.effect);
                try expectEqual(handed.window, effect.window);
                try expectEqual(handed.stopping, effect.stopping);
                try expectEqualStrings(handed.request, effect.request);
            }
            try expectEqual(had.runs.len, step.runs.len);
            for (step.runs, had.runs) |ran, run| {
                try expectEqual(run.on, ran.on);
                try expectEqual(run.id, ran.id);
                try expectEqual(run.source, ran.source);
                try expectEqual(run.window, ran.window);
                try expectEqualStrings(run.request, ran.request);
            }
            const call = if (had.resolved) |resolved| resolved.call else had.reported;
            if (step.reports) |place| {
                const effect = follow.effects.items[place];
                try expectEqual(call.?.id, effect.id);
                try expectEqual(call.?.step, effect.step);
                if (had.reported != null) {
                    try expect(std.mem.findScalar(usize, effect.progress.items, index) != null);
                    f.reports += 1;
                }
            }
        }
        // Each effect holds the outcome the session handed back for it first, at its message, and
        // one the session handed none back for none.
        for (follow.effects.items, 0..) |effect, place| {
            f.effects += 1;
            const at = for (s.had.items, 0..) |had, index| {
                const resolved = had.resolved orelse continue;
                if (resolved.call.id == effect.id and resolved.call.step == effect.step) break index;
            } else null;
            const index = at orelse {
                try expectEqual(null, effect.ended);
                continue;
            };
            const ended = effect.ended.?;
            const resolved = s.had.items[index].resolved.?;
            try expectEqual(index, ended.at);
            try expectEqual(resolved.failure, ended.failure);
            try expectEqualStrings(resolved.outcome, ended.outcome);
            try expectEqual(place, follow.steps.items[index].reports.?);
            f.outcomes += 1;
        }
    }

    /// Does the last step hold the windows, with their views, and the state the session ended with?
    fn expectEndedAs(s: *const Session, follow: *const Follow) !void {
        const steps = follow.steps.items;
        if (steps.len == 0) return;
        const last = steps[steps.len - 1];
        var arena: ArenaAllocator = .init(gpa);
        defer arena.deinit();
        const a = arena.allocator();
        const windows = s.rt.windows(a);
        try expectEqual(windows.len, last.windows.len);
        for (windows, last.windows) |w, kept| {
            try expectEqual(w.id, kept.id);
            try expectEqual(std.meta.activeTag(w.window), kept.kind);
            try expectEqual(s.rt.depth(w.id), kept.stack.len);
            for (kept.stack, 0..) |v, i| {
                const frame = s.rt.frameAt(w.id, i);
                try expectEqual(frame.view, v.view);
                try expectEqualStrings(jsonOf(a, frame.params), v.params);
            }
            try expectEqualStrings(jsonOf(a, s.rt.stateOfWindow(w.id).*), kept.state);
        }
        try expectEqualStrings(jsonOf(a, s.rt.state().*), last.state);
    }
};

/// The settings a shell passes that make the app core a journey made with `given`, in `a`.
fn settingsOf(a: Allocator, given: App.Given) M.Settings {
    var can: std.ArrayList(t.ShellCan) = .empty;
    var cases = given.can.iterator();
    while (cases.next()) |case| must(can.append(a, case));
    return .{
        .stateDir = state_dir,
        .git = journey.git_program,
        .gitEnvironment = .{ .home = given.home, .xdgConfigHome = given.config_home },
        .started = given.started,
        .utcOffset = given.utc_offset,
        .can = can.items,
        .commandLineTool = given.command_line_tool,
        .language = given.language,
    };
}

/// Makes the app core a log is followed on from its settings, as `tools/replay.zig` makes it.
const Maker = struct {
    pub fn make(_: *Maker, settings: M.Settings) Follow.Made {
        const app = App.create(gpa, .of(settings));
        return .{ .rt = Rt.create(gpa, .of(app)), .core = app };
    }

    pub fn destroy(_: *Maker, made: Follow.Made) void {
        const app: *App = @ptrCast(@alignCast(made.core));
        made.rt.destroy();
        app.destroy();
    }
};

/// `value` as a log writes it, in `a`.
fn jsonOf(a: Allocator, value: anytype) []const u8 {
    var out: std.Io.Writer.Allocating = .init(a);
    var jw: std.json.Stringify = .{ .writer = &out.writer };
    uim.message_log.writeValue(&jw, value) catch @panic("out of memory");
    return out.written();
}
