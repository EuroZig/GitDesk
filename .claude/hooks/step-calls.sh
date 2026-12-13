#!/bin/sh
# PreToolUse hook for every tool: holds a sub-agent to the calls of a step (CLAUDE.md, "How to
# work here"). The main session is left alone: only a sub-agent's call carries `agent_id`.
#
#   at 150 calls  the sub-agent is told, once, that it is past a step: one on Sonnet stops there
#   from 300 on   what is no commit, no check in a slot and no report is refused:
#                 Read and Grep, of a run's output among the rest;
#                 SubagentHandback, the report;
#                 Bash, where each command of the line is one of
#                   git status, diff, add, commit, rebase, log, show (also as git -C <dir> …),
#                   git issue comment, git issue create,
#                   zig fmt,
#                   tools/slot.sh …, tools/cloud-run.sh -k dev …,
#                   cd, and grep, tail, head, wc, echo to read and print what a run wrote.
#
# The calls are the tool_use blocks of the sub-agent's own transcript, counted with grep: a
# transcript of many MB is counted in a fraction of a second, and holds the calls of a sub-agent
# resumed in a later turn too. The rows `api-request-*` repeat the blocks of earlier rows and are
# not counted. The transcript is the input's `transcript_path` where that is the sub-agent's,
# `subagents/agent-<agent_id>.jsonl` beside the main session's where it is the main session's.
# That the sub-agent was told is a file in $TMPDIR/gitdesk-step-calls.
#
# What is quoted is no command: a commit's message may hold a `;`. The hook holds an agent to a
# rule, and is no guard against one that hides a command in a quote. On any error it lets the
# call through and says nothing.
#
# .claude/hooks/step-calls.test.sh holds what it tells, refuses and lets through.
set -u

pass() { exit 0; }

input=$(cat) || pass
command -v jq >/dev/null 2>&1 || pass

agent=$(printf '%s' "$input" | jq -r '.agent_id // empty' 2>/dev/null) || pass
[ -n "$agent" ] || pass
transcript=$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null) || pass
session=$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null) || pass
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty' 2>/dev/null) || pass

case $transcript in
*/subagents/agent-"$agent".jsonl) ;;
*.jsonl) transcript="${transcript%.jsonl}/subagents/agent-$agent.jsonl" ;;
*) pass ;;
esac
[ -f "$transcript" ] || pass

calls=$(grep -v '"type":"api-request' "$transcript" | grep '"type":"assistant"' |
    grep -o '"type":"tool_use"' | wc -l | tr -d ' ') || pass
case $calls in '' | *[!0-9]*) pass ;; esac

[ "$calls" -ge 150 ] || pass

if [ "$calls" -lt 300 ]; then
    told_dir="${TMPDIR:-/tmp}/gitdesk-step-calls"
    told="$told_dir/$session-$agent"
    [ -e "$told" ] && pass
    mkdir -p "$told_dir" 2>/dev/null && : >"$told" 2>/dev/null || pass
    jq -n --arg calls "$calls" '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: (
        "This sub-agent has made " + $calls + " tool calls, past a step of some 150 (CLAUDE.md). " +
        "A step on Sonnet stops here: it reports what it found, and is built again on Opus. " +
        "Past 300 calls only a commit, a check in a slot and the report are let through.")}}' 2>/dev/null
    exit 0
fi

deny() {
    jq -n --arg calls "$calls" '{hookSpecificOutput: {hookEventName: "PreToolUse",
        permissionDecision: "deny", permissionDecisionReason: (
        "One that passes 300 calls commits what stands and passes its checks, reports what is left, " +
        "and stops. (CLAUDE.md) This sub-agent has made " + $calls + " tool calls. Let through are " +
        "Read, Grep, the report (SubagentHandback), git status, diff, add, commit, rebase, log and show, " +
        "git issue comment and create, zig fmt, tools/slot.sh, tools/cloud-run.sh -k dev, and grep, " +
        "tail, head, wc and echo on what a run wrote.")}}' 2>/dev/null
    exit 0
}

case $tool in
Read | Grep | SubagentHandback) pass ;;
Bash) ;;
*) deny ;;
esac

line=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null) || pass

# The line with what is quoted and the bodies of here-documents left out, a `;` where a line
# ended, and `2>&1` and `&>` as no `&`.
bare=$(printf '%s\n' "$line" | awk '
    BEGIN { quote = ""; ending = ""; out = "" }
    {
        if (ending != "") {
            l = $0; sub(/^\t+/, "", l)
            if (l == ending) ending = ""
            next
        }
        s = $0
        for (i = 1; i <= length(s); i++) {
            c = substr(s, i, 1)
            if (quote == "") {
                if (c == "\\") { i++; out = out "_" }
                else if (c == "\"" || c == "\047") quote = c
                else if (c == "<" && substr(s, i, 2) == "<<" && substr(s, i, 3) != "<<<") {
                    rest = substr(s, i + 2); sub(/^-/, "", rest); sub(/^[ \t]*/, "", rest)
                    match(rest, /^["\047]?[A-Za-z0-9_]+/)
                    word = substr(rest, 1, RLENGTH); gsub(/["\047]/, "", word)
                    if (word != "") pending = word
                    out = out "<<"; i++
                }
                else out = out c
            } else if (quote == "\"" && c == "\\") i++
            else if (c == quote) { quote = ""; out = out "_" }
        }
        out = out ";"
        if (pending != "" && quote == "") { ending = pending; pending = "" }
    }
    END { print out }
') || pass
bare=$(printf '%s' "$bare" | sed -E -e 's/[0-9]*>&[0-9-]+/ /g' -e 's/&>/>/g') || pass

allowed='^(cd|echo|grep|tail|head|wc)([[:space:]]|$)'
allowed="$allowed|^git( +-C +[^[:space:]]+)? +(status|diff|add|commit|rebase|log|show)([[:space:]]|$)"
allowed="$allowed|^git( +-C +[^[:space:]]+)? +issue +(comment|create)([[:space:]]|$)"
allowed="$allowed|^zig +fmt([[:space:]]|$)"
allowed="$allowed|^([^[:space:]]*/)?tools/slot\\.sh([[:space:]]|$)"
allowed="$allowed|^([^[:space:]]*/)?tools/cloud-run\\.sh( .*)? +-k +dev([[:space:]]|$)"

refused=$(printf '%s' "$bare" | tr ';&|' '\n\n\n' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' |
    grep -v '^$' | grep -Ev -e "$allowed") || true
[ -z "$refused" ] || deny
exit 0
