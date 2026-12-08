# Machine repository layout and `contrib/`

One git repository per machine. Normative description: `contrib/SPEC.md` in each
repository.

Exception, forks of git-hosted upstreams (e.g. pinballwizz; user decision 2026-10-28):
the fork carries only the user build (`Makefile` with roms/bitstream/load, the PROM
script, `<PRJ_DIR>/build.tcl`, `.gitignore`, the project under `<SRC_DIR>/<PRJ_DIR>/`,
and the PROM tool sources if the upstream has none). `machine.conf`, dev tools,
specs, patches and the archive cache are tracked in `retro_comp_basys3/forks/` (normative:
`retro_comp_basys3/forks/SPEC.md`). The sections below apply to DarFPGA-zip repos.

## Tree

```
Makefile, machine.conf, .gitignore, README.md, LICENSE
contrib/
  SPEC.md               normative spec (layout, provenance, lifecycle, conventions)
  tools/user/           end-user build: roms.sh, bitstream.sh, build.tcl, open.sh,
                        clean.sh, localize_xpr.sh, normalize_xpr.sh
  tools/dev/            tree regeneration: fetch.sh, extract.sh, normalize.sh,
                        normalize_file.sh, vhdl_formatter.py, apply_patches.sh,
                        project.sh, diffs.sh, paths.sh, empty_project.tcl, clk_wiz.tcl
  third_party/<party>/  pristine non-upstream files (digilent/Basys-3-Master.xdc,
                        mist/scandoubler.v)
  patches/              changes to upstream files; creation patch for the PROM script
  basys3/               changes to copies inside the Vivado project
dloads/                 archive cache (gitignored)
<SRC_DIR>/              upstream as shipped; patched files normalized and patched
                        (tracked)
  <UNZIP_DIR>/<PROM_SCRIPT>                     created by a patch (tracked)
  basys3/<PRJ>.xpr                              project (tracked)
  basys3/<PRJ>.srcs/sources_1/new/<TOP>.vhd     Basys 3 top (tracked)
  basys3/<PRJ>.srcs/constrs_1/imports/digilent-xdc-master/Basys-3-Master.xdc
  basys3/<PRJ>.srcs/sources_1/imports/clk_wiz_0/*.v       MMCM, plain sources
  basys3/<PRJ>.srcs/sources_1/imports/<party>/*           third-party imports
  basys3/proms/                                 generated PROM VHDL (gitignored)
```

`machine.conf` holds the per-machine values (`SRC_DIR`, `ZIP_URL`, `ZIP_SHA256`,
`ZIP_ROOT`, `BOARD_TOP`, `PRJ_DIR=basys3`, `PRJ=TOP=<stem>_basys3`, `ROMSET`,
`UNZIP_DIR`, `PROM_SCRIPT`, `PART`, `CLK_MHZ`); `<stem>` comes from the board top
`<stem>_de10_lite.vhd` (DarFPGA) or the core's machine short name (other upstreams).
`ZIP_ROOT`: top directory of a git-hosted archive (`<repo>-<commit>`), empty otherwise;
see `contrib/SPEC.md` section 2.1.

## Placement rule

- upstream file (fix, clock-enable conversion, exposed signal)
  - Goes to: `contrib/patches/<m>_<topic>.patch`, applied in place; patched file tracked
  - Produced by: authored against the normalized file
- new upstream-tree file (PROM script)
  - Goes to: `contrib/patches/<m>_proms_sh.patch` (creation patch)
  - Produced by: authored
- Basys 3 top from the board top
  - Goes to: `contrib/basys3/<board_top>_to_basys3.patch`
  - Produced by: `make diffs`
- project XDC from the master XDC
  - Goes to: `contrib/basys3/<PRJ>_xdc.patch`
  - Produced by: `make diffs`
- `.xpr` from an empty project
  - Goes to: `contrib/basys3/<PRJ>_xpr.patch`
  - Produced by: `make diffs`
- fix to a third-party import
  - Goes to: `contrib/basys3/<party>_<stem>.patch` (only if it differs)
  - Produced by: `make diffs`
- non-upstream source
  - Goes to: `contrib/third_party/<party>/`, pristine
  - Produced by: copied in
- machine-independent tooling or rules
  - Goes to: `contrib/tools/`, `contrib/SPEC.md`
  - Produced by: authored

Nothing machine-specific goes into `contrib/tools/` or `contrib/SPEC.md`.

## Identical files

`Makefile`, `.gitignore`, `LICENSE`, `contrib/SPEC.md`, `contrib/tools/` and
`contrib/third_party/digilent/` are byte-identical across all machine repositories. A
change to one is applied to all and checked by hash.

## Tools split

- `tools/user/`: everything `make roms`, `make bitstream`, `make load`, `make clean` and
  `make open` need. A clone that only builds uses nothing else.
- `tools/dev/`: regeneration of the tracked tree (`make pristine`, `baseline`, `patch`,
  `project`, `diffs`, `check`). Tracked, so any clone can prove the tree with
  `make check`.

## Tracked results and their patches

Both are tracked: the patched upstream files and the generated project (wrapper, XDC,
clk_wiz sources, `.xpr`) so a clone builds directly; and the patches that regenerate them
so the provenance is reviewable. Edit the tracked result, run `make diffs`, commit both.
