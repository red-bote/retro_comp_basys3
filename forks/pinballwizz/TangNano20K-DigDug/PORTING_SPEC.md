# Dig Dug Basys 3 port: porting specification

Status: base port tested on hardware with the pump, edge-column and DIP checks (user,
2026-11-09).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/pinballwizz/TangNano20K-DigDug>                      |
| Commit     | `4c2243c4133e25fcc10cca79509cc85450366a2c` (2025-12-02)                  |
| ZIP_SHA256 | `a7a15a7756c61b4e818048651a7060f99549b1320d47bdb1aea631dc11d9019a`       |
| SRC_DIR    | `TN20K-DigDug`                                                           |
| Board      | Tang Nano 20K (GW2AR-18), Gowin project                                  |
| Board top  | `src/TN20K-DigDug.vhd` (entity `digdug_tn20k`)                           |
| Romset     | `digdug.zip` (MAME `digdug`)                                             |

## 2. Survey (2026-11-06, archive in `dloads/`)

- Core: MiSTer-X Dig Dug in Verilog ("(c) 2017 MiSTer-X", `FPGA_DIGDUG.v`,
  `DIGDUG_CORES.v`, `DIGDUG_IODEV.v`, `DIGDUG_CUSIO.v`, `DIGDUG_VIDEO.v`,
  `DIGDUG_SPRITE.v`, `HVGEN.v`, `wsg.v`), same author and style as the Mappy core.
  CPUs: three Z80 (`tv80`, Verilog, `cpucore.v`). MiST scandoubler. `dpram.v`,
  `dprams.v`, `dac.vhd`, `io_ps2_keyboard.vhd`, `kbd_joystick.vhd`.
- Clocking (Tang): `MCLK` = the 48 MHz board clock (Tang pin 10), rPLL to 24 and 12 MHz
  (scan doubler, keyboard, DAC). Core comment: "Master Clock (48.0MHz) = VCLKx8". Inside
  the core, counters on MCLK make the clocks (no clock enables):
  - `DIGDUG_CORES.v`: `clkdiv` to 24 MHz (`DEV_CL`, ROMs and bus) and 12 MHz, a 4-phase
    ring `CLKS` on 12 MHz for the three CPU clocks (3 MHz), bus on the falling edge.
  - `DIGDUG_VIDEO.v`: `clkdiv` to VCLKx4/x2/x1 (24/12/6 MHz), ROMs on inverted clocks,
    `PCLK = ~VCLK`.
  - `DIGDUG_IODEV.v` (`clkdiv[3]`), `wsg.v` (sound clocks), `DIGDUG_CUSIO.v` (on VBLK).
  - Original board 18.432 MHz master, pixel 6.144 MHz: 48 MHz runs 2.3 % slow.
- Video: `HVGEN.v` 384 x 264 (?), 288 x 224 visible, 8-bit palette output (3/3/2 via
  `iRGB` in the board top). Board top scan doubler on 24 MHz, `scanlines => "00"`.
  Picture sideways (MAME ROT90).
- ROMs: 11 PROM VHDL entities from `make_digdug_proms.bat` (cpu0 16 KB, spchip 16 KB,
  cpu1 8 KB, cpu2 4 KB, bgscrn 4 KB, bgchip 4 KB, fgchip 2 KB, wave, spclut, bgclut
  256 B, palette 16 B), all single-port, entity names as the core uses them.
- Board top: keyboard only, DIP banks as literals on the core ports (`DSW0 =>
  "10111001"`, `DSW1 => "00111100"`), `iRGB` and scan doubler inputs as expressions in
  port maps, 1-bit DAC on 12 MHz, LEDs show the CPU address.
- Gowin specifics: rPLL. `tools/gowin_place_route_error.txt` (Gowin netlist fix, not
  relevant). Vivado issues expected in the board top only (literals on Verilog ports,
  expressions in port maps): handled in the wrapper.

## 3. Decisions (user, 2026-11-06: as recommended, 48 MHz, DIPs in the wrapper)

1. Clocking. As Moon Patrol: one MMCM with the upstream frequencies, 48 MHz (`MCLK`),
   24 and 12 MHz (VCO 960 MHz, exact), the core's counter clocks kept and declared as
   generated clocks in the XDC (names from the first synthesis). Alternative: 49.152
   MHz (original rate, as the Mappy base port), 24.576 and 12.288 MHz.
2. Base port as the source port: keyboard, JA joystick, buttons, PmodAMP2, core scan
   doubler. DIP switches on sw0-sw15 from the wrapper (the DIP banks are core inputs,
   no core change, as Mappy), MAME layout to confirm on hardware.
3. Plain upstream clone at `pinballwiz/TangNano20K-DigDug`, branch `Port-to-Basys-3`,
   GitHub fork after the base port.

## 3b. Base port (2026-11-06)

- Clone `pinballwiz/TangNano20K-DigDug`, branch `Port-to-Basys-3` (agent, user
  instruction "tear into"), `make normalize`, `make project`.
- MMCM VCO 960 MHz: clk_out1 48 MHz (`MCLK`), clk_out2 24 MHz (scan doubler, video
  output), clk_out3 12 MHz (keyboard, DAC).
- Wrapper `digdug_basys3.vhd` from `TN20K-DigDug.vhd`: reset btnC or MMCM not locked.
  `iRGB` and scan doubler inputs through signals (expressions in port maps and literals
  on Verilog ports). Keyboard, buttons, JA joystick (fire = pump), PmodAMP2 (sw15),
  sw14 scanlines, sw13 15 kHz (composite sync on HS), sw12 test mode (`INP0` bit 7,
  SERVICE, `DIGDUG_CUSIO.v:134`).
- DIP switches: `DEFAULT xor sw`, defaults as upstream (`DSW0` = "10111001", `DSW1` =
  "00111100"), read as MAME `digdug` DSWA and DSWB (`digdug.cpp`): DSWA coin B 2:0,
  bonus life 5:3, lives 7:6, DSWB difficulty 1:0, cabinet 2, continue 3, demo sounds 4,
  freeze 5, coin A 7:6. Upstream defaults decode as 1 coin 1 credit, bonus 10K only, 3
  lives, easy, no continue, demo sounds off, upright. sw0-sw2 bonus, sw3-sw4 lives,
  sw5-sw6 difficulty, sw7 continue, sw8 demo sounds, sw9 freeze. Coinage and cabinet
  fixed. Bank and bit order confirmed on the test screen (user, 2026-11-09: lives
  sw3-sw4, difficulty sw5-sw6).
- XDC: generated clocks from the first build's `no_clock` report: `cores/arb`
  `clkdiv_reg[0..1]` (24, 12 MHz), `CLKS_reg[0..2]` (CPU clocks, 3 MHz, one 12 MHz
  period high, phases 1, 3, 5 of the ring: `-edges {1 3 9}`, `{3 5 11}`, `{5 7 13}`),
  `video/clkdiv_reg[1..2]` (12, 6 MHz), `iodev/clats/clkdiv_reg[3]` (1.5 MHz),
  `iodev/wsg/cgen/out_reg` (WSGCLKx4, 48 MHz / 500), `iodev/wsg/core/outclk_reg` (PCM
  clock, `-edges {3 7 11}` of WSGCLKx4). False path pcmclk to clk_out3: `SOUT` into the
  DAC, crossing without synchronizer as upstream (it failed by 6.3 ns otherwise).
- Not declared: 39 registers in `DIGDUG_CUSIO.v` clocked on VBLK (decoded from the
  `PV`/`PH` counters).
- No core patch. PROM script: 11 PROMs as the `.bat`, single-port.
- Builds (agent): bitstream, timing met, WNS +1.536 ns, WHS +0.054 ns, 3762 endpoints.
  `make elab`, `make diffs`, `make check` passed.

## 3c. Pump fix (2026-11-06)

- Hardware test (user): picture, movement, coin and start work, the pump button
  (keyboard and JA fire) does nothing.
- Cause (analysis, confirmed by the fix on hardware, user 2026-11-09):
  `DIGDUG_CUSIO.v` samples the inputs on `posedge VBLK` and makes the pump impulse from
  the change between two samples (`iINP`). `VBLK` is a combinational decode of the pixel counters
  (`DIGDUG_VIDEO.v`, `(PH<64)&(PV==224)`) used as a clock. A glitch gives extra edges,
  the impulse is cleared before the game reads it. Directions are levels and work.
- Core patch `digdug_vblk_register`: `VBLK` registered on `VCLK` (one pixel later).
  Build: timing met, WNS +2.381 ns, WHS +0.050 ns. The 39 CUSIO registers now have one
  register as clock root (`video/VBLKr_reg`), not declared as a clock.
- Cross-check (user, 2026-11-07): the earlier scripted port in `~/tmp/TangNano20K-DigDug`
  (core unchanged, `VBLK` unregistered, 48 MHz MMCM with 24/12 MHz toggles, no
  generated-clock constraints), its controls updated to this scheme (JA, btnU/D coin,
  btnL/R start, btnC reset, PmodAMP2 on JXADC): pump fails there too. The fault goes
  with the core, not with this port's clocking or constraints.
- Further tests (user, 2026-11-07) on the tmp port:
  - its September bitstream (btnC and Left Ctrl pump, switch coin/start): pump works.
  - committed tmp sources rebuilt today: pump works.
  - tmp with the new control mapping: pump fails, also with the JA joystick unplugged
    (JA pull-ups confirmed in the placed IO report), also while holding btnL (start).
  - tmp with the new mapping and JA fire left out of pump: pump fails.
  - Reading: no single control change explains it. The tmp project has no timing
    constraints, so every wrapper change moves the placement. Consistent with the
    placement-dependent `VBLK` glitch. To confirm with the main fork bitstream
    (`VBLK` registered, generated clocks, sound false path).
- Result (user, 2026-11-07): the main fork bitstream with `digdug_vblk_register` pumps
  on JA fire and both Ctrl keys. Cause confirmed: the unregistered `VBLK` clock, its
  effect depending on placement.

## 3d. Right-hand columns (2026-11-07)

- Hardware test (user): the test grid loses several columns on the right.
- `HVGEN.v` (384 pixels per line, active 1-288): HBLK and HSYNC start together at 289,
  sync 22 pixels, back porch 72, no front porch. The monitor positions the picture
  from the sync, the right edge falls outside. The Mappy core (`hvgen.v`, same author)
  blanks at 290 and syncs at 311-342.
- Core patch `digdug_hsync_porch`: sync at 311-342 (front porch 22, sync 31, back
  porch 41), blanking unchanged. Build: timing met, WNS +1.876 ns.
- Hardware test (user, 2026-11-09): columns back, a one-pixel vertical line at the right
  edge. `HBLK <= 1` at 289 takes effect one pixel later (registered `oRGB`), so pixels
  1-289 show, one more than the 288 of the picture. Before, the sync hid that column.
  Same patch: blanking from 288. Build: timing met, WNS +1.951 ns, WHS +0.010 ns.
  Hardware (user, 2026-11-09): both grid edges good.

## 3e. Backlog: scanline levels (user, 2026-11-11)

- The scan doubler selects the scanline levels one bit too low (bits 4..1 of each
  6-bit colour for 1/2), so the top colour bit is lost on scanlines (sw14 up).
  Same bug as the MiST import fixed in the MiSTer-devel Congo Bongo port (its section
  3b, `basys3/mist_scandoubler_new.patch`): 1/2 = `{1'b0, c[5:1]}`,
  1/4 = `{2'b00, c[5:2]}`, 3/4 = their sum.
- Fix: core patch on `src/scandoubler_new.v` (upstream file of this repository).
- To look at the next time this port is changed (not hardware tested).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-06 | survey, spec draft           | decisions in section 3 open  |
| 2026-11-06 | `machine.conf`, archive      | SHA-256 recorded             |
| 2026-11-06 | base port (3b), builds       | bitstream, timing met        |
| 2026-11-06 | hardware test                | no pump (user)               |
| 2026-11-06 | VBLK register (3c)           | bitstream, timing met        |
| 2026-11-07 | HSYNC front porch (3d)       | bitstream, timing met        |
| 2026-11-09 | blanking from 288 (3d)       | bitstream, timing met        |
| 2026-11-09 | hardware: grid edges         | good (user)                  |
| 2026-11-09 | hardware: pump               | works, keyboard and JA       |
| 2026-11-09 | hardware: DIP switches       | as MAME layout (user)        |
| 2026-11-07 | tmp port cross-check         | pump fails there too (user)  |
| 2026-11-07 | tmp bisect builds            | placement-dependent (3c)     |
| 2026-11-07 | VBLK fix on hardware         | pump works (user)            |
| 2026-11-09 | GitHub fork `red-bote`       | pushed, default branch set   |
