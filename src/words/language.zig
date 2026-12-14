//! The languages the core speaks (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// A language the core speaks: every word of the machine and of the app core is written in each.
pub const Language = enum {
    english,
    german,
};
