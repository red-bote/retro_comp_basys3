# Pengo (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a), build and hardware test passed (user, 2026-11-20).
Assumptions A-F of section 3 to be confirmed by the user (user,
2026-11-19: proceed on reasonable assumptions, revisit later).

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Pengo_MiSTer>                  |
| Commit     | `c38566d6ce3dc15908f80cc2b0b803109c8d6c5c` (2025-12-09)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Pengo.sv` is the MiSTer `emu`            |
| Romsets    | one MRA, `Pengo (Set 1, Rev C).mra`, set `pengo`                       |

## 2. Survey (2026-11-19, user clone)

- Core: the MikeJ Pac-Man model adapted to the Sega Pengo board, VHDL. Top
  `rtl/pengo.vhd` (entity `PENGO`), T80 CPU (`T80sed`), Sega program decryption at run
  time (`sega_decode.vhd`), Namco WSG sound (`pacman_audio.vhd`, as the Pac-Man core
  without the Jr. Pac-Man path), video `pengo_video.vhd`.
- Shared with the Pac-Man port: `rtl/cpu/T80*` (identical), `dpram.vhd` (identical to
  the Pac-Man upstream file), the WSG.
- Clocking: one clock `clk_sys` 24 MHz (MiSTer PLL) with the clock enable `ce_6m` (/4).
  The board: 18.432 MHz, pixel clock /3 = 6.144 MHz, CPU /6 = 3.072 MHz.
- ROM loading: at run time (`dn_addr` 16-bit, `dn_wr`) into `dpram` instances. MRA
  download image (50,720 bytes) and the core's decode:

| Image         | Parts               | Instance             | Decode (dn_addr)         |
|---------------|---------------------|----------------------|--------------------------|
| 0x0000-0x7FFF | 8 x 4 KB program    | `u_program_rom` 15,8 | (15) = 0                 |
| 0x8000-0xBFFF | 2 x 8 KB graphics   | `char_rom_5ef` 14,8  | (15:14) = 10             |
| 0xC000-0xC3FF | `pr1634.88` lookup  | `col_rom_4a` 9,8     | (15:14) = 11, (11:9) = 0 |
| 0xC400-0xC4FF | `pr1635.51` wave    | `audio_rom_1m` 8,8   | (15:14) = 11, (10:8) = 4 |
| 0xC500-0xC5FF | `pr1636.70` wave 2  | none (unused)        |                          |
| 0xC600-0xC61F | `pr1633.78` palette | `col_rom_7f` 5,8     | (15:14) = 11, (10:9) = 3 |

- The lookup PROM is 1 KB, the core keeps its first 512 bytes (C000-C1FF).
- DIP switches: the MiSTer top builds `dipsw1` from OSD options (`m_dip`), `dipsw2`
  fixed `11001100` (coinage). The MRA has no `switches` entry.
- Inputs: `in0`, `in1` active low. Upstream wires player 2 fire to the start 1 button
  (`m_fire_2 = joy[5]`).
- Video: 3/3/2 colour, syncs active high, picture sideways (vertical game).
- Audio: 8-bit unsigned (`O_AUDIO`).
- Hiscore and pause: MiSTer features, tied off as the Pac-Man port.
- Local romset: `~/roms/pengo.zip` matches the MRA (CRCs).

## 3. Plan and assumptions

Approach as the Pac-Man port (sections 3a-3c of its spec), on the shared shell.

Assumptions (user to confirm, section 5):

- A. Fresh and independent port, no code from other Pengo ports.
- B. One set, `pengo` (the MRA of this repo), no `SET` variable.
- C. Clock 24.576 MHz (pixel 6.144 MHz, CPU 3.072 MHz as the board), not the MiSTer
  24 MHz.
- D. DIP switches on sw0-sw7 as the MiSTer OSD options, switch down = MiSTer default:
  sw0 bonus 50000, sw1 demo sounds off, sw2 cocktail, sw3-sw4 lives (2 + value),
  sw5 rack test, sw6-sw7 difficulty. `dipsw2` fixed as the MiSTer top.
- E. Player 2 fire on the player 1 fire button (upright cabinet, alternating players),
  not on start 1 as upstream.
- F. Flip on sw11 (`flip_screen`), as the Pac-Man port.

## 3a. Base port

- `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, `CLK_MHZ=24.576`,
  `DERIVED=dpram.vhd:dpram_vivado.vhd` (as Pac-Man, same upstream file),
  `NEW_SRCS="rom_mem.v"`, `B3_SHELL=1`.
- Core patch `pengo_rom_init`: generic `ROM_INIT` (default false, MiSTer unchanged) on
  `PENGO`, `PENGO_VIDEO`, `PACMAN_AUDIO`, `rom_file` names on the five ROM instances
  (`pengo_prog`, `pengo_gfx`, `pengo_clut`, `pengo_wave`, `pengo_pal`), `init_file`
  declared in `dpram.vhd` (unused).
- Core patch `pengo_entity_keyword`: the `entity` keyword on the five other `work.dpram`
  instances (VRFC 10-2945). The name sorts before `pengo_rom_init`, the patches do not
  overlap.
- `make roms` (`basys3/tools/make_pengo_roms.sh`, `make_pengo_roms.py`): download image
  from the MRA (parts by CRC), routed through a model of the core's download decode
  (last write wins, full-coverage check), as Pac-Man section 3b.
- Wrapper `pengo_basys3.vhd`: MMCM, `ce_6m` (/4), inputs, DIP switches, core, shell
  (`AUDIO_BITS => 8`, `SYNC_HIGH => true`). Hiscore, pause and the h/v offsets tied
  off.
- Fork files as the Pac-Man port: `Makefile` (one set, `basys3/pengo_basys3.bit`),
  `.gitignore`, `LICENSE`, `basys3/build.tcl` (copies), `basys3/README.md`,
  `README.txt` section. `.xpr` derived from the Pac-Man project (sn76489, ym2149,
  descrambler and vram_addr removed, `sega_decode.vhd` added).
- Checks: `make roms` (five ROM files equal the zip parts: program, graphics, first
  512 bytes of the lookup PROM, wave, palette), `make elab` (no warnings),
  `make check` passed.

## 3b. 289 displayed pixels per line (2026-11-27)

- xsim FRAME (2 frames): 224 lines of 289 samples. The hardware shows 288.
- Cause (`rtl/pengo_video.vhd`, upstream since eb6f72e "new sys, release"):
  `O_HBLANK <= vout_hblank and vout_hblank_t1`. `vout_hblank_t1` is `vout_hblank`
  one pixel later, so `O_HBLANK` rises one pixel after `vout_hblank` and falls with
  it: 95 blank pixels per line instead of 96.
- The extra pixel is the last of each line. `final_col` is 0 while `vout_hblank` is
  1, palette entries 0 and 16 are 00: the column is black. FRAME marks it as the last
  pixel, one column beyond the game picture.
- Pac-Man core (same hardware family): `O_HBLANK` set at hcnt 097, cleared at 0F7,
  the same timing as `vout_hblank`: 288 pixels.
- Candidates: no change (one black column), or core patch `O_HBLANK <= vout_hblank`
  (as the Pac-Man core). Applied (user, 2026-11-27): `patches/pengo_hblank.patch`,
  README core changes bullet.
- xsim after the patch (2 frames): 224 lines of 288 pixels, first sample unchanged,
  outline complete.

## 3c. Blanking behind HBLANK_288 (2026-12-09, core file rule)

Rule (user, 2026-12-09, `forks/SPEC.md` section 1, core files): MiSTer core files
change only where the Basys 3 needs it, the default path is the upstream code. 3b
changed `O_HBLANK` for MiSTer as well (user decision 2026-11-27, before the rule).

- Fork tree re-cloned (user), `make port`, `make check` passed, port committed
  (`d7d7e2f`, user).
- Generic `HBLANK_288 : boolean := false` on `PENGO` and `PENGO_VIDEO`, mapped to
  `u_video`. `PENGO_VIDEO`: `if HBLANK_288 generate` `O_HBLANK <= vout_hblank`, `if not
  HBLANK_288 generate` the upstream line unchanged. Wrapper `HBLANK_288 => true`.
- Patches: the declarations and the map line are in `pengo_rom_init.patch` (same
  lines as `ROM_INIT`, patches must not overlap), the selection in
  `pengo_hblank.patch`. Regeneration order: `pengo_rom_init` with the old
  `pengo_hblank` line in the tree, then `pengo_hblank`.
- READMEs: `basys3/README.md` core changes and `README.txt` Basys 3 section.
- Checks: `make elab` (wrapper, true) passed, `PENGO` alone (`xpr_elab.py`, defaults
  false) passed, `make diffs` (wrapper patch, 1 line), `make check` passed.
- Basys 3 logic unchanged from 3b. Hardware test passed (user, 2026-12-09). Open:
  Quartus against upstream `c38566d` (batch, `forks/SPEC.md` section 7).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-19 | survey, plan (sections 2-3)  | assumptions A-F open         |
| 2026-11-19 | base port (3a)               | elab, check, build by user   |
| 2026-11-20 | build, hardware test (user)  | pass, WNS 24.930, WHS 0.076  |
| 2026-11-20 | LICENSE upstream list        | fixed (Kangaroo text)        |
| 2026-11-26 | xsim FRAME, 2 frames         | pass, 224 x 289,             |
|            |                              | outline complete             |
| 2026-11-27 | 289 pixels per line (3b)     | cause found                  |
| 2026-11-27 | `pengo_hblank` patch (3b)    | xsim 224 x 288, check, elab  |
|            |                              | passed, build by user        |
| 2026-11-27 | FRAME build (user)           | outline complete, 288 pixels |
| 2026-12-09 | HBLANK_288 generic (3c)      | elab both, check passed      |
| 2026-12-09 | HBLANK_288 build, hardware   | pass                         |
|            | test (user)                  |                              |
