//! gitdesk-build-name: prints, as a Zig file, the build GitDesk is made from: the commit
//! `git rev-parse --short HEAD` names, with `+changes` where `git status --porcelain` lists a
//! change, or none where git can't say, as outside a repository
//! ([ADR 0281](../docs/adr/0281-a-log-names-the-build-it-was-recorded-on.md)), and beside it how
//! the build a log was recorded on stands to the one that replays it, `Builds`:
//!
//!     pub const build: ?[]const u8 = "69a82c9d+changes";
//!     pub const Builds = enum { same, same_commit, other, unnamed, ... };
//!
//! `build.zig` runs it in the repository's folder at every build, and the core, the replay, the
//! debug window and the simulation import what it prints as `gitdesk_build`: the first line of a
//! log, and the head of a history the simulator keeps, name the build, and the replay and the
//! debug window say by `Builds` whether a message whose check differs was led otherwise by a
//! change between two builds or by a fault.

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
    \\};
    \\
;

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;
    var buffer: [256]u8 = undefined;
    var out = std.Io.File.stdout().writer(io, &buffer);
    const w = &out.interface;
    if (try git(gpa, io, &.{ "git", "rev-parse", "--short", "HEAD" })) |commit| {
        defer gpa.free(commit);
        const status = try git(gpa, io, &.{ "git", "status", "--porcelain" });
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
