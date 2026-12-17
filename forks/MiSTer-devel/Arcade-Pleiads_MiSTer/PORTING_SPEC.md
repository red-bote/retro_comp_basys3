# Pleiads Basys 3 port: porting specification

Status: ported, hardware pass (user, 2026-12-16).
Selected outside the shortlist of `../SURVEY.md` (user, 2026-12-16: clone after the
agent recommendation; Dar Phoenix core, one 11 MHz clock, local romset complete).

## 1. Upstream

- `MiSTer-devel/Arcade-Pleiads_MiSTer`, HEAD `5911ea8a049723c053a1564904cca21988ed8e2b`
  (2025-11-30), user clone `MiSTer-devel/Arcade-Pleiads_MiSTer` (branch `master`).
- Core: DarFPGA Phoenix (2016), MiSTer port Sorgelig (2017; 2019 renamed Pleiads).
  `files.qip`: `dpram`, `rtl/cpu` (`T8080se`, `T80se`, `T80s`, `T80a`, `T80`,
  `T80_*`), `palette_0`, `palette_1`, `phoenix_effect1-3`, `phoenix_music`,
  `phoenix_video`, `phoenix`, `gen_ram`.
- Line endings: CRLF in `rtl/dpram.vhd`, `palette_0.vhd`, `palette_1.vhd`,
  `.gitignore`, the top and `sys/`; the other `rtl` files, `README.txt`, `files.qip`
  LF.
- MiSTer top `Arcade-Pleiads.sv`: PLL 11 MHz (`clk_sys`, core `clk`), 22 MHz, 44 MHz
  (`arcade_video`, own `ce_pix` 44/8 = 5.5 MHz); `dip_switch = {status[12] cabinet,
  0, 0, 0, status[14:13] bonus, status[9:8] lives}` (menu, no MRA switches; default
  0: 3 lives, 3k/30k, upright); `flip_screen = status[7]` (menu, default off); inputs
  active high, players 1 and 2 ORed: left, right, fire, barrier, start 1/2, coin;
  `audio` 12 bit unsigned (`AUDIO_S = 0`); reset also during the download.
- MRA `releases/Pleiads (Tehkan).mra`: `pleiads.zip`, 12 parts, vertical (cw), no
  switches.
- License: no LICENSE file. Headers: Dar (Phoenix core), T80 (Wallner), gen_ram
  (syntiac).

## 2. Survey (agent reading, 2026-12-16)

### Clocks

| Source        | Upstream                                       | Rate          |
|---------------|------------------------------------------------|---------------|
| `clk`         | PLL                                            | 11 MHz        |
| pixel enable  | `hclk_i` toggled on the falling edge of `clk`  | 5.5 MHz       |
| CPU           | `T8080se` `CLKEN => '1'` (comment "fixme: use  | 11 MHz,       |
|               | it to make 5.5 MHz clock average"), `READY`    | gated by rdy  |
|               | from the video timing                          |               |
| sound         | effects 1-3, music on `clk`; RC/oscillator     | 11 MHz        |
|               | constants computed from `*_Fs = 11.0` MHz      |               |

All logic on `clk`. One process in `phoenix_video` uses `falling_edge(clk11)`
(`hclk_i`), read by rising-edge logic: half-cycle path, 45 ns at 11 MHz. The sound
constants require the 11 MHz clock.

### Memory map and download image (`phoenix.vhd`)

| Image range | Parts                       | Instance (`dpram`)         | Size  |
|-------------|-----------------------------|----------------------------|-------|
| 0000-3FFF   | ic47.r1 ... ic52.bin (8)    | `prog` (14 bit)            | 16 KB |
| 4000-47FF   | ic23.bin                    | `bkgnd_bit0` (11 bit)      | 2 KB  |
| 4800-4FFF   | ic24.bin                    | `bkgnd_bit1`               | 2 KB  |
| 5000-57FF   | ic39.bin                    | `frgnd_bit0`               | 2 KB  |
| 5800-5FFF   | ic40.bin                    | `frgnd_bit1`               | 2 KB  |

- `dpram`: Quartus `altsyncram`, address registered, output unregistered (one clock),
  port b read only; instances `work.dpram` without the `entity` keyword (Vivado
  error, as SilverLand).
- RAMs: `frgnd_ram`, `bkgnd_ram` `gen_ram` 2 KB each (bank per player).
- Palettes: `palette_0`, `palette_1` (128 x 3 bit, VHDL tables). They do not match
  the PROMs of the romset (`7611-5.26`, `7611-5.33`, not in the MRA): first entries
  `02 02 04 02 05 ...` against `02 04 04 06 04 ...`. Likely the Phoenix palettes
  (agent reading; `phoenix.zip` not local to compare).
- All 12 MRA CRCs present in `~/roms/pleiads.zip` (14 files, 25088 bytes).

### Block RAM estimate (50 tiles)

Program 4, graphics 2 (4 x 2 KB), RAMs 1, shell 2-4: 9-11 tiles.

### Video (`phoenix_video.vhd`)

- `hcnt` 160-511 (352 pixels) at 5.5 MHz: 15.625 kHz; `vcnt` 0-261: 59.6 Hz.
- `sync_hs` high `hcnt` 191-216, `sync_vs` high lines 230-236: active high.
- Colour 2-2-2 (`rgb_1` and `rgb_0` bits), black for `hcnt` < 192.
- Blanks: `video_hblank_bg` (MiSTer uses it), `video_vblank`.
- Vertical game (cw); the core's `flip_screen` input turns the picture 180 degrees
  (and the cocktail player 2 flip, DIP bit 7).

### Sound

Upstream sound modules are the Phoenix ones (effects 1-3, music). MAME Pleiads has its
own sound variant; the MiSTer core plays the Phoenix sounds. Output 12 bit unsigned
mix.

## 3. Plan

Decisions (user, 2026-12-16: "go for it": A-H as proposed).


- A. Clock: one MMCM, 100 MHz x 11 = VCO 1100 MHz; `clk_out1` 11 MHz (O0 100, core
  `clk`), `clk_out2` 22 MHz (O1 50, `clk_vid` = 4 x 5.5 MHz pixel rate). Exact, as
  MiSTer; the sound constants stay valid.
- B. No clock refactor: the falling-edge `hclk_i` process stays (half-cycle path at
  11 MHz, checked in the timing report). CPU `CLKEN => '1'` kept (MiSTer behaviour).
- C. ROM contents: `DERIVED=dpram.vhd:dpram_vivado.vhd` (SilverLand/TraverseUSA
  copy, generic `init_file`, ROM when set, port names checked against this `dpram`);
  core patch `pleiads_rom_init`: `init_file` generic on `dpram.vhd` (unused by the
  MiSTer build), names `pleiads_prog`, `_bg0`, `_bg1`, `_fg0`, `_fg1`, `entity`
  keyword on the instances. Files touched normalized to LF.
- D. Inputs: left/right (keyboard arrows, joystick), fire (Left Ctrl, Space, JA
  fire), barrier (joystick down, X key), start 1/2, coin; player 2 uses the player 1
  controls (as MiSTer, ORed). Autofire generic kept (upstream default on).
- E. DIP switches and flip: wrapper byte as the MiSTer `dip_switch`, default 0:
  sw0-1 lives (3, 4, 5, 6), sw2-3 bonus (3k/30k ... 6k/60k), sw7 cabinet (cocktail
  up); sw4-6 unused. sw8 `flip_screen` (up: on). Default off: cw game, picture faces
  the way of the other cw ports and of Mr. Jong with its flip default.
- F. Video: no rotation (monitor on its side). 2-2-2 widened by the shell `expand6`;
  syncs active high from the core, inverted in the wrapper for the shell (active
  low); `hblank_bg`, `vblank` as MiSTer.
- G. Palettes: upstream tables kept (MiSTer colours). Open item for the hardware
  test: colours against MAME Pleiads; a later change can build the palette from the
  romset PROMs (`make roms`), separate decision.
- H. Sound: upstream Phoenix modules, 12 bit unsigned into the shell. Fork files:
  `Makefile` (`SET ?= pleiads`), `LICENSE` (root, no upstream LICENSE, as
  SilverLand), `README.txt` section, `.gitignore` (normalized to LF) entries,
  `basys3/build.tcl`, `basys3/README.md`, `make_pleiads_roms.sh`/`.py`.

## 3a. Base port

- `machine.conf`: `CLK_MHZ=22`, `CLK2_MHZ=11`, `MMCM_D=1`, `MMCM_M=11`, `MMCM_O0=50`,
  `MMCM_O1=100`, `DERIVED=dpram.vhd:dpram_vivado.vhd`, `B3_COMMON="rom_mem.v"`,
  `B3_SHELL=1`.
- Core patch `pleiads_rom_init` (C): `init_file` on `dpram.vhd` (normalized to LF);
  names `pleiads_prog`, `_bg0`, `_bg1`, `_fg0`, `_fg1` with the `entity` keyword in
  `phoenix.vhd`.
- Core patch `vivado_palette_port` (found by `make elab`: VRFC 10-3599, "not all
  partial formals of 'data' have actual"): `palette_0`/`palette_1` outputs (8 bit)
  were associated as `data(2 downto 0)`; now full-width signals, bits 2-0 used.
  Applied after `pleiads_rom_init` (glob order, nearby hunks).
- `dpram_vivado.vhd`: SilverLand copy (same `dpram` ports), comment adapted.
- `make roms`: image 0x6000; `.mem` files prog 16 KB, bg0/bg1/fg0/fg1 2 KB; package
  `DIP_DEFAULT` x"00".
- Wrapper `pleiads_basys3.vhd` (SilverLand derived): `phoenix` on `clock_11`, `dn_*`
  tied 0, `flip_screen => sw(8)`, fire (JA fire, Left Ctrl, Space), barrier (down,
  X), syncs inverted for the shell, `hblank_bg`, shell `AUDIO_BITS` 12 unsigned,
  `SYS_MHZ` 11, `clk_vid` 22 MHz.
- XDC: SilverLand copy. `.xpr`: T80 files plus `T8080se` (not `T80se`, `T80s`,
  `T80a`), `gen_ram`, palettes, sound, video, `phoenix`, `dpram_vivado`, `rom_mem`.
- Fork files: `Makefile`, `LICENSE`, `README.txt` section, `.gitignore` (LF),
  `basys3/build.tcl`, `basys3/README.md`, `make_pleiads_roms.sh`/`.py`.
- Checks: `make roms`, `make elab`, `make audit` (no finding), `make diffs`, `make
  check` passed.

## 3b. Build 1 and hardware test

- Build 1 (user, 15:50): WNS 37.737 ns, WHS 0.070 ns; 2104 LUT, 1137 FF, 8 block RAM
  tiles, 3 DSP (`metrics.csv`). Block RAM below the 9-11 estimate (section 2).
- Hardware (user, 2026-12-16): "works, hardware pass".

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | survey, spec                 | decisions A-H to confirm     |
| 2026-12-16 | decisions (user)             | A-H                          |
| 2026-12-16 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-16 | build 1, hardware (user)     | timing met; pass             |
