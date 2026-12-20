//! The core's words in German, put together: what `words.in(.german)` gives
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).
//!
//! The German speaks to the person as macOS's German does, with „du“, and writes as macOS does:
//! a capital on the first word and on nouns alone, a no-break space before an ellipsis
//! („Sichern …“), „…“ for quotation marks, and its words for its own items (docs/decisions.md).
//! git's words are those of GitHub's German docs. One German word per English term:
//!
//! | English | German |
//! | --- | --- |
//! | branch, commit, tag | der Branch, der Commit, das Tag |
//! | stash, remote, repository | der Stash, das Remote, das Repository (Repositorys) |
//! | worktree, submodule, hunk, diff, patch, ref | der Worktree, das Submodul, der Hunk, der Diff, der Patch, der Ref |
//! | issue, label, milestone, mirror | das Issue, das Label, der Meilenstein, der Spiegel |
//! | commit (verb), push, pull, merge | committen, pushen, pullen, mergen |
//! | rebase, squash, stash, cherry-pick | rebasen, squashen, stashen, cherry-picken |
//! | the merge, the rebase, the cherry-pick | der Merge, der Rebase, der Cherry-Pick |
//! | the revert, a force push | der Revert, der Force-Push |
//! | fetch | abrufen |
//! | clone, check out, publish | klonen, auschecken, veröffentlichen |
//! | amend, reorder, restack, autosquash | ändern, verschieben, neu stapeln, Autosquash |
//! | revert (a commit), undo, reset | rückgängig machen, widerrufen, zurücksetzen |
//! | discard, restore, remove, delete | verwerfen, wiederherstellen, entfernen, löschen |
//! | save, cancel, abort, continue, done | sichern, Abbrechen, abbrechen, fortsetzen, Fertig |
//! | show, hide (an item of a menu that toggles) | einblenden, ausblenden |
//! | resolve, conflicted file | lösen, Datei mit Konflikten |
//! | detached HEAD, parent branch, default branch | losgelöster HEAD, übergeordneter Branch, Standard-Branch |
//! | author, history, changes, log, settings, tool | Person, Verlauf, Änderungen, Protokoll, Einstellungen, Werkzeug |
//! | track (with Git LFS, an upstream) | verfolgen |
//!
//! A word that names something in a sentence of another table is in the case the sentence puts it
//! in, which the file of its area says: a side of a conflict, a remote and the compared branch in
//! the dative, an operation the banner names in the accusative.

/// The tables of the areas of the app core's texts, each a value of the area's type, which English
/// declares and each table of `de/` takes, so that `de/` imports nothing of `en/`.
pub const areas = struct {
    pub const words = @import("de/words.zig").de(@import("en/words.zig"));
    pub const changes = @import("de/changes.zig").de(@import("en/changes.zig"));
    pub const conflicts = @import("de/conflicts.zig").de(@import("en/conflicts.zig"));
    pub const confirmations = @import("de/confirmations.zig").de(@import("en/confirmations.zig"));
    pub const questions = @import("de/questions.zig").de(@import("en/questions.zig"));
    pub const form_dialogs = @import("de/form_dialogs.zig").de(@import("en/form_dialogs.zig"));
    pub const withheld = @import("de/withheld.zig").de(@import("en/withheld.zig"));
    pub const forms = @import("de/forms.zig").de(@import("en/forms.zig"));
    pub const calls = @import("de/calls.zig").de(@import("en/calls.zig"));
    pub const history = @import("de/history.zig").de(@import("en/history.zig"));
    pub const times = @import("de/times.zig").de(@import("en/times.zig"));
    pub const authors = @import("de/authors.zig").de(@import("en/authors.zig"));
    pub const issues = @import("de/issues.zig").de(@import("en/issues.zig"));
    pub const log = @import("de/log.zig").de(@import("en/log.zig"));
    pub const remote = @import("de/remote.zig").de(@import("en/remote.zig"));
    pub const files = @import("de/files.zig").de(@import("en/files.zig"));
    pub const completion = @import("de/completion.zig").de(@import("en/completion.zig"));
    pub const outside = @import("de/outside.zig").de(@import("en/outside.zig"));
    pub const repositories = @import("de/repositories.zig").de(@import("en/repositories.zig"));
    pub const app_windows = @import("de/app_windows.zig").de(@import("en/app_windows.zig"));
};

/// The words of the cases of the machine's types, a file per file of `types/` that has words.
pub const types = struct {
    pub const authors = @import("de/types/authors.zig");
    pub const diff = @import("de/types/diff.zig");
    pub const files = @import("de/types/files.zig");
    pub const forms = @import("de/types/forms.zig");
    pub const issues = @import("de/types/issues.zig");
    pub const params = @import("de/types/params.zig");
    pub const settings = @import("de/types/settings.zig");
    pub const status = @import("de/types/status.zig");
};
