# TraverseUSA Basys 3 port: porting specification

Status: ported, hardware pass on the RCA LED24G45RQ (user, 2026-12-16) and LG
FLATRON L2000CP (user, 2026-12-17); 50 Hz frame kept, no sync on the Dell
1704FPV (3d). Selected outside the shortlist of
`forks/MiSTer-devel/SURVEY.md` 7.3 (user, 2026-12-16): Z80, Irem M52 sound board
(6803, 2 AY, MSM5205) as the Moon Patrol port.

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-TraverseUSA_MiSTer>              |
| Commit     | `b119f658d6ab0259ca9dcc57d085d73aa0300b87` (2026-01-13)                  |
| ZIP_SHA256 | from `make fetch`                                                        |
| SRC_DIR    | `rtl`; root files `Arcade-TraverseUSA.sv`, `files.qip`                   |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-TraverseUSA.sv` is the MiSTer `emu`; core  |
|            | entity `traverse_usa` (`rtl/traverse_usa.vhd`)                           |
| Romsets    | `travrusa.zip` (MRA `Traverse USA- Zippy Race (US).mra`), `shtrider.zip` |
|            | (MRA `Shot Rider (B-Board 89624B-1).mra`); both local                    |
| License    | no `LICENSE` file. Core (c) Dar, "Educational use only, do not           |
|            | redistribute synthesized file with roms"; cpu68 GPL (John E. Kent); T80  |
|            | BSD-style; YM2149 (MikeJ); gen_ram (syntiac)                             |

## 2. Survey (2026-12-16, agent, fork tree `MiSTer-devel/Arcade-TraverseUSA_MiSTer`, master at `b119f65`)

- Core: Dar's Traverse USA (Irem M52, 2019), single VHDL entity `traverse_usa` plus
  `moon_patrol_sound_board.vhd`. Not the PACE code of the Moon Patrol MiSTer core:
  of the sound board, the Moon Patrol port has a later version (1.2, cpu68
  `cpu68_GS_march_2020_falling_edge.vhd`); this tree has the version before 1.0 and
  `cpu68.vhd` 0.8 (2004). `gen_ram.vhd` identical to the Galaga, Bosconian, Pooyan
  ports.
- Files (`files.qip`): `T80/` (`T80s` used), `dpram.vhd` (Quartus `altsyncram`),
  `gen_ram.vhd`, `YM2149.vhd`, `vol_table_array.vhd`, `cpu68.vhd`,
  `moon_patrol_sound_board.vhd`, `traverse_usa.vhd`. No `hiscore.v`, `pause.v`.
  Line endings: CRLF in 18 files (`rtl/`, `README.txt`).
- Clocks: PLL 36 MHz (`clk_sys`, `clock_36`) and 48 MHz (`arcade_video`, `ce_pix`
  48 / 8). One core clock: `clock_36` with enables (`pix_ena` 6 MHz, `cpu_ena` 3 MHz
  from a /12 counter), ROM and RAM ports on `clock_36n`. Sound: `ce_0p895` from the
  top (fractional accumulator, 895 / 36000 of `clk_36`); the sound board divides it
  further (`ce_sh`, cpu68 `hold`). No logic-made clocks found.
- Video: RGB 2/3/3 (`video_r` 2 bits), `video_hs`, `video_vs` active low (pulse
  `'0'`), `video_hblank`, `video_vblank` (active high), `video_csync`,
  `video_blankn` unused by the top. Frame 384 x 282 at 6 MHz. Vertical (MRA
  `vertical (cw)`); flip by DIP (`dip_switch_2(0)`), `shtrider` inverts the vertical
  flip.
- Sound: `audio_out` 11 bits unsigned (MiSTer `{audio, 5'd0}`, `AUDIO_S = 0`).
- ROMs: index 0 download, `dn_addr[16:0]`, same layout for both sets (90 912 bytes):

  | Offset      | Size  | Instance                                         |
  |-------------|-------|--------------------------------------------------|
  | 00000-07FFF | 32 KB | `rom_cpu` (Z80 program)                          |
  | 08000-09FFF | 8 KB  | sound board `cpu_prog_rom` (travrusa: 4 KB x 2)  |
  | 0A000-0FFFF | 3 x 8 | `char_graphics_1..3`                             |
  | 10000-15FFF | 3 x 8 | `sprite_graphics1..3`                            |
  | 16000-161FF | 2 x 256 B | `char_palette_1`, `_2`                       |
  | 16200-162FF | 256 B | `spr_palette`                                    |
  | 16300-1631F | 32 B  | `spr_rgb_lut`                                    |

  Index 1: one byte, set select (`mod_shotrider = (mod == 1)`), to the `shtrider`
  input.
- ROM and RAM instances: `work.dpram` without the `entity` keyword (`rom_cpu`,
  `char_graphics_*`, `sprite_graphics*`, `spr_palette`, `spr_rgb_lut`, sound
  `cpu_prog_rom`); `char_palette_*` with it. RAMs `gen_ram` (wram 4 KB, chrram 4
  KB, sprite RAM 1 KB, two line buffers 256 x 4, sound RAM 128 B). Block RAM
  estimate (RAMB36): ROMs about 23, RAMs 3, shell 1-2: about 28 of 50.
- Inputs (MiSTer top, active high): left, right, gas (button 1), brake (button 2),
  start 1/2, coin; player 2 = player 1 (`joy = joystick_0 | joystick_1`). No up,
  down. No service input other than the DIP.
- DIP: MRA `<switches default="FF,FE,00">`, 16 bits, `dip_switch_1 = sw[0]` (FF),
  `dip_switch_2 = sw[1]` (FE). Per set:
  - travrusa: bits 0-1 fuel lost on collision, 2 fuel consumption, 3 continue, 4-7
    coinage, 8 flip, 9 cabinet, 10 coin mode, 11 speed unit, 12 stop (cheat), 13
    title (Zippy Race / Traverse USA), 14 invulnerability (cheat), 15 service.
  - shtrider: bits 0-2 coin A, 3-4 coin B, 8 flip, 9 speed unit, 11 cabinet, others
    unknown.

## 3. Plan

1. Tooling: `machine.conf` (`DERIVED="dpram.vhd:dpram_vivado.vhd"`,
   `B3_COMMON="rom_mem.v"`, `B3_SHELL=1`). MMCM VCO 720 MHz (100 / 5 x 36): O0 20 =
   36 MHz (`clock_36`, MiSTer rate), O1 30 = 24 MHz (`clk_vid`, 4 x 6 MHz pixel),
   both exact. One core clock as MiSTer; shell `clk_sys` 36, `clk_vid` 24 (Moon
   Patrol precedent: 30 / 24).
2. ROMs at build time: `dpram` generic `init_file` (default "", MiSTer unchanged),
   names on the 12 ROM instances (`travusa_cpu`, `travusa_snd`, `travusa_chr1..3`,
   `travusa_spr1..3`, `travusa_chr_plt1..2`, `travusa_spr_plt`, `travusa_spr_lut`),
   entity keyword where missing. `dpram_vivado.vhd` from the ZigZag port (dual
   clock, `rom_mem.v` for ROM instances). `make roms SET=...` from the MRA (CRC
   search), one bitstream per set (Galaxian and IremM62 precedent).
3. Set select: `make roms` writes `basys3/roms/travusa_roms_pkg.vhd` (no ROM data:
   `SHTRIDER` boolean, DIP default 16 bits); the wrapper drives `shtrider` and the DIP
   defaults from it (Galaxian `galaxian_roms_pkg` precedent).
4. Wrapper `travusa_basys3.vhd` on the shell: `SYS_MHZ` 36, `AUDIO_BITS` 11 unsigned,
   RGB 2/3/3 to 6 bits, syncs active low, blanks active high; `ce_0p895` accumulator
   as the MiSTer top.
5. Inputs (decision C): left/right on stick and arrows; gas on fire (stick fire, Left
   Ctrl) and on up; brake on down. Start btnL/btnR and 1/2, coin btnU and 5.
6. DIP (decision B): sw0-sw11 = DIP bits 0-3 and 8-15 of the set, down = MRA default,
   up inverts (Galaxian scheme). Coinage bits 4-7 fixed at the default (1c/1cr).
   Table per set in `basys3/README.md`.
7. Checks: `make elab`, `make audit`, `make diffs`, `make check`. Bitstream by the
   user.

Decisions (user, 2026-12-16: "go ahead as proposed": A-G as proposed):

- A. Clocks: VCO 720 MHz, 36 / 24 MHz as item 1.
- B. DIP mapping as item 6 (coinage fixed), or sw0-sw7 = dip_switch_2 only.
- C. Controls as item 5 (no second fire button needed: up gas, down brake), or a
  second button on the CX78+ pad (`docs/cx78-two-button.md`) and keyboard X.
- D. Sets: travrusa (default) and shtrider, one bitstream each.
- E. Picture sideways (not rotated), monitor portrait; flip by DIP bit 8 (sw4).
- F. License: port MIT (`LICENSE` at the root, upstream has none); core terms
  ("educational use only", no distribution of a synthesized file with roms) apply to
  the bitstream.
- G. Fork tree: user clone at `b119f65`, branch `Port-to-Basys-3`.

## 3a. Base port (2026-12-16, agent)

Fork tree `MiSTer-devel/Arcade-TraverseUSA_MiSTer` (user clone, master at `b119f65`;
branch `Port-to-Basys-3` to be created by the user). Deviations from section 3:

- Item 5: gas also on Space, brake also on X (shell `kbd_btn`, keyboard third button
  outputs; no shell change). Left and right swapped with sw4 (flip DIP) up, as the
  Galaxian port swaps directions with its flip switch.
- Item 6: Shot Rider coin B spans bits 3-4: sw3 inverts bit 3 only, bit 4 stays at
  the default. DIP labels in `basys3/README.md` are those of the MRA, not checked on
  hardware (travrusa flip screen "On" and cabinet "Cocktail" at the default bits).
- Red 2 bits to the shell as `r & '0'` (3 bits), as the MiSTer top (MAME m52 red
  maximum about 0.87 of full scale).
- `YM2149.vhd`: `vol_table` instance without the entity keyword (VRFC 10-2945):
  patch `travusa_entity_keyword`; `vol_table_array.vhd` before `YM2149.vhd` in the
  `.xpr` (analysis order).
- `README.txt` is CRLF: `readme_basys3_section` rewrites the whole file (CRLF to LF),
  as the ZigZag `.gitignore`.

Core patches: `travusa_rom_init`, `travusa_entity_keyword`. Fork files:
`fork_makefile`, `fork_license`, `fork_gitignore`, `readme_basys3_section`,
`travusa_build_tcl`, `travusa_basys3_readme`, `travusa_roms_sh`, `travusa_roms_py`.
`basys3/`: wrapper, XDC (master constraints, no extra clock constraints: 36 and 24
MHz from one VCO, timed as related clocks), `.xpr` (T80s, `gen_ram`,
`vol_table_array`, `YM2149`, `cpu68`, sound board, core, 12 `.mem`,
`travusa_roms_pkg.vhd`), `dpram_vivado.vhd` (ZigZag copy, same `rtl/dpram.vhd`).

Checks: `make roms` for travrusa and shtrider (12 `.mem` each, 90 912 bytes;
package `SHTRIDER` '0' / '1', `DIP_DEFAULT` x"FEFF"), `make elab` passed (dup-assoc
clean), `make audit` no finding, `make diffs`, `make check` passed. Not run: `make
quartus`. Synthesis-only checks (vector widths, Synth 8-509 as ZigZag build 1) not
covered by `make elab`.

## 3b. First build (2026-12-16, user)

- Synth 8-509 in `rtl/T80/T80.vhd` (`ioq and x"7"`, 9 bits against 4): patch
  `t80_vector_widths`, mask `"000000111"`, the same change as in 10 other forks
  (Galaxian, Gyruss, Donkey Kong, ...). `make elab`, `make check` passed.
- Not caught by `make elab` (xsim reports the length mismatch only at run time).
  Added (user, 2026-12-16): `vhdl_lint.py t80-ioq`, run by `make elab`
  (`forks/SPEC.md` section 5).

## 3c. F5 outline: top edge, bottom gap (2026-12-16)

- Hardware (user, build 2): F5 outline loses most of the top edge, small gap in the
  bottom edge.
- Cause (`rtl/traverse_usa.vhd`, agent reading, no xsim): `hcnt` runs 128-511,
  `vcnt` steps at the 511 to 128 wrap. `hblank` ends at `hcnt` 274 and starts at
  130, so a displayed line is `hcnt` 274-511 plus 128-130 and spans the `vcnt` step.
  `vblank` changes with `vcnt` (at 256 and 200), 1-2 pixels into the 128-130 piece:
  a 1-2 pixel piece above the first line (marked as the top line), a last line 1-2
  pixels short. Upstream core, also in the game picture. Berzerk pattern (its
  PORTING_SPEC 3b), Centipede 3g.
- Fix (user, 2026-12-16, wrapper only): `vblank_h`, `vblank` taken at the rising
  edge of `hblank` (`hblank_d`), to the shell. Expected: 256 full lines. `make
  elab`, `make diffs`, `make check` passed.
- Build 3 (user, 10:32): WNS 6.264 ns, WHS 0.043 ns; 3626 LUT, 1757 FF, 27 BRAM, 1
  DSP (`metrics.csv`). RCA LED24G45RQ: outline complete, picture good, hardware pass
  (user, 2026-12-16).

## 3d. Dell 1704FPV: no sync (user, 2026-12-16)

- Hardware (user): Dell UltraSharp 1704FPV does not sync; the RCA LED24G45RQ does.
- Hardware (user, 2026-12-17): LG FLATRON L2000CP syncs, display is good.
- Frame timing (`rtl/traverse_usa.vhd`, agent reading): `hcnt` 0x080-0x1FF, 384
  pixels at 6 MHz (36 MHz / 6): 64 us, 15.625 kHz, 31.25 kHz doubled. `vcnt` restarts
  at 0x0C8 (comment: `0x0E6` from M52 schematics, replaced upstream): 0x0C8-0x1FF,
  312 lines, 19.97 ms, 50.1 Hz. The platform rule (README 6.3) is 56 to 61 Hz; the
  upstream schematic value 0x0E6 (282 lines) gives 55.4 Hz at 6 MHz, 56.7 Hz at
  6.144 MHz (MAME `travrusa`: 18.432 MHz / 3, 384 x 282).
- Vertical sync at `vcnt` 220 (`vsync_cnt`), inside 0x0C8-0x0E5: with 0x0E6 the line
  is never reached (no vsync), so a restart change needs a new sync line too.
- Upstream note: fewer lines leave the CPU less time for the sprite RAM ("Reducing
  line count will result in missing sprites"); 0x0C8 adds 30 lines over the
  schematic.
- Decision (user, 2026-12-16): upstream timing kept (option A of three: keep and
  document; schematic 282 lines at 6.144 MHz, core patch, sprite risk; faster clock).
  `basys3/README.md` section "Video timing": 50.1 Hz, monitors checked. Other
  monitors rechecked as they become available.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | survey, spec, plan           | decisions open               |
| 2026-12-16 | decisions A-G (user)         | as proposed                  |
| 2026-12-16 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-16 | build 1 (user)               | Synth 8-509 T80; fixed (3b)  |
| 2026-12-16 | build 2, F5 outline (user)   | top/bottom gaps; vblank fix  |
|            |                              | (3c)                         |
| 2026-12-16 | build 3, hardware (user)     | RCA pass; Dell 1704FPV no    |
|            |                              | sync (3d)                    |
| 2026-12-16 | 50 Hz decision (user)        | kept, README documented      |
| 2026-12-17 | monitor check (user)         | LG FLATRON L2000CP display   |
|            |                              | good                         |
