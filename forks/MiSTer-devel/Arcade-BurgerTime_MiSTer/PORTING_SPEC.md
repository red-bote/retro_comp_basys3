# Burger Time (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a), build and hardware test passed (user, 2026-11-20).
Assumptions A-F of section 3 to be confirmed by the user (user,
2026-11-19: proceed on reasonable assumptions, revisit later).

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-BurgerTime_MiSTer>             |
| Commit     | `eae5fda528c745b4833a909595caad80ff5b01c3` (2025-12-09)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-BurgerTime.sv` is the MiSTer `emu`       |
| Romsets    | one MRA, `Burger Time (Set 1).mra`, set `btime`                        |

## 2. Survey (2026-11-19, user clone)

- Core: Burger Time by Dar (DarFPGA), MiSTer port, VHDL. Top `rtl/burger_time.vhd`,
  main CPU T65 (6502) with clock enable `cpu_ena`, sound board
  `burger_time_sound.vhd` (T65, 2 x YM2149).
- Clocking: one clock `clock_12` 12 MHz (MiSTer PLL `clk_sys`), `clock_6` a toggle
  register used as clock enable, `clock_12n` (inverted clock) for the main work RAM
  and one video register. Logic-made clocks in the sound board: the sound CPU on
  `clock_500K` (counter bit, 12 MHz / 24), the AY chips and one process on
  `ayx_clock` (counter bit, 12 MHz / 8).
- ROM loading: at run time (`dn_addr` 17-bit, `dn_wr`) into `dpram` instances. MRA
  download image (64 KB):

| Image         | Parts             | Instance             | Decode (dn_addr)         |
|---------------|-------------------|----------------------|--------------------------|
| 0x0000-0x0FFF | `ab14.12h` sound  | sound `program_rom`  | (16:12) = 0              |
| 0x1000-0x3FFF | fill 0xFF         | `program_rom`        | (16:15) = 0, (14:12) > 0 |
| 0x4000-0x7FFF | 4 x 4 KB program  | `program_rom`        | as above                 |
| 0x8000-0xDFFF | 6 x 4 KB graphics | `fg_sp_graphx_1/2/3` | (16:13) = 4, 5, 6        |
| 0xE000-0xF7FF | 3 x 2 KB bg tiles | `bg_graphx_1/2/3`    | (16:11) = 0x1C-0x1E      |
| 0xF800-0xFFFF | `ab03.6b` bg map  | `bg_map`             | (16:11) = 0x1F           |

- The main program ROM has 32 KB address range, 0x1000-0x7FFF written, 0x0000-0x0FFF
  not (0).
- DIP switches: MRA `switches default="00,14"`. The MiSTer top passes
  `dip_sw1 = dsw[0] xor 0x3F` (coinage, test, cross hatch, cabinet) and
  `dip_sw2 = not dsw[1]` (lives, bonus, difficulty, end of rack bonus).
- Inputs: active high, `coin2` from the second MiSTer joystick.
- Video: 3/3/2 colour, syncs active low, pixel 6 MHz (`clock_6`), 272 lines at
  57.44 Hz with `orig_vtiming = 1` (MiSTer default), picture sideways.
- Audio: 11-bit unsigned (`audio_out`).
- Hiscore and pause: MiSTer features, tied off.
- Local romset: `~/roms/btime.zip` matches the MRA (CRCs).

## 3. Plan and assumptions

Approach as the Pengo and Pac-Man ports, on the shared shell.

Assumptions (user to confirm, section 5):

- A. Fresh and independent port.
- B. One set, `btime`, no `SET` variable.
- C. Clocks as Naughty Boy: MMCM 12 MHz core clock, 24 MHz scan doubler clock
  (`clk_vid`, 4 x the 6 MHz pixel rate).
- D. Logic-made sound clocks (`clock_500K`, `ayx_clock`) kept as upstream, declared as
  generated clocks in the XDC (as the Naughty Boy `hcnt0`), so their paths are timed.
  Clock-enable conversion only if the build or the hardware test shows faults.
- E. DIP switches: sw0-sw7 = MRA bank 2 (`dsw[1]`: lives, bonus, difficulty, end of
  rack bonus), switch up inverts the MRA default bit. Bank 1 (coinage, test, cabinet)
  fixed at the MRA default.
- F. Flip on sw11 (`flip_screen`), original vertical timing, CPU speed 1.5 MHz (MiSTer
  defaults).

## 3a. Base port

- `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, `CLK_MHZ=12`, `CLK2_MHZ=24`
  (MMCM settings of Naughty Boy), `DERIVED=dpram.vhd:dpram_vivado.vhd` (the same
  upstream file as Pac-Man), `NEW_SRCS="rom_mem.v"`, `B3_SHELL=1`.
- Core patch `btime_rom_init`: generic `ROM_INIT` (default false) on `burger_time` and
  `burger_time_sound`, `rom_file` names and the `entity` keyword on the nine ROM
  instances, `init_file` declared in `dpram.vhd` (unused).
- `make roms` (`basys3/tools/make_burger_time_roms.sh`, `.py`): download image from the
  MRA, routed through a model of the core's download decode, coverage checked against
  the decode.
- Wrapper `burger_time_basys3.vhd`: MMCM (12, 24 MHz), inputs, DIP switches, core,
  shell (`AUDIO_BITS => 11`, `clk_vid` 24 MHz, syncs active low). Hiscore and pause
  tied off, `coin2` 0, `orig_vtiming` and `cpu_speed` 1.
- XDC: `create_generated_clock` for `clock_div2_reg[4]` (`clock_500k`, /24) and
  `clock_div1_reg[2]` (`ayx_clock`, /8) of `burger_time/burger_tiime_sound`. The
  register names match synthesis: in the first build both clocks are timed, with no
  critical warnings.
- Fork files as the Pengo port (`Makefile`, `.gitignore`, `LICENSE`, `build.tcl`,
  `basys3/README.md`, `README.txt` section). `.xpr` derived from the Naughty Boy project
  (two-clock MMCM): T65, YM2149, `gen_ram`, the nine ROM files and the package.
- Checks: `make roms` (nine ROM files equal the zip parts, the program ROM with 0 at
  0x0000-0x0FFF and the 0xFF fill at 0x1000-0x3FFF), `make elab` (no warnings),
  `make check` passed.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-19 | survey, plan (sections 2-3)  | assumptions A-F open         |
| 2026-11-19 | base port (3a)               | elab, check, build by user   |
| 2026-11-20 | build, hardware test (user)  | pass, WNS 28.535, WHS 0.094  |
| 2026-11-20 | LICENSE upstream list        | fixed (Kangaroo text)        |
| 2026-11-26 | xsim FRAME, 2 frames         | pass, 240 x 253,             |
|            |                              | outline complete             |
| 2026-11-29 | FRAME build, hardware (user) | pass, outline complete       |
