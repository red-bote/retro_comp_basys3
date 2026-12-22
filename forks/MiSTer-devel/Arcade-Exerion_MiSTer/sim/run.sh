#!/bin/bash
# Equivalence simulation of the Exerion clock-enable rewrite (dev only,
# PORTING_SPEC.md section 3d): exerion_equiv_tb.v with the upstream core (pristine
# rtl/ from the pinned archive, excore.v and exer_background.v modules renamed ref_*,
# the pixH reload z bit as 0) and, with DUT=1, the derived copies of the fork
# (basys3/.../sources_1/new/excore_vivado.v, exer_background_vivado.v). Shared:
# T80, jt49, filters, RAM and PROM models, ttl_chips.v (pristine), the Basys 3 ROM
# modules (rom_loader_vivado.sv, .mem files of make roms).
#   fork      fork tree (make roms done: basys3/roms/exerion_eprom*.mem)
#   work dir  new or empty directory for the xsim outputs and the frame_*.ppm files
#   plusargs  FRAMES=<n> COIN=<frame> START=<frame> DUMP=<first frame to write>
#             EVERY=<n> HOLD=<n>
#             (exerion_equiv_tb.v)
#
# Usage: [VIVADO=<path to vivado>] [DUT=1] run.sh <fork> <work dir> [<plusarg> ...]
set -euo pipefail

if [ $# -lt 2 ]; then
    echo "usage: [DUT=1] run.sh <fork> <work dir> [<plusarg> ...]" >&2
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
NEW="$FORK/basys3/exerion_basys3.srcs/sources_1/new"

mkdir -p "$WORK"
cd "$WORK"
rm -rf ref roms
mkdir ref roms
unzip -q -o "$ZIP" "$ZIP_ROOT/rtl/*" -d ref
R=ref/$ZIP_ROOT/rtl
tr -d '\r' < "$R/excore.v" | sed -E \
    -e 's/^module exerion_fpga\(/module ref_exerion_fpga(/' \
    -e 's/^exer_background ex_bg\(/ref_exer_background ex_bg(/' \
    -e "s/pixH <= 9'b00101100z;/pixH <= 9'b001011000;/" > ref_excore.v
tr -d '\r' < "$R/exer_background.v" | sed -E \
    -e 's/^module exer_background\(/module ref_exer_background(/' > ref_exer_background.v
grep -q '^module ref_exerion_fpga(' ref_excore.v
grep -q '^ref_exer_background ex_bg(' ref_excore.v
grep -q "pixH <= 9'b001011000;" ref_excore.v
grep -q '^module ref_exer_background(' ref_exer_background.v
cp "$R"/roms/prom*.txt roms/
cp "$R/firjt49.hex" .
cp "$FORK"/basys3/roms/exerion_eprom*.mem .

M="$FORK/modules"
vsrcs=("$M"/sound-jt49/hdl/jt49_eg.v "$M"/sound-jt49/hdl/jt49_noise.v
       "$M"/sound-jt49/hdl/jt49_exp.v "$M"/sound-jt49/hdl/jt49_div.v
       "$M"/sound-jt49/hdl/jt49_cen.v "$M"/sound-jt49/hdl/jt49.v
       "$M"/sound-jt49/hdl/jt49_bus.v
       "$R"/jtframe_dcrm.v "$R"/jtframe_fir.v "$R"/jtframe_jt49_filters.v
       "$R"/ttl_chips.v "$R"/exer_ram.v "$R"/exer_roms.v
       "$FORK/basys3/exerion_basys3.srcs/sources_1/imports/basys3_common/rom_mem.v"
       ref_excore.v ref_exer_background.v)
defs=()
if [ "${DUT:-0}" = 1 ]; then
    vsrcs+=("$NEW/excore_vivado.v" "$NEW/exer_background_vivado.v")
    defs=(-d DUT)
fi
vhsrcs=("$M"/cpu-T80/T80_Pack.vhd "$M"/cpu-T80/T80_ALU.vhd "$M"/cpu-T80/T80_MCode.vhd
        "$M"/cpu-T80/T80_Reg.vhd "$M"/cpu-T80/T80.vhd "$M"/cpu-T80/T80pa.vhd
        "$NEW/dpram_dc_vivado.vhd")
"$bin/xvhdl" "${vhsrcs[@]}" > xvhdl.out
"$bin/xvlog" -sv --relax ${defs[@]+"${defs[@]}"} "$NEW/rom_loader_vivado.sv" > xvlog_sv.out
"$bin/xvlog" --relax ${defs[@]+"${defs[@]}"} "${vsrcs[@]}" "$HERE/exerion_equiv_tb.v" \
    > xvlog.out
"$bin/xelab" -debug off --relax exerion_equiv_tb -s exerion_equiv_tb > xelab.out
plusargs=()
for p in "$@"; do
    plusargs+=(-testplusarg "$p")
done
"$bin/xsim" exerion_equiv_tb -R ${plusargs[@]+"${plusargs[@]}"} > xsim.out
grep -E '^(diff|RESULT|frame)' xsim.out | tail -20
