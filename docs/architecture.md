# GitDesk architecture: pure core, injected IO, thin shells

GitDesk has three layers: a Zig core with all logic, IO that is injected into it, and two thin
shells (AppKit on macOS, dvui on Windows and Linux). The part that drives the UI is a **reusable library**, the
UI machine library [uim](https://github.com/EuroZig/uim), a repository of its own, which
`build.zig.zon` fetches by URL and hash; GitDesk is its first user.

The library's architecture is described in
[uim's docs/architecture.md](https://github.com/EuroZig/uim/blob/main/docs/architecture.md): the
layers, the message cycle, executors, threads, the host, the C ABI, operation modes, cancelling
and long lists. This document says how GitDesk uses it. Its sections have the same numbers as the
library's, and each one assumes the library's section.

Section 1 is below. Each other section is a file of its own, to be read for work on its area:

- [2. The message cycle](architecture-message-cycle.md): the steps of an operation, the status
  after it, what follows a failed step, and the start
- [3. Executors and routing](architecture-executors.md): `src/exec/`, what each executor runs
  in git, and how a failure is reported
- [4. Where state lives](architecture-state.md): each kind of state, from the repository's
  facts and the selection to the values of a form, and which layer owns it
- [5. Testing](architecture-testing.md): the levels of the tests in `test/`, from the layers
  to the shell and the replay, and what each one checks
- [5.1 Simulation testing](architecture-simulation.md): the simulation's world, with its fake
  git, its invariants, its time and its sources
- [6. Threads, the core actor and the C ABI](architecture-core-abi.md): `src/core.zig`, with
  the project, the sources, how calls on one subject are ordered, and the C ABI
- [6.6 The macOS shell](architecture-macos-shell.md): `shells/macos`, with its build, bridge,
  views, words, quitting and recording
- [7. Calls beside the user, cancelling, typed steps and long lists](architecture-operations.md):
  operation modes and tasks, progress, typed results, the pages of long lists, and times
- [The debug window](architecture-debug.md): `debug/`, the program on dvui that follows the log
  of a session as it grows and replays it on the app core

Beside these documents:

- [uim's docs/ui-machine-format.md](https://github.com/EuroZig/uim/blob/main/docs/ui-machine-format.md):
  The machine format
- [src/machine.zig](../src/machine.zig): GitDesk's machine, with each condition and the values
  of the live state, the view or the params it reads, the relations among them, conditions that
  always hold of a window's state, which the simulation holds
  ([ADR 0284](adr/0284-a-machine-says-how-values-of-its-state-go-together.md)), and routes
  that pick by the value of one variable, as Back and Forward by the place of the trail and
  `Area.Route` by the area, with no condition per value
  ([ADR 0320](adr/0320-a-route-decides-by-the-value-of-one-variable.md)), which puts
  together the views and the
  operations of each area, a file each in [src/machine/views/](../src/machine/views/) and
  [src/machine/operations/](../src/machine/operations/);
  [src/machine/conditions.zig](../src/machine/conditions.zig) the functions of its conditions
  and [src/machine/kept.zig](../src/machine/kept.zig) what a call keeps, each a function of the
  machine compiled, which the library hands in (`holds_of`, `keeps_of`);
  [src/machine/running.zig](../src/machine/running.zig) which effects a stop kills and which
  may ask, which the executors and the fake git both follow; and
  [src/types.zig](../src/types.zig) its types, which names those of a file each by role in
  [src/types/](../src/types/): what git's status says, the settings, the fields of the forms,
  the params and payloads, diffs, the requests and results of the effects, the live state and the
  view models. A machine with a mistake doesn't compile. The build writes the machine as the
  C header `gitdesk.h` (`zig build header`) and as the page `zig-out/doc/machine.html`
  (`zig build machine-page`), a section for each view, operation and condition, from this file
  alone
- [src/words.zig](../src/words.zig): The core's words in each language, which the machine
  names as its `words`: a table of each area's texts in [src/words/en/](../src/words/en/) and
  [src/words/de/](../src/words/de/), and the words of the cases of the machine's types in each
  language's `types/`
  ([ADR 0312](adr/0312-each-language-is-a-table-of-the-cores-words.md))
- [src/shipped.zig](../src/shipped.zig): What the app ships, which About shows: its version,
  `RELEASE_NOTES.md` and `THIRD_PARTY_NOTICES.md`, which the build hands the machine
- [src/app.zig](../src/app.zig): GitDesk's app core, the model of a window (`Window`), with a
  file each in `src/app/` for the rest: what every window shares, the drafts among it
  (`Shared`, `shared.zig`), `App`, which the runtime calls (`windows.zig`), the window's
  history, area Issues, the graph of the issues, area Files, the links of a commit's message, the
  references of a text and a message, selection, lines picked, status, the local branches with
  their stacks and their review, notice, form hooks and draft (`history.zig`, `issues.zig`,
  `issue_graph.zig`, `files.zig`, `links.zig`, `references.zig`, `message.zig`,
  `selection.zig`, `picks.zig`, `status.zig`, `branches.zig`, `notices.zig`, `form_hooks.zig`,
  `drafts.zig`), a request from outside GitDesk
  and its steps (`outside.zig`, `arrival.zig`),
  and the request builders, the steps of each operation, view models and forms
- [src/markdown/](../src/markdown/): Markdown read into a document of blocks and styled runs, the
  machine's `Document`, and the document written back, by markdownz's module
  `markdown-document`, a package that reads it as CommonMark and GitHub's extensions
  ([ADR 0311](adr/0311-markdownz-reads-an-issues-text.md),
  [ADR 0313](adr/0313-markdownz-holds-the-document-and-its-writer.md)): what the editor of an
  issue's text knows, a table as its cells, a block's inlines as runs, the rest, and what the
  reading is not sure GitHub reads so, an opaque block of its source; and each block and each
  table written as its source where it is as read and in the editor's one spelling where not,
  the text read again to check it. `markdown.zig` copies markdownz's document into the
  machine's and back, a run's reference none one way and dropped the other; pure, and imported
  by the app core alone ([ADR 0303](adr/0303-an-issues-text-is-a-document-read-from-markdown.md))
- [src/core.zig](../src/core.zig): The core as a library with the C ABI, and its executors in
  `src/exec/`
- [src/syntax/](../src/syntax/): The tokeniser of TextMate grammars, on Oniguruma, which the
  executors alone import, with the grammars the app ships, which
  [tools/grammars.zig](../tools/grammars.zig) converts and packs as the module
  `gitdesk_grammars` ([architecture-executors.md](architecture-executors.md))
- [src/issues.zig](../src/issues.zig): The issues git-native-issuez reads, in the machine's
  types, for the executor of the issues and the fake git
  ([architecture-executors.md](architecture-executors.md))
- [cli/gitdesk.zig](../cli/gitdesk.zig): The command line tool, which reads its arguments and
  hands the app a request with `open -a`; it imports nothing of the core but the URL of the
  request, [cli/url.zig](../cli/url.zig), the module `gitdesk_url` the app core reads it with
  ([ADR 0294](adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md))
- [adr/](adr/): The reasons behind the design, as architecture decision records

## 1. Layers

Why: [ADR 0001](adr/index.md#0001) (Zig core, native shells),
[ADR 0003](adr/index.md#0003) (pure core, injected IO) and
[ADR 0008](adr/index.md#0008) (where the library lives).

- Runtime: the library, unchanged
- App core: the model of repositories, the request builders, the steps of each operation, the
  view models and form validators (`src/app.zig`)
- Host / bridge: the library, with GitDesk's routes of its effects and of its sources
- Executors: Zig executors for git, files and the app's saved state (`src/exec/`), one per
  effect. They run the `git` command line
  ([ADR 0042](adr/index.md#0042)). GitDesk is a client for plain
  git, so there is no executor for a hosting service's API and no account
  ([ADR 0041](adr/index.md#0041))
- Shells: AppKit on macOS, and one shell on dvui for Windows and Linux. The AppKit shell
  exists, in `shells/macos` ([ADR 0045](adr/index.md#0045),
  [ADR 0290](adr/0290-the-windows-and-the-linux-shell-are-one-shell-on-dvui.md))

