#!/bin/bash
# Lands the steps built in worktrees on `main`, and closes their issues:
#
#   tools/land.sh [-n] worktree issue ... [-- worktree issue ...] ...
#
#   -n  runs no fast tests, for branches whose checks ran on the `main` they land on
#
# Each group, a worktree and the issues its step builds, is separated from the next by `--`, and
# the steps are landed in the order given, each on the one before it, with one run of the fast
# tests. The main checkout is the first worktree `git worktree list` names for the worktrees
# given, so that a clone of the repository with worktrees of its own is landed in the same way.
# In order, stopping at the first stage that fails and saying which:
#
#   1. for every group before anything moves, refuses a worktree with changes not committed, the
#      main checkout itself, a worktree named twice or of another main checkout, a branch that is
#      none (a detached HEAD), a main checkout that is not on `main` or holds changes to what a
#      branch changes, an issue `git issue` doesn't know, and a branch it can't stack on the
#      ones before it: one that shares commits with an earlier branch beyond `main` but does not
#      hold that branch's tip
#   2. rebases the first worktree's branch onto `main`, and each next onto the branch before it,
#      with the commits it brings beyond `main` and the earlier branches it holds; a rebase that
#      conflicts is aborted
#   3. runs `zig fmt --check` on the Zig files each branch changes against the one below it
#   4. runs the fast tests once in a test slot from the last worktree, which holds every step,
#      where a rebase moved a branch
#   5. fast-forwards `main` in the main checkout to the last branch
#   6. removes each worktree, unlocked first where it is locked, and deletes its branch
#   7. closes each issue with the newest commit its group's branch brings onto the one below it
#      whose trailer `Issue:` names it, in any case and by the id or a prefix either way, as the
#      commit hook takes it; or with that branch's last where none does, which it says; and
#      clears its workflow state
#
# Where stage 2, 3 or 4 fails, every branch is set back to the commit it was on, so that the
# worktrees, the branches and `main` are as they were. Stage 7 can't be undone: where it fails
# for an issue, the steps are on `main` and the issues named after it are not closed.
#
# It never pushes, and never sends or fetches the issues. It ends with 0 when the steps have
# landed, 64 for a wrong call, and 1 when a stage fails.
set -u

usage() {
    echo "usage: tools/land.sh [-n] worktree issue ... [-- worktree issue ...] ..." >&2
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

# The groups: `given[g]` the worktree as named, `issues[g]` its issues, separated by spaces.
given=()
issues=()
group=()
close_group() {
    [ ${#group[@]} -ge 2 ] || usage
    given+=("${group[0]}")
    issues+=("${group[*]:1}")
    group=()
}
for arg in "$@"; do
    if [ "$arg" = -- ]; then
        close_group
    else
        group+=("$arg")
    fi
done
close_group
count=${#given[@]}

# 1. What is landed, and where.
worktrees=()
branches=()
befores=()
main_checkout=
for ((g = 0; g < count; g++)); do
    named=${given[g]}
    [ -d "$named" ] || fail 1 "$named is no folder"
    worktree=$(git -C "$named" rev-parse --show-toplevel 2>/dev/null) || fail 1 "$named is in no git repository"
    checkout=$(git -C "$worktree" worktree list --porcelain | sed -n '1s/^worktree //p')
    [ -n "$checkout" ] || fail 1 "git worktree list names no main checkout for $worktree"
    if [ -z "$main_checkout" ]; then
        main_checkout=$checkout
    elif [ "$(cd "$checkout" && pwd -P)" != "$(cd "$main_checkout" && pwd -P)" ]; then
        fail 1 "$worktree is a worktree of $checkout, not of $main_checkout"
    fi
    real=$(cd "$worktree" && pwd -P)
    [ "$real" != "$(cd "$main_checkout" && pwd -P)" ] ||
        fail 1 "$worktree is the main checkout, not a worktree of a step"
    for ((e = 0; e < g; e++)); do
        [ "$real" != "$(cd "${worktrees[e]}" && pwd -P)" ] || fail 1 "$worktree is named twice"
    done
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
        [ -z "$clash" ] ||
            fail 1 "the main checkout $main_checkout has changes to what $branch changes: $clash"
    fi
    for issue in ${issues[g]}; do
        git -C "$main_checkout" issue show "$issue" >/dev/null 2>&1 || fail 1 "git issue knows no issue $issue"
    done
    worktrees+=("$worktree")
    branches+=("$branch")
    befores+=("$(git -C "$worktree" rev-parse HEAD)")
done
main_before=$(git -C "$main_checkout" rev-parse main)

# What each branch brings: the commits after `bases[g]`, the tip of the newest earlier branch it
# holds, or `main` where it holds none. One that shares commits beyond `main` with an earlier
# branch it doesn't hold can't be stacked: those commits would come twice.
bases=()
for ((g = 0; g < count; g++)); do
    base=$main_before
    for ((e = 0; e < g; e++)); do
        if git -C "$main_checkout" merge-base --is-ancestor "${befores[e]}" "${befores[g]}"; then
            [ "$base" = "$main_before" ] || git -C "$main_checkout" merge-base --is-ancestor "$base" "${befores[e]}" ||
                fail 1 "${branches[g]} holds ${branches[e]} and a branch before it that ${branches[e]} does not \
hold; it can't be stacked"
            base=${befores[e]}
        else
            shared=$(git -C "$main_checkout" merge-base "${befores[e]}" "${befores[g]}")
            [ -z "$shared" ] || git -C "$main_checkout" merge-base --is-ancestor "$shared" "$main_before" ||
                fail 1 "${branches[g]} shares commits with ${branches[e]} beyond main but does not hold its \
tip ${befores[e]}; it can't be stacked on it"
        fi
    done
    bases+=("$base")
done
for ((g = 0; g < count; g++)); do
    say "landing ${branches[g]} (${befores[g]}) of ${worktrees[g]} on main ($main_before) in $main_checkout"
done

# The branch below the one of group `$1`, by name.
below() {
    if [ "$1" -eq 0 ]; then echo main; else echo "${branches[$1 - 1]}"; fi
}

# What the messages call the branch of group `$1`: by name where there are several.
subject() {
    if [ "$count" -eq 1 ]; then echo "the branch"; else echo "${branches[$1]}"; fi
}

# Sets every branch back to the commit it was on before the rebases, and fails stage `$1`.
restore() {
    back=
    for ((r = 0; r < count; r++)); do
        git -C "${worktrees[r]}" reset --quiet --hard "${befores[r]}"
        back="$back, ${branches[r]} is back at ${befores[r]}"
    done
    fail "$1" "$2;${back#,}"
}

# 2. The rebases, each branch onto the one below it.
moved=no
afters=()
for ((g = 0; g < count; g++)); do
    branch=${branches[g]}
    onto=$main_before
    [ "$g" -eq 0 ] || onto=${afters[g - 1]}
    if git -C "$main_checkout" merge-base --is-ancestor "$onto" "${befores[g]}"; then
        say "$branch starts at $(below "$g")'s tip: no rebase"
    else
        moved=yes
        if ! git -C "${worktrees[g]}" rebase --quiet --onto "$onto" "${bases[g]}"; then
            git -C "${worktrees[g]}" rebase --abort
            [ "$count" -eq 1 ] &&
                fail 2 "$branch does not rebase onto main without conflicts; the rebase is aborted"
            restore 2 "$branch does not rebase onto $(below "$g") without conflicts; the rebase is aborted"
        fi
        say "$branch is rebased onto $(below "$g"): $(git -C "${worktrees[g]}" rev-parse HEAD)"
    fi
    afters+=("$(git -C "${worktrees[g]}" rev-parse HEAD)")
done

# 3. The format of what each branch changes.
for ((g = 0; g < count; g++)); do
    onto=$main_before
    [ "$g" -eq 0 ] || onto=${afters[g - 1]}
    zig_files=()
    while IFS= read -r file; do
        zig_files+=("$file")
    done < <(git -C "${worktrees[g]}" diff --name-only --diff-filter=d "$onto...HEAD" -- '*.zig' '*.zon')
    if [ ${#zig_files[@]} -eq 0 ]; then
        say "$(subject "$g") changes no Zig file: no zig fmt --check"
    else
        (cd "${worktrees[g]}" && zig fmt --check "${zig_files[@]}") ||
            restore 3 "zig fmt --check names the files above$([ "$count" -eq 1 ] || echo " of ${branches[g]}")"
        say "zig fmt --check passes on ${#zig_files[@]} files$([ "$count" -eq 1 ] || echo " of ${branches[g]}")"
    fi
done

# 4. The fast tests, once, from the last worktree.
last=$((count - 1))
if [ "$moved" = no ]; then
    say "the rebase moved nothing: no fast tests"
elif [ "$tests" = no ]; then
    say "-n: no fast tests"
elif [ "$count" -eq 1 ]; then
    say "the rebase moved the branch: the fast tests run in a slot"
    (cd "${worktrees[0]}" && tools/slot.sh test zig build test-fast) || restore 4 "the fast tests fail"
else
    say "a rebase moved a branch: the fast tests run in a slot from ${worktrees[last]}"
    (cd "${worktrees[last]}" && tools/slot.sh test zig build test-fast) ||
        restore 4 "the fast tests fail on the $count steps together; land them one at a time to find which fails"
fi

# 5. Main, fast-forwarded.
git -C "$main_checkout" merge --quiet --ff-only "${branches[last]}" ||
    fail 5 "main does not fast-forward to ${branches[last]}"
tip=$(git -C "$main_checkout" rev-parse HEAD)
say "main is at $tip"

# 6. The worktrees and their branches, removed.
for ((g = 0; g < count; g++)); do
    worktree=${worktrees[g]}
    branch=${branches[g]}
    if git -C "$main_checkout" worktree list --porcelain | grep -A4 -Fx "worktree $worktree" | grep -q '^locked'; then
        git -C "$main_checkout" worktree unlock "$worktree" || fail 6 "$worktree does not unlock"
    fi
    git -C "$main_checkout" worktree remove "$worktree" || fail 6 "$worktree is not removed"
    git -C "$main_checkout" branch --quiet -d "$branch" || fail 6 "$branch is not deleted"
    say "$worktree and $branch are removed"
done

# Says whether the id `$1` of a trailer and the issue `$2` given are one issue: either is a prefix
# of the other, as .githooks/commit-msg takes an id or a prefix of it.
names() {
    [ -n "$1" ] || return 1
    case $2 in "$1"*) return 0 ;; esac
    case $1 in "$2"*) return 0 ;; esac
    return 1
}

# 7. The issues, closed, each with a commit of its own group's branch.
for ((g = 0; g < count; g++)); do
    onto=$main_before
    [ "$g" -eq 0 ] || onto=${afters[g - 1]}
    own=${afters[g]}
    for issue in ${issues[g]}; do
        issue=$(printf '%s' "$issue" | tr '[:upper:]' '[:lower:]')
        fixed=
        while read -r commit values; do
            for id in $(printf '%s' "$values" | tr ',' ' ' | tr '[:upper:]' '[:lower:]'); do
                if names "$id" "$issue"; then
                    fixed=$commit
                    break 2
                fi
            done
        done < <(git -C "$main_checkout" log --format='%H %(trailers:key=Issue,valueonly,separator=%x2C)' \
            "$onto..$own")
        if [ -z "$fixed" ]; then
            fixed=$own
            echo "land.sh: no trailer Issue: on main names $issue: it is closed with $(subject "$g")'s last, $own" >&2
        fi
        git -C "$main_checkout" issue state "$issue" --close --fixed-by "$fixed" >/dev/null ||
            fail 7 "issue $issue is not closed"
        git -C "$main_checkout" issue edit "$issue" --no-workflow >/dev/null ||
            fail 7 "issue $issue is closed, and its workflow state is not cleared"
        say "issue $issue is closed, fixed by $fixed"
    done
done
