# Arabian Basys 3 port: porting specification

Status: complete. Set `arabian`: hardware pass (user, 2026-12-24).
Selected as rank 4 of the agent's effort ranking after Crazy Balloon (user, 2026-12-24:
"start the next port").

## 1. Upstream

- `MiSTer-devel/Arcade-Arabian_MiSTer`, HEAD `9f264c4a3f333ee15a8c19c9a08cd69fd021e476`
  (2026-12-12). Fork tree `MiSTer-devel/Arcade-Arabian_MiSTer`, branch
  `Port-to-Basys-3`.
- Core: Rodimus, SystemVerilog: `arabian_dispatcher.sv`, `boards/arabian/` (CPU, video,
  blitter, sound), `rodimus/` (`t80sv`, `mb88sv`, `ay8910sv`), `ram_rom/dpram_dc.sv`.
- Archive SHA-256 `e3c11ace1afc56fdb7f5f5142f1590c334a5d2cefdd1bf9cadac7d4dc5295d6a`. Line
  endings LF.
- License: no `LICENSE` at the root. `t80sv`: BSD-style (T80). `mb88sv/LICENSE`: "Licence
  terms: TBD by the maintainer".
- Sets: `arabian`, `arabiana` (Atari).

| ROM                             | CRC        | `ROMDIR`                          |
|---------------------------------|------------|-----------------------------------|
| program, 4 x 8 KB (both sets)   | as the MRA | present                           |
| graphics, 4 x 8 KB              | as the MRA | present                           |
| MCU `sun-8212.ic3`, 2 KB        | `8869611e` | present since 2026-12-24 (user)   |

- The MCU ROM was missing on the first check. The user replaced `arabian.zip`: MAME 0.285
  verifies both sets as good. `arabiana.zip` holds the program ROMs only, the script takes
  the rest from `arabian.zip` (MRA zip list).
- The core reads coin, start, joystick and part of the DIP switches through the MB8841
  MCU: a romset without the MCU ROM is refused by `make roms`.

## 2. Survey (agent reading, 2026-12-24)

- Clocks: one 12 MHz clock with enables (Z80 3 MHz, AY 1.5 MHz, MCU 2 MHz / 6, pixel
  6 MHz). No clock made in logic. 40 MHz serves the MiSTer video path only.
- Video: 384 x 260 at 6 MHz: 15.63 kHz, 60.1 Hz, 256 x 234 visible, 8 bits per colour,
  syncs active high. Bitmap, 64 KB video RAM, blitter.
- Orientation: MAME `rotate=270`, top on the right. Input `crt_flip` mirrors the scan of
  the bitmap by 180 degrees: top on the left without a frame buffer.
- Memory: ROM 66 KB, RAM 66 KB, about 33 block RAM tiles plus 2 to 4 for the shell, of 50.
- Inputs: one 8-way joystick, one button, 2 coins, 2 starts, 13 DIP bits.
- Sound: AY-3-8910, signed 16 bit.
- xsim 2020.2 compiles and elaborates the core without errors (`dpram_dc.sv` with its
  `VERILATOR` model).
- `WAIT_n` of the Z80 is not connected: a `tri1` net, 1 in simulation. Vivado ties
  unconnected inputs to 0, not known for `tri1`. A 0 stops the CPU.

Input map of the MRA (index 1), all bits active high:

| Port   | Bits 3-0                        | Read by |
|--------|---------------------------------|---------|
| `in0`  | -, service mode, coin 2, coin 1 | Z80     |
| `dsw1` | DIP bank 1, 8 bits, default 06  | Z80     |
| `com0` | service, start 2, start 1, 1    | MCU     |
| `com1` | down, up, left, right           | MCU     |
| `com2` | -, -, -, kick                   | MCU     |
| `com3` | player 2 directions             | MCU     |
| `com4` | -, -, -, player 2 kick          | MCU     |
| `com5` | DIP bank 2, default D           | MCU     |

## 3. Plan

Decisions (proposed, agent; approved, user, 2026-12-24):

- A. Sets: `arabian` (default) and `arabiana`, one bitstream each (`SET=`).
- B. Clocks: one MMCM, VCO 1200 MHz (D 1, M 12): 12 MHz (O1 100) for the core, 24 MHz
  (O0 50) for shell and scan doubler (4 x the pixel rate). Both exact.
- C. Core patch `arabian_rom_init`: parameters with the `init_file` names of the seven ROMs
  on `arabian_dispatcher.sv`, default `" "` as in `dpram_dc` (in place of a `ROM_INIT`
  switch: the Quartus build gets the same `init_file` value as upstream).
- D. Core patch `arabian_z80_wait`: `WAIT_n` of the Z80 tied to 1.
- E. `DERIVED` copy `dpram_dc_vivado.sv`: inferred block RAM in place of `altsyncram`, ROM
  contents through `rom_mem.v`.
- F. Orientation: `crt_flip` = 1 with sw11 down, top on the left as the other vertical
  ports. sw11 up: as MAME and MiSTer without rotation.
- G. Inputs: shell standard for directions, coin 1, start, button 1 = kick. Player 2 on
  the same controls (plays with the cocktail setting only). One button: no CX78+ option.
- H. DIP switches: sw7-0 = `dsw1`, sw8 demo sounds, sw10-9 bonus life, sw12 service mode.
  Coin counter bit fixed at its default.
- I. Not in the port: high score saving, pause, artwork.
- J. Checks: `make roms`, `elab`, `audit`, `diffs`, `check`, xsim of the core against the
  MAME screen, sync timing at the VGA pins. Build and hardware test by the user.

## 3a. Base port (2026-12-24)

- Files: wrapper `arabian_basys3.vhd`, `dpram_dc_vivado.sv` (`DERIVED`), core patches
  `arabian_rom_init` and `arabian_z80_wait`, ROM scripts for both sets.
- MMCM and inputs as decided. Orientation confirmed: the picture with `crt_flip` = 1 is the
  MAME native raster (top on the right) turned by 180 degrees.

Checks (agent):

- `make roms` (both sets), `elab`, `audit` (no finding), `diffs`, `check`: passed.
- `sim/run.sh`, 245 frames, coin (frame 60) and start (frame 90) through the MCU, against
  MAME 0.285, every 8th frame from frame 20:

| Frames                                         | Result                              |
|------------------------------------------------|-------------------------------------|
| 17 of 29: title, credit, "Page 1" and others   | equal to a MAME frame, all pixels   |
| 12 of 29: during title drawing and animation   | 24 to 6512 pixels differ            |

- The 12 frames: every pixel occurs in a MAME frame at most 8 frames away, except 114
  pixels in three of them. Reading: the core draws while the beam scans, MAME captures
  complete frames. Not proven for the 114 pixels.
- `arabiana`, title (frames 44 to 46): equal to MAME.
- Sound: signal present, samples not compared.
- Top level, VGA pins: 31.25 kHz, 520 lines, 60.1 Hz, `hsync` low 2.67 us, `vsync` low
  256 us. The picture has 468 lines after the scan doubler.
- Not simulated: the game itself (from about frame 520), joystick and kick, DIP switches,
  service mode, player 2, sw11 up.
- Build 1 (user, `arabian`): WNS 30.793 ns, WHS 0.010 ns, 3182 LUT, 34 block RAM tiles
  (`metrics.csv`).
- Hardware (user, 2026-12-24): "checks out good". Single items (sw11, DIP switches,
  service mode, 2 players) not reported separately. `arabiana` on hardware: not reported.

## 4. Status

| Date       | Step                       | Result                   |
|------------|----------------------------|--------------------------|
| 2026-12-24 | clone, survey              | `9f264c4`                |
| 2026-12-24 | romset check               | MCU ROM missing          |
| 2026-12-24 | new romset (user)          | both sets good (MAME)    |
| 2026-12-24 | plan                       | approved (user)          |
| 2026-12-24 | base port                  | elab, check, xsim: 3a    |
| 2026-12-24 | build 1, hardware (user)   | pass                     |
