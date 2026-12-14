//! The words in German of the cases of `types/status.zig`, each table taking the enum it words, as
//! `../../en/types/status.zig` says of each.

const Cases = @import("../../cases.zig").Cases;

pub fn changeKindText(comptime Kind: type) Cases(Kind) {
    return .{
        .new = "Neu",
        .modified = "Geändert",
        .deleted = "Gelöscht",
        .conflicted = "Konflikt",
        .resolved = "Gelöst",
    };
}
