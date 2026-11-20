#!/bin/bash
# Build the bitstreams of all forks of one upstream owner (forks/SPEC.md section 5).
# For each forks/<OWNER>/<repo>/machine.conf: a missing fork tree <DEST>/<repo> is
# cloned from github.com/<OWNER>/<repo>, checked out at the ZIP_URL commit on branch
# Port-to-Basys-3 and ported (fetch, normalize, patch, project). An existing tree is
# used as is (no reset, no re-port). A fork whose bitstream $(BIT) of the fork Makefile
# is up to date (make -q) is skipped, unless FORCE=1. Otherwise 'make roms bitstream'
# runs in the tree, in sequence, log in <DEST>/<repo>.build.log. Exit status 1 if any
# fork fails.
#
# Usage: DEST=<dir> [OWNER=MiSTer-devel] [SETS="<repo>=<set> ..."] [FORCE=1] build_all.sh
#   ROMDIR, ROMZIP, VIVADO pass through the environment to the fork Makefiles.

set -euo pipefail

TOOLS="$(cd "$(dirname "$0")" && pwd)"
FORKS="$(cd "$TOOLS/../.." && pwd)"
OWNER="${OWNER:-MiSTer-devel}"
SETS="${SETS:-}"
FORCE="${FORCE:-}"

if [ -z "${DEST:-}" ]; then
    echo "error: DEST not set (directory holding the fork trees <DEST>/<repo>)" >&2
    exit 2
fi
mkdir -p "$DEST"
DEST="$(cd "$DEST" && pwd)"

confs=("$FORKS/$OWNER"/*/machine.conf)
if [ ! -f "${confs[0]}" ]; then
    echo "error: no machine.conf in $FORKS/$OWNER/*/" >&2
    exit 2
fi

# set_of <repo>: SET override from SETS, empty if none
set_of() {
    local kv
    for kv in $SETS; do
        [ "${kv%%=*}" = "$1" ] && { printf '%s\n' "${kv#*=}"; return 0; }
    done
    return 0
}

summary=()
fail=0
for conf in "${confs[@]}"; do
    repo="$(basename "$(dirname "$conf")")"
    tree="$DEST/$repo"

    if [ ! -f "$tree/Makefile" ]; then
        if [ -e "$tree" ]; then
            summary+=("SKIP  $repo (tree exists, not ported: make port FORK=$tree)")
            fail=1
            continue
        fi
        sha="$(sed -n 's#^ZIP_URL=.*/archive/\([0-9a-f]*\)\.zip$#\1#p' "$conf")"
        if [ -z "$sha" ]; then
            summary+=("SKIP  $repo (no commit in ZIP_URL)")
            fail=1
            continue
        fi
        echo "=== port $repo @ ${sha:0:7}"
        if ! { git clone -q "https://github.com/$OWNER/$repo.git" "$tree" &&
               git -C "$tree" checkout -q -b Port-to-Basys-3 "$sha" &&
               make -C "$FORKS" port FORK="$tree" > "$DEST/$repo.port.log" 2>&1; }; then
            summary+=("FAIL  $repo (clone/port, see $DEST/$repo.port.log)")
            fail=1
            continue
        fi
    fi

    set="$(set_of "$repo")"
    if [ "$FORCE" != 1 ]; then
        # $(BIT) of the fork Makefile; up to date per its $(BIT) rule (inputs: project,
        # sources, ROM files of SET)
        bit="$(make -s --no-print-directory -C "$tree" ${set:+SET="$set"} \
            --eval 'build-all-bit: ; @echo $(BIT)' build-all-bit 2> /dev/null || true)"
        if [ -n "$bit" ] && make -q --no-print-directory -C "$tree" ${set:+SET="$set"} \
            "$bit" > /dev/null 2>&1; then
            summary+=("UP2D  $repo${set:+ (SET=$set)}: $bit")
            continue
        fi
    fi
    echo "=== build $repo${set:+ SET=$set}"
    start=$(date +%s)
    if make -C "$tree" roms bitstream ${set:+SET="$set"} > "$DEST/$repo.build.log" 2>&1; then
        r=OK
    else
        r=FAIL
        fail=1
    fi
    summary+=("$(printf '%-5s %s%s, %d min' "$r" "$repo" "${set:+ (SET=$set)}" \
        $(( ($(date +%s) - start) / 60 )))")
done

echo "=== summary ($OWNER, logs in $DEST/<repo>.build.log)"
printf '%s\n' "${summary[@]}"
exit $fail
