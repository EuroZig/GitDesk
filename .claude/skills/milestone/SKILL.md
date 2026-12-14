---
name: milestone
description: >-
  How a milestone of GitDesk starts and ends - its decisions, the pass over the open gaps,
  the full suite on the rented server, the push of main, the run of CI, the release's tag and
  the app installed from it.
  Load when a milestone's first step starts, when its last step is merged, before any git
  push, before the full suite is run, and before a run of CI is watched, read or rerun.
---

# A milestone

A todo is in a milestone, and CLAUDE.md names the order of the open ones. A milestone is done
when the full runs for its commit of `main` are green: the full suite on the rented server
and the smoke test of CI. That commit is then tagged with the next release, and the app
installed from it.

## Its start

The main session puts the issues of it that have `needs-decision` to the user, all at once,
before its first step.

## Before its end

When the last step that touches the machine, the app core or the executors is merged, and
the shell's steps may still be in the making, the main session runs on a kept rented server,
in the background, what the fast tests leave out and the full suite would find 80 minutes
in: every test against git and the fake git, and the whole exploration, which names the
points no round and no journey reached.

```bash
tools/cloud-run.sh -k dev -t ccx53 -m 120 -o <scratch>/pre \
  zig build test-git test-sim --color off --summary all > <scratch>/pre.log 2>&1; echo "exit $?"
```

What it finds is fixed as a step of the milestone. `tools/cloud-run.sh -x dev` deletes the
server after it.

## Its end

1. **A pass over the open gaps,** before its full runs: each becomes a todo, is put to the
   user as a limit, or stays, with the reason in a comment where it is not plain. A limit is
   put to the user, who accepts it where GitHub Desktop has it too. A gap that is accepted
   moves to `docs/limits.md` and is closed as `wontfix`.
2. **The full suite,** `zig build test`, which the main session runs from this Mac on a
   server rented at Hetzner, with every step of the milestone merged and the checkout clean
   (below). It takes some 80 minutes.
3. **The push.** The main session pushes `main` unasked; uim's commits are pushed as they are
   made (skill `uim-change`), each starting uim's "Suite" (some 10 minutes), whose last run
   for the commit `build.zig.zon` names is read here. The push starts GitDesk's "Smoke test"
   (every part, some 40 minutes). It need not wait for the full suite:
   the two run side by side.
4. What the runs find is fixed before the milestone is marked complete. After a fix, the run
   that builds what it touched is repeated, not both: the smoke test of CI for a commit that
   touches `shells/macos/` alone, the full suite for one that touches `test/` alone, both
   for any other. The milestone is complete when each run is green for the last commit that
   touched what it builds.
5. **The tag.** Then that commit of `main`, the last the runs were green for, is tagged with
   the next release, an annotated tag, and the tag is pushed unasked. The next release is the
   highest tag `v0.N.0` with N one more, and `v0.1.0` where there is none:

   ```bash
   git fetch origin --tags; git tag -l 'v0.*.0' --sort=-v:refname | head -1
   ```

   ```bash
   git tag -a v0.<N>.0 -m "<the milestone's name>" <sha>; git push origin v0.<N>.0
   ```

   The push of a tag starts no run of CI: the jobs run on pushes to `main`.
6. **The app.** Then the app is built from the tagged commit and installed as
   `~/Applications/GitDesk.app`, in place of the one there, with `zig build install-app`, run
   in the background. It runs in this checkout where `main` is clean and on that commit, and
   else in a worktree of the tag made for it in the scratch space and removed after:

   ```bash
   git worktree add --detach <scratch>/release v0.<N>.0
   ```

   The user is told the tag, that the app installed is its release, and that a GitDesk that
   runs is the older one until it is quit and opened again. Where the step fails, the app
   there stays as it was, unless the copy failed, which leaves none, and the user is told
   which, with the lines of the error. A cause in GitDesk's build is a todo with `fix` in the
   next open milestone; one of this Mac, a full disk or a folder it can't write, is the
   user's to mend, and the step is run again after. Neither undoes the tag, and the milestone
   is complete.
7. **Complete.** `git issue milestone complete "<name>"`, after the tag and the app.

## The full suite

```bash
tools/cloud-run.sh -t ccx53 -m 240 -o <scratch>/full \
  zig build test --color off --summary all > <scratch>/full.log 2>&1; echo "full suite exit $?"
```

- It is run in the background, and its notification waited for. The script copies the
  checkout as it is, rents the server, runs the command there and deletes the server on
  every way out; its last line says whether a server is left. `-t ccx53` is needed: the
  script's default has two cores.
- `<scratch>/full.log` holds the run. `Build Summary` is its result, and a test that failed
  starts with `error:`; the simulation's says its seed, its round and the history made
  shorter. `<scratch>/full/histories/` holds the histories of the rounds that failed, which
  `readKept` reads back (docs/architecture-simulation.md).
- The server runs Linux on x86-64, with git of the version this Mac has. What a step's
  tests against git show on the Mac, the full suite shows there.
- `zig build test` and `zig build smoke` stay for a person to run on a Mac.

## The runs of CI

- `gh run list --commit <sha>` names them.
- Each is watched in the background with `gtimeout 3h gh run watch <id> --exit-status`, never
  in a shell loop or on a schedule.
- Each is read with `gh run view <id>`, whose summary names the parts that failed; a failing
  run's artifact is downloaded into the scratch space with `gh run download <id>`.
- A run that GitHub cancels because no runner took the job ("The job was not acquired by
  Runner") is no failure of the code: it is rerun with `gh run rerun <id>`.
- `.github/workflows/` holds the jobs: `zig build test-sim-daily` each day, and the smoke
  test on each push to `main`. `.github/actions/` holds the step they share, which keeps
  Zig's packages between runs.

## A push that is no milestone's end

Push only at a milestone's end or when asked, and no branch for the runs of CI. A push cancels
the runs in progress on `main`: one that isn't a milestone's end waits for a run whose result
is wanted, unless the user says otherwise.
