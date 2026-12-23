#!/bin/bash
# Which commit tools/land.sh closes an issue with, in a repository of its own in a folder of
# `mktemp -d`. Run it after a change to land.sh: it prints each issue closed with a commit that
# does not name it, and fails if there is one.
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
git -C "$repo" commit -q --allow-empty -m 'The start'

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

[ "$wrong" -eq 0 ] || exit 1
