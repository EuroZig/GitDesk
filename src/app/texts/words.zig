//! The words the areas of the texts share: names in a sentence, an operation that waits, a path
//! from the home, a commit as a dialog names it, and English's title case. Their words in each language are in
//! `src/words/en/words.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const must = @import("uim").must;
const t = @import("../../app.zig").t;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;

/// Several names in a sentence, joined by the language's "and": "v1", "v1 and v2", "v1, v2 and v3".
pub fn listed(a: Allocator, language: t.Language, names: []const []const u8) []const u8 {
    if (names.len == 0) return "";
    if (names.len == 1) return names[0];
    const head = joined(a, language, names[0 .. names.len - 1]);
    return say(a, language, .listed, .{ .head = head, .last = names[names.len - 1] });
}

/// Several names one after another, as a field or a card lists them, each two apart by the
/// language's separator: "v1", "v1, v2"; empty for none.
pub fn joined(a: Allocator, language: t.Language, names: []const []const u8) []const u8 {
    return must(std.mem.join(a, plain(language, .separator), names));
}

/// Two parts of a line a middle dot sets apart, as a byline, the mark of a key and a line of the
/// reflog have them: "Ada Lovelace · 3 hours ago". The dot is a mark of no language, the same in
/// each.
pub fn dotted(a: Allocator, first: []const u8, second: []const u8) []const u8 {
    return must(std.mem.concat(a, u8, &.{ first, " \u{b7} ", second }));
}

/// What failed, and why if `cause` says it: "Couldn't fetch: unreachable".
pub fn because(a: Allocator, language: t.Language, what: []const u8, cause: []const u8) []const u8 {
    if (cause.len == 0) return must(a.dupe(u8, what));
    return say(a, language, .failed_because, .{ .what = what, .cause = cause });
}

/// Two sentences one after the other, the second left out where it is empty: "Git refuses it.
/// Trust it to continue."
pub fn sentences(a: Allocator, language: t.Language, first: []const u8, second: []const u8) []const u8 {
    if (second.len == 0) return must(a.dupe(u8, first));
    return say(a, language, .sentences, .{ .first = first, .second = second });
}

/// How the texts name an operation that waits to be continued or aborted.
const OperationWords = struct {
    /// In a sentence, after "continue", "abort" or "aborting": "the merge", "applying patches".
    object: []const u8,
    /// In a title or a button, after "Abort" or "Continue": "Merge", "Applying Patches".
    title: []const u8,
};

/// The words of `operation` in `language`, which the banner, the conflicts dialog, the
/// confirmation of an abort and what a call does read; null for conflicted files a command left
/// that is over, which nothing continues or aborts.
pub fn operationWords(language: t.Language, operation: t.Operation) ?OperationWords {
    return switch (operation) {
        .merge => .{ .object = plain(language, .the_merge), .title = plain(language, .merge_title) },
        .rebase => .{ .object = plain(language, .the_rebase), .title = plain(language, .rebase_title) },
        .cherryPick => .{
            .object = plain(language, .the_cherry_pick),
            .title = plain(language, .cherry_pick_operation_title),
        },
        .revert => .{ .object = plain(language, .the_revert_operation), .title = plain(language, .revert_title) },
        .am => .{ .object = plain(language, .applying_patches), .title = plain(language, .applying_patches_title) },
        .conflictsLeft => null,
    };
}

/// The button that aborts `operation`, which waits, and the title of the confirmation it opens:
/// "Abort Merge". Null for conflicted files a command left that is over, which nothing aborts.
pub fn abortOf(a: Allocator, language: t.Language, operation: t.Operation) ?[]const u8 {
    const named = operationWords(language, operation) orelse return null;
    return say(a, language, .abort_operation, .{ .operation = named.title });
}

/// `text` is in title case, as the title of an alert and a button are in macOS
/// (docs/ux/macos-conventions.md): every word starts with a capital, but the articles, the
/// conjunctions and the prepositions of up to four letters inside it, and a word that starts with
/// none, such as a number or a path. A title that is a whole question, "Trust example.com?", is a
/// sentence, and is not asked of.
fn titleCased(text: []const u8) bool {
    const small = [_][]const u8{
        "a",  "an", "the", "and", "but",  "or",   "nor",  "for",  "to", "in",
        "on", "at", "by",  "of",  "from", "with", "into", "onto", "as",
    };
    var parts = std.mem.splitScalar(u8, text, ' ');
    var first = true;
    while (parts.next()) |part| : (first = false) {
        if (part.len == 0 or !std.ascii.isLower(part[0])) continue;
        const is_small = for (small) |word| {
            if (std.mem.eql(u8, word, part)) break true;
        } else false;
        if (first or !is_small or parts.peek() == null) return false;
    }
    return true;
}

/// A test fails with `text`, a text of `language`, where it is English and not in title case: title
/// case is English's, and a text of another language is not asked of
/// (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).
pub fn expectTitleCase(language: t.Language, text: []const u8) !void {
    if (language != .english) return;
    if (!titleCased(text)) try std.testing.expectEqualStrings("a text in title case", text);
}

test "a title in title case has a capital on each word but the small ones inside it" {
    try std.testing.expect(titleCased("Cherry-pick 1 Commit to a Branch"));
    try std.testing.expect(titleCased("Rebase Will Require Force Push"));
    try std.testing.expect(!titleCased("Abort applying patches"));
    try std.testing.expect(!titleCased("to Begin"));
    try std.testing.expect(!titleCased("Begin to"));
}

/// `path` as the settings and git's questions show it: with `~` for the home `home` it is in.
pub fn underHome(a: Allocator, home: ?[]const u8, path: []const u8) []const u8 {
    const folder = std.mem.trimEnd(u8, home orelse return path, "/");
    if (folder.len == 0 or !std.mem.startsWith(u8, path, folder)) return path;
    const rest = path[folder.len..];
    if (rest.len == 0) return "~";
    if (rest[0] != '/') return path;
    return must(std.mem.concat(a, u8, &.{ "~", rest }));
}

test underHome {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("~/.ssh/id", underHome(a, "/Users/ada", "/Users/ada/.ssh/id"));
    try std.testing.expectEqualStrings("~/.ssh/id", underHome(a, "/Users/ada/", "/Users/ada/.ssh/id"));
    try std.testing.expectEqualStrings("/Users/adam/id", underHome(a, "/Users/ada", "/Users/adam/id"));
    try std.testing.expectEqualStrings("/keys/id", underHome(a, null, "/keys/id"));
}

/// A commit by the first characters of its sha, as the texts and the history's details name it:
/// "4e99f16".
pub fn shortSha(sha: []const u8) []const u8 {
    return sha[0..@min(sha.len, 7)];
}

/// A commit as a dialog names it: the first characters of its sha, and its
/// summary where it is known, in the language's quotation marks.
pub fn commitName(a: Allocator, language: t.Language, sha: []const u8, summary: ?[]const u8) []const u8 {
    const short = shortSha(sha);
    const said = summary orelse return short;
    return say(a, language, .commit_named, .{ .sha = short, .summary = said });
}

test "a text with values is the language's format, with its counts grouped and its plural's form" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    const count = words.count;
    try expectEqualStrings("1 changed file", say(a, .english, .changed_files, .{ .count = count(1) }));
    try expectEqualStrings("999 changed files", say(a, .english, .changed_files, .{ .count = count(999) }));
    try expectEqualStrings("1,234 changed files", say(a, .english, .changed_files, .{ .count = count(1234) }));
    try expectEqualStrings(
        "12,345,678 changed files",
        say(a, .english, .changed_files, .{ .count = count(12345678) }),
    );
    // A plural's form may leave the count out.
    try expectEqualStrings("Discard Line\u{2026}", say(a, .english, .discard_lines, .{ .count = count(1) }));
    try expectEqualStrings("Discard 2 Lines\u{2026}", say(a, .english, .discard_lines, .{ .count = count(2) }));
    // A number that is no count is not grouped.
    try expectEqualStrings(
        "Are you sure you want to discard the changes of the hunk at line 1234 of a.txt?",
        say(a, .english, .discard_hunk_message, .{ .line = 1234, .path = "a.txt" }),
    );
    try std.testing.expectEqual(.one, words.category(.english, 1));
    try std.testing.expectEqual(.other, words.category(.english, 0));
    try std.testing.expectEqual(.other, words.category(.english, 21));
}

test "names are listed with the language's and, and a commit's summary is in its quotation marks" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    try expectEqualStrings("", listed(a, .english, &.{}));
    try expectEqualStrings("v1", listed(a, .english, &.{"v1"}));
    try expectEqualStrings("v1 and v2", listed(a, .english, &.{ "v1", "v2" }));
    try expectEqualStrings("v1, v2 and v3", listed(a, .english, &.{ "v1", "v2", "v3" }));
    try expectEqualStrings("4e99f16 \u{201c}Fix it\u{201d}", commitName(a, .english, "4e99f16c0a1b", "Fix it"));
    try expectEqualStrings("4e99f16", commitName(a, .english, "4e99f16c0a1b", null));
}
