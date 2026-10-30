#!/bin/bash
# Extract the cached upstream archive into the fork root (forks/SPEC.md section 5).
# ZIP_ROOT empty: the archive holds <SRC_DIR>/ at its top level (e.g. SourceForge).
# ZIP_ROOT set: <SRC_DIR>/ sits under that top directory (git host archive, e.g.
# <repo>-<commit>/); only <ZIP_ROOT>/<SRC_DIR>/ is extracted, to <SRC_DIR>/.

set -euo pipefail

. "$(dirname "$0")/env.sh"

zip="$META/dloads/$SRC_DIR.zip"

if [ -z "${ZIP_ROOT:-}" ]; then
    unzip -q -o "$zip" -d "$ROOT"
    exit 0
fi

work="$(mktemp -d /tmp/${PRJ}_extract.XXXXXX)"
trap 'rm -rf "$work"' EXIT
unzip -q -o "$zip" "$ZIP_ROOT/$SRC_DIR/*" -d "$work"
mkdir -p "$ROOT/$SRC_DIR"
cp -a "$work/$ZIP_ROOT/$SRC_DIR/." "$ROOT/$SRC_DIR/"
