# Popeye Basys 3 port: porting specification

Status: both sets built (2026-12-29), work on hardware (user, 2026-12-30). Scanlines
added and work on hardware (user, 2026-12-30, section 3a).
Selected by the user (2026-12-29: "keep going on all those, skip/defer the port if any
roadblocks"). Decisions below are the agent's, not reviewed by the user.

## 1. Upstream

- `MiSTer-devel/Arcade-Popeye_MiSTer`, HEAD `6ec68829310c9b2d15fde38ba8184cfeb1a74cdb`
  (2024-06-02). Fork tree `MiSTer-devel/Arcade-Popeye_MiSTer`, branch `Port-to-Basys-3`.
- Core: Dar (darfpga), VHDL. T80 (Daniel Wallner), YM2149 (MikeJ). Mixed line endings.
- License: no `LICENSE` file, terms in the headers (educational use only).
- Sets: `popeye` (Rev D, default), `skyskipr` (Sky Skipper). Both romsets complete
  against the MRA CRCs (2026-12-29).

## 2. Survey (agent, 2026-12-29)

- One clock, 40 MHz, clock enables. Block RAMs on the inverted clock (half-period paths).
- Z80 at 4 MHz, AY-3-8910 at 2 MHz (exact at 40 MHz). Video crystal 20.16 MHz (20.0 here
  and in MiSTer).
- ROM 70 KB, RAM about 17 KB. About 24 of 50 block RAM.
- Video: 640 x 526 progressive at 20 MHz (31.25 kHz, 59.4 Hz) or 640 x 263 at 10 MHz
  interlaced (15.625 kHz), `tv15Khz_mode`. Active 512 x 448, 8 bits RGB 3/3/2.

## 3. Plan

- A. Clock: MMCM VCO 800 MHz, 40 MHz exact, one output. CPU and sound exact, frame rate as
  MiSTer (59.4 Hz).
- B. 31 kHz (sw13 down): the core's progressive picture, blanked and registered in the
  wrapper. The shell has no path for a 31 kHz source (its scan doubler expects 15 kHz).
  15 kHz (sw13 up): core in interlaced mode, shell path. No shared file changes. Without
  function at 31 kHz: window outline (F5). Scanlines: section 3a.
  Alternative, not chosen: 15 kHz mode through the scan doubler (each field shown on its
  own, 224 lines, flicker).
- C. `DERIVED` copies: `dpram_vivado.vhd` (ROM contents through `rom_mem.v`, Tropical Angel
  form), `popeye_vivado.vhd` (ROM file names). Core patches
  `t80_entity_keyword`, `t80_vector_widths` (2026-12-29, identical to Scramble): xsim
  accepts the upstream form, Vivado synthesis stops with Synth 8-998 and 8-509. Other
  upstream core files unchanged.
- D. Set selection by the generated package `popeye_roms_pkg.vhd` (`make roms SET=`):
  Sky Skipper flag and DIP defaults.
- E. Two buttons (Sky Skipper): CX78+ option on sw12 (TP84 template).
- F. Checks: `roms`, `elab`, `audit`, `diffs`, `check`. Build by the agent, hardware test
  by the user.

## 3a. Scanlines at 31 kHz (user, 2026-12-30)

- Request (user): scanlines in the wrapper. The scan doubler of the shell, which adds them
  in the other ports, is not in the 31 kHz path.
- `popeye_basys3.vhd`: every second output line at 50 % brightness, the level of the
  shell. sw14 down (default): on, sw14 up: off, as the shell (`shell/SPEC.md` section 16).
- The 448 lines are all different, so the dimmed lines carry picture detail (user
  informed, 2026-12-30). 15 kHz output unchanged.

## 4. Status

| Date       | Step                 | Result                                    |
|------------|----------------------|-------------------------------------------|
| 2026-12-29 | `elab`, `audit`      | passed, no finding                        |
| 2026-12-29 | `diffs`, `check`     | passed                                    |
| 2026-12-29 | build `skyskipr`     | WNS 3.702, WHS 0.069, 23.5 BRAM, 2557 LUT |
| 2026-12-29 | build `popeye`       | WNS 3.453, WHS 0.082, 24.5 BRAM, 2555 LUT |
| 2026-12-30 | hardware test (user) | `popeye`, `skyskipr` work, no scanlines   |
| 2026-12-30 | `elab`, `check`      | passed, scanlines (section 3a)            |
| 2026-12-30 | build 2 `skyskipr`   | WNS 4.021, WHS 0.121, 23.5 BRAM, 2564 LUT |
| 2026-12-30 | build 2 `popeye`     | WNS 3.558, WHS 0.031, 24.5 BRAM, 2559 LUT |
| 2026-12-30 | hardware, scanlines  | work, `popeye` and `skyskipr` (user)      |
