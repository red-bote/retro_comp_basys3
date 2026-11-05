#!/bin/bash
# Normalize an extracted source tree (SPEC.md section 3, step 4). Only the files the
# patches modify are normalized: the targets of $META/patches/*.patch
# (normalize_file.sh: line endings to LF, tabs kept). Every
# other upstream file, including the board top <BOARD_TOP> (project.sh and diffs.sh
# normalize a temporary copy of it), is left as shipped, so the published tree differs
# from the zip only where the port changes it. File names are kept as shipped (a patch
# target with a space in its name is an error: patch paths cannot hold one). Idempotent.
#
# Usage: normalize.sh [<dir>]   (default: $FORK/<SRC_DIR>)

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/env.sh"
dir="${1:-$ROOT/$SRC_DIR}"

fail=0
# Files the patches modify, as paths below <SRC_DIR>/ (creation patches have no
# 'a/' side and are skipped).
while IFS= read -r rel; do
    case "$rel" in *' '*)
        echo "error: patch target with a space in its name: $rel" >&2
        fail=1
        continue ;;
    esac
    f="$dir/$rel"
    [ -f "$f" ] || continue
    "$HERE/normalize_file.sh" "$f" || fail=1
done < <(sed -n "s|^--- a/$SRC_DIR/||p" "$META"/patches/*.patch 2>/dev/null | sort -u)

exit "$fail"
