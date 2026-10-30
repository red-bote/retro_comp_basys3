---
description: Create projects, generate roms, build and load bitstreams; read results
---

# Vivado batch build

Builds (synthesis, implementation, bitstream) run only on the user's explicit request.

## Targets (machine repository)

| Target | Effect | Needs request |
|---|---|---|
| `make roms` | compile the PROM tool, unzip `ROMSET` from `ROMDIR`, generate PROM VHDL | no |
| `make project` | regenerate the Vivado project from originals + `contrib/basys3` patches | no |
| `make diffs` | regenerate `contrib/basys3` patches from the tracked project | no |
| `make check` | pristine + baseline + patch + project, then `git diff --exit-code` | no |
| `make bitstream` | Vivado batch build of the tracked `.xpr` (runs `make roms` if needed) | yes |
| `make load` | openFPGALoader to Basys 3 SRAM (volatile) | user action |
| `make open` | Vivado GUI on the tracked project | user action |

## Hygiene

- Vivado runs from `/tmp/<project>_<step>`; logs never land in the repository.
- The tracked `.xpr` carries a placeholder `Path` and `Id`; scripted opens localize the
  path first and restore the tracked file afterwards. A project saved from a GUI session
  not started by `make open` carries Vivado run state; regenerate with `make project`.

## Results

- Bitstream: `<SRC_DIR>/basys3/<PRJ>.runs/impl_1/<TOP>.bit`.
- Errors: `<PRJ>.runs/impl_1/runme.log`, `<PRJ>.runs/synth_1/runme.log`.
- Timing: `*_timing_summary_routed.rpt`, Design Timing Summary; WNS and WHS must not be
  negative. `check_timing` `no_clock` lists register- or latch-generated clocks.
- Utilization: `*_utilization_placed.rpt` (Block RAM Tile count is the binding resource).

## Read-only smoke test

Open the project in batch (`open_project`, iterate `get_files`, report missing files,
`close_project`) from `/tmp`; no run is launched.
