//! The timeline of the debug window: a row for each message of the log, as `uim.Follow` keeps its
//! step, with its place, its kind, its window, what it names (an action sent, the fields of an
//! edit, the effect a result reports on, the notification a source posts) and the event it led
//! to. The rows are filtered by window, the app's alone or each, and by kind of message, of the
//! windows and the kinds the log holds. A row is drawn only while it is in view, and the list
//! stays at its last row while it is scrolled to it, so that a row the log grows by comes into
//! view.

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
    /// The row to scroll into view at the next draw, if one is.
    reveal: ?usize = null,

    /// Draws the rows of `count` that are in view, each a horizontal box with the options
    /// `ctx.rowOptions(i)` gives, holding what `ctx.drawRow(i)` draws, and returns the row
    /// clicked, if one was.
    pub fn draw(rows: *Rows, src: std.builtin.SourceLocation, count: usize, ctx: anytype) ?usize {
        rows.scroll.virtual_size.h = rows.height * @as(f32, @floatFromInt(count));
        if (rows.reveal) |i| {
            const y = @as(f32, @floatFromInt(i)) * rows.height;
            const view = rows.scroll.viewport;
            if (y < view.y or y + rows.height > view.y + view.h) {
                rows.scroll.scrollToOffset(.vertical, @max(0, y - view.h / 2));
                rows.at_end = false;
            }
            rows.reveal = null;
        } else if (rows.at_end) rows.scroll.scrollToOffset(.vertical, rows.scroll.scrollMax(.vertical));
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
        /// A kind of message.
        pub const Kind = std.meta.Tag(Follow.Rt.Input);

        /// Which messages the rows show, by what they are of.
        pub const Of = union(enum) {
            /// Every message.
            each,
            /// The messages of no window.
            app,
            /// The messages of the window, by its id.
            window: u64,

            fn holds(of: Of, step: *const Follow.Step) bool {
                return switch (of) {
                    .each => true,
                    .app => step.window == null,
                    .window => |id| step.window == id,
                };
            }
        };

        rows: Rows = .{ .at_end = true },
        of: Of = .each,
        /// The kinds of message the rows leave out.
        hidden: std.EnumSet(Kind) = .empty,
        /// The windows the log's messages are of, in the order they first appear.
        windows: std.ArrayList(u64) = .empty,
        /// The kinds of message the log holds.
        kinds: std.EnumSet(Kind) = .empty,
        /// How many steps `windows` and `kinds` have looked at.
        seen: usize = 0,
        /// The steps the rows show, by their place, in their order.
        shown: std.ArrayList(usize) = .empty,
        /// How many steps `shown` has looked at.
        filtered: usize = 0,

        pub fn deinit(t: *Self, gpa: Allocator) void {
            t.windows.deinit(gpa);
            t.shown.deinit(gpa);
        }

        /// Scrolls the row of the step `k` into view at the next draw, if a row shows it.
        pub fn reveal(t: *Self, k: usize) void {
            const i = std.sort.binarySearch(usize, t.shown.items, k, order) orelse return;
            t.rows.reveal = i;
        }

        fn order(k: usize, item: usize) std.math.Order {
            return std.math.order(k, item);
        }

        /// Draws the filters and the rows of `follow`'s steps, the one `selected.*` names marked,
        /// and sets `selected` to a row clicked.
        pub fn draw(t: *Self, gpa: Allocator, follow: *const Follow, selected: *?usize) void {
            const steps = follow.steps.items;
            for (steps[t.seen..]) |*step| {
                t.kinds.insert(step.kind);
                const id = step.window orelse continue;
                if (std.mem.indexOfScalar(u64, t.windows.items, id) == null)
                    t.windows.append(gpa, id) catch @panic("out of memory");
            }
            t.seen = steps.len;
            if (t.filters()) {
                t.shown.clearRetainingCapacity();
                t.filtered = 0;
            }
            for (steps[t.filtered..], t.filtered..) |*step, k| if (t.of.holds(step) and !t.hidden.contains(step.kind))
                t.shown.append(gpa, k) catch @panic("out of memory");
            t.filtered = steps.len;

            var ctx: Context = .{
                .follow = follow,
                .shown = t.shown.items,
                .selected = selected.*,
                .a = dvui.currentWindow().arena(),
            };
            if (t.rows.draw(@src(), t.shown.items.len, &ctx)) |i| selected.* = t.shown.items[i];
        }

        /// Draws the filters, and returns whether one changed.
        fn filters(t: *Self) bool {
            var changed = false;
            var bar = dvui.flexbox(@src(), .{ .justify_content = .start }, .{ .expand = .horizontal });
            defer bar.deinit();
            const a = dvui.currentWindow().arena();
            const entries = a.alloc([]const u8, t.windows.items.len + 2) catch @panic("out of memory");
            entries[0] = "Each window and the app";
            entries[1] = "The app alone";
            var choice: usize = 0;
            for (t.windows.items, entries[2..], 2..) |id, *entry, i| {
                entry.* = std.fmt.allocPrint(a, "Window {d}", .{id}) catch @panic("out of memory");
                if (t.of == .window and t.of.window == id) choice = i;
            }
            if (t.of == .app) choice = 1;
            if (dvui.dropdown(@src(), entries, .{ .choice = &choice }, .{}, .{ .gravity_y = 0.5 })) {
                t.of = switch (choice) {
                    0 => .each,
                    1 => .app,
                    else => .{ .window = t.windows.items[choice - 2] },
                };
                changed = true;
            }
            var it = t.kinds.iterator();
            while (it.next()) |kind| {
                var on = !t.hidden.contains(kind);
                const id_extra: usize = @backingInt(kind);
                if (dvui.checkbox(@src(), &on, @tagName(kind), .{ .id_extra = id_extra, .gravity_y = 0.5 })) {
                    t.hidden.setPresent(kind, !on);
                    changed = true;
                }
            }
            return changed;
        }

        const Context = struct {
            follow: *const Follow,
            shown: []const usize,
            selected: ?usize,
            a: Allocator,

            pub fn rowOptions(c: *Context, i: usize) dvui.Options {
                const k = c.shown[i];
                const step = &c.follow.steps.items[k];
                return .{
                    .background = true,
                    .style = if (c.selected == k)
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
                const step = &c.follow.steps.items[c.shown[i]];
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
