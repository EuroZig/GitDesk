//! A core without a shell, for the tests that run one against real git: the app core, its runtime
//! and a host with the executors of a sandbox, whose events a `Recorder` of the test's own type
//! keeps; the log of the session, where the test asks for it.

const std = @import("std");
const uim = @import("uim");
const gitdesk_app = @import("gitdesk_app");
const sandbox = @import("sandbox.zig");
const Sandbox = sandbox.Sandbox;
const recorder = @import("recorder.zig");
const App = gitdesk_app.App;
const M = gitdesk_app.M;
const Rt = gitdesk_app.Rt;
pub const Host = sandbox.Host;
const Log = uim.MessageLog(M);

pub const Options = struct {
    /// The session is written to a log, which `written` reads.
    log: bool = false,
};

/// The app core, the runtime and the host of a sandbox, whose events `Events` records. `Events`
/// declares `init(app: *App) Events`, which may keep the app core to read it on the core thread;
/// `deinit(e: *Events) void`; and `onEvent(e: *Events, event: Host.Event) void`, which runs on the
/// core thread under the recorder's lock.
pub fn Harness(comptime Events: type) type {
    return struct {
        const Self = @This();
        pub const Recorder = recorder.Recorder(Events);

        app: *App,
        rt: *Rt,
        /// Null once the test destroyed it, with `endHost`.
        host: ?*Host,
        recorder: Recorder,
        logged: ?Logged,

        const Logged = struct {
            out: std.Io.Writer.Allocating,
            log: Log,
        };

        /// Builds the harness in place: the log, where there is one, writes to a buffer of `h`.
        pub fn init(h: *Self, s: *Sandbox, options: Options) !void {
            const gpa = std.testing.allocator;
            const app = App.create(gpa, .every(sandbox.started));
            errdefer app.destroy();
            h.* = .{
                .app = app,
                .rt = undefined,
                .host = null,
                .recorder = .{ .io = s.io, .seen = Events.init(app) },
                .logged = null,
            };
            errdefer h.recorder.seen.deinit();
            if (options.log) {
                h.logged = .{ .out = .init(gpa), .log = undefined };
                const logged = &h.logged.?;
                logged.log = .init(&logged.out.writer, .{
                    .stateDir = s.state_dir,
                    .git = s.git_program,
                    .gitEnvironment = s.git_environment,
                    .started = sandbox.started,
                    .utcOffset = 0,
                }, null);
            }
            errdefer if (h.logged) |*logged| logged.out.deinit();
            h.rt = Rt.create(gpa, .of(app));
            errdefer h.rt.destroy();
            if (h.logged) |*logged| h.rt.recorder = logged.log.recorder();
            h.host = try Host.create(gpa, s.io, h.rt, .{
                .routes = &s.executors.routes,
                .ctx = &h.recorder,
                .onEvent = onEvent,
            });
        }

        /// Destroys the host, if the test has not, and what it ran on.
        pub fn deinit(h: *Self) void {
            h.endHost();
            h.rt.destroy();
            h.app.destroy();
            if (h.logged) |*logged| logged.out.deinit();
            h.recorder.seen.deinit();
        }

        /// Destroys the host, which waits for what runs, if the test has not yet.
        pub fn endHost(h: *Self) void {
            if (h.host) |host| host.destroy();
            h.host = null;
        }

        /// The log of the session, once the host is gone: the core thread writes no line after.
        pub fn written(h: *Self) []const u8 {
            h.endHost();
            return h.logged.?.out.written();
        }

        /// On the core thread, which may read the app core.
        fn onEvent(ctx: ?*anyopaque, event: Host.Event, _: Host.Answers) void {
            const r: *Recorder = @ptrCast(@alignCast(ctx.?));
            const e = r.lock();
            defer r.unlock();
            e.onEvent(event);
        }
    };
}
