//! The words of the history in English: its header, its search, a commit's signature, the
//! comparison with another branch and its strategies, a commit's menu, and the move of commits by
//! the keyboard (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;

/// What a header counts while the first page of what it lists loads.
loading: []const u8,
/// The help of Back or Forward, `word`, with the place it goes to (`Chrome.back`, `Chrome.forward`).
goes_to: []const u8,

/// A commit's signature, in the words of what git says of it: good, signed with a key that is not
/// trusted, good and expired, signed with a key that expired or was revoked, unchecked as the key
/// is missing, bad, and unchecked, an SSH signature as git has no allowed signers file.
good_signature: []const u8,
untrusted_signature: []const u8,
expired_signature: []const u8,
expired_key_signature: []const u8,
revoked_key_signature: []const u8,
missing_key_signature: []const u8,
bad_signature: []const u8,
unchecked_ssh_signature: []const u8,
unchecked_signature: []const u8,
/// The key of a signature, by its kind and its id.
signature_key: []const u8,

/// The bar over the history of a branch behind its parent
/// (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
behind_parent: Plural,
/// What the history lists while it lists the commits that changed a file, and those of a person.
file_history: []const u8,
commits_by_filter: []const u8,
/// The item of a commit's menu that lists its author's commits.
show_commits_by: []const u8,
/// How many commits of one person the history lists: none, or their count.
no_commits_by: []const u8,
commits_by: Plural,
/// How many commits a search of the history found: none, or their count.
no_commits_found: []const u8,
commits_found: Plural,
/// How many entries the reflog lists.
reflog_count: Plural,
/// How many refs the area Refs lists, or a group of it shows, and while a search narrows it, how
/// many of them; what the list says while the search `text` finds no ref.
ref_count: Plural,
refs_shown: Plural,
no_ref_matches: []const u8,

/// The help and what VoiceOver says of the button of a commit's description, by whether it is
/// expanded: GitHub Desktop's tooltips, and its labels with the description named
/// (`expandable-commit-summary.tsx`).
collapse: []const u8,
collapse_description: []const u8,
expand: []const u8,
expand_description: []const u8,

/// The title of the button that opens the list of the branches to compare with, while none is
/// compared and while one is; the tabs of a comparison with the number of their commits.
compare: []const u8,
compare_branch: []const u8,
compare_ahead: []const u8,
compare_behind: []const u8,
/// What a tab of the comparison says while it lists no commit: Behind, and Ahead.
compare_behind_empty: []const u8,
compare_ahead_empty: []const u8,

/// What the comparison's button does by its strategy: bring the commits of the compared branch
/// into the current one by a merge or a squash, or rebase the current one, fast-forwarded where it
/// has no commit of its own.
compare_merges: Plural,
compare_squashes: Plural,
compare_moves_up: []const u8,
compare_applies: Plural,

/// git refuses to merge two branches with no commit in common, as GitHub Desktop says it.
unrelated_histories: []const u8,
/// What git foresees of bringing a branch into the current one, in GitHub Desktop's words of its
/// merge dialog and its comparison: that it checks, by a merge or a rebase, and that files will
/// conflict, likely where a rebase applies the commits one by one (docs/decisions.md, "A merge
/// says beforehand whether it conflicts").
checking_merge: []const u8,
checking_rebase: []const u8,
conflicts_merging: Plural,
conflicts_rebasing: Plural,

/// The compared branch where no comparison names one.
the_compared_branch: []const u8,
/// What each strategy does with the compared branch and the current one, as the menu of the
/// strategies describes it, whatever the commits are.
strategy_merge: []const u8,
strategy_squash: []const u8,
strategy_rebase: []const u8,

/// The item of a commit's menu that deletes its tags, and the one that exports the files of a tag.
delete_tags_item: Plural,
export_tag: []const u8,
/// The items of a commit's menu that move commits by the keyboard and that squash those selected,
/// for two or more (docs/adr/index.md#0184).
reorder_commits: []const u8,
squash_commits_item: []const u8,
/// What a move by the keyboard moves, as its hint says it: one commit by its summary, or how many.
moving_one: []const u8,
moving_commits: Plural,

pub const en: @This() = .{
    .loading = "Loading\u{2026}",
    .goes_to = "{[word]s} to {[place]s}",

    .good_signature = "Good signature",
    .untrusted_signature = "Signed with a key that is not trusted",
    .expired_signature = "Good signature that has expired",
    .expired_key_signature = "Signed with a key that has expired",
    .revoked_key_signature = "Signed with a key that was revoked",
    .missing_key_signature = "Signed, and can't be checked: the key is missing",
    .bad_signature = "Bad signature",
    .unchecked_ssh_signature = "Signed, and can't be checked: git has no allowed signers file",
    .unchecked_signature = "Signed, and can't be checked",
    .signature_key = "{[kind]s} key {[id]s}",

    .behind_parent = .{
        .one = "{[branch]s} is {[count]d} commit behind its parent {[parent]s}.",
        .other = "{[branch]s} is {[count]d} commits behind its parent {[parent]s}.",
    },
    .file_history = "History of {[path]s}",
    .commits_by_filter = "Commits by {[who]s}",
    .show_commits_by = "Show Commits by {[who]s}",
    .no_commits_by = "No commits by {[who]s}",
    .commits_by = .{ .one = "{[count]d} commit by {[who]s}", .other = "{[count]d} commits by {[who]s}" },
    .no_commits_found = "No commits found",
    .commits_found = .{ .one = "{[count]d} commit found", .other = "{[count]d} commits found" },
    .reflog_count = .{ .one = "{[count]d} entry", .other = "{[count]d} entries" },
    .ref_count = .{ .one = "{[count]d} ref", .other = "{[count]d} refs" },
    .refs_shown = .{ .one = "{[shown]d} of {[count]d} ref", .other = "{[shown]d} of {[count]d} refs" },
    .no_ref_matches = "No refs match \u{201c}{[text]s}\u{201d}",

    .collapse = "Collapse",
    .collapse_description = "Collapse commit description",
    .expand = "Expand",
    .expand_description = "Expand commit description",

    .compare = "Compare",
    .compare_branch = "Compare: {[branch]s}",
    .compare_ahead = "Ahead ({[count]d})",
    .compare_behind = "Behind ({[count]d})",
    .compare_behind_empty = "Your branch is up to date with the compared branch ({[branch]s})",
    .compare_ahead_empty = "The compared branch ({[branch]s}) is up to date with your branch",

    .compare_merges = .{
        .one = "This will merge {[count]d} commit from {[branch]s} into {[current]s}",
        .other = "This will merge {[count]d} commits from {[branch]s} into {[current]s}",
    },
    .compare_squashes = .{
        .one = "This will squash {[count]d} commit from {[branch]s} into one commit on {[current]s}",
        .other = "This will squash {[count]d} commits from {[branch]s} into one commit on {[current]s}",
    },
    .compare_moves_up = "This will move {[current]s} up to {[branch]s}",
    .compare_applies = .{
        .one = "This will update {[current]s} by applying its {[count]d} commit on top of {[branch]s}",
        .other = "This will update {[current]s} by applying its {[count]d} commits on top of {[branch]s}",
    },

    .unrelated_histories = "Unable to merge unrelated histories in this repository",
    .checking_merge = "Checking for ability to merge automatically\u{2026}",
    .checking_rebase = "Checking for ability to rebase automatically\u{2026}",
    .conflicts_merging = .{
        .one = "There will be {[count]d} conflicted file when merging {[branch]s} into {[current]s}",
        .other = "There will be {[count]d} conflicted files when merging {[branch]s} into {[current]s}",
    },
    .conflicts_rebasing = .{
        .one = "There will likely be {[count]d} conflicted file when rebasing {[current]s} onto {[branch]s}",
        .other = "There will likely be {[count]d} conflicted files when rebasing {[current]s} onto {[branch]s}",
    },

    .the_compared_branch = "the compared branch",
    .strategy_merge = "The commits of {[branch]s} are added to {[current]s} with a merge commit",
    .strategy_squash = "The commits of {[branch]s} are combined into one commit on {[current]s}",
    .strategy_rebase = "The commits of {[current]s} are applied again on top of {[branch]s}",

    .delete_tags_item = .{ .one = "Delete Tag {[tags]s}", .other = "Delete Tags {[tags]s}" },
    .export_tag = "Export {[tag]s} as ZIP\u{2026}",
    .reorder_commits = "Reorder {[count]d} Commits\u{2026}",
    .squash_commits_item = "Squash {[count]d} Commits\u{2026}",
    .moving_one = "Moving: {[summary]s}",
    .moving_commits = .{ .one = "Moving {[count]d} commit", .other = "Moving {[count]d} commits" },
};
