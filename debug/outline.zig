//! The outline of the machine in the debug window's second pane: each kind of window, view,
//! route, operation, effect, task and source of `uim.Outline`, under a heading of its kind, with
//! how many edges lead to it and leave it. The views a window shows after the message at hand are
//! marked, and so is each node a way of that message went through. A box shows the marked nodes
//! alone.

const std = @import("std");
const dvui = @import("dvui");
const uim = @import("uim");
const Rows = @import("timeline.zig").Rows;

/// The outline pane of the compiled machine `M`.
pub fn Outline(comptime M: type) type {
    return struct {
        const Self = @This();
        const Follow = uim.Follow(M);
        const O = uim.Outline(M);
        const Kind = uim.outline.Kind;
        const kinds = std.enums.values(Kind);

        /// A row of the outline: the heading of a kind, or a node by its place in `O.nodes`.
        const Row = union(enum) { heading: Kind, node: usize };

        /// Every row: each kind's heading followed by its nodes.
        const every: [kinds.len + O.nodes.len]Row = blk: {
            @setEvalBranchQuota(10 * O.nodes.len + 1000);
            var out: [kinds.len + O.nodes.len]Row = undefined;
            var at = 0;
            for (kinds) |kind| {
                out[at] = .{ .heading = kind };
                at += 1;
                for (O.nodes, 0..) |node, n| if (node.kind == kind) {
                    out[at] = .{ .node = n };
                    at += 1;
                };
            }
            break :blk out;
        };

        /// How a node is marked for the message at hand.
        const Mark = enum { none, taken, shown };

        rows: Rows = .{ .at_end = false },
        marks: [O.nodes.len]Mark = @splat(.none),
        /// The rows shown: every row, or the marked nodes alone.
        list: std.ArrayList(Row) = .empty,
        marked_only: bool = false,

        pub fn deinit(o: *Self, gpa: std.mem.Allocator) void {
            o.list.deinit(gpa);
        }

        /// Draws the outline with the marks of `step`, none for a log without one.
        pub fn draw(o: *Self, gpa: std.mem.Allocator, step: ?*const Follow.Step) void {
            o.mark(step);
            var shown: usize = 0;
            for (o.marks) |m| shown += @intFromBool(m == .shown);
            {
                var head = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .horizontal });
                defer head.deinit();
                dvui.label(@src(), "Outline: {d} nodes, {d} edges; views shown: {d}", .{
                    O.nodes.len,
                    O.edges.len,
                    shown,
                }, .{ .font = .theme(.heading), .gravity_y = 0.5 });
                _ = dvui.checkbox(@src(), &o.marked_only, "Marked alone", .{ .gravity_x = 1, .gravity_y = 0.5 });
            }
            {
                var legend = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .horizontal });
                defer legend.deinit();
                dvui.labelNoFmt(@src(), "shown in a window", .{}, .{ .style = .highlight, .background = true });
                dvui.labelNoFmt(@src(), "on a way of the message", .{}, .{ .style = .control, .background = true });
            }
            o.list.clearRetainingCapacity();
            for (every) |row| switch (row) {
                .heading => o.list.append(gpa, row) catch @panic("out of memory"),
                .node => |n| if (!o.marked_only or o.marks[n] != .none)
                    o.list.append(gpa, row) catch @panic("out of memory"),
            };
            _ = o.rows.draw(@src(), o.list.items.len, o);
        }

        fn mark(o: *Self, step: ?*const Follow.Step) void {
            o.marks = @splat(.none);
            const s = step orelse return;
            for (s.ways) |way| if (way.node) |n| {
                o.marks[n] = .taken;
            };
            for (s.windows) |window| for (window.stack) |view| {
                o.marks[O.nodeOf(.view, @backingInt(view.view))] = .shown;
            };
        }

        pub fn rowOptions(o: *Self, i: usize) dvui.Options {
            return switch (o.list.items[i]) {
                .heading => .{ .background = true, .style = .window },
                .node => |n| switch (o.marks[n]) {
                    .none => .{ .background = true, .style = .content },
                    .taken => .{ .background = true, .style = .control },
                    .shown => .{ .background = true, .style = .highlight },
                },
            };
        }

        pub fn drawRow(o: *Self, i: usize) void {
            switch (o.list.items[i]) {
                .heading => |kind| dvui.label(@src(), "{t}s", .{kind}, .{ .font = .theme(.heading) }),
                .node => |n| {
                    const node = O.nodes[n];
                    dvui.labelNoFmt(@src(), node.name, .{}, .{ .expand = .horizontal, .gravity_y = 0.5 });
                    dvui.label(@src(), "{d} in, {d} out", .{ node.into.len, node.out.len }, .{
                        .gravity_y = 0.5,
                        .font = .theme(.mono),
                    });
                },
            }
        }
    };
}
