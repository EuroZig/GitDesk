//! gitdesk-debug: the debug window on a log of GitDesk, followed as it grows
//! (docs/adr/0314-the-debug-tools-list-the-machine-once-and-follow-the-log.md).
//!
//!     zig build debug -- <log file>
//!
//! The one file of `debug/` that names GitDesk: it instantiates the window with GitDesk's machine
//! and its build, the one that replays, and makes the app core each replay runs on from the log's
//! settings, as `tools/replay.zig` makes it. The rest of `debug/` knows `uim.Follow` and `uim.Outline` alone.

const std = @import("std");
const Allocator = std.mem.Allocator;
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

const usage = "usage: zig build debug -- <log file>\n";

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

var path: []const u8 = undefined;
var maker: Maker = undefined;
var window: Window = undefined;

/// Reads the log file's path from the arguments before a window opens.
fn start() dvui.App.StartOptions {
    const process = dvui.App.main_init.?;
    const args = process.minimal.args.toSlice(process.arena.allocator()) catch @panic("out of memory");
    if (args.len != 2 or std.mem.startsWith(u8, args[1], "-")) {
        std.debug.print(usage, .{});
        std.process.exit(2);
    }
    path = args[1];
    return .{
        .size = .{ .w = 1280, .h = 800 },
        .title = "GitDesk debug",
        .app = "gitdesk-debug",
        .org = "org.gitdesk",
    };
}

fn init(_: *dvui.Window) !void {
    const process = dvui.App.main_init.?;
    maker = .{ .gpa = process.gpa };
    window = .init(process.gpa, process.io, path, gitdesk_build.build, .of(&maker));
}

fn deinit(_: *dvui.Window) void {
    window.deinit();
}

fn frame() !dvui.App.Result {
    return window.frame();
}
