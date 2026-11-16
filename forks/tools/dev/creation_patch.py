#!/usr/bin/env python3
# Write a git-style creation patch for a file the fork adds (forks/SPEC.md section 5):
# '#' header, diff --git, new file mode, index from git hash-object, all lines added,
# "\ No newline at end of file" when needed. An existing '#' header of <out> is kept
# when no header is given.
#
# Usage: creation_patch.py <fork> <path in fork> <out.patch> [<header text>]
import os
import subprocess
import sys

fork, path, out = sys.argv[1:4]
header = sys.argv[4] if len(sys.argv) > 4 else ""
if not header and os.path.exists(out):
    lines = open(out).read().split("\n")
    header = "\n".join(l for l in lines[:next(i for i, l in enumerate(lines)
                                             if not l.startswith("#"))])
if not header:
    sys.exit("error: no header (give one, or keep the one of an existing patch)")
full = os.path.join(fork, path)
data = open(full).read()
lines = data.split("\n")
noeol = not data.endswith("\n")
if not noeol:
    lines = lines[:-1]
mode = "100755" if os.access(full, os.X_OK) else "100644"
sha = subprocess.run(["git", "hash-object", full], capture_output=True, text=True,
                     check=True).stdout.strip()[:7]
# A path with spaces ends with a tab in the +++ line (as git writes it): GNU patch
# reads the file name up to a tab, otherwise up to the first space.
tab = "\t" if " " in path else ""
o = [l if l.startswith("#") else "# " + l for l in header.split("\n")]
o += ["diff --git a/%s b/%s" % (path, path), "new file mode %s" % mode,
      "index 0000000..%s" % sha, "--- /dev/null", "+++ b/%s%s" % (path, tab),
      "@@ -0,0 +1,%d @@" % len(lines) if len(lines) != 1 else "@@ -0,0 +1 @@"]
o += ["+" + l for l in lines]
if noeol:
    o.append("\\ No newline at end of file")
open(out, "w").write("\n".join(o) + "\n")
print("wrote", out, len(lines), "lines")
