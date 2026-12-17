//! The words in English of the cases of `types/diff.zig`, each table taking the enum it words.

const Cases = @import("../../cases.zig").Cases;

/// The help of the mark of an inclusion in the gutter of a diff: what it says, and what a click on
/// it does.
pub fn inclusionText(comptime Inclusion: type) Cases(Inclusion) {
    return .{
        .all = "Included in the next commit: click to leave it out",
        .some = "Partly included in the next commit: click to include all of it",
        .none = "Left out of the next commit: click to include it",
    };
}

/// A layout of a diff as a choice of the diff settings.
pub fn layoutText(comptime Layout: type) Cases(Layout) {
    return .{
        .unified = "Unified",
        .split = "Split",
        .words = "Words",
    };
}

/// A comparison of two images, as a tab over them has it.
pub fn imageCompareText(comptime Compare: type) Cases(Compare) {
    return .{
        .twoUp = "2-up",
        .swipe = "Swipe",
        .onionSkin = "Onion Skin",
        .difference = "Difference",
    };
}

/// The end of a line, as git names it.
pub fn lineEndingText(comptime Ending: type) Cases(Ending) {
    return .{
        .cr = "CR",
        .lf = "LF",
        .crlf = "CRLF",
    };
}

/// What the diff area says in place of the rows: nothing where it shows them.
pub fn diffAreaText(comptime Area: type) Cases(Area) {
    return .{
        .noChanges = "No local changes",
        .noCommitSelected = "No commit selected",
        .loading = "Loading the changes\u{2026}",
        .nothingSelected = "Select a file to see its changes",
        .severalSelected = "",
        .lines = "",
        .image = "",
        .lfs = "This file is stored with Git LFS",
        .binary = "This is a binary file",
        .tooLong = "This diff is too long to show",
        .noLinesChanged = "No lines changed",
        .onlyWhitespace = "Only whitespace changes found",
    };
}
