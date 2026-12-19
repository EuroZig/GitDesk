//! The words in German of the cases of `types/issues.zig`, each table taking the enum it words, as
//! `../../en/types/issues.zig` says of each. A word a shell reads as a text of the machine too is the
//! machine's.

const Cases = @import("../../cases.zig").Cases;
const machine = @import("../machine.zig");

pub fn issueStateText(comptime State: type) Cases(State) {
    return .{
        .open = "Offen",
        .closed = "Geschlossen",
    };
}

pub fn issueStateHelp(comptime State: type) Cases(State) {
    return .{
        .open = "Die offenen Issues zeigen",
        .closed = "Die geschlossenen Issues zeigen",
    };
}

pub fn issuesLayoutText(comptime Layout: type) Cases(Layout) {
    return .{
        .list = machine.issues_list,
        .board = "Board",
        .graph = "Graph",
    };
}

pub fn issueCriterionText(comptime Criterion: type) Cases(Criterion) {
    return .{
        .created = "Erstellungsdatum",
        .updated = "Änderungsdatum",
        .priority = "Priorität",
        .state = "Status",
        .rank = "Manuell",
    };
}

pub fn issueCriterionNatural(comptime Criterion: type) Cases(Criterion) {
    return .{
        .created = "Neueste zuerst",
        .updated = "Neueste zuerst",
        .priority = "Höchste zuerst",
        .state = "Offene zuerst",
        .rank = "Oben zuerst",
    };
}

pub fn issueCriterionReversed(comptime Criterion: type) Cases(Criterion) {
    return .{
        .created = "Älteste zuerst",
        .updated = "Älteste zuerst",
        .priority = "Niedrigste zuerst",
        .state = "Erledigte zuerst",
        .rank = "Unten zuerst",
    };
}

pub fn issuesLayoutItem(comptime Layout: type) Cases(Layout) {
    return .{
        .list = "Als Liste zeigen",
        .board = "Als Board zeigen",
        .graph = "Als Graph zeigen",
    };
}
