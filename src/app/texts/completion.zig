//! The words of a field that completes a word as it is typed: what it says of the prefixes it
//! takes, by the fields (docs/ux/macos-conventions.md, "A word completed as it is typed"), and what
//! a closing word's row says. Their words in each language are in `src/words/en/completion.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const must = @import("uim").must;
const core = @import("../../app.zig");
const t = core.t;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const Language = t.Language;
const joined = @import("words.zig").joined;

/// Which files a field completes after `\`: the changed files of the working tree, or any file of
/// the repository, HEAD's and the changed ones.
pub const Files = enum { changed, any };

/// What a field says of the prefixes it takes, `prefixes`, each completing the kind of `kinds` at
/// its place, in their order: each prefix with its word, `#` "issue", and the sentence "Type # to
/// complete an issue, c: a commit or \ a changed file", "\ a file" where `files` says it completes
/// any file of the repository. Where `closes`, the field completes the closing words after `#`
/// too, which the sentence says and the legend, short of room, does not.
pub fn completionHelp(
    a: Allocator,
    language: Language,
    prefixes: []const []const u8,
    kinds: []const t.CompletionKind,
    closes: bool,
    files: Files,
) t.CompletionHelp {
    const legend = must(a.alloc(t.CompletionPrefix, prefixes.len));
    const each = must(a.alloc([]const u8, prefixes.len));
    for (prefixes, kinds, legend, each, 0..) |prefix, kind, *entry, *said, i| {
        const short: words.PlainId, const long: words.PlainId = switch (kind) {
            .issue => .{ .legend_issue, if (closes) .completes_issue_or_closing else .completes_issue },
            .commit => .{ .legend_commit, .completes_commit },
            .file => .{ .legend_file, switch (files) {
                .changed => .completes_changed_file,
                .any => .completes_file,
            } },
            .person => .{ .legend_person, .completes_person },
            // No prefix starts a closing word or a value.
            .keyword, .value => unreachable,
        };
        entry.* = .{ .prefix = prefix, .word = plain(language, short) };
        const what = plain(language, long);
        said.* = if (i == 0)
            say(a, language, .completion_first, .{ .prefix = prefix, .what = what })
        else
            say(a, language, .completion_next, .{ .prefix = prefix, .what = what });
    }
    const all = switch (each.len) {
        0 => "",
        1 => each[0],
        else => say(a, language, .completion_last, .{
            .head = joined(a, language, each[0 .. each.len - 1]),
            .last = each[each.len - 1],
        }),
    };
    return .{ .legend = legend, .sentence = say(a, language, .completion_sentence, .{ .prefixes = all }) };
}

test "the help names each prefix of a field, in its order" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    const all = completionHelp(a, .english, &.{ "#", "c:", "\\" }, &.{ .issue, .commit, .file }, false, .changed);
    try std.testing.expectEqual(3, all.legend.len);
    for (all.legend, [_][]const u8{ "#", "c:", "\\" }, [_][]const u8{ "issue", "commit", "file" }) |entry, p, w| {
        try expectEqualStrings(p, entry.prefix);
        try expectEqualStrings(w, entry.word);
    }
    try expectEqualStrings("Type # to complete an issue, c: a commit or \\ a changed file", all.sentence);
    const closing = completionHelp(a, .english, &.{ "#", "c:", "\\" }, &.{ .issue, .commit, .file }, true, .changed);
    try std.testing.expectEqual(3, closing.legend.len);
    try expectEqualStrings(
        "Type # to complete an issue, #cl, #fi or #re a closing word, c: a commit or \\ a changed file",
        closing.sentence,
    );
    const any = completionHelp(a, .english, &.{ "\\", "@" }, &.{ .file, .person }, false, .any);
    try expectEqualStrings("file", any.legend[0].word);
    try expectEqualStrings("Type \\ to complete a file or @ a person", any.sentence);
    const people = completionHelp(a, .english, &.{ "#", "c:", "@" }, &.{ .issue, .commit, .person }, false, .any);
    try expectEqualStrings("person", people.legend[2].word);
    try expectEqualStrings("Type # to complete an issue, c: a commit or @ a person", people.sentence);
    const two = completionHelp(a, .english, &.{ "#", "c:" }, &.{ .issue, .commit }, false, .any);
    try std.testing.expectEqual(2, two.legend.len);
    try expectEqualStrings("Type # to complete an issue or c: a commit", two.sentence);
}
