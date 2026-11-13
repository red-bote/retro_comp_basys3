# Donkey Kong Junior (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a), 8-bit samples (section 3b), ROMs from $readmemh files
(section 3c), ROM enables (section 3d). Works on hardware (user, 2026-11-11). Open:
generated-clock constraints, READMEs.

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-DonkeyKongJunior_MiSTer>         |
| Commit     | `162b08701603f0019b20e453c0381092d2c2ab61` (2026-05-09)                  |
| ZIP_SHA256 | `ee7f04b928a54f20b133bccb6e45258e5325b8f6d4a0cb57408799f68ac92e0f`       |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-DonkeyKongJunior.sv` is the MiSTer `emu`   |
| Romsets    | `dkongjr.zip` (MAME, local in `~/roms`), other DK Jr sets local          |

## 2. Survey (2026-11-10, user clone)

- Core: the gaz68 MiSTer core (2019), from the Katsumi Degawa Donkey Kong core,
  Verilog, T80 (`t80asd_ip`), T48 / i8035 sound CPU (`t48_ip`), `dpram.vhd` with
  Quartus `altsyncram`. Top `rtl/dkongjr_top.v`.
- Existing related port: `pinballwiz/TangNano20K-DonkeyKongJr` is a Basys 3 port of the
  same core lineage (Tang Nano 20K port by pinballwiz), with clock-enable conversion
  (its spec section 2.8) and 8-bit samples (`ROMWAV.vhd`, 49,152 bytes).
- Clocking: one 24.576 MHz input `I_CLK_24576M` (MiSTer PLL). Inside the core,
  logic-made clocks: `W_CLK_12288M` (12.288 MHz) and its inverse on RAM ports, `CLK_12M`,
  `CLK_6M`, `CLK_4PN`, `V_CLK`, `O_CLK`, bits of `I_H_CNT`, `W_VBLK`, `I8035_ALE` and
  counter bits used as clocks (about 20 clock nets).
- ROM loading: at run time (`dn_addr` 19-bit, `ioctl` index 0) into `dkongjr_rom`:
  - `roms`: `dpram #(16)`, 64 KB, CPU, sound CPU, graphics and PROMs. MRA image
    0x00000-0x0FFFF (18 parts and 3,328 bytes of 00), CPU address map remapped in
    `dkongjr_rom.v`.
  - `wav_rom`: `dpram #(16, 16)`, 64K x 16. The samples are inline hex in the MRA
    (index 0 after 0x10000): 98,304 bytes, 49,152 16-bit samples. No romset data.
- Block RAM estimate: `roms` 16 RAMB36, `wav_rom` 22 (16-bit, held at 49,152 words) or
  11 (8-bit), video and object RAMs, T48 RAM, scan doubler: about 45 of 50 with 16-bit
  samples, about 34 with 8-bit samples (the pinballwiz port: 33).
- MRA DIP switches: default `80` (lives, bonus, coinage, cabinet: bit 7 = upright).
- Inputs: active low into the core (`I_U1` ... `I_J1`, `I_S1`, `I_S2`, `I_C1`), player
  2, sound filter `I_SF` (OSD `status[6]`), analog volume `I_ANLG_VOL` (OSD
  `status[16:13]`), flip, H/V offsets.
- Audio: signed 16-bit (`AUDIO_S = 1`).
- Video: 3/3/2 colour, syncs active low, 15 kHz, picture sideways.

## 3. Plan

1. Tooling: `machine.conf` with `BOARD_TOP` empty, `SRC_DIR=rtl`, project in
   `rtl/basys3/`, MMCM 24.576 MHz (as the pinballwiz port, `CLK_MHZ=24.576`).
2. ROMs at build time: core patch, parameter `ROM_INIT` (default 0, MiSTer unchanged)
   with init files on `roms` and `wav_rom`. `make roms` builds the MRA image from
   `dkongjr.zip` (parts by CRC-32, as Congo Bongo) plus the inline samples and writes
   the init data. Derived `dpram_vivado.vhd` (inferable, from the `altsyncram` copy).
3. Clocks, true to source: generated-clock constraints in the XDC for the logic-made
   clocks, as Naughty Boy. Clock-enable conversion to the backlog.
4. Wrapper `dkongjr_basys3.vhd`: keyboard, buttons, JA joystick, DIPs on sw0-7
   (default `80` xor switches), flip sw11, PmodAMP2 (signed 16-bit), MiST scan doubler
   with the scanline fix (Congo Bongo section 3b), filter and volume at the MiSTer
   defaults.
5. Vivado fixes as found in elaboration and synthesis.

Open questions (user):

- A. Port this MiSTer core next to the existing pinballwiz DK Jr port?
- B. Samples: 16-bit as MiSTer (about 45 of 50 block RAM) or 8-bit (about 34)?
- C. Clocks: generated-clock constraints (true to source) or the clock-enable
  conversion of the pinballwiz port?

Answers (user, 2026-11-10):

- A. Start fresh from this repository and assess its condition. No code or data from
  the pinballwiz DK Jr port is reused. User question: delete the pinballwiz fork to
  rule out reuse? Agent: not needed (pending user).
- C. Generated-clock constraints.
- B. Build time: fewer block RAM tiles shorten the build only slightly (estimate, not
  measured). 16-bit samples (user, 2026-11-10: go for it).

## 3a. Base port (user, 2026-11-10: go for it)

- `machine.conf`: `BOARD_TOP` empty, `CLK_MHZ=24.576`,
  `DERIVED=dpram.vhd:dpram_vivado.vhd`.
  Third-party imports as Congo Bongo, with the scan doubler scanline fix
  (`basys3/mist_scandoubler_new.patch`).
- ROMs: `make roms` (`rtl/tools/make_dkongjr_roms.sh`, `make_dkongjr_roms.py`) builds
  the MRA image (163,840 bytes: ROM parts by CRC-32, samples inline) and writes
  `rtl/roms/dkongjr_roms_pkg.vhd` (`dkongjr_rom` 64 KB, `dkongjr_wav` 49,152 16-bit
  words). Generated, not committed.
- Core patch `dkongjr_rom_init`: parameter `ROM_INIT` (default 0) on `dkongjr_top` and
  `dkongjr_rom`, `init_file` on the `roms` and `wav_rom` dprams (`"none"` without),
  `dpram.vhd` declares `init_file` (unused).
- Core patch `vivado_port_widths`: 17-bit `W_ADDRB` to the 16-bit dpram port b, cut
  to 16 bits (XSIM 43-4430, Quartus truncates).
- Derived `dpram_vivado.vhd`: inferable RAM in place of `altsyncram` (registered
  address, clock enables, new data on write). Instances with contents are read-only
  ROMs: the 64 KB ROM as a true dual-port RAM was rejected (Synth 8-2914), and the
  Basys 3 never writes them. Samples held at 49,152 words.
- `.xpr`: `dkongjr_dma.v`, `dkongjr_vram.v` as SystemVerilog (declarations in unnamed
  blocks, Synth 8-1873). No core change.
- Wrapper `dkongjr_basys3.vhd` (from the Congo Bongo wrapper): component declaration
  for the Verilog core (VHDL entity instantiation of a Verilog module failed,
  Synth 8-2784), inputs active low, player 2 = player 1, DIPs `x"80" xor sw(7:0)`,
  flip sw11, filter on and volume 70 % (OSD defaults), hblank delayed 8 pixels as
  the MiSTer top, audio signed 16-bit to offset binary.
- XDC: Congo Bongo XDC patch so far. Generated-clock constraints after the first
  routed build.
- Build 4 (2026-11-10): stopped without result, the VM paused overnight (`.xpr` Path
  restored with `normalize_xpr.sh`). Build 5 (2026-11-11) also did not finish:
  synthesis reached the XDC constraints (about 1.5 min), then the run ended without a
  result. User (2026-11-11): stop running the build.
- State saved: `make diffs` (wrapper, XDC, `.xpr`, `dpram_vivado` and scan doubler
  patches), `make check` passed. Open: cause of the stalled builds (VM CPU starvation
  in the kernel log, 64 KB and 96 KB ROM constants in synthesis), generated-clock
  constraints, hardware test, READMEs.

## 3b. 8-bit samples (user, 2026-11-11)

- User: try again with 8-bit samples, the user runs `make bitstream`.
- `make roms SAMPLE_BITS=8` (default, `16` keeps all bits): the generator keeps the top
  8 bits of each 16-bit sample. The package element width follows (`rom_t` 8 bits,
  package 0.86 MB, was 1.09 MB).
- `dpram_vivado.vhd`: a ROM narrower than its port is stored at its width (49,152 x 8)
  and read as the top bits of the 16-bit word, low byte 0. The sign is kept, the core
  multiplies the sample by the volume (`dkongjr_wav_sound.v`). No core change.
- Block RAM estimate: samples 11 RAMB36 (was 22).
- `make elab`, `make diffs`, `make check` passed. Stale run directory removed.

## 3c. Synthesis stall: ROMs from $readmemh files (2026-11-11)

- User build with 8-bit samples locked the VM, killed by the user.
- Capped test (user: run in `~/tmp`): synthesis only on a copy in `~/tmp/dkjr_synth`,
  `systemd-run --user --scope -p MemoryMax=12G -p MemorySwapMax=0`, 2 threads in one
  process (`tools/dev/synth.tcl` optional `<threads>` argument, added), 75 min limit.
  Result: peak memory 4.3 GB, "RTL Optimization Phase 2" 67 min on one core, limit
  reached in "Cross Boundary and Area Optimization". The two ROMs appear as
  "ROMs := 2" without block RAM mapping: the VHDL constant tables (64K and 48K
  entries) are the likely cause. The VM lock-up: CPU starvation (4 jobs and helpers).
- Change (user, 2026-11-11): the ROMs from `$readmemh` files, as Kangaroo.
  - `make_dkongjr_roms.py` writes `dkongjr_rom.mem`, `dkongjr_wav.mem` (one hex word
    per line) and `dkongjr_roms_pkg.vhd` with only `rom_depth` and `rom_width` (no rom
    data).
  - New `rtl/basys3/rom_mem.v`: dual-port ROM, registered address, clock enables,
    `$readmemh(MEM_FILE)` (`FILE` is a VHDL reserved word).
  - `dpram_vivado.vhd`: instances with contents instantiate `rom_mem` (component),
    narrow ROMs padded to the port width. RAMs keep the full address range.
  - `.xpr`: `rom_mem.v` and the two `.mem` files (data files, as Kangaroo).
- `make elab` passed. Capped synthesis test repeated: synthesis complete in about
  18 min (2 threads), peak memory 4.3 GB, LUTs 2645, block RAM 39 of 50 (RAMB36 34,
  RAMB18 10). The ROMs map to block RAM.
- The killed user build had left the `.xpr` Path absolute and a run directory:
  `normalize_xpr.sh`, run directory removed. `make diffs`, `make check` passed.
- Next: `make bitstream` by the user. If the full build overloads the VM again, a
  thread limit in `build.tcl` (refactoring candidate for all forks).

## 3d. White screen (2026-11-11)

- First bitstream (user build): timing summary WNS +15.735 ns, LUTs 2582, block RAM
  39 of 50, 917 `no_clock` endpoints (logic-made clocks, not constrained yet).
- Hardware (user): white screen with scanlines, nothing else.
- Cause (synthesis log, Synth 8-7071): the ROM instances `roms` and `wav_rom`
  (`dkongjr_rom.v`) leave `enable_a` / `enable_b` of `dpram` unconnected. Quartus
  applies the VHDL default '1', Vivado ties an unconnected VHDL input of a Verilog
  instance to 0 (as Kangaroo `WAIT_n`, section 3b there). The ROMs never output data.
  The `$readmemh` files were read (Synth 8-3876). Other open `enable_b` ports belong
  to RAMs whose port B is unused. `sprite_dma` `I_RSTn` open but unused.
- Fix: core patch `vivado_rom_enables`, `enable_a` and `enable_b` connected to 1 on
  both ROMs (MiSTer unchanged). `make check` passed. Rebuild by the user.
- Build (user, 2026-11-11): 25 min (synthesis 23 min 24 s, implementation about
  1 min), timing summary WNS +15.770 ns, WHS +0.122 ns, LUTs 2593, block RAM 39 of 50.
- Hardware (user): everything works as advertised.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-10 | survey, spec, plan           | approved (user)              |
| 2026-11-11 | base port (3a), build        | not finished, on hold (user) |
| 2026-11-11 | 8-bit samples (3b)           | elab passed, build by user   |
| 2026-11-11 | ROMs from .mem files (3c)    | synthesis 18 min, BRAM 39/50 |
| 2026-11-11 | hardware test                | white screen (user)          |
| 2026-11-11 | ROM enables (3d), build      | bitstream, 25 min            |
| 2026-11-11 | hardware test                | works (user)                 |
