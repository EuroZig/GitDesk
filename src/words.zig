//! The core's words in each language, by area: a type per area, in `words/en/`, with a field per
//! text and its English, and the table of a language picked by `of`
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// The machine's words: its `texts`, which the header exports.
pub const Machine = @import("words/en/machine.zig");
