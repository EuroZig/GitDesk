//! The words of a field that completes a word as it is typed in German, of the type
//! `../en/completion.zig` declares (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md):
//! „Tippe # für ein Issue, c: für einen Commit oder \ für eine geänderte Datei“.

pub fn de(comptime Area: type) Area {
    return .{
        .closing_detail = "schließt das Issue nach dem Commit",
        .completion_spoken = "{[insert]s}, {[detail]s}",

        .legend_issue = "Issue",
        .legend_commit = "Commit",
        .legend_file = "Datei",
        .legend_person = "Person",

        .completes_issue = "ein Issue",
        .completes_issue_or_closing = "ein Issue, #cl, #fi oder #re für ein schließendes Wort",
        .completes_commit = "einen Commit",
        .completes_changed_file = "eine geänderte Datei",
        .completes_file = "eine Datei",
        .completes_person = "eine Person",

        .completion_sentence = "Tippe {[prefixes]s}",
        .completion_first = "{[prefix]s} für {[what]s}",
        .completion_next = "{[prefix]s} für {[what]s}",
        .completion_last = "{[head]s} oder {[last]s}",
    };
}
