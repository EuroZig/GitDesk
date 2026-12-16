---
name: uim-change
description: >-
  The rules for a change to the UI machine library, uim (~/repos/uim), or to dvui
  (~/repos/dvui), and for running uim's suite. Load before reading or changing either
  checkout, and before GitDesk's build.zig.zon takes a new commit of uim.
---

# A change to uim or to dvui

## The library

The UI machine library, uim, is a repository of its own, https://github.com/EuroZig/uim, checked
out at `~/repos/uim`, with its own docs and tests. GitDesk depends on one of its commits by URL
and hash in `build.zig.zon`, as the dependency `uim`.

- **Read first:** `docs/architecture.md` and `docs/ui-machine-format.md` in `~/repos/uim`.
- **Its suite** is run in `~/repos/uim` through GitDesk's slot script, in the background:
  `/Users/brodo/repos/GitDesk/tools/slot.sh test zig build test`. It is the one run the
  library has, and its simulations take four cores.
- **A change to it** is made in `~/repos/uim`, committed there, and tried against GitDesk
  before it is pushed: `zig build <step> --fork=/Users/brodo/repos/uim` in GitDesk builds with
  the checkout in place of the fetched commit, as `zig build test-fast --fork=…` does. Then it
  is pushed, unasked, by the session that made it, once the library's suite and GitDesk's
  checks pass; the step of GitDesk that needs it takes the new commit in `build.zig.zon`: its
  URL, and the hash `zig fetch <url>` prints.
- **A commit there** has a subject of 72 characters at most, an empty line, then its body,
  and no trailer `Issue:`. uim's hook `.githooks/commit-msg` refuses another message; a
  commit it let through with a fault is reworded before the push.
- **A step that changes it** runs the library's suite and GitDesk's checks with
  `--fork=/Users/brodo/repos/uim`.
- **The fingerprint** in uim's `build.zig.zon` stays as it is: it names the package.
- **Its issues** are GitDesk's issues of `git issue`, with the label `uim`.
- **It is a general-purpose library.** It holds no git or GitDesk names. Never remove or narrow
  a feature because GitDesk's machine doesn't use it. Don't change it to make GitDesk's code
  easier: where the library gets in the way, record it as an issue with the label `friction`.
- **What an ADR relies on is spiked** on a small test machine in uim's `test/` where it is
  unproven (a compile-time technique, a library's behaviour): stop and report if it fails.
- **Its map** is drawn by `zam`, and a cycle within a file is one
  [uim's docs/architecture.md](https://github.com/EuroZig/uim/blob/main/docs/architecture.md),
  section 1, names:

```bash
zam ~/repos/uim --only src -o zig-out/map/uim.html --tangle-report=zig-out/map/uim-tangles.html
```

## dvui

The shell of Windows and Linux is drawn with [dvui](https://github.com/david-vanderson/dvui)
([ADR 0290](../../../docs/adr/0290-the-windows-and-the-linux-shell-are-one-shell-on-dvui.md)),
checked out at `~/repos/dvui`. What it lacks may be built there:

- **A change** is committed on the branch `gitdesk` of the fork,
  [brodo/dvui](https://github.com/brodo/dvui), the checkout's remote `origin`, and tried
  against GitDesk before it is pushed, with `--fork=/Users/brodo/repos/dvui`.
- **It is pushed, unasked,** to that branch alone, by the session that made it, once dvui's own
  tests and GitDesk's checks pass. The step of GitDesk that needs it takes the new commit in
  `build.zig.zon`: its URL in the fork, and its hash.
- **The branch is rebased** on the `main` of `upstream`, david-vanderson/dvui, at the start of
  each milestone that changes dvui, and at no other time. Before it, the branch's tip is tagged
  `gitdesk-<date>`, as `gitdesk-2026-12-16`, and the tag pushed to `origin`, so that the commits
  older releases of GitDesk depend on can still be fetched. The tag is never moved or deleted.
  The rebased branch is then pushed with `--force-with-lease`.
- **A pull request** that offers a change to dvui is opened only when the user asks, and nothing
  is pushed to `upstream`.
