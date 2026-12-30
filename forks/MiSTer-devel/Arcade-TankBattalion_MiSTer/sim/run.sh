#!/bin/bash
# Equivalence simulation of the Tank Battalion clock-enable copy (dev only, PORTING_SPEC.md
# section 3a): tankbatt_equiv_tb.v with the upstream core (pinned archive, module renamed
# ref_Tankb_fpga) and the copy of the fork. Bench edits of the upstream core: nets declared
# before their use (xvlog makes 1-bit nets otherwise). The CPU registers start at zero. The
# input selector ls251 is written as combinational logic, as synthesis reads it: with the
# upstream form (no data in the event list, non-blocking Z) a change of address and select
# in one time step can leave Z on the selected output.
#   fork      fork tree (make roms and make project done)
#   work dir  new or empty directory for the xsim outputs
#   plusargs  FRAMES=<n> COIN=<frame> WRITE=<frame>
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
# shellcheck disable=SC1091
. "$HERE/../machine.conf"
ZIP="$HERE/../dloads/rtl.zip"
[ -f "$ZIP" ] || { echo "error: $ZIP missing (make fetch)" >&2; exit 1; }
S="$FORK/basys3/tankbatt_basys3.srcs/sources_1"
mkdir -p "$WORK"
cd "$WORK"
rm -rf ref
unzip -q -o "$ZIP" "$ZIP_ROOT/rtl/*" -d ref
R=ref/$ZIP_ROOT/rtl
cp "$FORK"/basys3/roms/*.mem .
tr -d '\r' < "$R/Tankb_fpga.v" |
    sed -e 's/^module Tankb_fpga(/module ref_Tankb_fpga(/' \
        -e '/^wire \[15:0\] A;$/d' -e '/^wire r_w;$/d' -e '/^wire \[7:0\] J4_q;$/d' \
        -e 's/^wire clk = CLK_18M;$//' \
        -e 's/^\/\/power-on reset$/wire clk = CLK_18M; wire [15:0] A; wire r_w; wire [7:0] J4_q;/' \
    > ref_core.v
sed 's/reg  \[7:0\] AXYS\[3:0\];/reg [7:0] AXYS[3:0]; initial {AXYS[0], AXYS[1], AXYS[2], AXYS[3]} = 0;/' \
    "$R/cpu.v" > cpu.v
tr -d '\r' < "$R/ttl_chips.v" |
    sed '/^module ls251/,/^endmodule/{s/always @ (CBA,s)/always @ (*)/;s/<= *1.bZ/= 1'"'"'bZ/;s/W <=!Y/W = !Y/}' \
    > ttl_chips.v
"$bin/xvlog" --relax cpu.v ttl_chips.v \
    "$R"/{ALU,arlet_6502,clock,RAM,ROM,EngineSound,SoundFx}.v \
    "$S/imports/basys3_common/rom_mem.v" "$S/new/Tankb_fpga_vivado.v" ref_core.v \
    "$HERE/tankbatt_equiv_tb.v" > xvlog.out
"$bin/xelab" -debug off --relax -L xpm tankbatt_equiv_tb -s tankbatt_equiv_tb > xelab.out
args=()
for p in "$@"; do args+=(-testplusarg "$p"); done
"$bin/xsim" tankbatt_equiv_tb -R ${args[@]+"${args[@]}"} > xsim.out
grep -E '^(diff|frame|RESULT)' xsim.out
