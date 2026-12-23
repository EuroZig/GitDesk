//! gitdesk-build-name: prints, as a Zig file, the build GitDesk is made from: the commit
//! `git rev-parse --short HEAD` names, with `+changes` where `git status --porcelain` lists a
//! change, or none where git can't say, as outside a repository
//! ([ADR 0281](../docs/adr/0281-a-log-names-the-build-it-was-recorded-on.md)), and beside it how
//! the build a log was recorded on stands to the one that replays it, `Builds`:
//!
//!     pub const build: ?[]const u8 = "69a82c9d+changes";
//!     pub const Builds = enum { same, same_commit, other, unnamed, ... };
//!
//! `build.zig` runs it at every build with the repository's folder, as an absolute path, its one
//! argument, and asks git there; the core, the replay, the debug window and the simulation
//! import what it prints as `gitdesk_build`: the first line of a log, and the head of a history
//! the simulator keeps, name the build, and the replay and the debug window say by `Builds`
//! whether a message whose check differs was led otherwise by a change between two builds or by
//! a fault, each in the words the file holds beside it: the verdict, the name of a build that
//! names none, the sentence of the two builds with the verdict, and the part of the check that
//! differs.

const std = @import("std");
const Allocator = std.mem.Allocator;

/// What the build of a commit with uncommitted changes ends in.
const changes = "+changes";

/// What follows the build in the file printed: `Builds`, and the end of a build with changes it
/// tells by.
const builds =
    \\
    \\const std = @import("std");
    \\
    \\/// What the build of a commit with uncommitted changes ends in.
    \\const changes = "
++ changes ++
    \\";
    \\
    \\/// How the build a log was recorded on stands to the one that replays it.
    \\pub const Builds = enum {
    \\    /// The same commit, without changes: a message that differs is a fault.
    \\    same,
    \\    /// The same commit, each with uncommitted changes, which may differ.
    \\    same_commit,
    \\    /// Another build, or one that names none replays: a change between the two may lead a
    \\    /// message otherwise.
    \\    other,
    \\    /// The log names none.
    \\    unnamed,
    \\
    \\    /// How the build `recorded` stands to `replayed`, each null where it names none.
    \\    pub fn of(recorded: ?[]const u8, replayed: ?[]const u8) Builds {
    \\        const r = recorded orelse return .unnamed;
    \\        const p = replayed orelse return .other;
    \\        if (!std.mem.eql(u8, r, p)) return .other;
    \\        return if (std.mem.endsWith(u8, r, changes)) .same_commit else .same;
    \\    }
    \\
    \\    /// What the builds say of a message whose check differs: whether a change between them or a
    \\    /// fault led it otherwise.
    \\    pub fn verdict(builds: Builds) []const u8 {
    \\        return switch (builds) {
    \\            .same => "the app decided by something the log does not hold, which is a fault",
    \\            .same_commit => "their uncommitted changes may differ, so a change between them or a fault",
    \\            .other => "a change between them may lead this message otherwise",
    \\            .unnamed => "a change of the code since, or a fault",
    \\        };
    \\    }
    \\};
    \\
    \\/// The build `named` names, as a report words it: "one that names none" where it is null.
    \\pub fn name(named: ?[]const u8) []const u8 {
    \\    return named orelse "one that names none";
    \\}
    \\
    \\/// Where a message whose check differs was recorded and replayed, by the builds `recorded` and
    \\/// `replayed`, each null where it names none, and what they say of it, `Builds.verdict`: a
    \\/// sentence that starts in lower case.
    \\pub fn stands(w: *std.Io.Writer, recorded: ?[]const u8, replayed: ?[]const u8) std.Io.Writer.Error!void {
    \\    const builds: Builds = .of(recorded, replayed);
    \\    switch (builds) {
    \\        .same, .same_commit => try w.print("recorded and replayed on build {s}", .{recorded.?}),
    \\        .other => try w.print("recorded on build {s}, replayed on {s}", .{ recorded.?, name(replayed) }),
    \\        .unnamed => try w.print("the log names no build it was recorded on, replayed on {s}", .{
    \\            name(replayed),
    \\        }),
    \\    }
    \\    try w.print(": {s}", .{builds.verdict()});
    \\}
    \\
    \\/// The part of a message's check that differs, `uim.message_log.Part`, in words.
    \\pub fn partWords(part: anytype) []const u8 {
    \\    return switch (part) {
    \\        .event => "the event it led to",
    \\        .effects => "the effects it asked for",
    \\        .sources => "the runs of sources it turned on and off",
    \\    };
    \\}
    \\
;

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len != 2) std.process.fatal("usage: gitdesk-build-name <repository folder>", .{});
    const root = args[1];
    var buffer: [256]u8 = undefined;
    var out = std.Io.File.stdout().writer(io, &buffer);
    const w = &out.interface;
    if (try git(gpa, io, &.{ "git", "-C", root, "rev-parse", "--short", "HEAD" })) |commit| {
        defer gpa.free(commit);
        const status = try git(gpa, io, &.{ "git", "-C", root, "status", "--porcelain" });
        defer if (status) |text| gpa.free(text);
        const changed = if (status) |text| text.len != 0 else false;
        try w.print("pub const build: ?[]const u8 = \"{s}{s}\";\n", .{
            std.mem.trimEnd(u8, commit, "\r\n"),
            if (changed) changes else "",
        });
    } else try w.writeAll("pub const build: ?[]const u8 = null;\n");
    try w.writeAll(builds);
    try w.flush();
}

/// What git printed for `argv`, null where it could not be run or failed.
fn git(gpa: Allocator, io: std.Io, argv: []const []const u8) Allocator.Error!?[]u8 {
    const result = std.process.run(gpa, io, .{ .argv = argv }) catch |err| switch (err) {
        error.OutOfMemory => return error.OutOfMemory,
        else => return null,
    };
    gpa.free(result.stderr);
    if (result.term == .exited and result.term.exited == 0) return result.stdout;
    gpa.free(result.stdout);
    return null;
}
