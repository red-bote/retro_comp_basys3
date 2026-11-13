# Pac-Man Plus Basys 3 port: porting specification

Status: base port and sprite fix (3b) work on hardware (2026-11-04).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/pinballwizz/TangNano9K-PacmanPlus>                   |
| Commit     | `183a3bcbe1b8051a552b1edde7c8dd8d44500cd7` (2025-08-30)                  |
| ZIP_SHA256 | `82796b5bb5abe74917abd6fc3e222978b2f9cc8014203b77dd767570fe1f7e80`       |
| SRC_DIR    | `TN9K-PacPlus`                                                           |
| Board top  | `src/TN9K-Pacplus.vhd` (constraints file named `TN9K-Pacman.cst`)        |
| Romset     | `pacplus.zip` (complete, encrypted program)                              |

- `make_pacplus_proms.bat`: `main.bin` = pacplus.6e-6j (`ROM_PGM_0`), `gfx1.bin` =
  pacplus.5e + 5f, PROMs `82s126.1m` (`PROM1_DST`), `pacplus.4a` (`PROM4_DST`),
  `pacplus.7f` (`PROM7_DST`). Local: `~/roms/pacplus.zip`.

## 2. Survey (2026-11-04, archive in `dloads/`)

- Core: MikeJ Pac-Man model, file set as Ms. Pac-Man plus `pacman_rom_descrambler.vhd`.
- Program decryption in logic: `rom_descrambler` (d18c7db 2013, BSD-style terms as
  MikeJ) instantiates `ROM_PGM_0` and decrypts on the fly (`cpu_m1_l`, address). Mode
  signals inside the architecture: `PLUS = '1'`, `MSPACMAN`, `MRTNT`, `JMPST`, `EEEK`,
  `GLOB` = `'0'`. The `MSPACMAN` mode (auxiliary board overlay, patch traps, MAME
  `mspacman` comments) is relevant to the later Ms. Pac-Man original-romset option.
- Same porting faults as Pac-Man and Ms. Pac-Man:
  - scandoubler `scanlines => "00"` literal (`pacman.vhd:679`).
  - palette PROM `ADDR(3 downto 0)` partial (`pacman_video.vhd:460`).
  - sprite line buffer `dpram` (12,4) without read enable (`pacman_video.vhd:366`).
- DIP: constant `dipsw_reg` (`pacman.vhd:742-746`), `"11001001"` (bonus 10000,
  3 lives, 1 coin 1 play, bits 7:6 '1').
- `pacman_vram_addr.vhd` self-contained (`pkg_pacman` commented), instantiated.
- Clocking, Gowin specifics (two rPLLs, Tang top) as Ms. Pac-Man.

## 3. Decisions (user, 2026-11-04)

1. Plain upstream clone at `pinballwiz/TangNano9K-PacmanPlus`, branch `Port-to-Basys-3`.
   GitHub fork later (`origin` = fork, `upstream` = pinballwizz).
2. As Ms. Pac-Man: base port commit first, then one commit per further fix (sprite read
   enable known).
3. I/O and switches as Pac-Man (revised scheme), Tang build kept working, PR-able fixes.

## 3a. Implementation, base port (2026-11-04)

- Clone `pinballwiz/TangNano9K-PacmanPlus` (user, `origin` pinballwizz), branch
  `Port-to-Basys-3`, `make project`. `pacman.vhd`, `pacman_video.vhd` normalized to LF.
- Core patches as Ms. Pac-Man: `pacplus_scanlines_signal`, `pacplus_main_io`
  (`I_DIP_SW` default `"11001001"`, native video, `I_SCANLINES`), `pacplus_pal_rom_port`.
- `.xpr`: Pac-Man list plus `pacman_vram_addr.vhd` and `pacman_rom_descrambler.vhd`.
- Wrapper `pacplus_basys3.vhd` from `mspacman_basys3.vhd`. XDC as Pac-Man.
- PROM script `make_pacplus_proms.sh` (default `pacplus.zip`), fork files as Ms. Pac-Man.
  `LICENSE` exclusions also name the d18c7db descrambler.
- Coin and start: this core inverts `I_COIN1`, `I_1P_START`, `I_2P_START` internally
  (active high ports, Tang top without `not`), unlike Ms. Pac-Man. The wrapper connects
  them without inversion.
- DIP bits 7:6 in the wrapper header: difficulty 6, ghost names 7 (as Pac-Man, MAME
  `pacplus`). Upstream comments: bit 7 "character set ?", bit 6 unclear.
  Bit 7 confirmed on hardware (user, 2026-11-04): up shows the alternate names
  ("AAAAAAAA", "BBBBBBBB").
- Checks: `make roms`, `make elab` passed, `make diffs`, `make check` passed.
  `make gowin`: 0 errors, logic 2494/8640 (29 %), registers 798, BSRAM 18/26, identical
  to an unpatched upstream Gowin build.
- Hardware (user, 2026-11-04): works.

## 3b. Sprite line buffer read enable (2026-11-04)

- Same fault and fix as Pac-Man (its spec, section 3c) and Ms. Pac-Man (3b), separate
  commit after the base port: `dpram` optional read enable `en_b_i` (default `'1'`,
  audio RAMs unchanged), `u_sprite_ram` `en_b_i => ENA_6`. Patch
  `pacplus_sprite_ram_read_enable` (`dpram.vhd` normalized to LF). PR-able.
- Checks: `make elab`, `make check` passed. `make gowin`: 0 errors, resources unchanged
  (logic 2494, registers 798, BSRAM 18/26).
- Hardware (user, 2026-11-04): sprite fix works.

## 3c. 640x480 VGA output (2026-11-05)

Same change as Pac-Man (its spec, section 3d), applied from the Pac-Man fork commit
`a6a1c6a` with names adapted:

- `machine.conf`: `CLK_MHZ=24.571`, `CLK2_MHZ=25.595`, MMCM 7 / 43 / 25 / 24,
  `DERIVED=src/scandoubler_new.v:scandoubler_vga.v`.
- Core patch `pacplus_native_timing` (`O_HSYNC_NAT`, `O_VSYNC_NAT`).
- `scandoubler_vga.v` from the same patch as Pac-Man: this `scandoubler_new.v` equals
  the Pac-Man copy apart from line endings, the generated file is byte-identical, so
  the Pac-Man test bench result holds.
- Top, XDC (clock groups), `.xpr`, `LICENSE`, README as Pac-Man. Coin and start stay
  connected without inversion (this core inverts them).
- Checks: `make elab`, `make check` passed. `make gowin` 0 errors, logic 2494,
  registers 798, BSRAM 18/26 (unchanged). Pending: user Vivado build (README resource
  table), Dell test.

## 3t. Test switch (2026-11-05)

- Request (user, 2026-11-05): reach the board's test screens for monitor tests (Dell
  1907FP and LG FLATRON L2000CP, sw12 up and down).
- Core patch `pacplus_test_switch`: PACMAN input `I_TEST_L` (IN1 bit 4, the board's test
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
  LUTs 1545, registers 610, block RAM 8.5 tiles, WNS +23.391 / +33.854 ns,
  WHS +0.023 / +0.077 ns (system / VGA clock). The core scan doubler is gone from the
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
| 2026-11-04 | survey, spec draft           | sections 2 and 3             |
| 2026-11-04 | `machine.conf`, `make fetch` | SHA-256 verified             |
| 2026-11-04 | base port (3a)               | elab, check, gowin passed    |
| 2026-11-04 | base port commit (user)      | works on hardware            |
| 2026-11-04 | sprite read enable (3b)      | elab, check, gowin passed    |
| 2026-11-04 | sprite fix (user)            | works on hardware            |
| 2026-11-04 | READMEs (docs)               | check passed                 |
| 2026-11-05 | 640x480 VGA output (3c)      | elab, check, gowin ok        |
| 2026-11-05 | test switch (3t)             | elab, check, gowin ok        |
| 2026-11-05 | monitor tests (user)         | 640x480 ok on both monitors  |
| 2026-11-05 | sw12 path removed, test sw12 | elab, check passed           |
| 2026-11-05 | Vivado builds (user)         | work, figures in metrics.csv |

Docs (2026-11-04): `basys3/README.md` (patch `*_basys3_readme`) and a Basys 3 section
in the upstream `README.md` (patch `readme_basys3_section`), same layout for the three
MikeJ-core ports.
