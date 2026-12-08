---
description: Prepare machine repositories for review, commit and push by the user
---

# Publish changes

Agents prepare; the user reviews, commits and pushes.

1. **Checks before review.**
   - Every patch reproduces its tracked target; tree regenerates from the archive.
   - No generated or copyrighted content visible in `git status` (roms, PROM VHDL,
     Vivado outputs, logs).
   - Docs updated for every rule or layout change.
2. **Review commands** (give to the user):
   - meld over all changed files: per repo, `git show HEAD:<path>` to a temp dir, then one
     `meld --diff <old> <new> ...` window.
   - `git difftool -d -t meld` per repo for a directory view.
3. **Build and hardware test** of affected machines (user), on request; record results
   with dates.
4. **Commit** (user). Prefer one commit per repository per change set; every commit must
   build. Multi-repo loop:

   ```
   for m in */; do git -C ${m%/} commit -qam "<message>" && echo "committed ${m%/}"; done
   ```

   (`-a` only when all changes are tracked files; otherwise
   `git add --pathspec-from-file`).
   Commit message: a subject line (imperative, 72 columns at most) and, when needed, a
   few bullets naming what changed (areas or files), enough for a developer to locate
   the change. For a fix, the subject names the issue fixed in brief (e.g. "Fix jump,
   land and fall playing walk sounds on Basys 3"). No measurements, test logs or
   history; those belong in the spec and README.
5. **Unpushed corrections** (user): `git reset --soft HEAD~N && git commit -m "<message>"`
   squashes without changing the tree; never rewrite pushed history.
6. **Push** (user): `for m in */; do git -C ${m%/} push -q && echo "pushed ${m%/}"; done`.
7. **Status**: per repo uncommitted count, ahead/behind `@{u}`, last commit subject.
8. **Clean-clone test** (user): clone from the remote into a fresh directory,
   `make roms bitstream`, `make load`.
