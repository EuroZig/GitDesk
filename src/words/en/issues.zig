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
/// The same of a field that picks the branches and tags an issue is about.
no_about_ref_matches: []const u8,
no_about_ref_pickable: []const u8,

/// Why a write of the description failed, which another edited since the person began, and what
/// the detail says over it then.
description_changed: []const u8,

/// The help of a branch or a tag the issue selected is about that the repository has none of.
about_ref_missing: []const u8,

/// What a row of a field that picks the branches and tags an issue is about names, by its kind
/// (`RefKind`).
ref_kind_branch: []const u8,
ref_kind_remote_branch: []const u8,
ref_kind_tag: []const u8,

/// How many issues are not pushed, as the line under the list says it.
issues_not_pushed: Plural,
/// How many issues git-native-issuez could not merge by itself, and what resolves them.
issues_unmerged: Plural,

/// What a milestone waits for, as the help of its row of the sidebar says it: the names of the open
/// milestones it waits for, listed.
milestone_waits_for: []const u8,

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

/// Why an edit of the mirrors is refused, by the reason of its refusal (`MirrorRefusal`), with the
/// name, the alias, the address or the host it is refused for: the error of a row of the dialog
/// Edit Mirrors, and why Save failed. A name and an alias are as git-native-issuez takes them.
mirror_unnamed: []const u8,
mirror_name_invalid: []const u8,
mirror_alias_invalid: []const u8,
mirror_repeated: []const u8,
mirror_no_address: []const u8,
mirror_address_invalid: []const u8,
mirror_forge_unknown: []const u8,
mirror_repository_repeated: []const u8,
mirror_defaults: []const u8,
mirrors_no_work_tree: []const u8,

/// Why an edit of the workflow states is refused, by the reason of its refusal
/// (`WorkflowRefusal`), with the name it is refused for: the error of the dialog Edit Columns, and
/// why Save failed. A name is as git-native-issuez takes it.
workflow_states_none: []const u8,
workflow_state_unnamed: []const u8,
workflow_state_invalid: []const u8,
workflow_state_unlisted: []const u8,
workflow_state_repeated: []const u8,
workflow_states_no_work_tree: []const u8,
workflow_states_overridden: []const u8,

pub const en: @This() = .{
    .open_issue_count = .{ .one = "{[count]d} open issue", .other = "{[count]d} open issues" },
    .closed_issue_count = .{ .one = "{[count]d} closed issue", .other = "{[count]d} closed issues" },

    .no_issue_matches_filter = "No issue matches the filter",
    .no_open_issues = "No open issues",
    .no_closed_issues = "No closed issues",

    .no_issue_matches = "No issue matches",
    .no_issue_pickable = "No issue can be picked",
    .no_about_ref_matches = "No branch or tag matches",
    .no_about_ref_pickable = "No branch or tag can be picked",

    .description_changed = "The description changed since you began editing it. " ++
        "It is shown as it is now, and your text stays in the field: save it to write it over that.",

    .about_ref_missing = "No branch or tag of this name is in the repository",

    .ref_kind_branch = "Branch",
    .ref_kind_remote_branch = "Remote branch",
    .ref_kind_tag = "Tag",

    .issues_not_pushed = .{ .one = "{[count]d} issue not pushed", .other = "{[count]d} issues not pushed" },
    .issues_unmerged = .{
        .one = "{[count]d} issue could not be merged by itself: resolve it with git issue",
        .other = "{[count]d} issues could not be merged by themselves: resolve them with git issue",
    },

    .milestone_waits_for = "Waits for {[names]s}",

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

    .mirror_unnamed = "a mirror has no name",
    .mirror_name_invalid = "{[name]s} is not a mirror's name: a letter, then letters, digits and -, at most 64",
    .mirror_alias_invalid = "{[name]s} is not an alias: a letter, then letters, digits and -, at most 64",
    .mirror_repeated = "{[name]s} names two mirrors",
    .mirror_no_address = "a mirror has no address",
    .mirror_address_invalid = "{[address]s} is not a repository's address: like https://codeberg.org/acme/app " ++
        "or forgejo:host/acme/app",
    .mirror_forge_unknown = "which forge runs {[host]s}? GitHub, Gitea or Forgejo",
    .mirror_repository_repeated = "{[name]s} is the repository of another mirror",
    .mirror_defaults = "two mirrors are the default",
    .mirrors_no_work_tree = "the repository has no working tree, whose .gitissuez holds the mirrors",

    .workflow_states_none = "the list names no workflow state",
    .workflow_state_unnamed = "a workflow state has no name",
    .workflow_state_invalid = "{[name]s} is not a workflow state: states are lowercase letters, digits " ++
        "and '-', a letter first",
    .workflow_state_unlisted = "a state is renamed to {[name]s}, which the list doesn't hold",
    .workflow_state_repeated = "{[name]s} is named twice",
    .workflow_states_no_work_tree = "the repository has no working tree, whose .gitissuez holds the workflow states",
    .workflow_states_overridden = "git's config sets issue.workflowStates, which overrides .gitissuez",
};
