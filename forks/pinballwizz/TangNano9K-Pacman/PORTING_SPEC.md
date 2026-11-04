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

Note: `CLK_MHZ=24.576` in `machine.conf` (as DK/DKJr). The Tang top feeds `CLK_24MHz`
from an rPLL (27 MHz input), exact frequency to be checked against the core's 6.144 MHz
pixel enable before the first build.

Docs (2026-11-04): `basys3/README.md` (patch `*_basys3_readme`) and a Basys 3 section
in the upstream `README.md` (patch `readme_basys3_section`), same layout for the three
MikeJ-core ports.
