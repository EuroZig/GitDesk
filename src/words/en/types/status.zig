//! The words in English of the cases of `types/status.zig`, each table taking the enum it words.

const Cases = @import("../../cases.zig").Cases;

/// The mark of a kind of change, in GitHub Desktop's words.
pub fn changeKindText(comptime Kind: type) Cases(Kind) {
    return .{
        .new = "New",
        .modified = "Modified",
        .deleted = "Deleted",
        .conflicted = "Conflicted",
        .resolved = "Resolved",
    };
}
