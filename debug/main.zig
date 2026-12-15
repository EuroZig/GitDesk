//! gitdesk-debug: the debug window on a log of GitDesk, followed as it grows
//! (docs/adr/0314-the-debug-tools-list-the-machine-once-and-follow-the-log.md).
//!
//!     gitdesk-debug [--app <program> --logs <folder>] [<log file>]
//!
//! Handed a log file, it follows that. Handed none, it starts GitDesk's `program` with
//! `GITDESK_RECORD` set to a new file in `folder`, as `zig build debug` asks, and follows that
//! file, which the app makes as it starts. The app is not its child in any other way: quitting
//! the one leaves the other running.
//!
//! The one file of `debug/` that names GitDesk: it instantiates the window with GitDesk's machine
//! and its build, the one that replays, and makes the app core each replay runs on from the log's
//! settings, as `tools/replay.zig` makes it. The rest of `debug/` knows `uim.Follow` and `uim.Outline` alone.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const dvui = @import("dvui");
const gitdesk_app = @import("gitdesk_app");
const gitdesk_build = @import("gitdesk_build");
const App = gitdesk_app.App;
const M = gitdesk_app.M;
const Rt = gitdesk_app.Rt;
const Window = @import("window.zig").Window(M);
const Follow = Window.Follow;

pub const dvui_app: dvui.App = .{
    .config = .{ .startFn = start },
    .initFn = init,
    .deinitFn = deinit,
    .frameFn = frame,
};
pub const main = dvui.App.main;
pub const panic = dvui.App.panic;
pub const std_options: std.Options = .{ .logFn = dvui.App.logFn };

const usage = "usage: zig build debug [-- <log file>]\n" ++
    "       gitdesk-debug [--app <program> --logs <folder>] [<log file>]\n";

/// Makes GitDesk's app core from a log's settings, and a runtime on it.
const Maker = struct {
    gpa: Allocator,

    pub fn make(mk: *Maker, settings: M.Settings) Follow.Made {
        const app = App.create(mk.gpa, .of(settings));
        return .{ .rt = Rt.create(mk.gpa, .of(app)), .core = app };
    }

    pub fn destroy(_: *Maker, made: Follow.Made) void {
        made.rt.destroy();
        const app: *App = @ptrCast(@alignCast(made.core));
        app.destroy();
    }
};

/// What the arguments ask for: the log file to follow, or the app to start on a new one in a
/// folder.
const Asked = union(enum) {
    log: []const u8,
    app: struct { program: []const u8, logs: []const u8 },
};

var asked: Asked = undefined;
var maker: Maker = undefined;
var window: Window = undefined;

/// Reads the arguments before a window opens; dvui asks for the options more than once.
fn start() dvui.App.StartOptions {
    const process = dvui.App.main_init.?;
    const args = process.minimal.args.toSlice(process.arena.allocator()) catch @panic("out of memory");
    var program: ?[]const u8 = null;
    var logs: ?[]const u8 = null;
    var log: ?[]const u8 = null;
    var i: usize = 1;
    while (i < args.len) : (i += 1) {
        const arg: []const u8 = args[i];
        if (std.mem.eql(u8, arg, "--app") and i + 1 < args.len) {
            i += 1;
            program = args[i];
        } else if (std.mem.eql(u8, arg, "--logs") and i + 1 < args.len) {
            i += 1;
            logs = args[i];
        } else if (log == null and !std.mem.startsWith(u8, arg, "-")) {
            log = arg;
        } else fail(usage, .{});
    }
    asked = if (log) |l| .{ .log = l } else if (program != null and logs != null)
        .{ .app = .{ .program = program.?, .logs = logs.? } }
    else
        fail(usage, .{});
    return .{
        .size = .{ .w = 1280, .h = 800 },
        .title = "GitDesk debug",
        .app = "gitdesk-debug",
        .org = "org.gitdesk",
    };
}

/// Starts the app `program` with `GITDESK_RECORD` set to a new file in the folder `logs`, named by
/// the time in UTC, and returns that file's path. The app makes the file as it starts.
fn startApp(process: std.process.Init, program: []const u8, logs: []const u8) []const u8 {
    const arena = process.arena.allocator();
    Io.Dir.cwd().createDirPath(process.io, logs) catch |err| fail("can't make the folder {s}: {t}\n", .{ logs, err });
    const seconds: u64 = @intCast(Io.Clock.real.now(process.io).toSeconds());
    const day = (std.time.epoch.EpochSeconds{ .secs = seconds }).getEpochDay();
    const year = day.calculateYearDay();
    const month = year.calculateMonthDay();
    const time = (std.time.epoch.EpochSeconds{ .secs = seconds }).getDaySeconds();
    const log = std.fmt.allocPrint(arena, "{s}/{d}-{d:0>2}-{d:0>2}T{d:0>2}{d:0>2}{d:0>2}Z.log", .{
        logs,
        year.year,
        month.month.numeric(),
        month.day_index + 1,
        time.getHoursIntoDay(),
        time.getMinutesIntoHour(),
        time.getSecondsIntoMinute(),
    }) catch @panic("out of memory");
    var environ = process.environ_map.clone(arena) catch @panic("out of memory");
    environ.put("GITDESK_RECORD", log) catch @panic("out of memory");
    _ = std.process.spawn(process.io, .{
        .argv = &.{program},
        .environ_map = &environ,
        .stdin = .ignore,
    }) catch |err| fail("can't start {s}: {t}\n", .{ program, err });
    std.debug.print("GitDesk records its session to {s}\n", .{log});
    return log;
}

fn fail(comptime format: []const u8, args: anytype) noreturn {
    std.debug.print(format, args);
    std.process.exit(2);
}

fn init(_: *dvui.Window) !void {
    const process = dvui.App.main_init.?;
    const path = switch (asked) {
        .log => |log| log,
        .app => |app| startApp(process, app.program, app.logs),
    };
    maker = .{ .gpa = process.gpa };
    window = .init(process.gpa, process.io, path, gitdesk_build.build, .of(&maker));
}

fn deinit(_: *dvui.Window) void {
    window.deinit();
}

fn frame() !dvui.App.Result {
    return window.frame();
}
