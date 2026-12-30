# Mystic Marathon Basys 3 port: porting specification

Status: first hardware test (user, 2026-12-30): bottom of the picture lost on an LG
Flatron monitor. Fixed in section 3b, confirmed on the same monitor (user, 2026-12-30).
Controls and sound work on hardware (user, 2026-12-30).
Selected by the user (2026-12-29: "keep going on all those, skip/defer the port if any
roadblocks"). Decisions below are the agent's, not reviewed by the user.

## 1. Upstream

- `MiSTer-devel/Arcade-MysticMarathon_MiSTer`, HEAD
  `7dd6b413ada0da6ede7ae3f59438cb96cb7c87b8`. Fork tree
  `MiSTer-devel/Arcade-MysticMarathon_MiSTer`, branch `Port-to-Basys-3`.
- Core: Dar (darfpga), cpu09 and cpu68 (John Kent). LF line endings.
- License: `LICENSE` in the root directory. `rtl/williams2.vhd`: educational use only, no
  redistribution of synthesized files with roms.
- Romset `mysticm.zip`: complete against the MRA CRCs (2026-12-29).

## 2. Survey (agent, 2026-12-29)

- One 12 MHz clock. No SDRAM: the `sdram` text in `williams2.vhd` is a comment.
- Clocks made in logic: `en_cpu` (6809, falling edge), `cpu_clock` (6800, falling edge),
  `pia_clock` (sound PIA, both edges). The two main PIAs run on inverted `clock_12`.
- Memory: ROM 168 KB, of which 8 KB are a repetition in bank a. Video RAM 48 KB (12 block
  RAMs), work RAM 4 KB, palettes, map, CMOS. All in block RAM: about 56 of 50.
- Video: 384 x 260 at 6 MHz (15.625 kHz, 60.1 Hz), horizontal, 4 bits per colour and 4
  bits intensity.
- One stick, one button. Williams coin door switches: advance, auto up, high score reset.
- Vivado item: `work.dpram` instances without the `entity` keyword.

## 3. Plan

- A. Clock: MMCM 12 MHz and 24 MHz (scan doubler), as Robotron.
- B. `DERIVED` copies, upstream core files unchanged:
  - `cpu09l_128`, `cpu68_2`: `clock_12` with an enable in place of the clocks made in
    logic (one-domain rule). Enable: the `clock_12` edge where the upstream clock falls.
  - `pia6821_ce`: the sound PIA with enables for both edges. The main PIAs use the
    upstream file.
  - `williams2`, sound board: ROM instances from files, no download port.
- C. Block RAM: background ROMs (24 KB), sound ROM (8 KB) and the video address PROM in
  LUTs (`rom_lut.v`), bank a held at 24 KB. Estimate 48 of 50 block RAMs, about
  4000 LUTs for the ROMs.
- D. Coin door as the Robotron port: sw11 and F1 auto up, btnD and F2 advance. High score
  reset on sw10 and F3. CMOS contents are not saved.
- E. Colour table of the MiSTer top in the wrapper.
- F. Checks: `roms`, `elab`, `audit`, `diffs`, `check`, equivalence simulation of the
  clock enable copies against the upstream core. Build by the agent, hardware test by the
  user.

## 3a. Equivalence simulation (2026-12-29)

`sim/run.sh`: the copies against the upstream core with the ROMs loaded through the
download port, outputs compared on every clock.

| Run                       | Differences | Coverage                                  |
|---------------------------|-------------|-------------------------------------------|
| 60 frames                 | 0           | power-on delay, RAM test, video undefined |
| 60 frames, `FAST=1`, coin | 0           | start text "INITIAL TESTS INDICATE ALL    |
|                           |             | SYSTEMS GO" from frame 19                 |

- `FAST=1` skips the delay, the RAM test and the ROM test in both cores (bench only).
- Not covered: game play, sound output (no sound command in the runs, so the sound PIA
  enables are compared without audio activity). Open for the hardware test.

## 3b. Vertical window (2026-12-30)

- Hardware (user, 2026-12-30): bottom of the frame lost on an LG Flatron.
- Upstream: lines 260 to 501 shown (242), vertical sync at 502. VGA output lines from the
  sync edge (core lines x 2):

  | Port           | Total | Sync | Back porch | Active | Front porch | Active  |
  |----------------|-------|------|------------|--------|-------------|---------|
  | VGA 640x480    | 525   | 2    | 33         | 480    | 10          | 35..514 |
  | upstream       | 520   | 16   | 20         | 484    | 0           | 36..519 |
  | Basys 3 copy   | 520   | 16   | 20         | 480    | 4           | 36..515 |
  | ATetris, fixed | 524   | 6    | 30         | 480    | 8           | 36..515 |

- The later MiSTer version of the same core (Inferno) shows lines 262 to 503: the upstream
  window of Mystic Marathon ends 2 lines early.
- Copy `williams2_vivado.vhd`: lines 264 to 503 shown, sync at 506 (4 lines later). Active
  window as the ATetris fix (user, 2026-12-15). The 4 top lines are dropped, 2 bottom
  lines added.
- Refactoring: `rom_lut.v` moved to `forks/common/` (`B3_COMMON`), Inferno uses it too.

## 4. Status

| Date       | Step                 | Result                                     |
|------------|----------------------|--------------------------------------------|
| 2026-12-29 | `elab`, `audit`      | passed, no finding                         |
| 2026-12-29 | `diffs`, `check`     | passed                                     |
| 2026-12-29 | equivalence          | section 3a                                 |
| 2026-12-29 | build `mysticm`      | WNS 28.798, WHS 0.107, 48.5 BRAM, 7371 LUT |
| 2026-12-30 | hardware test (user) | bottom of the picture lost, section 3b     |
| 2026-12-30 | `elab`, `check`      | passed, section 3b                         |
| 2026-12-30 | equivalence          | 26 frames `FAST=1`, 0 differences, 240     |
|            |                      | lines shown (reference with the same       |
|            |                      | vertical constants)                        |
| 2026-12-30 | build 2 `mysticm`    | WNS 28.478, WHS 0.053, 48.5 BRAM           |
| 2026-12-30 | hardware test, fix   | bottom of the picture shown, LG Flatron    |
|            |                      | (user)                                     |
| 2026-12-30 | hardware test (user) | controls and sound work                    |
