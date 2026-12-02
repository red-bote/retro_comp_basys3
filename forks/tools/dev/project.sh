#!/bin/bash
# Generate the Vivado project in the fork from its originals and $META/basys3/*.patch
# (forks/SPEC.md section 5). Vivado runs from /tmp. A missing patch is
# skipped with a notice (first-time authoring; see diffs.sh).

set -euo pipefail

. "$(dirname "$0")/env.sh"
. "$TOOLS/paths.sh"

VIVADO="${VIVADO:-/tools/Xilinx/Vivado/2020.2/bin/vivado}"
T="$TOOLS"
work="/tmp/${PRJ}_project"

step() { printf '\n==> %s\n' "$1"; }

# apply_to <original> <target> <patch>: copy original to target, apply patch.
apply_to() {
    mkdir -p "$(dirname "$2")"
    cp "$1" "$2"
    if [ -f "$3" ]; then
        patch -s --no-backup-if-mismatch "$2" < "$3"
    else
        echo "notice: $3 missing; $2 left as the unpatched original"
    fi
}

# Guard: an existing project is replaced only when its wrapper, XDC and .xpr patches
# exist (run make diffs first), unless FORCE=1. A first run (no .xpr) is not blocked.
if [ -f "$XPR" ] && [ "${FORCE:-0}" != 1 ]; then
    missing=""
    for p in "$WRAPPER_PATCH" "$XDC_PATCH" "$XPR_PATCH"; do
        [ -f "$p" ] || missing="$missing ${p#$FORKS/}"
    done
    if [ -n "$missing" ]; then
        echo "error: $XPR exists and patches are missing:$missing" >&2
        echo "       run make diffs first, or FORCE=1 to regenerate anyway" >&2
        exit 1
    fi
fi

rm -rf "$work" "$B3/$PRJ.xpr" "$B3/$PRJ".{srcs,cache,gen,hw,ip_user_files,runs,sim}
mkdir -p "$work" "$B3"

step "1/6 Empty project"
(cd "$work" && "$VIVADO" -mode batch -nolog -nojournal \
    -source "$T/empty_project.tcl" -tclargs "$B3" "$PRJ" "$PART")
"$TOOLS/normalize_xpr.sh" "$XPR"

step "2/6 Wrapper (${BOARD_TOP:-new file}, normalized copy + patch)"
read -r board_top board_top_label < <(board_top_base "$work")
apply_to "$board_top" "$WRAPPER" "$WRAPPER_PATCH"

derived_files | while read -r orig orig_rel target target_rel p; do
    echo "derived: $target_rel (from $orig_rel)"
    base="$work/derived_$(basename "$orig")"
    cp "$orig" "$base"
    "$T/normalize_file.sh" "$base"
    apply_to "$base" "$target" "$p"
done

new_files | while read -r target target_rel p; do
    echo "new: $target_rel"
    : > "$work/empty_new"
    apply_to "$work/empty_new" "$target" "$p"
done

step "3/6 XDC (Digilent template + patch)"
apply_to "$XDC_ORIG" "$XDC" "$XDC_PATCH"

step "4/6 Third-party imports"
third_party_imports | while read -r orig imp p; do
    mkdir -p "$(dirname "$imp")"
    cp "$orig" "$imp"
    [ -f "$p" ] && patch -s --no-backup-if-mismatch "$imp" < "$p"
    echo "${imp#$ROOT/}"
done

# machine.conf CLK2_MHZ (optional): second MMCM output with explicit settings
# (MMCM_D, MMCM_M, MMCM_O0, MMCM_O1), CLK3_MHZ/MMCM_O2 and CLK4_MHZ/MMCM_O3 for a third
# and fourth output, see clk_wiz.tcl.
clk2_args=()
if [ -n "${CLK2_MHZ:-}" ]; then
    clk2_args=("$CLK2_MHZ" "${MMCM_D:?}" "${MMCM_M:?}" "${MMCM_O0:?}" "${MMCM_O1:?}")
    [ -n "${CLK3_MHZ:-}" ] && clk2_args+=("$CLK3_MHZ" "${MMCM_O2:?}")
    [ -n "${CLK4_MHZ:-}" ] && : "${CLK3_MHZ:?CLK4_MHZ needs CLK3_MHZ}" &&
        clk2_args+=("$CLK4_MHZ" "${MMCM_O3:?}")
fi
# machine.conf CLK_SAFE=1 (optional): safe clock startup (BUFGCE after LOCKED).
[ "${CLK_SAFE:-}" = 1 ] && clk2_args+=(safe)
clks="$CLK_MHZ${CLK2_MHZ:+, $CLK2_MHZ}${CLK3_MHZ:+, $CLK3_MHZ}${CLK4_MHZ:+, $CLK4_MHZ}"
step "5/6 clk_wiz_0 ($clks MHz)"
(cd "$work" && "$VIVADO" -mode batch -nolog -nojournal \
    -source "$T/clk_wiz.tcl" -tclargs "$work/clk_wiz" "$PART" "$CLK_MHZ" "${clk2_args[@]}")
mkdir -p "$CLK_DIR"
cp "$work/clk_wiz/clk_wiz_0/clk_wiz_0.v" "$work/clk_wiz/clk_wiz_0/clk_wiz_0_clk_wiz.v" "$CLK_DIR/"

step "6/6 .xpr patch"
if [ -f "$XPR_PATCH" ]; then
    patch -s --no-backup-if-mismatch "$XPR" < "$XPR_PATCH"
else
    echo "notice: $XPR_PATCH missing; $XPR left empty"
fi

rm -rf "$work"
echo
echo "Project: $XPR"
