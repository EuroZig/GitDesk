//! A sentence with a count in it, and the rule of each language that picks its form
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const std = @import("std");
const Language = @import("language.zig").Language;

/// A sentence with a count in it, a whole sentence per plural category of the language, which
/// `category` picks: one and other in English. A form may leave the count out, as English's one
/// often does: "Delete Tag", "Delete 2 Tags".
pub const Plural = struct {
    one: []const u8,
    other: []const u8,
};

/// A plural category of CLDR, a field of `Plural`.
pub const Category = std.meta.FieldEnum(Plural);

/// The plural category of `count` in `language`, by CLDR's rule of the language: in English, one
/// for 1 and other for any other count, and so in German.
pub fn category(language: Language, count: u64) Category {
    return switch (language) {
        .english, .german => if (count == 1) .one else .other,
    };
}
