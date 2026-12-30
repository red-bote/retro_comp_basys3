# Finalizer Basys 3 port: porting specification

Status: built (2026-12-29), works on hardware (user, 2026-12-30).
Selected by the user (2026-12-29: "keep going on all those, skip/defer the port if any
roadblocks"). Decisions below are the agent's, not reviewed by the user.

## 1. Upstream

- `MiSTer-devel/Arcade-Finalizer_MiSTer`, HEAD `590804bfa5d40fb8b8aee68ccc953a6bf0fc712a`.
  Fork tree `MiSTer-devel/Arcade-Finalizer_MiSTer`, branch `Port-to-Basys-3`.
- Core: Ace. MC6809E (Greg Miller), SN76489 and T48 (Arnim Laeuger), filters (Jose
  Tejada, jt49_dcrm2). LF line endings.
- License: no license file, MIT terms in the core headers.
- Romset `finalizr.zip`: complete against the MRA CRCs (2026-12-29).

## 2. Survey (agent, 2026-12-29)

- Structure of Jailbreak: one clock, 49.152 MHz, clock enables. Sprite ROMs and the line
  buffer latch on the inverted clock (half-period paths, 10 ns).
- KONAMI-1 at 1.536 MHz, 005885 video, SN76489, SND01 (8749, T48) at 6.144 MHz.
- ROM 147 KB. Tile ROMs read by tiles and sprites (two ports). Estimate 42 of 50 block RAM.
- Video: 384 x 262 at 6.144 MHz (16.0 kHz, 61 Hz), vertical, 12 bits RGB.
- `mc6809isk.v`, `dpram_dc.vhd` and SN76489 are identical to Jailbreak. T48 is identical to
  Gyruss except the MCU wrapper and one package.
- Vivado items: those of Jailbreak, plus the high score ports of `k005885`, which exist
  only with the `MISTER_HISCORE` define, and an 8-bit address on a 5-bit PROM port.

## 3. Plan

- A. Clock: 49.167 MHz, 24.583 MHz (scan doubler), as Jailbreak.
- B. `DERIVED` copies for all changes of section 2. Upstream core files unchanged.
- C. High scores, pause and the 60 Hz option not used.
- D. Two buttons: CX78+ option on sw12 (TP84 template).
- E. Checks: `roms`, `elab`, `audit`, `diffs`, `check`. Build by the agent, hardware test
  by the user.

## 4. Status

| Date       | Step                 | Result                                    |
|------------|----------------------|-------------------------------------------|
| 2026-12-29 | `elab`, `audit`      | passed, no finding                        |
| 2026-12-29 | `diffs`, `check`     | passed                                    |
| 2026-12-29 | build `finalizr`     | WNS 0.217, WHS 0.055, 42 BRAM, 4179 LUT   |
| 2026-12-30 | hardware test (user) | works                                     |
