//! The words in English of the cases of `types/issues.zig`, each table taking the enum it words. A
//! word a shell reads as a text of the machine too is the machine's.

const Cases = @import("../../cases.zig").Cases;
const machine = @import("../machine.zig").en;

/// A state of an issue: the list's choice of what it shows, and the detail's state.
pub fn issueStateText(comptime State: type) Cases(State) {
    return .{
        .open = "Open",
        .closed = "Closed",
    };
}

/// The help of a state's choice over the list of issues.
pub fn issueStateHelp(comptime State: type) Cases(State) {
    return .{
        .open = "Show the open issues",
        .closed = "Show the closed issues",
    };
}

/// A layout of the issues, as the toolbar's control names it.
pub fn issuesLayoutText(comptime Layout: type) Cases(Layout) {
    return .{
        .list = machine.issues_list,
        .board = "Board",
        .graph = "Graph",
    };
}

/// What the list of the issues is sorted by, as a control names it, as Notes and Reminders name
/// their sorts.
pub fn issueCriterionText(comptime Criterion: type) Cases(Criterion) {
    return .{
        .created = "Date Created",
        .updated = "Date Updated",
        .priority = "Priority",
        .state = "State",
        .rank = "Manual",
    };
}

/// The direction of a criterion of the list's order, its natural order, as Reminders names the
/// directions of its sorts by what comes first.
pub fn issueCriterionNatural(comptime Criterion: type) Cases(Criterion) {
    return .{
        .created = "Newest First",
        .updated = "Newest First",
        .priority = "Highest First",
        .state = "Open First",
        .rank = "Top First",
    };
}

/// The direction of a criterion of the list's order, reversed.
pub fn issueCriterionReversed(comptime Criterion: type) Cases(Criterion) {
    return .{
        .created = "Oldest First",
        .updated = "Oldest First",
        .priority = "Lowest First",
        .state = "Done First",
        .rank = "Bottom First",
    };
}

/// The title of a layout's item of View.
pub fn issuesLayoutItem(comptime Layout: type) Cases(Layout) {
    return .{
        .list = "Show as List",
        .board = "Show as Board",
        .graph = "Show as Graph",
    };
}
