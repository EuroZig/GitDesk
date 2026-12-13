#!/bin/bash
# Lands the step built in a worktree on `main`, and closes its issues:
#
#   tools/land.sh [-n] worktree issue ...
#
#   -n  runs no fast tests, for a branch whose checks ran on the `main` it lands on
#
# The main checkout is the first worktree `git worktree list` names for the worktree given, so
# that a clone of the repository with worktrees of its own is landed in the same way. In order,
# stopping at the first stage that fails and saying which:
#
#   1. refuses a worktree with changes not committed, the main checkout itself, a branch that is
#      none (a detached HEAD), a main checkout that is not on `main` or holds changes to what the
#      branch changes, and an issue `git issue` doesn't know
#   2. rebases the worktree's branch onto `main`; a rebase that conflicts is aborted
#   3. runs `zig fmt --check` on the Zig files the branch changes
#   4. runs the fast tests in a test slot from the worktree, where the rebase moved the branch
#   5. fast-forwards `main` in the main checkout to the branch
#   6. removes the worktree, unlocked first where it is locked, and deletes the branch
#   7. closes each issue with the commit on `main` whose trailer `Issue:` names it, or the
#      branch's last where none does, and clears its workflow state
#
# Where stage 3 or 4 fails, the branch is set back to the commit it was on, so that the
# worktree, the branch and `main` are as they were. Stage 7 can't be undone: where it fails for
# an issue, the step is on `main` and the issues named after it are not closed.
#
# It never pushes, and never sends or fetches the issues. It ends with 0 when the step has
# landed, 64 for a wrong call, and 1 when a stage fails.
set -u

usage() {
    echo "usage: tools/land.sh [-n] worktree issue ..." >&2
    exit 64
}

# Says that stage `$1` failed, with why, `$2`, and ends.
fail() {
    echo "land.sh: stage $1 failed: $2" >&2
    exit 1
}

say() {
    echo "land.sh: $*"
}

tests=yes
while getopts "n" flag; do
    case $flag in
    n) tests=no ;;
    *) usage ;;
    esac
done
shift $((OPTIND - 1))
[ $# -ge 2 ] || usage
given=$1
shift

# 1. What is landed, and where.
[ -d "$given" ] || fail 1 "$given is no folder"
worktree=$(git -C "$given" rev-parse --show-toplevel 2>/dev/null) || fail 1 "$given is in no git repository"
main_checkout=$(git -C "$worktree" worktree list --porcelain | sed -n '1s/^worktree //p')
[ -n "$main_checkout" ] || fail 1 "git worktree list names no main checkout for $worktree"
[ "$(cd "$worktree" && pwd -P)" != "$(cd "$main_checkout" && pwd -P)" ] ||
    fail 1 "$worktree is the main checkout, not a worktree of a step"
branch=$(git -C "$worktree" symbolic-ref --quiet --short HEAD) ||
    fail 1 "$worktree is on no branch (a detached HEAD)"
[ "$branch" != main ] || fail 1 "$worktree is on main, not on a branch of a step"
[ -z "$(git -C "$worktree" status --porcelain)" ] ||
    fail 1 "$worktree has changes not committed: $(git -C "$worktree" status --short | tr '\n' ' ')"
[ "$(git -C "$main_checkout" symbolic-ref --quiet --short HEAD)" = main ] ||
    fail 1 "the main checkout $main_checkout is not on main"
changed=$(git -C "$worktree" diff --name-only main...HEAD)
dirty=$(git -C "$main_checkout" status --porcelain --untracked-files=all | cut -c 4- | sed 's/.* -> //')
if [ -n "$changed" ] && [ -n "$dirty" ]; then
    clash=$(printf '%s\n' "$changed" | grep -Fx -f <(printf '%s\n' "$dirty") | tr '\n' ' ')
    [ -z "$clash" ] || fail 1 "the main checkout $main_checkout has changes to what the branch changes: $clash"
fi
for issue in "$@"; do
    git -C "$main_checkout" issue show "$issue" >/dev/null 2>&1 || fail 1 "git issue knows no issue $issue"
done
before=$(git -C "$worktree" rev-parse HEAD)
main_before=$(git -C "$worktree" rev-parse main)
say "landing $branch ($before) of $worktree on main ($main_before) in $main_checkout"

# Sets the branch back to the commit it was on before the rebase, and fails stage `$1`.
restore() {
    git -C "$worktree" reset --quiet --hard "$before"
    fail "$1" "$2; $branch is back at $before"
}

# 2. The rebase.
if git -C "$worktree" merge-base --is-ancestor main HEAD; then
    moved=no
    say "$branch starts at main's tip: no rebase"
else
    moved=yes
    if ! git -C "$worktree" rebase --quiet main; then
        git -C "$worktree" rebase --abort
        fail 2 "$branch does not rebase onto main without conflicts; the rebase is aborted"
    fi
    say "$branch is rebased onto main: $(git -C "$worktree" rev-parse HEAD)"
fi

# 3. The format of what the branch changes.
zig_files=()
while IFS= read -r file; do
    zig_files+=("$file")
done < <(git -C "$worktree" diff --name-only --diff-filter=d main...HEAD -- '*.zig' '*.zon')
if [ ${#zig_files[@]} -eq 0 ]; then
    say "the branch changes no Zig file: no zig fmt --check"
else
    (cd "$worktree" && zig fmt --check "${zig_files[@]}") || restore 3 "zig fmt --check names the files above"
    say "zig fmt --check passes on ${#zig_files[@]} files"
fi

# 4. The fast tests.
if [ "$moved" = no ]; then
    say "the rebase moved nothing: no fast tests"
elif [ "$tests" = no ]; then
    say "-n: no fast tests"
else
    say "the rebase moved the branch: the fast tests run in a slot"
    (cd "$worktree" && tools/slot.sh test zig build test-fast) || restore 4 "the fast tests fail"
fi

# 5. Main, fast-forwarded.
git -C "$main_checkout" merge --quiet --ff-only "$branch" || fail 5 "main does not fast-forward to $branch"
tip=$(git -C "$main_checkout" rev-parse HEAD)
say "main is at $tip"

# 6. The worktree and its branch, removed.
if git -C "$main_checkout" worktree list --porcelain | grep -A4 -Fx "worktree $worktree" | grep -q '^locked'; then
    git -C "$main_checkout" worktree unlock "$worktree" || fail 6 "$worktree does not unlock"
fi
git -C "$main_checkout" worktree remove "$worktree" || fail 6 "$worktree is not removed"
git -C "$main_checkout" branch --quiet -d "$branch" || fail 6 "$branch is not deleted"
say "$worktree and $branch are removed"

# 7. The issues, closed.
for issue in "$@"; do
    fixed=$(git -C "$main_checkout" log -1 --format=%H -E --grep="^Issue:.*$issue" "$main_before..$tip")
    [ -n "$fixed" ] || fixed=$tip
    git -C "$main_checkout" issue state "$issue" --close --fixed-by "$fixed" >/dev/null ||
        fail 7 "issue $issue is not closed"
    git -C "$main_checkout" issue edit "$issue" --no-workflow >/dev/null ||
        fail 7 "issue $issue is closed, and its workflow state is not cleared"
    say "issue $issue is closed, fixed by $fixed"
done
