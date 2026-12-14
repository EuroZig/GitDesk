//! The words of times in English: how long ago something was, when the repository was last fetched
//! and when the tip of a branch was committed, each a whole sentence per age
//! (docs/adr/index.md#0152, docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;

/// How long ago something was: under a minute, then by the whole minutes, hours or days, as a row
/// of the history says it before a date says it from seven days on.
just_now: []const u8,
minutes_ago: Plural,
hours_ago: Plural,
days_ago: Plural,

/// When the repository was last fetched, as the remote's button says it: by how long ago, from
/// seven days on by the date and the time `at`, and for a repository never fetched.
fetched_just_now: []const u8,
fetched_minutes_ago: Plural,
fetched_hours_ago: Plural,
fetched_days_ago: Plural,
fetched_at: []const u8,
never_fetched: []const u8,

/// When the tip of a branch was committed, as a row of the review of the branches says it: by how
/// long ago, and from seven days on by the date and the time `at`.
committed_just_now: []const u8,
committed_minutes_ago: Plural,
committed_hours_ago: Plural,
committed_days_ago: Plural,
committed_at: []const u8,

pub const en: @This() = .{
    .just_now = "just now",
    .minutes_ago = .{ .one = "{[count]d} minute ago", .other = "{[count]d} minutes ago" },
    .hours_ago = .{ .one = "{[count]d} hour ago", .other = "{[count]d} hours ago" },
    .days_ago = .{ .one = "{[count]d} day ago", .other = "{[count]d} days ago" },

    .fetched_just_now = "Last fetched just now",
    .fetched_minutes_ago = .{
        .one = "Last fetched {[count]d} minute ago",
        .other = "Last fetched {[count]d} minutes ago",
    },
    .fetched_hours_ago = .{ .one = "Last fetched {[count]d} hour ago", .other = "Last fetched {[count]d} hours ago" },
    .fetched_days_ago = .{ .one = "Last fetched {[count]d} day ago", .other = "Last fetched {[count]d} days ago" },
    .fetched_at = "Last fetched {[at]s}",
    .never_fetched = "Never fetched",

    .committed_just_now = "Last commit just now",
    .committed_minutes_ago = .{
        .one = "Last commit {[count]d} minute ago",
        .other = "Last commit {[count]d} minutes ago",
    },
    .committed_hours_ago = .{ .one = "Last commit {[count]d} hour ago", .other = "Last commit {[count]d} hours ago" },
    .committed_days_ago = .{ .one = "Last commit {[count]d} day ago", .other = "Last commit {[count]d} days ago" },
    .committed_at = "Last commit {[at]s}",
};
