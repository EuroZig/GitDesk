//! The words of what comes from outside GitDesk in German, of the type `../en/outside.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .request_unread = "Die Anfrage ist keine, die das Befehlszeilenprogramm sendet",
        .folder_not_absolute = "Der Ordner ist nicht mit seinem absoluten Pfad benannt",
        .no_command_line_tool = "GitDesk liefert kein Befehlszeilenprogramm mit",
        .nothing_arrives = "Keine Anfrage von außerhalb von GitDesk wartet darauf, im Fenster gezeigt zu werden",

        .no_branch_in = "Es gibt keinen Branch „{[branch]s}“ in {[name]s}.",
        .no_commit_in = "Es gibt keinen Commit „{[revision]s}“ in {[name]s}.",
        .no_branch_holds = "Kein Branch enthält den Commit {[sha]s}.",
        .not_in_history = "Der Verlauf enthält den Commit {[sha]s} nicht.",

        .tool_installed_title = "Befehlszeilenprogramm installiert",
        .tool_not_installed_title = "Befehlszeilenprogramm nicht installiert",
        .tool_installed = "Das Befehlszeilenprogramm „{[name]s}“ ist in {[folder]s} installiert.",
        .tool_link_kept = "{[link]s} ist ein Link zu {[target]s}, das keine GitDesk-App ist. Er bleibt, wie er ist.",
        .tool_file_kept = "{[link]s} ist eine Datei, die GitDesk nicht erstellt hat. Sie bleibt, wie sie ist.",
    };
}
