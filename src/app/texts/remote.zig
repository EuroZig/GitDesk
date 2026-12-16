//! The words of the remote's button: its title, its help, its counts and
//! the menu under it. Their words in each language are in `src/words/en/remote.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../../app.zig");
const M = core.M;
const t = core.t;
const must = uim.must;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const count = words.count;
const Language = t.Language;

/// The title of the remote's button: what a click does with the remote `remote`, named where it
/// is known, or what the call of `busy` that runs does, with the remote it talks to.
pub fn remoteButton(
    a: Allocator,
    language: Language,
    action: t.RemoteAction,
    busy: ?M.Operation,
    remote: ?[]const u8,
) []const u8 {
    if (busy) |op| return switch (op) {
        .@"Op.Fetch", .@"Op.FetchRemote" => named(a, language, .fetching_remote, .fetching, remote),
        .@"Op.FetchAllRemotes" => plain(language, .fetching_all_remotes),
        .@"Op.Pull", .@"Op.StashAndPull" => named(a, language, .pulling_remote, .pulling, remote),
        .@"Op.Push", .@"Op.ForcePush", .@"Op.PushBranch" => named(a, language, .pushing_to_remote, .pushing_to, remote),
        .@"Op.PublishBranch", .@"Op.SaveRepositorySettings" => plain(language, .publishing_branch),
        .@"Op.CloneRepository" => plain(language, .cloning_a_repository),
        else => plain(language, .working),
    };
    return switch (action) {
        .addRemote => plain(language, .add_remote_button),
        .publish => plain(language, .publish_branch_button),
        .push => named(a, language, .push_remote, .push_button, remote),
        .pull => named(a, language, .pull_remote, .pull_button, remote),
        .fetch => named(a, language, .fetch_remote, .fetch_button, remote),
    };
}

/// What a push takes to the remote: the commits ahead of it, and the tags made in GitDesk that
/// wait for it (docs/adr/0253-a-tag-made-in-gitdesk-waits-for-the-next-push.md).
pub const Ahead = struct {
    commits: u32,
    tags: u32 = 0,
};

/// What a click on the remote's button does, as its help, with the commits and the tags it moves
/// and the remote `remote`, named where it is known: "Push 2 commits and 1 tag to origin", "Push 1
/// tag to origin", "Fetch the latest changes from origin"; "Hang on…" while a call of the remote
/// runs, whose title says which, as GitHub Desktop's button says then.
pub fn remoteHelp(
    a: Allocator,
    language: Language,
    action: t.RemoteAction,
    busy: bool,
    ahead: Ahead,
    behind: u32,
    remote: ?[]const u8,
) []const u8 {
    if (busy) return plain(language, .hang_on);
    const name = remote orelse plain(language, .the_remote);
    return switch (action) {
        .addRemote => plain(language, .add_remote_help),
        .publish => say(a, language, .publish_help, .{ .remote = name }),
        .push => if (ahead.tags == 0)
            say(a, language, .push_commits, .{ .count = count(ahead.commits), .remote = name })
        else if (ahead.commits == 0)
            say(a, language, .push_tags, .{ .count = count(ahead.tags), .remote = name })
        else
            say(a, language, .push_commits_and_tags, .{
                .count = count(ahead.commits),
                .tags = say(a, language, .tag_count, .{ .count = count(ahead.tags) }),
                .remote = name,
            }),
        .pull => say(a, language, .pull_commits, .{ .count = count(behind), .remote = name }),
        .fetch => say(a, language, .fetch_help, .{ .remote = name }),
    };
}

/// `with`, what a control does with the remote `remote` where it is known, "Fetch origin", else
/// `without`, "Fetch".
fn named(
    a: Allocator,
    language: Language,
    comptime with: words.Id,
    without: words.PlainId,
    remote: ?[]const u8,
) []const u8 {
    return say(a, language, with, .{ .remote = remote orelse return plain(language, without) });
}

/// The counts of the remote's button: "2↑", "1↓", "2↑ 1↓"; null while both are 0. What is ahead
/// counts the commits and the tags that wait for the push, as GitHub Desktop counts them (ADR 0253).
pub fn remoteBadge(a: Allocator, ahead: u32, behind: u32) ?[]const u8 {
    if (ahead == 0 and behind == 0) return null;
    if (behind == 0) return must(a.print("{d}\u{2191}", .{ahead}));
    if (ahead == 0) return must(a.print("{d}\u{2193}", .{behind}));
    return must(a.print("{d}\u{2191} {d}\u{2193}", .{ ahead, behind }));
}

/// The items of the menu under the remote's button, which name `remote` where it is known.
pub fn remoteMenu(a: Allocator, language: Language, remote: ?[]const u8) struct { t.MenuItem, t.MenuItem } {
    const name = remote orelse plain(language, .the_remote);
    return .{
        .{
            .title = named(a, language, .fetch_remote, .fetch_button, remote),
            .description = say(a, language, .fetch_help, .{ .remote = name }),
        },
        .{
            .title = named(a, language, .force_push_remote, .force_push_button, remote),
            .description = say(a, language, .force_push_help, .{ .remote = name }),
        },
    };
}

/// The item of the menu of a remote's row that fetches it: "Fetch upstream".
pub fn fetchRemote(a: Allocator, language: Language, remote: []const u8) []const u8 {
    return say(a, language, .fetch_remote, .{ .remote = remote });
}

test "the remote's button and menu name the remote where it is known" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    const en: Language = .english;
    try expectEqualStrings("Fetch origin", remoteButton(a, en, .fetch, null, "origin"));
    try expectEqualStrings("Pull", remoteButton(a, en, .pull, null, null));
    try expectEqualStrings("Publish branch", remoteButton(a, en, .publish, null, "origin"));
    try expectEqualStrings("Pushing to upstream", remoteButton(a, en, .push, .@"Op.ForcePush", "upstream"));
    try expectEqualStrings("2\u{2191} 1\u{2193}", remoteBadge(a, 2, 1).?);
    try std.testing.expectEqual(null, remoteBadge(a, 0, 0));
    try expectEqualStrings("Force push origin", remoteMenu(a, en, "origin")[1].title);
    try expectEqualStrings("Push 1 commit to origin", remoteHelp(a, en, .push, false, .{ .commits = 1 }, 0, "origin"));
    // The tags that wait for the push are counted with the commits (ADR 0253).
    const both = remoteHelp(a, en, .push, false, .{ .commits = 2, .tags = 1 }, 0, "origin");
    try expectEqualStrings("Push 2 commits and 1 tag to origin", both);
    const tags = remoteHelp(a, en, .push, false, .{ .commits = 0, .tags = 2 }, 0, "origin");
    try expectEqualStrings("Push 2 tags to origin", tags);
    const pull = remoteHelp(a, en, .pull, false, .{ .commits = 0 }, 2, null);
    try expectEqualStrings("Pull 2 commits from the remote", pull);
    const fetch = remoteHelp(a, en, .fetch, false, .{ .commits = 0 }, 0, "origin");
    try expectEqualStrings("Fetch the latest changes from origin", fetch);
    const publish = remoteHelp(a, en, .publish, false, .{ .commits = 0 }, 0, "origin");
    try expectEqualStrings("Publish this branch to origin", publish);
    try expectEqualStrings("Hang on\u{2026}", remoteHelp(a, en, .push, true, .{ .commits = 1 }, 0, "origin"));
}
