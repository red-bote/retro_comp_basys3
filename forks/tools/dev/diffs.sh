#!/bin/bash
# Regenerate $META/basys3/*.patch from the fork project files against their
# originals (forks/SPEC.md section 5). The .xpr baseline is a freshly created
# and normalized empty project (Vivado runs from /tmp).

set -euo pipefail

. "$(dirname "$0")/env.sh"
. "$TOOLS/paths.sh"

VIVADO="${VIVADO:-/tools/Xilinx/Vivado/2020.2/bin/vivado}"
T="$TOOLS"
work="/tmp/${PRJ}_diffs"

# mkpatch <orig> <orig_label> <new> <new_label> <out>: an existing leading '#' header
# in <out> is kept.
mkpatch() {
    local rc=0 hdr="" la="a/$2"
    [ "$2" = /dev/null ] && la=/dev/null
    [ -f "$5" ] && hdr="$(sed -n '/^#/!q;p' "$5")"
    { [ -n "$hdr" ] && printf '%s\n' "$hdr"
      diff -u --label "$la" --label "b/$4" "$1" "$3" || rc=$?
    } > "$5.tmp"
    [ "$rc" -le 1 ] || { rm -f "$5.tmp"; echo "error: diff failed for $3" >&2; exit 1; }
    mv "$5.tmp" "$5"
    echo "wrote $5 ($(grep -c '^[-+][^-+]' "$5" || true) changed lines)"
}

# Guard: a Vivado GUI session rewrites the .xpr (absolute Path, sim_1 options); such a
# .xpr is not recorded.
if ! grep -q "<Project [^>]*Path=\"$PRJ.xpr\"" "$XPR"; then
    echo "error: $XPR rewritten by a Vivado session (absolute Path); restore it" >&2
    echo "       (git checkout of the .xpr, or normalize_xpr.sh and remove GUI additions)," >&2
    echo "       then rerun make diffs" >&2
    exit 1
fi

# The wrapper patch base is a normalized copy of the board top (the tracked board top
# stays as shipped).
rm -rf "$work"
mkdir -p "$work" "$META/basys3"
read -r board_top board_top_label < <(board_top_base "$work")
mkpatch "$board_top" "${board_top_label#a/}" "$WRAPPER" "$WRAPPER_REL" "$WRAPPER_PATCH"
mkpatch "$XDC_ORIG" "$XDC_ORIG_REL" "$XDC" "$XDC_REL" "$XDC_PATCH"

# Derived sources: patch base is a normalized copy of the upstream file, as the wrapper.
derived_files | while read -r orig orig_rel target target_rel p; do
    base="$work/derived_$(basename "$orig")"
    cp "$orig" "$base"
    "$T/normalize_file.sh" "$base"
    mkpatch "$base" "$orig_rel" "$target" "$target_rel" "$p"
done

# New sources: creation patches against /dev/null, as a wrapper without a board top.
new_files | while read -r target target_rel p; do
    mkpatch /dev/null /dev/null "$target" "$target_rel" "$p"
done

# Third-party imports: a patch only when the import differs from the original.
third_party_imports | while read -r orig imp p; do
    # Shell copies (patch /dev/null): no patch, the master in forks/shell/ is edited.
    if [ "$p" = /dev/null ]; then
        if ! cmp -s "$orig" "$imp"; then
            echo "error: ${imp#$ROOT/} differs from $orig (edit the master)" >&2
            exit 1
        fi
        continue
    fi
    # Shared third-party copies (forks/third_party/): no patch here, the master and its
    # patch in forks/third_party/<party>/ are edited.
    case "$orig" in "$FORKS"/third_party/*)
        exp="$work/shared_$(basename "$orig")"
        cp "$orig" "$exp"
        [ -f "$p" ] && patch -s --no-backup-if-mismatch "$exp" < "$p"
        if ! cmp -s "$exp" "$imp"; then
            echo "error: ${imp#$ROOT/} differs from $orig + patch (edit the master)" >&2
            exit 1
        fi
        continue ;;
    esac
    if cmp -s "$orig" "$imp"; then
        rm -f "$p"
    else
        mkpatch "$orig" "${orig#$META/}" "$imp" "${imp#$ROOT/}" "$p"
    fi
done

rm -rf "$work"
mkdir -p "$work"
(cd "$work" && "$VIVADO" -mode batch -nolog -nojournal \
    -source "$T/empty_project.tcl" -tclargs "$work/empty" "$PRJ" "$PART")
"$TOOLS/normalize_xpr.sh" "$work/empty/$PRJ.xpr"
mkpatch "$work/empty/$PRJ.xpr" "$XPR_REL" "$XPR" "$XPR_REL" "$XPR_PATCH"
rm -rf "$work"
