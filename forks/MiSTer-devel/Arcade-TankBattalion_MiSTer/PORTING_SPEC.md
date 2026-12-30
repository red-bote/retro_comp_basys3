# Tank Battalion Basys 3 port: porting specification

Status: built (2026-12-29), works on hardware (user, 2026-12-30).
Selected by the user (2026-12-29: "keep going on all those, skip/defer the port if any
roadblocks"). Decisions below are the agent's, not reviewed by the user.

## 1. Upstream

- `MiSTer-devel/Arcade-TankBattalion_MiSTer`, HEAD
  `d176dadb3fc9fc7ea683e2058ba17686758cf53c` (2026-10-06). Fork tree
  `MiSTer-devel/Arcade-TankBattalion_MiSTer`, branch `Port-to-Basys-3`.
- Core: Nick Stone (MiSTerRetroWolf), Verilog, TTL-level model of the board, 6502 by Arlet
  Ottens. `Tankb_fpga.v` and `ttl_chips.v` have CRLF line endings.
- License: no `LICENSE` file. `cpu.v`, `ALU.v`: free use with notice. `RAM.v` (`spram`,
  not used): GPL-3.0 or later.
- Romset `tankbatt.zip`: complete against the MRA CRCs (2026-12-29).

## 2. Survey (agent, 2026-12-29)

- 6502 at clock / 24, ROMs 8 KB program, 2 KB characters, 256 x 4 colour PROM, RAM 6 KB.
  About 6 of 50 block RAM.
- Sound: circuit models in logic (`SoundFx.v`, `EngineSound.v`), no samples.
- Clocks: 18 MHz (core), TTL chain on clocks made in logic: 6 MHz pixel clock, H4, H8,
  H16, H sync, V16, the character load, a transparent latch for the outputs.
- Every derived edge falls on an 18 MHz edge.
- Video: 384 x 264 at clock / 3, 1 bit per colour, syncs active high. Vertical (cw).
- `J4_q` is used before its declaration (`Tankb_fpga.v`): implicit 1-bit net in Vivado.

## 3. Plan

- A. Clock: 18.4375 MHz (the board crystal is 18.432 MHz, MiSTer uses 18.0) and 24.583 MHz
  for the scan doubler, MMCM settings of the Galaga port. 16.0 kHz, 60.6 Hz. The sound
  constants of the core are for 18 MHz: sound effects 2.4 % higher.
- B. Clock enables from the start (refactoring over effort, project clock rule):
  `DERIVED` copy `Tankb_fpga_vivado.v`, all registers on the core clock. Upstream core
  files unchanged.
- C. ROMs through `rom_mem.v` in the copy, no download port.
- D. Orientation: not rotated, top on the left as the cw ports. The core has no flip.
- E. Inputs: shell standard, one button. DIP switches sw0-sw6 xor the MiSTer default.
- F. Checks: `roms`, `elab`, `audit`, `diffs`, `check`, xsim equivalence of the copy
  against the upstream core. Build by the agent, hardware test by the user.

## 3a. Equivalence simulation (2026-12-29)

`sim/run.sh`, 260 frames, coin at frame 130: no difference on the CPU bus and in the sound
output, 22 video differences in the first 3 clocks only (undefined values in the
reference). The bench writes the reference `ls251` as combinational logic: the upstream
event list gives a race in simulation.

## 4. Status

| Date       | Step                 | Result                                    |
|------------|----------------------|-------------------------------------------|
| 2026-12-29 | `elab`, `audit`      | passed, no finding                        |
| 2026-12-29 | `diffs`, `check`     | passed                                    |
| 2026-12-29 | build `tankbatt`     | WNS 7.905, WHS 0.046, 5.5 BRAM, 6693 LUT  |
| 2026-12-30 | hardware test (user) | works                                     |
