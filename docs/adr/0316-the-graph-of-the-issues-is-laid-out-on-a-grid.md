# The graph of the issues is laid out on a grid

## What a person sees

**What happens now.** The area Issues shows its issues as a list or as a board. What blocks
what, which issue is a part of which, and which commits and people an issue names are read
one issue at a time, in its detail.

**What GitHub Desktop and Tower do.** GitHub Desktop has no view of issues, and Tower has
none. The graph is a choice of GitDesk's own.

**What is decided.** View offers a third layout, **Graph**, beside List and Board. It
shows the issues the filter shows on a canvas that scrolls both ways, each issue a card in a
cell of a grid. The same issues in the same order give the same picture each time.

1. *Left to right is the order of the work.* An issue stands one column right of the
   rightmost issue that blocks it, so what blocks stands left of what it waits for, and the
   first column holds what waits for nothing. A sub-issue never stands left of its parent. A
   blocker that would point back, as where a sub-issue blocks its own parent, is drawn and
   moves nothing.
2. *A parent holds its sub-issues.* A parent's card stands on the first row of a frame, a
   rounded box under it holds its sub-issues, and a sub-issue that is a parent holds its own
   frame inside. A sub-issue takes the first row under its parent where its cells are free,
   so a chain of sub-issues that block each other stands on one row. There is no line for a
   sub-issue: the frame says it.
3. *Top to bottom is the list's order.* The issues that have no parent stand one under the
   other, each with its frame, in the order the list sorts them, and the sub-issues in a
   frame in that order too.
4. *What has no relation stands apart.* An issue with no parent, no sub-issue, no blocker,
   that blocks none, names no issue and is named by none stands under the rest, below the heading
   "Not related", in rows as wide as the widest frame and at least four cards, in the list's
   order.
5. *Commits and people stand beside who names them.* A commit an issue names, by its text or
   its Fixed-By, a commit whose message names the issue, and a person its text names
   (`@login`), stand once, on the row of the first
   issue that names them, in the first free cell right of it. Issues never move for them: Show
   Commits and Show People, in View, add and take away cells to the right alone. Both are off
   in a new window, and each is kept with the window as the layout is.
6. *Lines run between the cells,* across and down in the gaps of the grid, never through a
   card, each line on a track of its own where several share a gap. A line is told by its
   form, not by its colour alone:
   - *blocks:* a solid line with an arrow into the issue that waits;
   - *names:* a dashed line with an arrow into the issue named, where an issue's text names
     another that is neither its parent, nor its sub-issue, nor joined to it by a blocker;
   - *commit:* a dotted line, no arrow, to the commit;
   - *person:* a thin dotted line, no arrow, to the person.
   A legend in the corner of the canvas names the four.
7. *Hundreds of issues.* Selecting a card shows its lines strong and dims the rest; the
   filter, a milestone of the sidebar and Open or Closed narrow the graph as they narrow the
   list; a pinch zooms out to cards that show their short id and workflow state alone. The
   layout is made again only when the issues, the filter, the order or the commits named
   change, and takes a few milliseconds for 500 issues.
8. *What moves.* A change of the filter or the order lays the graph out again. An issue added
   takes its place, and the frames under it move down. The canvas keeps the card selected
   where it was on the screen.

**Why.** A grid keeps the picture still: a card moves only where its own relations or the
list's order change, which a layout by springs, where every card pushes every other, can't
promise. Columns by blockers read as a plan, frames by parents as the list's folders, and the
list's order keeps the graph and the list in step. Commits and people placed after the issues
leave the issues where they are whether they show or not.

**What it costs to undo.** Little. The layout is kept nowhere and made again from the issues;
what is kept is the window's choice of Graph and of the two Show items, which a GitDesk
without them reads as the list with both off. Another way to lay the graph out changes the
layout alone, behind the same model.

## The machine and the types

- `IssuesLayout` gains `graph`; the window keeps `showCommits` and `showPeople` beside its
  layout (`WindowIssuesLayout`), each changed by an action and a checked item of View.
- `src/app/issue_graph.zig` lays out, pure, from the issues the filter shows in the list's
  order, their parents and blockers, the references of their texts (`src/app/references.zig`)
  and their Fixed-By, and the two choices: a `t.IssueGraph` of
  - `nodes`, each an issue, a commit or a person by its id, with its column and row;
  - `frames`, each a parent's, by its first and last column and row and its depth;
  - `edges`, each of a kind (`blocks`, `names`, `commit`, `person`) from a node to a node,
    with its route: the points it turns at, each a cell's side or a gap and the track in it;
  - the count of columns, of rows, of tracks in each gap, and the row of "Not related".
  The core names no size: a shell gives a cell, a gap and a track their points.
- Columns are the longest path of the blockers shown, a node's column the greater of its
  parent's and one more than its blockers'; an edge that closes a cycle is routed and left
  out of the columns. Rows are packed first-fit within each frame.
- The window's model of the graph is made when the issues, the filter, the order, the commits
  named or the two choices change, and kept between events.

## Consequences

- To undo: remove `graph` and its two choices; the saved state that names them reads as the
  list.
- A blocker that is closed still sets a column while the filter shows it.
- A person or a commit named by issues of several frames stands in the first, and lines run
  to it across the frames between.
- [docs/ux/macos-conventions.md](../ux/macos-conventions.md) gets a section on a canvas of
  nodes before the shell draws it.

## Considered options

- **A layout by springs.** Refused: each change moves every card, and two runs need not agree.
- **Layers ordered to cross the fewest lines** (Sugiyama's method, rows chosen per column).
  Fewer crossings, but the sub-issues of a parent part, and one issue added can reorder every
  row.
- **A line for each sub-issue in place of a frame.** Refused: as many lines as there are
  sub-issues, and a parent's work no longer reads as one block.
- **Commits and people in lanes of their own,** a column of commits at the right and a row of
  people on top. Their order is simple, but each of their lines crosses the canvas.
- **Each shell lays the graph out.** Refused: the shells would differ, and no test of the core
  would hold the layout.
