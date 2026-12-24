#!/bin/bash
# Core simulation of the Arabian port with xsim (dev only, PORTING_SPEC.md section 3a):
# arabian_tb.sv, the core with the ROM files of the fork.
#   fork      fork tree (make roms and make project done)
#   work dir  new or empty directory for the xsim outputs and the frame_*.ppm files
#   plusargs  FRAMES=<n> FIRST=<n> EVERY=<n> COIN=<frame> MOVE=1 FLIP=0 (arabian_tb.sv)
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
S="$FORK/basys3/arabian_basys3.srcs/sources_1"
mkdir -p "$WORK"
cd "$WORK"
cp "$FORK"/basys3/roms/*.mem .
"$bin/xvlog" "$S/imports/basys3_common/rom_mem.v" "$bin/../data/verilog/src/glbl.v" \
    > xvlog.out
"$bin/xvlog" -sv "$R"/{chip,ram}_pool_pkg.sv "$R/rodimus/t80sv/t80sv_all.sv" \
    "$R"/rodimus/ay8910sv/ay8910sv{,_fleet}.sv "$R"/rodimus/mb88sv/mb88sv{_core,}.sv \
    "$S/new/dpram_dc_vivado.sv" "$R"/boards/arabian/Arabian_{CPU,SND}.sv \
    "$R/arabian_dispatcher.sv" "$HERE/arabian_tb.sv" > xvlog_sv.out
"$bin/xelab" -debug off --relax -L xpm -L unisims_ver arabian_tb glbl -s arabian_tb \
    > xelab.out
args=()
for p in "$@"; do args+=(-testplusarg "$p"); done
"$bin/xsim" arabian_tb -R ${args[@]+"${args[@]}"} | grep --line-buffered -E \
    '^frame|^(Error|Fatal|FATAL|ERROR)' || true
