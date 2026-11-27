# Berzerk (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a), build and hardware test passed (user, 2026-11-20),
romset with the 5c ROM of RC31 (assumption D). Assumptions A-F of section 3 to be
confirmed by the user.

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Berzerk_MiSTer>                |
| Commit     | `96dc6d69db6e9534d69501fcd44f38f013f2e3e1` (2025-12-09)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Berzerk.sv` is the MiSTer `emu`          |
| Romsets    | one MRA, `Berzerk.mra`, set `berzerk`                                  |

## 2. Survey (2026-11-20, user clone)

- Core: Berzerk by Dar (DarFPGA), MiSTer port, VHDL. Top `rtl/berzerk.vhd`, CPU
  T80se (Z80), `video_gen.vhd`, sound effects `berzerk_sound_fx.vhd`, speech
  `berzerk_speech.vhd` (speech ROM in the download). T80 files equal to the Congo
  Bongo port (built in Vivado).
- Clocking: MiSTer PLL `clk_10` (core) and `clk_40` (`clk_sys`: download port of the
  ROMs and the speech ROM, high score port of the work RAM, MiSTer video). Pixel 5 MHz
  (`ena_pixel`, clock enable). Logic-made clock: `cpu_clock` = `hcnt(0)` (pixel counter
  bit 0, `video_gen`, 2.5 MHz): Z80, sound effects, speech. The `hcnt` sequence
  (255 to 448, 511 to 0) keeps bit 0 regular.
- ROM loading: at run time (`dn_addr` 16-bit, bit 15 not decoded) into `dpram`
  (the Quartus `altsyncram` file of Pengo). MRA download image (24 KB):

| Image         | Parts                         | Instance        | Decode (dn_addr)   |
|---------------|-------------------------------|-----------------|--------------------|
| 0x0000-0x3FFF | 1d, 3d, 5d, 6d, 5c (x4)       | `program2`      | (14) = 0           |
| 0x4000-0x47FF | 1c                            | `program1`      | (14:11) = 1000     |
| 0x4800-0x4FFF | 1c (again, not decoded)       | none            |                    |
| 0x5000-0x5FFF | speech 1c, 2c                 | `speech_rom`    | (14:12) = 101      |

- ROM instances `work.dpram` without the `entity` keyword (Vivado VRFC 10-2945).
- Local romset `~/roms/berzerk.zip`: the 5c ROM has CRC c8c665e5 (revision RC31), the
  MRA names CRC e0fab8f5 (RC31A). The other seven ROMs match.
- DIP switches: no MRA switches. MiSTer top: `dip_f2` = {bonus (2 bits), 0000,
  colour test, colour test}, `dip_f3` = {language (2 bits), 0000, crosshair, input
  test}, menu defaults 0. Cabinet input `cocktail` from the menu (0).
- Video: 1 bit per colour plus a common intensity bit `video_hi`, mapped to 3 bits per
  colour by the MiSTer top (colour mode bright, default, or dark). Syncs active low.
- Audio: 16-bit unsigned (sound effects plus speech).
- Inputs: active high. Hiscore (nvram), pause: MiSTer features, tied off.

## 3. Plan and assumptions

Approach as the Burger Time and Pooyan ports, on the shared shell.

Assumptions (user to confirm):

- A. Fresh and independent port, one set, no `SET` variable.
- B. Clocks: one MMCM, VCO 600 MHz, 20 MHz (scan doubler, 4 x 5 MHz pixel) and 10 MHz
  (core), the Missile Command settings. `clk_sys` of the core on the 10 MHz clock (only
  the unused download and high score ports use it on the Basys 3).
- C. `cpu_clock` kept as upstream, declared in the XDC as a generated clock
  (`berzerk/video_gen/hcnt_reg[0]`, /4), as Naughty Boy `hcnt0`.
- D. 5c ROM: revision RC31 (CRC c8c665e5) accepted in place of RC31A (CRC e0fab8f5)
  by `make roms`, with a notice. In the local romset the file is `5c-5` (program ROM
  5, older MAME naming). Compatibility with the other RC31 ROMs to be shown by the
  hardware test.
- E. DIP switches: sw0-sw1 bonus, sw2-sw3 language, sw4 colour test, sw5 input test,
  sw6 crosshair (down = MiSTer default 0). Upright. sw12 colour mode dark.
- F. Player 2 on the player 1 controls.

## 3a. Base port

- `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, `CLK_MHZ=20`, `CLK2_MHZ=10`,
  `MMCM_D=1`, `MMCM_M=6`, `MMCM_O0=30`, `MMCM_O1=60`,
  `DERIVED=dpram.vhd:dpram_vivado.vhd`, `NEW_SRCS="rom_mem.v"`, `B3_SHELL=1`.
- Core patch `berzerk_rom_init`: generic `ROM_INIT` (default false) on `berzerk` and
  `berzerk_speech`, `rom_file` names `berzerk_prog1/prog2/spch` and the `entity`
  keyword on the three ROM instances, `init_file` declared in `dpram.vhd`.
- `make roms` (`basys3/tools/make_berzerk_roms.sh`, `.py`): download image from the
  MRA, routed through a model of the core's download decode, coverage checked, CRC
  alias of assumption D.
- Wrapper `berzerk_basys3.vhd`: MMCM, DIP switches, colour mapping (`colour3`), core,
  shell (`AUDIO_BITS => 16`, `clk_sys` 10 MHz, `clk_vid` 20 MHz, syncs active low).
- XDC: the Pooyan XDC with the generated clock of 3 C in place of the Pooyan clocks.
- `.gitignore`: the upstream file has LF line endings and two more entries than the
  Pengo one, own `fork_gitignore.patch` (same Basys 3 section).
- `.xpr` derived from the Burger Time project: T80 (`T80_Pack`, `T80`, `T80_ALU`,
  `T80_MCode`, `T80_Reg`, `T80se`), `gen_ram`, `video_gen`, `berzerk_sound_fx`,
  `berzerk_speech`, the three ROM files and the package.
- Checks: `make roms` (three ROM files equal the zip parts, 5c of RC31), `make elab`
  (no warnings), `make check` passed. Scan for logical operators on vectors of
  different lengths (Synth 8-509, Pooyan): none found.

## 3b. FRAME outline: stray dot, gaps (user, 2026-11-26)

- Hardware (user): FRAME build shows a stray white dot and gaps in the outline.
- Cause (`rtl/video_gen.vhd`): `vblank` changes at `vcnt` 474 and 32, and `vcnt`
  steps at `hcnt` 255 to 448. `hblank` is 0 from `hcnt` 7 to 454, so a displayed
  line is `hcnt` 7-255 plus 448-454 and spans the `vcnt` step. `vblank` changes 7
  pixels before the end of a displayed line.
  - Top: a 7-pixel piece (`hcnt` 448-454) alone on the first line. FRAME marks it
    as the top line (stray dot, top right). The first full line is not marked (top
    gap) and takes its last pixel from the 7-pixel count (dot at pixel 7, no right
    mark).
  - Bottom: the last line has 249 pixels, `hcnt` 448-454 blanked (bottom right
    corner missing).
  - The game picture has the same piece and short line (core, also upstream).
- xsim (`tb_frame.v`, 2 frames): line 1: 7 displayed, all marked. Line 2: 256
  displayed, marks at 0 and 6 only. Lines 3-224: 256, marks at 0 and 255. Last line:
  249, all marked.
- Candidate (top, no core change): `vblank` to the shell changes only at the rising
  edge of `hblank`. Result: 224 lines of 256 pixels. The 7 pixels at the top right
  are hidden, 7 pixels at the bottom right are shown. Applied (user, 2026-11-26):
  `hblank_d`, `vblank_h` in `berzerk_basys3.vhd`.
- xsim after the fix (2 frames): 224 lines of 256 pixels. Top and bottom lines all
  marked, the other 222 marked at pixel 0 and 255.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-20 | survey, plan, base port (3a) | elab, check, build by user   |
| 2026-11-20 | build, hardware test (user)  | pass, WNS 37.654, WHS 0.072  |
| 2026-11-20 | utilization                  | 9.5 block RAM tiles          |
| 2026-11-20 | LICENSE upstream list        | fixed (Kangaroo text)        |
| 2026-11-26 | FRAME build (user)           | stray dot, gaps (3b)         |
| 2026-11-26 | xsim FRAME, 2 frames (3b)    | vblank 7 px before line end  |
| 2026-11-26 | vblank at hblank start (3b)  | xsim pass, build by user     |
| 2026-11-26 | FRAME build (user)           | outline complete, no dot     |
