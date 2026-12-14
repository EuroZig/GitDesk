//! The words of the repositories and of the menus of the sidebar's rows in German, of the type
//! `../en/repositories.zig` declares (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .missing_title = "„{[name]s}“ wurde nicht gefunden",
        .last_seen_at = "Es war zuletzt unter {[path]s}.",

        .update_from = "Aus {[branch]s} aktualisieren",
        .check_out_named = "{[branch]s} auschecken",
        .check_out_branch = "Branch auschecken",

        .in_new_window = "{[repository]s} in neuem Fenster",
        .in_worktree = "In {[worktree]s}",
        .tracked_by = "Verfolgt von {[branch]s}",
        .detached_at = "Losgelöst bei {[sha]s}",
        .detached = "Losgelöst",
    };
}
