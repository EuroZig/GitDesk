//! The words in English of the cases of `types/authors.zig`, each table taking the enum it words.

const Cases = @import("../../cases.zig").Cases;

/// What the page of an author says in place of the chart of their commits by week.
pub fn weekChartAreaText(comptime Area: type) Cases(Area) {
    return .{
        .loading = "Loading the commits\u{2026}",
        .unread = "The commits couldn't be read",
        .weeks = "",
    };
}
