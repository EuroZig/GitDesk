# GitDesk

A native Git client: one Zig core behind a C ABI, with a thin native shell per platform.
[README.md](README.md) says what exists; the issues of `git issue` list what is left (below).

## Layout

- `src/machine.zig`, `src/types.zig`: GitDesk's machine and its types, by role in `src/types/`
- `src/words.zig`, `src/words/`: the core's words, a table for each language
  ([ADR 0312](docs/adr/0312-each-language-is-a-table-of-the-cores-words.md))
- `src/machine/`: the machine's conditions, and its views and operations by area
- `src/app.zig`, `src/app/`: the pure app core
- `src/markdown/`: Markdown read into a document of blocks and runs, which the app core alone
  imports
- `src/exec/`: executors, which run the `git` command line
- `src/syntax/`: the tokeniser of TextMate grammars, on Oniguruma, which the executors alone import
- `src/issues.zig`: between git-native-issuez's issues and the machine's types, for the executors
  of the issues and the fake git
- `src/shipped.zig`: what the app ships, which About shows
- `src/core.zig`: the core as a library, exporting `gd_*`
- `debug/`: the debug window on dvui, which nothing imports
  ([ADR 0314](docs/adr/0314-the-debug-tools-list-the-machine-once-and-follow-the-log.md))
- `askpass/`: the askpass helper, the program git and ssh start to ask the person
- `cli/`: the command line tool `gitdesk`, which opens a repository in the app
- `third_party/`: copies of what the executors depend on, each change to one in an ADR
- `shells/macos/`: the Swift and AppKit shell
- `test/`: journeys, the simulation, and tests against real git
- `tools/`: the slots, the layers' rules, the replay, the planted faults, the rented server,
  the grammars' converter
- `bench/`: what the view models cost; `results/`: the runs of the planted faults
- `docs/adr/`: decisions, numbered `NNNN-slug.md`
- `.github/workflows/`, `.github/actions/`: the jobs of CI

## Skills

Load the skill before the work it names: each holds rules that are not repeated here.

- `uim-change`: before a change to the UI machine library, uim, a repository of its own
  checked out at `~/repos/uim`, which GitDesk depends on as `uim` in `build.zig.zon`, or to
  dvui, checked out at `~/repos/dvui`, which draws the shell of Windows and Linux
- `milestone`: when a milestone starts or ends, before a push, and for the full suite on the
  rented server, the whole smoke test and the daily run of CI
- `adr`: before a proposal or an ADR is written, accepted or superseded
- `git-issue`: before an issue is read, created or changed

## Issues

What is to be done and the gaps that are known are issues of `git issue`
([git-native-issuez](https://github.com/EuroZig/git-native-issuez)), kept in the repository
under `refs/issues/`. There is no TODO.md and no list of gaps in `docs/`.

- **An issue has `todo` or `gap`, and the label of its area:** `core`, `executors`,
  `macos-shell`, `dvui-shell` (with what it needs of dvui), `tui`, `uim`, `tests`, `debug`. A
  todo may have one more: `fix` for what is broken, `decided` for an ADR that is decided and
  not built, `worked-out` for a proposal worked out and built as recommended, `conventions` for
  the macOS shell against its conventions, `friction` for where the library got in the way.
  An issue that waits for a choice of the user has `needs-decision`, until the choice is made.
- **A todo is in a milestone, and the open milestones are done in this order:** Findings of
  the fourth code review, Linux, Terminal, Windows. A milestone's name holds no number: a new
  one is put in its place in this line. A gap has none.
- **A todo is one step, or the parent of steps.** A step is what one sub-agent builds in some
  150 calls: it has the label of one area, it waits for no decision, and its description
  names its files and ends "Done when …". What is larger is created as a parent with its
  steps as sub-issues (`--parent`), each blocked by the one it needs (`--blocked-by`): the
  core's part apart from a shell's, a part with tests of its own apart from the next, and a
  decision it waits for as a sub-issue of its own with `needs-decision`. A parent is handed to
  no sub-agent, and is closed with its last sub-issue. A session that takes up a todo larger
  than a step cuts it first, and what a sub-agent that stopped left is a sub-issue.
- **A step is measured by the files it names,** which the session that cuts it counts. It
  stays in one layer: `src/` with its tests, or a shell with its smoke parts, never both. One
  that names more than some 15 files is cut again, and so is a shell's step for a new view,
  into the one that draws it and the one that acts on it. The exception is an addition that
  fans out and can't pass its checks in parts, as an effect or an area of the sidebar does
  through the machine, the executors, the fake git and the docs: its description says
  "fans out", and it stays one step.
- **A step that is mechanical has the label `sonnet`,** set by the session that creates or
  cuts it: a change of wording, of docs alone, a rename, a row of `docs/decisions.md`, a part
  of the smoke test made after one that exists, what a test or a part of the smoke test
  expects brought in line with what a step changed. A step of the machine, the app core, the
  executors, uim, the simulation or the C ABI, one that changes how a shell is laid out, and
  one that may meet a choice has none, and is built on Opus.
- **Its relations name the ADRs it rests on,** by their path, and `conflict` where it can't be
  built as one stands.
- **An issue says where its work stands,** in its workflow state: the main session sets
  `in-progress` when it starts on it or hands it to a sub-agent, and `review` when what was
  built waits for the user, with a comment that says what the user is to look at. A session
  that starts lists the issues in `review`, each with that comment.
- **An issue that is done is closed after its commit,** with the commit that fixes it, and
  its workflow state cleared.
- Never `git issue push` or `git issue sync` unless asked.

## Read before working

Read the file of the area you touch, not all of them, and of a file over 500 lines the part
you need: find it with Grep or the LSP, and read it with `offset` and `limit`. A doc of an
area is in sections, which a Grep for `^## ` names with their lines.

- On GitDesk's core: `docs/architecture.md`, which is short and names the file of each area,
  and the parts of `src/machine.zig` and `src/types.zig` the step touches
  - the steps of an operation and the app core: `docs/architecture-message-cycle.md`,
    `docs/architecture-operations.md`, `docs/architecture-state.md`
  - `src/exec/`: `docs/architecture-executors.md`
  - `src/core.zig` and the C ABI: `docs/architecture-core-abi.md`
  - `test/`: `docs/architecture-testing.md`, and for the simulation
    `docs/architecture-simulation.md`
- On a shell: section 6 of `docs/architecture.md` in `~/repos/uim` (events and the C ABI),
  `docs/architecture-macos-shell.md`, and `zig-out/include/gitdesk.h` after `zig build`
- On an ADR to implement: the whole ADR, including "Considered options", which are refused
- A brief for a sub-agent names the files of its area, and the declarations where it can

## Commands

Zig 0.17.1. A step is done when its checks pass, and a milestone when the full
runs for its commit of `main` do: the full suite on the rented server and the whole smoke test
on this Mac.
That commit is then tagged with the next release, `v0.1.0` for the first and the minor number
one more for each next, and the tag pushed (skill `milestone`).

**A step** runs `tools/slot.sh test zig build test-fast`: the tests of the machine, the app
core, its journeys, the layers, the executors' parsers and a brief exploration in four
minutes after a change to the machine, with no git. It runs no full suite and not the whole
smoke test. Beside it:

- a step that changes an executor runs the tests against real git of what it changed
  (`test/exec_test.zig`), those whose names hold the words of the filter, in a slot:
  `tools/slot.sh test zig build test-git -Dtest-filter=<words>`;
- a step that changes what the shell draws or reports runs an end-to-end test of that feature
  alone: `tools/slot.sh smoke zig build smoke -- <part> …`, the parts of
  `shells/macos/smoke.sh` that drive it, not the whole script. `shells/macos/smoke.sh --list`
  names the parts ([docs/architecture-testing.md](docs/architecture-testing.md)), and a new
  feature gets a part of its own. It runs in the session of the second user, `gitdesk-smoke`,
  and takes no focus. Where it fails at once, saying that user has no session or its runner
  is not installed (`zig build` names the status, 67 or 78), or the slot exits with 69, which
  alone means the screen is locked, that is the user's to mend: say so and stop. Never judge
  whether the screen is locked yourself, and never run it on this display instead
  (`-Dsmoke-display`) unasked;
- a step that adds a view, an operation or a state to the machine writes the journey that
  reaches each new point, or names the point in the maker's `never` with its reason
  (`test/gitdesk_world.zig`), never in `test/rounds_alone.zig`: the fast tests fail on a point
  of the machine that is in neither and no journey reaches, and name it;
- a step that changes uim runs what the skill `uim-change` names.

The fast tests, a suite, the smoke test and an end-to-end test of one feature are run through
`tools/slot.sh`, never bare, by the main session and by every sub-agent. The script waits
where no slot is free, so run it in the background and wait for its notification. Where three
or more sub-agents build at once, each runs its fast tests on a kept rented server instead,
from its worktree, and its brief says so:
`tools/cloud-run.sh -k dev -m 60 -o <scratch>/cloud-<name> zig build test-fast --summary all`.
`--fork` has no effect there: the server gets the worktree alone.
The tests against git, the smoke parts and the Swift shell stay on this Mac, in their slots.
The main session deletes the server with `tools/cloud-run.sh -x dev` when the last of them
has landed. Never wait
for a command in a shell loop (`until … do sleep`, `while pgrep …`), in Bash or in Monitor:
a command in the background notifies the one that started it when it ends. The output of a run that
is long goes to a file in the scratch space, and what failed is read from there with Grep,
not the whole file. What a run in a slot that failed printed is kept as well, in the file the
last column of its line in `~/Library/Caches/GitDesk/slots.tsv` names. `tools/slot.test.sh`
is run after a change to `tools/slot.sh`, and `tools/land.test.sh` after one to `tools/land.sh`.

Run `zig fmt` on what you changed. There is no lint step. Keep lines within 120 characters,
and put `comptime` and `Allocator` parameters first. The hooks of `.claude/settings.json`
refuse some of what this section rules out (`guard-bash.sh`), and hold a sub-agent to the calls
of a step (`step-calls.sh`): past 150 it is told, past 300 it may commit, check in a slot and
report, and nothing else. The test beside each in `.claude/hooks/`, `guard-bash.test.sh` and
`step-calls.test.sh`, is run after a change to it.

Other steps of `zig build`: `header` writes `gitdesk.h`; `run` builds and runs the app;
`install-app` installs it as `~/Applications/GitDesk.app`; `shell-report` prints the views
the macOS shell doesn't draw and the actions it doesn't send; `notices` is run after a change
to the grammars that are shipped; `syntax-reference -Dvscode-textmate` after a change to a
sample of `test/syntax/`.

A change that adds a file or moves a declaration between files runs `zam`, which draws the
map of what depends on what: no tangle between files is accepted, and a cycle within a file
is one [docs/architecture-executors.md](docs/architecture-executors.md) names.

```bash
mkdir -p zig-out/map
```

```bash
zam . --only src -o zig-out/map/core.html --tangle-report=zig-out/map/core-tangles.html
```

## Rules

- **Work on `main`.** It is the only branch that lasts. Steps that touch different parts may
  each be built on a short-lived branch in a worktree of its own, and those that are ready are
  landed with one call: `tools/land.sh <worktree> <issue>… -- <worktree> <issue>…` takes the
  worktrees in order, rebases the first branch onto `main` and each next onto the one before
  it, runs `zig fmt --check` on what each changed and the fast tests once in a slot, from the
  last worktree, where a rebase moved a branch (`-n` skips them, for branches whose checks ran
  on this `main`), fast-forwards `main` to the last, deletes the worktrees and the branches,
  and closes each issue with its own step's commit and its workflow state cleared. It stops at
  the first stage that fails and says which: where a rebase, the format or the tests fail,
  every branch is back where it was, and steps whose tests fail together are landed one at a
  time to find which. It never pushes.
- **What can be built side by side may be started unasked.** Where the main session judges
  sub-agents worth it, it starts the issues of the milestone that nothing blocks, that wait
  for no decision and that touch different parts, each in a worktree of its own, and names
  them to the user.
- **Commit when a step is done and its checks above pass**, without waiting to be asked. One
  commit per step, and per step of an ADR that has steps. A commit of docs and
  comments alone needs no test run: `zig build` and `zig fmt --check` where it touches a code
  file. Its subject is 72 characters at most and says what changed; what else there is to say
  is its body. It ends with the trailer `Issue: <id>` of each issue it builds, or
  `Issue: none`: git's hook `.githooks/commit-msg` refuses a message without it, and is
  turned on once a clone with `git config core.hooksPath .githooks`;
  `.githooks/commit-msg.test.sh` is run after a change to it. Push only at a milestone's end
  or when asked (skill `milestone`).
- **A session that starts runs `git worktree list`** and tells the user of a worktree whose
  branch is in `main`, or that no agent works in. It puts the proposals that wait in
  `docs/adr/proposed/` to the user first, the oldest first.
- **`uim` is a general-purpose library.** It holds no git or GitDesk names. Don't change it
  to make GitDesk's code easier: where the library gets in the way, record it as an issue with
  the label `friction`.
- **The core is pure.** All IO goes through injected executors. The core reads nothing from its
  process (no environment, no libc globals): the shell passes in what it needs through its
  settings.
- **A shell only draws views and reports what the user does.** Logic, wording and validation
  belong in the core.
- **A shell follows its platform's conventions.** A change to how the macOS shell looks or is
  laid out is checked against [docs/ux/macos-conventions.md](docs/ux/macos-conventions.md)
  before it is built: the section of its component, which is written first, from Apple's
  Human Interface Guidelines, where the doc has none. Where they leave a choice, it is a
  proposal. The window's snapshots of the parts of the smoke test it runs are looked at by the
  session before such a change is merged, and are not shown to the user for approval: a change
  whose checks pass and whose snapshots look right is merged, and named to the user in a line.
- **No strings where an enum or an id fits.**
- **Docs describe the present.** No history, no "no longer", no comparison with what was
  dropped, in docs, READMEs and code comments. A decision goes in an ADR, and the doc links it.
- **Keep README.md and the issues current** with the change: README.md in its commit, and
  after it the issue of what is done closed and an issue made for what you found and left. A
  todo is for what is to be done; a gap that is known and no task is an issue with the label
  `gap`, what only a person can check goes in
  [docs/manual-checks.md](docs/manual-checks.md), and a sentence on what was built belongs in
  the docs.
- **`docs/limits.md` holds the limits the user accepted,** and nothing else goes there.

## Decisions

A finding is sorted before anything is put to the user, into one of three:

1. *A gap with one sensible fix:* the machine offers what can't work, a model lacks what its
   view draws. It is fixed in the step that found it and named in that commit.
2. *What a reference app answers.* GitDesk does what GitHub Desktop does, and what Tower
   does where GitHub Desktop has no such feature. It is looked up, not remembered: in the
   source of `desktop/desktop`, in Tower's help. It is built, with a row in
   [docs/decisions.md](docs/decisions.md), which is searched with Grep, not read whole.
3. *A choice.* One that is easy to undo is built as recommended and named in its commit. One
   that is hard to undo is a proposal in `docs/adr/proposed/` and waits for the user (skill
   `adr`). A sub-agent reports what it fixed and what it took from a reference app, and stops
   on a choice that is hard to undo.

## How to work here

- Edit files with the Edit and Write tools, not with `python3` or `sed` scripts in the shell.
  Read with Read, and find symbols with the LSP (zls) or Grep, not `sed -n`.
- Look up a Zig standard library signature with `zigdoc` before using it; 0.17 differs from
  what you remember.
- Sub-agents are optional. The main session builds a step itself unless handing it off
  helps: steps that can be built side by side, or one whose work would crowd the main
  session's context. Then it hands the step to the sub-agent `gitdesk-step`
  (`.claude/agents/gitdesk-step.md`), with the ADR or the issue as its brief, checks its diff,
  and lands the worktrees' branches that are ready with one call of `tools/land.sh`, a group
  for each worktree, which runs `zig fmt --check` on what each changed and the fast tests once
  where a rebase moved a branch.
- `gitdesk-step` runs on Opus 5.5, whatever the main session runs on: its definition names
  the model by its id, and the Agent call passes no `model`, which would replace it. For a
  step with the label `sonnet` the call passes `model: "sonnet"`, and its brief says so. Such
  a step that fails its checks twice or passes 150 calls stops, loses the label, and is built
  again on Opus.
- **A sub-agent gets one step,** a todo that is no parent ("Issues"). One that passes 300
  calls commits what stands and passes its checks, reports what is left, and stops.
- Commands the user runs are for nushell: `;` between commands, not `&&`.
