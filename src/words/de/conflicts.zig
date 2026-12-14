//! The words of what waits in German, of the type `../en/conflicts.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md). A side of a conflict is named in
//! the dative, as every sentence puts it after a preposition: „auf dem gemergten Branch“, „von
//! main“; so is a patch the summary names.

pub fn de(comptime Area: type) Area {
    return .{
        .resolve_to_continue = .{
            .one = "Löse {[count]d} Datei mit Konflikten, um {[operation]s} fortzusetzen",
            .other = "Löse {[count]d} Dateien mit Konflikten, um {[operation]s} fortzusetzen",
        },
        .all_resolved_continue = "Alle Konflikte sind gelöst: Setze {[operation]s} fort",
        .conflicted_left = .{
            .one = "{[count]d} Datei mit Konflikten ist übrig",
            .other = "{[count]d} Dateien mit Konflikten sind übrig",
        },
        .no_conflicted_left = "Es sind keine Dateien mit Konflikten übrig",
        .edit_stop = "Der Rebase hat angehalten, damit du einen Commit ändern kannst. " ++
            "Committe oder verwirf deine Änderungen an verfolgten Dateien und setze dann fort.",

        .patch_not_applied = "Der Patch „{[subject]s}“ ist nicht angewendet: Überspringe ihn " ++
            "oder brich das Anwenden der Patches ab",
        .current_patch_not_applied = "Der aktuelle Patch ist nicht angewendet: Überspringe ihn " ++
            "oder brich das Anwenden der Patches ab",
        .commit_not_applied = "Der Commit „{[subject]s}“ ist nicht angewendet: Überspringe ihn " ++
            "oder brich den Rebase ab",
        .current_commit_not_applied = "Der aktuelle Commit ist nicht angewendet: Überspringe ihn " ++
            "oder brich den Rebase ab",

        .commit_not_applied_title = "Commit nicht angewendet",
        .patch_not_applied_title = "Patch nicht angewendet",
        .skip_commit = "Commit überspringen",
        .skip_patch = "Patch überspringen",
        .the_current_commit = "dem aktuellen Commit",
        .the_current_patch = "dem aktuellen Patch",
        .not_applied_summary = "Keine der Änderungen von {[patch]s} ist in {[branch]s}: Sie passen nicht zu " ++
            "dessen Dateien, oder jeder Konflikt wurde zugunsten von {[branch]s} gelöst.",

        .conflicted_files = .{
            .one = "{[count]d} Datei mit Konflikten",
            .other = "{[count]d} Dateien mit Konflikten",
        },
        .all_conflicted_resolved = "Alle Dateien mit Konflikten sind gelöst",
        .resolve_elsewhere = "Löse die Dateien mit einem Werkzeug deiner Wahl, oder schließe diesen Dialog, " ++
            "um sie später zu lösen.",

        .resolve_conflicts = "Konflikte lösen",
        .resolve_conflicts_before = "Konflikte vor dem {[operation]s} lösen",
        .continue_operation = "{[operation]s} fortsetzen",
        .abort_operation = "{[operation]s} abbrechen",

        .the_detached_head = "dem losgelösten HEAD",
        .the_merged_branch = "dem gemergten Branch",
        .the_commit_applied = "dem angewendeten Commit",
        .the_base = "der Basis",
        .the_picked_commit = "dem gepickten Commit",
        .the_revert = "dem Revert",
        .the_patch = "dem Patch",
        .the_incoming_changes = "den eingehenden Änderungen",
        .on_side = "auf {[side]s}",
        .in_side = "in {[side]s}",
        .by_side = "von {[side]s}",

        .conflict_modified_modified = "Geändert {[head]s} und {[incoming]s}",
        .conflict_modified_added = "Geändert {[head]s}, hinzugefügt {[incoming]s}",
        .conflict_modified_deleted = "Geändert {[head]s}, gelöscht {[incoming]s}",
        .conflict_added_modified = "Hinzugefügt {[head]s}, geändert {[incoming]s}",
        .conflict_added_added = "Hinzugefügt {[head]s} und {[incoming]s}",
        .conflict_added_deleted = "Hinzugefügt {[head]s}, gelöscht {[incoming]s}",
        .conflict_deleted_modified = "Gelöscht {[head]s}, geändert {[incoming]s}",
        .conflict_deleted_added = "Gelöscht {[head]s}, hinzugefügt {[incoming]s}",
        .conflict_deleted_deleted = "Gelöscht {[head]s} und {[incoming]s}",

        .marked_conflicts = .{ .one = "{[count]d} Konflikt", .other = "{[count]d} Konflikte" },

        .use_modified_from = "Die geänderte Datei von {[side]s} verwenden",
        .use_added_from = "Die hinzugefügte Datei von {[side]s} verwenden",
        .delete_as_side_did = "Die Datei löschen, wie bei {[side]s}",
        .delete_the_file = "Die Datei löschen",

        .no_conflicts_remaining = "Keine Konflikte übrig",
        .resolved = "Gelöst",
    };
}
