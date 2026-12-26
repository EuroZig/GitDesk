//! Explores GitDesk: rounds of sessions of the app core through `uim.Host` against the fake git,
//! each on a scheduler of the simulator's (`S.exploreScheduled`) and each going on from the place
//! of a session that reached something new, with the invariants checked after every event
//! (docs/architecture-simulation.md). The test fails on a violation, a point the maker names as
//! one no round can reach and a round reached among them, and on a point that neither a round
//! nor a journey reached: it runs the journeys (test/journeys_test.zig) with a counter on each
//! (`S.Counter`), and holds what they reached beside what the exploration did. Its binary runs the
//! sessions through a host of test/hosted_simulation_test.zig as well. Built by `zig build
//! test-sim-daily`, it explores seeds of the day in place of the fixed ones, says them first, and
//! fails on a violation alone (docs/architecture-testing.md). Built by `zig build test-fast`, it
//! explores two of the fixed seeds in brief, and fails on a violation alone. Every exploration goes
//! on from the end of each script of test/scripts.zig too, and a test runs each script alone.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const gitdesk_app = @import("gitdesk_app");
const options = @import("simulation_options");
const world = @import("gitdesk_world.zig");
const world_file = @import("fake_git/world.zig");
const outside = @import("fake_git/outside.zig");
const executor = @import("fake_git/executor.zig");
const repo_file = @import("fake_git/repository.zig");
const first_folder = repo_file.first_folder;
const S = world.S;
const fixed = @import("simulation_seeds.zig");
const scripts = @import("scripts.zig");
const journey = @import("journey.zig");

/// The brief exploration of `zig build test-fast`: two of the fixed seeds, a small part of their
/// budget, one round in two directed as theirs, held to the invariants alone. A violation a step
/// brings shows in the first messages of a seed most often; what the exploration reaches is the
/// whole run's to check.
const brief_seeds = fixed.seeds[0..2];
const brief_budget: S.Budget = budget: {
    var b = fixed.budget;
    b.total_messages = 25_000;
    break :budget b;
};

/// A day, as the days since 1970-01-01 in UTC: the seeds of the run of the day are drawn from it.
const Day = struct {
    days: u47,

    const epoch = std.time.epoch;

    /// Today, by the clock of the test's process.
    fn today(io: std.Io) Day {
        const now = std.Io.Clock.real.now(io).nanoseconds;
        return .{ .days = @intCast(@divFloor(now, std.time.ns_per_day)) };
    }

    /// The day `text` names as YYYY-MM-DD, or null for text that names none.
    fn parse(text: []const u8) ?Day {
        var parts = std.mem.splitScalar(u8, text, '-');
        const year = std.fmt.parseInt(epoch.Year, parts.next() orelse return null, 10) catch return null;
        const month = std.fmt.parseInt(u4, parts.next() orelse return null, 10) catch return null;
        const day = std.fmt.parseInt(u5, parts.next() orelse return null, 10) catch return null;
        if (parts.next() != null or year < epoch.epoch_year or month < 1 or month > 12 or day < 1) return null;
        if (day > epoch.getDaysInMonth(year, @fromBackingInt(month))) return null;
        var days: u47 = day - 1;
        for (epoch.epoch_year..year) |y| days += epoch.getDaysInYear(@intCast(y));
        for (1..month) |before| days += epoch.getDaysInMonth(year, @fromBackingInt(@as(u4, @intCast(before))));
        return .{ .days = days };
    }

    pub fn format(d: Day, w: *std.Io.Writer) std.Io.Writer.Error!void {
        const year_day = (epoch.EpochDay{ .day = d.days }).calculateYearDay();
        const month_day = year_day.calculateMonthDay();
        try w.print("{d}-{d:0>2}-{d:0>2}", .{ year_day.year, month_day.month.numeric(), month_day.day_index + 1 });
    }

    /// The seeds of the day: ten, each its number of days and a digit, as 2026-11-23, day
    /// 20780, has 207800 to 207809.
    fn seeds(d: Day) [10]u64 {
        var out: [10]u64 = undefined;
        for (&out, 0..) |*s, i| s.* = @as(u64, d.days) * 10 + i;
        return out;
    }
};

/// The seeds of the run of the day, in `a`: those `-Dseeds` gives, or those of the day `-Ddate`
/// names, or of today, which it prints first. Null in `zig build test`, which explores `seeds`.
fn seedsOfDay(a: std.mem.Allocator, io: std.Io) !?[]const u64 {
    if (!options.daily) return null;
    var list: std.ArrayList(u64) = .empty;
    errdefer list.deinit(a);
    if (options.seeds) |given| {
        var it = std.mem.tokenizeAny(u8, given, ", ");
        while (it.next()) |each| try list.append(a, std.fmt.parseInt(u64, each, 10) catch {
            std.debug.print("-Dseeds={s}: {s} is no seed\n", .{ given, each });
            return error.NoSeed;
        });
        if (list.items.len == 0) return error.NoSeed;
        std.debug.print("the seeds given:", .{});
    } else {
        const day = if (options.date) |text| Day.parse(text) orelse {
            std.debug.print("-Ddate={s} names no day, as 2026-11-23 does\n", .{text});
            return error.NoDay;
        } else Day.today(io);
        try list.appendSlice(a, &day.seeds());
        std.debug.print("the seeds of {f}:", .{day});
    }
    for (list.items) |s| std.debug.print(" {d}", .{s});
    std.debug.print("; again by zig build test-sim-daily -Dseeds=", .{});
    for (list.items, 0..) |s, i| std.debug.print("{s}{d}", .{ if (i == 0) "" else ",", s });
    std.debug.print("\n", .{});
    return try list.toOwnedSlice(a);
}

test "a day names its seeds, and its date names it" {
    const day = Day.parse("2026-11-23").?;
    try std.testing.expectEqual(20780, day.days);
    try std.testing.expectEqual(
        [10]u64{ 207800, 207801, 207802, 207803, 207804, 207805, 207806, 207807, 207808, 207809 },
        day.seeds(),
    );
    var buf: [16]u8 = undefined;
    try std.testing.expectEqualStrings("2026-11-23", try std.fmt.bufPrint(&buf, "{f}", .{day}));
    try std.testing.expectEqual(0, Day.parse("1970-01-01").?.days);
    try std.testing.expectEqual(20513, Day.parse("2026-03-01").?.days);
    for ([_][]const u8{ "2026-02-29", "2026-13-01", "2026-11", "2026-11-23-1", "1969-12-31", "today" }) |text| {
        try std.testing.expectEqual(null, Day.parse(text));
    }
}

/// The points an exploration reached, and its wall and CPU time in milliseconds.
const Ran = struct {
    reached: S.PointSet = .{},
    rounds: usize = 0,
    wall: i64 = 0,
    cpu: i64 = 0,

    fn of(coverage: anytype, since: Since) Ran {
        var ran: Ran = .{ .rounds = coverage.rounds };
        for (coverage.reached) |r| ran.reached.put(r.point);
        const now: Since = .now();
        ran.wall = @intCast(@divTrunc(now.wall - since.wall, std.time.ns_per_ms));
        ran.cpu = @intCast(@divTrunc(now.cpu - since.cpu, std.time.ns_per_ms));
        return ran;
    }
};

/// The most memory the process has held resident so far, in bytes.
fn peakMemory() u64 {
    const max: u64 = @intCast(std.posix.getrusage(std.posix.rusage.SELF).maxrss);
    // Linux counts it in KiB, macOS in bytes.
    return if (@import("builtin").os.tag == .linux) max * 1024 else max;
}

/// The wall time and the process's CPU time, in nanoseconds.
const Since = struct {
    wall: i96,
    cpu: i96,

    fn now() Since {
        const io = std.testing.io;
        return .{
            .wall = std.Io.Clock.awake.now(io).nanoseconds,
            .cpu = std.Io.Clock.cpu_process.now(io).nanoseconds,
        };
    }
};

/// What each seed of an exploration reached, a line each.
const Seeds = struct {
    coverage: *const S.Coverage,

    pub fn format(s: Seeds, w: *std.Io.Writer) std.Io.Writer.Error!void {
        for (s.coverage.explorations) |e| try w.print(
            "seed {d}: {d} points in {d} rounds, {d} messages, {d} of them replayed\n",
            .{ e.seed, e.reached, e.rounds, e.messages, e.replayed },
        );
    }
};

/// The points fewer than `fewer_than` of an exploration's `seeds` reached (`S.Coverage.writeThin`).
const Thin = struct {
    coverage: *const S.Coverage,
    fewer_than: usize,
    seeds: usize,

    pub fn format(thin: Thin, w: *std.Io.Writer) std.Io.Writer.Error!void {
        try w.print("points fewer than {d} of the {d} seeds reached:\n", .{ thin.fewer_than, thin.seeds });
        try thin.coverage.writeThin(w, thin.fewer_than);
    }
};

/// Prints the violation a session through a host ended at, what its history replays to, and the
/// history made shorter by replays to what the invariant needs: of the exploration, and of the
/// sessions of test/hosted_simulation_test.zig.
pub fn report(gpa: Allocator, maker: *const world.Maker, found: S.HostedViolation) !void {
    std.debug.print("{f}\n", .{found});
    const again = try S.replayHosted(gpa, maker, found.history);
    defer if (again) |v| v.deinit();
    std.debug.print("replayed: {s}\n", .{if (again) |v| v.problem else "no violation"});
    const shrunk = try S.shrinkHosted(gpa, maker, &found, .{}) orelse
        return std.debug.print("no replay came to it again: not made shorter\n", .{});
    defer shrunk.deinit();
    std.debug.print("made shorter, {d} messages of {d}, in {d} replays: {f}\n", .{
        shrunk.messages(),
        S.messagesOf(found.history),
        shrunk.replays,
        shrunk.violation,
    });
}

// The journeys (test/journeys_test.zig), which the coverage test runs for the points they reach
// (`journey.reachAll`), and which run as tests of their own here too. The exploration in brief and
// that of the day hold no coverage, and build none. The sessions through a host
// (test/hosted_simulation_test.zig) are built into this binary too, on the same modules and
// options: a binary of their own would compile the world and the app core a second time.
test {
    if (!options.brief and !options.daily) {
        _ = @import("journeys_test.zig");
        _ = @import("hosted_simulation_test.zig");
    }
}

// The test of the words of a German session the invariant finds.
test {
    _ = @import("gitdesk_invariants.zig");
}

// A filter of the exploration in brief that matches no test fails the run.
test {
    try @import("test_filters.zig").expectEachMatches(options.filters);
}

/// A draw of a change from outside the fake git, of a number below `below`, which is `is`.
const Draw = struct { below: u8, is: u8 };

/// The first seed whose draws are `draws`, in their order: what a change from outside the fake git
/// does on it.
fn seedDrawing(draws: []const Draw) u64 {
    var seed: u64 = 0;
    while (true) : (seed += 1) {
        var prng: std.Random.DefaultPrng = .init(seed);
        const r = prng.random();
        for (draws) |d| {
            if (r.uintLessThan(u8, d.below) != d.is) break;
        } else return seed;
    }
}

/// A terminal in a repository adds a worktree while it has fewer than two, and else removes the
/// newest.
const removes_newest_worktree: []const Draw = &.{.{ .below = 18, .is = 11 }};

/// The main working tree of the ordinary state and its newest worktree, /r/wt-2.
const main_and_newest = [_]journey.t.WorktreeInfo{
    .{ .path = journey.demo, .branch = "main", .head = "b2", .main = true },
    .{ .path = "/r/wt-2", .head = "b2" },
};

/// The window lists the worktrees of the ordinary state, and switches to the newest, /r/wt-2: its
/// status is read, and the saved state doesn't name it yet.
fn switchToNewest(j: *journey.Journey) !void {
    j.notify(.{ .status = j.status(.{ .worktrees = &main_and_newest }) });
    j.send(.@"worktree.select", .{ .worktree = "/r/wt-2" });
    try j.answer(.@"Op.SwitchWorktree", .{ .@"Git.Status" = j.status(.{ .repository = "/r/wt-2" }) });
}

/// The window's repository is gone, and is located at the newest worktree of the ordinary state,
/// /r/wt-2: its status is read, and the saved state doesn't name it yet.
fn locateAtNewest(j: *journey.Journey) !void {
    try j.startMissing(journey.Journey.savedMissing());
    j.send(.@"missing.locate", {});
    try j.answer(.@"Op.RelocateRepository", .{ .@"External.PickFolder" = .{ .path = "/r/wt-2" } });
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.TopLevel" = .{ .path = "/r/wt-2" } });
    try j.answer(.@"Op.RelocateRepository", .{ .@"Git.Status" = j.status(.{ .repository = "/r/wt-2" }) });
}

/// The fake git of the ordinary state behind a journey's core, and an arena for what a test reads.
const Fake = struct {
    git: world.World,
    arena: std.heap.ArenaAllocator,

    fn init(j: *journey.Journey) !Fake {
        return .{ .git = try .init(std.testing.allocator, j.core, null), .arena = .init(std.testing.allocator) };
    }

    fn deinit(fake: *Fake) void {
        fake.arena.deinit();
        fake.git.deinit();
    }
};

test "a change from outside spares the worktree a switch is opening" {
    const j = try journey.Journey.start(.{});
    defer j.destroy();
    var fake: Fake = try .init(j);
    defer fake.deinit();
    const git = &fake.git;
    const a = fake.arena.allocator();
    try switchToNewest(j);
    // The simulator hands the world the calls the runtime holds.
    try world_file.handCalls(git, j.rt.calls(a));
    try std.testing.expect(git.opening("/r/wt-2"));
    const removes = seedDrawing(removes_newest_worktree);
    // The same change in a world that holds no call removes it.
    var other: world.World = try .init(std.testing.allocator, j.core, null);
    defer other.deinit();
    var unheld: std.Random.DefaultPrng = .init(removes);
    try outside.changeOutside(&other, a, other.find(first_folder).?, unheld.random());
    try std.testing.expect(other.find("/r/wt-2") == null);
    var prng: std.Random.DefaultPrng = .init(removes);
    try outside.changeOutside(git, a, git.find(first_folder).?, prng.random());
    try std.testing.expect(git.find("/r/wt-2") != null);
    try j.answer(.@"Op.SwitchWorktree", .{ .@"State.Open" = {} });
    try std.testing.expectEqualStrings("/r/wt-2", j.app.workTree().?);
}

test "a change from outside spares the worktree a window shows, made in another working tree" {
    const j = try journey.Journey.start(.{});
    defer j.destroy();
    var fake: Fake = try .init(j);
    defer fake.deinit();
    const git = &fake.git;
    const a = fake.arena.allocator();
    // The window has the newest worktree of the ordinary state open, and no call is in flight.
    try switchToNewest(j);
    try j.answer(.@"Op.SwitchWorktree", .{ .@"State.Open" = {} });
    try world_file.handCalls(git, j.rt.calls(a));
    try std.testing.expect(!git.opening("/r/wt-2"));
    // A terminal in the main working tree, which another window shows, removes the newest
    // worktree while there are two: not the one this window shows.
    var prng: std.Random.DefaultPrng = .init(seedDrawing(removes_newest_worktree));
    try outside.changeOutside(git, a, git.find(first_folder).?, prng.random());
    try std.testing.expect(git.find("/r/wt-2") != null);
}

// A relocation leaves its window on the folder it saves, as a switch does: a change from outside
// that removed it while the saved state took it would leave the window on a folder that is gone.
test "a change from outside spares the worktree a relocation is opening" {
    const j = try journey.Journey.begin();
    defer j.destroy();
    var fake: Fake = try .init(j);
    defer fake.deinit();
    const git = &fake.git;
    const a = fake.arena.allocator();
    try locateAtNewest(j);
    try world_file.handCalls(git, j.rt.calls(a));
    try std.testing.expect(git.opening("/r/wt-2"));
    // A terminal in the main working tree removes the newest worktree while there are two.
    var prng: std.Random.DefaultPrng = .init(seedDrawing(removes_newest_worktree));
    try outside.changeOutside(git, a, git.find(first_folder).?, prng.random());
    try std.testing.expect(git.find("/r/wt-2") != null);
    try j.answer(.@"Op.RelocateRepository", .{ .@"State.Relocate" = {} });
    try std.testing.expectEqualStrings("/r/wt-2", j.app.workTree().?);
}

test "a change from outside names the tags gone that wait for a repository located at a worktree" {
    const j = try journey.Journey.begin();
    defer j.destroy();
    var fake: Fake = try .init(j);
    defer fake.deinit();
    const git = &fake.git;
    const a = fake.arena.allocator();
    try locateAtNewest(j);
    try j.answer(.@"Op.RelocateRepository", .{ .@"State.Relocate" = {} });
    try std.testing.expectEqualStrings("/r/wt-2", j.app.current.get().?);
    // Each tag of the worktree waits for a push of the repository the window knows it as.
    const repo = git.find("/r/wt-2").?;
    var tags: std.ArrayList([]const u8) = .empty;
    for (repo.git.tags.items) |tag| try tags.append(a, tag.name);
    try std.testing.expect(tags.items.len != 0);
    j.app.shared.setTagsWaiting("/r/wt-2", tags.items);
    // A terminal in it deletes a tag, and the status the watcher reads names it gone.
    var prng: std.Random.DefaultPrng = .init(seedDrawing(&.{ .{ .below = 18, .is = 17 }, .{ .below = 7, .is = 5 } }));
    const read = (try outside.disturb(git, a, prng.random())).notified.status;
    try std.testing.expectEqual(tags.items.len - 1, repo.git.tags.items.len);
    try std.testing.expectEqual(1, read.goneTags.len);
    try std.testing.expect(repo_file.refIn(repo.git.tags.items, read.goneTags[0]) == null);
}

test "a fetch told to stop is killed at a stage the seed draws: before it fetched, or after" {
    const j = try journey.Journey.start(.{});
    defer j.destroy();
    var fake: Fake = try .init(j);
    defer fake.deinit();
    const git = &fake.git;
    const a = fake.arena.allocator();
    const repo = git.find(first_folder).?;
    var prng: std.Random.DefaultPrng = .init(1);
    try outside.pushedElsewhere(git, outside.upstreamRemote(git, repo).?, "Pushed elsewhere", prng.random());
    const before = repo_file.trackingOf(repo.git, "main").?;
    var request: S.Rt.Request = .{
        .call = undefined,
        .request = undefined,
        .cancellable = true,
        .subject = .{ .repository = repo.path },
        .effect = .{ .@"Git.Fetch" = .{ .branch = "main" } },
        .stopping = true,
    };
    // Each try is drawn anew, as the session goes on; the first leaves nothing, a later one has
    // fetched, and each ends as killed.
    var killed_before: u32 = 0;
    for (0..64) |n| {
        git.version = n;
        var job: S.Job = .{ .request = &request, .told_to_stop = true };
        try std.testing.expectError(error.OpFailed, executor.execute(git, a, .@"Git.Fetch", &job));
        try std.testing.expectEqual(.Cancelled, job.failure.?.name);
        if (std.mem.eql(u8, repo_file.trackingOf(repo.git, "main").?, before)) killed_before += 1 else break;
    } else return error.NeverFetched;
    try std.testing.expect(killed_before != 0);
}

// Each script takes every step against the fake git, or fails naming the step it can't take
// and what was shown instead (test/scripts.zig).
test "every script takes its steps against the fake git" {
    var histories: world.Histories = .{};
    defer histories.deinit();
    const maker: world.Maker = .{ .histories = &histories };
    var failed = false;
    for (&world.Maker.scripts) |*script| {
        expectScriptOf(std.testing.allocator, &maker, script) catch |err| switch (err) {
            error.TestUnexpectedViolation => failed = true,
            else => return err,
        };
    }
    if (failed) return error.TestUnexpectedViolation;
}

/// Takes the steps of `script` against the fake git, on `gpa`, or fails, printing the step it
/// can't take and what was shown instead.
fn expectScript(gpa: Allocator, script: *const S.Script) !void {
    var histories: world.Histories = .{};
    defer histories.deinit();
    try expectScriptOf(gpa, &.{ .histories = &histories }, script);
}

/// `expectScript` with the worlds `maker` makes.
fn expectScriptOf(gpa: Allocator, maker: *const world.Maker, script: *const S.Script) !void {
    if (!uim.sim.Scheduled.supported) return error.SkipZigTest;
    const course = try S.courseScript(gpa, maker, script, 0, .{});
    defer course.deinit();
    if (course.problem) |problem| {
        std.debug.print("{s}\n", .{problem});
        return error.TestUnexpectedViolation;
    }
}

// A rebase stopped at an `edit` step holds a conflicted file, as a stash popped there leaves it,
// and its markers are edited out: the file resolved by hand is a change of a tracked file, which
// the continue would add and git would amend the commit stopped at with, so continuing is withheld
// for the changes, and the check of the world takes it so (docs/adr/index.md#0185).
test "a file resolved by hand at an edit stop withholds continuing for the changes" {
    const j = try journey.Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{
        .operation = .rebase,
        .editing = true,
        .changes = &.{ .{ .path = "app.js", .kind = .modified }, .{ .path = "notes.txt", .kind = .untracked } },
        .conflicts = &.{.{ .path = "app.js", .head = .modified, .incoming = .modified, .marked = 0 }},
    }) });
    j.send(.@"conflicts.view", {});
    const held = (try j.withheld(.@"operation.continue")).?;
    try std.testing.expectEqual(journey.M.reasonOf(.canContinue, .changesAtEditStop), held.reason);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var problems: uim.sim.Problems = .{ .arena = arena.allocator() };
    try world_file.checkContinueAtEdit(&j.windows()[0], j.app.st(), .english, &problems);
    for (problems.list.items) |problem| std.debug.print("{s}\n", .{problem});
    try std.testing.expectEqual(0, problems.list.items.len);
}

// Of the world alone. A newer call of an operation replaces one in flight of its working tree, a
// window's refresh its older one among them, and the outcome of the effect the replaced call waits
// for reaches nobody: a view may show what the newest read of the others answered, as the core got
// it.
test "a read of a call another replaced is shown nowhere, and the read before it may be" {
    const gpa = std.testing.allocator;
    const app = gitdesk_app.App.create(gpa, .every(world.started));
    defer app.destroy();
    var w: world.World = try .init(gpa, app, null);
    defer w.deinit();
    const tree = "/fake/work";
    const subject: gitdesk_app.t.Subject = .{ .repository = tree };
    const asked: gitdesk_app.t.HistoryPage = .{ .from = "refs/remotes/origin/main", .offset = 0, .limit = 50 };
    const key = world.World.readKey(tree, .{ .log = asked.from });
    const old: []const gitdesk_app.t.CommitInfo = &.{.{ .sha = "a", .summary = "Old", .pushed = true, .tags = &.{} }};
    const new: []const gitdesk_app.t.CommitInfo = &.{
        .{ .sha = "b", .summary = "New", .pushed = true, .tags = &.{} },
        old[0],
    };
    try world_file.heard(&w, .@"Git.Log", 1, subject, asked, .{ .commits = old, .total = 1 });
    try world_file.heard(&w, .@"Git.Log", 2, subject, asked, .{ .commits = new, .total = 2 });
    try std.testing.expectEqual(2, world_file.mayShow(&w, key).?[0].len);
    // The call of the newest read was replaced: the one before it is the newest the core got.
    try world_file.replaced(&w, 2);
    try std.testing.expectEqual(1, world_file.mayShow(&w, key).?[0].len);
    // A read of a replaced call that failed holds the view to nothing either; one the core got
    // does.
    try world_file.heard(&w, .@"Git.Log", 3, subject, asked, null);
    try world_file.replaced(&w, 3);
    try std.testing.expectEqual(1, world_file.mayShow(&w, key).?[0].len);
    try world_file.heard(&w, .@"Git.Log", 4, subject, asked, null);
    try std.testing.expectEqual(null, world_file.mayShow(&w, key));
}

// A worktree renamed is the same working tree in another folder, which the windows that show it
// follow, keeping the history of a branch not checked out they list: git's answers to the reads of
// it are of the worktree at its new folder.
test "the reads of a worktree moved are of it in its new folder" {
    const gpa = std.testing.allocator;
    const app = gitdesk_app.App.create(gpa, .every(world.started));
    defer app.destroy();
    var w: world.World = try .init(gpa, app, null);
    defer w.deinit();
    const main = try w.addEmpty("/fake/main");
    _ = try w.addWorktree(main, "/fake/wt-1", "topic");
    const asked: gitdesk_app.t.HistoryPage = .{ .from = "refs/remotes/origin/main", .offset = 0, .limit = 50 };
    const commits: []const gitdesk_app.t.CommitInfo = &.{.{ .sha = "a", .summary = "A", .pushed = true, .tags = &.{} }};
    const read: gitdesk_app.M.ResultOf(.@"Git.Log") = .{ .commits = commits, .total = 1 };
    try world_file.heard(&w, .@"Git.Log", 1, .{ .repository = "/fake/wt-1" }, asked, read);
    try w.moveWorktree(main, "/fake/wt-1", "/fake/topic");
    const moved = world.World.readKey("/fake/topic", .{ .log = asked.from });
    try std.testing.expectEqual(1, world_file.mayShow(&w, moved).?.len);
    const moved_key = world.World.readKey("/fake/wt-1", .{ .log = asked.from });
    try std.testing.expectEqual(0, world_file.mayShow(&w, moved_key).?.len);
}

// A file's history shown over a branch not checked out lists what the search found; Show All
// Commits lists the branch's commits again, as git gave them before the file's history: the
// property of a step holds the branch's list alone to its first page.
test "a file's history ended over a branch not checked out lists the branch as git gave it" {
    const script: S.Script = .{ .name = "a file's history ends over feature-x", .steps = &.{
        .settle,
        .{ .send = .{ .action = .@"area.select", .payload = .{ .AreaChoice = .{ .area = .history } } } },
        .settle,
        .{ .send = .{ .action = .@"branch.show", .payload = .{ .Branch = .{ .branch = "feature-x" } } } },
        .settle,
        .{ .send = .{ .action = .@"commit.select" } },
        .settle,
        .{ .send = .{ .action = .@"commitFile.select" } },
        .settle,
        .{ .send = .{ .action = .@"file.history" } },
        .settle,
        .{ .send = .{ .action = .@"fileHistory.end" } },
        .settle,
    } };
    try expectScript(std.testing.allocator, &script);
}

// The branch the history shows, renamed, is shown by its new name with the commits git gave it by
// its old one: the reads of a branch's history go with its rename.
test "a branch shown and renamed lists what git gave it by its old name" {
    const script: S.Script = .{ .name = "feature-x is shown and renamed", .steps = &.{
        .settle,
        .{ .send = .{ .action = .@"area.select", .payload = .{ .AreaChoice = .{ .area = .history } } } },
        .settle,
        .{ .send = .{ .action = .@"branch.show", .payload = .{ .Branch = .{ .branch = "feature-x" } } } },
        .settle,
        .{ .send = .{ .action = .@"branch.contextMenu", .payload = .{ .Branch = .{ .branch = "feature-x" } } } },
        .{ .send = .{ .action = .@"branch.rename.open" } },
        .{ .edit = .{ .fields = .{ .RenameBranchDialog = .{ .name = "renamed" } } } },
        .{ .send = .{ .action = .@"dialog.submit" } },
        .settle,
    } };
    try expectScript(std.testing.allocator, &script);
}

// One commit selected in a file's history shows the diff of that file, by the path the history
// gives it in that commit, and no list of the commit's files that would mark it selected.
test "a commit selected in a file's history shows the file's diff, which no list marks" {
    const script: S.Script = .{ .name = "a commit is selected in a file's history", .steps = &.{
        .settle,
        .{ .send = .{ .action = .@"area.select", .payload = .{ .AreaChoice = .{ .area = .history } } } },
        .settle,
        .{ .send = .{ .action = .@"commit.select" } },
        .settle,
        .{ .send = .{ .action = .@"commitFile.select" } },
        .settle,
        .{ .send = .{ .action = .@"file.history" } },
        .settle,
        .{ .send = .{ .action = .@"commit.select" } },
        .settle,
    } };
    try expectScript(std.testing.allocator, &script);
}

// A window reopened has a new model, with no notice and no sync that failed, though the model may
// be made where the one before it was: a sync of the issues behind a fetch fails, its notice says
// so, and a switch to the repository the window shows reopens it, on an allocator that hands the
// memory of the model freed to the next model it makes.
test "a window reopened where its model was owes no notice of a sync that failed before" {
    const script: S.Script = .{ .name = "a sync fails, and the window reopens on its repository", .steps = &.{
        .settle,
        .{ .send = .{ .action = .@"remote.primary", .window = .Repository } },
        .{ .effect = .{ .effect = .@"Git.Fetch" } },
        .{ .effect = .{ .effect = .@"Git.SyncIssues", .end = .{ .fail = .@"Issue.Changed" } } },
        .settle,
        .{ .send = .{ .action = .@"repositoryList.open", .window = .Repository } },
        .settle,
        .{ .send = .{
            .action = .@"repository.select",
            .window = .Repository,
            .payload = .{ .Repository = .{ .repository = first_folder } },
        } },
        .settle,
    } };
    try expectScript(std.heap.smp_allocator, &script);
}

// Edit Columns writes `.gitissuez`, a file of the working tree, which changes the repository's
// status: the window reads it after the write, so a status another window reads since is no newer
// than the one it holds. Here a new window adds the repository the first shows, and reads its
// status.
test "the columns written to .gitissuez leave the window no status from before the write" {
    const script: S.Script = .{ .name = "the columns are written, and another window adds the repository", .steps = &.{
        .settle,
        .{ .send = .{ .action = .@"area.select", .payload = .{ .AreaChoice = .{ .area = .issues } } } },
        .settle,
        .{ .send = .{ .action = .@"issues.columns.open", .window = .Repository } },
        .{ .send = .{ .action = .@"issues.columns.add", .window = .Repository } },
        .{ .send = .{ .action = .@"dialog.submit", .window = .Repository } },
        .settle,
        .{ .send = .{ .action = .@"window.new" } },
        .settle,
        .{ .send = .{ .action = .@"repository.addLocal.open", .window = .Repository } },
        .{ .edit = .{
            .fields = .{ .AddLocalRepositoryDialog = .{ .path = first_folder } },
            .window = .Repository,
        } },
        .{ .send = .{ .action = .@"dialog.submit", .window = .Repository } },
        .settle,
    } };
    try expectScript(std.heap.smp_allocator, &script);
}

// The files of a stash are read from its commit, and change nothing a status holds: a status read
// that fails after them is no read after a command, which the core would say is unread.
test "a status that fails after the files of a stash were read is no read after a command" {
    const script: S.Script = .{ .name = "the files of a stash are read, and a status fails", .steps = &.{
        .settle,
        .{ .send = .{ .action = .@"changes.stashAll", .window = .Repository } },
        .settle,
        .{ .send = .{ .action = .@"area.select", .payload = .{ .AreaChoice = .{ .area = .stash } } } },
        .{ .effect = .{ .effect = .@"Git.StashEntryFiles" } },
        .settle,
        .{ .send = .{ .action = .@"app.activated" } },
        .{ .effect = .{ .effect = .@"Git.Status", .end = .{ .fail = .@"Issue.WorkflowStateInvalid" } } },
        .settle,
    } };
    try expectScript(std.heap.smp_allocator, &script);
}

/// The window of the fake git's first repository asks before a commit of a file over 100 MiB.
fn asksOverLargeFile(
    a: std.mem.Allocator,
    w: *anyopaque,
    _: *S.Rt,
    shown: *const S.Rt.Shown,
) std.mem.Allocator.Error!?[]const u8 {
    const top = scripts.topOf(w, shown) orelse return scripts.noTop(w, shown);
    if (top.view != .ConfirmCommitLargeFilesDialog) return try scripts.shownInstead(a, top);
    return null;
}

// A commit reads the sizes of the files it takes before it changes anything, and asks before one
// over 100 MiB: the read changes nothing a status holds, so a status another window reads since is
// no newer than the one the window holds. Here a new window adds the repository the first shows,
// and reads its status.
test "a commit that asks before a file over 100 MiB leaves the window's status as new as any" {
    const script: S.Script = .{ .name = "a commit asks before a large file, a window adds its repository", .steps = &.{
        .settle,
        .{ .change = .as(world.Core.Change.large_file_saved) },
        .settle,
        .{ .edit = .{ .fields = .{ .CommitMessageForm = .{ .summary = "Add the footage" } }, .window = .Repository } },
        .{ .send = .{ .action = .@"commit.submit", .window = .Repository } },
        .settle,
        .{ .check = .{ .what = "the commit asks before the file over 100 MiB", .problem = asksOverLargeFile } },
        .{ .send = .{ .action = .@"window.new" } },
        .settle,
        .{ .send = .{ .action = .@"repository.addLocal.open", .window = .Repository } },
        .{ .edit = .{
            .fields = .{ .AddLocalRepositoryDialog = .{ .path = first_folder } },
            .window = .Repository,
        } },
        .{ .send = .{ .action = .@"dialog.submit", .window = .Repository } },
        .settle,
    } };
    try expectScript(std.heap.smp_allocator, &script);
}

// A window shows a linked worktree of the repository another window shows, as a repository of the
// list located at its folder, and the other window has switched to it: both show one working
// tree. A command in the one, a remote removed, writes the config the worktrees share, and the
// status it reads after it is the other's too, which the read covers for the watcher of either,
// also where the other window switches to the worktree after the command, and reads it.
test "a command in a working tree two windows show leaves neither a status from before it" {
    const script: S.Script = .{
        .name = "two windows show a worktree, and one removes a remote",
        .steps = &(two_windows_remove_origin ++ [_]S.Step{.settle}),
    };
    try expectScript(std.heap.smp_allocator, &script);
}

/// The first window switches to the worktree /r/wt-2, and a new window shows the repository of the
/// list whose folder is gone, located at that worktree: both show it, and the second submits the
/// removal of the remote origin.
const two_windows_remove_origin = [_]S.Step{
    .settle,
    .{ .send = .{
        .action = .@"worktree.select",
        .window = .Repository,
        .payload = .{ .Worktree = .{ .worktree = "/r/wt-2" } },
    } },
    .settle,
    .{ .change = .as(world.Core.Change.repository_gone) },
    .settle,
    .{ .send = .{ .action = .@"repositoryList.toggle", .window = .Repository } },
    .{ .send = .{
        .action = .@"repository.openInNewWindow",
        .window = .Repository,
        .payload = .{ .Repository = .{ .repository = "/work/other" } },
    } },
    .settle,
    // The folder picked is the newest repository of the world, the worktree the first window
    // shows.
    .{ .send = .{ .action = .@"missing.locate", .window = .Repository } },
    .settle,
    .{ .send = .{
        .action = .@"remote.remove.open",
        .window = .Repository,
        .payload = .{ .Remote = .{ .remote = "origin" } },
    } },
    .{ .send = .{ .action = .@"dialog.submit", .window = .Repository } },
};

/// The linked worktree /r/wt-1 is at /r/x, where its move failed.
fn movedToX(
    _: std.mem.Allocator,
    w: *anyopaque,
    _: *S.Rt,
    _: *const S.Rt.Shown,
) std.mem.Allocator.Error!?[]const u8 {
    if (scripts.coreOf(w).git.find("/r/x") == null) return "the world left /r/wt-1 where it was";
    return null;
}

// git renames the folder of a worktree it moves before it writes where it is now, and a write that
// fails leaves it moved: the window that shows it, whose status can't be read at its old folder,
// follows it to the new one.
test "a worktree whose move failed after its folder moved is followed to its new folder" {
    const script: S.Script = .{
        .name = "a worktree shown is moved, and git says it failed",
        // A seed whose world leaves the move done, as it draws whether it was.
        .seed = 8,
        .steps = &moved_failing,
    };
    try expectScript(std.heap.smp_allocator, &script);
}

/// The window shows the linked worktree /r/wt-1, which is renamed x, and git says the move failed,
/// having moved it.
const moved_failing = [_]S.Step{
    .settle,
    .{ .send = .{
        .action = .@"worktree.select",
        .window = .Repository,
        .payload = .{ .Worktree = .{ .worktree = "/r/wt-1" } },
    } },
    .settle,
    .{ .send = .{
        .action = .@"worktree.contextMenu",
        .window = .Repository,
        .payload = .{ .Worktree = .{ .worktree = "/r/wt-1" } },
    } },
    .{ .send = .{ .action = .@"worktree.rename.open", .window = .Repository } },
    .{ .edit = .{ .fields = .{ .RenameWorktreeDialog = .{ .name = "x" } }, .window = .Repository } },
    .{ .send = .{ .action = .@"dialog.submit", .window = .Repository } },
    .{ .effect = .{ .effect = .@"Git.WorktreeMove", .end = .{ .fail = .@"Git.Failed" } } },
    .{ .check = .{ .what = "the folder moved, though git said it failed", .problem = movedToX } },
    .settle,
};

// As above, two windows show one working tree, and a command in the one changes it; both reads of
// its status after it fail. The executors counted the read for the watcher of either, which reads
// nothing of the change: both windows say the status is unread.
test "a status that couldn't be read after a command is unread in each window on its working tree" {
    const script: S.Script = .{
        .name = "two windows show a worktree, and the status after a command in one fails",
        .steps = &(two_windows_remove_origin ++ [_]S.Step{
            .{ .effect = .{ .effect = .@"Git.RemoveRemote" } },
            .{ .effect = .{ .effect = .@"Git.Status", .end = .{ .fail = .@"Git.Failed" } } },
            .{ .effect = .{ .effect = .@"Git.Status", .end = .{ .fail = .@"Git.Failed" } } },
            .settle,
        }),
    };
    try expectScript(std.heap.smp_allocator, &script);
}

/// The runs the read view shows of the new issue's text: of a paragraph, the text typed as it was
/// typed, of an opaque block, which is Markdown, the same text as Markdown reads it, and of a
/// paragraph of the world's texts one after another with no space between, each as typed.
const typed_back = [_][]const gitdesk_app.t.Run{
    &.{.{ .text = "*marks* and `code`" }},
    &.{ .{ .text = "marks", .italic = true }, .{ .text = " and " }, .{ .text = "code", .code = true } },
    &.{
        .{ .text = "*marks* and `code`" },
        .{ .text = "Plain words", .italic = true },
        .{ .text = "Plain words", .code = true },
    },
};

/// The languages the sessions that read the issue back spoke.
var read_back_in: std.EnumSet(std.meta.Tag(world.Speaks)) = .empty;

/// The issue selected shows the runs of `typed_back`.
fn readBack(a: Allocator, ptr: *anyopaque, _: *S.Rt, shown: *const S.Rt.Shown) Allocator.Error!?[]const u8 {
    read_back_in.insert(std.meta.activeTag(scripts.coreOf(ptr).speaks));
    for (shown.windows) |*w| {
        const model = (w.top() orelse continue).modelOf(.IssuesView) orelse continue;
        const blocks = (model.issue orelse return "no issue is selected").document.blocks;
        if (blocks.len != typed_back.len) return try std.fmt.allocPrint(a, "its text has {d} blocks", .{blocks.len});
        for (blocks, typed_back, 0..) |block, runs, i| {
            const same = block.runs.len == runs.len and for (block.runs, runs) |got, want| {
                if (!std.mem.eql(u8, got.text, want.text) or got.italic != want.italic or got.code != want.code or
                    got.bold != want.bold) break false;
            } else true;
            if (!same) return try std.fmt.allocPrint(a, "block {d} reads back as {d} runs, the first \"{s}\"", .{
                i,
                block.runs.len,
                if (block.runs.len > 0) block.runs[0].text else "",
            });
        }
        return null;
    }
    return "no window shows the issues";
}

// An issue's text with Markdown's marks typed into a paragraph and into an opaque block reads back
// as typed and as Markdown reads it, in English and in German, whose session shows no English word
// but in what the world made: the opaque block's text is shown styled, its marks gone, and the
// runs of a paragraph joined, where one of the world's texts follows another with no space between.
test "a run's text with Markdown's marks reads back as typed, in English and in German" {
    var histories: world.Histories = .{};
    defer histories.deinit();
    var alone: world.EnglishAlone = try .init(std.testing.allocator);
    defer alone.deinit();
    const maker: world.Maker = .{ .histories = &histories, .alone = &alone };
    const typed = [_]gitdesk_app.t.Block{
        .{ .kind = .paragraph, .runs = &.{.{ .text = "*marks* and `code`" }} },
        .{ .kind = .@"opaque", .runs = &.{.{ .text = "*marks* and `code`" }} },
        .{ .kind = .paragraph, .runs = &.{
            .{ .text = "*marks* and `code`" },
            .{ .text = "Plain words", .italic = true },
            .{ .text = "Plain words", .strike = true, .code = true },
        } },
    };
    const steps = [_]S.Step{
        .settle,
        .{ .send = .{ .action = .@"area.select", .payload = .{ .AreaChoice = .{ .area = .issues } } } },
        .settle,
        .{ .send = .{ .action = .@"issue.new.open", .window = .Repository } },
        .{ .edit = .{ .fields = .{ .NewIssueDialog = .{ .title = "A", .description = .{ .blocks = &typed } } } } },
        .{ .send = .{ .action = .@"dialog.submit", .window = .Repository } },
        .settle,
        .{ .check = .{ .what = "the issue made reads back as typed", .problem = readBack } },
    };
    // The world's seed, which the script's draws, gives the session its language: of the scripts'
    // seeds that start on the first repository's changes, 0 speaks German and 2 English.
    read_back_in = .empty;
    for ([_]u64{ 0, 2 }) |seed| {
        const script: S.Script = .{ .name = "an issue is made of a text with marks", .seed = seed, .steps = &steps };
        expectScriptOf(std.heap.smp_allocator, &maker, &script) catch |err| {
            if (err == error.TestUnexpectedViolation) std.debug.print("at seed {d}\n", .{seed});
            return err;
        };
    }
    try std.testing.expect(read_back_in.contains(.english) and read_back_in.contains(.german));
}

// The graph lays the issues out with no columns, as the list does: only the board has a column per
// workflow state.
test "the issues laid out as a graph have none of the board's columns" {
    const script: S.Script = .{ .name = "the issues are laid out as a graph", .steps = &.{
        .settle,
        .{ .send = .{ .action = .@"area.select", .payload = .{ .AreaChoice = .{ .area = .issues } } } },
        .settle,
        .{ .send = .{
            .action = .@"issues.layout",
            .window = .Repository,
            .payload = .{ .IssuesLayoutChoice = .{ .issuesLayout = .graph } },
        } },
        .settle,
    } };
    try expectScript(std.heap.smp_allocator, &script);
}

test "an exploration keeps GitDesk's invariants and reaches every point but the accepted ones" {
    if (!uim.sim.Scheduled.supported) return error.SkipZigTest;
    // Under the thread sanitizer, which makes it seven times as slow, the exploration runs in
    // brief alone, in `test-fast`: its seeds on threads of their own are what the sanitizer sees.
    if (@import("builtin").sanitize_thread and !options.brief) return error.SkipZigTest;
    // The testing allocator records a stack trace with every allocation, which costs more than the
    // messages do. This one checks the same without the traces.
    var safe: std.heap.SafeAllocator = .init(std.heap.page_allocator, .{ .stack_trace_frames = 0 });
    defer std.testing.expectEqual(0, safe.deinit()) catch @panic("the exploration leaked");
    const gpa = safe.allocator();
    var histories: world.Histories = .{};
    defer histories.deinit();
    // A round speaks the language its world's seed gives it, and in German is held to its words
    // (`world.Maker.alone`).
    var alone: world.EnglishAlone = try .init(gpa);
    defer alone.deinit();
    const maker: world.Maker = .{ .histories = &histories, .alone = &alone };
    const of_day = try seedsOfDay(gpa, std.testing.io);
    defer if (of_day) |list| gpa.free(list);
    const explored = of_day orelse if (options.brief) brief_seeds else &fixed.seeds;
    // A round that ends at a violation, or at an assertion, leaves the file of its history in
    // zig-out/histories, `history-round-of-<seed>.jsonl`, with its turns and what each knew.
    const io = std.testing.io;
    var dir = try std.Io.Dir.cwd().createDirPathOpen(io, options.histories, .{});
    defer dir.close(io);
    var budget = if (options.brief) brief_budget else if (of_day != null) fixed.day_budget else fixed.budget;
    budget.keep = .{ .io = io, .dir = dir, .build = @import("gitdesk_build").build };
    const since: Since = .now();
    const found = try S.exploreScheduled(gpa, io, &maker, explored, budget);
    defer found.deinit();
    const ran: Ran = .of(found.coverage, since);
    // What each seed of the day reached, the seeds beside one that ended at a violation too.
    if (of_day != null) std.debug.print("{f}", .{Seeds{ .coverage = &found.coverage }});
    if (found.violation) |v| {
        try report(gpa, &maker, v);
        // Each later seed that ended at a violation too, with its problem, the call that runs its
        // round again and the file of its history.
        var others: std.Io.Writer.Allocating = .init(gpa);
        defer others.deinit();
        try found.writeOthers(&others.writer);
        std.debug.print("{s}", .{others.written()});
        // At the fixed seeds, `-Dthin` goes on to print what the seeds reached, the seed that
        // ended at the violation up to its round, and fails after it.
        if (options.thin == null or of_day != null) return error.TestUnexpectedViolation;
    }
    if (options.brief) return;

    // Seeds other than the fixed ones are held to the invariants alone. What they missed is
    // printed.
    if (of_day != null) {
        std.debug.print("{d} of {d} points reached, in {d} rounds; {d} ms, {d} ms of CPU\n", .{
            found.coverage.reached.len,
            S.points.len,
            ran.rounds,
            ran.wall,
            ran.cpu,
        });
        std.debug.print("missed:\n", .{});
        for (found.coverage.missed) |p| std.debug.print("    {f},\n", .{p});
        if (options.thin) |fewer_than| std.debug.print("{f}", .{Thin{
            .coverage = &found.coverage,
            .fewer_than = fewer_than,
            .seeds = explored.len,
        }});
        return;
    }

    // What the journeys reach, beside the exploration.
    var by_journeys: S.PointSet = .{};
    const journeys = try journey.reachAll(&by_journeys);
    var journeys_alone: usize = 0;
    for (found.coverage.missed) |p| journeys_alone += @intFromBool(by_journeys.has(p));
    std.debug.print("{d} journeys reach {d} points; {d} of them no round reached\n", .{
        journeys,
        by_journeys.count(),
        journeys_alone,
    });

    if (options.thin) |fewer_than| {
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        const w = &out.writer;
        try w.print("{f}{f}", .{
            Thin{ .coverage = &found.coverage, .fewer_than = fewer_than, .seeds = explored.len },
            Seeds{ .coverage = &found.coverage },
        });
        try w.print("points by kind: of the machine / reached\n", .{});
        const machine_kinds = world.countKinds(&world.all_points);
        for (world.kinds, machine_kinds, world.countKinds(&ran.reached)) |kind, has, reached| {
            if (has != 0) try w.print("  {t}: {d} / {d}\n", .{ kind, has, reached });
        }
        try w.print("  all: {d} / {d}\n", .{ S.points.len, ran.reached.count() });
        try w.print("rounds: {d}; wall: {d} ms; CPU: {d} ms; memory at its peak: {d} MiB\n", .{
            ran.rounds,
            ran.wall,
            ran.cpu,
            peakMemory() / (1024 * 1024),
        });
        // What the sessions through the host are read against (test/hosted_simulation_test.zig).
        for (found.coverage.missed) |p| try w.print("  not reached by the exploration: {f}\n", .{p});
        try w.print("points the journeys alone reach:\n", .{});
        for (found.coverage.missed) |p| if (by_journeys.has(p)) {
            try w.print("    {f},\n", .{p});
        };
        std.debug.print("{s}", .{out.written()});
    }

    var wrong = false;
    // A point a round missed is reached where a journey reached it. Where none did, a journey that
    // reaches it is written, or the fake git is made to reach it, or the maker names it in its
    // `never` where no round can.
    for (found.coverage.missed) |p| if (!by_journeys.has(p)) {
        if (!wrong) std.debug.print(
            "no round and no journey reached these points: write a journey that reaches each, or " ++
                "name it in the maker's `never` where no round can (test/gitdesk_world.zig)\n",
            .{},
        );
        wrong = true;
        std.debug.print("    {f},\n", .{p});
    };
    // The list of the points the rounds alone reach, which `test-fast` holds the journeys beside
    // (test/rounds_alone.zig), names only points a round reached here.
    var listed_wrong = false;
    for (&@import("rounds_alone.zig").points) |p| if (!ran.reached.has(p)) {
        if (!listed_wrong) std.debug.print(
            "test/rounds_alone.zig lists points no round reached: take each out of it, and write a " ++
                "journey that reaches it or name it in the maker's `never` where no round can\n",
            .{},
        );
        listed_wrong = true;
        wrong = true;
        std.debug.print("    {f},\n", .{p});
    };
    if (found.violation != null) return error.TestUnexpectedViolation;
    if (wrong) {
        std.debug.print("{d} points, {d} reached\n", .{ S.points.len, found.coverage.reached.len });
        return error.TestUnexpectedCoverage;
    }
}
