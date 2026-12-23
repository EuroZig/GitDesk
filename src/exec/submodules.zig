//! The executors of submodules: one updated from its row's menu, and those a checkout and a pull
//! bring along and a discard sets back to the commits the repository records for them, as GitHub
//! Desktop and `git pull --recurse-submodules` do (docs/decisions.md). Each runs in the working tree of its
//! call; what a checkout and a pull run does nothing where the working tree has no `.gitmodules`.
//! git may clone a submodule or fetch its commits from its remote on the way, so a failure is the
//! remote's (`Run.talk`).

const std = @import("std");
const Io = std.Io;
const git = @import("git.zig");
const shared = @import("shared.zig");
const Work = @import("work.zig").Work;
const t = shared.t;
const Run = git.Run;

/// How the submodules are brought to the commits recorded, and those within them so too.
pub const Update = enum {
    /// Those not initialized are cloned, then each checks out the commit recorded: after a
    /// checkout, as GitHub Desktop's `updateSubmodulesAfterOperation` runs it.
    init,
    /// Those initialized check out the commit recorded: after a pull that merged, as
    /// `git pull --recurse-submodules` does.
    checkout,
    /// Those initialized have their own commits rebased onto the commit recorded: after a pull
    /// that rebased, as `git pull --recurse-submodules` does.
    rebase,
};

/// Brings the submodules of the working tree `r` runs in to the commits recorded, as `how` says.
pub fn bringAlong(r: *Run, how: Update) git.Error!void {
    if (!try hasSubmodules(r)) return;
    const mode = switch (how) {
        .init => "--init",
        .checkout => "--checkout",
        .rebase => "--rebase",
    };
    _ = try r.talk(&.{ "submodule", "update", "--recursive", mode });
}

/// Checks out in the submodules of the working tree `r` runs in, those within them too, the commit
/// recorded, throwing away the changes of their working trees, after a discard, as GitHub Desktop's
/// `resetSubmodulePaths` runs it: those of `paths`, or all of them, in one command. `paths` may be
/// very many, so only those the index has as submodules are named to git, as arguments: few are. A
/// path that is no submodule, and one not initialized, are left as they are, as git does. git
/// fetches a commit recorded that a submodule lacks from its remote (`test/exec_test.zig`,
/// "discarding a submodule's change checks out the commit recorded in it").
pub fn reset(r: *Run, paths: ?[]const []const u8) git.Error!void {
    if (!try hasSubmodules(r)) return;
    const some = paths orelse {
        _ = try r.talk(&.{ "submodule", "update", "--recursive", "--force" });
        return;
    };
    var args: std.ArrayList([]const u8) = .empty;
    try args.appendSlice(r.arena, &.{ git.literal, "submodule", "update", "--recursive", "--force", "--" });
    const named = args.items.len;
    for (try parseGitlinks(r.arena, try r.out(&gitlink_args))) |submodule| {
        for (some) |path| {
            if (std.mem.eql(u8, path, submodule.path)) break;
        } else continue;
        try args.append(r.arena, submodule.path);
    }
    if (args.items.len != named) _ = try r.talk(args.items);
}

/// The entries of the index, each its mode, its object, its stage, a tab and its path, ended by a
/// NUL: those of mode 160000 are the submodules of the working tree, those within them left out.
pub const gitlink_args = [_][]const u8{ "ls-files", "--stage", "-z" };

/// Reads the index as `git ls-files --stage -z` prints it, an entry per NUL: its mode, its object
/// and its stage, each before a space but the last, which a tab ends, then its path. Of the
/// entries of mode 160000, the submodules, it keeps each path once: of stage 0 current, at the
/// commit recorded, and of a stage of a conflict conflicted, at no commit, as `git submodule
/// status` names it.
pub fn parseGitlinks(a: std.mem.Allocator, text: []const u8) std.mem.Allocator.Error![]t.SubmoduleInfo {
    const no_commit = comptime @as([64]u8, @splat('0'));
    var out: std.ArrayList(t.SubmoduleInfo) = .empty;
    var entries = std.mem.splitScalar(u8, text, 0);
    while (entries.next()) |entry| {
        const tab = std.mem.findScalar(u8, entry, '\t') orelse continue;
        const path = entry[tab + 1 ..];
        var fields = std.mem.splitScalar(u8, entry[0..tab], ' ');
        if (!std.mem.eql(u8, fields.first(), "160000")) continue;
        const sha = fields.next() orelse continue;
        const stage = fields.next() orelse continue;
        if (path.len == 0 or sha.len == 0 or sha.len > no_commit.len) continue;
        if (std.mem.eql(u8, stage, "0")) {
            try out.append(a, .{ .path = path, .sha = sha, .state = .current });
            continue;
        }
        // The stages of a path follow each other.
        if (out.items.len != 0 and std.mem.eql(u8, out.items[out.items.len - 1].path, path)) continue;
        try out.append(a, .{ .path = path, .sha = no_commit[0..sha.len], .state = .conflicted });
    }
    return out.items;
}

test "the submodules are the gitlinks of the index, with their commit and their path, each once" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = "100644 2050364442c298b25c382ec0990a86a8410c266f 0\t.gitmodules\x00" ++
        "160000 1eaabe341eaabe341eaabe341eaabe341eaabe34 0\tlibs/core\x00" ++
        "160000 c7d07562c7d07562c7d07562c7d07562c7d07562 0\tvendor/new\nline (x)\x00" ++
        "100644 4e99f16a4e99f16a4e99f16a4e99f16a4e99f16a 1\ttorn\x00" ++
        "160000 5f5f5f5f5f5f5f5f5f5f5f5f5f5f5f5f5f5f5f5f 2\ttorn\x00" ++
        "160000 6a6a6a6a6a6a6a6a6a6a6a6a6a6a6a6a6a6a6a6a 3\ttorn\x00" ++
        "120000 7b7b7b7b7b7b7b7b7b7b7b7b7b7b7b7b7b7b7b7b 0\tlink\x00";
    const listed = try parseGitlinks(a, text);
    try std.testing.expectEqual(3, listed.len);
    try std.testing.expectEqualStrings("libs/core", listed[0].path);
    try std.testing.expectEqualStrings("1eaabe341eaabe341eaabe341eaabe341eaabe34", listed[0].sha);
    try std.testing.expectEqual(.current, listed[0].state);
    // A path is whole, whatever it holds.
    try std.testing.expectEqualStrings("vendor/new\nline (x)", listed[1].path);
    // A conflicted one is listed once, at no commit.
    try std.testing.expectEqualStrings("torn", listed[2].path);
    try std.testing.expectEqual(.conflicted, listed[2].state);
    try std.testing.expectEqualStrings(&@as([40]u8, @splat('0')), listed[2].sha);
}

/// Updates the submodule at `request.path` of the working tree of the call's subject: cloned where
/// it is not initialized, then at the commit recorded, and so those within it. A path is given to
/// git after `--`, so none is read as an option; one that is no submodule, as one removed since
/// the menu opened, updates nothing, as git does.
pub fn update(work: *Work, request: t.SubmoduleUpdateRequest) !void {
    try work.inSubject();
    work.watch();
    _ = try work.run.talk(&.{ "submodule", "update", "--init", "--recursive", "--progress", "--", request.path });
}

/// Adds the repository at `request.url` as a submodule at `request.path` of the working tree of the
/// call's subject: git clones it there, and stages it and `.gitmodules`. A path of a submodule
/// removed before has its repository in `.git/modules` still, and git refuses it, with its words:
/// `--force`, which would take that repository whatever URL is given, is not passed.
pub fn add(work: *Work, request: t.SubmoduleAddRequest) !void {
    try work.inSubject();
    work.watch();
    _ = try work.run.talk(&.{ "submodule", "add", "--progress", "--", request.url, request.path });
}

/// Removes the submodule at `request.path` from the working tree of the call's subject: git
/// deinitializes it, which deletes its folder's files, and removes it from the index and
/// `.gitmodules`, staged. Its repository stays in `.git/modules`.
pub fn remove(work: *Work, request: t.SubmoduleRemoveRequest) !void {
    try work.inSubject();
    work.watch();
    _ = try work.run.out(&.{ "submodule", "deinit", "--force", "--quiet", "--", request.path });
    _ = try work.run.out(&.{ "rm", "--force", "--quiet", "--", request.path });
}

/// Whether the working tree `r` runs in has a `.gitmodules` at its top.
pub fn hasSubmodules(r: *Run) git.Error!bool {
    Io.Dir.cwd().access(r.io, try r.absolute(".gitmodules"), .{}) catch |e| return switch (e) {
        error.Canceled => error.Canceled,
        else => false,
    };
    return true;
}
