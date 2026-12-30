# Champion Base Ball Basys 3 port: porting specification

Status: plan (section 3) approved (user, 2026-12-25), port written, checks in section 3a.
Built (`talbot`, `champbas`, 2026-12-29), Talbot tile colours accepted on hardware,
upstream colours kept (user, 2026-12-30, section 3a). `champbas` works on
hardware (user, 2026-12-30).
Selected as rank 6 of the agent's effort ranking after Performan (user, 2026-12-25: "we
have talbot.zip, proceed").

## 1. Upstream

- `MiSTer-devel/Arcade-ChampionBaseball_MiSTer`, HEAD
  `9534b00b16658685755a4a2c87531dafa7d148b0` (2026-12-09). Fork tree
  `MiSTer-devel/Arcade-ChampionBaseball_MiSTer`, branch `Port-to-Basys-3`.
- Core: Rodimus, SystemVerilog: `championbaseball_dispatcher.sv`, `boards/champbas/`
  (main, video, sound), `boards/exctsccr/` (sound), `rodimus/` (`t80sv`, `ay8910sv`:
  identical to the Arabian fork; `hmcs40`: ALPHA-8201 MCU), `ram_rom/dpram_dc.sv`.
- Archive SHA-256 `2b8dd32254bffb3a2bd8f1c30c2bee6dd9a53c061b92e6306bbd176792d7b3eb`. Line
  endings LF.
- License: no `LICENSE` at the root. `hmcs40`: BSD 3-Clause. `t80sv`, `ay8910sv`: own
  `LICENSE` files.

Sets, CRCs of the MRA files against `ROMDIR` (2026-12-25):

| Set        | Game                     | Variant | Romset                              |
|------------|--------------------------|---------|-------------------------------------|
| `champbas` | Champion Base Ball       | 00      | complete                            |
| `champbb2` | Champion Base Ball 2     | 04      | complete                            |
| `talbot`   | Talbot                   | 07      | complete (new, user)                |
| `exctsccr` | Exciting Soccer          | 08      | complete with the MCU ROM of        |
|            |                          |         | `champbb2.zip` (CRC `edabac6c`)     |
| `exctscc2` | Exciting Soccer II       | 09      | 3 PROMs missing (`899d153d`,        |
|            |                          |         | `75613784`, `1a52d6eb`)             |
| others     | Japan, US, bootleg sets  | 01-0A   | program ROMs or PROMs missing       |

- `exctscc2.zip` holds the three PROMs of `exctsccr` in place of the missing ones. Colours
  with them: not checked.

## 2. Survey (agent reading, 2026-12-25)

- Clocks: one 49.152 MHz clock with enables (Z80 3.072 MHz, pixel 6.144 MHz, AY
  1.536 MHz, MCU 96 kHz; Exciting Soccer sound from phase accumulators). No clock made
  in logic.
- Video: 384 x 264 at 6.144 MHz: 16.0 kHz, 60.6 Hz, 256 x 224 visible, 8 bits per colour,
  syncs active high. Tile map copied once per frame, sprite line buffer.
- Orientation: `champbas`, `champbb2` horizontal; `talbot`, `exctsccr` vertical (MAME
  ROT270). `crt_flip` mirrors the scan by 180 degrees: no frame buffer required.
- Memory as upstream: ROM blocks 34.5 tiles (program 8, sound 16, graphics 8, MCU 2, PROM
  0.5), RAM 4 tiles, shell 2 to 4: about 41 to 43 of 50. The MCU shared RAM (1 KB, two
  asynchronous reads) is distributed RAM.
- Two colour tables are written by the ROM download only: `pal_prom` (palette) and
  `lut4_opaque` (sprite transparency, Exciting Soccer).
- Inputs: 8-way joystick, 2 buttons (3 on Champion Base Ball: throw, steal, changes),
  coin, 2 starts, 6 or 7 DIP bits, all active low. Player 2 port: bit order of player 1 in
  the MRA, another one in MAME (cocktail). `tools/gen_mra.py` notes an open upstream
  decision. The port follows the MRA.
- Sound: Z80 with DAC and one AY-3-8910; Exciting Soccer 4 AY and 2 DAC. Signed 16 bit.
- xsim 2020.2 compiles and elaborates the core with `--relax`: `bus_dir_q`, `reset_i` and
  `spr_busy` are used before their declaration. Vivado synthesis accepted this form in
  earlier ports (Synth 8-6901).

## 3. Plan

Decisions (proposed, agent; approved, user, 2026-12-25):

- A. Sets, one bitstream each (`SET=`): `champbas` (default), `champbb2`, `talbot`,
  `exctsccr`. `exctscc2` in the ROM script, stops until the PROMs are present.
- B. Clocks: MMCM as Vastar, VCO 1155 MHz (D 5, M 57.75): 49.1489 MHz (O0 23.5) for the
  core (62 ppm low), 24.5745 MHz (O1 47) for the scan doubler.
- C. Core patch `champbas_rom_init`: parameters with the `init_file` names of the ROMs on
  `championbaseball_dispatcher.sv`, default as `dpram_dc`, and file parameters for
  `pal_prom` and the opaque flags (a ROM in place of `lut4_opaque`), off by default.
- D. No Z80 patch (Arabian decision D): `WAIT_n` and `BUSRQ_n` are tied in this core.
- E. `DERIVED` copy `dpram_dc_vivado.sv` from the Arabian port (same module). Change: the
  16 KB ROM (`gfx1`) is inferred and has port B (plane 2 of Exciting Soccer). Not an XPM
  ROM, because Vivado 2020.2 crashes on an unused port B (`forks/common/rom_mem.v`).
- E2 (agent, 2026-12-25, addition to the approved plan): `DERIVED` copy
  `alpha8201_vivado.sv`. Upstream writes the 1 KB shared RAM at two addresses in one
  process and reads it asynchronously. Expected in Vivado: 8192 flip-flops in place of
  distributed RAM (not confirmed by a synthesis run). The copy selects address and data
  before one write port. Same function.
- F. `variant` and the orientation default from the ROM script (generated package or
  file, form of the Vastar and Kyugo ports).
- G. Orientation: sw11 down: horizontal sets upright, vertical sets top on the left. sw11
  up: turned by 180 degrees.
- H. Inputs: shell standard for directions, coin 1, start. Button 1 on Left Ctrl and fire,
  button 2 on X, button 3 (changes) on Space. sw12 CX78+: left button 1, right button 2.
  Button 3 is on the keyboard only. Player 2 on the same controls.
- I. DIP switches: sw0-sw6 = `dsw` bits 0-6 xor the MRA default of the set.
- J. Not in the port: high score saving, pause, artwork.
- K. Checks: `make roms`, `elab`, `audit`, `diffs`, `check`, xsim of the core against the
  MAME screen for the four sets, sync timing at the VGA pins. Build and hardware test by
  the user.

## 3a. Base port (2026-12-25)

- Files: wrapper `champbas_basys3.vhd`, `dpram_dc_vivado.sv` and `alpha8201_vivado.sv`
  (`DERIVED`), core patch
  `champbas_rom_init`, ROM scripts, package `champbas_roms_pkg.vhd` (game, DIP switch
  default, orientation) from `make roms`.
- `exctsccr`: the ROM script also reads `champbb2.zip` (MCU ROM `edabac6c`).

- Bench: the CPU register file and some memories have no initial value in the core. xsim
  starts them undefined, the FPGA at 0. Talbot counts its first delay with register E
  before it is loaded and does not leave the loop in xsim. `champbas_tb.sv` clears them.

Pictures against MAME 0.285 (`sim/run.sh ... STATE=1`): video RAM, sprite registers and
latch of a MAME run loaded into the core, CPUs in reset, one frame compared.

| State                                 | Result, 57344 pixels                         |
|---------------------------------------|----------------------------------------------|
| `champbas` frame 2400 (game)          | equal                                        |
| `champbb2` frame 2400 (game)          | equal                                        |
| `exctsccr` frame 2400 (game)          | equal, `FLIP` 0 and 1                        |
| `champbas`, `champbb2` frame 900      | equal to MAME frame 901 (sprite motion)      |
| `talbot` frame 2400 (game)            | 8780 pixels differ in colour, see below      |

- Talbot colours: the core takes the palette bank of the tiles from the latch (Q4). MAME
  has no palette bank on Talbot and draws the tiles with the upper half of the palette
  (`gfx_talbot`, colour base 0x100). Talbot leaves Q4 at 0: trees, water and white text
  differ. Upstream code, not changed by the port. With the upper half for the tiles
  (scratch copy, one expression in `ChampionBaseball_VIDEO.sv`) the picture is equal to
  MAME frame 2401. Decision (user, 2026-12-30): the port keeps the upstream colours, the
  correction is not applied. The difference to MAME 0.285 is known and accepted.

From reset, CPUs and MCU running, against the MAME frames (one frame offset allowed):

- `champbb2`, 67 frames: RAM test patterns, "TESTING", "WAIT" countdown of the MCU test:
  equal to a MAME frame, except frames in which the screen is being written.
- `talbot`, 60 frames: RAM test patterns with the same shapes on the same frames, colours
  with the palette bank difference above.
- Not simulated: the end of the MCU tests, the running games, sound (silent in these
  frames), controls. `champbas` and `exctsccr` from reset: not run.

## 4. Status

| Date       | Step                       | Result                   |
|------------|----------------------------|--------------------------|
| 2026-12-25 | clone, survey              | `9534b00`                |
| 2026-12-25 | romset check               | four sets complete       |
| 2026-12-25 | elaboration in xsim        | passed (`--relax`)       |
| 2026-12-25 | plan                       | approved (user)          |
| 2026-12-25 | port files, patches        | written                  |
| 2026-12-25 | `make roms`                | four sets written        |
| 2026-12-25 | pictures, boot in xsim     | section 3a               |
| 2026-12-25 | `make diffs`, `elab`       | passed                   |
| 2026-12-25 | `make audit`               | no finding               |
| 2026-12-25 | `make check`               | passed                   |
| 2026-12-25 | sync timing, simulated     | 32.0 kHz, 60.6 Hz        |
| 2026-12-29 | build `talbot`             | WNS 3.751, WHS 0.039     |
| 2026-12-29 | build `champbas`           | WNS 4.106, WHS 0.011     |
| 2026-12-30 | hardware test, `talbot`    | colours accepted (user)  |
| 2026-12-30 | hardware test, `champbas`  | works (user)             |
