#!/bin/bash
# Compile and elaborate the fork's Basys 3 Vivado project in /tmp/<PRJ>_elab with
# xvlog/xvhdl/xelab (xpr_elab.py): a quick check for elaboration errors without a
# synthesis run. Run make roms in the fork first (PROM VHDL). No write to the fork.
#
# Usage: FORK=<fork> [VIVADO=<path to vivado>] [GENERICS="<NAME=value> ..."] elab.sh
#        (GENERICS: top-level generics, e.g. a build variant)
set -euo pipefail
. "$(dirname "$0")/env.sh"
. "$TOOLS/paths.sh"
bin="$(dirname "${VIVADO:-/tools/Xilinx/Vivado/2020.2/bin/vivado}")"
work="/tmp/${PRJ}_elab"
rm -rf "$work"
read -r -a generics <<< "${GENERICS:-}"
# machine.conf ELAB_VERILOG: files compiled as Verilog, not SystemVerilog (xpr_elab.py).
export ELAB_VERILOG="${ELAB_VERILOG:-}"
python3 -I "$TOOLS/xpr_elab.py" "$XPR" "$work" "$TOP" "$bin" \
    ${generics[@]+"${generics[@]}"}
