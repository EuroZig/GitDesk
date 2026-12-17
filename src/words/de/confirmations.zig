//! What a dialog that asks before it acts says in German, of the type `../en/confirmations.zig`
//! declares (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md). What a stash goes
//! before, `what_*`, is a noun the sentences put in the dative alone, „vor dem Rebase“, „beim
//! Umsortieren“, as its gender differs.

pub fn de(comptime Area: type) Area {
    return .{
        .stash_overwritten = "Dein aktueller Stash wird durch einen neuen Stash überschrieben",
        .delete_remote_branch = "Ja, diesen Branch auch auf dem Remote löschen",
        .leave_changes_on = "Meine Änderungen auf {[branch]s} lassen",
        .bring_changes_to = "Meine Änderungen nach {[branch]s} mitnehmen",
        .dont_show_again = "Diese Meldung nicht mehr anzeigen",
        .move_to_recycle_bin = "Dieses Repository auch in den Papierkorb legen",
        .move_to_trash = "Dieses Repository auch in den Papierkorb legen",

        .discard_changes = "Änderungen verwerfen",
        .discard_file_message = "Möchtest du wirklich alle Änderungen an {[path]s} verwerfen?",
        .discard_these_message = "Möchtest du diese Änderungen wirklich verwerfen?",
        .discard_files_message = .{
            .one = "Möchtest du wirklich alle Änderungen an {[count]d} geänderten Datei verwerfen?",
            .other = "Möchtest du wirklich alle Änderungen an {[count]d} geänderten Dateien verwerfen?",
        },
        .discard_lines_message = .{
            .one = "Möchtest du wirklich {[count]d} geänderte Zeile von {[path]s} verwerfen?",
            .other = "Möchtest du wirklich {[count]d} geänderte Zeilen von {[path]s} verwerfen?",
        },
        .discard_hunk_message = "Möchtest du wirklich die Änderungen des Hunks in Zeile {[line]d} von {[path]s} " ++
            "verwerfen?",
        .discard_all_changes = "Alle Änderungen verwerfen",
        .discard_all_message = .{
            .one = "Möchtest du wirklich alle Änderungen an {[count]d} Datei in {[name]s} verwerfen?",
            .other = "Möchtest du wirklich alle Änderungen an {[count]d} Dateien in {[name]s} verwerfen?",
        },

        .discard_stash = "Stash verwerfen",
        .discard_branch_stash_message = "Möchtest du den Stash von {[branch]s} wirklich verwerfen? " ++
            "Seine Änderungen gehen verloren.",
        .discard_named_stash_message = "Möchtest du den Stash „{[message]s}“ wirklich verwerfen? " ++
            "Seine Änderungen gehen verloren.",
        .discard = "Verwerfen",

        .overwrite_stash = "Stash überschreiben?",
        .overwrite_stash_message = "Möchtest du wirklich fortfahren? Der Stash von {[branch]s} wird mit deinen " ++
            "aktuellen Änderungen überschrieben.",
        .overwrite = "Überschreiben",

        .check_out_commit = "Commit auschecken",
        .check_out_commit_message = "Wenn du {[commit]s} auscheckst, bist du auf keinem Branch. Commits, die du " ++
            "dort machst, gehören zu keinem Branch, bis du einen erstellst.",

        .force_push_question = "Möchtest du wirklich einen Force-Push machen?",
        .force_push_message = "Ein Force-Push schreibt den Verlauf von {[branch]s} auf dem Remote neu. Alle, die " ++
            "seine Commits haben, müssen ihren Branch darauf zurücksetzen.",
        .force_push = "Force-Push",

        .undo_commit = "Commit widerrufen",
        .undo_commit_message = "Den Commit „{[summary]s}“ widerrufen? Seine Änderungen bleiben in deinen " ++
            "Dateien, und seine Zusammenfassung kommt zurück in die Commit-Nachricht.",
        .undo_last_commit_message = "Den letzten Commit widerrufen? Seine Änderungen bleiben in deinen Dateien.",
        .undo = "Widerrufen",

        .remove_worktree = "Worktree entfernen",
        .remove_worktree_message = "Möchtest du den Worktree unter {[path]s} wirklich entfernen? Sein Ordner wird " ++
            "gelöscht, mit allen Änderungen darin.",
        .remove_submodule = "Submodul entfernen",
        .remove_submodule_message = "Möchtest du das Submodul {[path]s} wirklich entfernen? Sein Ordner wird " ++
            "gelöscht, mit allen Änderungen darin, und das Entfernen bleibt zu committen.",
        .remove_remote = "Remote entfernen",
        .remove_remote_message = "Möchtest du das Remote {[remote]s} wirklich entfernen? Seine Branches werden aus " ++
            "diesem Repository entfernt, und auf dem Remote wird nichts gelöscht.",
        .remove_tracked_remote_message = .{
            .one = "Möchtest du das Remote {[remote]s} wirklich entfernen? Seine Branches werden aus diesem " ++
                "Repository entfernt, und auf dem Remote wird nichts gelöscht. Der Branch {[branches]s}, der es " ++
                "verfolgt, hat danach keinen Upstream.",
            .other = "Möchtest du das Remote {[remote]s} wirklich entfernen? Seine Branches werden aus diesem " ++
                "Repository entfernt, und auf dem Remote wird nichts gelöscht. Die Branches {[branches]s}, die es " ++
                "verfolgen, haben danach keinen Upstream.",
        },
        .remove = "Entfernen",

        .commit_hidden_changes = "Ausgeblendete Änderungen committen",
        .commit_hidden_message = .{
            .one = "Die {[count]d} Datei, die dieser Commit enthält, ist durch den Filter ausgeblendet. " ++
                "Alles auf {[branch]s} committen?",
            .other = "Einige der {[count]d} Dateien, die dieser Commit enthält, sind durch den Filter " ++
                "ausgeblendet. Alle auf {[branch]s} committen?",
        },
        .commit_hidden_button = "Committen",

        .large_files = "Dateien zu groß",
        .large_files_message = .{
            .one = "Diese Datei ist größer als 100 MiB, und Git LFS speichert sie nicht. Ein Host, der die " ++
                "Größe von Dateien begrenzt, weist einen Push eines Commits zurück, der sie enthält. Lass sie " ++
                "aus dem Commit heraus, oder verfolge sie mit Git LFS.",
            .other = "Diese {[count]d} Dateien sind größer als 100 MiB, und Git LFS speichert sie nicht. Ein " ++
                "Host, der die Größe von Dateien begrenzt, weist einen Push eines Commits zurück, der sie " ++
                "enthält. Lass sie aus dem Commit heraus, oder verfolge sie mit Git LFS.",
        },
        .large_files_button = "Trotzdem committen",
        .large_files_cause = .{
            .one = "{[files]s} ist größer als 100 MiB, und Git LFS speichert sie nicht",
            .other = "{[files]s} sind größer als 100 MiB, und Git LFS speichert sie nicht",
        },

        .reset_to_commit = "Auf Commit zurücksetzen",
        .reset_to_commit_message = "{[branch]s} auf {[commit]s} zurücksetzen? Die Commits danach werden " ++
            "widerrufen, und ihre Änderungen bleiben in deinen Dateien.",
        .reset_to_entry = "Auf Eintrag zurücksetzen",
        .reset_to_entry_message = "{[branch]s} auf {[commit]s} zurücksetzen? Deine Änderungen bleiben in deinen " ++
            "Dateien, und die Commits, die es verlässt, bleiben im Reflog. Wo eine Änderung im Weg ist, wird " ++
            "nichts zurückgesetzt.",
        .reset = "Zurücksetzen",

        .delete_tags_title = .{ .one = "Tag löschen", .other = "Tags löschen" },
        .delete_these_tags_message = "Möchtest du die Tags dieses Commits wirklich löschen?",
        .delete_tags_message = .{
            .one = "Möchtest du das Tag {[tags]s} wirklich löschen?",
            .other = "Möchtest du die Tags {[tags]s} wirklich löschen?",
        },
        .delete = "Löschen",

        .rebase_force_push = "Rebase erfordert Force-Push",
        .rebase_onto_force_push_message = "{[branch]s} ist auf dem Remote. Ein Rebase auf {[base]s} schreibt seine " ++
            "Commits neu, daher musst du danach einen Force-Push machen.",
        .rebase_force_push_message = "{[branch]s} ist auf dem Remote. Ein Rebase schreibt seine Commits neu, daher " ++
            "musst du danach einen Force-Push machen.",
        .begin_rebase = "Rebase beginnen",
        .reorder_force_push = "Verschieben erfordert Force-Push",
        .reorder_force_push_message = "{[branch]s} ist auf dem Remote. Seine Commits zu verschieben, schreibt sie " ++
            "neu, daher musst du danach einen Force-Push machen.",
        .begin_reorder = "Verschieben beginnen",
        .squash_force_push = "Squash erfordert Force-Push",
        .squash_force_push_message = "{[branch]s} ist auf dem Remote. Seine Commits zu squashen, schreibt sie neu, " ++
            "daher musst du danach einen Force-Push machen.",
        .begin_squash = "Squash beginnen",
        .edit_force_push = "Bearbeiten erfordert Force-Push",
        .edit_force_push_message = "{[branch]s} ist auf dem Remote. Die Nachricht eines seiner Commits zu " ++
            "bearbeiten, schreibt ihn neu, daher musst du danach einen Force-Push machen.",
        .begin_edit = "Bearbeiten beginnen",
        .autosquash_force_push = "Autosquash erfordert Force-Push",
        .autosquash_force_push_message = "{[branch]s} ist auf dem Remote. Seine Fixup- und Squash-Commits " ++
            "einzufalten, schreibt seine Commits neu, daher musst du danach einen Force-Push machen.",
        .begin_autosquash = "Autosquash beginnen",
        .restack_force_push = "Neu stapeln erfordert Force-Push",
        .restack_force_push_message = "{[branch]s} oder ein Branch darunter ist auf dem Remote. Neu zu stapeln, " ++
            "schreibt ihre Commits neu, daher musst du danach einen Force-Push machen.",
        .begin_restack = "Neu stapeln beginnen",
        .amend_force_push = "Ändern erfordert Force-Push",
        .amend_force_push_message = "Der letzte Commit von {[branch]s} ist schon auf dem Remote. Wenn du ihn " ++
            "änderst, musst du einen Force-Push des Branches machen, der seinen Verlauf dort neu schreibt.",
        .begin_amend = "Ändern beginnen",

        .newer_commits_on_remote = "Neuere Commits auf dem Remote",
        .push_rejected_message = "Das Remote hat Commits, die {[branch]s} nicht hat. Rufe sie ab und pushe dann " ++
            "erneut.",
        .publish_rejected_message = "Das Remote hat schon einen Branch {[branch]s}, mit Commits, die dieser nicht " ++
            "hat. Rufe sie ab, oder benenne diesen Branch um und veröffentliche ihn unter einem anderen Namen.",
        .fetch = "Abrufen",

        .abort = "Abbrechen",
        .nothing_to_abort = "Nichts wartet darauf, abgebrochen zu werden.",
        .abort_message = "Brichst du {[operation]s} ab, kommen der Branch und seine Dateien zurück in den Zustand " ++
            "davor. Was du gelöst hast, geht verloren.",
        .abort_patches_message = "Ein Abbruch bringt den Branch und seine Dateien zurück in den Zustand, bevor die " ++
            "Patches angewendet wurden. Was du gelöst hast, geht verloren.",

        .remove_repository = "Repository entfernen",
        .remove_repository_message = "Möchtest du {[name]s} ({[path]s}) wirklich aus GitDesk entfernen?",
        .repository_not_found = "Repository nicht gefunden",
        .remove_missing_message = "{[name]s} kann nicht geöffnet werden: Sein Ordner {[path]s} ist nicht mehr da " ++
            "oder enthält kein Repository. Möchtest du es aus GitDesk entfernen?",

        .delete_branch = "Branch löschen",
        .delete_branch_message = "Den Branch {[branch]s} löschen? Diese Aktion kann nicht widerrufen werden.",
        .switch_branch = "Branch wechseln",
        .switch_branch_message = "Du hast Änderungen auf {[branch]s}. Was möchtest du mit ihnen machen?",

        .stash_and_rebase = "Änderungen stashen und rebasen",
        .stash_and_reorder = "Änderungen stashen und verschieben",
        .stash_and_squash = "Änderungen stashen und squashen",
        .stash_and_edit_message = "Änderungen stashen und Nachricht bearbeiten",
        .stash_and_autosquash = "Änderungen stashen und autosquashen",
        .stash_and_restack = "Änderungen stashen und neu stapeln",
        .stash_and_pull = "Änderungen stashen und pullen",
        .stash_and_revert = "Änderungen stashen und Revert ausführen",
        .stash_and_cherry_pick = "Änderungen stashen und cherry-picken",
        .what_rebase = "Rebase",
        .what_reorder = "Verschieben",
        .what_squash = "Squash",
        .what_edit = "Bearbeiten",
        .what_autosquash = "Autosquash",
        .what_restack = "Neustapeln",
        .what_pull = "Pull",
        .what_revert = "Revert",
        .what_cherry_pick = "Cherry-Pick",
        .stash_before_message = "Deine Änderungen werden vor dem {[what]s} auf {[branch]s} gestasht und danach " ++
            "wiederhergestellt. Hält der Vorgang bei einem Konflikt an, bleiben sie gestasht: Stelle sie aus den " ++
            "gestashten Änderungen wieder her, sobald er abgeschlossen ist.",
        .stash_before_refused_message = "Beim {[what]s} würden deine Änderungen an {[files]s} überschrieben. " ++
            "Deine Änderungen werden davor auf {[branch]s} gestasht und danach wiederhergestellt. Hält der " ++
            "Vorgang bei einem Konflikt an, bleiben sie gestasht: Stelle sie aus den gestashten Änderungen wieder " ++
            "her, sobald er abgeschlossen ist.",
        .files_and_others = .{
            .one = "{[first]s}, {[second]s} und {[count]d} weitere Datei",
            .other = "{[first]s}, {[second]s} und {[count]d} weitere Dateien",
        },
        .in_the_way = "Beim {[what]s} würden deine Änderungen an {[files]s} überschrieben. Committe oder stashe " ++
            "sie zuerst.",
        .what_merge = "Merge",

        .trust_host = "{[host]s} vertrauen?",
        .trust_host_message = "Die Echtheit des Hosts „{[host]s}“ kann nicht festgestellt werden. Der " ++
            "Fingerabdruck des {[key_type]s}-Schlüssels ist {[fingerprint]s}. Möchtest du die Verbindung " ++
            "wirklich fortsetzen?",
        .trust = "Vertrauen",
    };
}
