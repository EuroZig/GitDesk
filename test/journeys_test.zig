//! The journeys through GitDesk's app core, by slice of the app, and the check that each point of
//! the machine is reached by a journey, named in the maker's `never`, or listed as one the rounds
//! of the exploration alone reach (test/rounds_alone.zig).

test {
    _ = @import("journey_start.zig");
    _ = @import("journey_changes.zig");
    _ = @import("journey_completion.zig");
    _ = @import("journey_references.zig");
    _ = @import("journey_templates.zig");
    _ = @import("journey_groups.zig");
    _ = @import("journey_custom_tools.zig");
    _ = @import("journey_signing.zig");
    _ = @import("journey_ssh_keys.zig");
    _ = @import("journey_split.zig");
    _ = @import("journey_words.zig");
    _ = @import("journey_diff_text.zig");
    _ = @import("journey_remote.zig");
    _ = @import("journey_asking.zig");
    _ = @import("journey_branches.zig");
    _ = @import("journey_pinned.zig");
    _ = @import("journey_stacked.zig");
    _ = @import("journey_git_flow.zig");
    _ = @import("journey_review.zig");
    _ = @import("journey_history.zig");
    _ = @import("journey_search.zig");
    _ = @import("journey_exports.zig");
    _ = @import("journey_patches.zig");
    _ = @import("journey_log.zig");
    _ = @import("journey_links.zig");
    _ = @import("journey_issues.zig");
    _ = @import("journey_milestones.zig");
    _ = @import("journey_board.zig");
    _ = @import("journey_issue_order.zig");
    _ = @import("journey_issue_graph.zig");
    _ = @import("journey_columns.zig");
    _ = @import("journey_mirrors.zig");
    _ = @import("journey_files.zig");
    _ = @import("journey_authors.zig");
    _ = @import("journey_refs.zig");
    _ = @import("journey_dialogs.zig");
    _ = @import("journey_worktrees.zig");
    _ = @import("journey_submodules.zig");
    _ = @import("journey_outside.zig");
    _ = @import("journey_arrival.zig");
    _ = @import("journey_lasting.zig");
    _ = @import("journey_quit.zig");
    _ = @import("journey_windows.zig");
    _ = @import("journey_trail.zig");
    _ = @import("journey_notices.zig");
    _ = @import("journey_withheld.zig");
    _ = @import("journey_menu_bar.zig");
    _ = @import("journey_waiting.zig");
    // Each journey again, its session recorded and its log followed.
    _ = @import("follow_test.zig");
    // Last, so that its check runs after the journeys and finds their points gathered.
    _ = @import("rounds_alone.zig");
}
