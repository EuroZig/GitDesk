//! The words of the area Files: how many files its tree has, and what the gutter of a line says of
//! the commit that last changed it. Their words in each language are in `src/words/en/files.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../../app.zig");
const M = core.M;
const t = core.t;
const must = uim.must;
const words = @import("gitdesk_machine").words;
const say = words.say;
const Language = t.Language;
const shortSha = @import("words.zig").shortSha;
const dotted = @import("words.zig").dotted;
const times = @import("times.zig");

/// How many files a tree has: "No files", "1 file", "128 files".
pub fn fileCount(a: Allocator, language: Language, files: usize) []const u8 {
    if (files == 0) return M.texts.of(language).no_files;
    return say(a, language, .file_count, .{ .count = words.count(files) });
}

/// What the bar over the tree of a commit's files says: "Files of 3e05b23 Add the app", or
/// "Files of 3e05b23" for a commit whose summary is not known.
pub fn filesAt(a: Allocator, language: Language, sha: []const u8, summary: ?[]const u8) []const u8 {
    const said = summary orelse return say(a, language, .files_of_commit, .{ .sha = shortSha(sha) });
    return say(a, language, .files_of_named_commit, .{ .sha = shortSha(sha), .summary = said });
}

/// What the second line of a run of one commit in the gutter says: its short sha and summary,
/// "4e99f16 Fix the tree".
pub fn blameCommit(a: Allocator, commit: t.BlameCommit) []const u8 {
    if (commit.summary.len == 0) return shortSha(commit.sha);
    return must(a.print("{s} {s}", .{ shortSha(commit.sha), commit.summary }));
}

/// The help of the gutter of a line: the commit's short sha and summary over who wrote it and
/// when, in full: "4e99f16 Fix the tree\nAda Lovelace · 2026-11-17 14:03 +0100".
pub fn blameHelp(a: Allocator, commit: t.BlameCommit) []const u8 {
    const author = commit.author orelse return blameCommit(a, commit);
    const when = times.date(a, author, true);
    return must(a.print("{s}\n{s}", .{ blameCommit(a, commit), dotted(a, author.name, when) }));
}

test "a tree counts its files" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("No files", fileCount(a, .english, 0));
    try std.testing.expectEqualStrings("1 file", fileCount(a, .english, 1));
    try std.testing.expectEqualStrings("128 files", fileCount(a, .english, 128));
}

test "the bar over a commit's files names it by its short sha and summary" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const sha = "3e05b23aa5c1b0e4a1f0d2c3b4a5968778695a4b";
    try std.testing.expectEqualStrings("Files of 3e05b23 Add the app", filesAt(a, .english, sha, "Add the app"));
    try std.testing.expectEqualStrings("Files of 3e05b23", filesAt(a, .english, sha, null));
}
