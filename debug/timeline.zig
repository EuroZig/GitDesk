//! The timeline of the debug window: a row for each message of the log, as `uim.Follow` keeps its
//! step, with its place, its kind, its window, what it names (an action sent, the fields of an
//! edit, the effect a result reports on, the notification a source posts) and the event it led
//! to. A row is drawn only while it is in view, and the list stays at its last row while it is
//! scrolled to it, so that a row the log grows by comes into view.

const std = @import("std");
const Allocator = std.mem.Allocator;
const dvui = @import("dvui");
const uim = @import("uim");

/// A list of rows of one height in a scroll area, which draws only the rows in view, as dvui's
/// spike measured it: the height is that of the row drawn last.
pub const Rows = struct {
    scroll: dvui.ScrollInfo = .{ .vertical = .given },
    height: f32 = 20,
    /// Whether the list stays at its last row as rows are added: true while it is scrolled to it.
    at_end: bool,

    /// Draws the rows of `count` that are in view, each a horizontal box with the options
    /// `ctx.rowOptions(i)` gives, holding what `ctx.drawRow(i)` draws, and returns the row
    /// clicked, if one was.
    pub fn draw(rows: *Rows, src: std.builtin.SourceLocation, count: usize, ctx: anytype) ?usize {
        rows.scroll.virtual_size.h = rows.height * @as(f32, @floatFromInt(count));
        if (rows.at_end) rows.scroll.scrollToOffset(.vertical, rows.scroll.scrollMax(.vertical));
        var scroll = dvui.scrollArea(src, .{ .scroll_info = &rows.scroll }, .{ .expand = .both });
        defer scroll.deinit();
        const view = scroll.si.viewport;
        const first: usize = @intFromFloat(@max(0, @floor(view.y / rows.height)));
        const last = @min(count, @as(usize, @intFromFloat(@max(0, @ceil((view.y + view.h) / rows.height)))) + 1);
        var clicked: ?usize = null;
        for (@min(first, last)..last) |i| {
            const y = @as(f32, @floatFromInt(i)) * rows.height;
            var options = ctx.rowOptions(i);
            options.id_extra = i;
            options.expand = .horizontal;
            options.rect = .{ .x = 0, .y = y, .w = 0, .h = rows.height };
            var row = dvui.box(@src(), .{ .dir = .horizontal }, options);
            if (dvui.clicked(row.data(), .{})) clicked = i;
            ctx.drawRow(i);
            const id = row.data().id;
            row.deinit();
            if (dvui.minSizeGet(id)) |size| rows.height = size.h;
        }
        rows.at_end = rows.scroll.offsetFromMax(.vertical) <= 1;
        return clicked;
    }
};

/// The timeline of a log of the compiled machine `M`.
pub fn Timeline(comptime M: type) type {
    return struct {
        const Self = @This();
        const Follow = uim.Follow(M);

        rows: Rows = .{ .at_end = true },

        /// Draws the rows of `follow`'s steps, the one `selected.*` names marked, and sets
        /// `selected` to a row clicked.
        pub fn draw(t: *Self, follow: *const Follow, selected: *?usize) void {
            var ctx: Context = .{ .follow = follow, .selected = selected.*, .a = dvui.currentWindow().arena() };
            if (t.rows.draw(@src(), follow.steps.items.len, &ctx)) |i| selected.* = i;
        }

        const Context = struct {
            follow: *const Follow,
            selected: ?usize,
            a: Allocator,

            pub fn rowOptions(c: *Context, i: usize) dvui.Options {
                const step = &c.follow.steps.items[i];
                return .{
                    .background = true,
                    .style = if (c.selected == i)
                        .highlight
                    else if (step.differs != null)
                        .err
                    else if (i % 2 == 1)
                        .content
                    else
                        .window,
                };
            }

            pub fn drawRow(c: *Context, i: usize) void {
                const step = &c.follow.steps.items[i];
                const mono: dvui.Options = .{ .font = .theme(.mono), .gravity_y = 0.5 };
                dvui.label(@src(), "{d:>5}", .{step.index}, mono);
                dvui.label(@src(), "{t}", .{step.kind}, .{ .gravity_y = 0.5, .min_size_content = .{ .w = 70 } });
                if (step.window) |w|
                    dvui.label(@src(), "window {d}", .{w}, .{ .gravity_y = 0.5, .min_size_content = .{ .w = 70 } })
                else
                    dvui.label(@src(), "app", .{}, .{ .gravity_y = 0.5, .min_size_content = .{ .w = 70 } });
                dvui.labelNoFmt(@src(), what(c.a, c.follow, step), .{}, .{ .gravity_y = 0.5, .expand = .horizontal });
                if (step.differs) |part|
                    dvui.label(@src(), "differs in {t}", .{part}, .{ .gravity_y = 0.5 })
                else if (step.rejected) |reason|
                    dvui.label(@src(), "rejected: {t}", .{reason}, .{ .gravity_y = 0.5 })
                else
                    dvui.label(@src(), "{t}", .{step.event}, .{ .gravity_y = 0.5 });
            }
        };

        /// What a message names, in a few words: the action sent, the fields edited, the effect
        /// a result or a progress report is of, the notification a source posts, the task
        /// started.
        pub fn what(a: Allocator, follow: *const Follow, step: *const Follow.Step) []const u8 {
            const message = std.json.parseFromSliceLeaky(std.json.Value, a, step.message, .{}) catch return "";
            const data = valueOf(message) orelse return "";
            return switch (step.kind) {
                .send => stringAt(data, "action") orelse "",
                .edit => if (at(data, "fields")) |fields| keyOf(fields) orelse "" else "",
                .resolve, .progress => {
                    const e = follow.effects.items[step.reports orelse return ""];
                    const outcome = if (step.kind == .progress) "progress" else if (e.ended) |ended|
                        if (ended.failure) |err| @tagName(err) else "result"
                    else
                        "result";
                    return std.fmt.allocPrint(a, "{t}: {s}", .{ e.effect, outcome }) catch "";
                },
                .post, .notify => keyOf(at(data, "notification") orelse data) orelse "",
                .post_task, .start_task => stringAt(data, "task") orelse "",
                .refuse => stringAt(data, "reason") orelse "",
                else => "",
            };
        }
    };
}

/// The value of the one member of an object, as a union is written.
pub fn valueOf(v: std.json.Value) ?std.json.Value {
    const object = switch (v) {
        .object => |o| o,
        else => return null,
    };
    if (object.count() != 1) return null;
    return object.values()[0];
}

/// The name of the first member of an object: the case of a union.
pub fn keyOf(v: std.json.Value) ?[]const u8 {
    return switch (v) {
        .object => |o| if (o.count() == 0) null else o.keys()[0],
        else => null,
    };
}

fn at(v: std.json.Value, name: []const u8) ?std.json.Value {
    return switch (v) {
        .object => |o| o.get(name),
        else => null,
    };
}

fn stringAt(v: std.json.Value, name: []const u8) ?[]const u8 {
    return switch (at(v, name) orelse return null) {
        .string => |s| s,
        else => null,
    };
}
