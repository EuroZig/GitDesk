# The debug tools list a machine once, and follow the log a running app writes

## What a person sees

The person here is the one who builds on uim or on GitDesk.

**What happens now.** What a machine holds is read in its source: GitDesk's views and
operations are a file each in `src/machine/views/` and `src/machine/operations/`, some hundreds
of names, and where an action leads is a target in one file that names a route in another. Where
a running GitDesk went is seen afterwards, if at all: a session started with `GITDESK_RECORD`
writes its log, and `zig build replay -- <log>` says where it ended. Nothing shows, while the
app runs, which view each window shows, which route an action took, which effects a call handed
to its executors and what they returned.

**What GitHub Desktop and Tower do.** Neither has such a tool; this is a tool for the one who
builds GitDesk, not a feature of the app. Comparable tools of other libraries:

- Elm's debugger records the messages of a program and computes each state again by replaying
  them; it imports a history and refuses one of another program. GitDesk's log is that history,
  and its digest that refusal.
- Redux DevTools is told each action and the state after it, and travels back in time by
  replaying the actions from the start.
- XState has two tools: Stately's visualiser draws a machine from its declaration, and its
  inspector (`@statelyai/inspect`) is sent each event and snapshot of a running actor over a
  WebSocket or `postMessage`.

**What is recommended.**

- `zig build machine-page` writes `zig-out/doc/machine.html`: one page with every kind of window,
  view, route, operation, task and source of the machine, each with what leads to it and where
  it leads, as links. A view lists its actions with their conditions and targets; a route its
  cases; an operation its mode, its effects, its `then` and its error routes. uim's own build
  writes the page of its example machine.
- `zig build debug` starts GitDesk with its log on and, beside it, a window drawn with dvui that
  follows it. Each message the core handles is a row as it happens: an action sent, an edit, an
  effect's result, a post of a source. A row opens to the routes the message took, the views each
  window shows after it, the effects it handed to executors with their requests, and, once it
  arrives, what each returned. The live state after the message is shown as a tree. A row
  clicked shows the state as it was then. The window's other pane is the machine's outline, the
  views shown and the last way taken marked. The debug window also opens a log from a bug report,
  read whole.
- The debug window costs the app nothing when it is not open: a log is off unless the shell is
  asked for one, as now.

**Why.** Both tools read one list of the machine that uim makes from the machine's declaration,
so a page and a window can't disagree about what the machine holds. The debug window computes
what it shows by replaying the log on GitDesk's own app core in its own process, as the replay
does now: the running app writes nothing it does not write today, the log stays the one format
of a session, and every check of each line says at once where the window's replay and the app
went separate ways.

**What it costs to undo.** Nothing of the app, the C ABI, the settings a shell passes or the
log's format changes, in either direction. Undoing the window deletes a program and its build
step; undoing the page deletes a build step and a program of uim. What uim keeps, the list of a
machine and the following of a log, are public parts of the library, removed as any other.

## What it starts from

- **A machine already lists itself at compile time.** `M.machine` (uim's `src/machine.zig`,
  `Tables`) holds the kinds of windows, views, routes, operations, effects, tasks and sources,
  each by its index, with the enums of the compiled machine naming them, and
  `machine.targetsOf(&M.machine)` lists every target with where it stands (`Placed`: the start,
  an action's `do` or `then`, a `requires`, a case of a route, an operation's `then` and each
  error route). It is indexed for the runtime, and no tool reads it as a whole.
- **uim has one generator, `uim-gen`** (`src/gen_main.zig`), which `addMachineHeader` of uim's
  `build.zig` compiles with the machine for the host and runs at build time to write the C
  header, with the doc comments `uim.docs` reads from the source.
- **The runtime tells two listeners what it does.** The `recorder` (`Runtime.Recorder`) is told
  each message it receives, `heard`, and what it led to, `led`: the event, the calls that asked
  for an effect with their requests, the runs of sources turned on and off. The `probe`
  (`Runtime.Probe`) is told each way the machine goes that no event shows (`Runtime.Way`): each
  case of a route and its `otherwise`, each error route with the error, each call made and ended,
  each window opened and closed, each question asked and answered, each run on and off. A host
  and the C ABI set no probe; the simulator does.
- **The log is the recorder's text** (`uim.MessageLog`, uim's docs/architecture.md, section
  5.2): JSON lines, the first naming the machine's digest, the build and the settings, each
  after it a message with the hashes of what it led to. A result of an effect is a message of its
  own (`resolve`, with the call's id and the step), and so is a progress report. Through the C ABI
  a shell asks for it with `gd_record`; the macOS shell writes it to the file `GITDESK_RECORD`
  names, each line flushed as its message is done. `MessageLog(M).Reader` reads a whole text, and
  `cutOff()` the part of a line still being written; `replaying(rt)` hands each message to a
  fresh runtime and compares each check.
- **GitDesk replays a log on its app core** (`tools/replay.zig`): it makes the app core from the
  log's settings, runs no effect and needs no git.
- **dvui is not yet a dependency.** ADR 0290 makes it the toolkit of the shell of Windows and
  Linux, and its spike (5d7105a) is the first issue of the milestone Linux, which comes after
  Debug tools. `~/repos/dvui` is on dvui's `main` of Zig 0.16.0; dvui's `main` upstream needs
  Zig 0.17.0, and the branch `0.17.x-apple-build-fix` of the fork holds a fix for macOS on 0.17.

## Decision

### 1. One list of a machine, in uim, for both tools

- **uim gets `uim.Outline(M)`** (`src/outline.zig`), made at compile time from `M.machine`
  and `machine.targetsOf`: each kind of window, view, route, operation, effect, task and source
  by its name, and each target as an edge from its place to what it leads to, with the condition
  that guards it where one does (an action's `when`, a case of a route), and for each node the
  edges that lead to it. It holds names and indices alone, no type and no value, and reads
  nothing at run time.
- **The page is written by a second generator of uim, `uim-page`,** built and run as `uim-gen`
  is: `addMachinePage(b, uim_dep, name, machine_file, imports)` of uim's `build.zig` returns the
  page, one HTML file with its style inline and no script from elsewhere. A node is a section with
  an anchor, its edges links to the anchors of their ends. It draws no graph of the whole
  machine: a machine of hundreds of nodes drawn so can't be read, and a layout would need a
  program such as Graphviz.
- **The debug window reads the same outline,** compiled with the machine, to name a way the probe
  tells and to mark the views shown.

### 2. The running app reports through the log; the debug window replays it with a probe

- **The running app reports what it does today, its log.** No hook, no field of the settings and
  no executor is added to the core or to the C ABI: what a message led to beyond the log's hashes,
  the routes it took and the state after it, is computed again where it is shown.
- **uim gets `uim.Follow(M)`** (`src/follow.zig`), general to every machine: a replay of a log
  that grows. Its `Reader` takes the text again as it grows (`Reader.more(text)`, the same start
  with more after it). For each whole line it replays the message on a fresh runtime of its own
  with a probe and a recorder set, and keeps a step: the message, the ways the probe told, the
  windows with their stacks after it, the effects it handed out, each with its request, the runs
  of sources turned on and off, the live state after it, and the part whose check differs, if one
  does. A `resolve` or a `progress` is put beside the effect it reports on, by the call's id and
  the step. What a step keeps is copied out as names and JSON, as the log writes values
  (`message_log.writeValue`), so it outlives the message. `Follow(M).at(k)` replays to message `k`
  on a second runtime, for a state that was.
- **The app core the replay runs on is the project's,** made from the log's settings as
  `tools/replay.zig` makes it: a project hands `Follow` the function that makes it.
- **A replay that differs stops,** as the replay does, and the window says at which message and
  in which part, and which build recorded the log beside the one that replays it.

### 3. The debug window is a program of its own that follows the log file

- **It is a dvui program, `gitdesk-debug`,** that opens a log file, reads what is in it, and
  follows it as it grows. It runs in a process of its own beside GitDesk, so a crash of the one
  doesn't end the other, and the AppKit shell's main thread never shares a loop with SDL's.
- **What it follows is the file the shell writes,** in the format that exists. A shell that
  records writes each line as its message is done, so the window is behind the app by the time a
  line takes to reach the file and the next look of the window at the file's size, a few times a
  second.
- **It is turned on as recording is now,** by the shell's `GITDESK_RECORD`: the macOS shell reads
  it, and the dvui shell will. `zig build debug` builds the app and the window from the same
  tree, starts the app with `GITDESK_RECORD` set to a file in the build's cache, and starts the
  window on that file; the window waits for the file to appear. Started on a log with
  `zig build debug -- <log file>`, it reads that log and starts no app.
- **It costs nothing when off:** without a recorder a runtime costs what it costs with none (uim's
  docs/architecture.md, section 5.2), and the app links nothing of the window.
- **The drawing is general, and lives in GitDesk for now.** It is written against `uim.Follow`
  and `uim.Outline` alone, with GitDesk's names in the one file that instantiates them with
  GitDesk's machine and app core, in `debug/`, a new area with the label `debug`. It moves to uim,
  as a module with dvui as a lazy dependency, when a second app on uim wants it.

### 4. What of dvui it waits for

- **The debug window needs of dvui:** its `main` building on Zig 0.17.1 with SDL3, one window on
  macOS, text, a tree, a scrolled list of thousands of rows drawing those in view, and a split
  pane. It needs no view of the core through the C ABI, no second OS window, no script driving it
  and no AccessKit.
- **What the window needs is cut out of the spike into this milestone.** Debug tools comes
  before Linux, and the spike's first point and its list of ten thousand rows are what the
  window needs: a step of its own (S below) brings dvui's `main` onto Zig 0.17.1 with SDL3 as a
  lazy dependency, pinned in `build.zig.zon`, and shows one window on macOS scrolling ten thousand
  rows, drawing those in view. The rest of 5d7105a stays in Linux and waits for that step: a view
  of the core through the C ABI, two OS windows on one core, a script that drives it and writes
  its window as a PNG, AccessKit, and all of it on Linux. Only the step that draws the window
  waits for S; the outline, the page and the following do not touch dvui.

## Consequences

- To undo: delete `debug/`, the steps `debug` and `machine-page` of GitDesk's `build.zig`, and,
  in uim, `uim-page`, `addMachinePage`, `src/follow.zig` and `src/outline.zig` with their tests.
  Nothing of the core, the C ABI, the settings a shell passes or the log's format changes either
  way.
- The window shows what the replay computes, not what the app holds. Where the two differ, the
  check of the line says so at that message, which also makes the window a live check that the
  session replays, every message, as it is used.
- The window and the app must be of the same machine: a log of another digest is refused, as
  the replay refuses it, so an installed GitDesk of another commit can't be followed by a window
  built now. `zig build debug` builds both from one tree.
- The log holds no time. The window stamps each line with the time it read it, and the time an
  effect took is the time between the line that handed it out and the line of its result, as the
  window read them.
- The window shows an effect's request and its outcome, not what its executor did inside: the
  command line of git, its output, its time. That is the executors' and is in no log; it is a gap
  left for later.
- The window holds a second app core with the app's model, replayed, and keeps each step's JSON;
  a session of many thousands of messages costs it memory in proportion.
- A value the log writes as `logged(x)`, a `uim.Secret` among them, is shown as the log holds it.
- uim gets two public parts, `Outline` and `Follow`, and a second generator beside `uim-gen`.
  uim's suite runs their tests; uim takes no dependency on dvui.

## Considered options

- **The running core sends what it does over a socket or a pipe,** through an executor, as
  XState's inspector is sent its events: each message, each way, the state after it, each
  effect. It shows what the app holds, with no replay. It is a second format of a session beside
  the log, a field of the settings to turn it on and a way of the probe through the C ABI, each
  hard to undo, for what a replay of the log computes.
- **The debug window in the app's process.** No file between them, and the window reads the
  runtime itself. On macOS the AppKit shell and SDL would share one main thread and one run
  loop, the app would link dvui and SDL, and a fault of the window would end the app.
- **The log grows: each line also holds the ways taken and the state after it.** The window would
  read with no replay, at the cost of a change to the log's format, which is hard to undo, and of
  logs many times larger in every session that records, for what a replay computes.
- **A general hook `onTrace` of uim's runtime,** told the ways and the state of a running app,
  beside the recorder and the probe. A third listener for what the two tell.
- **Each tool reads `M.machine` and `targetsOf` itself.** Two readers of indexed tables, each
  turning targets into names, which can come to disagree.
- **The page holds the outline as JSON and draws it with a script,** and the window reads the
  JSON. A format of the outline, read by two programs that are compiled with the machine anyway.
- **The page draws the machine as one graph,** as Stately's visualiser draws a statechart. Not
  readable at GitDesk's size, and a layout program as a dependency of the build.
- **The drawing of the window in uim from the start,** as a module with dvui as a lazy
  dependency. The second app gets it at once; uim takes a dependency on a toolkit and pins a
  commit of dvui that GitDesk also pins for its shell, both moved at each update of dvui, before
  any second app exists.
- **The window waits for the whole spike 5d7105a.** It would wait for points it doesn't use,
  AccessKit and a second OS window among them, of a milestone that comes after this one.

## Steps

The milestone's two issues are parents: c0389d6 of the page, 6fe84d8 of the window. Each step
below is a sub-issue of the one named, in the milestone Debug tools. The debug window's steps
have the area label `debug`.

### Under c0389d6, the page

1. **uim lists a machine as an outline** (`uim`). Files: `src/outline.zig` (new), `src/root.zig`,
   `test/outline_test.zig` (new), `build.zig`, `docs/architecture.md` (a paragraph),
   `README.md`. Done when the outline of each machine of uim's `test/` has a node for every value
   of each enum of the machine and an edge for every target `targetsOf` lists, each once, with
   its condition, and uim's suite passes.
2. **uim writes a machine as an HTML page** (`uim`). Files: `src/page.zig` (new),
   `src/page_main.zig` (new, `uim-page`), `build.zig` (`addMachinePage`, a step that writes the
   page of the example machine), `test/page_test.zig` (new), `docs/architecture.md`, `README.md`.
   Done when uim's build writes the example's page, a test finds an anchor for every node and a
   link for every edge of the outline with names escaped, and uim's suite passes. Blocked by 1.
3. **GitDesk's build writes its machine's page** (`core`, `sonnet`). Files: `build.zig.zon` (the
   new commit of uim), `build.zig` (the step `machine-page`), `README.md`, `docs/architecture.md`.
   Done when `zig build machine-page` writes `zig-out/doc/machine.html` for GitDesk's machine and
   the fast tests pass. Blocked by 2. Its commit closes c0389d6.

### Under 6fe84d8, what of dvui the window needs

- **S. dvui draws a window of ten thousand rows on Zig 0.17.1 on macOS** (`debug`). Files:
  `build.zig.zon` (dvui's commit, with SDL3, lazy), `build.zig` (a step `dvui-spike`),
  `debug/spike.zig` (new), and in `~/repos/dvui` what its `main` needs for Zig 0.17.1 on macOS
  (skill `uim-change`). Done when `zig build dvui-spike` opens one window on macOS that scrolls a
  list of ten thousand rows, drawing those in view, `zig build` without it fetches no dvui, and
  the fast tests pass. Blocks 6 and 5d7105a. A point that fails is put to the user.

### Under 6fe84d8, the window

4. **uim follows a log as it grows** (`uim`). Files: `src/message_log.zig` (`Reader.more`),
   `src/follow.zig` (new), `src/root.zig`, `test/follow_test.zig` (new), `build.zig`,
   `docs/architecture.md` (section 5.2), `README.md`. Done when a test follows a log the
   simulator records, handed to it a part of a line at a time, and each step holds the ways, the
   effects with the outcome of each, the runs and the state the session had; a log whose line
   differs stops at it, naming the part; `at(k)` reaches the state of message `k`; and uim's suite
   passes. Not blocked by 1.
5. **GitDesk follows its own logs** (`tests`). Files: `build.zig.zon` (the new commit of uim),
   `test/follow_test.zig` (new), `build.zig` (in `test-fast`), `docs/architecture-testing.md`.
   Done when the fast tests record sessions of GitDesk's journeys as logs in memory
   (`uim.MessageLog` as the runtime's recorder), follow each a line at a time, and each step's
   effects and their outcomes are those of the journey. Blocked by 4.
6. **The debug window draws a log as it is followed** (`debug`). Files: `debug/main.zig`,
   `debug/window.zig`, `debug/timeline.zig`, `debug/step.zig`, `debug/outline.zig` (new),
   `build.zig` (the executable `gitdesk-debug`, with dvui as the dvui shell pins it),
   `tools/layers.zig` (the layer `debug`: it imports uim, the app core and dvui, and nothing
   imports it), `docs/architecture-debug.md` (new), `docs/architecture.md` (its link),
   `README.md`. Done when `zig build debug -- <log file>` opens a window that lists the log's
   messages, follows the file as a test appends to it, shows a message's ways, effects, outcomes
   and state, and the outline with the views shown marked, and the fast tests pass. Blocked by 1,
   4, S; `debug/spike.zig` goes.
7. **The debug window acts** (`debug`). Files: `debug/timeline.zig`, `debug/step.zig`,
   `debug/outline.zig`, `docs/architecture-debug.md`. Done when a row clicked shows the state as it
   was at that message (`at(k)`), the rows are filtered by window and by kind of message, an edge
   of the outline lists the messages that took it, and a replay that differs is shown at its
   message with the two builds. Blocked by 6.
8. **`zig build debug` opens the window beside a running GitDesk** (`debug`). Files: `build.zig`
   (the step starts the app with `GITDESK_RECORD` set to a file of the cache, and the window on
   it), `debug/main.zig` (waits for the file), `docs/architecture-debug.md`,
   `docs/manual-checks.md` (the window follows an app a person uses), `README.md`. Done when
   `zig build debug` starts GitDesk and the window, and the window follows the app's machine as
   it is used. Blocked by 7. Its commit closes 6fe84d8.

Left as a gap after it: an executor's own doings, git's command line, output and time, are in no
log, so the window can't show them (`executors`).
