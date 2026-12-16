# TropicalAngel (MiSTer) Basys 3 port: porting specification

Status: ported, hardware pass for `troangel` (user, 2026-12-16: "works as
advertised"); `newtangl` not built. Romsets `troangel.zip` (user, 2026-12-16) and
`newtangl.zip` in `ROMDIR`.

Selected outside the shortlist of `forks/MiSTer-devel/SURVEY.md` 7.3 (user,
2026-12-16: "go for Tropical Angel"): Z80, Irem sound board (6803, 2 AY, MSM5205) as
the Traverse USA and Moon Patrol ports.

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-TropicalAngel_MiSTer>            |
| Commit     | `dc741e920ac33adc5a1fad8fba3241b513d893a9` (2026-10-08)                  |
| SRC_DIR    | `rtl`; root file `Arcade-TropicalAngel.sv` (MiSTer `emu`)                |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3; core entity `TropicalAngel` (`rtl/TropicalAngel.vhd`) |
| Romsets    | `Tropical Angel.mra` (`troangel`), `_alternatives/.../New Tropical       |
|            | Angel.mra` (`newtangl`, clone: shares 10 ROMs with `troangel`)            |
| License    | GPL-2.0 (`LICENSE`); core by Slingshot after Dar's Traverse USA; cpu68   |
|            | (John E. Kent), T80, YM2149 (MikeJ), jt5205 (Jose Tejada, GPL-3.0)       |

## 2. Survey (2026-12-16, agent, clone `MiSTer-devel/Arcade-TropicalAngel_MiSTer`, branch `Port-to-Basys-3` from the commit above)

- Core: Irem M57, `TropicalAngel.vhd` (Traverse USA video and CPU design), sound
  board `moon_patrol_sound_board.vhd` ("IREM M52 SOUNDC Board", a later version than
  Traverse USA's: external sound ROM with `snd_rom_vma`, MSM5205 by `jt5205`, a
  start-up reset counter of 1 000 000 E clocks, about 1.1 s). `cpu68.vhd` in
  `rtl/6800/` (differs from the Traverse USA copy). Line endings LF in all `rtl/`
  HDL (CRLF only in `.gitignore`, `Readme.md`, `files.qip`, the PLL files).
- Clocks (MiSTer PLL): `clk_sys` 36.864 MHz (`clock_36`: core, enables `pix_ena`
  6.144 MHz and `cpu_ena` 3.072 MHz from a /12 counter, RAM and ROM ports on
  `clock_36n`), `clk_mem` 73.728 MHz (SDRAM, `CEGen`), `clk_vid` 49.152 MHz
  (`ce_pix` / 8). Line 16.0 kHz (384 pixels), frame 56.74 Hz.
- Logic-made clock: `clock_0p895` = `CEGen` pulse (one `clk_mem` period high,
  accumulator 894 886 / 73 727 996, falling edge of `clk_mem`) drives the sound board
  as its clock `clock_E` (cpu68, AY ports, `jt5205` `clk`, all `rising_edge`).
- ROMs (MRA index 0, 0x1C320 bytes):
  - Outside the core, in MiSTer SDRAM: main CPU 32 KB (`cpu_rom_addr`, 0x00000),
    sound CPU 8 KB (`snd_rom_addr`, 0x08000), sprites 48 KB (0x10000, 3 ROMs of 16 KB
    as 24 bits of a 32-bit word, `sp_addr` 15 bits, bit 14 always 0).
  - In the core, `dpram` loaded through `dl_addr` / `dl_wr`: character graphics 3 x
    8 KB (0x0A000), character palettes 2 x 256 B (0x1C000), sprite palette 256 B
    (0x1C200), sprite colour table 32 B (0x1C300).
- ROM timing: sprite ROM address `sp_addr` set at sprite step 2 (`spr_hcnt(2:0) =
  "010"`), data taken at step 7: 5 sprite steps (10 `clock_36` periods); the address
  is stable until the next step 2. A block RAM read in one clock gives the same
  register contents as the SDRAM (no latency to reproduce, unlike Irem M62). Main CPU
  ROM read at `cpu_ena` (12 clocks per CPU clock); sound ROM read by the cpu68 at the
  next E edge (about 41 `clock_36` periods).
- `rtl/dpram.vhd`: generic VHDL (`dWidth`, `aWidth`, RAM written from two processes):
  the Congo Bongo, Zaxxon, Defender form; their Vivado copy (`dpram_vivado.vhd`,
  `init_file`, shared variable) applies.
- Inputs (active low in the core): `input_0` coin 1, start 1/2; `input_1` gas (7),
  reverse (5), up, down, left, right; `input_2` player 2 and coin 2. MRA: 2-way
  joystick, 2 buttons (Gas, Reverse).
- DIP switches (MRA, default `00,02`, the core gets the inverse): DSW1 bits 0-1 time,
  2 crash loss time, 3 background sound, 4-7 coinage; DSW2 8 flip screen, 9 cabinet
  (1 upright, default), 10 coin mode, 11 analog accelerator, 12 stop mode (cheat), 13
  unused, 14 invulnerability (cheat), 15 service mode.
- Video: RGB 2/3/3; OSD colour palette Original (default) / Alternate swaps the red
  bits in the MiSTer top. `hblank` at `hcnt` 128-272, `vblank` at `vcnt` 495-256.
- Audio: 11 bits unsigned (`audio(11 downto 1)` of AY1 + AY2 + MSM5205).
- No hiscore, pause, NVRAM.
- Block RAM estimate (36 Kb tiles): main 8, sound 2, characters 6, sprites 12,
  palettes and core RAMs about 5: about 33 of 50.

## 3. Plan and assumptions (approved by the user, 2026-12-16: "As proposed")

Approach as the Traverse USA port (Z80, Irem sound board), ROMs outside the core in
the wrapper as the Irem M62 port.

- A. Sets: `troangel` (default) and `newtangl` (`SET=newtangl`), one bitstream per
  set; both need `troangel.zip` in `ROMDIR` (user to supply).
- B. Clocks: one MMCM, VCO 958.33 MHz (100 / 3 x 28.75): O0 26 = 36.859 MHz
  (`clock_36`, -0.014 %), O1 39 = 24.573 MHz (scan doubler, 4 x pixel). Sound
  enable as the MiSTer `CEGen`: accumulator 894 886 / 36 864 000 on `clock_36`.
- C. Sound board clock `clock_E` kept as upstream (no core change, precedent ATetris
  D, Moon Patrol C): the enable pulse of B used as a clock (global buffer), declared
  in the XDC as a generated clock (`-divide_by 41`, the shorter of the 41 / 42-period
  spacings) and asynchronous to `clock_36` (crossings: sound command, sound ROM data,
  audio; all held for many clocks). Alternative: core patch to a clock enable on
  `clock_36` (cpu68 `hold`, `jt5205` `cen`, YM2149 `ENA`), as the Traverse USA board;
  only on a timing or hardware fault.
- D. ROMs outside the core: block RAM ROMs in the wrapper (`rom_mem.v`, B3_COMMON),
  main 32 KB and sound 8 KB on `clock_36n` as the core RAMs, sprites 16 K x 24 bits on
  `clock_36`. No core change.
- E. ROMs in the core: core patch `troangel_rom_init`: `dpram` generic `init_file`
  (default "", MiSTer unchanged), names on the 7 instances (`troangel_chr1..3`,
  `troangel_chr_pal_l`, `troangel_chr_pal_h`, `troangel_spr_pal`,
  `troangel_spr_lut`); `dpram_vivado.vhd` (DERIVED) from the Congo Bongo copy.
- F. ROM generator: MRA index 0 through a model of the MiSTer download map (top
  `ROM structure` and the core `dl_addr` decode), CRC search in the zips.
- G. DIP switches (Traverse USA scheme): sw0-sw3 = DSW1 bits 0-3, sw4-sw11 = DSW2 bits
  8-15; down = MRA default, up inverts. Coinage bits 4-7 fixed at 1 coin / 1 player.
- H. Controls: left / right and up / down on stick and arrows; gas on fire (stick
  fire, Left Ctrl); reverse on X and Space; second button on the CX78+ pad with sw12
  up (TP84 form, JXADC 4 as IOBUF). Start btnL / btnR and 1 / 2, coin btnU / btnD and
  5. Player 2 on the player 1 controls.
- I. Colours: MiSTer palette Original (red `r1 r0 r0`), red, green, blue 3 bits to
  the shell. Upright, horizontal; flip screen by the DIP (sw4).
- J. Blanking: core `hblank` / `vblank` to the shell; checked on hardware (stray
  pixels at the top or bottom as Berzerk 3b would need a wrapper fix).
- K. License: upstream root `LICENSE` (GPL-2.0) unchanged; port MIT for the Basys 3
  additions in `basys3/LICENSE` (Mr. Do precedent).

Steps: `machine.conf` (pin archive); meta seeded from Traverse USA (wrapper, XDC,
`.xpr`, scripts) and Congo Bongo (`dpram_vivado.vhd`); core patch; `make roms`,
`make elab`, `make audit`, `make check`; build and hardware test by the user.

## 3a. Base port (2026-12-16, agent)

Deviations from section 3:

- B, C (changed, Irem M62 precedent, same sound board): the sound board clock is not
  the accumulator pulse but a regular divided clock. Third MMCM output O2 63 = 15.212
  MHz, divided by 17 in the top (high 8, low 9 periods) = 894.80 kHz (MiSTer 894.886,
  -96 ppm), BUFG, XDC `create_generated_clock -name clock_e` on `aud_clk_r_reg`
  (edges {1 17 35}); clock groups: {`clock_e`, `clk_out3`} asynchronous to
  `clk_out1`. Reason: a one-period pulse with 41/42-period spacing has no exact
  generated-clock form and a 27 ns high time on a global clock.
- D: sound ROM on `clk_out3` (the `clock_e` source, timed against it), main CPU and
  sprite ROMs on `clock_36` (`rom_mem.v`, XPM, single port).
- Audio from the `clock_e` domain to `clock_36`: taken after the falling edge of
  `aud_clk_r` (2-FF synchronized), 8 `clk_out3` periods after the rising edge that
  changed it. Upstream MiSTer samples it directly.
- J (closed by analysis): `hblank` starts at `hcnt` 128 at the pixel where `vcnt`
  and `vblank` change (Traverse USA: `hblank` at 130, wrapper fix). Blanks passed to
  the shell unchanged; F5 outline check on hardware.
- G: `DIP_DEFAULT` from `troangel_roms_pkg` (MRA `switches default`, both sets
  x"0200").
- K: upstream root `LICENSE` (GPL-2.0): port license in `basys3/LICENSE` (Mr. Do
  form, `fork_license`).
- `dpram_vivado.vhd`: written for this core (the Congo Bongo copy is write-first,
  this `dpram` is read-first): `rom_mem.v` for instances with `init_file`, port b
  unused (`PORT_B` 0); RAM as a shared variable, read-first.
- `YM2149.vhd`: `vol_table` instance without the entity keyword (VRFC 10-2945):
  patch `troangel_entity_keyword` (Traverse USA precedent).
- `machine.conf`: `CLK_MHZ` 36.859, `CLK2_MHZ` 24.5726, `CLK3_MHZ` 15.2116 (the
  actual MMCM rates; `clk_wiz.tcl` checks them to 1 kHz).
- Sprite ROM packing (MiSTer `sdram.sv` port 2 and `sp_q`): 24-bit word, bits 7-0
  ROMs 5j/5h, 15-8 5e/5d, 23-16 5c/5a; `sp_graphx32_do` = x"00" & word.
- `.gitignore`, `Readme.md` (CRLF upstream): lines added in CRLF.

Core patches: `troangel_rom_init` (`dpram` generic `init_file`, names on the 7 ROM
instances), `troangel_entity_keyword`. Fork files: `fork_makefile`, `fork_license`
(`basys3/LICENSE`), `fork_gitignore`, `readme_basys3_section`, `troangel_build_tcl`,
`troangel_basys3_readme`, `troangel_roms_sh`, `troangel_roms_py`. `basys3/`: wrapper,
XDC (`clock_e`, CX78+ pull-downs on JXADC 5 and 6), `.xpr` (T80se, `gen_ram`,
YM2149, cpu68, jt5205, sound board, core, 10 `.mem`, `troangel_roms_pkg.vhd`),
`dpram_vivado.vhd`.

Checks: `make roms` troangel and newtangl (13 ROMs of troangel compared with the zip
parts: equal, sprite planes included); `make elab` passed (no warnings); `make
audit` no finding; `make diffs`; `make check` passed. Not run: `make quartus`.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | clone, survey, plan          | approved (section 3)         |
| 2026-12-16 | base port (3a)               | roms, elab, audit, check     |
| 2026-12-16 | build troangel, hardware     | pass; WNS 5.814, WHS 0.039,  |
|            | test (user)                  | 3789 LUT, 33 BRAM, 1 DSP;    |
|            |                              | check_timing: no_clock 0,    |
|            |                              | unconstrained endpoints 0    |
