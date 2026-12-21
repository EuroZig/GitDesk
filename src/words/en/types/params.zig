//! The words in English of the cases of `types/params.zig`, each table taking the enum it words. A
//! word a shell reads as a text of the machine too is the machine's.

const Cases = @import("../../cases.zig").Cases;
const machine = @import("../machine.zig").en;

/// The words of a merge's strategies that the merge dialog's choice (`forms.zig`) reads too.
pub const create_merge_commit = "Create a merge commit";
pub const squash_and_merge = "Squash and merge";

/// An option of the filter of the changed files, as the popover offers it before its count.
pub fn filterOptionText(comptime Option: type) Cases(Option) {
    return .{
        .included = "Included in commit",
        .excluded = "Excluded from commit",
        .new = "New files",
        .modified = "Modified files",
        .deleted = "Deleted files",
    };
}

/// The title of an area's row of the sidebar and of its item of the View menu.
pub fn areaText(comptime Area: type) Cases(Area) {
    return .{
        .changes = "Changes",
        .history = "History",
        .issues = machine.issues,
        .stash = machine.stashed_changes,
        .reflog = machine.reflog,
        .files = "Files",
        .authors = "Authors",
        .refs = "Refs",
    };
}

/// The help of an area's row of the sidebar.
pub fn areaHelp(comptime Area: type) Cases(Area) {
    return .{
        .changes = "Show the changes of the working tree",
        .history = "Show the history of the current branch",
        .issues = "Show the issues the repository keeps",
        .stash = "Show the stashes of the repository",
        .reflog = "Show where HEAD was, to restore a lost commit or a deleted branch",
        .files = "Show the files of the last commit, each line beside the commit that last changed it",
        .authors = "Show who wrote the commits and worked on the issues, and how often over time",
        .refs = "Show every ref of the repository and what it points at, those that hold no files too",
    };
}

/// A strategy of a merge as the menu under the comparison's button offers it, and the button while
/// it is picked.
pub fn mergeStrategyText(comptime Strategy: type) Cases(Strategy) {
    return .{
        .merge = create_merge_commit,
        .squash = squash_and_merge,
        .rebase = "Rebase",
    };
}

/// Where the changes go when the branch is switched, without the branches it names.
pub fn leaveOrBringText(comptime Choice: type) Cases(Choice) {
    return .{
        .leave = "Leave my changes",
        .bring = "Bring my changes",
    };
}
