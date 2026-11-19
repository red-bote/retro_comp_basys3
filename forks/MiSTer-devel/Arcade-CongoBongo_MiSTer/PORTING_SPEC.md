# Congo Bongo Basys 3 port: porting specification

Status: base port (section 3a), scanline fix (section 3b). Controls, sound, DIP
switches, flip and scanlines good on hardware (user, 2026-11-10).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-CongoBongo_MiSTer>               |
| Commit     | `6f32b13a652a16cf5b29260dc9b8da775b6c75c4` (2026-08-29)                  |
| ZIP_SHA256 | `72d77ad6893f4f83a66c75d9a1716fb0ad14f749f09a954ca28184e8e8321e61`       |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-CongoBongo.sv` is the MiSTer `emu` top     |
| Romsets    | `congo.zip` (MAME, local in `~/roms`)                                    |

## 2. Survey (2026-11-10, user clone)

- Core by darfpga (`rtl/congo_bongo.vhd`), VHDL, derived from the Zaxxon core (same
  structure, `dpram` / `gen_ram`, T80se). Sound board `congo_sound_board.vhd`: T80se,
  two SN76489 (`rtl/sn76489`), sample player.
- Clocking: one 24 MHz clock `clock_24` with enables (pixel 6 MHz), as Zaxxon. RAMs
  and ROMs clocked on `not clock_24` (as Zaxxon, worked on the Basys 3). Meets the
  one-clock rule.
- ROM loading: at run time through `dl_addr` / `dl_wr` / `dl_data` (`ioctl` index 0,
  18-bit address) into writable `dpram` RAMs. MRA image layout (`dl_addr`):

  | Range       | ROM                    | Size    | MRA parts              |
  |-------------|------------------------|---------|------------------------|
  | 00000-07FFF | CPU                    | 32 KB   | rom1-4                 |
  | 08000-08FFF | char graphics 1        | 4 KB    | rom5                   |
  | 09000-09FFF | char graphics 2        | 4 KB    | rom5 (again)           |
  | 0A000-0DFFF | tile map 1, 2          | 2x8 KB  | rom6, rom7             |
  | 0E000-13FFF | background bits 1-3    | 3x8 KB  | rom8, rom9, rom10      |
  | 14000-17FFF | sprite bits 2          | 16 KB   | rom11, rom14           |
  | 18000-1BFFF | sprite bits 1          | 16 KB   | rom12, rom13           |
  | 1C000-1FFFF | sprite bits 3          | 16 KB   | rom16, rom15           |
  | 20000-21FFF | sound CPU              | 8 KB    | rom17                  |
  | 22000-220FF | palette                | 256 B   | mr019 / `congo.u68`    |

  About 136 KB of ROM.
- `dpram.vhd`: generic inferable VHDL (no `altsyncram`), `ramstyle` attribute only.
  Needs an init generic for ROM contents, possibly a derived Vivado copy (as Zaxxon).
- Samples: 5 WAV files (8-bit, 11.025 kHz, 11,566 bytes) are a VHDL constant ROM in
  the repository (`rtl/congo_samples.vhd`, upstream file, no romset data needed). Fit
  in block RAM. No SDRAM path, no sample reduction needed.
- Block RAM estimate: ROM about 31 RAMB36, samples about 3, RAMs about 3, scan doubler
  1: about 38 of 50.
- Romset names: the MRA names (`congo_rev_c_rom1.u21` ...) differ from the local MAME
  `congo.zip` (`congo1.u35` ...). All 18 parts match by CRC32 (checked 2026-11-10).
  `make roms` selects the parts by CRC.
- Other sets: `Tip Top (3 board stack).mra` moved out of `releases/` upstream (commit
  6f32b13). Its program ROMs (`tiptop1-4`) are not local. The local `congoa.zip` holds
  only `mr018.u68` (palette of that set). Not planned.
- DIP switches: bank 1 `sw1_input` from the OSD (index 254), MRA default `7F` (bonus,
  difficulty, lives, sound in attract mode, cabinet). Bank 2 fixed `x"33"` (1 coin
  1 credit) in the MiSTer top.
- Inputs: coin, 2 starts, joystick, one button (jump), cocktail inputs driven with the
  same controls. OSD "Diagonal joystick" (`status[10]`, default off): rotates the
  directions 45 degrees (up = up and right ...) for a diagonal-mounted stick.
- Flip: `flip_screen(~status[7])`, flip on with the OSD default (as Zaxxon).
- Reset: MiSTer holds reset until the ROM download completes.
- Video: 15 kHz, 3/3/2 colour, picture sideways (vertical game).
- Vivado issues expected from the Zaxxon port: T80 instances without the `entity`
  keyword (`rtl/t80/T80se.vhd` etc.), `hflip2 <= hflip xor (not(hcnt(8)) &
  "0000000")` (9 bits xor 8 bits, `congo_bongo.vhd`). Correction (3a): this T80
  version instantiates components declared in `T80_Pack.vhd`, no fix needed.

## 3. Plan

1. Tooling: `machine.conf` with `BOARD_TOP` empty, `SRC_DIR=rtl`, project in
   `rtl/basys3/`, one 24 MHz MMCM output, scan doubler on the same clock (as Zaxxon).
2. ROMs at build time, as Zaxxon: core patch, generic `ROM_INIT` on `congo_bongo` and
   `congo_sound_board` (default false, MiSTer unchanged), a ROM name per `dpram`.
   `make roms` (`rtl/tools/make_congo_roms.sh`) builds the MRA image from `congo.zip`
   by CRC and writes a VHDL package with the ROM contents. Derived `dpram_vivado.vhd`
   with the init from the package (`dpram.vhd` declares the generic, unused).
3. Vivado fixes as Zaxxon: `entity` keyword on the T80 instances, vector widths.
4. Wrapper `congo_bongo_basys3.vhd`: keyboard, buttons, JA joystick, DIP bank 1 on
   sw0-7 (default `7F` xor switches), bank 2 `x"33"`, flip on sw11 (`not sw(11)`),
   service on sw12, diagonal joystick on sw10 (up = on), PmodAMP2 (16-bit audio), MiST
   scan doubler at 24 MHz.
5. Build, hardware test, READMEs (as Zaxxon).
6. Refactoring candidate (to be agreed): the MRA image builder of Zaxxon, Naughty Boy
   and Congo Bongo as one shared script per fork template.

## 3a. Base port (user, 2026-11-10: go for it)

- `machine.conf`: `BOARD_TOP` empty, `CLK_MHZ=24`, `DERIVED=dpram.vhd:dpram_vivado.vhd`.
  Third-party imports as Zaxxon. Upstream `rtl/` has LF line endings.
- ROMs: `make roms` (`rtl/tools/make_congo_roms.sh`) finds the MRA parts in the zip
  by CRC-32 (`unzip -v` listing), builds the download image (139,520 bytes) and writes
  `rtl/roms/congo_roms_pkg.vhd` (13 ROMs, generated, not committed).
- Core patch `congo_rom_init`: generic `ROM_INIT` (default false) on `congo_bongo`
  and `congo_sound_board` (passed through), `init_file => rom_file("congo_...")` on
  the 13 ROM `dpram`s, `dpram.vhd` declares `init_file` (unused).
- Core patch `vivado_vector_widths`: `hflip2` mask padded to 9 bits (as Zaxxon).
- Derived `dpram_vivado.vhd`: the Zaxxon copy (same upstream `dpram.vhd`), package
  `congo_roms_pkg`.
- Wrapper `congo_bongo_basys3.vhd` (from the Zaxxon wrapper): no game sets, no wave
  ROM, one button (jump), DIP bank 1 `x"7F" xor sw(7:0)`, bank 2 `x"33"`, flip
  `not sw(11)`, service sw12, sw10 diagonal joystick (as the MiSTer top
  `status[10]`), audio unsigned 16-bit (MiSTer `AUDIO_S = 0`) to the DAC directly.
- XDC: the Zaxxon XDC patch (no generated clocks). `.xpr`: 26 sources (T80 with
  `T80_Pack`, SN76489, samples, sound board).
- Fork files (creation patches): `Makefile`, `LICENSE`, `rtl/basys3/build.tcl`,
  `rtl/tools/make_congo_roms.sh`. `.gitignore` (upstream) patched as Zaxxon.
- Build (agent): LUTs 3602, block RAM 43 of 50, timing met (WNS +11.932 ns, WHS
  +0.118 ns). `make elab`, `make diffs`, `make check` passed.

## 3b. Scanline colours (2026-11-10)

- Hardware (user): colours wrong with sw14 up (scanlines), right with sw14 down.
- Cause: the MiST `scandoubler_new.v` import selects the scanline levels one bit too
  low (`{1'b0, sd_out[16:13], 1'b0}` for 1/2: bits 4..1 of the 6-bit colour). The top
  bit is lost: level 3 of 7 gives 6 of 15 on a scanline, level 4 gives 1 of 15.
- Fix: `{1'b0, c[5:1]}` (1/2), `{2'b00, c[5:2]}` (1/4) and their sum (3/4), recorded as
  the third-party patch `basys3/mist_scandoubler_new.patch` (Congo Bongo only). Since
  2026-11-19 shared by all shell ports: `forks/third_party/mist/scandoubler_new.patch`.
- Same code in the Kangaroo, Zaxxon and Naughty Boy imports and in the pinballwiz
  sources (Mappy, Dig Dug, Moon Patrol, DK, DK Jr, Pac-Man family). Kangaroo, Zaxxon
  and Naughty Boy show no visible artefacts: backlog in their specs (user, 2026-11-10).

## 3c. Basys 3 files at the repository root (user, 2026-11-13)

As Zaxxon (its `PORTING_SPEC.md` sections 3i, 3j): `rtl/basys3/` moved to `basys3/`,
`rtl/tools/` and `rtl/roms/` below it, so `rtl/` holds only upstream files and core
patches.

- `machine.conf`: `B3_DIR=basys3`, `UNZIP_DIR=basys3/tools/unzip`.
- `.xpr`: core sources `$PPRDIR/../rtl/...`, ROM files `$PPRDIR/roms/...`. Stale Vivado
  outputs (`.cache`, `.gen`, `.hw`, `.ip_user_files`, `.sim`) removed, `.runs` kept.
- Makefile, `.gitignore`, READMEs, ROM scripts (make_congo_roms.sh): new paths.
- Comments: wrapper header `Source:` line dropped (no source top). Port comments
  start with a capital letter and end with a period. `ROM_INIT` and `init_file`
  comments of the core patches reworded.
- Patches: creation patches with the new paths, core patches with changed files
  rewritten, `make diffs`.
- Checks: `make check`, `make elab`, `make roms`. Build by the user.

## 3d. Pmod swap: joystick on JXADC, PmodAMP2 on JA (user, 2026-11-15)

User: reverse the Pmod headers of the MiSTer-devel ports (`forks/SPEC.md` section 2).

| Device    | Before                    | After                                         |
|-----------|---------------------------|-----------------------------------------------|
| Joystick  | JA 1/2/3/4/7, `JA` in     | JXADC 1/2/3/4/7 (J3/L3/M2/N2/K3), `JXADC` in  |
| PmodAMP2  | JXADC 1/2/4, `JXADC` out  | JA 1/2/4 (J1/L2/G2), `JA` out                 |

- Wrapper: port directions and widths swapped, joystick synchronizer reads `JXADC`,
  audio drives `JA(3 downto 0)`, header and comments updated.
- XDC: JA and JXADC sections rebuilt from the Digilent master, pull-ups on the
  joystick pins (JXADC).
- README: hardware line and IO table.
- Checks: `make check`, `make elab`. Build and hardware test by the user.

## 3e. Alternative set: Tip Top (user, 2026-11-16: go for it)

Tip Top (`tiptop`, Sega 1983), on the Congo Bongo core (MRA `rbf` CongoBongo). MRA
`_alternatives/_Congo Bongo/Tip Top (3 board stack).mra` from
`MiSTer-devel/MRA-Alternatives_MiSTer`, copied to the fork's `releases/` (no ROM data).

- Differs from `congo`: the 4 main CPU ROMs (`tiptop1-4`) and the palette PROM
  (`mr018.u68`). The MRA names only `congo.zip`, but the Tip Top ROMs are in
  `tiptop.zip` (local, MAME split set): zips `tiptop.zip`, `congo.zip`, parts by CRC.
- Refactoring (favoured over a second hard-coded part list): new
  `basys3/tools/make_congo_roms.py` builds the download image (MRA index 0) from the
  set's MRA, parts by CRC in the zips, `repeat` and inline parts. The script keeps the
  SET table (MRA, zips) and the package. `congo` output compared byte for byte
  before and after. The `unzip/` directory is no longer used.
- DIP default as the MRA (same for both sets).
- Bitstream per set, as Kangaroo (its `PORTING_SPEC.md` section 3l): `make bitstream`
  writes `basys3/<PRJ>_<SET>.bit`, `basys3/roms/.done` holds the set name, the
  Makefile regenerates the ROM files when `SET` differs, `make load SET=...` loads
  that set's bitstream (builds it when missing). `.gitignore`: `/basys3/*.bit`.
- Makefile `help` in the Zaxxon layout, README build section.
- Checks: `make roms` for both sets (every part found by CRC), `make check`. Build
  and hardware test by the user.

## 3f. Shared Basys 3 shell (2026-11-19, `forks/shell/SPEC.md` step 3)

- `machine.conf` `B3_SHELL=1`, the `.xpr` lists
  `imports/basys3_shell/basys3_shell_pkg.vhd` and `basys3_shell.vhd`.
- `congo_bongo_basys3.vhd` (346 to 224 lines): clock, inputs (diagonal joystick on
  sw10, service on sw12), DIP switches and the core as before, the shell instance
  (`AUDIO_BITS => 16`, unsigned, syncs active low as from the core, colours by
  `expand6`, same bit replication as before). Removed: video path, keyboard,
  synchronizers, button and stick mapping, DAC, JA, LEDs (now in the shell, same
  logic).
- `basys3/README.md`: section "Board side".
- Checks: `make elab`, `make check` passed. Build and hardware test by the user.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-10 | survey, spec, plan           | approved (user)              |
| 2026-11-10 | base port (3a), build        | bitstream, timing met        |
| 2026-11-10 | hardware test                | scanline colours wrong       |
| 2026-11-10 | scanline fix (3b), build     | bitstream, timing met        |
| 2026-11-10 | hardware test (sw14)         | scanlines good (user)        |
| 2026-11-10 | hardware test                | controls, sound, DIPs, flip  |
| 2026-11-10 | READMEs                      | basys3 README, root section  |
| 2026-11-13 | basys3/ at repo root (3c)    | check, elab, build by user   |
| 2026-11-15 | Pmod swap (3d)               | check, elab, build by user   |
| 2026-11-16 | alternative set (3e)         | roms, check, build by user   |
| 2026-11-18 | tiptop hardware              | pass (user)                  |
| 2026-11-19 | shared shell (3f)            | elab, check, build by user   |
| 2026-11-19 | shell build, hardware        | pass (user), setup/hold met  |
| 2026-11-19 | shared third-party (step 4)  | check passed, no HDL change  |
