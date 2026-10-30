# Derived paths shared by project.sh and diffs.sh (sourced after env.sh: ROOT, META,
# FORKS). Relative forms (*_REL) are used as patch header labels.

B3_REL="$SRC_DIR/$PRJ_DIR"
B3="$ROOT/$B3_REL"
XPR="$B3/$PRJ.xpr"

BOARD_TOP_REL="$SRC_DIR/$BOARD_TOP"
BOARD_TOP_PATH="$ROOT/$BOARD_TOP_REL"
WRAPPER_REL="$B3_REL/$PRJ.srcs/sources_1/new/$TOP.vhd"
WRAPPER="$ROOT/$WRAPPER_REL"
WRAPPER_PATCH="$META/basys3/$(basename "$BOARD_TOP" .vhd)_to_basys3.patch"

XDC_ORIG_REL="third_party/digilent/Basys-3-Master.xdc"
XDC_ORIG="$FORKS/$XDC_ORIG_REL"
XDC_REL="$B3_REL/$PRJ.srcs/constrs_1/imports/digilent-xdc-master/Basys-3-Master.xdc"
XDC="$ROOT/$XDC_REL"
XDC_PATCH="$META/basys3/${PRJ}_xdc.patch"

XPR_REL="$B3_REL/$PRJ.xpr"
XPR_PATCH="$META/basys3/${PRJ}_xpr.patch"

CLK_DIR="$B3/$PRJ.srcs/sources_1/imports/clk_wiz_0"

# Third-party imports: every HDL file in $META/third_party/<party>/ is copied to
# sources_1/imports/<party>/ and patched there with $META/basys3/<party>_<stem>.patch
# when that patch exists.
# third_party_imports prints one "<original> <import> <patch>" line per HDL file
# (.v, .sv, .vhd, .vhdl); other files (attribution, tool sources) are not imported.
third_party_imports() {
    local src party f
    for src in "$META"/third_party/*/*; do
        [ -f "$src" ] || continue
        case "$src" in *.v|*.sv|*.vhd|*.vhdl) ;; *) continue ;; esac
        party="$(basename "$(dirname "$src")")"
        [ "$party" = digilent ] && continue
        f="$(basename "$src")"
        echo "$src $B3/$PRJ.srcs/sources_1/imports/$party/$f $META/basys3/${party}_${f%.*}.patch"
    done
}
