//! Why an action is withheld, in German, of the type `../en/withheld.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .no_repository_open = "Kein Repository ist geöffnet",
        .remote_busy = "Warte, bis der Vorgang mit dem Remote abgeschlossen ist",
        .rebase_waits = "Setze den Rebase zuerst fort oder brich ihn ab",
        .no_commits_yet = "Der Branch hat noch keine Commits: Committe zuerst darauf",
        .resolve_first = .{
            .one = "Löse zuerst {[count]d} Datei mit Konflikten",
            .other = "Löse zuerst {[count]d} Dateien mit Konflikten",
        },
        .continue_or_abort_first = "Setze zuerst {[operation]s} fort oder brich ab",
        .resolve_conflicted_first = "Löse zuerst die Dateien mit Konflikten",
        .no_issue_selected = "Kein Issue ist ausgewählt",
        .include_files = "Nimm eine oder mehrere geänderte Dateien in den Commit auf",

        .rebase_in_progress = "Rebase läuft",
        .cannot_publish_detached = "Ein losgelöster HEAD kann nicht veröffentlicht werden",

        .no_remote_to_fetch = "Das Repository hat kein Remote zum Abrufen",
        .no_remote_to_pull = "Das Repository hat kein Remote zum Pullen",
        .detached_pull = "HEAD ist losgelöst: Checke einen Branch aus, um in ihn zu pullen",
        .unborn_pull = "Der Branch hat noch keine Commits: Committe darauf und veröffentliche ihn zuerst",
        .unpublished_pull = "Der Branch ist nicht veröffentlicht: Veröffentliche ihn zuerst",
        .up_to_date_pull = "Der Branch ist auf dem neuesten Stand: Es gibt nichts zu pullen",
        .ahead_pull = "Das Remote hat keine Commits zum Pullen: Pushe stattdessen deine",
        .detached_push = "HEAD ist losgelöst: Checke einen Branch aus, um ihn zu pushen",
        .up_to_date_push = "Der Branch ist auf dem neuesten Stand: Es gibt nichts zu pushen",
        .behind_push = "Das Remote hat Commits, die der Branch nicht hat: Pulle sie zuerst",
        .diverged_push = "Der Branch und sein Remote haben sich auseinanderentwickelt: Pulle zuerst",
        .no_remote_to_push_to = "Das Repository hat kein Remote zum Pushen",

        .no_changes_to_stash = "Es gibt keine Änderungen zum Stashen",
        .stash_needs_branch = "Änderungen werden auf einem Branch mit einem Commit gestasht: Checke zuerst einen aus",
        .nothing_included_in_patch = "Keine Änderungen sind aufgenommen: Markiere die Dateien, die der Patch " ++
            "enthalten soll",
        .none_checked = "Keine Datei ist markiert: Markiere die Dateien zum Stashen",
        .all_checked = "Jede Datei ist markiert: „Alle Änderungen stashen“ stasht sie",

        .unborn_new_branch = "Der Branch hat noch keine Commits: Ein neuer Branch beginnt bei einem Commit",
        .select_reflog_entry = "Wähle einen Eintrag des Reflogs aus",

        .issue_closed = "Das Issue ist geschlossen",
        .open_sub_issues = "Ein Unter-Issue ist offen: Schließe zuerst die Unter-Issues",
        .issue_open = "Das Issue ist offen",
        .parent_closed = "Sein übergeordnetes Issue ist geschlossen: Öffne es zuerst wieder",
        .no_remote_to_sync = "Das Repository hat kein Remote, mit dem die Issues synchronisiert werden können",
        .issues_unread = "Die Issues sind noch nicht gelesen",
        .workflow_overridden = "Die Git-Konfiguration setzt issue.workflowStates, was .gitissuez überschreibt: " ++
            "Bearbeite die Spalten dort",

        .detached_rename = "HEAD ist losgelöst: Checke einen Branch aus, um ihn umzubenennen",
        .default_published = "Der Standard-Branch ist veröffentlicht und kann nicht umbenannt werden",
        .detached_delete = "HEAD ist losgelöst: Checke einen Branch aus, um ihn zu löschen",
        .default_undeletable = "Der Standard-Branch kann nicht gelöscht werden",

        .main_worktree_unrenamable = "Der Haupt-Worktree kann nicht umbenannt werden",
        .listed_worktree_unrenamable = "GitDesk führt diesen Worktree als eigenes Repository",

        .stacked_on_none = "Der Branch ist auf keinen anderen gestapelt: Wähle zuerst seinen übergeordneten " ++
            "unter „Übergeordneter Branch“",
        .stack_in_worktree = "Ein Branch des Stapels ist in einem anderen Worktree ausgecheckt",
        .stack_up_to_date = "Jeder Branch des Stapels ist schon auf seinem übergeordneten",

        .detached_rebase = "HEAD ist losgelöst: Checke einen Branch aus, um ihn zu rebasen",
        .detached_merge = "HEAD ist losgelöst: Checke einen Branch aus, um in ihn zu mergen",

        .nothing_waits = "Nichts wartet darauf, fortgesetzt zu werden",
        .last_conflict_ends = "Nichts wartet darauf, fortgesetzt zu werden: Die letzte Datei mit Konflikten zu " ++
            "lösen, beendet dies",
        .changes_at_edit_stop = "Committe oder verwirf deine Änderungen an verfolgten Dateien, um den Rebase " ++
            "fortzusetzen",
        .commit_not_applied_skip = "Keine der Änderungen des Commits ist angewendet: Überspringe ihn stattdessen",
        .patch_not_applied_skip = "Keine der Änderungen des Patches ist angewendet: Überspringe ihn stattdessen",

        .choose_compared = "Wähle zuerst einen Branch zum Vergleichen",
        .nothing_behind = "Der aktuelle Branch hat jeden Commit des verglichenen Branches",
        .shows_other = "Checke den gezeigten Branch aus, um ihn mit einem anderen zu vergleichen",
        .no_other_branch = "Das Repository hat keinen anderen Branch zum Vergleichen",

        .finish_moving = "Schließe zuerst das Verschieben der Commits ab",
        .other_branch_commits = "Checke den gezeigten Branch aus, um seine Commits zu ändern",
        .clear_comparison = "Beende den Vergleich, um die Commits des Verlaufs zu ändern",
        .clear_search = "Lösche die Suche, um die Commits des Verlaufs zu ändern",
        .show_all_to_change = "Blende alle Commits ein, um die Commits des Verlaufs zu ändern",
        .show_everyones_to_change = "Blende die Commits aller ein, um die Commits des Verlaufs zu ändern",
        .select_one_commit = "Wähle einen Commit aus",
        .select_to_reorder = "Wähle die Commits zum Verschieben aus",
        .select_to_squash = "Wähle zwei oder mehr Commits zum Squashen aus und öffne dann das Menü von einem",
        .merge_before_squash = "Ein Merge-Commit ist im Weg: Squashe Commits nach dem letzten Merge",
        .amend_latest_only = "Nur der neueste Commit des Branches kann geändert werden",
        .head_checked_out = "Der neueste Commit des Branches ist schon ausgecheckt",
        .reset_pushed = "Das Remote hat diesen Commit: Setze auf einen zurück, der nicht gepusht ist",
        .merge_before_reorder = "Ein Merge-Commit ist im Weg: Verschiebe Commits nach dem letzten Merge",
        .merge_before_edit = "Ein Merge-Commit ist im Weg: Bearbeite die Nachricht eines Commits nach dem " ++
            "letzten Merge",
        .untagged_commit = "Der Commit hat kein Tag",
        .merge_has_no_patch = "Ein Merge-Commit hat keinen Patch zum Sichern",
        .finish_amending = "Schließe zuerst das Ändern des letzten Commits ab",
        .merge_before_fixup = "Ein Merge-Commit ist im Weg: Korrigiere einen Commit nach dem letzten Merge",
        .no_fixups = "Der Branch hat keinen Fixup- oder Squash-Commit zum Einfalten",

        .select_one_file = "Wähle eine Datei aus",
        .nothing_to_compare = "Nur geänderte Dateien und Dateien von Commits öffnen sich im Diff-Werkzeug",
        .choose_diff_tool = "Wähle zuerst ein Diff-Werkzeug in den Einstellungen",
        .select_changed_file = "Wähle eine geänderte Datei aus",
        .select_several_files = "Wähle zwei oder mehr geänderte Dateien und öffne das Menü von einer",
    };
}
