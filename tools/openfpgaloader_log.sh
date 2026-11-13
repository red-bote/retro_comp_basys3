#!/bin/bash
# Run openFPGALoader and log each run, to track USB-JTAG disconnects (tools/SPEC.md
# section 1). Install as a PATH shim: ln -s <this script> ~/.local/bin/openFPGALoader
#
# Usage: openFPGALoader <args>          (through the shim, e.g. from make load)
#        openfpgaloader_log.sh <args>
#        openfpgaloader_log.sh --stats  (per-day summary of the log)
#
# Environment: OFL_LOG (log file), OFL_REAL (path of the real openFPGALoader).

set -uo pipefail

LOG="${OFL_LOG:-$HOME/.local/state/openfpgaloader/usb.csv}"
USB_ID="0403:6010"   # Digilent FTDI FT2232H (Basys 3 USB-JTAG)
HEADER="start,seconds,exit,dev_before,dev_after,args,error"

if [ "${1:-}" = "--stats" ]; then
    if [ ! -f "$LOG" ]; then
        echo "no log yet: $LOG"
        exit 0
    fi
    # per day: runs, failures, device missing before, device missing after
    awk -F, 'NR > 1 {
            d = substr($1, 1, 10); runs[d]++
            if ($3 != 0) fail[d]++
            if ($4 == 0) mb[d]++
            if ($5 == 0) ma[d]++
        }
        END {
            for (d in runs)
                printf "%-10s %5d %5d %10d %10d\n", d, runs[d], fail[d], mb[d], ma[d]
        }' "$LOG" | sort |
        { printf "%-10s %5s %5s %10s %10s\n" day runs fail dev_before dev_after; cat; }
    exit 0
fi

# Real openFPGALoader: OFL_REAL, else the first one in PATH that is not this script.
self="$(readlink -f "$0")"
real="${OFL_REAL:-}"
if [ -z "$real" ]; then
    while IFS= read -r cand; do
        if [ "$(readlink -f "$cand")" != "$self" ]; then
            real="$cand"
            break
        fi
    done < <(type -ap openFPGALoader)
fi
if [ -z "$real" ]; then
    echo "error: openFPGALoader not found in PATH (set OFL_REAL)" >&2
    exit 127
fi

present() { lsusb -d "$USB_ID" > /dev/null 2>&1 && echo 1 || echo 0; }
csv() { local s="${1//\"/\"\"}"; printf '"%s"' "$s"; }

mkdir -p "$(dirname "$LOG")"
[ -f "$LOG" ] || echo "$HEADER" > "$LOG"

start="$(date +%Y-%m-%dT%H:%M:%S)"
t0="$(date +%s)"
before="$(present)"
out="$(mktemp)"
trap 'rm -f "$out"' EXIT

"$real" "$@" 2>&1 | tee "$out"
rc="${PIPESTATUS[0]}"

after="$(present)"
secs=$(( $(date +%s) - t0 ))
err="$(grep -i -E 'error|fail' "$out" | tail -n 1 | tr -d '\r')"
echo "$start,$secs,$rc,$before,$after,$(csv "$*"),$(csv "$err")" >> "$LOG"
exit "$rc"
