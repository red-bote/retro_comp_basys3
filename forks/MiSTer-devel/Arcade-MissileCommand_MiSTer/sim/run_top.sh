#!/bin/bash
# Compile and run the top-level test bench (missile_basys3_tb.v) on a functional
# simulation netlist (funcsim_netlist.tcl) with xsim and the unisim library (dev only).
#   netlist   missile_basys3 netlist (write_verilog -mode funcsim)
#   work dir  new or empty directory for the xsim outputs, trace.txt, vga_*.ppm
#   plusargs  test bench options, e.g. FRAMES=100 PPM_EVERY=25
#
# Usage: [VIVADO=<path to vivado>] run_top.sh <netlist.v> <work dir> [<plusarg> ...]
set -euo pipefail

if [ $# -lt 2 ]; then
    echo "usage: run_top.sh <netlist.v> <work dir> [<plusarg> ...]" >&2
    exit 2
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
NET="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
WORK="$2"
shift 2
bin="$(dirname "${VIVADO:-/tools/Xilinx/Vivado/2020.2/bin/vivado}")"

mkdir -p "$WORK"
cd "$WORK"
"$bin/xvlog" "$NET" "$HERE/missile_basys3_tb.v" "$bin/../data/verilog/src/glbl.v" > xvlog.out
"$bin/xelab" -debug off --relax missile_basys3_tb glbl -L unisims_ver -L secureip \
    -s missile_basys3_tb > xelab.out
plusargs=()
for p in "$@"; do
    plusargs+=(-testplusarg "$p")
done
"$bin/xsim" missile_basys3_tb -R ${plusargs[@]+"${plusargs[@]}"} > xsim.out
tail -n 3 xsim.out
