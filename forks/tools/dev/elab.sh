#!/bin/bash
# Compile and elaborate the fork's Basys 3 Vivado project in /tmp/<PRJ>_elab with
# xvlog/xvhdl/xelab (xpr_elab.py): a quick check for elaboration errors without a
# synthesis run, plus the Vivado synthesis rules of verilog_lint.py (unnamed-decl,
# no-default-param) and vhdl_lint.py (dup-assoc, t80-ioq, entity-kw). Run make roms in the fork
# first (PROM VHDL). No write to the fork.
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
# machine.conf ELAB_VHDL93: files compiled as VHDL-93, not VHDL-2008 (xpr_elab.py).
export ELAB_VHDL93="${ELAB_VHDL93:-}"
rc=0
python3 -I "$TOOLS/xpr_elab.py" "$XPR" "$work" "$TOP" "$bin" \
    ${generics[@]+"${generics[@]}"} || rc=1
# Synthesis rules xvlog does not apply (verilog_lint.py), for files synthesis reads as
# Verilog: a declaration in an unnamed block (Synth 8-1873), a module header parameter
# without a default value (Synth 8-2510).
for c in unnamed-decl no-default-param; do
    python3 -I "$TOOLS/verilog_lint.py" "$c" "$XPR" || { rc=1; echo "elab: failed ($c)"; }
done
# Synthesis rules xvhdl/xelab do not apply (vhdl_lint.py): a formal associated twice in
# one port or generic map (Synth 8-258); the T80 ioq mask of different length (Synth
# 8-509); an instance without the entity keyword (Synth 8-998).
for c in dup-assoc t80-ioq entity-kw; do
    python3 -I "$TOOLS/vhdl_lint.py" "$c" "$XPR" || { rc=1; echo "elab: failed ($c)"; }
done
exit $rc
