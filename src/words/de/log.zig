//! The words of the app's log in German, of the type `../en/log.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .log_sent = "Gesendet: {[action]s}",
        .log_started = "{[op]s} gestartet",
        .log_started_by = "{[op]s} gestartet von {[task]s}",
        .log_done = "{[op]s} erledigt",
        .log_cancelled = "{[op]s} abgebrochen",
        .log_failed = "{[op]s} fehlgeschlagen: {[name]s}",
        .log_failed_with = "{[op]s} fehlgeschlagen: {[name]s}: {[cause]s}",
        .log_step_done = ": erledigt",
        .log_step_failed = ": fehlgeschlagen: {[name]s}",
        .log_step_failed_with = ": fehlgeschlagen: {[name]s}: {[cause]s}",
        .log_more = " und {[count]d} weitere",
        .log_items = .{ .one = "{[count]d} Element", .other = "{[count]d} Elemente" },

        .log_file_name = "GitDesk-Protokoll {[day]s}.txt",
    };
}
