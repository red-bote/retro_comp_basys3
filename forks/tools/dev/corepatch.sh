#!/bin/bash
# Write the change to upstream file(s) in the fork as $META/patches/<TOPIC>.patch
# (forks/SPEC.md section 5). Base: the file from the pinned upstream archive,
# normalized (normalize_file.sh, files under <SRC_DIR>), with every other patch in
# $META/patches/ applied in glob order (patches touching the same file must not
# overlap). An existing leading '#' header of <TOPIC>.patch is kept; a new patch gets a
# placeholder header to be completed. Nothing in the fork is written.
#
# Usage: FORK=<fork> FILE="<path in fork> [...]" TOPIC=<name> corepatch.sh
#        (one concern per patch; several files when the concern spans them)

set -euo pipefail

. "$(dirname "$0")/env.sh"

read -r -a files <<< "${FILE:?FILE not set (path(s) in the fork, e.g. $SRC_DIR/src/x.v)}"
topic="${TOPIC:?TOPIC not set (patch name without .patch)}"
out="$META/patches/$topic.patch"
zip="$META/dloads/$SRC_DIR.zip"
work="/tmp/${PRJ}_corepatch"

for file in "${files[@]}"; do
    [ -f "$ROOT/$file" ] || { echo "error: $ROOT/$file not found" >&2; exit 1; }
done
[ -f "$zip" ] || "$TOOLS/fetch.sh"

rm -rf "$work"
mkdir -p "$work/base" "$META/patches"
trap 'rm -rf "$work"' EXIT

# Base tree: the upstream SRC_DIR and the repository-level files named in FILE.
unzip -q "$zip" "$ZIP_ROOT/$SRC_DIR/*" -d "$work/zip"
cp -a "$work/zip/$ZIP_ROOT/$SRC_DIR" "$work/base/"
hdr=""
[ -f "$out" ] && hdr="$(sed -n '/^#/!q;p' "$out")"
[ -n "$hdr" ] || hdr="# TODO: what changes and why (1-5 lines)"
: > "$work/body"
for file in "${files[@]}"; do
if [ "${file#$SRC_DIR/}" = "$file" ]; then
    unzip -q -o "$zip" "$ZIP_ROOT/$file" -d "$work/zip" 2> /dev/null ||
        { echo "error: $file is not in the upstream archive (use a creation patch)" >&2; exit 1; }
    mkdir -p "$work/base/$(dirname "$file")"
    cp "$work/zip/$ZIP_ROOT/$file" "$work/base/$file"
fi
[ -f "$work/base/$file" ] ||
    { echo "error: $file is not in the upstream archive (use a creation patch)" >&2; exit 1; }
[ "${file#$SRC_DIR/}" != "$file" ] && "$TOOLS/normalize_file.sh" "$work/base/$file"

# Other patches that modify FILE, in glob order.
for p in "$META"/patches/*.patch; do
    [ "$p" = "$out" ] && continue
    grep -qx -- "--- a/$file" "$p" || continue
    # apply only the hunks for FILE: split the patch at its file headers
    # (a file header is a '--- ' line followed by a '+++ ' line)
    awk -v f="$file" '
        /^(diff --git |index |new file mode |deleted file mode )/ { next }
        { if (n && $0 ~ /^\+\+\+ / && prev ~ /^--- /) { split(prev, a, " "); keep = (a[2] == "a/" f) }
          if (n && keep) print prev
          prev = $0; n = 1 }
        END { if (n && keep) print prev }' "$p" > "$work/part.patch"
    (cd "$work/base" && patch -p1 -s --no-backup-if-mismatch < "$work/part.patch") ||
        { echo "error: $(basename "$p") does not apply to the base of $file" >&2; exit 1; }
    echo "base includes: $(basename "$p")"
done

if cmp -s "$work/base/$file" "$ROOT/$file"; then
    echo "error: $file equals its base; nothing to record" >&2
    exit 1
fi
rc=0
diff -u --label "a/$file" --label "b/$file" "$work/base/$file" "$ROOT/$file" \
    >> "$work/body" || rc=$?
[ "$rc" -le 1 ] || { echo "error: diff failed for $file" >&2; exit 1; }
done

{ printf '%s\n' "$hdr"; cat "$work/body"; } > "$out.tmp"
mv "$out.tmp" "$out"
echo "wrote $out ($(grep -c '^[-+][^-+]' "$out") changed lines)"
case "$hdr" in "# TODO:"*) echo "notice: complete the '#' header of $out" ;; esac
