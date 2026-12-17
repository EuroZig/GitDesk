//! The hints and the errors of the fields of the forms in German, of the type `../en/forms.zig`
//! declares (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .required = "Erforderlich",
        .enter_new_name = "Gib einen neuen Namen ein",

        .will_be_saved_as = "Wird als {[name]s} gesichert",
        .will_be_started_as = "Wird als {[name]s} begonnen",
        .will_be_created_as = "Wird als {[name]s} erstellt",
        .will_be_renamed_as = "Wird in {[name]s} umbenannt",
        .will_be_added_as = "Wird als {[name]s} hinzugefügt",
        .will_be_pushed_as = "Wird als {[name]s} gepusht",

        .group_exists = "Eine Gruppe namens {[name]s} existiert bereits",
        .branch_exists = "Ein Branch namens {[name]s} existiert bereits",
        .tag_exists = "Ein Tag namens {[name]s} existiert bereits",
        .tag_exists_kept = "Ein Tag namens {[name]s} existiert bereits und bleibt erhalten",
        .remote_exists = "Ein Remote namens {[name]s} existiert bereits",

        .allowed_signers_hint = "Listet die SSH-Schlüssel, mit denen git eine Signatur prüft, eine Zeile pro " ++
            "Person. Ohne sie prüft git keine SSH-Signatur.",
        .template_text_hint = "Die erste Zeile ist die Zusammenfassung. Zeilen, die mit # beginnen, werden " ++
            "weggelassen. Schreibe <#Name#> für das, was du ersetzen sollst.",
        .value_no_bar = "Ein Wert kann kein | enthalten",
        .value_no_marks = "Ein Wert kann kein <# und kein #> enthalten",
        .value_one_line = "Ein Wert kann keinen Zeilenumbruch enthalten",
        .value_exists = "Der Platzhalter hat den Wert {[name]s} schon",
        .program_not_found_error = "GitDesk hat dieses Programm nicht gefunden",

        .enter_license_year = "Gib das Jahr ein, das die Lizenz nennt",
        .not_a_year = "Kein Jahr",

        .created_at = "Das Repository wird unter {[path]s} erstellt",
        .repository_known = "GitDesk hat dieses Repository schon",
        .holds_repository = "{[path]s} enthält schon ein Repository",
        .holds_worktree = "{[path]s} ist schon ein Worktree",
        .moved_to = "Der Worktree wird nach {[path]s} verschoben",
        .one_folder_name = "Muss der Name eines Ordners sein, ohne /",
        .names_no_folder = "Nennt keinen Ordner, in den geklont wird",
        .saving_removes_remote = "Beim Sichern wird das Remote origin entfernt",

        .checked_out_here = "Hier ausgecheckt",
        .checked_out_in = "Ausgecheckt in {[path]s}",
        .every_branch_checked_out = "Jeder Branch ist in einem Worktree ausgecheckt. Erstelle zuerst einen Branch.",

        .no_local_branch_named = "Kein lokaler Branch heißt {[name]s}",
        .other_than_production = "Muss ein anderer Branch als der Produktions-Branch sein",

        .path_within_repository = "Muss ein Pfad innerhalb des Repositorys sein",
        .submodule_there = "Dort ist schon ein Submodul",

        .diff_tool_hint = "Eine Zeile sh, in der $LOCAL und $REMOTE die verglichenen Dateien sind.",
        .merge_tool_hint = "Eine Zeile sh, in der $LOCAL und $REMOTE die beiden Seiten sind, $BASE ihre Basis " ++
            "und $MERGED die Datei, die gesichert wird.",

        .summary_too_long = "Die Zusammenfassung ist länger als 50 Zeichen",
        .fill_in_placeholder = "Fülle {[name]s} aus oder entferne es",

        .choose_branch = "Wähle einen Branch",
        .branch_gone = "Den Branch {[branch]s} gibt es nicht mehr",
        .already_on = "Schon auf {[branch]s}",

        .choose_remote = "Wähle ein Remote",
        .remote_gone = "Das Remote {[remote]s} gibt es nicht mehr",

        .other_home = "Gib den ganzen Pfad ein: GitDesk liest ~ nur als deinen Benutzerordner",
        .no_home = "Gib den ganzen Pfad ein: GitDesk kennt deinen Benutzerordner nicht",

        .not_an_email = "Keine E-Mail-Adresse",

        .no_such_label = "Kein solches Label",
        .not_open_milestone = "Kein offener Meilenstein",
        .no_such_issue = "Kein solches Issue",
        .title_one_line = "Schreibe den Titel in eine Zeile",
        .label_no_comma = "Ein Label hat kein Komma und keinen Zeilenumbruch",
        .under_itself = "Kann nicht unter sich selbst sein",
        .open_under_closed = "Ein offenes Issue kann nicht unter einem geschlossenen sein",
        .blocks_itself = "Kann sich nicht selbst blockieren",
        .waits_for_this = "Es wartet auf dieses Issue",
        .no_such_ref = "Kein solcher Branch und kein solches Tag",
        .ref_no_comma = "Ein Name mit Komma kann nicht geschrieben werden",
    };
}
