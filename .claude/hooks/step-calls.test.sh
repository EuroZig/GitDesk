#!/bin/sh
# What .claude/hooks/step-calls.sh tells, refuses and lets through, for a sub-agent's transcript of
# 149, 150, 299 and 300 calls and for the main session's. Run it after a change to the hook: it
# prints the calls the hook decided wrongly, and fails if there is one.
set -eu

hook=$(cd "$(dirname "$0")" && pwd)/step-calls.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export TMPDIR="$tmp"
main="$tmp/project/session.jsonl"
mkdir -p "$tmp/project/session/subagents"
wrong=0

# A transcript of $2 calls at $1: per call the row of its tool_use and the row of its result, and
# rows that are no call: the text of a reply, and the request rows that repeat earlier blocks.
transcript() {
    awk -v n="$2" 'BEGIN {
        row = "{\"parentUuid\":\"p\",\"isSidechain\":true,\"type\":\"%s\",\"message\":{\"content\":[%s]}}\n"
        for (i = 1; i <= n; i++) {
            printf row, "assistant", "{\"type\":\"tool_use\",\"id\":\"t" i "\",\"input\":{\"command\":\"ls\"}}"
            printf row, "user", "{\"type\":\"tool_result\",\"tool_use_id\":\"t" i "\",\"content\":\"x\"}"
        }
        printf row, "assistant", "{\"type\":\"text\",\"text\":\"done\"}"
        print "{\"type\":\"api-request-blob\",\"message\":{\"role\":\"assistant\",\"content\":" \
            "[{\"type\":\"tool_use\"},{\"type\":\"tool_use\"}]}}"
    }' >"$1"
}

# What the hook did with a call of tool $1 with input $2 in the session's transcript $3, of
# agent $4, or of the main session where $4 is empty.
decided() {
    out=$(jq -n --arg tool "$1" --argjson input "$2" --arg transcript "$3" --arg agent "$4" '{
        session_id: "session", transcript_path: $transcript, hook_event_name: "PreToolUse",
        tool_name: $tool, tool_input: $input} + (if $agent == "" then {} else
        {agent_id: $agent, agent_type: "gitdesk-step"} end)' | "$hook")
    case $out in
    '') echo passed ;;
    *'"deny"'*) echo refused ;;
    *additionalContext*) echo told ;;
    *) echo "printed $out" ;;
    esac
}

expect() {
    got=$(decided "$2" "$3" "$main" "${agent-}")
    [ "$got" = "$1" ] && return 0
    printf '%s, not %s, at %s calls of agent "%s": %s %s\n' "$got" "$1" "$calls" "${agent-}" "$2" "$3"
    wrong=$((wrong + 1))
}

bash_() { jq -n --arg command "$1" '{command: $command}'; }
edit='{"file_path":"/x/src/app.zig","old_string":"a","new_string":"b"}'

at() {
    calls=$1
    transcript "$tmp/project/session/subagents/agent-$agent.jsonl" "$calls"
}

agent=a1
at 149
expect passed Edit "$edit"
expect passed Bash "$(bash_ 'ls -la')"

at 150
expect told Bash "$(bash_ 'ls -la')"
expect passed Bash "$(bash_ 'ls -la')"
expect passed Edit "$edit"

at 299
expect passed Edit "$edit"
expect passed Bash "$(bash_ 'git push')"

at 300
expect refused Edit "$edit"
expect refused Write '{"file_path":"/x/a","content":"b"}'
expect refused Agent '{"prompt":"go on"}'
expect refused WebFetch '{"url":"https://example.com","prompt":"x"}'
expect passed Read '{"file_path":"/tmp/run.log"}'
expect passed Grep '{"pattern":"FAIL","path":"/tmp/run.log"}'
expect passed SubagentHandback '{"message":"what is left"}'
expect passed Bash "$(bash_ 'git status')"
expect passed Bash "$(bash_ 'git diff --stat main')"
expect passed Bash "$(bash_ 'git add .claude/hooks/step-calls.sh && git commit -m "One; rm -rf src" -m "Issue: x"')"
expect passed Bash "$(bash_ 'git commit -F - <<'"'"'EOF'"'"'
A subject
rm -rf src; ls
EOF')"
expect passed Bash "$(bash_ 'git commit -m "A subject

rm -rf src; ls" -m "Issue: x"')"
expect passed Bash "$(bash_ 'git commit \
  -m "A subject"')"
expect passed Bash "$(bash_ '# what is left'"'"'s in the log
grep -n FAIL /tmp/fast.log')"
expect passed Bash "$(bash_ 'cd /x/worktree && git rebase main && git log --oneline -3')"
expect passed Bash "$(bash_ 'git -C /x/worktree show --stat HEAD')"
expect passed Bash "$(bash_ 'zig fmt src/app.zig')"
expect passed Bash "$(bash_ 'tools/slot.sh test zig build test-fast > /tmp/f.log 2>&1; echo "exit $?"')"
expect passed Bash "$(bash_ '/x/tools/slot.sh test zig build test-git -Dtest-filter=stash 2>&1 | tail -5')"
expect passed Bash "$(bash_ 'tools/cloud-run.sh -k dev -t ccx53 -m 60 -o /tmp/c zig build test-fast --summary all')"
expect passed Bash "$(bash_ 'grep -n FAIL /tmp/fast.log | head -20')"
expect passed Bash "$(bash_ 'git issue comment bf6de66 -m "What is left: the docs"')"
expect passed Bash "$(bash_ 'git issue create "A step left" -l todo')"
expect refused Bash "$(bash_ 'ls -la')"
expect refused Bash "$(bash_ 'zig build test-fast')"
expect refused Bash "$(bash_ 'git push')"
expect refused Bash "$(bash_ 'git reset --hard main')"
expect refused Bash "$(bash_ 'git issue close bf6de66')"
expect refused Bash "$(bash_ 'tools/cloud-run.sh -x dev')"
expect refused Bash "$(bash_ 'git commit -m "x" && rm -rf src')"
expect refused Bash "$(bash_ 'git commit -F - <<EOF
A subject
EOF
rm -rf src')"
expect refused Bash "$(bash_ 'tools/slot.sh test zig build test-fast | tee src/out.zig')"

# A transcript_path that is the sub-agent's own.
got=$(decided Edit "$edit" "$tmp/project/session/subagents/agent-a1.jsonl" a1)
[ "$got" = refused ] || { echo "$got, not refused, where transcript_path is the sub-agent's"; wrong=$((wrong + 1)); }

# A sub-agent whose transcript is not there yet is let through.
agent=a2
calls=none
expect passed Edit "$edit"

# The main session, at any count.
agent=
for n in 149 150 299 300 450; do
    calls=$n
    transcript "$main" "$n"
    expect passed Edit "$edit"
    expect passed Bash "$(bash_ 'ls -la')"
    expect passed Bash "$(bash_ 'git push')"
done

[ "$wrong" -eq 0 ] || exit 1
echo "the hook decides every call as expected"
