//! The commit form of the working tree a window has open: it shows the draft of that working tree,
//! which the app core keeps in what every window shares (`Shared.drafts`, app/shared.zig), and none
//! of which is saved (docs/adr/0235-what-gitdesk-saves-on-disk.md). The functions are the
//! window's, which names each.

const std = @import("std");
const uim = @import("uim");
const Always = uim.Always;
const must = uim.must;
const core = @import("../app.zig");
const forms = @import("forms.zig");
const completions = @import("completion.zig");
const Draft = @import("shared.zig").Draft;
const t = core.t;
/// The model of a window, whose commit form shows a draft.
const Window = core.Window;

/// What the commit form holds: the draft of the working tree open.
pub fn draft(app: *const Window) Draft {
    const message = app.forms.get(.CommitMessageForm).?;
    return .{
        .summary = message.summary orelse "",
        .description = message.description orelse "",
        .touched = app.touched.get(.CommitMessageForm),
        .options = app.commit_options,
        .amends = app.amends.get(),
        .coAuthors = app.co_authors.get(),
    };
}

/// The commit form shows `d`, as the core sets it: a shell takes its fields once it has sent
/// no edit the core has not had (docs/adr/0238-an-edit-the-core-cant-read-counts-in-its-own-window.md).
pub fn showDraft(app: *Window, d: Draft) void {
    app.forms.set(.CommitMessageForm, .{ .summary = d.summary, .description = d.description });
    app.touched.set(.CommitMessageForm, d.touched);
    app.commit_options = d.options;
    app.amends.setMaybe(app.gpa, d.amends);
    app.co_authors.setMaybe(app.gpa, d.coAuthors);
    Always.at(.commit_form_shows_the_draft, Draft.same(app.draft(), d));
}

/// The field Co-Authors shown, empty, or hidden, which lets go of its people and what is typed, as
/// GitHub Desktop's (docs/decisions.md).
pub fn toggleCoAuthors(app: *Window) void {
    app.co_author_typed.clear();
    if (app.co_authors.get() != null) app.co_authors.clear() else app.co_authors.set(app.gpa, &.{});
}

/// What the field Co-Authors holds after its tokens, whose people the model offers.
pub fn typeCoAuthor(app: *Window, typed: []const u8) void {
    if (typed.len == 0) app.co_author_typed.clear() else app.co_author_typed.set(app.gpa, typed);
}

/// The person of row `row` of those the field Co-Authors offers is a co-author.
pub fn pickCoAuthor(app: *Window, row: u32) void {
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const field = completions.coAuthorsField(arena.allocator(), app) orelse return;
    if (row >= field.offered.len) return;
    addCoAuthor(app, field.offered[row]);
}

/// What the field Co-Authors holds after its tokens, a name and an e-mail typed whole
/// (`forms.coAuthorOf`), is a co-author; another text is no one.
pub fn takeCoAuthor(app: *Window) void {
    const typed = app.co_author_typed.get() orelse return;
    addCoAuthor(app, forms.coAuthorOf(typed) orelse return);
}

/// `who` is the last co-author, unless one of them has their e-mail, and what was typed goes.
fn addCoAuthor(app: *Window, who: t.CoAuthor) void {
    const people = app.co_authors.get() orelse return;
    if (!forms.namesCoAuthor(people, who)) {
        var arena: std.heap.ArenaAllocator = .init(app.gpa);
        defer arena.deinit();
        app.co_authors.set(app.gpa, must(std.mem.concat(arena.allocator(), t.CoAuthor, &.{ people, &.{who} })));
    }
    // After: `who` may be what was typed.
    app.co_author_typed.clear();
}

/// The co-author at `place` among the tokens of the field Co-Authors is one no longer.
pub fn removeCoAuthor(app: *Window, place: u32) void {
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const people = app.co_authors.get() orelse return;
    if (place >= people.len) return;
    const left = must(std.mem.concat(arena.allocator(), t.CoAuthor, &.{ people[0..place], people[place + 1 ..] }));
    app.co_authors.set(app.gpa, left);
}

/// The commit form holds the message of a commit amended or undone, nothing of it touched: its
/// summary, and its description without the co-authors its trailers name, who are the field
/// Co-Authors' people, shown, as GitHub Desktop restores them. A message that names none leaves the
/// field as it was, its people too, as GitHub Desktop's `loadCommitAndCoAuthors` leaves them
/// (docs/decisions.md).
pub fn openMessageOf(app: *Window, summary: []const u8, description: []const u8) void {
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const of = forms.coAuthored(arena.allocator(), description);
    app.forms.edit(.CommitMessageForm, .{ .summary = summary, .description = of.description });
    app.untouch(.CommitMessageForm);
    app.co_author_typed.clear();
    if (of.coAuthors.len != 0) app.co_authors.set(app.gpa, of.coAuthors);
}

/// An empty commit form, which no edit touched, starts from the commit template of the working
/// tree open, as `git commit` fills its editor with it: not in amend mode, which starts from the
/// commit it amends, nor while an operation waits, whose message git takes in its place. The
/// core sets it, and nothing of it is touched.
pub fn startFromTemplate(app: *Window) void {
    const s = app.status.get() orelse return;
    const template = s.commitTemplate orelse return;
    if (s.operation != null or app.amending()) return;
    const d = app.draft();
    if (d.summary.len != 0 or d.description.len != 0 or d.touched.count() != 0) return;
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const message = forms.templateMessage(arena.allocator(), template);
    if (message.summary.?.len == 0 and message.description.?.len == 0) return;
    app.forms.edit(.CommitMessageForm, message);
}

/// The commit form takes the commit template `pick` names, as an empty one starts from git's, in
/// place of what it held: git's while the status read one, GitDesk's where the settings have one
/// at its place. The core sets it, and nothing of it is touched
/// (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
pub fn pickTemplate(app: *Window, pick: t.CommitTemplatePick) void {
    const text = switch (pick.source) {
        .git => (app.status.get() orelse return).commitTemplate orelse return,
        .gitdesk => gitdesk: {
            const list = app.shared.templates();
            if (pick.place >= list.len) return;
            break :gitdesk list[pick.place].text;
        },
    };
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    app.forms.edit(.CommitMessageForm, forms.templateMessage(a, text));
    app.untouch(.CommitMessageForm);
    // Its first placeholder, the summary's, else the description's.
    const message = app.forms.get(.CommitMessageForm).?;
    const first: ?t.CommitMessageField = if (forms.firstPlaceholder(message.summary orelse "") != null)
        .summary
    else if (forms.firstPlaceholder(message.description orelse "") != null)
        .description
    else
        null;
    pickPlaceholder(app, if (first) |field| .{ .field = field, .place = 0 } else null);
}

/// A placeholder of the commit form: the field it is in, and its place among that field's.
const PlaceholderPlace = struct {
    field: t.CommitMessageField,
    place: u32,
};

/// What the last pick of a template or of a value set: the message, and its placeholder a shell
/// selects while the form holds it.
pub const PlaceholderPick = struct {
    message: t.CommitMessageFields,
    selected: PlaceholderPlace,
};

/// `selected`, a placeholder of the message the form holds after a pick, is the one a shell
/// selects, and the one whose values the form's list offers; none where it is null. The pick
/// counts, so that a shell follows the selection of each.
fn pickPlaceholder(app: *Window, selected: ?PlaceholderPlace) void {
    const at = selected orelse {
        app.placeholder_pick.clear();
        app.filling.clear();
        app.completing.clear();
        return;
    };
    const message = app.forms.get(.CommitMessageForm).?;
    app.placeholder_pick.set(app.gpa, .{ .message = message, .selected = at });
    offerValues(app, completionField(at.field), at.place);
}

/// The field of the commit form `field` as one that completes a word.
fn completionField(field: t.CommitMessageField) t.CompletionField {
    return switch (field) {
        .summary => .summary,
        .description => .description,
    };
}

/// The placeholder a shell selects after the last pick of a template or of a value, while the form
/// holds what the pick set
/// (docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md).
pub fn placeholderToSelect(app: *const Window) ?t.PlaceholderSelection {
    const picked = app.placeholder_pick.get() orelse return null;
    const message = app.forms.get(.CommitMessageForm).?;
    const same = std.mem.eql(u8, picked.message.summary orelse "", message.summary orelse "") and
        std.mem.eql(u8, picked.message.description orelse "", message.description orelse "");
    if (!same) return null;
    return .{ .field = picked.selected.field, .place = picked.selected.place, .pick = app.placeholder_pick.changes };
}

/// The placeholder `at` names, which a shell selected alone, is the one whose values the commit
/// form's list offers, where it has values; none is otherwise
/// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
pub fn selectPlaceholder(app: *Window, at: t.PlaceholderAt) void {
    offerValues(app, at.completionField, at.place);
}

/// The values of the placeholder at `place` among those of `field` are what the commit form's list
/// offers, from what the field holds now, nothing typed in its place; none where it has none.
fn offerValues(app: *Window, field: t.CompletionField, place: u32) void {
    app.completing.clear();
    const message = app.forms.get(.CommitMessageForm).?;
    const text = switch (field) {
        .summary => message.summary,
        .description => message.description,
        .comment => return app.filling.clear(),
    } orelse "";
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const found = forms.placeholders(arena.allocator(), text);
    if (place >= found.len or found[place].values.len == 0) return app.filling.clear();
    const placeholder = found[place];
    app.filling.set(app.gpa, .{
        .field = field,
        .before = text[0..placeholder.span.start],
        .placeholder = text[placeholder.span.start..placeholder.span.end],
        .values = placeholder.values,
    });
}

/// The value of row `row` of the commit form's list of values goes in place of the placeholder
/// selected, or of what is typed in its place, and the next placeholder is selected: the field's
/// next after the value, else, after the summary, the description's first
/// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
pub fn fillPlaceholder(app: *Window, row: u32) void {
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    const offered = completions.valuesListed(a, app) orelse return;
    const items = offered.completion.items;
    if (row >= items.len) return;
    const value = items[row].insert;
    const at = offered.filled;
    const filled = must(std.mem.concat(a, u8, &.{ at.text[0..at.start], value, at.text[at.end..] }));
    // A copy: the store frees what it held as it takes the message.
    var message = uim.typed.clone(a, app.forms.get(.CommitMessageForm).?);
    const field: t.CommitMessageField = switch (at.field) {
        .summary => .summary,
        .description => .description,
        .comment => unreachable,
    };
    switch (field) {
        .summary => message.summary = filled,
        .description => message.description = filled,
    }
    app.forms.edit(.CommitMessageForm, message);
    const after = at.start + value.len;
    const next: ?PlaceholderPlace = next: {
        for (forms.placeholders(a, filled), 0..) |placeholder, place| {
            if (placeholder.span.start >= after) break :next .{ .field = field, .place = @intCast(place) };
        }
        const description = app.forms.get(.CommitMessageForm).?.description orelse "";
        if (field == .summary and forms.firstPlaceholder(description) != null)
            break :next .{ .field = .description, .place = 0 };
        break :next null;
    };
    pickPlaceholder(app, next);
}

/// The working tree whose draft the commit form is: the one open, of a repository the list
/// holds. A window whose repository left the list, as a removal that stopped with its window
/// closing leaves it, keeps none.
pub fn draftTree(app: *const Window) ?[]const u8 {
    const tree = app.workTree() orelse return null;
    return if (forms.contains(app.repositoryList(), app.current.get().?)) tree else null;
}

/// The draft of the working tree open is what the commit form holds.
pub fn keepDraft(app: *const Window) void {
    const tree = draftTree(app) orelse return;
    const d = app.draft();
    if (Draft.same(app.shared.draftOf(tree) orelse .{}, d)) return;
    app.shared.setDraft(tree, app.current.get().?, d);
}

/// The commit form shows the draft of the working tree open, where it shows another.
pub fn takeDraft(app: *Window) void {
    const tree = draftTree(app) orelse return;
    const kept = app.shared.draftOf(tree) orelse Draft{};
    if (!Draft.same(app.draft(), kept)) app.showDraft(kept);
}

/// The commit form shows the draft of the working tree open, where it keeps one.
pub fn showsItsDraft(app: *const Window) bool {
    const tree = draftTree(app) orelse return true;
    return Draft.same(app.draft(), app.shared.draftOf(tree) orelse .{});
}
