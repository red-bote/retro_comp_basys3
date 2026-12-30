# Super Locomotive Basys 3 port: porting specification

Status: built (2026-12-29), works on hardware (user, 2026-12-30).
Selected by the user (2026-12-29: "keep going on all those, skip/defer the port if any
roadblocks"). Decisions below are the agent's, not reviewed by the user.

## 1. Upstream

- `MiSTer-devel/Arcade-SuprLoco_MiSTer`, HEAD
  `294223862c435a019f38dc5488e5580d35223b50` (2025-09-28). Fork tree
  `MiSTer-devel/Arcade-SuprLoco_MiSTer`, branch `Port-to-Basys-3`.
- Core: Raki (`ikacore_SuprLoco`), Verilog, board-level model. jt89 and jt8255 (Jose
  Tejada), T80 (VHDL). LF line endings, `SuprLoco_top.v` is UTF-8.
- License: GPL-2.0 (`LICENSE`).
- Romset `suprloco.zip`: complete against the MRA CRCs (2026-12-29).

## 2. Survey (agent, 2026-12-29)

- One clock, 40 MHz, clock enables throughout. No derived clocks, no PLL dependency.
- Z80 at 4 MHz (315-5015 encryption in logic), Z80 sound CPU, two SN76489.
- ROM 106 KB, RAM about 7 KB. About 29 of 50 block RAM.
- Video: 5 MHz pixel rate, 15.625 kHz, horizontal, 8 bits RGB 3/3/2.
- Board crystal 20 MHz: the 40 MHz clock is exact.
- `SuprLoco_PROM.v` reads a `$readmemh` file when `simhexfile` is set. `SuprLoco_top.v`
  leaves it empty (file names in comments).
- Sound CPU `BUSRQ_n` unconnected: Vivado ties it to 0 (bus request held, CPU stopped).

## 3. Plan

- A. Clock: MMCM VCO 800 MHz, 40 MHz (core) and 20 MHz (scan doubler, 4 x the pixel rate),
  both exact.
- B. `DERIVED` copy `SuprLoco_top_vivado.v`: ROM file names, `BUSRQ_n` tied to 1, download
  port removed. Upstream core files unchanged.
- C. `SuprLoco_emu.v` (MiSTer download and joystick mapping) not used: the wrapper drives
  the core.
- D. Two buttons: CX78+ option on sw12 (TP84 template).
- E. Checks: `roms`, `elab`, `audit`, `diffs`, `check`, short xsim run of the core (frame
  timing, CPU activity). Build by the agent, hardware test by the user.

## 3a. Frame simulation (2026-12-29)

`sim/run.sh`, coin at frame 24: title picture, credit count and game start ("PLAYER 1")
shown, coin sound present, 2560 clocks per line, 264 lines. The bench sets the RAMs to
zero, as the block RAM after configuration: undefined tilemap RAM contents hold the main
CPU in a wait state in simulation.

## 4. Status

| Date       | Step                 | Result                                    |
|------------|----------------------|-------------------------------------------|
| 2026-12-29 | `elab`, `audit`      | passed, no finding                        |
| 2026-12-29 | `diffs`, `check`     | passed                                    |
| 2026-12-29 | frame simulation     | section 3a                                |
| 2026-12-29 | build `suprloco`     | WNS 8.457, WHS 0.057, 31.5 BRAM, 4294 LUT |
| 2026-12-30 | hardware test (user) | works                                     |
