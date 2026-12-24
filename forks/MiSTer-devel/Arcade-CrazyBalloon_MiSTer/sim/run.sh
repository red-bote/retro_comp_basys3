#!/bin/bash
# Equivalence simulation of the Crazy Balloon clock-enable rewrite with xsim (dev only,
# PORTING_SPEC.md section 3a): crazyballoon_equiv_tb.vhd (complete core, about 4 s per frame)
# or crazyballoon_unit_tb.vhd (video and audio modules, random registers), the upstream
# core of the pinned archive (library ref) against the Basys 3 copies of the fork.
# Changes to the reference (VHDL syntax): "entity" added to the direct instantiations,
# "others" to one case statement. "when -1" of the balloon address as 255: H_OFF is an
# unsigned 8-bit difference, -1 never matches in simulation. bram_vivado.vhd in place of
# the Altera RAM macro.
#   fork      fork tree (make roms and make project done)
#   work dir  new or empty directory for the xsim outputs and the frame_*.ppm files
#   TB        equiv (default) or unit
#   generics  FRAMES=<n> FIRST=<n> EVERY=<n> COIN=<frame> DIP0=true FLIP=false
#             (crazyballoon_equiv_tb.vhd); unit: FRAMES=<n>
#
# Usage: [VIVADO=<path to vivado>] [TB=unit] run.sh <fork> <work dir> [<generic> ...]
set -euo pipefail

if [ $# -lt 2 ]; then
    echo "usage: run.sh <fork> <work dir> [<generic> ...]" >&2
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
top="crazyballoon_${TB:-equiv}_tb"
S="$FORK/basys3/crazyballoon_basys3.srcs/sources_1"
N="$S/new"
mkdir -p "$WORK"
cd "$WORK"
rm -rf ref_src
unzip -q -o "$ZIP" "$ZIP_ROOT/rtl/*" -d ref_src
R="ref_src/$ZIP_ROOT/rtl"
sed -i -E 's/^([ \t]*[A-Za-z0-9_]+ : )work\./\1entity work./' "$R"/*.vhd
sed -i -e 's/pixel := char_pix_l(7);/& when others => null;/' \
    -e "s/WHEN -1 =>/WHEN 255 =>/" "$R/CrazyBalloon_video.vhd"
grep -q "WHEN 255 =>" "$R/CrazyBalloon_video.vhd"
cp "$FORK"/basys3/roms/*.mem .
cat crazyballoon_{prog,char,sprite}.mem > image.mem
"$bin/xvlog" "$S/imports/basys3_common/rom_mem.v" \
    "$bin/../data/verilog/src/glbl.v" > xvlog.out
"$bin/xvhdl" --2008 --work ref "$R"/cpu/{T80_Pack,T80_ALU,T80_MCode,T80_Reg,T80,T80as}.vhd \
    "$N/bram_vivado.vhd" "$R"/{ne555v,samples,CrazyBalloon_audio,CrazyBalloon_video}.vhd \
    "$R/CrazyBalloon.vhd" > xvhdl_ref.out
"$bin/xvhdl" "$FORK"/rtl/cpu/{T80_Pack,T80_ALU,T80_MCode,T80_Reg,T80}.vhd \
    "$N"/{T80as,bram,ne555v,samples,CrazyBalloon_audio,CrazyBalloon_video}_vivado.vhd \
    "$N/CrazyBalloon_vivado.vhd" "$N/frame_flip.vhd" > xvhdl.out
"$bin/xvhdl" --2008 "$HERE/$top.vhd" > xvhdl_tb.out
gen=()
for g in "$@"; do gen+=(-generic_top "$g"); done
"$bin/xelab" -debug off --relax -L ref -L xpm -L unisims_ver ${gen[@]+"${gen[@]}"} \
    "$top" glbl -s "$top" > xelab.out
"$bin/xsim" "$top" -R | grep -E '^frame|^RESULT|difference|^(Error|Fatal|FATAL)' || true
