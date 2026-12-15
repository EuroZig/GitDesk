# The debug window

`gitdesk-debug` is a program of its own, drawn with [dvui](https://github.com/david-vanderson/dvui),
that shows the log of a session as it grows
([ADR 0314](adr/0314-the-debug-tools-list-the-machine-once-and-follow-the-log.md)). It is for the
one who builds GitDesk, not a feature of the app: it runs beside GitDesk in its own process, and
the app links nothing of it.

```bash
zig build debug
zig build debug -- session.log
```

## How it starts

`zig build debug` builds the app and the window from the same tree, so the window replays the
log on the machine that wrote it. Without a log file, the window starts GitDesk, the program
`zig build run` starts, with its own environment and `GITDESK_RECORD` set to a new file in the
folder `debug` of the build's cache, named by the time in UTC, and follows that file, which the
app makes as it starts; the path is printed. The app is not held to the window otherwise:
quitting either leaves the other running, and the log stays in the cache. Given a log file,
`zig build debug -- session.log` reads that and starts no app.

The arguments after `--` are known only as the step runs, not as the build is configured, so the
window decides which of the two it does: the step hands it GitDesk's program and the folder as
`--app <program> --logs <folder>`, and the log file where one is given. Where no shell is built,
as off macOS, the step hands it neither, and a log file is needed.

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

- **The header:** the file, the build the log names beside the one that replays it, how many
  messages and effects there are, and whether it follows the file, waits for it, or stopped. Where
  a message's check differs, it says which and in which part, and a click opens that message.
- **The timeline:** a row for each message, its place, its kind, its window, what it names (the
  action sent, the fields edited, the effect a result reports on with its outcome, the
  notification a source posts, the task started) and the event it led to; a message whose check
  differs is marked. Above the rows, a menu of the windows the log's messages are of shows the
  rows of one window, of the app alone, or of each, and a box for each kind of message the log
  holds leaves that kind out. Only the rows in view are drawn, and the list stays at its last row
  while it is scrolled to it.
- **The message opened,** the last one until a row is clicked: the message as a tree, the ways,
  each at the node of the outline it is at, the effects with their requests, outcomes and the
  time between the line that handed each out and the line of its result, as the window read
  them, the effect a result reports on, the runs, the windows with their views, params and state,
  and the state after it as a tree. A row clicked shows the message as it was: the log replayed
  again up to it on a second runtime (`Follow.at`), once for each message opened, whose windows
  with the params and the error of each view, calls in flight, quit, error of the app and state
  are read from it; a state that differs from the one kept as the log was first replayed is shown
  beside it. A node a way is at opens it in the outline, and the message an effect's result came
  in, or the one that handed out the effect a result reports on, opens that message.
- **A message whose check differs** says in which part, the event, the effects or the runs of
  sources, where what this replay led to in that part is shown (the log holds a hash of what the
  app led to), and the build that recorded the log beside the one that replays it, as
  `zig build replay` says them: the same build is a fault, another may lead the message otherwise.
- **The outline** in the second pane: each kind of window, view, route, operation, effect, task
  and source of `uim.Outline`, under a heading of its kind, with the edges into and out of it.
  The views a window shows after the message opened are marked, and each node a way of that
  message went through; a box shows the marked nodes alone. A node clicked is opened below the
  list: its edges out and in, each with where it stands, where it leads and what guards it, and
  the messages that took it, as the ways each step keeps name their edge (a case of a route, its
  `otherwise`, an error route); the edge the message opened took is marked, and a message clicked
  is opened.

## Files

The drawing is written against `uim.Follow` and `uim.Outline` alone, each file a function of the
compiled machine `M`; `main.zig` is the one that names GitDesk.

- `debug/main.zig`: the program: its arguments, the app it starts on a new log, dvui's app,
  GitDesk's build, and the maker of GitDesk's app core and runtime each replay runs on
- `debug/window.zig`: the window: the file read as it grows, the header and the panes, and what
  a click in one pane opens in another
- `debug/timeline.zig`: the timeline with its filters, and `Rows`, the list that draws only the
  rows in view
- `debug/step.zig`: the message opened, as it was (`Past`), a check that differs with the two
  builds, and a JSON value as a tree
- `debug/outline.zig`: the outline with its marks, and the node opened with its edges and the
  messages that took each

Its layer is `debug` (`tools/layers.zig`): it imports uim, the app core, the build's name and
dvui, and nothing imports it. dvui and SDL3 are lazy dependencies: only `zig build debug` fetches them, by running
the build again with `-Ddvui`.
