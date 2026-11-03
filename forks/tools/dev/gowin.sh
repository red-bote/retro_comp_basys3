#!/bin/bash
# Build check of the fork's original Gowin board project (forks/SPEC.md section 5):
# copies the fork's non-ignored files and the generated PROM VHDL (<SRC_DIR>/proms/) to
# /tmp/<PRJ>_gowin/ (Gowin writes into the project's impl/, which upstream tracks) and
# runs synthesis, place and route with gw_sh there. No write to the fork. Reports
# errors, warnings and the resource summary; exit status 1 on errors.
#
# Usage: FORK=<fork> [GW_SH=<path>] gowin.sh   (run make roms in the fork first)

set -euo pipefail

. "$(dirname "$0")/env.sh"

GW_SH="${GW_SH:-/tools/Gowin/IDE/bin/gw_sh}"
work="/tmp/${PRJ}_gowin"

[ -x "$GW_SH" ] || { echo "error: gw_sh not found: $GW_SH (set GW_SH)" >&2; exit 1; }
gprj="$(cd "$ROOT/$SRC_DIR" && ls ./*.gprj 2> /dev/null | head -1)"
[ -n "$gprj" ] || { echo "error: no .gprj in $ROOT/$SRC_DIR" >&2; exit 1; }
ls "$ROOT/$SRC_DIR"/proms/*.vhd > /dev/null 2>&1 ||
    { echo "error: no PROM VHDL in $ROOT/$SRC_DIR/proms (run make roms in the fork)" >&2; exit 1; }

rm -rf "$work"
mkdir -p "$work"
{ git -C "$ROOT" ls-files -co --exclude-standard
  (cd "$ROOT" && find "$SRC_DIR"/proms -name '*.vhd')   # also proms/<subdir>/ (DK: snd/)
} | sort -u | (cd "$ROOT" && while read -r f; do if [ -f "$f" ]; then echo "$f"; fi; done |
    xargs cp --parents -t "$work")

status=0
# gw_sh creates a Qt application: run it headless (offscreen, no DISPLAY, which would
# make Qt open a GLX context).
(cd "$work/$SRC_DIR" &&
    env -u DISPLAY QT_QPA_PLATFORM=offscreen GPRJ="$work/$SRC_DIR/${gprj#./}" \
        "$GW_SH" "$TOOLS/gowin.tcl") > "$work/gw_sh.log" 2>&1 || status=$?

impl="$work/$SRC_DIR/impl"
echo "gw_sh exit status: $status (log: $work/gw_sh.log)"
for log in "$impl"/gwsynthesis/*.log "$impl"/pnr/*.log; do
    [ -f "$log" ] || continue
    printf '%s: %s errors, %s warnings\n' "${log#$work/}" \
        "$(grep -c 'ERROR' "$log" || true)" "$(grep -c 'WARN' "$log" || true)"
done
{ grep -h 'ERROR' "$work/gw_sh.log" "$impl"/gwsynthesis/*.log "$impl"/pnr/*.log \
    2> /dev/null || true; } | sort -u | head -20
ls "$impl"/pnr/*.fs > /dev/null 2>&1 && echo "bitstream: $(ls "$impl"/pnr/*.fs)" ||
    { echo "no bitstream produced"; status=1; }
exit "$status"
