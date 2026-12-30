#!/bin/bash
# Equivalence simulation of the VLM5030 copy (PORTING_SPEC.md section 3b).
#
# Usage: run.sh <fork> <work dir> [GENERIC=value ...]
#   Generics: header of vlm5030_equiv_tb.vhd. make roms in the fork first.
#   Vivado xsim, VIVADO as in the Makefile.
set -euo pipefail

FORK="$(cd "$1" && pwd)"
WORK="$2"
shift 2
HERE="$(cd "$(dirname "$0")" && pwd)"
BIN="$(dirname "${VIVADO:-/tools/Xilinx/Vivado/2020.2/bin/vivado}")"
V="$FORK/rtl/sound/VLM5030"
N="$FORK/basys3/jailbreak_basys3.srcs/sources_1/new"

mkdir -p "$WORK"
cd "$WORK"
cp "$FORK/basys3/roms/jb_ep9.mem" .
gen=()
for g in "$@"; do gen+=(-generic_top "$g"); done
"$BIN/xvhdl" "$V/vlm5030_pack.vhd" "$V/vlm5030_subcircuits.vhd" "$V/vlm5030_gl.vhd" \
    "$N/vlm5030_subcircuits_vivado.vhd" "$N/vlm5030_gl_vivado.vhd" > xvhdl.log
"$BIN/xvhdl" -2008 "$HERE/vlm5030_equiv_tb.vhd" >> xvhdl.log
"$BIN/xelab" -O3 vlm5030_equiv_tb -s tb ${gen[@]+"${gen[@]}"} > xelab.log
"$BIN/xsim" tb -R -nolog | grep -E 'phrase|difference|end:|Error|Failure'
