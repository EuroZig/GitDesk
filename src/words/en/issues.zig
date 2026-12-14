//! The words of the area Issues in English: how many issues the list shows, what it says while it
//! shows none, what a field that finds an issue says while it lists none, how many are not pushed
//! or could not be merged, and what the dialogs Edit Columns and Edit Mirrors say of what Save
//! removes (docs/adr/0286-issues-are-an-area-of-the-window.md,
//! docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;

/// How many issues the list shows, by what it shows: the open ones or the closed ones.
open_issue_count: Plural,
closed_issue_count: Plural,

/// What the list says while it shows none of the repository's issues: that the search or the label
/// hides them, else that none is open, or closed.
no_issue_matches_filter: []const u8,
no_open_issues: []const u8,
no_closed_issues: []const u8,

/// What the list of a field that finds an issue says while it lists none: that none matches what
/// is typed, else that the field can take none.
no_issue_matches: []const u8,
no_issue_pickable: []const u8,

/// Why a write of the description failed, which another edited since the person began, and what
/// the detail says over it then.
description_changed: []const u8,

/// How many issues are not pushed, as the line under the list says it.
issues_not_pushed: Plural,
/// How many issues git-native-issuez could not merge by itself, and what resolves them.
issues_unmerged: Plural,

/// The name of a workflow state + adds to the dialog Edit Columns, which its row starts with, and
/// the same with a number where a row has it.
new_state: []const u8,
new_state_numbered: []const u8,

/// What the dialog Edit Columns says under its list where states it removes have open issues: how
/// many, in which states, and where they show then.
removed_states: Plural,
/// What the dialog Edit Mirrors says under its list where mirrors it removes have ids of issues:
/// how many issues, on which mirrors, and that the issues stay.
removed_mirrors: Plural,

pub const en: @This() = .{
    .open_issue_count = .{ .one = "{[count]d} open issue", .other = "{[count]d} open issues" },
    .closed_issue_count = .{ .one = "{[count]d} closed issue", .other = "{[count]d} closed issues" },

    .no_issue_matches_filter = "No issue matches the filter",
    .no_open_issues = "No open issues",
    .no_closed_issues = "No closed issues",

    .no_issue_matches = "No issue matches",
    .no_issue_pickable = "No issue can be picked",

    .description_changed = "The description changed since you began editing it. " ++
        "It is shown as it is now, and your text stays in the field: save it to write it over that.",

    .issues_not_pushed = .{ .one = "{[count]d} issue not pushed", .other = "{[count]d} issues not pushed" },
    .issues_unmerged = .{
        .one = "{[count]d} issue could not be merged by itself: resolve it with git issue",
        .other = "{[count]d} issues could not be merged by themselves: resolve them with git issue",
    },

    .new_state = "new-state",
    .new_state_numbered = "new-state-{[number]d}",

    .removed_states = .{
        .one = "{[count]d} issue is in {[states]s}, which Save removes: it shows in a column of its own " ++
            "then, which takes no card.",
        .other = "{[count]d} issues are in {[states]s}, which Save removes: they show in a column of " ++
            "their own then, which takes no card.",
    },
    .removed_mirrors = .{
        .one = "{[count]d} issue has an id on {[mirrors]s}, which Save removes: the list shows it no more, " ++
            "and the issue stays, here and there.",
        .other = "{[count]d} issues have ids on {[mirrors]s}, which Save removes: the list shows them no " ++
            "more, and the issues stay, here and there.",
    },
};
