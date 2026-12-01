#!/bin/bash
# Shallow sparse clones of MiSTer-devel repositories for the survey
# (forks/MiSTer-devel/SURVEY.md, Tier 1): HDL, MRAs and top files only. Release
# binaries (.rbf), the MiSTer framework (sys/) and images are not fetched.
# A repository already cloned is skipped.
#
# Usage: survey_clone.sh <repo list file> <destination> [<parallel jobs>]

set -euo pipefail

list="$1"
dest="$2"
jobs="${3:-4}"
mkdir -p "$dest"

clone_one() {
    local repo="$1" dir="$2/$1"
    [ -e "$dir/.survey_done" ] && return 0
    rm -rf "$dir"
    git clone -q --depth 1 --filter=blob:none --no-checkout \
        "https://github.com/MiSTer-devel/$repo.git" "$dir" || return 0
    git -C "$dir" sparse-checkout set --no-cone \
        '/*' '!/sys/' '!*.rbf' '!*.png' '!*.jpg' '!*.gif' '!*.pdf' '!*.zip'
    git -C "$dir" checkout -q && touch "$dir/.survey_done"
}
export -f clone_one

xargs -P "$jobs" -I{} bash -c 'clone_one "$1" "$2" 2>>"$2/clone_err.log"' _ {} "$dest" \
    < "$list"
