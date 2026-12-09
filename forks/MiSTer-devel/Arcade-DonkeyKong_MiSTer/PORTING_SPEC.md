# Donkey Kong (MiSTer) Basys 3 port: porting specification

Status: base port works on hardware (user, 2026-11-19, section 3a). Open:
generated-clock constraints.

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-DonkeyKong_MiSTer>               |
| Commit     | `737a576b0b5510a71f0aea68a3d5b5560ed5d468` (2026-05-09)                  |
| ZIP_SHA256 | to fill (`make fetch`)                                                   |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-DonkeyKong.sv` is the MiSTer `emu`         |
| Romsets    | MAME sets of section 2.1, supplied by the user                           |

Fork: `MiSTer-devel/Arcade-DonkeyKong_MiSTer`, upstream `master` clone, unmodified.

## 2. Survey (2026-11-19)

- Core: Katsumi Degawa Donkey Kong core, Verilog, MiSTer port by Sorgelig (2018),
  extended for Radar Scope, DK Jr, DK 3 bootleg and Pest Place. T80, T48 / i8035
  sound CPU, `dpram.vhd` with Quartus `altsyncram`. Top `rtl/dkong_top.v`. Same
  lineage as the DK Jr port (gaz68 core), separate code.
- Machine selection: MRA mod byte (`ioctl` index 1) in `Arcade-DonkeyKong.sv`.

| Mod | Flag             | Core inputs                      | MRA in the repository     |
|-----|------------------|----------------------------------|---------------------------|
| 0   | Donkey Kong      | none                             | `Donkey Kong (US, Set 1)` |
| 1   | `mod_dkjr`       | `I_DKJR`                         | `unreleased/` only        |
| 2   | `mod_dk3`        | `I_DKJR`, `I_DK3B`               | none                      |
| 3   | `mod_radarscope` | `I_RADARSCP`                     | `Radar Scope (rev. D)`    |
| 4   | `mod_pestplace`  | `I_DKJR`, `I_PESTPLCE`, flip, 2P | none                      |

- Radar Scope: `rtl/radarscp_stars.v` (stars, radar grid, 2 KB grid ROM `U_3E` at
  download 0xF800), blue background level, `W_SW3` bit 6 forced. Rev. C MRA in the
  MiSTer alternatives (not in this repository).
- ROM loading at run time (`ioctl` index 0, `DL_ADDR` 16-bit, `DL_WR` for
  `ioctl_addr[23:16] == 0`):

| RAM            | Size          | Download address        | Content                  |
|----------------|---------------|-------------------------|--------------------------|
| `cpu_rom`      | 32 KB         | 0x0000-0x7FFF           | main CPU                 |
| `vid1`, `vid2` | 4 KB each     | 0x8000, 0x9000          | tiles                    |
| `obj1`-`obj4`  | 4 KB each     | 0xA000-0xDFFF           | sprites                  |
| `snd_rom`      | 4 KB          | 0xE000-0xEFFF           | i8035 program            |
| `col1`, `col2` | 512 B each    | 0xF000, 0xF200          | palette PROMs            |
| `col3`         | 256 x 4       | 0xF400                  | colour PROM              |
| `U_3E`         | 2 KB          | 0xF800-0xFFFF           | Radar Scope grid         |
| `wav_rom`      | 64 KB         | from 0xFF00, `[15:0]`   | DK samples (8-bit)       |

  The download regions overlap (`wav_rom` from 0xFF00, address bits 15:0 wrap). The
  ROM generator models the core's write decode per byte, last write wins (Pac-Man
  `make_pacman_roms.py` method).
- DK samples: inline hex in the MRA (40,960 bytes, 11,025 Hz, `dkong_wav_sound.sv`).
  No romset data. Radar Scope: 40,960 bytes of 00 in their place (no samples).
- Sound: OSD `status[6]` "Sound Effects: Sampled / Emulated". Emulated: DK walk
  sound and others from `rtl/mister-discrete/` (555 VCO, RC filters, logarithm, 746
  lines, multipliers). Radar Scope uses the DK sound board path without samples.
  A MiSTer forum post (2021) reports incomplete Radar Scope audio. Current state not
  checked.
- Clocks: MiSTer PLL 49.148 and 24.574 MHz. Core `I_CLK_24576M` = `clk_sys`, `clk_49`
  only for `ce_pix` of the MiSTer video path (not needed on the Basys 3). Logic-made
  clocks inside the core as DK Jr (`W_CLK_12288M` and others).
- Video: 4/4/4 RGB, syncs active low, 15 kHz, vertical (cw). Hblank delayed 8 pixels
  in the MiSTer top (`hbl` shift), as DK Jr.
- Audio: signed 16-bit (`AUDIO_S = 1`).
- DIP switches: MRA default `80` (`dkong`, `radarscp`), on `sw[0]`. Other sets: from
  their MRA (generated package).
- Hiscore and pause modules: MiSTer only, not ported.
- Block RAM estimate (RAMB36): `cpu_rom` 8, `wav_rom` 16 (10 held at 40,960 bytes),
  `vid` 2, `obj` 4, `snd_rom` 1, PROMs and grid 2, work and video RAMs about 4,
  T48 RAM, scan doubler 1-2: about 32 of 50 (to confirm in synthesis).
- Prior Basys 3 work (reference only, answer C): the DK Jr MiSTer port (same flow:
  `ROM_INIT`, derived `dpram_vivado.vhd`, `rom_mem.v`, generated-clock constraints,
  shell) and the pinballwizz DK port (`forks/pinballwizz/TangNano20K-DonkeyKong`,
  other core, VHDL).

### 2.1 Sets (MiSTer Distribution, 2026-11-19)

MRAs with `<rbf>donkeykong</rbf>` in `MiSTer-devel/Distribution_MiSTer` (`_Arcade/` and
`_alternatives/`). None has `<patch>` entries. Local: zip in `~/roms` (2026-11-19).

| Set         | Mod | Parent     | Samples | Local | Name                     |
|-------------|-----|------------|---------|-------|--------------------------|
| `dkong`     | 0   | `dkong`    | inline  | yes   | US, set 1 (default)      |
| `dkongo`    | 0   | `dkong`    | inline  | yes   | US, set 2                |
| `dkongj`    | 0   | `dkong`    | inline  | no    | Japan, set 1             |
| `dkongjo`   | 0   | `dkong`    | inline  | yes   | Japan, set 2             |
| `dkongjo1`  | 0   | `dkong`    | inline  | yes   | Japan, set 3             |
| `dkonghrd`  | 0   | `dkong`    | inline  | no    | hard kit                 |
| `dkong3b`   | 2   | `dkong3`   | none    | yes   | DK 3 bootleg             |
| `radarscp`  | 3   | `radarscp` | none    | yes   | Radar Scope rev. D       |
| `radarscpc` | 3   | `radarscp` | none    | no    | Radar Scope rev. C       |
| `pestplce`  | 4   | `mario`    | none    | yes   | Pest Place               |

Not ported (answer A): the hacks `dkongf` (Foundry), `dkongpe` (Pauline Edition) and
the 13 HBMame sets (`hbmame/dkong.zip`: `dkfreerun`, `dkong2m`, `dkongbcc`, `dkongex`,
`dkongp`, `dkongpac`, `dkongrev`, `dkpace`, `dkrainbow`, `dkrdemo`, `dktrainer`,
`kong2600`, `nadkong`).

Mod 1 (DK Jr): only `unreleased/Donkey Kong Junior.mra` in this repository. DK Jr has
its own port (`Arcade-DonkeyKongJunior_MiSTer`).

## 3. Plan

1. Tooling: `machine.conf` as DK Jr (`BOARD_TOP` empty, `SRC_DIR=rtl`, `B3_DIR=basys3`,
   `CLK_MHZ=24.576`, `DERIVED=dpram.vhd:dpram_vivado.vhd`, `NEW_SRCS="rom_mem.v"`,
   `B3_SHELL=1`).
2. ROMs at build time: core patch `ROM_INIT` (default 0, MiSTer unchanged), init files
   on the download RAMs. `make roms SET=<set>` (default `dkong`, all sets of section
   2.1) builds the MRA image (parts by CRC-32, inline samples, mod byte) and writes the
   init files and a package with the mod byte. One bitstream holds one set (Zaxxon
   method). The alternative MRAs are added to the fork's `releases/_alternatives/` from
   the Distribution (creation patches, as the DK Jr `dkongjrj_mra.patch`).
3. Mod flags from the generated package in place of the `ioctl` index 1 download.
4. Clocks: generated-clock constraints as DK Jr (true to source).
5. Sound: sampled and emulated (`mister-discrete`) both built, sw10 as the OSD option
   `status[6]` (`use_emulated_sfx`): down sampled, up emulated (user, 2026-11-19).
6. Port top `dkong_basys3.vhd` on the shared shell (`forks/shell/SPEC.md`): inputs,
   DIPs `x"80" xor sw(7:0)`, flip sw11, hblank delay, 4-bit colour to 6 bits
   (`expand6`), audio signed 16-bit.
7. Vivado fixes as found in elaboration and synthesis.

Answers (user, 2026-11-19):

- A. All available sets, amended: no hacks, the mainline variants only (Donkey Kong,
  DK 3 bootleg, Pest Place, Radar Scope), section 2.1. DK 3: the bootleg `dkong3b`
  on this core is enough (the original `dkong3` is another core). `dkonghrd` kept.
- B. Both sounds, sampled and emulated, with a switch.
- C. Start fresh from this repository. No code or data from the pinballwizz DK port.
- D. Generated-clock constraints. Clock enables remain for future consideration while
  no issues show.

## 3a. Base port (user, 2026-11-19: go for it)

- Fork branch `Port-to-Basys-3` (user). `machine.conf` as DK Jr, archive SHA-256
  recorded. Files `basys3/` at the repository root.
- ROMs: `make roms SET=<set>` (`basys3/tools/make_dkong_roms.sh`,
  `make_dkong_roms.py`). The MRA image is split into 13 ROM files `dkong_<rom>.mem`
  by a model of the core's download write decode (section 2, last write wins,
  unwritten bytes 0), plus `dkong_roms_pkg.vhd`: depth and width per ROM, `DKONG_MOD`
  (MRA index 1, default 00) and `DKONG_DIP` (MRA switches default, 00 without).
  Generated, not committed. Checked against `dkong.zip`: CPU, sound CPU, tiles,
  sprites and colour PROMs equal the romset files.
- Samples: `dkong_wav_sound.sv` reads 0x0000-0x4FCF only (walk, jump, foot), so
  `wav_rom` is held at 0x5000 bytes (5 RAMB36 in place of 16). Reads beyond give 0.
- Local romsets (2026-11-19): all sets of section 2.1 marked local generate.
  `radarscp.zip` in `~/roms` is the old MAME Radar Scope with the rev. C program ROMs
  (`trs2c5fc` ...): `SET=radarscpc ROMZIP=~/roms/radarscp.zip` builds rev. C. Rev. D
  needs a current MAME `radarscp.zip`. The user replaced it with the rev. D zip
  (2026-11-19 14:22), `SET=radarscp` built from it.
- Core patch `dkong_rom_init`: parameter `ROM_INIT` on `dkong_top`, passed to
  `dkong_obj`, `dkong_vram`, `dkong_col_pal`, `radarscp_stars`, `init_file` on their
  ROM dprams (`"none"` without), `dpram.vhd` declares `init_file` (unused).
- Core patch `vivado_rom_ports`: `enable_a` 1 on the 10 ROM dprams (DK Jr section
  3d: Vivado ties an open VHDL input of a Verilog instance to 0), and the 8-bit colour
  PROM addresses on the 9-bit ports of `col1`, `col2` with an explicit 0 upper bit
  (VRFC 10-8389 warning, Quartus extends with 0, the ROM generator assumes it). One
  patch: separate enable and width patches overlap in `dkong_col_pal.v` (the tools
  require non-overlapping patches per file).
- Core patch `vivado_port_names` (elaboration errors): open connections to ports that
  do not exist, `.I_DB()` on `dkong_obj` in `dkong_top.v` (VRFC 10-3180) and
  `.p2_low_imp_o()` on `t48_core` in `i8035ip.v` (VRFC 10-8333, the T48 has
  `p2l_low_imp_o`, `p2h_low_imp_o`). Removed.
- Port top `dkong_basys3.vhd`: `cpu_rom`, `snd_rom`, `wav_rom` (in the MiSTer top
  `Arcade-DonkeyKong.sv`) as `dpram` with `init_file`, mod flags from `DKONG_MOD` as
  the MiSTer top decodes them, DIPs `DKONG_DIP xor sw(7:0)`, sw10
  `use_emulated_sfx`, sw11 flip, player 2 = player 1, hblank 8-pixel delay, 4/4/4
  colour to 6 bits, signed 16-bit audio, download, pause and hiscore ports tied off.
- Derived `dpram_vivado.vhd`: DK Jr copy, package `dkong_roms_pkg`. `rom_mem.v`: DK Jr
  copy (unchanged).
- XDC: DK Jr XDC (same ports). Generated-clock constraints after the first routed
  build (answer D).
- `.xpr`: sources of `files.qip` without the MiSTer-only files (`Arcade-DonkeyKong.sv`,
  `pause.v`, `hiscore.v`, `rtl/dpram.vhd`, `pll`), T48 and T80 files as their `.qip`
  lists (`T80pa` the only T80 top used), shell and third-party imports, ROM files.
- Fork files as creation patches: `Makefile`, `LICENSE`, `basys3/README.md`,
  `build.tcl` (DK Jr copy), ROM tools, alternative MRAs (`dkong_alt_mra`, from
  MRA-Alternatives_MiSTer `c3d03770`). Changed: `.gitignore`, `README.txt` (CRLF kept
  as shipped).
- `make elab` passed (no width warnings left, remaining warnings: unconnected
  outputs and unused inputs as upstream), `make diffs` wrote the wrapper, XDC,
  `.xpr`, `dpram_vivado` and `rom_mem` patches, `make check` passed (2026-11-19).
- Build 1 (user, 2026-11-19): synthesis failed, Synth 8-1873 (declarations in an
  unnamed block) in `dkong_adec.v`, as DK Jr. `make elab` (xvlog) accepts them. In the
  `.xpr`, `dkong_adec.v` and `dkong_dma.v` (same pattern) are SystemVerilog, no core
  change. `make diffs`, `make check` passed.
- Build 2 (user): synthesis failed, Synth 8-509 in `T80.vhd` (`ioq and x"7"`, 9 and 4
  bits). Core patch `t80_vector_widths`: mask padded to 9 bits, as Scramble and
  Zaxxon. The T80 entity keyword fix of those ports is not needed here (no instance
  without `entity`). `make check` passed.
- Synthesis check (user: run it first, `tools/dev/synth.tcl` on a copy in `/tmp`,
  2 threads): Synth 8-659 in `mister-discrete/dk_walk.sv`, the signed unpacked array
  `mixer_input` on the unsigned array port `inputs` of `resistive_two_way_mixer`.
  Core patch `vivado_mixer_type`: `mixer_input` unsigned, the type the mixer reads in
  both tools. Second run: synthesis passed in 194 s, 4,239 LUTs, 1,514 registers,
  28.5 of 50 block RAM tiles, 11 DSPs (`dkong` set).
- Synthesis warning to watch: Synth 8-6090 in `dkong_wav_sound.sv` (`status0` written
  by blocking and non-blocking assignments, "entire logic could be removed"). No
  register of the sample player is reported removed. Hardware test: sampled walk,
  jump and foot sounds (sw10 down).
- Sampled walk (user, 2026-11-20): two step sounds where the pinballwizz port gives
  three. Cause: `dkong_wav_sound.sv` has one channel, and a walk trigger during a
  playing walk (about 182 ms) is ignored. The ROM holds all three walk samples
  (0x0000, 0x0800, 0x4800). The pinballwizz fix (three-channel player) is excluded by
  answer C. Decision (user, 2026-11-20): no change, sw10 up (emulated) for the walk.
  Documented in `basys3/README.md` (Sound).
- Builds (user, 2026-11-19): bitstreams of `dkong`, `radarscp`, `pestplce`, `dkong3b`.
  Last run (`dkong3b`): WNS 12.005 ns, WHS 0.024 ns, 4,091 LUTs, 1,469 registers, 21
  block RAM tiles, 11 DSPs. Logic-made clocks unconstrained (e.g. 8 register clock
  pins on `dkong/hv/H_CNT_r_reg[0]`, 50 pins without maximum delay).
- Hardware (user, 2026-11-19): works as advertised.
- Open: generated-clock constraints (answer D).

## 3b. High scores in the flash (2026-11-20, `docs/hiscore-flash.md`)

Second port of the high score saving (user, 2026-11-20), as Pac-Man:

- Wrapper: `hiscore.v` (rtl, MiSTer parameters of the Donkey Kong top: 16-bit
  address, 8 config entries) and `hiscore_flash` (new source, `NEW_SRCS`, same
  file as Pac-Man). Core `paused` and `hs_*` connected (`hs_access` = read or
  write), core reset held during the start-up read. QSPI ports, shell `LED_EXT`:
  led15 flash write, led14 restored. Slot 1 (0x3E2000).
- `make_dkong_roms.py`: MRA index 3 config bytes, `nvram` size and a game ID
  (CRC-32 of the MRA setname) into `dkong_roms_pkg`.

  | Sets                         | Config | Save      |
  |------------------------------|--------|-----------|
  | dkong, dkongo, dkongj,       | 80     | 179       |
  | dkongjo, dkongjo1, dkonghrd  |        |           |
  | radarscp, radarscpc          | 80     | 171       |
  | dkong3b                      | empty  | 0 (none)  |
  | pestplce                     | none   | 0 (none)  |

  Without a config the flash is unused (`gen_no_hs`), as on MiSTer (no high score
  menu). Elab passed with dkong and dkong3b.
- XDC: QSPI pins enabled. Makefile: `erase-hiscores` (slot 1 only).
- README: high scores section, LEDs, `erase-hiscores`.
- Hardware (user, 2026-11-23): save not reliable, sometimes saved, sometimes not.
  High score work on hold (user). Code kept as committed (fork `2d60c1c`, user,
  2026-11-23).

## 3c. Clock enable survey (2026-12-09, read only, user request)

Scope: answer D revisited after DK Jr 3o (stages 1 to 3, hardware pass 2026-12-09).
Sources: upstream `737a576` (fork tree `~/Documents/retro_comp_fpga/MiSTer-devel/
Arcade-DonkeyKong_MiSTer`, fresh clone, branch `Port-to-Basys-3` at upstream, earlier
fork commits such as `2d60c1c` not in it) and the meta patches. No build, no edit.

Upstream state: slingshot's 2020 conversion (`dkong_top.v` header) already covers most
of DK Jr stage 3 and part of stages 1 and 2.

- Already on `I_CLK_24576M` with enables: T80 (`CEN_p`/`CEN_n` from `H_CNT[1:0]`),
  all RAMs, sprite DMA, `adec`, `hv_count` (12.288 MHz as register `H_CNT_r[0]`, used
  as data and enable), T48 (`I_CLK_EN`), sound ALE (edge detect), `vram` 2N, 4P/4N and
  colour output, `col_pal` RAMs and 1EF data, sprite 6N, 6M, 7H, 6K, 8CD/8EF, VFC, 6H
  latch (register plus bypass mux), `radarscp_stars` (non-`SIM` branch).
- Different from DK Jr: newer `rtl/T80` (no `T80as` `CLK_F` change needed),
  `dkong_soundboard.sv`, `dkong_wav_sound.sv`, `mister-discrete/`, `dkongjr_dac.sv`,
  `dkongjr_iir_filter.v`, `radarscp_stars.v`. DK Jr patches do not apply as is
  (`diff -w` against DK Jr `162b087`: obj 246 lines, top 822, vram 148, col_pal 101).

Clock sinks left (upstream line numbers):

| File:line               | Register            | Clock                          | Kind        |
|-------------------------|---------------------|--------------------------------|-------------|
| `dkong_obj.v:171`       | 8H (8 bits)         | `W_5F2_Q[0]`                   | data clock  |
| `dkong_obj.v:174`       | 6J (8 bits)         | `W_5F2_Q[2]`                   | data clock  |
| `dkong_obj.v:191`       | 8N (`logic_74xx109`)| `W_5F2_Q[0]`                   | data clock  |
| `dkong_obj.v:132`       | 4L                  | `CLK_4L` (negedge 24M reg)     | data clock  |
| `dkong_obj.v:141`       | 5L counter          | `CLK_5L` (combinational:       | gated clock |
|                         |                     | `CLK_12M`, `H_CNT[9]`, 4L, 6L) |             |
| `dkong_obj.v:278`       | 3E counter          | `CLK_3E` (reg, from `CLK_12M`) | data clock  |
| `dkong_top.v:586`       | whole soundboard    | `W_CLK_24576M & ~paused`       | gated clock |
|                         | (T48, wav, DAC,     | (live with high-score config,  |             |
|                         | discrete, filter)   | `hs_pause`, 3b)                |             |

- `W_5F2_Q` is a negedge-24M register of the 74139 decode of `H_CNT[3:0]`. The 8 clock
  pins on `H_CNT_r_reg[0]` in the 3a build report match 8H.
- Same set as DK Jr stage 1 (8H, 6J, 8N, 4L, 5L, 3E). DK Jr's garbled sprites came
  from these paths, so DK carries the same risk (no fault seen on DK hardware).
- Soundboard gated clock: a LUT on the clock path of the sound CPU and the sample and
  discrete logic. Not in DK Jr (no such gate there). Conversion: `paused` as a clock
  enable on the soundboard processes (or a `BUFGCE`), equivalent behaviour (sound
  stops while paused).
- Not clocks, kept: asynchronous clears and presets from registered signals
  (`vram` 2K1/2K2 `H_CNT[9]`, `adec` `I_VBLK_n` and `W_5H_Q[4]`, obj 4L/5L
  `H_CNT[9]`). Timed by Vivado as recovery/removal.
- `col_pal` 1EF: asynchronous self-reset `I_CMPBLKn | W_1EF_Q[0]` from its own
  output, a combinational reset loop. DK Jr stage 2 made it a synchronous clear.
  Candidate for the same change.
- Negedge-24M registers (`obj` `W_5B`, `W_5F2_Q`, `CLK_4L`, `W_HD`, `adec` 7F2):
  same clock, half-cycle paths, timed. No change needed.

Proposed stages (as DK Jr 3o, each: elab, diffs, check, build, timing, hardware):

| Stage | Scope                                              | Parameter            |
|-------|----------------------------------------------------|----------------------|
| 1     | sprite: 8H, 6J, 8N, 4L, 5L, 3E on `CLK_24M` with   | none (as DK Jr       |
|       | enables (`dkong_obj.v`, `dkong_logic.v` 74109 use) | stage 1)             |
| 2     | 1EF synchronous clear (`dkong_col_pal.v`)          | none                 |
| 3     | soundboard on `W_CLK_24576M` with `~paused` enable | open: `CLK_CE` or    |
|       | (`dkong_top.v`, `dkong_soundboard.sv` and its      | unconditional        |
|       | submodules)                                        |                      |

- Stages 1 and 2 small, could be one stage. Stage 3 touches MiSTer-only modules
  (`mister-discrete/`), so the MiSTer build check (`make quartus`) applies.
- Prerequisite: port the fork tree (`make port`), it holds upstream only.

Open (user):

- E. Proceed with the conversion? Stage split as above, or 1 and 2 together?
- F. Stage 3: unconditional (MiSTer also gets the enable) or behind `CLK_CE`?
- G. High-score flash (3b, on hold): keep as is in the port (`hs_pause` live)?

Answers (user, 2026-12-09):

- E. Yes, proceed.
- F. Behind `CLK_CE` (default 0: MiSTer gated clock unchanged). "We can't test on
  MiSTer, all I can do is try not to break their build." MiSTer check: `make quartus`.
- G. Yes, keep the high-score flash as is.
- Split: stage 1 sprites and 1EF, stage 2 soundboard.
- Port (user pass, 2026-12-09): `make port` on the fork tree, `make check` passed.
  Not committed.
- Sprite and 1EF changes: behind `CLK_CE` (user "yes", 2026-12-09, rule in
  `forks/SPEC.md` section 1, core files).
- Baseline (user `make load`, 2026-12-09, ported tree, dkong, before any conversion):
  hardware "looks good with no apparent issues". Timing: WNS 12.196 ns, WHS 0.027 ns,
  all met. `check_timing`: `no_clock` 48, unconstrained internal endpoints 50 (the
  sprite data clocks). Global clocks: `g0` MMCM 7158 loads, `g1` BUFG on
  `dkongn_0_3232` (LUT-made, 740 clock loads, Vivado propagates `clk_out1` through
  the LUT: the soundboard gated clock `W_CLK_24576M & ~paused`), `g2` MMCM feedback.
- Decision (user, 2026-12-09): no conversion for now, the baseline works on hardware
  ("will be interesting to see if DK actually does break in the future"). Stages 1
  and 2 stay planned; revisit if a build shows glitches.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-19 | survey, draft spec           | open questions to the user   |
| 2026-11-19 | answers A-D, sets (2.1)      | plan agreed                  |
| 2026-11-19 | A amended (no hacks), sw10   | 10 sets, base port next      |
| 2026-11-19 | base port files (3a)         | elab, diffs, check next      |
| 2026-11-19 | elab fixes, diffs, check     | passed, build by user        |
| 2026-11-19 | build 1: Synth 8-1873        | 2 files as SV, check passed  |
| 2026-11-19 | build 2: Synth 8-509 (T80)   | patch, check passed          |
| 2026-11-19 | synth check: Synth 8-659     | patch, synthesis passed      |
| 2026-11-19 | builds, hardware (4 sets)    | pass (user), timing met      |
| 2026-11-20 | high scores (3b)             | elab, check passed           |
| 2026-11-20 | sampled walk drops steps     | no change, sw10 up (user)    |
| 2026-11-23 | high scores, hardware        | not reliable, on hold (user) |
| 2026-12-01 | JB logic analyzer port       | prepared, dropped (user)     |
| 2026-12-09 | clock enable survey (3c)     | 7 sinks, questions E-G       |
