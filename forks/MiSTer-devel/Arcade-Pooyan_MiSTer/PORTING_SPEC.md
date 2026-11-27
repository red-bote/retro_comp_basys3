# Pooyan (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a), build and hardware test passed (user, 2026-11-20).
Assumptions A-F of section 3 to be confirmed by the user (user,
2026-11-20: go ahead with Pooyan on these assumptions).

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Pooyan_MiSTer>                 |
| Commit     | `858c6fb203dafa460cd4746f03584376b7216079` (2026-07-12)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Pooyan.sv` is the MiSTer `emu`           |
| Romsets    | one MRA, `Pooyan.mra`, set `pooyan`                                    |

## 2. Survey (2026-11-20, user clone)

- Core: Pooyan by Dar (DarFPGA), MiSTer port, VHDL. Top `rtl/pooyan.vhd`, main CPU
  T80s (Z80), sound board `pooyan_sound_board.vhd` (T80s, 2 x YM2149), colour PROMs as
  VHDL tables in upstream (`pooyan_palette.vhd`, `pooyan_char_color_lut.vhd`,
  `pooyan_sprite_color_lut.vhd`, not in the download).
- Clocking: MiSTer PLL `clk_sys` 12 MHz (`clock_12`) and `clk_snd` 14.318 MHz
  (`clock_14`). Logic-made clocks: `clock_6` (toggle register on `clock_12`): main
  CPU, video, RAMs, and `clock_6n`. Sound board: `cpu_clock` = `clock_div1(2)`
  (`clock_14` / 8), `ayx_clock` its inverse. Sound command and trigger cross from
  `clock_6` to `clock_14` without synchronizer (edge detector on `clock_14`), the
  11-bit audio from `clock_14` to the MiSTer audio path.
- ROM loading: at run time (`dn_addr` 16-bit, `dn_wr`) into `dpram` instances.
  `dpram.vhd` is the Quartus `altsyncram` file of Pengo and Burger Time. MRA download
  image (56 KB):

| Image         | Parts                 | Instance                  | Decode (dn_addr)   |
|---------------|-----------------------|---------------------------|--------------------|
| 0x0000-0x7FFF | 4 x 8 KB program      | `rom_cpu1`                | (15) = 0           |
| 0x8000-0x8FFF | `8.10g`               | `char_graphics_1`         | (15:12) = 8        |
| 0x9000-0x9FFF | `7.9g`                | `char_graphics_2`         | (15:12) = 9        |
| 0xA000-0xAFFF | `6.9a`                | `sp_graphics_1`           | (15:12) = A        |
| 0xB000-0xBFFF | `5.8a`                | `sp_graphics_2`           | (15:12) = B        |
| 0xC000-0xDFFF | `xx.7a`, `xx.8a`      | sound `rom_cpu1`          | (15:13) = 110      |

- ROM instances `work.dpram` without the `entity` keyword (Vivado VRFC 10-2945).
- DIP switches: no MRA switches. MiSTer top: bank 1 `FF` (1 coin 1 credit), bank 2
  from the menu: `{~demo, ~difficulty(2:0), bonus, cabinet, ~lives(1:0)}`, default
  (all options 0) `F3`.
- Inputs: active high. Video: 3/3/2, syncs active low, pixel 6 MHz, vertical game.
- Audio: 11-bit unsigned (`audio_out`), on `clock_14`.
- Hiscore and pause: MiSTer features, tied off.
- Local romset: `~/roms/pooyan.zip` matches the MRA (CRCs).

## 3. Plan and assumptions

Approach as the Burger Time port, on the shared shell.

Assumptions (user to confirm):

- A. Fresh and independent port, one set, no `SET` variable.
- B. Clocks: one MMCM, VCO 600 MHz: CLKOUT0 41.875 = 14.328 MHz (board 14.31818 MHz,
  +0.07 %, the nearest with 12 and 24 MHz exact from the same VCO), CLKOUT1 50 =
  12 MHz, CLKOUT2 25 = 24 MHz (scan doubler, 4 x pixel).
- C. Logic-made clocks kept as upstream, declared in the XDC as generated clocks
  (`pooyan/clock_6_reg`, /2, and `pooyan/pooyan_sound_board/clock_div1_reg[2]`, /8),
  as Burger Time and Naughty Boy. Clock-enable conversion only if the build or the
  hardware test shows faults.
- D. Sound clock domain (`clock_14`) asynchronous to the core domain (`clock_12`,
  `clock_24`) in the XDC (`set_clock_groups`), as on the board (separate crystal). The
  crossings stay as upstream (no added synchronizers).
- E. DIP switches: sw0-sw7 = bank 2, switch up inverts the MiSTer default bit (`F3`).
  Bank 1 fixed at `FF`.
- F. Flip on sw11 (`vertical_flip`). Player 2 on the player 1 controls.

## 3a. Base port

- `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, `CLK_MHZ=14.328`,
  `CLK2_MHZ=12`, `CLK3_MHZ=24`, `MMCM_D=1`, `MMCM_M=6`, `MMCM_O0=41.875`,
  `MMCM_O1=50`, `MMCM_O2=25`, `DERIVED=dpram.vhd:dpram_vivado.vhd` (the same upstream
  file as Burger Time), `NEW_SRCS="rom_mem.v"`, `B3_SHELL=1`.
- Core patch `pooyan_rom_init`: generic `ROM_INIT` (default false) on `pooyan` and
  `pooyan_sound_board`, `rom_file` names `pooyan_prog/ch1/ch2/sp1/sp2/snd` and the
  `entity` keyword on the six ROM instances, `init_file` declared in `dpram.vhd`.
- Core patch `t80_vector_widths` (first build, Synth 8-509): `ioq and x"7"` in
  `rtl/t80/T80.vhd` (9 bits and 4 bits), mask padded to `"000000111"`, as the Scramble
  and Zaxxon ports. `make elab` did not report it (xvhdl `--relax`).
- `make roms` (`basys3/tools/make_pooyan_roms.sh`, `.py`): download image from the MRA,
  routed through a model of the core's download decode, coverage checked.
- Wrapper `pooyan_basys3.vhd`: MMCM, DIP switches, core, shell (`AUDIO_BITS => 11`,
  `clk_sys` 12 MHz, `clk_vid` 24 MHz, syncs active low). Hiscore and pause tied off.
- XDC: the Burger Time XDC with the generated clocks of section 3 C and the clock
  groups of 3 D in place of the Burger Time clocks.
- Fork files as the Burger Time port. `.xpr` derived from the Burger Time project: T80
  (`T80s`, `T80`, `T80_ALU`, `T80_MCode`, `T80_Reg`), YM2149, `gen_ram`, the colour
  tables, the six ROM files and the package.
- Checks: `make roms` (six ROM files equal the zip parts), `make elab` (no warnings),
  `make check` passed.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-20 | survey, plan, base port (3a) | elab, check, build by user   |
| 2026-11-20 | build (user)                 | Synth 8-509 in t80/T80.vhd   |
| 2026-11-20 | t80_vector_widths patch      | check, build by user         |
| 2026-11-20 | build, hardware test (user)  | pass, WNS 27.564, WHS 0.033  |
| 2026-11-20 | LICENSE upstream list        | fixed (Kangaroo text)        |
| 2026-11-24 | service on btnD (shell SPEC  | elab, check passed, build by |
|            | 13), shell import updated    | user                         |
| 2026-11-26 | hardware retest (user)       | pass                         |
