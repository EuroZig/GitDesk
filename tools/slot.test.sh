#!/bin/sh
# What tools/slot.sh keeps of a run, with slots and a log of its own in a folder of `mktemp -d`.
# Run it after a change to slot.sh: it prints each thing it finds wrong, and fails if there is
# one.
set -eu

slot=$(cd "$(dirname "$0")" && pwd -P)/slot.sh
wrong=0
place=$(mktemp -d)
trap 'rm -rf "$place"' EXIT
GITDESK_SLOTS=$place/slots
GITDESK_SLOT_LOG=$place/slots.tsv
export GITDESK_SLOTS GITDESK_SLOT_LOG
runs=$place/runs

check() {
    [ "$1" = "$2" ] && return 0
    printf '%s: %s, not %s\n' "$3" "${1:-nothing}" "${2:-nothing}"
    wrong=$((wrong + 1))
}

# Runs slot.sh with the arguments, its output in `$place/out` and its errors in `$place/err`,
# and sets `status`.
run() {
    status=0
    "$slot" "$@" >"$place/out" 2>"$place/err" || status=$?
}

# The column `$1` of the log's last line.
column() {
    tail -n 1 "$GITDESK_SLOT_LOG" | cut -f "$1"
}

files() {
    find "$runs" -type f | wc -l | tr -d ' '
}

# A run that fails: its status passed on, its output and its errors each where they went, and
# both kept in the file its line names.
run test sh -c 'echo out; echo err >&2; exit 3'
check "$status" 3 'the status of a run that fails'
check "$(cat "$place/out")" out 'the output of a run that fails'
check "$(cat "$place/err")" err 'the errors of a run that fails'
check "$(column 5)" 3 'the status in the line of a run that fails'
failed=$(column 8)
check "$(dirname "$failed")" "$runs" 'the folder of the file of a run that fails'
check "$(sort "$failed" 2>/dev/null | tr '\n' ' ')" 'err out ' 'what the file of a run that fails holds'
check "$(files)" 1 'the files after a run that fails'

# A run that passes: its file removed, and none named.
run test sh -c 'echo fine; echo noted >&2'
check "$status" 0 'the status of a run that passes'
check "$(cat "$place/out")" fine 'the output of a run that passes'
check "$(cat "$place/err")" noted 'the errors of a run that passes'
check "$(column 8)" - 'the file named by a run that passes'
check "$(files)" 1 'the files after a run that passes'

# The command's own 75 is a run, not a slot that was not free.
run test sh -c 'exit 75'
check "$status" 75 "the status of a command's own 75"
[ "$(column 4)" != - ] || check - 'its seconds' "the run of a command's own 75"
[ -f "$(column 8)" ] || check "$(column 8)" 'a file' "the file of a command's own 75"

# A run that gets no slot: 75, and no file.
before=$(files)
lockf -k -s "$GITDESK_SLOTS/test-1" sleep 3 &
first=$!
lockf -k -s "$GITDESK_SLOTS/test-2" sleep 3 &
second=$!
sleep 1
GITDESK_SLOT_WAIT=0 run test sh -c 'echo ran'
check "$status" 75 'the status of a run that gets no slot'
check "$(cat "$place/out")" '' 'the output of a run that gets no slot'
check "$(column 4)" - 'the run of a run that gets no slot'
check "$(column 8)" - 'the file named by a run that gets no slot'
check "$(files)" "$before" 'the files after a run that gets no slot'
wait "$first" "$second"

# A run ended by a TERM: 143, its slot free, and what it printed kept.
"$slot" test sh -c 'echo started; exec sleep 30' >"$place/out" 2>"$place/err" &
ended=$!
tries=0
while ! grep -q started "$place/out" && [ "$tries" -lt 50 ]; do
    sleep 0.1
    tries=$((tries + 1))
done
kill -TERM "$ended"
status=0
wait "$ended" || status=$?
check "$status" 143 'the status of a run ended by a TERM'
check "$(column 5)" 143 'the status in the line of a run ended by a TERM'
check "$(cat "$(column 8)" 2>/dev/null)" started 'what the file of a run ended by a TERM holds'
for free in 1 2; do
    lockf -k -s -t 0 "$GITDESK_SLOTS/test-$free" true || check taken free "slot $free after a TERM"
done

# A command that leaves a process running, which holds what it writes to: whatever reads the
# output ends with the command, not with what it left.
start=$(date +%s)
left=$("$slot" test sh -c 'sleep 5 & echo left' 2>&1 | cat)
check "$left" left 'the output of a command that leaves a process running'
[ $(($(date +%s) - start)) -lt 4 ] || check 'with what it left' 'with the command' 'the end of its reader'

# Of the files of the runs that fail, the newest GITDESK_SLOT_RUNS are kept.
for n in 1 2 3 4 5; do
    GITDESK_SLOT_RUNS=3 run test sh -c "echo $n; exit 1"
done
check "$(files)" 3 'the files kept with a cap of 3'
newest=$(tail -n 3 "$GITDESK_SLOT_LOG" | cut -f 8 | while IFS= read -r f; do cat "$f" 2>/dev/null; done | tr '\n' ' ')
check "$newest" '3 4 5 ' 'what the files kept with a cap of 3 hold'

[ "$wrong" -eq 0 ] || exit 1
