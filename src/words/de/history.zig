//! The words of the history in German, of the type `../en/history.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md). The compared branch where no
//! comparison names one is in the dative, as the sentences of the strategies put it after „von“ and
//! „auf“.

pub fn de(comptime Area: type) Area {
    return .{
        .loading = "Wird geladen\u{a0}…",
        .goes_to = "{[word]s} zu {[place]s}",

        .good_signature = "Gültige Signatur",
        .untrusted_signature = "Signiert mit einem Schlüssel, dem nicht vertraut wird",
        .expired_signature = "Gültige Signatur, die abgelaufen ist",
        .expired_key_signature = "Signiert mit einem Schlüssel, der abgelaufen ist",
        .revoked_key_signature = "Signiert mit einem Schlüssel, der widerrufen wurde",
        .missing_key_signature = "Signiert, kann aber nicht geprüft werden: Der Schlüssel fehlt",
        .bad_signature = "Ungültige Signatur",
        .unchecked_ssh_signature = "Signiert, kann aber nicht geprüft werden: git hat keine Datei der erlaubten " ++
            "Signierenden",
        .unchecked_signature = "Signiert, kann aber nicht geprüft werden",
        .signature_key = "{[kind]s}-Schlüssel {[id]s}",

        .behind_parent = .{
            .one = "{[branch]s} ist {[count]d} Commit hinter seinem übergeordneten Branch {[parent]s}.",
            .other = "{[branch]s} ist {[count]d} Commits hinter seinem übergeordneten Branch {[parent]s}.",
        },
        .file_history = "Verlauf von {[path]s}",
        .commits_by_filter = "Commits von {[who]s}",
        .show_commits_by = "Commits von {[who]s} einblenden",
        .no_commits_by = "Keine Commits von {[who]s}",
        .commits_by = .{ .one = "{[count]d} Commit von {[who]s}", .other = "{[count]d} Commits von {[who]s}" },
        .no_commits_found = "Keine Commits gefunden",
        .commits_found = .{ .one = "{[count]d} Commit gefunden", .other = "{[count]d} Commits gefunden" },
        .reflog_count = .{ .one = "{[count]d} Eintrag", .other = "{[count]d} Einträge" },
        .ref_count = .{ .one = "{[count]d} Ref", .other = "{[count]d} Refs" },
        .refs_shown = .{ .one = "{[shown]d} von {[count]d} Ref", .other = "{[shown]d} von {[count]d} Refs" },
        .no_ref_matches = "Keine Refs passen zu „{[text]s}“",

        .collapse = "Reduzieren",
        .collapse_description = "Beschreibung des Commits reduzieren",
        .expand = "Erweitern",
        .expand_description = "Beschreibung des Commits erweitern",

        .compare = "Vergleichen",
        .compare_branch = "Vergleich: {[branch]s}",
        .compare_ahead = "Vorsprung ({[count]d})",
        .compare_behind = "Rückstand ({[count]d})",
        .compare_behind_empty = "Dein Branch ist auf dem Stand des verglichenen Branches ({[branch]s})",
        .compare_ahead_empty = "Der verglichene Branch ({[branch]s}) ist auf dem Stand deines Branches",

        .compare_merges = .{
            .one = "Dies mergt {[count]d} Commit von {[branch]s} in {[current]s}",
            .other = "Dies mergt {[count]d} Commits von {[branch]s} in {[current]s}",
        },
        .compare_squashes = .{
            .one = "Dies squasht {[count]d} Commit von {[branch]s} zu einem Commit auf {[current]s}",
            .other = "Dies squasht {[count]d} Commits von {[branch]s} zu einem Commit auf {[current]s}",
        },
        .compare_moves_up = "Dies bringt {[current]s} auf den Stand von {[branch]s}",
        .compare_applies = .{
            .one = "Dies aktualisiert {[current]s}, indem sein {[count]d} Commit auf {[branch]s} angewendet wird",
            .other = "Dies aktualisiert {[current]s}, indem seine {[count]d} Commits auf {[branch]s} angewendet werden",
        },

        .unrelated_histories = "Nicht verwandte Verläufe können in diesem Repository nicht gemergt werden",
        .checking_merge = "Es wird geprüft, ob automatisch gemergt werden kann\u{a0}…",
        .checking_rebase = "Es wird geprüft, ob automatisch rebast werden kann\u{a0}…",
        .conflicts_merging = .{
            .one = "Beim Mergen von {[branch]s} in {[current]s} wird es {[count]d} Datei mit Konflikten geben",
            .other = "Beim Mergen von {[branch]s} in {[current]s} wird es {[count]d} Dateien mit Konflikten geben",
        },
        .conflicts_rebasing = .{
            .one = "Beim Rebase von {[current]s} auf {[branch]s} wird es wahrscheinlich {[count]d} Datei mit " ++
                "Konflikten geben",
            .other = "Beim Rebase von {[current]s} auf {[branch]s} wird es wahrscheinlich {[count]d} Dateien mit " ++
                "Konflikten geben",
        },

        .the_compared_branch = "dem verglichenen Branch",
        .strategy_merge = "Die Commits von {[branch]s} kommen mit einem Merge-Commit zu {[current]s} hinzu",
        .strategy_squash = "Die Commits von {[branch]s} werden zu einem Commit auf {[current]s} zusammengefasst",
        .strategy_rebase = "Die Commits von {[current]s} werden erneut auf {[branch]s} angewendet",

        .delete_tags_item = .{ .one = "Tag {[tags]s} löschen", .other = "Tags {[tags]s} löschen" },
        .export_tag = "{[tag]s} als ZIP exportieren\u{a0}…",
        .reorder_commits = "{[count]d} Commits verschieben\u{a0}…",
        .squash_commits_item = "{[count]d} Commits squashen\u{a0}…",
        .moving_one = "Wird verschoben: {[summary]s}",
        .moving_commits = .{
            .one = "{[count]d} Commit wird verschoben",
            .other = "{[count]d} Commits werden verschoben",
        },
    };
}
