# Basys 3 forks: layout, metadata and dev lifecycle

Normative for forks of git-hosted upstream repositories (e.g. pinballwizz). DarFPGA-zip
machine repositories keep their self-contained `contrib/` layout (`contrib/SPEC.md`
in those repositories).

## 1. Rule

- A fork carries only what scripts the ROM generation and the bitstream build/load
  (`make roms`, `make bitstream`, `make load`).
- All dev scripting and metadata for forks (specs, patches, dev tools, archive cache)
  are tracked in `retro_comp_basys3/forks/`.
- Decision: user, 2026-10-28.

Core files of MiSTer forks (upstream files shared with the MiSTer build). pinballwizz
forks are out of scope (user, 2026-12-09):

- Change a core file only where the Basys 3 build needs it. No drive-by changes:
  no comment corrections, refactoring, renames, cleanups or "equivalent" rewrites of
  upstream code, even where the port knows better.
- A Basys 3 change sits behind a parameter or generic whose default keeps the
  upstream logic (e.g. `ROM_INIT = 0`, `CLK_CE = 0`). The default path is the upstream
  code as written, not a functional equivalent. Where a clock/enable selection cannot
  express the original (latch, asynchronous self-reset, instance of a module without
  an enable), a `generate` keeps the upstream code in the default branch.
- Alternatives that leave the default path upstream: a Verilog define set in the
  Basys 3 `.xpr` only (`<Define Name=... Val="1"/>`, `` `ifdef `` new, `` `else ``
  upstream text verbatim; Quartus does not set it), e.g. Missile Command 3g, Centipede
  3e. A file the Basys 3 build replaces as a whole: `DERIVED` copy in
  `sources_1/new/`, in the `.xpr` in place of the core file (section 5), which stays
  upstream (Centipede `trackball_vivado.v`).
- Vivado-only fixes (port widths, unconnected VHDL inputs) match what the original
  toolchain already does with that code.
- The original target cannot be tested here: check with `make quartus` against the
  upstream commit (`REF=<commit>`), fitter summary and warning set compared.
- Decision: user, 2026-12-09 ("so long as we're not changing mister files just
  because we think we know better than them"). First applied: DK Jr 3p.

## 2. Fork contents

| Path                              | Role                                           |
|-----------------------------------|------------------------------------------------|
| `Makefile`                        | `roms`, `bitstream`, `load`, `clean`           |
| `.gitignore`                      | roms, PROM VHDL, Vivado outputs                |
| `<SRC_DIR>/<PRJ_DIR>/<PRJ>.xpr`   | Vivado project (browse, build)                 |
| `<SRC_DIR>/<PRJ_DIR>/build.tcl`   | batch build of the `.xpr`                      |
| `<SRC_DIR>/<PRJ_DIR>/<PRJ>.srcs/` | wrapper, XDC, MMCM                             |
| `<SRC_DIR>/tools/<PROM_SCRIPT>`   | tool compile, rom unzip, PROM VHDL to `proms/` |
| `<SRC_DIR>/tools/tools_prom_src/` | PROM tool sources, if upstream has none        |

- Optional items (LICENSE, README Basys 3 section, `make clean`/`make open`,
  `ATTRIBUTION.md`): kept for now, to be re-evaluated (user, 2026-10-28).
- Fork scripting is the `Makefile`, the PROM script and `build.tcl` (user,
  2026-10-28); no `contrib/` and no `machine.conf` in the fork. A fresh clone builds
  with `make roms bitstream load`.
- PROM script (board-neutral, beside the upstream `.bat`): compiles `make_vhdl_prom` into
  `tools/tools_prom_src/bin/`, unzips the romset (`ROMZIP`, else `ROMDIR`, default
  `~/roms`) into `tools/unzip/`, writes the PROM VHDL and the stamp `.done` into the
  upstream `proms/`, where the original board project reads it too; the Basys 3 `.xpr`
  imports it in place.
- `build.tcl`: run by `make bitstream` from `/tmp`; writes the real absolute `Path`
  into the `.xpr`, opens it, builds to `write_bitstream`, writes the tracked `.xpr`
  text back (also on error).
- DarFPGA-zip repositories are unchanged (user, 2026-10-28).
- The Vivado project imports the upstream sources in place (`$PPRDIR/../src/...`);
  `<PRJ>.srcs/sources_1/new/` holds the wrapper `<TOP>.vhd` (user, 2026-10-28), the
  `DERIVED` copies and, since 2026-11-13 (user), the HDL files written for the Basys 3
  build (`NEW_SRCS`).
- Pmod assignment of the MiSTer-devel ports (user, 2026-11-15): joystick on Pmod
  JXADC (wrapper port `JXADC(4 downto 0)` in, pins 1/2/3/4/7 = J3/L3/M2/N2/K3 =
  right/left/down/up/fire, XDC pull-ups), PmodAMP2 on Pmod JA (wrapper port
  `JA(3 downto 0)` out, pins 1/2/4 = AIN/GAIN/SHUTD on J1/L2/G2). This reverses the
  2026-11-05 standard for these five ports only. The pinballwizz forks, the
  sf-darfpga contrib ports and the docs (`.agent/rules/30-hdl-conventions.md`,
  `README.md`, templates) keep joystick on JA and PmodAMP2 on JXADC for now.
- Project outside `<SRC_DIR>` (user, 2026-11-13, first: Zaxxon): `machine.conf`
  `B3_DIR=<dir>` places the Basys 3 directory at `<dir>` below the repository root
  (default `<SRC_DIR>/<PRJ_DIR>`). With `B3_DIR=basys3` the fork's additions are
  `basys3/` (project, build script, README), `basys3/tools/` (ROM scripts)
  and `basys3/roms/` (generated ROM files): `<SRC_DIR>` holds only upstream files and
  core patches. Paths in the `.xpr`: `$PPRDIR/../<SRC_DIR>/...`, `$PPRDIR/roms/...`.
- Core changes are patches applied to the upstream files in the fork; the patched
  upstream files are tracked in the fork (candidate pull-request content).

## 3. Metadata in `retro_comp_basys3/forks/`

| Path                            | Content                                         |
|---------------------------------|-------------------------------------------------|
| `SPEC.md`                       | this specification                              |
| `Makefile`                      | dev targets, `FORK=<path to the fork>`          |
| `tools/dev/`                    | shared dev tools, parameterized (section 4)     |
| `third_party/digilent/`         | `Basys-3-Master.xdc`, patch base of project XDC |
| `third_party/<party>/`          | shared third-party HDL of the shell ports       |
| `shell/`                        | shared Basys 3 shell (MiSTer-devel), its spec   |
| `common/`                       | shared Basys 3 HDL (`B3_COMMON`, section 5)     |
| `<user>/<repo>/machine.conf`    | per-machine values (all keys), dev tools        |
| `<user>/<repo>/PORTING_SPEC.md` | machine-specific design intent and status       |
| `<user>/<repo>/patches/`        | core patches (`a/<SRC_DIR>/...`, `-p1`)         |
| `<user>/<repo>/basys3/`         | wrapper, XDC, `.xpr` patches (`make diffs`)     |
| `<user>/<repo>/third_party/`    | per-fork third-party HDL imports (not shell)    |
| `<user>/<repo>/dloads/`         | upstream archive cache (gitignored)             |

`<user>/<repo>` is the GitHub owner and repository of the upstream: the fork's
`upstream` remote, else its `origin` (`pinballwizz/TangNano20K-DonkeyKongJr`).

### 3.1 Forks

Local clones in `pinballwiz/<repo>` beside this repository, branch `Port-to-Basys-3`,
metadata in `forks/pinballwizz/<repo>/`. A fresh clone has `origin` = pinballwizz. After
the GitHub fork, `origin` = red-bote and `upstream` = pinballwizz, and the fork's
default branch is `Port-to-Basys-3` (`gh repo edit --default-branch`).

| Repository                 | Machine         | origin      | upstream    |
|----------------------------|-----------------|-------------|-------------|
| `TangNano20K-DonkeyKong`   | Donkey Kong     | red-bote    | pinballwizz |
| `TangNano20K-DonkeyKongJr` | Donkey Kong Jr. | red-bote    | pinballwizz |
| `TangNano9K-Pacman`        | Pac-Man         | red-bote    | pinballwizz |
| `TangNano9K-MsPacman`      | Ms. Pac-Man     | red-bote    | pinballwizz |
| `TangNano9K-PacmanPlus`    | Pac-Man Plus    | red-bote    | pinballwizz |
| `EBAZ4205-Mappy`           | Mappy           | red-bote    | pinballwizz |
| `TangNano20K-MoonPatrol`   | Moon Patrol     | red-bote    | pinballwizz |
| `TangNano20K-DigDug`       | Dig Dug         | red-bote    | pinballwizz |

Upstream root `README.md`: the link to the upstream board photo is removed in every fork
(`patches/readme_no_photo.patch`, user, 2026-11-06). The photo file stays. TODO: a
photo of the Basys 3 bench setup in its place.

## 4. Dev tools

- Every tool sources `tools/dev/env.sh`, which sets:
  - `ROOT`: the fork working tree (`FORK`, required, absolute or relative);
  - `META`: `forks/<user>/<repo>`, from the URL of the fork's `upstream` remote if it
    exists, else `origin`, unless set; stops when `$META/machine.conf` is missing;
  - `FORKS`: `retro_comp_basys3/forks/`; `TOOLS`: `forks/tools/dev/`;
  - per-machine values from `$META/machine.conf`.
- Path mapping from the self-contained layout:

| Self-contained repo               | Fork                                      |
|-----------------------------------|-------------------------------------------|
| `contrib/patches/`                | `$META/patches/`                          |
| `contrib/basys3/`                 | `$META/basys3/`                           |
| `contrib/third_party/digilent/`   | `$FORKS/third_party/digilent/`            |
| `contrib/third_party/<party>/`    | `$META/third_party/<party>/`              |
| `dloads/`                         | `$META/dloads/`                           |
| `contrib/tools/dev/`              | `$FORKS/tools/dev/`                       |
| `contrib/tools/user/` xpr helpers | `$FORKS/tools/dev/` (localize, normalize) |
| `contrib/tools/user/` build       | fork `Makefile`, PROM script, `build.tcl` |
| `machine.conf`                    | `$META/machine.conf`                      |

- Refactor note: one parameterized copy of the dev tools for all forks replaces a copy
  per repository (maintainability over minimal change).

## 5. Lifecycle

Run from `retro_comp_basys3/forks/` with `FORK=<path>`:

| Target      | Effect                                                            |
|-------------|-------------------------------------------------------------------|
| `fetch`     | download `ZIP_URL` to `$META/dloads/`, check `ZIP_SHA256`         |
| `normalize` | normalize the upstream files the patches modify (section 6)       |
| `patch`     | apply `$META/patches/*.patch` in `FORK` (skips applied ones)      |
| `project`   | regenerate the Vivado project in `FORK` from originals + patches  |
| `port`      | `fetch`, `normalize`, `patch`, `project`: upstream clone to port  |
| `diffs`     | regenerate `$META/basys3/*.patch` from the project in `FORK`      |
| `check`     | regenerate a `/tmp` copy, compare with `FORK`                     |
| `corepatch` | `FILE="<paths>" TOPIC=<name>`: write `$META/patches/<name>.patch` |
| `gowin`     | build the original Gowin project of `FORK` in `/tmp`              |
| `quartus`   | build the original Quartus project of `FORK` in `/tmp` (MiSTer)   |
| `metrics`   | append the last Vivado build's figures to `$META/metrics.csv`     |
| `elab`      | compile and elaborate the Basys 3 project in `/tmp`, no synthesis |
| `build-all` | `DEST=<dir>`, no `FORK`: port missing forks, build all (below)    |

- `build-all` (2026-11-20, user): `tools/dev/build_all.sh`. For each
  `forks/<OWNER>/<repo>/machine.conf` (`OWNER` default `MiSTer-devel`), fork tree
  `<DEST>/<repo>`. A missing tree is cloned from `github.com/<OWNER>/<repo>`, checked
  out on branch `Port-to-Basys-3` at the `ZIP_URL` commit and ported (`port`, log
  `<DEST>/<repo>.port.log`). An existing tree is used as is: no reset, no re-port
  (after changed patches, reset the tree and run `port`, or remove it). A tree without
  a fork `Makefile` is skipped. A fork whose bitstream is up to date is skipped
  (`UP2D`; 2026-11-20, user): `$(BIT)` read from the fork `Makefile` (`--eval`), checked
  with `make -q $(BIT)` against its `$(BIT)` rule (inputs: project, sources, ROM files
  of `SET`; ROM files of another set: an existing bitstream counts as up to date). A
  changed romset zip in `ROMDIR` is not an input. `FORCE=1` builds all. Otherwise
  `make roms bitstream` runs in each tree in sequence, log `<DEST>/<repo>.build.log`
  (overwrites the ROM files, the Vivado run and the `$(BIT)` copy of `SET`).
  `SETS="<repo>=<set> ..."` passes `SET` to a fork (e.g.
  `Arcade-Pacman_MiSTer=mspacman`). `ROMDIR`, `ROMZIP`, `VIVADO` pass
  through the environment. Prints a summary (OK/FAIL/SKIP/UP2D, minutes per fork), exit 1
  on any failure. No `metrics` rows (tracked file; run `metrics` per fork). The
  pinballwizz forks (different clone source and branch) are not covered.
  Refactoring: one target instead of a per-session shell loop.

- `gowin` copies the fork's non-ignored files and all PROM VHDL under `<SRC_DIR>/proms/`,
  subdirectories included (DK: `proms/snd/`, 2026-11-03).
- `quartus` copies the fork's non-ignored files, or with `REF=<git ref>` the files of
  that ref, and compiles the `.qpf` at the fork root. It reports errors, the fitter
  summary and the RAM summary (its MIF column shows each RAM's initialization file).
  Purpose: check that the Basys 3 changes to shared core files leave the MiSTer build
  intact, e.g. upstream commit against `Port-to-Basys-3`. Quartus Prime Lite 17.0.2
  with Cyclone V, default `/tools/intelFPGA_lite/17.0` (2026-11-09). Added as a
  reusable target instead of a one-off command (refactoring for maintainability).
- `elab` compiles a copy of VHDL files with `translate_off` ... `translate_on` regions
  blanked, as synthesis skips them (e.g. T48 test bench hooks whose package a project
  does not ship). `GENERICS="<NAME=value> ..."` sets top-level generics, to elaborate
  a build variant (first use: Zaxxon `FLASH_SAMPLES=true`, 2026-11-12). The top VHDL
  file is compiled from a copy with the generic defaults replaced: `xelab
  -generic_top` also applies to VHDL units instantiated from Verilog and fails on them.
  Refactoring: a tool option instead of a per-machine elaboration script.
- `elab` compiles the Verilog files (`.v`, `.sv`) in one `xvlog` call in `.xpr` order
  as SystemVerilog, as Vivado synthesis accepts SV constructs in `.v` files (DK, DK Jr,
  Robotron). `machine.conf` `ELAB_VERILOG="<path> ..."` (paths relative to the fork
  root): files compiled as Verilog instead (2026-11-20, first use: Centipede
  `rtl/centipede.v`, the T65 port `do` is an SV keyword). A tried change to Verilog
  for all `.v` files failed DK, DK Jr and Robotron and was reverted.
- `machine.conf` `ELAB_VHDL93="<path> ..."` (paths relative to the fork root): files
  `elab` compiles as VHDL-93, as Vivado reads a `.vhd` without `VHDL2008` in the `.xpr`,
  in place of VHDL-2008 (2026-12-23, first use: Poly Play, `default` as a name).
- `elab` compiles VHDL files with the extension `.vhd` or `.vhdl` (any case), as
  Vivado does (2026-12-15, first use: Atari Tetris POKEY files; before, `.vhdl` files
  were skipped without notice).
- `elab` also runs `verilog_lint.py unnamed-decl` on the `.xpr` (2026-12-13, user
  request after Time Pilot '84 build 1): a declaration in an unnamed procedural
  `begin`-`end` block of a file synthesis reads as Verilog (`.v` without
  `SFType="SVerilog"`) stops synthesis (Synth 8-1873, `mc6809is.v`), while `xvlog`
  in sv mode accepts it. A targeted rule instead of Verilog mode for `.v` files (see
  above: that failed DK, DK Jr, Robotron). Checked: no finding in the 9 local fork
  projects (all synthesized), the `mc6809is.v` case found with the file type
  Verilog. `verilog_lint.py unnamed-decl <directory>` surveys a source tree (.v as
  Verilog). Refactoring: one shared check instead of a per-port review. Scope (user,
  2026-12-13): forks built from now on, through `make elab`; the forks without a local
  tree are not surveyed retroactively.
- `elab` also runs `verilog_lint.py no-default-param` (2026-12-14, user request after
  Mario Bros build 1): a module header parameter without a default value
  (`#(parameter AW, parameter DW)`) in a file synthesis reads as Verilog stops
  synthesis (Synth 8-2510, `mario_roms.v`), while `xvlog` in sv mode accepts it.
  Checked: no finding in the 26 local fork projects; the `mario_roms.v` case found
  with the file type Verilog (directory mode). Not covered: a Verilog module
  instantiated with `entity work.` from VHDL with untyped literals on its ports
  (Synth 8-2396/8-2784, Mario Bros build 2), which `xelab` accepts.
- `elab` also runs `vhdl_lint.py dup-assoc` (2026-12-15, user request after
  Bosconian build 1): a formal associated twice in one VHDL port or generic map, or
  whole and by part, stops synthesis (Synth 8-258, `bosconian.vhd` `C07_SYNCGEN`
  `clken_posegde_o => open` and `=> signal`), while `xvhdl`/`xelab` accept it. Only
  named associations at the top level of the map count (aggregates such as `(others
  => '0')` are skipped). Checked: the Bosconian case found in the upstream file, no
  finding in the 32 local fork projects. `vhdl_lint.py dup-assoc <directory>`
  surveys a source tree. Not covered: Verilog instances (`.port()` twice).
  Refactoring: one shared check instead of a per-port review; a new `vhdl_lint.py`
  beside `verilog_lint.py` for VHDL rules.
- `elab` also runs `vhdl_lint.py t80-ioq` (2026-12-16, user request after
  TraverseUSA build 1): the T80 line `ioq := (ioq and x"7") xor ...` (9 bits against
  4) stops synthesis (Synth 8-509); `xvhdl`/`xelab` accept it, xsim reports it only
  when the line runs. Patch `t80_vector_widths` (mask `"000000111"`) in 11 forks,
  each found by a failed first build. Checked: the pristine TraverseUSA `T80.vhd`
  found (line 606), no finding in the 34 local fork projects. Narrow by design: the
  one known T80 line, not a general operand width check (that needs signal widths,
  i.e. an elaborator). Refactoring: a second check in `vhdl_lint.py`, the checks
  dispatched by name.
- `elab` also runs `vhdl_lint.py entity-kw` (2026-12-30, user request after Popeye
  build 1): an instance `u0 : work.T80 port map` without the `entity` keyword stops
  synthesis (Synth 8-998), `xvhdl`/`xelab` accept it. Checked: findings in the upstream
  Popeye, Mystic Marathon and Inferno files.
- `check` and `gowin` copy regular files only: a directory in the file list (e.g. a
  nested repository committed as a gitlink) is skipped (2026-11-03).
- `metrics` reads the Vivado run logs and reports in `FORK` (no build, no write to the
  fork) and appends one row per build to `$META/metrics.csv` (tracked). A build already
  recorded (same bitstream time) is not added again. `NOTE="<text>"` adds a remark.
  `commit` is the fork state when `metrics` runs, so run it right after
  `make bitstream`, before further edits.
  Columns:

| Column      | Source                                                                 |
|-------------|------------------------------------------------------------------------|
| `date`      | bitstream file time (local, ISO 8601)                                  |
| `commit`    | `FORK` HEAD, short hash, `+` when the tree has uncommitted changes     |
| `vivado`    | version from `synth_1/runme.log`                                       |
| `synth_s`   | `synth_design` elapsed seconds                                         |
| `elab_s`    | synthesis phase "RTL Elaboration" (cumulative elapsed at its end)      |
| `xbound_s`  | synthesis phase "Cross Boundary and Area Optimization" (its own time)  |
| `impl_s`    | `opt_design` + `place_design` + `route_design` elapsed seconds         |
| `bit_s`     | `write_bitstream` elapsed seconds                                      |
| `lut`, `ff` | Slice LUTs, Slice Registers (placed utilization)                       |
| `lutram`    | LUT as Memory                                                          |
| `bram`      | Block RAM tiles                                                        |
| `dsp`       | DSPs                                                                   |
| `wns`,`whs` | routed timing summary (ns)                                             |
| `synth_cpu_s` | `synth_design` cpu seconds                                           |
| `xbound_cpu_s` | cpu seconds of the cross-boundary phase                            |
| `note`      | `NOTE` argument                                                        |

- Build times vary: the same DKJr design took 530 s and 1077 s elapsed (702 s and 1076 s
  cpu) in the cross-boundary phase (2026-10-31). Elapsed time also follows host load.
  Judge a trend over several builds, or repeat a run with `synth.tcl`, before blaming
  a change.
- `tools/dev/xdc_check.tcl` (2026-11-16, DK Jr clock constraints): opens a routed
  checkpoint, reads extra constraints (e.g. new generated clocks) and writes
  `check_timing` and the timing summary. Checks constraints before a build.
  `check_timing -verbose` (2026-11-17, Druaga): lists the pins and clocks behind
  each count.
- `tools/dev/timing_paths.tcl` (2026-11-17, Druaga): setup and hold paths between two
  clocks of a routed checkpoint, one per endpoint, e.g. to find paths launched and
  captured at the same edge.
- `tools/dev/file_types.tcl` (2026-11-20, Moon Patrol): the Vivado file type of
  source files in a scratch project, optionally set to VHDL 2008, the project kept to
  read its `.xpr` entries. Shown: `.VHD` (upper case) is VHDL, VHDL 2008 is
  `<FileInfo SFType="VHDL2008">`. `xpr_elab.py` takes extensions in any case since.
  Option `-define` (2026-11-21, Time Pilot): Verilog defines of `sources_1`
  (`verilog_define`), recorded as `<Define Name=".." Val=".."/>` in the fileset
  `<Config>`. `xpr_elab.py` passes them to `xvlog` (`-d`).
- `tools/dev/synth.tcl`: synthesis only (`synth_1`) of a project copy in `/tmp`, for
  build-time comparisons of variants (e.g. a parameter changed in the copy). Run copies
  one after another so they do not compete for CPU. Options (2026-11-16, Zaxxon
  synthesis time): `flatten=<mode>`, `top=<entity>`, `generic=<NAME=value>`, `ooc`,
  passed to `synth_design` in the Vivado process.
- Purpose: show resource and build-time changes per commit, so a disproportionate
  increase (e.g. in `xbound_s`, 2026-10-31: 763 s of 811 s) is visible and can be
  traced to a change.

- `check` never deletes in the fork: it copies the fork's tracked and untracked
  non-ignored files to `/tmp/<PRJ>_check/`, regenerates `<SRC_DIR>` (pristine, extract,
  normalize, patch, project) and the repository-level files the patches create or
  modify, and compares file sets and contents.
- Upstream clone to buildable port (`origin` = upstream):
  `git clone <upstream URL> <dir>`, `git -C <dir> checkout -b <port branch>`,
  `make port FORK=<dir>` (from `forks/`), `make -C <dir> roms load`.
- Clone of a GitHub fork (`origin` = the fork): add the original repository first,
  `git -C <dir> remote add upstream <upstream URL>`, or pass `META=<user>/<repo>`.
- `corepatch`: base = file from the pinned archive, normalized, plus every other patch
  in glob order (patches touching the same file must not overlap); an existing `#`
  header is kept; a new patch gets a placeholder header to complete. Several files
  when one concern spans them. Nothing in the fork is written.
- `project` and `diffs` write into `FORK` only; run them on the fork only when
  regenerating on purpose (commit or stash first).
- Patch format and headers: as in `.agent/rules/40-sources-and-patches.md`.
- Binary upstream files (e.g. a sample ROM image): git-format patch with
  `GIT binary patch` sections, made with `git diff --no-index --binary` (force binary
  for files without NUL bytes, e.g. `core.attributesFile` with `*.bin binary`),
  `#` header before the first `diff --git`. `apply_patches.sh` applies such patches
  with `git apply` (GNU `patch` cannot), so `patch`, `project` and `check` handle them.
  `corepatch` does not write them. First use: DK `dkong_wave_samples.patch`
  (2026-11-03). Refactor note: tooling extended instead of a per-machine workaround.

### 5.1 Developer workflow

| Step | Where            | Action                                               |
|------|------------------|------------------------------------------------------|
| 1    | GitHub, shell    | clone upstream (or fork + `upstream` remote), branch |
| 2    | `<user>/<repo>/` | write `machine.conf`, `PORTING_SPEC.md`              |
| 3    | `forks/`         | `make fetch FORK=...`                                |
| 4    | `forks/`         | first `make project FORK=...` (no `.xpr` yet)        |
| 5    | fork             | edit wrapper, XDC, `.xpr`; core changes as patches   |
| 6    | fork             | PROM script, `build.tcl`, `Makefile`; build, test    |
| 7    | `forks/`         | `make diffs FORK=...`                                |
| 8    | `forks/`         | `make check FORK=...`                                |
| 9    | both repos       | user commits fork and `retro_comp_basys3`            |

- Step 2: `machine.conf` holds the pinned archive (`ZIP_URL`, `ZIP_SHA256`,
  `ZIP_ROOT`), `BOARD_TOP`, `PART`, `CLK_MHZ` and the project keys. `BOARD_TOP` empty: the
  source has no board top to derive the wrapper from (e.g. a MiSTer core), the wrapper is
  a new file recorded as `basys3/<TOP>_new.patch` against `/dev/null`. Optional keys:
  - `CLK2_MHZ`, `MMCM_D`, `MMCM_M`, `MMCM_O0`, `MMCM_O1`: a second MMCM output with
    fixed settings, for a video clock locked to the system clock. `clk_wiz.tcl` checks
    the settings against all requested frequencies.
  - `CLK3_MHZ`, `MMCM_O2`, `CLK4_MHZ`, `MMCM_O3`: third and fourth MMCM outputs from the
    same VCO (with `CLK2_MHZ`), for a core that needs several related clocks. Only the
    first output (`CLK_MHZ`, CLKOUT0) takes a fractional divide.
  - `CLK_SAFE=1`: `clk_wiz_0` with the safe clock startup (BUFGCE per output,
    enabled after LOCKED), no clock edges before the MMCM locks (section 7).
  - `DERIVED="<upstream path>:<name> ..."`: a modified copy of an upstream file,
    generated as `sources_1/new/<name>` by `make project`, like the wrapper. Its patch
    `basys3/<upstream stem>_to_<name stem>.patch` is written by `make diffs`.
  - `NEW_SRCS="<name> ..."`: HDL files written for the Basys 3 build (e.g. sample
    readers, ROM modules), as `sources_1/new/<name>`. Each is recorded as the creation
    patch `basys3/<name stem>_new.patch`, applied by `make project` and written by
    `make diffs`, like a wrapper without a board top. Refactoring (2026-11-13): such
    files were creation patches in `patches/` beside the project, now all port HDL is
    in `sources_1/new/`.
  - `B3_SHELL=1`: the port top uses the shared shell (`shell/SPEC.md`). `make project`
    copies `shell/*.vhd` to `sources_1/imports/basys3_shell/`, without a patch.
    `make check` compares the copies with the master, `make diffs` stops when a copy
    differs (the master is edited, then copied). It also imports the shared
    third-party HDL of `third_party/<party>/` (digilent excluded) to
    `sources_1/imports/<party>/`, patched with `third_party/<party>/<stem>.patch` when
    present. `make diffs` stops when an import differs from master and patch. A file of
    the same party and name in `<user>/<repo>/third_party/` takes precedence.
    Refactoring (2026-11-19, `shell/SPEC.md` step 4): the shell ports carried ten
    per-fork copies.
  - `B3_COMMON="<name> ..."`: shared HDL written for the Basys 3 builds, master in
    `common/<name>`. `make project` copies it to
    `sources_1/imports/basys3_common/<name>`, without a patch. `make diffs` stops when
    a copy differs from the master, `make check` compares it (as the shell copies).
    Refactoring (user, 2026-12-03): `rom_mem.v` was a `NEW_SRCS` copy with its own
    creation patch in 16 ports (15 identical, Scramble an earlier version, same
    behaviour with the default `XPM = 0`). `rom_lut.v` (ROM in LUTs, for ports over the
    block RAM limit) added 2026-12-30: used by Mystic Marathon and Inferno, moved from
    the `NEW_SRCS` of Mystic Marathon. Candidates not moved: `ram_mem.v` (3
    ports, 2 variants), `hiscore_flash.vhd` (2 ports). Migration (2026-12-03): 16
    forks moved, `rom_mem_new.patch` removed, `.xpr` patches regenerated. `make elab`
    and `make check` passed for all 16.
- Step 4 creates the empty project, the board top copy as wrapper, the master XDC and
  the clk_wiz sources in the fork.
- Step 5: the `.xpr` imports the upstream sources in place; each core change is written
  with `make corepatch FILE=... TOPIC=<topic>` (section 6 normalization), one concern per
  patch. Files the fork adds (scripts, `Makefile`, `.gitignore`, `LICENSE`, READMEs)
  are recorded as creation patches.
- Step 7 writes the wrapper, XDC and `.xpr` patches into `$META/basys3/`.
- Iteration: edit in the fork, `make diffs`, `make check`.
- `make audit FORK=...` (`audit.sh`, `audit_defaults.py`): lists the VHDL inputs with
  a default that Verilog/SystemVerilog instances of the project leave unconnected
  (omitted or `.port()`). Vivado synthesis ties them to 0, xsim and Quartus use the
  default. Lines marked CHECK (default not 0, positional or `.*` instance) are
  reviewed for each new port and after core changes: tie the input in the instance
  (core patch) or record why it is unused in the port spec. Not covered: VHDL
  component declarations of Verilog modules. `audit_defaults.py <directory>` audits
  a source tree without a project (survey of an unported core).
  Refactor (user, 2026-11-30): Time Pilot black screen (T80s `WAIT_n`, `BUSRQ_n`,
  `NMI_n`, `INT_n` held low on Vivado), found by netlist simulation. One shared check
  replaces a manual review per port.
- `verilog_lint.py fwdref <.xpr | directory>` (2026-12-13, user request after Time
  Pilot '84 build 2): identifiers in a port connection or on the left of `assign`
  declared later in the module, the Synth 8-992 cases. Matches the 8-992 warnings of
  the local fork builds by name. Not part of `make audit`: no evidence that 8-992
  changes the netlist (Time Pilot cell counts unchanged with `vivado_declare_first`;
  Crystal Castles, Donkey Kong, DK Jr pass on hardware with 8-992 on multi-bit
  buses). Use: to the user.
- A Vivado GUI session rewrites the `.xpr` (absolute `Path`, `sim_1` options). `make
  diffs` refuses a `.xpr` whose `Path` is not the placeholder; restore the `.xpr` first
  (git checkout, or `normalize_xpr.sh` and removal of the GUI additions).
- `make project` deletes and regenerates `<PRJ>.xpr` and `<PRJ>.srcs/` in the fork. Run
  `make diffs` first whenever the project was edited by hand. `project.sh` refuses to
  overwrite an existing `.xpr` while any of the wrapper, XDC or `.xpr` patches is
  missing; `FORCE=1` overrides.

### 5.2 Upstream revisions

The metadata is pinned to one upstream commit (`ZIP_URL`, `ZIP_SHA256` in
`machine.conf`). A new upstream commit is adopted by the developer, not automatically.

Procedure:

1. Compare upstream HEAD with the pinned commit (`git fetch` in the fork,
   `git log <pinned>..origin/<default branch>`, or `upstream/...`). Stop if the
   changes are not wanted.
2. User rebases the port branch onto the new upstream commit and resolves conflicts.
3. Re-pin `ZIP_URL`, `ZIP_SHA256` and `ZIP_ROOT` (the archive root name contains the
   commit hash) in `machine.conf`, then `make fetch`.
4. Regenerate the patches that no longer match: `make corepatch` per topic for core
   changes, creation patches from the fork files, `make diffs` for the project.
5. `make check`, Tang Nano 20K build (`make gowin`), Vivado build, hardware test.
6. Record the new pinned commit and the results in `PORTING_SPEC.md`.

Concerns:

- Upstream edits to a patched file (core `.v` files, `README.md`) make the patch fail
  in `make check` until it is regenerated against the new base.
- New or renamed upstream sources need `.xpr` and `Makefile` updates.
- Upstream changes to the source board top do not reach the wrapper automatically.
  Compare the board top diff and port relevant changes to the wrapper by hand.
- Every new commit changes the archive hash, so `ZIP_SHA256` is always re-pinned.

## 6. Normalization (forks)

Pared down to line endings (user, 2026-10-28, tabs kept since 2026-11-01), so a
patched upstream file differs from the shipped file only by line endings and the
functional change. Upstream files keep their tab/space convention:

- text: CRLF/CR to LF; a missing final newline is not added;
- not done: tab expansion, trailing-whitespace stripping, VHDL re-indent
  (`vhdl_formatter.py`);
- check: content with all whitespace removed is unchanged;
- scope: files modified by `$META/patches/*.patch`; normalize first, then generate the
  patch against the normalized file.

DarFPGA-zip repositories keep their normalization rule and existing patches.

## 7. Backlog

- Quartus check against upstream (rule in section 1, core files; user, 2026-12-09:
  "keep a backlog of machines that should have that and then queue them up to run in a
  batch during downtime"). Per fork: `make quartus REF=<upstream commit>` and `make
  quartus` on the working tree, fitter summary and warning set compared (method: DK Jr
  `PORTING_SPEC.md` 3p, about 35-40 min per compile here). Record the result in the
  fork's spec and remove the entry here.
  - Done: DK Jr (2026-12-09, fit identical, 10 warnings explained).
  - Queued (core rework for the rule, 2026-12-09, all hardware passed): Pengo
    (`pengo_hblank`, upstream `c38566d`), Missile Command (`vivado_sc_latch`,
    `vivado_res_tristate`, `missile_clock_enables`, upstream `5c0e6d4`), Centipede
    (`vivado_res_tristate`, `vivado_derived_clocks`, `trackball_distance`, upstream
    `709666e`). First batch run (2026-12-09): compiles finished (user), reports lost:
    the machine rebooted and `/tmp` is cleared at boot. Not compared.
  - Batch on any workstation: Quartus Prime Lite 17.0 at `/tools/intelFPGA_lite/17.0`
    (Cyclone V device support, `5CSEBA6U23I7`). Fork trees: the `Port-to-Basys-3`
    branches are local-only; a fresh `git clone` of the upstream, a branch from the
    pinned upstream commit (`git checkout -b Port-to-Basys-3 <commit>`) and `make
    port` (section 5) give the same tree (`make check` passes on it). Per fork, one at a
    time under `nice -n 19`: `make quartus FORK=<f> REF=<upstream commit>`, then `make
    quartus FORK=<f>` (working tree). Both use `/tmp/<PRJ>_quartus`: copy `*.rpt`,
    `*.summary` and `quartus_sh.log` out after each run, to a directory outside `/tmp`
    and outside the repositories (e.g. `~/Documents/retro_comp_fpga/quartus_batch/
    <Port>_<ref|tree>/`). `systemd-inhibit --what=sleep:idle:shutdown` keeps the
    machine up (a compile ran 15.8 h across a sleep, 2026-12-08). Six compiles,
    about 4 h.
  - Queued (Vivado-only fixes and `ROM_INIT`, no rework expected): the other MiSTer
    forks, when convenient.

- Unconnected VHDL inputs with defaults (`make audit`, user, 2026-11-30):
  - Ported forks reviewed: no change needed. Time Pilot `dpram_dc` `byteena_a/b`:
    not used by `dpram_dc_vivado.vhd`. Donkey Kong, DK Jr `dpram` `enable_b`: port B
    is the MiSTer download port or unused, ROMs built in (`ROM_INIT`). T80 `out0`,
    T80pa `r800_mode`, `dirset`, `dir`: default 0.
  - Time Pilot '84, when ported: `TimePilot84_SND.sv` T80s A9 `WAIT_n`, `NMI_n`,
    `BUSRQ_n` unconnected (default 1). Tie as Time Pilot (`vivado_t80s_inputs`).
    `dpram_dc` `byteena_a/b`: use the Time Pilot Vivado copy.
  - Battle Zone, when ported: `top.sv` `dpram` `progRom` and `vecRam2` `enable_a`
    unconnected (default 1). Tie to 1.
- Thread limit in the per-port `build.tcl` (13 copies), user 2026-11-13: to do later.
  Proposal: `build.tcl` writes a Tcl file with `set_param general.maxThreads` into its
  `/tmp` work directory and sets it as `TCL.PRE` of synthesis and each implementation
  step (the `launch_runs` processes ignore a parameter set in `build.tcl`). Default 2,
  `BUILD_THREADS` to override. No memory cap.
- Stale top-level generics in the `.xpr` (user, 2026-12-02, done): `build.tcl` sets
  the generic property only when generics are given. A build interrupted before the
  `.xpr` restore, or a GUI session, leaves e.g. `FRAME=true` in the tracked `.xpr`,
  and later builds without `FRAME=1` keep the outline. Fix: always
  `set_property generic $generics` (empty clears). Done in Xevious, then in the 23
  other copies: Bagman, Berzerk, BurgerTime, Centipede, CongoBongo, CrystalCastles,
  Defender, DigDug, DonkeyKong, DonkeyKongJunior, Druaga, Galaga, Kangaroo,
  MissileCommand, MoonPatrol, NaughtyBoy, Pacman, Pengo, Pooyan, Robotron, Scramble,
  TimePilot, Zaxxon (2026-12-02: patches regenerated, round trip and Bagman `make
  check` passed). Related: the thread limit item above (same file).
- Safe clock startup (user, 2026-12-02, Xevious hardware test passed, TODO others):
  `machine.conf` `CLK_SAFE=1` makes `clk_wiz.tcl` set `USE_SAFE_CLOCK_STARTUP`
  (BUFGCE per output, enabled 8 clocks after LOCKED). Without it the logic is
  clocked by the MMCM output before lock, and registers without reset can start in
  a random state (Xevious double POST,
  `MiSTer-devel/Arcade-Xevious_MiSTer/PORTING_SPEC.md` section 3d). Galaga trial
  (2026-12-02, hardware pass, macOS box without btnC pass 2026-12-04, user):
  `CLK_SAFE=1` plus a 1 ms core reset hold in the wrapper, needed because the shell
  reset ends before the first clock edge.
  - Two issues, kept apart (user, 2026-12-04): (1) btnC needed after every JTAG load,
    all machines, white screen or frozen picture (`shell/SPEC.md` section 12): gone
    with the VirtualBox USB 3.0 (xHCI) controller, also for Naughty Boy and Centipede
    without `CLK_SAFE`. (2) Xevious double POST, Xevious only, intermittent: fixed with
    `CLK_SAFE=1` plus the 1 ms core reset hold. Not recorded: the VM USB controller at
    the time of the Xevious failure and fix (2026-12-02); if it was USB 1.1 (OHCI), (1)
    may also have caused (2).
  - Default for all forks on hold (user, 2026-12-04) until a test decides it: Xevious
    without `CLK_SAFE` and without the reset hold (scratch build, `clk_wiz_0` without
    `safe`, core reset = shell reset), with xHCI, 10+ loads. Double POST again:
    `CLK_SAFE` needed for Xevious; add it to forks with similar cores (state without
    reset: Namco custom chips, MB88), not as a default. No double POST: the cause was
    the environment; `CLK_SAFE` stays in Xevious and Galaga as low-cost insurance (2
    BUFGCE, 1 ms reset counter) or is removed (user), and the default item is dropped.
  - Result (user, 2026-12-04, xHCI, test build: 3 BUFG, no BUFGCE, core reset = shell
    reset, timing met): POST, reset on its own, then running: the double POST is back.
    Not the environment: Xevious needs the fix. The test removed both measures, so
    which one is needed (BUFGCE startup, reset hold, or both) is open. `CLK_SAFE` with
    the reset hold stays in Xevious (and Galaga); for other forks per core (state
    without reset), not as a default.
  - Split test (user, 2026-12-04, xHCI, scratch builds, one change each from the
    Xevious build, timing met): A, `CLK_SAFE` without the reset hold: 10 loads, no
    double POST. B, plain BUFG (no `CLK_SAFE`) with the 1 ms reset hold: 10 loads, no
    double POST. Either measure alone prevents it; only the build without both failed
    (first load). The cheaper one for other forks is the reset hold in the top (a
    15-bit counter, no `clk_wiz_0` change). Xevious and Galaga keep both (user
    decision open). One JTAG load of B failed (`unable to open ftdi device`, board
    re-enumerated, retry passed): first USB event since xHCI.
  - Done (user decision, 2026-12-04): one measure for all 24 shell forks, the reset
    hold, moved from the Xevious and Galaga wrappers into the shell. `CLK_SAFE`
    removed from Xevious and Galaga (`CLK_SAFE` alone releases the reset before the
    first clock edge). The option stays in the tools. Shell `SPEC.md` section 20.
- High score saving in the configuration flash, timer auto-save (user, 2026-11-16,
  Pac-Man works on hardware, user 2026-11-20. On hold, user 2026-11-23: Donkey Kong
  save not reliable, DK Jr reverted):
  `docs/hiscore-flash.md`.
  Not for the Zaxxon flash sample build.
- Crystal Castles NVRAM (user, 2026-12-01): dropped (user, 2026-12-03). The NVRAM is
  lost on btnC (`PORTING_SPEC.md` section 3c).
- Galaga sync polarity (Galaga `PORTING_SPEC.md` 3c): `vsync` inverted at the shell.
  31 kHz works (monitors detect the polarity), 15 kHz composite sync most likely
  broken. Not changed until a 15 kHz display is available (user, 2026-12-03).
- Playball flip (user, 2026-12-03, backlog): the core flip of the display fetch made
  objects drop out (the beam scans video RAM backwards and catches them between
  erase and redraw). Flip removed for Playball, top on the right. Open: a frame
  buffer (candidate B, about 5 BRAM36 for a half frame, 9 or more for a whole frame,
  40 of 50 tiles in use) to restore the top on the left. Sinistar keeps the flip,
  not checked with a trace. Robotron `PORTING_SPEC.md` section 3f.
- Audio level normalization (user, 2026-12-03, backlog): inventory the audio path of
  every machine (core output width and level, wrapper gain, shell `AUDIO_BITS`), audit
  the relative loudness on hardware, and check whether a common gain stage can match
  them (e.g. a per-machine gain generic, as Scramble's `AUDIO_SHIFT`, in the shell).
  Scramble: `AUDIO_SHIFT` default 1 (x2), Scramble `PORTING_SPEC.md` section 3a.
  Inventory draft (2026-12-03): `docs/audio-levels.md`.
- Player inputs, MAME key consistency (user, 2026-12-17, backlog: "revisit player
  inputs for mame consistency"). MAME default keys: button 1 Left Ctrl, button 2
  Left Alt, button 3 Space, button 4 Left Shift. Shell now: Left Ctrl `joy(4)`, X
  `joy(8)` (button 2), Space only on `kbd_btn(2)`; no Alt decode (PS/2 0x11; the
  decoder ignores E0, so Right Alt would match too). Ports differ: Kyugo bomb on X
  and Space. Options found (2026-12-17): (1) Alt decoded in `kbd_joystick.vhd` and
  ORed into `joy(8)` beside X for all 50 shell ports, after a check of each
  wrapper's use of `joy(8)` and `kbd_btn`; (2) a separate shell output used by new
  ports only. Either changes the shell master: shell copies refreshed and `make
  check` in all shell forks, `shell/SPEC.md` entry.
- Save state by configuration readback, experiment (user, 2026-11-19, after the high
  scores): one small core first (e.g. Pac-Man), no core changes. Save: stop the core
  clocks (`BUFGCE` in the wrapper), capture the flip-flops (`CAPTUREE2`), read back
  flip-flops and block/distributed RAM over JTAG, map the bits with
  `write_bitstream -logic_location_file`. Restore: write the values into the
  bitstream as power-up values (flip-flop and block RAM init bits, frame CRC), load
  it. Tethered only (JTAG, PC). Open: tool for the bitstream edit (none ready-made,
  Vivado reads back only), consistent stop of logic clocks and counters. Alternative
  not chosen: MiSTer console-style save-state bus (every module patched per core).
- CX78+ two-button input (user, 2026-11-16, done): `docs/cx78-two-button.md`.
  First port: `MiSTer-devel/Arcade-Scramble_MiSTer`, built and tested by the user.
  Joystick mode on sw12: CX40 (default) or CX78+ two buttons.
- Arkanoid port and CX30 paddle input (user, 2026-11-16): survey and plan in
  `MiSTer-devel/Arcade-Arkanoid_MISTer/PORTING_SPEC.md` and `docs/cx30-paddle.md`.
- Paths with spaces in creation patches (2026-11-16, MiSTer alternative MRAs such as
  `releases/_alternatives/_Congo Bongo/Tip Top (3 board stack).mra`):
  `creation_patch.py` ends such a `+++` name with a tab, as git does (GNU patch reads
  a name up to a tab, otherwise up to the first space). `check.sh` reads the
  `---`/`+++` names up to a tab or the end of the line (was the second field).
- Done (2026-11-13): project at the repository root (`B3_DIR`, section 2) for all five
  MiSTer-devel ports (Zaxxon `PORTING_SPEC.md` section 3i, the others as listed in
  their specs), hand-written HDL in `sources_1/new/` (`NEW_SRCS`: Zaxxon, DK Jr).
- Tooling for `B3_DIR` (2026-11-13): `paths.sh` derives the project path from it,
  `elab.sh` uses the `.xpr` path of `paths.sh`, `check.sh` regenerates and compares
  the `B3_DIR` tree too when it lies outside `<SRC_DIR>`. Refactoring: one setting
  instead of per-tool path joins.
