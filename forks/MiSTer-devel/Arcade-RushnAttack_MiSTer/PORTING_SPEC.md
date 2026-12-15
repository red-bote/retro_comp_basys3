# Rush'n Attack / Green Beret (MiSTer) Basys 3 port: porting specification

Status: base port (2026-12-15), decisions A-M approved (user, 2026-12-15: "As
proposed with the exact sound clock, and ROMs for rushatck are in as well": D1, and
rushatck as a third set). `make elab`, `make audit`, `make check` pass; ROM files
for gberet and rushatck. Build gberet: timing met, hardware pass (user, 2026-12-15:
"works as expected"); rushatck, mrgoemon not built. Selected from
`forks/MiSTer-devel/SURVEY.md` section 7.3, rank 17 (user, 2026-12-15: "go for Rush'n
Attack").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-RushnAttack_MiSTer>            |
| Commit     | `2f4815d9f59fc266312ffab6824ff3cf7bfe2e99` (2025-07-23, MRA rename)    |
| SRC_DIR    | `rtl`; root files `Arcade-RshnAtk.sv` (MiSTer `emu` and `HVGEN`),      |
|            | `files.qip`                                                            |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none: `Arcade-RshnAtk.sv` is the MiSTer `emu`; core module             |
|            | `FPGA_GreenBeret` (`rtl/FPGA_GreenBeret.v`)                            |
| Romsets    | 2 MRAs: `Rush'n Attack - Green Beret.mra` (`gberet`, index 1 = 01),    |
|            | `Mr. Goemon.mra` (`mrgoemon`, index 1 = 02)                            |
| License    | GPL-3.0 (`LICENSE`), core (c) 2013, 2019 MiSTer-X; T80 (`rtl/cpu`)     |
|            | BSD-style; `hiscore.v`, `pause.v` MiSTer (not used on the Basys 3)     |

Fork tree: `MiSTer-devel/Arcade-RushnAttack_MiSTer`, cloned 2026-12-15, branch
`Port-to-Basys-3` from `master` at the commit above. Line endings: LF, except
`rtl/hiscore.v` (CRLF, not used).

## 2. Survey (2026-12-15)

- Core (Verilog, MiSTer-X): `FPGA_GreenBeret` with `CLKGEN`, `MAIN` (T80 Z80,
  `IRQGEN` with ROM bank and NMI/IRQ timing, `DSEL9`), `VIDEO` (tiles, `SPRRENDER`),
  `SOUND` (`sndclkgen`, `SN76496`). ROMs `rtl/ROMS.v` (`DLROM`, six instances), RAMs
  `rtl/DPRAMs.v` (`VRAM4096`, `VRAM2048`, `VRAM32`, `LineBuf`), line buffer core
  `rtl/DPRAM1024_4.v` (Quartus `altsyncram`, 1024 x 4 dual port).
- Clocks: MiSTer PLL `clk_48M` only (`clk_sys`, core `clk48M`). In the core, a 4-bit
  counter (`CLKGEN.clkdiv`) gives 24, 12, 6 and 3 MHz used as clocks (`VCLKx4`,
  `VCLKx2`, `VCLK`, `CPUCLK`; `CPUCL = ~clk3M`); `~VCLKx8` (inverted 48 MHz) on the
  sprite RAM and ROM. `sndclkgen`: fractional toggle on `clk48M` (+8 per clock,
  wrap 117), about 1.64 MHz at 48 MHz, a logic-made clock with alternating half
  periods of 14 and 15 input clocks, the `SN76496` `clk`.
- MAME (`konami/gberet.cpp`, read 2026-12-15): XTAL 18.432 MHz; Z80 /6 = 3.072 MHz;
  SN76489A /12 = 1.536 MHz; pixel /3 = 6.144 MHz, htotal 384, vtotal 264 (mrgoemon:
  same config). MiSTer runs 48 MHz: CPU 3.0 MHz, pixel 6.0 MHz (2.3 % slow); sound
  1.64 MHz (+6.8 % pitch against MAME).
- Video: `HVGEN` in `Arcade-RshnAtk.sv`: line 396 pixel clocks, 256 lines (MAME 384 x
  264), visible 240 x 224, 12-bit colour (`oRGB = {b, g, r}`, 4 bits each), syncs
  active high (`HSYN`, `VSYN` high in the pulse), blanks active high. Horizontal.
- Sound: one SN76489, `SND` 8 bits unsigned (`AUDIO_L = {AOUT, 8'h0}`).
- Inputs: `INP0`/`INP1` = {button 2, button 1, left, down, right, up} per player,
  `INP2` = {coin 2, coin 1, start 2, start 1}, active high to the core. Two buttons
  (knife, shoot). 8-way. `dual_controls` (DIP bit 9, "Upright Controls"): with
  Single, each player's inputs are ORed with the other joystick.
- DIP: three banks `dsw[0..2]` from the MRA (inverted to the core). MRA bits: 0-1
  lives, 3-4 bonus, 5-6 difficulty, 7 demo sounds, 9 upright controls, 16-19 and
  20-23 coins (bits 2 cabinet and 8 flip commented out). Defaults `a9,00,00` (gberet),
  `a1,00,00` (mrgoemon).
- `title` (MRA index 1): 1 gberet, 2 mrgoemon; used in `IRQGEN` (`tick` start value).
- High scores (`hiscore.v`, index 3 MRA data), pause (`pause.v`): MiSTer only.
- ROMs (download map `releases/rommap.txt`): main 0x00000-0x0FFFF (`MAIN_ROM` r0,
  r1, 32 KB each), sprites 0x10000-0x1FFFF (64 KB), tiles 0x20000-0x23FFF (16 KB),
  sprite CLUT 0x24000, tile CLUT 0x24100 (256 B each), palette 0x24200 (32 B). gberet
  MRA: 577l01 loaded twice (0x8000, 0xC000). `DLROM` without contents and without
  parameter defaults (`make elab` lint).
- Resources (estimate): ROM 144.5 KB = 36 RAMB36; RAM cram, vram 2 KB, mram 4 KB,
  line buffer 512 B, about 2.5 tiles; shell about 3: about 42 of 50 tiles (Gaplus
  build: 40.5). One T80, one SN76489.
- Local romsets (`~/Documents/roms`): `gberet.zip` complete (11 CRCs of the MRA).
  `rushatck.zip` (MAME clone of gberet, Rush'n Attack US: 5 own ROMs, others from
  gberet) present, but no MRA upstream (removed 2025-07-23, "already in
  alternatives"). `mrgoemon.zip` not present.

## 3. Plan and decisions (approved, 2026-12-15)

- A. ROMs: core patch `rushnattack_rom_init` on `rtl/ROMS.v`: `DLROM` parameter
  `INIT_FILE` (default "", unused on MiSTer), defaults for `AW`, `DW`; names at the
  six instances (`gberet_main0`, `gberet_main1`, `gberet_sp`, `gberet_bg`,
  `gberet_spclut`, `gberet_bgclut`, `gberet_pal`). Basys 3 copy `ROMS_vivado.v`
  (`DERIVED`): `$readmemh({INIT_FILE, ".mem"})` (Atari Tetris, Donkey Kong 3 form).
- B. Sets: `make roms SET=` (MRA setname, Galaxian form): `gberet` (default),
  `mrgoemon`. Generator: MRA index 0 through the download decode, one `.mem` per
  ROM; package `rushnattack_roms_pkg`: `TITLE` (index 1), `DIP_DEFAULT` (24 bits),
  `DIP_SW_BIT`. `rushatck` (user: included): the gberet MRA with the five ROMs that
  differ in MAME (`ROM_START( rushatck )`), found by CRC in `rushatck.zip` plus
  `gberet.zip`; title, DIP as gberet.
- C. Clocks: one MMCM, VCO 1180 MHz (100 / 5 x 59, integer multiplier: low jitter,
  Galaxian hold lesson): O0 24 = 49.167 MHz (core `clk48M`, the PCB 18.432 MHz x 8/3:
  CPU 3.073 MHz, pixel 6.146 MHz), O1 48 = 24.583 MHz (shell `clk_sys`, `clk_vid`, 4 x
  pixel). +298 ppm (0.03 %). Not taken: fractional 100 / 2 x 21.625 (-87 ppm,
  jitter). Logic-made clocks as upstream, XDC `create_generated_clock` for
  `clkdiv[0..3]` and `sndclkgen.out` (Gaplus form); names to confirm in synthesis.
- D. Sound clock: `sndclkgen` gives about 1.68 MHz at 49.167 MHz (MAME 1.536 MHz,
  +9.4 % pitch). Options:
  - D1 (recommended): core patch, `SOUND` parameter `SND_DIV32` (default 0, MiSTer
    unchanged); 1 in the Basys 3 build: `sndclk` = `clk48M` / 32 = 1.536 MHz, a plain
    counter bit (no 14/15 alternation), as the PCB rate.
  - D2: upstream `sndclkgen` unchanged (pitch as MiSTer at 48 MHz, +2.3 % more).
- E. Video: `HVGEN` as a `DERIVED` copy `../Arcade-RshnAtk.sv:hvgen.v` reduced to the
  module (Gaplus form, no core change), `HOFFS`/`VOFFS` 0, on the core `PCLK`. 12-bit
  colour direct (`expand6` of each 4-bit channel), shell `SYNC_HIGH` true. Timing as
  upstream (396 x 256).
- F. `rtl/DPRAM1024_4.v` (`altsyncram`): Basys 3 copy `DPRAM1024_4_vivado.v`
  (`DERIVED`), inferred dual-port RAM with the same ports and registered outputs.
- G. Controls: arrows, Left Ctrl button 1 (knife), X button 2 (shoot), 1/2 start,
  5 coin; joystick on JXADC. CX78+ two-button pad on sw12 (rule 2026-12-14, TP84
  form: pin 7 supply, pins 8/9 buttons). Player 2 uses the player 1 controls
  (`dual_controls` 0 as the MRA default "Single").
- H. DIP switches: the bits the MRA defines, ascending, at most 8 on sw0-sw7 (gberet:
  lives 2, bonus 2, difficulty 2, demo sounds 1, upright controls 1 = 8); coins at the
  MRA default. Table per set in `basys3/README.md`.
- I. Audio: `SND` 8 bits, shell `AUDIO_BITS` 8, unsigned.
- J. No high scores, no pause (`pause` 0, `hs_*` 0).
- K. Flip: none (MRA flip DIP commented out; the core has no flip; MAME bit 3 of
  0xE044 not used by `IRQGEN`).
- L. Reset: shell `reset` to the core `reset`.
- M. License: upstream GPL-3.0 `LICENSE` kept; Basys 3 files MIT (Gaplus form);
  third-party list in `basys3/README.md`.

## 3a. Base port (2026-12-15)

- Core patches (`patches/`): `rushnattack_rom_init` (`rtl/ROMS.v`: `INIT_FILE`,
  defaults, names `gberet_main0`, `_main1`, `_sp`, `_bg`, `_spclut`, `_bgclut`,
  `_pal`), `rushnattack_snd_clock` (`SND_DIV32` on `FPGA_GreenBeret` and `SOUND`:
  `generate` branch `g_div32`, 5-bit counter `sdiv` on `dacclk`, bit 4 as `sndclk`).
- Fork files: `fork_gitignore`, `readme_basys3_section`, `fork_makefile` (Galaxian
  SET form), `rushnattack_build_tcl`, `rushnattack_basys3_readme` (DIP tables from
  the MRAs), `rushnattack_roms_sh`, `rushnattack_roms_py`.
- Basys 3 (`basys3/`): `rushnattack_basys3_new` (top), `Arcade-RshnAtk_to_hvgen`,
  `ROMS_to_ROMS_vivado`, `DPRAM1024_4_to_DPRAM1024_4_vivado` (Gaplus `LBUF512_9`
  form: true dual port, read latency 2, new data on write), `rushnattack_basys3_xdc`
  (TP84 XDC with JXADC 0-6, generated clocks `core/clks/clkdiv_reg[0..3]` and
  `core/snd/g_div32.sdiv_reg[4]`, names to confirm in synthesis),
  `rushnattack_basys3_xpr`.
- Top: `FPGA_GreenBeret` (`SND_DIV32 => 1`) and `HVGEN` as components; `INP1` =
  `INP0`; DSW inverted as `emu`; `title` from the package; pad synchronizer and
  `led_in` on 24.583 MHz (shell `clk_sys`); shell `AUDIO_BITS` 8 unsigned,
  `SYNC_HIGH` true, `SYS_MHZ` 25, `LED_EXT` true, btnD to the shell (coin).
- DIP: 16 bits in the MRA; the first 8 (0, 1, 3-7, 9) on sw0-sw7, coinage at the
  default.
- `make elab`: upstream port width warnings only (`title` 8 to 4 bits, CLUT `DT` 8
  to 4 bits, download `AD1` 18 to n bits), as on MiSTer.
- `make roms`: gberet (`DIP_DEFAULT` 0x0000A9, `TITLE` 1) and rushatck pass;
  mrgoemon: `mrgoemon.zip` not present.

## 3b. Build and hardware (2026-12-15)

- Build gberet (user): WNS 0.793 ns, WHS 0.081 ns; `check_timing` no_clock 0,
  unconstrained internal endpoints 0 (the generated clock names of the XDC match).
  2046 LUTs, 1041 FFs, 40.5 block RAM tiles of 50, 1 DSP (`metrics.csv`).
- Worst setup path: `core/vid/mram/core_reg` (port B read on the falling edge of the
  49.167 MHz clock, `~VCLKx8` upstream) to `core/vid/spr/sat3_reg[4]/CE`, a half
  period (10.17 ns). Upstream structure, no change.
- Hardware (user): "works as expected".

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-15 | clone, survey, plan          | decisions A-M open; gberet   |
|            |                              | romset complete              |
| 2026-12-15 | decisions A-M                | approved, D1, rushatck added |
| 2026-12-15 | base port (3a)               | elab, audit, check pass;     |
|            |                              | roms gberet, rushatck        |
| 2026-12-15 | build gberet, hardware       | WNS 0.793, WHS 0.081; pass   |
