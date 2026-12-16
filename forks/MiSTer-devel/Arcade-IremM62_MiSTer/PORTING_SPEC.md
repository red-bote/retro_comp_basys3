# Irem M62 (MiSTer) Basys 3 port: porting specification

Status: base port (2026-12-15), decisions A-P approved (user, 2026-12-15: "As
proposed, with the integer MMCM clocks": D1, I1). `make elab`, `make audit`, `make
check` pass; ROM files for ldrun (and ldrun2, not buildable yet). Build ldrun:
timing met, hardware pass after the graphics ROM latency fix (user, 2026-12-16:
"sprites look right now"); ldrun2 with paged ROMs (3c): hardware pass (user,
2026-12-16: "works as expected"). Selected from
`forks/MiSTer-devel/SURVEY.md` section 7.3, rank 15 (user, 2026-12-15: "go for Irem
M62").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-IremM62_MiSTer>                |
| Commit     | `8324124866ca9957a6fbbf7912291f2c6bb035b7` (2025-12-09, "Update sys")  |
| SRC_DIR    | `rtl`; root files `Arcade-IremM62.sv` (MiSTer `emu`), `files.qip`      |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project, VHDL-2008              |
| Board top  | none: `Arcade-IremM62.sv` is the MiSTer `emu`; core entity             |
|            | `target_top` (`rtl/target_top.vhd`)                                    |
| Romsets    | 11 MRAs (section 2, sets)                                              |
| License    | no `LICENSE` file. PACE code (Mark McDougall), M62 by Gyorgy           |
|            | Szombathelyi (README). `Sound_Board.vhd` (Dar): "Educational use only, |
|            | Do not redistribute synthetized file with roms, Do not redistribute    |
|            | roms whatever the form" (precedent: Congo Bongo, Defender, Galaga).    |
|            | `cpu68.vhd` GPL (John E. Kent), `jt5205` GPL-3.0, `YM2149.sv` BSD-style|
|            | (MikeJ, Sorgelig), T80 BSD-style                                       |

Fork tree: `MiSTer-devel/Arcade-IremM62_MiSTer`, cloned 2026-12-15, branch
`Port-to-Basys-3` from `master` at the commit above. Line endings: LF, except
`Arcade-IremM62.sv`, `rtl/sdram.sv` (CRLF, not used on the Basys 3) and
`rtl/pace.vhd`, `rtl/target_top.vhd` (mixed CRLF and LF: patches keep them).

## 2. Survey (2026-12-15)

- Core (VHDL, PACE framework): `target_top` = `Sound_Board` + `pace` (`platform`:
  T80 `Z80`, video RAMs, palettes; `Graphics`: `iremm62_video_controller`, two
  `tilemapCtl`, `bitmapCtl`, `sprite_array` with `PACE_VIDEO_NUM_SPRITES` = 64
  sprite controllers `spritectl` + `sptReg`, Horizon needs 64, the other games 32).
- `hwsel` (MRA index 1, `core_mod`): 00 ldrun, 01 ldrun2, 02 ldrun3, 03 ldrun4,
  04 kungfum, 05 horizon, 06 battroad, 07 kidniki, 09 spelunkr, 0A spelunk2,
  0B youjyudn.
- Clocks (MiSTer PLL from 50 MHz): `clk_sys` 24 MHz (core), `clk_vid` 48 MHz
  (`arcade_video`), `clk_mem` 72 MHz (SDRAM), `clk_aud` 0.894409 MHz (`Sound_Board`
  `clock_E`, its only clock: 6803 `cpu68`, two `YM2149`, two `jt5205` with `cen`
  384/895, sound ROM). In `target_top`: pixel enable every 3 `clk_sys` (8 MHz,
  "hires": ldrun family) or 4 (6 MHz: kungfum, horizon, battroad, youjyudn); Z80
  enable at half that (4 MHz, 3 MHz).
- MAME (`irem/m62.cpp`, `irem/irem.cpp`, read 2026-12-15): ldrun family 24 MHz XTAL:
  Z80 /6 = 4 MHz, pixel /3 = 8 MHz, `set_raw(24_MHz_XTAL / 3, 512, 64, 448, 284, 0,
  256)` (384 visible); kungfum, battroad, youjyudn, horizon 18.432 MHz: Z80 3.072 MHz,
  pixel 6.144 MHz, 256 visible. Sound: M6803 3.579545 MHz XTAL (E = 0.894886 MHz),
  AY-3-8910 x 2 at 3.579545 / 4, MSM5205 x 2 at 384 kHz. MiSTer: ldrun family exact,
  kungfum family 2.3 % slow, `clk_aud` -533 ppm.
- ROMs in MiSTer: download image 0xA0920 bytes. Main CPU 0x00000-0x1FFFF and graphics
  (gfx1 tiles 0x30000, gfx2 sprites 0x50000, gfx3 second tiles 0x90000, 32-bit words)
  in SDRAM (`rtl/sdram.sv`, in `emu`); sound ROM 0x20000-0x2FFFF in a `dpram` in
  `emu` on `clk_aud`; PROMs 0xA0000-0xA091F through the core download port
  (`dl_addr`, `dl_data`, `dl_wr`) into palette `dpram`s and the sprite height table.
  The MRAs repeat each ROM to fill the regions. Graphics words: the core uses bytes
  0-2 only (3 bit planes); byte 3 unused.
- ROM sizes per set, unique bytes from the MRA parts (sets with local romsets):

| Set     | Main | Sound | gfx1 | gfx2 | Total | RAMB36 for ROM (4 KB each) |
|---------|------|-------|------|------|-------|----------------------------|
| ldrun   | 32   | 16    | 24   | 24   | 96    | 24                         |
| ldrun2  | 48   | 24    | 24   | 48   | 144   | 36                         |
| kungfum | 32   | 24    | 24   | 96   | 176   | 44                         |
| horizon | 48   | 16    | 24   | 96   | 184   | 46                         |
| ldrun3  | 48   | 32    | 48   | 96   | 224   | 56                         |

  Sizes in KB. Graphics as 24-bit words. Power-of-two mirrors without packing:
  ldrun exact; ldrun2 main 64, sound 32 (data at 0xA000-0xFFFF).
- RAMs (`rtl/platform.vhd`): vram, cram 4 KB each, textram 2 KB, wram 4 KB, 9
  palette RAMs 256 x 8, Horizon scroll RAM: about 9 RAMB36. Sound board RAM 128 B.
  Shell about 2-3 (Rush'n Attack build total 40.5 with 36 for ROM). Budget for ROM
  about 37 tiles: ldrun fits (24), ldrun2 marginal (36, needs packed depths),
  kungfum, horizon, ldrun3 do not fit.
- `rtl/dpram.vhd`, `rtl/spram.vhd`: Quartus `altsyncram` (registered address,
  `outdata_reg_*` generic, new data on write). `rtl/sprom.vhd`: not used.
- Logic: T80, `cpu68`, two YM2149, two jt5205, 64 `spritectl` (48-bit row store,
  register set, comparators each). LUT count not measured (no Quartus, Tier 2
  deferred); the 64 sprite controllers are the main LUT risk (20800 LUTs).
- Video: 4 bits per colour, `hblank`, `vblank`, `VGA_HS`, `VGA_VS` from
  `iremm62_video_controller` (polarity to confirm). ldrun: 512 x 284 at 8 MHz, 15.6
  kHz, 55 Hz, 384 x 256 visible, horizontal (MRA rotation horizontal, ldrun family;
  battroad, youjyudn vertical).
- Sound: `audio_out` 12 bits unsigned (`AUDIO_L = {audio, 4'd0}`, `AUDIO_S` 0).
- Inputs: `target_top` active high per player: up, down, left, right, f1, f2; coin
  1/2, start 1/2, service ('0' in `emu`). Two buttons ("Dig Left", "Dig Right" in
  ldrun). DIP: `switches_i` = `sw[0]`, `switches_2` = `sw[1]` (MRA bytes, not
  inverted). ldrun: default `FF,FD`; bits 0-1 timer, 2-3 lives, 4-7 coinage (MRA:
  Free Play or 1C/1C), 8 flip, 9 cabinet, 10 coin mode, 11 unknown, 12-14 cheats,
  15 service mode.
- High scores (`hiscore.v`), pause (`pause.v`): MiSTer only.
- Local romsets (`~/Documents/roms`): ldrun, ldrun2, ldrun3, kungfum, horizon (MRA
  CRCs complete). Not present: kidniki, ldrun4, spelunkr, spelunk2, battroad,
  youjyudn. Present without MRA: ldruna, lotlot, kungfub, kungfub2, kungfut,
  kungfuta.

## 3. Plan and decisions (approved, 2026-12-15)

- A. Sets: `make roms SET=` (MRA setname, Galaxian form). Base port `ldrun` (default).
  `ldrun2` second step after the ldrun build gives the block RAM and LUT figures
  (needs packed ROM depths, decision B). kungfum, horizon, ldrun3: out of scope
  (ROM above block RAM). Sets without a local romset: not built; ldrun4, spelunkr,
  spelunk2, kidniki listed for a later check of their sizes.
- B. ROMs: the MiSTer `emu` (SDRAM controller, sound ROM `dpram`) is replaced by the
  Basys 3 top; no core change. New Basys 3 file `m62_roms.v`: main ROM (8 bit, on
  `clk_sys`), gfx1 and gfx2 (24 bit, byte 3 of the core word '0', on `clk_sys`),
  sound ROM (8 bit, on `clock_E`, address latch on `snd_vma` as `emu`), contents
  `$readmemh` from `make roms`, depth per set from the package. Base port:
  power-of-two depths with address truncation (the MRA mirrors). ldrun2 step: packed
  depths (address remap of the populated windows).
- C. PROMs (2336 bytes): a start-up loader in the top replays MRA bytes 0xA0000-
  0xA091F into the core download port (`dl_addr`, `dl_data`, `dl_wr`), the MiSTer
  path, while the core is in reset (as `emu` `rom_loaded`). One block RAM, about
  100 us at 24 MHz. Not taken: a Basys 3 copy of `platform.vhd` with initialised
  palette RAMs (core change for a download path that already exists).
- D. Clocks: one MMCM. Options:
  - D1 (recommended): VCO 960 MHz (100 / 5 x 48, integer): O0 40 = 24 MHz (`clk_sys`,
    MiSTer and MAME ldrun exact), O1 30 = 32 MHz (shell `clk_vid`, 4 x 8 MHz pixel),
    O2 29 = 33.103 MHz divided by 37 in logic = 894.69 kHz `clock_E` (-221 ppm
    against the 3.579545 MHz / 4 of the PCB; MiSTer -533 ppm), XDC
    `create_generated_clock`.
  - D2: VCO 1200 MHz (100 x 12): O0 37.5 (fractional) = 32 MHz, O1 50 = 24 MHz, O2
    9 = 133.33 MHz / 149 = 894.855 kHz (-35 ppm). Fractional output divider: more
    jitter (Galaxian hold lesson).
- E. Video: `target_top` RGB 4 bits per channel, `expand6`; syncs and blanks direct,
  `SYNC_HIGH` per the polarity found in the video controller. Shell `clk_vid` 32 MHz
  (scan doubler samples every 4 clocks: 512 per line, within its 10-bit counter),
  `clk_sys` 24 MHz, `SYS_MHZ` 24. `hs_offset`, `vs_offset` 0, `palmode` 0.
- F. Sprites: upstream 64 sprite controllers kept in the base port. If the ldrun build
  exceeds the LUTs or timing: core patch, generic (default 64) for the sprite count,
  32 in the Basys 3 build (all in-scope sets use 32).
- G. `rtl/dpram.vhd`, `rtl/spram.vhd` (`altsyncram`): Basys 3 copies
  `dpram_vivado.vhd`, `spram_vivado.vhd` (`DERIVED`), inferred RAMs with the same
  ports, generics and latency (registered address, `outdata_reg_*` honoured, new data
  on write).
- H. Controls: arrows, Left Ctrl button 1 (dig left), X button 2 (dig right), 1/2
  start, 5 coin; joystick on JXADC; CX78+ two-button pad on sw12 (TP84 form). Player
  2 uses the player 1 controls (alternating play).
- I. DIP switches (two bytes, MRA default, not inverted):
  - I1 (recommended, port convention): the first 8 bits the MRA defines, ascending:
    ldrun bits 0-7 = timer 2, lives 2, coinage 4 (two valid values: down = 1C/1C,
    all four up = Free Play). Flip, cabinet, cheats, service at the MRA default.
  - I2: per-set selection: timer, lives, coin mode, cheats (stop, level select,
    invulnerability), service mode; coinage at the default.
- J. Audio: `audio_out` 12 bits unsigned, shell `AUDIO_BITS` 12.
- K. No high scores, no pause (`pause` 0, `hs_*` 0). `usr_service` '0' as `emu`.
- L. `hwsel`: the MRA index 1 byte from the package (`HWSEL`).
- M. VHDL-2008: the xpr marks the core VHDL files `VHDL 2008` (`files.qip`); `make
  elab` must compile them with `-2008` (tooling check, change recorded in
  `forks/SPEC.md` if needed).
- N. Reset: shell `reset` and the PROM loader to `reset_in`; `Sound_Board` keeps its
  own reset counter on `clock_E`.
- O. Cross-clock signals as upstream: `select_sound` from `clk_sys` into `clock_E`
  (registered once in `Sound_Board`), sound ROM on `clock_E`. XDC: clock groups only
  if timing reports these paths (MiSTer: asynchronous PLL outputs too).
- P. License: no upstream `LICENSE`; README credits kept; the Dar terms of
  `Sound_Board.vhd` (educational use only, no synthesized file with roms) stated in
  `basys3/README.md`; Basys 3 files MIT; third-party list in `basys3/README.md`.

## 3a. Base port (2026-12-15)

- Core patch (`patches/`): `iremm62_variant_pkg` on `rtl/platform_variant_pkg.vhd`
  (not in the plan, found by `make elab`): two unused lines commented out. `use
  work.platform_pkg.all` (nothing used; `platform_pkg` uses `platform_variant_pkg`,
  a cycle Vivado cannot compile) and `type rom_a` (array of unconstrained `string`,
  unused; xsim: "not supported yet for simulation"). MiSTer behaviour unchanged.
- Fork files: `fork_gitignore` (CRLF as upstream), `readme_basys3_section` (upstream
  `README.md`, no `README.txt`), `fork_makefile` (SET form), `iremm62_build_tcl`,
  `iremm62_basys3_readme` (DIP tables from the MRAs), `iremm62_roms_sh`,
  `iremm62_roms_py`.
- Basys 3 (`basys3/`): `iremm62_basys3_new` (top), `m62_roms_new` (`NEW_SRCS`:
  `m62_roms` with main, sound, gfx1-3 ROMs; `m62_gfx_rom`; `m62_prom_loader`, one
  byte per 4 clocks, 2336 bytes, about 390 us), `dpram_to_dpram_vivado` (mixed widths
  as 2**n banks of the narrow width, each a symmetric true dual-port RAM; narrow port
  read selects the bank by the registered low address bits),
  `spram_to_spram_vivado`, `iremm62_basys3_xdc` (Rush'n Attack XDC, generated clock
  `clock_e` on `aud_clk_r_reg`, edges {1 37 75}), `iremm62_basys3_xpr` (core VHDL and
  the RAM copies as `VHDL 2008`, `SFType="VHDL2008"`; T80 and `cpu68` plain VHDL
  as in the other ports).
- Core patch `t80_vector_widths` (first and second build, user: synthesis failed,
  Synth 8-509 "operands of logical operator '&' have different lengths (9 vs. 4)",
  reported at `rtl/T80/T80.vhd:562`, the enclosing statement): `ioq and x"7"` (9 and
  4 bits, accepted by Quartus) padded to `"000000111"`, the patch of Donkey Kong,
  Galaxian, Time Pilot and six more ports. The file type change after the first
  build did not fix it; `make elab` (xvhdl) does not report it.
- Top: `target_top` as entity; `reset_in` = shell reset or loader busy; `hwsel` from
  the package; DIP bytes not inverted, `"0000000000" &` byte to the 18-bit switch
  ports; P2 = P1 controls; `usr_coin2`, `usr_service` '0'; `clock_e`: 6-bit counter
  on the 33.103 MHz output, high 18 of 37, `BUFG`; pad synchronizer on 24 MHz.
- Generator: MRA `bits="a,b"` read as the range a to b (MiSTer semantics; ldrun
  coinage bits 4-7). ROM widths per set, smallest mirror with fill bytes as
  don't-care: ldrun main 15, sound 14, gfx1 13, gfx2 13, gfx3 0; ldrun2 main 16,
  sound 15, gfx1 13, gfx2 14 (block RAM estimate 46 tiles: not buildable without
  packed depths, decision A).
- Synthesis only (user request, 2026-12-15; `synth.tcl` on a copy in
  `/tmp/iremm62_synth`, 4 threads, 265 s), after `t80_vector_widths`: passes, no
  errors, no critical warnings. 10082 LUTs (48 %, with 64 sprite controllers: no
  change for decision F), 7198 FFs, 32.5 block RAM tiles (29 RAMB36, 7 RAMB18), 1
  DSP (shell). All `$readmem` files read. Core RAMs as block RAM (wram, vram, cram,
  textram as two 2 K x 8 banks, 9 palettes); Horizon scroll RAM distributed
  (RAM32M). Warnings: unconnected ports of the sprite controllers, null array
  ports of the PACE records, `sd_out`/`ymreg` used before declaration (scan doubler,
  YM2149; as in the other ports).
- `make elab`: passes; warnings only for missing `timescale` (jt5205, YM2149, the
  Basys 3 Verilog).
- Open for the build: the falling edge palette RAM reads (`clock_a => not
  clk_video`, half-period paths), the `clock_e` generated clock name.

## 3b. Build and hardware (2026-12-16)

- Build ldrun (user): WNS 5.685 ns, WHS 0.022 ns; `check_timing` no_clock 0,
  unconstrained internal endpoints 0 (`clock_e` name matches). 9960 LUTs, 32.5 block
  RAM tiles.
- Hardware (user): "sprites may be doing something quirky". Cause (analysis,
  confirmed by the rebuild): graphics ROM latency. MiSTer `rtl/sdram.sv` port 2 runs
  one 9-clock cycle at 72 MHz per pixel enable, locked to `clkref` (`vid_clk_en`),
  and latches the address at RAS1 on the `clk_sys` edge that ends the enable, the
  edge where the core changes `row_a`: it takes the previous address; the data is
  complete before the next enable. Data read at enable n belongs to the address set
  at enable n-2. The base port ROM (address straight to a registered block RAM) gave
  the address of enable n-1. `spritectl` loads `row_d` one enable after
  `sprite_array` sets the address, so the sprite data was one enable off.
- Fix (`m62_roms.v`, no core change): graphics ROM address registered with
  `vid_ce` (= `vid_clk_en`), ROM read one clock later and held: the two-enable
  latency of the SDRAM. Applies to gfx1-3 (tiles see the MiSTer latency too). Not
  modelled: SDRAM order when sprite and tile addresses change in the same enable
  (sprite first, tile one cycle later). `make elab`, `make check` pass.
- Rebuild ldrun (user): WNS 5.915 ns, WHS 0.013 ns; no_clock 0, unconstrained
  internal endpoints 0. 9960 LUTs, 7225 FFs, 32.5 block RAM tiles, 1 DSP
  (`metrics.csv`). Hardware: "sprites look right now".

## 3c. ldrun2: paged ROMs (2026-12-16)

- User, 2026-12-16: "sure give ldrun2 a spin" (decision A, second step).
- MRA image, main region (64 KB mirror): 8 pages of 8 KB, pages 6 and 7 repeat page 5
  (`lr2-h-1d.a`): 48 KB unique. Sound region (32 KB mirror): page 0 fill, pages 1-3
  = 0xA000-0xFFFF (`lr2-a-3e`, `3f`, `3h`): 24 KB.
- `m62_roms.v`: `m62_paged_rom` for main and sound: page map (`$readmemh`
  `iremm62_main_map.mem`, `iremm62_snd_map.mem`, distributed ROM) to the physical
  page; bit 7 = fill page, reads 0xFF (the MiSTer download leaves 0xFF). Depth
  `*_PAGES` x 8 KB. Generator: duplicate pages stored once, fill pages not stored;
  package `MAIN_PAGES`, `SND_PAGES`. Graphics ROMs unchanged (exact powers of two).
- Page maps: ldrun main 00 01 02 03, sound 00 01 (no change); ldrun2 main 00 01 02
  03 04 05 05 05, sound 80 00 01 02.
- Block RAM estimate ldrun2: main 12, sound 6, gfx1 6, gfx2 12, PROM 1 = 37 for ROM;
  ldrun build 32.5 with 25 for ROM: about 44.5 of 50.
- Build ldrun2 (user): WNS 5.976 ns, WHS 0.020 ns; no_clock 0, unconstrained
  internal endpoints 0. 10097 LUTs (96 LUT RAM), 7288 FFs, 49 block RAM tiles of 50
  (47 RAMB36, 4 RAMB18), 1 DSP (`metrics.csv`). 4.5 tiles above the estimate, cause
  not analysed (Vivado mapping of the 48 KB and 24 KB depths or the 24-bit
  graphics width): 1 tile margin, no room for larger sets. Hardware (user): "works
  as expected".
- Not modelled: sound ROM reads at 0x4000-0x7FFF (mirror of 0xC000-0xFFFF here,
  0xFF on MiSTer); the 6803 program does not read there (not verified).
- `make elab`, `make check` pass; `make roms` ldrun and ldrun2 pass.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-15 | clone, survey, plan          | decisions A-P open; ldrun    |
|            |                              | fits, ldrun2 marginal        |
| 2026-12-15 | decisions A-P                | approved, D1, I1             |
| 2026-12-15 | base port (3a)               | elab, audit, check pass;     |
|            |                              | roms ldrun                   |
| 2026-12-16 | build ldrun, hardware        | WNS 5.685, WHS 0.022;        |
|            |                              | sprites wrong: ROM latency   |
|            |                              | fix (3b)                     |
| 2026-12-16 | rebuild ldrun, hardware      | WNS 5.915, WHS 0.013; pass   |
| 2026-12-16 | ldrun2 paged ROMs (3c)       | elab, check pass             |
| 2026-12-16 | build ldrun2, hardware       | WNS 5.976, WHS 0.020, 49 of  |
|            |                              | 50 block RAM; pass           |
