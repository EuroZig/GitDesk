# GitDesk

GitDesk is a native desktop Git client for macOS, Windows and Linux, modelled on GitHub Desktop.
It is a client for plain git: it works with any remote git can reach, has no account and no
sign-in, and uses no hosting service's API. All of its logic lives in one Zig core with headless
view models, reached through a small message-passing C ABI. A thin shell only draws views and
reports what the user does:

- macOS: Swift with AppKit
- Windows and Linux: one shell in Zig, drawn with [dvui](https://github.com/david-vanderson/dvui)

![GitDesk on macOS: a change and its diff, a commit that closes an issue, the history, a file
with its blame, and the issues as a list and as a board](docs/tour.gif)

## What it does

- **Changes:** the changed files with their diff, unified or side by side, coloured by its
  language and compared by words; files, hunks and single lines committed or discarded; commit
  templates, co-authors, and issues and commits completed in the message
- **History:** the commits with their graph, searched by message, SHA or author; a file's
  history; commits reordered, squashed, fixed up and reworded; cherry-picks, reverts, tags,
  patches and the reflog
- **Branches:** created, renamed, merged with a preview, rebased and compared; folders and pinned
  branches, branches stacked on a parent, git-flow, worktrees, submodules and stashes
- **Remotes:** clone, fetch, pull and push over whatever git reaches, with git's and ssh's
  questions asked in a dialog; Git LFS, signed commits and a key for each repository
- **Files:** the files of a commit with their lines and their blame, and the repository's authors
- **Issues:** those of [git-native-issuez](https://github.com/EuroZig/git-native-issuez), kept
  in the repository itself: a list, a board of workflow states and a graph of what blocks what,
  with labels, milestones, sub-issues and comments in Markdown, read and written by
  [markdownz](https://github.com/EuroZig/markdownz)
- **Beside them:** several windows and repositories in groups, a command line tool `gitdesk`
  that opens a repository in the app, external diff tools and editors, and English and German

## How it works

The UI is described by a **UI machine**: Zig data, [src/machine.zig](src/machine.zig) with its
areas in [src/machine/](src/machine/), that declares the views, the actions available in each,
the operations they start, where results and errors lead, and background tasks. A runtime runs
that machine against GitDesk's app core, which holds the model of repositories and builds
requests, the steps of each operation, view models and form validators. The app core is pure:
git and the file system are executors injected into it, which run the `git` command line, and
platform effects such as the clipboard or a folder picker are handed to the shell.

The runtime, the machine format, its checks, the simulator, the core thread and the C ABI form a
reusable library, [uim](https://github.com/EuroZig/uim), a repository of its own. It has no
git-specific names; GitDesk is its first user.

- [docs/architecture.md](docs/architecture.md): how GitDesk uses the library, with a file for
  each area
- [docs/ux/ui-catalog.md](docs/ux/ui-catalog.md): GitHub Desktop's UI, the names GitDesk gives
  the parts it has, and the parts it leaves out
- [docs/ux/macos-conventions.md](docs/ux/macos-conventions.md): what Apple's guidelines say of
  the components the macOS shell draws, and what GitDesk does with each
- [docs/adr/](docs/adr/): the reasons behind the design

## State of the implementation

GitDesk runs on macOS: the core is written, and the macOS shell draws every view of the machine
and sends every action, as `zig build shell-report` counts them. The shell of Windows and Linux
doesn't exist.

`git issue ls -l todo` lists what is to be done and `git issue ls -l gap` the gaps that are
known, [docs/manual-checks.md](docs/manual-checks.md) what a person checks by hand, and
[docs/limits.md](docs/limits.md) the limits that are accepted as they are.

## Repository layout

- `src/`: the machine, its types and the app core; `src/exec/` the executors, `src/syntax/` the
  tokeniser that colours the diff, and `src/core.zig` the core as a library with the C ABI
- `shells/macos/`: the macOS shell, a Swift package
- `askpass/`: the helper git and ssh start to ask the person
- `cli/`: the command line tool `gitdesk`
- `debug/`: the debug window, which follows a recorded session's log
- `test/`: the tests of the machine, the journeys through the app core, the simulation with a
  fake git, and the tests against real git
- `tools/`, `bench/`, `results/`: what builds, measures and checks beside the tests
- `third_party/`: copies of what the executors depend on
- `docs/`: the architecture, the decisions and the UI catalog

## Building and running

It needs Zig 0.17.1, and for the app macOS 26 or later, Xcode's Swift toolchain with the SDK of
macOS 27, and git 2.38 or newer. One command builds the core and the shell and runs GitDesk:

```bash
zig build run
```

One builds it as it ships and installs it as `~/Applications/GitDesk.app`:

```bash
zig build install-app
```

To try it without touching the state of an installed GitDesk or your global git config, give it
a folder for its state and a home of its own:

```bash
mkdir -p /tmp/gitdesk/home
GITDESK_STATE_DIR=/tmp/gitdesk/state HOME=/tmp/gitdesk/home XDG_CONFIG_HOME=/tmp/gitdesk/home/.config \
  shells/macos/.build/GitDesk.app/Contents/MacOS/GitDesk
```

`zig build` alone writes the core for a shell to link, `zig-out/lib/libgitdesk.a` and
`zig-out/include/gitdesk.h` ([docs/architecture-core-abi.md](docs/architecture-core-abi.md)),
and `zig build -l` lists the other steps.

## Testing

```bash
zig build test-fast
```

runs the tests of the machine, the app core and its journeys, the layers, the parsers of git's
output and a brief exploration of the simulation, in four minutes and with no git.
`zig build test` is the full suite, with the tests against real git and the whole simulation;
the tests give git a home of their own in a temporary folder, so they never read or write your
global git config. `zig build smoke` runs the built app without a person, part by part, in the
session of a second user of the Mac, with a PNG of each step.
[docs/architecture-testing.md](docs/architecture-testing.md) says what each test holds and how
the smoke test is set up.

When `GITDESK_RECORD` names a file, GitDesk records the session there. `zig build replay --
session.log` replays the log on the app core alone, without git, and `zig build debug --
session.log` opens it in the debug window ([docs/architecture-debug.md](docs/architecture-debug.md)).

## License

GitDesk is open source under the [MIT license](LICENSE). What it ships of others has their
licenses, which [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) names.
