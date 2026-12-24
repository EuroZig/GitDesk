#!/bin/sh
# What .claude/hooks/guard-bash.sh refuses and what it lets through, a command each, and the lines
# .claude/hooks/line-length.sh names. Run it after a change to either hook: it prints what a hook
# decided wrongly, and fails if there is one.
set -eu

hook=$(dirname "$0")/guard-bash.sh
wrong=0
# The checkout, as Claude Code names it to the hook.
project=${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/../.." && pwd)}
# The machine's power as the hook reads it: on the charger, but where a case says otherwise.
export GITDESK_POWER="Now drawing from 'AC Power'"

decided() {
    jq -n --arg command "$1" '{tool_input: {command: $command}}' | "$hook" | grep -q '"deny"' && echo refused ||
        echo passed
}

expect() {
    got=$(decided "$2")
    [ "$got" = "$1" ] && return 0
    printf '%s, not %s: %s\n' "$got" "$1" "$2"
    wrong=$((wrong + 1))
}

# A suite or the smoke test outside a slot.
expect refused 'zig build test'
expect refused 'cd ~/repos/uim && zig build test'
expect refused 'zig build --summary all test'
expect refused 'zig build -Doptimize=ReleaseSafe smoke'
expect refused 'zig build test-sim'
expect refused 'zig build test-git -Dtest-filter=stash'
expect refused 'zig build test-sim-daily'
expect refused 'zig build smoke -- split'
expect refused 'FOO=1 zig build test'
expect refused 'nice -n 10 zig build test'
expect refused 'env A=b caffeinate -i zig build smoke'
expect refused 'time zig build test 2>&1 | tail -3'
expect refused 'if true; then zig build test; fi'
expect refused 'bash -c "zig build test"'
expect refused "sh -c 'cd ~/repos/uim; zig build test'"
expect refused 'eval "zig build smoke"'
expect refused 'shells/macos/smoke.sh'
expect refused 'bash shells/macos/smoke.sh split'
expect refused 'cd shells/macos; ./smoke.sh'
expect refused 'printf "%s\n" "it doesn'"'"'t"; zig build test; echo '"'"'done'"'"''
expect refused 'echo one
zig build test'

expect refused '/opt/zig/zig build test'
expect refused './zig build smoke'
expect refused 'zig build probe -Dprobe-messages=40'
expect refused 'tools/mutants-run.sh a 40 1 2'
expect refused 'sh tools/mutants-run.sh a 40 1'
expect refused 'tools/mutants.sh fast a 1'
expect passed 'bash -n tools/mutants.sh'

# A slot of the other kind.
expect refused 'tools/slot.sh test zig build smoke'
expect refused 'tools/slot.sh test zig build smoke -- split'
expect refused 'tools/slot.sh test shells/macos/smoke.sh'
expect refused 'tools/slot.sh smoke zig build test'
expect refused "cd ~/repos/uim; $project/tools/slot.sh smoke zig build --summary all test"
expect refused 'tools/slot.sh smoke zig build test-git -Dtest-filter=stash'
expect refused 'tools/slot.sh smoke zig build probe'
expect refused 'tools/slot.sh smoke tools/mutants-run.sh a 40 1'

expect passed 'tools/slot.sh test zig build probe -Dprobe-messages=40'
expect passed 'tools/slot.sh test tools/mutants-run.sh a 40 1 2'
expect passed 'tools/slot.sh test tools/mutants.sh probe a 40 1'
expect refused 'tools/slot.sh smoke tools/mutants.sh fast a 1'
expect passed 'tools/slot.sh smoke zig build smoke -- test'
expect refused 'FOO=1 shells/macos/smoke.sh'
expect refused 'S=shells/macos/smoke.sh; "$S"; shells/macos/smoke.sh split'
expect passed 'S=shells/macos/smoke.sh; grep -c part "$S"'
expect passed 'wc -l tools/mutants-run.sh'
expect passed 'tools/slot.sh test zig build test'
expect passed "cd ~/repos/uim; $project/tools/slot.sh test zig build test --summary all"
expect passed "$project/tools/slot.sh test zig build test"
expect refused 'zig build test-fast --fork=/Users/brodo/repos/uim'
expect passed 'tools/slot.sh test zig build test-fast --fork=/Users/brodo/repos/uim'
expect passed 'tools/cloud-run.sh -k dev -t ccx53 -m 60 -o /tmp/c zig build test-fast --summary all'
expect passed 'tools/land.sh .claude/worktrees/agent-a1 1c90d79'
expect passed 'tools/land.sh -n .claude/worktrees/agent-a1 1c90d79 0e0ef7b'
expect passed 'tools/land.sh .claude/worktrees/agent-a1 1c90d79 -- .claude/worktrees/agent-b2 0e0ef7b 5d1e2aa'
expect refused 'zig build test --fork=/Users/brodo/repos/uim'
expect passed 'tools/slot.sh test zig build test-sim'
expect passed 'tools/slot.sh smoke zig build smoke -- split'
expect passed 'tools/slot.sh smoke shells/macos/smoke.sh'
expect refused 'zig build smoke -Dsmoke-display -- split'
expect refused 'tools/slot.sh test zig build smoke -Dsmoke-display'
expect passed 'tools/slot.sh smoke zig build smoke -Dsmoke-display -- split'
expect refused 'zig build drive -- kettle /tmp/kettle-1'
expect refused 'zig build -Doptimize=ReleaseSafe drive -- kettle /tmp/kettle-1'
expect refused 'tools/slot.sh test zig build drive -- kettle /tmp/kettle-1'
expect refused 'tools/slot.sh test zig build drive'
expect passed 'tools/slot.sh smoke zig build drive -- kettle /tmp/kettle-1'
expect passed 'zig-out/bin/gitdesk-drive status'
expect passed 'zig build smoke-runner'
expect passed 'zig build smoke-runner -Dsmoke-user=tester'
expect refused 'zig build test-fast'
expect refused 'zig build test-fast --summary all 2>&1 | grep test'
expect passed 'tools/slot.sh test zig build test-fast --summary all 2>&1 | grep test'
expect refused 'tools/slot.sh smoke zig build test-fast'
expect refused 'zig build test-syntax'
expect passed 'tools/slot.sh test zig build test-syntax'
expect refused 'tools/slot.sh smoke zig build test-syntax'
expect passed 'zig build'
expect passed 'zig build shell'
expect passed 'zig build -Dfilter=test header'
expect passed 'shells/macos/smoke.sh --list'
expect passed 'bash -n shells/macos/smoke.sh'
expect passed 'wc -l shells/macos/smoke.sh'
expect passed 'git diff shells/macos/smoke.sh'
expect passed 'grep -n "zig build test" CLAUDE.md'
expect passed 'git commit -m "The suite runs as zig build test in a slot"'
expect passed 'git commit -m "It doesn'"'"'t run; zig build test does"'
expect passed 'git commit -m "A subject

zig build test-fast passes"'
expect passed 'git commit -F - <<EOF
A subject

zig build test-fast passes
EOF'
expect passed 'git commit -F - <<'"'"'EOF'"'"'
It doesn'"'"'t run
	zig build smoke -- split
EOF'
expect passed 'cat > /tmp/msg <<-EOF
	zig build test
	EOF
git commit -F /tmp/msg'
expect passed 'git commit -F - <<A <<B
zig build test
A
shells/macos/smoke.sh
B'
expect passed '# it doesn'"'"'t run zig build test
tools/slot.sh test zig build test-fast'
expect refused 'git commit -F - <<EOF
A subject
EOF
zig build test'
expect refused 'cat <<< "a" > f
zig build test'
expect refused 'zig build \
  test'
expect refused 'bash <<EOF
zig build test
EOF'
expect refused 'sh -s <<'"'"'EOF'"'"'
zig build smoke
EOF'
expect refused 'cat <<EOF | sh
zig build test
EOF'

# An edit of a file by sed, perl, ruby, awk or python.
expect refused 'sed -i s/a/b/ file'
expect refused "sed -i '' -e 's/a/b/' file"
expect refused "sed -E -i.bak 's/a/b/' file"
expect refused "sed -e 's/a/b/' -i file"
expect refused "sed --in-place 's/a/b/' file"
expect refused "sed -e 's/a/b/' --in-place=.bak file"
expect refused "gsed -i 's/a/b/' file"
expect refused "perl -pi -e 's/a/b/' file"
expect refused "perl -e 's/a/b/' -p -i file"
expect refused "awk -i inplace '{ print }' file"
expect refused 'python3 -c "open('"'"'f'"'"', '"'"'w'"'"').write('"'"'x'"'"')"'
expect refused 'python3 -c "import pathlib; pathlib.Path('"'"'f'"'"').write_bytes(b'"'"'x'"'"')"'
expect refused "ruby -pi -e 'gsub(/a/, \"b\")' file"
expect refused "ruby -i.bak -pe 'gsub(/a/, \"b\")' file"

expect passed "sed -n '1,5p' file"
expect passed "sed -E 's/a/b/' file | grep -i b"
expect passed "sed -n 1p file; ls -i"
expect passed "perl -MList::Util -e 'print 1'"
expect passed "perl -ne 'print if /i/' file"
expect passed "awk '{ print \$1 }' file"
expect passed 'grep -n "sed -i" CLAUDE.md'
expect refused 'sh -c "python3 -c '"'"'open(\"f\", \"w\").write(\"x\")'"'"'"'
expect refused 'python3 - <<'"'"'EOF'"'"'
import pathlib
pathlib.Path("f").write_text("x")
EOF'
expect refused 'cat <<EOF | python3
open("f", "w").write("x")
EOF'
expect refused 'echo "$(python3 -c '"'"'open("f", "w").write("x")'"'"')"'
expect refused 'ssh host "python3 -c '"'"'open(\"f\", \"w\").write(\"x\")'"'"'"'
expect refused 'git commit -m "python3 calls write_text" && git -C ~/repos/uim rebase --exec "python3 x.py" main'
expect passed 'python3 -c "print(1)"'
expect passed 'git commit -m "the python script calls write_text"'
expect passed 'git commit -F - <<EOF
A subject

python3 -c "open('"'"'f'"'"', '"'"'w'"'"')" is refused
EOF'
expect passed 'grep -n "python3 .*write_text" .claude/hooks/guard-bash.sh 2>&1 | head -3'
expect passed "ruby -ropen-uri -e 'puts 1'"
expect passed "ruby -ne 'print if /i/' file"

# A shell loop that waits.
expect refused 'until grep -q done log; do sleep 5; done'
expect refused 'while pgrep -f zig; do :; done'
expect refused 'while ! test -f out
do
    sleep 1
done'
expect refused 'bash -c "until test -f out; do sleep 1; done"'

expect refused 'for i in 1 2 3 4 5; do test -f out && break; sleep 2; done'
expect refused 'for i in $(seq 60); do pgrep -f zig || break; done'
expect refused 'if true; then while pgrep zig; do :; done; fi'
expect refused 'ls && until test -f out; do sleep 1; done'

expect passed 'echo while sleep'
expect passed 'git log --grep until -- sleep.zig'
expect passed 'for f in a b; do echo "$f"; done'
expect passed 'grep -n "until .* sleep" .claude/hooks/guard-bash.sh'
expect passed 'git commit -m "No loop waits: until a line comes, no sleep"'
expect passed 'while read -r line; do echo "$line"; done < file'

# The hook is registered for Monitor too, whose call it reads as it reads one of Bash.
jq -e '[.hooks.PreToolUse[] | select(.hooks[].command | endswith("guard-bash.sh")) | .matcher]
    == ["Bash|Monitor"]' "$(dirname "$0")/../settings.json" >/dev/null || {
    echo 'settings.json registers guard-bash.sh for another matcher than Bash|Monitor'
    wrong=$((wrong + 1))
}
monitor=$(jq -n '{tool_name: "Monitor", tool_input: {command: "until test -f out; do sleep 1; done",
    description: "waits", timeout_ms: 1000, persistent: false}}' | "$hook")
echo "$monitor" | grep -q '"deny"' || {
    echo 'passed, not refused: a call of Monitor with a loop that waits'
    wrong=$((wrong + 1))
}

# A run that holds a simulation, on battery.
GITDESK_POWER="Now drawing from 'Battery Power'"
expect refused 'tools/slot.sh test zig build test'
expect refused 'tools/slot.sh test zig build test-sim'
expect refused 'tools/slot.sh test zig build test-sim -Doptimize=ReleaseSafe > sim.log 2>&1; echo "exit $?"'
expect refused "cd ~/repos/uim && $project/tools/slot.sh test zig build test --summary all"
expect refused 'tools/slot.sh test zig build test-sim-daily -Dseeds=7,12'
expect refused 'tools/slot.sh test zig build probe -Dprobe-messages=40'
expect passed 'tools/slot.sh test zig build test-fast'
expect passed 'tools/slot.sh test zig build test-git -Dtest-filter=stash'
expect passed 'tools/slot.sh smoke zig build smoke -- test'
expect passed 'git commit -m "The suite: tools/slot.sh test zig build test"'
expect passed 'zig build'

# The reason names the slot script of the checkout the hook runs for.
reason=$(jq -n '{tool_input: {command: "zig build test"}}' | CLAUDE_PROJECT_DIR=/x/GitDesk "$hook")
case $reason in
*"/x/GitDesk/tools/slot.sh test zig build test"*) ;;
*)
    echo 'the reason of a suite outside a slot names no slot script of $CLAUDE_PROJECT_DIR'
    wrong=$((wrong + 1))
    ;;
esac

# line-length.sh counts characters: 120 of them with umlauts and marks pass, 121 are named.
long=$(mktemp -d)
trap 'rm -r "$long"' EXIT
printf '%s\n' "$(printf 'ä “x” %.0s' $(seq 20))" >"$long/a.md"
printf 'one line\n%s\n' "$(printf 'ä “x” %.0s' $(seq 20))." >"$long/b.md"
named() {
    jq -n --arg file "$1" '{tool_input: {file_path: $file}}' | "$(dirname "$0")/line-length.sh" | jq -r '.reason'
}
[ -z "$(named "$long/a.md")" ] || {
    echo 'named, not passed: a line of 120 characters with umlauts and typographic marks'
    wrong=$((wrong + 1))
}
case $(named "$long/b.md") in
*": 2. Keep lines within 120.") ;;
*)
    echo 'passed, not named: line 2, of 121 characters'
    wrong=$((wrong + 1))
    ;;
esac

[ "$wrong" -eq 0 ] || exit 1
echo "the hooks decide every command and line as expected"
