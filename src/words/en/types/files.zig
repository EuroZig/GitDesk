//! The words in English of the cases of `types/files.zig`, each table taking the enum it words.

const Cases = @import("../../cases.zig").Cases;

/// What the detail of the area Files says in place of the lines of a file.
pub fn fileAreaText(comptime Area: type) Cases(Area) {
    return .{
        .nothingSelected = "Select a file to see its lines",
        .loading = "Loading the file\u{2026}",
        .lines = "",
        .binary = "This is a binary file",
        .tooLarge = "This file is too large to show",
        .empty = "This file is empty",
        .missing = "This file has no content in the repository",
    };
}
