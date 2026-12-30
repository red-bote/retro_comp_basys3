# AGENTS.md (retro-comp-basys3)

This is a documentation/spec repo for FPGA ports of historical machines to Digilent
Basys 3 (Artix-7 xc7a35tcpg236-1). Each machine is its own git repo that follows a strict
`contrib/` layout and build flow.
It also tracks the meta scripting for forks of git-hosted upstreams (`forks/`: dev tools,
`machine.conf`, specs, patches), which the end user of a fork does not see.

## Core facts
- Pure FPGA, BRAM-only (50×36Kb). No OS/loader; bitstreams loaded via USB-JTAG
  (`openFPGALoader`) or flashed to Quad-SPI.
- Dev: Vivado 2020.2 (Linux), gcc/make/git/unzip, `openFPGALoader`. `VIVADO` default
  `/tools/Xilinx/Vivado/2020.2/bin/vivado`, `ROMDIR` default `~/roms`.
- Firmware policy: **never commit/distribute roms or generated files containing rom data**
  (PROM VHDL, init, bitstreams). Users supply romsets locally.
- Per-machine repos follow `contrib/SPEC.md` layout; top-level docs/workflows live in this
  repo (`README.md`, `docs/`, `.agent/`).

## Common commands (in a machine repo)
- `make roms` - generate PROM VHDL from user romset (`ROMDIR`/`ROMZIP`)
- `make project` / `make patch` / `make diffs` / `make check` - regenerate/provenance
- `make bitstream` - synthesize/implement (**only if user explicitly asks**)
- `make load` - program SRAM via `openFPGALoader`
- `make flash` - program Quad-SPI
- Run Vivado batch from `/tmp` to keep `vivado.log`/`vivado.jou` out of repo.

## Workflow gotchas
- **Agent git policy**: user stages/commits/pushes. Never
  stage/commit/push/amend/rebase/force-push. Inspect git only if asked, read-only.
- **Commit messages** (given to the user): one imperative line, 72 columns max,
  prefixed with the machine name or `forks:`; no `Co-Authored-By` or other trailers
  (`.agent/rules/00-operational.md`).
- **Long runs** (xsim, synthesis checks, `make` over many forks): one at a time under
  `nice -n 19`; state the estimate and ask before runs over about 15 minutes.
- **Filesystem**: read/write only inside the working repositories and approved locations
  (`/tmp`, `ROMDIR`, the Vivado install, the Quartus install
  `/tools/intelFPGA_lite/17.0`); ask otherwise.
- **No shell here-docs for Tcl/VHDL/Verilog/XDC/shell** - Vivado logic in tracked `.tcl`
  (parameterized with `-tclargs`); edit HDL directly and record as patches.
- **Patches are provenance**: upstream fixes in `contrib/patches/`, Basys3 top/XDC/xpr in
  `contrib/basys3/`. Edit tracked result, run `make diffs`, commit both.
- **Clocks**: one MMCM domain from 100MHz; use clock enables, not extra clocks. MMCM VCO
  600-1200MHz; prefer integer ratios; match original clock (MAME `XTAL`/schematics).
- **Inputs**: 2-FF sync (`*_meta/*_s`, `ASYNC_REG`) for async (PS/2, JA joystick,
  buttons); switches static. PS/2 decoder ignores E0 prefix, handles F0 release.
- **Timing**: aim for no negative WNS/WHS. Avoid DSP48 for small counters/muls
  (`(* use_dsp="no" *)` where helpful).
- **Files**: `Makefile`, `.gitignore`, `LICENSE`, `contrib/SPEC.md`, `contrib/tools/`,
  `contrib/third_party/digilent/` must stay byte-identical across machine repos.
- **Forks** (git-hosted upstreams, e.g. pinballwizz): the fork carries only the user
  build (`make roms/bitstream/load`). Dev tools (`forks/tools/dev/`, run as
  `make -C forks <target> FORK=<path>`), specs and patches
  (`forks/<user>/<repo>/`) live in this repo. Normative: `forks/SPEC.md`.

## Repository map

| Path                    | Content                                                 |
|-------------------------|---------------------------------------------------------|
| `forks/SPEC.md`         | normative: fork layout, metadata, dev lifecycle         |
| `forks/contrib_SPEC.md` | template spec for DarFPGA-zip repos (`contrib/` layout) |
| `forks/Makefile`        | dev targets, wrappers over `forks/tools/dev/*.sh`       |
| `forks/tools/dev/`      | fetch, normalize, patch, project, diffs, check, elab    |
| `forks/shell/`          | shared Basys 3 HDL shell, `SPEC.md`                     |
| `forks/common/`         | shared Basys 3 sources (`B3_COMMON` in `machine.conf`)  |
| `forks/third_party/`    | pristine third-party HDL, Digilent master XDC           |
| `forks/<owner>/<repo>/` | per fork: `machine.conf`, `PORTING_SPEC.md`,            |
|                         | `patches/`, `basys3/`, optional `metrics.csv`, `sim/`   |
| `tools/`                | host tools (`openfpgaloader_log.sh`)                    |

Owners: `MiSTer-devel` (MiSTer cores, no board top, wrapper is a new file) and
`pinballwizz` (Tang Nano / EBAZ4205 cores, wrapper derived from the board top).

## Fork mechanics

- `forks/tools/dev/env.sh` is sourced by every dev tool: `FORK` becomes `ROOT`; `META`
  comes from the fork's `upstream` (else `origin`) remote URL, or from
  `META=forks/<owner>/<repo>`; then `$META/machine.conf` is sourced (`SRC_DIR`, `ZIP_*`,
  `BOARD_TOP`, `PRJ`, `TOP`, `ROMSET`, `PROM_SCRIPT`, `CLK_MHZ`, MMCM settings, `DERIVED`,
  `B3_COMMON`, `B3_SHELL`).
- Pipeline: pinned archive (`ZIP_URL`, `ZIP_SHA256`) -> normalize the files the patches
  touch -> `patches/*.patch` -> `project` builds the `.xpr` from an empty project plus
  `basys3/*.patch`. Edit the tracked result in the fork, regenerate with `diffs` or
  `corepatch`.
- `B3_SHELL=1`: the top instantiates the shared `basys3_shell` (synchronizers, PS/2,
  joystick, scan doubler, VGA, audio DAC), copied byte-identical into each fork; the
  per-port top keeps clock, core instance, input and DIP mapping.

## Fork dev commands (run from `forks/`)

```
make port   FORK=<fork tree> [FORCE=1]  # fetch, normalize, patch, project
make fetch|normalize|patch|project FORK=<fork tree>  # single port steps
make diffs  FORK=<fork tree>            # regenerate <META>/basys3/*.patch
make corepatch FORK=<f> FILE=<path> TOPIC=<name>   # write <META>/patches/<TOPIC>.patch
make check  FORK=<fork tree>            # regenerate in /tmp and compare; no writes
make elab   FORK=<fork tree> [GENERICS="N=v ..."]  # xvlog/xvhdl/xelab, no synthesis
make audit  FORK=<fork tree>            # VHDL inputs left unconnected from Verilog
make metrics FORK=<fork tree> [NOTE=..] # append last build figures to metrics.csv
make quartus FORK=<fork tree> [REF=..]  # MiSTer build check (Quartus 17.0)
make gowin  FORK=<fork tree> [GW_SH=..] # pinballwizz original Gowin build, in /tmp
make build-all DEST=<dir> [OWNER=..] [SETS=..] [FORCE=1]
```

- `project` and `diffs` overwrite files in `FORK`: commit or stash there first.
- `project` refuses to replace an existing `.xpr` while `<META>/basys3/*.patch` are
  missing; `FORCE=1` overrides (also accepted by `port`, `build-all`).
- Workspace layout: fork working trees are siblings of this repo at
  `../MiSTer-devel/<repo>` (the `DEST` of `build-all`), with per-fork
  `<repo>.port.log`, `<repo>.build.log`, `<repo>.check.log` beside them.
- In the fork: `make roms`, `make bitstream` (on request only), `make load`.

## Verification

- Patch or tooling change: `make check FORK=...` for the affected forks.
- HDL change: `make elab FORK=...` (compile and elaborate only). `elab` also runs
  `verilog_lint.py` (unnamed-decl, no-default-param) and `vhdl_lint.py` (dup-assoc,
  t80-ioq, entity-kw): constructs Quartus accepts and Vivado synthesis rejects. Standalone:
  `forks/tools/dev/vhdl_lint.py <check> <.xpr | directory>` (same for
  `verilog_lint.py`); exit status 1 on a finding.
- xsim (dev only): `forks/<owner>/<repo>/sim/` scripts, e.g.
  `forks/MiSTer-devel/Arcade-MissileCommand_MiSTer/sim/run.sh`; arguments in the header.
- Routed checkpoint: `forks/tools/dev/xdc_check.tcl`, `timing_paths.tcl`; WNS and WHS
  must not be negative.

## Key references
- `README.md` - platform overview, IO, policies
- `.agent/README.md`, `.agent/rules/` - operational, writing style, doc partitioning, repo
  layout, HDL conventions, copyright, sources/patches
- `.agent/workflows/` - porting, board-top conversion, Vivado batch, romset forensics,
  xpr dependency closure, publish
- `.agent/templates/` - Basys 3 wrapper header, Basys 3 README
- `docs/sf-darfpga-overview.md`, `docs/pinballwizz-overview.md` - upstream sources
- `docs/host-setup.md` - VirtualBox guest, Vivado dependencies, USB-JTAG
- `docs/audio-levels.md`, `docs/pam8403-audio.md` - audio level inventory, PAM8403A
  adapter spec
- `docs/cx78-two-button.md`, `docs/cx30-paddle.md` - CX78+ two-button and CX30 paddle
  input specs
- `docs/hiscore-flash.md` - high score saving in configuration flash (on hold)
- `forks/shell/SPEC.md` - shared Basys 3 HDL shell
- `tools/SPEC.md` - host tools
