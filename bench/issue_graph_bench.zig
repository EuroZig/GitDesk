//! What the layout of the graph of the issues costs
//! (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md), which the window makes again
//! when the issues, the filter, the order or the commits named change. `zig build bench-issue-graph`
//! runs it; `-Doptimize=ReleaseSafe` measures what it costs in the app as it ships.
//!
//! It makes as many issues as each line says: one in five a parent of three sub-issues that block
//! each other in a chain, one in five blocked by the issue made before it, the rest alone. Each
//! text names another issue, a person and a commit of those the window knows, and one in five
//! issues is closed with a Fixed-By. It times `issue_graph.layOut`, which reads the texts, with
//! the commits and the people shown, and `issue_graph.grid` alone, on what the texts name read
//! once, with both shown and with neither.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const uim = @import("uim");
const core = @import("gitdesk_app");
const t = core.t;
const issue_graph = core.issue_graph;
const must = uim.must;

/// The commits the window knows, which the texts name.
fn commitsOf(a: Allocator, count: usize) []const t.CommitInfo {
    const out = must(a.alloc(t.CommitInfo, count));
    for (out, 0..) |*commit, i| commit.* = .{
        .sha = must(std.fmt.allocPrint(a, "{x:0>40}", .{i *% 0x9e3779b97f4a7c15})),
        .summary = "",
        .pushed = true,
        .tags = &.{},
    };
    return out;
}

const logins = [_]t.Login{
    .{ .email = "ada@example.com", .login = "ada" },
    .{ .email = "grace@example.com", .login = "grace" },
    .{ .email = "alan@example.com", .login = "alan" },
};

/// `count` issues in the order of the list's rows, each parent before its sub-issues.
fn issuesOf(a: Allocator, count: usize, commits: []const t.CommitInfo) []const t.Issue {
    const out = must(a.alloc(t.Issue, count));
    const ids = must(a.alloc([]const u8, count));
    for (ids, 0..) |*id, i| id.* = must(std.fmt.allocPrint(a, "{x:0>8}-0000-4000-8000-{x:0>12}", .{ i + 1, i }));
    var i: usize = 0;
    while (i < count) : (i += 1) {
        const named = ids[(i * 7 + 3) % count];
        const commit = commits[(i * 13) % commits.len].sha;
        out[i] = .{
            .id = ids[i],
            .shortId = ids[i][0..7],
            .title = "",
            .state = if (i % 5 == 4) .closed else .open,
            .fixedBy = if (i % 5 == 4) commit[0..10] else null,
            .description = must(std.fmt.allocPrint(
                a,
                "Part of the work: see #{s} and ask @{s}, as {s} began.\n\n- one\n- two\n",
                .{ named[0..7], logins[i % logins.len].login, commit[0..9] },
            )),
            .author = .{ .name = "", .email = "", .time = 0 },
        };
        if (i % 5 == 0 and i + 3 < count) {
            for (1..4) |k| {
                out[i + k] = out[i];
                out[i + k].id = ids[i + k];
                out[i + k].shortId = ids[i + k][0..7];
                out[i + k].parent = ids[i];
                out[i + k].blockedBy = if (k > 1) must(a.dupe([]const u8, &.{ids[i + k - 1]})) else &.{};
            }
            i += 3;
        } else if (i % 5 == 1 and i > 0) {
            out[i].blockedBy = must(a.dupe([]const u8, &.{ids[i - 1]}));
        }
    }
    return out;
}

/// Nanoseconds per call of `call`, over `calls` calls, each in an arena of its own.
fn timeCalls(io: Io, gpa: Allocator, calls: usize, context: anytype, comptime call: anytype) f64 {
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    for (0..2) |_| {
        std.mem.doNotOptimizeAway(call(arena.allocator(), context));
        _ = arena.reset(.retain_capacity);
    }
    var ns: i96 = 0;
    for (0..calls) |_| {
        const began = Io.Timestamp.now(io, .awake);
        std.mem.doNotOptimizeAway(call(arena.allocator(), context));
        ns += began.durationTo(Io.Timestamp.now(io, .awake)).nanoseconds;
        _ = arena.reset(.retain_capacity);
    }
    return @as(f64, @floatFromInt(ns)) / @as(f64, @floatFromInt(calls));
}

const Case = struct {
    shown: []const t.Issue,
    known: issue_graph.Known,
    named: []const issue_graph.Named,
};

fn withTexts(a: Allocator, case: *const Case) t.IssueGraph {
    return issue_graph.layOut(a, case.shown, case.known, &.{}, .{ .commits = true, .people = true });
}

fn gridBoth(a: Allocator, case: *const Case) t.IssueGraph {
    return issue_graph.grid(a, case.shown, case.named, .{ .commits = true, .people = true });
}

fn gridNone(a: Allocator, case: *const Case) t.IssueGraph {
    return issue_graph.grid(a, case.shown, case.named, .{});
}

fn ms(ns: f64) f64 {
    return ns / 1_000_000.0;
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = std.heap.smp_allocator;
    var buffer: [4096]u8 = undefined;
    var file_writer = Io.File.stdout().writer(io, &buffer);
    const out = &file_writer.interface;

    try out.print(
        \\The graph of the issues ({t}), in ms per layout.
        \\
        \\{s:>8} | {s:>10} {s:>10} {s:>10} | {s:>6} {s:>6} {s:>6}
        \\
    , .{ @import("builtin").mode, "issues", "texts", "grid", "alone", "cols", "rows", "lines" });
    for ([_]usize{ 100, 500, 1000 }) |count| {
        var data: std.heap.ArenaAllocator = .init(gpa);
        defer data.deinit();
        const a = data.allocator();
        const commits = commitsOf(a, 2000);
        const shown = issuesOf(a, count, commits);
        const known: issue_graph.Known = .{
            .issues = shown,
            .logins = &logins,
            .commits = must(a.dupe([]const t.CommitInfo, &.{commits})),
        };
        const named = must(a.alloc(issue_graph.Named, shown.len));
        for (shown, named) |issue, *n| n.* = issue_graph.namedBy(a, issue, known, &.{});
        const case: Case = .{ .shown = shown, .known = known, .named = named };
        const graph = withTexts(a, &case);
        // Each issue once, and what the texts name beside them.
        var issues: usize = 0;
        for (graph.nodes) |node| issues += @intFromBool(node.kind == .issue);
        if (issues != count) return error.IssueMissing;
        const calls = @max(5, 20_000 / count);
        try out.print("{d:>8} | {d:>10.2} {d:>10.2} {d:>10.2} | {d:>6} {d:>6} {d:>6}\n", .{
            count,
            ms(timeCalls(io, gpa, calls, &case, withTexts)),
            ms(timeCalls(io, gpa, calls, &case, gridBoth)),
            ms(timeCalls(io, gpa, calls, &case, gridNone)),
            graph.columns,
            graph.rows,
            graph.edges.len,
        });
        try out.flush();
    }
}
