# The Tower of Druaga (MiSTer) Basys 3 port: porting specification

Status: seven sets, all work on hardware (sections 3a, 3b). Open: `BGVSCR` load not
constrained.

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Druaga_MiSTer>                 |
| Commit     | `0fa9162333f539def03c5f54c47b90b1e71c5fc6` (2025-12-09)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Druaga.sv` is the MiSTer `emu`           |
| License    | GPL-3.0 (`LICENSE`)                                                    |

## 2. Survey (2026-11-16, user clone)

- Core: MiSTer-X (2019), Super Pac-Man support by Jose Tejada (2021), Verilog. Top
  `rtl/fpga_druaga.v` (`fpga_druaga`): two MC6809 (`rtl/mc6809`), Namco WSG sound,
  video (`druaga_video.v`, `druaga_sprite.v`). Namco Super Pac-Man / Mappy hardware.
- Games: one core, `MODEL` input from the MRA (index 1), DIP switches from the MRA
  (`switches default`, 3 banks, combined per model as `DSWs` in `Arcade-Druaga.sv`).
- Clocking: one clock `MCLK` 49.15 MHz (MiSTer PLL). `CLKGEN` makes further clocks
  in logic from a 3-bit counter: `CLK24M` and `VCLK_x4` (/2), `VCLK_x2` (/4),
  `CPUCLKx2` and `VCLK_x1` (/8, 6.14 MHz pixel). Regular counter bits: exact
  generated-clock constraints are simple (unlike DK Jr).
- Sync generator `HVGEN` (`HPOS`, `VPOS`, blanking, syncs, 288 x 224) is part of the
  MiSTer top `Arcade-Druaga.sv`, not of `rtl/`.
- ROM loading: at run time into eight `DLROM` instances (`rtl/rams.v`, a plain
  Verilog RAM), 17-bit download address:

  | Instance           | Download range     | Size          |
  |--------------------|--------------------|---------------|
  | `mcpui` main CPU   | 0x00000-0x07FFF    | 32 KB         |
  | `spch0` sprites    | 0x08000-0x0BFFF    | 16 KB         |
  | `spch1` sprites    | 0x0C000-0x0FFFF    | 16 KB         |
  | `scpui` sub CPU    | 0x10000-0x11FFF    | 8 KB          |
  | `bgchr` characters | 0x12000-0x12FFF    | 4 KB          |
  | `clut1` sprite CLUT| 0x13000-0x133FF    | 1K x 4        |
  | `clut0` char CLUT  | 0x13400-0x134FF    | 256 x 4       |
  | `wsgwv` waveforms  | 0x13500-0x135FF    | 256 x 4       |
  | `palet` palette    | 0x13600-0x1361F    | 32            |

- Video: 8-bit colour (3/3/2), 15 kHz, picture sideways (vertical games).
- Audio: 8-bit unsigned (`SOUT`).
- Existing related port: the pinballwizz Mappy fork (`pinballwiz/EBAZ4205-Mappy`)
  runs on the Basys 3. Not reused (user, 2026-11-16).

MRA sets and local romsets (`~/roms`):

| MRA                     | SET        | MODEL | Romset local |
|-------------------------|------------|-------|--------------|
| Mappy (US)              | `mappy`    | 2     | yes          |
| Dig Dug II (New Ver)    | `digdug2`  | 3     | yes          |
| Motos                   | `motos`    | 4     | yes          |
| Pac & Pal               | `pacnpal`  | 5     | yes          |
| Grobda (W, New Ver.)    | `grobda`   | 6     | yes          |
| Super Pac-Man           | `superpac` | 5     | no           |
| The Tower of Druaga     | `todruaga` | 1     | no           |

## 3. Plan

As the Pac-Man port (its `PORTING_SPEC.md` section 3a):

1. `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, MMCM 49.152 MHz (`MCLK`).
2. ROMs at build time: core patch, parameter `ROM_INIT` (default 0, MiSTer
   unchanged) through `fpga_druaga`, `MEMS`, `druaga_video`, `druaga_sprite`, and an
   init file on each `DLROM` (`$readmemh` in `rams.v`, no file without `ROM_INIT`).
   `make roms SET=...` builds the download image from the set's MRA (parts by CRC)
   and cuts it by the ranges above, plus a package with `MODEL` and the DIP defaults.
3. `HVGEN`: derived copy of `Arcade-Druaga.sv` reduced to the `HVGEN` module
   (`DERIVED`, GPL-3.0 as upstream), instantiated by the wrapper.
4. Wrapper `druaga_basys3.vhd`: inputs as the MiSTer top (one control set), DIPs
   (`DSWs` per model) with bank 0 on sw0-sw7, flip sw11, scan doubler, 15 kHz sw13,
   scanlines sw14, joystick on JXADC, PmodAMP2 on JA, audio off sw15.
5. Clocks: generated-clock constraints for the `CLKGEN` counter bits (/2, /4, /8 of
   `MCLK`), checked with `forks/tools/dev/xdc_check.tcl` after the first build.
6. One bitstream per set (`basys3/druaga_basys3_<SET>.bit`), as Kangaroo.

Open questions (user):

- A. Sets: all five local sets from the start (one core, `MODEL` per set)?
- B. Default set: `mappy`?

Answers (user, 2026-11-16): A. all five local sets. B. default `mappy`.

## 3a. Base port (user, 2026-11-16)

- MMCM: exact 49.152 / 24.576 MHz from 100 MHz is not possible with one MMCM. 49.125
  MHz (the core's nominal clock, comment in `fpga_druaga.v`, MiSTer 49.148 MHz) and
  24.5625 MHz from one VCO: D 5, M 49.125 (982.5 MHz), O0 20, O1 40 (`CLK2_MHZ`).
- Core patch `druaga_rom_init`: parameter `ROM_INIT` (default 0) on `fpga_druaga`,
  `MEMS`, `DRUAGA_VIDEO`, `DRUAGA_SPRITE`, a file per `DLROM` instance (`druaga_mcpu`,
  `druaga_spch0/1`, `druaga_scpu`, `druaga_bgchr`, `druaga_clut0/1`, `druaga_wave`,
  `druaga_palet`). `DLROM` (`rams.v`) gets parameter `INIT` and `$readmemh` when set.
- `DERIVED`: `hvgen.v` (`Arcade-Druaga.sv` reduced to `HVGEN`), `dpram2k_8_vivado.v`
  and `dpram512_4_vivado.v` (the `altsyncram` wrappers `DPRAM2K_8`, `DPRAM512_4` of
  `rtl/rams.v` as inferable RAMs, same latencies). No core change for them.
- `.xpr`: `IncludeDirs` `$PPRDIR/../rtl` for `ioctrl_0/1/2.v` (`` `include `` in
  `ioctrl.v`).
- `make roms SET=...`: generator as Pac-Man, ranges of section 2, 4-bit ROMs as one
  hex digit per line, package `druaga_roms_pkg` (`DRUAGA_MODEL`, `DRUAGA_SW0-2`).
  Pac & Pal also needs `pacnpal2.zip` (MRA parts `pacnpal2/...`).
- Wrapper `druaga_basys3.vhd`: component declarations for the Verilog core and
  `HVGEN`, inputs as the MiSTer top (one control set), `DSWs` per model with bank 0
  inverted by sw0-sw7, `HVGEN` on the core's pixel clock `PCLK`, scan doubler on 24.5625
  MHz (4 x pixel, same VCO), 8-bit unsigned audio.
- XDC: generated clocks for `CLKGEN` (`CLKS[2:0]`, `-edges` aligned to the counter).
  Other logic clocks: from `check_timing` of the first build.
- `LICENSE`: upstream GPL-3.0 kept (no `fork_license` patch). Basys 3 additions MIT,
  stated in `basys3/README.md` and the wrapper header.
- Checks: `make elab`, `make check`, `make roms` (all five sets). Build and hardware
  test by the user.
- Build 1 (user, 2026-11-17): synthesis error Synth 8-2510, `DLROM` parameters `AW`,
  `DW` without default value (Verilog-2001, the relaxed `make elab` accepts them). Fix in
  `druaga_rom_init`: defaults 8. No other parameter without default in `rtl/`.

## 3b. Hardware test, logic clocks (user, 2026-11-17)

User test of all seven sets: `grobda` and `superpac` work. `mappy` sound wrong,
`motos` and `todruaga` no sound, `digdug2` freezes after a few seconds and no sound,
`pacnpal` hangs at the power-on test (all zeros).

- Pac & Pal's download layout equals Super Pac-Man's (program 0x2000-0x7FFF, sub CPU
  0x11000), so the ROM cut is not the cause.
- Timing report of the build: constrained paths met (WNS +10.5 ns), but 539
  `no_clock` and 949 unconstrained endpoints. Clocks made in logic and not
  constrained: the 6809 `E`/`Q` of both CPUs (`mc6809.v`, about 420 endpoints), the WSG
  counter bits 6 and 9 (`wsg.v`), and the line-rate load of `BGVSCR`
  (`druaga_video.v`, from `HVGEN` counter bits, 8 registers). Unconstrained CPU and
  sound paths fit the failures (no timing guarantee, results differ per build).
- New generated clocks, exact waveforms: `E` and `Q` per CPU (2-bit phase counter on the
  falling edge of `CPUCLKx2`, `MRDY` tied 1), WSG counter bits 6 and 9 (on `CLK24M`).
  Checked against the routed checkpoint of the `todruaga` build
  (`forks/tools/dev/xdc_check.tcl`): `no_clock` 539 to 64 (the `BGVSCR` load only),
  setup met everywhere (WNS +1.28 ns), hold -2.5 ns on 84 endpoints, including inside
  the `sub_E` domain (-1.5 ns): clock skew of a route made without these clocks. A
  build with them lets the router fix hold.
- Open: `BGVSCR` load (once per line, 8 registers), not constrained.
- Timing check of the rebuilt `todruaga` route (`xdc_check.tcl`, no extra XDC): all
  paths met (WNS +7.65 ns, WHS +0.055 ns). `check_timing`: the four `E`/`Q` clocks are
  "not connected to a clock source". With `-source` on the `rE_reg`/`rQ_reg` `C` pin
  (inverted, `negedge CLK`), Vivado gives them zero source latency and counts the
  edges half a `clks2` period late. So the check was optimistic at the crossings with
  `clks2`.
- Variant checked on the same route: `-source` on `core/cgen/CLKS_reg[2]/Q`
  (`CPUCLKx2`), same `-edges`. Connected, edges on the falling edge of `CPUCLKx2` as
  in `mc6809.v`. Hold fails on 5 endpoints at `clks2` to `E`/`Q` crossings:
  `SCPU_RSTf` to sub CPU `rnRESET` -2.42 ns, `SCPU_IRQEN`/`MCPU_IRQEN` to
  `IRQSample` -0.49/-0.22 ns, and `rE_reg` to itself -0.08 ns. These are the late
  `E`/`Q` clocks (flip-flop and BUFG delay), which the router did not see. Setup met
  (+5.63 ns).
- XDC changed to the variant source (user, 2026-11-17). Rebuild of all seven sets by
  the user. Timing check of the `todruaga` route: all clocks connected, setup met (WNS
  +4.63 ns), hold met (WHS +0.090 ns), `no_clock` 64 (`BGVSCR` only). Hardware test of
  the rebuild open.
- `BGVSCR` load: no fix for now (user, 2026-11-17: no visible fault in the scrolling
  sets `mappy`, `digdug2`, `motos`, `todruaga`). The other sets hold `SCROLL` at 0.
- Hardware test of the rebuild (user, 2026-11-17): `superpac` stops at the self-test
  screen (RAM ROM I/O, no OK), also after btnC. sw0-sw7 down. Build log correct (model
  5, DIP defaults 00 00 00). It worked in the two builds before (same RTL, XDC change
  only). `DRUAGA_MODEL` is a synthesis constant, so each set has its own netlist and
  route. Only the `todruaga` route was checked (each build overwrites the run).
- Per-set timing summary (user, 2026-11-17): `make bitstream` copies the run's
  `druaga_basys3_timing_summary_routed.rpt` to `basys3/druaga_basys3_<SET>_timing.rpt`
  (gitignored, removed by `make clean`). Next: rebuild of `superpac`, timing review of
  its route.
- `superpac` rebuild (user, 2026-11-17): same fault. The screen is the service/test
  screen (RAM, ROM with a wrong character, I/O, coinage, rank, sound). Route: all
  paths met, `no_clock` 0, no latches.
- Finding (`forks/tools/dev/timing_paths.tcl`, `clks2` to `E`/`Q`): three paths are
  launched and captured at the same `CPUCLKx2` falling edge. `SCPU_RSTf` to sub CPU
  `rnRESET` (`negedge E`), `SCPU_IRQEN` and `MCPU_IRQEN` to `IRQSample` (`negedge Q`).
  In the RTL (zero delay), `E`/`Q` change one delta after that edge, so these flip-flops
  take the new value. Timing analysis (hold, requirement 0) makes them take the old
  value, one `E`/`Q` cycle (651 ns) later. The routes before the `E`/`Q` source fix had
  hold -2.4 ns on these paths, so the hardware took the new value as the RTL does. The
  hold fix now delays sub CPU reset release and IRQ sampling by one cycle.
- Hypothesis (not verified on hardware): this cycle shift breaks the Super Pac-Man
  main/sub CPU start-up. Proposed fix: `set_multicycle_path 0 -setup` on these three
  paths, so the setup check is at the same edge (RTL behaviour, verified by timing
  analysis each build) and hold at the edge before. No core change.
- Added to the XDC (user, 2026-11-17) as `set_multicycle_path 0 -setup -start`. The
  plain form (`-end`) moves the capture one `E`/`Q` period earlier (requirement -488.6
  ns). Checked on the `superpac` route: requirement 0 at the shared edge, setup -2.2 to
  -3.2 ns (route padded for the old hold check, before it the paths had about +2.4 ns),
  hold met. Rebuild and hardware test of all sets by the user.
- `superpac` rebuild with the multicycle paths (user, 2026-11-17): no attract mode.
  Timing report: `rnRESET` setup met (+0.63 ns), main and sub `IRQSample` setup -0.16
  and -0.35 ns (slow corner, WNS -0.349 ns, 2 endpoints). Sub CPU reset release now as
  the RTL, IRQ sampling uncertain. The same-edge hypothesis is neither confirmed nor
  ruled out.
- Bisect (user, 2026-11-17): fork XDC back to the constraints of the build where all
  seven sets worked (`E`/`Q` `-source` on the `rE_reg`/`rQ_reg` `C` pins, no multicycle
  paths), for a `superpac` rebuild. Temporary: the metadata patch keeps the multicycle
  version (copy in `~/tmp/druaga_bisect/`), so `make check` fails until it is
  restored.
- Bisect result (user, 2026-11-17): still hangs. The bitstream has the size of the
  working build 2 bitstream (941567 bytes, compressed), so most likely the same
  bitstream. The cause is outside the build (board, inputs, peripherals). `pacnpal`
  (same model) reaches attract mode.
- XDC restored to the corrected `E`/`Q` source without the multicycle paths (no
  evidence for them, the route met all timing). Patch regenerated, `make check`
  passes. `superpac` build for a recheck by the user.
- Recheck (user, 2026-11-17): no attract mode, all switches down, no Pmods.
- Cause: the Super Pac-Man MRA patches the download image (`<patch offset="0x6133">`
  "Skip ROM check fail", `<patch offset="0x6151">` "Skip 2nd CPU feedback check
  fail"), and `make_druaga_roms.py` ignored `<patch>`. Without them the game stops at
  its test screen with a ROM error, as seen. The earlier passes were probably the sub
  CPU check passing by chance. Not a timing fault. Fix: the generator applies the MRA
  patches (`druaga_mcpu.mem` differs at 0x6133-0x6134 and 0x6151-0x6153 only). No other
  Druaga MRA has patches. Other ports: Pac-Man MRAs have none. The Scramble fork
  (other session) has one MRA with patches (Frogger, Konami Bugfixed).
- Same-edge `clks2` to `E`/`Q` paths (`rnRESET`, `IRQSample`): left as the default
  hold check (multicycle paths removed, no evidence they matter).
- Rebuild of all seven sets with the new clocks (user, 2026-11-17): all work, sound
  included.

## 3c. Shared Basys 3 shell (2026-11-19, `forks/shell/SPEC.md` step 3)

- `machine.conf` `B3_SHELL=1`, the `.xpr` lists
  `imports/basys3_shell/basys3_shell_pkg.vhd` and `basys3_shell.vhd`.
- `druaga_basys3.vhd` (385 to 275 lines): clocks, inputs, DIP switches, core and
  `HVGEN` as before, shell instance on `clock_24` (24.5625 MHz, 4 x the pixel rate,
  as the scan doubler before). Generics: `AUDIO_BITS => 8`, `AUDIO_SIGNED` and
  `SYNC_HIGH` false (`HVGEN` syncs active low), `LED_EXT` false.
- Colours: `expand6` of the 4-bit `HVGEN` colours (`abcd` to `abcdab`, as before).
  `hblank`, `vblank` tied to 0: `HVGEN` blanks `oRGB`, the wrapper did not blank.
- XDC: references only `core/...` cells, unchanged.
- `basys3/README.md`: section "Board side".
- Checks: `make elab`, `make check` passed. Build and hardware test by the user.

## 3d. Blanking to the shell for F5 FRAME (user, 2026-12-07)

- Problem (user, hardware, `mappy`): F5 shows grey scanlines over the whole picture,
  no outline.
- Cause: `hblank`, `vblank` tied to 0 (3c). The shell FRAME outline (shell `SPEC.md`
  section 15) ends a line on the first blank sample and a frame on `vblank`. With
  both 0, every line is line 0: every displayed sample is marked white.
- Change: `HBLK`, `VBLK` of `HVGEN` delayed 1 `pclk` (`hv_hblank_d`, `hv_vblank_d`)
  to the shell `hblank`, `vblank`. `HVGEN` registers `oRGB` from the previous
  `HBLK | VBLK`, so `oRGB` lags the blanks by 1 `pclk`. The delay aligns them.
  Picture unchanged: `oRGB` is already black where the delayed blanks are 1.
- Checks: `make diffs`, `make check` passed. Build (mappy): WNS 4.284 ns, WHS
  0.068 ns. Hardware (user, 2026-12-07): F5 outline on the picture edges, picture
  unchanged with F5 off. Monitor sync "on second try" (user).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-16 | survey, plan (sections 2-3)  | answers A-B (user)           |
| 2026-11-16 | base port (3a)               | elab, check, build by user   |
| 2026-11-17 | build 1: Synth 8-2510 fixed  | check, rebuild by user       |
| 2026-11-17 | sets superpac, todruaga      | roms, check                  |
| 2026-11-17 | hardware: 2 of 7 sets work   | clocks constrained (3b)      |
| 2026-11-17 | rebuild, hardware            | 7 of 7 sets work             |
| 2026-11-17 | timing check, E/Q source     | XDC fixed, check, rebuild    |
| 2026-11-17 | rebuild, timing check        | setup and hold met           |
| 2026-11-17 | superpac test screen         | same-edge multicycle, check  |
| 2026-11-17 | bisect, superpac             | cause: MRA patches, fixed    |
| 2026-11-17 | superpac rebuild, hardware   | attract mode reached         |
| 2026-11-18 | six sets rebuilt, hardware   | all pass (user)              |
| 2026-11-18 | per-set timing reports       | met, no_clock: BGVSCR only   |
| 2026-11-19 | shared shell (3c)            | elab, check, build by user   |
| 2026-11-19 | shell build, hardware        | pass (user), setup/hold met  |
| 2026-11-19 | shared third-party (step 4)  | check passed, no HDL change  |
| 2026-12-07 | blanks to the shell (3d)     | build, timing met            |
| 2026-12-07 | mappy hardware, F5           | pass (user), picture same    |
| 2026-12-11 | btnC reset (Gaplus `cpu6809` reset fault check) | pass (user): no hang, no fix needed |
