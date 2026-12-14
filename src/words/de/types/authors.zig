//! The words in German of the cases of `types/authors.zig`, each table taking the enum it words, as
//! `../../en/types/authors.zig` says of each.

const Cases = @import("../../cases.zig").Cases;

pub fn weekChartAreaText(comptime Area: type) Cases(Area) {
    return .{
        .loading = "Commits werden geladen\u{a0}…",
        .unread = "Die Commits konnten nicht gelesen werden",
        .weeks = "",
    };
}
