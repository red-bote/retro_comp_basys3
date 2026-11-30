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
- Per-sample SNR (agent, 2026-11-12, scratch script, dividers 4/3). ADPCM: against the
  decimated signal. Rate: decimated and held, against the original. Played: both.

  | WAV | Sound                     | ADPCM dB | Rate dB | Played dB |
  |-----|---------------------------|----------|---------|-----------|
  | 00  | battleship (boss)         |  9.0     | 20.0    |  8.8      |
  | 01  | laser (electric field)    | 17.1     | 14.4    | 12.6      |
  | 02  | base missile              | 28.1     | 22.4    | 21.4      |
  | 03  | homing missile            | 18.3     | 10.0    |  9.5      |
  | 04  | player ship D (engine)    | 29.6     | 22.4    | 21.6      |
  | 05  | player ship C (space)     | 26.2     | 17.3    | 16.7      |
  | 08  | cannon (player shot)      | 15.6     |  5.6    |  5.3      |
  | 10  | final explosion (22 kHz)  | 25.7     | 24.3    | 21.9      |
  | 11  | explosion                 | 35.6     | 24.8    | 24.5      |
  | 20  | alarm 3 (low fuel)        | 14.8     |  5.5    |  5.2      |
  | 21  | alarm 2 (enemy locked)    | 17.1     |  7.3    |  6.9      |
  | 23  | shot (coin, turret shot)  | 18.7     | 11.0    | 10.4      |

  The rate figure includes the error of holding each value for 4 (3) output samples,
  so it overstates the audible loss of high frequencies.
- If short of quality: lower `SAMPLE_DIV` needs more block RAM (4/2: 60.5 KB). Options:
  sprite ROMs at 8 KB for Zaxxon / Super Zaxxon, samples in QSPI flash (section 3,
  item 6).

## 3c. Backlog: scanline levels (user, 2026-11-10)

- The MiST `scandoubler_new.v` import selects the scanline levels one bit too low
  (bits 4..1 of each 6-bit colour for 1/2), so the top colour bit is lost on scanlines.
  Fixed in the Congo Bongo port (its section 3b). Applied here since 2026-11-19
  (`forks/third_party/mist/scandoubler_new.patch`, shell step 4).
- Hardware (user, 2026-11-10): no visible scanline artefacts in this port (sw14 up).
  To look at the next time this port is changed: apply the same patch.

## 3d. Experiment: samples in QSPI flash (user, 2026-11-11: go)

Investigation of section 3 item 6. Work in a copy of the fork, `~/tmp/zaxxon_sound_exp/`
(user, 2026-11-11: `/tmp` is cleared on each VM restart). `cp` of the working tree,
no git operations. Results carried back into the fork and this spec only after a
hardware test and user approval.

- Budget: compressed bitstream 1,692,475 bytes. Flash size and part to confirm by the
  JEDEC ID (Digilent: 32 Mbit). Samples (MRA index 2) 800,410 bytes, at a fixed offset
  past the bitstream (0x300000 proposed), written with `openFPGALoader -f -o <offset>`.
- Read rate: the wave player reads one 16-bit word per sound slot, 12 slots per
  44.1 kHz period (`wav_clk_cnt`, `zaxxon.vhd`): about 530,000 random reads per
  second, `wave_rd` every 32 cycles of 24 MHz.
- Flash access: `STARTUPE2` `USRCCLKO` drives CCLK. Data and chip select on the user
  pins D18, D19, G18, F18, K19 (Digilent XDC, commented out).

Steps:

- E1. Flash-read test bitstream (standalone, not Zaxxon): JEDEC ID (0x9F) and 16 bytes
  of a test pattern at 0x300000 (READ 0x03), shown on the LEDs. Proves the
  `STARTUPE2` read path and the openFPGALoader offset write.
- E2. Zaxxon copy: a flash reader answering `wave_addr` / `wave_rd` / `wave_data` in
  place of `zaxxon_wave_rom`, full MRA samples. Read command and SPI rate chosen from
  E1 and the budget above.
- E3. Hardware comparison with the block RAM samples (section 3b).

E1 (2026-11-11): `exp/flash_test/` (`flash_test.vhd`, XDC from the
Digilent template, non-project `build_flash_test.tcl`), pattern `ZAXXON QSPI TEST`
(16 bytes). Build (agent): timing met (WNS +4.770 ns), 0 critical warnings. Hardware
test below. Two VM restarts (2026-11-11, 10:00 and 10:34: a host process took all CPU
time, VM stopped by the user) cleared `/tmp`: copy, E1 and E2 recreated in `~/tmp`.

E1 hardware (user, 2026-11-11): JEDEC ID C2 20 16, Macronix 32 Mbit (4 MB, MX25L32
family), pattern read back (5A, 41). The `STARTUPE2` read path and the
`openFPGALoader -f -o 0x300000` raw write work. Layout: bitstream below 0x1A0000,
samples 0x300000-0x3C369A, end of flash 0x400000.

E2 draft (2026-11-11, not built), in the copy:

- `rtl/basys3/zaxxon_wave_flash.vhd`, same ports as `zaxxon_wave_rom` plus
  `QspiDB`, `QspiCSn`, `ready`, `underrun`. A random flash read per `wave_rd` does
  not fit the 8 clocks before the core takes the data, so samples are buffered in one
  RAMB36, per sample (slot):
  - head: the first 128 bytes, read at start-up. A start or loop plays from the head
    while the ring refills from the head end.
  - ring: 128 bytes ahead of the player, refilled in 64-byte bursts when 64 bytes or
    fewer are left. Round robin over the 12 slots.
  - underrun (data not yet read): `wave_data` 0, `underrun` pulse.
- Flash: SCK = 24 MHz / 2 through `STARTUPE2`. Generic `QUAD`: false READ 0x03
  (default), true Quad Output Fast Read 0x6B with 8 dummy clocks (needs the quad
  enable bit). Worst case, 12 samples at 44.1 kHz: 1.06 MB/s. Single about 1.4 MB/s,
  quad about 4.5 MB/s.
- Generic `FLASH_BASE` (default 0x300000).
- Sample start / stop addresses copied from `snd_starts` / `snd_stops` (`zaxxon.vhd`).
- Wrapper: reader in place of `zaxxon_wave_rom`, QSPI ports, led15 = heads loaded,
  led14 = underrun seen (sticky). XDC: QSPI pin lines enabled. `.xpr`:
  `zaxxon_wave_flash.vhd` in place of `zaxxon_wave_rom.vhd`.
- `exp/make_sample_bin.py`: MRA index 2 to `exp/zaxxon_samples.bin` (800,410 bytes,
  same image in the Zaxxon, Super Zaxxon and Future Spy MRAs). Not committed.
- Checked: `xvhdl` analysis of the reader. Open: simulation, build, flash write,
  hardware test. `QUAD` false first: the quad enable bit of the Macronix
  part is not known.
- Build (agent, 2026-11-11, user: build without simulation): timing met (WNS +7.852 ns,
  WHS +0.056 ns), 0 critical warnings, 9,244 LUTs, 31.5 block RAM tiles, bitstream
  1,375,919 bytes (compressed). Hardware (user, 2026-11-11): works, full samples
  sound right. LED states (ready, underrun) not reported. E3 (comparison) open.
- Re-sync (2026-11-12): the fork moved to `.mem` ROM files (`rom_mem.v`) and an sw10
  test switch. New copy from the fork, E2 changes re-applied (reader, wrapper, `.xpr`,
  XDC). Previous copy kept as `~/tmp/zaxxon_sound_exp_e2v1/`. `zaxxon_wave.mem` and
  `zaxxon_wave_pkg.vhd` stay in the `.xpr`, unused. Not built.
- Hardware (user, 2026-11-12): led15 (ready) and led14 (underrun seen) always on.
  led14 is sticky and does not tell the cause. Agent inference, to be confirmed: one
  underrun per address jump (sample stop or non-head restart), inaudible.
- E2b (user, 2026-11-12: go): underrun split in the reader, `unr_starve` (address c
  or c + 2: playback reached the fill address) and `unr_jump` (other address).
  Saturating 16-bit counters, cleared by btnC, in hex on the 7-segment display: sw9
  down starvation, sw9 up jumps. led15 ready, led14 starvation, led13 jump. XDC: `seg`
  and `an` lines enabled. `make elab` of the copy passed. Build and test by the user.
- E2b hardware (user, 2026-11-12): after power-up led15, led14, led13 on, display
  starvation 0x0E85 (3,717, sw9 down), jumps 0x09AE (2,478, sw9 up). After btnC
  (counters and core reset): led14, led13 off, 0000, unchanged after a minute of
  play. No underrun in play: the flash reader keeps up. The power-up underruns come
  before the first btnC only. Cause not established (rings empty after the head load,
  or the core's state before its first reset).
- Proposed for the fork variant: core reset held until the reader's `ready` (heads
  loaded), so that power-up starts as a btnC reset does.

## 3e. ROMs from $readmemh files (user, 2026-11-11)

- Refactoring, as DK Jr (its section 3c): the ROM and sample contents from `$readmemh`
  files instead of generated VHDL constant tables. DK Jr synthesis stalled on 64 KB and
  96 KB constant tables. The latest Zaxxon build took 51 min (synthesis 47 min 30 s,
  parallel with a DK Jr build). User: change directly, no baseline measurement.
- `make_zaxxon_roms.sh`: one `<rom>.mem` per ROM (one hex byte per line) and
  `zaxxon_roms_pkg.vhd` with `ZAXXON_MOD` and `rom_depth` (no rom data).
- `make_zaxxon_samples.py`: the ADPCM codes to `zaxxon_wave.mem`, the package keeps the
  tables and `WAVE_CODES_LEN`.
- New `rtl/basys3/rom_mem.v` (copy of the DK Jr module): dual-port ROM, `$readmemh`.
  Used by `dpram_vivado.vhd` for instances with contents (the CPU ROM still held at
  20 KB) and by `zaxxon_wave_rom.vhd` for the codes (port b unused). RAM instances
  unchanged.
- `.xpr`: `rom_mem.v` and the 14 `.mem` files. Makefile dependencies, READMEs and the
  `zaxxon_rom_init` patch header updated.
- `make elab`, `make diffs`, `make check` passed.
- Build (user, 2026-11-11): about 22 min (was 51 min). Hardware: works as before.

## 3f. Test mode switch (user, 2026-11-11: sw10)

- sw12 (core input `service`, C100 bit 7) is the service coin: credits while up, up to
  90 (user test). MAME `zaxxon.cpp`: "NMI enters the test mode", from a separate service
  switch (`SERVICESW`, NMI on press). The core ties the T80 `NMI_n` to '1'.
- Core change (patch `zaxxon_test_nmi`): new input `test_nmi` (default '0') on
  `rtl/zaxxon.vhd`, `NMI_n => not test_nmi` (the T80 takes the falling edge of
  `NMI_n`). The MiSTer top leaves the port open: NMI stays inactive, no change there.
- Wrapper: sw10 through a 2-FF synchronizer and a debounce (level stable for 2^18
  clocks, about 11 ms at 24 MHz), to `test_nmi`. sw10 up enters the test mode.
- README rows for sw10 and the core change.

## 3g. Sample quality: per-sample dividers, interpolation (user, 2026-11-12)

- Evaluation (scratch script, `~/tmp/zaxxon_wavs/<nn>_interp.wav` for listening):
  dividers 1 for `20.wav` and `21.wav` (short, high-pitched alarms), linear
  interpolation between decoded values instead of holding each value for the divider.
  Codes 55,578 bytes (was 53,519), within the 57,344 bytes of the 14 block RAMs.
- SNR as played, against the original (best alignment, the interpolation delays by up
  to `WAVE_DIV` - 1 samples):

  | WAV | Now dB | New dB |
  |-----|--------|--------|
  | 00  |  8.8   | 11.0   |
  | 01  | 12.6   | 13.3   |
  | 02  | 21.4   | 23.5   |
  | 03  |  9.5   | 10.5   |
  | 04  | 21.6   | 23.9   |
  | 05  | 16.7   | 19.2   |
  | 08  |  5.3   |  5.8   |
  | 10  | 21.9   | 25.6   |
  | 11  | 24.5   | 27.3   |
  | 20  |  5.2   | 18.1   |
  | 21  |  6.9   | 21.1   |
  | 23  | 10.4   | 11.6   |

- Listening test (user): better. Implemented: `make_zaxxon_samples.py` `FULL_RATE`
  (divider 1 for 20.wav, 21.wav). `zaxxon_wave_rom.vhd` keeps the previous value per
  sample and outputs `prev + ((cur - prev) * F) >> 8`, `F` = 256 (phase + 1) /
  `WAVE_DIV` (table `FRAC`), in a fifth state: data ready within 5 clocks (the core
  takes it after 8).
- XSIM test (`~/tmp/zaxxon_wave_tb`, scratch): samples 0, 7, 9, 3000 reads each with
  repeated addresses, against the Python model: 9675 values, 0 mismatches.
  `make elab`, `make check` passed.

## 3h. Flash sample variant (user, 2026-11-12: go)

The QSPI experiment (3d) as a second build variant of the fork, next to the block RAM
samples (3b, 3g). User: a variant in this fork instead of a separate repository.

- Wrapper generic `FLASH_SAMPLES` (boolean, default false):
  - false: `zaxxon_wave_rom` (block RAM, ADPCM), as before. Flash chip select held
    high, data pins high impedance, 7-segment display blank.
  - true: `zaxxon_wave_flash` (new file `rtl/basys3/zaxxon_wave_flash.vhd`, from the
    experiment copy, comments cleaned), full MRA samples from the flash at 0x300000.
- Core reset held until the reader's `ready` (heads loaded), so that power-up starts
  as a btnC reset (3d, E2b: underruns only before the first btnC).
- Underrun counters (E2b) kept in the flash variant until a power-up test shows 0000:
  7-segment display, sw9 down starvation, sw9 up jumps, led15 ready, led14
  starvation, led13 jump.
- XDC: QSPI, `seg` and `an` lines enabled in both variants.
- `make_zaxxon_samples.py` also writes `rtl/roms/zaxxon_samples.bin` (MRA index 2,
  800,410 bytes, same image in the three sets).
- Makefile: `SAMPLES=bram|flash` (default bram). `build.tcl` takes the variant as a
  second argument and sets the generic on the fileset for the run (the tracked `.xpr`
  is restored afterwards). The bitstream is copied to
  `rtl/basys3/zaxxon_basys3_<SAMPLES>.bit`, so both variants can exist. `make load`
  loads the variant of `SAMPLES`. New target `flash-samples`: `openFPGALoader -b
  basys3 -f -o 0x300000 rtl/roms/zaxxon_samples.bin`. Refactoring: the bitstream
  path moves out of the runs directory for both variants (the runs directory holds
  only the last build).
- README: variant section and an explainer of user data in the configuration flash
  (`STARTUPE2`, CCLK, flash layout, offset write, read rate and buffering).
- Done (2026-11-12): files above, `.gitignore` (`rtl/basys3/*.bit`), patches
  regenerated (new `zaxxon_wave_flash.patch`). `make elab` passed for both variants
  (`GENERICS="FLASH_SAMPLES=true"`, new forks tool option, `forks/SPEC.md`), `make
  check` passed. `zaxxon_samples.bin` from `make roms` identical to the experiment
  image already in the flash. Build and hardware test by the user.
- Hardware (user, 2026-11-12): sounds good. After each programming: starvation
  0x1363 (4,963), jumps 0x0D31 (3,377), not increasing. After btnC always 0. The
  reset hold did not remove the power-up underruns.
- Cause (agent, from `rtl/zaxxon.vhd`, to be confirmed): `snd_addrs` and the 8255
  ports `port_a`/`port_b`/`port_c` have no initial value (0 in the FPGA) and are not
  cleared by `reset`. Port A = 0 sets `snd_continus` for samples 0, 1, 3, 4, 5, which
  then play from address 0 upward through the other samples' ranges, until the CPU
  first writes port A. About 8,340 reads (about 16 ms at 12 x 44.1 kHz). After btnC
  the ports keep the CPU's values, hence no underruns. Same in the MiSTer build (core
  behaviour), not a flash reader fault.
- User (2026-11-12): leave the core alone (a brief pop, only on the first start after
  programming). Removed: underrun counters, 7-segment display, led14/led13, sw9, the
  reader's `unr_jump`/`unr_starve` ports, the XDC `seg`/`an` lines. Kept: led15
  (heads loaded), reset hold. README: underrun and power-up pop described.
  `make elab` passed for both variants.
- Experiment copies in `~/tmp` (`zaxxon_sound_exp`, `zaxxon_sound_exp_e2v1`,
  `zaxxon_wave_tb`, `zaxxon_wavs`) deleted (user, 2026-11-12).

## 3i. Basys 3 files at the repository root (user, 2026-11-13)

User: move `rtl/basys3/` to `basys3/`, and `rtl/tools/`, `rtl/roms/` below it, so
`rtl/` holds only the upstream files and the core patches.

| Before                  | After                     |
|-------------------------|---------------------------|
| `rtl/basys3/`           | `basys3/`                 |
| `rtl/tools/`            | `basys3/tools/`           |
| `rtl/roms/` (generated) | `basys3/roms/`            |

- `machine.conf`: `B3_DIR=basys3` (forks tooling, `forks/SPEC.md` section 2).
- `.xpr`: core sources `$PPRDIR/../rtl/...`, ROM files `$PPRDIR/roms/...`.
- ROM scripts: `zaxxon.vhd` read from `$HERE/../../rtl/`. `roms/` and `releases/`
  keep their relative paths (`$HERE/../roms`, `$HERE/../../releases`).
- Makefile (`PRJ_DIR`, ROM paths, script path), `.gitignore`, both READMEs, the
  `dpram.vhd` comment of the `zaxxon_rom_init` patch.
- Patches: creation patches with the new paths, `make diffs`.
- Done (2026-11-13): files moved, stale Vivado outputs of `rtl/basys3/` removed (the
  two bitstreams kept). Project regenerated from metadata (`make project FORCE=1`),
  `.srcs` identical to before. All creation patches, `fork_gitignore`,
  `readme_basys3_section`, `zaxxon_rom_init` (`dpram.vhd` comment) and the project
  patches regenerated. `make roms`, `make check` (17 files under `basys3/` compared),
  `make elab` (both variants) passed. Congo Bongo and Dig Dug `make check` passed with
  the changed tooling. Build by the user.

## 3j. New sources in sources_1/new (user, 2026-11-13)

User: the files written for this port belong in `sources_1/new/`, beside the wrapper.

| Before                         | After                                       |
|--------------------------------|---------------------------------------------|
| `basys3/rom_mem.v`             | `basys3/zaxxon_basys3.srcs/sources_1/new/`  |
| `basys3/zaxxon_wave_rom.vhd`   | `basys3/zaxxon_basys3.srcs/sources_1/new/`  |
| `basys3/zaxxon_wave_flash.vhd` | `basys3/zaxxon_basys3.srcs/sources_1/new/`  |

- `machine.conf` `NEW_SRCS` (forks tooling, `forks/SPEC.md` section 5). Patches
  `basys3/<stem>_new.patch` replace `patches/zaxxon_rom_mem.patch`,
  `zaxxon_wave_rom.patch`, `zaxxon_wave_flash.patch`.
- `.xpr` paths `$PSRCDIR/sources_1/new/...`. Makefile: the three files are covered by
  the `.srcs` dependency.
- Same change: comments of both sample readers rewritten with more white space, the
  wrapper header `Source:` line dropped (no source top).
- Checks: `make check`, `make elab` (both variants).

## 3k. Pmod swap: joystick on JXADC, PmodAMP2 on JA (user, 2026-11-15)

User: reverse the Pmod headers of the MiSTer-devel ports (`forks/SPEC.md` section 2).

| Device    | Before                    | After                                         |
|-----------|---------------------------|-----------------------------------------------|
| Joystick  | JA 1/2/3/4/7, `JA` in     | JXADC 1/2/3/4/7 (J3/L3/M2/N2/K3), `JXADC` in  |
| PmodAMP2  | JXADC 1/2/4, `JXADC` out  | JA 1/2/4 (J1/L2/G2), `JA` out                 |

- Wrapper: port directions and widths swapped, joystick synchronizer reads `JXADC`,
  audio drives `JA(3 downto 0)`, header and comments updated.
- XDC: JA and JXADC sections rebuilt from the Digilent master, pull-ups on the
  joystick pins (JXADC).
- README: hardware line and IO table.
- Checks: `make check`, `make elab`. Build and hardware test by the user.

## 3l. Synthesis time: rom_mem.v on xpm_memory_dprom (user, 2026-11-16)

Synthesis of the block RAM variant took 23.6 min, 21 min of it in Cross Boundary and
Area Optimization. Experiments (synthesis only, `forks/tools/dev/synth.tcl` options,
copies in `~/tmp`):

| Run                                           | Cross boundary | Synthesis |
|-----------------------------------------------|----------------|-----------|
| Full design, as built                         | 21:57          | 23:33     |
| Full design, `flatten=none`                   | 37:01          | 38:27     |
| Core `zaxxon` alone, out of context           | 3:50           | 4:01      |
| `zaxxon_wave_rom` alone, out of context       | 20:12          | 20:29     |
| `zaxxon_wave_rom` alone, codes in XPM ROM     | 0:16           | 0:39      |
| Full design, sample codes in XPM (final)      | 4:09           | 4:49      |

- The flash variant (no `zaxxon_wave_rom`) built in about 7 min, the block RAM variant
  in about 26 min (user builds 2026-11-15).
- Cause: Vivado analyses the contents of an inferred ROM. The sample codes are 55 KB.
  `xpm_memory_*` with `MEMORY_OPTIMIZATION = "false"` maps the same `.mem` file to
  block RAM without that analysis (same 16 RAMB36E1).
- First change (all ROMs on `xpm_memory_dprom`, full design 1:39): rejected.
  Vivado 2020.2 crashes (segfault in block RAM generation) on an `xpm_memory_dprom`
  with port B unused (the sample reader). XPM rounds a 20 KB ROM up to 32 KB (CPU ROM
  8 RAMB36 instead of 5) and puts the small ROMs in block RAM (inferred: LUTs): 52
  block RAM tiles of 50 (49.5 before).
- Change (user, 2026-11-16): `rom_mem.v` keeps the inferred ROM by default. Parameter
  `XPM = 1` selects the XPM macro, `PORT_B = 1` `xpm_memory_dprom`, `PORT_B = 0`
  `xpm_memory_sprom` (q_b 0). Only the sample codes of `zaxxon_wave_rom` use it
  (`XPM => 1, PORT_B => 0`, 16 RAMB36 as inferred). The core ROMs stay inferred
  (about 4 min). Reads at or beyond `DEPTH` give 0 in both forms. Identical copy in
  DK Jr (its section 3h, inferred there).
- Final: synthesis 4:49 (was 23:33), 49.5 block RAM tiles, 4875 LUTs (as before).
  Checks: `make check`, `make elab` (both variants). Build and hardware test by the
  user.

## 3m. Shared Basys 3 shell (2026-11-19, forks/shell/SPEC.md step 3)

- `machine.conf` `B3_SHELL=1`, the `.xpr` lists
  `imports/basys3_shell/basys3_shell_pkg.vhd` and `basys3_shell.vhd`.
- `zaxxon_basys3.vhd` (432 to 316 lines): shell instance with `AUDIO_BITS => 16`,
  `AUDIO_SIGNED => true` (the wrapper's MSB inversion), `SYNC_HIGH => false` (core
  syncs active low), `LED_EXT => true` (led15: flash samples ready), colours by
  `expand6` (same bit replication).
- Kept in the top: the reset condition on the samples (`locked => pll_lock and
  wave_ready`, same reset as before), the sw10 test switch (synchronizer, debounce),
  sw12 service, sw11 flip, the sample readers and the QSPI pins.
- `basys3/README.md`: section "Board side".
- Checks: `make elab` (block RAM samples and `FLASH_SAMPLES=true`), `make check`
  passed. Build and hardware test by the user.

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
| 2026-11-11 | QSPI experiment (3d)         | E1, E2 work (user)           |
| 2026-11-11 | .mem ROM files (3e)          | elab passed, build by user   |
| 2026-11-11 | 3e build, hardware test      | 22 min, works (user)         |
| 2026-11-11 | sw12: service coin           | credits to 90 (user), README |
| 2026-11-11 | sw10 test mode (3f)          | elab, build by user          |
| 2026-11-12 | sw10 test mode, hardware     | works (user)                 |
| 2026-11-12 | sample interpolation (3g)    | sim, elab, build by user     |
| 2026-11-12 | 3g hardware test             | sounds great, kept (user)    |
| 2026-11-12 | flash variant (3h)           | elab both, build by user     |
| 2026-11-12 | 3h hardware, both variants   | works (user)                 |
| 2026-11-13 | basys3/ at repo root (3i)    | check, elab, build by user   |
| 2026-11-13 | comments, README spacing     | check, elab both             |
| 2026-11-13 | sources_1/new (3j)           | check, elab both             |
| 2026-11-13 | make erase-samples           | dry run, flash test by user  |
| 2026-11-15 | Pmod swap (3k)               | check, elab, build by user   |
| 2026-11-16 | sample ROM on XPM (3l)       | synth 4:49, check, elab      |
| 2026-11-18 | zaxxon, szaxxon, futspy bram | built, setup and hold met    |
| 2026-11-19 | 3 sets hardware              | all pass (user)              |
| 2026-11-19 | shared shell (3m)            | elab, check, build by user   |
| 2026-11-19 | shell build, hardware        | pass (user), setup/hold met  |
| 2026-11-19 | shared third-party (step 4)  | scanline fix, check passed   |
| 2026-11-19 | step 4 build, hardware       | pass (user), WNS 11.254, WHS |
|            | scanlines sw14               | 0.075                        |
| 2026-11-26 | FRAME option, sw14 inverted  | check, elab passed, build by |
|            | (shell SPEC 15, 16). Common  | user                         |
|            | build.tcl, Makefile maps     |                              |
|            | SAMPLES=flash to             |                              |
|            | FLASH_SAMPLES (refactor)     |                              |
| 2026-11-29 | SAMPLES=flash build,         | pass (user)                  |
|            | hardware                     |                              |
