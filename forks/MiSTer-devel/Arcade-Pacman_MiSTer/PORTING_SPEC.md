# Pac-Man (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a), sets `mspacman`, `pacplus`, `puckman`. Build and hardware
test by the user. Default set `puckman` (section 3b).

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Pacman_MiSTer>                 |
| Commit     | `6b5ccb08145eadb31912b43d53a93ed522ab34b2` (2026-07-20)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Pacman.sv` is the MiSTer `emu`           |
| Romsets    | MRA sets, see the table in section 2                                   |

## 2. Survey (2026-11-16, user clone)

- Core: the MikeJ Pac-Man model (2006), MiSTer port by Sorgelig (2017), VHDL. Top
  `rtl/pacman.vhd` (entity `PACMAN`), T80 CPU, Namco WSG sound, `sn76489` and
  `ym2149` for the variants that use them.
- Clocking: one clock `clk_sys` 24.324 MHz (MiSTer PLL, `clk_vid` 48.648 MHz for the
  MiSTer video path) with clock enables `ENA_6`, `ENA_4`, `ENA_1M79` made in
  `Arcade-Pacman.sv`. No logic-made clocks in the core (unlike DK Jr).
- Games: one core, selected at run time by the MRA mod byte (`mod_plus`, `mod_ms`,
  `mod_alib`, `mod_ponp`, ... inputs of `PACMAN`). DIP switches from the MRA
  (`switches default`, banks 1 and 2, sometimes a third).
- ROM loading: at run time (`dn_addr` 16-bit, `dn_wr`) into `dpram` instances:
  program ROMs (`pacman_rom_descrambler.vhd`, 2 x 16 KB), character and sprite ROM
  (16 KB), colour PROMs, sound PROM, and a 64 KB program ROM for Jr. Pac-Man.
- Jr. Pac-Man: upstream marks its path as work in progress (`Arcade-Pacman.sv`:
  "functional path (ROM/video/scroll) WIP").
- Video: 3/3/2 colour, syncs, blanking, 15 kHz, picture sideways (vertical game).
- Audio: 10-bit unsigned (`O_AUDIO`).
- Existing related ports: the pinballwizz Pac-Man, Ms. Pac-Man and Pac-Man Plus
  forks (`pinballwiz/TangNano9K-*`) already run on the Basys 3.

MRA sets and local romsets (`~/roms`):

| MRA                                 | SET        | Romset local |
|-------------------------------------|------------|--------------|
| Pac-Man - Puck Man (JP, Set 1)      | `puckman`  | yes          |
| Pac-Man Plus                        | `pacplus`  | yes          |
| Ms. Pac-Man                         | `mspacman` | yes          |
| Ali Baba and 40 Thieves             | `alibaba`  | yes          |
| Crush Roller (Set 2)                | `crush2`   | yes          |
| Dream Shopper                       | `dremshpr` | yes          |
| Eggor                               | `eggor`    | yes          |
| Eyes (US, Set 1)                    | `eyes`     | yes          |
| Jump Shot                           | `jumpshot` | yes          |
| Lizard Wizard                       | `lizwiz`   | yes          |
| Mr. TNT                             | `mrtnt`    | yes          |
| Ponpoko                             | `ponpoko`  | yes          |
| Van-Van Car                         | `vanvan`   | yes          |
| Jr. Pac-Man (upstream WIP)          | `jrpacman` | yes          |
| Birdiy, Eeek!, Number Crash, Pac-Man Club, Super Glob, Woodpecker | - | no |
| Pac-Manic Miner (homebrew, no zip)  | -          | -            |

## 3. Plan

Approach as the other MiSTer-devel ports (Zaxxon, Kangaroo, Congo Bongo):

1. Tooling: `machine.conf` with `BOARD_TOP` empty, `SRC_DIR=rtl`, `B3_DIR=basys3`,
   MMCM 24.324 MHz (core clock, scan doubler at 4 x the 6.08 MHz pixel rate).
2. ROMs at build time: core patch, generic `ROM_INIT` (default false, MiSTer
   unchanged) and `rom_file` names on the ROM `dpram` instances. Derived
   `dpram_vivado.vhd` with `rom_mem.v` (inferred ROM, `$readmemh`). `make roms SET=...`
   builds the download image from the set's MRA (parts by CRC, MRA order, fill
   parts) and writes the ROM files, the mod byte and the DIP default for the wrapper.
3. One game per bitstream, `SET` per MRA, bitstream named per set
   (`basys3/pacman_basys3_<SET>.bit`), as Kangaroo.
4. Wrapper `pacman_basys3.vhd`: clock enables as `Arcade-Pacman.sv`, keyboard,
   buttons, joystick on Pmod JXADC, PmodAMP2 on Pmod JA (MiSTer-devel layout), DIPs on
   sw0-sw7 (bank 1 or the bank the game uses), flip sw11, MiST scan doubler with the
   scanline fix, 15 kHz on sw13, scanlines sw14, audio off sw15.
5. Vivado fixes as found in elaboration and synthesis. Generated-clock constraints
   not expected (one clock with enables).

Open questions (user):

- A. The pinballwizz Pac-Man family already runs on the Basys 3. Port this core
  fresh and independently (as DK Jr), with no code from those forks?
- B. Sets: all 12 working sets with local romsets, or a subset first (e.g.
  `puckman`, `mspacman`, `pacplus`)? Default set `puckman` (the MRA of this repo)?
- C. Jr. Pac-Man: leave out while upstream marks it work in progress?

Answers (user, 2026-11-16):

- A. Fresh and independent, as DK Jr: no code or data from the pinballwizz forks.
- B. `puckman` (default), `mspacman`, `pacplus` first, the other nine sets after.
- C. Include Jr. Pac-Man anyway, knowing upstream marks it work in progress. Changed
  (user, 2026-11-16): drop Jr. Pac-Man. Its download decrypts the program (XOR table
  by address range) and remaps the graphics, which a build-time ROM load would have
  to reproduce, or a replay of the download would need about 15 more block RAMs.
- D. ROM loading (user, 2026-11-16): `ROM_INIT` with an init file per ROM instance, as
  the other MiSTer-devel ports (not a replay of the download).

## 3a. Base port (user, 2026-11-16)

- `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, `CLK_MHZ=24.324`,
  `DERIVED=dpram.vhd:dpram_vivado.vhd`, `NEW_SRCS="rom_mem.v"`. Third-party imports
  and the scan doubler fix as DK Jr.
- Core patch `pacman_rom_init`: generic `ROM_INIT` (default false) on `PACMAN`,
  `rom_descrambler`, `PACMAN_VIDEO`, `PACMAN_AUDIO`, `rom_file` names on the six ROM
  instances (`pacman_prog0/1`, `pacman_gfx`, `pacman_wave`, `pacman_clut`,
  `pacman_pal`), `init_file` declared in `dpram.vhd` (unused).
- Core patch `pacman_entity_keyword`: the `entity` keyword on 15 entity instances
  (VRFC 10-2945, Quartus accepts them without). The six ROM instances get it in
  `pacman_rom_init` (same lines, patches must not overlap). The name sorts before
  `pacman_rom_init`, whose base includes it (patches apply in name order).
- `make roms SET=...` (`basys3/tools/make_pacman_roms.sh`, `make_pacman_roms.py`):
  download image from the MRA, parts by CRC in the MRA's zips, cut as the core's
  download decode routes it (fixed offsets until section 3b), package `pacman_roms_pkg`
  (ROM lengths, mod byte, DIP defaults).
- Derived `dpram_vivado.vhd` from the DK Jr copy (same upstream `dpram.vhd`), without
  the narrow-ROM option. ROMs on `rom_mem.v` (inferred).
- Wrapper `pacman_basys3.vhd` (from the Zaxxon wrapper): clock enables as the MiSTer
  top (/4, /6, /13), inputs and DIPs as the MiSTer top for all mods (one control set),
  DIP bank 2 (`dipsw1`) on sw0-sw7, flip sw11, syncs inverted for the scan doubler
  (active high from the core), 10-bit unsigned audio to the DAC, hiscore and pause
  tied off, `mod_jr` 0.
- Makefile: bitstream per set as Kangaroo. Default set `mspacman` for now: the local
  `puckman.zip` is an older MAME dump (`namcopac.6e` ...), 6 program ROMs of the
  Puck Man MRA (`pm1_prg1-6`) are missing. User decision pending.
- Checks: `make elab`, `make check`, `make roms` (`mspacman`, `pacplus`). Build and
  hardware test by the user.

## 3b. Puck Man PROMs (2026-11-18)

- Hardware test of `puckman` (new `puckman.zip`, matches the MRA): sound frequency
  wrong, colours mostly missing (user).
- Cause: `make_pacman_roms.py` cut the image at the Ms. Pac-Man offsets (PROMs at
  0xC000). The Puck Man MRA has 2 KB character parts and the sprite pair four times,
  the PROMs follow at 0xD000. The core decodes the PROMs by `dn_addr(15:14) = 11` and
  `dn_addr(9:8)` / `(9:4)`, so the MiSTer writes them twice (sprite data at 0xC000,
  then the PROMs at 0xD000, the last write wins). The Basys 3 build had sprite data in
  the wave, colour lookup and palette ROMs.
- Fix (refactor): the generator routes each image byte through a model of the core's
  download decode (`decode()`), the last write wins, and checks that each ROM is fully
  written. Replaces the per-set offsets, so other MRA layouts need no new table. The
  Jr. Pac-Man decode (`mod_jr`) is not modelled (no Jr. set in the build).
- Checks: ROM files of `puckman` equal the zip contents (program, graphics, 1m, 4a,
  7f), `mspacman` and `pacplus` PROMs unchanged (CRC), `make check` passed.
- Default set `puckman` (user, after the hardware test): Makefile `SET`, help,
  `make_pacman_roms.sh`, `basys3/README.md`. Closes the open item of section 3a.

## 3c. Shared Basys 3 shell (2026-11-19, `forks/shell/SPEC.md` step 2)

- First port on the shell (reference). `machine.conf` `B3_SHELL=1`, the `.xpr` lists
  `imports/basys3_shell/basys3_shell_pkg.vhd` and `basys3_shell.vhd`.
- `pacman_basys3.vhd` (421 to 299 lines): clock, clock enables, inputs and DIP switches
  as before, the core, the shell instance (`AUDIO_BITS => 10`, `SYNC_HIGH => true`,
  colours by `expand6`, same bit replication as before). Removed: video path, keyboard,
  synchronizers, button and stick mapping, DAC, JA, LEDs (now in the shell, same
  logic). `to_sl` from `basys3_shell_pkg`.
- `basys3/README.md`: section "Board side".
- Checks: `make elab`, `make check` passed. Build and hardware test (shell spec
  section 7) by the user.

## 3d. High scores in the flash (2026-11-20, `docs/hiscore-flash.md`)

First port of the high score saving (user, 2026-11-20). Changes:

- Wrapper: `hiscore.v` (rtl, MiSTer parameters of the Pac-Man top) and
  `hiscore_flash` (new source, `NEW_SRCS`), core `pause` and `hs_*` ports
  connected, core reset held during the start-up read. QSPI ports, shell
  `LED_EXT`: led15 flash write, led14 restored. GAME_ID "PAC" and the mod byte,
  slot 0 (0x3E0000).
- `make_pacman_roms.py`: MRA index 3 config bytes and `nvram` size into
  `pacman_roms_pkg` (`PACMAN_HS_CFG`, `PACMAN_HS_CFG_LEN`, `PACMAN_HS_LEN`).
  Without a config: `PACMAN_HS_LEN` 0, flash unused. All three sets: 40 and 11
  bytes.
- XDC: QSPI pins enabled. Makefile: `erase-hiscores` (slot 0 only, 0x2000 bytes).
- README: high scores section, LEDs, `erase-hiscores`.
- Simulation (dev only): `sim/` (test bench, flash model, `run_sim.sh <fork>`).
- No core change. `hiscore.v` uses `ram_addr` before its declaration: xsim needs
  `--relax`, elaboration passed. Vivado synthesis accepts it (user build).

## 3e. Remaining sets (user, 2026-11-26, implemented 2026-11-27)

Answer B of section 3 deferred the other sets. Now planned, after the orientation
decision (`forks/shell/SPEC.md` section 17).

- Sets with local romsets: `alibaba`, `crush2`, `dremshpr`, `eggor`, `eyes`,
  `jumpshot`, `lizwiz`, `mrtnt`, `ponpoko`. `vanvan` when the user supplies the zip.
  Jr. Pac-Man stays out (section 3, C).
- Per set: ROM script `case` entry (MRA by CRC, no new table expected), README set
  table, Makefile help, `make roms` check of the ROM files against the zip.
- Already in the top: mod decode (`MOD_*`, all upstream values), set-specific inputs.
  To check per set: DIP bank and defaults, high score config, ROM sizes against the
  block RAM.
- Orientation: `dremshpr` and `vanvan` are ccw (MRA, upstream `rotate_ccw`), `ponpoko`
  horizontal. ccw sets flipped by default (`flip_screen`, as Centipede), per the
  target side of section 17.
- Build and hardware test by the user: all 10 sets pass (2026-11-28, 2026-11-29).

Implementation (2026-11-27):
- `vanvan.zip` supplied locally: `vanvan` included.
- ROM script: `case` entries for the 10 sets. `make_pacman_roms.py` unchanged in
  its decode: all 10 images fill the six ROMs (no error), the ROM sizes are those of
  the existing sets (no block RAM change).
- Mod bytes (MRA): alibaba 10, crush2 3 (no mod), dremshpr 14, eggor 7, eyes 7,
  jumpshot 16, lizwiz 6, mrtnt 7, ponpoko 11, vanvan 12. All decoded in the top
  already.
- Finding: eggor, eyes and mrtnt share mod 7. The high score game ID was "PAC" & mod,
  so a set would restore another set's scores (eyes and mrtnt also have the same save
  length, 66). Refactor: `make_pacman_roms.py` writes `PACMAN_GAME_ID` = CRC-32 of the
  set name, the top passes it to `hiscore_flash`. Effect: scores saved by an earlier
  puckman, mspacman or pacplus bitstream do not match the new ID and are replaced at
  the first save.
- Finding: Van-Van Car audio is signed (MiSTer `AUDIO_S = mod_van`, core output
  `wav1s + wav2s`). Top: MSB inverted for `MOD_VAN` (`audio_u`). Dream Shopper
  audio is unsigned (`wav1u + wav2u + wav3u`).
- Orientation: `ROTATE_CCW` = `MOD_DSHOP or MOD_VAN` (MiSTer `rotate_ccw`).
  `flip_screen <= sw(11) xor ROTATE_CCW`.
- High scores: `jumpshot` MRA has `<nvram>` without size: no saving (as MiSTer).
- DIP switches: sw0-sw7 = MRA bits 16-23 (bank 2). Cabinet bits and bank 3
  (`ponpoko`, `vanvan`, `dremshpr`) fixed at the MRA default.
- README: set table (maker and year from the MRAs), buttons, orientation, DIP note,
  Jump Shot note. Makefile help.
- Checks: ROM script for all 10 sets, `make elab` with alibaba, vanvan, jumpshot,
  `make check` passed. ROM files restored to puckman.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-16 | survey, plan (sections 2-3)  | answers A-C (user)           |
| 2026-11-16 | base port (3a)               | elab, check, build by user   |
| 2026-11-16 | mspacman hardware test       | looks good (user)            |
| 2026-11-18 | puckman hardware test        | sound, colours wrong (user)  |
| 2026-11-18 | ROM decode model (3b)        | check passed, rebuild: user  |
| 2026-11-18 | puckman rebuild, hardware    | sound, colours fixed (user)  |
| 2026-11-18 | default set puckman (3b)     | check passed                 |
| 2026-11-18 | pacplus hardware             | pass (user)                  |
| 2026-11-19 | shared shell (3c)            | elab, check, build by user   |
| 2026-11-19 | shell build, hardware        | pass (user)                  |
| 2026-11-19 | clk_vid rebuild, hardware    | pass (user), setup/hold met  |
| 2026-11-19 | shared third-party (step 4)  | check passed, no HDL change  |
| 2026-11-20 | high scores (3d)             | elab, check passed           |
| 2026-11-20 | high scores build, hardware  | pass (user)                  |
| 2026-11-20 | LICENSE upstream list        | fixed (Kangaroo text)        |
| 2026-11-26 | remaining sets planned (3e)  | not started                  |
| 2026-11-27 | remaining sets (3e)          | ROM script all 10, elab      |
|            |                              | (3 sets), check passed,      |
|            |                              | build by user                |
| 2026-11-28 | vanvan build, hardware       | pass (user): sound, flip,    |
|            |                              | coin/start                   |
| 2026-11-28 | dremshpr build, hardware     | pass (user): top on the left |
| 2026-11-28 | eggor, eyes, mrtnt hardware  | pass (user): separate high   |
|            |                              | scores                       |
| 2026-11-29 | jumpshot build, hardware     | pass (user): no high score   |
|            |                              | saving                       |
| 2026-11-29 | ponpoko build, hardware      | pass (user): coin, start     |
| 2026-11-29 | alibaba, crush2, lizwiz      | pass (user)                  |
|            | hardware                     |                              |
| 2026-11-29 | remaining sets (3e)          | all 10 pass, done            |
