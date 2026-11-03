# red-bote/donkey-kong-fpga: Basys 3 I/O update, specification

Status: implemented (2026-11-03) on branch `basys3-io-update`, elaborated, build and
hardware test pending.

Not under the forks tooling (no `machine.conf`, no patches): the repository keeps its
2024 build flow (`scripts/make_rom.sh`, Vivado projects). User decision 2026-11-03.

## 1. Repository

| Item           | Value                                                          |
|----------------|----------------------------------------------------------------|
| Repository     | <https://github.com/red-bote/donkey-kong-fpga> (user's fork)   |
| Upstream       | `d18c7db/donkey-kong-fpga`, GPL-3.0, base `93bb786`            |
| Branch         | `Basys_3+dkj` (default), 29 commits ahead, 2024-05..2024-09    |
| Local clone    | `~/Documents/retro_comp_fpga/red-bote/donkey-kong-fpga` (user) |
| Projects       | `proj/xilinx/basys3/dkong.xpr`, `dkongjr.xpr`, top `rtl_top`   |
| ROM generation | `scripts/make_rom.sh`, `make_rom_dkjr.sh` (romgen, MikeJ)      |

## 2. Evaluation (2026-11-03, GitHub API, read-only)

- Core: d18c7db VHDL translation of Katsumi Degawa's Verilog (`source/dkong/*.vhd`),
  T80, T48, ROMs in BRAM (SRAM bootstrap removed). DK and DKJr share `dkong_main.vhd`
  (DKJr: `dkongjr_adec`, 4H latch, 12-bit VRAM address, sound counter range).
- Sound (`sound_mixer.v`, 2024-09): gaz68 MiSTer blocks (`dkongjr_wav_sound` DMA
  players, `dkongjr_dac` decay on P2.7, `dkongjr_iir_filter` 1916 Hz), three channels
  walk/jump/boom, walk rotation {1,2,1,2,0,1,0}, 19-bit mix and limiter, triggers on
  6H 1 to 0.
- Sample ROM `scripts/dk_wave_new.raw` (24,576 B, tracked): run01 `0x0000`, run02
  `0x0800`, run03 `0x1000`, jump `0x2000`, dkstomp `0x4000`, correlation 0.999-1.000
  with the 2004 MAME `dkong` sample set, leading silence trimmed.
- I/O (before this update): btnL/U/D/R directions, btnC jump, coin and start by button
  chords, reset by all four direction buttons (MMCM reset only, `I_RESETn` tied '1'),
  JA 1/2/3/4/7 joystick (external pull-ups), PmodAMP2 on JC (SHUTD = sw14, GAIN =
  sw15), VGA 3/3/2, no keyboard, no DIP, no 15 kHz.
- Relation: the pinballwiz DK core (`TangNano20K-DonkeyKong/src/dkong/*.vhd`) is the
  same d18c7db translation (GPL-3.0 headers kept, 4-59 changed lines per file,
  `dkong_main` 350). License statements of the pinballwiz DK port ("freeware,
  non-commercial") to be discussed (user, 2026-11-03).

## 3. Decisions (user, 2026-11-03)

1. Update the I/O mapping to the current DK/DKJr ports: keyboard and buttons,
   PmodAMP2 on JXADC, DIP on sw0-sw7, 15 kHz on sw13.
2. Clone in the workspace, branch from `Basys_3+dkj` (user).
3. `io_ps2_keyboard.vhd`, `kbd_joystick.vhd` copied unmodified from
   `pinballwizz/TangNano20K-DonkeyKong` commit `d28b417` (`TN20K-DonkeyKong/src/`), no
   license stated there, provenance noted in README. License question deferred.

## 4. Target mapping

| Input / output          | Function                                                |
|-------------------------|---------------------------------------------------------|
| USB keyboard (PS/2)     | arrows move, Left Ctrl jump, 1/2 start, 5 coin          |
| btnU, btnD / btnL, btnR | coin / start 1, start 2                                 |
| btnC                    | reset (also until the MMCM locks)                       |
| JA 1/2/3/4/7            | joystick R/L/D/U/jump, active low, XDC pull-ups         |
| sw0-sw7                 | DIP switches, switch up inverts the default `0x80`      |
| sw13                    | down 31 kHz scan doubler, up 15 kHz with composite sync |
| sw14 / sw15             | PmodAMP2 gain / shutdown (switch up), JXADC 2/4         |
| JXADC 1                 | PmodAMP2 AIN                                            |

## 5. Changes

1. `source/dkong/dkong_main.vhd` (file style, tabs): `I_DIP_SW` (default
   `"10000000"`, replaces the `W_DIP` constant), native video `O_R`/`O_G`/`O_B`
   (3/3/2, before `vga_scandbl`), `O_H_SYNCn`, `O_V_SYNCn`. Defaults and open outputs
   keep the Papilio tops unchanged.
2. `dkong_basys3_top.vhd`: ports for reset, DIP and native video, `I_RESETn => not
   reset`. `mmcm_24M`: `locked` output. `I_C1` is active low in this core.
3. `rtl_top.vhd`: PS/2 and button/JA 2-FF synchronizers, keyboard decode ORed with
   buttons and joystick, DIP `"10000000" xor sw(7:0)`, sw13 video select registered on
   the 24.576 MHz clock, PmodAMP2 on JXADC.
4. New `source/io_ps2_keyboard.vhd`, `source/kbd_joystick.vhd`.
5. XDC (shared): `ps2_clk` C17, `ps2_dat` B17 (PULLUP), JA PULLUP, PmodAMP2 ports to
   JXADC J3/L3/M2/N2.
6. `dkong.xpr`, `dkongjr.xpr`: the two keyboard files.
7. `README.md`: controls table, keyboard file provenance.

Implementation notes (2026-11-03):
- `dkong_main.vhd` keeps its CRLF line endings and tabs. Native video taken from
  `W_R`/`W_G`/`W_B` and `W_H_SYNCn`/`W_V_SYNCn` (the scan doubler inputs).
- `dkong_basys3_top.vhd`: inputs active low (`I_U`, `I_D`, `I_L`, `I_R`, `I_J`,
  `I_S1`, `I_S2`, `I_C1`), player 2 shares player 1, `I_RESETn = locked and not
  I_RESET`, MMCM reset '0', `O_CLK_24M` for the synchronizers. Header comment clock
  corrected to 100 MHz.
- `rtl_top.vhd`: 4-space body, `joy` (active high) from keyboard OR synchronized
  buttons OR JA, inverted into the core.
- README: controls table, DK DIP table, keyboard file provenance, JA pull-up note.
- Repository has no `.gitignore`: `scripts/make_rom.sh` writes ROM VHDL into
  `build/dkong`, `build/dkongjr` (ROM-derived, must not be committed). Check run in a
  `/tmp` copy for that reason.
- Check (`/tmp/rb_dk`, agent scratchpad `xpr_elab.py`: xvlog, xvhdl `--2008`
  multi-pass, xelab of `rtl_top` from each `.xpr` file list, ROM VHDL from
  `make_rom.sh` / `make_rom_dkjr.sh` with `~/roms`): `dkong.xpr` and `dkongjr.xpr`
  snapshots built, no errors. Warnings pre-existing in `sound_mixer.v` (port `div`
  12 to 10 bits, DKJr `I_DMA_ADDR` 45 to 16 bits).

Jump sound triggers (2026-11-03, agent hand disassembly of the DK program ROM, RAM
meanings not verified against MAME):
- Only writer of the jump request counter `0x6081` (value 3): `0x1BAC`, end of the
  jump-start routine `0x1B6E` (sets `0x6216` = 1, horizontal speed from the left/right
  input, vertical speed `0x48`, sprite pose `0x0E`).
- Called from `0x1AE3` (Mario control, `sub_1ac3h`) when input `0x6010` bit 7 (jump)
  is set and Mario is not already airborne (`0x6216` = 1), not in the `0x621E`
  countdown, `0x6217` not 1 (hammer, presumed), `0x6215` not 1 (ladder, presumed).
- `0x00E0` sends no requests while `0x6007` is nonzero (attract mode, presumed).
- Build `sound_mixer.v`: `jump_sound` channel 1, trigger `~W_6H_Q[1]` rising (6H[1]
  1 to 0, 3 frames after the request), ROM `0x2000`, length `0x2000`, no stop input,
  independent of walk and boom.

## 6. Status

| Date       | Step             | Result                 |
|------------|------------------|------------------------|
| 2026-11-03 | evaluation, spec | decisions in section 3 |
