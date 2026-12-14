//! The words of the area Authors in German, of the type `../en/authors.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .author_count = .{ .one = "{[count]d} Person", .other = "{[count]d} Personen" },
        .authors_shown = .{ .one = "{[shown]d} von {[count]d} Person", .other = "{[shown]d} von {[count]d} Personen" },
        .no_author_matches = "Keine Person passt zu „{[text]s}“",

        .no_commits = "Keine Commits",
        .commit_count = .{ .one = "{[count]d} Commit", .other = "{[count]d} Commits" },
        .no_issues_worked_on = "An keinen Issues gearbeitet",
        .issues_worked_on = .{
            .one = "An {[count]d} Issue gearbeitet",
            .other = "An {[count]d} Issues gearbeitet",
        },

        .week_help = "Woche vom {[day]s}: {[commits]s}",
        .chart_one_week = .{
            .one = "{[count]d} Commit in der Woche vom {[day]s}",
            .other = "{[count]d} Commits in der Woche vom {[day]s}",
        },
        .chart_weeks = .{
            .one = "{[count]d} Commit in {[weeks]d} Wochen, vom {[first]s} bis {[last]s}",
            .other = "{[count]d} Commits in {[weeks]d} Wochen, vom {[first]s} bis {[last]s}",
        },
    };
}
