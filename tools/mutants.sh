#!/bin/bash
# Plants faults in the app core, one at a time, and runs one stage of tests on each:
#
#     tools/mutants.sh fast <out> <n>...
#     tools/mutants.sh probe <out> <messages> <n>...
#
# For each place <n> of `tools/mutate.zig`: plants the fault, runs the stage, appends what it
# found to <out>, and takes the fault back. Run it in a worktree of its own: it changes src/, and
# refuses to start where src/ holds changes that aren't committed. A place the mutator doesn't
# have is noted as `none`; a mutator that doesn't compile, or is called wrong, stops the run.
#
# `fast` runs `zig build test-fast` and appends a line: `FAST <n> passed`, `FAST <n> failed`
# with the first line that says so, `FAST <n> compile-error` with the compiler's, or
# `FAST <n> timeout`.
#
# `probe` runs `zig build probe` with <messages> messages a seed: the exploration of
# `zig build test` and the sessions through a host (test/mutant_probe_test.zig). It appends
# what the mutator and the probe print, then `END <n>`. A fault that doesn't compile is noted
# as such. MUTANTS_FLAGS holds more for `zig build`, as -Doptimize=ReleaseSafe.
set -u
usage="usage: tools/mutants.sh fast <out> <n>... | tools/mutants.sh probe <out> <messages> <n>..."
[ $# -ge 2 ] || { echo "$usage" >&2; exit 2; }
mode=$1
out=$2
shift 2
case $mode in
fast) ;;
probe)
    [ $# -ge 1 ] || { echo "$usage" >&2; exit 2; }
    messages=$1
    shift
    ;;
*) echo "$usage" >&2; exit 2 ;;
esac
cd "$(dirname "$0")/.."
# The cache the builds go to, the worktree's own: the one a session names in ZIG_LOCAL_CACHE_DIR
# is every other build's too, which the cap below would empty under them.
cache=$PWD/.zig-cache
export ZIG_LOCAL_CACHE_DIR=$cache

fast() {
    local n=$1 log status
    log=$(timeout 900 zig build test-fast 2>&1)
    status=$?
    if [ "$status" -eq 0 ]; then
        echo "FAST $n passed" >>"$out"
    elif [ "$status" -eq 124 ]; then
        echo "FAST $n timeout" >>"$out"
    elif echo "$log" | grep -q "^[^ ]*\.zig:[0-9]*:[0-9]*: error: "; then
        # The compiler refused the fault: no test ran on it.
        echo "FAST $n compile-error $(echo "$log" | grep -m1 "\.zig:[0-9]*:[0-9]*: error: " | cut -c1-200)" >>"$out"
    else
        echo "FAST $n failed $(echo "$log" | grep -m1 "error: \|FAIL\|panic: " | cut -c1-200)" >>"$out"
    fi
}

probe() {
    local n=$1 log status
    # shellcheck disable=SC2086
    log=$(timeout 1500 zig build probe -Dprobe-messages="$messages" ${MUTANTS_FLAGS:-} 2>&1)
    status=$?
    echo "$log" | grep "^PROBE" >>"$out"
    if [ "$status" -eq 124 ]; then
        echo "PROBE timeout" >>"$out"
    elif echo "$log" | grep -q "panic: \|terminated with signal\|Segmentation fault"; then
        # The fault ends the test: no setup is needed to find it.
        echo "PROBE crashed $(echo "$log" | grep -m1 "panic: \|Segmentation fault" | cut -c1-160)" >>"$out"
    elif ! echo "$log" | grep -q "^PROBE hosted killed"; then
        echo "PROBE compile-error $(echo "$log" | grep -m1 "error: " | cut -c1-160)" >>"$out"
    fi
    echo "END $n" >>"$out"
}

# Each fault is taken back by checking src/ out, which would throw away work that stands there.
git diff --quiet HEAD -- src || {
    echo "src/ has changes that aren't committed: commit them, or run in a worktree of its own" >&2
    exit 1
}
# The mutator is built once, outside the cache that is emptied below: where it ran through
# `zig run`, a mutator that doesn't compile would exit with 1, as one without the place does.
mutator_dir=$(mktemp -d)
trap 'git checkout -q -- src; rm -rf "$mutator_dir"' EXIT
mutator=$mutator_dir/mutate
zig build-exe tools/mutate.zig -femit-bin="$mutator" 2>>"$out" || {
    echo "tools/mutate.zig doesn't compile" | tee -a "$out" >&2
    exit 1
}
for n in "$@"; do
    # Each fault builds anew, and the cache keeps every build: past 8 GB it is emptied.
    [ "$(du -sk "$cache" 2>/dev/null | cut -f1)" -gt 8000000 ] 2>/dev/null && rm -rf "$cache"
    # A fault that can't be taken back would stand under the next: the run stops.
    git checkout -q -- src || { echo "src not restored before $n" | tee -a "$out" >&2; exit 1; }
    "$mutator" apply "$n" 2>>"$out"
    status=$?
    if [ "$status" -eq 1 ]; then
        # The mutator has no place <n>.
        if [ "$mode" = fast ]; then echo "FAST $n none" >>"$out"; else echo "MUTANT $n none" >>"$out"; fi
        continue
    elif [ "$status" -ne 0 ]; then
        # A wrong call: every place after would fail the same.
        echo "tools/mutate.zig exited with $status at $n" | tee -a "$out" >&2
        exit 1
    fi
    "$mode" "$n"
done
