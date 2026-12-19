//! The area Authors of a window: the authors of the commits of every branch read of the working
//! tree open, joined by e-mail address with the people of its issues, the list narrowed by a
//! search, and the author selected with their commits by week (docs/decisions.md). The functions
//! are the window's (`core.Window`), which names each.
//!
//! An author is an e-mail address, whatever the case of its letters: the commits' as git's mailmap
//! gives them, and the issues' as they name them. Their id is their place in the list the area
//! holds (`AuthorsArea.people`), which a read of the authors or of the issues makes again; the
//! author selected is kept by their address, and stays selected where the list still holds it.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../app.zig");
const texts = @import("texts.zig");
const words = @import("gitdesk_machine").words;
const Held = @import("held.zig").Held;
const M = core.M;
const t = core.t;
const Rt = core.Rt;
const must = uim.must;
/// The model of the window whose authors they are.
const Window = core.Window;

/// What the area Authors holds: the authors read, the list joined of them and the issues' people,
/// what the search shows of it, and the author selected with their commits by week.
pub const AuthorsArea = struct {
    /// The authors of every branch, as `Git.Authors` read them last; none until the area was
    /// shown.
    read: Held(t.Authors) = .{},
    /// Every author the area lists: those read, the most commits first, then the people of the
    /// issues who wrote no commit, by address. An author's id is their place here. None until the
    /// authors were read.
    people: Held([]const t.AuthorCount) = .{},
    /// The places in `people` of the authors the search shows, in their order, and what they are.
    shown: Held([]const u32) = .{},
    rows_key: u64 = 0,
    /// The text of the search field, without the white space around it; none while it is empty.
    search: Held([]const u8) = .{},
    /// The author selected, by their address; none while none is.
    selected: Held([]const u8) = .{},
    /// The commits by week of the author whose address `weeks_of` is, as a read of them last
    /// brought them.
    weeks: Held(t.AuthorWeeks) = .{},
    weeks_of: Held([]const u8) = .{},
    /// The commit HEAD was at as the authors were read last; none where it had none.
    read_at: Held([]const u8) = .{},

    pub fn clear(area: *AuthorsArea) void {
        area.read.clear();
        area.read_at.clear();
        area.people.clear();
        area.shown.clear();
        area.rows_key = 0;
        area.search.clear();
        area.selected.clear();
        area.weeks.clear();
        area.weeks_of.clear();
    }
};

/// The authors read take the place of those read before, and the list is joined again.
pub fn takeAuthors(app: *Window, read: t.Authors) void {
    app.authors.read.set(app.gpa, read);
    app.authors.read_at.setMaybe(app.gpa, headNow(app));
    joinAuthors(app);
}

/// The commit HEAD is at, as the status says; none where it has none.
fn headNow(app: *const Window) ?[]const u8 {
    const commits = app.st().commits;
    return if (commits.len != 0) commits[0].sha else null;
}

/// Whether the authors are read again after a call's status, as the history is: where they were
/// read, and HEAD moved since.
pub fn authorsMoved(app: *const Window) bool {
    if (app.authors.read.get() == null) return false;
    return !core.optionalEql(app.authors.read_at.get(), headNow(app));
}

/// The list is joined again of the authors read and the issues read, where the authors were read:
/// the author selected stays selected where it still holds them, and the search shows what it
/// finds of it.
pub fn joinAuthors(app: *Window) void {
    const area = &app.authors;
    const read = area.read.get() orelse return;
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const people = joined(arena.allocator(), read, app.issues.get());
    area.people.set(app.gpa, people);
    if (area.selected.get()) |email| if (placeOf(people, email) == null) {
        area.selected.clear();
        area.weeks.clear();
        area.weeks_of.clear();
    };
    narrow(app);
}

/// Every author of `read`, then the people `issues` name who wrote no commit: their authors, the
/// authors of their comments and their assignees, each address once whatever the case of its
/// letters, by the name the newest of their issues gives, else by their address, and in the order
/// of their addresses.
fn joined(a: Allocator, read: t.Authors, issues: ?t.Issues) []const t.AuthorCount {
    var out: std.ArrayList(t.AuthorCount) = .empty;
    must(out.appendSlice(a, read.authors));
    var known: std.StringHashMapUnmanaged(usize) = .empty;
    for (read.authors, 0..) |author, place| must(known.put(a, lower(a, author.email), place));
    const from = out.items.len;
    // The issues are read newest first: the first name of an address is the newest.
    for (if (issues) |held| held.issues else &.{}) |issue| {
        add(a, &out, &known, issue.author.email, issue.author.name);
        for (issue.comments) |comment| add(a, &out, &known, comment.author.email, comment.author.name);
        for (issue.assignees) |email| add(a, &out, &known, email, null);
    }
    std.mem.sort(t.AuthorCount, out.items[from..], {}, byAddress);
    return out.items;
}

/// The person of the address `email` and the name `name`, where it is known, joins `out` where it
/// holds no one of that address, and names one of the issues it holds with no name yet.
fn add(
    a: Allocator,
    out: *std.ArrayList(t.AuthorCount),
    known: *std.StringHashMapUnmanaged(usize),
    email: []const u8,
    name: ?[]const u8,
) void {
    if (email.len == 0) return;
    const entry = must(known.getOrPut(a, lower(a, email)));
    if (entry.found_existing) {
        const person = &out.items[entry.value_ptr.*];
        if (person.commits == 0 and person.name.len == 0) if (name) |named| {
            person.name = named;
        };
        return;
    }
    entry.value_ptr.* = out.items.len;
    must(out.append(a, .{ .name = name orelse "", .email = email, .commits = 0 }));
}

fn lower(a: Allocator, text: []const u8) []const u8 {
    return must(std.ascii.allocLowerString(a, text));
}

fn byAddress(_: void, x: t.AuthorCount, y: t.AuthorCount) bool {
    return std.ascii.lessThanIgnoreCase(x.email, y.email);
}

/// The place of the address `email` among `people`, whatever the case of its letters.
fn placeOf(people: []const t.AuthorCount, email: []const u8) ?u32 {
    for (people, 0..) |person, place| if (std.ascii.eqlIgnoreCase(person.email, email)) return @intCast(place);
    return null;
}

/// What the list shows is made again of the list and the search: the authors whose name or
/// address holds the search text, whatever the case of its letters, in their order.
fn narrow(app: *Window) void {
    const area = &app.authors;
    const people = area.people.get() orelse return;
    const search = area.search.get();
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    var shown: std.ArrayList(u32) = .empty;
    for (people, 0..) |person, place| {
        if (search) |text| if (std.ascii.findIgnoreCase(person.name, text) == null and
            std.ascii.findIgnoreCase(person.email, text) == null) continue;
        must(shown.append(arena.allocator(), @intCast(place)));
    }
    area.shown.set(app.gpa, shown.items);
    var h: std.hash.Wyhash = .init(0);
    uim.typed.hash(&h, shown.items);
    for (shown.items) |place| uim.typed.hash(&h, people[place]);
    area.rows_key = h.final();
}

/// The search text the action `authors.search` sets narrows the list.
pub fn filterAuthors(app: *Window, action: M.CallAction(.@"Op.FilterAuthors")) void {
    const area = &app.authors;
    switch (action) {
        .@"authors.search" => |typed| {
            const text = std.mem.trim(u8, typed.search, " \t\n");
            if (text.len == 0) area.search.clear() else area.search.set(app.gpa, text);
        },
    }
    narrow(app);
}

/// `prepare` of `Op.ShowAuthors`: the authors, and the commits of the author selected by week
/// where they wrote any. A person the text of the issue selected mentions, or the graph of the
/// issues shows (`issue.person.show`), is the author selected, by their address, as the area joins
/// the people of the issues; one neither names is refused.
pub fn showRequest(
    a: Allocator,
    app: *const Window,
    call: Rt.Call(.@"Op.ShowAuthors"),
) Rt.Prepared(.@"Op.ShowAuthors") {
    switch (call.action) {
        .@"issue.person.show" => |chosen| {
            if (!Window.mentions(a, app, chosen.author) and !Window.issueGraphShows(a, app, .person, chosen.author))
                return .{ .fail = .{ .name = .@"Input.Invalid", .cause = "the issue mentions no such person" } };
            return .{ .request = .{ .weeks = mentionedWeeks(a, app, chosen.author) } };
        },
        // The author of the place Back or Forward goes to, where the area lists them.
        .@"window.back", .@"window.forward" => if (trailAuthor(app, Window.trailWay(call.action).?)) |email| {
            const people = app.authors.people.get().?;
            return .{ .request = .{ .weeks = weeksRequest(a, app, people[placeOf(people, email).?]) } };
        },
        else => {},
    }
    return .{ .request = .{ .weeks = selectedWeeks(a, app) } };
}

/// The address of the author selected at the place Back or Forward goes to, where the area lists
/// them; null where none was selected there, or the area lists them no more, which shows it alone.
pub fn trailAuthor(app: *const Window, way: Window.TrailWay) ?[]const u8 {
    const email = app.trailPlace(way).author orelse return null;
    const people = app.authors.people.get() orelse return null;
    return if (placeOf(people, email) != null) email else null;
}

/// What `Git.AuthorWeeks` reads of the author selected, where the area lists them and they wrote
/// any commit.
fn selectedWeeks(a: Allocator, app: *const Window) ?t.AuthorWeeksRequest {
    const people = app.authors.people.get() orelse return null;
    const place = placeOf(people, app.authors.selected.get() orelse return null) orelse return null;
    return weeksRequest(a, app, people[place]);
}

/// What `Git.AuthorWeeks` reads of the person of the address `email` a text mentions: as of an
/// author the area lists, where it lists them; else their commits whatever they are, which the
/// authors read with them tell, none for one who wrote none.
fn mentionedWeeks(a: Allocator, app: *const Window, email: []const u8) ?t.AuthorWeeksRequest {
    const people = app.authors.people.get() orelse return weeksOf(a, app, email);
    const place = placeOf(people, email) orelse return weeksOf(a, app, email);
    return weeksRequest(a, app, people[place]);
}

/// `prepare` of `Op.SelectAuthor`: an author the area lists, whose commits by week are read where
/// they wrote any.
pub fn selectRequest(
    a: Allocator,
    app: *const Window,
    call: Rt.Call(.@"Op.SelectAuthor"),
) Rt.Prepared(.@"Op.SelectAuthor") {
    const place = call.action.@"author.select".authorId;
    const people = app.authors.people.get() orelse return invalid("no authors were read");
    if (place >= people.len) return invalid("the area lists no such author");
    return .{ .request = .{ .weeks = weeksRequest(a, app, people[place]) } };
}

fn invalid(cause: []const u8) Rt.Prepared(.@"Op.SelectAuthor") {
    return .{ .fail = .{ .name = .@"Input.Invalid", .cause = cause } };
}

/// What `Git.AuthorWeeks` reads of `person`: their commits, and which of the commits the issues
/// they did not otherwise work on name as their fix are theirs; null for one who wrote no commit.
fn weeksRequest(a: Allocator, app: *const Window, person: t.AuthorCount) ?t.AuthorWeeksRequest {
    if (person.commits == 0) return null;
    return weeksOf(a, app, person.email);
}

/// What `Git.AuthorWeeks` reads of the person of the address `email`.
fn weeksOf(a: Allocator, app: *const Window, email: []const u8) t.AuthorWeeksRequest {
    var fixes: std.ArrayList([]const u8) = .empty;
    if (app.issues.get()) |read| for (read.issues) |issue| {
        const fixed = issue.fixedBy orelse continue;
        if (!workedOn(issue, email)) must(fixes.append(a, must(a.dupe(u8, fixed))));
    };
    return .{ .email = must(a.dupe(u8, email)), .fixedBy = fixes.items };
}

/// The commits of the author selected by week, read again after a call that moved HEAD, where the
/// area read them: of the author selected now.
pub fn weeksAgain(a: Allocator, app: *const Window) ?t.AuthorWeeksRequest {
    if (app.authors.weeks.get() == null) return null;
    return selectedWeeks(a, app);
}

/// The author at `place` of the list is selected, as the read of their commits starts; `prepare`
/// refused one it doesn't hold.
pub fn selectAuthor(app: *Window, place: u32) void {
    selectAddress(app, app.authors.people.get().?[place].email);
}

/// The person of the address `email` is the author selected: one a text mentions as the area is
/// shown, which `prepare` refused where the text of the issue selected mentions them not.
pub fn selectAddress(app: *Window, email: []const u8) void {
    const area = &app.authors;
    if (area.selected.get()) |was| if (std.ascii.eqlIgnoreCase(was, email)) return;
    area.selected.set(app.gpa, email);
}

/// The commits by week of the author of the address `email` take the place of those read before.
pub fn takeAuthorWeeks(app: *Window, email: []const u8, read: t.AuthorWeeks) void {
    const area = &app.authors;
    const selected = area.selected.get() orelse return;
    if (!std.ascii.eqlIgnoreCase(selected, email)) return;
    area.weeks.set(app.gpa, read);
    area.weeks_of.set(app.gpa, email);
}

/// Whether the person of the address `email` worked on `issue`: they wrote it, it is assigned to
/// them, or they commented on it.
fn workedOn(issue: t.Issue, email: []const u8) bool {
    if (std.ascii.eqlIgnoreCase(issue.author.email, email)) return true;
    for (issue.assignees) |assignee| if (std.ascii.eqlIgnoreCase(assignee, email)) return true;
    for (issue.comments) |comment| if (std.ascii.eqlIgnoreCase(comment.author.email, email)) return true;
    return false;
}

/// How many issues the person of the address `email` worked on: those `workedOn` names, and those
/// whose `Fixed-By` is one of `fixed`, of a commit of theirs.
fn issuesWorkedOn(app: *const Window, email: []const u8, fixed: []const []const u8) usize {
    const read = app.issues.get() orelse return 0;
    var count: usize = 0;
    for (read.issues) |issue| {
        if (workedOn(issue, email)) {
            count += 1;
        } else if (issue.fixedBy) |named| for (fixed) |theirs| {
            if (std.mem.eql(u8, named, theirs)) {
                count += 1;
                break;
            }
        };
    }
    return count;
}

/// The rows `offset` to `end` of the list `authors`: the authors the search shows.
pub fn authorRows(a: Allocator, app: *const Window, offset: usize, end: usize) []const t.AuthorRow {
    const area = &app.authors;
    const people = area.people.get() orelse return &.{};
    const shown = area.shown.get() orelse return &.{};
    const from = @min(offset, shown.len);
    const to = @min(end, shown.len);
    const out = must(a.alloc(t.AuthorRow, to - from));
    for (out, shown[from..to]) |*row, place| {
        const person = people[place];
        row.* = .{
            .id = place,
            .name = nameOf(person),
            .email = person.email,
            .commits = texts.authorCommits(a, app.shared.language, person.commits),
            .initials = texts.initials(a, person.name),
        };
    }
    return out;
}

/// The name a row and the page show: the author's, else their address.
fn nameOf(person: t.AuthorCount) []const u8 {
    return if (person.name.len != 0) person.name else person.email;
}

/// The model of the area Authors, with `chrome`: how many authors the list shows, how many rows it
/// has, and the page of the author selected; "Loading…" while the first read runs.
pub fn authorsModel(a: Allocator, app: *const Window, chrome: t.Chrome, running: []const core.Running) t.AuthorsModel {
    const area = &app.authors;
    var out: t.AuthorsModel = .{
        .chrome = chrome,
        .search = area.search.get() orelse "",
        .count = app.words().no_authors,
        .placeholder = app.words().no_author_selected,
    };
    const people = area.people.get() orelse {
        for (running) |*r| if (r.call(.@"Op.ShowAuthors") != null) {
            out.count = words.plain(app.shared.language, .loading);
        };
        return out;
    };
    const shown = area.shown.get() orelse &.{};
    const search = area.search.get();
    out.count = texts.authorCount(a, app.shared.language, shown.len, people.len, search != null);
    if (search) |text| if (shown.len == 0 and people.len != 0) {
        out.noMatch = texts.noAuthorMatches(a, app.shared.language, text);
    };
    out.rows = @intCast(shown.len);
    out.rowsKey = area.rows_key;
    const place = placeOf(people, area.selected.get() orelse return out) orelse return out;
    out.selectedRow = if (std.mem.findScalar(u32, shown, place)) |row| @intCast(row) else null;
    out.page = page(a, app, place, running);
    return out;
}

/// The page of the author at `place`: who they are, how many issues they worked on, and their
/// commits by week once they were read.
fn page(a: Allocator, app: *const Window, place: u32, running: []const core.Running) t.AuthorPage {
    const area = &app.authors;
    const in = app.shared.language;
    const person = area.people.get().?[place];
    var out: t.AuthorPage = .{
        .id = place,
        .name = nameOf(person),
        .email = person.email,
        .initials = texts.initials(a, person.name),
        .commits = texts.authorCommits(a, in, person.commits),
    };
    if (person.commits == 0) {
        out.issues = texts.issuesWorkedOn(a, in, issuesWorkedOn(app, person.email, &.{}));
        out.chart = .{ .weeks = chartOf(a, in, &.{}) };
        return out;
    }
    const of = area.weeks_of.get() orelse "";
    if (!std.ascii.eqlIgnoreCase(of, person.email)) {
        const reading = for (running) |*r| {
            if (r.call(.@"Op.SelectAuthor") != null or r.call(.@"Op.ShowAuthors") != null) break true;
        } else false;
        out.chart = if (reading) .loading else .unread;
        return out;
    }
    const read = area.weeks.get().?;
    out.issues = texts.issuesWorkedOn(a, in, issuesWorkedOn(app, person.email, read.fixedBy));
    out.chart = .{ .weeks = chartOf(a, in, read.weeks) };
    return out;
}

/// How many weeks a chart spans at most and still names months on its axis of time: past it, the
/// axis names years.
const months_weeks = 104;

/// The chart of the commits by week `weeks`, the oldest first, as `WeekChart` says: every week
/// from the first to the last, those without a commit among them; the axis of time names each
/// month, or each year past two years, at its first week, and the first week where the next name
/// is far enough from it.
pub fn chartOf(a: Allocator, language: t.Language, weeks: []const t.WeekCount) t.WeekChart {
    if (weeks.len == 0) return .{ .summary = texts.authorCommits(a, language, 0) };
    const first = weeks[0].monday;
    const last = weeks[weeks.len - 1].monday;
    const span: usize = @intCast(@divExact(last - first, 7) + 1);
    const bars = must(a.alloc(t.WeekBar, span));
    for (bars, 0..) |*bar, i| bar.* = .{ .monday = first + 7 * @as(i64, @intCast(i)), .commits = 0, .help = "" };
    var total: usize = 0;
    var most: u32 = 0;
    for (weeks) |week| {
        bars[@intCast(@divExact(week.monday - first, 7))].commits = week.commits;
        total += week.commits;
        most = @max(most, week.commits);
    }
    for (bars) |*bar| bar.help = texts.weekHelp(a, language, bar.monday, bar.commits);
    const years = span > months_weeks;
    var ticks: std.ArrayList(t.WeekTick) = .empty;
    for (bars, 0..) |bar, i| {
        if (i == 0) continue;
        if (periodOf(bar.monday, years) == periodOf(bars[i - 1].monday, years)) continue;
        must(ticks.append(a, .{ .week = @intCast(i), .text = texts.tick(a, bar.monday, years) }));
    }
    // The first week is named where the axis names nothing near it.
    const room: u32 = if (years) 26 else 4;
    if (ticks.items.len == 0 or ticks.items[0].week >= room)
        must(ticks.insert(a, 0, .{ .week = 0, .text = texts.tick(a, first, years) }));
    return .{
        .weeks = bars,
        .most = most,
        .top = texts.authorCommits(a, language, most),
        .ticks = ticks.items,
        .summary = texts.chartSummary(a, language, total, weeks.len, first, last),
    };
}

fn periodOf(monday: i64, years: bool) i64 {
    return if (years) texts.yearOfDay(monday) else texts.monthOf(monday);
}

test "a chart of more than two years names the years on its axis, and the first week where it has room" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Monday, 2023-11-13, and Monday, 2026-01-05: 112 weeks later.
    const spread: []const t.WeekCount = &.{
        .{ .monday = 19674, .commits = 1 },
        .{ .monday = 19674 + 7 * 112, .commits = 4 },
    };
    const chart = chartOf(a, .english, spread);
    try std.testing.expectEqual(113, chart.weeks.len);
    try std.testing.expectEqual(4, chart.most);
    // 2024 starts at the eighth week, too near the first to name it; 2025 and 2026 follow.
    try std.testing.expectEqual(3, chart.ticks.len);
    try std.testing.expectEqualStrings("2024", chart.ticks[0].text);
    try std.testing.expectEqual(7, chart.ticks[0].week);
    try std.testing.expectEqualStrings("2026", chart.ticks[2].text);
    try std.testing.expectEqual(112, chart.ticks[2].week);
    try std.testing.expectEqualStrings("5 commits in 2 weeks, from 2023-11-13 to 2026-01-05", chart.summary);

    // Within a few months, each month is named at its first week: December at the fourth, too
    // near the first to name November; January at the eighth.
    const near: []const t.WeekCount = &.{
        .{ .monday = 19674, .commits = 1 },
        .{ .monday = 19674 + 7 * 10, .commits = 1 },
    };
    const months = chartOf(a, .english, near);
    try std.testing.expectEqual(2, months.ticks.len);
    try std.testing.expectEqualStrings("2023-12", months.ticks[0].text);
    try std.testing.expectEqual(3, months.ticks[0].week);
    try std.testing.expectEqualStrings("2024-01", months.ticks[1].text);
    try std.testing.expectEqual(7, months.ticks[1].week);
}
