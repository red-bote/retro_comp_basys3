# Fork environment for the dev tools (forks/SPEC.md section 4). Sourced by every tool.
#   FORK  (required)  fork working tree; set as ROOT
#   META  (optional)  forks/<user>/<repo>; default from the URL of the fork's
#                     'upstream' remote if present, else 'origin'
# Sets ROOT, META, FORKS, TOOLS and reads $META/machine.conf (the fork has none).

TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORKS="$(cd "$TOOLS/../.." && pwd)"

if [ -z "${FORK:-}" ]; then
    echo "error: FORK not set (path to the fork working tree)" >&2
    exit 2
fi
ROOT="$(cd "$FORK" && pwd)"

if [ -z "${META:-}" ]; then
    url="$(git -C "$ROOT" remote get-url upstream 2> /dev/null ||
           git -C "$ROOT" remote get-url origin)"
    slug="$(printf '%s\n' "$url" | sed -E 's#^(https://|git@)github\.com[:/]##; s#\.git$##')"
    META="$FORKS/$slug"
fi
if [ ! -f "$META/machine.conf" ]; then
    echo "error: no machine.conf in $META" >&2
    echo "       add the original repository as remote 'upstream'" >&2
    echo "       (git -C $ROOT remote add upstream <URL>), or set META=forks/<user>/<repo>" >&2
    exit 2
fi
META="$(cd "$META" && pwd)"

. "$META/machine.conf"
