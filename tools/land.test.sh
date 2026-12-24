#!/bin/bash
# What tools/land.sh lands and which commit it closes an issue with, in a repository of its own
# in a folder of `mktemp -d`. Run it after a change to land.sh: it prints each issue closed with
# a commit that does not name it, each run of the fast tests more or fewer than one, and each
# branch, worktree or `main` a failed landing moved, and fails if there is one.
set -eu

land=$(cd "$(dirname "$0")" && pwd -P)/land.sh
wrong=0
place=$(mktemp -d)
trap 'rm -rf "$place"' EXIT

repo=$place/repo
git init -q -b main "$repo"
git -C "$repo" config user.name land.test
git -C "$repo" config user.email land.test@localhost
git -C "$repo" config commit.gpgsign false
# A slot that stands in for the fast tests: it writes a line to `runs` for each run, and fails
# where the file `fails` is.
mkdir "$repo/tools"
cat >"$repo/tools/slot.sh" <<EOF
#!/bin/sh
echo "\$PWD \$*" >>"$place/runs"
[ ! -e "$place/fails" ]
EOF
chmod +x "$repo/tools/slot.sh"
git -C "$repo" add tools/slot.sh
git -C "$repo" commit -q -m 'The start'

# Two issues, by the id `git issue ls` gives and by the longer prefix of its ref.
git -C "$repo" issue create -l todo 'Lowercase' >/dev/null
git -C "$repo" issue create -l todo 'Prefix' >/dev/null
lower=$(git -C "$repo" issue ls -a | awk '$3 == "Lowercase" { print $1 }')
prefix=$(git -C "$repo" issue ls -a | awk '$3 == "Prefix" { print $1 }')
prefix_long=$(git -C "$repo" for-each-ref --format='%(refname:lstrip=2)' "refs/issues/$prefix*" | cut -c 1-12)

# A branch whose trailers name them in the ways the commit hook takes, and a last commit that
# names neither.
git -C "$repo" worktree add -q -b step "$place/step"
commit() {
    git -C "$place/step" commit -q --allow-empty -m "$1"
    git -C "$place/step" rev-parse HEAD
}
by_lower=$(commit "$(printf 'A trailer in lowercase\n\nissue: %s' "$lower")")
by_prefix=$(commit "$(printf 'A trailer with a shorter prefix\n\nIssue: %s' "$prefix")")
commit "$(printf 'A commit of no issue\n\nIssue: none')" >/dev/null

"$land" -n "$place/step" "$lower" "$prefix_long" >/dev/null

expect() {
    got=$(git -C "$repo" issue show "$1" --raw | awk '/^Fixed-By:/ { print $2; exit }')
    [ "$got" = "$2" ] && return 0
    printf '%s is closed with %s, not %s: %s\n' "$1" "${got:-nothing}" "$2" "$3"
    wrong=$((wrong + 1))
}
expect "$lower" "$by_lower" 'a trailer in lowercase'
expect "$prefix" "$by_prefix" 'a trailer whose id is a shorter prefix of the one given'

# A worktree `$1` of a branch of that name cut from main, and on it a commit with the subject `$2`
# and the trailer `$3` that writes `$1` to the file `$4`.
step() {
    git -C "$repo" worktree add -q -b "$1" "$place/$1" main
    printf '%s\n' "$1" >"$place/$1/$4"
    git -C "$place/$1" add "$4"
    git -C "$place/$1" commit -q -m "$(printf '%s\n\nIssue: %s' "$2" "$3")"
}

# A commit on main, so that each branch is moved by its rebase.
advance() {
    printf '%s\n' "$1" >>"$repo/main.txt"
    git -C "$repo" add main.txt
    git -C "$repo" commit -q -m "Main moves: $1"
}

# Two steps in one call: the tests run once, from the last worktree, and each issue is closed with
# its own group's commit.
git -C "$repo" issue create -l todo 'First' >/dev/null
git -C "$repo" issue create -l todo 'Second' >/dev/null
first=$(git -C "$repo" issue ls -a | awk '$3 == "First" { print $1 }')
second=$(git -C "$repo" issue ls -a | awk '$3 == "Second" { print $1 }')
step one 'Step one' "$first" one.txt
step two 'Step two' "$second" two.txt
advance two-steps
rm -f "$place/runs"
"$land" "$place/one" "$first" -- "$place/two" "$second" >/dev/null
runs=$(wc -l <"$place/runs" | tr -d ' ')
if [ "$runs" != 1 ]; then
    printf 'the fast tests run %s times for two steps in one call, not once\n' "$runs"
    wrong=$((wrong + 1))
fi
grep -q '/two test zig build test-fast$' "$place/runs" || {
    printf 'the fast tests run not from the last worktree: %s\n' "$(cat "$place/runs")"
    wrong=$((wrong + 1))
}
expect "$first" "$(git -C "$repo" log -1 --format=%H --grep='^Step one$' main)" 'the first of two steps'
expect "$second" "$(git -C "$repo" log -1 --format=%H --grep='^Step two$' main)" 'the second of two steps'

# Where a landing of two steps fails at stage `$1`, with the message naming `$2`: the branches
# `$3` and `$4` are at the commits they were on, their worktrees are there and clean, and main is
# where it was.
fails_unmoved() {
    stage=$1 named=$2
    shift 2
    tips=()
    for name in "$@"; do tips+=("$(git -C "$place/$name" rev-parse HEAD)"); done
    main_tip=$(git -C "$repo" rev-parse main)
    if "$land" "$place/$1" "$first" -- "$place/$2" "$second" >/dev/null 2>"$place/err"; then
        printf 'a landing that fails at stage %s lands\n' "$stage"
        wrong=$((wrong + 1))
        return
    fi
    grep -q "stage $stage failed: .*$named" "$place/err" || {
        printf 'stage %s fails not naming %s: %s\n' "$stage" "$named" "$(cat "$place/err")"
        wrong=$((wrong + 1))
    }
    i=0
    for name in "$@"; do
        got=$(git -C "$place/$name" rev-parse HEAD 2>/dev/null || echo 'no worktree')
        branch=$(git -C "$repo" rev-parse --verify --quiet "refs/heads/$name" || echo 'no branch')
        dirty=$(git -C "$place/$name" status --porcelain 2>/dev/null || true)
        if [ "$got" != "${tips[i]}" ] || [ "$branch" != "${tips[i]}" ] || [ -n "$dirty" ]; then
            printf 'stage %s fails, and %s is at %s, its worktree at %s with "%s", not at %s\n' \
                "$stage" "$name" "$branch" "$got" "$dirty" "${tips[i]}"
            wrong=$((wrong + 1))
        fi
        i=$((i + 1))
    done
    if [ "$(git -C "$repo" rev-parse main)" != "$main_tip" ]; then
        printf 'stage %s fails, and main moved\n' "$stage"
        wrong=$((wrong + 1))
    fi
}

# The second branch conflicts with the first.
step three 'Step three' "$first" shared.txt
step four 'Step four' "$second" shared.txt
advance conflict
fails_unmoved 2 four three four

# The tests fail on the two steps together.
step five 'Step five' "$first" five.txt
step six 'Step six' "$second" six.txt
advance failing-tests
touch "$place/fails"
fails_unmoved 4 'one at a time' five six
rm "$place/fails"

[ "$wrong" -eq 0 ] || exit 1
