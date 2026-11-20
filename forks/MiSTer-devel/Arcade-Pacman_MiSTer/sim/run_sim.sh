#!/bin/sh
# Simulation of hiscore_flash with the Pac-Man hiscore.v (dev only, not part of the
# fork, docs/hiscore-flash.md section 4). xsim, work files in /tmp/hiscore_flash_sim.
# Prints "PASS" or the first failure.
#
# Usage: run_sim.sh <fork>   (e.g. ../../../../../MiSTer-devel/Arcade-Pacman_MiSTer)
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
FORK=$(cd "$1" && pwd)
BRIDGE=$FORK/basys3/pacman_basys3.srcs/sources_1/new/hiscore_flash.vhd
HS_V=$FORK/rtl/hiscore.v
XB=${XILINX_BIN:-/tools/Xilinx/Vivado/2020.2/bin}
WORK=/tmp/hiscore_flash_sim
mkdir -p "$WORK"
cd "$WORK"
# Simulation copy of hiscore.v, registers without an initial value set to 0 as in the
# FPGA (X in xsim): dpram_hs memory (a compare with X never detects a change) and
# pause_cpu (the restore timer runs only with pause_cpu 0 or 1).
RAM_INIT='integer i; initial for (i = 0; i < 2**aWidth; i = i + 1) ram[i] = 0;'
sed -e "s/^reg \\[dWidth-1:0\\] ram \\[2\\*\\*aWidth-1:0\\];/&\\n$RAM_INIT/" \
    -e 's/^localparam HS_VERSION.*/&\ninitial pause_cpu = 1'"'"'b0;/' \
    "$HS_V" > hiscore_sim.v
grep -q "initial for" hiscore_sim.v
grep -q "initial pause_cpu" hiscore_sim.v
# --relax: hiscore.v uses ram_addr before its declaration.
nice -n 19 "$XB/xvlog" --relax hiscore_sim.v
nice -n 19 "$XB/xvhdl" --2008 "$BRIDGE" "$HERE/spi_flash_model.vhd" \
    "$HERE/hiscore_flash_tb.vhd"
nice -n 19 "$XB/xelab" -L unisim -debug off -s tb work.hiscore_flash_tb
nice -n 19 "$XB/xsim" tb -R
