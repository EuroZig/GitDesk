# A route decides by the value of one variable it reads

## What a person sees

The person here is the one who writes a machine on uim: GitDesk's author today, the author of
the eBook reader planned on uim next, on macOS and on iOS.

**What happens now.** A case of a route names a condition, and a condition is a name: an enum
literal in the machine, and a public function of that name in `holds`. Where one decision picks
among the values of one enum, every value is a condition of its own. GitDesk's Back goes to the
place behind on the window's trail, of ten kinds, and Forward to the place ahead:

```zig
// The machine: twenty conditions, made from one list.
const trail_places = [_]struct { back: uim.def.Name, forward: uim.def.Name, show: uim.def.Name }{
    .{ .back = .backIsHistory, .forward = .forwardIsHistory, .show = .@"Op.ShowHistory" },
    .{ .back = .backIsCommit, .forward = .forwardIsCommit, .show = .@"Op.ShowCommit" },
    // … eight more
};
// .conditions = … ++ trailConditions(.back) ++ trailConditions(.forward)
// .routes = … trailRoute(.back), trailRoute(.forward)

// The conditions' file: twenty declarations, as Zig makes no declaration from a list.
pub const backIsHistory = trailIs(.history);
pub const backIsCommit = trailIs(.commit);
// … eight more
pub const forwardIsHistory = backIsHistory;
// … nine more
```

Each value is written three times: in the list, as a `back…` and a `forward…` name, and as a
declaration. Zig makes neither a declaration nor an enum literal from a string at compile time,
so no helper of the machine can write them for its author. The same holds, mixed with a
condition, for the area the sidebar selects: `areaIsHistory`, `areaIsStash`, `areaIsIssues` and
five more are each a function that compares the payload's area with one value, and some of them
also read whether the area is shown.

The eBook reader meets it at once. Its Back and Forward go to a place of the library, a book, a
chapter's notes or the search; a sidebar shows one pane of contents, bookmarks, notes or
search results; a book opens by its format, EPUB, PDF or comic; and on an iPhone a window of a
compact width shows a pane as a sheet, of a regular width beside the page. Each is a route that
picks by the value of one enum, and each value would be a condition, a name and a function.

**What other tools do.** There is no reference app for a library; comparable tools:

- XState names a guard by its type and passes it params: `guard: { type: 'isPlace', params:
  { place: 'history' } }`. One guard serves a family, and every place it stands carries its
  constant.
- Elm, Redux's reducers and SwiftUI decide on a value by `case` and `switch`, in the code of the
  app; the decision is not a declaration a tool can read.

**What is recommended.** A route may name one variable it reads, `on`: an enum, or an optional
of one. A case of it may name a value of that enum, `is`, and holds where the variable has that
value; it may also name a condition, `when`, which must hold too. A case of any route may still
name a condition alone, as now. The trail's routes, after:

```zig
const trail_places = [_]struct { place: uim.def.Name, show: uim.def.Name }{
    .{ .place = .history, .show = .@"Op.ShowHistory" },
    .{ .place = .commit, .show = .@"Op.ShowCommit" },
    // … eight more
};

// trailRoute(.back) gives, a case per place:
.{ .name = .@"Back.Route", .on = .window(.@"trail.back"), .cases = &.{
    .{ .is = .history, .do = .to(.@"Op.ShowHistory") },
    .{ .is = .commit, .do = .to(.@"Op.ShowCommit") },
    // …
}, .otherwise = .to(.@"Op.ShowChanges") },
```

No condition is declared for them, and the conditions' file holds none of them. The area's
route reads the area its payload put in the context, and a case that needs a fact more names it
as its `when`:

```zig
.{ .name = .@"Area.Route", .on = .param(.area), .cases = &.{
    .{ .when = .areaShown, .do = .stay },
    .{ .is = .history, .when = .showsBranch, .do = .to(.@"Op.ShowHistory") },
    .{ .is = .history, .do = .to(.HistoryView) },
    .{ .is = .stash, .when = .hasStash, .do = .to(.@"Op.ShowStash") },
    .{ .is = .issues, .when = .showIssues, .do = .to(.@"Op.ShowIssues") },
    // …
}, .otherwise = .to(.ChangesView) },
```

`showsBranch`, `hasStash` and `showIssues` are conditions of one `bool`, declared with `.is` and
no function. The reader's pane is the same shape: `.on = .param(.pane)`, a case per pane, and
`.when = .bookOpen` on the search's.

**Why.** A family of conditions that differ by a value is a decision on that value, and the
route is where the machine decides. Written there, the value is named once, where it leads; the
library checks it against the variable's enum, and works out which cases can be taken, as it
does for a condition that reads an enum. Nothing else of the machine changes: a condition is
still a name with a function, an action's `when` still names one, and a case that names a
condition alone is written as now.

**What it costs to undo.** Little, and only in source. A route by a value is a declaration of a
machine: undone, each case's `is` becomes a condition again, as GitDesk writes them now. Nothing
is kept on disk, the C ABI and the header don't change, a log's format doesn't change, and no
world of the simulator implements anything for it. What uim's routes take is wider, so the
library keeps the feature once machines use it, as it keeps any.

## The library

- **The format** (`src/def.zig`, the format's sections 4 and 6). `Route` gets `on: ?Read =
  null`. `Case.when` becomes `?Name = null`, and `Case` gets `is: ?Name = null`. A case with `is`
  holds where the route's variable has that value and its `when`, where it names one, holds. A
  machine written today compiles unchanged: `.when = .x` fills an optional as it fills a name.
- **The checks** (`src/check.zig`) refuse: `is` in a route that names no `on`; an `on` that is
  no exhaustive enum or optional of one, or that a route can't read (as a condition of a route
  can't); a value that is no field of the enum; a case with neither `is` nor `when`. A variable
  that may be null holds for no `is`: its null takes a case of `when` alone, or `otherwise`.
- **The compile** (`src/compile.zig`): `routeCase` compares the variable's value with the
  case's, then asks the `when`; `waysOf` counts `on` among the variables it tries, so a case no
  value reaches is not taken, and a route whose cases cover every value of a variable that is
  never null takes no `otherwise`. `M.Variable` lists the `on` of each route beside what the
  conditions read. `caseOf(route, case)` gives the case's condition where it names one, null
  for a case of a value alone.
- **What the simulation and the debug tools list.** The machine's conditions, `M.Condition`,
  hold no condition for a value: GitDesk's lose the twenty of the trail and the eight of the
  area. The outline's `Guard` (`src/outline.zig`) gets a case for a value, with the variable,
  the value and the condition where the case names one too, which the machine's page and
  GitDesk's debug window draw as "when trail.back is history". The explorer reads the `on` of a
  route, where it has few values, as one more input whose combinations it counts as new, as it
  reads the variables of a condition.
- **The header and the C ABI:** no change. Routes and conditions don't cross it; the reasons do,
  and a case of a value names none.
- **A log:** no change of its format. A log names its machine by the digest, which hashes the
  names of the conditions and of the variables: GitDesk's digest changes, and a log recorded
  before is refused, as after any change of its machine. The digest hashes the `on` and the
  `is` of each route where some route names an `on`, so that a machine with none keeps its
  digest.
- **What the fast tests count.** The simulator has a point for each case of a route and one for
  its `otherwise`, by their places, whatever a case names: Back and Forward keep eleven points
  each, and the area's route its nine and its `otherwise`. No point is a condition's, so the
  coverage counts the same; GitDesk's journeys and its maker's `never` need no change.

What the recommendation relies on of Zig, that cases are made at compile time from a list of
enum literals, each checked against the variable's enum, decided at run time by comparing with
the variable's value, and their ways worked out at compile time over every value and null, is
tried in uim's
[test/value_route_spike_test.zig](https://github.com/EuroZig/uim/blob/main/test/value_route_spike_test.zig),
on a route and a window of its own.

## Consequences

- To undo: each case of a value is written as a condition and its function again; nothing on
  disk, in the C ABI or in a log's format changes either way.
- GitDesk's `trail_places` holds a place and its operation; `trailConditions` and the twenty
  declarations in `src/machine/conditions.zig` go. The area's route loses eight conditions and
  their functions, and gains a condition of one `bool` for each fact a case reads beside the
  area, where the machine has none of it.
- A family in an action's `when`, as an item available unless its pane is shown, is still a
  condition per value. An action stands in one place and asks one question; a family arises
  where one decision picks among values, which is a route.
- A route decides by one variable. One that picks by two, as the area and whether it is shown,
  names the second in its cases' `when`.

## Considered options

- **Leave it as it is.** The library is unchanged, and an app writes a condition, a name and a
  function per value, as GitDesk does. Refused: it is the shape of every route that picks by an
  enum, and the reader has several on its first screen; an author writes three times what the
  machine could say once, and a function per value that the library could compare for them.
- **A condition that takes a constant beside what it reads,** as a case's `params` add
  constants to the context, and as XState's guards take params: `.{ .name = .backIs, .reads =
  &.{.window(.@"trail.back")}, .takes = t.TrailPlace }`, named where it stands with its
  constant, `.{ .when = .backIs, .with = .of(.history), … }`. Refused: every place that names a
  condition, an action's `when`, a `requires`, an `opens`, a case, a task, a source and a
  relation, takes a constant beside it; the trials at compile time, the reasons in a view, the
  outline's guard and the relations are keyed by a condition and its constant; and Back and
  Forward read two variables, so they stay two conditions, and the area's guards, each reading
  another fact, stay a condition each. It is the wider change and removes less.
- **A condition of many values:** its function returns an enum, and a route's `on` names it.
  It decides by a value computed from several variables. Refused for now: what a route decides
  by is a value of the model, which the live state, a window's state, a param or a projection
  already offers, and a condition that returns an enum is a third kind of condition beside one
  of a `bool` and one with reasons. It can be added later without changing what `on` writes now.
- **A route of values alone,** whose cases name a value and no condition. Simpler to check, and
  the trail needs no more; refused, as the area's route and the reader's search pane mix a value
  with a fact, and would stay conditions per value.
- **Names made from a list,** a family declared once that the library names `backIs.history`
  and so on. Refused: Zig makes no enum literal from a string, so a machine could only name them
  by strings, and a name of the machine is an enum literal everywhere else.
