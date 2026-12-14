//! The words of times in German, of the type `../en/times.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .just_now = "gerade eben",
        .minutes_ago = .{ .one = "vor {[count]d} Minute", .other = "vor {[count]d} Minuten" },
        .hours_ago = .{ .one = "vor {[count]d} Stunde", .other = "vor {[count]d} Stunden" },
        .days_ago = .{ .one = "vor {[count]d} Tag", .other = "vor {[count]d} Tagen" },

        .fetched_just_now = "Gerade eben abgerufen",
        .fetched_minutes_ago = .{
            .one = "Zuletzt vor {[count]d} Minute abgerufen",
            .other = "Zuletzt vor {[count]d} Minuten abgerufen",
        },
        .fetched_hours_ago = .{
            .one = "Zuletzt vor {[count]d} Stunde abgerufen",
            .other = "Zuletzt vor {[count]d} Stunden abgerufen",
        },
        .fetched_days_ago = .{
            .one = "Zuletzt vor {[count]d} Tag abgerufen",
            .other = "Zuletzt vor {[count]d} Tagen abgerufen",
        },
        .fetched_at = "Zuletzt abgerufen: {[at]s}",
        .never_fetched = "Nie abgerufen",

        .committed_just_now = "Letzter Commit gerade eben",
        .committed_minutes_ago = .{
            .one = "Letzter Commit vor {[count]d} Minute",
            .other = "Letzter Commit vor {[count]d} Minuten",
        },
        .committed_hours_ago = .{
            .one = "Letzter Commit vor {[count]d} Stunde",
            .other = "Letzter Commit vor {[count]d} Stunden",
        },
        .committed_days_ago = .{
            .one = "Letzter Commit vor {[count]d} Tag",
            .other = "Letzter Commit vor {[count]d} Tagen",
        },
        .committed_at = "Letzter Commit: {[at]s}",
    };
}
