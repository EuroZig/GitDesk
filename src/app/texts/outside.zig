//! The words of what comes from outside GitDesk: a request of the command line tool, a folder the
//! Dock or `open` hands the app, and the link Install Command Line Tool… makes
//! (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md). Their words in each
//! language are in `src/words/en/outside.zig`, with the causes of a request the app core can't take.

const std = @import("std");
const Allocator = std.mem.Allocator;
const t = @import("../../app.zig").t;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const Language = t.Language;
const shortSha = @import("words.zig").shortSha;

/// A branch the command line tool named that the repository `name` doesn't have.
pub fn noBranch(a: Allocator, language: Language, branch: []const u8, name: []const u8) []const u8 {
    return say(a, language, .no_branch_in, .{ .branch = branch, .name = name });
}

/// A revision the command line tool named that names no commit of the repository `name`.
pub fn noCommit(a: Allocator, language: Language, revision: []const u8, name: []const u8) []const u8 {
    return say(a, language, .no_commit_in, .{ .revision = revision, .name = name });
}

/// A commit no local branch holds, nor what is checked out.
pub fn noBranchHolds(a: Allocator, language: Language, sha: []const u8) []const u8 {
    return say(a, language, .no_branch_holds, .{ .sha = shortSha(sha) });
}

/// A commit the pages of the history shown don't hold, though a branch of it does: the history
/// changed since the request was read.
pub fn notInHistory(a: Allocator, language: Language, sha: []const u8) []const u8 {
    return say(a, language, .not_in_history, .{ .sha = shortSha(sha) });
}

/// The title of the alert Install Command Line Tool… ends with.
pub fn toolTitle(language: Language, installed: bool) []const u8 {
    return plain(language, if (installed) .tool_installed_title else .tool_not_installed_title);
}

/// What the alert says: the link made, or what was at its place and stays, a link to `links_to`
/// or, for null, a file.
pub fn toolMessage(
    a: Allocator,
    language: Language,
    link: []const u8,
    installed: bool,
    links_to: ?[]const u8,
) []const u8 {
    const name = std.fs.path.basename(link);
    const folder = std.fs.path.dirname(link) orelse link;
    if (installed) return say(a, language, .tool_installed, .{ .name = name, .folder = folder });
    if (links_to) |target| return say(a, language, .tool_link_kept, .{ .link = link, .target = target });
    return say(a, language, .tool_file_kept, .{ .link = link });
}
