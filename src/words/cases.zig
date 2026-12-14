//! The type of a language's table of the words of an enum's cases
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const std = @import("std");

/// A language's words of the cases of `E`, a field per case: a table of `words/<lang>/types/` that
/// lacks a case is a missing field, one that names no case a field the struct doesn't have.
pub fn Cases(comptime E: type) type {
    return std.enums.EnumFieldStruct(E, []const u8, null);
}
