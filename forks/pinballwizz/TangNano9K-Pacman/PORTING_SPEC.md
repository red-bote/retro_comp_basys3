# Pac-Man Basys 3 port: porting specification

Status (2026-11-03): sources and patches complete, design elaborates, `make check` and
`make gowin` passed. First Vivado build and hardware test pending.

## 1. Upstream

| Item       | Value                                                              |
|------------|--------------------------------------------------------------------|
| Repository | <https://github.com/pinballwizz/TangNano9K-Pacman>                 |
| Commit     | `c9bb67e07bd1295f415206d59fdf183df2dab6ae` (2025-08-25)            |
| ZIP_SHA256 | `67ba8563ee046a680bb437d053d4bd20e731d34cfe11425d1ceb62d6e33c5f64` |
| SRC_DIR    | `TangNano9k-Pacman` (lower-case k)                                 |
| Board top  | `src/TN9K-Pacman.vhd`                                              |
| Romset     | `pacman.zip` (6e-6j) + parent `puckman.zip` (5e, 5f, PROMs)        |

- `make_pacman_proms.bat`: `gfx1.bin` = 5e + 5f, `main.bin` = 6e + 6f + 6h + 6j, PROMs
  `82s126.1m` (sound), `82s126.4a` (colour lookup), `82s123.7f` (palette). Local
  `~/roms/pacman.zip` holds 6e-6j only, the rest is in `~/roms/puckman.zip` (MAME
  parent/clone split): `ROMZIP=pacman.zip,puckman.zip`.

## 2. Survey (2026-11-03, clones in `/tmp/pm_survey`)

- Core: MikeJ's FPGA Arcade Pac-Man simulation model (`pacman.vhd`, `pacman_video.vhd`,
  `pacman_audio.vhd`, `pacman_vram_addr.vhd`, `pacman_rams.vhd`, `pacman_mul4.vhd`),
  T80 (`src/cpu`, `T80sed`). License in the file headers: BSD-style with a
  non-endorsement clause, (c) MikeJ 2006, "redistributions in synthesized form must
  reproduce the above copyright notice".
- Pac-Man and Ms. Pac-Man ports share the file set. Differences: `pacman.vhd` (ROM
  banks, generic `eight_sprites` in Pac-Man), `pacman_video.vhd`, `pacman_audio.vhd`,
  `pacman_rams.vhd`, `pacman_vram_addr.vhd`, `gen_ram.vhd`, `dac.vhd`, board top.
- Clocking: one 24 MHz input (`CLK_24MHz`), processes with `wait until rising_edge(clk)`
  and enables (MikeJ style). No derived clocks found in the core (to be confirmed).
- Gowin specifics: only the board top and two rPLLs (`gowin_rpll.vhd`, `gowin_rpll2.vhd`,
  27 MHz to 24 MHz and 9 MHz). RAMs are inferred (`gen_ram.vhd`, `dpram*.vhd`).
- Video: scandoubler inside `pacman.vhd` (`scandoubler_new.v`), 4-bit RGB out.
- Audio: Namco WSG in `pacman_audio.vhd`, two 1-bit DAC outputs.
- Inputs: joystick, coin, start 1/2 ports. DIP switches: registers `dipsw1_reg`,
  `dipsw2_reg` set inside `pacman.vhd` (constants).
- ROM script: `.bat` with `make_vhdl_prom.exe` (no source, as DKJr/DK: reuse
  `make_vhdl_prom.c` from DE2-Xevious).
- License of the repository: none stated (as DK).

## 3. Decisions (user, 2026-11-03)

1. Plain upstream clone at `pinballwiz/TangNano9K-Pacman`, branch `Port-to-Basys-3`,
   GitHub fork later (then `origin` = fork, `upstream` = pinballwizz). Avoid
   `gh repo fork` cloning into the port (DK 2i).
2. Order: Pac-Man first, then Ms. Pac-Man with the same patches adapted.
3. I/O as DK: keyboard, buttons, JA joystick, PmodAMP2 on JXADC, DIP switches sw0-sw7
   (core patch), sw13 15 kHz, sw12:sw11 scanlines.
4. Tang build integrity as DK: core changes behind defaults (Tang 9K top unchanged),
   `make gowin` after each core patch (GW1NR-9), PR-able fixes.

## 3a. Implementation (2026-11-03)

- Clone `pinballwiz/TangNano9K-Pacman` (user), branch `Port-to-Basys-3`, `make fetch`,
  `make project`.
- Clocking confirmed: `PACMAN_CLOCKS` (`pacman_clocks_xilinx.vhd`, no Xilinx primitives
  despite the name) divides `CLK_24MHz` into enables `ena_12`, `ena_6`. One clock
  domain. Basys 3 MMCM 24.576 MHz gives the arcade 6.144 MHz pixel rate. The Tang rPLL
  gives 24.0 MHz (27 x 8 / 9), 2.3 % slow.
- Core patches (`pacman.vhd`, `pacman_video.vhd`):
  - `pacman_scanlines_signal`: scandoubler `scanlines` literal through a signal (as DK).
  - `pacman_main_io`: `I_DIP_SW` (bank 1 at 0x5080, default `"11001001"`: coinage 1C1C,
    3 lives, bonus 10000, normal, normal ghost names), native video `O_R`, `O_G`, `O_B`
    (3/3/2), `O_COMP_SYNC_L`, `I_SCANLINES`. Defaults leave the Tang 9K top unchanged.
  - `pacman_pal_rom_port`: 82s123 palette PROM address in full (`pal_rom_addr`, A4 low),
    the partial association failed Vivado elaboration (VRFC 10-3599).
- `pacman_vram_addr.vhd` not in the `.xpr`: it needs `pkg_pacman`, which upstream does
  not ship, and is not instantiated (also absent from the Tang `.gprj`).
- No RAM replacement needed (inferred RAMs). The `.xpr` lists the core, T80, keyboard,
  DAC, scandoubler and PROM VHDL, without the Gowin PLLs and the Tang top.
- Wrapper `pacman_basys3.vhd` from the DK wrapper: MMCM, keyboard, buttons, JA joystick
  (pins 1-4, no fire), DIP `"11001001" xor sw(7:0)`, sw13 15 kHz with composite sync,
  scanlines and PmodAMP2 on JXADC (switches: 3b).
- PROM script `make_pacman_proms.sh` (default `pacman.zip` + `puckman.zip`), `Makefile`,
  `.gitignore`, LICENSE (MikeJ core terms excluded), `build.tcl`, `make_vhdl_prom.c` as
  creation patches. XDC as DK.
- Checks: xvlog/xvhdl/xelab of the design, no errors. `make check` passed. `make gowin`:
  0 errors (synthesis 11 warnings, upstream 13), logic 2535/8640 (30 %), registers 793,
  BSRAM 18/26, identical to the upstream build. "gen_ram ramlo swept" also in upstream.

## 3b. Revised switch scheme (user, 2026-11-04)

First port on the revised scheme (`.agent/rules/30-hdl-conventions.md`, table revised
2026-11-04 with Use/Down/Up columns, same meaning; DK and DKJr converted the same day):

| Switch   | Down          | Up                                              |
|----------|---------------|-------------------------------------------------|
| sw15     | audio on      | audio off (PmodAMP2 SHUTD)                      |
| sw14     | scanlines off | alternate lines at 50 %, 31 kHz only            |
| sw13     | 31 kHz VGA    | 15 kHz RGB, composite sync on HS                |
| sw12-sw8 |               | free (machine options count down from sw12)     |
| sw0-sw7  | default       | DIP bank 1, bit inverted                        |

- PmodAMP2 GAIN fixed at low gain (`JXADC(1) <= '1'`, user decision).
- Wrapper: `scanlines <= "10" when sw(14) = '1' else "00"` to `I_SCANLINES`
  (replaces sw12:11, 4 levels). Elaboration passed (`make elab`, new dev target),
  `make diffs`, `make check` passed.

## 3c. Sprite line buffer read enable (evaluation, 2026-11-04)

- Upstream `pacman_video.vhd`: the sprite line buffer is the generic `dpram`
  (`u_sprite_ram`, 2048 x 8, port A write with `en_a_i => ENA_6`, port B read without
  enable). The commented-out original is a `RAMB16_S9_S9` with `ENB => ENA_6` on the read
  port. The MiSTer Pac-Man core (`MiSTer-devel/Arcade-Pacman_MiSTer`,
  `rtl/pacman_video.vhd`) keeps the read enable (`enable_b => ENA_6`). Ms. Pac-Man
  upstream has the same `dpram` replacement (2^12 x 4).
- Timing (one 6.144 MHz period per pixel, `sprite_addr` changes on `ENA_6`):
  - with `ENB = ENA_6`: during pixel n+1 the read data is `ram[A_n]`, the address
    `sprite_addr_t1` holds `A_n`: the read-modify-write (priority check during
    hblank, clear during display) writes back to the address it read, and `final_col`
    combines `ram[A_n]` with the tile pixel of the same pipeline stage.
  - `dpram` (output registered every 24.576 MHz clock): the read data during pixel n+1 is
    already `ram[A_{n+1}]`, one pixel early. Write-back goes to `A_n` with data derived
    from `A_{n+1}`, and sprites are output one pixel early relative to the tiles.
- Expected effects (inference, not observed yet): sprites one pixel left of their
  original position, one-pixel errors where sprites overlap (priority test on the
  neighbouring pixel). Single sprites otherwise draw and clear correctly.
- Fix (user, 2026-11-04, separate changeset after the initial port commit `35588ae`):
  `dpram` optional read enable `en_b_i : in std_logic := '1'` (audio RAMs unchanged),
  `u_sprite_ram` `en_b_i => ENA_6`. Patch `pacman_sprite_ram_read_enable` (`dpram.vhd`
  normalized to LF). Applies to both builds (PR-able), also to Ms. Pac-Man.
- Checks: `make elab` passed, `make check` passed, `make gowin` 0 errors, resources
  unchanged (logic 2535, registers 793, BSRAM 18/26). Pending: Basys 3 build and
  hardware comparison (sprite position against the maze, overlapping ghosts).

## 3d. 640x480 VGA output (2026-11-04)

Problem (user, 2026-11-04): a Dell 1907FP (LCD, analog input) detects the 31 kHz output
as "640x480 @ 61 Hz" and needs a manual auto adjust. After it the rightmost pixel columns
are still cut off.

Cause (analysis, not measured): the core scandoubler output is not a standard mode.

| Item            | Core scandoubler    | VGA 640x480 | New output          |
|-----------------|---------------------|-------------|---------------------|
| Line rate       | 32.0 kHz            | 31.47 kHz   | 32.0 kHz            |
| Frame rate      | 60.6 Hz, 528 lines  | 59.94 Hz    | 60.6 Hz, 528 lines  |
| Clocks per line | 384 at 12.288 MHz   | 800         | 800 at 25.6 MHz     |
| Active          | 288 x 448           | 640 x 480   | 576 x 448, centred  |
| Sync polarity   | H, V active high    | H, V low    | H, V low            |

The monitor samples about 800 points per 384-clock line. Auto adjust fits the sampling
to the outermost lit pixels, so black edge columns lead to a crop.

Decisions (user, 2026-11-04):

1. Standard 640x480 output stage in the Basys 3 top, 25.6 MHz pixel clock.
2. Recorded exception to the one-clock rule (`.agent/rules/30-hdl-conventions.md`): a
   second MMCM output for the video output only, crossing only through a dual-clock line
   buffer and 2-FF synchronizers.
3. sw12 up selects the old core scandoubler output (comparison, fallback). sw13 up
   (15 kHz) takes precedence.
4. Per-fork copies of the new module (no shared master).

Design:

- Clock: one MMCM, `DIVCLK_DIVIDE 7`, `CLKFBOUT_MULT 43` (VCO 614.29 MHz, all integer),
  `CLKOUT0 /25` = 24.571 MHz (system, -0.019 %, was 24.574), `CLKOUT1 /24` = 25.595 MHz
  (video). Ratio exactly 25:24 from the same VCO: 768 system clocks per output line =
  800 video clocks, the two timings stay phase locked.
- Tooling: `clk_wiz.tcl` and `machine.conf` get an optional second output and explicit
  MMCM settings (`MMCM_D`, `MMCM_M`, `MMCM_O0`, `MMCM_O1`), other forks unchanged.
- Core patch `pacman_native_timing` (`pacman.vhd`): outputs `O_PIX_CE` (`ena_6`),
  `O_HSYNC_NAT`, `O_VSYNC_NAT` (native syncs, active high). Unconnected in the Tang
  top. Blanking outputs dropped during implementation: the RGB is already black
  outside the picture, the window is placed from the syncs.
- New module `basys3/vga640_out.vhd` (creation patch `vga640_out`, outside `.srcs/`
  because `make project` regenerates `.srcs/`):
  - write side (system clock, `O_PIX_CE`): a 320 x 240 window of the source (pixel
    `H_START` = 50 after the hsync rising edge, line `V_START` = 16 after the vsync
    rising edge) into a 4-line buffer (2048 x 8, one block RAM). The 288 x 224 picture
    starts at pixel 64 and line 24, so the window adds a 16-pixel / 8-line black border
    (pixel offset 2 for the video pipeline, to be confirmed on hardware).
  - read side (video clock): 800 x 528 counter, H sync 96 / back porch 48 / active 640 /
    front porch 16, V sync 2 / back porch 33 / active 480 / front porch 13. Each window
    pixel and line shown twice, the window fills the 640 x 480 active area.
  - lock: a toggle at the start of window line 0, 2-FF synchronized, sets the counters to
    line 33, two output lines (one source line) before the first active line. Loaded
    only when more than one clock off. Read trails write by one source line.
  - scanlines (sw14): second output line of each pair at 50 %.
  - XDC: `set_clock_groups -asynchronous` between `clk_out1_clk_wiz_0` and
    `clk_out2_clk_wiz_0`.
- Output mux in the top: sw13 up 15 kHz, else sw12 up core scandoubler (both registered
  on the system clock as before), else 640x480.
- Test bench `sim/vga640_out_tb.vhd` (this directory, dev only): Pac-Man source timing,
  clock periods in the exact 25:24 ratio, pixel pattern of the source coordinates.

Verification:

- xsim test bench: 800 clocks per line, 528 lines, sync widths and polarity, picture
  position, lock after reset.
- `make elab`, `make check`, `make gowin` (Tang unchanged).
- User: Vivado build (WNS/WHS positive in both clock domains), Dell 1907FP: mode shown as
  640x480, picture complete without auto adjust after power cycle and source change,
  sw12/sw13/sw14 combinations.

Order: Pac-Man first (one commit "Add 640x480 VGA output: line buffer read at 25.6 MHz
from a second MMCM output"), then Ms. Pac-Man and Pac-Man Plus with copies.

Implementation (2026-11-04, Pac-Man):

- Rule exception recorded in `.agent/rules/30-hdl-conventions.md`, `machine.conf` keys
  in `forks/SPEC.md`. `clk_wiz.tcl` sets `OVERRIDE_MMCM` and checks the generated
  settings, `project.sh` passes the keys.
- Test bench passed (2 frames after lock, 614400 pixels, line and frame length, sync
  widths). A deliberately wrong expectation fails it.
- `make elab` passed (no warnings), `make check` passed, `make gowin` 0 errors, logic
  2535, registers 793, BSRAM 18/26 (unchanged).
- README: IO table (sw12), VGA section, clock, resource table.
- Vivado build (user, 2026-11-04): LUTs 1606, registers 683, block RAM 9 tiles, system
  clock WNS +23.752 ns / WHS +0.054 ns, VGA clock WNS +34.453 ns / WHS +0.069 ns.
- Hardware (user, 2026-11-04): Dell 1907FP shows 640x480, no auto adjust needed.

Rework as a derived MiST scandoubler (user, 2026-11-04):

- Question (user): credit for `vga640_out.vhd`. It was written for the port (MIT), the
  line-buffer approach being that of the core's MiST scandoubler. User decision: rebuild
  it as a changed copy of `src/scandoubler_new.v` (Till Harbaum, GPL-3.0 or later),
  recorded as a patch, so the derivation and credit are explicit. `vga640_out.vhd`, its
  creation patch and test bench removed.
- `scandoubler_vga.v` in `sources_1/new/`, generated by `make project` from a normalized
  copy of `src/scandoubler_new.v` and `basys3/scandoubler_new_to_scandoubler_vga.patch`
  (new tooling: `machine.conf` `DERIVED`, `paths.sh` `derived_files`, `project.sh`,
  `diffs.sh`, documented in `forks/SPEC.md`). The original stays unchanged for the Tang
  build.
- Kept from the original: ports (plus `clk_vid`), the input clock gate (`i_div`,
  `ce_x1` from the hsync falling edge, so no pixel enable port is needed), the line
  buffer write at `ce_x1`, the 2-bit scanline levels and output stage.
- Changed: 4-line buffer (2048 x 18, read at `clk_vid`), source line counter from the
  vsync rising edge, frame toggle, VGA counters on `clk_vid` with the lock as before,
  3-stage read pipeline with blanking. Removed: line length measurement (`hs_max`,
  `hs_rise`), output sync copy, `ce_x2`. The file keeps the original's use before
  declaration (`sd_out`, needs `--relax` in xvlog, accepted by synthesis as before).
- Window: `H_START` = 18 source pixels after the hsync falling edge (test bench: window
  pixel 0 = source pixel 51 after the hsync rising edge, as the hardware-tested
  `vga640_out`), `V_START` = 16.
- Core patch `pacman_native_timing` reduced to `O_HSYNC_NAT`, `O_VSYNC_NAT`.
- Licensing: fork `LICENSE` and README name `scandoubler_vga.v` as GPL-3.0 or later
  (including the port changes), README third-party table credits Till Harbaum.
- Test bench `sim/scandoubler_vga_tb.vhd` passed (614400 pixels, as before). `make
  elab`, `make check` passed, `make gowin` 0 errors, resources unchanged.
- Tooling: `tools/dev/creation_patch.py` (tracked, was a scratch script) writes creation
  patches.
- Vivado build (user, 2026-11-04): LUTs 1607, registers 667, block RAM 9.5 tiles, system
  clock WNS +23.831 ns / WHS +0.057 ns, VGA clock WNS +33.993 ns / WHS +0.056 ns.
- Hardware (user, 2026-11-04): works on the Dell 1907FP, no auto adjust.

## 3t. Test switch (2026-11-05)

- Request (user, 2026-11-05): reach the board's test screens for monitor tests (Dell
  1907FP and LG FLATRON L2000CP, sw12 up and down).
- Core patch `pacman_test_switch`: PACMAN input `I_TEST_L` (IN1 bit 4, the board's test
  switch, active low), default `'1'` as the constant it replaces. Tang top unchanged.
- Basys 3 top: service mode on sw11 first, moved to sw12 (`I_TEST_L => not sw(12)`)
  once the core scandoubler output was removed (below). README IO table updated.
- Checks: `make elab`, `make check` passed, `make gowin` 0 errors.
- Which test screens the program shows (self-test, settings, crosshatch grid) and how
  to step through them: to be found on hardware.

Monitor tests (user, 2026-11-05), all three ports (Pac-Man, Ms. Pac-Man, Pac-Man Plus):

| Monitor            | sw12 down (640x480) | sw12 up (core scandoubler)         |
|--------------------|---------------------|------------------------------------|
| Dell 1907FP        | syncs correctly     | auto adjust, rightmost column lost |
| LG FLATRON L2000CP | syncs correctly     | does not sync correctly            |

Test switch (3t): the crosshatch grid shows for about one second only (user).

Decisions (user, 2026-11-05):

- Core scandoubler output (sw12 up) removed from the Basys 3 top: 640x480 is the only
  31 kHz output. The core still drives its scandoubler outputs (Tang build), the top
  leaves them open (`O_VIDEO_*`, `O_HSYNC`, `O_VSYNC`). The 15 kHz output (sw13 up)
  stays, registered on the system clock as before.
- Test switch kept despite the short grid (self-test, settings), moved to sw12 (first
  machine option).
- Checks: `make elab`, `make check` passed. Vivado build (user, 2026-11-05):
  LUTs 1559, registers 600, block RAM 8.5 tiles, WNS +25.096 / +33.928 ns,
  WHS +0.058 / +0.160 ns (system / VGA clock). The core scan doubler is gone from the
  build (block RAM back to the base port figure). Hardware: works (user).

## 3e. Backlog: scanline levels (user, 2026-11-11)

- The scan doubler selects the scanline levels one bit too low (bits 4..1 of each
  6-bit colour for 1/2), so the top colour bit is lost on scanlines (sw14 up).
  Same bug as the MiST import fixed in the MiSTer-devel Congo Bongo port (its section
  3b, `basys3/mist_scandoubler_new.patch`): 1/2 = `{1'b0, c[5:1]}`,
  1/4 = `{2'b00, c[5:2]}`, 3/4 = their sum.
- Fix: the derived `basys3/.../sources_1/new/scandoubler_vga.v` (section 3d), the
  scan doubler of the build. The upstream `src/scandoubler_new.v` has the same bug
  but is no longer in the build.
- To look at the next time this port is changed (not hardware tested).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-03 | survey, spec draft           | decisions in section 3       |
| 2026-11-03 | `machine.conf`               | written                      |
| 2026-11-03 | sources, patches (3a)        | elab ok, check, gowin passed |
| 2026-11-04 | revised switch scheme (3b)   | elab ok, check passed        |
| 2026-11-04 | commit `35588ae` (user)      | initial port                 |
| 2026-11-04 | sprite read enable (3c)      | elab, check, gowin passed    |
| 2026-11-04 | READMEs (docs)               | check passed                 |
| 2026-11-04 | 640x480 VGA output (3d)      | tb, elab, check, gowin ok    |
| 2026-11-04 | 640x480 output (user)        | works on Dell 1907FP         |
| 2026-11-04 | derived MiST scandoubler     | tb, elab, check, gowin ok    |
| 2026-11-04 | derived scandoubler (user)   | works on Dell 1907FP         |
| 2026-11-05 | test switch (3t)             | elab, check, gowin ok        |
| 2026-11-05 | monitor tests (user)         | 640x480 ok on both monitors  |
| 2026-11-05 | sw12 path removed, test sw12 | elab, check passed           |
| 2026-11-05 | Vivado builds (user)         | work, figures in metrics.csv |

Note: `CLK_MHZ=24.576` in `machine.conf` (as DK/DKJr). The Tang top feeds `CLK_24MHz`
from an rPLL (27 MHz input), exact frequency to be checked against the core's 6.144 MHz
pixel enable before the first build.

Docs (2026-11-04): `basys3/README.md` (patch `*_basys3_readme`) and a Basys 3 section
in the upstream `README.md` (patch `readme_basys3_section`), same layout for the three
MikeJ-core ports.
