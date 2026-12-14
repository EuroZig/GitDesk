//! The words in German of the cases of `types/files.zig`, each table taking the enum it words, as
//! `../../en/types/files.zig` says of each.

const Cases = @import("../../cases.zig").Cases;

pub fn fileAreaText(comptime Area: type) Cases(Area) {
    return .{
        .nothingSelected = "Wähle eine Datei aus, um ihre Zeilen zu sehen",
        .loading = "Datei wird geladen\u{a0}…",
        .lines = "",
        .binary = "Dies ist eine Binärdatei",
        .tooLarge = "Diese Datei ist zu groß, um sie zu zeigen",
        .empty = "Diese Datei ist leer",
        .missing = "Diese Datei hat keinen Inhalt im Repository",
    };
}
