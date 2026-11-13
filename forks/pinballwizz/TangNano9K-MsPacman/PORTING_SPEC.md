# Ms. Pac-Man Basys 3 port: porting specification

Status: base port and sprite fix (3b) work on hardware (2026-11-04).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/pinballwizz/TangNano9K-MsPacman>                     |
| Commit     | `d655c8c1d5b784c104a66b1b440bc0504010a7ab` (2025-08-25)                  |
| ZIP_SHA256 | `7de2c22735a6efc745a5fefe8686fc7a249e321121b8d434c5ee30e50b40bff9`       |
| SRC_DIR    | `TangNano9K-MsPacman`                                                    |
| Board top  | `src/TN9K-MsPacman.vhd` (constraints file named `TN9K-Pacman.cst`)       |
| Romset     | bootleg `mspacmab.zip` (boot1-6) + parent `mspacman.zip` (5e, 5f, PROMs) |

- `make_mspacmanb_proms.bat`: `main.bin` = boot1-4, `wiz.bin` = boot5 + boot6 (bank
  `ROM_PGM_1`), `gfx1.bin` = 5e + 5f, PROMs as Pac-Man. The core uses the decrypted
  bootleg program (the original `mspacman.zip` u5-u7 are encrypted). Local:
  `~/roms/mspacmab.zip` (boot1-6), `~/roms/mspacman.zip` (5e, 5f, PROMs):
  `ROMZIP=mspacmab.zip,mspacman.zip`.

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

1. Plain upstream clone at `pinballwiz/TangNano9K-MsPacman`, branch `Port-to-Basys-3`,
   GitHub fork later (then `origin` = fork, `upstream` = pinballwizz). Avoid
   `gh repo fork` cloning into the port (DK 2i).
2. Order: Pac-Man first, then Ms. Pac-Man with the same patches adapted.
3. I/O as DK: keyboard, buttons, JA joystick, PmodAMP2 on JXADC, DIP switches sw0-sw7
   (core patch), sw13 15 kHz. Switches revised 2026-11-04 as Pac-Man (section 3a).
4. Tang build integrity as DK: core changes behind defaults (Tang 9K top unchanged),
   `make gowin` after each core patch (GW1NR-9), PR-able fixes.
5. Commits (user, 2026-11-04): base port first, then one commit per further fix,
   starting with the sprite read enable known from Pac-Man.

## 3a. Implementation, base port (2026-11-04)

Same structure as the Pac-Man port (its spec, sections 3a and 3b), files adapted.

- Clone `pinballwiz/TangNano9K-MsPacman` (user), branch `Port-to-Basys-3`, `make fetch`,
  `make project`.
- Clocking as Pac-Man: `PACMAN_CLOCKS` enables `ena_12`, `ena_6`, one clock domain.
  Basys 3 MMCM 24.576 MHz (arcade 6.144 MHz pixel rate). Tang rPLL 24.0 MHz
  (27 x 8 / 9).
- Core patches (`pacman.vhd`, `pacman_video.vhd`, both normalized to LF):
  - `mspacman_scanlines_signal`: scandoubler `scanlines` literal through a signal.
  - `mspacman_main_io`: `I_DIP_SW` (0x5080, replaces the constant `dipsw_reg`, default
    `"11001001"` as upstream), native video `O_R`, `O_G`, `O_B` (3/3/2),
    `O_COMP_SYNC_L`, `I_SCANLINES`. Defaults leave the Tang 9K top unchanged.
  - `mspacman_pal_rom_port`: 82s123 palette PROM address in full (`pal_rom_addr`, A4
    low), as Pac-Man.
- `pacman_vram_addr.vhd` is self-contained here (`pkg_pacman` use commented out) and
  instantiated (`u_vram_addr`): in the `.xpr`, unlike Pac-Man.
- `.xpr`: Pac-Man list plus `pacman_vram_addr.vhd` and `ROM_PGM_1.vhd`, without the
  Gowin PLLs and the Tang top.
- Wrapper `mspacman_basys3.vhd` from `pacman_basys3.vhd` (revised switch scheme: sw15
  audio off, sw14 scanlines 50 %, sw13 15 kHz, DIP `"11001001" xor sw(7:0)`, no machine
  options, PmodAMP2 GAIN low). XDC as Pac-Man.
- PROM script `make_mspacman_proms.sh` (default `mspacmab.zip` + `mspacman.zip`):
  boot1-4 to `ROM_PGM_0`, boot5 + boot6 to `ROM_PGM_1`, 5e + 5f to `GFX1`, 82s126.1m,
  82s126.4a, 82s123.7f.
- `Makefile`, `.gitignore`, `LICENSE`, `build.tcl`, `make_vhdl_prom.c`: Pac-Man files
  with names adapted, as creation patches.
- DIP bits 7:6: the upstream comments name bit 6 "cabinet" and bit 7 unknown. MAME
  `mspacman` defines bit 6 as difficulty (up = normal) and leaves bit 7 unused, the
  cabinet bit being in IN1 bit 7 (set to upright in the core). The wrapper header
  follows MAME, to be confirmed by the user.
- Checks: `make roms` (local romsets), `make elab` passed, `make diffs`, `make check`
  passed. `make gowin`: 0 errors, logic 2464/8640 (29 %), registers 798, BSRAM 22/26,
  identical to an unpatched upstream Gowin build.
- Hardware (user, 2026-11-04): works, sprite artifacts observed (fix in 3b).

## 3b. Sprite line buffer read enable (2026-11-04)

- Same fault as Pac-Man (its spec, section 3c): `u_sprite_ram` (generic `dpram`,
  2^12 x 4) reads without enable. The commented-out original is a `RAMB16_S4_S4` with
  `ENB => ENA_6`.
- Fix as Pac-Man, separate commit after the base port: `dpram` optional read enable
  `en_b_i : in std_logic := '1'` (audio RAMs unchanged), `u_sprite_ram`
  `en_b_i => ENA_6`. Patch `mspacman_sprite_ram_read_enable` (`dpram.vhd` normalized to
  LF). Applies to both builds (PR-able).
- Checks: `make elab`, `make check` passed. `make gowin`: 0 errors, resources unchanged
  (logic 2464, registers 798, BSRAM 22/26).
- Hardware (user, 2026-11-04): sprite fix works.

## 3c. 640x480 VGA output (2026-11-04)

Same change as Pac-Man (its spec, section 3d), applied from the Pac-Man fork commit
`a6a1c6a` with names adapted:

- `machine.conf`: `CLK_MHZ=24.571`, `CLK2_MHZ=25.595`, MMCM 7 / 43 / 25 / 24,
  `DERIVED=src/scandoubler_new.v:scandoubler_vga.v`.
- Core patch `mspacman_native_timing` (`O_HSYNC_NAT`, `O_VSYNC_NAT`).
- `scandoubler_vga.v` from the same patch as Pac-Man: this `scandoubler_new.v` equals
  the Pac-Man copy apart from line endings, the generated file is byte-identical, so
  the Pac-Man test bench result holds.
- Top, XDC (clock groups), `.xpr`, `LICENSE`, README as Pac-Man. Coin and start keep
  this core's inverted connection.
- Checks: `make elab`, `make check` passed. `make gowin` 0 errors, logic 2464,
  registers 798, BSRAM 22/26 (unchanged). Vivado build: LUTs 1643, registers 676, block
  RAM 11.5 tiles, WNS +25.161 / +34.146 ns, WHS +0.059 / +0.193 ns. Pending: Dell test.

## 3t. Test switch (2026-11-05)

- Request (user, 2026-11-05): reach the board's test screens for monitor tests (Dell
  1907FP and LG FLATRON L2000CP, sw12 up and down).
- Core patch `mspacman_test_switch`: PACMAN input `I_TEST_L` (IN1 bit 4, the board's test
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
  LUTs 1589, registers 610, block RAM 10.5 tiles, WNS +23.853 / +34.237 ns,
  WHS +0.093 / +0.122 ns (system / VGA clock). The core scan doubler is gone from the
  build (block RAM back to the base port figure). Hardware: works (user).

## 3d. Backlog: scanline levels (user, 2026-11-11)

- The scan doubler selects the scanline levels one bit too low (bits 4..1 of each
  6-bit colour for 1/2), so the top colour bit is lost on scanlines (sw14 up).
  Same bug as the MiST import fixed in the MiSTer-devel Congo Bongo port (its section
  3b, `basys3/mist_scandoubler_new.patch`): 1/2 = `{1'b0, c[5:1]}`,
  1/4 = `{2'b00, c[5:2]}`, 3/4 = their sum.
- Fix: the derived `basys3/.../sources_1/new/scandoubler_vga.v` (section 3c), the
  scan doubler of the build. The upstream `src/scandoubler_new.v` has the same bug
  but is no longer in the build.
- To look at the next time this port is changed (not hardware tested).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-03 | survey, spec draft           | decisions in section 3       |
| 2026-11-03 | `machine.conf`               | written, clone pending       |
| 2026-11-04 | base port (3a)               | elab, check, gowin passed    |
| 2026-11-04 | base port commit (user)      | works, sprite artifacts      |
| 2026-11-04 | sprite read enable (3b)      | elab, check, gowin passed    |
| 2026-11-04 | sprite fix (user)            | works on hardware            |
| 2026-11-04 | READMEs (docs)               | check passed                 |
| 2026-11-04 | 640x480 VGA output (3c)      | elab, check, gowin ok        |
| 2026-11-05 | test switch (3t)             | elab, check, gowin ok        |
| 2026-11-05 | monitor tests (user)         | 640x480 ok on both monitors  |
| 2026-11-05 | sw12 path removed, test sw12 | elab, check passed           |
| 2026-11-05 | Vivado builds (user)         | work, figures in metrics.csv |

Docs (2026-11-04): `basys3/README.md` (patch `*_basys3_readme`) and a Basys 3 section
in the upstream `README.md` (patch `readme_basys3_section`), same layout for the three
MikeJ-core ports.
