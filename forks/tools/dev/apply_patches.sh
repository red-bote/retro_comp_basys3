#!/bin/bash
# Apply $META/patches/*.patch in place to the fork tree (forks/SPEC.md section 5).
# Paths in the patches are a/<SRC_DIR>/..., applied with -p1 from the fork
# root. A patch that already reverse-applies is skipped; one that applies
# neither way fails. Patches with binary files (git format, 'GIT binary patch')
# are applied with git apply.

set -euo pipefail

. "$(dirname "$0")/env.sh"
cd "$ROOT"

for p in "$META"/patches/*.patch; do
    [ -e "$p" ] || continue
    # git-format patches with binary files: GNU patch cannot apply them, git apply can
    if grep -q '^GIT binary patch' "$p"; then
        if git apply -R --check "$p" > /dev/null 2>&1; then
            echo "already applied: $p"
        elif git apply --check "$p" > /dev/null 2>&1; then
            echo "applying: $p"
            git apply "$p"
        else
            echo "error: $p does not apply (git apply)" >&2
            exit 1
        fi
        continue
    fi
    if patch -p1 -R --dry-run --forward -s < "$p" > /dev/null 2>&1; then
        echo "already applied: $p"
    elif patch -p1 --dry-run --forward -s < "$p" > /dev/null 2>&1; then
        echo "applying: $p"
        patch -p1 --forward --no-backup-if-mismatch -s < "$p"
    else
        echo "error: $p does not apply (context mismatch)" >&2
        exit 1
    fi
done
