#!/bin/bash
# Frame simulation of the Super Locomotive core of the fork (dev only, PORTING_SPEC.md
# section 3a): suprloco_tb.v with the project's core files and ROM files.
#   fork      fork tree (make roms and make project done)
#   work dir  new or empty directory for the xsim outputs
#   plusargs  FRAMES=<n> COIN=<frame> WRITE=<first frame> STEP=<frames>
#
# Usage: [VIVADO=<path>] run.sh <fork> <work dir> [<plusarg> ...]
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
"$bin/xvhdl" "$R"/SuprLoco_ipcores/t80/{T80_MCode,T80_ALU,T80_Reg,T80,T80pa}.vhd > xvhdl.out
"$bin/xvlog" --relax "$R"/SuprLoco_components/*.v "$R/SuprLoco_ipcores/jt8255.v" \
    "$R"/SuprLoco_ipcores/jt89/{jt89,jt89_noise,jt89_vol,jt89_mixer,jt89_tone}.v \
    "$FORK/basys3/suprloco_basys3.srcs/sources_1/new/SuprLoco_top_vivado.v" \
    "$HERE/suprloco_tb.v" > xvlog.out
"$bin/xelab" -debug off --relax suprloco_tb -s suprloco_tb > xelab.out
args=()
for p in "$@"; do args+=(-testplusarg "$p"); done
"$bin/xsim" suprloco_tb -R ${args[@]+"${args[@]}"} > xsim.out
grep -E '^(frame|ERROR)' xsim.out
