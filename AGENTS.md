# AGENTS.md (retro-comp-basys3)

This is a documentation/spec repo for FPGA ports of historical machines to Digilent Basys 3 (Artix-7 xc7a35tcpg236-1). Each machine is its own git repo that follows a strict `contrib/` layout and build flow.
It also tracks the meta scripting for forks of git-hosted upstreams (`forks/`: dev tools, `machine.conf`, specs, patches), which the end user of a fork does not see.

## Core facts
- Pure FPGA, BRAM-only (50×36Kb). No OS/loader; bitstreams loaded via USB-JTAG (`openFPGALoader`) or flashed to Quad-SPI.
- Dev: Vivado 2020.2 (Linux), gcc/make/git/unzip, `openFPGALoader`. `VIVADO` default `/tools/Xilinx/Vivado/2020.2/bin/vivado`, `ROMDIR` default `~/roms`.
- Firmware policy: **never commit/distribute roms or generated files containing rom data** (PROM VHDL, init, bitstreams). Users supply romsets locally.
- Per-machine repos follow `contrib/SPEC.md` layout; top-level docs/workflows live in this repo (`README.md`, `docs/`, `.agent/`).

## Common commands (in a machine repo)
- `make roms` - generate PROM VHDL from user romset (`ROMDIR`/`ROMZIP`)
- `make project` / `make patch` / `make diffs` / `make check` - regenerate/provenance
- `make bitstream` - synthesize/implement (**only if user explicitly asks**)
- `make load` - program SRAM via `openFPGALoader`
- `make flash` - program Quad-SPI
- Run Vivado batch from `/tmp` to keep `vivado.log`/`vivado.jou` out of repo.

## Workflow gotchas
- **Agent git policy**: user stages/commits/pushes. Never stage/commit/push/amend/rebase/force-push. Inspect git only if asked, read-only.
- **Filesystem**: read/write only inside the working repositories and approved locations (`/tmp`, `ROMDIR`, the Vivado install, the Quartus install `/tools/intelFPGA_lite/17.0`); ask otherwise.
- **No shell here-docs for Tcl/VHDL/Verilog/XDC/shell** - Vivado logic in tracked `.tcl` (parameterized with `-tclargs`); edit HDL directly and record as patches.
- **Patches are provenance**: upstream fixes in `contrib/patches/`, Basys3 top/XDC/xpr in `contrib/basys3/`. Edit tracked result, run `make diffs`, commit both.
- **Clocks**: one MMCM domain from 100MHz; use clock enables, not extra clocks. MMCM VCO 600-1200MHz; prefer integer ratios; match original clock (MAME `XTAL`/schematics).
- **Inputs**: 2-FF sync (`*_meta/*_s`, `ASYNC_REG`) for async (PS/2, JA joystick, buttons); switches static. PS/2 decoder ignores E0 prefix, handles F0 release.
- **Timing**: aim for no negative WNS/WHS. Avoid DSP48 for small counters/muls (`(* use_dsp="no" *)` where helpful).
- **Files**: `Makefile`, `.gitignore`, `LICENSE`, `contrib/SPEC.md`, `contrib/tools/`, `contrib/third_party/digilent/` must stay byte-identical across machine repos.
- **Forks** (git-hosted upstreams, e.g. pinballwizz): the fork carries only the user
  build (`make roms/bitstream/load`). Dev tools (`forks/tools/dev/`, run as
  `make -C forks <target> FORK=<path>`), specs and patches
  (`forks/<user>/<repo>/`) live in this repo. Normative: `forks/SPEC.md`.

## Key references
- `README.md` - platform overview, IO, policies
- `.agent/README.md`, `.agent/rules/` - operational, writing style, doc partitioning, repo layout, HDL conventions, copyright, sources/patches
- `.agent/workflows/` - porting, board-top conversion, Vivado batch, romset forensics, publish
- `docs/sf-darfpga-overview.md`, `docs/pinballwizz-overview.md` - upstream sources
