//! The area Issues of a window: the issues and milestones read of the working tree open
//! (`Window.issues`), the filter of the list and the issue selected (`IssuesArea`), and what the
//! list, its detail and the sidebar's milestones show of them
//! (docs/adr/0286-issues-are-an-area-of-the-window.md). The functions are the window's
//! (`core.Window`), which names each.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../app.zig");
const texts = @import("texts.zig");
const plain = @import("gitdesk_machine").words.plain;
const forms = @import("forms.zig");
const fuzzy = @import("fuzzy.zig");
const links = @import("links.zig");
const references = @import("references.zig");
const issue_graph = @import("issue_graph.zig");
const markdown = @import("gitdesk_markdown");
const Held = @import("held.zig").Held;
const M = core.M;
const t = core.t;
const Rt = core.Rt;
const must = uim.must;
const Always = uim.Always;
const eql = core.eql;
const invalid = core.invalid;
/// The model of the window whose issues they are.
const Window = core.Window;

/// What the list of issues shows, and the issue selected. It is not saved, and starts again when
/// another working tree opens.
pub const IssuesArea = struct {
    /// The text of the search field, without the white space around it; none while it is empty.
    search: Held([]const u8) = .{},
    state: t.IssueState = .open,
    /// The label the list is filtered by, by its name: a read that moves its place in the labels
    /// keeps it. One the issues read have none of filters nothing.
    label: Held([]const u8) = .{},
    /// The person the list is filtered by, the author of the issues it shows, by their e-mail
    /// address: a read that moves their place in the authors keeps it. One who wrote none of the
    /// issues read filters nothing.
    author: Held([]const u8) = .{},
    /// The milestone the sidebar selected, by its id, whose issues alone the list shows; none for
    /// every milestone's. One the issues read have none of selects nothing.
    milestone: Held([]const u8) = .{},
    /// The issue selected, by its id. One the issues read have none of shows no detail.
    selected: Held([]const u8) = .{},
    /// The texts of the issue selected the detail edits in place, whose text typed the form
    /// `IssueForm` holds. Another issue selected, or none, ends them.
    editing: std.EnumSet(t.IssueText) = .empty,
    /// While the description is edited: how many times it was edited as the person read it,
    /// which a write of it expects, and whether a write failed as it was edited since, after
    /// which the detail shows it as it is now and this counts its edits then.
    description_edits: u32 = 0,
    description_changed: bool = false,
    /// While the description is edited: its text as the form's document was read from, which
    /// the blocks of the document name by `readFrom` and a write of it compares with
    /// (docs/adr/0303-an-issues-text-is-a-document-read-from-markdown.md).
    description_read: Held([]const u8) = .{},
    /// The commits read as related to the issue selected, as it was selected or the area was
    /// shown last; those of another issue are shown of none.
    commits: Held(Related) = .{},
    /// How the issues are laid out: a choice of the window, which another working tree opened
    /// keeps, and which a quit saves with the window, as the start opens it again.
    layout: t.IssuesLayout = .list,
    /// Whether the detail of the issue selected is hidden beside the board and the graph: a choice
    /// of the window kept and saved as the layout is. The list shows its detail whatever it is.
    detail_hidden: bool = false,
    /// The order of the list, a milestone's too, which the graph follows: a choice of the window
    /// kept and saved as the layout is, the newest made first until the person chooses another.
    /// Its second criterion is never its first's.
    order: t.IssueOrder = .{},
    /// The order of each column of the board, a choice of the window as the list's is, Manual
    /// until the person chooses another.
    board_order: t.IssueOrder = .manual,
    /// Whether the graph shows the commits and the people the issues name: choices of the window,
    /// off in a new one, kept and saved as the layout is
    /// (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md).
    show_commits: bool = false,
    show_people: bool = false,
    /// The graph as it was laid out last, while the issues are laid out as the graph and were read
    /// (`keepGraph`): made again only where what it is made of changed, and kept between messages.
    graph: Held(KeptGraph) = .{},
    /// The commits whose messages may name the issues the graph shows, as the task
    /// `ReadNamingCommits` read them last, and what it asked for.
    naming: Held(Naming) = .{},

    /// Everything but the layout, the detail hidden, the orders and what the graph shows starts
    /// again.
    pub fn clear(area: *IssuesArea) void {
        area.search.clear();
        area.state = .open;
        area.label.clear();
        area.author.clear();
        area.milestone.clear();
        area.selected.clear();
        area.editing = .empty;
        area.description_changed = false;
        area.description_read.clear();
        area.commits.clear();
        area.graph.clear();
        area.naming.clear();
    }

    /// Whether the detail of the issue selected shows: on the list always, on the board and the
    /// graph while it is not hidden.
    fn detailShows(area: *const IssuesArea) bool {
        return area.layout == .list or !area.detail_hidden;
    }

    /// How the window of `repository` lays out its issues, as a quit and a close keep it.
    pub fn keptAs(area: *const IssuesArea, repository: []const u8) t.WindowIssuesLayout {
        return .{
            .repository = repository,
            .layout = area.layout,
            .detailHidden = area.detail_hidden,
            .order = area.order,
            .boardOrder = area.board_order,
            .showCommits = area.show_commits,
            .showPeople = area.show_people,
        };
    }

    /// Lays out and sorts the issues as `kept` holds, which `keptAs` gave.
    pub fn take(area: *IssuesArea, kept: t.WindowIssuesLayout) void {
        area.layout = kept.layout;
        area.detail_hidden = kept.detailHidden;
        area.order = kept.order;
        area.board_order = kept.boardOrder;
        area.show_commits = kept.showCommits;
        area.show_people = kept.showPeople;
    }

    /// The order of the layout shown: the board's, or the list's, which the graph follows.
    fn shownOrder(area: *const IssuesArea) t.IssueOrder {
        return if (area.layout == .board) area.board_order else area.order;
    }

    /// The order of the layout shown, to be changed.
    fn shownOrderPtr(area: *IssuesArea) *t.IssueOrder {
        return if (area.layout == .board) &area.board_order else &area.order;
    }

    /// The layout shown is sorted first by `criterion`, in the direction the first criterion had; a
    /// second that is `criterion` goes, as a second is never the first's.
    fn sortBy(area: *IssuesArea, criterion: t.IssueCriterion) void {
        const order = area.shownOrderPtr();
        order.first.criterion = criterion;
        if (order.then) |then| if (then.criterion == criterion) {
            order.then = null;
        };
    }

    /// The issues equal by the first criterion are sorted by `criterion`, in the direction the
    /// second had; none for none. `prepare` refused the first's.
    fn thenBy(area: *IssuesArea, criterion: ?t.IssueCriterion) void {
        const order = area.shownOrderPtr();
        const by = criterion orelse {
            order.then = null;
            return;
        };
        Always.at(.second_criterion_never_the_first, by != order.first.criterion);
        const reversed = if (order.then) |then| then.reversed else false;
        order.then = .{ .criterion = by, .reversed = reversed };
    }
};

/// The commits `Git.IssueCommits` read for an issue, by its id.
const Related = struct {
    issue: []const u8,
    read: t.IssueCommits,
};

/// The commits `Git.NamingCommits` read, and the request they were read for.
pub const Naming = struct {
    request: t.NamingCommitsRequest,
    read: t.NamingCommits,
};

/// The graph of the issues as it was laid out, and what it was made of as a number (`graphKey`).
const KeptGraph = struct {
    key: u64,
    graph: t.IssueGraph,
};

// ---- what changes them ----

/// The area is shown, by `area.select` of every milestone's issues or by `milestone.select` of
/// that milestone's alone; by `commit.link.issue` with the issue of the link selected, and the list
/// showing it: every milestone's issues of its state, with no label, author nor search. Back and
/// Forward show the milestone of the place they go to, and its issue as a link does, where the
/// issues read still hold them; else every milestone's issues, and the issue selected before.
pub fn showIssues(a: Allocator, app: *Window, action: M.CallAction(.@"Op.ShowIssues")) void {
    switch (action) {
        .@"area.select" => app.issues_area.milestone.clear(),
        .@"milestone.select" => |choice| app.issues_area.milestone.set(app.gpa, choice.milestone),
        .@"commit.link.issue" => |choice| {
            // `prepare` refused a link that names no issue, in the same message.
            const issue = linkedIssue(a, app, choice) orelse return;
            app.issues_area.milestone.clear();
            showIssue(app, issue);
        },
        .@"window.back", .@"window.forward" => {
            const place = app.trailPlace(Window.trailWay(action).?);
            const area = &app.issues_area;
            const milestone = if (place.milestone) |id| milestoneOf(app, id) else null;
            if (milestone) |shown| area.milestone.set(app.gpa, shown.id) else area.milestone.clear();
            if (place.issue) |id| if (issueOf(app, id)) |issue| showIssue(app, issue);
        },
    }
}

/// The issue `issue` is selected, with the list showing it: every issue of its state, with no
/// label, author nor search.
fn showIssue(app: *Window, issue: t.Issue) void {
    const area = &app.issues_area;
    area.label.clear();
    area.author.clear();
    area.search.clear();
    area.state = issue.state;
    selectIssue(app, issue.id);
}

/// The issue of the area Issues the link `choice` names of the commit the history shows.
fn linkedIssue(a: Allocator, app: *const Window, choice: t.MessageLinkChoice) ?t.Issue {
    return switch (Window.linkOf(a, app, choice) orelse return null) {
        .issue => |issue| issue,
        .web => null,
    };
}

/// `prepare` of `Op.ShowIssues`: a milestone is one the issues read hold, and a link of a commit
/// names one of their issues.
pub fn showable(
    a: Allocator,
    app: *const Window,
    call: Rt.Call(.@"Op.ShowIssues"),
) Rt.Prepared(.@"Op.ShowIssues") {
    switch (call.action) {
        .@"area.select", .@"window.back", .@"window.forward" => {},
        .@"milestone.select" => |choice| if (milestoneOf(app, choice.milestone) == null)
            return invalid(.@"Op.ShowIssues", "the repository has no such milestone"),
        .@"commit.link.issue" => |choice| if (linkedIssue(a, app, choice) == null)
            return invalid(.@"Op.ShowIssues", "the message has no such link"),
    }
    return .{ .request = {} };
}

// ---- the commits related to the issue selected ----

/// The request of `Op.ReadIssueCommits`, which follows a selection of an issue, a showing of the
/// area and a change of the filter: what finds the commits of HEAD's whole history that may be
/// related to the issue selected, or to the one the link of a commit selects; none where no issue
/// is, HEAD has no commit, or the detail is hidden beside the board or the graph. A change of the
/// filter reads them only where it shows the detail again, of an issue whose commits were not read:
/// the detail shown again beside the board or the graph, or the list of a board or a graph whose
/// detail was hidden.
pub fn commitsRequest(
    a: Allocator,
    app: *const Window,
    call: Rt.Call(.@"Op.ReadIssueCommits"),
) Rt.Prepared(.@"Op.ReadIssueCommits") {
    const op = .@"Op.ReadIssueCommits";
    const area = &app.issues_area;
    if (!area.detailShows()) return invalid(op, "the detail is hidden");
    const issue = switch (call.action) {
        .@"issue.select", .@"issue.open" => |choice| issueOf(app, choice.issue),
        .@"commit.link.issue" => |choice| linkedIssue(a, app, choice),
        .@"issues.search",
        .@"issues.state",
        .@"issues.label",
        .@"issues.author",
        .@"issues.sort",
        .@"issues.sort.reversed",
        .@"issues.sort.then",
        .@"issues.sort.then.reversed",
        .@"issues.commits.toggle",
        .@"issues.people.toggle",
        => return invalid(op, "the filter shows no detail again"),
        .@"issues.detail.toggle", .@"issues.layout" => shown: {
            const selected = selectedIssue(app) orelse return invalid(op, "no issue is selected");
            if (area.commits.get()) |held| if (eql(held.issue, selected.id))
                return invalid(op, "the commits of the issue were read");
            break :shown selected;
        },
        else => selectedIssue(app),
    } orelse return invalid(op, "no issue is selected");
    const head = app.headSha() orelse return invalid(op, "the branch has no commit");
    const searched = links.searchedBy(a, issue);
    return .{ .request = uim.typed.clone(a, t.IssueCommitsRequest{
        .issue = issue.id,
        .from = head,
        .fixedBy = issue.fixedBy,
        .prefix = searched.prefix,
        .numbers = searched.numbers,
    }) };
}

/// The commits related to `issue` were read: the detail shows them while it is the issue
/// selected.
pub fn takeIssueCommits(app: *Window, issue: []const u8, read: t.IssueCommits) void {
    if (!core.optionalEql(app.issues_area.selected.get(), issue)) return;
    app.issues_area.commits.set(app.gpa, .{ .issue = issue, .read = read });
}

/// The commits related to `issue`, of those read for it, newest first: the one its `Fixed-By`
/// names, and those whose summary or description names it by a link, as the history's details
/// find the links of a message.
fn relatedCommits(a: Allocator, app: *const Window, issue: t.Issue) []const t.IssueCommitItem {
    const held = app.issues_area.commits.get() orelse return &.{};
    if (!eql(held.issue, issue.id)) return &.{};
    const context = links.linkContext(a, app);
    var items: std.ArrayList(t.IssueCommitItem) = .empty;
    for (held.read.commits) |commit| {
        const fixes = issue.fixedBy != null and core.optionalEql(held.read.fixedBy, commit.sha);
        const named = links.namesIssue(a, commit.summary, context, issue.id) or
            links.namesIssue(a, commit.description orelse "", context, issue.id);
        if (!fixes and !named) continue;
        must(items.append(a, .{
            .sha = commit.sha,
            .shortSha = texts.shortSha(commit.sha),
            .summary = commit.summary,
            .author = if (commit.author) |author| author.name else "",
            .date = if (commit.author) |author| texts.when(a, app.shared.clock(), author) else "",
            .fixes = fixes,
        }));
    }
    return items.items;
}

/// `prepare` of `Op.ShowCommit`: the commit is one the detail of the issue lists or its text refers
/// to, or the graph of the issues shows, the blame of the file the area Files shows names, the
/// message of the commit the history shows names, or a tag the area Refs read leads to; the history
/// is searched by its sha where the commits loaded of HEAD's history don't hold it, from the newest
/// of them.
pub fn commitShown(
    a: Allocator,
    app: *const Window,
    call: Rt.Call(.@"Op.ShowCommit"),
) Rt.Prepared(.@"Op.ShowCommit") {
    const op = .@"Op.ShowCommit";
    const sha = shownBy(app, call.action);
    switch (call.action) {
        // The commit of the place Back or Forward goes to, which HEAD's history loaded holds
        // (src/app/trail.zig).
        .@"window.back", .@"window.forward" => {},
        .@"issue.commit.select" => if (!graphShows(a, app, .commit, sha)) {
            const issue = selectedIssue(app) orelse return invalid(op, "no issue is selected");
            const listed = for (relatedCommits(a, app, issue)) |item| {
                if (eql(item.sha, sha)) break true;
            } else false;
            if (!listed and !textRefersTo(a, app, issue, .commit, sha))
                return invalid(op, "the issue lists no such commit");
        },
        .@"files.blame.select" => if (!app.blameNames(sha)) return invalid(op, "the blame names no such commit"),
        .@"ref.commit.select" => if (!app.tagLeadsTo(sha)) return invalid(op, "no tag read leads to the commit"),
        .@"commit.link.commit" => if (!Window.messageRefersTo(a, app, .commit, sha))
            return invalid(op, "the message names no such commit"),
    }
    const loaded = app.history.commits.get() orelse &.{};
    const page: ?t.HistoryPage = if (app.history.commits.of(sha) != null or loaded.len == 0) null else .{
        .from = loaded[0].sha,
        .offset = 0,
        .limit = t.page_size,
        .search = sha,
    };
    return .{ .request = uim.typed.clone(a, t.CommitShown{
        .page = page,
        .diff = app.diffRequest(.{ .plain = .{ .commits = .{ .shas = &.{sha} } } }),
    }) };
}

/// What the window knows that the references of an issue's text name (`references.zig`): the
/// issues and logins read, the commits of the history loaded, those the status read and those
/// related to the issue selected, HEAD's tree as the window read it last and the changes of the
/// status. Allocated in `a`.
fn referencesKnown(a: Allocator, app: *const Window) references.Known {
    const read = app.issues.get();
    var commits: std.ArrayList([]const t.CommitInfo) = .empty;
    must(commits.append(a, app.loadedCommits()));
    must(commits.append(a, app.st().commits));
    if (app.issues_area.commits.get()) |related| must(commits.append(a, related.read.commits));
    return .{
        .issues = if (read) |all| all.issues else &.{},
        .logins = if (read) |all| all.logins else &.{},
        .commits = commits.items,
        .tree = app.headTree(),
        .changes = app.st().changes,
    };
}

/// Whether a text of `issue` as it is read, its description or a comment, refers to `to` as `kind`
/// says (`references.zig`), in `a`.
fn textRefersTo(a: Allocator, app: *const Window, issue: t.Issue, kind: t.ReferenceKind, to: []const u8) bool {
    const known = referencesKnown(a, app);
    if (references.refersTo(a, must(markdown.read(a, issue.description)), known, kind, to)) return true;
    for (issue.comments) |comment|
        if (references.refersTo(a, must(markdown.read(a, comment.text)), known, kind, to)) return true;
    return false;
}

/// Whether a text of the issue selected, its description or a comment, mentions the person of the
/// address `email`, as a run of it refers to them (`references.zig`), in `a`.
pub fn mentions(a: Allocator, app: *const Window, email: []const u8) bool {
    const issue = selectedIssue(app) orelse return false;
    return textRefersTo(a, app, issue, .person, email);
}

/// The commit an action of `Op.ShowCommit` names; of Back and Forward, the one of the place the
/// window's trail goes to.
pub fn shownBy(app: *const Window, action: M.CallAction(.@"Op.ShowCommit")) []const u8 {
    return switch (action) {
        .@"window.back" => app.trailPlace(.back).commit.?,
        .@"window.forward" => app.trailPlace(.forward).commit.?,
        inline else => |commit| commit.sha,
    };
}

/// The history of the branch checked out shows the commit `sha` selected, as a click on its row
/// selects it, with no comparison, no branch of the sidebar and no move of commits; searched by
/// `shown.page` where the commits loaded don't hold it, which lists it once its page arrives.
pub fn showCommit(app: *Window, sha: []const u8, shown: t.CommitShown) void {
    app.endMove();
    app.clearComparison();
    // History is shown of every file: a file's history ends, as another branch shown ends it.
    app.showHistory();
    if (shown.page) |page| app.startSearch(page);
    app.selectCommits(&.{sha});
    app.selection.asked.set(app.gpa, shown.diff);
}

/// `prepare` of `Op.SelectIssue`: the issue it selects, one the issues read hold, or the one whose
/// card a step goes to, where a card is that way.
pub fn selectable(
    a: Allocator,
    app: *const Window,
    call: Rt.Call(.@"Op.SelectIssue"),
) Rt.Prepared(.@"Op.SelectIssue") {
    const issue = switch (call.action) {
        .@"issue.select", .@"issue.open" => |choice| chosen: {
            if (issueOf(app, choice.issue) == null)
                return invalid(.@"Op.SelectIssue", "the repository has no such issue");
            break :chosen choice.issue;
        },
        .@"issue.step" => |step| stepped(a, app, step.way) orelse
            return invalid(.@"Op.SelectIssue", "no card is that way"),
    };
    return .{ .request = .{ .issue = must(a.dupe(u8, issue)) } };
}

/// The issue whose card is next to the selected one's, `way`, on the board or the graph the area
/// shows; null where no card is that way, and on the list, whose rows the shell steps across.
fn stepped(a: Allocator, app: *const Window, way: t.StepWay) ?[]const u8 {
    const selected = app.issues_area.selected.get();
    return switch (app.issues_area.layout) {
        .list => null,
        .board => boardStep(a, app, selected, way),
        .graph => issue_graph.step(shownGraph(a, app) orelse return null, selected, way),
    };
}

/// The issue of a row or a card, or the one a step went to, is selected, and a card opened shows
/// the detail beside the board or the graph again.
pub fn pickIssue(app: *Window, call: Rt.StepCall(.@"Op.SelectIssue")) void {
    selectIssue(app, call.request.issue);
    if (call.action == .@"issue.open") app.issues_area.detail_hidden = false;
}

/// `prepare` of `Op.FilterIssues`: a label is a place in the labels the issues read have, an
/// author one in their authors, and the second criterion of the layout shown is none or another
/// than its first.
pub fn filterable(
    a: Allocator,
    app: *const Window,
    call: Rt.Call(.@"Op.FilterIssues"),
) Rt.Prepared(.@"Op.FilterIssues") {
    const read = app.issues.get() orelse t.Issues{};
    switch (call.action) {
        .@"issues.label" => |choice| if (choice.label) |place| {
            if (place >= read.labels.len) return invalid(.@"Op.FilterIssues", "the issues have no such label");
        },
        .@"issues.author" => |choice| if (choice.issueAuthor) |place| {
            if (place >= authorsOf(a, read).len) return invalid(.@"Op.FilterIssues", "no issue has such an author");
        },
        .@"issues.sort.then" => |choice| if (choice.criterion) |criterion| {
            if (criterion == app.issues_area.shownOrder().first.criterion)
                return invalid(.@"Op.FilterIssues", "the issues are sorted by it first");
        },
        .@"issues.search",
        .@"issues.state",
        .@"issues.layout",
        .@"issues.detail.toggle",
        .@"issues.commits.toggle",
        .@"issues.people.toggle",
        .@"issues.sort",
        .@"issues.sort.reversed",
        .@"issues.sort.then.reversed",
        => {},
    }
    return .{ .request = {} };
}

/// The issue `id` is selected: the row of the list, an issue the detail named, or the one the
/// sheet New Issue made.
pub fn selectIssue(app: *Window, id: []const u8) void {
    // A text edited or a comment typed is of the issue that was selected.
    if (!core.optionalEql(app.issues_area.selected.get(), id)) {
        endIssueEdits(app);
        forgetComment(app);
        forgetSearches(app);
    }
    app.issues_area.selected.set(app.gpa, id);
}

// ---- the detail's texts, edited in place ----

/// `prepare` of `Op.EditIssueText`: an issue is selected, which the issues read hold.
pub fn textEditable(app: *const Window, _: Rt.Call(.@"Op.EditIssueText")) Rt.Prepared(.@"Op.EditIssueText") {
    if (selectedIssue(app) == null) return invalid(.@"Op.EditIssueText", "no issue is selected");
    return .{ .request = {} };
}

/// The title or the description of the issue selected is edited, the form holding it as it is,
/// the description as the document read from it, or the edit ends unwritten, as `action` says.
pub fn editIssueText(app: *Window, action: M.CallAction(.@"Op.EditIssueText")) void {
    switch (action) {
        .@"issue.text.edit" => |choice| {
            // `prepare` refused a call with no issue selected, in the same message.
            const issue = selectedIssue(app).?;
            app.issues_area.editing.insert(choice.issueText);
            switch (choice.issueText) {
                .title => app.forms.edit(.IssueForm, .{ .title = issue.title }),
                .description => {
                    app.issues_area.description_edits = issue.descriptionEdits;
                    app.issues_area.description_changed = false;
                    readDescription(app, issue.description);
                },
            }
        },
        .@"issue.text.cancel" => |choice| endIssueEdit(app, choice.issueText),
    }
}

/// The form's description is the document read from `text`, which a write compares with.
fn readDescription(app: *Window, text: []const u8) void {
    app.issues_area.description_read.set(app.gpa, text);
    const document = must(markdown.read(app.gpa, text));
    defer markdown.free(app.gpa, document);
    app.forms.edit(.IssueForm, .{ .description = document });
}

/// The edit of `text` ends: its field of the form holds nothing again.
fn endIssueEdit(app: *Window, text: t.IssueText) void {
    app.issues_area.editing.remove(text);
    if (text == .description) {
        app.issues_area.description_changed = false;
        app.issues_area.description_read.clear();
    }
    var values = app.forms.get(.IssueForm) orelse return;
    switch (text) {
        .title => values.title = null,
        .description => values.description = null,
    }
    app.forms.set(.IssueForm, values);
}

/// Every edit of a text of the issue selected ends.
fn endIssueEdits(app: *Window) void {
    endIssueEdit(app, .title);
    endIssueEdit(app, .description);
}

/// The issue selected, of the issues read.
fn selectedIssue(app: *const Window) ?t.Issue {
    return issueOf(app, app.issues_area.selected.get() orelse return null);
}

/// The address of the link `choice` names of the text of the issue selected, as its document reads
/// it, in `a`: a link is the runs of a block, one after another, that link to the same address. Null
/// where there is no such link, or its address is no page of the web, as GitHub Desktop opens a link
/// of Markdown it draws only where it is one (`sandboxed-markdown.tsx`, docs/decisions.md): a
/// relative address, which no page of the issue resolves, or another scheme's, which starts a
/// program a text should not start at a click.
pub fn textLink(a: Allocator, app: *const Window, choice: t.IssueLinkChoice) ?[]const u8 {
    const issue = selectedIssue(app) orelse return null;
    const text = if (choice.comment) |place|
        if (place < issue.comments.len) issue.comments[place].text else return null
    else
        issue.description;
    const document = must(markdown.read(a, text));
    var place: u32 = 0;
    for (document.blocks) |block| {
        var previous: []const u8 = "";
        for (block.runs) |run| {
            if (run.text.len == 0) continue;
            const begins = run.link.len != 0 and !eql(run.link, previous);
            previous = run.link;
            if (!begins) continue;
            if (place == choice.link) return if (ofTheWeb(run.link)) must(a.dupe(u8, run.link)) else null;
            place += 1;
        }
    }
    return null;
}

/// Whether `address` is a page of the web.
fn ofTheWeb(address: []const u8) bool {
    return std.ascii.startsWithIgnoreCase(address, "https:") or std.ascii.startsWithIgnoreCase(address, "http:");
}

// ---- the detail's changes ----

/// The request of `Op.EditIssue`: the change of the issue selected that `call` asks for, checked
/// against the issues read, in `a`. A change that names what the issues read hold none of, or a
/// save of a text not edited, fails with `Input.Invalid`, whose route is quiet. Save of a title
/// that is not valid is withheld (`titleSavable`).
pub fn issueEdit(a: Allocator, app: *const Window, call: Rt.Call(.@"Op.EditIssue")) Rt.Prepared(.@"Op.EditIssue") {
    const op = .@"Op.EditIssue";
    switch (call.action) {
        // A card names its issue, selected or not.
        .@"issue.move" => |choice| return moveRequest(a, app, choice),
        // Move Up and Move Down: the card of the issue selected, as the board moves it.
        .@"issue.move.up" => return moveRequest(a, app, selectedMoves(a, app).up orelse
            return invalid(op, "the card has no place to go up")),
        .@"issue.move.down" => return moveRequest(a, app, selectedMoves(a, app).down orelse
            return invalid(op, "the card has no place to go down")),
        else => {},
    }
    const issue = selectedIssue(app) orelse return invalid(op, "no issue is selected");
    const read = app.issues.get().?;
    const saved: ?t.IssueText = switch (call.action) {
        .@"issue.title.save" => .title,
        .@"issue.description.save" => .description,
        else => null,
    };
    const change: t.IssueChange = if (saved) |text| change: {
        const values = app.formValues(.IssueForm);
        if (!app.issues_area.editing.contains(text)) return invalid(op, "the text is not edited");
        break :change switch (text) {
            .title => .{ .title = forms.trimmed(values.title) },
            .description => .{ .description = .{
                .text = written(a, values.description, app.issues_area.description_read.get() orelse ""),
                .edits = app.issues_area.description_edits,
            } },
        };
    } else switch (call.action) {
        .@"issue.title.save", .@"issue.description.save" => unreachable,
        .@"issue.milestone" => |picked| .{ .milestone = .{ .id = if (forms.idOf(picked.milestone)) |id| id: {
            if (forms.openMilestone(read, id) == null) {
                return invalid(op, plain(app.shared.language, .not_open_milestone));
            }
            break :id id;
        } else null } },
        .@"issue.parent" => |picked| .{ .parent = .{ .id = if (forms.idOf(picked.parent)) |id| id: {
            if (forms.parentError(app.shared.language, read, issue.id, id)) |why| return invalid(op, why);
            break :id id;
        } else null } },
        .@"issue.label.toggle" => |picked| label: {
            if (picked.label >= read.labels.len) return invalid(op, plain(app.shared.language, .no_such_label));
            const name = must(a.dupe([]const u8, &.{read.labels[picked.label]}));
            const has = std.mem.findScalar(u32, issue.labels, picked.label) != null;
            break :label .{ .labels = if (has) .{ .remove = name } else .{ .add = name } };
        },
        .@"issue.ref.toggle" => |picked| ref: {
            const name = must(a.dupe([]const u8, &.{picked.ref}));
            const had = aboutNames(a, issue.refs);
            if (forms.contains(had, picked.ref)) break :ref .{ .refs = .{ .remove = name } };
            if (forms.refsError(app.shared.language, read.refs, name, had)) |why| return invalid(op, why);
            break :ref .{ .refs = .{ .add = name } };
        },
        .@"issue.blocker.toggle" => |picked| blocker: {
            const id = must(a.dupe([]const u8, &.{picked.blocker}));
            if (forms.contains(issue.blockedBy, picked.blocker)) break :blocker .{ .blockedBy = .{ .remove = id } };
            if (forms.blockerError(a, app.shared.language, read, issue.id, picked.blocker)) |why|
                return invalid(op, why);
            break :blocker .{ .blockedBy = .{ .add = id } };
        },
        .@"issue.move", .@"issue.move.up", .@"issue.move.down" => unreachable,
    };
    return .{ .request = uim.typed.clone(a, t.IssueEdit{ .issue = issue.id, .change = change }) };
}

/// The request of `Op.CommentOnIssue`: the comment the form holds, written as Markdown, without the
/// white space around it, on the issue selected. The form needs a comment to be valid, which
/// `prepare` checked.
pub fn commentRequest(a: Allocator, app: *const Window) Rt.Prepared(.@"Op.CommentOnIssue") {
    const op = .@"Op.CommentOnIssue";
    const issue = selectedIssue(app) orelse return invalid(op, "no issue is selected");
    const values = app.formValues(.IssueForm);
    const text = forms.trimmed(written(a, values.comment, ""));
    return .{ .request = uim.typed.clone(a, t.IssueEdit{ .issue = issue.id, .change = .{ .comment = text } }) };
}

/// `document` written as Markdown, in `a`: each block as `as_read` has it where it is as it was
/// read from there, the others anew (`markdown.write`); empty for none.
fn written(a: Allocator, document: ?t.Document, as_read: []const u8) []const u8 {
    return must(markdown.write(a, document orelse return "", as_read));
}

/// The request of `Op.CloseIssue` and `Op.ReopenIssue`: the issue selected, in the state `to`,
/// which it is not in.
pub fn stateRequest(a: Allocator, comptime op: M.Operation, app: *const Window, to: t.IssueState) Rt.Prepared(op) {
    const issue = selectedIssue(app) orelse return invalid(op, "no issue is selected");
    if (issue.state == to) return invalid(op, "the issue is in that state already");
    return .{ .request = uim.typed.clone(a, t.IssueEdit{ .issue = issue.id, .change = .{ .state = to } }) };
}

// ---- what a milestone waits for ----

/// The request of `Op.EditMilestone`: the milestone of the sidebar `call` names waits for the
/// other it names, or stops waiting for it, where its menu offers that (`waitOptions`); else it
/// fails with `Input.Invalid`, whose route is quiet.
pub fn milestoneEdit(
    a: Allocator,
    app: *const Window,
    call: Rt.Call(.@"Op.EditMilestone"),
) Rt.Prepared(.@"Op.EditMilestone") {
    const op = .@"Op.EditMilestone";
    const choice, const waits = switch (call.action) {
        .@"milestone.waitFor" => |choice| .{ choice, true },
        .@"milestone.stopWaiting" => |choice| .{ choice, false },
    };
    const read = app.issues.get() orelse return invalid(op, "no issues are read");
    const milestone = forms.openMilestone(read, choice.milestone) orelse return invalid(op, "no such open milestone");
    const offered = for (waitOptions(a, read.milestones, milestone)) |option| {
        if (eql(option.id, choice.waitsFor)) break option;
    } else return invalid(op, "the menu of the milestone offers no such milestone");
    if (offered.selected == waits) return invalid(op, if (waits)
        "the milestone waits for it already"
    else
        "the milestone doesn't wait for it");
    const other: []const []const u8 = &.{offered.id};
    const blockers: t.Additions = if (waits) .{ .add = other } else .{ .remove = other };
    return .{ .request = uim.typed.clone(a, t.MilestoneEdit{ .milestone = milestone.id, .blockedBy = blockers }) };
}

/// The open milestones of `milestones`, in their order, as the options of an issue's milestone,
/// the one `selected` names checked.
fn openMilestones(a: Allocator, milestones: []const t.Milestone, selected: ?[]const u8) []const t.MilestoneOption {
    var out: std.ArrayList(t.MilestoneOption) = .empty;
    for (milestones) |m| if (m.status == .open) must(out.append(a, .{
        .id = m.id,
        .name = m.name,
        .selected = core.optionalEql(selected, m.id),
    }));
    return out.items;
}

/// The items Waits For of the menu of `milestone`, of `milestones`, in their order: each it waits
/// for, checked, and each open one it can wait for, as git-native-issuez's terminal UI offers them:
/// not itself, and none that waits for it, itself or through those it waits for, which the library
/// refuses as a loop.
fn waitOptions(a: Allocator, milestones: []const t.Milestone, milestone: t.Milestone) []const t.MilestoneOption {
    var out: std.ArrayList(t.MilestoneOption) = .empty;
    for (milestones) |other| {
        const waits = forms.contains(milestone.blockedBy, other.id);
        const offered = waits or (other.status == .open and !eql(other.id, milestone.id) and
            !waitsThrough(a, milestones, other, milestone.id));
        if (offered) must(out.append(a, .{ .id = other.id, .name = other.name, .selected = waits }));
    }
    return out.items;
}

/// Whether `from` of `milestones` waits for the milestone `target`, itself or through those it
/// waits for, each once.
fn waitsThrough(a: Allocator, milestones: []const t.Milestone, from: t.Milestone, target: []const u8) bool {
    const seen = must(a.alloc(bool, milestones.len));
    @memset(seen, false);
    var stack: std.ArrayList(t.Milestone) = .empty;
    must(stack.append(a, from));
    while (stack.pop()) |m| for (m.blockedBy) |id| {
        if (eql(id, target)) return true;
        for (milestones, seen) |next, *was| if (!was.* and eql(next.id, id)) {
            was.* = true;
            must(stack.append(a, next));
        };
    };
    return false;
}

/// The field "Add a comment" holds nothing, untouched: as a comment was written, or another issue
/// is selected.
pub fn forgetComment(app: *Window) void {
    var values = app.forms.get(.IssueForm) orelse return;
    values.comment = null;
    app.forms.set(.IssueForm, values);
    app.touched.getPtr(.IssueForm).unset(@backingInt(M.FieldOf(.IssueForm).comment));
}

/// The search fields that find the branches and tags, the parent and the blockers of the issue
/// selected hold nothing.
fn forgetSearches(app: *Window) void {
    var values = app.forms.get(.IssueForm) orelse return;
    values.refsSearch = null;
    values.parentSearch = null;
    values.blockedBySearch = null;
    app.forms.set(.IssueForm, values);
}

/// Why Save of the title edited is not offered: the error of its field, which the detail shows
/// under it.
pub fn titleSaveWithheld(app: *const Window, reason: t.TitleSaveWithheld) []const u8 {
    return switch (reason) {
        .wrong => forms.titleError(app.shared.language, app.formValues(.IssueForm).title).?,
    };
}

/// What the conditions of the issues read, as the live state says it:
/// - Close Issue and Reopen Issue: the state of the issue selected, whether an issue under it is
///   open, and whether one above it is closed, as git-native-issuez finds them;
/// - Save of its title: whether the title edited is wrong;
/// - Edit Columns: where the workflow states come from;
/// - Move Up and Move Down: whether its card has a place to go up and down its column
///   (`selectedMoves`);
/// - the control of the order: whether the layout shown is sorted by a second criterion;
/// - Show Commits and Show People: whether the issues are laid out as the graph.
pub fn live(app: *const Window) t.IssuesLive {
    const area = &app.issues_area;
    var out: t.IssuesLive = .{
        .sortedThen = area.shownOrder().then != null,
        .graphed = area.layout == .graph,
        .onCards = area.layout != .list,
    };
    const read = app.issues.get() orelse return out;
    out.workflowSource = read.workflowSource;
    const issue = selectedIssue(app) orelse return out;
    out.selected = issue.state;
    out.titleWrong = area.editing.contains(.title) and
        forms.titleError(app.shared.language, app.formValues(.IssueForm).title) != null;
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    const index = indexOf(a, read);
    const place = index.get(issue.id).?;
    const moves = cardMoves(a, app, read, &index, place);
    out.movesUp = moves.up != null;
    out.movesDown = moves.down != null;
    const kin = kinOf(a, read, &index);
    out.closedAbove = kin.closed_above[place];
    out.openSubIssues = kin.open_under[place];
    return out;
}

/// A write of the description failed as it was edited since it was read, and the issues were read
/// again: the detail shows it as it is now, the field keeps the document edited, and a write of it
/// expects it as it is now. A document with nothing edited, which writes as the text it was read
/// from, is read again from the description as it is now: there is nothing typed to keep.
pub fn descriptionReread(app: *Window) void {
    if (!app.issues_area.editing.contains(.description)) return;
    const issue = selectedIssue(app) orelse return;
    app.issues_area.description_edits = issue.descriptionEdits;
    app.issues_area.description_changed = true;
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const was = app.issues_area.description_read.get() orelse "";
    const values = app.forms.get(.IssueForm) orelse return;
    if (eql(written(arena.allocator(), values.description, was), was)) readDescription(app, issue.description);
}

/// A call of `Op.EditIssue` is done: the text it wrote is edited no more.
pub fn issueEdited(app: *Window, action: M.CallAction(.@"Op.EditIssue")) void {
    switch (action) {
        .@"issue.title.save" => endIssueEdit(app, .title),
        .@"issue.description.save" => endIssueEdit(app, .description),
        else => {},
    }
}

/// The issues read of the working tree open take the place of those read before. The labels the
/// sheet New Issue has picked stay picked, by their names: the field names each by its place in the
/// labels read, which a read moves, and one no issue has any more is a new label of the sheet.
pub fn takeIssues(app: *Window, read: t.Issues) void {
    if (app.forms.get(.NewIssueDialog)) |v| if (app.issues.get()) |before| {
        var arena: std.heap.ArenaAllocator = .init(app.gpa);
        defer arena.deinit();
        const a = arena.allocator();
        var places: std.ArrayList(u32) = .empty;
        var named: std.ArrayList([]const u8) = .empty;
        must(named.appendSlice(a, v.newLabels orelse &.{}));
        for (v.labels orelse &.{}) |place| {
            if (place >= before.labels.len) continue;
            const name = before.labels[place];
            const now = for (read.labels, 0..) |label, i| {
                if (eql(label, name)) break i;
            } else null;
            if (now) |i| must(places.append(a, @intCast(i))) else must(named.append(a, name));
        }
        app.forms.edit(.NewIssueDialog, .{ .labels = places.items, .newLabels = named.items });
    };
    app.issues.set(app.gpa, read);
    // The issue whose texts are edited is gone: the edits end.
    if (selectedIssue(app) == null) endIssueEdits(app);
}

// ---- the sheet New Issue ----

/// The request of `Op.CreateIssue`: the issue the sheet New Issue holds, whose form `prepare`
/// checked, its labels by their names, each once and in the order of the names, and the issues
/// that block it each once, all in `a`.
pub fn newIssue(a: Allocator, app: *const Window) t.NewIssue {
    const v = app.formValues(.NewIssueDialog);
    const read = app.issues.get() orelse t.Issues{};
    var labels: Names = .empty;
    for (v.labels orelse &.{}) |place| if (place < read.labels.len) must(labels.put(a, read.labels[place], {}));
    for (v.newLabels orelse &.{}) |name| {
        const label = forms.trimmed(name);
        if (label.len != 0) must(labels.put(a, label, {}));
    }
    std.mem.sort([]const u8, labels.keys(), {}, lessThan);
    var blockers: Names = .empty;
    for (v.blockedBy orelse &.{}) |id| must(blockers.put(a, forms.trimmed(id), {}));
    return uim.typed.clone(a, t.NewIssue{
        .title = forms.trimmed(v.title),
        .description = written(a, v.description, ""),
        .labels = labels.keys(),
        .refs = pickedRefs(a, v),
        .milestone = forms.idOf(v.milestone),
        .parent = forms.idOf(v.parent),
        .blockedBy = blockers.keys(),
    });
}

/// `prepare` of `Op.EditNewIssue`: a label toggled is one the issues read have, and a branch, a
/// tag or a blocker the field does not hold is one the issue can take, of the issues read and the
/// branches and tags of the repository they were read with.
pub fn newIssueEditable(
    a: Allocator,
    app: *const Window,
    call: Rt.Call(.@"Op.EditNewIssue"),
) Rt.Prepared(.@"Op.EditNewIssue") {
    const op = .@"Op.EditNewIssue";
    const v = app.forms.get(.NewIssueDialog) orelse uim.FormStore(M).initial(.NewIssueDialog);
    const read = app.issues.get() orelse t.Issues{};
    const language = app.shared.language;
    switch (call.action) {
        .@"issue.new.label.toggle" => |picked| if (picked.label >= read.labels.len)
            return invalid(op, plain(language, .no_such_label)),
        .@"issue.new.ref.toggle" => |picked| if (!holdsId(v.refs orelse &.{}, picked.ref)) {
            if (forms.refsError(language, read.refs, &.{picked.ref}, &.{})) |why| return invalid(op, why);
        },
        .@"issue.new.blocker.toggle" => |picked| if (!holdsId(v.blockedBy orelse &.{}, picked.blocker)) {
            if (forms.blockerError(a, language, read, null, picked.blocker)) |why| return invalid(op, why);
        },
    }
    return .{ .request = {} };
}

/// The field of the sheet New Issue that `action` toggles, which `prepare` checked: without the
/// item where it holds it, every time it holds it, else with it last. The field counts as edited.
pub fn editNewIssue(app: *Window, action: M.CallAction(.@"Op.EditNewIssue")) void {
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    // A copy: the store frees what it held as it takes the field.
    const v = uim.typed.clone(a, app.forms.get(.NewIssueDialog) orelse uim.FormStore(M).initial(.NewIssueDialog));
    const Field = M.FieldOf(.NewIssueDialog);
    const field: Field = switch (action) {
        .@"issue.new.label.toggle" => |picked| labels: {
            var places: std.ArrayList(u32) = .empty;
            const had = std.mem.findScalar(u32, v.labels orelse &.{}, picked.label) != null;
            for (v.labels orelse &.{}) |place| if (place != picked.label) must(places.append(a, place));
            if (!had) must(places.append(a, picked.label));
            app.forms.edit(.NewIssueDialog, .{ .labels = places.items });
            break :labels .labels;
        },
        .@"issue.new.ref.toggle" => |picked| refs: {
            app.forms.edit(.NewIssueDialog, .{ .refs = toggled(a, v.refs orelse &.{}, picked.ref) });
            break :refs .refs;
        },
        .@"issue.new.blocker.toggle" => |picked| blockers: {
            app.forms.edit(.NewIssueDialog, .{ .blockedBy = toggled(a, v.blockedBy orelse &.{}, picked.blocker) });
            break :blockers .blockedBy;
        },
    };
    app.touched.getPtr(.NewIssueDialog).set(@backingInt(field));
}

/// `items` without each that is `item` without the white space around it, where one is; else with
/// `item` last.
fn toggled(a: Allocator, items: []const []const u8, item: []const u8) []const []const u8 {
    var out: std.ArrayList([]const u8) = .empty;
    for (items) |x| if (!eql(forms.trimmed(x), item)) must(out.append(a, x));
    if (out.items.len == items.len) must(out.append(a, item));
    return out.items;
}

/// An item of each label of `labels`, in `a`, checked where `selected` holds its place.
fn labelItems(a: Allocator, labels: []const []const u8, selected: []const u32) []t.LabelItem {
    const items = must(a.alloc(t.LabelItem, labels.len));
    for (items, labels, 0..) |*item, name, place| item.* = .{
        .name = name,
        .selected = std.mem.findScalar(u32, selected, @intCast(place)) != null,
    };
    return items;
}

/// The view model of the sheet New Issue: what its fields offer, of the issues read, and what its
/// form picked of them.
pub fn newIssueModel(a: Allocator, app: *const Window) t.NewIssueModel {
    const v = app.formValues(.NewIssueDialog);
    const read = app.issues.get() orelse t.Issues{};
    const labels = labelItems(a, read.labels, v.labels orelse &.{});
    var labels_held: std.ArrayList([]const u8) = .empty;
    for (labels) |item| if (item.selected) must(labels_held.append(a, item.name));
    const milestones = openMilestones(a, read.milestones, forms.idOf(v.milestone));
    const parent = forms.idOf(v.parent);
    const blocked_by = v.blockedBy orelse &.{};
    var parents: std.ArrayList(Candidate) = .empty;
    const blockers = must(a.alloc(Candidate, read.issues.len));
    for (read.issues, blockers) |issue, *blocker| {
        if (forms.parentError(app.shared.language, read, null, issue.id) == null)
            must(parents.append(a, .{ .issue = issue, .picked = core.optionalEql(parent, issue.id) }));
        blocker.* = .{ .issue = issue, .picked = holdsId(blocked_by, issue.id) };
    }
    var blocked_links: std.ArrayList(t.IssueLink) = .empty;
    var blocked_titles: std.ArrayList([]const u8) = .empty;
    for (blocked_by) |id| if (forms.issueIndex(read, forms.trimmed(id))) |place| {
        must(blocked_links.append(a, linkOf(read.issues[place])));
        must(blocked_titles.append(a, read.issues[place].title));
    };
    const refs = pickedRefs(a, v);
    const about = must(a.alloc(t.AboutRef, refs.len));
    for (about, refs) |*ref, name| ref.* = .{ .name = name, .there = forms.refNamed(read.refs, name) != null };
    const parent_at = if (parent) |id| forms.issueIndex(read, id) else null;
    const parent_link: ?t.IssueLink = if (parent_at) |at| linkOf(read.issues[at]) else null;
    const parent_title: []const []const u8 = if (parent_at) |at|
        must(a.dupe([]const u8, &.{read.issues[at].title}))
    else
        &.{};
    return .{
        .title = app.words().new_issue,
        .primary = app.words().create_issue,
        .labels = labels,
        .milestones = milestones,
        .refs = texts.aboutRefs(a, app.shared.language, about),
        .parent = parent_link,
        .blockedBy = blocked_links.items,
        .refPicker = refPicker(a, app.shared.language, read.refs, refs, v.refsSearch),
        .parentPicker = picker(a, app.shared.language, parents.items, v.parentSearch, .one),
        .blockerPicker = picker(a, app.shared.language, blockers, v.blockedBySearch, .several),
        .labelsHeld = texts.held(a, app.shared.language, labels_held.items),
        .refsHeld = texts.held(a, app.shared.language, refs),
        .parentHeld = texts.held(a, app.shared.language, parent_title),
        .blockedByHeld = texts.held(a, app.shared.language, blocked_titles.items),
        .completion = Window.completion(a, app, .NewIssueDialog),
        .completionHelp = Window.completionHelp(a, app.shared.language, .NewIssueDialog),
    };
}

/// An issue a field that finds issues can take, and whether the field holds it.
const Candidate = struct { issue: t.Issue, picked: bool };

/// How many issues a field that finds issues holds: one at most, or several.
const Holds = enum { one, several };

/// Whether the ids of a field, `ids`, hold `id`, each without the white space around it.
fn holdsId(ids: []const []const u8, id: []const u8) bool {
    for (ids) |x| if (eql(forms.trimmed(x), id)) return true;
    return false;
}

/// The field that finds an issue, of `candidates`, in the list's order, by what is `typed` in its
/// search field: those that match it, the closest first, as `t.IssuePicker.matches` says; a field
/// of `one` issue at most starts its list with None while nothing is typed.
fn picker(
    a: Allocator,
    language: t.Language,
    candidates: []const Candidate,
    typed: ?[]const u8,
    holds: Holds,
) t.IssuePicker {
    const text = forms.trimmed(typed);
    var ranked: fuzzy.Ranked(t.IssueMatch) = .{};
    for (candidates) |candidate| if (closeness(candidate.issue, text)) |score| must(ranked.add(a, score, .{
        .id = candidate.issue.id,
        .shortId = candidate.issue.shortId,
        .title = candidate.issue.title,
        .state = candidate.issue.state,
        .picked = candidate.picked,
    }));
    const listed = must(ranked.closest(a, null));
    const none = holds == .one and text.len == 0;
    return .{
        .matches = listed,
        .none = none,
        .empty = if (listed.len == 0 and !none) texts.nonePickable(language, text.len != 0) else null,
    };
}

/// The names of the branches and tags `refs`, in their order.
fn aboutNames(a: Allocator, refs: []const t.AboutRef) []const []const u8 {
    const names = must(a.alloc([]const u8, refs.len));
    for (names, refs) |*name, ref| name.* = ref.name;
    return names;
}

/// The branches and tags the field `refs` of the sheet New Issue holds, each once, in its order,
/// without the white space around them; a blank one is none.
fn pickedRefs(a: Allocator, v: t.NewIssueFields) []const []const u8 {
    var names: Names = .empty;
    for (v.refs orelse &.{}) |name| {
        const ref = forms.trimmed(name);
        if (ref.len != 0) must(names.put(a, ref, {}));
    }
    return names.keys();
}

/// The field that picks the branches and tags an issue is about, of the repository's `known`, which
/// holds `picked`, by what is `typed` in its search field: those that match it, the closest first,
/// as `t.RefPicker` says.
fn refPicker(
    a: Allocator,
    language: t.Language,
    known: []const t.KnownRef,
    picked: []const []const u8,
    typed: ?[]const u8,
) t.RefPicker {
    // Which name of the field names each branch or tag; the others it holds are rows of their own.
    const holder = must(a.alloc(?usize, known.len));
    @memset(holder, null);
    var others: std.ArrayList(t.RefMatch) = .empty;
    for (picked, 0..) |name, i| {
        const place = forms.refNamed(known, name) orelse {
            must(others.append(a, .{ .name = name, .missing = texts.refMissing(language), .picked = true }));
            continue;
        };
        if (holder[place] == null) holder[place] = i else must(others.append(a, .{
            .name = name,
            .kind = known[place].kind,
            .picked = true,
        }));
    }
    var candidates: std.ArrayList(t.RefMatch) = .empty;
    for (known, holder) |ref, held| if (held) |i| {
        must(candidates.append(a, .{ .name = picked[i], .kind = ref.kind, .picked = true }));
    } else if (forms.refWritable(ref.name)) {
        must(candidates.append(a, .{ .name = ref.name, .kind = ref.kind }));
    };
    must(candidates.appendSlice(a, others.items));
    const text = forms.trimmed(typed);
    var ranked: fuzzy.Ranked(t.RefMatch) = .{};
    for (candidates.items) |match| if (fuzzy.score(match.name, text)) |score| must(ranked.add(a, score, match));
    const listed = must(ranked.closest(a, null));
    return .{
        .matches = listed,
        .empty = if (listed.len == 0) texts.noRefPickable(language, text.len != 0) else null,
    };
}

/// How close `issue` is to `typed`: its title as `fuzzy` ranks it, or an id that starts with it,
/// with a `#` before it or not, as close as a title that does; null where neither matches.
fn closeness(issue: t.Issue, typed: []const u8) ?fuzzy.Score {
    if (idStarts(issue, typed)) return .{ .tier = .prefix };
    return fuzzy.score(issue.title, typed);
}

/// Whether the id of `issue` starts with `typed`, whatever the case, with a `#` before it or not;
/// not where `typed` is empty or `#` alone.
fn idStarts(issue: t.Issue, typed: []const u8) bool {
    const id = std.mem.cutPrefix(u8, typed, "#") orelse typed;
    return id.len != 0 and std.ascii.startsWithIgnoreCase(issue.id, id);
}

/// Names, each once, in the order they were put.
const Names = std.StringArrayHashMapUnmanaged(void);

fn lessThan(_: void, x: []const u8, y: []const u8) bool {
    return std.mem.lessThan(u8, x, y);
}

/// The search text, which issues the list shows, the label, the author, the layout, whether the
/// detail beside the board and the graph is hidden, whether the graph shows the commits and the
/// people, or the order of the layout shown, as `action` sets it.
pub fn filterIssues(app: *Window, action: M.CallAction(.@"Op.FilterIssues")) void {
    const area = &app.issues_area;
    switch (action) {
        .@"issues.sort" => |choice| area.sortBy(choice.criterion),
        .@"issues.sort.reversed" => |direction| area.shownOrderPtr().first.reversed = direction.reversed,
        .@"issues.sort.then" => |choice| area.thenBy(choice.criterion),
        // The condition `issuesSortedThen` held: there is a second.
        .@"issues.sort.then.reversed" => |direction| if (area.shownOrderPtr().then) |*then| {
            then.reversed = direction.reversed;
        },
        .@"issues.search" => |typed| area.search.setText(app.gpa, forms.trimmed(typed.search)),
        .@"issues.state" => |choice| area.state = choice.state,
        .@"issues.layout" => |choice| area.layout = choice.issuesLayout,
        .@"issues.detail.toggle" => area.detail_hidden = !area.detail_hidden,
        .@"issues.commits.toggle" => area.show_commits = !area.show_commits,
        .@"issues.people.toggle" => area.show_people = !area.show_people,
        .@"issues.label" => |choice| if (choice.label) |place| {
            // `prepare` refused a place the labels read don't have, in the same message.
            area.label.set(app.gpa, app.issues.get().?.labels[place]);
        } else area.label.clear(),
        .@"issues.author" => |choice| if (choice.issueAuthor) |place| {
            var arena: std.heap.ArenaAllocator = .init(app.gpa);
            defer arena.deinit();
            // `prepare` refused a place the authors read don't have, in the same message.
            area.author.set(app.gpa, authorsOf(arena.allocator(), app.issues.get().?)[place].email);
        } else area.author.clear(),
    }
}

/// A person who wrote issues: their e-mail address, which tells one from another whatever the case
/// of its letters, and their name.
const Person = struct {
    name: []const u8,
    email: []const u8,

    fn before(_: void, x: Person, y: Person) bool {
        if (!std.ascii.eqlIgnoreCase(x.name, y.name)) return std.ascii.lessThanIgnoreCase(x.name, y.name);
        if (!eql(x.name, y.name)) return std.mem.lessThan(u8, x.name, y.name);
        return std.mem.lessThan(u8, x.email, y.email);
    }
};

/// The people who wrote the issues of `read`, each e-mail address once whatever the case of its
/// letters, by the name and the address the newest of their issues gives, in the order of their
/// names whatever the case of their letters, then of their addresses: `issues.author` names one by
/// its place here.
fn authorsOf(a: Allocator, read: t.Issues) []const Person {
    // Keyed by the address in lower case; the issues are read newest first, so the first person
    // of an address is the newest.
    var people: std.StringArrayHashMapUnmanaged(Person) = .empty;
    for (read.issues) |issue| {
        const entry = must(people.getOrPut(a, must(std.ascii.allocLowerString(a, issue.author.email))));
        if (!entry.found_existing) entry.value_ptr.* = .{ .name = issue.author.name, .email = issue.author.email };
    }
    const out = must(a.dupe(Person, people.values()));
    std.mem.sort(Person, out, {}, Person.before);
    return out;
}

// ---- the board ----

/// The request of `Op.EditIssue` that moves the issue of a card as `choice` says, checked against
/// the board of the issues read, as git-native-issuez's board checks a drop: the issue is one of
/// them; the column is one of the board's, and one a card of another column lands in; the card it
/// lands before is another of that column's; the issue goes to done work only while no issue under
/// it is open, and out of it only while no issue above it is closed. Within its own column, a move
/// reorders it, which only the board's order by Manual lets it, as git-native-issuez's board
/// reorders cards (`IssueOrder.byHand`): the card lands in a gap of its group (`Board.landing`),
/// somewhere else than it is, as a write of the place it has would still write its key. Into
/// another column, it lands before the card named where the board is sorted by Manual first, in
/// its group where by Manual second, and else last, where the order puts it. Else it fails with
/// `Input.Invalid`, whose route is quiet, and whose cause is the words of a reorder refused
/// (`reorderRefusal`).
fn moveRequest(a: Allocator, app: *const Window, choice: t.IssueMoveChoice) Rt.Prepared(.@"Op.EditIssue") {
    const op = .@"Op.EditIssue";
    const read = app.issues.get() orelse return invalid(op, "no issues were read");
    const index = indexOf(a, read);
    const place = index.get(choice.issue) orelse return invalid(op, "the repository has no such issue");
    const issue = read.issues[place];
    const states: u32 = @intCast(read.workflowStates.len);
    if (choice.column > states) return invalid(op, "the board has no such column");
    const done = choice.column == states;
    const board: Board = .of(a, app, read, &index, &.{});
    const cards = board.columns[choice.column].items;
    const at = std.mem.findScalar(u32, cards, place);
    if (at == null and !takesCards(read, choice.column))
        return invalid(op, "the settings name no such workflow state");
    const family = kinOf(a, read, &index);
    if (done and family.staysOpen(read, place)) return invalid(op, "an issue under it is open");
    if (!done and family.staysDone(read, place)) return invalid(op, "an issue above it is closed");
    const anchor: ?u32 = if (choice.before) |id| anchor: {
        const anchor = index.get(id) orelse return invalid(op, "the repository has no such issue");
        if (anchor == place) return invalid(op, "a card lands before another");
        if (std.mem.findScalar(u32, cards, anchor) == null) return invalid(op, "the column has no such card");
        break :anchor anchor;
    } else null;
    const order = board.sorting.order;
    const filter: Filter = .of(app);
    const lands: t.IssuePlace = if (at) |i| own: {
        const refused = reorderRefusal(app.words(), order);
        if (!order.byHand()) return invalid(op, refused.?);
        const group = board.groupIn(choice.column, cards, place).?;
        const landed = board.landing(filter, choice.column, cards, group, anchor) orelse return invalid(op, refused.?);
        const stays = switch (landed) {
            .before => |id| i + 1 < cards.len and eql(read.issues[cards[i + 1]].id, id),
            .after => |id| eql(id, issue.id),
            .last => i + 1 == cards.len,
        };
        if (stays) return invalid(op, "the card would land where it is");
        break :own landed;
    } else if (!order.byHand())
        .last
    else if (order.first.criterion == .rank)
        if (choice.before) |id| .{ .before = id } else .last
    else other: {
        const group = board.groupIn(choice.column, cards, place) orelse break :other .last;
        break :other board.landing(filter, choice.column, cards, group, anchor) orelse .last;
    };
    const move: t.IssueMove = .{
        .to = if (done) .done else .{ .workflow = read.workflowStates[choice.column] },
        .place = lands,
    };
    return .{ .request = uim.typed.clone(a, t.IssueEdit{ .issue = issue.id, .change = .{ .move = move } }) };
}

/// Why a card of the board sorted by `order` is not reordered within its column, in `words`: by
/// Manual neither first nor second; by Manual bottom first; or out of the cards equal to it by the
/// first criterion, where it is sorted by Manual second. Null where it is sorted by Manual first,
/// and by Manual second after the state, which every card of a column shares.
fn reorderRefusal(words: M.texts, order: t.IssueOrder) ?[]const u8 {
    if (!order.byHand()) {
        const then_bottom = if (order.then) |then| then.criterion == .rank else false;
        return if (order.first.criterion == .rank or then_bottom) words.reorder_top_first else words.reorder_by_manual;
    }
    return switch (order.first.criterion) {
        .created => words.reorder_same_day_created,
        .updated => words.reorder_same_day_updated,
        .priority => words.reorder_same_priority,
        .state, .rank => null,
    };
}

/// The cards of the board, each column's in the window's order of the board
/// (`IssuesArea.board_order`), where Manual is the person's order with the moves in flight on it.
const Board = struct {
    read: t.Issues,
    sorting: Sorting,
    /// Each column's issues, by their places in `read`, a column per workflow state and done work
    /// last.
    columns: []std.ArrayList(u32),
    /// Of each issue on the board, by its place, where it is in its column in the person's order.
    ranks: []const u32,

    /// The board of `read`, with the moves of `running` on it.
    fn of(a: Allocator, app: *const Window, read: t.Issues, index: *const Index, running: []const core.Running) Board {
        const columns = rankedColumns(a, read);
        withMoves(a, read, index, columns, running);
        const ranks = must(a.alloc(u32, read.issues.len));
        @memset(ranks, 0);
        for (columns) |column| for (column.items, 0..) |place, i| {
            ranks[place] = @intCast(i);
        };
        const board: Board = .{
            .read = read,
            .sorting = .{ .order = app.issues_area.board_order, .utc_offset = app.shared.utc_offset },
            .columns = columns,
            .ranks = ranks,
        };
        for (columns, 0..) |column, c| {
            const in: InColumn = .{ .board = board, .column = @intCast(c) };
            std.mem.sort(u32, column.items, in, InColumn.lessThan);
        }
        return board;
    }

    const InColumn = struct {
        board: Board,
        column: u32,

        fn lessThan(in: InColumn, x: u32, y: u32) bool {
            return in.board.compare(in.column, x, y) == .lt;
        }
    };

    /// `.lt` where the issue at `x` comes before the one at `y` in the column `column`: by the
    /// first criterion, then by the second, then in the person's order.
    fn compare(board: Board, column: u32, x: u32, y: u32) std.math.Order {
        const order = board.sorting.order;
        const by_day = order.then != null;
        if (board.by(column, order.first, x, y, by_day).differ()) |first| return first;
        if (order.then) |then| if (board.by(column, then, x, y, false).differ()) |second| return second;
        return std.math.order(board.ranks[x], board.ranks[y]);
    }

    /// `.lt` where the issue at `x` comes first by `criterion` in the column `column`, in its
    /// direction: Manual by the places in the person's order.
    fn by(board: Board, column: u32, criterion: t.IssueSorting, x: u32, y: u32, by_day: bool) std.math.Order {
        if (criterion.criterion == .rank) {
            const natural = std.math.order(board.ranks[x], board.ranks[y]);
            return if (criterion.reversed) natural.invert() else natural;
        }
        return board.sorting.by(criterion, board.inColumn(column, x), board.inColumn(column, y), by_day);
    }

    /// The issue at `place` as the column `column` holds it: open in its workflow state, or done.
    fn inColumn(board: Board, column: u32, place: u32) t.Issue {
        var issue = board.read.issues[place];
        if (column == board.read.workflowStates.len) {
            issue.state = .closed;
        } else {
            issue.state = .open;
            issue.workflow = column;
        }
        return issue;
    }

    /// Where among `cards`, of the column `column` in the board's order, the cards of the group of
    /// the issue at `place` are, those equal to it by the first criterion, as git-native-issuez's
    /// board finds them (`groupIn`): every card where the board is sorted by Manual first; null
    /// where none is.
    fn groupIn(board: Board, column: u32, cards: []const u32, place: u32) ?Range {
        if (board.sorting.order.first.criterion == .rank) return .{ .start = 0, .end = @intCast(cards.len) };
        const start = for (cards, 0..) |x, n| {
            if (board.sameGroup(column, x, place)) break n;
        } else return null;
        var end = start + 1;
        while (end < cards.len and board.sameGroup(column, cards[end], place)) end += 1;
        return .{ .start = @intCast(start), .end = @intCast(end) };
    }

    /// Whether the issues at `x` and `y` are equal by the first criterion in the column `column`.
    fn sameGroup(board: Board, column: u32, x: u32, y: u32) bool {
        const order = board.sorting.order;
        return board.by(column, order.first, x, y, order.then != null) == .eq;
    }

    /// Where a card dropped among `cards`, of the column `column`, before the card at `anchor`, or
    /// under the last for none, lands, as the cards of its group `group` let it: right before a
    /// card of the group; after its last card, or last, in the gap under it, where `filter` shows
    /// none of the cards between; null for a gap outside the group.
    fn landing(
        board: Board,
        filter: Filter,
        column: u32,
        cards: []const u32,
        group: Range,
        anchor: ?u32,
    ) ?t.IssuePlace {
        const gap = if (anchor) |x| std.mem.findScalar(u32, cards, x).? else cards.len;
        if (gap < group.start) return null;
        if (gap < group.end) return .{ .before = board.read.issues[cards[gap]].id };
        for (cards[group.end..gap]) |x| if (filter.shows(board.inColumn(column, x))) return null;
        if (group.end == cards.len) return .last;
        return .{ .after = board.read.issues[cards[group.end - 1]].id };
    }

    /// `options`, the columns a card of the issue at `place` can be moved to, each that it moves to
    /// with the gaps of `shown`, the cards each column's that the filter shows, it lands at there
    /// (`WorkflowOption.lands`), as `moveRequest` lands it in another column.
    fn landIn(board: Board, options: []t.WorkflowOption, shown: []const []const u32, place: u32) []t.WorkflowOption {
        if (!board.sorting.order.byHand()) return options;
        for (options, shown, 0..) |*option, cards, c| if (option.move != null) {
            const group = board.groupIn(@intCast(c), cards, place) orelse continue;
            option.lands = .{ .first = group.start, .last = group.end };
        };
        return options;
    }
};

/// Cards of a column, from the place `start` to the place before `end`.
const Range = struct { start: u32, end: u32 };

/// The column of the board `issue` of `read` is in, by its place in the board's columns: done
/// work, the last, for one that is done, else its workflow state's; none where `read` names no
/// workflow state of it.
fn columnOf(read: t.Issues, issue: t.Issue) ?u32 {
    const states: u32 = @intCast(read.workflowStates.len);
    if (issue.state == .closed) return states;
    const place = issue.workflow orelse 0;
    return if (place < states) place else null;
}

/// The issues of `read` on the board, by their places, a column per workflow state and done work
/// last, each in the person's order (`rankLess`).
fn rankedColumns(a: Allocator, read: t.Issues) []std.ArrayList(u32) {
    const columns = must(a.alloc(std.ArrayList(u32), read.workflowStates.len + 1));
    @memset(columns, .empty);
    for (read.issues, 0..) |issue, place| if (columnOf(read, issue)) |c| must(columns[c].append(a, @intCast(place)));
    for (columns) |column| std.mem.sort(u32, column.items, read, rankLess);
    return columns;
}

/// The order of `git issue ls --sort rank` (`Issue.rank`), of the issues of `read` at `x` and `y`:
/// `rankOrder`, and by id where two are the same.
fn rankLess(read: t.Issues, x: u32, y: u32) bool {
    const one = read.issues[x];
    const other = read.issues[y];
    return (rankOrder(one, other).differ() orelse std.mem.order(u8, one.id, other.id)) == .lt;
}

/// `.lt` where `one` comes first in the person's order: those with a key first, by their keys'
/// bytes, then those without, the oldest made first.
fn rankOrder(one: t.Issue, other: t.Issue) std.math.Order {
    if (one.rank != null and other.rank != null) return std.mem.order(u8, one.rank.?, other.rank.?);
    if (one.rank != null) return .lt;
    if (other.rank != null) return .gt;
    return std.math.order(one.author.time, other.author.time);
}

/// The moves of the calls of `running` that write one, put on `columns`, the board of `read`, in
/// the order the calls were made: each card at the place its move puts it, as the write will.
fn withMoves(
    a: Allocator,
    read: t.Issues,
    index: *const Index,
    columns: []std.ArrayList(u32),
    running: []const core.Running,
) void {
    const Moved = struct {
        call: u64,
        issue: []const u8,
        move: t.IssueMove,

        fn earlier(_: void, x: @This(), y: @This()) bool {
            return x.call < y.call;
        }
    };
    var moves: std.ArrayList(Moved) = .empty;
    for (running) |*r| {
        const call = r.call(.@"Op.EditIssue") orelse continue;
        const edit = call.request orelse continue;
        switch (edit.change) {
            .move => |move| must(moves.append(a, .{ .call = r.id, .issue = edit.issue, .move = move })),
            else => {},
        }
    }
    std.mem.sort(Moved, moves.items, {}, Moved.earlier);
    for (moves.items) |moved| {
        const place = index.get(moved.issue) orelse continue;
        const to: u32 = switch (moved.move.to) {
            .done => @intCast(read.workflowStates.len),
            .workflow => |name| for (read.workflowStates, 0..) |state, i| {
                if (eql(state, name)) break @intCast(i);
            } else continue,
        };
        for (columns) |*column| if (std.mem.findScalar(u32, column.items, place)) |i| {
            _ = column.orderedRemove(i);
        };
        const cards = &columns[to];
        const at: usize = switch (moved.move.place) {
            .last => cards.items.len,
            inline .before, .after => |id, side| at: {
                const anchor = index.get(id) orelse break :at cards.items.len;
                const i = std.mem.findScalar(u32, cards.items, anchor) orelse break :at cards.items.len;
                break :at if (side == .after) i + 1 else i;
            },
        };
        must(cards.insert(a, at, place));
    }
}

/// Of each issue of `read`, by its place: whether an issue under it is open, and whether one
/// above it is closed, as git-native-issuez finds them.
const Kin = struct {
    open_under: []bool,
    closed_above: []bool,

    /// The issue of `read` at `place` is open and an issue under it is: it goes to done work not.
    fn staysOpen(kin: Kin, read: t.Issues, place: u32) bool {
        return read.issues[place].state == .open and kin.open_under[place];
    }

    /// The issue of `read` at `place` is closed and an issue above it is: it leaves done work not.
    fn staysDone(kin: Kin, read: t.Issues, place: u32) bool {
        return read.issues[place].state == .closed and kin.closed_above[place];
    }
};

/// The column `column` of the board of `read` is one a card of another column lands in: done work,
/// or a workflow state the settings name.
fn takesCards(read: t.Issues, column: usize) bool {
    return column == read.workflowStates.len or column < configuredStates(read).len;
}

/// The workflow states the settings name, of the issues read: the first of their states.
pub fn configuredStates(read: t.Issues) []const []const u8 {
    return read.workflowStates[0..@min(read.configuredStates, read.workflowStates.len)];
}

fn kinOf(a: Allocator, read: t.Issues, index: *const Index) Kin {
    const kin: Kin = .{
        .open_under = must(a.alloc(bool, read.issues.len)),
        .closed_above = must(a.alloc(bool, read.issues.len)),
    };
    @memset(kin.open_under, false);
    @memset(kin.closed_above, false);
    for (read.issues, 0..) |issue, place| {
        var up = issue.parent;
        // A loop someone else made ends.
        var hops: usize = 0;
        while (up) |id| : (hops += 1) {
            if (hops > read.issues.len) break;
            const above = index.get(id) orelse break;
            if (issue.state == .open) kin.open_under[above] = true;
            if (read.issues[above].state == .closed) kin.closed_above[place] = true;
            up = read.issues[above].parent;
        }
    }
    return kin;
}

/// The columns of the board of `read`, with the moves of `running` on them, of the issues the
/// filter shows, each card at its place in the board's order, with the gaps of its column a drop of
/// it lands in, and its moves up and down there.
fn boardColumns(
    a: Allocator,
    app: *const Window,
    read: t.Issues,
    index: *const Index,
    sub_issues: SubIssues,
    running: []const core.Running,
) []const t.IssueColumnItem {
    const board: Board = .of(a, app, read, index, running);
    const by_hand = board.sorting.order.byHand();
    const family = kinOf(a, read, index);
    const states: u32 = @intCast(read.workflowStates.len);
    const selected = app.issues_area.selected.get();
    const items = must(a.alloc(t.IssueColumnItem, board.columns.len));
    const columns = shownCards(a, board, .of(app));
    for (items, columns, 0..) |*item, shown, c| {
        const done = c == states;
        const column_place: u32 = @intCast(c);
        const cards = must(a.alloc(t.IssueCard, shown.len));
        for (cards, shown, 0..) |*card, place, i| {
            const issue = board.inColumn(column_place, place);
            const group: ?Range = if (by_hand) board.groupIn(column_place, shown, place).? else null;
            const moves: CardMoves = if (group) |g| .of(read, shown, column_place, @intCast(i), g) else .{};
            card.* = .{
                .id = issue.id,
                .shortId = issue.shortId,
                .forgeIds = texts.forgeIds(a, app.shared.language, issue.forgeIds),
                .title = issue.title,
                .state = issue.state,
                .labels = issue.labels,
                .assigned = texts.assignees(a, app.shared.language, assigneesOf(a, read, issue)),
                .progress = sub_issues.progress(a, place),
                .blocked = blocked(read, index, issue),
                .selected = core.optionalEql(selected, issue.id),
                .staysOpen = family.staysOpen(read, place),
                .staysDone = family.staysDone(read, place),
                .lands = if (group) |g| .{ .first = g.start, .last = g.end } else null,
                .stays = .{ .first = @intCast(i), .last = @intCast(i + 1) },
                .up = moves.up,
                .down = moves.down,
                .targets = board.landIn(
                    columnOptions(a, app.words(), read, family, place, column_place),
                    columns,
                    place,
                ),
            };
        }
        const hidden: ?[]const u8 = switch (app.issues_area.state) {
            .open => if (done) app.words().done_work_hidden else null,
            .closed => if (done) null else app.words().open_work_hidden,
        };
        item.* = .{
            .name = if (done) app.words().done_work else read.workflowStates[c],
            .done = done,
            .count = @intCast(cards.len),
            .cards = cards,
            .empty = if (cards.len != 0) null else hidden orelse app.words().no_cards,
            .takesCards = takesCards(read, c),
        };
    }
    return items;
}

/// The moves of a card up and down its column: to the gap above the card over it and to the gap
/// under the card under it, each as a drop there sends it, before the card under the gap; none
/// past an end of its group.
const CardMoves = struct {
    up: ?t.IssueMoveChoice = null,
    down: ?t.IssueMoveChoice = null,

    /// The moves of the card at `i` of `shown`, the cards of the column `column` of the board of
    /// `read` the filter shows, whose group is `group`.
    fn of(read: t.Issues, shown: []const u32, column: u32, i: u32, group: Range) CardMoves {
        const move: t.IssueMoveChoice = .{ .issue = read.issues[shown[i]].id, .column = column };
        var out: CardMoves = .{};
        if (i > group.start) {
            out.up = move;
            out.up.?.before = read.issues[shown[i - 1]].id;
        }
        if (i + 1 < group.end) {
            out.down = move;
            if (i + 2 < shown.len) out.down.?.before = read.issues[shown[i + 2]].id;
        }
        return out;
    }
};

/// The moves up and down of the card of the issue selected, as the board shows it, in `a`: none
/// while the area lays the issues out otherwise, the filter hides it, or the board's order lets
/// no card be reordered by hand. The board is the issues read, as `moveRequest` checks a move
/// against it.
fn selectedMoves(a: Allocator, app: *const Window) CardMoves {
    const read = app.issues.get() orelse return .{};
    const id = app.issues_area.selected.get() orelse return .{};
    const index = indexOf(a, read);
    return cardMoves(a, app, read, &index, index.get(id) orelse return .{});
}

/// The moves up and down of the card of the issue of `read` at `place`, of which `index` holds the
/// places, as `selectedMoves` says them.
fn cardMoves(a: Allocator, app: *const Window, read: t.Issues, index: *const Index, place: u32) CardMoves {
    if (app.issues_area.layout != .board) return .{};
    const board: Board = .of(a, app, read, index, &.{});
    if (!board.sorting.order.byHand()) return .{};
    for (shownCards(a, board, .of(app)), 0..) |shown, c| {
        const i = std.mem.findScalar(u32, shown, place) orelse continue;
        const column: u32 = @intCast(c);
        return .of(read, shown, column, @intCast(i), board.groupIn(column, shown, place).?);
    }
    return .{};
}

/// Each column's cards of `board` that `filter` shows, by their places, in the board's order: in
/// done work, or out of it, as its move puts them.
fn shownCards(a: Allocator, board: Board, filter: Filter) []const []const u32 {
    const columns = must(a.alloc([]const u32, board.columns.len));
    for (columns, board.columns, 0..) |*shown, column, c| {
        var cards: std.ArrayList(u32) = .empty;
        for (column.items) |place| if (filter.shows(board.inColumn(@intCast(c), place))) must(cards.append(a, place));
        shown.* = cards.items;
    }
    return columns;
}

/// The issue whose card is next to the card of `selected` on the board, `way`: up and down the
/// card over it and under it in its column; left and right the card at its place in the nearest
/// column that way with cards, or that column's last where it holds fewer. The first card of the
/// first column with cards where the board shows no card of `selected`; null where no card is that
/// way. The board is the issues read's, with no move still being written on it: `prepare` knows
/// no call that runs.
fn boardStep(a: Allocator, app: *const Window, selected: ?[]const u8, way: t.StepWay) ?[]const u8 {
    const read = app.issues.get() orelse return null;
    const index = indexOf(a, read);
    const columns = shownCards(a, .of(a, app, read, &index, &.{}), .of(app));
    const Card = struct { column: usize, card: usize };
    const at: ?Card = at: for (columns, 0..) |cards, c| {
        for (cards, 0..) |place, i| if (core.optionalEql(selected, read.issues[place].id)) break :at .{
            .column = c,
            .card = i,
        };
    } else null;
    const from = at orelse {
        for (columns) |cards| if (cards.len != 0) return read.issues[cards[0]].id;
        return null;
    };
    const cards = columns[from.column];
    const to = switch (way) {
        .up => if (from.card > 0) cards[from.card - 1] else return null,
        .down => if (from.card + 1 < cards.len) cards[from.card + 1] else return null,
        .left, .right => across: {
            var c = from.column;
            while (true) {
                if (way == .left) {
                    if (c == 0) return null;
                    c -= 1;
                } else {
                    c += 1;
                    if (c == columns.len) return null;
                }
                const next = columns[c];
                if (next.len != 0) break :across next[@min(from.card, next.len - 1)];
            }
        },
    };
    return read.issues[to].id;
}

/// The columns of the board the issue of `read` at `place` can be moved to, as its detail offers
/// them: each with the move a pick of it sends, last in that column, none for the column it is in,
/// with the moves of `running` on the board, and none for one it lands not in, as a card of the
/// board lands not.
fn workflowOptions(
    a: Allocator,
    words: M.texts,
    read: t.Issues,
    index: *const Index,
    running: []const core.Running,
    place: u32,
) []const t.WorkflowOption {
    const columns = rankedColumns(a, read);
    withMoves(a, read, index, columns, running);
    const in: ?u32 = for (columns, 0..) |column, c| {
        if (std.mem.findScalar(u32, column.items, place) != null) break @intCast(c);
    } else null;
    return columnOptions(a, words, read, kinOf(a, read, index), place, in);
}

/// The columns of the board of `read` the issue at `place`, in the column `in` or in none, can be
/// moved to: each with the move a pick of it sends, last in that column, none for `in`, and none
/// for one it lands not in, as `family` keeps it open or done.
fn columnOptions(
    a: Allocator,
    words: M.texts,
    read: t.Issues,
    family: Kin,
    place: u32,
    in: ?u32,
) []t.WorkflowOption {
    const issue = read.issues[place];
    const states: u32 = @intCast(read.workflowStates.len);
    const options = must(a.alloc(t.WorkflowOption, states + 1));
    for (options, 0..) |*option, c| {
        const done = c == states;
        const here = if (in) |x| x == c else false;
        const takes = takesCards(read, c) and
            !(if (done) family.staysOpen(read, place) else family.staysDone(read, place));
        option.* = .{
            .name = if (done) words.done_work else read.workflowStates[c],
            .done = done,
            .selected = here,
            .move = if (here or !takes) null else .{ .issue = issue.id, .column = @intCast(c) },
        };
    }
    return options;
}

/// Who `issue` of `read` is assigned to, as a card names them: "@" and the login of the default
/// mirror's forge where `read` knows it, else the part of the e-mail address before its `@`.
fn assigneesOf(a: Allocator, read: t.Issues, issue: t.Issue) []const []const u8 {
    const names = must(a.alloc([]const u8, issue.assignees.len));
    for (names, issue.assignees) |*name, email| {
        const login = references.loginOf(read.logins, email) orelse
            email[0 .. std.mem.findScalar(u8, email, '@') orelse email.len];
        name.* = texts.assignee(a, login);
    }
    return names;
}

// ---- what is read of them ----

/// The issue `id` of the issues read, if they hold it.
pub fn issueOf(app: *const Window, id: []const u8) ?t.Issue {
    return forms.issueIn(app.issues.get() orelse return null, id);
}

/// The milestone `id` of the issues read, if they hold it.
fn milestoneOf(app: *const Window, id: []const u8) ?t.Milestone {
    return forms.milestoneIn(app.issues.get() orelse return null, id);
}

/// The milestone whose issues alone the list shows: the one the sidebar selected, where the issues
/// read hold it.
pub fn shownMilestone(app: *const Window) ?t.Milestone {
    return milestoneOf(app, app.issues_area.milestone.get() orelse return null);
}

/// The label the list is filtered by, by its place in the labels read, where they have it.
fn shownLabel(app: *const Window) ?u32 {
    const name = app.issues_area.label.get() orelse return null;
    const read = app.issues.get() orelse return null;
    for (read.labels, 0..) |label, place| if (eql(label, name)) return @intCast(place);
    return null;
}

/// The e-mail address of the person the list is filtered by, where one of the issues read is
/// theirs, whatever the case of its letters.
fn shownAuthor(app: *const Window) ?[]const u8 {
    const email = app.issues_area.author.get() orelse return null;
    const read = app.issues.get() orelse return null;
    for (read.issues) |issue| if (std.ascii.eqlIgnoreCase(issue.author.email, email)) return email;
    return null;
}

/// How many of the issues read are open: the count beside the row Issues.
pub fn openIssues(app: *const Window) usize {
    const read = app.issues.get() orelse return 0;
    var count: usize = 0;
    for (read.issues) |issue| count += @intFromBool(issue.state == .open);
    return count;
}

/// Whether the list shows `issue`, of the issues read, as `Filter.shows` says.
pub fn showsIssue(app: *const Window, issue: t.Issue) bool {
    return Filter.of(app).shows(issue);
}

/// What of the issues read the list shows: the area's filter, of what the issues read hold.
const Filter = struct {
    state: t.IssueState,
    /// The id of the milestone shown.
    milestone: ?[]const u8,
    label: ?u32,
    /// The e-mail address of the person the list is filtered by, whatever the case of its letters.
    author: ?[]const u8,
    search: ?[]const u8,

    fn of(app: *const Window) Filter {
        const area = &app.issues_area;
        return .{
            .state = area.state,
            .milestone = if (shownMilestone(app)) |milestone| milestone.id else null,
            .label = shownLabel(app),
            .author = shownAuthor(app),
            .search = area.search.get(),
        };
    }

    /// Whether it shows `issue`: it is in the state the list shows and in the milestone shown, has
    /// the label the list is filtered by, was written by the person it is filtered by, and holds
    /// the search text.
    fn shows(filter: Filter, issue: t.Issue) bool {
        if (issue.state != filter.state) return false;
        if (filter.milestone) |id| if (!core.optionalEql(issue.milestone, id)) return false;
        if (filter.label) |label| if (std.mem.findScalar(u32, issue.labels, label) == null) return false;
        if (filter.author) |email| if (!std.ascii.eqlIgnoreCase(issue.author.email, email)) return false;
        if (filter.search) |text| if (!matches(issue, text)) return false;
        return true;
    }
};

/// Whether `issue` holds the search text `text`: its title holds it, whatever the case of its
/// letters, or its id starts with it, with a `#` before it or not.
fn matches(issue: t.Issue, text: []const u8) bool {
    return std.ascii.findIgnoreCase(issue.title, text) != null or idStarts(issue, text);
}

/// Whether an open issue of `read` blocks `issue`.
fn blocked(read: t.Issues, index: *const Index, issue: t.Issue) bool {
    for (issue.blockedBy) |id| if (index.get(id)) |place| if (read.issues[place].state == .open) return true;
    return false;
}

/// The places of the issues read by their ids.
const Index = std.StringHashMapUnmanaged(u32);

fn indexOf(a: Allocator, read: t.Issues) Index {
    var index: Index = .empty;
    must(index.ensureTotalCapacity(a, @intCast(read.issues.len)));
    for (read.issues, 0..) |issue, place| index.putAssumeCapacity(issue.id, @intCast(place));
    return index;
}

// ---- the graph ----

/// The graph is laid out again where what it is made of changed since it was last
/// (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md): after each step of a call and
/// each status from outside, while the issues are laid out as the graph and were read; else none
/// is kept.
pub fn keepGraph(app: *Window) void {
    const area = &app.issues_area;
    if (area.layout != .graph or app.issues.get() == null) return area.graph.clear();
    const key = graphKey(app);
    if (area.graph.get()) |kept| if (kept.key == key) return;
    var scratch: std.heap.ArenaAllocator = .init(app.gpa);
    defer scratch.deinit();
    area.graph.set(app.gpa, .{ .key = key, .graph = layOutGraph(scratch.allocator(), app) });
}

/// What the graph is made of, as a number: the issues read, as they were read, the commits
/// loaded, which their texts name, and the commits read whose messages name them; the filter and
/// the list's order, which pick the issues and order them; and whether the commits and the people
/// show.
fn graphKey(app: *const Window) u64 {
    const area = &app.issues_area;
    var h: std.hash.Wyhash = .init(0);
    uim.typed.hash(&h, .{
        app.issues.changes,
        app.history.commits.key,
        area.naming.changes,
        Filter.of(app),
        area.order,
        app.shared.utc_offset,
        area.show_commits,
        area.show_people,
    });
    return h.final();
}

/// The graph of the issues the list shows, in its order, allocated in `a`.
fn layOutGraph(a: Allocator, app: *const Window) t.IssueGraph {
    const read = app.issues.get() orelse t.Issues{};
    const index = indexOf(a, read);
    const listed = listedOf(a, app, read, &index);
    const shown = must(a.alloc(t.Issue, listed.len));
    for (shown, listed) |*issue, at| issue.* = read.issues[at.place];
    const area = &app.issues_area;
    return issue_graph.layOut(a, shown, graphKnown(a, app), namingOf(a, app), .{
        .commits = area.show_commits,
        .people = area.show_people,
    });
}

/// What the texts of the graph's issues are found against: as the detail's (`referencesKnown`), but
/// of the commits the commits loaded, which start with the status's, and those read whose messages
/// name the issues, so that an issue selected, whose related commits are read, moves no card; and
/// no file, which the graph shows not.
fn graphKnown(a: Allocator, app: *const Window) references.Known {
    const read = app.issues.get();
    return .{
        .issues = if (read) |all| all.issues else &.{},
        .logins = if (read) |all| all.logins else &.{},
        .commits = must(a.dupe([]const t.CommitInfo, &.{ app.loadedCommits(), namingCommits(app) })),
    };
}

/// The commits read whose messages may name the issues the graph shows; none where none were.
fn namingCommits(app: *const Window) []const t.CommitInfo {
    return if (app.issues_area.naming.get()) |naming| naming.read.commits else &.{};
}

/// Of the commits read whose messages may name the issues, each that names one as the links of a
/// message resolve them, with the issues it names, newest first; allocated in `a`.
fn namingOf(a: Allocator, app: *const Window) []const issue_graph.Naming {
    const context = links.linkContext(a, app);
    var out: std.ArrayList(issue_graph.Naming) = .empty;
    for (namingCommits(app)) |commit| {
        var ids: std.ArrayList([]const u8) = .empty;
        for ([_][]const u8{ commit.summary, commit.description orelse "" }) |text| {
            for (links.parts(a, text, context)) |part| if (part.link) |link| switch (link) {
                .issue => |issue| forms.appendOnce([]const u8, a, &ids, issue.id),
                .web => {},
            };
        }
        if (ids.items.len != 0) must(out.append(a, .{ .sha = commit.sha, .issues = ids.items }));
    }
    return out.items;
}

// ---- the commits that name the issues of the graph ----

/// The request of `Op.ReadNamingCommits`, the task `ReadNamingCommits`: what finds the commits of
/// HEAD's whole history whose messages may name the issues the graph shows, while it shows their
/// commits (`namingRequest`); none where it doesn't, or HEAD has no commit.
pub fn namingRequestOf(a: Allocator, app: *const Window) Rt.Prepared(.@"Op.ReadNamingCommits") {
    const request = namingRequest(a, app) orelse
        return invalid(.@"Op.ReadNamingCommits", "the graph shows no commit of an issue");
    return .{ .request = request };
}

/// What finds the commits of HEAD's whole history whose messages may name an issue the graph
/// shows: the prefixes and the numbers of the issues the filter shows, each once, as the detail
/// searches for one (`links.searchedBy`); null while the graph doesn't show the commits, shows no
/// issue, or HEAD has no commit. Allocated in `a`.
fn namingRequest(a: Allocator, app: *const Window) ?t.NamingCommitsRequest {
    const area = &app.issues_area;
    if (area.layout != .graph or !area.show_commits) return null;
    const read = app.issues.get() orelse return null;
    const head = app.headSha() orelse return null;
    const filter: Filter = .of(app);
    var prefixes: std.ArrayList([]const u8) = .empty;
    var numbers: std.ArrayList(u64) = .empty;
    for (read.issues) |issue| if (filter.shows(issue)) {
        const searched = links.searchedBy(a, issue);
        forms.appendOnce([]const u8, a, &prefixes, searched.prefix);
        for (searched.numbers) |number| forms.appendOnce(u64, a, &numbers, number);
    };
    if (prefixes.items.len == 0) return null;
    return uim.typed.clone(a, t.NamingCommitsRequest{
        .from = head,
        .prefixes = prefixes.items,
        .numbers = numbers.items,
    });
}

/// Whether the window wants the commits whose messages name the issues the graph shows, which the
/// task `ReadNamingCommits` reads: the graph shows their commits, and those read are of another
/// HEAD, or were read for fewer issues than it shows. A filter that shows fewer issues than those
/// read for reads none.
pub fn namingWanted(app: *const Window) bool {
    const area = &app.issues_area;
    if (area.layout != .graph or !area.show_commits or app.issues.get() == null) return false;
    var scratch: std.heap.ArenaAllocator = .init(app.gpa);
    defer scratch.deinit();
    const now = namingRequest(scratch.allocator(), app) orelse return false;
    const kept = area.naming.get() orelse return true;
    return !covers(kept.request, now);
}

/// Whether what `before` found holds what `now` would: the same history, and each prefix and number
/// of `now` among `before`'s.
fn covers(before: t.NamingCommitsRequest, now: t.NamingCommitsRequest) bool {
    if (!eql(before.from, now.from)) return false;
    for (now.prefixes) |prefix| if (!forms.contains(before.prefixes, prefix)) return false;
    for (now.numbers) |number| if (std.mem.findScalar(u64, before.numbers, number) == null) return false;
    return true;
}

/// The commits whose messages may name the issues the graph shows were read for `request`: the
/// graph shows those that name its issues.
pub fn takeNamingCommits(app: *Window, request: t.NamingCommitsRequest, read: t.NamingCommits) void {
    app.issues_area.naming.set(app.gpa, .{ .request = request, .read = read });
}

/// The graph the area shows: the one kept where it is of what the area shows now, else laid out
/// in `a`; null while the issues are not laid out as the graph, or were not read.
fn shownGraph(a: Allocator, app: *const Window) ?t.IssueGraph {
    const area = &app.issues_area;
    if (area.layout != .graph or app.issues.get() == null) return null;
    if (area.graph.get()) |kept| if (kept.key == graphKey(app)) return kept.graph;
    return layOutGraph(a, app);
}

/// Whether the graph the area shows has a card of `kind` for `id`, in `a`.
pub fn graphShows(a: Allocator, app: *const Window, kind: t.IssueGraphNodeKind, id: []const u8) bool {
    const graph = shownGraph(a, app) orelse return false;
    for (graph.nodes) |node| if (node.kind == kind and eql(node.id, id)) return true;
    return false;
}

// ---- the view models ----

/// The open milestones of the issues read as the sidebar's group Milestones lists them, in their
/// order, each after those it waits for, the one whose issues the area shows selected where
/// `shown`, the area being the main view shown.
pub fn milestoneItems(a: Allocator, app: *const Window, shown: bool) []const t.MilestoneItem {
    const read = app.issues.get() orelse return &.{};
    const selected: ?[]const u8 = if (!shown) null else if (shownMilestone(app)) |m| m.id else null;
    var items: std.ArrayList(t.MilestoneItem) = .empty;
    for (read.milestones) |milestone| {
        if (milestone.status != .open) continue;
        const waits = waitsFor(a, app, read.milestones, milestone);
        must(items.append(a, .{
            .id = milestone.id,
            .name = milestone.name,
            .done = milestone.done,
            .total = milestone.total,
            .progress = texts.progress(a, milestone.done, milestone.total),
            .waitsFor = waits,
            .help = if (waits) |line| must(std.mem.concat(a, u8, &.{ milestone.name, "\n", line })) else milestone.name,
            .waitOptions = waitOptions(a, read.milestones, milestone),
            .selected = core.optionalEql(selected, milestone.id),
        }));
    }
    return items.items;
}

/// What `milestone` of `milestones` waits for, in words, where it is blocked: the open ones of
/// those it waits for, by their names; null where none blocks it.
fn waitsFor(a: Allocator, app: *const Window, milestones: []const t.Milestone, milestone: t.Milestone) ?[]const u8 {
    if (!milestone.blocked) return null;
    var names: std.ArrayList([]const u8) = .empty;
    for (milestone.blockedBy) |id| for (milestones) |other| {
        if (eql(other.id, id) and other.status == .open) must(names.append(a, other.name));
    };
    if (names.items.len == 0) return null;
    return texts.waitsFor(a, app.shared.language, names.items);
}

/// The view model of the area, framed by `chrome`.
pub fn model(a: Allocator, app: *const Window, chrome: t.Chrome, running: []const core.Running) t.IssuesModel {
    const area = &app.issues_area;
    const label = shownLabel(app);
    var out: t.IssuesModel = .{
        .chrome = chrome,
        .title = if (shownMilestone(app)) |milestone| milestone.name else app.words().issues,
        .search = area.search.get() orelse "",
        .state = area.state,
        .layout = area.layout,
        .detailHidden = area.detail_hidden,
        .detailToggle = if (area.detail_hidden) app.words().show_issue_details else app.words().hide_issue_details,
        .showCommits = area.show_commits,
        .showPeople = area.show_people,
        .order = area.shownOrder(),
        .rowsLabel = "",
        .completionHelp = Window.completionHelp(a, app.shared.language, .IssueForm),
    };
    const order = area.shownOrder();
    out.sortBy = criterionItems(a, order.first.criterion, null);
    out.thenBy = criterionItems(a, if (order.then) |then| then.criterion else null, order.first.criterion);
    if (area.layout == .board) out.reorderRefused = reorderRefusal(app.words(), order);
    const read = app.issues.get() orelse {
        if (core.runs(running, .@"Op.ShowIssues") or core.runs(running, .@"Op.ReadIssues") or
            core.runs(running, .@"Op.ReadArrivedIssues")) out.rowsLabel = plain(app.shared.language, .loading);
        return out;
    };
    out.labels = labelItems(a, read.labels, if (label) |*shown| shown[0..1] else &.{});
    const author = shownAuthor(app);
    const people = authorsOf(a, read);
    const authors = must(a.alloc(t.IssueAuthorItem, people.len));
    for (authors, people) |*item, person| item.* = .{
        .name = person.name,
        .email = person.email,
        .selected = if (author) |email| std.ascii.eqlIgnoreCase(email, person.email) else false,
    };
    out.authors = authors;
    const index = indexOf(a, read);
    const sub_issues: SubIssues = .of(a, read, &index);
    const rows = issueRows(a, app, read, &index, sub_issues);
    out.rows = rows;
    if (area.layout == .board) out.columns = boardColumns(a, app, read, &index, sub_issues, running);
    if (area.layout == .graph) out.graph = graphModel(a, app, read, &index, sub_issues);
    const in = app.shared.language;
    out.rowsLabel = texts.issueCount(a, in, area.state, rows.len);
    if (rows.len == 0 and read.issues.len != 0) {
        out.empty = texts.noneShown(in, area.state, area.search.get() != null or label != null or author != null);
    }
    if (read.notPushed != 0 and app.st().remote) out.notPushed = texts.notPushed(a, in, read.notPushed);
    if (read.unmerged != 0) out.unmerged = texts.unmerged(a, in, read.unmerged);
    const selected = if (area.selected.get()) |id| index.get(id) else null;
    if (selected) |place| {
        out.issue = details(a, app, read, &index, running, place);
        out.completion = Window.completion(a, app, .IssueForm);
    } else out.placeholder = if (read.issues.len == 0) app.words().no_issues_yet else app.words().no_issue_selected;
    out.offersNewIssue = read.issues.len == 0;
    return out;
}

/// Of each issue of `read`, by its place, how many sub-issues it has, and how many of them are
/// done, whether the filter shows them or not.
const SubIssues = struct {
    done: []const u32,
    total: []const u32,

    fn of(a: Allocator, read: t.Issues, index: *const Index) SubIssues {
        const done = must(a.alloc(u32, read.issues.len));
        const total = must(a.alloc(u32, read.issues.len));
        @memset(done, 0);
        @memset(total, 0);
        for (read.issues) |issue| if (issue.parent) |id| if (index.get(id)) |p| {
            total[p] += 1;
            done[p] += @intFromBool(issue.state == .closed);
        };
        return .{ .done = done, .total = total };
    }

    /// Of the issue at `place`, in words: "1/3"; null where it has none.
    fn progress(sub_issues: SubIssues, a: Allocator, place: u32) ?[]const u8 {
        const total = sub_issues.total[place];
        return if (total != 0) texts.progress(a, sub_issues.done[place], total) else null;
    }
};

/// The graph of the issues the list shows, with the card of each of its nodes, of `read`.
fn graphModel(
    a: Allocator,
    app: *const Window,
    read: t.Issues,
    index: *const Index,
    sub_issues: SubIssues,
) ?t.IssueGraphModel {
    const graph = shownGraph(a, app) orelse return null;
    const words = app.words();
    const selected = app.issues_area.selected.get();
    const cards = must(a.alloc(t.IssueGraphCard, graph.nodes.len));
    for (cards, graph.nodes) |*card, node| card.* = switch (node.kind) {
        .issue => issue: {
            // The layout places the issues read alone.
            const place = index.get(node.id).?;
            const issue = read.issues[place];
            break :issue .{
                .kind = .issue,
                .id = node.id,
                .shortId = issue.shortId,
                .title = issue.title,
                .state = issue.state,
                .workflow = if (issue.workflow) |state| read.workflowStates[state] else null,
                .progress = sub_issues.progress(a, place),
                .blocked = blocked(read, index, issue),
                .selected = core.optionalEql(selected, node.id),
            };
        },
        .commit => .{
            .kind = .commit,
            .id = node.id,
            .shortId = texts.shortSha(node.id),
            .title = commitSummary(app, node.id) orelse "",
        },
        .person => person: {
            const name = personName(read, node.id);
            break :person .{
                .kind = .person,
                .id = node.id,
                .shortId = if (references.loginOf(read.logins, node.id)) |login|
                    must(a.print("@{s}", .{login}))
                else
                    "",
                .title = name orelse node.id,
                .initials = if (name) |known| texts.initials(a, known) else null,
            };
        },
    };
    var legend: std.ArrayList(t.IssueGraphLegendItem) = .empty;
    must(legend.append(a, .{ .kind = .blocks, .text = words.graph_blocks }));
    must(legend.append(a, .{ .kind = .names, .text = words.graph_names }));
    if (app.issues_area.show_commits) must(legend.append(a, .{ .kind = .commit, .text = words.graph_commit }));
    if (app.issues_area.show_people) must(legend.append(a, .{ .kind = .person, .text = words.graph_person }));
    const spoken = must(a.alloc([]const u8, graph.edges.len));
    for (spoken, graph.edges) |*said, edge|
        said.* = texts.graphLine(a, app.shared.language, edge.kind, cards[edge.from], cards[edge.to]);
    return .{
        .layout = graph,
        .cards = cards,
        .notRelated = words.not_related,
        .legend = legend.items,
        .spoken = spoken,
    };
}

/// The summary of the commit `sha`, of the commits loaded and those read whose messages may name
/// the issues, which the graph's texts are found against (`graphKnown`); null where they hold it
/// not.
fn commitSummary(app: *const Window, sha: []const u8) ?[]const u8 {
    if (app.history.commits.of(sha)) |commit| return commit.summary;
    for (namingCommits(app)) |commit| if (eql(commit.sha, sha)) return commit.summary;
    return null;
}

/// The name of the person of the address `email`, whatever the case of its letters, as the newest
/// of the issues and the comments of `read` they wrote gives it; null where they wrote none.
fn personName(read: t.Issues, email: []const u8) ?[]const u8 {
    var newest: ?t.Author = null;
    for (read.issues) |issue| {
        consider(&newest, issue.author, email);
        for (issue.comments) |comment| consider(&newest, comment.author, email);
    }
    return if (newest) |author| author.name else null;
}

/// `author` in `newest` where they are the person of `email`, whatever the case of its letters, and
/// wrote after it.
fn consider(newest: *?t.Author, author: t.Author, email: []const u8) void {
    if (!std.ascii.eqlIgnoreCase(author.email, email)) return;
    if (newest.*) |before| if (before.time >= author.time) return;
    newest.* = author;
}

/// The items of the criteria of an order, each but `without`, in their order, `selected`
/// the one selected.
fn criterionItems(
    a: Allocator,
    selected: ?t.IssueCriterion,
    without: ?t.IssueCriterion,
) []const t.IssueCriterionItem {
    var items: std.ArrayList(t.IssueCriterionItem) = .empty;
    for (std.enums.values(t.IssueCriterion)) |criterion| {
        if (criterion == without) continue;
        must(items.append(a, .{ .criterion = criterion, .selected = criterion == selected }));
    }
    return items.items;
}

/// The rows of the issues the list shows, of `read`, in the area's order, as `rowsOf` places them.
fn issueRows(
    a: Allocator,
    app: *const Window,
    read: t.Issues,
    index: *const Index,
    sub_issues: SubIssues,
) []const t.IssueRow {
    const places = listedOf(a, app, read, index);
    const rows = must(a.alloc(t.IssueRow, places.len));
    const selected = app.issues_area.selected.get();
    for (rows, places) |*row, at| {
        const issue = read.issues[at.place];
        row.* = .{
            .id = issue.id,
            .shortId = issue.shortId,
            .forgeIds = texts.forgeIds(a, app.shared.language, issue.forgeIds),
            .title = issue.title,
            .state = issue.state,
            .labels = issue.labels,
            .parent = at.parent,
            .depth = at.depth,
            .folder = at.folder,
            .progress = sub_issues.progress(a, at.place),
            .blocked = blocked(read, index, issue),
            .selected = core.optionalEql(selected, issue.id),
        };
    }
    return rows;
}

/// The issues of `read` the list shows, in the list's order, as `rowsOf` places them.
fn listedOf(a: Allocator, app: *const Window, read: t.Issues, index: *const Index) []const Listed {
    const shown = must(a.alloc(bool, read.issues.len));
    const filter: Filter = .of(app);
    for (shown, read.issues) |*s, issue| s.* = filter.shows(issue);
    const sorting: Sorting = .{ .order = app.issues_area.order, .utc_offset = app.shared.utc_offset };
    return rowsOf(a, read, index, shown, sorting);
}

/// An issue the list shows, where its row is.
const Listed = struct {
    /// Its place in the issues read.
    place: u32,
    /// The row of its parent; null for one at the top.
    parent: ?u32,
    depth: u32,
    /// Whether rows of its sub-issues follow it.
    folder: bool,
};

/// Where the list puts the issues of `read` it shows, by their places: each issue at the top in
/// `sorting`'s order, and after it its sub-issues the list shows, a level deeper, in that order
/// too. An issue whose parent the list doesn't show is at the top.
fn rowsOf(a: Allocator, read: t.Issues, index: *const Index, shown: []const bool, sorting: Sorting) []const Listed {
    const count = read.issues.len;
    // Of each issue, the sub-issues the list shows, which follow its row.
    const under = must(a.alloc(std.ArrayList(u32), count));
    @memset(under, .empty);
    var top: std.ArrayList(u32) = .empty;
    for (read.issues, 0..) |issue, i| {
        const parent = if (issue.parent) |id| index.get(id) else null;
        if (!shown[i]) continue;
        const listed_under = if (parent) |p| (if (shown[p]) p else null) else null;
        if (listed_under) |p| must(under[p].append(a, @intCast(i))) else must(top.append(a, @intCast(i)));
    }
    sorting.sort(read, top.items);
    for (under) |sub_issues| sorting.sort(read, sub_issues.items);
    // Depth first, each issue once, which a parent that is no ancestor of itself keeps so.
    const Visit = struct { place: u32, parent: ?u32, depth: u32 };
    var stack: std.ArrayList(Visit) = .empty;
    var it = std.mem.reverseIterator(top.items);
    while (it.next()) |place| must(stack.append(a, .{ .place = place, .parent = null, .depth = 0 }));
    const seen = must(a.alloc(bool, count));
    @memset(seen, false);
    var out: std.ArrayList(Listed) = .empty;
    while (stack.pop()) |visit| {
        if (seen[visit.place]) continue;
        seen[visit.place] = true;
        const row: u32 = @intCast(out.items.len);
        must(out.append(a, .{
            .place = visit.place,
            .parent = visit.parent,
            .depth = visit.depth,
            .folder = under[visit.place].items.len != 0,
        }));
        var sub = std.mem.reverseIterator(under[visit.place].items);
        while (sub.next()) |place| must(stack.append(a, .{ .place = place, .parent = row, .depth = visit.depth + 1 }));
    }
    return out.items;
}

/// An order of the issues read, where the window is: `utc_offset` seconds east of UTC, where a
/// day starts.
const Sorting = struct {
    order: t.IssueOrder,
    utc_offset: i32,

    /// Sorts `places`, of issues of `read`, in the order.
    fn sort(sorting: Sorting, read: t.Issues, places: []u32) void {
        std.mem.sort(u32, places, Of{ .sorting = sorting, .read = read }, Of.lessThan);
    }

    const Of = struct {
        sorting: Sorting,
        read: t.Issues,

        fn lessThan(of: Of, x: u32, y: u32) bool {
            return of.sorting.compare(of.read.issues[x], of.read.issues[y]) == .lt;
        }
    };

    /// `.lt` where `one` comes first: by the first criterion, then by the second, then by the ids.
    fn compare(sorting: Sorting, one: t.Issue, other: t.Issue) std.math.Order {
        const order = sorting.order;
        const by_day = order.then != null;
        if (sorting.by(order.first, one, other, by_day).differ()) |first| return first;
        if (order.then) |then| if (sorting.by(then, one, other, false).differ()) |second| return second;
        return std.mem.order(u8, one.id, other.id);
    }

    /// `.lt` where `one` comes first by `criterion`, in its direction, the times by the day where
    /// `by_day`.
    fn by(sorting: Sorting, criterion: t.IssueSorting, one: t.Issue, other: t.Issue, by_day: bool) std.math.Order {
        const natural: std.math.Order = switch (criterion.criterion) {
            .created => sorting.newer(one.author.time, other.author.time, by_day),
            .updated => sorting.newer(updatedOf(one), updatedOf(other), by_day),
            .priority => std.math.order(levelOf(other), levelOf(one)),
            .state => std.math.order(@intFromBool(one.state == .closed), @intFromBool(other.state == .closed))
                .differ() orelse std.math.order(one.workflow orelse 0, other.workflow orelse 0),
            .rank => rankOrder(one, other),
        };
        return if (criterion.reversed) natural.invert() else natural;
    }

    /// `.lt` where the time `one` is after `other`, or its day where `by_day`.
    fn newer(sorting: Sorting, one: i64, other: i64, by_day: bool) std.math.Order {
        if (!by_day) return std.math.order(other, one);
        return std.math.order(sorting.dayOf(other), sorting.dayOf(one));
    }

    /// The day of the time `at` where the window is, counted from 1970-01-01.
    fn dayOf(sorting: Sorting, at: i64) i64 {
        return @divFloor(at +| sorting.utc_offset, std.time.s_per_day);
    }

    fn updatedOf(issue: t.Issue) i64 {
        return issue.updated orelse issue.author.time;
    }

    /// Its priority's level, from 1 for low; 0 for none.
    fn levelOf(issue: t.Issue) u8 {
        return if (issue.priority) |priority| @as(u8, @backingInt(priority)) + 1 else 0;
    }
};

/// The detail of the issue of `read` at `place`, the issue selected.
fn details(
    a: Allocator,
    app: *const Window,
    read: t.Issues,
    index: *const Index,
    running: []const core.Running,
    place: u32,
) t.IssueDetails {
    const issue = read.issues[place];
    const milestones = openMilestones(a, read.milestones, issue.milestone);
    var parents: std.ArrayList(Candidate) = .empty;
    var blockers: std.ArrayList(Candidate) = .empty;
    for (read.issues) |other| {
        if (forms.parentError(app.shared.language, read, issue.id, other.id) == null) must(parents.append(a, .{
            .issue = other,
            .picked = core.optionalEql(issue.parent, other.id),
        }));
        const blocks_it = forms.contains(issue.blockedBy, other.id);
        if (blocks_it or forms.blockerError(a, app.shared.language, read, issue.id, other.id) == null)
            must(blockers.append(a, .{ .issue = other, .picked = blocks_it }));
    }
    const searched = app.formValues(.IssueForm);
    var blocks: std.ArrayList(t.IssueLink) = .empty;
    for (read.issues) |other| if (forms.contains(other.blockedBy, issue.id)) must(blocks.append(a, linkOf(other)));
    var blocked_by: std.ArrayList(t.IssueLink) = .empty;
    for (issue.blockedBy) |id| if (index.get(id)) |at| must(blocked_by.append(a, linkOf(read.issues[at])));
    const known = referencesKnown(a, app);
    const comments = must(a.alloc(t.IssueCommentItem, issue.comments.len));
    for (comments, issue.comments) |*item, comment| item.* = .{
        .author = comment.author.name,
        .date = texts.when(a, app.shared.clock(), comment.author),
        .text = comment.text,
        .document = references.named(a, must(markdown.read(a, comment.text)), known),
    };
    const milestone: ?[]const u8 = if (issue.milestone) |id|
        if (forms.milestoneIn(read, id)) |m| m.name else null
    else
        null;
    const workflow_states = workflowOptions(a, app.words(), read, index, running, place);
    const column = for (workflow_states) |option| {
        if (option.selected) break option.name;
    } else if (issue.workflow) |state| read.workflowStates[state] else app.words().done_work;
    const label_options = labelItems(a, read.labels, issue.labels);
    return .{
        .id = issue.id,
        .shortId = issue.shortId,
        .forgeIds = texts.forgeIds(a, app.shared.language, issue.forgeIds),
        .title = issue.title,
        .state = issue.state,
        .stateButton = switch (issue.state) {
            .open => .{ .action = .close, .title = app.words().close_issue },
            .closed => .{ .action = .reopen, .title = app.words().reopen_issue },
        },
        .workflow = if (issue.workflow) |state| read.workflowStates[state] else null,
        .workflowStates = workflow_states,
        .column = column,
        .author = issue.author.name,
        .date = texts.when(a, app.shared.clock(), issue.author),
        .labels = issue.labels,
        .labelOptions = label_options,
        .refs = texts.aboutRefs(a, app.shared.language, issue.refs),
        .milestone = milestone,
        .parent = if (issue.parent) |id| if (index.get(id)) |at| linkOf(read.issues[at]) else null else null,
        .blockedBy = blocked_by.items,
        .blocks = blocks.items,
        .description = issue.description,
        .document = references.named(a, must(markdown.read(a, issue.description)), known),
        .comments = comments,
        .commits = relatedCommits(a, app, issue),
        .editingTitle = app.issues_area.editing.contains(.title),
        .editingDescription = app.issues_area.editing.contains(.description),
        .descriptionChanged = if (app.issues_area.description_changed)
            plain(app.shared.language, .description_changed)
        else
            null,
        .milestones = milestones,
        .refPicker = refPicker(
            a,
            app.shared.language,
            read.refs,
            aboutNames(a, issue.refs),
            searched.refsSearch,
        ),
        .parentPicker = picker(a, app.shared.language, parents.items, searched.parentSearch, .one),
        .blockerPicker = picker(a, app.shared.language, blockers.items, searched.blockedBySearch, .several),
    };
}

fn linkOf(issue: t.Issue) t.IssueLink {
    return .{ .id = issue.id, .shortId = issue.shortId, .title = issue.title, .state = issue.state };
}

const testing = std.testing;

/// The order of the list a window starts with: the newest made first, as they are read.
const list_order: t.IssueOrder = .{};

/// An issue of the tests, open in the first workflow state, made at `time`.
fn testIssue(id: []const u8, time: i64) t.Issue {
    const ada: t.Author = .{ .name = "Ada", .email = "ada@example.com", .time = time };
    return .{ .id = id, .shortId = id, .title = id, .state = .open, .workflow = 0, .author = ada };
}

/// The ids of `issues` in the order of `order`, `utc_offset` seconds east of UTC.
fn sortedIds(a: Allocator, issues: []const t.Issue, order: t.IssueOrder, utc_offset: i32) ![]const []const u8 {
    const places = try a.alloc(u32, issues.len);
    for (places, 0..) |*place, i| place.* = @intCast(i);
    const sorting: Sorting = .{ .order = order, .utc_offset = utc_offset };
    sorting.sort(.{ .issues = issues }, places);
    const ids = try a.alloc([]const u8, issues.len);
    for (ids, places) |*id, place| id.* = issues[place].id;
    return ids;
}

fn expectIds(expected: []const []const u8, actual: []const []const u8) !void {
    try testing.expectEqual(expected.len, actual.len);
    for (expected, actual) |one, other| try testing.expectEqualStrings(one, other);
}

test "the list is in the order read: the newest made first, by id where two were made in the same second" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const issues = [_]t.Issue{ testIssue("a", 10), testIssue("b", 30), testIssue("d", 20), testIssue("c", 20) };
    try expectIds(&.{ "b", "c", "d", "a" }, try sortedIds(a, &issues, list_order, 0));
    // Reversed, the oldest first; two made in the same second stay in the order of their ids.
    const oldest: t.IssueOrder = .{ .first = .{ .criterion = .created, .reversed = true } };
    try expectIds(&.{ "a", "c", "d", "b" }, try sortedIds(a, &issues, oldest, 0));
}

test "each criterion sorts in its natural order, and reversed in the other" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var issues = [_]t.Issue{ testIssue("a", 10), testIssue("b", 30), testIssue("c", 20), testIssue("d", 15) };
    const Case = struct { criterion: t.IssueCriterion, natural: [4][]const u8 };
    // An issue changed since it was written at its last change, the others when they were written.
    issues[0].updated = 50;
    issues[2].updated = 40;
    // The highest priority first, none last.
    issues[0].priority = .critical;
    issues[2].priority = .low;
    issues[3].priority = .high;
    // Open work by its workflow state, done work last.
    issues[0].workflow = 2;
    issues[1].state = .closed;
    issues[1].workflow = null;
    issues[3].workflow = 1;
    // The person's order: those with a key by it, then the others, the oldest first.
    issues[0].rank = "b";
    issues[2].rank = "a";
    const cases = [_]Case{
        .{ .criterion = .updated, .natural = .{ "a", "c", "b", "d" } },
        .{ .criterion = .priority, .natural = .{ "a", "d", "c", "b" } },
        .{ .criterion = .state, .natural = .{ "c", "d", "a", "b" } },
        .{ .criterion = .rank, .natural = .{ "c", "a", "d", "b" } },
    };
    for (cases) |case| {
        try expectIds(&case.natural, try sortedIds(a, &issues, .{ .first = .{ .criterion = case.criterion } }, 0));
        var reversed = case.natural;
        std.mem.reverse([]const u8, &reversed);
        const back: t.IssueOrder = .{ .first = .{ .criterion = case.criterion, .reversed = true } };
        try expectIds(&reversed, try sortedIds(a, &issues, back, 0));
    }
}

test "a second criterion orders the issues equal by the first, the times by the day where the window is" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const day = std.time.s_per_day;
    var issues = [_]t.Issue{
        testIssue("a", 2 * day + 100),
        testIssue("b", 2 * day + 5000),
        testIssue("c", 2 * day + 50),
        testIssue("d", 3 * day + 1000),
    };
    issues[0].priority = .low;
    issues[2].priority = .critical;
    const by_priority: t.IssueOrder = .{ .first = .{ .criterion = .created }, .then = .{ .criterion = .priority } };
    // The newest day first, and its issues the highest priority first.
    try expectIds(&.{ "d", "c", "a", "b" }, try sortedIds(a, &issues, by_priority, 0));
    // Without one, by the second.
    try expectIds(&.{ "d", "b", "a", "c" }, try sortedIds(a, &issues, list_order, 0));
    // Each in its own direction.
    const lowest: t.IssueOrder = .{
        .first = .{ .criterion = .created },
        .then = .{ .criterion = .priority, .reversed = true },
    };
    try expectIds(&.{ "d", "b", "a", "c" }, try sortedIds(a, &issues, lowest, 0));
    // Where the window is 200 seconds behind UTC, `a` and `c` were made the day before.
    try expectIds(&.{ "d", "b", "c", "a" }, try sortedIds(a, &issues, by_priority, -200));
}

test "two issues equal by both criteria are in the order of their ids, whatever the directions" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const issues = [_]t.Issue{ testIssue("b", 10), testIssue("a", 10) };
    for ([_]bool{ false, true }) |first| for ([_]bool{ false, true }) |then| {
        const order: t.IssueOrder = .{
            .first = .{ .criterion = .priority, .reversed = first },
            .then = .{ .criterion = .updated, .reversed = then },
        };
        try expectIds(&.{ "a", "b" }, try sortedIds(a, &issues, order, 0));
    };
}

test "sub-issues follow their parent sorted among themselves, and are at the top where it is not shown" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var issues = [_]t.Issue{
        testIssue("p1", 10),
        testIssue("s1", 30),
        testIssue("s2", 20),
        testIssue("p2", 40),
        testIssue("s3", 50),
    };
    for ([_]usize{ 1, 2, 4 }) |sub| issues[sub].parent = "p1";
    issues[2].priority = .high;
    const read: t.Issues = .{ .issues = &issues };
    const index = indexOf(a, read);
    // The list shows each but `s3`.
    var shown = [_]bool{ true, true, true, true, false };
    const newest: Sorting = .{ .order = list_order, .utc_offset = 0 };
    const rows = rowsOf(a, read, &index, &shown, newest);
    const expected: []const Listed = &.{
        .{ .place = 3, .parent = null, .depth = 0, .folder = false },
        .{ .place = 0, .parent = null, .depth = 0, .folder = true },
        .{ .place = 1, .parent = 1, .depth = 1, .folder = false },
        .{ .place = 2, .parent = 1, .depth = 1, .folder = false },
    };
    try testing.expectEqualDeep(expected, rows);
    // By priority, `p1` and `p2` by their ids, and `s2` before `s1`.
    const highest: Sorting = .{ .order = .{ .first = .{ .criterion = .priority } }, .utc_offset = 0 };
    const by_priority = rowsOf(a, read, &index, &shown, highest);
    try testing.expectEqualSlices(u32, &.{ 0, 2, 1, 3 }, &.{
        by_priority[0].place,
        by_priority[1].place,
        by_priority[2].place,
        by_priority[3].place,
    });
    // Their parent hidden, the sub-issues are among the others at the top.
    shown[0] = false;
    const alone = rowsOf(a, read, &index, &shown, newest);
    try testing.expectEqualSlices(u32, &.{ 3, 1, 2 }, &.{ alone[0].place, alone[1].place, alone[2].place });
    for (alone) |row| try testing.expectEqual(0, row.depth);
}
