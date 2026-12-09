#!/bin/bash
# Compile and run the missile core test bench (missile_tb.sv) with xsim (dev only).
#   rtl dir   core sources (rtl/ of the fork, or a copy of another version)
#   mem dir   ROM files missile_*.mem (basys3/roms/ of the fork after make roms)
#   work dir  new or empty directory for the xsim outputs, trace.txt, frame_*.ppm
#   plusargs  test bench options, e.g. FRAMES=600 PPM_EVERY=60 (missile_tb.sv)
#   DEFINES   Verilog defines (default: those of the Basys 3 .xpr; DEFINES="" for the
#             upstream code paths, as MiSTer builds them)
#
# Usage: [VIVADO=<path to vivado>] [DEFINES="<name> ..."] run.sh <rtl dir> <mem dir>
#        <work dir> [<plusarg> ...]
set -euo pipefail

if [ $# -lt 3 ]; then
    echo "usage: run.sh <rtl dir> <mem dir> <work dir> [<plusarg> ...]" >&2
    exit 2
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
RTL="$(cd "$1" && pwd)"
MEM="$(cd "$2" && pwd)"
WORK="$3"
shift 3
bin="$(dirname "${VIVADO:-/tools/Xilinx/Vivado/2020.2/bin/vivado}")"
DEFINES="${DEFINES-BC6502_CRES_RDY BC6502_RES_ZERO BC6502_SC_NO_LATCH MISSILE_CLK_CE}"
defs=()
for d in $DEFINES; do
    defs+=(-d "$d=1")
done

mkdir -p "$WORK"
cd "$WORK"
cp "$MEM"/missile_*.mem .
# pokey_noise_filter.v: simulation copy (pokey_noise_filter_sim.v).
srcs=("$RTL"/sync.v "$RTL"/micro.v "$RTL"/missile.v "$RTL"/spram.v "$RTL"/dpram.v
      "$RTL"/dpvram.v "$RTL"/ls42.v "$RTL"/bc6502/bc6502.v "$RTL"/bc6502/addsub.v)
for f in "$RTL"/pokey/*.v; do
    if [ "$(basename "$f")" != pokey_noise_filter.v ]; then
        srcs+=("$f")
    fi
done
srcs+=("$HERE/pokey_noise_filter_sim.v" "$HERE/missile_tb.sv")
"$bin/xvlog" --relax -sv ${defs[@]+"${defs[@]}"} "${srcs[@]}" > xvlog.out
"$bin/xelab" -debug off --relax missile_tb -s missile_tb > xelab.out
plusargs=()
for p in "$@"; do
    plusargs+=(-testplusarg "$p")
done
"$bin/xsim" missile_tb -R ${plusargs[@]+"${plusargs[@]}"} > xsim.out
tail -n 3 xsim.out
