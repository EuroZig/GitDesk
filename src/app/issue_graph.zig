//! The graph of the issues the area Issues shows, laid out on a grid
//! (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md): the issues, the commits and
//! the people they name, each a card in a cell, the frames of the parents, and the lines between
//! the cards, routed in the gaps (`t.IssueGraph`). Pure, and made again from the issues: the same
//! issues in the same order give the same graph.
//!
//! - Columns: an issue's column is the greater of its parent's and one more than its blockers'.
//!   The blockers are taken in the list's order of the issue that waits, each in the order of its
//!   `blockedBy`, and one that would close a cycle of the blockers and the parents taken before it
//!   is drawn and sets no column.
//! - Rows: the issues at the top stand one under the other in the list's order, each with its
//!   frame. In a frame, the parent's card stands alone on its first row, and each sub-issue, in the
//!   list's order, with the box of its own frame where it has one, on the first row under the
//!   parent whose cells it needs are free.
//! - Not related: an issue with no parent, no sub-issue, no blocker, that blocks none, names no
//!   issue and is named by none stands under the rest, in rows as wide as the widest frame and at
//!   least `least_width` cards, in the list's order. A commit or a person it names relates it to
//!   nothing, so that the issues stand in the same cells whatever the graph shows beside them.
//! - Commits and people: those the cards name, top to bottom and left to right, each card's
//!   commits first, then its people, stand once, on the row of the first card that names them, in
//!   the first cell right of it that holds no card and lies in no frame but those that hold the
//!   card. A card's commits are those its `Fixed-By` and its texts name, then those whose messages
//!   name it, each line of them from the card to the commit.
//! - Lines: of the blockers, then of what the texts name, then of the commits, then of the people,
//!   each in the order of the cards that wait or name. A text's line to an issue is drawn where
//!   nothing else joins them: no frame of a parent and no line of a blocker. A line to the card
//!   right next to its own on the row runs straight across the gap between them. Any other leaves
//!   its card by the right side, runs on a track of the gap right of it, up or down to the gap
//!   above the row of the card it goes to, along that gap on a track of it to the middle of that
//!   card's column, and down into the card's top. A run takes the first track of its gap that no
//!   run before it takes along a stretch it shares, its ends included: the lines of the issues
//!   take theirs before those of the commits and the people, which so move no line of the issues.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const markdown = @import("gitdesk_markdown");
const core = @import("../app.zig");
const references = @import("references.zig");
const t = core.t;
const must = uim.must;

/// What the graph shows beside the issues, View's Show Commits and Show People.
pub const Show = struct {
    commits: bool = false,
    people: bool = false,
};

/// The fewest cards a row of the issues no relation joins holds.
pub const least_width = 4;

/// What the window read that the texts' references are found against (`references.zig`).
pub const Known = references.Known;

/// What an issue names, each once, in the order its texts name it.
pub const Named = struct {
    /// The ids of the issues its texts name, but its own.
    issues: []const []const u8 = &.{},
    /// The commits its `Fixed-By` and its texts name, `Fixed-By`'s first, then those whose messages
    /// name it.
    commits: []const []const u8 = &.{},
    /// The e-mail addresses of the people its texts name.
    people: []const []const u8 = &.{},
};

/// A commit whose message names issues, as the links of a message resolve them.
pub const Naming = struct {
    sha: []const u8,
    /// The ids of the issues it names.
    issues: []const []const u8,
};

/// The graph of `shown`, the issues the filter shows in the order of the list's rows, with what
/// their texts name as `references.zig` finds it against `known`, the commits of `naming`, newest
/// first, beside the issues their messages name, and what `show` adds beside them. Allocated in
/// `a`, an arena: the ids point into `shown`, `known` and `naming`.
pub fn layOut(a: Allocator, shown: []const t.Issue, known: Known, naming: []const Naming, show: Show) t.IssueGraph {
    const named = must(a.alloc(Named, shown.len));
    for (shown, named) |issue, *n| n.* = namedBy(a, issue, known, naming);
    return grid(a, shown, named, show);
}

/// What `issue` names: the commit of its `Fixed-By`, by the sha of the one commit of `known` it
/// starts, else as it is written, and what its description and its comments refer to; then the
/// commits of `naming` whose messages name it, in their order.
pub fn namedBy(a: Allocator, issue: t.Issue, known: Known, naming: []const Naming) Named {
    var issues: std.ArrayList([]const u8) = .empty;
    var commits: std.ArrayList([]const u8) = .empty;
    var people: std.ArrayList([]const u8) = .empty;
    if (issue.fixedBy) |written| if (written.len != 0) once(a, &commits, fixedSha(written, known.commits));
    const comments = must(a.alloc([]const u8, issue.comments.len));
    for (issue.comments, comments) |comment, *text| text.* = comment.text;
    for ([_][]const []const u8{ &.{issue.description}, comments }) |texts| for (texts) |text| {
        if (text.len == 0) continue;
        const document = references.named(a, must(markdown.read(a, text)), known);
        for (document.blocks) |block| for (block.runs) |run| switch (run.reference) {
            .issue => if (!std.mem.eql(u8, run.refersTo, issue.id)) once(a, &issues, run.refersTo),
            .commit => once(a, &commits, run.refersTo),
            .person => once(a, &people, run.refersTo),
            .none, .path => {},
        };
    };
    for (naming) |commit| for (commit.issues) |id| {
        if (std.mem.eql(u8, id, issue.id)) once(a, &commits, commit.sha);
    };
    return .{ .issues = issues.items, .commits = commits.items, .people = people.items };
}

/// `value` appended to `list` where it holds it not.
fn once(a: Allocator, list: *std.ArrayList([]const u8), value: []const u8) void {
    for (list.items) |item| if (std.mem.eql(u8, item, value)) return;
    must(list.append(a, value));
}

/// The sha of the one commit of `lists` that `written` starts, whatever the case; `written` where
/// none or several do.
fn fixedSha(written: []const u8, lists: []const []const t.CommitInfo) []const u8 {
    var sha: ?[]const u8 = null;
    for (lists) |list| for (list) |c| if (std.ascii.startsWithIgnoreCase(c.sha, written)) {
        if (sha) |one| if (!std.mem.eql(u8, one, c.sha)) return written;
        sha = c.sha;
    };
    return sha orelse written;
}

/// The graph of `shown`, `named` what each names, by the rules of this file's comment.
pub fn grid(a: Allocator, shown: []const t.Issue, named: []const Named, show: Show) t.IssueGraph {
    std.debug.assert(shown.len == named.len);
    var g: Grid = .init(a, shown, named);
    g.placeColumns();
    g.placeRows();
    g.beside(show);
    return g.graph(show);
}

/// A cell of the grid.
const Cell = struct { column: u32, row: u32 };

fn key(cell: Cell) u64 {
    return @as(u64, cell.column) << 32 | cell.row;
}

/// The layout as it is made, each issue by its place in `shown`.
const Grid = struct {
    a: Allocator,
    shown: []const t.Issue,
    named: []const Named,
    /// The place of each issue shown, by its id.
    places: std.StringHashMapUnmanaged(u32) = .empty,
    /// Of each issue, its parent where the graph shows it.
    parent: []?u32,
    /// Of each issue, its sub-issues the graph shows, in the list's order.
    children: [][]const u32,
    /// Of each issue, the issues shown that block it, each once.
    blockers: [][]const u32,
    /// Of each issue, the issues it blocks whose column it sets: none it would close a cycle with.
    blocks: []std.ArrayList(u32),
    cells: []Cell,
    /// Of each issue, the last column of its frame, its own where it has none.
    last_column: []u32,
    /// Of each issue, how many rows it and its frame take.
    height: []u32,
    /// Of each issue, its row under its parent's, while the rows are made.
    offset: []u32,
    related: []bool,
    /// The issues, top to bottom and left to right.
    order: []u32,
    frames: std.ArrayList(t.IssueGraphFrame) = .empty,
    not_related: ?u32 = null,
    /// The rows of the issues.
    issue_rows: u32 = 0,
    /// The columns of the issues.
    issue_columns: u32 = 0,
    /// The commits and the people, in the order they were placed.
    others: std.ArrayList(t.IssueGraphNode) = .empty,
    /// Their places in `others`, by id: a commit's sha, a person's e-mail address.
    commit_places: std.StringHashMapUnmanaged(u32) = .empty,
    person_places: std.StringHashMapUnmanaged(u32) = .empty,

    fn init(a: Allocator, shown: []const t.Issue, named: []const Named) Grid {
        const n = shown.len;
        var g: Grid = .{
            .a = a,
            .shown = shown,
            .named = named,
            .parent = must(a.alloc(?u32, n)),
            .children = must(a.alloc([]const u32, n)),
            .blockers = must(a.alloc([]const u32, n)),
            .blocks = must(a.alloc(std.ArrayList(u32), n)),
            .cells = must(a.alloc(Cell, n)),
            .last_column = must(a.alloc(u32, n)),
            .height = must(a.alloc(u32, n)),
            .offset = must(a.alloc(u32, n)),
            .related = must(a.alloc(bool, n)),
            .order = must(a.alloc(u32, n)),
        };
        @memset(g.blocks, .empty);
        @memset(g.cells, .{ .column = 0, .row = 0 });
        @memset(g.offset, 0);
        for (shown, 0..) |issue, i| {
            const entry = must(g.places.getOrPut(a, issue.id));
            if (!entry.found_existing) entry.value_ptr.* = @intCast(i);
        }
        for (shown, g.parent) |issue, *parent| parent.* = if (issue.parent) |id| g.places.get(id) else null;
        g.cutCycles();
        const under = must(a.alloc(std.ArrayList(u32), n));
        @memset(under, .empty);
        for (g.parent, 0..) |parent, i| if (parent) |p| must(under[p].append(a, @intCast(i)));
        for (g.children, under) |*children, list| children.* = list.items;
        for (shown, g.blockers, 0..) |issue, *blockers, i| {
            var list: std.ArrayList(u32) = .empty;
            for (issue.blockedBy) |id| if (g.places.get(id)) |b| {
                if (b != i and std.mem.findScalar(u32, list.items, b) == null) must(list.append(a, b));
            };
            blockers.* = list.items;
        }
        return g;
    }

    /// Each parent that would make a cycle of the parents shown cut, the first in the list's order
    /// of each cycle, which the issues read make none of.
    fn cutCycles(g: *Grid) void {
        for (g.parent, 0..) |_, i| {
            var at = g.parent[i];
            var steps: usize = 0;
            while (at) |p| : (at = g.parent[p]) {
                if (p == i) {
                    g.parent[i] = null;
                    break;
                }
                steps += 1;
                if (steps > g.parent.len) break;
            }
        }
    }

    /// The column of each issue, as the comment of this file says.
    fn placeColumns(g: *Grid) void {
        const a = g.a;
        const n = g.shown.len;
        const seen = must(a.alloc(u32, n));
        @memset(seen, 0);
        var stamp: u32 = 0;
        var stack: std.ArrayList(u32) = .empty;
        for (g.blockers, 0..) |blockers, w| for (blockers) |b| {
            stamp += 1;
            if (g.reaches(@intCast(w), b, seen, stamp, &stack)) continue;
            must(g.blocks[b].append(a, @intCast(w)));
        };
        // In an order where each issue follows its parent and the blockers that set its column.
        const waiting = must(a.alloc(u32, n));
        for (waiting, g.parent) |*count, parent| count.* = @intFromBool(parent != null);
        for (g.blocks) |blocks| for (blocks.items) |w| {
            waiting[w] += 1;
        };
        var ready: std.ArrayList(u32) = .empty;
        for (waiting, 0..) |count, i| if (count == 0) must(ready.append(a, @intCast(i)));
        var next: usize = 0;
        while (next < ready.items.len) : (next += 1) {
            const u = ready.items[next];
            const column = g.cells[u].column;
            for (g.children[u]) |c| {
                g.cells[c].column = @max(g.cells[c].column, column);
                waiting[c] -= 1;
                if (waiting[c] == 0) must(ready.append(a, c));
            }
            for (g.blocks[u].items) |w| {
                g.cells[w].column = @max(g.cells[w].column, column + 1);
                waiting[w] -= 1;
                if (waiting[w] == 0) must(ready.append(a, w));
            }
        }
        std.debug.assert(ready.items.len == n);
    }

    /// Whether `to` follows `from` along the parents to their sub-issues and `blocks`.
    fn reaches(g: *const Grid, from: u32, to: u32, seen: []u32, stamp: u32, stack: *std.ArrayList(u32)) bool {
        stack.clearRetainingCapacity();
        must(stack.append(g.a, from));
        seen[from] = stamp;
        while (stack.pop()) |u| {
            if (u == to) return true;
            for ([_][]const u32{ g.children[u], g.blocks[u].items }) |nexts| for (nexts) |v| {
                if (seen[v] == stamp) continue;
                seen[v] = stamp;
                must(stack.append(g.a, v));
            };
        }
        return false;
    }

    /// The row of each issue, the frames, and the rows of the issues no relation joins.
    fn placeRows(g: *Grid) void {
        for (g.related, 0..) |*related, i| related.* = g.parent[i] != null or g.children[i].len != 0;
        for (g.blockers, 0..) |blockers, w| for (blockers) |b| {
            g.related[w] = true;
            g.related[b] = true;
        };
        for (g.named, 0..) |named, i| for (named.issues) |id| if (g.places.get(id)) |j| if (j != i) {
            g.related[i] = true;
            g.related[j] = true;
        };
        var row: u32 = 0;
        var widest: u32 = least_width;
        for (g.parent, 0..) |parent, i| if (parent == null and g.related[i]) {
            g.pack(@intCast(i));
            g.place(@intCast(i), row, 0);
            row += g.height[i];
            widest = @max(widest, g.last_column[i] - g.cells[i].column + 1);
        };
        g.issue_rows = row;
        var count: u32 = 0;
        for (g.related, 0..) |related, i| if (!related) {
            if (g.not_related == null) g.not_related = row;
            g.cells[i] = .{ .column = count % widest, .row = row + count / widest };
            g.height[i] = 1;
            g.last_column[i] = g.cells[i].column;
            count += 1;
        };
        if (count != 0) g.issue_rows = row + (count + widest - 1) / widest;
        for (g.order, 0..) |*o, i| o.* = @intCast(i);
        std.mem.sort(u32, g.order, @as(*const Grid, g), readingOrder);
        for (g.cells) |cell| g.issue_columns = @max(g.issue_columns, cell.column + 1);
    }

    fn readingOrder(g: *const Grid, l: u32, r: u32) bool {
        const cl = g.cells[l];
        const cr = g.cells[r];
        return if (cl.row != cr.row) cl.row < cr.row else cl.column < cr.column;
    }

    /// The last column and the height of `i` and its frame, and the row of each of its sub-issues
    /// under its own (`offset`), each packed first-fit in the list's order.
    fn pack(g: *Grid, i: u32) void {
        const a = g.a;
        const first = g.cells[i].column;
        var last = first;
        for (g.children[i]) |c| {
            g.pack(c);
            last = @max(last, g.last_column[c]);
        }
        g.last_column[i] = last;
        const width = last - first + 1;
        // The cells of the frame taken, row by row, the parent's own row first.
        var taken: std.ArrayList(bool) = .empty;
        must(taken.appendNTimes(a, true, width));
        var height: u32 = 1;
        for (g.children[i]) |c| {
            const from = g.cells[c].column - first;
            const to = g.last_column[c] - first;
            var r: u32 = 1;
            while (!free(taken.items, width, from, to, r, g.height[c])) r += 1;
            const needed = (r + g.height[c]) * width;
            if (taken.items.len < needed) must(taken.appendNTimes(a, false, needed - taken.items.len));
            for (r..r + g.height[c]) |row| @memset(taken.items[row * width + from .. row * width + to + 1], true);
            g.offset[c] = r;
            height = @max(height, r + g.height[c]);
        }
        g.height[i] = height;
    }

    /// Whether the cells of columns `from` to `to` of rows `row` to `row + height - 1` of `taken`,
    /// rows of `width` cells, are free: a row past its end is.
    fn free(taken: []const bool, width: u32, from: u32, to: u32, row: u32, height: u32) bool {
        for (row..row + height) |r| {
            const start = r * width;
            if (start >= taken.len) return true;
            if (std.mem.findScalar(bool, taken[start + from .. start + to + 1], true) != null) return false;
        }
        return true;
    }

    /// `i` on `row`, its sub-issues under it as `pack` packed them, and the frames, each before
    /// those it holds.
    fn place(g: *Grid, i: u32, row: u32, depth: u32) void {
        g.cells[i].row = row;
        if (g.children[i].len != 0) {
            must(g.frames.append(g.a, .{
                // The place of its node, set once the issues are in their order.
                .node = i,
                .firstColumn = g.cells[i].column,
                .lastColumn = g.last_column[i],
                .firstRow = row,
                .lastRow = row + g.height[i] - 1,
                .depth = depth,
            }));
        }
        for (g.children[i]) |c| g.place(c, row + g.offset[c], depth + 1);
    }

    /// The commits and the people the issues name, as `show` shows them, each in its cell.
    fn beside(g: *Grid, show: Show) void {
        if (!show.commits and !show.people) return;
        const a = g.a;
        var taken: std.AutoHashMapUnmanaged(u64, void) = .empty;
        for (g.cells) |cell| must(taken.put(a, key(cell), {}));
        // Of each cell of the issues' columns and rows, the innermost frame it lies in.
        const width = g.issue_columns;
        const inside = must(a.alloc(?u32, @as(usize, width) * g.issue_rows));
        @memset(inside, null);
        for (g.frames.items, 0..) |frame, f| for (frame.firstRow..frame.lastRow + 1) |r| {
            @memset(inside[r * width + frame.firstColumn .. r * width + frame.lastColumn + 1], @intCast(f));
        };
        for (g.order) |i| {
            const named = g.named[i];
            if (show.commits) for (named.commits) |sha| g.put(&taken, inside, i, .commit, sha);
            if (show.people) for (named.people) |email| g.put(&taken, inside, i, .person, email);
        }
    }

    /// The commit or the person `id`, which issue `i` names, in the first cell right of `i`'s that
    /// is not `taken` and lies in no frame but those that hold `i`, where it stands in none yet.
    fn put(
        g: *Grid,
        taken: *std.AutoHashMapUnmanaged(u64, void),
        inside: []const ?u32,
        i: u32,
        kind: t.IssueGraphNodeKind,
        id: []const u8,
    ) void {
        const places = if (kind == .commit) &g.commit_places else &g.person_places;
        const entry = must(places.getOrPut(g.a, id));
        if (entry.found_existing) return;
        entry.value_ptr.* = @intCast(g.others.items.len);
        const row = g.cells[i].row;
        var column = g.cells[i].column + 1;
        while (true) : (column += 1) {
            const cell: Cell = .{ .column = column, .row = row };
            if (taken.contains(key(cell))) continue;
            if (column < g.issue_columns) if (inside[row * g.issue_columns + column]) |f| {
                if (!g.holds(g.frames.items[f].node, i)) continue;
            };
            must(taken.put(g.a, key(cell), {}));
            must(g.others.append(g.a, .{ .kind = kind, .id = id, .column = column, .row = row }));
            return;
        }
    }

    /// Whether the frame of issue `parent` holds issue `i`: `i` is it or under it.
    fn holds(g: *const Grid, parent: u32, i: u32) bool {
        var at: ?u32 = i;
        while (at) |p| : (at = g.parent[p]) if (p == parent) return true;
        return false;
    }

    /// The graph: the nodes, the frames by their nodes, and the lines with their routes.
    fn graph(g: *Grid, show: Show) t.IssueGraph {
        const a = g.a;
        const n = g.shown.len;
        const nodes = must(a.alloc(t.IssueGraphNode, n + g.others.items.len));
        // Of each issue, its node.
        const node_of = must(a.alloc(u32, n));
        for (g.order, 0..) |i, at| {
            node_of[i] = @intCast(at);
            nodes[at] = .{
                .kind = .issue,
                .id = g.shown[i].id,
                .column = g.cells[i].column,
                .row = g.cells[i].row,
            };
        }
        @memcpy(nodes[n..], g.others.items);
        for (g.frames.items) |*frame| frame.node = node_of[frame.node];
        var columns: u32 = 0;
        var rows: u32 = 0;
        for (nodes) |node| {
            columns = @max(columns, node.column + 1);
            rows = @max(rows, node.row + 1);
        }
        var routes: Routes = .{
            .a = a,
            .column_gaps = must(a.alloc(std.ArrayList(Run), columns + 1)),
            .row_gaps = must(a.alloc(std.ArrayList(Run), rows + 1)),
        };
        @memset(routes.column_gaps, .empty);
        @memset(routes.row_gaps, .empty);
        var edges: std.ArrayList(t.IssueGraphEdge) = .empty;
        for (g.order) |w| for (g.blockers[w]) |b| {
            must(edges.append(a, routes.edge(nodes, .blocks, node_of[b], node_of[w])));
        };
        for (g.order) |i| for (g.named[i].issues) |id| if (g.places.get(id)) |j| {
            if (j == i or g.joined(i, j)) continue;
            must(edges.append(a, routes.edge(nodes, .names, node_of[i], node_of[j])));
        };
        if (show.commits) for (g.order) |i| for (g.named[i].commits) |sha| {
            const to: u32 = @intCast(n + g.commit_places.get(sha).?);
            must(edges.append(a, routes.edge(nodes, .commit, node_of[i], to)));
        };
        if (show.people) for (g.order) |i| for (g.named[i].people) |email| {
            const to: u32 = @intCast(n + g.person_places.get(email).?);
            must(edges.append(a, routes.edge(nodes, .person, node_of[i], to)));
        };
        return .{
            .nodes = nodes,
            .frames = g.frames.items,
            .edges = edges.items,
            .columns = columns,
            .rows = rows,
            .columnGaps = tracks(a, routes.column_gaps),
            .rowGaps = tracks(a, routes.row_gaps),
            .notRelated = g.not_related,
        };
    }

    /// Whether a frame or a blocker joins issues `i` and `j`.
    fn joined(g: *const Grid, i: u32, j: u32) bool {
        if (g.parent[i] == j or g.parent[j] == i) return true;
        return std.mem.findScalar(u32, g.blockers[i], j) != null or std.mem.findScalar(u32, g.blockers[j], i) != null;
    }
};

/// A stretch of a gap a line runs along, on a track: along a gap between columns, from `low` to
/// `high` down, along one between rows, from `low` to `high` across. A stretch counts a row's or
/// a column's middle as `2 × its number + 1` and a gap as `2 × its number`.
const Run = struct { low: u32, high: u32, track: u32 };

/// The runs of the lines in each gap, as the lines are routed.
const Routes = struct {
    a: Allocator,
    column_gaps: []std.ArrayList(Run),
    row_gaps: []std.ArrayList(Run),

    /// The line of `kind` from node `from` to node `to` of `nodes`, routed as the comment of this
    /// file says.
    fn edge(
        r: *Routes,
        nodes: []const t.IssueGraphNode,
        kind: t.IssueGraphEdgeKind,
        from: u32,
        to: u32,
    ) t.IssueGraphEdge {
        const s = nodes[from];
        const d = nodes[to];
        const leaves: t.IssueGraphPoint = .{
            .x = .{ .on = .end, .index = s.column },
            .y = .{ .on = .middle, .index = s.row },
        };
        if (d.row == s.row and d.column == s.column + 1) {
            const route = must(r.a.dupe(t.IssueGraphPoint, &.{ leaves, .{
                .x = .{ .on = .start, .index = d.column },
                .y = .{ .on = .middle, .index = d.row },
            } }));
            return .{ .kind = kind, .from = from, .to = to, .route = route };
        }
        const down = s.column + 1;
        const across = d.row;
        const down_track = take(r.a, &r.column_gaps[down], 2 * s.row + 1, 2 * across);
        const across_track = take(r.a, &r.row_gaps[across], 2 * down, 2 * d.column + 1);
        const x_down: t.IssueGraphPlace = .{ .on = .gap, .index = down, .track = down_track };
        const y_across: t.IssueGraphPlace = .{ .on = .gap, .index = across, .track = across_track };
        const x_middle: t.IssueGraphPlace = .{ .on = .middle, .index = d.column };
        const route = must(r.a.dupe(t.IssueGraphPoint, &.{
            leaves,
            .{ .x = x_down, .y = leaves.y },
            .{ .x = x_down, .y = y_across },
            .{ .x = x_middle, .y = y_across },
            .{ .x = x_middle, .y = .{ .on = .start, .index = d.row } },
        }));
        return .{ .kind = kind, .from = from, .to = to, .route = route };
    }
};

/// The first track of `gap` that no run of it takes along the stretch between `one` and `other`,
/// taken by a run there.
fn take(a: Allocator, gap: *std.ArrayList(Run), one: u32, other: u32) u32 {
    const low = @min(one, other);
    const high = @max(one, other);
    var track: u32 = 0;
    // Each run that shares the stretch moves the track past its own, until none does.
    var moved = true;
    while (moved) {
        moved = false;
        for (gap.items) |run| if (run.track == track and run.low <= high and low <= run.high) {
            track += 1;
            moved = true;
        };
    }
    must(gap.append(a, .{ .low = low, .high = high, .track = track }));
    return track;
}

/// How many tracks the runs of each gap take.
fn tracks(a: Allocator, gaps: []const std.ArrayList(Run)) []const u32 {
    const out = must(a.alloc(u32, gaps.len));
    for (gaps, out) |gap, *count| {
        count.* = 0;
        for (gap.items) |run| count.* = @max(count.*, run.track + 1);
    }
    return out;
}

// ---- an arrow key ----

/// The issue whose card is nearest the card of `selected` on `graph`, `way`, across the grid: left
/// and right, the nearest column that way, then the nearest row, the upper first; up and down, the
/// nearest row that way, then the nearest column, the left first. The first issue, top to bottom
/// and left to right, where the graph has no card of `selected`; null where no issue's card is
/// that way. The cards of the commits and the people are passed over.
pub fn step(graph: t.IssueGraph, selected: ?[]const u8, way: t.StepWay) ?[]const u8 {
    const from = for (graph.nodes) |node| {
        if (node.kind == .issue and selected != null and std.mem.eql(u8, node.id, selected.?)) break node;
    } else {
        // The issues stand first among the nodes, top to bottom and left to right.
        for (graph.nodes) |node| if (node.kind == .issue) return node.id;
        return null;
    };
    var nearest: ?t.IssueGraphNode = null;
    for (graph.nodes) |node| {
        if (node.kind != .issue or !ahead(from, node, way)) continue;
        if (nearest) |best| if (std.mem.order(u32, &rank(from, node, way), &rank(from, best, way)) != .lt) continue;
        nearest = node;
    }
    return if (nearest) |node| node.id else null;
}

/// Whether `node` stands `way` of `from`.
fn ahead(from: t.IssueGraphNode, node: t.IssueGraphNode, way: t.StepWay) bool {
    return switch (way) {
        .left => node.column < from.column,
        .right => node.column > from.column,
        .up => node.row < from.row,
        .down => node.row > from.row,
    };
}

/// How far `node` stands from `from`, `way`, the nearest least: the columns apart, the rows apart
/// and its row, left and right; the rows apart, the columns apart and its column, up and down.
fn rank(from: t.IssueGraphNode, node: t.IssueGraphNode, way: t.StepWay) [3]u32 {
    const columns = @max(node.column, from.column) - @min(node.column, from.column);
    const rows = @max(node.row, from.row) - @min(node.row, from.row);
    return switch (way) {
        .left, .right => .{ columns, rows, node.row },
        .up, .down => .{ rows, columns, node.column },
    };
}

// ---- tests ----

const testing = std.testing;

/// An open issue of the id `id`, under `parent`, that `blocked_by` block.
fn issueOf(id: []const u8, parent: ?[]const u8, blocked_by: []const []const u8) t.Issue {
    return .{
        .id = id,
        .shortId = id,
        .title = "",
        .state = .open,
        .parent = parent,
        .blockedBy = blocked_by,
        .author = .{ .name = "", .email = "", .time = 0 },
    };
}

/// The graph of `shown`, which name nothing.
fn plain(a: Allocator, shown: []const t.Issue) t.IssueGraph {
    const named = must(a.alloc(Named, shown.len));
    @memset(named, .{});
    return grid(a, shown, named, .{});
}

/// The place in `graph`'s nodes of the node of `id`.
fn nodeOf(graph: t.IssueGraph, id: []const u8) u32 {
    for (graph.nodes, 0..) |node, i| if (std.mem.eql(u8, node.id, id)) return @intCast(i);
    @panic("no node of the id");
}

/// That the node of `id` stands in `column` and on `row`.
fn expectCell(graph: t.IssueGraph, id: []const u8, column: u32, row: u32) !void {
    const node = graph.nodes[nodeOf(graph, id)];
    try testing.expectEqual(Cell{ .column = column, .row = row }, Cell{ .column = node.column, .row = node.row });
}

/// The kinds of `graph`'s lines, with the ids they join, as `kind from to`.
fn expectEdges(a: Allocator, graph: t.IssueGraph, expected: []const []const u8) !void {
    var got: std.ArrayList([]const u8) = .empty;
    for (graph.edges) |edge| must(got.append(a, must(std.fmt.allocPrint(a, "{t} {s} {s}", .{
        edge.kind,
        graph.nodes[edge.from].id,
        graph.nodes[edge.to].id,
    }))));
    try testing.expectEqualDeep(expected, got.items);
}

test "an issue stands one column right of its rightmost blocker, and the rows follow the list" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const graph = plain(a, &.{
        issueOf("c", null, &.{ "a", "b" }),
        issueOf("b", null, &.{"a"}),
        issueOf("a", null, &.{}),
    });
    try expectCell(graph, "c", 2, 0);
    try expectCell(graph, "b", 1, 1);
    try expectCell(graph, "a", 0, 2);
    try testing.expectEqual(3, graph.columns);
    try testing.expectEqual(3, graph.rows);
    try testing.expectEqual(null, graph.notRelated);
    try testing.expectEqual(0, graph.frames.len);
    try expectEdges(a, graph, &.{ "blocks a c", "blocks b c", "blocks a b" });
}

test "a parent's frame holds its sub-issues, a chain of them on one row, none left of the parent" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const graph = plain(a, &.{
        issueOf("x", null, &.{}),
        issueOf("p", null, &.{"x"}),
        issueOf("s1", "p", &.{}),
        issueOf("s2", "p", &.{"s1"}),
        issueOf("s3", "p", &.{}),
    });
    try expectCell(graph, "x", 0, 0);
    try expectCell(graph, "p", 1, 1);
    try expectCell(graph, "s1", 1, 2);
    try expectCell(graph, "s2", 2, 2);
    try expectCell(graph, "s3", 1, 3);
    try testing.expectEqualDeep(&[_]t.IssueGraphFrame{.{
        .node = nodeOf(graph, "p"),
        .firstColumn = 1,
        .lastColumn = 2,
        .firstRow = 1,
        .lastRow = 3,
        .depth = 0,
    }}, graph.frames);
    // No line for a sub-issue: the frame says it.
    try expectEdges(a, graph, &.{ "blocks x p", "blocks s1 s2" });
}

test "a sub-issue that is a parent holds its own frame inside its parent's, packed as one box" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const graph = plain(a, &.{
        issueOf("p", null, &.{}),
        issueOf("q", "p", &.{}),
        issueOf("r", "q", &.{}),
        issueOf("s", "p", &.{}),
    });
    try expectCell(graph, "p", 0, 0);
    try expectCell(graph, "q", 0, 1);
    try expectCell(graph, "r", 0, 2);
    try expectCell(graph, "s", 0, 3);
    try testing.expectEqualDeep(&[_]t.IssueGraphFrame{
        .{ .node = 0, .firstColumn = 0, .lastColumn = 0, .firstRow = 0, .lastRow = 3, .depth = 0 },
        .{ .node = 1, .firstColumn = 0, .lastColumn = 0, .firstRow = 1, .lastRow = 2, .depth = 1 },
    }, graph.frames);
}

test "a blocker that would point back is drawn and moves nothing" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A sub-issue that blocks its parent, and two issues that block each other: the blocker of
    // the first in the list's order sets its column.
    const graph = plain(a, &.{
        issueOf("p", null, &.{"s"}),
        issueOf("s", "p", &.{}),
        issueOf("a", null, &.{"b"}),
        issueOf("b", null, &.{"a"}),
    });
    try expectCell(graph, "p", 0, 0);
    try expectCell(graph, "s", 0, 1);
    try expectCell(graph, "a", 1, 2);
    try expectCell(graph, "b", 0, 3);
    try expectEdges(a, graph, &.{ "blocks s p", "blocks b a", "blocks a b" });
}

test "an arrow key steps to the nearest issue's card that way, past the commits and the people" {
    // a . c
    // . b x
    // d . e
    const graph: t.IssueGraph = .{
        .nodes = &.{
            .{ .kind = .issue, .id = "a", .column = 0, .row = 0 },
            .{ .kind = .issue, .id = "c", .column = 2, .row = 0 },
            .{ .kind = .issue, .id = "b", .column = 1, .row = 1 },
            .{ .kind = .issue, .id = "d", .column = 0, .row = 2 },
            .{ .kind = .issue, .id = "e", .column = 2, .row = 2 },
            .{ .kind = .commit, .id = "x", .column = 2, .row = 1 },
        },
        .columns = 3,
        .rows = 3,
    };
    try testing.expectEqualStrings("a", step(graph, null, .down).?);
    try testing.expectEqualStrings("a", step(graph, "x", .right).?);
    try testing.expectEqualStrings("a", step(graph, "b", .left).?);
    try testing.expectEqualStrings("c", step(graph, "b", .right).?);
    try testing.expectEqualStrings("a", step(graph, "b", .up).?);
    try testing.expectEqualStrings("d", step(graph, "b", .down).?);
    try testing.expectEqualStrings("b", step(graph, "c", .down).?);
    // The nearest column first, however far its row.
    try testing.expectEqualStrings("b", step(graph, "d", .right).?);
    try testing.expectEqualStrings("b", step(graph, "e", .up).?);
    try testing.expectEqual(null, step(graph, "c", .right));
    try testing.expectEqual(null, step(graph, "d", .down));
    try testing.expectEqual(null, step(graph, "a", .up));
    try testing.expectEqual(null, step(graph, "a", .left));
    try testing.expectEqual(null, step(.{}, null, .up));
}

test "what no relation joins stands under the rest, in rows as wide as the widest frame or four" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const graph = plain(a, &.{
        issueOf("u1", null, &.{}),
        issueOf("f", null, &.{}),
        issueOf("s1", "f", &.{}),
        issueOf("s2", "f", &.{"s1"}),
        issueOf("s3", "f", &.{"s2"}),
        issueOf("s4", "f", &.{"s3"}),
        issueOf("s5", "f", &.{"s4"}),
        issueOf("u2", null, &.{}),
        issueOf("u3", null, &.{}),
        issueOf("u4", null, &.{}),
        issueOf("u5", null, &.{}),
        issueOf("u6", null, &.{}),
        issueOf("u7", null, &.{}),
    });
    try expectCell(graph, "f", 0, 0);
    try expectCell(graph, "s5", 4, 1);
    try testing.expectEqual(2, graph.notRelated);
    for ([_][]const u8{ "u1", "u2", "u3", "u4", "u5" }, 0..) |id, column|
        try expectCell(graph, id, @intCast(column), 2);
    try expectCell(graph, "u6", 0, 3);
    try expectCell(graph, "u7", 1, 3);
    try testing.expectEqual(4, graph.rows);

    const alone = plain(a, &.{
        issueOf("u1", null, &.{}),
        issueOf("u2", null, &.{}),
        issueOf("u3", null, &.{}),
        issueOf("u4", null, &.{}),
        issueOf("u5", null, &.{}),
    });
    try testing.expectEqual(0, alone.notRelated);
    try expectCell(alone, "u4", 3, 0);
    try expectCell(alone, "u5", 0, 1);
    try testing.expectEqual(0, plain(a, &.{}).nodes.len);
}

test "a text that names an issue relates them, with a line where no frame or blocker joins them" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const shown = [_]t.Issue{
        issueOf("a", null, &.{}),
        issueOf("b", null, &.{}),
        issueOf("p", null, &.{}),
        issueOf("s", "p", &.{}),
        issueOf("w", null, &.{}),
        issueOf("x", null, &.{"w"}),
        issueOf("u", null, &.{}),
    };
    const named = [_]Named{
        .{ .issues = &.{ "b", "a", "gone" } },
        .{},
        .{ .issues = &.{"s"} },
        .{},
        .{},
        .{ .issues = &.{"w"} },
        .{},
    };
    const graph = grid(a, &shown, &named, .{});
    try expectEdges(a, graph, &.{ "blocks w x", "names a b" });
    try testing.expectEqual(6, graph.notRelated);
    try expectCell(graph, "u", 0, 6);
}

test "commits and people stand beside the first card that names them, and the issues stay put" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const shown = [_]t.Issue{ issueOf("a", null, &.{}), issueOf("b", null, &.{"a"}) };
    const named = [_]Named{
        .{ .commits = &.{"c1"}, .people = &.{"p1"} },
        .{ .commits = &.{ "c1", "c2" } },
    };
    const none = grid(a, &shown, &named, .{});
    const both = grid(a, &shown, &named, .{ .commits = true, .people = true });
    const people = grid(a, &shown, &named, .{ .people = true });
    try expectCell(both, "c1", 1, 0);
    try expectCell(both, "p1", 2, 0);
    try expectCell(both, "c2", 2, 1);
    try expectCell(people, "p1", 1, 0);
    try expectEdges(a, both, &.{ "blocks a b", "commit a c1", "commit b c1", "commit b c2", "person a p1" });
    try expectEdges(a, people, &.{ "blocks a b", "person a p1" });
    for ([_]t.IssueGraph{ both, people }) |graph| {
        try testing.expectEqualDeep(none.nodes, graph.nodes[0..2]);
        try testing.expectEqualDeep(none.frames, graph.frames);
        try testing.expectEqualDeep(none.edges[0], graph.edges[0]);
        try testing.expectEqual(none.notRelated, graph.notRelated);
    }
    try testing.expectEqual(3, both.columns);
}

test "a commit stands in no frame that doesn't hold the issue that names it" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const shown = [_]t.Issue{
        issueOf("p", null, &.{}),
        issueOf("l", "p", &.{}),
        issueOf("q", "p", &.{"l"}),
        issueOf("r", "q", &.{"q"}),
    };
    const named = [_]Named{ .{}, .{ .commits = &.{"cl"} }, .{ .commits = &.{"cq"} }, .{} };
    const graph = grid(a, &shown, &named, .{ .commits = true });
    try expectCell(graph, "l", 0, 1);
    try expectCell(graph, "q", 1, 1);
    try expectCell(graph, "r", 2, 2);
    // The cell right of `q` is in `q`'s frame, which holds `q` and not `l`.
    try expectCell(graph, "cl", 3, 1);
    try expectCell(graph, "cq", 2, 1);
}

test "a line runs straight to the card next to it, else down the gap right of it and into the top" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const graph = plain(a, &.{
        issueOf("a", null, &.{}),
        issueOf("b", null, &.{"a"}),
        issueOf("c", null, &.{"a"}),
        issueOf("p", null, &.{}),
        issueOf("s1", "p", &.{}),
        issueOf("s2", "p", &.{"s1"}),
    });
    const P = t.IssueGraphPoint;
    const gap = t.IssueGraphOn.gap;
    try testing.expectEqualDeep(&[_]P{
        .{ .x = .{ .on = .end, .index = 0 }, .y = .{ .on = .middle, .index = 0 } },
        .{ .x = .{ .on = gap, .index = 1 }, .y = .{ .on = .middle, .index = 0 } },
        .{ .x = .{ .on = gap, .index = 1 }, .y = .{ .on = gap, .index = 1 } },
        .{ .x = .{ .on = .middle, .index = 1 }, .y = .{ .on = gap, .index = 1 } },
        .{ .x = .{ .on = .middle, .index = 1 }, .y = .{ .on = .start, .index = 1 } },
    }, graph.edges[0].route);
    // The line to `c` shares the gap right of `a` with the one to `b`, on a track of its own.
    try testing.expectEqualDeep(&[_]P{
        .{ .x = .{ .on = .end, .index = 0 }, .y = .{ .on = .middle, .index = 0 } },
        .{ .x = .{ .on = gap, .index = 1, .track = 1 }, .y = .{ .on = .middle, .index = 0 } },
        .{ .x = .{ .on = gap, .index = 1, .track = 1 }, .y = .{ .on = gap, .index = 2 } },
        .{ .x = .{ .on = .middle, .index = 1 }, .y = .{ .on = gap, .index = 2 } },
        .{ .x = .{ .on = .middle, .index = 1 }, .y = .{ .on = .start, .index = 2 } },
    }, graph.edges[1].route);
    try testing.expectEqualDeep(&[_]P{
        .{ .x = .{ .on = .end, .index = 0 }, .y = .{ .on = .middle, .index = 4 } },
        .{ .x = .{ .on = .start, .index = 1 }, .y = .{ .on = .middle, .index = 4 } },
    }, graph.edges[2].route);
    try testing.expectEqualDeep(&[_]u32{ 0, 2, 0 }, graph.columnGaps);
    try testing.expectEqualDeep(&[_]u32{ 0, 1, 1, 0, 0, 0 }, graph.rowGaps);
}

test "the same issues in the same order give the same graph" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const shown = [_]t.Issue{
        issueOf("p", null, &.{"x"}),
        issueOf("s", "p", &.{}),
        issueOf("x", null, &.{"s"}),
        issueOf("y", null, &.{ "x", "p" }),
    };
    const named = [_]Named{ .{ .commits = &.{"c"} }, .{ .people = &.{"e"} }, .{ .issues = &.{"y"} }, .{} };
    const show: Show = .{ .commits = true, .people = true };
    try testing.expectEqualDeep(grid(a, &shown, &named, show), grid(a, &shown, &named, show));
}

test "what an issue names is read from its texts and its Fixed-By, each once" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const other_id = "c1000000-0000-4000-8000-000000000001";
    var one = issueOf("f0400000-0000-4000-8000-000000000040", null, &.{});
    one.shortId = "f040000";
    one.description = "Waits on #c100000 and #f040000, as @grace said in a1b2c3d4.\n\n```\n#c100000 @grace\n```";
    one.comments = &.{.{ .author = one.author, .text = "Again #c100000, and b2c3d4e5f6 by @Grace" }};
    one.fixedBy = "B2C3D4E5F6";
    var other = issueOf(other_id, null, &.{});
    other.shortId = "c100000";
    const commits = [_]t.CommitInfo{
        .{ .sha = "b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1", .summary = "", .pushed = true, .tags = &.{} },
        .{ .sha = "a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0", .summary = "", .pushed = true, .tags = &.{} },
    };
    const known: Known = .{
        .issues = &.{ one, other },
        .logins = &.{.{ .email = "grace@example.com", .login = "grace" }},
        .commits = &.{&commits},
    };
    const named = namedBy(a, one, known, &.{});
    try testing.expectEqualDeep(&[_][]const u8{other_id}, named.issues);
    try testing.expectEqualDeep(&[_][]const u8{ commits[0].sha, commits[1].sha }, named.commits);
    try testing.expectEqualDeep(&[_][]const u8{"grace@example.com"}, named.people);
    // A Fixed-By that names no commit the window knows stands as it is written.
    one.fixedBy = "0123abc";
    try testing.expectEqualStrings("0123abc", namedBy(a, one, known, &.{}).commits[0]);
    const graph = layOut(a, &.{ one, other }, known, &.{}, .{ .commits = true, .people = true });
    try expectEdges(a, graph, &.{
        "names " ++ "f0400000-0000-4000-8000-000000000040 " ++ other_id,
        "commit f0400000-0000-4000-8000-000000000040 0123abc",
        "commit f0400000-0000-4000-8000-000000000040 " ++ commits[1].sha,
        "commit f0400000-0000-4000-8000-000000000040 " ++ commits[0].sha,
        "person f0400000-0000-4000-8000-000000000040 grace@example.com",
    });
}

test "a commit whose message names issues stands beside the first, after what the issues' texts name" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var one = issueOf("a", null, &.{});
    one.fixedBy = "c0";
    const shown = [_]t.Issue{ one, issueOf("b", null, &.{"a"}), issueOf("u", null, &.{}) };
    const naming = [_]Naming{
        .{ .sha = "c2", .issues = &.{ "b", "a" } },
        .{ .sha = "c0", .issues = &.{"a"} },
        .{ .sha = "c3", .issues = &.{"x"} },
    };
    try testing.expectEqualDeep(&[_][]const u8{ "c0", "c2" }, namedBy(a, one, .{}, &naming).commits);
    const graph = layOut(a, &shown, .{}, &naming, .{ .commits = true });
    try expectEdges(a, graph, &.{ "blocks a b", "commit a c0", "commit a c2", "commit b c2" });
    try expectCell(graph, "c0", 1, 0);
    try expectCell(graph, "c2", 2, 0);
    // A commit relates no issue: the one it alone names stands apart, and the issues stand where
    // they stand without the commits.
    const without = layOut(a, &shown, .{}, &naming, .{});
    try testing.expectEqualDeep(without.nodes, graph.nodes[0..3]);
    try testing.expectEqual(without.notRelated, graph.notRelated);
    try expectCell(graph, "u", 0, 2);
}
