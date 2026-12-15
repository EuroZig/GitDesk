//! A message of the log opened: what `uim.Follow` kept of its step. The message, the ways the
//! replay went for it, each at the node of the outline it is at, the windows with their views
//! after it, the effects it handed out, each with its request and, once its result arrived, its
//! outcome and the time between the two lines, the effect it reports on, the runs of sources it
//! turned on and off, and the live state after it. A value is shown as a tree of its JSON.
//!
//! A message clicked is shown as it was (`Past`): the log replayed again up to it on a second
//! runtime (`Follow.at`), whose live state, windows with the error each view holds, calls in
//! flight, quit and error of the app are read from it, and its state compared with the one the
//! step kept. A message whose check differs says in which part, which of what the replay led to
//! that part is, and the build that recorded the log beside the one that replays it.

const std = @import("std");
const Allocator = std.mem.Allocator;
const ArenaAllocator = std.heap.ArenaAllocator;
const Stringify = std.json.Stringify;
const dvui = @import("dvui");
const uim = @import("uim");

/// What a click in a pane opens: a message, by its place in the log, or a node of the outline, by
/// its place in `uim.Outline(M).nodes`.
pub const Open = union(enum) { message: usize, node: usize };

/// How the build that recorded a log stands to the one that replays it.
pub const Builds = enum {
    /// The same commit, without changes: a message that differs is a fault.
    same,
    /// The same commit, each with uncommitted changes, which may differ.
    same_commit,
    /// Another build, or one that names none replays: a change between the two may lead a
    /// message otherwise.
    other,
    /// The log names none.
    unnamed,

    /// What the build of a commit with uncommitted changes ends in (`tools/build_name.zig`).
    const changes = "+changes";

    pub fn of(recorded: ?[]const u8, replayed: ?[]const u8) Builds {
        const r = recorded orelse return .unnamed;
        const p = replayed orelse return .other;
        if (!std.mem.eql(u8, r, p)) return .other;
        return if (std.mem.endsWith(u8, r, changes)) .same_commit else .same;
    }
};

/// The pane of a step of a log of the compiled machine `M`.
pub fn Step(comptime M: type) type {
    return struct {
        const Follow = uim.Follow(M);
        const Outline = uim.Outline(M);
        const Rt = Follow.Rt;

        /// A message as it was: the runtime replayed again up to it, read as JSON.
        pub const Past = struct {
            /// The message, by its place.
            k: usize,
            arena: ArenaAllocator,
            /// Why the log could not be replayed to it, if it could not.
            failed: ?anyerror = null,
            state: []const u8 = "",
            windows: []const Window = &.{},
            /// The calls in flight, as JSON each.
            running: []const []const u8 = &.{},
            quit: uim.runtime.Quit = .none,
            /// The error of the app, as JSON; null for none.
            app_error: ?[]const u8 = null,

            pub const Window = struct {
                id: u64,
                kind: M.WindowKind,
                stack: []const View,
                state: []const u8,
            };

            pub const View = struct {
                view: M.View,
                params: []const u8,
                /// The error the view holds, as JSON; null for none.
                @"error": ?[]const u8,
            };

            /// The message `k` of `follow` as it was.
            pub fn of(gpa: Allocator, follow: *Follow, k: usize) Past {
                var past: Past = .{ .k = k, .arena = .init(gpa) };
                const a = past.arena.allocator();
                const rt = (follow.at(k) catch |err| {
                    past.failed = err;
                    return past;
                }) orelse {
                    past.failed = error.NoSuchMessage;
                    return past;
                };
                past.state = json(a, rt.state().*);
                const refs = rt.windows(a);
                const windows = must(a.alloc(Window, refs.len));
                for (windows, refs) |*w, ref| {
                    const stack = must(a.alloc(View, rt.depth(ref.id)));
                    for (stack, 0..) |*v, i| {
                        const frame = rt.frameAt(ref.id, i);
                        v.* = .{
                            .view = frame.view,
                            .params = json(a, frame.params),
                            .@"error" = if (frame.@"error") |e| json(a, e) else null,
                        };
                    }
                    w.* = .{
                        .id = ref.id,
                        .kind = std.meta.activeTag(ref.window),
                        .stack = stack,
                        .state = json(a, rt.stateOfWindow(ref.id).*),
                    };
                }
                past.windows = windows;
                if (comptime M.machine.operations.len != 0) {
                    const running = rt.running(a);
                    const out = must(a.alloc([]const u8, running.len));
                    for (out, running) |*o, r| o.* = json(a, .{
                        .id = r.id,
                        .op = r.op,
                        .mode = r.mode,
                        .window = r.window,
                        .task = r.task,
                        .cancelling = r.cancelling,
                        .effect = r.effect,
                        .progress = r.progress,
                        .asking = r.asking,
                    });
                    past.running = out;
                }
                past.quit = rt.quitPhase();
                past.app_error = if (rt.appError()) |e| json(a, e) else null;
                return past;
            }

            pub fn deinit(past: *Past) void {
                past.arena.deinit();
            }
        };

        /// Draws the step `k` of `follow`, as it was where `past` is of it; `read_at` holds the
        /// time each line was read, in nanoseconds, and `build` names the build that replays.
        /// Returns what a click opens.
        pub fn draw(
            follow: *const Follow,
            k: usize,
            past: ?*const Past,
            read_at: []const i128,
            build: ?[]const u8,
        ) ?Open {
            const step = &follow.steps.items[k];
            var open: ?Open = null;
            var scroll = dvui.scrollArea(@src(), .{}, .{ .expand = .both, .style = .content, .background = true });
            defer scroll.deinit();

            dvui.label(@src(), "Message {d}: {t}, led to {t}", .{ step.index, step.kind, step.event }, .{
                .font = .theme(.heading),
            });
            if (step.rejected) |reason| dvui.label(@src(), "Rejected: {t}", .{reason}, .{ .style = .err });
            if (step.differs) |part| differs(follow, step, part, build);
            if (step.reports) |e| if (reportsOn(follow, e, read_at)) {
                open = .{ .message = follow.effects.items[e].at };
            };
            jsonTree(@src(), "message", step.message, 0);

            if (dvui.expander(@src(), "Ways", .{ .default_expanded = true }, .{ .expand = .horizontal })) {
                if (step.ways.len == 0) dvui.labelNoFmt(@src(), "none", .{}, .{});
                for (step.ways, 0..) |way, i| {
                    var row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .id_extra = i, .expand = .horizontal });
                    defer row.deinit();
                    dvui.label(@src(), "{t}", .{way.way}, .{ .min_size_content = .{ .w = 110 } });
                    if (way.node) |n| {
                        const node = Outline.nodes[n];
                        const name = std.fmt.allocPrint(dvui.currentWindow().arena(), "{t} {s}", .{
                            node.kind,
                            node.name,
                        }) catch "";
                        if (dvui.button(@src(), name, .{}, .{ .min_size_content = .{ .w = 200 } }))
                            open = .{ .node = n };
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
                    if (effect(follow, e, read_at)) |at| open = .{ .message = at };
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

            if (past) |p| asItWas(step, p) else kept(step);
            return open;
        }

        /// The windows and the state the step kept.
        fn kept(step: *const Follow.Step) void {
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

        /// The runtime as it was after the message, replayed again.
        fn asItWas(step: *const Follow.Step, past: *const Past) void {
            if (past.failed) |err| {
                dvui.label(@src(), "The log could not be replayed again to this message: {t}", .{err}, .{
                    .style = .err,
                });
                kept(step);
                return;
            }
            dvui.labelNoFmt(@src(), "As it was after this message: the log replayed again up to it", .{}, .{
                .font = .theme(.heading),
            });
            if (past.quit != .none) dvui.label(@src(), "Quitting: {t}", .{past.quit}, .{ .style = .highlight });
            if (past.app_error) |e| jsonTree(@src(), "error of the app", e, 0);

            if (dvui.expander(@src(), "Windows", .{ .default_expanded = true }, .{ .expand = .horizontal })) {
                if (past.windows.len == 0) dvui.labelNoFmt(@src(), "none open", .{}, .{});
                for (past.windows, 0..) |window, i| {
                    var box = dvui.box(@src(), .{}, .{ .id_extra = i, .expand = .horizontal });
                    defer box.deinit();
                    dvui.label(@src(), "Window {d}, {t}", .{ window.id, window.kind }, .{ .font = .theme(.heading) });
                    for (window.stack, 0..) |view, v| {
                        var row = dvui.box(@src(), .{}, .{ .id_extra = v, .expand = .horizontal });
                        defer row.deinit();
                        dvui.label(@src(), "{s}view {t}", .{
                            if (v + 1 == window.stack.len) "shows " else "under it: ",
                            view.view,
                        }, .{});
                        jsonTree(@src(), "params", view.params, 0);
                        if (view.@"error") |e| jsonTree(@src(), "the error it holds", e, 1);
                    }
                    jsonTree(@src(), "state of the window", window.state, 2);
                }
            }

            if (dvui.expander(@src(), "Calls in flight", .{ .default_expanded = true }, .{ .expand = .horizontal })) {
                if (past.running.len == 0) dvui.labelNoFmt(@src(), "none", .{}, .{});
                for (past.running, 0..) |call, i| jsonTree(@src(), "call", call, i);
            }

            if (dvui.expander(@src(), "State", .{ .default_expanded = true }, .{ .expand = .horizontal })) {
                if (std.mem.eql(u8, past.state, step.state)) {
                    jsonTree(@src(), "state", past.state, 0);
                } else {
                    dvui.labelNoFmt(@src(), "It differs from the state kept as the log was first replayed", .{}, .{
                        .style = .err,
                    });
                    jsonTree(@src(), "state replayed again", past.state, 0);
                    jsonTree(@src(), "state kept", step.state, 1);
                }
            }
        }

        /// A message whose check differs: in which part, what of the step that part is, and the
        /// two builds.
        fn differs(
            follow: *const Follow,
            step: *const Follow.Step,
            part: uim.message_log.Part,
            build: ?[]const u8,
        ) void {
            var box = dvui.box(@src(), .{}, .{
                .expand = .horizontal,
                .style = .err,
                .background = true,
                .padding = .all(4),
            });
            defer box.deinit();
            const what = switch (part) {
                .event => "the event it led to",
                .effects => "the effects it asked for",
                .sources => "the runs of sources it turned on and off",
            };
            dvui.label(@src(), "Its check differs in {s}: the replay stopped here", .{what}, .{
                .font = .theme(.heading),
            });
            dvui.label(@src(), "The log holds a hash of what the app led to; what this replay led to is {s}", .{
                switch (part) {
                    .event => "the event above",
                    .effects => "under Effects",
                    .sources => "under Runs of sources",
                },
            }, .{});
            if (part == .event) dvui.label(@src(), "This replay led to {t}", .{step.event}, .{});
            if (part == .effects and step.effects.len == 0)
                dvui.labelNoFmt(@src(), "This replay asked for no effect", .{}, .{});
            if (part == .sources and step.runs.len == 0)
                dvui.labelNoFmt(@src(), "This replay turned no run on or off", .{}, .{});
            const recorded = if (follow.reader) |r| r.build else null;
            const replayed = build orelse "one that names none";
            const builds = Builds.of(recorded, build);
            switch (builds) {
                .same, .same_commit => dvui.label(@src(), "Recorded and replayed on build {s}", .{recorded.?}, .{}),
                .other => dvui.label(@src(), "Recorded on build {s}, replayed on {s}", .{ recorded.?, replayed }, .{}),
                .unnamed => dvui.label(@src(), "The log names no build it was recorded on; replayed on {s}", .{
                    replayed,
                }, .{}),
            }
            dvui.labelNoFmt(@src(), switch (builds) {
                .same => "The app decided by something the log does not hold, which is a fault",
                .same_commit => "The uncommitted changes of the two may differ: a change between them, or a fault",
                .other => "A change between them may lead this message otherwise",
                .unnamed => "A change of the code since, or a fault",
            }, .{}, .{});
        }

        /// An effect: its call, its request and how it ended. Returns the message of its result
        /// where it was clicked.
        fn effect(follow: *const Follow, e: usize, read_at: []const i128) ?usize {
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
                return null;
            };
            const took = tookMs(read_at, handed.at, ended.at);
            const a = dvui.currentWindow().arena();
            const text = if (ended.failure) |err|
                std.fmt.allocPrint(a, "Failed with {t} at message {d}, {d} ms later", .{ err, ended.at, took })
            else
                std.fmt.allocPrint(a, "Result at message {d}, {d} ms later", .{ ended.at, took });
            const clicked = dvui.button(@src(), text catch "", .{}, .{
                .style = if (ended.failure != null) .err else .control,
            });
            jsonTree(@src(), "outcome", ended.outcome, 1);
            return if (clicked) ended.at else null;
        }

        /// The effect a result, a failure or a progress report reports on. Returns whether the
        /// message that handed it out was clicked.
        fn reportsOn(follow: *const Follow, e: usize, read_at: []const i128) bool {
            const handed = &follow.effects.items[e];
            const clicked = dvui.button(@src(), std.fmt.allocPrint(
                dvui.currentWindow().arena(),
                "Reports on {t} of {t}, handed out by message {d}",
                .{ handed.effect, handed.op, handed.at },
            ) catch "", .{}, .{});
            if (handed.ended) |ended|
                dvui.label(@src(), "It took {d} ms", .{tookMs(read_at, handed.at, ended.at)}, .{});
            return clicked;
        }

        /// The time between reading the line `from` and the line `to`, in milliseconds.
        fn tookMs(read_at: []const i128, from: usize, to: usize) i128 {
            if (to >= read_at.len or from >= read_at.len) return 0;
            return @divTrunc(read_at[to] - read_at[from], std.time.ns_per_ms);
        }
    };
}

/// `value` as JSON, as a log writes it, in `a`.
fn json(a: Allocator, value: anytype) []const u8 {
    var out: std.Io.Writer.Allocating = .init(a);
    var jw: Stringify = .{ .writer = &out.writer };
    must(uim.message_log.writeValue(&jw, value));
    return out.written();
}

/// A write into memory fails only where memory ran out.
fn must(result: anytype) @typeInfo(@TypeOf(result)).error_union.payload {
    return result catch @panic("out of memory");
}

/// How many members of an object or items of an array a tree shows, the rest counted.
const shown_at_most = 200;

/// The JSON `json` as a tree, under the name `name`, its first level open.
pub fn jsonTree(src: std.builtin.SourceLocation, name: []const u8, text: []const u8, id_extra: usize) void {
    const a = dvui.currentWindow().arena();
    const value = std.json.parseFromSliceLeaky(std.json.Value, a, text, .{}) catch {
        dvui.labelNoFmt(src, text, .{}, .{ .id_extra = id_extra, .font = .theme(.mono) });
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
