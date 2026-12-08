# Sources, patches and provenance

## Principle

Forks of git-hosted upstreams: same principles; patches and caches live in
`retro_comp_basys3/forks/<user>/<repo>/` (`retro_comp_basys3/forks/SPEC.md`). Forks
patch the upstream files in place (tracked in the fork) and normalize only line endings
and VHDL tabs (forks/SPEC.md section 6).

Every change to an original is a patch against a known original. A clone builds roms and
a bitstream without dev scripting; a dev check proves the tracked tree equals
upstream + normalization + patches.

## Source classes

- Upstream archive (e.g. Dar SourceForge zip)
  - Where: `<SRC_DIR>/`
  - Recorded: `ZIP_URL`, `ZIP_SHA256` in `machine.conf`
  - Listed in README / LICENSE: title line; License lists its terms and each third-party
    core in it (T80, T65, YM2149 ...)
- Third-party HDL not in the archive (e.g. MiST `scandoubler.v`)
  - Where: `contrib/third_party/<party>/`, pristine
  - Recorded: name, author, license, origin URL pinned to a commit, local path
  - Listed in README / LICENSE: Third-party additions, License
- Vendor templates (board master XDC, empty Vivado project, clk_wiz output)
  - Where: `contrib/third_party/digilent/`, generated
  - Recorded: in `contrib/SPEC.md` only
  - Listed in README / LICENSE: not named
- Port work (Makefile, tools, patch content, wrapper, docs)
  - Where: repo root, `contrib/`
  - Recorded: authored here
  - Listed in README / LICENSE: LICENSE (MIT)

## Normalization

- Only files the patches modify are normalized (LF, trailing whitespace stripped, final
  newline, `.vhd` re-indented 2 spaces). Every other upstream file stays as shipped (CRLF
  kept), so the published tree differs from the archive only where the port changes it.
- Each normalization is checked: content with all whitespace removed is unchanged.
- The source board top is not normalized in the tree; the wrapper patch applies to a
  normalized temporary copy.
- File names containing spaces are renamed (spaces to `_`).

## Patches

- `contrib/patches/*.patch`: changes to upstream files, `-p1` from the repo root, one
  concern per patch; new upstream-tree files (PROM script) as creation patches.
- `contrib/basys3/*.patch`: board top -> wrapper, master XDC -> project XDC, empty project
  -> `.xpr`, third-party import fixes; regenerated from the tracked results.
- Each patch has a `#` header: what and why, self-contained, no dates, no references to
  other repositories. A patch keeps changes minimal: no reformatting, renames or
  reordering beyond need; original comments stay unless the code they describe is
  replaced.
- Original release-history comments, unused board/tool files (other board directories,
  `.bat`) and the upstream README are not modified.

## Generated content (never tracked)

Roms, generated PROM VHDL, compiled PROM tool, Vivado run/cache/hw directories, logs,
bitstreams, downloaded archives (unless a repository decides to cache them).
