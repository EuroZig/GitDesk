//! A message of the log opened: what `uim.Follow` kept of its step. The message, the ways the
//! replay went for it, each at the node of the outline it is at, the windows with their views
//! after it, the effects it handed out, each with its request and, once its result arrived, its
//! outcome and the time between the two lines, the effect it reports on, the runs of sources it
//! turned on and off, and the live state after it. A value is shown as a tree of its JSON.

const std = @import("std");
const Allocator = std.mem.Allocator;
const dvui = @import("dvui");
const uim = @import("uim");

/// The pane of a step of a log of the compiled machine `M`.
pub fn Step(comptime M: type) type {
    return struct {
        const Follow = uim.Follow(M);
        const Outline = uim.Outline(M);

        /// Draws the step `k` of `follow`; `read_at` holds the time each line was read, in
        /// nanoseconds.
        pub fn draw(follow: *const Follow, k: usize, read_at: []const i128) void {
            const step = &follow.steps.items[k];
            var scroll = dvui.scrollArea(@src(), .{}, .{ .expand = .both, .style = .content, .background = true });
            defer scroll.deinit();

            dvui.label(@src(), "Message {d}: {t}, led to {t}", .{ step.index, step.kind, step.event }, .{
                .font = .theme(.heading),
            });
            if (step.rejected) |reason| dvui.label(@src(), "Rejected: {t}", .{reason}, .{ .style = .err });
            if (step.differs) |part| dvui.label(@src(), "Its check differs in {t}: the replay stopped here", .{
                part,
            }, .{ .style = .err });
            if (step.reports) |e| reportsOn(follow, e, read_at);
            jsonTree(@src(), "message", step.message, 0);

            if (dvui.expander(@src(), "Ways", .{ .default_expanded = true }, .{ .expand = .horizontal })) {
                if (step.ways.len == 0) dvui.labelNoFmt(@src(), "none", .{}, .{});
                for (step.ways, 0..) |way, i| {
                    var row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .id_extra = i, .expand = .horizontal });
                    defer row.deinit();
                    dvui.label(@src(), "{t}", .{way.way}, .{ .min_size_content = .{ .w = 110 } });
                    if (way.node) |n| {
                        const node = Outline.nodes[n];
                        dvui.label(@src(), "{t} {s}", .{ node.kind, node.name }, .{
                            .min_size_content = .{ .w = 200 },
                        });
                    }
                    if (way.edge) |e| dvui.label(@src(), "edge {d}", .{e}, .{ .min_size_content = .{ .w = 70 } });
                    dvui.labelNoFmt(@src(), way.json, .{}, .{ .font = .theme(.mono), .expand = .horizontal });
                }
            }

            if (dvui.expander(@src(), "Effects", .{ .default_expanded = true }, .{ .expand = .horizontal })) {
                if (step.effects.len == 0) dvui.labelNoFmt(@src(), "none handed out", .{}, .{});
                for (step.effects, 0..) |e, i| {
                    var box = dvui.box(@src(), .{}, .{ .id_extra = i, .expand = .horizontal });
                    defer box.deinit();
                    effect(follow, e, read_at);
                }
            }

            if (step.runs.len != 0 and
                dvui.expander(@src(), "Runs of sources", .{ .default_expanded = true }, .{ .expand = .horizontal }))
            {
                for (step.runs, 0..) |run, i| {
                    var box = dvui.box(@src(), .{}, .{ .id_extra = i, .expand = .horizontal });
                    defer box.deinit();
                    const on = if (run.on) "on:" else "off:";
                    dvui.label(@src(), "{s} run {d} of {t}", .{ on, run.id, run.source }, .{});
                    jsonTree(@src(), "request", run.request, 0);
                }
            }

            if (dvui.expander(@src(), "Windows", .{ .default_expanded = true }, .{ .expand = .horizontal })) {
                if (step.windows.len == 0) dvui.labelNoFmt(@src(), "none open", .{}, .{});
                for (step.windows, 0..) |window, i| {
                    var box = dvui.box(@src(), .{}, .{ .id_extra = i, .expand = .horizontal });
                    defer box.deinit();
                    dvui.label(@src(), "Window {d}, {t}", .{ window.id, window.kind }, .{ .font = .theme(.heading) });
                    for (window.stack, 0..) |view, v| {
                        dvui.label(@src(), "{s}view {t}", .{
                            if (v + 1 == window.stack.len) "shows " else "under it: ",
                            view.view,
                        }, .{ .id_extra = v });
                    }
                    jsonTree(@src(), "params", window.params, 1);
                    jsonTree(@src(), "state of the window", window.state, 2);
                }
            }

            if (dvui.expander(@src(), "State", .{ .default_expanded = true }, .{ .expand = .horizontal })) {
                jsonTree(@src(), "state", step.state, 0);
            }
        }

        /// An effect: its call, its request and how it ended.
        fn effect(follow: *const Follow, e: usize, read_at: []const i128) void {
            const handed = &follow.effects.items[e];
            dvui.label(@src(), "{t} of {t}, call {d}, step {d}{s}", .{
                handed.effect,
                handed.op,
                handed.id,
                handed.step,
                if (handed.stopping) ", told to stop" else "",
            }, .{ .font = .theme(.heading) });
            jsonTree(@src(), "request", handed.request, 0);
            if (handed.progress.items.len != 0)
                dvui.label(@src(), "{d} progress reports", .{handed.progress.items.len}, .{});
            const ended = handed.ended orelse {
                dvui.labelNoFmt(@src(), "in flight", .{}, .{ .style = .highlight });
                return;
            };
            const took = tookMs(read_at, handed.at, ended.at);
            if (ended.failure) |err|
                dvui.label(@src(), "failed with {t} at message {d}, {d} ms later", .{ err, ended.at, took }, .{
                    .style = .err,
                })
            else
                dvui.label(@src(), "result at message {d}, {d} ms later", .{ ended.at, took }, .{});
            jsonTree(@src(), "outcome", ended.outcome, 1);
        }

        /// The effect a result, a failure or a progress report reports on.
        fn reportsOn(follow: *const Follow, e: usize, read_at: []const i128) void {
            const handed = &follow.effects.items[e];
            dvui.label(@src(), "Reports on {t} of {t}, handed out by message {d}", .{
                handed.effect,
                handed.op,
                handed.at,
            }, .{});
            if (handed.ended) |ended|
                dvui.label(@src(), "It took {d} ms", .{tookMs(read_at, handed.at, ended.at)}, .{});
        }

        /// The time between reading the line `from` and the line `to`, in milliseconds.
        fn tookMs(read_at: []const i128, from: usize, to: usize) i128 {
            if (to >= read_at.len or from >= read_at.len) return 0;
            return @divTrunc(read_at[to] - read_at[from], std.time.ns_per_ms);
        }
    };
}

/// How many members of an object or items of an array a tree shows, the rest counted.
const shown_at_most = 200;

/// The JSON `json` as a tree, under the name `name`, its first level open.
pub fn jsonTree(src: std.builtin.SourceLocation, name: []const u8, json: []const u8, id_extra: usize) void {
    const a = dvui.currentWindow().arena();
    const value = std.json.parseFromSliceLeaky(std.json.Value, a, json, .{}) catch {
        dvui.labelNoFmt(src, json, .{}, .{ .id_extra = id_extra, .font = .theme(.mono) });
        return;
    };
    var tree = dvui.TreeWidget.tree(src, .{ .enable_reordering = false }, .{
        .id_extra = id_extra,
        .expand = .horizontal,
    });
    defer tree.deinit();
    member(a, tree, name, value, 0, true);
}

fn member(a: Allocator, tree: *dvui.TreeWidget, name: []const u8, value: std.json.Value, i: usize, open: bool) void {
    const mono: dvui.Options = .{ .font = .theme(.mono), .expand = .horizontal };
    switch (value) {
        .object, .array => {
            const branch = tree.branch(@src(), .{ .expanded = open, .animation_duration = 0 }, .{
                .id_extra = i,
                .expand = .horizontal,
            });
            defer branch.deinit();
            const count = switch (value) {
                .object => |o| o.count(),
                .array => |l| l.items.len,
                else => unreachable,
            };
            const arrow = if (branch.expanded) dvui.entypo.triangle_down else dvui.entypo.triangle_right;
            dvui.icon(@src(), "open", arrow, .{}, .{ .gravity_y = 0.5 });
            dvui.label(@src(), "{s}: {d}{s}", .{
                name,
                count,
                if (value == .object) " members" else " items",
            }, mono);
            if (!branch.expander(@src(), .{ .indent = 14 }, .{ .expand = .horizontal })) return;
            const shown = @min(count, shown_at_most);
            switch (value) {
                .object => |o| for (o.keys()[0..shown], o.values()[0..shown], 0..) |k, v, j|
                    member(a, tree, k, v, j, false),
                .array => |l| for (l.items[0..shown], 0..) |v, j|
                    member(a, tree, std.fmt.allocPrint(a, "{d}", .{j}) catch "", v, j, false),
                else => unreachable,
            }
            if (count > shown_at_most) dvui.label(@src(), "and {d} more", .{count - shown_at_most}, mono);
        },
        else => {
            const branch = tree.branch(@src(), .{}, .{ .id_extra = i, .expand = .horizontal });
            defer branch.deinit();
            const text = std.json.Stringify.valueAlloc(a, value, .{}) catch "";
            dvui.label(@src(), "{s}: {s}", .{ name, text }, mono);
        },
    }
}
