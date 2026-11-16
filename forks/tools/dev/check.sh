#!/bin/bash
# Prove the fork tree equals upstream + normalization + patches (forks/SPEC.md
# section 5). Never deletes in the fork: copies the fork's tracked and untracked
# non-ignored files to /tmp/<PRJ>_check/fork, regenerates <SRC_DIR> there (pristine,
# fetch, extract, normalize, patch, project) and the repository-level files the patches
# create or modify, and compares the non-ignored file sets and contents of <SRC_DIR>
# and of those files. A Basys 3 directory outside <SRC_DIR> (machine.conf B3_DIR) is
# regenerated and compared as a whole. Exit status 1 when they differ.

set -euo pipefail

. "$(dirname "$0")/env.sh"
. "$TOOLS/paths.sh"
export META

work="/tmp/${PRJ}_check"
copy="$work/fork"
rm -rf "$work"
mkdir -p "$copy"

# Fork copy: non-ignored files present in the working tree (no roms, PROM VHDL or
# Vivado outputs; index entries of deleted or moved files skipped).
git -C "$ROOT" ls-files -co --exclude-standard -z |
    (cd "$ROOT" && while IFS= read -r -d '' f; do if [ -f "$f" ]; then printf '%s\0' "$f"; fi; done |
     xargs -0 cp --parents -t "$copy")
git -C "$copy" init -q

# Repository-level patch targets (outside <SRC_DIR>): created ones are removed, modified
# ones restored from the archive, so the patches regenerate them.
zip="$META/dloads/$SRC_DIR.zip"
FORK="$copy" "$TOOLS/fetch.sh"
# Paths may contain spaces: the name runs to a tab or the end of the line.
awk '/^--- /{ old = substr($0, 5); sub(/\t.*/, "", old); next }
     /^\+\+\+ /{ new = substr($0, 5); sub(/\t.*/, "", new); print old "\t" new }' \
    "$META"/patches/*.patch |
    sed 's#\(^\|\t\)[ab]/#\1#g' | sort -u | while IFS=$'\t' read -r old new; do
    case "$new" in "$SRC_DIR"/*) continue ;; esac
    echo "$new" >> "$work/root.lst"
    if [ "$old" = /dev/null ]; then
        rm -f "$copy/$new"
    else
        unzip -q -o -j "$zip" "$ZIP_ROOT/$new" -d "$copy/$(dirname "$new")"
    fi
done
touch "$work/root.lst"

rm -rf "${copy:?}/$SRC_DIR"
# Basys 3 directory outside <SRC_DIR>: regenerated (patches, project) like <SRC_DIR>.
b3_out=""
case "$B3_REL/" in
"$SRC_DIR"/*) ;;
*)  b3_out="$B3_REL"
    rm -rf "${copy:?}/$B3_REL" ;;
esac
FORK="$copy" "$TOOLS/extract.sh"
# Upstream files count as tracked (as in the fork), regardless of the ignore rules.
git -C "$copy" add -f -- "$SRC_DIR"
FORK="$copy" "$TOOLS/normalize.sh" "$copy/$SRC_DIR"
FORK="$copy" "$TOOLS/apply_patches.sh"
FORK="$copy" "$TOOLS/project.sh"

# Non-ignored file lists of <SRC_DIR> in the fork and in the regenerated copy.
list() {
    { git -C "$1" ls-files -co --exclude-standard -- "$SRC_DIR" ${b3_out:+"$b3_out"} |
          while read -r f; do [ -e "$1/$f" ] && echo "$f"; done
      while read -r f; do [ -e "$1/$f" ] && echo "$f"; done < "$work/root.lst"
    } | sort -u
}
list "$ROOT" > "$work/fork.lst"
list "$copy" > "$work/copy.lst"

status=0
if ! diff "$work/fork.lst" "$work/copy.lst" > "$work/files.diff"; then
    echo "file sets differ (< fork only, > regenerated only):"
    cat "$work/files.diff"
    status=1
fi
comm -12 "$work/fork.lst" "$work/copy.lst" | while read -r f; do
    cmp -s "$ROOT/$f" "$copy/$f" || echo "content differs: $f"
done | tee "$work/content.diff"
[ -s "$work/content.diff" ] && status=1

echo "check: $([ "$status" -eq 0 ] && echo passed || echo "failed (details in $work)")"
exit "$status"
