//! The words of the issues in German, of the type `../en/issues.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md). A workflow state's name is an id
//! of git issue's, kept as English writes it.

pub fn de(comptime Area: type) Area {
    return .{
        .open_issue_count = .{ .one = "{[count]d} offenes Issue", .other = "{[count]d} offene Issues" },
        .closed_issue_count = .{ .one = "{[count]d} geschlossenes Issue", .other = "{[count]d} geschlossene Issues" },

        .no_issue_matches_filter = "Kein Issue passt zum Filter",
        .no_open_issues = "Keine offenen Issues",
        .no_closed_issues = "Keine geschlossenen Issues",

        .no_issue_matches = "Kein Issue passt",
        .no_issue_pickable = "Kein Issue kann ausgewählt werden",
        .no_about_ref_matches = "Kein Branch und kein Tag passt",
        .no_about_ref_pickable = "Kein Branch und kein Tag kann ausgewählt werden",

        .description_changed = "Die Beschreibung hat sich geändert, seit du begonnen hast, sie zu bearbeiten. " ++
            "Sie wird gezeigt, wie sie jetzt ist, und dein Text bleibt im Feld: Sichere ihn, um sie damit zu " ++
            "überschreiben.",

        .about_ref_missing = "Kein Branch und kein Tag dieses Namens ist im Repository",

        .ref_kind_branch = "Branch",
        .ref_kind_remote_branch = "Remote-Branch",
        .ref_kind_tag = "Tag",

        .issues_not_pushed = .{
            .one = "{[count]d} Issue nicht gepusht",
            .other = "{[count]d} Issues nicht gepusht",
        },
        .issues_unmerged = .{
            .one = "{[count]d} Issue konnte nicht von selbst gemergt werden: Löse es mit git issue",
            .other = "{[count]d} Issues konnten nicht von selbst gemergt werden: Löse sie mit git issue",
        },

        .milestone_waits_for = "Wartet auf {[names]s}",

        .mirror_unnamed = "Ein Spiegel hat keinen Namen",
        .mirror_name_invalid = "{[name]s} ist kein Name eines Spiegels: ein Buchstabe, dann Buchstaben, " ++
            "Ziffern und -, höchstens 64",
        .mirror_alias_invalid = "{[name]s} ist kein Alias: ein Buchstabe, dann Buchstaben, Ziffern und -, " ++
            "höchstens 64",
        .mirror_repeated = "{[name]s} benennt zwei Spiegel",
        .mirror_no_address = "Ein Spiegel hat keine Adresse",
        .mirror_address_invalid = "{[address]s} ist keine Adresse eines Repositorys: etwa " ++
            "https://codeberg.org/acme/app oder forgejo:host/acme/app",
        .mirror_forge_unknown = "Welche Forge läuft auf {[host]s}? GitHub, Gitea oder Forgejo",
        .mirror_repository_repeated = "{[name]s} ist das Repository eines anderen Spiegels",
        .mirror_defaults = "Zwei Spiegel sind der Standard",
        .mirrors_no_work_tree = "Das Repository hat kein Arbeitsverzeichnis, dessen .gitissuez die Spiegel " ++
            "enthält",

        .workflow_states_none = "Die Liste nennt keinen Workflow-Status",
        .workflow_state_unnamed = "Ein Workflow-Status hat keinen Namen",
        .workflow_state_invalid = "{[name]s} ist kein Workflow-Status: Status sind Kleinbuchstaben, Ziffern " ++
            "und „-“, ein Buchstabe zuerst",
        .workflow_state_unlisted = "Ein Status wird in {[name]s} umbenannt, den die Liste nicht enthält",
        .workflow_state_repeated = "{[name]s} ist zweimal genannt",
        .workflow_states_no_work_tree = "Das Repository hat kein Arbeitsverzeichnis, dessen .gitissuez die " ++
            "Workflow-Status enthält",
        .workflow_states_overridden = "Die Git-Konfiguration setzt issue.workflowStates, was .gitissuez " ++
            "überschreibt",

        .new_state = "new-state",
        .new_state_numbered = "new-state-{[number]d}",

        .removed_states = .{
            .one = "{[count]d} Issue ist in {[states]s}, was „Sichern“ entfernt: Es erscheint dann in einer " ++
                "eigenen Spalte, die keine Karte aufnimmt.",
            .other = "{[count]d} Issues sind in {[states]s}, was „Sichern“ entfernt: Sie erscheinen dann in " ++
                "einer eigenen Spalte, die keine Karte aufnimmt.",
        },
        .removed_mirrors = .{
            .one = "{[count]d} Issue hat eine ID auf {[mirrors]s}, was „Sichern“ entfernt: Die Liste zeigt es " ++
                "nicht mehr, und das Issue bleibt, hier und dort.",
            .other = "{[count]d} Issues haben IDs auf {[mirrors]s}, was „Sichern“ entfernt: Die Liste zeigt sie " ++
                "nicht mehr, und die Issues bleiben, hier und dort.",
        },
    };
}
