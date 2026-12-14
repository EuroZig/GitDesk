//! The core's words in English, the language every other is written from, put together: what
//! `words.in(.english)` gives (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// The tables of the areas of the app core's texts, each a value of the area's type.
pub const areas = struct {
    pub const words = @import("en/words.zig").en;
    pub const changes = @import("en/changes.zig").en;
    pub const conflicts = @import("en/conflicts.zig").en;
    pub const confirmations = @import("en/confirmations.zig").en;
    pub const questions = @import("en/questions.zig").en;
    pub const form_dialogs = @import("en/form_dialogs.zig").en;
    pub const withheld = @import("en/withheld.zig").en;
    pub const forms = @import("en/forms.zig").en;
    pub const calls = @import("en/calls.zig").en;
    pub const history = @import("en/history.zig").en;
    pub const times = @import("en/times.zig").en;
    pub const authors = @import("en/authors.zig").en;
    pub const issues = @import("en/issues.zig").en;
    pub const log = @import("en/log.zig").en;
    pub const remote = @import("en/remote.zig").en;
    pub const files = @import("en/files.zig").en;
    pub const completion = @import("en/completion.zig").en;
    pub const outside = @import("en/outside.zig").en;
    pub const repositories = @import("en/repositories.zig").en;
    pub const app_windows = @import("en/app_windows.zig").en;
};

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
