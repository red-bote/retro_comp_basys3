# Mappy Basys 3 port: porting specification

Status: base port committed and published (`red-bote/EBAZ4205-Mappy`, 2026-11-06).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/pinballwizz/EBAZ4205-Mappy>                          |
| Commit     | `b9df40c743c1b7434e2c9c01fc34c9b15f8cac41` (2026-04-08)                  |
| ZIP_SHA256 | `cdc7436d6a48931df83047a615e038b77a476f47f64da73c9398dee6b28f1e10`       |
| SRC_DIR    | `EBAZ4205-Mappy`                                                         |
| Board      | EBAZ4205 (Zynq-7010 `xc7z010clg400-1`, PL only), Vivado 2022.2 project   |
| Board top  | `rtl/EBAZ4205-Druaga.vhd` (entity `druaga_ebaz4205`)                     |
| Romset     | `mappy.zip` (MAME `mappy`, US), local in `~/roms`                        |

- The project was cloned from the upstream Druaga port: Druaga names throughout
  (`EBAZ4205-Druaga.xpr`, clock IP `druaga_clocks`), Motos leftovers in `ioctrl.v` and
  `fpga_druaga.v`. Harmless for Mappy.
- `.xci` is Vivado 2022.2 JSON, not readable by 2020.2. The `.xpr` has an absolute
  Windows path. Both are replaced by the fork's own project (`basys3/`).

## 2. Survey (2026-11-05, archive in `dloads/`)

- Core: MiSTer-X Verilog core, named after Druaga (`fpga_druaga.v`,
  `druaga_video.v`, `druaga_sprite.v`, `hvgen.v`, `ioctrl.v`, `wsg.v`), "(c) 2007
  MiSTer-X", no license text (the MiSTer repository is GPL-3.0). CPUs: two MC6809
  (`mc6809.v`, `mc6809i.v`, Greg Miller 2016, no license text). MiST scandoubler (GPL-3.0
  or later). `dpram.vhd`, `io_ps2_keyboard.vhd` (syntiac), `dac.vhd` (arnim).
- Clocking: MMCM 50 MHz to 48.0 and 9.0 MHz. The core expects MCLK 49.152 MHz
  (original board 18.432 MHz crystal, pixel 6.144 MHz, CPUs 1.536 MHz), so the EBAZ4205
  build runs 2.3 % slow. Inside the core, `CLKGEN` (`fpga_druaga.v:209-236`) divides
  MCLK in logic into 24/12/6 MHz clocks. The 6 MHz clock drives both 6809s (E = 1.5 MHz
  on a falling edge), RAMs and the pixel clock. `REGS` uses its falling edge. `wsg.v`
  makes two more clocks from counters. No clock enables, no generated-clock
  constraints.
- Video: `hvgen.v` 384 x 262 at 6 MHz (original 264 lines?), 288 x 224 visible, syncs
  active low. 8-bit palette output (3/3/2). Board top scan doubler with
  `scanlines => "00"` literal (Vivado synthesis error, as Pac-Man). No rotation (MAME
  ROT90, the picture is sideways, as Pac-Man).
- ROMs: 9 PROM VHDL entities from `make_mappy_proms.bat` (cpu1 32 KB, cpu2 8 KB, gfx1
  4 KB, sprite0/1 16 KB each, spclut 1 KB, char 256 B, snd 256 B, clut 32 B). RAMs: 6 x
  2 K x 8, sprite line buffers 2 x 512 x 4, scan doubler. Estimate 25-27 of 50 RAMB36:
  fits.
- Board top: keyboard (`kbd_joystick`, arrows, LCtrl, 1, 2, 5), joystick header on a
  switch, DIP banks tied to constants (`"00000000"`), 1-bit delta-sigma audio, reset
  button, LEDs show CPU address. No Zynq PS.
- Other: `dpram.vhd` without read enable (sprite line buffer `REN` ignored, as Pac-Man
  before its fix), scan doubler buffer `[0:2048]`.

## 3. Decisions (open, user)

1. Clocking. The Basys 3 rule is one MMCM clock with clock enables. Options:
   - a. Base port with MMCM 49.152 MHz and the core's own logic-made clocks unchanged,
     clock-enable conversion afterwards, one fix per commit (as DKJr, where derived
     clocks caused sprite and colour faults on hardware).
   - b. Clock-enable conversion of `CLKGEN`, the 6809s, `REGS` and `wsg.v` in the base
     port.
2. VGA: `scandoubler_vga.v` (640x480, second MMCM clock, as the Pac-Man family) from the
   base port on. Needs a `V_TOTAL` parameter (262 source lines = 524 output lines, not
   528).
3. Switches and Pmods as the Pac-Man family: sw15 audio off, sw14 scanlines, sw13
   15 kHz, sw12 test switch (if the core has one), DIP banks from sw0, joystick on JA,
   PmodAMP2 on JXADC.
4. Plain upstream clone at `pinballwiz/EBAZ4205-Mappy`, branch `Port-to-Basys-3`, GitHub
   fork later.

## 3a. Decisions (user, 2026-11-05)

- Order: Mappy first, then Moon Patrol.
- Clocking: base port on one MMCM clock at the original master rate with the core's
  own derived clocks kept. Clock-enable conversion afterwards, one fix per commit.
- VGA: the core scan doubler in the base port. `scandoubler_vga.v` (640x480) as a
  separate later commit.

## 3b. Base port (2026-11-05)

- Clone `pinballwiz/EBAZ4205-Mappy` (user), branch `Port-to-Basys-3`, `make normalize`,
  `make project`. `tools/Mappy (US).mra` keeps its name: `normalize.sh` no longer renames
  file names with spaces (user, 2026-11-05: no fork changes to files outside the Basys 3
  project). Only a patch target with a space is an error.
- No core patch: the DIP banks are core inputs (`DSW0`-`DSW2`), the scan doubler
  `scanlines` literal is in the board top. `make elab` passes with the core unchanged.
- Clock: MMCM 49.155 MHz (requested 49.152, +0.006 %) to `MCLK`, the core makes its own
  24/12/6 MHz clocks (`CLKGEN`) as upstream. The EBAZ4205 build ran at 48.0 MHz (2.3 %
  slow). The 9 MHz keyboard clock is replaced by the core's 12 MHz.
- Wrapper `mappy_basys3.vhd` from the board top, as the Pac-Man wrapper: keyboard,
  buttons (btnU/D coin, btnL/R start, btnC reset), JA joystick with fire (ORed, no
  keyboard/joystick select switch), PmodAMP2 on JXADC (sw15 off, GAIN low), sw14
  scanlines, sw13 15 kHz (native video, composite sync on HS), LEDs as upstream.
- DIP switches (user, 2026-11-05): coin A and coin B fixed at 1 coin 1 credit, the rest
  on sw0-sw10 (`DEFAULT xor sw`, core inputs active logic, default all zero as
  upstream). First mapping inferred from `ioctrl.v` (`DSW0` = MAME DSW1), replaced in
  section 3c.
- DIP hardware test (user, 2026-11-06, test screen with sw10 up): the inferred mapping
  is wrong. `ioctrl.v` mode 4 orders the DIP nibbles for Druaga. Mappy (MAME
  `mappy.cpp`, `namcoio.cpp` 58XX mode 4) expects IORAM 0/1 = DSW2 low/high, 2/3 =
  DSW1 low, 4/5 = DSW1 high, 6/7 = DSW0. The core supplies 0 = `dsw1(3:0)`, 1 =
  `dsw0(3:0)`, 2 and 6 = `dsw0(7:4)`, 4 = `dsw1(7:4)`. MAME DSW1 low (difficulty, coin B
  bit 3) and DSW0 (cabinet bit 2, service bit 3) share `dsw0(7:4)`: difficulty bit 2
  also selects cocktail, coin B bit 3 also selects test mode. Observed switch effects
  match this layout. Fix in section 3c.
- PROM script `make_mappy_proms.sh` (`mappy.zip`, 9 PROM entities as the `.bat`),
  `Makefile`, `.gitignore`, `LICENSE`, `build.tcl`, `make_vhdl_prom.c` as creation
  patches. XDC as the Pac-Man base port (single clock).
- Checks: `make roms`, `make elab` passed, `make diffs`, `make check` passed. No
  `make gowin` (upstream is a Vivado 2022.2 project for another part).

## 3c. DIP fix and README reference (user, 2026-11-06)

- DIP fix rolled back (user, 2026-11-06): the build hung a few seconds after the
  power-on test. With all switches down the fix and the first mapping drive identical
  core inputs (all zero), so the cause is open: switch positions during the test, or
  build-to-build variation of the core's logic-made clocks (no constraints). The
  wrapper is back to the first mapping. Mapping as tried:
  - bonus life sw0-sw2 (MAME DSW2 3:5): `dsw1(3)`, `dsw0(0)`, `dsw0(1)`
  - lives sw3-sw4 (DSW2 6:7): `dsw0(2)`, `dsw0(3)`
  - difficulty sw5-sw6 (DSW1 0:1, Rank A-D): `dsw0(4)`, `dsw0(5)`. DSW1 bit 2 fixed 0
    (shared with cabinet, upright).
  - demo sounds sw7, rack test sw8, freeze sw9 (DSW1 5:7): `dsw1(5)`, `dsw1(6)`,
    `dsw1(7)`
  - coin A `dsw1(2:0)` and coin B `dsw1(4)`, DSW1 bit 3 fixed 0 (1 coin 1 credit)
  - sw12 test mode on `dsw0(7)` (service bit, shared with coin B bit 0), as the Pac-Man
    family test switch
- Test mode only (user, 2026-11-06): `dsw0(7)` moves from sw10 to sw12, the rest of the
  first mapping stays. The wrapper header lists the observed functions (sw0 bonus bit 0,
  sw1 coin B bit 1, sw2 demo sounds, sw3 rack test, sw4 freeze, sw5-sw6 bonus bits 1-2,
  sw7 lives 3/5, sw8 difficulty bit 1, sw9 difficulty bit 2 and cocktail). sw10 unused.
- `basys3/README.md` references dropped from the wrapper header and the Makefile until
  the README is written. README added (2026-11-06, creation patch
  `mappy_basys3_readme.patch`), references restored. Maker citation as "(1983 Namco)"
  (user, 2026-11-06: year and maker only).

Deferred (user, 2026-11-06): the base port stays as close to the source port as
practicable. Upgrades are tracked here and done later only where no problem is
manifest now:
- 640x480 VGA (`scandoubler_vga.v` with `V_TOTAL`, second MMCM clock)
- clock-enable conversion (`CLKGEN`, 6809s, `REGS`, `wsg.v`)
- `dpram.vhd` read enable (sprite line buffer), as the Pac-Man fix, if artifacts show
- README, GitHub fork

## 3d. Build-to-build failures (2026-11-06)

- Symptom (user): the DIP fix build hung after the power-on test. The sw12 build stops
  at the power-on test with `RAM OK`, `ROM 4` until btnC. The rolled-back build between
  them ran. The three builds differ only in DIP wiring that is constant with the
  switches down.
- Timing report of the sw12 build (`timing_summary_routed.rpt`): constraints met, but
  only 7 endpoints timed. 1113 registers have no clock (`no_clock`), 2571 endpoints are
  unconstrained. `CLKGEN` (`fpga_druaga.v`) makes CLK24M/CLK12M/CLKCPUx2 from a 3-bit
  counter on MCLK. Logic on these clocks (both 6809s, RAMs, video, I/O, `REGS` on the
  falling edge) and the `wsg.v` counter clocks is not analysed, and placement decides
  whether a build works. Same class of fault as DKJr (derived clocks).
- Not a reset difference to upstream: the core `RESET` is btnC only and the CPU reset
  waits for MMCM lock, as the EBAZ4205 board top.
- Option a chosen (user, 2026-11-06), option b stays deferred. Project XDC: generated
  clocks `clk24`, `clk12`, `clk6` (`CLKS_reg[0..2]/Q`, divide 2/4/8 of MCLK), 6809 Q and
  E per CPU (`rQ_reg/Q`, `rE_reg/Q`, `-edges {4 8 12}` and `{6 10 14}` of clk6, Q leads
  E by a quarter period), `wsg_x8` and `wsg` (`clk24k_cnt_reg[6]`, `[9]`, divide
  128/1024 of clk24). Pin names from the routed reports. Not declared: `oHB` (one
  register, `BGVSCR` in `druaga_video.v`). Synthesis may warn about pins that exist only
  after synthesis. Implementation applies them.
- Options:
  - a. XDC only: `create_generated_clock` for `CLKS[0..2]` (and the `wsg.v` clocks) so
    Vivado times the derived-clock domains. No core change.
  - b. Clock-enable conversion (deferred list) before the initial commit.
- Result (user, 2026-11-06): the build with the generated clocks works on hardware.

## 3e. Backlog: scanline levels (user, 2026-11-11)

- The scan doubler selects the scanline levels one bit too low (bits 4..1 of each
  6-bit colour for 1/2), so the top colour bit is lost on scanlines (sw14 up).
  Same bug as the MiST import fixed in the MiSTer-devel Congo Bongo port (its section
  3b, `basys3/mist_scandoubler_new.patch`): 1/2 = `{1'b0, c[5:1]}`,
  1/4 = `{2'b00, c[5:2]}`, 3/4 = their sum.
- Fix: core patch on `rtl/scandoubler_new.v` (upstream file of this repository).
- To look at the next time this port is changed (not hardware tested).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-05 | survey, spec draft           | decisions in section 3 open  |
| 2026-11-05 | `machine.conf`, `make fetch` | SHA-256 verified             |
| 2026-11-05 | base port (3b)               | elab, check passed           |
| 2026-11-06 | base port hardware test      | good (user), DIP order wrong |
| 2026-11-06 | DIP fix (3c)                 | hang after POST, rolled back |
| 2026-11-06 | rolled-back build            | runs (user)                  |
| 2026-11-06 | test mode bit to sw12 (3c)   | elab, check passed           |
| 2026-11-06 | sw12 build, hardware         | POST stops at ROM 4 (3d)     |
| 2026-11-06 | generated clocks (3d)        | check passed                 |
| 2026-11-06 | generated clocks, hardware   | works (user)                 |
| 2026-11-06 | `basys3/README.md`           | check passed                 |
| 2026-11-06 | GitHub fork `red-bote`       | pushed, default branch set   |
