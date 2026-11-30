#!/bin/bash
# List VHDL inputs with a default that Verilog/SystemVerilog instances of the fork's
# Basys 3 project leave unconnected (audit_defaults.py, forks/SPEC.md section 5.1).
# Vivado ties them to 0. Lines marked CHECK need review. No write to the fork.
#
# Usage: FORK=<fork> audit.sh

set -euo pipefail

. "$(dirname "$0")/env.sh"
. "$TOOLS/paths.sh"

python3 -I "$TOOLS/audit_defaults.py" "$XPR"
