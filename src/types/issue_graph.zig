//! The graph of the issues the area Issues shows, laid out on a grid, which
//! `src/app/issue_graph.zig` makes (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md).
//!
//! The grid has columns and rows of cells, each cell holding a card or nothing, and a gap between
//! each two columns and each two rows, before the first and after the last, in which the lines
//! run, each on a track of the gap. The core names no size: a shell gives a cell, a gap and a
//! track their points, a gap as many tracks as it holds, side by side, the first at the left or
//! at the top.

/// The issues, the commits and the people they name, each a card in a cell, the frames of the
/// parents, and the lines between the cards.
pub const IssueGraph = struct {
    /// The issues, each once, top to bottom and left to right, then the commits and the people,
    /// in the order they were placed.
    nodes: []const IssueGraphNode = &.{},
    /// The frames of the parents, each holding its sub-issues: each before the frames it holds.
    frames: []const IssueGraphFrame = &.{},
    /// The lines between the cards, those of the issues first: the blockers, then what a text
    /// names, then the commits, then the people.
    edges: []const IssueGraphEdge = &.{},
    columns: u32 = 0,
    rows: u32 = 0,
    /// The tracks of each gap between the columns, `columns + 1` of them: the gap before column 0
    /// first, the one after the last column last.
    columnGaps: []const u32 = &.{},
    /// The tracks of each gap between the rows, `rows + 1` of them, as `columnGaps`.
    rowGaps: []const u32 = &.{},
    /// The first row of the issues no relation joins, which stand under the heading "Not
    /// related"; null where there are none.
    notRelated: ?u32 = null,
};

/// What a card of the graph is.
pub const IssueGraphNodeKind = enum { issue, commit, person };

/// A card of the graph and its cell.
pub const IssueGraphNode = struct {
    kind: IssueGraphNodeKind,
    /// The issue's id, the commit's sha as the text names it, resolved where the window knows the
    /// commit, or the person's e-mail address.
    id: []const u8,
    column: u32,
    row: u32,
};

/// The rounded box of a parent: its card stands in its first column, on its first row, and its
/// sub-issues stand on the rows under it, each within the box.
pub const IssueGraphFrame = struct {
    /// The parent's place in `IssueGraph.nodes`.
    node: u32,
    firstColumn: u32,
    lastColumn: u32,
    firstRow: u32,
    lastRow: u32,
    /// How many frames hold it: 0 for the frame of an issue with no parent.
    depth: u32,
};

/// What a line of the graph says, which its form shows.
pub const IssueGraphEdgeKind = enum {
    /// An issue blocks another: a solid line with an arrow into the issue that waits.
    blocks,
    /// An issue's text names another: a dashed line with an arrow into the issue named.
    names,
    /// An issue names a commit, or the commit's message names the issue: a dotted line to the
    /// commit, with no arrow.
    commit,
    /// An issue's text names a person: a thin dotted line to the person, with no arrow.
    person,
};

/// A line between two cards, `from` and `to` their places in `IssueGraph.nodes`: of a blocker,
/// from the issue that blocks to the one that waits; of a commit, from the issue to the commit,
/// whichever names the other; else from the issue that names to what it names.
pub const IssueGraphEdge = struct {
    kind: IssueGraphEdgeKind,
    from: u32,
    to: u32,
    /// The points the line goes through, from `from`'s card to `to`'s, each the next across or
    /// down from the one before.
    route: []const IssueGraphPoint,
};

/// A point of a line, by where it is across and where it is down.
pub const IssueGraphPoint = struct {
    x: IssueGraphPlace,
    y: IssueGraphPlace,
};

/// A place across or down the grid: of a column or a row, its start, its middle or its end, a
/// cell's side or middle; or of a gap, a track of it.
pub const IssueGraphPlace = struct {
    on: IssueGraphOn,
    /// The column or the row; of a gap, the gap before the column or row of that number.
    index: u32,
    /// Of a gap, its track, from 0; 0 otherwise.
    track: u32 = 0,
};

/// Where in a column, a row or a gap a place is.
pub const IssueGraphOn = enum {
    /// The left side of a column, the top of a row.
    start,
    middle,
    /// The right side of a column, the bottom of a row.
    end,
    /// A track of the gap.
    gap,
};
