# Ms. Pac-Man Basys 3 port: porting specification

Status: draft (2026-11-03). Upstream surveyed, decisions in section 3. Clone pending.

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
   (core patch), sw13 15 kHz, sw12:sw11 scanlines.
4. Tang build integrity as DK: core changes behind defaults (Tang 9K top unchanged),
   `make gowin` after each core patch (GW1NR-9), PR-able fixes.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-03 | survey, spec draft           | decisions in section 3       |
| 2026-11-03 | `machine.conf`               | written, clone pending       |

Note: `CLK_MHZ=24.576` in `machine.conf` (as DK/DKJr). The Tang top feeds `CLK_24MHz`
from an rPLL (27 MHz input), exact frequency to be checked against the core's 6.144 MHz
pixel enable before the first build.
