//! git's stack of stashes read into its entries, every one of them, newest first
//! (docs/adr/0309-every-stash-of-the-repository-is-listed.md). A stash GitDesk or GitHub Desktop
//! made is of the branch it was made on, which its message names with GitHub Desktop's marker,
//! `!!GitHub_Desktop<branch>`; a branch's stash is the newest entry with the marker of its name,
//! and an entry without the marker is no branch's
//! (docs/adr/0247-a-stash-is-of-the-branch-it-was-made-on-as-github-desktop-marks-it.md).

const std = @import("std");
const Allocator = std.mem.Allocator;
const t = @import("shared.zig").t;

const Entry = t.StashEntry;

/// What GitHub Desktop writes before the branch, in `<` and `>`, into the message of a stash it
/// makes: `createDesktopStashMessage` in `app/src/lib/git/stash.ts` of `desktop/desktop`.
const marker = "!!GitHub_Desktop";

/// The message of a stash of `branch`.
pub fn messageOf(a: Allocator, branch: []const u8) Allocator.Error![]const u8 {
    return a.print(marker ++ "<{s}>", .{branch});
}

/// The branch the reflog message of a stash names with the marker, as GitHub Desktop reads it
/// (`/!!GitHub_Desktop<(.+)>$/`): from after the first marker to the `>` that ends the message.
/// Null for a message without the marker or without a branch in it.
fn branchOf(message: []const u8) ?[]const u8 {
    const opening = marker ++ "<";
    const at = std.mem.find(u8, message, opening) orelse return null;
    const rest = message[at + opening.len ..];
    if (rest.len < 2 or rest[rest.len - 1] != '>') return null;
    const branch = rest[0 .. rest.len - 1];
    if (std.mem.findScalar(u8, branch, '\n') != null) return null;
    return branch;
}

/// What git writes before the branch a stash was made on in its reflog message: `On ` before the
/// message it was made with, `WIP on ` before the commit it was made on.
const made_on = [_][]const u8{ "On ", "WIP on " };

/// What git writes for the branch of a stash made on a detached HEAD.
const no_branch = "(no branch)";

/// The branch and the message of a stash whose reflog message is `logged`. A marked one is its
/// marker's branch's, and has no message; another's branch is the one git names before `: `,
/// none for `(no branch)`, and its message what follows. A message git didn't write, as one
/// `git stash store -m` was given, names no branch and is the message whole.
fn read(logged: []const u8) struct { branch: ?[]const u8, message: ?[]const u8 } {
    if (branchOf(logged)) |branch| return .{ .branch = branch, .message = null };
    for (made_on) |prefix| {
        const rest = std.mem.cutPrefix(u8, logged, prefix) orelse continue;
        // A branch's name holds no `:`, which git refuses in a ref.
        const branch, const message = std.mem.cut(u8, rest, ": ") orelse continue;
        const named = if (std.mem.eql(u8, branch, no_branch)) null else branch;
        return .{ .branch = named, .message = message };
    }
    return .{ .branch = null, .message = logged };
}

/// The entries of git's stack of stashes, their commit's dates and their reflog messages, newest
/// first: four fields that NUL ends each, which no message holds.
pub const list_args = [_][]const u8{
    "log",                              "-g",               "-z",         "--no-color", "--no-show-signature",
    "--format=%gD%x00%H%x00%ct%x00%gs", "--end-of-options", "refs/stash", "--",
};

/// Reads the output of `list_args` into every entry of the stack, newest first. The newest marked
/// entry of `current`, the branch checked out, is its stash, `ofBranch`; none is while `current`
/// is null.
pub fn parseEntries(a: Allocator, text: []const u8, current: ?[]const u8) Allocator.Error![]const Entry {
    var list: std.ArrayList(Entry) = .empty;
    var marked = false;
    var fields = std.mem.splitScalar(u8, text, 0);
    while (fields.next()) |place| {
        const sha = fields.next() orelse break;
        const date = fields.next() orelse break;
        const logged = fields.next() orelse break;
        const trimmed = std.mem.trimStart(u8, place, "\r\n");
        if (trimmed.len == 0) continue;
        const said = read(logged);
        const of_branch = !marked and said.message == null and current != null and
            std.mem.eql(u8, said.branch.?, current.?);
        marked = marked or of_branch;
        try list.append(a, .{
            .sha = sha,
            .place = trimmed,
            .message = said.message,
            .branch = said.branch,
            .date = std.fmt.parseInt(i64, date, 10) catch 0,
            .ofBranch = of_branch,
        });
    }
    return list.items;
}

/// The stash of `branch` among `listed`: the newest entry with the marker of its name, null where
/// it has none.
pub fn ofBranch(listed: []const Entry, branch: []const u8) ?Entry {
    for (listed) |entry| {
        if (entry.message == null and std.mem.eql(u8, entry.branch.?, branch)) return entry;
    }
    return null;
}

/// The entry whose commit is `sha` among `listed`.
pub fn bySha(listed: []const Entry, sha: []const u8) ?Entry {
    for (listed) |entry| if (std.mem.eql(u8, entry.sha, sha)) return entry;
    return null;
}

test "a stash names its branch with GitHub Desktop's marker, and one without it names none" {
    try std.testing.expectEqualStrings("main", branchOf("On main: !!GitHub_Desktop<main>").?);
    try std.testing.expectEqualStrings("feature/x", branchOf("!!GitHub_Desktop<feature/x>").?);
    // The branch ends at the `>` that ends the message, one in the name too.
    try std.testing.expectEqualStrings("a>b", branchOf("On a>b: !!GitHub_Desktop<a>b>").?);
    try std.testing.expectEqual(null, branchOf("WIP on main: 1234567 Add a"));
    try std.testing.expectEqual(null, branchOf("On main: GitDesk"));
    try std.testing.expectEqual(null, branchOf("On main: !!GitHub_Desktop<>"));
    try std.testing.expectEqual(null, branchOf("On main: !!GitHub_Desktop<main> and more"));
}

test "every entry of the stack is listed, newest first, with its message, branch and date" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const text = "refs/stash@{0}\x00a1\x00100\x00On (no branch): x\x00" ++
        "\nrefs/stash@{1}\x00b2\x00200\x00On main: !!GitHub_Desktop<main>\x00" ++
        "\nrefs/stash@{2}\x00c3\x00300\x00WIP on main: 1234567 Add a: and b\x00" ++
        "\nrefs/stash@{3}\x00d4\x00400\x00On main: !!GitHub_Desktop<main>\x00" ++
        "\nrefs/stash@{4}\x00e5\x00500\x00On topic: Draft the menu\x00" ++
        "\nrefs/stash@{5}\x00f6\x00600\x00WIP on (no branch): 7654321 Add b\x00" ++
        "\nrefs/stash@{6}\x00a7\x00700\x00stored by hand\x00" ++
        "\nrefs/stash@{7}\x00b8\x00800\x00On topic: !!GitHub_Desktop<topic>\x00";
    const listed = try parseEntries(arena.allocator(), text, "main");
    try std.testing.expectEqual(8, listed.len);
    const Seen = struct { place: []const u8, message: ?[]const u8, branch: ?[]const u8, date: i64, of: bool };
    const seen = [_]Seen{
        .{ .place = "refs/stash@{0}", .message = "x", .branch = null, .date = 100, .of = false },
        .{ .place = "refs/stash@{1}", .message = null, .branch = "main", .date = 200, .of = true },
        .{ .place = "refs/stash@{2}", .message = "1234567 Add a: and b", .branch = "main", .date = 300, .of = false },
        .{ .place = "refs/stash@{3}", .message = null, .branch = "main", .date = 400, .of = false },
        .{ .place = "refs/stash@{4}", .message = "Draft the menu", .branch = "topic", .date = 500, .of = false },
        .{ .place = "refs/stash@{5}", .message = "7654321 Add b", .branch = null, .date = 600, .of = false },
        .{ .place = "refs/stash@{6}", .message = "stored by hand", .branch = null, .date = 700, .of = false },
        .{ .place = "refs/stash@{7}", .message = null, .branch = "topic", .date = 800, .of = false },
    };
    for (seen, listed) |want, entry| {
        try std.testing.expectEqualStrings(want.place, entry.place);
        try std.testing.expectEqualDeep(want.message, entry.message);
        try std.testing.expectEqualDeep(want.branch, entry.branch);
        try std.testing.expectEqual(want.date, entry.date);
        try std.testing.expectEqual(want.of, entry.ofBranch);
    }
    try std.testing.expectEqualStrings("b2", listed[1].sha);

    // A branch's stash is its newest marked entry; one git made on it without the marker is not.
    try std.testing.expectEqualStrings("refs/stash@{1}", ofBranch(listed, "main").?.place);
    try std.testing.expectEqualStrings("refs/stash@{7}", ofBranch(listed, "topic").?.place);
    try std.testing.expectEqual(null, ofBranch(listed, "other"));
    try std.testing.expectEqualStrings("refs/stash@{4}", bySha(listed, "e5").?.place);

    // Off a branch, none is the branch's.
    for (try parseEntries(arena.allocator(), text, null)) |entry| try std.testing.expect(!entry.ofBranch);
}
