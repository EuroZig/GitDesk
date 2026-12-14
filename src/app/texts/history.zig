//! The words of the history: its header, its search, the comparison with another branch
//! and its strategies, a commit's menu, and the move of commits by the
//! keyboard. Their words in each language are in `src/words/en/history.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../../app.zig");
const M = core.M;
const t = core.t;
const must = uim.must;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const count = words.count;
const Language = t.Language;
const listed = @import("words.zig").listed;

/// The help of Back or Forward, `word`, with the place it goes to: "Back to History", "Forward to
/// feature/login"; the word alone where it goes nowhere (`Chrome.back`, `Chrome.forward`).
pub fn goesTo(a: Allocator, language: Language, word: []const u8, place: ?[]const u8) []const u8 {
    return say(a, language, .goes_to, .{ .word = word, .place = place orelse return word });
}

/// A commit's signature as its details show it, in the words of what git says of it, with its
/// signer and its key, and how it stands, as Tower's mark of a signature shows it: green, yellow or
/// red (docs/decisions.md).
pub fn signatureLine(a: Allocator, language: Language, signature: t.Signature) t.SignatureLine {
    const standing: t.SignatureStanding, const text: words.PlainId = switch (signature.check) {
        .good => .{ .good, .good_signature },
        .untrusted => .{ .doubtful, .untrusted_signature },
        .expired => .{ .doubtful, .expired_signature },
        .expiredKey => .{ .doubtful, .expired_key_signature },
        .revokedKey => .{ .bad, .revoked_key_signature },
        .missingKey => .{ .doubtful, .missing_key_signature },
        .bad => .{ .bad, .bad_signature },
        .unchecked => .{ .doubtful, switch (signature.format) {
            .ssh => .unchecked_ssh_signature,
            .openpgp => .unchecked_signature,
        } },
    };
    const kind = signature.format.text(language);
    const key = if (signature.key) |id| say(a, language, .signature_key, .{ .kind = kind, .id = id }) else "";
    const detail = if (signature.signer) |signer|
        (if (key.len != 0) must(a.print("{s} · {s}", .{ signer, key })) else signer)
    else
        key;
    return .{ .standing = standing, .text = plain(language, text), .detail = detail };
}

/// How many commits a history has: "1 commit", "70 commits".
pub fn commitCount(a: Allocator, language: Language, commits: usize) []const u8 {
    return say(a, language, .commit_count, .{ .count = count(commits) });
}

/// The bar over the history of a branch behind its parent: "feature/ui is 2 commits behind its
/// parent feature/api." (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
pub fn behindParent(
    a: Allocator,
    language: Language,
    branch: []const u8,
    commits: usize,
    parent: []const u8,
) []const u8 {
    return say(a, language, .behind_parent, .{ .branch = branch, .count = count(commits), .parent = parent });
}

/// What the history lists while it lists the commits that changed a file: "History of
/// src/app.zig".
pub fn fileHistory(a: Allocator, language: Language, path: []const u8) []const u8 {
    return say(a, language, .file_history, .{ .path = path });
}

/// Who the history lists the commits of: "Commits by Ada Lovelace".
pub fn authorFilter(a: Allocator, language: Language, who: []const u8) []const u8 {
    return say(a, language, .commits_by_filter, .{ .who = who });
}

/// The item of a commit's menu that lists its author's commits: "Show Commits by Ada Lovelace".
pub fn showCommitsBy(a: Allocator, language: Language, who: []const u8) []const u8 {
    return say(a, language, .show_commits_by, .{ .who = who });
}

/// How many commits of one person the history lists: "No commits by Ada Lovelace", "1 commit by
/// Ada Lovelace", "12 commits by Ada Lovelace".
pub fn commitsBy(a: Allocator, language: Language, commits: usize, who: []const u8) []const u8 {
    if (commits == 0) return say(a, language, .no_commits_by, .{ .who = who });
    return say(a, language, .commits_by, .{ .count = count(commits), .who = who });
}

/// How many commits a search of the history found: "No commits found", "1 commit found",
/// "12 commits found".
pub fn commitsFound(a: Allocator, language: Language, commits: usize) []const u8 {
    if (commits == 0) return plain(language, .no_commits_found);
    return say(a, language, .commits_found, .{ .count = count(commits) });
}

/// How many entries the reflog lists: "No entries", "1 entry", "12 entries".
pub fn reflogCount(a: Allocator, language: Language, entries: usize) []const u8 {
    if (entries == 0) return M.texts.of(language).no_reflog_entries;
    return say(a, language, .reflog_count, .{ .count = count(entries) });
}

/// How many refs the area Refs lists of `all`: "No refs", "1 ref", "12 refs", and while a search
/// narrows it "3 of 12 refs".
pub fn refCount(a: Allocator, language: Language, shown: usize, all: usize, searched: bool) []const u8 {
    if (all == 0) return M.texts.of(language).no_refs;
    if (!searched) return refs(a, language, all);
    return say(a, language, .refs_shown, .{ .shown = count(shown), .count = count(all) });
}

/// "1 ref", "12 refs": how many refs a group of the area Refs shows.
pub fn refs(a: Allocator, language: Language, listed_refs: usize) []const u8 {
    return say(a, language, .ref_count, .{ .count = count(listed_refs) });
}

/// What the list of the refs says while the search `text` finds none: "No refs match “main”".
pub fn noRefMatches(a: Allocator, language: Language, text: []const u8) []const u8 {
    return say(a, language, .no_ref_matches, .{ .text = text });
}

/// The line under what moved HEAD in a row of the reflog: the commit's short sha and its summary,
/// and when HEAD moved there: "4e99f16 Fix it · 3 hours ago".
pub fn reflogByline(a: Allocator, short_sha: []const u8, summary: []const u8, moved: []const u8) []const u8 {
    if (summary.len == 0) return must(a.print("{s} \u{00b7} {s}", .{ short_sha, moved }));
    return must(a.print("{s} {s} \u{00b7} {s}", .{ short_sha, summary, moved }));
}

/// What moved HEAD to an entry of the reflog, and when, as the detail says it:
/// "reset: moving to HEAD~1 · 3 hours ago".
pub fn reflogMoved(a: Allocator, subject: []const u8, moved: []const u8) []const u8 {
    if (subject.len == 0) return moved;
    return must(a.print("{s} \u{00b7} {s}", .{ subject, moved }));
}

/// The help and what VoiceOver says of the button of a commit's description, by whether the
/// description is expanded: GitHub Desktop's tooltips, and its labels with the description named,
/// which the button alone shows whole (`expandable-commit-summary.tsx`).
pub fn descriptionToggle(language: Language, expanded: bool) t.DescriptionToggle {
    return if (expanded)
        .{ .expanded = true, .help = plain(language, .collapse), .label = plain(language, .collapse_description) }
    else
        .{ .expanded = false, .help = plain(language, .expand), .label = plain(language, .expand_description) };
}

/// The title of the button that opens the list of the branches to compare with: "Compare" while
/// none is compared, "Compare: topic" while `compared`, "topic", is.
pub fn compareTitle(a: Allocator, language: Language, compared: ?[]const u8) []const u8 {
    const branch = compared orelse return plain(language, .compare);
    return say(a, language, .compare_branch, .{ .branch = branch });
}

/// A tab of a comparison with the number of its commits: "Ahead (1)", "Behind (2)".
pub fn compareTab(a: Allocator, language: Language, tab: t.CompareTab, commits: usize) []const u8 {
    return switch (tab) {
        .ahead => say(a, language, .compare_ahead, .{ .count = count(commits) }),
        .behind => say(a, language, .compare_behind, .{ .count = count(commits) }),
    };
}

/// The counts of a branch to compare with, behind first, as GitHub Desktop's
/// `CompareBranchListItem` shows them: "0↓ 3↑".
pub fn compareBadge(a: Allocator, counts: t.AheadBehind) []const u8 {
    return must(a.print("{d}↓ {d}↑", .{ counts.behind, counts.ahead }));
}

/// What the tab `tab` of the comparison with `branch` says while it lists no commit.
pub fn compareEmpty(a: Allocator, language: Language, tab: t.CompareTab, branch: []const u8) []const u8 {
    return switch (tab) {
        .behind => say(a, language, .compare_behind_empty, .{ .branch = branch }),
        .ahead => say(a, language, .compare_ahead_empty, .{ .branch = branch }),
    };
}

/// What the comparison's button does by `strategy`: bring the `behind` commits of `branch` into
/// `current`, which has `ahead` commits `branch` hasn't.
pub fn compareMerge(
    a: Allocator,
    language: Language,
    strategy: t.MergeStrategy,
    behind: usize,
    ahead: usize,
    branch: []const u8,
    current: []const u8,
) []const u8 {
    return switch (strategy) {
        .merge => say(a, language, .compare_merges, .{ .count = count(behind), .branch = branch, .current = current }),
        .squash => say(a, language, .compare_squashes, .{
            .count = count(behind),
            .branch = branch,
            .current = current,
        }),
        .rebase => if (ahead == 0)
            say(a, language, .compare_moves_up, .{ .current = current, .branch = branch })
        else
            say(a, language, .compare_applies, .{ .current = current, .count = count(ahead), .branch = branch }),
    };
}

/// What git foresees of bringing `branch` into `current` by `strategy`, where it says more than the
/// commits brought, in GitHub Desktop's words of its merge dialog and its comparison: that it
/// checks, that `files` files will conflict, or that it can't merge; null where it merges without
/// a conflict. A rebase applies the commits one by one, and may conflict where the merge of the
/// two does not, or not where it does: its conflicts are foreseen as likely, which GitHub Desktop
/// doesn't foresee (docs/decisions.md, "A merge says beforehand whether it conflicts").
pub fn foreseen(
    a: Allocator,
    language: Language,
    strategy: t.MergeStrategy,
    preview: t.MergePreview,
    files: u32,
    branch: []const u8,
    current: []const u8,
) ?[]const u8 {
    const values = .{ .count = count(files), .branch = branch, .current = current };
    return switch (preview) {
        .loading => switch (strategy) {
            .merge, .squash => plain(language, .checking_merge),
            .rebase => plain(language, .checking_rebase),
        },
        .conflicts => switch (strategy) {
            .merge, .squash => say(a, language, .conflicts_merging, values),
            .rebase => say(a, language, .conflicts_rebasing, values),
        },
        .unrelated => plain(language, .unrelated_histories),
        .clean => null,
    };
}

/// What `strategy` does with the compared `branch` and the current branch `current`, as the menu
/// of the strategies describes it, whatever the commits are.
pub fn strategyDescription(
    a: Allocator,
    language: Language,
    strategy: t.MergeStrategy,
    branch: []const u8,
    current: []const u8,
) []const u8 {
    const values = .{ .branch = branch, .current = current };
    return switch (strategy) {
        .merge => say(a, language, .strategy_merge, values),
        .squash => say(a, language, .strategy_squash, values),
        .rebase => say(a, language, .strategy_rebase, values),
    };
}

/// The item of a commit's menu that deletes its `tags`: "Delete Tag v1", "Delete Tags v1 and v2".
pub fn deleteTags(a: Allocator, language: Language, tags: []const []const u8) ?[]const u8 {
    if (tags.len == 0) return null;
    return say(a, language, .delete_tags_item, .{ .count = count(tags.len), .tags = listed(a, language, tags) });
}

/// The item of a commit's menu that exports the files of its tag `tag`: "Export v1.0 as ZIP…".
pub fn exportTag(a: Allocator, language: Language, tag: []const u8) []const u8 {
    return say(a, language, .export_tag, .{ .tag = tag });
}

/// The name of the file Export as ZIP… and Save as Patch… propose: the repository's folder `name`
/// and `what`, a short SHA or the name of a ref, a slash of which becomes a dash, with the
/// extension of `kind`: "gitdesk-1a2b3c4.zip", "gitdesk-feature-login.zip".
pub fn savedName(a: Allocator, name: []const u8, what: []const u8, kind: t.SavedFile) []const u8 {
    const ref = must(a.dupe(u8, what));
    std.mem.replaceScalar(u8, ref, '/', '-');
    return must(a.print("{s}-{s}.{s}", .{ name, ref, @tagName(kind) }));
}

/// The item of a commit's menu that moves `commits` commits by the keyboard: "Reorder Commit",
/// "Reorder 3 Commits…"
/// (docs/adr/index.md#0184).
pub fn reorderCommits(a: Allocator, language: Language, commits: usize) []const u8 {
    if (commits == 1) return M.texts.of(language).reorder_commit;
    return say(a, language, .reorder_commits, .{ .count = count(commits) });
}

/// The item of a commit's menu, and of the menu Commit, that squashes `commits` commits selected,
/// in GitHub Desktop's words: "Squash 3 Commits…"; "Squash Commits…" for fewer than two.
pub fn squashCommitsItem(a: Allocator, language: Language, commits: usize) []const u8 {
    if (commits < 2) return M.texts.of(language).squash_commits_ellipsis;
    return say(a, language, .squash_commits_item, .{ .count = count(commits) });
}

/// What a move by the keyboard moves, as its hint says it: "Moving: Fix it" of one commit by its
/// `summary`, "Moving 3 commits". It names no key.
pub fn moving(a: Allocator, language: Language, commits: usize, summary: ?[]const u8) []const u8 {
    if (commits == 1) if (summary) |one| return say(a, language, .moving_one, .{ .summary = one });
    return say(a, language, .moving_commits, .{ .count = count(commits) });
}

test "a commit's menu names its tags, and the history counts its commits" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("Delete Tags v1 and v2", deleteTags(a, .english, &.{ "v1", "v2" }).?);
    try std.testing.expectEqualStrings("Delete Tag v1", deleteTags(a, .english, &.{"v1"}).?);
    try std.testing.expectEqualStrings("1 commit", commitCount(a, .english, 1));
    try std.testing.expectEqualStrings("1,234 commits", commitCount(a, .english, 1234));
}

test "a move by the keyboard words its item by the commits it moves, and its hint names no key" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const en: Language = .english;
    try std.testing.expectEqualStrings("Reorder Commit", reorderCommits(a, en, 1));
    try std.testing.expectEqualStrings("Reorder 3 Commits\u{2026}", reorderCommits(a, en, 3));
    try std.testing.expectEqualStrings("Moving: Fix it", moving(a, en, 1, "Fix it"));
    try std.testing.expectEqualStrings("Moving 1 commit", moving(a, en, 1, null));
    try std.testing.expectEqualStrings("Moving 2 commits", moving(a, en, 2, null));
}

test "the item that squashes the commits selected counts them where they are two or more" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("Squash Commits\u{2026}", squashCommitsItem(a, .english, 1));
    try std.testing.expectEqualStrings("Squash 2 Commits\u{2026}", squashCommitsItem(a, .english, 2));
}
