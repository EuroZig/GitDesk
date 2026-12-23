//! The words of the changes view and of the commit: the commit button, the
//! labels over the files, the counts and the filter, the options of the next
//! commit, and the gutter's menu. Their words in each language are in `src/words/en/changes.zig`.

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
const shortSha = @import("words.zig").shortSha;

/// The title of the commit button: amending the last commit, or committing
/// the `included` files to `branch`; on no branch, null, "Commit" alone, as GitHub Desktop's says.
pub fn commitButton(a: Allocator, language: Language, amending: bool, included: usize, branch: ?[]const u8) []const u8 {
    if (amending) return plain(language, .amend_last_commit);
    const to = branch orelse return plain(language, .commit_alone);
    if (included == 0) return say(a, language, .commit_to, .{ .branch = to });
    return say(a, language, .commit_files, .{ .count = count(included), .branch = to });
}

/// Which branch the changes are on: "Branch: main". While a rebase waits, the branch it rebases,
/// `rebased`, as GitHub Desktop's toolbar names it there: "Rebasing topic". On no branch, null, the
/// commit `head` HEAD is at, by the first characters of its sha, as GitHub Desktop's toolbar names
/// it: "On 4e99f16".
pub fn branchLabel(
    a: Allocator,
    language: Language,
    branch: ?[]const u8,
    rebased: ?[]const u8,
    head: ?[]const u8,
) []const u8 {
    if (rebased) |name| return say(a, language, .rebasing_branch, .{ .branch = name });
    if (branch) |name| return say(a, language, .branch_label, .{ .branch = name });
    const sha = shortSha(head orelse return M.texts.of(language).detached_head);
    return say(a, language, .on_commit, .{ .sha = sha });
}

/// The commit just made, by its summary.
pub fn lastCommit(a: Allocator, language: Language, summary: []const u8) []const u8 {
    return say(a, language, .committed, .{ .summary = summary });
}

/// What amend mode amends: the last commit, by its summary while the status lists it.
pub fn amendingCommit(a: Allocator, language: Language, summary: ?[]const u8) []const u8 {
    const said = summary orelse return plain(language, .amending_last_commit);
    return say(a, language, .amending_commit, .{ .summary = said });
}

/// The item of a changed file's menu that ignores every file of its
/// `extension`, which holds its dot.
pub fn ignoreExtension(a: Allocator, language: Language, extension: []const u8) []const u8 {
    return say(a, language, .ignore_extension, .{ .extension = extension });
}

/// The item of a changed file's menu, and of the menu bar, that discards the `files` changed
/// files selected, in GitHub Desktop's words: "Discard 3 Selected Changes…".
pub fn discardSelected(a: Allocator, language: Language, files: usize) []const u8 {
    return say(a, language, .discard_selected_changes, .{ .count = count(files) });
}

/// The item of those menus that ignores the `files` changed files selected, in GitHub Desktop's
/// words: "Ignore 3 Selected Files (Add to .gitignore)".
pub fn ignoreSelected(a: Allocator, language: Language, files: usize) []const u8 {
    return say(a, language, .ignore_selected_files, .{ .count = count(files) });
}

/// The item of those menus that copies the paths of the files selected, in GitHub Desktop's
/// words: "Copy Paths".
pub fn copyPaths(language: Language) []const u8 {
    return plain(language, .copy_paths);
}

/// The item of those menus that copies their paths within the repository, in GitHub Desktop's
/// words: "Copy Relative Paths".
pub fn copyRelativePaths(language: Language) []const u8 {
    return plain(language, .copy_relative_paths);
}

/// An item of the submenu Ignore Folder of a changed file's menu: the line it adds to
/// `.gitignore`, which names `folder` from the top of the working tree, as GitHub Desktop's items
/// do.
pub fn ignoreFolder(a: Allocator, folder: []const u8) []const u8 {
    return must(a.print("/{s}", .{folder}));
}

/// The item of a changed file's menu that tracks the file with Git LFS, or untracks it where
/// `.gitattributes` tracks it by its name; the item that tracks it is the machine's text, which
/// the menu bar shows while no changed file is selected.
pub fn lfsFile(language: Language, untrack: bool) []const u8 {
    return if (untrack) plain(language, .untrack_lfs_file) else M.texts.of(language).track_with_git_lfs;
}

/// The item of a changed file's menu that tracks every file of its `extension`, which holds its
/// dot, with Git LFS, or untracks them where `.gitattributes` tracks them.
pub fn lfsExtension(a: Allocator, language: Language, extension: []const u8, untrack: bool) []const u8 {
    if (untrack) return say(a, language, .untrack_lfs_extension, .{ .extension = extension });
    return say(a, language, .track_lfs_extension, .{ .extension = extension });
}

/// The item of the gutter's menu that discards `lines` changed lines; null for none.
pub fn discardLines(a: Allocator, language: Language, lines: usize) ?[]const u8 {
    if (lines == 0) return null;
    return say(a, language, .discard_lines, .{ .count = count(lines) });
}

/// The item of the gutter's menu that discards a run of `lines` changed lines of the `kind` it
/// holds, in GitHub Desktop's words of `getDiscardLabel` in `side-by-side-diff.tsx`: "Discard
/// Modified Lines…".
pub fn discardRun(a: Allocator, language: Language, kind: t.DiffRunKind, lines: usize) []const u8 {
    return switch (kind) {
        .added => say(a, language, .discard_added_lines, .{ .count = count(lines) }),
        .removed => say(a, language, .discard_removed_lines, .{ .count = count(lines) }),
        .modified => say(a, language, .discard_modified_lines, .{ .count = count(lines) }),
    };
}

/// How many files changed, in the working tree or in selected commits: "1 changed file",
/// "3 changed files".
pub fn changedFiles(a: Allocator, language: Language, files: usize) []const u8 {
    return say(a, language, .changed_files, .{ .count = count(files) });
}

/// How many changed files the changes view lists, `shown` of `total`, as its header says it: all of
/// them alone while the filter hides none, "12 changed files", else "3 of 12 changed files"
/// (docs/adr/index.md#0153).
pub fn shownFiles(a: Allocator, language: Language, shown: usize, total: usize) []const u8 {
    if (shown == total) return changedFiles(a, language, total);
    return say(a, language, .shown_files, .{ .shown = count(shown), .count = count(total) });
}

/// Why the changes view lists no file while the working tree has `total` changed files: the filter
/// hides them all.
pub fn filterHidesAll(a: Allocator, language: Language, total: usize) []const u8 {
    return say(a, language, .filter_hides_all, .{ .count = count(total) });
}

/// How many changed files are selected together, as the diff area says it in place of a diff:
/// "3 files selected".
pub fn filesSelected(a: Allocator, language: Language, files: usize) []const u8 {
    return say(a, language, .files_selected, .{ .count = count(files) });
}

/// An option of the filter with how many changed files it holds for: "New files (3)".
pub fn filterOption(a: Allocator, language: Language, option: t.FilterOption, files: u32) []const u8 {
    return say(a, language, .filter_option, .{ .option = option.text(language), .count = count(files) });
}

/// An option of the next commit as its menu offers it.
pub fn commitOption(language: Language, option: t.CommitOption) []const u8 {
    return switch (option) {
        .bypassHooks => plain(language, .bypass_hooks),
        .signedOffBy => plain(language, .signed_off_by),
        .allowEmpty => plain(language, .allow_empty),
    };
}

/// How many options of the next commit are on, as the button of their menu shows it: "1 option",
/// "2 options".
pub fn commitOptionsOn(a: Allocator, language: Language, on: usize) []const u8 {
    return say(a, language, .options_on, .{ .count = count(on) });
}

test "the commit button says what a click commits" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("Amend last commit", commitButton(a, .english, true, 2, "main"));
    try std.testing.expectEqualStrings("Commit to main", commitButton(a, .english, false, 0, "main"));
    try std.testing.expectEqualStrings("Commit 1 file to main", commitButton(a, .english, false, 1, "main"));
    try std.testing.expectEqualStrings("Commit 3 files to main", commitButton(a, .english, false, 3, "main"));
    try std.testing.expectEqualStrings("Commit 1,234 files to main", commitButton(a, .english, false, 1234, "main"));
    try std.testing.expectEqualStrings("Commit", commitButton(a, .english, false, 3, null));
}

test "the labels of the changes view" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const en: Language = .english;
    try std.testing.expectEqualStrings("Branch: main", branchLabel(a, en, "main", null, null));
    try std.testing.expectEqualStrings("On 4e99f16", branchLabel(a, en, null, null, "4e99f16c0a1b"));
    try std.testing.expectEqualStrings("Rebasing topic", branchLabel(a, en, null, "topic", "4e99f16c0a1b"));
    try std.testing.expectEqualStrings("Detached HEAD", branchLabel(a, en, null, null, null));
    try std.testing.expectEqualStrings("Committed: Fix it", lastCommit(a, en, "Fix it"));
    try std.testing.expectEqualStrings("Amending: Fix it", amendingCommit(a, en, "Fix it"));
    try std.testing.expectEqualStrings("Amending the last commit", amendingCommit(a, en, null));
    try std.testing.expectEqualStrings("Ignore All *.txt Files (Add to .gitignore)", ignoreExtension(a, en, ".txt"));
    try std.testing.expectEqualStrings("/docs/api", ignoreFolder(a, "docs/api"));
    try std.testing.expectEqualStrings("Add Signed-off-by", commitOption(en, .signedOffBy));
    try std.testing.expectEqualStrings("1 option", commitOptionsOn(a, en, 1));
    try std.testing.expectEqualStrings("3 options", commitOptionsOn(a, en, 3));
    try std.testing.expectEqualStrings("Untrack All *.psd Files from Git LFS", lfsExtension(a, en, ".psd", true));
    try std.testing.expectEqualStrings("Track with Git LFS", lfsFile(en, false));
}

test "the gutter's menu counts the lines it discards" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const en: Language = .english;
    try std.testing.expectEqual(null, discardLines(a, en, 0));
    try std.testing.expectEqualStrings("Discard Line\u{2026}", discardLines(a, en, 1).?);
    try std.testing.expectEqualStrings("Discard 3 Lines\u{2026}", discardLines(a, en, 3).?);
    try std.testing.expectEqualStrings("Discard Modified Lines\u{2026}", discardRun(a, en, .modified, 2));
    try std.testing.expectEqualStrings("Discard Added Line\u{2026}", discardRun(a, en, .added, 1));
    try std.testing.expectEqualStrings("Discard Removed Lines\u{2026}", discardRun(a, en, .removed, 3));
    // A mark of the gutter says what a click on it does, as `diff.hunk.toggleInclude` toggles a hunk
    // and `diff.line.toggleInclude` a run of Words.
    try std.testing.expectEqualStrings(
        "Partly included in the next commit: click to include all of it",
        t.Inclusion.text(.some, .english),
    );
}

test "the changes view counts the files that show against all, and the options of the filter count theirs" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const en: Language = .english;
    const expectEqualStrings = std.testing.expectEqualStrings;
    try expectEqualStrings("3 changed files", changedFiles(a, en, 3));
    try expectEqualStrings("12 changed files", shownFiles(a, en, 12, 12));
    try expectEqualStrings("3 of 12 changed files", shownFiles(a, en, 3, 12));
    try expectEqualStrings("0 of 1 changed file", shownFiles(a, en, 0, 1));
    try expectEqualStrings("1,000 of 2,500 changed files", shownFiles(a, en, 1000, 2500));
    try expectEqualStrings("The changed file doesn't match the filter", filterHidesAll(a, en, 1));
    try expectEqualStrings("None of the 12 changed files matches the filter", filterHidesAll(a, en, 12));
    try expectEqualStrings("3 files selected", filesSelected(a, en, 3));
    try expectEqualStrings("3 Dateien ausgewählt", filesSelected(a, .german, 3));
    try expectEqualStrings("Included in commit (3)", filterOption(a, en, .included, 3));
    try expectEqualStrings("Deleted files (0)", filterOption(a, en, .deleted, 0));
}
