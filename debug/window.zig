//! The debug window: a log file followed as it grows, drawn with dvui
//! (docs/adr/0314-the-debug-tools-list-the-machine-once-and-follow-the-log.md, decision 3).
//!
//! A few times a second it looks at the file's size, reads what was appended, and hands the text
//! to `uim.Follow`, which replays each whole line on an app core of its own. The window's first
//! pane is the timeline of the messages above the message at hand opened (`step.zig`), the last
//! one until a row is clicked; the second is the machine's outline, marked for that message. A
//! message or a node clicked in one pane is opened in its own. The header names the build that
//! recorded the log beside the one that replays it, and a message whose check differs, which a
//! click opens. It is written against `uim.Follow` and `uim.Outline` alone: the program that
//! instantiates it names the machine, its build and makes its app core (`main.zig`).

const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const dvui = @import("dvui");
const uim = @import("uim");
const Timeline = @import("timeline.zig").Timeline;
const Step = @import("step.zig").Step;
const Open = @import("step.zig").Open;
const Outline = @import("outline.zig").Outline;

/// How often the window looks at the file's size, in microseconds.
pub const look_every_us = 250 * std.time.us_per_ms;

/// The debug window of a log of the compiled machine `M`, replayed on the build `Build` names:
/// its name, `build`, null where it names none, and `Builds.of`, which says how the build a log
/// was recorded on stands to it.
pub fn Window(comptime M: type, comptime Build: type) type {
    return struct {
        const Self = @This();
        const Pane = Step(M, Build);
        pub const Follow = uim.Follow(M);

        gpa: Allocator,
        io: Io,
        /// The log file followed.
        path: []const u8,
        /// What was read of it: the text `follow` replays.
        text: std.ArrayList(u8) = .empty,
        /// When each step's line was read, in nanoseconds, by its place.
        read_at: std.ArrayList(i128) = .empty,
        follow: Follow,
        /// Why the file is not followed further, once it isn't.
        stopped: ?Stopped = null,
        /// Whether the file was there at the last look.
        found: bool = false,
        /// The message opened; null for the last.
        selected: ?usize = null,
        /// The message opened as it was, replayed again; null while the last is opened.
        past: ?Pane.Past = null,
        split: f32 = 0.6,
        split_left: f32 = 0.45,
        timeline: Timeline(M) = .{},
        outline: Outline(M) = .{},

        /// Why the window reads no more of its file.
        pub const Stopped = union(enum) {
            other_machine,
            unread: uim.message_log.ReadError,
            cant_read: anyerror,
        };

        /// The window on the log file `path`, which replays it on the runtimes `maker` makes. It
        /// keeps a pointer to itself in its follow from the first look: it stays where it is.
        pub fn init(gpa: Allocator, io: Io, path: []const u8, maker: Follow.Maker) Self {
            return .{ .gpa = gpa, .io = io, .path = path, .follow = .init(gpa, maker) };
        }

        pub fn deinit(w: *Self) void {
            if (w.past) |*past| past.deinit();
            w.follow.deinit();
            w.timeline.deinit(w.gpa);
            w.outline.deinit(w.gpa);
            w.text.deinit(w.gpa);
            w.read_at.deinit(w.gpa);
        }

        /// Reads what was appended to the file since the last look and replays its whole lines.
        pub fn look(w: *Self, now: i128) void {
            if (w.stopped != null) return;
            const grew = w.readMore() catch |err| switch (err) {
                error.FileNotFound => {
                    w.found = false;
                    return;
                },
                else => {
                    w.stopped = .{ .cant_read = err };
                    return;
                },
            };
            w.found = true;
            if (!grew) return;
            w.follow.more(w.text.items) catch |err| switch (err) {
                error.OtherMachine => w.stopped = .other_machine,
                else => |e| w.stopped = .{ .unread = e },
            };
            while (w.read_at.items.len < w.follow.steps.items.len) w.read_at.append(w.gpa, now) catch
                @panic("out of memory");
        }

        /// Appends to `text` what the file holds after it; whether there was more. The read goes
        /// into a buffer of its own, and `text` grows only by what was read, so it moves only
        /// where there was more: `follow` holds its old slice until it is handed the new one.
        fn readMore(w: *Self) !bool {
            const file = try Io.Dir.cwd().openFile(w.io, w.path, .{});
            defer file.close(w.io);
            const size = (try file.stat(w.io)).size;
            if (size < w.text.items.len) return error.FileShrank;
            if (size == w.text.items.len) return false;
            const start = w.text.items.len;
            const more = try w.gpa.alloc(u8, @intCast(size - start));
            defer w.gpa.free(more);
            const read = try file.readPositionalAll(w.io, more, start);
            if (read == 0) return false;
            try w.text.appendSlice(w.gpa, more[0..read]);
            return true;
        }

        /// Draws a frame, and looks at the file when its timer is done.
        pub fn frame(w: *Self) !dvui.App.Result {
            var outer = dvui.box(@src(), .{}, .{ .expand = .both, .background = true, .style = .window });
            defer outer.deinit();
            const timer = outer.data().id;
            if (dvui.timerDoneOrNone(timer)) {
                w.look(dvui.frameTimeNS());
                dvui.timer(timer, look_every_us);
            }
            if (w.header()) |k| w.open(.{ .message = k });
            w.keepPast();

            var split = dvui.paned(@src(), .{
                .direction = .horizontal,
                .collapsed_size = 0,
                .split_ratio = &w.split,
            }, .{ .expand = .both });
            defer split.deinit();
            const steps = w.follow.steps.items;
            const at: ?usize = if (w.selected) |k| k else if (steps.len == 0) null else steps.len - 1;
            var opens: ?Open = null;
            if (split.showFirst()) {
                var left = dvui.paned(@src(), .{
                    .direction = .vertical,
                    .collapsed_size = 0,
                    .split_ratio = &w.split_left,
                }, .{ .expand = .both });
                defer left.deinit();
                if (left.showFirst()) w.timeline.draw(w.gpa, &w.follow, &w.selected);
                if (left.showSecond()) {
                    if (at) |k| {
                        const past = if (w.past) |*p| p else null;
                        opens = Pane.draw(&w.follow, k, past, w.read_at.items);
                    } else dvui.labelNoFmt(@src(), "No message yet", .{}, .{ .gravity_x = 0.5, .gravity_y = 0.5 });
                }
            }
            if (split.showSecond()) {
                var right = dvui.box(@src(), .{}, .{ .expand = .both });
                defer right.deinit();
                if (w.outline.draw(w.gpa, &w.follow, if (at) |k| &steps[k] else null)) |k| opens = .{ .message = k };
            }
            if (opens) |o| w.open(o);
            return .ok;
        }

        /// Opens a message, scrolling the timeline to it, or a node of the outline.
        fn open(w: *Self, o: Open) void {
            switch (o) {
                .message => |k| {
                    w.selected = k;
                    w.timeline.reveal(k);
                },
                .node => |n| w.outline.open(n),
            }
            dvui.refresh(null, @src(), null);
        }

        /// Replays the log again to the message opened, once each time another is.
        fn keepPast(w: *Self) void {
            if (w.past) |*past| {
                if (w.selected == past.k) return;
                past.deinit();
                w.past = null;
            }
            const k = w.selected orelse return;
            w.past = .of(w.gpa, &w.follow, k);
        }

        /// The file, the build that recorded it, how many messages were replayed, and where the
        /// following stopped, if it did. Returns the message that differs where it was clicked.
        fn header(w: *Self) ?usize {
            var head = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .horizontal, .padding = .all(4) });
            defer head.deinit();
            dvui.labelNoFmt(@src(), std.fs.path.basename(w.path), .{}, .{ .font = .theme(.heading), .gravity_y = 0.5 });
            const f = &w.follow;
            if (f.reader) |r| dvui.label(@src(), "recorded on {s}, replayed on {s}", .{
                r.build orelse "a build it doesn't name",
                Build.build orelse "one that names none",
            }, .{ .gravity_y = 0.5 });
            dvui.label(@src(), "{d} messages, {d} effects", .{ f.steps.items.len, f.effects.items.len }, .{
                .gravity_y = 0.5,
            });
            if (w.selected) |k| {
                if (dvui.button(@src(), "Follow the last", .{}, .{ .gravity_y = 0.5 })) w.selected = null;
                dvui.label(@src(), "message {d} opened", .{k}, .{ .gravity_y = 0.5 });
            }
            const err: dvui.Options = .{ .style = .err, .gravity_y = 0.5, .gravity_x = 1 };
            if (w.stopped == null) if (f.differed) |d| {
                const text = std.fmt.allocPrint(dvui.currentWindow().arena(), "message {d} differs in {t}: the " ++
                    "replay stopped", .{ d.index, d.part }) catch "";
                return if (dvui.button(@src(), text, .{}, err)) d.index else null;
            };
            if (w.stopped) |stopped| switch (stopped) {
                .other_machine => dvui.label(@src(), "a log of another machine: {x:0>16}, this one {x:0>16}", .{
                    f.reader.?.machine,
                    M.digest,
                }, err),
                .unread => |e| dvui.label(@src(), "line {d} holds no message of the machine: {t}", .{
                    f.unread orelse f.steps.items.len,
                    e,
                }, err),
                .cant_read => |e| dvui.label(@src(), "can't read the file: {t}", .{e}, err),
            } else if (!w.found)
                dvui.labelNoFmt(@src(), "waiting for the file", .{}, .{ .gravity_y = 0.5, .gravity_x = 1 })
            else
                dvui.labelNoFmt(@src(), "following", .{}, .{ .gravity_y = 0.5, .gravity_x = 1 });
            return null;
        }
    };
}
