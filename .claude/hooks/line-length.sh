#!/bin/sh
# PostToolUse hook for Edit and Write: names the lines over 120 characters of the file that was
# written, where it is a file of the project's own. A line that can't be broken is left alone:
# one word after its indent and its mark of a comment or a list, such as a link by itself, a row
# of a table, and a line of a diagram drawn with box characters.
set -eu

file=$(jq -r '.tool_input.file_path // empty')

case $file in
*/third_party/* | */.zig-cache/* | */zig-out/*) exit 0 ;;
*.zig | *.swift | *.sh | *.md) ;;
*) exit 0 ;;
esac
[ -f "$file" ] || exit 0

# Perl reads the file as UTF-8 and counts characters, where the awk of macOS counts bytes.
long=$(perl -CSD -Mutf8 -ne 'chomp;
    next unless length > 120;
    (my $rest = $_) =~ s/^\s*(\/\/[\/!]?|#|[-*>]|[0-9]+\.)?\s*//;
    next if $rest =~ /^\|/ || /[│┌└├─]/;
    push @long, $. if $rest =~ /\s/;
    END { print join ", ", @long }' "$file")
[ -n "$long" ] || exit 0

jq -n --arg reason "Lines over 120 characters in $file: $long. Keep lines within 120." \
    '{decision: "block", reason: $reason}'
