#!/bin/bash
# Core simulation of the Freeze port with xsim (dev only, PORTING_SPEC.md section 3a):
# freeze_tb.v, the CPUs run from the ROM files. About 6 s per frame.
#   fork      fork tree (make roms and make project done)
#   work dir  new or empty directory for the xsim outputs and frame.ppm
#   plusargs  FRAMES=<n> DSW2=<hex> (freeze_tb.v)
#
# Usage: [VIVADO=<path to vivado>] run.sh <fork> <work dir> [<plusarg> ...]
set -euo pipefail

if [ $# -lt 2 ]; then
    echo "usage: run.sh <fork> <work dir> [<plusarg> ...]" >&2
    exit 2
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
FORK="$(cd "$1" && pwd)"
WORK="$2"
shift 2
bin="$(dirname "${VIVADO:-/tools/Xilinx/Vivado/2020.2/bin/vivado}")"
R="$FORK/rtl"
mkdir -p "$WORK"
cd "$WORK"
cp "$FORK"/basys3/roms/*.mem .
# --relax: video.v uses signals before their declaration.
"$bin/xvlog" -sv --relax "$R"/tv80/tv80_{alu,mcode,reg,core}.v "$R/tv80/tv80s.v" \
    "$R"/jt49/jt49_{cen,div,noise,eg,exp}.v "$R/jt49/jt49.v" \
    "$R"/fw/{clk_en,ram,hvgen}.v "$R"/mcpu/*.v "$R"/scpu/*.v "$R"/video/*.v \
    "$R/decode.v" "$R/core.v" \
    "$FORK/basys3/freeze_basys3.srcs/sources_1/new/dpram_vivado.v" \
    "$HERE/freeze_tb.v" > xvlog.out
"$bin/xelab" -debug off --relax freeze_tb -s freeze_tb > xelab.out
args=()
for a in "$@"; do args+=(-testplusarg "$a"); done
"$bin/xsim" freeze_tb -R ${args[@]+"${args[@]}"} | grep '^frame'
