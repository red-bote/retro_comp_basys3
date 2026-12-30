#!/bin/bash
# Core simulation of the Champion Base Ball port with xsim (dev only, PORTING_SPEC.md
# section 3a): champbas_tb.sv, the core with the ROM files of the fork.
#   fork      fork tree (make roms SET= and make project done)
#   work dir  new or empty directory for the xsim outputs and the frame_*.ppm files
#   plusargs  FRAMES=<n> FIRST=<n> EVERY=<n> COIN=<frame> FLIP=1 STATE=1 (champbas_tb.sv)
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
S="$FORK/basys3/champbas_basys3.srcs/sources_1"
mkdir -p "$WORK"
cd "$WORK"
cp "$FORK"/basys3/roms/*.mem .
"$bin/xvlog" "$S/imports/basys3_common/rom_mem.v" "$bin/../data/verilog/src/glbl.v" \
    > xvlog.out
# --relax: the core uses nets before their declaration.
"$bin/xvlog" --relax -sv "$R"/{chip,ram}_pool_pkg.sv "$R/rodimus/t80sv/t80sv_all.sv" \
    "$R"/rodimus/ay8910sv/ay8910sv{,_fleet}.sv \
    "$R"/rodimus/hmcs40/{hmcs40_decoder,hmcs40}.sv \
    "$S"/new/{alpha8201,dpram_dc}_vivado.sv \
    "$R"/boards/champbas/ChampionBaseball_{VIDEO,MAIN,SND}.sv \
    "$R/boards/exctsccr/ExcitingSoccer_SND.sv" "$R/championbaseball_dispatcher.sv" \
    "$HERE/champbas_tb.sv" > xvlog_sv.out
"$bin/xelab" -debug off --relax -L xpm -L unisims_ver champbas_tb glbl -s champbas_tb \
    > xelab.out
pkg="$FORK/basys3/roms/champbas_roms_pkg.vhd"
args=()
for k in VARIANT DSW; do
    args+=(-testplusarg "$k=$(sed -n "s/.*constant $k.*x\"\(..\)\".*/\1/p" "$pkg")")
done
for p in "$@"; do args+=(-testplusarg "$p"); done
"$bin/xsim" champbas_tb -R ${args[@]+"${args[@]}"} | grep --line-buffered -E \
    '^frame|^(Error|Fatal|FATAL|ERROR)' || true
