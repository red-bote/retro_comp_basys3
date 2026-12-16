# 10YardFight (MiSTer) Basys 3 port: porting specification

Status: ported, hardware pass (`10yard`, user, 2026-12-16: "works as advertised").
Romsets `10yard.zip`, `10yardj.zip`, `10yard85.zip`, `vs10yard.zip` in `ROMDIR`.

Selected outside the shortlist of `forks/MiSTer-devel/SURVEY.md` 7.3 (user,
2026-12-16: "might as well go with 10-yard"): Irem M58, derived from the Irem M62
core of the IremM62 port (Z80, 6803 sound board, 2 AY, 2 MSM5205).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-10YardFight_MiSTer>              |
| Commit     | `a6537b7de1a617a67948c395bbe948255d923f3b` (2026-10-27)                  |
| SRC_DIR    | `rtl`; root file `Arcade-10YardFight.sv` (MiSTer `emu`)                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project, VHDL-2008                |
| Board top  | none for the Basys 3; core entity `target_top` (`rtl/target_top.vhd`)    |
| Romsets    | `10-Yard Fight (World, set 1).mra` (`10yard`); `_alternatives/`:         |
|            | `10yardj`, `10yard85`, `vs10yard`, `vs10yardj`, `vs10yardu` (clones of  |
|            | `10yard`)                                                                |
| License    | GPL-3.0 (`LICENSE`); PACE (Mark McDougall), Irem M62 (Gyorgy             |
|            | Szombathelyi), sound board (Dar), cpu68, T80, YM2149, jt5205             |

## 2. Survey (2026-12-16, agent, clone `MiSTer-devel/Arcade-10YardFight_MiSTer`, branch `Port-to-Basys-3` from the commit above)

- Core: the Irem M62 core imported at `8324124` (the IremM62 port's pinned commit),
  changed for M58. Compared with that archive: 40 of 56 `rtl/` HDL files equal
  (T80, cpu68, jt5205, `dpram.vhd`, `spram.vhd`, `YM2149.sv`, PACE packages);
  changed: `platform.vhd` (626 lines: M58 memory map, radar palettes, no gfx3),
  `tilemapctl.vhd`, `spritectl.vhd`, `sprite_array.vhd`, `spritereg.vhd`,
  `iremm62_video_controller.vhd`, `Graphics.VHD`, `pace.vhd`, `target_top.vhd`
  (no `hwsel`, no `gfx3`, new `audio_filter`, `adpcm_gain`), `Sound_Board.vhd`
  (M58 ADPCM map, LM358 low-pass model as 3 multiplies per `clock_E`, ADPCM gain,
  clamped mix), `platform_pkg.vhd` (32 sprites), `input_mapper.vhd` (DIP bit 8 to
  IN1 bit 4), `sdram.sv` (refresh, no `cpu2` port; the port 2 address latch
  unchanged). No `platform_variant_pkg.vhd`. `T80.vhd`: `ioq and x"7"` (the
  `t80_vector_widths` fix of the IremM62 port applies).
- Clocks (MiSTer PLL): `clk_sys` 24.576 MHz (core; pixel enable `vid_clk_en` =
  `clk_sys` / 4 = 6.144 MHz), `clk_mem` 73.728 MHz (SDRAM, 12 clocks per pixel
  enable), `clk_vid` 49.152 MHz (`ce_pix`), `clk_aud` 0.895481 MHz PLL output (sound
  board `clock_E`, its only clock).
- ROMs (MRA index 0, 0xA0800 bytes, `<interleave>` for the graphics):
  - Main CPU 0x00000-0x1FFFF: 24 KB (3 ROMs), rest fill 0xFF.
  - Sound CPU 0x20000-0x2FFFF: fill 0x8000, then 4 ROMs of 8 KB (6803 at
    0x8000-0xFFFF); in the MiSTer top a block RAM on `clk_aud`, address latched on
    `snd_vma` (as IremM62).
  - Tiles 0x30000-0x4FFFF: 8 K words, bytes 0-2 = 3e, 3d, 3c (byte 3 repeats 3c,
    unused by `platform.vhd`), repeated 4 times.
  - Sprites 0x50000-0x8FFFF: 16 K words, bytes 0-2 = 5b/5c, 5f/5e, 5j/5k (two 8 K
    halves), repeated 4 times; byte 3 unused.
  - PROMs 0xA0000-0xA07FF: 6 PROMs (1.3 KB) through the core download port; the top
    writes `dl_*` only in 0xA0000-0xA0FFF (`dl_addr` 12 bits).
- Graphics ROM timing: `sdram.sv` port 2 as IremM62 (address latched at the edge that
  ends the pixel enable): data at enable n belongs to the address of enable n-2. The
  IremM62 fix (`m62_roms.v`, address registered with `vid_ce`) applies.
- Inputs: 8-way joystick, 2 buttons (sideways pass, forward pass), start 1/2, coin.
  `switches_i` bit 8 = IN1 bit 4: 1, except Vs 10-Yard Fight (World) (MRA index 1 =
  00).
- DIP switches (MRA `10yard`, default `FF,FD`, active low, passed not inverted):
  bits 2-3 timer speed, 4-7 coinage (mode 1) or coin A / B (mode 2), 8 screen
  inversion, 9 cabinet, 10 coin mode, 11 slow motion (cheat), 12 freeze picture, 13
  level select (cheat), 14 hit mode (cheat), 15 test mode. Bits 0-1 not defined.
- OSD: audio filter (LM358 model, default Off), sample level (ADPCM gain 1x, 1.5x,
  2x, 3x; default 1x), high score autosave, pause.
- Video: horizontal, 256 x 224 at 6.144 MHz.
- Block RAM estimate (36 Kb tiles), from the IremM62 ldrun build (32.5 tiles, 98
  KB): main 6, sound 8, tiles 6, sprites 12, core RAMs as IremM62: about 40 of 50.

## 3. Plan and assumptions (approved, 2026-12-16)

Approved by the user, 2026-12-16: "as proposed .. i threw 10yard85 and vs10yard in
there as well" (romsets `10yard85.zip`, `vs10yard.zip` added to `ROMDIR`, so A
builds them too).

Approach as the IremM62 port (same core base, same MiSTer `emu` structure).

- A. Sets: `make roms SET=` (MRA setname). `10yard` (default) and `10yardj` (local
  romsets); `10yard85`, `vs10yard`, `vs10yardj`, `vs10yardu` supported by the
  generator, not built (no local romset). Vs World: IN1 bit 4 from the MRA index 1
  byte (package constant).
- B. ROMs: new Basys 3 file `tenyard_roms.v` from `m62_roms.v` (no gfx3): main and
  sound ROMs paged (fill pages not stored: main 3 pages, sound 4), tiles 8 K x 24,
  sprites 16 K x 24, graphics address registered with `vid_ce` (MiSTer SDRAM
  latency, IremM62 3b). No core change for the ROMs.
- C. PROMs: the IremM62 start-up loader (`m62_prom_loader`) replays MRA bytes
  0xA0000-0xA07FF into the core download port while the core is in reset (the
  MiSTer path, with the upstream range check).
- D. Clocks: one MMCM, VCO 801.79 MHz (100 / 7 x 56.125): O0 32.625 = 24.5758 MHz
  (`clk_sys`, -8 ppm; also the shell `clk_vid`, 4 x 6.144 MHz pixel), O2 56 =
  14.318 MHz divided by 16 in logic (high 8, low 8) = 894.85 kHz `clock_E` (MiSTer
  895.481 kHz PLL; PCB 3.579545 MHz / 4 = 894.886 kHz, -40 ppm), global buffer, XDC
  generated clock, asynchronous to `clk_sys` (IremM62 form).
- E. `dpram.vhd`, `spram.vhd`: the IremM62 Vivado copies (`DERIVED`, files equal).
  VHDL-2008 core files as the IremM62 `.xpr`.
- F. Core patches: `t80_vector_widths` (as IremM62). No other core change expected.
- G. Video: as IremM62 (`expand6`, shell `SYS_MHZ` 24), syncs and blanks direct.
- H. Controls: arrows, Left Ctrl sideways pass, X and Space forward pass, 1/2 start,
  5 / btnU / btnD coin; JXADC joystick; CX78+ two-button pad with sw12 up (TP84
  form: left = sideways, right = forward). Player 2 on the player 1 controls
  (alternating play).
- I. DIP switches (down = MRA default, up inverts): sw0-sw1 = bits 2-3 (timer
  speed), sw2-sw9 = bits 8-15 (screen inversion, cabinet, coin mode, slow motion,
  freeze, level select, hit mode, test mode). Coinage bits 4-7 fixed at the default
  (1 coin / 1 player). Bits 0-1 at the default.
- J. Audio options: sw10 up = audio filter (LM358 model; MiSTer OSD default Off),
  sw11 up = ADPCM gain 2x (MiSTer default 1x). Audio 12 bits unsigned.
- K. No high scores, no pause (`pause` 0, `hs_*` 0), `usr_service` 0.
- L. License: upstream root `LICENSE` (GPL-3.0) unchanged; port MIT in
  `basys3/LICENSE` (ATetris, Mr. Do precedent).

Steps: `machine.conf` (pin archive); meta seeded from IremM62 (wrapper, XDC, `.xpr`,
`tenyard_roms.v`, ROM scripts, derived copies); `make roms`, `make elab`, `make
audit`, `make check`; build and hardware test by the user.

## 3a. Base port (2026-12-16, agent)

Deviations from section 3:

- D: the 14.318 MHz output is O1 (`clk_out2`, `CLK2_MHZ` 14.3176), not O2: the shell
  `clk_vid` is `clk_sys`, so no second fast clock. `CLK_MHZ` 24.5758 (actual MMCM
  rate). Clock groups: {`clock_e`, `clk_out2`} asynchronous to `clk_out1`;
  `clock_e` edges {1 17 33}.
- Audio from the `clock_e` domain to `clk_sys`: taken after the falling edge of
  `aud_clk_r` (2-FF synchronized), 8 `clk_out2` periods after the rising edge that
  changed it (Tropical Angel form). Upstream MiSTer samples it directly.
- B: main and sound ROMs paged over the whole region (`MAIN_AW` 17, `SND_AW` 16), not
  at the smallest mirror length: the sound board decodes its ROM at 0x4000-0xFFFF
  and 0x4000-0x7FFF is fill (reads 0xFF, as the MiSTer download). Stored pages: main
  3, sound 4, as planned. The generator applies the mirror reduction to the graphics
  regions only.
- A: the generator searches `releases/` and `releases/_alternatives/*/`; `IN1_B4`
  (package constant) = bit 0 of the MRA index 1 byte, 1 without index 1
  (`vs10yard` 0). `HWSEL` and `DIP_SW_BIT` of the IremM62 generator removed (fixed
  DIP map, plan I).
- C: PROM loader replays 0x800 bytes (0xA0000-0xA07FF, fill included).
- L: `basys3/LICENSE` (`fork_license`); YM2149 credited to MikeJ, Sorgelig (the
  IremM62 seed text named Jose Tejada).
- Fork patches: `fork_gitignore` (Basys 3 outputs; upstream already ignores `roms/`
  and `*.log`), `readme_basys3_section` (upstream `README.md`, LF), `fork_makefile`
  (SET default `10yard`), `tenyard_build_tcl`, `tenyard_roms_sh`, `tenyard_roms_py`,
  `tenyard_basys3_readme`.
- `.xpr`: IremM62 source list without `platform_variant_pkg.vhd` (absent here) and
  `gfx3`; 23 core files as VHDL-2008.

Checks (2026-12-16):

- `make roms` for `10yard`, `10yardj`, `10yard85`, `vs10yard`: passed (main 24 KB,
  sound 32 KB, tiles 8 K x 24, sprites 16 K x 24 each). `10yard` files compared
  with the zip parts: main, sound, the three tile and sprite planes, the six PROMs
  at their image offsets: equal. `vs10yardj`, `vs10yardu`: romsets not local.
- `make elab`: passed (timescale warnings only, as IremM62). `make audit`: no
  findings. `make diffs`, `make check`: passed.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | clone, survey, plan          | plan proposed (section 3)    |
| 2026-12-16 | plan                         | approved (user)              |
| 2026-12-16 | base port (agent)            | roms, elab, audit, check     |
|            |                              | passed (section 3a)          |
| 2026-12-16 | build (user, `10yard`, fork  | WNS 15.373, WHS 0.039; 8199  |
|            | `c0af7ea`)                   | LUT, 5499 FF, 43 BRAM, 1 DSP |
| 2026-12-16 | hardware test (user)         | pass: "works as advertised"  |
