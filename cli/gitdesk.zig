//! `gitdesk`, GitDesk's command line tool
//! (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md). It reads its arguments,
//! writes what they ask as a URL only GitDesk reads, of the format `gitdesk_url` declares for it
//! and the app core, and has `/usr/bin/open` hand it to the app it belongs to, which it
//! finds from its own path with the link to it resolved: `GitDesk.app/Contents/Helpers/gitdesk`.
//! It runs no git: what a folder holds is said in GitDesk's window. It exits with what `open`
//! exits with, and prints only what goes wrong before: a command it doesn't know, a path that
//! isn't there, an app it can't find.

const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const options = @import("gitdesk_cli_options");
const request = @import("gitdesk_url");
const Show = request.Show;

const usage =
    \\usage: gitdesk [-C <path>] [<command>] [<arguments>]
    \\
    \\  gitdesk [<path>]            open the repository of the folder, or of the file, in GitDesk
    \\  gitdesk open <path>         the same, for a folder named like a command
    \\  gitdesk history [<branch>]  show its history, of the branch checked out or of <branch>
    \\  gitdesk commit <revision>   show its history with the commit selected
    \\  gitdesk blame <file>        show the file, each line beside the commit that last changed it
    \\  gitdesk clone <url>         show the Clone dialog with the URL filled in
    \\
    \\  -C <path>                   run the command in the repository of <path>
    \\  -h, --help                  print this
    \\  --version                   print the version of the GitDesk the tool belongs to
    \\
;

/// What the arguments ask.
const Asked = union(enum) {
    help,
    version,
    /// The repository of `path` in `folder`, as they were typed, or of `folder` where no path is
    /// named, and what of it is shown. `folder` is what `-C` names, or the working folder; `path`
    /// is the operand of `open`, a path alone, or the file of a blame.
    open: Open,
    clone: []const u8,

    const Open = struct {
        folder: []const u8 = ".",
        path: ?[]const u8 = null,
        show: Show = .repository,
        ref: ?[]const u8 = null,
    };
};

/// Why the arguments can't be read: what is printed before the usage.
const Refused = struct { why: []const u8 };

/// What `args`, without the program's name, ask; the words of a refusal in `refused`.
fn parse(args: []const []const u8, refused: *Refused) ?Asked {
    var rest = args;
    var at: ?[]const u8 = null;
    while (rest.len != 0 and std.mem.eql(u8, rest[0], "-C")) {
        if (rest.len < 2) return refuse(refused, "-C needs a path");
        at = rest[1];
        rest = rest[2..];
    }
    const folder = at orelse ".";
    if (rest.len == 0) return .{ .open = .{ .folder = folder } };
    const command = rest[0];
    const operands = rest[1..];
    if (std.mem.eql(u8, command, "--help") or std.mem.eql(u8, command, "-h")) return .help;
    if (std.mem.eql(u8, command, "--version")) return .version;
    if (std.mem.eql(u8, command, "open")) {
        if (operands.len > 1) return refuse(refused, "open takes one path");
        return .{ .open = .{ .folder = folder, .path = if (operands.len == 1) operands[0] else null } };
    }
    if (std.mem.eql(u8, command, "history")) {
        if (operands.len > 1) return refuse(refused, "history takes one branch");
        return .{ .open = .{
            .folder = folder,
            .show = .history,
            .ref = if (operands.len == 1) operands[0] else null,
        } };
    }
    if (std.mem.eql(u8, command, "commit")) {
        if (operands.len != 1) return refuse(refused, "commit takes one revision");
        return .{ .open = .{ .folder = folder, .show = .commit, .ref = operands[0] } };
    }
    if (std.mem.eql(u8, command, "blame")) {
        if (operands.len != 1) return refuse(refused, "blame takes one file");
        return .{ .open = .{ .folder = folder, .path = operands[0], .show = .blame } };
    }
    if (std.mem.eql(u8, command, "clone")) {
        if (operands.len != 1) return refuse(refused, "clone takes one URL");
        return .{ .clone = operands[0] };
    }
    if (std.mem.startsWith(u8, command, "-")) return refuse(refused, "unknown option");
    // A path alone: its repository.
    if (operands.len != 0 or at != null) return refuse(refused, "unknown command");
    return .{ .open = .{ .path = command } };
}

fn refuse(refused: *Refused, why: []const u8) ?Asked {
    refused.why = why;
    return null;
}

/// The URL of `asked`, with `path` absolute, its values percent-encoded: the path `pathOf` resolves.
fn urlOf(a: Allocator, asked: Asked, path: []const u8) Allocator.Error![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    switch (asked) {
        .help, .version => unreachable,
        .clone => |url| {
            try start(a, &out, .clone, .url);
            try encode(a, &out, url);
        },
        .open => |open| {
            try start(a, &out, .open, .path);
            try encode(a, &out, path);
            if (open.show != .repository) {
                try out.print(a, "&{t}={t}", .{ request.Key.show, open.show });
            }
            if (open.ref) |ref| {
                try out.print(a, "&{t}=", .{request.Key.ref});
                try encode(a, &out, ref);
            }
        },
    }
    return out.items;
}

/// The URL's scheme, `command` and its first key, `key`, up to the key's value.
fn start(a: Allocator, out: *std.ArrayList(u8), command: request.Command, key: request.Key) Allocator.Error!void {
    try out.print(a, "{s}{t}?{t}=", .{ request.scheme, command, key });
}

/// `text` percent-encoded: each byte but a letter, a digit, `-`, `.`, `_`, `~` and `/`.
fn encode(a: Allocator, out: *std.ArrayList(u8), text: []const u8) Allocator.Error!void {
    for (text) |c| switch (c) {
        'A'...'Z', 'a'...'z', '0'...'9', '-', '.', '_', '~', '/' => try out.append(a, c),
        else => try out.print(a, "%{X:0>2}", .{c}),
    };
}

/// The app the tool at `tool`, with its link resolved, belongs to: the bundle three folders above
/// it, `GitDesk.app/Contents/Helpers/gitdesk`; null where it is in none.
fn appOf(tool: []const u8) ?[]const u8 {
    const helpers = std.fs.path.dirname(tool) orelse return null;
    const contents = std.fs.path.dirname(helpers) orelse return null;
    const app = std.fs.path.dirname(contents) orelse return null;
    if (!std.mem.eql(u8, std.fs.path.basename(helpers), "Helpers")) return null;
    if (!std.mem.eql(u8, std.fs.path.basename(contents), "Contents")) return null;
    if (!std.mem.endsWith(u8, app, ".app")) return null;
    return app;
}

pub fn main(init: std.process.Init) u8 {
    return run(init) catch |e| {
        say(init.io, "gitdesk: {s}\n", .{@errorName(e)});
        return 1;
    };
}

fn run(init: std.process.Init) !u8 {
    const io = init.io;
    const a = init.arena.allocator();
    const args = try init.minimal.args.toSlice(a);
    var refused: Refused = .{ .why = "" };
    const asked = parse(if (args.len > 0) args[1..] else args, &refused) orelse {
        say(io, "gitdesk: {s}\n\n" ++ usage, .{refused.why});
        return 2;
    };
    switch (asked) {
        .help => {
            var buffer: [1024]u8 = undefined;
            var w = Io.File.stdout().writer(io, &buffer);
            try w.interface.writeAll(usage);
            try w.interface.flush();
            return 0;
        },
        .version => {
            var buffer: [256]u8 = undefined;
            var w = Io.File.stdout().writer(io, &buffer);
            try w.interface.print("gitdesk {s}\n", .{options.version});
            try w.interface.flush();
            return 0;
        },
        else => {},
    }
    const path = switch (asked) {
        .open => |open| blk: {
            var cwd_buffer: [std.fs.max_path_bytes]u8 = undefined;
            const cwd = cwd_buffer[0..try std.process.currentPath(io, &cwd_buffer)];
            const full = try pathOf(a, cwd, open);
            Io.Dir.cwd().access(io, full, .{}) catch {
                say(io, "gitdesk: {s} doesn't exist\n", .{open.path orelse open.folder});
                return 1;
            };
            break :blk full;
        },
        else => "",
    };
    var buffer: [std.fs.max_path_bytes]u8 = undefined;
    const tool = buffer[0..try std.process.executablePath(io, &buffer)];
    const app = appOf(tool) orelse {
        say(io, "gitdesk: {s} is in no GitDesk.app\n", .{tool});
        return 1;
    };
    const url = try urlOf(a, asked, path);
    var child = try std.process.spawn(io, .{
        .exe = .{ .path = Io.Dir.cwd() },
        .argv = &.{ "/usr/bin/open", "-a", app, url },
    });
    return switch (try child.wait(io)) {
        .exited => |code| code,
        else => 1,
    };
}

/// The path `open` names, absolute, without `.` and `..`: its path from its folder, and its folder
/// from the working folder `cwd`.
fn pathOf(a: Allocator, cwd: []const u8, open: Asked.Open) Allocator.Error![]const u8 {
    if (open.path) |path| return std.fs.path.resolveAlloc(a, &.{ cwd, open.folder, path });
    return std.fs.path.resolveAlloc(a, &.{ cwd, open.folder });
}

fn say(io: Io, comptime fmt: []const u8, args: anytype) void {
    var buffer: [1024]u8 = undefined;
    var w = Io.File.stderr().writer(io, &buffer);
    w.interface.print(fmt, args) catch return;
    w.interface.flush() catch return;
}

test parse {
    var refused: Refused = .{ .why = "" };
    try std.testing.expectEqualDeep(Asked{ .open = .{} }, parse(&.{}, &refused).?);
    try std.testing.expectEqualDeep(Asked{ .open = .{ .path = "src" } }, parse(&.{"src"}, &refused).?);
    try std.testing.expectEqualDeep(
        Asked{ .open = .{ .path = "history" } },
        parse(&.{ "open", "history" }, &refused).?,
    );
    try std.testing.expectEqualDeep(
        Asked{ .open = .{ .folder = "/r", .path = "src" } },
        parse(&.{ "-C", "/r", "open", "src" }, &refused).?,
    );
    try std.testing.expectEqualDeep(Asked{ .open = .{ .folder = "/r" } }, parse(&.{ "-C", "/r", "open" }, &refused).?);
    try std.testing.expectEqualDeep(
        Asked{ .open = .{ .folder = "../app", .show = .history, .ref = "feature/x" } },
        parse(&.{ "-C", "../app", "history", "feature/x" }, &refused).?,
    );
    try std.testing.expectEqualDeep(
        Asked{ .open = .{ .show = .commit, .ref = "HEAD~3" } },
        parse(&.{ "commit", "HEAD~3" }, &refused).?,
    );
    try std.testing.expectEqualDeep(Asked{ .clone = "https://example.com/a.git" }, parse(&.{
        "clone",
        "https://example.com/a.git",
    }, &refused).?);
    try std.testing.expectEqual(Asked.help, parse(&.{"--help"}, &refused).?);
    try std.testing.expectEqual(Asked.version, parse(&.{"--version"}, &refused).?);
    try std.testing.expect(parse(&.{"commit"}, &refused) == null);
    try std.testing.expectEqualStrings("commit takes one revision", refused.why);
    try std.testing.expect(parse(&.{"--frobnicate"}, &refused) == null);
    try std.testing.expect(parse(&.{"-C"}, &refused) == null);
    try std.testing.expectEqualDeep(
        Asked{ .open = .{ .folder = "../app", .path = "src/a.txt", .show = .blame } },
        parse(&.{ "-C", "../app", "blame", "src/a.txt" }, &refused).?,
    );
    try std.testing.expect(parse(&.{"blame"}, &refused) == null);
    try std.testing.expectEqualStrings("blame takes one file", refused.why);
}

test pathOf {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // What the arguments name, from the working folder `/home/ada`.
    const asked = struct {
        fn path(al: Allocator, args: []const []const u8) ![]const u8 {
            var refused: Refused = .{ .why = "" };
            return pathOf(al, "/home/ada", parse(args, &refused).?.open);
        }
    }.path;
    try std.testing.expectEqualStrings("/r/src", try asked(a, &.{ "-C", "/r", "open", "src" }));
    try std.testing.expectEqualStrings("/r", try asked(a, &.{ "-C", "/r", "open" }));
    try std.testing.expectEqualStrings("/etc", try asked(a, &.{ "-C", "/r", "open", "/etc" }));
    try std.testing.expectEqualStrings("/home/app/src", try asked(a, &.{ "-C", "../app", "open", "src" }));
    try std.testing.expectEqualStrings("/home/ada/src", try asked(a, &.{ "open", "src" }));
    try std.testing.expectEqualStrings("/home/ada", try asked(a, &.{}));
    try std.testing.expectEqualStrings("/home/app/src/a.txt", try asked(a, &.{ "-C", "../app", "blame", "src/a.txt" }));
    try std.testing.expectEqualStrings("/r", try asked(a, &.{ "-C", "/r", "history" }));
}

test urlOf {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings(
        "x-gitdesk://open?path=/Users/ada/my%20app&show=commit&ref=HEAD~3",
        try urlOf(a, .{ .open = .{ .show = .commit, .ref = "HEAD~3" } }, "/Users/ada/my app"),
    );
    try std.testing.expectEqualStrings(
        "x-gitdesk://open?path=/r&show=history&ref=a%26b%3Dc%2B",
        try urlOf(a, .{ .open = .{ .show = .history, .ref = "a&b=c+" } }, "/r"),
    );
    try std.testing.expectEqualStrings(
        "x-gitdesk://open?path=/r/src/a.txt&show=blame",
        try urlOf(a, .{ .open = .{ .folder = "/r", .path = "src/a.txt", .show = .blame } }, "/r/src/a.txt"),
    );
    try std.testing.expectEqualStrings(
        "x-gitdesk://clone?url=https%3A//example.com/a.git",
        try urlOf(a, .{ .clone = "https://example.com/a.git" }, ""),
    );
}

test appOf {
    try std.testing.expectEqualStrings(
        "/Applications/GitDesk.app",
        appOf("/Applications/GitDesk.app/Contents/Helpers/gitdesk").?,
    );
    try std.testing.expect(appOf("/usr/local/bin/gitdesk") == null);
}
