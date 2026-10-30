#!/bin/bash
# Normalize one text file in place (forks/SPEC.md section 6): CRLF/CR -> LF; .vhd tabs
# expanded to spaces (tab stop 4, no re-indent). Trailing whitespace and the presence or
# absence of a final newline are kept. Check: content with all whitespace removed is unchanged, else the file is
# restored and the script fails. Binary files are left alone. Idempotent.
#
# Usage: normalize_file.sh <file>

set -euo pipefail

f="${1:?usage: normalize_file.sh <file>}"

grep -Iq . "$f" || exit 0   # binary

squash() { tr -d ' \t\r\n\f\v' < "$1"; }

before="$(mktemp)"
cp "$f" "$before"

sed -i -e 's/\r$//' -e 's/\r/\n/g' "$f"
case "$f" in
    *.vhd|*.VHD) expand -t 4 "$f" > "$f.tmp" && mv "$f.tmp" "$f" ;;
esac

status=0
if ! cmp -s <(squash "$before") <(squash "$f"); then
    echo "error: non-whitespace change in $f; restored" >&2
    cp "$before" "$f"
    status=1
fi
rm -f "$before"
exit "$status"
