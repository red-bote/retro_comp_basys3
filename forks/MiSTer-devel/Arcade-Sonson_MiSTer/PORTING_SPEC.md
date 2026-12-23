# Sonson: MiSTer core to Basys 3 (porting spec)

Status: ported, hardware pass (user, 2026-12-23).

## 1. Upstream

- Repository `MiSTer-devel/Arcade-Sonson_MiSTer`, commit
  `7438fc119699f9c0b1bbd580c8a6ee3bc5595aac` (pinned archive `dloads/rtl.zip`, seeded
  2026-12-21 with `machine.conf`).
- Fork tree `MiSTer-devel/Arcade-Sonson_MiSTer`, branch `main`, clean; branch
  `Port-to-Basys-3` not created yet.
- Credits: PACE framework (Mark McDougall, tcdev), MiST core (Slingshot), MiSTer port
  (Mike Simone); 6809 core `mc6809i`/`mc6809is` (Greg Miller); YM2149 (VHDL).
- License: `LICENSE` GPL-2.0.

## 2. Survey (2026-12-22, agent)

- Hardware (MAME `sonson`): Capcom 1984, horizontal, 12 MHz XTAL. Main 6809 1.5 MHz,
  sound 6809 1.5 MHz, 2 x AY-3-8910 (YM2149 model) 1.5 MHz, 6 MHz pixel clock.
- Core: PACE VHDL (`target_top.vhd`, `pace.vhd`, `platform.vhd`, `Graphics.VHD`,
  tile, sprite and bitmap controllers, `sonson_soundboard.vhd`), one clock `clk_sys`
  24 MHz (MiSTer PLL from 50 MHz; `clk_ram` 72 MHz for the SDRAM only). Pixel enable
  6 MHz (`clk_vid_en`, every 4th clock, in the MiSTer top); sound `clk_en_snd` 1.5 MHz.
- Derived clocks: both 6809 are `mc6809i`, clocked by `negedge E` and `negedge Q`;
  `clk_E`, `clk_Q` are registers on `clk_sys` (1.5 MHz, quadrature, from a 4-bit
  counter) in `platform.vhd` and `sonson_soundboard.vhd`. Same class as Exerion 3c.
  The same upstream directory has `mc6809is.v` (same core, one clock with `fallE_en`,
  `fallQ_en` enables; used by the Gyruss, Juno First, TP84 ports). No other process
  on a fabric clock (`rising_edge`/`falling_edge` of `clk_sys` only, VHDL and Verilog).
- ROMs (`sonson.zip`, 121 KB):

  | Region          | Files                       | KB | MiSTer storage            |
  |-----------------|-----------------------------|----|---------------------------|
  | main program    | `ss.01e`-`ss.03e`           | 48 | SDRAM (`cpu1` port)       |
  | sound program   | `ss_6.c11`                  | 8  | SDRAM (`sp` port)         |
  | tiles (gfx1)    | `ss_7.b6`, `ss_8.b5`, 16-bit| 16 | SDRAM (`cpu2` port)       |
  | sprites (gfx2)  | `ss_9.m5`-`ss_14.m2`        | 48 | upstream `rtl/roms/*.hex` |
  | PROMs           | `ssb1`-`ssb5`               | 1  | VHDL constants            |

  - Sprite ROM contents are committed upstream as `rtl/roms/ss_*.hex` (`dprom_2r`
    `init_file`); the MRA downloads them too but the core ignores them.
  - Palette and colour tables are VHDL constants (`platform_pkg.vhd` `pal`,
    `tile_clut`, sprite CLUT), from the PROMs.
  - `vram.hex`, `cram.hex`: initial video RAM contents (not ROM data).
  - SDRAM reads: address-change triggered at 72 MHz, latency varies (1 to about 3
    `clk_sys` cycles, port priority).
  - `sonsonj`: other main program (`ss_0.l9`-`ss_5.j9`, 6 x 8 KB), rest from the
    parent; no MRA upstream.
- Block RAM estimate: main 12, sound 2, tiles 4, sprites 12 (`dprom_2r`, two read
  ports), video and work RAM 4: about 34 of 50 RAMB36.
- Inputs: 4-way joystick, one fire button per player (no second button, no CX78+
  option), 2 players simultaneous (`inputs_p2` from `joystick_1` on MiSTer), coin 1/2,
  start 1/2. DIPs (MRA default bytes `A0,30`, the core gets the inverted byte):
  coinage (4 bits), demo sounds, service, lives (2), bonus (2), difficulty (2), freeze;
  bit 7 (flip, commented out in the MRA) and bits 4, 10 unused: 13 switches.
- Video: 6 MHz pixel, 15.7 kHz; option `status[7]` (`vid_timing`, 55 Hz mode) off by
  default.

## 3. Plan and assumptions (approved, 2026-12-22)

- A. CPUs: `DERIVED` copies `platform.vhd:platform_vivado.vhd`,
  `sonson_soundboard.vhd:sonson_soundboard_vivado.vhd` with `mc6809is` (`CLK` =
  `clk_sys`, `fallE_en`, `fallQ_en` at the `clk_sys` edges where `clk_E`, `clk_Q`
  fall, from the same counter). Upstream files unchanged (Exerion 3d, forks `SPEC.md`
  3e). `clk_E`, `clk_Q` kept as levels where the logic reads them.
- B. ROMs: all from the user romset (`make roms`, `ROMDIR`), `.mem` files, block RAM:
  - `sonson_roms.v` (new): in place of the SDRAM and its download path, the three
    SDRAM read ports as `rom_mem.v` ROMs, read latency one `clk_sys` cycle; tile ROM
    16-bit as the MRA interleave.
  - `dprom_2r_vivado.vhd` (derived): inferable dual-port ROM with the generated
    sprite `.mem` files in place of upstream `rtl/roms/ss_*.hex` (not used).
  - `dpram_vivado.vhd`, `spram_vivado.vhd` (derived): inferable RAMs, `vram.hex`,
    `cram.hex` initial contents kept.
  - PROM constants stay upstream. Latency check (memory rule "SDRAM latency match"):
    tile and CPU reads shorter than on MiSTer; xsim or hardware decides if a delay is
    needed (Irem M62 precedent).
- C. Players: player 1 from the JA joystick and the keyboard (shell); player 2 inputs
  idle (one controller set on the board). Two-player simultaneous play not covered
  (`SURVEY.md`, controls not covered).
- D. DIPs: `dip <= DEFAULT xor sw`, MRA defaults; sw0-sw3 coinage (bits 0-3), sw4
  demo sounds (5), sw5 service (6), sw6-sw7 lives (8, 9), sw8-sw9 bonus (11, 12),
  sw10-sw11 difficulty (13, 14), sw12 freeze (15).
- E. Clock: one MMCM output, 24 MHz exact (VCO 960 MHz, 100 / 5 x 48 / 40), = 2 x 12
  MHz XTAL; core `clk_sys` and shell `clk_vid` (4 x 6 MHz pixel). Seed `machine.conf`
  (`CLK_MHZ=24`) matches.
- F. Sets: `sonson` (default); `sonsonj` by `SET=sonsonj` (other main program files,
  same layout). User (2026-12-22): "approved, include sonsonj".
- G. Orientation horizontal, no flip. License: `basys3/LICENSE` MIT, upstream
  `LICENSE` unchanged (10-Yard Fight, Exerion precedent).
- Verification: `make roms`, `make elab`, `make audit`, `make diffs`, `make check`;
  synthesis-only check with `check_timing` (no_clock 0); user build and hardware test.

## 3a. Base port (2026-12-22, agent)

Fork branch `Port-to-Basys-3` (from `7438fc1`, created by the agent with
`git checkout -b`, forks `SPEC.md`). Deviations from and additions to section 3:

- A: as planned. `cpu_cnt`/`snd_cnt` signals (initial 0) replace the process
  variable; `fallE_en` at counter 2, `fallQ_en` at 14 (the edges where upstream E and
  Q fall); `clk_en_snd` at counter 15 (the original's post-increment 0). The CPUs
  sample D at the `clk_sys` edge (pre-edge values), upstream at the E fall just after
  it (post-edge values): data from the ROMs and RAMs is stable for the whole E cycle,
  so the difference is limited to inputs changing at that edge.
- B: latency check done in the RTL, no delay needed: the CPUs take ROM data 16
  `clk_sys` after the address change (one E cycle), `tilemapctl.vhd` sets `tile_a` at
  pixel x = 2 and samples `tile_d` at x = 7 (20 `clk_sys`). The sprite ROMs keep the
  `dprom_2r` timing (registered address, one clock). Tile words {odd, even image
  byte}: MRA `interleave` map as the 10-Yard Fight generator (hardware pass).
- B: `dpram_vivado.vhd` power-on contents from `sonson_roms_pkg` constants
  (`VRAM_INIT`, `CRAM_INIT`), written by `make roms` from the upstream Intel HEX files:
  Vivado reads no Intel HEX, and a VHDL file read at synthesis depends on the run
  directory. `spram_vivado.vhd` without contents (no instance sets `init_file`).
- B: generated sprite files equal the upstream `rtl/roms/ss_*.hex` (all six), which
  confirms the image offsets.
- F: `sonsonj` has no MRA upstream: `make_sonson_roms.sh` uses the sonson MRA,
  `sonsonj.zip` first; `make_sonson_roms.py` `MAIN_PARTS` replaces the three
  `ss.0?e` parts by `ss_0.l9` ... `ss_5.j7` (6 x 8 KB, by CRC). Order checked: the
  reset vector (0x4000) and the IRQ handler at the sonsonj IRQ vector (0x9148) equal
  sonson's (0x910D).
- Core patches (Vivado or xsim cannot read the upstream form; same logic):
  - `sonson_entity_keyword`: `entity work.vol_table` in `rtl/ym2149/YM2149.vhd`
    (VRFC 10-2945), as Traverse USA, Tropical Angel. The derived sound board copy
    gets the keyword on its two `YM2149` instances.
  - `sonson_condition_operator`: `vid_timing = '1'` (3 lines) in
    `rtl/sonson_video_controller.vhd`: xsim (`make elab`) does not support the
    VHDL-2008 implicit condition (XSIM 43-4187); Vivado synthesis accepts it. Needed
    for verification only. The platform copy has the same change on its scroll
    register write.
- Audio: `snd_l + snd_r` (11 bits unsigned), the MiSTer `AUDIO_MIX` 3 mono mix.
- `.xpr`: 38 HDL files; `mc6809is.v` as SystemVerilog (TP84); core and derived VHDL
  as VHDL-2008; not included: `mc6809i.v`, `cpu09*.vhd`, `sprom.vhd`, `sdram.sv`,
  `pll*`, `Sonson.v`, `SonSon_MiST.sv`.
- Fork patches: `fork_gitignore`, `fork_license` (GPL-2.0 upstream), `fork_makefile`
  (SET default `sonson`), `readme_basys3_section` (upstream `Readme.md`),
  `sonson_build_tcl`, `sonson_roms_sh`, `sonson_roms_py`, `sonson_basys3_readme`.
- XDC: Galaxian form (JXADC 4-0 inputs with pull-ups, no CX78+), no timing
  exceptions (one clock).

Checks (2026-12-22):

- `make roms` for `sonson` and `sonsonj`: passed (main 48 KB, sound 8 KB, tiles 8 K x
  16, six sprite ROMs 8 KB).
- `make elab`: passed (timescale warnings only). `make audit`: no findings.
  `make diffs`, `make check`: passed.
- No synthesis run (not requested). Expected block RAM: about 30 RAMB36 equivalents
  (section 2 estimate); `rom_mem` main ROM DEPTH 48 K (not a power of two, inferred).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-21 | seed (`machine.conf`, zip)   | done                         |
| 2026-12-22 | survey, plan                 | proposed (sections 2, 3)     |
| 2026-12-22 | plan, with sonsonj           | approved (user)              |
| 2026-12-22 | base port (agent)            | roms, elab, audit, check     |
| 2026-12-23 | build, hardware (user)       | pass (sets not stated)       |
