# Inferno Basys 3 port: porting specification

Status: built, controls, sound and picture work on hardware (user, 2026-12-30).
Selected by the user (2026-12-29: "keep going on all
those, skip/defer the port if any roadblocks"), deferred on the controls, resumed with aim
on keyboard keys (user, 2026-12-30). Decisions marked (agent): not reviewed by the user.

## 1. Upstream

- `MiSTer-devel/Arcade-Inferno_MiSTer`, HEAD `7b85212b3c08aa03c09f17b708c423af6f886137`.
  Fork tree `MiSTer-devel/Arcade-Inferno_MiSTer`, branch `Port-to-Basys-3`.
- Core: Dar (darfpga), Williams 2nd generation hardware, as Mystic Marathon. Files
  `cpu09l_128.vhd` and `cpu68_2.vhd` identical to Mystic Marathon.
- License: `LICENSE` in the root directory, terms in the file headers.
- Romset `inferno.zip`: complete against the MRA CRCs (2026-12-29).
- Upstream README, "To-Do": "Fix sound playback, samples are playing at incorrect times or
  not playing at all". A sound fault on hardware can be an upstream fault.

## 2. Survey (agent, 2026-12-30)

- Differences to the Mystic Marathon core: two 4-way sticks per player and a trigger, no
  program bank a, CMOS RAM interface for the MiSTer save file, `pause_cpu`, input override
  in the PIA (`pa_ddr_ovrd`, sound board), background colour bank from the line number.
- Vertical timing: lines 262 to 503 shown (242), vertical sync at 502, before the end of
  the picture.
- ROM 136 KB. Estimate with all ROMs in block RAM: 50.5 of 50.

## 3. Plan

- A. Clocks, clock enables, ROM modules, colour table: as Mystic Marathon (its
  `PORTING_SPEC.md` sections 3, 3b).
- B. `DERIVED` copies, upstream core files unchanged: `cpu09l_128`, `cpu68_2`, `pia6821`
  (entity `pia6821_ce`), sound board, `williams2`.
- C. Sound ROM and video address PROM in LUTs (`rom_lut.v`), other ROMs in block RAM.
  Estimate 48.5 of 50 (agent).
- D. Lines 264 to 503 shown, vertical sync at 506 (Mystic Marathon section 3b).
- E. Controls (aim on the keyboard: user, 2026-12-30, key and switch choice: agent):

  | Function        | Keys             | Other                      |
  |-----------------|------------------|----------------------------|
  | run             | arrows, E/S/D/F  | stick                      |
  | aim             | I/J/K/L          |                            |
  | trigger         | Left Ctrl, Space | stick fire                 |
  | aim and fire    |                  | sw8 up, as MiSTer Aim+Fire |
  | controls for P2 |                  | sw9 up                     |
  | auto up         | F1 (toggle)      | sw11                       |
  | advance         | F2               | btnD                       |
  | score reset     | F3               | sw10                       |

  - The game directions are the diagonals. One direction key gives one diagonal, as the
    D-pad of the MiSTer top: up = up right, left = up left, down = down left, right = down
    right. Two keys, or a diagonal of the stick, give that diagonal, as the analog
    stick of the MiSTer top.
  - sw9: the game adjustments use the player 2 stick. One set of controls serves one
    player at a time.
  - E/S/D/F and I/J/K/L: MAME default keys of the two sticks (agent, from memory).
- F. Key decoder: new file `inferno_keys.vhd` with a second `io_ps2_keyboard` in the port.
  Decision (user, 2026-12-30): the extra keys stay in the port and do not move into the
  shared shell. A scan code output of the shell would change the shell copy in 43 forks,
  and `make load` would then rebuild each of them.
- G. High score saving and pause not used: CMOS contents are lost at power off.
- H. Checks: `roms`, `elab`, `audit`, `diffs`, `check`, equivalence simulation of the
  copies against the upstream core. Build by the agent, hardware test by the user.

## 3a. Simulation (2026-12-30)

`sim/run.sh`: the copies against the upstream core with the ROMs loaded through the
download port, outputs compared on every clock. The reference has the vertical timing of
the copy (section 3 D).

| Run                       | Differences | Coverage                               |
|---------------------------|-------------|----------------------------------------|
| 4 frames                  | 0           | RAM test, video undefined              |
| 30 frames, `FAST=1`, coin | 0           | ROM test picture                       |
| 76 frames, `FAST=1`       | 0           | ROM test picture, 13 ROMs green, 1 red |

- `FAST=1` changes program ROM bytes in both cores. The red ROM is attributed to this
  change (agent). The romset files match the MRA CRCs.
- `sim/inferno_keys_tb.vhd`: make and release codes of the 8 keys, 0 failures.
- Not covered: game play, sound output, the wrapper (stick directions, sw8, sw9). Open for
  the hardware test.

## 4. Status

| Date       | Step             | Result                                           |
|------------|------------------|--------------------------------------------------|
| 2026-12-30 | specification    | written                                          |
| 2026-12-30 | `elab`, `audit`  | passed, no finding                               |
| 2026-12-30 | `diffs`, `check` | passed                                           |
| 2026-12-30 | simulation       | section 3a                                       |
| 2026-12-30 | build 1          | failed: two stale ROM entries in `.xpr`, removed |
| 2026-12-30 | build 2          | WNS 26.981, WHS 0.018, 48.5 BRAM, 4401 LUT       |
| 2026-12-30 | hardware test    | controls, sound, picture work (user)             |
