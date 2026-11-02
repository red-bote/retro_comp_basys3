#!/bin/bash
# Append the figures of the last Vivado build in the fork to $META/metrics.csv
# (forks/SPEC.md section 5). Reads the run logs and reports only, no build and no
# write to the fork. A build already recorded (same bitstream time) is skipped.
#
# Usage: FORK=<fork> [NOTE="<text>"] metrics.sh

set -euo pipefail

. "$(dirname "$0")/env.sh"
. "$TOOLS/paths.sh"

runs="$B3/$PRJ.runs"
synth_log="$runs/synth_1/runme.log"
impl_log="$runs/impl_1/runme.log"
bit="$runs/impl_1/$PRJ.bit"
util="$runs/impl_1/${PRJ}_utilization_placed.rpt"
timing="$runs/impl_1/${PRJ}_timing_summary_routed.rpt"
out="$META/metrics.csv"

for f in "$synth_log" "$impl_log" "$bit" "$util" "$timing"; do
    [ -f "$f" ] || { echo "error: $f not found (run make bitstream in the fork)" >&2; exit 1; }
done

# hms <h:m:s> prints seconds
hms() { awk -F: '{ print $1 * 3600 + $2 * 60 + int($3) }' <<< "$1"; }

# elapsed <log> <command>: elapsed of "<command>: Time (s): ... elapsed = h:m:s"
elapsed() {
    local t
    t="$(grep -m1 "^$2: Time (s)" "$1" | sed -E 's/.*elapsed = ([0-9:]+).*/\1/')"
    [ -n "$t" ] && hms "$t" || echo ""
}

# cpu <log> <command>: cpu of "<command>: Time (s): cpu = h:m:s ..."
cpu() {
    local t
    t="$(grep -m1 "^$2: Time (s)" "$1" | sed -E 's/.*cpu = ([0-9:]+).*/\1/')"
    [ -n "$t" ] && hms "$t" || echo ""
}

# phase <log> <phase>: cumulative elapsed at "Finished <phase> : Time (s): ..."
phase() {
    local t
    t="$(grep -m1 "^Finished $2 : Time (s)" "$1" | sed -E 's/.*elapsed = ([0-9:]+).*/\1/')"
    [ -n "$t" ] && hms "$t" || echo ""
}

# util_used <row name>: "Used" column of the first utilization row with that name
util_used() {
    awk -F'|' -v r="$1" '{ n = $2; gsub(/^ +| +$/, "", n) } n == r { u = $3; gsub(/ /, "", u); print u; exit }' "$util"
}

date="$(date -r "$bit" +%Y-%m-%dT%H:%M:%S)"
if [ -f "$out" ] && grep -q "^$date," "$out"; then
    echo "already recorded: $date"
    exit 0
fi

commit="$(git -C "$ROOT" rev-parse --short HEAD)"
[ -z "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ] || commit="$commit+"
vivado="$(grep -m1 -o 'Vivado v[0-9.]*' "$synth_log" | sed 's/Vivado v//')"

synth_s="$(elapsed "$synth_log" synth_design)"
elab_s="$(phase "$synth_log" "RTL Elaboration")"
xb_end="$(phase "$synth_log" "Cross Boundary and Area Optimization")"
xb_start="$(grep -B1000 -m1 "^Start Cross Boundary and Area Optimization" "$synth_log" |
    grep "^Finished .* : Time (s)" | tail -1 | sed -E 's/.*elapsed = ([0-9:]+).*/\1/')"
xbound_s=""
[ -n "$xb_end" ] && [ -n "$xb_start" ] && xbound_s=$((xb_end - $(hms "$xb_start")))
# CPU time depends less on host load than elapsed time
synth_cpu_s="$(cpu "$synth_log" synth_design)"
xbc_end="$(grep -m1 "^Finished Cross Boundary and Area Optimization : Time (s)" "$synth_log" |
    sed -E 's/.*cpu = ([0-9:]+).*/\1/')"
xbc_start="$(grep -B1000 -m1 "^Start Cross Boundary and Area Optimization" "$synth_log" |
    grep "^Finished .* : Time (s)" | tail -1 | sed -E 's/.*cpu = ([0-9:]+).*/\1/')"
xbound_cpu_s=""
[ -n "$xbc_end" ] && [ -n "$xbc_start" ] && xbound_cpu_s=$(( $(hms "$xbc_end") - $(hms "$xbc_start") ))
impl_s=$(( $(elapsed "$impl_log" opt_design) + $(elapsed "$impl_log" place_design) +
           $(elapsed "$impl_log" route_design) ))
bit_s="$(elapsed "$impl_log" write_bitstream)"

lut="$(util_used "Slice LUTs")"
ff="$(util_used "Slice Registers")"
lutram="$(util_used "LUT as Memory")"
bram="$(util_used "Block RAM Tile")"
dsp="$(util_used "DSPs")"
read -r wns whs <<< "$(grep -A6 "Design Timing Summary" "$timing" |
    awk '/^ +-?[0-9]/ { print $1, $5; exit }')"

note="${NOTE:-}"
note="${note//,/;}"

[ -f "$out" ] || echo "date,commit,vivado,synth_s,elab_s,xbound_s,impl_s,bit_s,lut,ff,lutram,bram,dsp,wns,whs,synth_cpu_s,xbound_cpu_s,note" > "$out"
row="$date,$commit,$vivado,$synth_s,$elab_s,$xbound_s,$impl_s,$bit_s,$lut,$ff,$lutram,$bram,$dsp,$wns,$whs,$synth_cpu_s,$xbound_cpu_s,$note"
echo "$row" >> "$out"
echo "appended to $out:"
echo "$row"
