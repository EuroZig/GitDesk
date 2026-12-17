//! The words in German of the cases of `types/diff.zig`, each table taking the enum it words, as
//! `../../en/types/diff.zig` says of each.

const Cases = @import("../../cases.zig").Cases;

pub fn inclusionText(comptime Inclusion: type) Cases(Inclusion) {
    return .{
        .all = "Im nächsten Commit enthalten: Klicke, um es wegzulassen",
        .some = "Teilweise im nächsten Commit enthalten: Klicke, um alles aufzunehmen",
        .none = "Nicht im nächsten Commit enthalten: Klicke, um es aufzunehmen",
    };
}

pub fn layoutText(comptime Layout: type) Cases(Layout) {
    return .{
        .unified = "Vereinheitlicht",
        .split = "Geteilt",
        .words = "Wörter",
    };
}

pub fn imageCompareText(comptime Compare: type) Cases(Compare) {
    return .{
        .twoUp = "Nebeneinander",
        .swipe = "Wischen",
        .onionSkin = "Überblenden",
        .difference = "Differenz",
    };
}

pub fn lineEndingText(comptime Ending: type) Cases(Ending) {
    return .{
        .cr = "CR",
        .lf = "LF",
        .crlf = "CRLF",
    };
}

pub fn diffAreaText(comptime Area: type) Cases(Area) {
    return .{
        .noChanges = "Keine lokalen Änderungen",
        .noCommitSelected = "Kein Commit ausgewählt",
        .loading = "Änderungen werden geladen\u{a0}…",
        .nothingSelected = "Wähle eine Datei aus, um ihre Änderungen zu sehen",
        .severalSelected = "",
        .lines = "",
        .image = "",
        .lfs = "Diese Datei wird mit Git LFS gespeichert",
        .binary = "Dies ist eine Binärdatei",
        .tooLong = "Dieser Diff ist zu lang, um ihn zu zeigen",
        .noLinesChanged = "Keine Zeilen geändert",
        .onlyWhitespace = "Nur Änderungen am Leerraum gefunden",
    };
}
