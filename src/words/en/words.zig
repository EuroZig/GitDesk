//! The words the areas of the app core's texts share, in English: how a count, a list of names and
//! a commit are written, and how an operation that waits is named
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// The separator of the thousands of a count: "1,234".
thousands: []const u8,

/// The mark between the whole and the part of a number: "1.5 KiB".
decimal_point: []const u8,

/// What stands between two names of a list, in a field, on a card, and before the last two of a
/// sentence: "@ada, @grace".
separator: []const u8,

/// Several names in a sentence, the last two joined: "v1 and v2", and "v1, v2 and v3" with the
/// others before them, `head`.
listed: []const u8,

/// A commit as a dialog names it: the first characters of its sha, and its summary in the
/// language's quotation marks.
commit_named: []const u8,

/// Text in the language's quotation marks.
quoted: []const u8,

/// What failed, and why: "Couldn't fetch: unreachable".
failed_because: []const u8,

/// Two sentences one after the other: "Git refuses it. Trust it to continue."
sentences: []const u8,

/// An operation that waits, in a sentence, after "continue", "abort" or "aborting", and in a
/// title or a button, after "Abort" or "Continue".
the_merge: []const u8,
merge_title: []const u8,
the_rebase: []const u8,
rebase_title: []const u8,
the_cherry_pick: []const u8,
cherry_pick_operation_title: []const u8,
the_revert_operation: []const u8,
revert_title: []const u8,
applying_patches: []const u8,
applying_patches_title: []const u8,

pub const en: @This() = .{
    .thousands = ",",
    .decimal_point = ".",
    .separator = ", ",
    .listed = "{[head]s} and {[last]s}",
    .commit_named = "{[sha]s} \u{201c}{[summary]s}\u{201d}",
    .quoted = "\u{201c}{[text]s}\u{201d}",
    .failed_because = "{[what]s}: {[cause]s}",
    .sentences = "{[first]s} {[second]s}",

    .the_merge = "the merge",
    .merge_title = "Merge",
    .the_rebase = "the rebase",
    .rebase_title = "Rebase",
    .the_cherry_pick = "the cherry-pick",
    // GitHub Desktop's macOS menus write it "Cherry-pick" in title case.
    .cherry_pick_operation_title = "Cherry-pick",
    .the_revert_operation = "the revert",
    .revert_title = "Revert",
    .applying_patches = "applying patches",
    .applying_patches_title = "Applying Patches",
};
