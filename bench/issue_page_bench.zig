//! What the page of an issue and the sheet New Issue cost to build among thousands of issues, which
//! the window builds again with each event while they show. `zig build bench-issue-page` runs it;
//! `-Doptimize=ReleaseSafe` measures what it costs in the app as it ships.
//!
//! It reads as many issues as each line says into a window: each one in three alone, the others
//! sub-issues of the issue at half their place, which makes trees as deep as the issues' count's
//! logarithm, each one in four blocked by the issue before it, and each one in five closed. It
//! times the issues' view model with an issue in the middle selected, whose page offers each issue
//! it may take as its parent and as a blocker, the same with none selected, and the sheet New Issue.
//! A last column gives what the page costs per issue, which stays level where its cost grows with
//! the issues and not their square.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const uim = @import("uim");
const core = @import("gitdesk_app");
const Window = core.Window;
const t = core.t;
const must = uim.must;
const timeCalls = @import("timing.zig").timeCalls;

/// `count` issues, each parent before its sub-issues.
fn issuesOf(a: Allocator, count: usize) []const t.Issue {
    const out = must(a.alloc(t.Issue, count));
    const ids = must(a.alloc([]const u8, count));
    for (ids, 0..) |*id, i| id.* = must(a.print("{x:0>8}-0000-4000-8000-{x:0>12}", .{ i + 1, i }));
    for (out, 0..) |*issue, i| issue.* = .{
        .id = ids[i],
        .shortId = ids[i][0..7],
        .title = must(a.print("Make the thing number {d} work as it should", .{i})),
        .state = if (i % 5 == 4) .closed else .open,
        .description = "",
        .author = .{ .name = "Ada Lovelace", .email = "ada@example.com", .time = 1_800_000_000 },
        .parent = if (i % 3 != 0) ids[i / 2] else null,
        .blockedBy = if (i % 4 == 1) must(a.dupe([]const u8, &.{ids[i - 1]})) else &.{},
    };
    return out;
}

/// The issues' view model, of the list as it starts, and the detail of the issue selected.
fn page(a: Allocator, app: *const Window) t.IssuesModel {
    return Window.issuesModel(a, app, uim.typed.blank(t.Chrome), &.{});
}

fn newIssue(a: Allocator, app: *const Window) t.NewIssueModel {
    return Window.newIssueModel(a, app);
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
        \\The page of an issue among many ({t}), in ms per view model.
        \\page: an issue selected; list: none; new: the sheet New Issue; per issue: the page's µs per issue.
        \\
        \\{s:>8} | {s:>10} {s:>10} {s:>10} | {s:>10}
        \\
    , .{ @import("builtin").mode, "issues", "page", "list", "new", "per issue" });
    for ([_]usize{ 500, 1000, 2000, 5000 }) |count| {
        var data: std.heap.ArenaAllocator = .init(gpa);
        defer data.deinit();
        const a = data.allocator();
        const issues = issuesOf(a, count);
        const app = Window.alone(gpa);
        defer app.destroy();
        app.takeIssues(.{ .issues = issues });
        const calls = @max(3, 20_000 / count);
        const list = timeCalls(io, gpa, calls, @as(*const Window, app), page);
        const new = timeCalls(io, gpa, calls, @as(*const Window, app), newIssue);
        app.selectIssue(issues[count / 2].id);
        // The page offers the issue's parent and the issues it may take as one.
        const shown = page(a, app);
        if (shown.issue == null) return error.NoPage;
        const selected = timeCalls(io, gpa, calls, @as(*const Window, app), page);
        try out.print("{d:>8} | {d:>10.2} {d:>10.2} {d:>10.2} | {d:>10.2}\n", .{
            count,
            ms(selected),
            ms(list),
            ms(new),
            selected / 1000.0 / @as(f64, @floatFromInt(count)),
        });
        try out.flush();
    }
}
