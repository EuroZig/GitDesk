# The debug window

`gitdesk-debug` is a program of its own, drawn with [dvui](https://github.com/david-vanderson/dvui),
that shows the log of a session as it grows
([ADR 0314](adr/0314-the-debug-tools-list-the-machine-once-and-follow-the-log.md)). It is for the
one who builds GitDesk, not a feature of the app: it runs beside GitDesk in its own process, and
the app links nothing of it.

```bash
zig build debug -- session.log
```

## What it reads

The log is the one a shell writes where `GITDESK_RECORD` names a file (uim's
docs/architecture.md, section 5.2), a line as each message is done. A few times a second the
window looks at the file's size (`look_every_us`), reads what was appended, and hands the text to
`uim.Follow`, which replays each whole line on an app core of its own, made from the log's
settings as `tools/replay.zig` makes it, with a probe and a recorder set. A line still being
written waits for the next look. Each message replayed is a step: the message, the ways the
machine went for it, the windows with their views after it, the effects it handed out with their
requests, the runs of sources it turned on and off, the live state after it, and, once its result
arrives, each effect's outcome. Values are JSON, as the log writes them.

The window waits for a file that isn't there yet. It reads no more of one whose check of a line
differs, whose line holds no message of the machine, or that was recorded on another machine,
and its header says which, at which message and, for another machine, the two digests.

## What it draws

- **The header:** the file, the build the log names, how many messages and effects there are,
  and whether it follows the file, waits for it, or stopped.
- **The timeline:** a row for each message, its place, its kind, its window, what it names (the
  action sent, the fields edited, the effect a result reports on with its outcome, the
  notification a source posts, the task started) and the event it led to; a message whose check
  differs is marked. Only the rows in view are drawn, and the list stays at its last row while it
  is scrolled to it.
- **The message opened,** the last one until a row is clicked: the message as a tree, the ways,
  each at the node of the outline it is at, the effects with their requests, outcomes and the
  time between the line that handed each out and the line of its result, as the window read
  them, the effect a result reports on, the runs, the windows with their views, params and state,
  and the state after it as a tree.
- **The outline** in the second pane: each kind of window, view, route, operation, effect, task
  and source of `uim.Outline`, under a heading of its kind, with the edges into and out of it.
  The views a window shows after the message opened are marked, and each node a way of that
  message went through; a box shows the marked nodes alone.

## Files

The drawing is written against `uim.Follow` and `uim.Outline` alone, each file a function of the
compiled machine `M`; `main.zig` is the one that names GitDesk.

- `debug/main.zig`: the program: its argument, dvui's app, and the maker of GitDesk's app core
  and runtime each replay runs on
- `debug/window.zig`: the window: the file read as it grows, the header and the panes
- `debug/timeline.zig`: the timeline, and `Rows`, the list that draws only the rows in view
- `debug/step.zig`: the message opened, and a JSON value as a tree
- `debug/outline.zig`: the outline with its marks

Its layer is `debug` (`tools/layers.zig`): it imports uim, the app core and dvui, and nothing
imports it. dvui and SDL3 are lazy dependencies: only `zig build debug` fetches them, by running
the build again with `-Ddvui`.
