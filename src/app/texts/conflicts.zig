//! The words of what waits: the banner of an operation that stopped, and the
//! conflicts dialog with its rows. Their words in each language are in
//! `src/words/en/conflicts.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../../app.zig");
const t = core.t;
const must = uim.must;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const count = words.count;
const Language = t.Language;
const operationWords = @import("words.zig").operationWords;

/// What the banner of `operation` says: what is left to do, with the
/// number of `conflicts`, and what waits for it. A rebase stopped at an
/// `edit` step, `editing`, waits for the commit to be changed.
pub fn banner(a: Allocator, language: Language, operation: t.Operation, conflicts: u32, editing: bool) []const u8 {
    if (editing and conflicts == 0) return plain(language, .edit_stop);
    const waits = (operationWords(language, operation) orelse {
        if (conflicts == 0) return plain(language, .no_conflicted_left);
        return say(a, language, .conflicted_left, .{ .count = count(conflicts) });
    }).object;
    if (conflicts == 0) return say(a, language, .all_resolved_continue, .{ .operation = waits });
    return say(a, language, .resolve_to_continue, .{ .count = count(conflicts), .operation = waits });
}

/// The banner of a `git am` or a rebase that applies patches, `operation`, stopped at a patch that
/// is not applied, named by its `subject` where it is known: for a rebase, the commit picked
/// (docs/adr/index.md#0177,
/// docs/adr/index.md#0181).
pub fn patchNotApplied(a: Allocator, language: Language, operation: ?t.Operation, subject: ?[]const u8) []const u8 {
    if (operation == .rebase) {
        const said = subject orelse return plain(language, .current_commit_not_applied);
        return say(a, language, .commit_not_applied, .{ .subject = said });
    }
    const said = subject orelse return plain(language, .current_patch_not_applied);
    return say(a, language, .patch_not_applied, .{ .subject = said });
}

/// How the conflicts dialog names a side of an operation: by `name` in the choices of a row,
/// "Use the modified file from main", and with where it is, `at`, in what the conflict is,
/// "deleted on main".
const SideName = struct { at: []const u8, name: []const u8 };

/// The side named `name` that is on a branch, in a commit, or done by a revert, as `at` says.
fn side(a: Allocator, language: Language, comptime at: enum { on, in, by }, name: []const u8) SideName {
    const id: words.Id = comptime @field(words.Id, @tagName(at) ++ "_side");
    return .{ .at = say(a, language, id, .{ .side = name }), .name = name };
}

/// The model of the conflicts dialog of the status `s`: the operation that waits on its branch,
/// the files still conflicted and those resolved, and its words. At a patch a `git am` or a
/// rebase that applies patches stopped at that is not applied, it says so, has no rows, and skips
/// in place of continuing; a rebase's patch is a commit, applied to the base
/// (docs/adr/index.md#0177,
/// docs/adr/index.md#0181).
pub fn conflictsDialog(a: Allocator, language: Language, s: t.Status) t.ConflictsModel {
    // HEAD on no branch is named by what it is, as no branch.
    const branch = if (s.tip == .detached) plain(language, .the_detached_head) else s.branch;
    if (s.patchNotApplied) return if (s.operation == .rebase) .{
        .conflicts = &.{},
        .title = plain(language, .commit_not_applied_title),
        .summary = notAppliedSummary(
            a,
            language,
            s.patch,
            plain(language, .the_current_commit),
            plain(language, .the_base),
        ),
        .abortButton = abortOf(a, language, .rebase),
        .skipButton = plain(language, .skip_commit),
    } else .{
        .conflicts = &.{},
        .title = plain(language, .patch_not_applied_title),
        .summary = notAppliedSummary(a, language, s.patch, plain(language, .the_current_patch), branch),
        .abortButton = abortOf(a, language, .am),
        .skipButton = plain(language, .skip_patch),
    };
    const operation = s.operation;
    const resolved = s.resolved;
    const left = s.unresolved();
    const by_hand = s.conflicts.len - left;
    const current = side(a, language, .on, branch);
    // A side is named by a branch where GitHub Desktop names one, and by GitDesk's words where
    // git keeps none
    // (docs/adr/0246-the-sides-of-a-conflict-are-named-as-github-desktop-names-them.md).
    const merged = side(a, language, .on, s.mergedBranch orelse plain(language, .the_merged_branch));
    const rebased = if (s.rebasedBranch) |name|
        side(a, language, .on, name)
    else
        side(a, language, .in, plain(language, .the_commit_applied));
    // Nothing is said of resolving where no file was conflicted: at an `edit` step, and at a pick
    // that brings nothing
    // (docs/adr/index.md#0188).
    const summary: ?[]const u8 = if (left > 0)
        say(a, language, .conflicted_files, .{ .count = count(left) })
    else if (by_hand + resolved.len > 0)
        plain(language, .all_conflicted_resolved)
    else
        null;
    const waiting = operation orelse .conflictsLeft;
    const head: SideName, const incoming: SideName = switch (waiting) {
        .merge => .{ current, merged },
        // A rebase replays the commits of the branch on the base: HEAD is the base, and the
        // commit applied is of the branch rebased.
        .rebase => .{ side(a, language, .on, plain(language, .the_base)), rebased },
        .cherryPick => .{ current, side(a, language, .in, plain(language, .the_picked_commit)) },
        .revert => .{ current, side(a, language, .by, plain(language, .the_revert)) },
        // A patch is applied to the current branch, as a picked commit is.
        .am => .{ current, side(a, language, .in, plain(language, .the_patch)) },
        .conflictsLeft => .{ current, side(a, language, .in, plain(language, .the_incoming_changes)) },
    };
    // GitHub Desktop's title, "Resolve conflicts before Merge" (docs/decisions.md), and the buttons
    // in title case; nothing waits to be continued or aborted where the conflicts are a command's
    // that is over: they are resolved, or left as they are
    // (docs/adr/0248-the-conflicts-a-stash-pop-left-are-resolved-and-not-aborted.md).
    const title: []const u8, const abort: ?[]const u8, const go_on: ?[]const u8 =
        if (operationWords(language, waiting)) |named| .{
            say(a, language, .resolve_conflicts_before, .{ .operation = named.title }),
            say(a, language, .abort_operation, .{ .operation = named.title }),
            say(a, language, .continue_operation, .{ .operation = named.title }),
        } else .{ plain(language, .resolve_conflicts), null, null };
    const rows = must(a.alloc(t.ConflictedFile, left));
    // The files resolved, under the conflicted ones: first those resolved by hand, which git
    // holds conflicted still and the continue adds, with no undo, as GitHub Desktop draws them;
    // then those git holds resolved, whose undo makes the conflict again
    // (docs/adr/index.md#0173, docs/decisions.md).
    const done = must(a.alloc(t.ResolvedFile, by_hand + resolved.len));
    var at_row: usize = 0;
    var at_done: usize = 0;
    for (s.conflicts) |c| {
        const file: t.Path = .{ .path = c.path };
        if (c.resolvedByHand()) {
            done[at_done] = .{
                .path = c.path,
                .folder = file.folder(),
                .name = file.name(),
                .resolution = plain(language, .no_conflicts_remaining),
                .undo = false,
            };
            at_done += 1;
            continue;
        }
        const both_deleted = c.head == .deleted and c.incoming == .deleted;
        rows[at_row] = .{
            .path = c.path,
            .folder = file.folder(),
            .name = file.name(),
            .conflict = conflictOf(a, language, c, head, incoming),
            .marked = if (c.marked) |n| say(a, language, .marked_conflicts, .{ .count = count(n) }) else null,
            .useHead = if (both_deleted) plain(language, .delete_the_file) else useSide(a, language, c.head, head),
            .useIncoming = if (both_deleted) null else useSide(a, language, c.incoming, incoming),
        };
        at_row += 1;
    }
    for (done[at_done..], resolved) |*row, path| {
        const file: t.Path = .{ .path = path };
        row.* = .{
            .path = path,
            .folder = file.folder(),
            .name = file.name(),
            .resolution = plain(language, .resolved),
        };
    }
    return .{
        .conflicts = rows,
        .resolved = done,
        .title = title,
        .summary = summary,
        .elsewhere = if (left > 0) plain(language, .resolve_elsewhere) else null,
        .abortButton = abort,
        .continueButton = go_on,
    };
}

/// The button that aborts `operation`, which waits: the title of the confirmation it opens too.
fn abortOf(a: Allocator, language: Language, operation: t.Operation) []const u8 {
    return say(a, language, .abort_operation, .{ .operation = operationWords(language, operation).?.title });
}

/// What the conflicts dialog says of a patch that is not applied, named by its `subject` where it
/// is known, else as `current`, on `branch`.
fn notAppliedSummary(
    a: Allocator,
    language: Language,
    subject: ?[]const u8,
    current: []const u8,
    branch: []const u8,
) []const u8 {
    const patch = if (subject) |said| say(a, language, .quoted, .{ .text = said }) else current;
    return say(a, language, .not_applied_summary, .{ .patch = patch, .branch = branch });
}

/// What each side did to the conflicted file `c`, the sides named `head` and `incoming`:
/// "Modified on main, deleted on the merged branch", "Added on main and on the merged branch".
fn conflictOf(a: Allocator, language: Language, c: t.Conflict, head: SideName, incoming: SideName) []const u8 {
    return switch (c.head) {
        inline else => |did| switch (c.incoming) {
            inline else => |it_did| say(
                a,
                language,
                comptime @field(words.Id, "conflict_" ++ @tagName(did) ++ "_" ++ @tagName(it_did)),
                .{ .head = head.at, .incoming = incoming.at },
            ),
        },
    };
}

/// The choice that takes the side named `side`, which did `change` to the file.
fn useSide(a: Allocator, language: Language, change: t.SideChange, by: SideName) []const u8 {
    return switch (change) {
        .modified => say(a, language, .use_modified_from, .{ .side = by.name }),
        .added => say(a, language, .use_added_from, .{ .side = by.name }),
        .deleted => say(a, language, .delete_as_side_did, .{ .side = by.name }),
    };
}

test "the conflicts dialog's buttons and its own titles are in title case, and so are the form dialogs'" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectTitleCase = @import("words.zig").expectTitleCase;
    for (std.enums.values(t.Operation)) |operation| {
        for ([_]bool{ false, true }) |not_applied| {
            const model = conflictsDialog(a, .english, .{
                .version = 1,
                .branch = "main",
                .defaultBranch = "main",
                .branches = &.{"main"},
                .published = &.{},
                .remote = false,
                .ahead = 0,
                .behind = 0,
                .unpushedTags = 0,
                .changes = &.{},
                .operation = operation,
                .patchNotApplied = not_applied and (operation == .am or operation == .rebase),
                .conflicts = &.{},
                .resolved = &.{},
                .commits = &.{},
                .totalCommits = 0,
            });
            // GitHub Desktop's title of an operation that waits stays as it has it (docs/decisions.md).
            if (!std.mem.startsWith(u8, model.title, "Resolve conflicts")) try expectTitleCase(.english, model.title);
            if (model.abortButton) |button| try expectTitleCase(.english, button);
            if (model.continueButton) |button| try expectTitleCase(.english, button);
            if (model.skipButton) |button| try expectTitleCase(.english, button);
        }
    }
    try expectTitleCase(.english, plain(.english, .start_rebase));
    try expectTitleCase(.english, plain(.english, .cherry_pick_title));
    try expectTitleCase(.english, plain(.english, .cherry_pick_button));
}

test "a banner names what waits and counts the conflicted files" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    const en: Language = .english;
    try expectEqualStrings("Resolve 2 conflicted files to continue the merge", banner(a, en, .merge, 2, false));
    try expectEqualStrings(
        "Resolve 1 conflicted file to continue the cherry-pick",
        banner(a, en, .cherryPick, 1, false),
    );
    try expectEqualStrings("All conflicts are resolved: continue the rebase", banner(a, en, .rebase, 0, false));
    try expectEqualStrings("1 conflicted file left", banner(a, en, .conflictsLeft, 1, false));
    try expectEqualStrings("Resolve 1 conflicted file to continue applying patches", banner(a, en, .am, 1, false));
    try expectEqualStrings("All conflicts are resolved: continue applying patches", banner(a, en, .am, 0, false));
    try expectEqualStrings("1,234 conflicted files left", banner(a, en, .conflictsLeft, 1234, false));
    try expectEqualStrings(
        "The rebase stopped so that you can change a commit. " ++
            "Commit or discard your changes to tracked files, then continue.",
        banner(a, .english, .rebase, 0, true),
    );
    try expectEqualStrings(
        "The patch \u{201c}Change a on topic\u{201d} is not applied: skip it, or abort applying patches",
        patchNotApplied(a, .english, .am, "Change a on topic"),
    );
    try expectEqualStrings(
        "The current patch is not applied: skip it, or abort applying patches",
        patchNotApplied(a, .english, .am, null),
    );
    try expectEqualStrings(
        "The commit \u{201c}Make a executable\u{201d} is not applied: skip it, or abort the rebase",
        patchNotApplied(a, .english, .rebase, "Make a executable"),
    );
    try expectEqualStrings(
        "The current commit is not applied: skip it, or abort the rebase",
        patchNotApplied(a, .english, .rebase, null),
    );
}

test "the conflicts dialog of a patch that is not applied says so, has no rows, and skips in place of continuing" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    var s: t.Status = .{
        .version = 1,
        .branch = "main",
        .defaultBranch = "main",
        .branches = &.{"main"},
        .published = &.{},
        .remote = false,
        .ahead = 0,
        .behind = 0,
        .unpushedTags = 0,
        .changes = &.{},
        .operation = .am,
        .patchNotApplied = true,
        .patch = "Change a on topic",
        .conflicts = &.{},
        .resolved = &.{"a.txt"},
        .commits = &.{},
        .totalCommits = 0,
    };
    const model = conflictsDialog(a, .english, s);
    try expectEqualStrings("Patch Not Applied", model.title);
    try expectEqualStrings(
        "None of the changes of \u{201c}Change a on topic\u{201d} are in main: they don't apply to its files, " ++
            "or each conflict was resolved to main's side.",
        model.summary.?,
    );
    try std.testing.expectEqual(0, model.conflicts.len);
    try std.testing.expectEqual(0, model.resolved.len);
    try expectEqualStrings("Skip Patch", model.skipButton.?);
    try expectEqualStrings("Abort Applying Patches", model.abortButton.?);
    try std.testing.expectEqual(null, model.continueButton);
    s.patch = null;
    try expectEqualStrings(
        "None of the changes of the current patch are in main: they don't apply to its files, " ++
            "or each conflict was resolved to main's side.",
        conflictsDialog(a, .english, s).summary.?,
    );
    // A `git am` with a conflict continues, and skips nothing.
    s.patchNotApplied = false;
    s.conflicts = &.{.{ .path = "a.txt", .head = .modified, .incoming = .modified }};
    const conflicted = conflictsDialog(a, .english, s);
    try expectEqualStrings("Continue Applying Patches", conflicted.continueButton.?);
    try std.testing.expectEqual(null, conflicted.skipButton);
    // On no branch, HEAD's side is named as no branch.
    s.tip = .detached;
    s.branch = "";
    const detached = conflictsDialog(a, .english, s).conflicts[0];
    try expectEqualStrings("Use the modified file from the detached HEAD", detached.useHead);
}

test "a conflicted row counts the conflicts its markers mark, and one with none left is resolved" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    const expectEqual = std.testing.expectEqual;
    var s: t.Status = .{
        .version = 1,
        .branch = "main",
        .defaultBranch = "main",
        .branches = &.{"main"},
        .published = &.{},
        .remote = false,
        .ahead = 0,
        .behind = 0,
        .unpushedTags = 0,
        .changes = &.{},
        .operation = .merge,
        .conflicts = &.{
            .{ .path = "one.txt", .head = .modified, .incoming = .modified, .marked = 1 },
            .{ .path = "three.txt", .head = .added, .incoming = .added, .marked = 3 },
            .{ .path = "done.txt", .head = .modified, .incoming = .modified, .marked = 0 },
            .{ .path = "picture.png", .head = .modified, .incoming = .modified },
            .{ .path = "gone.txt", .head = .modified, .incoming = .deleted },
        },
        .resolved = &.{"taken.txt"},
        .commits = &.{},
        .totalCommits = 0,
    };
    var model = conflictsDialog(a, .english, s);
    try expectEqual(4, model.conflicts.len);
    try expectEqualStrings("1 conflict", model.conflicts[0].marked.?);
    try expectEqualStrings("3 conflicts", model.conflicts[1].marked.?);
    // A binary file and one a side deleted have no markers to count: they are conflicted still.
    try expectEqualStrings("picture.png", model.conflicts[2].path);
    try expectEqual(null, model.conflicts[2].marked);
    try expectEqual(null, model.conflicts[3].marked);
    try expectEqualStrings("4 conflicted files", model.summary.?);
    // The file with no marker left is resolved, as GitHub Desktop draws it: first of the resolved
    // rows, with no undo; the one git holds resolved has one.
    try expectEqual(2, model.resolved.len);
    try expectEqualStrings("done.txt", model.resolved[0].path);
    try expectEqualStrings("No conflicts remaining", model.resolved[0].resolution);
    try expectEqual(false, model.resolved[0].undo);
    try expectEqualStrings("taken.txt", model.resolved[1].path);
    try expectEqual(true, model.resolved[1].undo);
    try expectEqual(4, s.unresolved());
    // Each resolved by hand or by git: the dialog says all are, and continues.
    s.conflicts = &.{.{ .path = "done.txt", .head = .modified, .incoming = .modified, .marked = 0 }};
    model = conflictsDialog(a, .english, s);
    try expectEqual(0, model.conflicts.len);
    try expectEqualStrings("All conflicted files have been resolved", model.summary.?);
    try expectEqual(null, model.elsewhere);
    try expectEqualStrings("Continue Merge", model.continueButton.?);
    try expectEqual(0, s.unresolved());
    s.resolved = &.{};
    try expectEqualStrings("All conflicted files have been resolved", conflictsDialog(a, .english, s).summary.?);
}

test "the conflicts dialog speaks of resolving only where a file was conflicted" {
    // docs/adr/index.md#0188
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    const expectEqual = std.testing.expectEqual;
    var s: t.Status = .{
        .version = 1,
        .branch = "main",
        .defaultBranch = "main",
        .branches = &.{"main"},
        .published = &.{},
        .remote = false,
        .ahead = 0,
        .behind = 0,
        .unpushedTags = 0,
        .changes = &.{},
        .operation = .cherryPick,
        .conflicts = &.{.{ .path = "a.txt", .head = .modified, .incoming = .modified }},
        .resolved = &.{"b.txt"},
        .commits = &.{},
        .totalCommits = 0,
    };
    // A file conflicted: the count, and the line on resolving elsewhere.
    var model = conflictsDialog(a, .english, s);
    try expectEqualStrings("1 conflicted file", model.summary.?);
    try expectEqualStrings(plain(.english, .resolve_elsewhere), model.elsewhere.?);
    // Every file resolved: the summary says so, and the line goes.
    s.conflicts = &.{};
    model = conflictsDialog(a, .english, s);
    try expectEqualStrings("All conflicted files have been resolved", model.summary.?);
    try expectEqual(null, model.elsewhere);
    // A pick that brings nothing, where no file was conflicted: neither, and the title stays.
    s.resolved = &.{};
    model = conflictsDialog(a, .english, s);
    try expectEqual(null, model.summary);
    try expectEqual(null, model.elsewhere);
    try expectEqualStrings("Resolve conflicts before Cherry-pick", model.title);
    // An `edit` step of a rebase: the same.
    s.operation = .rebase;
    s.editing = true;
    model = conflictsDialog(a, .english, s);
    try expectEqual(null, model.summary);
    try expectEqual(null, model.elsewhere);
    try expectEqualStrings("Resolve conflicts before Rebase", model.title);
}

test "the conflicts dialog of a rebase stopped at a commit not applied names the commit and the base" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    var s: t.Status = .{
        .version = 1,
        .tip = .detached,
        .branch = "",
        .defaultBranch = "main",
        .branches = &.{ "main", "topic" },
        .published = &.{},
        .remote = false,
        .ahead = 0,
        .behind = 0,
        .unpushedTags = 0,
        .changes = &.{},
        .operation = .rebase,
        .patchNotApplied = true,
        .patch = "Make a executable",
        .conflicts = &.{},
        .commits = &.{},
        .totalCommits = 0,
    };
    const model = conflictsDialog(a, .english, s);
    try expectEqualStrings("Commit Not Applied", model.title);
    try expectEqualStrings(
        "None of the changes of \u{201c}Make a executable\u{201d} are in the base: they don't apply to its " ++
            "files, or each conflict was resolved to the base's side.",
        model.summary.?,
    );
    try std.testing.expectEqual(0, model.conflicts.len);
    try expectEqualStrings("Skip Commit", model.skipButton.?);
    try expectEqualStrings("Abort Rebase", model.abortButton.?);
    try std.testing.expectEqual(null, model.continueButton);
    s.patch = null;
    try expectEqualStrings(
        "None of the changes of the current commit are in the base: they don't apply to its files, " ++
            "or each conflict was resolved to the base's side.",
        conflictsDialog(a, .english, s).summary.?,
    );
}
