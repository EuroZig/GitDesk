//! The words of the area Issues: how many issues the list shows, what it says while it shows
//! none, what a field that finds an issue says while it lists none, a branch or a tag an issue is
//! about that the repository has none of, how many are not pushed or could not be merged, and how
//! many of a milestone's issues or of an issue's sub-issues are done, the names a field, a card
//! and a line of the graph list (docs/adr/0286-issues-are-an-area-of-the-window.md). Their words
//! in each language are in `src/words/en/issues.zig`.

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
const listed = @import("words.zig").listed;
const joined = @import("words.zig").joined;
const M = core.M;

/// How many issues the list shows, by what it shows: "1 open issue", "3 closed issues".
pub fn issueCount(a: Allocator, language: Language, state: t.IssueState, issues: usize) []const u8 {
    return switch (state) {
        .open => say(a, language, .open_issue_count, .{ .count = count(issues) }),
        .closed => say(a, language, .closed_issue_count, .{ .count = count(issues) }),
    };
}

/// What the list says while it shows none of the repository's issues: that the search or the
/// label hides them, else that none is open, or closed, in the milestone shown or at all.
pub fn noneShown(language: Language, state: t.IssueState, filtered: bool) []const u8 {
    if (filtered) return plain(language, .no_issue_matches_filter);
    return plain(language, switch (state) {
        .open => .no_open_issues,
        .closed => .no_closed_issues,
    });
}

/// What the list of a field that finds an issue says while it lists none: that none matches what
/// is `typed`, else that the field can take none.
pub fn nonePickable(language: Language, typed: bool) []const u8 {
    return plain(language, if (typed) .no_issue_matches else .no_issue_pickable);
}

/// The same of a field that picks the branches and tags an issue is about.
pub fn noRefPickable(language: Language, typed: bool) []const u8 {
    return plain(language, if (typed) .no_about_ref_matches else .no_about_ref_pickable);
}

/// How many issues are not pushed, as the line under the list says it: "1 issue not pushed",
/// "3 issues not pushed".
pub fn notPushed(a: Allocator, language: Language, issues: u32) []const u8 {
    return say(a, language, .issues_not_pushed, .{ .count = count(issues) });
}

/// How many issues git-native-issuez could not merge by itself, and what resolves them, as the line
/// under the list says it: "2 issues could not be merged by themselves: resolve them with git
/// issue".
pub fn unmerged(a: Allocator, language: Language, issues: u32) []const u8 {
    return say(a, language, .issues_unmerged, .{ .count = count(issues) });
}

/// Who an issue is assigned to, as a card of the board names them, by their `login`: "@ada".
pub fn assignee(a: Allocator, login: []const u8) []const u8 {
    return must(a.print("@{s}", .{login}));
}

/// Who an issue is assigned to, as a card of the board lists them, by their `names`: "@ada,
/// @grace"; null for no one.
pub fn assignees(a: Allocator, language: Language, names: []const []const u8) ?[]const u8 {
    if (names.len == 0) return null;
    return joined(a, language, names);
}

/// What a field of the sheet New Issue holds, as the button that picks it names it, by the
/// `names` it holds: "bug, docs", or "None".
pub fn held(a: Allocator, language: Language, names: []const []const u8) []const u8 {
    if (names.len == 0) return M.texts.of(language).none;
    return joined(a, language, names);
}

/// A line of the graph as VoiceOver reads it: the card it goes `from`, the legend's words of its
/// `kind`, and the card it goes `to`, each card by its title, or its short id where it has none:
/// "Read the relations, Blocks, Cards stand on a grid".
pub fn graphLine(
    a: Allocator,
    language: Language,
    kind: t.IssueGraphEdgeKind,
    from: t.IssueGraphCard,
    to: t.IssueGraphCard,
) []const u8 {
    const words_of = M.texts.of(language);
    const said = switch (kind) {
        .blocks => words_of.graph_blocks,
        .names => words_of.graph_names,
        .commit => words_of.graph_commit,
        .person => words_of.graph_person,
    };
    var parts: [3][]const u8 = undefined;
    var len: usize = 0;
    for ([_][]const u8{ cardNamed(from), said, cardNamed(to) }) |part| if (part.len != 0) {
        parts[len] = part;
        len += 1;
    };
    return joined(a, language, parts[0..len]);
}

/// A card of the graph as a line names it: by its title, or by its short id where it has none.
fn cardNamed(card: t.IssueGraphCard) []const u8 {
    return if (card.title.len != 0) card.title else card.shortId;
}

/// How many of some issues are done, of how many: "3/9".
pub fn progress(a: Allocator, done: u32, total: u32) []const u8 {
    return must(a.print("{d}/{d}", .{ done, total }));
}

/// What a milestone waits for, by the `names` of the open milestones it waits for: "Waits for
/// Pipeline", "Waits for Look and Pipeline".
pub fn waitsFor(a: Allocator, language: Language, names: []const []const u8) []const u8 {
    return say(a, language, .milestone_waits_for, .{ .names = listed(a, language, names) });
}

/// An issue's ids on the forges, as `git issue show` lists them: "gh#40, codeberg#7"; null for none.
pub fn forgeIds(a: Allocator, language: Language, ids: []const t.ForgeId) ?[]const u8 {
    if (ids.len == 0) return null;
    const each = must(a.alloc([]const u8, ids.len));
    for (each, ids) |*text, id| text.* = must(a.print("{s}#{d}", .{ id.label, id.number }));
    return joined(a, language, each);
}

/// The branches and tags an issue is about, as its detail shows them: each that the repository has
/// none of with the help that says so.
pub fn aboutRefs(a: Allocator, language: Language, refs: []const t.AboutRef) []const t.AboutRefItem {
    const items = must(a.alloc(t.AboutRefItem, refs.len));
    for (items, refs) |*item, ref| item.* = .{
        .name = ref.name,
        .missing = if (ref.there) null else refMissing(language),
    };
    return items;
}

/// The help of a branch or tag an issue is about that the repository has none of: "No branch or
/// tag of this name is in the repository".
pub fn refMissing(language: Language) []const u8 {
    return plain(language, .about_ref_missing);
}

/// What a branch or tag of `kind` is, as a row of the field that picks them names it: "Branch",
/// "Remote branch", "Tag".
pub fn refKind(language: Language, kind: t.RefKind) []const u8 {
    return plain(language, switch (kind) {
        .branch => .ref_kind_branch,
        .remoteBranch => .ref_kind_remote_branch,
        .tag => .ref_kind_tag,
    });
}

/// The name of a workflow state + adds to the dialog Edit Columns, which its row starts with: the
/// first of "new-state", "new-state-2", … that no row has.
pub fn newState(a: Allocator, language: Language, number: usize) []const u8 {
    if (number < 2) return plain(language, .new_state);
    return say(a, language, .new_state_numbered, .{ .number = number });
}

/// What the dialog Edit Columns says under its list where states it removes have open issues:
/// how many, in which, and where they show then. "2 issues are in ready, which Save removes: they
/// show in a column of their own then, which takes no card."
pub fn removedStates(a: Allocator, language: Language, issues: u32, states: []const []const u8) []const u8 {
    return say(a, language, .removed_states, .{ .count = count(issues), .states = listed(a, language, states) });
}

/// What the dialog Edit Mirrors says under its list where mirrors it removes have ids of issues:
/// how many issues, on which, and that the issues stay. "2 issues have ids on codeberg, which Save
/// removes: the list shows them no more, and the issues stay, here and there."
pub fn removedMirrors(a: Allocator, language: Language, issues: u32, mirrors: []const []const u8) []const u8 {
    return say(a, language, .removed_mirrors, .{ .count = count(issues), .mirrors = listed(a, language, mirrors) });
}

/// Why an edit of the mirrors is refused, `refusal`, with what it is refused for: the error of a
/// row of the dialog Edit Mirrors, and why Save failed.
pub fn mirrorRefusal(a: Allocator, language: Language, refusal: t.MirrorRefusal) []const u8 {
    const name = refusal.name;
    return switch (refusal.reason) {
        .unnamed => plain(language, .mirror_unnamed),
        .invalidName => say(a, language, .mirror_name_invalid, .{ .name = name }),
        .invalidAlias => say(a, language, .mirror_alias_invalid, .{ .name = name }),
        .repeated => say(a, language, .mirror_repeated, .{ .name = name }),
        .invalidAddress => if (name.len == 0)
            plain(language, .mirror_no_address)
        else
            say(a, language, .mirror_address_invalid, .{ .address = name }),
        .unknownForge => say(a, language, .mirror_forge_unknown, .{ .host = name }),
        .sameRepository => say(a, language, .mirror_repository_repeated, .{ .name = name }),
        .defaults => plain(language, .mirror_defaults),
        .noWorkTree => plain(language, .mirrors_no_work_tree),
    };
}

/// Why an edit of the workflow states is refused, `refusal`, with the name it is refused for: the
/// error of the dialog Edit Columns, and why Save failed.
pub fn workflowRefusal(a: Allocator, language: Language, refusal: t.WorkflowRefusal) []const u8 {
    const name = refusal.name;
    return switch (refusal.reason) {
        .none => plain(language, .workflow_states_none),
        .unnamed => plain(language, .workflow_state_unnamed),
        .invalid => say(a, language, .workflow_state_invalid, .{ .name = name }),
        .unlisted => say(a, language, .workflow_state_unlisted, .{ .name = name }),
        .repeated => say(a, language, .workflow_state_repeated, .{ .name = name }),
        .noWorkTree => plain(language, .workflow_states_no_work_tree),
        .overridden => plain(language, .workflow_states_overridden),
    };
}

test "a refusal of the mirrors and of the workflow states says what it is refused for" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings(
        "2forge is not a mirror's name: a letter, then letters, digits and -, at most 64",
        mirrorRefusal(a, .english, .{ .reason = .invalidName, .name = "2forge" }),
    );
    try std.testing.expectEqualStrings("a mirror has no address", mirrorRefusal(a, .english, .{
        .reason = .invalidAddress,
    }));
    try std.testing.expectEqualStrings(
        "which forge runs git.example.com? GitHub, Gitea or Forgejo",
        mirrorRefusal(a, .english, .{ .reason = .unknownForge, .name = "git.example.com" }),
    );
    try std.testing.expectEqualStrings(
        "In Progress is not a workflow state: states are lowercase letters, digits and '-', a letter first",
        workflowRefusal(a, .english, .{ .reason = .invalid, .name = "In Progress" }),
    );
}

test "the dialog Edit Mirrors says how many issues have ids on the mirrors it removes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings(
        "1 issue has an id on codeberg, which Save removes: the list shows it no more, and the issue stays, " ++
            "here and there.",
        removedMirrors(a, .english, 1, &.{"codeberg"}),
    );
    try std.testing.expectEqualStrings(
        "3 issues have ids on codeberg and github, which Save removes: the list shows them no more, and the " ++
            "issues stay, here and there.",
        removedMirrors(a, .english, 3, &.{ "codeberg", "github" }),
    );
}

test "the dialog Edit Columns says how many issues are in the states it removes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings(
        "1 issue is in ready, which Save removes: it shows in a column of its own then, which takes no card.",
        removedStates(a, .english, 1, &.{"ready"}),
    );
    try std.testing.expectEqualStrings(
        "3 issues are in ready, review and qa, which Save removes: they show in a column of their own " ++
            "then, which takes no card.",
        removedStates(a, .english, 3, &.{ "ready", "review", "qa" }),
    );
    try std.testing.expectEqualStrings("new-state", newState(a, .english, 1));
    try std.testing.expectEqualStrings("new-state-3", newState(a, .english, 3));
}

test "an issue's forge ids are listed by their labels" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqual(null, forgeIds(a, .english, &.{}));
    try std.testing.expectEqualStrings("gh#40, codeberg#7", forgeIds(a, .english, &.{
        .{ .mirror = "github", .label = "gh", .number = 40 },
        .{ .mirror = "codeberg", .label = "codeberg", .number = 7 },
    }).?);
}

test "the names a field, a card and a line of the graph list are apart by the language's separator" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqual(null, assignees(a, .english, &.{}));
    try std.testing.expectEqualStrings("@ada", assignees(a, .english, &.{"@ada"}).?);
    try std.testing.expectEqualStrings("@ada, @grace", assignees(a, .german, &.{ "@ada", "@grace" }).?);
    try std.testing.expectEqualStrings("None", held(a, .english, &.{}));
    try std.testing.expectEqualStrings("Keine", held(a, .german, &.{}));
    try std.testing.expectEqualStrings("bug, docs", held(a, .english, &.{ "bug", "docs" }));
    const blocker: t.IssueGraphCard = .{ .kind = .issue, .id = "d3", .shortId = "d300000", .title = "Read them" };
    const commit: t.IssueGraphCard = .{ .kind = .commit, .id = "b2c3", .shortId = "b2c3d4e", .title = "" };
    try std.testing.expectEqualStrings(
        "Read them, Blocks, Read them",
        graphLine(a, .english, .blocks, blocker, blocker),
    );
    try std.testing.expectEqualStrings("Read them, Commit, b2c3d4e", graphLine(a, .english, .commit, blocker, commit));
}

test "a branch or a tag an issue is about says where the repository has none of it" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const items = aboutRefs(arena.allocator(), .english, &.{
        .{ .name = "main", .there = true },
        .{ .name = "refs/tags/v1" },
    });
    try std.testing.expectEqual(2, items.len);
    try std.testing.expectEqualStrings("main", items[0].name);
    try std.testing.expectEqual(null, items[0].missing);
    try std.testing.expectEqualStrings("refs/tags/v1", items[1].name);
    try std.testing.expectEqualStrings("No branch or tag of this name is in the repository", items[1].missing.?);
}

test "a row of the field that picks branches and tags names its kind in the session's language" {
    try std.testing.expectEqualStrings("Branch", refKind(.english, .branch));
    try std.testing.expectEqualStrings("Remote branch", refKind(.english, .remoteBranch));
    try std.testing.expectEqualStrings("Tag", refKind(.english, .tag));
    try std.testing.expectEqualStrings("Branch", refKind(.german, .branch));
    try std.testing.expectEqualStrings("Remote-Branch", refKind(.german, .remoteBranch));
    try std.testing.expectEqualStrings("Tag", refKind(.german, .tag));
}

test "the list counts its issues by what it shows" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("1 open issue", issueCount(a, .english, .open, 1));
    try std.testing.expectEqualStrings("3 closed issues", issueCount(a, .english, .closed, 3));
    try std.testing.expectEqualStrings("0 open issues", issueCount(a, .english, .open, 0));
    try std.testing.expectEqualStrings("1/3", progress(a, 1, 3));
    try std.testing.expectEqualStrings("1 issue not pushed", notPushed(a, .english, 1));
    try std.testing.expectEqualStrings("3 issues not pushed", notPushed(a, .english, 3));
    try std.testing.expectEqualStrings(
        "2 issues could not be merged by themselves: resolve them with git issue",
        unmerged(a, .english, 2),
    );
    try std.testing.expectEqualStrings(
        "1 issue could not be merged by itself: resolve it with git issue",
        unmerged(a, .english, 1),
    );
}
