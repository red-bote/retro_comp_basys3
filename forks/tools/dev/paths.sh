# Derived paths shared by project.sh and diffs.sh (sourced after env.sh: ROOT, META,
# FORKS). Relative forms (*_REL) are used as patch header labels.

# Basys 3 directory below the repository root: machine.conf B3_DIR, default
# <SRC_DIR>/<PRJ_DIR> (forks/SPEC.md section 2).
B3_REL="${B3_DIR:-$SRC_DIR/$PRJ_DIR}"
B3="$ROOT/$B3_REL"
XPR="$B3/$PRJ.xpr"

WRAPPER_REL="$B3_REL/$PRJ.srcs/sources_1/new/$TOP.vhd"
WRAPPER="$ROOT/$WRAPPER_REL"
# BOARD_TOP empty (source without a board top, e.g. a MiSTer core): the wrapper is a new
# file, its patch a creation patch against /dev/null.
if [ -n "${BOARD_TOP:-}" ]; then
    BOARD_TOP_REL="$SRC_DIR/$BOARD_TOP"
    BOARD_TOP_PATH="$ROOT/$BOARD_TOP_REL"
    WRAPPER_PATCH="$META/basys3/$(basename "$BOARD_TOP" .vhd)_to_basys3.patch"
else
    BOARD_TOP_REL=/dev/null
    BOARD_TOP_PATH=/dev/null
    WRAPPER_PATCH="$META/basys3/${TOP}_new.patch"
fi

# Wrapper patch base in <dir>: normalized copy of the board top, or an empty file.
# Prints the base path and the label for the patch header.
board_top_base() {
    if [ -n "${BOARD_TOP:-}" ]; then
        cp "$BOARD_TOP_PATH" "$1/$(basename "$BOARD_TOP")"
        "$T/normalize_file.sh" "$1/$(basename "$BOARD_TOP")"
        echo "$1/$(basename "$BOARD_TOP") a/$BOARD_TOP_REL"
    else
        : > "$1/empty_board_top"
        echo "$1/empty_board_top /dev/null"
    fi
}

XDC_ORIG_REL="third_party/digilent/Basys-3-Master.xdc"
XDC_ORIG="$FORKS/$XDC_ORIG_REL"
XDC_REL="$B3_REL/$PRJ.srcs/constrs_1/imports/digilent-xdc-master/Basys-3-Master.xdc"
XDC="$ROOT/$XDC_REL"
XDC_PATCH="$META/basys3/${PRJ}_xdc.patch"

XPR_REL="$B3_REL/$PRJ.xpr"
XPR_PATCH="$META/basys3/${PRJ}_xpr.patch"

CLK_DIR="$B3/$PRJ.srcs/sources_1/imports/clk_wiz_0"

# Derived sources (machine.conf DERIVED="<upstream path>:<name> ..."): a normalized copy
# of an upstream file under <SRC_DIR> (e.g. src/scandoubler_new.v), changed for the
# Basys 3 build, as sources_1/new/<name> beside the wrapper. Its patch is
# $META/basys3/<upstream stem>_to_<name stem>.patch, written by make diffs like the
# wrapper patch. derived_files prints one "<original> <original_rel> <target>
# <target_rel> <patch>" line per entry.
derived_files() {
    local e src name
    for e in ${DERIVED:-}; do
        src="${e%%:*}"
        name="${e#*:}"
        echo "$ROOT/$SRC_DIR/$src $SRC_DIR/$src" \
            "$B3/$PRJ.srcs/sources_1/new/$name $B3_REL/$PRJ.srcs/sources_1/new/$name" \
            "$META/basys3/$(basename "${src%.*}")_to_${name%.*}.patch"
    done
}

# New sources (machine.conf NEW_SRCS="<name> ..."): files written for the Basys 3
# build, as sources_1/new/<name> beside the wrapper. Each is recorded as the creation
# patch $META/basys3/<name stem>_new.patch, written by make diffs like the wrapper
# patch. new_files prints one "<target> <target_rel> <patch>" line per entry.
new_files() {
    local name
    for name in ${NEW_SRCS:-}; do
        echo "$B3/$PRJ.srcs/sources_1/new/$name $B3_REL/$PRJ.srcs/sources_1/new/$name" \
            "$META/basys3/${name%.*}_new.patch"
    done
}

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
    shell_imports
    common_imports
}

# Shared Basys 3 sources (machine.conf B3_COMMON="<name> ...", SPEC.md section 5):
# $FORKS/common/<name> is copied to sources_1/imports/basys3_common/<name>,
# byte-identical (no patch, as the shell copies). Same line format as
# third_party_imports.
common_imports() {
    local name
    for name in ${B3_COMMON:-}; do
        echo "$FORKS/common/$name $B3/$PRJ.srcs/sources_1/imports/basys3_common/$name" \
            "/dev/null"
    done
}

# Shared Basys 3 shell (machine.conf B3_SHELL=1, forks/shell/SPEC.md): every HDL file in
# $FORKS/shell/ is copied to sources_1/imports/basys3_shell/, byte-identical (no patch:
# make diffs stops when a copy differs). Same line format as third_party_imports.
shell_imports() {
    local src f
    [ "${B3_SHELL:-0}" = 1 ] || return 0
    for src in "$FORKS"/shell/*.vhd; do
        [ -f "$src" ] || continue
        f="$(basename "$src")"
        echo "$src $B3/$PRJ.srcs/sources_1/imports/basys3_shell/$f /dev/null"
    done
    shared_imports
}

# Shared third-party sources of the shell ports (machine.conf B3_SHELL=1,
# forks/shell/SPEC.md section 5): every HDL file in $FORKS/third_party/<party>/
# (digilent excluded) is copied to sources_1/imports/<party>/ and patched there with
# $FORKS/third_party/<party>/<stem>.patch when that patch exists. The import is the
# master plus its patch (make diffs stops when a copy differs). A file of the same party
# and name in $META/third_party/ is imported from there instead.
shared_imports() {
    local src party f
    [ "${B3_SHELL:-0}" = 1 ] || return 0
    for src in "$FORKS"/third_party/*/*; do
        [ -f "$src" ] || continue
        case "$src" in *.v|*.sv|*.vhd|*.vhdl) ;; *) continue ;; esac
        party="$(basename "$(dirname "$src")")"
        [ "$party" = digilent ] && continue
        f="$(basename "$src")"
        [ -f "$META/third_party/$party/$f" ] && continue
        echo "$src $B3/$PRJ.srcs/sources_1/imports/$party/$f ${src%.*}.patch"
    done
}
