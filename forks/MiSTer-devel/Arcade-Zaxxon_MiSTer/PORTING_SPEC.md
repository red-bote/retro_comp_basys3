# Zaxxon Basys 3 port: porting specification

Status: Phase A (section 3a, Zaxxon set, sound muted): visuals and controls good on
hardware (user, 2026-11-09). Phase B (section 3b, reduced samples): sound good on
hardware (user, 2026-11-09).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Zaxxon_MiSTer>                   |
| Commit     | `0bc93064fe2a3a8418a096b0260f9a646fc79276` (2024-05-25)                  |
| ZIP_SHA256 | `ee4f2072fc514a4fa9d973db7d531e30a31c86392f6210c013e2e5addaff8bd6`       |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-Zaxxon.sv` is the MiSTer `emu` top         |
| Romsets    | `zaxxon.zip`, `szaxxon.zip`, `futspy.zip` (MAME), local in `~/roms`      |

## 2. Survey (2026-11-09, user clone)

- Core by darfpga (`rtl/zaxxon.vhd`, 2019-2020), VHDL, T80s Z80 at 3 MHz. Header terms:
  educational use only, no redistribution of synthesized files with roms.
- Sets: Zaxxon, Super Zaxxon (`mod_superzaxxon`, `dec_315_5013.vhd`) and Future Spy
  (`mod_futurespy`, `dec_315_5061.vhd`), both encrypted (`Sega_Crypt.v`). MiSTer selects
  the set at load time from the MRA mod byte (index 1).
- Clocking: one 24 MHz clock `clock_24` with enables (`clock_cnt`, pixel `pix_ena`
  6 MHz, CPU 3 MHz). Meets the Basys 3 one-clock rule. The MiST scan doubler at 24 MHz
  samples at 6 MHz, the pixel rate.
- ROM loading: at run time through `ioctl` index 0 into writable `dpram` RAMs
  (`dl_addr`, 115,200 bytes, layout in `rtl/zaxxon_proms_vhdl_and_mra_info.txt`). The
  former VHDL PROM entities are commented out next to each `dpram`.
- ROM and RAM sizes (`dpram` / `gen_ram` generics): CPU 32 KB, work RAM 4 KB, video RAM
  1 KB, char graphics 2 x 2 KB, tile map 2 x 16 KB, background graphics 3 x 8 KB,
  sprite graphics 3 x 16 KB, char colour and palette 2 x 256 B, sprite RAMs < 1 KB.
  About 146 KB: about 39 of 50 RAMB36 tiles, scan doubler 1. About 10 tiles (40 KB)
  free.
- Sound: 12 WAV samples, 16-bit mono, 44.1 kHz (one 22.05 kHz), 799,882 bytes,
  played from SDRAM (`wave_addr`, `wave_rd`, `wave_data`, `rtl/sdram.sv`). The samples
  are embedded as hex in every MRA (index 2), loaded into SDRAM at start-up. They do
  not fit in block RAM. The Basys 3 has no SDRAM. Its 4 MB QSPI configuration flash
  has about 1.8 MB free after the bitstream.
- DIP switches: two banks `sw1_input`, `sw2_input` from the OSD (index 254), MRA
  default `7F` for bank 1 (extra ship, lives, sound, cabinet).
- Video: 15 kHz, 3/3/2 colour, picture sideways (vertical game, the MiSTer top rotates).
- Inputs: active high per player and cocktail (`*_c`), service, flip.

## 3. Plan

Decisions (user, 2026-11-09): sound from reduced samples in block RAM now, samples in
QSPI flash for investigation. Game set selectable at build time: one bitstream per
set, all three romsets available.

1. Tooling: `machine.conf` with `BOARD_TOP` empty (wrapper as a new file, as Kangaroo),
   `SRC_DIR=rtl`, project in `rtl/basys3/`, one 24 MHz MMCM output.
2. Wrapper `zaxxon_basys3.vhd` around `zaxxon`: keyboard, buttons, JA joystick, DIPs
   on switches, PmodAMP2 (1-bit DAC), MiST scan doubler at 24 MHz. `mod_superzaxxon`
   and `mod_futurespy` from a wrapper generic set by the build.
3. ROMs at build time: core patch, `init_file` on the ROM `dpram`s behind a `zaxxon`
   generic (default: no init file, the MiSTer build unchanged). `make roms SET=zaxxon|
   szaxxon|futspy` writes the `.mem` files in the MRA layout and the set selection
   read by the project.
4. Phase A, base build without samples (sound muted): game, video, controls, and the
   measured free block RAM.
5. Phase B, reduced samples: an encoder script in `rtl/tools/` reads the samples from
   the MRA (index 2) and writes a `.mem` file sized to the measured free block RAM.
   Candidates: 4-bit IMA ADPCM or 8-bit PCM at a reduced rate. 4-bit ADPCM at 11 kHz is
   about 60 KB, more than the estimated 40 KB, so the rate or the number of samples
   follows from the measurement. Core patch: a block RAM sample player behind a
   generic, in place of the SDRAM reads, keeping `wave_*` and the volume logic.
   Alternatives if short of space: smaller per-set ROM sizes (CPU 24 KB, sprite ROMs
   8 KB for Zaxxon and Super Zaxxon), small ROMs in distributed RAM.
6. Investigation (deferred): full samples in QSPI flash (flash controller with
   `STARTUPE2`, samples written after the bitstream with openFPGALoader).
7. Later: picture rotation, 640x480, README, GitHub fork.

## 3a. Phase A (user, 2026-11-09: go ahead)

- `machine.conf`: `BOARD_TOP` empty, `CLK_MHZ=24` (one MMCM output),
  `DERIVED=dpram.vhd:dpram_vivado.vhd`. Third-party imports as Kangaroo (keyboard, key
  mapping, MiST scan doubler, DAC).
- ROM contents: Vivado VHDL synthesis does not open data files listed in the project
  (`read_mem` serves Verilog `$readmemh` only, Synth 8-3302 on a textio read). So
  `make roms SET=...` (`rtl/tools/make_zaxxon_roms.sh`) writes the VHDL package
  `rtl/roms/zaxxon_roms_pkg.vhd`: one constant per ROM, cut from the MRA download
  image at the core's download addresses, `rom_data(name)`, and `ZAXXON_MOD` (MRA mod
  byte). Listed in the `.xpr`, generated, not committed (rom data).
- Derived `dpram_vivado.vhd`: generic `init_file` (ROM name in the package, "": none),
  RAM as a shared variable (two write processes, true dual-port inference).
- Core patches:
  - `zaxxon_rom_init`: `zaxxon` generic `ROM_INIT` (default false), `init_file =>
    rom_file("zaxxon_cpu")` etc. on the 13 ROM `dpram`s. `dpram.vhd` declares
    `init_file` (unused) so the MiSTer build elaborates.
  - `t80_entity_keyword`: `entity` keyword on the T80 instances (VRFC 10-2945).
  - `vivado_vector_widths`: `hflip2` and T80 `ioq` masks padded to 9 bits (Synth
    8-509). The `hflip2` mask flips bit 7 (comment "00->7F instead of 80->FF"), the
    reading of Quartus' right-aligned extension.
  - `zaxxon.vhd` normalized from CRLF to LF (normalization, no content change).
- Wrapper `zaxxon_basys3.vhd`: `mod_superzaxxon` / `mod_futurespy` from `ZAXXON_MOD`.
  Up and down swapped for Zaxxon and Super Zaxxon as in the MiSTer top. DIP bank 1 =
  MRA default (7F, Future Spy 00) xor sw0-sw7, bank 2 fixed 33 (MiSTer top). sw11 flip
  (`flip_screen` = not sw11, MiSTer default), sw12 service. Syncs from the core are
  active low. `wave_data` 0: sound muted.
- Fork files (creation patches): `Makefile` (`SET`), `LICENSE`, `rtl/basys3/build.tcl`,
  `rtl/tools/make_zaxxon_roms.sh`. `.gitignore` entries (`fork_gitignore`, CRLF kept).
- Build (agent, Zaxxon set): LUTs 2363, registers 1172, block RAM 38.5 of 50 (7
  RAMB18), timing met (WNS +12.449 ns, WHS +0.089 ns), `no_clock` 0. About 11.5 tiles
  (46 KB) free for Phase B.
- Checks: `make elab`, `make diffs`, `make check` passed. Super Zaxxon and Future Spy
  ROM packages generated, not built.
- Tooling: `corepatch.sh` creates `$META/patches/` when missing.

## 3b. Phase B, reduced samples (user, 2026-11-09: go ahead)

- No core change: `rtl/basys3/zaxxon_wave_rom.vhd` answers the core's SDRAM read port
  (`wave_addr` byte address of the MiSTer sample image, `wave_rd`, `wave_data` 16-bit
  sample, taken 8 clocks after `wave_rd`). The core's trigger, loop, volume and mixing
  logic is unchanged. Not in `sources_1/new/` (wrapper only, `forks/SPEC.md`).
- Encoder `rtl/tools/make_zaxxon_samples.py` (run by `make roms`, `python3`): sample
  image from the set's MRA (index 2, identical in all three MRAs, 800,410 bytes),
  WAV offsets checked against `snd_starts` / `snd_stops` of `zaxxon.vhd`. Per sample:
  decimation by the mean of `SAMPLE_DIV` samples (default 4 for the 44.1 kHz files,
  3 for the 22.05 kHz file: 11.0 / 7.35 kHz), 4-bit IMA ADPCM with one step lookahead,
  start state 0. 53,519 bytes in `rtl/roms/zaxxon_wave_pkg.vhd` (generated, not
  committed). SNR against the decimated signal 9-34 dB (lowest: 00.wav, noise-like).
- Decoder: one state per sample (last address, code pointer, predictor, step index,
  divider phase). Same address: value held. Next address (+2): next code every
  `WAVE_DIV` steps. Other address: restart at the first code. Ready 4 clocks after
  `wave_rd`.
- Derived `dpram_vivado.vhd`: a ROM shorter than its address range is held at its
  length (CPU ROM 20 KB of 32 KB), reads beyond give 0. Vivado placed it in LUT RAM
  (RAM128X1D, about 5,100 LUTs).
- Block RAM inference: registers with initial values on the ROM address prevent
  packing in block RAM (Synth 8-6040), the first run mapped the samples to LUTs and
  was stopped. Initial values removed.
- Build (agent): LUTs 8146 (5153 as memory), block RAM 47 of 50, timing met (WNS
  +8.400 ns, WHS +0.048 ns), `no_clock` 0. `make elab`, `make diffs`, `make check`
  passed.
- If short of quality: lower `SAMPLE_DIV` needs more block RAM (4/2: 60.5 KB). Options:
  sprite ROMs at 8 KB for Zaxxon / Super Zaxxon, samples in QSPI flash (section 3,
  item 6).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-09 | survey, spec, plan           | approved (user)              |
| 2026-11-09 | Phase A (3a), build          | bitstream, timing met        |
| 2026-11-09 | hardware test (Zaxxon)       | visuals, controls good       |
| 2026-11-09 | Phase B (3b), build          | bitstream, timing met        |
| 2026-11-09 | hardware test (sound)        | good (user)                  |
| 2026-11-10 | READMEs                      | basys3 README, root section  |
| 2026-11-10 | hw test (szaxxon, futspy)    | good (user)                  |
