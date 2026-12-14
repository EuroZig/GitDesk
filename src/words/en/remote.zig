//! The words of the remote's button in English: its title, its help, and the menu under it
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;

/// The title of the remote's button while a call of the remote runs: what it does, with the remote
/// it talks to where it is known.
fetching_remote: []const u8,
fetching: []const u8,
fetching_all_remotes: []const u8,
pulling_remote: []const u8,
pulling: []const u8,
pushing_to_remote: []const u8,
pushing_to: []const u8,
publishing_branch: []const u8,
cloning_a_repository: []const u8,
working: []const u8,

/// The title of the remote's button: what a click does, with the remote where it is known. Fetch
/// and Force push are the items of the menu under it, and of the menu of a remote's row too.
add_remote_button: []const u8,
publish_branch_button: []const u8,
push_remote: []const u8,
push_button: []const u8,
pull_remote: []const u8,
pull_button: []const u8,
fetch_remote: []const u8,
fetch_button: []const u8,
force_push_remote: []const u8,
force_push_button: []const u8,

/// The help of the remote's button while a call of the remote runs, GitHub Desktop's words.
hang_on: []const u8,

/// The help of the remote's button: what a click does, with the commits and the tags it moves and
/// the remote, or "the remote" where none is known.
add_remote_help: []const u8,
publish_help: []const u8,
push_commits: Plural,
push_tags: Plural,
push_commits_and_tags: Plural,
pull_commits: Plural,
fetch_help: []const u8,
force_push_help: []const u8,
the_remote: []const u8,
/// What a push of commits and tags takes beside the commits: the tags.
tag_count: Plural,

pub const en: @This() = .{
    .fetching_remote = "Fetching {[remote]s}",
    .fetching = "Fetching",
    .fetching_all_remotes = "Fetching all remotes",
    .pulling_remote = "Pulling {[remote]s}",
    .pulling = "Pulling",
    .pushing_to_remote = "Pushing to {[remote]s}",
    .pushing_to = "Pushing to",
    .publishing_branch = "Publishing branch",
    .cloning_a_repository = "Cloning a repository",
    .working = "Working",

    .add_remote_button = "Add remote",
    .publish_branch_button = "Publish branch",
    .push_remote = "Push {[remote]s}",
    .push_button = "Push",
    .pull_remote = "Pull {[remote]s}",
    .pull_button = "Pull",
    .fetch_remote = "Fetch {[remote]s}",
    .fetch_button = "Fetch",
    .force_push_remote = "Force push {[remote]s}",
    .force_push_button = "Force push",

    .hang_on = "Hang on\u{2026}",

    .add_remote_help = "Add the URL of a remote, to publish this repository",
    .publish_help = "Publish this branch to {[remote]s}",
    .push_commits = .{
        .one = "Push {[count]d} commit to {[remote]s}",
        .other = "Push {[count]d} commits to {[remote]s}",
    },
    .push_tags = .{ .one = "Push {[count]d} tag to {[remote]s}", .other = "Push {[count]d} tags to {[remote]s}" },
    .push_commits_and_tags = .{
        .one = "Push {[count]d} commit and {[tags]s} to {[remote]s}",
        .other = "Push {[count]d} commits and {[tags]s} to {[remote]s}",
    },
    .pull_commits = .{
        .one = "Pull {[count]d} commit from {[remote]s}",
        .other = "Pull {[count]d} commits from {[remote]s}",
    },
    .fetch_help = "Fetch the latest changes from {[remote]s}",
    .force_push_help = "Overwrite any changes on {[remote]s} with your local changes",
    .the_remote = "the remote",
    .tag_count = .{ .one = "{[count]d} tag", .other = "{[count]d} tags" },
};
