#!/bin/bash
# Core simulation of the Poly Play port with xsim (dev only, PORTING_SPEC.md section 3a):
# polyplay_tb.vhd, the CPU runs from the ROM files.
#   fork      fork tree (make roms and make project done)
#   work dir  new or empty directory for the xsim outputs, writes.txt and frame.ppm
#   frames    number of frames (default 6, about 8 s each)
#   play      true: coin and button, starts a game (default false)
#   f60       true: 262 lines, 59.5 Hz (default false)
#
# Usage: [VIVADO=<path to vivado>] run.sh <fork> <work dir> [<frames> [<play> [<f60>]]]
set -euo pipefail

if [ $# -lt 2 ]; then
    echo "usage: run.sh <fork> <work dir> [<frames> [<play> [<f60>]]]" >&2
    exit 2
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
FORK="$(cd "$1" && pwd)"
WORK="$2"
FRAMES="${3:-6}"
PLAY="${4:-false}"
F60="${5:-false}"
bin="$(dirname "${VIVADO:-/tools/Xilinx/Vivado/2020.2/bin/vivado}")"
R="$FORK/rtl"
S="$FORK/basys3/polyplay_basys3.srcs/sources_1"
mkdir -p "$WORK"
cd "$WORK"
cp "$FORK"/basys3/roms/*.mem .
"$bin/xvlog" "$S/new/ram_mem.v" "$S/imports/basys3_common/rom_mem.v" \
    "$bin/../data/verilog/src/glbl.v" > xvlog.out
# VHDL-93 as the Vivado project: "default" is a name in the core, a VHDL-2008 keyword.
"$bin/xvhdl" --relax "$FORK/basys3/roms/polyplay_roms_pkg.vhd" \
    "$R"/t80/{T80_Pack,T80_ALU,T80_MCode,T80_Reg,T80,T80se}.vhd \
    "$S"/new/{sram,dualsram}_vivado.vhd \
    "$R"/periph/{audio,ctc_channel,ctc,intcontroller,lights,pio_port,pio}.vhd \
    "$R/sysclock.vhd" "$R/memcontrol.vhd" "$R/vga/video.vhd" "$R/PolyPlay.vhd" > xvhdl.out
"$bin/xvhdl" --2008 "$HERE/polyplay_tb.vhd" > xvhdl_tb.out
"$bin/xelab" -debug off --relax -L xpm -L unisims_ver -generic_top "FRAMES=$FRAMES" \
    -generic_top "PLAY=$PLAY" -generic_top "F60=$F60" polyplay_tb glbl -s polyplay_tb > xelab.out
"$bin/xsim" polyplay_tb -R | grep -E '^frame|^(Error|Fatal|FATAL)' || true
