//! The words of the app's windows in German, of the type `../en/app_windows.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .about_version = "Version {[version]s}",

        .default_program = "Standard",
        .program_not_found = "Nicht gefunden",
        .no_tool = "Keines",

        .key_mark = "{[kind]s} · {[detail]s}",
        .key_in_agent = "Agent",
        .key_of_kind = "{[kind]s}-Schlüssel",

        .new_template = "Neue Vorlage",
        .new_group = "Neue Gruppe",
        .new_tool = "Neues Werkzeug",
        .new_value = "Wert",
        .values_note = "Wähle einen Platzhalter in der Nachricht aus, um seine Werte zu bearbeiten.",

        .starter_template = "Conventional Commits",
        .starter_template_text =
        \\<#Typ|feat|fix|build|chore|ci|docs|perf|refactor|revert|style|test#>(<#optionaler Bereich#>): <#Beschreibung#>
        \\
        \\<#optionaler Text#>
        \\
        \\<#optionale Fußzeilen#>
        \\
        \\# Typ: welche Art Änderung es ist. feat fügt ein
        \\# Feature hinzu, fix behebt einen Fehler; oder
        \\# build, chore, ci, docs, perf, refactor, revert,
        \\# style, test.
        \\# Bereich: der Teil des Projekts, den sie betrifft,
        \\# etwa (parser). Ohne einen entferne ihn mit seinen
        \\# Klammern und behalte den Doppelpunkt.
        \\# Text: was sich geändert hat und warum. Fußzeilen:
        \\# etwa „Refs: #123“, eine pro Zeile.
        \\# Eine inkompatible Änderung hat „!“ vor dem
        \\# Doppelpunkt, wie in „feat(api)!: …“, oder eine
        \\# Fußzeile, die mit „BREAKING CHANGE: “ beginnt
        \\# und sagt, was bricht.
        \\
        ,
    };
}
