//! The words of the changes view and of the commit in German, of the type `../en/changes.zig`
//! declares (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .amend_last_commit = "Letzten Commit ändern",
        .commit_alone = "Committen",
        .commit_to = "Auf {[branch]s} committen",
        .commit_files = .{
            .one = "{[count]d} Datei auf {[branch]s} committen",
            .other = "{[count]d} Dateien auf {[branch]s} committen",
        },

        .rebasing_branch = "Rebase von {[branch]s}",
        .branch_label = "Branch: {[branch]s}",
        .on_commit = "Auf {[sha]s}",
        .detached_head = "Losgelöster HEAD",

        .committed = "Committet: {[summary]s}",
        .amending_commit = "Wird geändert: {[summary]s}",
        .amending_last_commit = "Der letzte Commit wird geändert",

        .ignore_extension = "Alle *{[extension]s}-Dateien ignorieren (zu .gitignore hinzufügen)",
        .discard_selected_changes = .{
            .one = "Änderungen verwerfen\u{a0}…",
            .other = "{[count]d} ausgewählte Änderungen verwerfen\u{a0}…",
        },
        .ignore_selected_files = .{
            .one = "Datei ignorieren (zu .gitignore hinzufügen)",
            .other = "{[count]d} ausgewählte Dateien ignorieren (zu .gitignore hinzufügen)",
        },
        .copy_paths = "Pfade kopieren",
        .copy_relative_paths = "Relative Pfade kopieren",
        .track_lfs_file = "Mit Git LFS verfolgen",
        .untrack_lfs_file = "Nicht mehr mit Git LFS verfolgen",
        .track_lfs_extension = "Alle *{[extension]s}-Dateien mit Git LFS verfolgen",
        .untrack_lfs_extension = "Alle *{[extension]s}-Dateien nicht mehr mit Git LFS verfolgen",

        .discard_lines = .{ .one = "Zeile verwerfen\u{a0}…", .other = "{[count]d} Zeilen verwerfen\u{a0}…" },
        .discard_added_lines = .{
            .one = "Hinzugefügte Zeile verwerfen\u{a0}…",
            .other = "Hinzugefügte Zeilen verwerfen\u{a0}…",
        },
        .discard_removed_lines = .{
            .one = "Entfernte Zeile verwerfen\u{a0}…",
            .other = "Entfernte Zeilen verwerfen\u{a0}…",
        },
        .discard_modified_lines = .{
            .one = "Geänderte Zeile verwerfen\u{a0}…",
            .other = "Geänderte Zeilen verwerfen\u{a0}…",
        },

        .changed_files = .{ .one = "{[count]d} geänderte Datei", .other = "{[count]d} geänderte Dateien" },
        .shown_files = .{
            .one = "{[shown]d} von {[count]d} geänderten Datei",
            .other = "{[shown]d} von {[count]d} geänderten Dateien",
        },
        .filter_hides_all = .{
            .one = "Die geänderte Datei passt nicht zum Filter",
            .other = "Keine der {[count]d} geänderten Dateien passt zum Filter",
        },
        .filter_option = "{[option]s} ({[count]d})",
        .files_selected = .{ .one = "{[count]d} Datei ausgewählt", .other = "{[count]d} Dateien ausgewählt" },

        .image_deleted = "Gelöscht",
        .image_added = "Hinzugefügt",
        .image_size = "Größe: {[size]s}",
        .image_measures = "B: {[width]d} px | H: {[height]d} px | Größe: {[size]s}",
        .image_same_size = "Unterschied: Gleiche Größe",
        .image_size_change = "Unterschied: {[change]s}",
        .image_size_share = "Unterschied: {[change]s} ({[share]d} %)",

        .diff_hidden_bidi = "Dieser Diff enthält bidirektionalen Unicode-Text, der anders gelesen oder " ++
            "kompiliert werden kann, als er unten erscheint. Öffne die Datei zur Prüfung in einem Editor, der " ++
            "verborgene Unicode-Zeichen zeigt.",
        .diff_line_endings = "Diese Datei verwendet die Zeilenenden „{[from]s}“, aber Git ist so eingestellt, " ++
            "dass es sie beim nächsten Auschecken der Datei in „{[to]s}“ umwandelt.",

        .bypass_hooks = "Commit-Hooks umgehen",
        .signed_off_by = "Signed-off-by hinzufügen",
        .allow_empty = "Leeren Commit erlauben",
        .options_on = .{ .one = "{[count]d} Option", .other = "{[count]d} Optionen" },
    };
}
