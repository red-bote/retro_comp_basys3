#!/bin/bash
# Equivalence simulation of the Performan clock-enable rewrite (dev only,
# PORTING_SPEC.md section 3a): performan_equiv_tb.v with the upstream core (pristine
# archive, modules renamed ref_*) and the copies of the fork. Bench edits of the upstream
# core: nets declared before use (xsim leaves them undriven otherwise), nonblocking
# assignments in ls175 and for SP_PX_D (registers, as on the FPGA). Both models:
# memories start at zero.
#   fork      fork tree (make roms and make project done)
#   work dir  new or empty directory for the xsim outputs and frame_<n>.txt
#   plusargs  FRAMES=<n> FIRST=<n> EVERY=<n> COIN=<frame> MOVE=1 FLIP=1 LINE=<n>
#   NOREF=1   the rewrite only
#   SELFTEST=1  keep the self test of the program (1.1 s of game time)
#   STRESS=1  programs of stress.py: sprites, scroll and sound from the first frames
#   STATE=<file>  still picture from a RAM dump (state.py)
#
# Usage: [VIVADO=<path>] [NOREF=1] [SELFTEST=1] [STRESS=1] run.sh <fork> <work dir>
#        [<plusarg> ...]
set -euo pipefail

if [ $# -lt 2 ]; then
    echo "usage: [NOREF=1] [SELFTEST=1] [STRESS=1] run.sh <fork> <work dir>" \
        "[<plusarg> ...]" >&2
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
S="$FORK/basys3/performan_basys3.srcs/sources_1"
mkdir -p "$WORK"
STATE="${STATE:+$(readlink -f "$STATE")}"
cd "$WORK"
rm -rf ref
mkdir ref
unzip -q -o "$ZIP" "$ZIP_ROOT/rtl/*" -d ref
R=ref/$ZIP_ROOT/rtl
cp "$FORK"/basys3/roms/*.mem .
python3 -I "$HERE/prepare.py" "$R" "${SELFTEST:-0}"
if [ "${STRESS:-0}" = 1 ]; then python3 -I "$HERE/stress.py"; fi
if [ -n "${STATE:-}" ]; then python3 -I "$HERE/state.py" "$STATE"; fi
V=("$R"/jt49/jt49{_eg,_noise,_exp,_div,_cen,,_bus}.v ttl_chips.v perf_ram.v
   "$S/imports/basys3_common/rom_mem.v" "$S/new/dpram_dc_vivado.v"
   "$S"/new/perf_{background,sprites,core}_vivado.v)
defs=(-d NOREF)
if [ "${NOREF:-0}" != 1 ]; then
    V+=(ref_background.v ref_sprites.v ref_core.v)
    defs=()
fi
"$bin/xvhdl" "$R"/T80/T80_{Pack,ALU,MCode,Reg}.vhd "$R"/T80/T80{,pa}.vhd > xvhdl.out
"$bin/xvlog" -sv --relax "$S/new/rom_loader_vivado.sv" > xvlog_sv.out
"$bin/xvlog" --relax ${defs[@]+"${defs[@]}"} "${V[@]}" "$HERE/performan_equiv_tb.v" \
    > xvlog.out
"$bin/xelab" -debug off --relax performan_equiv_tb -s performan_equiv_tb > xelab.out
args=()
for p in "$@"; do args+=(-testplusarg "$p"); done
"$bin/xsim" performan_equiv_tb -R ${args[@]+"${args[@]}"} > xsim.out
grep -E '^(diff|RESULT)' xsim.out
