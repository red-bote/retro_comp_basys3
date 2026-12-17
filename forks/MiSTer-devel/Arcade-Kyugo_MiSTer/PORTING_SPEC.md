# Kyugo (MiSTer) Basys 3 port: porting specification

Status: ported, hardware pass (`buzzard`, `gyrodine`, user, 2026-12-17:
"works as advertised", "gryodine and buzzard work as expected"). Romsets
`gyrodine.zip`, `gyrodinet.zip`, `buzzard.zip` in `ROMDIR` (MAME 0.268 content, user
update 2026-12-16).

Selected outside the shortlist of `forks/MiSTer-devel/SURVEY.md` 7.3 (user,
2026-12-16: "go for Kyugo", after the agent recommendation): Kyugo hardware, Z80 x2,
AY x2, class A (`gyrodine` 117 KB).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Kyugo_MiSTer>                    |
| Commit     | `a88477a3e614c90410d7bf8632fd26a7a407359a` (2026-12-13)                  |
| SRC_DIR    | `rtl`; root file `Arcade-Kyugo.sv` (MiSTer `emu`)                        |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project, SystemVerilog            |
| Board top  | none for the Basys 3; core module `kyugo_dispatcher`                     |
|            | (`rtl/kyugo_dispatcher.sv`)                                              |
| Romsets    | `Gyrodine.mra` (`gyrodine`), `_alternatives/_Gyrodine/`: `gyrodinet`,    |
|            | `buzzard`; other games of the core: Repulse / 99 The Last War / Son of   |
|            | Phoenix, Flashgal, Airwolf / Sky Wolf, S.R.D. Mission / F-X, Legend      |
| License    | no root `LICENSE`; file headers: Rodimus MIT (dispatcher, board,         |
|            | packages, `frac_cen`), `t80sv` BSD-style (T80, Daniel Wallner),          |
|            | `ay8910sv` BSD-3-Clause (Rodimus, Couriersud / MAME), board based on     |
|            | MAME `kyugo.cpp` (Ernesto Corvi, BSD-3-Clause)                           |

## 2. Survey (2026-12-16, agent, clone `MiSTer-devel/Arcade-Kyugo_MiSTer`, branch `Port-to-Basys-3` from the commit above)

- Core: RodimusFVC framework, first port of it. SystemVerilog, LF line endings.
  `files.qip`: `chip_pool_pkg.sv`, `ram_pool_pkg.sv` (packed struct bus types),
  `kyugo_dispatcher.sv` (CPUs, AYs, ROM blocks, RAM pool, board instance),
  `boards/kyugo/kyugo_board.sv`, `rodimus/t80sv/t80sv_all.sv` (SystemVerilog T80),
  `rodimus/ay8910sv/ay8910sv.sv`, `ay8910sv_fleet.sv`, `rodimus/frac_cen/frac_cen.sv`,
  `ram_rom/dpram_dc.sv`; MiSTer only: `mister_custom/` (`controllers.sv`,
  `hiscore.v`, `pause.v`), `pll`.
- Vivado 2020.2: `xvlog -sv` parses all core files without warnings; `xelab
  kyugo_dispatcher` (with the `VERILATOR` model of `dpram_dc`) elaborates, warnings
  for unconnected ports only.
- `dpram_dc.sv`: Quartus `altsyncram` (true dual port, `NEW_DATA` read during
  write); the `VERILATOR` branch is a simulation model (combinational read for the
  byte mask), not a block RAM template. `tri0` / `tri1` port defaults.
- Clock: one PLL output `CLK_49M` 49.152 MHz (`clk_sys` and `CLK_VIDEO`). Board
  enables: pixel 6.144 MHz (`frac_cen` 4/32), CPUs 3.072 MHz (/16), AYs 1.536 MHz
  (MAME: 18.432 MHz XTAL / 3, / 6, / 12; MiSTer exact). Raster 396 x 260 at 59.67
  Hz, visible 288 x 224.
- ROMs: on MiSTer all in block RAM (`dpram_dc` in the dispatcher, one clock read
  latency, unregistered output), loaded by the MRA download (index 0). Windows sized
  for the largest game, 213 KB: main 32 K (0x00000), sub 32 K (0x08000), fg 4 K
  (0x10000), bg planes 3 x 16 K (0x11000), sprite planes 3 x 32 K (0x1D000), colour
  PROMs R / G / B 256 (0x35000), char lookup PROM 32 (0x35300); timing PROM window
  0x35320 not stored. MRA fill bytes 0x00.
- Per set (ROM data, fill excluded): `gyrodine`, `gyrodinet`, `buzzard` 116 KB (main
  32, sub 8, fg 4, bg 3 x 8, sprites 3 x 16, each sprite plane two 8 KB ROMs with 8 KB
  fill after each); the other games 152-188 KB.
- MRA index 1 (`core_config`): bits 2-0 board variant (Gyrodine 0), bit 3 ROT180 set
  (`rot_flip`), bit 4 landscape set. Gyrodine family: 00.
- Local romsets: `gyrodine.zip` holds the older MAME content (`a21.02`, CRC
  `c5ec4a50`, the `gyrodinet` main ROM 1); the MRA `gyrodine` needs `rom2`
  (`85ddea38`), present in `buzzard.zip`. `gyrodinet` (`gyrodinet.zip|gyrodine.zip`)
  and `buzzard` (`buzzard.zip|gyrodine.zip`) complete. Also local: `repulse`,
  `sonofphx`, `99lstwar`, `99lstwara`, `99lstwark`, `flashgal` (above the block RAM,
  section 3 A).
- Inputs (MiSTer top, active high, MAME `IP_ACTIVE_HIGH`): `p1_controls` / `p2`
  `{00, fire b, fire a, down, up, right, left}`, `sys_controls` `{00, service, start2,
  start1, 0, coin2, coin1}`. Buttons: Fire, Bomb (MRA names; README: Fire, Shield).
- DIP switches (MRA `gyrodine`, default `BF,FF`, `dip_sw` = `{sw[1], sw[0]}` not
  inverted, AY 1 ports A / B): bits 0-1 lives, 4 difficulty, 5 bonus life, 6
  cabinet, 7 freeze, 8-10 coin A, 11-13 coin B. Bits 2-3, 14-15 not defined. Same in
  the three Gyrodine MRAs.
- Video: vertical (MRA `rotation` ccw), MiSTer `screen_rotate` ccw. 5 bits per
  colour, syncs active high, blanks from the board. `crt_flip` (OSD Flip Screen):
  the board mirrors its scanout 180 degrees (XOR the game's flip, XOR `rot_flip`).
  `h_center`, `v_center` (OSD) shift the syncs.
- Audio: `sound` signed 16 bit (two AYs, DC blocker, x 0.30), mono.
- OSD extras: high score save (`hiscore.v`), pause, flip screen, H / V centre.
- Block RAM estimate (36 Kb tiles), Gyrodine: ROMs paged without fill pages 30 (main
  8, sub 2, fg 1, bg 6, sprites 12, PROMs 1), RAM pool 5 (8 x 2 KB, 2 x 512 B), shell
  about 2: about 37 of 50. Repulse (164 KB) about 48, Flashgal (188 KB) above 50.

## 3. Plan and assumptions (approved, 2026-12-16)

Approved by the user, 2026-12-16: "Updated the roms ... go on as proposed". The
updated `gyrodine.zip` holds `rom2`: the three Gyrodine sets build from their MRA
zips, `ROMZIP` not needed (A).

- A. Sets: `make roms SET=` (MRA setname, `releases/` and `releases/_alternatives/*/`).
  `gyrodine` (default), `gyrodinet`, `buzzard` (variant 0). The other games of the core
  exceed the block RAM (section 2 estimate): the generator rejects a set above
  the budget, not built.
- B. ROMs: new Basys 3 file `kyugo_roms.v`: the 13 ROM blocks of the dispatcher as
  initialized block RAM, one clock read latency on `clk_49m` (as `dpram_dc`,
  unregistered output). The 8-bit ROMs paged in 8 KB pages over their window, fill
  pages not stored and read 0x00 (MRA fill, as the MiSTer download); page maps and
  widths from the generator (`kyugo_roms_pkg`, IremM62 / 10-Yard Fight form).
- C. Dispatcher: derived copy `kyugo_dispatcher_vivado.sv` (`DERIVED`, upstream file
  unchanged): the download windows and the `ioctl` ports removed, the 13 ROM
  `dpram_dc` instances replaced by `kyugo_roms`, `variant_sel` from a port (package
  constant `VARIANT`, MRA index 1 bits 2-0). CPUs, AYs, RAM pool, board instance
  unchanged.
- D. `dpram_dc`: derived copy `dpram_dc_vivado.sv` (`DERIVED`, module name kept):
  true dual port block RAM template, write-first per port (`NEW_DATA`), no
  `tri0` / `tri1`, no init file (RAM pool only).
- E. Clocks: one MMCM, VCO 1155 MHz (100 / 5 x 57.75): O0 23.5 = 49.1489 MHz
  (`clk_49m`, -62 ppm; no MMCM setting within 50 ppm of 49.152 with a 24.576 MHz
  pair), O1 47 = 24.5745 MHz, the shell `clk_vid` (4 x pixel, phase-related, MrJong
  48 / 24 form). Shell `SYS_MHZ` 49.
- F. Video: native raster (shell SPEC 17, target top on the left): `crt_flip` = 1
  for the ccw game, so the top is on the left; confirmed on hardware. `rot_flip`
  from MRA index 1 bit 3 (0 for the Gyrodine sets). `h_center`, `v_center` 0. 5-bit
  colour to the shell's 6 bits (MSB repeated). Syncs active high, blanks direct.
- G. Audio: `sound` signed 16 bit to the shell (`AUDIO_BITS` 16, `AUDIO_SIGNED`).
- H. Controls: arrows, Left Ctrl fire, X and Space bomb, 1 / 2 start, 5 / btnU /
  btnD coin, btnL / btnR start; JXADC joystick; CX78+ two-button pad with sw12 up
  (TP84 form: left = fire, right = bomb). Player 2 on the player 1 controls
  (alternating play). Coin 2 and service 0.
- I. DIP switches (down = MRA default, up inverts): sw0-sw1 bits 0-1 (lives), sw2-sw5
  bits 4-7 (difficulty, bonus, cabinet, freeze), sw6-sw8 bits 8-10 (coin A),
  sw9-sw11 bits 11-13 (coin B). Bits 2-3, 14-15 at the default.
- J. No high scores, no pause (`pause` 0, `hs_*` 0).
- K. Core patches: none expected (section 2: Vivado parses and elaborates the
  upstream files). `kyugo_board.sv`, packages, CPUs and AYs unchanged.
- L. License: no upstream root `LICENSE`: port MIT in root `LICENSE`
  (`fork_license`, standard form), naming the Rodimus MIT, T80 BSD-style and
  ay8910sv BSD-3-Clause terms of the core files.
- M. Fork files: `fork_gitignore` (Basys 3 outputs), `readme_basys3_section`
  (`README.MD`), `fork_makefile`, build Tcl, ROM generator (`.py`, `.sh`),
  `basys3/README.md`; templates: the 10-Yard Fight port (generator, paged ROMs,
  Makefile) and the MrJong port (49 / 24 MHz shell clocks).

Steps: `machine.conf` (pin archive); meta seeded from the 10-Yard Fight port; new
wrapper, `kyugo_roms.v`, derived dispatcher and `dpram_dc`; `make roms` (three sets),
`make elab`, `make audit`, `make check`; build and hardware test by the user.

## 3a. Base port (2026-12-16, agent)

Deviations from section 3 and details:

- D: `dpram_dc_vivado.sv` without the byte enable ports (no instance connects them;
  full-word writes as the Quartus `altsyncram` with all enables set). Output
  register option kept (port's own clock), unused.
- C: dispatcher generics `ROM0_PAGES` to `ROM8_PAGES` (paged blocks), passed from
  `kyugo_roms_pkg` by the wrapper to `kyugo_roms`. The ROM-block comment table of
  the dispatcher kept.
- B: generator `make_kyugo_roms.py` written for the 13 blocks (no interleave,
  no mirror reduction): blocks above 8 KB paged, fill pages read 0x00, bytes past the
  image end 0x00; `ROM_BUDGET_KB` 144 (stored bytes). `VARIANT`, `ROT_FLIP` from the
  MRA index 1 byte. Gyrodine page maps: main 4 pages, sub 1 (3 fill), bg 1 each (1
  fill), sprites 2 each (2 fill).
- E: shell `clk_sys` 49.1489 MHz, `clk_vid` 24.5745 MHz (`clk_out2`), both from one
  MMCM, timed as related clocks; no clock groups, no generated clocks in the XDC.
- XDC: the 10-Yard Fight XDC without its sound-board clock constraints; CX78+
  pull-ups / pull-downs kept.
- `.xpr`: SystemVerilog core files in dependency order (packages, `frac_cen`,
  `t80sv`, `ay8910sv`, `dpram_dc_vivado`, board, `kyugo_roms`, dispatcher), shell
  imports, 13 ROM files and 8 page maps, package, wrapper. `mister_custom/` and
  `pll` not used.
- L: root `LICENSE` creation (`fork_license`, Bagman form).
- M: `fork_gitignore` (upstream `.gitignore` had no final newline: the patch adds
  it), `readme_basys3_section` (`README.MD`, LF).

Checks (2026-12-16):

- `make roms` for `gyrodine`, `gyrodinet`, `buzzard`: passed, 116 KB stored each.
  `gyrodine` files compared with the zip parts: main (`rom2`, `a21.03`-`05`), sub,
  fg, the three bg and sprite planes, the four PROMs: equal; page maps as above.
  `sonofphx`: stops at the budget check (180 KB); `repulse`: local zip incomplete.
- `make elab`: passed (timescale warnings only). `make audit`: no findings. `make
  diffs`, `make check`: passed.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | clone, survey, plan          | plan proposed (section 3)    |
| 2026-12-16 | plan                         | approved (user)              |
| 2026-12-16 | base port (agent)            | roms, elab, audit, check     |
|            |                              | passed (section 3a)          |
| 2026-12-17 | build (user, `buzzard`, fork | WNS 4.319, WHS 0.061; 4675   |
|            | `a88477a` + port, not yet    | LUT, 2315 FF, 34.5 BRAM, 2   |
|            | committed)                   | DSP                          |
| 2026-12-17 | hardware test (user)         | pass: "works as advertised"  |
| 2026-12-17 | hardware test (user,         | pass: "gryodine and buzzard  |
|            | `gyrodine`)                  | work as expected"            |
