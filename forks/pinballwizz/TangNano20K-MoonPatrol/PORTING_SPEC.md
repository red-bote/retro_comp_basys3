# Moon Patrol Basys 3 port: porting specification

Status: base port tested on hardware (user, 2026-11-06, section 3c).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/pinballwizz/TangNano20K-MoonPatrol>                  |
| Commit     | `aab7b5f4746301f3ac4c8e881282365c1b78a4d7` (2025-12-11)                  |
| ZIP_SHA256 | `5495ffdcbd51ead0d1cecc255c4f601bce0a4842c7dc094ed4d2d4e511f1329e`       |
| SRC_DIR    | `TangNano20K-MoonPatrol`                                                 |
| Board      | Tang Nano 20K (GW2AR-18), Gowin project                                  |
| Board top  | `src/TN20K-MoonPatrol.vhd`                                               |
| Romset     | `mpatrol.zip` (MAME `mpatrol`), local in `~/roms`                        |

## 2. Survey (2026-11-05, archive in `dloads/`)

- Core: MiST Moon Patrol (2017) on the PACE framework (`mpatrol_top.vhd`, `platform*`,
  `Graphics.vhd`, `iremm52_video_controller.vhd`, tile, bitmap and sprite controllers,
  no license headers). Sound: `moon_patrol_sound_board.vhd` (darfpga, educational use
  only) with the 6803 `cpu68_GS_march_2020_falling_edge.vhd` (John Kent, GPL) and two
  `YM2149_linmix_sep.vhd` (MikeJ, BSD-style). CPU: T80 (BSD-style). MiST scandoubler
  (GPL-3.0 or later). `dpram.v`, `spram.v` (OHDL 1.0).
- Clocking (Tang): 48 MHz input, rPLLs to 36 MHz, 6 MHz and 7.385 MHz, toggle
  flip-flops in logic to 24, 12, 18, 9 and 3.692 MHz, more dividers in the sound board
  (1.85 and 0.92 MHz). About 11 clock nets. The 6803 runs on a falling edge of a
  logic-made clock, the YM2149s on it with `ENA = '1'`. Pixel clock 6.0 MHz (original
  6.144), sound 3.692 MHz (original 3.579545).
- Survey finding, not confirmed: the Z80 clock enable is `clk_sys / 2` = 18 MHz
  (`clk_div.vhd`, `platform_pkg.vhd:30-34`), not the 3.072 MHz its name says. The
  upstream readme asks for several resets after power-on for correct graphics.
- Original hardware (MAME `m52.cpp` and `irem.cpp`, to be checked in the source): 18.432
  MHz master, Z80 3.072 MHz, pixel 6.144 MHz, 384 x 282 total (56.7 Hz). Sound: M6803
  on 3.579545 MHz (E 0.895 MHz), two AY-3-8910 at 0.895 MHz, MSM5205 at 384 kHz.
- Video: 384 x 282 at 6 MHz, syncs active high, 4-bit colour (truncated to 3/3/2 in the
  Tang top). Scan doubler on `clock_24`, not related to the pixel clock (crossing
  without synchronizers), `scanlines => "00"` literal. Palettes are constants in
  `platform_pkg.vhd` (no colour PROMs needed).
- ROMs: 12 x 4 KB from `make_mpatrol_proms.bat` (CPU 4, chars 2, sprites 2 as dual-port
  entities, backgrounds 3, sound 1), 48 KB. RAMs: VRAM, CRAM 1 K x 8 dual-port, WRAM 2 K
  x 8, sound 128 x 8, scan doubler. Estimate 15 of 50 RAMB36: fits.
- Gowin specifics: rPLLs. Vivado issues: literals and qualified expressions on Verilog
  ports (`scanlines`, `dpram` data and write enable), expressions in port maps
  (VHDL-2008), unassociated `inout` ports of `kbd_joystick`, undriven `clk(2..3)` with
  reset flip-flops on them.
- Board top: keyboard only (arrows, LCtrl, 1, 2, 5), P2 shares P1, service tied off,
  DIP constants in `mpatrol_top.vhd:74-75` (`"11111110"`, `"11111011"`), audio 13-bit sum
  to a delta-sigma DAC on `clock_12` (crossing without synchronizer).

## 3. Decisions (open, user)

1. Clocking. More work than the Pac-Man family: logic-made clocks in the board top and
   the sound board, a falling-edge 6803. Options:
   - a. Base port on one MMCM clock with the logic-made clocks kept, conversion to clock
     enables afterwards, one fix per commit (as DKJr).
   - b. Clock enables in the base port: Z80, pixel, scan doubler, DAC and PS/2 rates
     from one system clock (e.g. 36.864 MHz = 2 x 18.432), sound 3.579545 MHz as a
     fractional enable, 6803 and sound board converted.
2. Z80 speed: check the 18 MHz finding against the MiST original and MAME before any fix.
3. VGA: `scandoubler_vga.v` from the base port on. Needs a `V_TOTAL` parameter (282
   source lines = 564 output lines at 56.7 Hz, inside the VGA window of 56-61 Hz).
4. Switches and Pmods as the Pac-Man family, joystick on JA, PmodAMP2 on JXADC.
5. Plain upstream clone at `pinballwiz/TangNano20K-MoonPatrol`, branch
   `Port-to-Basys-3`, GitHub fork later.

## 3a. Decisions (user, 2026-11-05)

- Order: Mappy first, then Moon Patrol.
- Clocking: base port on one MMCM clock at the original master rate with the core's
  own derived clocks kept. Clock-enable conversion afterwards, one fix per commit.
- VGA: the core scan doubler in the base port. `scandoubler_vga.v` (640x480) as a
  separate later commit.

## 3b. Base port plan (user, 2026-11-06: as proposed)

- Z80 speed finding confirmed in the source: `M52_CPU_CLK_ENA_DIVIDE_BY` =
  `CLK0_FREQ_MHz / CPU_FREQ_MHz` = 6 / 3 = 2 (`platform_pkg.vhd:30-34`, `CLK0_FREQ_MHz`
  from `project_pkg.vhd` and `target_pkg.vhd`: 27 x 6 / 27). The PACE constants assume
  a 6 MHz `clk_sys`. The Tang top drives `clk_sys` with 36 MHz (`TN20K-MoonPatrol.vhd`
  `clock_36`), so `clk_3M072_en` is 18 MHz, 6 x the original 3.072 MHz. It also clocks
  the sprite registers (`platform.vhd:273`). Proposed: kept in the base port (as
  upstream), fix as a later commit.
- Clocks (upstream): rPLL 36 MHz (`clk_sys`) and 6 MHz (`clk_vid`), rPLL 7.385 MHz,
  toggle flip-flops to 24 (scan doubler, from the 48 MHz input), 18, 12 (DAC), 9
  (keyboard) and 3.69 MHz (sound board), sound board dividers.
- Proposed base port clocking: one MMCM, VCO 720 MHz (M 36, D 5), outputs 36 MHz
  (O 20), 24 MHz (O 30), 6 MHz (O 120) and 7.385 MHz (O0 97.5, fractional), the same
  frequencies as upstream. Toggle flip-flops and sound board dividers kept, declared as
  generated clocks in the XDC (Mappy lesson, section 3d there). Original rates (18.432
  MHz master) and clock enables come later with the clock-enable conversion.

## 3c. Base port (2026-11-06)

- Clone `pinballwiz/TangNano20K-MoonPatrol` (user), branch `Port-to-Basys-3`, `make
  normalize`, `make project`.
- Tooling (separate "forks:" commit): `clk_wiz.tcl` and `project.sh` take up to four
  MMCM outputs (`CLK3_MHZ`, `MMCM_O2`, `CLK4_MHZ`, `MMCM_O3`). `machine.conf`: VCO 720
  MHz, clk_out1 7.385 MHz (O0 97.5, the only fractional output), clk_out2 36, clk_out3
  24, clk_out4 6 MHz.
- Wrapper `mpatrol_basys3.vhd` from `TN20K-MoonPatrol.vhd`: MMCM in place of the two
  rPLLs, the 24 MHz clock from the MMCM in place of the toggle on the 48 MHz input,
  toggles to 18, 12, 9 and 3.69 MHz kept. Reset btnC or MMCM not locked. Keyboard on
  clock_9 with 2-FF synchronizers, buttons (btnU/D coin, btnL/R start, btnC reset), JA
  joystick (up = jump, fire), ORed. `kbd_joystick` `inout` ports `fn_pulse`,
  `fn_toggle` associated with signals. VGA 3/3/2 to the 4-bit DACs (MSB repeated),
  registered on clock_24. PmodAMP2 on JXADC (sw15 off, GAIN low). LEDs as upstream.
- Not in the base port (core changes): DIP switches (constants in `mpatrol_top.vhd`),
  15 kHz output and scanlines (scan doubler inside `mpatrol_top`), test switch.
- XDC: Pac-Man pin set, generated clocks for the toggles (`clock_18_reg` .. 
  `clock_3p58_reg`) and the sound board divider (`clock_div_reg[0]`, `[1]`; 6803 E on
  the falling edge, AY on `cpu_clock`). Pin names assumed from the RTL, to check in the
  first build (critical warnings "No valid object").
- Core patch `mpatrol_verilog_port_literals`: scan doubler `scanlines` and dpram port A
  write data through signals (Synth 8-2398 as Pac-Man). `mpatrol_top.vhd` was CRLF,
  normalized to LF.
- PROM script: 12 PROMs, entity names as the core uses them (`mpa_13m`), the sprite
  ROMs `mpb_13n`, `mpb_23m` dual-port (`addr_a`/`data_a`, `addr_b`/`data_b`) by `sed`
  on the `make_vhdl_prom` output. The upstream `.bat` writes `mpa-1.3m.vhd` with
  invalid entity names: its PROM files were edited by hand.
- `.xpr`: Gowin source list without the rPLLs and the Tang top, 12 PROMs, wrapper,
  clk_wiz, XDC, top `mpatrol_basys3`.
- First build (user): synthesis error Synth 8-2757 (VHDL-2008 only) in
  `video_mixer.vhd` (`if/elsif/else generate`). `platform.vhd` uses concatenations in
  port maps (also VHDL-2008). Both files set to VHDL 2008 in the `.xpr` (`SFType`), no
  core change. `make elab` missed it: `xpr_elab.py` compiles all VHDL with `--2008`
  (tooling follow-up: honour the file type).
- Second build (user): VHDL-2008 mode rejects `wren_a => '0'` on the Verilog dpram
  (Synth 8-2396, '0' matches 3 types). Added to `mpatrol_verilog_port_literals`
  (write enable through a signal).
- Third build (agent, user-authorized): bitstream written. Timing met, WNS +3.625 ns,
  WHS +0.054 ns, 11182 endpoints. All six generated clocks applied (synthesis warns on
  the sound board pins, implementation applies them). `no_clock` 8: AY envelope
  registers clocked by register outputs (`env_reset_reg`, `reg_reg[13][2]` in
  `YM2149_linmix_sep.vhd`), as upstream.
- Checks: `make roms`, `make elab`, `make diffs`, `make check` passed. Regression `make
  check` Pac-Man (two outputs) and Mappy (one output) passed.

## 3d. Deferred

- Z80 clock enable at 18 MHz (section 3b), fix as a later commit.
- Clock-enable conversion at the original rates (18.432 MHz master).
- DIP switches, 15 kHz output, scanlines, test switch (core changes).
  Scanlines: the core `scandoubler_new.v` has the scanline level bug (Congo Bongo
  port section 3b), inactive with `scanlines => "00"`. Fix it when sw14 is added.
- 640x480 VGA (`scandoubler_vga.v` with `V_TOTAL` 282).
- `xpr_elab.py`: compile VHDL per `.xpr` file type, not all with `--2008`.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-05 | survey, spec draft           | decisions in section 3 open  |
| 2026-11-05 | `machine.conf`, `make fetch` | SHA-256 verified             |
| 2026-11-06 | Z80 speed check, clock plan  | section 3b, as proposed      |
| 2026-11-06 | base port (3c)               | elab, check passed           |
| 2026-11-06 | first build                  | Synth 8-2757, VHDL 2008 set  |
| 2026-11-06 | third build                  | bitstream, timing met        |
| 2026-11-06 | hardware test                | good (user)                  |
| 2026-11-06 | READMEs, root README patches | check passed                 |
| 2026-11-09 | GitHub fork `red-bote`       | pushed, default branch set   |
