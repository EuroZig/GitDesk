//! The core's words in English, the language every other is written from, put together: what
//! `words.in(.english)` gives (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// The words of the cases of the machine's types, a file per file of `types/` that has words.
pub const types = struct {
    pub const authors = @import("en/types/authors.zig");
    pub const diff = @import("en/types/diff.zig");
    pub const files = @import("en/types/files.zig");
    pub const forms = @import("en/types/forms.zig");
    pub const issues = @import("en/types/issues.zig");
    pub const params = @import("en/types/params.zig");
    pub const settings = @import("en/types/settings.zig");
    pub const status = @import("en/types/status.zig");
};
