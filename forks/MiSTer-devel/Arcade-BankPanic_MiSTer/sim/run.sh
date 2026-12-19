#!/bin/bash
# Equivalence simulation of the Bank Panic clock-enable patch (dev only,
# PORTING_SPEC.md decision D): bankp_equiv_tb.v with the upstream core (pristine
# rtl/ from the pinned archive, modules renamed ref_*) and the patched core (rtl/ of
# the fork), xsim. Both memories modelled by the fork's dpram_vivado.v.
#   fork      fork tree (rtl/, basys3/; make roms done: basys3/roms/bankp_*.mem)
#   work dir  new or empty directory for the xsim outputs and frame.ppm
#   plusargs  FRAMES=<n> COIN=<frame> START=<frame> (bankp_equiv_tb.v)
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
# shellcheck disable=SC1091
. "$HERE/../machine.conf"
ZIP="$HERE/../dloads/rtl.zip"
[ -f "$ZIP" ] || { echo "error: $ZIP missing (make fetch)" >&2; exit 1; }

mkdir -p "$WORK"
cd "$WORK"
rm -rf ref
mkdir ref
unzip -q -o "$ZIP" "$ZIP_ROOT/rtl/*" -d ref
R=ref/$ZIP_ROOT/rtl
# Upstream modules of core.v renamed ref_*; TV80 and SN76489 are shared (unchanged).
for f in core.v clk_en.v x74138.v x74139.v x74161.v; do
    tr -d '\r' < "$R/$f" | sed -E \
        -e 's/^(module +)?(core|clk_en|x74138|x74139|x74161|dpram)( *[#(]| +[A-Za-z_])/\1ref_\2\3/' \
        > "ref_$f"
done
sed -e 's/^module dpram$/module ref_dpram/' \
    "$FORK/basys3/bankp_basys3.srcs/sources_1/new/dpram_vivado.v" > ref_dpram.v
# Every module of the reference core must be a ref_ copy (the patched x74161 and
# clk_en have other ports).
if grep -nE '^ *(module +)?(core|clk_en|x74138|x74139|x74161|dpram)( *[#(]| +[A-Za-z_])' ref_*.v; then
    echo "error: reference core instance not renamed" >&2
    exit 1
fi
cp "$FORK"/basys3/roms/bankp_*.mem .
srcs=("$FORK"/rtl/tv80/tv80_alu.v "$FORK"/rtl/tv80/tv80_mcode.v "$FORK"/rtl/tv80/tv80_reg.v
      "$FORK"/rtl/tv80/tv80_core.v "$FORK"/rtl/tv80/tv80s.v
      "$FORK"/rtl/clk_en.v "$FORK"/rtl/x74138.v "$FORK"/rtl/x74139.v "$FORK"/rtl/x74161.v
      "$FORK"/rtl/core.v "$FORK/basys3/bankp_basys3.srcs/sources_1/new/dpram_vivado.v"
      ref_core.v ref_clk_en.v ref_x74138.v ref_x74139.v ref_x74161.v ref_dpram.v
      "$HERE/bankp_equiv_tb.v")
"$bin/xvhdl" "$FORK/rtl/sn76489_audio.vhd" > xvhdl.out
"$bin/xvlog" --relax "${srcs[@]}" > xvlog.out
"$bin/xelab" -debug off --relax bankp_equiv_tb -s bankp_equiv_tb > xelab.out
plusargs=()
for p in "$@"; do
    plusargs+=(-testplusarg "$p")
done
"$bin/xsim" bankp_equiv_tb -R ${plusargs[@]+"${plusargs[@]}"} > xsim.out
grep -E '^(diff|RESULT)' xsim.out | head -12
