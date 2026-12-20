# The command line of a Bash call as the hooks of .claude/hooks read it, on one line: a `;` where a
# line ended, what is quoted as a `_`, which is an argument still, and the bodies of here-documents
# and the comments left out. It is read from the left, so that an apostrophe within double quotes
# opens nothing. A `\` at the end of a line joins it to the next, and a line that ends within a
# quote is no end of a command.
#
#   printf '%s\n' "$command" | awk -f .claude/hooks/bare.awk
#
# guard-bash.sh and step-calls.sh run it; their tests hold what it leaves of a line.
BEGIN { quote = ""; out = ""; n = 0; h = 1; body = 0 }
{
    if (body) {
        l = $0; sub(/^\t+/, "", l)
        if (l == ending[h]) { h++; if (h > n) body = 0 }
        next
    }
    s = $0; joined = 0
    for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (quote == "") {
            if (c == "\\") {
                if (i == length(s)) { joined = 1; out = out " " }
                else out = out "_"
                i++
            }
            else if (c == "\"" || c == "\047") quote = c
            else if (c == "#" && (i == 1 || substr(s, i - 1, 1) ~ /[ \t;&|(]/)) break
            else if (substr(s, i, 3) == "<<<") { out = out "<<<"; i += 2 }
            else if (substr(s, i, 2) == "<<") {
                rest = substr(s, i + 2); sub(/^-/, "", rest); sub(/^[ \t]*/, "", rest)
                if (match(rest, /^["\047\\]?[A-Za-z_][A-Za-z0-9_]*/)) {
                    word = substr(rest, 1, RLENGTH); gsub(/["\047\\]/, "", word)
                    ending[++n] = word
                }
                out = out "<<"; i++
            }
            else out = out c
        } else if (quote == "\"" && c == "\\") i++
        else if (c == quote) { quote = ""; out = out "_" }
    }
    if (quote == "" && !joined) {
        out = out ";"
        if (h <= n) body = 1
    }
}
END { print out }
