#!/bin/bash
# Build check of the fork's original Quartus project (MiSTer cores, forks/SPEC.md
# section 5): copies the fork to /tmp/<PRJ>_quartus/ and runs a full Quartus compile
# there. No write to the fork. With REF, the files of that git ref (git archive), else
# the fork's non-ignored working tree files. Reports errors, the fitter summary and the
# RAM summary of the analysis and synthesis report (its MIF column names the
# initialization file of each RAM). Exit status 1 on errors.
#
# Usage: FORK=<fork> [REF=<git ref>] [QUARTUS_SH=<path>] quartus.sh

set -euo pipefail

. "$(dirname "$0")/env.sh"

QUARTUS_SH="${QUARTUS_SH:-/tools/intelFPGA_lite/17.0/quartus/bin/quartus_sh}"
work="/tmp/${PRJ}_quartus"

[ -x "$QUARTUS_SH" ] || { echo "error: quartus_sh not found: $QUARTUS_SH (set QUARTUS_SH)" >&2; exit 1; }
qpf="$(cd "$ROOT" && ls ./*.qpf 2> /dev/null | head -1)"
[ -n "$qpf" ] || { echo "error: no .qpf in $ROOT" >&2; exit 1; }
rev="$(basename "$qpf" .qpf)"

rm -rf "$work"
mkdir -p "$work"
if [ -n "${REF:-}" ]; then
    git -C "$ROOT" archive "$REF" | tar -x -C "$work"
    echo "sources: $REF ($(git -C "$ROOT" rev-parse --short "$REF"))"
else
    # NUL-separated: file names with spaces (MRA files)
    git -C "$ROOT" ls-files -z -co --exclude-standard |
        (cd "$ROOT" && while IFS= read -r -d '' f; do
            if [ -f "$f" ]; then printf '%s\0' "$f"; fi; done |
            xargs -0 cp --parents -t "$work")
    echo "sources: working tree"
fi

status=0
(cd "$work" && "$QUARTUS_SH" --flow compile "$rev") > "$work/quartus_sh.log" 2>&1 || status=$?

echo "quartus_sh exit status: $status (log: $work/quartus_sh.log)"
{ grep -h '^Error' "$work/quartus_sh.log" || true; } | sort -u | head -20
map="$(find "$work" -name "$rev.map.rpt" | head -1)"
fit="$(find "$work" -name "$rev.fit.summary" | head -1)"
[ -n "$fit" ] && cat "$fit"
if [ -n "$map" ]; then
    echo
    # the RAM summary table of the analysis and synthesis report
    sed -n '/; Analysis & Synthesis RAM Summary/,/^$/p' "$map"
fi
sof="$(find "$work" -name "$rev.sof" | head -1)"
[ -n "$sof" ] && echo "bitstream: $sof" || { echo "no bitstream produced"; status=1; }
exit "$status"
