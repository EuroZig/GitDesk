//! The debug window: a log file followed as it grows, drawn with dvui
//! (docs/adr/0314-the-debug-tools-list-the-machine-once-and-follow-the-log.md, decision 3).
//!
//! A few times a second it looks at the file's size, reads what was appended, and hands the text
//! to `uim.Follow`, which replays each whole line on an app core of its own. The window's first
//! pane is the timeline of the messages above the message at hand opened (`step.zig`), the last
//! one until a row is clicked; the second is the machine's outline, marked for that message. It
//! is written against `uim.Follow` and `uim.Outline` alone: the program that instantiates it
//! names the machine and makes its app core (`main.zig`).

const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const dvui = @import("dvui");
const uim = @import("uim");
const Timeline = @import("timeline.zig").Timeline;
const Step = @import("step.zig").Step;
const Outline = @import("outline.zig").Outline;

/// How often the window looks at the file's size, in microseconds.
pub const look_every_us = 250 * std.time.us_per_ms;

/// The debug window of a log of the compiled machine `M`.
pub fn Window(comptime M: type) type {
    return struct {
        const Self = @This();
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
            w.follow.deinit();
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

        /// Appends to `text` what the file holds after it; whether there was more.
        fn readMore(w: *Self) !bool {
            const file = try Io.Dir.cwd().openFile(w.io, w.path, .{});
            defer file.close(w.io);
            const size = (try file.stat(w.io)).size;
            if (size < w.text.items.len) return error.FileShrank;
            if (size == w.text.items.len) return false;
            const start = w.text.items.len;
            const more = try w.text.addManyAsSlice(w.gpa, @intCast(size - start));
            const read = try file.readPositionalAll(w.io, more, start);
            w.text.shrinkRetainingCapacity(start + read);
            return read != 0;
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
            w.header();

            var split = dvui.paned(@src(), .{
                .direction = .horizontal,
                .collapsed_size = 0,
                .split_ratio = &w.split,
            }, .{ .expand = .both });
            defer split.deinit();
            const steps = w.follow.steps.items;
            const at: ?usize = if (w.selected) |k| k else if (steps.len == 0) null else steps.len - 1;
            if (split.showFirst()) {
                var left = dvui.paned(@src(), .{
                    .direction = .vertical,
                    .collapsed_size = 0,
                    .split_ratio = &w.split_left,
                }, .{ .expand = .both });
                defer left.deinit();
                if (left.showFirst()) w.timeline.draw(&w.follow, &w.selected);
                if (left.showSecond()) {
                    if (at) |k|
                        Step(M).draw(&w.follow, k, w.read_at.items)
                    else
                        dvui.labelNoFmt(@src(), "No message yet", .{}, .{ .gravity_x = 0.5, .gravity_y = 0.5 });
                }
            }
            if (split.showSecond()) {
                var right = dvui.box(@src(), .{}, .{ .expand = .both });
                defer right.deinit();
                w.outline.draw(w.gpa, if (at) |k| &steps[k] else null);
            }
            return .ok;
        }

        /// The file, the build that recorded it, how many messages were replayed, and where the
        /// following stopped, if it did.
        fn header(w: *Self) void {
            var head = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .horizontal, .padding = .all(4) });
            defer head.deinit();
            dvui.labelNoFmt(@src(), std.fs.path.basename(w.path), .{}, .{ .font = .theme(.heading), .gravity_y = 0.5 });
            const f = &w.follow;
            if (f.reader) |r| dvui.label(@src(), "recorded on {s}", .{r.build orelse "a build it doesn't name"}, .{
                .gravity_y = 0.5,
            });
            dvui.label(@src(), "{d} messages, {d} effects", .{ f.steps.items.len, f.effects.items.len }, .{
                .gravity_y = 0.5,
            });
            if (w.selected) |k| {
                if (dvui.button(@src(), "Follow the last", .{}, .{ .gravity_y = 0.5 })) w.selected = null;
                dvui.label(@src(), "message {d} opened", .{k}, .{ .gravity_y = 0.5 });
            }
            const err: dvui.Options = .{ .style = .err, .gravity_y = 0.5, .gravity_x = 1 };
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
            } else if (f.differed) |d|
                dvui.label(@src(), "message {d} differs in {t}: the replay stopped", .{ d.index, d.part }, err)
            else if (!w.found)
                dvui.labelNoFmt(@src(), "waiting for the file", .{}, .{ .gravity_y = 0.5, .gravity_x = 1 })
            else
                dvui.labelNoFmt(@src(), "following", .{}, .{ .gravity_y = 0.5, .gravity_x = 1 });
        }
    };
}
