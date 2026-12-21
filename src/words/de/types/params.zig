//! The words in German of the cases of `types/params.zig`, each table taking the enum it words, as
//! `../../en/types/params.zig` says of each. A word a shell reads as a text of the machine too is the
//! machine's.

const Cases = @import("../../cases.zig").Cases;
const machine = @import("../machine.zig");

/// The words of a merge's strategies that the merge dialog's choice (`forms.zig`) reads too.
pub const create_merge_commit = "Merge-Commit erstellen";
pub const squash_and_merge = "Squashen und mergen";

pub fn filterOptionText(comptime Option: type) Cases(Option) {
    return .{
        .included = "Im Commit enthalten",
        .excluded = "Nicht im Commit enthalten",
        .new = "Neue Dateien",
        .modified = "Geänderte Dateien",
        .deleted = "Gelöschte Dateien",
    };
}

pub fn areaText(comptime Area: type) Cases(Area) {
    return .{
        .changes = "Änderungen",
        .history = "Verlauf",
        .issues = machine.issues,
        .stash = machine.stashed_changes,
        .reflog = machine.reflog,
        .files = "Dateien",
        .authors = "Personen",
        .refs = "Refs",
    };
}

pub fn areaHelp(comptime Area: type) Cases(Area) {
    return .{
        .changes = "Die Änderungen des Arbeitsverzeichnisses zeigen",
        .history = "Den Verlauf des aktuellen Branches zeigen",
        .issues = "Die Issues zeigen, die das Repository enthält",
        .stash = "Die Stashs des Repositorys zeigen",
        .reflog = "Zeigen, wo HEAD war, um einen verlorenen Commit oder einen gelöschten Branch wiederherzustellen",
        .files = "Die Dateien des letzten Commits zeigen, jede Zeile neben dem Commit, der sie zuletzt geändert hat",
        .authors = "Zeigen, wer die Commits geschrieben und an den Issues gearbeitet hat, und wie oft",
        .refs = "Jeden Ref des Repositorys zeigen und worauf er zeigt, auch die, die keine Dateien enthalten",
    };
}

pub fn mergeStrategyText(comptime Strategy: type) Cases(Strategy) {
    return .{
        .merge = create_merge_commit,
        .squash = squash_and_merge,
        .rebase = "Rebase",
    };
}

pub fn leaveOrBringText(comptime Choice: type) Cases(Choice) {
    return .{
        .leave = "Meine Änderungen lassen",
        .bring = "Meine Änderungen mitnehmen",
    };
}
