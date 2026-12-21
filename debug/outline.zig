//! The outline of the machine in the debug window's second pane: each kind of window, view,
//! route, operation, effect, task and source of `uim.Outline`, under a heading of its kind, with
//! how many edges lead to it and leave it. The views a window shows after the message at hand are
//! marked, and so is each node a way of that message went through. A box shows the marked nodes
//! alone.
//!
//! A node clicked is opened below the list: its edges out and in, each with where it stands,
//! where it leads and what guards it, and the messages that took it, as the ways of each step
//! name their edge: a case of a route, its `otherwise`, an error route. A message clicked there
//! is opened.

const std = @import("std");
const Allocator = std.mem.Allocator;
const dvui = @import("dvui");
const uim = @import("uim");
const must = uim.must;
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

        /// How many messages an edge lists, the rest counted.
        const listed_at_most = 100;

        /// How a node is marked for the message at hand.
        const Mark = enum { none, taken, shown };

        rows: Rows = .{ .at_end = false },
        marks: [O.nodes.len]Mark = @splat(.none),
        /// The rows shown: every row, or the marked nodes alone.
        list: std.ArrayList(Row) = .empty,
        marked_only: bool = false,
        /// The node opened, by its place in `O.nodes`.
        opened: ?usize = null,
        /// Whether the next draw scrolls the row of the node opened into view.
        reveal: bool = false,
        split: f32 = 0.55,
        /// The messages that took each edge, by their place, in their order.
        taken: [O.edges.len]std.ArrayList(usize) = @splat(.empty),
        /// How many steps `taken` has looked at.
        seen: usize = 0,

        pub fn deinit(o: *Self, gpa: Allocator) void {
            o.list.deinit(gpa);
            for (&o.taken) |*t| t.deinit(gpa);
        }

        /// Opens the node `n`, and scrolls its row into view at the next draw where one shows it.
        pub fn open(o: *Self, n: usize) void {
            o.opened = n;
            o.reveal = true;
        }

        /// Draws the outline with the marks of `step`, none for a log without one, and the node
        /// opened. Returns the message clicked, if one was.
        pub fn draw(o: *Self, gpa: Allocator, follow: *const Follow, step: ?*const Follow.Step) ?usize {
            for (follow.steps.items[o.seen..], o.seen..) |*s, k| for (s.ways) |way| if (way.edge) |e| {
                const list = &o.taken[e];
                if (list.items.len == 0 or list.items[list.items.len - 1] != k)
                    must(list.append(gpa, k));
            };
            o.seen = follow.steps.items.len;
            o.mark(step);

            var split = dvui.paned(@src(), .{
                .direction = .vertical,
                .collapsed_size = 0,
                .split_ratio = &o.split,
            }, .{ .expand = .both });
            defer split.deinit();
            if (split.showFirst()) o.drawList(gpa);
            var clicked: ?usize = null;
            if (split.showSecond()) clicked = o.drawOpened(step);
            return clicked;
        }

        fn drawList(o: *Self, gpa: Allocator) void {
            var box = dvui.box(@src(), .{}, .{ .expand = .both });
            defer box.deinit();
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
                dvui.labelNoFmt(@src(), "click a node for its edges", .{}, .{});
            }
            o.list.clearRetainingCapacity();
            for (every) |row| switch (row) {
                .heading => must(o.list.append(gpa, row)),
                .node => |n| if (!o.marked_only or o.marks[n] != .none) must(o.list.append(gpa, row)),
            };
            if (o.reveal) for (o.list.items, 0..) |row, i| if (row == .node and row.node == o.opened) {
                o.rows.reveal = i;
            };
            o.reveal = false;
            if (o.rows.draw(@src(), o.list.items.len, o)) |i| switch (o.list.items[i]) {
                .heading => {},
                .node => |n| o.opened = n,
            };
        }

        /// The node opened: its edges out and in, each with the messages that took it. Returns the
        /// message clicked, if one was.
        fn drawOpened(o: *Self, step: ?*const Follow.Step) ?usize {
            var scroll = dvui.scrollArea(@src(), .{}, .{ .expand = .both, .style = .content, .background = true });
            defer scroll.deinit();
            const n = o.opened orelse {
                dvui.labelNoFmt(@src(), "No node opened", .{}, .{ .gravity_x = 0.5, .gravity_y = 0.5 });
                return null;
            };
            const node = O.nodes[n];
            dvui.label(@src(), "{t} {s}", .{ node.kind, node.name }, .{ .font = .theme(.heading) });
            var clicked: ?usize = null;
            const sides = [_]struct { name: []const u8, edges: []const uim.machine.Index, into: bool }{
                .{ .name = "Edges out", .edges = node.out, .into = false },
                .{ .name = "Edges in", .edges = node.into, .into = true },
            };
            for (sides, 0..) |side, s| {
                dvui.label(@src(), "{s}: {d}", .{ side.name, side.edges.len }, .{
                    .id_extra = s,
                    .font = .theme(.heading),
                });
                for (side.edges) |e| {
                    var box = dvui.box(@src(), .{}, .{
                        .id_extra = s * O.edges.len + e,
                        .expand = .horizontal,
                        .padding = .{ .y = 2, .h = 2 },
                    });
                    defer box.deinit();
                    if (o.edge(e, side.into, step)) |k| clicked = k;
                }
            }
            return clicked;
        }

        /// The edge `e`, from where it stands where it leads into a node and to where it leads
        /// out of one, and the messages that took it; the one of `step` marked. Returns the
        /// message clicked, if one was.
        fn edge(o: *Self, e: usize, into: bool, step: ?*const Follow.Step) ?usize {
            const a = dvui.currentWindow().arena();
            const ed = O.edges[e];
            const taken = o.taken[e].items;
            const by_step = if (step) |s| for (s.ways) |way| {
                if (way.edge != null and way.edge.? == e) break true;
            } else false else false;
            dvui.label(@src(), "{s}{s} leads to {s}{s}", .{
                if (into) from(a, ed) else "",
                place(a, ed),
                to(a, ed),
                guard(a, ed.guard),
            }, .{ .font = .theme(.mono), .style = if (by_step) .highlight else null, .background = by_step });
            if (taken.len == 0) return null;
            var bar = dvui.flexbox(@src(), .{ .justify_content = .start }, .{ .expand = .horizontal });
            defer bar.deinit();
            dvui.label(@src(), "taken by {d} message{s}:", .{ taken.len, if (taken.len == 1) "" else "s" }, .{
                .gravity_y = 0.5,
            });
            var clicked: ?usize = null;
            for (taken[0..@min(taken.len, listed_at_most)], 0..) |k, i| {
                const name = std.fmt.allocPrint(a, "{d}", .{k}) catch "";
                const at_hand = if (step) |s| s.index == k else false;
                if (dvui.button(@src(), name, .{}, .{
                    .id_extra = i,
                    .style = if (at_hand) .highlight else .control,
                    .padding = .{ .x = 4, .w = 4, .y = 1, .h = 1 },
                })) clicked = k;
            }
            if (taken.len > listed_at_most)
                dvui.label(@src(), "and {d} more", .{taken.len - listed_at_most}, .{ .gravity_y = 0.5 });
            return clicked;
        }

        /// The node an edge stands in, for an edge listed among those into a node.
        fn from(a: Allocator, ed: O.Edge) []const u8 {
            const f = ed.from orelse return "";
            const node = O.nodes[f];
            return std.fmt.allocPrint(a, "{t} {s}, ", .{ node.kind, node.name }) catch "";
        }

        /// Where an edge stands.
        fn place(a: Allocator, ed: O.Edge) []const u8 {
            return switch (ed.place) {
                .start => "the start",
                .window_start => "its start",
                .action => |p| std.fmt.allocPrint(a, "action {t}{s}", .{
                    ed.action.?,
                    if (p.then) ", then" else "",
                }) catch "",
                .requires => "requires",
                .route => |r| if (r.case) |c| std.fmt.allocPrint(a, "case {d}", .{c}) catch "" else "otherwise",
                .then => "then",
                .operation_error, .kind_error => |p| std.fmt.allocPrint(a, "error route {d}", .{p.place}) catch "",
                .machine_error => |i| std.fmt.allocPrint(a, "the machine's error route {d}", .{i}) catch "",
            };
        }

        /// Where an edge leads: the nodes it names, or what its target does where it names none.
        fn to(a: Allocator, ed: O.Edge) []const u8 {
            if (ed.to.len == 0) return @tagName(std.meta.activeTag(ed.target));
            var out: std.Io.Writer.Allocating = .init(a);
            for (ed.to, 0..) |n, i| {
                const node = O.nodes[n];
                out.writer.print("{s}{t} {s}", .{ if (i == 0) "" else ", ", node.kind, node.name }) catch
                    return "";
            }
            return out.written();
        }

        /// What guards an edge.
        fn guard(a: Allocator, g: O.Guard) []const u8 {
            return switch (g) {
                .none => "",
                .holds => |c| std.fmt.allocPrint(a, " when {t}", .{c}) catch "",
                .is => |x| if (x.when) |c|
                    std.fmt.allocPrint(a, " when {s} is {s} and {t}", .{
                        O.variableName(x.variable),
                        x.value,
                        c,
                    }) catch ""
                else
                    std.fmt.allocPrint(a, " when {s} is {s}", .{ O.variableName(x.variable), x.value }) catch "",
                .fails => |c| std.fmt.allocPrint(a, " unless {t}", .{c}) catch "",
                .@"error" => |e| std.fmt.allocPrint(a, " on {t}", .{e}) catch "",
                .any_error => " on any error",
            };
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
                .node => |n| .{
                    .background = true,
                    .style = switch (o.marks[n]) {
                        .none => .content,
                        .taken => .control,
                        .shown => .highlight,
                    },
                },
            };
        }

        pub fn drawRow(o: *Self, i: usize) void {
            switch (o.list.items[i]) {
                .heading => |kind| dvui.label(@src(), "{t}s", .{kind}, .{ .font = .theme(.heading) }),
                .node => |n| {
                    const node = O.nodes[n];
                    dvui.labelNoFmt(@src(), node.name, .{}, .{ .expand = .horizontal, .gravity_y = 0.5 });
                    dvui.label(@src(), "{s}{d} in, {d} out", .{
                        if (o.opened == n) "opened, " else "",
                        node.into.len,
                        node.out.len,
                    }, .{
                        .gravity_y = 0.5,
                        .font = .theme(.mono),
                    });
                },
            }
        }
    };
}
