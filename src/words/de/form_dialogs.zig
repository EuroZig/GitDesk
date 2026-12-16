//! The words of the dialogs with a form and of the dialogs that pick a branch in German, of the type
//! `../en/form_dialogs.zig` declares (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .create_new_repository = "Neues Repository erstellen",
        .create_repository = "Repository erstellen",
        .add_local_repository = "Lokales Repository hinzufügen",
        .add_repository = "Repository hinzufügen",
        .clone_a_repository = "Repository klonen",
        .clone = "Klonen",
        .repository_settings = "Repository-Einstellungen",
        .save = "Sichern",
        .create_alias = "Alias erstellen",
        .add_worktree = "Worktree hinzufügen",
        .create_worktree = "Worktree erstellen",
        .create_a_branch = "Branch erstellen",
        .create_branch = "Branch erstellen",
        .rename_branch = "Branch umbenennen",
        .rename = "Umbenennen",
        .add_remote = "Remote hinzufügen",
        .add_submodule = "Submodul hinzufügen",
        .rename_remote = "Remote umbenennen",
        .edit_remote_url = "URL des Remotes bearbeiten",
        .create_a_tag = "Tag erstellen",
        .create_tag = "Tag erstellen",
        .squash_commits = "Commits squashen",
        .edit_commit_message = "Commit-Nachricht bearbeiten",
        .save_message = "Nachricht sichern",
        .set_up_git_flow = "Git-Flow einrichten",
        .set_up = "Einrichten",
        .start = "Beginnen",
        .finish = "Abschließen",

        .edit_last_message = "Die Nachricht von {[commit]s}, dem letzten Commit, wird geändert.",
        .edit_earlier_message = "{[commit]s} und die Commits danach werden mit der neuen Nachricht neu geschrieben.",
        .squash_count_commits = "{[count]d} Commits squashen",
        .rename_named_branch = "{[branch]s} umbenennen",
        .new_branch_at_commit = "Dein neuer Branch basiert auf dem Commit {[commit]s}.",
        .new_branch_on_current = "Dein neuer Branch basiert auf dem aktuell ausgecheckten Branch ({[branch]s}) " ++
            "und wird darauf gestapelt.",

        .edit_git_flow = "Git-Flow bearbeiten",
        .git_flow_kept = "Wird in der Git-Konfiguration des Repositorys gesichert, wo git flow und andere Apps, die " ++
            "Git-Flow kennen, sie lesen. „Einrichten“ erstellt den Entwicklungs-Branch aus dem " ++
            "Produktions-Branch, wo er fehlt.",
        .git_flow_feature = "Feature",
        .git_flow_bugfix = "Bugfix",
        .git_flow_release = "Release",
        .git_flow_hotfix = "Hotfix",
        .start_git_flow = "{[kind]s} beginnen",
        .git_flow_starts = "{[branch]s} wird aus {[base]s} erstellt, darauf gestapelt und ausgecheckt.",
        .git_flow_branch_starts = "Der Branch wird aus {[base]s} erstellt, darauf gestapelt und ausgecheckt.",
        .finish_git_flow = "{[kind]s} abschließen",
        .finish_git_flow_branch = "{[kind]s} „{[name]s}“ abschließen",
        .finish_git_flow_item = "{[kind]s} „{[name]s}“ abschließen\u{a0}…",
        .git_flow_merges = "Mergt {[branch]s} in {[base]s}.",
        .git_flow_merges_and_deletes = "Mergt {[branch]s} in {[base]s} und löscht ihn.",
        .git_flow_merges_and_tags = "Mergt {[branch]s} in {[base]s} und setzt dort ein Tag, mergt das Tag in " ++
            "{[into]s}.",
        .git_flow_merges_tags_and_deletes = "Mergt {[branch]s} in {[base]s} und setzt dort ein Tag, mergt das Tag " ++
            "in {[into]s} und löscht den Branch.",

        .rename_keeps_remote = "{[branch]s} ist auf dem Remote. Wird er hier umbenannt, behält der Branch auf dem " ++
            "Remote seinen Namen.",
        .rename_remote_follows = "Die Branches von {[remote]s} und die lokalen Branches, die sie verfolgen, " ++
            "erhalten den neuen Namen mit.",
        .push_branch = "Branch pushen",
        .push_named_branch = "Branch {[branch]s} pushen",
        .push_branch_item = "Branch {[branch]s} pushen\u{2026}",
        .push_branch_ellipsis = "Branch pushen\u{2026}",
        .push_tracks = "{[branch]s} hat keinen Upstream: Er verfolgt den Branch, zu dem er gepusht wird.",
        .remote_url_of = "Die URL, von der {[remote]s} abgerufen und zu der gepusht wird.",
        .tag_at = "Das Tag wird zu {[commit]s} hinzugefügt.",

        .no_remote_to_push = "Dieses Repository hat kein Remote. Gib die URL eines Remotes ein, um zu pushen und zu " ++
            "pullen.",
        .no_remote_to_publish = "Dieses Repository hat kein Remote. Gib die URL eines Remotes ein, und {[branch]s} " ++
            "wird dort veröffentlicht, sobald du sicherst.",
        .save_and_publish = "Sichern und Branch veröffentlichen",

        .ssh_own_way = "SSH-Agent und -Konfiguration",
        .connects_with_agent = "Die des SSH-Agents und die eigenen von ssh",
        .connects_with_files = "Die eigenen von ssh",
        .connects_with_none = "Kein Schlüssel",

        .clones_into = "Klont nach {[folder]s}",
        .edit_alias = "Alias bearbeiten",

        .merge_into = "In {[branch]s} mergen",
        .rebase_branch = "{[branch]s} rebasen",
        .start_rebase = "Rebase beginnen",
        .cherry_pick_title = "1 Commit auf einen Branch cherry-picken",
        .cherry_pick_button = "1 Commit cherry-picken",

        .will_merge = "Dies mergt {[picked]s} in {[current]s}",
        .will_squash = "Dies squasht die Commits von {[picked]s} zu einem Commit auf {[current]s}",
        .will_rebase = "Dies aktualisiert {[current]s}, indem seine Commits auf {[base]s} angewendet werden",
        .will_fast_forward = .{
            .one = "Dies spult {[current]s} um {[count]d} Commit vor, auf den Stand von {[base]s}",
            .other = "Dies spult {[current]s} um {[count]d} Commits vor, auf den Stand von {[base]s}",
        },
        .will_rebase_commits = .{
            .one = "Dies aktualisiert {[current]s}, indem sein {[count]d} Commit auf {[base]s} angewendet wird",
            .other = "Dies aktualisiert {[current]s}, indem seine {[count]d} Commits auf {[base]s} angewendet werden",
        },
        .up_to_date_with = "{[current]s} ist schon auf dem Stand von {[other]s}",
        .will_apply = "Dies wendet {[commit]s} auf {[branch]s} an",

        .review_branches = "Branches durchsehen",
        .review_message = "Diese Branches sind vollständig in {[default]s} gemergt oder haben seit sechs Monaten " ++
            "keinen Commit. Die ausgewählten Branches werden hier gelöscht; ein Branch eines Remotes bleibt.",
        .review_empty = "Kein Branch ist vollständig in {[default]s} gemergt, und keiner ist veraltet.",
        .delete_branches = .{ .one = "{[count]d} Branch löschen", .other = "{[count]d} Branches löschen" },
        .delete_no_branches = "Branches löschen",
        .review_unmerged = .{
            .one = "{[branches]s} ist nicht vollständig in {[default]s} gemergt: Beim Löschen gehen die Commits " ++
                "verloren, die {[default]s} nicht hat. Diese Aktion kann nicht widerrufen werden.",
            .other = "{[branches]s} sind nicht vollständig in {[default]s} gemergt: Beim Löschen gehen die " ++
                "Commits verloren, die {[default]s} nicht hat. Diese Aktion kann nicht widerrufen werden.",
        },
    };
}
