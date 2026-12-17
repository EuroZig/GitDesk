//! The words of a field that completes a word as it is typed in English: what it says of the
//! prefixes it takes (docs/ux/macos-conventions.md, "A word completed as it is typed"), what a
//! closing word's row says, and what VoiceOver says of a row
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// What the row of a closing word says after it, "Closes #".
closing_detail: []const u8,

/// What VoiceOver says of a row that has a detail: what it inserts, then its detail.
completion_spoken: []const u8,

/// The word of the legend beside each prefix, by what it completes.
legend_issue: []const u8,
legend_commit: []const u8,
legend_file: []const u8,
legend_person: []const u8,

/// What each prefix completes, in the sentence of the field: an issue, with the closing words where
/// the field completes them too, a commit, a changed file, any file of the repository, a person.
completes_issue: []const u8,
completes_issue_or_closing: []const u8,
completes_commit: []const u8,
completes_changed_file: []const u8,
completes_file: []const u8,
completes_person: []const u8,

/// The sentence of the field, of its prefixes in their order: the first with what it completes,
/// each other with its, and the last two of them joined.
completion_sentence: []const u8,
completion_first: []const u8,
completion_next: []const u8,
completion_last: []const u8,

pub const en: @This() = .{
    .closing_detail = "closes the issue once committed",
    .completion_spoken = "{[insert]s}, {[detail]s}",

    .legend_issue = "issue",
    .legend_commit = "commit",
    .legend_file = "file",
    .legend_person = "person",

    .completes_issue = "an issue",
    .completes_issue_or_closing = "an issue, #cl, #fi or #re a closing word",
    .completes_commit = "a commit",
    .completes_changed_file = "a changed file",
    .completes_file = "a file",
    .completes_person = "a person",

    .completion_sentence = "Type {[prefixes]s}",
    .completion_first = "{[prefix]s} to complete {[what]s}",
    .completion_next = "{[prefix]s} {[what]s}",
    .completion_last = "{[head]s} or {[last]s}",
};
