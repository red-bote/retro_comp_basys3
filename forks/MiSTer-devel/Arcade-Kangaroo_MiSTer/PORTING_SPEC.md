# Kangaroo Basys 3 port: porting specification

Status: base port, WAIT_n fix (3b), reset polarity fix (3c, picture and sound on
hardware), scan doubler clock fix (3d). Hardware test passed (user).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Kangaroo_MiSTer>                 |
| Commit     | `7745ee3cb83b51465bed1f7291b8334be4d281a2` (pushed 2026-10-28)           |
| ZIP_SHA256 | `f374e626a3d0d8862c4069f5dd8905c9889e27fca04f29438182ee380435004f`       |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-Kangaroo.sv` is the MiSTer `emu` top       |
| Romset     | `kangaroo.zip` (MAME `kangaroo`), local in `~/roms`                      |

## 2. Survey (2026-11-07, archive in `dloads/`)

- Core by Rodimus (2026), MIT (`Arcade-Kangaroo.sv` header), based on MAME
  `kangaroo.cpp`. Also runs Funky Fish (`releases/Funky Fish.mra`, mod byte).
  SystemVerilog with packages and structs (`chip_pool_pkg.sv`, `ram_pool_pkg.sv`).
- Hardware: main Z80 and sound Z80 (T80s), AY-3-8910 (jt49), MB8841 protection MCU
  (`rtl/cpu/mb88_sv`), blitter. `kangaroo_dispatcher.sv` holds ROMs, RAM pool and the
  CPU and sound boards (`rtl/boards/kangaroo/`).
- Clocking: one 10 MHz clock `clk_10m` with clock enables (pixel `ce_pix` 5 MHz). The
  MiSTer top adds CLK_40M for its video output (`arcade_video`, 2x pixel). Meets the
  Basys 3 one-clock rule.
- ROM loading: at run time through `ioctl` (MRA indices 0 main 24 KB, 1 sound 4 KB, 2
  blitter 16 KB, 6 MCU 2 KB + protection PROM 2 KB, 3 hiscore, 5 mod byte) into
  writable `dpram_dc` / `eprom_4k` RAMs. The blitter ROMs are held twice: `blit0-3`
  (CPU reads) and `blitrom_mem` (blitter).
- RAM: VRAM 8 x 16 KB (`pr_1`-`pr_8`), work RAM 1 KB, sound RAM 1 KB.
- `dpram_dc.sv`: `altsyncram` for Quartus, an inferable model under `ifdef VERILATOR`
  with `init_file` (`$readmemh`). `spram.vhd` inferable. `hiscore.v` uses `altsyncram`
  (MiSTer top only, not used here).
- DIP switches: one bank from the OSD (`ioctl` index 254): bit 0 lives, 1 difficulty,
  3:2 bonus life, 7:4 coinage (MRA, default 00).
- Video: native 15 kHz timing, 3/3/2 colour expanded to 8 bits, picture sideways
  (vertical game). The MiSTer top rotates and scales.
- Block RAM estimate (RAMB36, 4 KB data each): VRAM 32, ROMs 11 (6 main, 4 blitter
  copy, 1 sound) + blitter 4 + MCU 1, small RAMs 1, scan doubler 1: about 50 of 50.
  Tight; sharing the blitter ROM copy would save 4.

## 3. Plan (user, 2026-11-07: go ahead)

1. Tooling: `BOARD_TOP` empty, the wrapper is a new file (`basys3/<TOP>_new.patch`
   against `/dev/null`), separate "forks:" commit. `SRC_DIR=rtl`, project in
   `rtl/basys3/`.
2. Wrapper `kangaroo_basys3.vhd` around `kangaroo_dispatcher`: MMCM 10 MHz and 40 MHz
   (MiST scan doubler at 4x the 10 MHz output pixel rate, section 3d), keyboard,
   buttons, JA joystick, PmodAMP2 (16-bit sound to a 1-bit DAC), DIPs on switches,
   constants for `pause`, `crt_flip`, `mcu_present` (Kangaroo with MCU), hiscore and
   centring inputs.
3. ROMs at build time: core patch so the ROM RAMs load their contents from files
   (`init_file`, `$readmemh`), behind a dispatcher parameter that keeps the MiSTer
   build unchanged. `make roms` writes the `.mem` files from `kangaroo.zip` in the MRA
   layout.
4. Vivado `dpram_dc`: derived copy (`DERIVED`) with an inferable dual-port RAM and
   `init_file`, the Quartus file unchanged.
5. First build: block RAM use. If over budget, share the blitter ROM (core patch).
6. Later: 640x480 (`scandoubler_vga.v`), README, GitHub fork.

## 3a. Base port (2026-11-07)

- Clone `MiSTer-devel/Arcade-Kangaroo_MiSTer` at `MiSTer-devel/` beside this repository
  (agent, user "go for it"), branch `Port-to-Basys-3`. Project in `rtl/basys3/`.
- Tooling: `BOARD_TOP` empty, wrapper patch `basys3/kangaroo_basys3_new.patch` against
  `/dev/null` (`paths.sh` `board_top_base`, `diffs.sh`, `project.sh`). Regression `make
  check` Pac-Man and Mappy passed.
- Third-party imports (shared `forks/third_party/` since 2026-11-19, before per fork,
  copied unmodified from the Mappy fork):
  `syntiac/io_ps2_keyboard.vhd`, `pinballwizz/kbd_joystick.vhd`, `mist/scandoubler_new.v`
  (GPL-3.0 or later), `arnim/dac.vhd`.
- Derived `dpram_dc_vivado.sv` (`DERIVED`): inferable dual-port RAM with `init_file`.
- Core patch `kangaroo_rom_init`: `kangaroo_dispatcher` parameter `ROM_INIT` (default 0),
  `eprom_4k` parameter `init_file`. `make roms` (`rtl/tools/make_kangaroo_roms.sh`)
  writes 14 `.mem` files into `rtl/roms/` (MRA indices 0, 1, 2, 6), listed in the `.xpr`.
- Wrapper `kangaroo_basys3.vhd`: MMCM 10 MHz (core) and 20 MHz (scan doubler), reset
  btnC or MMCM not locked. Inputs active high (`in0` service on sw12, coin, starts;
  `in1` = `in2`: punch = fire, jump = up). DIPs sw0-sw7 = `dsw0` (MRA layout, default
  00). Syncs inverted to active low for the scan doubler, RGB blanked. sw13 15 kHz,
  sw14 scanlines, sw15 audio off. `sound_l` (signed 16 bit) to offset binary, 1-bit DAC
  on 10 MHz. `mcu_present` 1 (Kangaroo with MB8841), `pause`, `crt_flip`, hiscore and
  `ioctl` inputs tied off.
- Upstream `.gitignore` extended (`fork_gitignore`), `LICENSE`, `Makefile`, `build.tcl`
  creation patches.
- Build (agent): block RAM 41 of 50 tiles (39 RAMB36, 4 RAMB18), LUTs 1520. Timing met,
  WNS +44.872 ns, WHS +0.012 ns, `no_clock` 0. All 14 `.mem` files read
  (Synth 8-3876). Blitter ROM sharing not needed.
- Checks: `make elab`, `make diffs`, `make check` passed.

## 3b. No picture, no sound (2026-11-09)

- Hardware test (user): no picture, no sound. First build only 1520 LUTs.
- Cause (synthesis log Synth 8-7071): `kangaroo_dispatcher.sv` leaves `WAIT_n` of both
  `T80s` unconnected and relies on the VHDL default '1'. Vivado ties an unconnected
  port of a VHDL entity instantiated from SystemVerilog to 0: both Z80s wait forever,
  the logic behind them is optimised away. Other unconnected ports: `dpram_dc`
  `byteena`, `data_a`, `wren_a` (unused or 0 is right), T80 outputs.
- Core patch `kangaroo_t80_wait`: `.WAIT_n(1'b1)` on both Z80s.
- Build (agent): LUTs 4753, block RAM 42.5 of 50, timing met (WNS +44.863 ns, WHS
  +0.023 ns), `no_clock` 0. `make check` passed.

## 3c. Still no picture, no sound (2026-11-09)

- Hardware test (user) of the 3b build: no picture, no sound.
- Cause: the `kangaroo_dispatcher` `reset` input is active low (the MiSTer top passes
  `~reset`). The wrapper drove it active high, so the core stayed in reset unless btnC
  was pressed.
- Wrapper: `reset_n <= not btnC and pll_lock`. No core change.
- `make diffs`, `make check` passed. Build (user): sound, display, movement and controls
  work. Colours wrong: tiles randomly not in their colour.

## 3d. Wrong colours (2026-11-09)

- Cause: the core outputs RGB at 10 MHz, two display pixels per source pixel (`h_cnt`
  640 per line). The odd pixel takes the KOS1 colour mask (`Kangaroo_CPU.sv`,
  `is_odd_pixel`). The MiST scan doubler samples its input at `clk_sys` / 4. At 20 MHz
  that is 5 MHz, one pixel of each pair, with a fixed parity (its divider restarts at
  hsync): every pixel is either unmasked or masked.
- Fix: scan doubler at 40 MHz (input sampled at 10 MHz, 640 of its 1024 line buffer
  entries). `machine.conf` `CLK2_MHZ=40`, `MMCM_O1=15` (VCO 600 MHz). Wrapper
  `clock_20` renamed `clock_40`. Output 20 MHz pixel rate, 31.25 kHz horizontal, as
  before. No core change.
- `make diffs`, `make project`, `make check` passed.
- Build (agent): LUTs 4772, block RAM 42.5 of 50, timing met (WNS +19.483 ns, WHS
  +0.051 ns), `no_clock` 0.
- Hardware test (user): colours right.

## 3e. Open: MiSTer build check

- The shared core changes (`ROM_INIT`, `WAIT_n`) are not yet built with Quartus. Open
  risk: `ROM_INIT ? "<file>.mem" : " "` pads `" "` with zero bytes before it reaches
  `altsyncram` `init_file`.
- Check: `make quartus` (forks/SPEC.md) on upstream `7745ee3` and on `Port-to-Basys-3`.
  The RAM summary MIF column must be `None` for every ROM in both builds, with matching
  resource counts. Otherwise `ROM_INIT` = 0 passes the literal `" "`.
- Waiting on the user: Quartus Prime Lite 17.0.2 install in `/tools/intelFPGA_lite/17.0`
  (disk space, installers, directory).

## 3f. Deferred: other sets (user, 2026-11-09: circle back later)

- The core also runs Funky Fish (`releases/Funky Fish.mra`, `fnkyfish.zip` local, mod
  byte 01: no MCU, main ROM 16 KB + 8 KB FF, DIP bits 0 lives, 1 cabinet, 2 flip) and
  the alternative Kangaroo sets `kangarooa`, `kangarool` (MCU) and `kangaroob` (no
  MCU), romsets not local.
- Approach as Zaxxon: `make roms SET=...` (ROM files, `mcu_present` and DIP default
  from the set's MRA). No core change.

## 3g. Funky Fish (user, 2026-11-10: go for it)

- `make roms SET=kangaroo|fnkyfish` (`rtl/tools/make_kangaroo_roms.sh`, Makefile
  `SET ?= kangaroo`). Funky Fish per `releases/Funky Fish.mra`: main0-3
  `tvg_64-67`, main4-5 FF (MRA fill), sound `tvg_68.8`, blitter v0, v2, v1, v3
  (`tvg_69/71/70/72`), MCU files 0 (no index 6).
- The script also writes `rtl/roms/kangaroo_set_pkg.vhd` (generated, no ROM data):
  `KANGAROO_MCU_PRESENT`, bit 1 of the MRA mod byte (Kangaroo 02, Funky Fish 01). Added
  to the `.xpr`. The wrapper drives `mcu_present` from it (was '1').
- The MiSTer top's `is_funkyfish` only drops the jump-assist button from up. The
  Basys 3 wrapper has no jump-assist, so the inputs are unchanged.
- DIPs: default 00 as the MRA (sw0 lives, sw1 cabinet, sw2 flip). The MRA names bit 1
  value 0 "Cocktail": to be confirmed on hardware (user).
- Hardware (user, 2026-11-10): Funky Fish runs, switches as the MRA (sw1 down =
  cocktail). Then (user): upright with sw1 down. `kangaroo_set_pkg` gets
  `KANGAROO_DSW_DEFAULT` (Kangaroo 00, Funky Fish 02), the wrapper drives `dsw0` with
  the default xor the switches (as Zaxxon). Kangaroo unchanged (default 00).
- No core change. Kangaroo build unchanged apart from the package constant.
- Build (agent): timing met (WNS +19.516 ns, WHS +0.030 ns). `make elab`, `make diffs`,
  `make check` passed.

## 3h. Backlog: scanline levels (user, 2026-11-10)

- The MiST `scandoubler_new.v` import selects the scanline levels one bit too low
  (bits 4..1 of each 6-bit colour for 1/2), so the top colour bit is lost on scanlines.
  Fixed in the Congo Bongo port (its section 3b). Applied here since 2026-11-19
  (`forks/third_party/mist/scandoubler_new.patch`, shell step 4).
- Hardware (user, 2026-11-10): no visible scanline artefacts in this port (sw14 up).
  To look at the next time this port is changed: apply the same patch.

## 3i. Basys 3 files at the repository root (user, 2026-11-13)

As Zaxxon (its `PORTING_SPEC.md` sections 3i, 3j): `rtl/basys3/` moved to `basys3/`,
`rtl/tools/` and `rtl/roms/` below it, so `rtl/` holds only upstream files and core
patches.

- `machine.conf`: `B3_DIR=basys3`, `UNZIP_DIR=basys3/tools/unzip`.
- `.xpr`: core sources `$PPRDIR/../rtl/...`, ROM files `$PPRDIR/roms/...`. Stale Vivado
  outputs (`.cache`, `.gen`, `.hw`, `.ip_user_files`, `.sim`) removed, `.runs` kept.
- Makefile, `.gitignore`, READMEs, ROM scripts (make_kangaroo_roms.sh): new paths.
- Comments: wrapper header `Source:` line dropped (no source top). Port comments
  start with a capital letter and end with a period. `ROM_INIT` and `init_file`
  comments of the core patches reworded.
- Patches: creation patches with the new paths, core patches with changed files
  rewritten, `make diffs`.
- Checks: `make check`, `make elab`, `make roms`. Build by the user.

## 3j. Pmod swap: joystick on JXADC, PmodAMP2 on JA (user, 2026-11-15)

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

## 3k. Alternative Kangaroo sets (user, 2026-11-16: fire away)

User: the three clone romsets are now in `~/roms`. Sets per
`releases/_alternatives/_Kangaroo/`:

| SET         | MRA                        | Zips (clone first)              |
|-------------|----------------------------|---------------------------------|
| `kangarooa` | Kangaroo (Atari)           | `kangarooa.zip`, `kangaroo.zip` |
| `kangarool` | Kangaroo (Löwen-Automaten) | `kangarool.zip`, `kangaroo.zip` |
| `kangaroob` | Kangaroo (Bootleg)         | `kangaroob.zip`, `kangaroo.zip` |

| SET         | MCU | Differs from kangaroo |
|-------------|-----|-----------------------|
| `kangarooa` | yes | main4, main5          |
| `kangarool` | yes | main5                 |
| `kangaroob` | no  | main5, mod byte 00    |

- The clone MRAs name the ROMs by board position (e.g. `136008-101.ic7`), the parent
  zip by MAME name (`tvg_75.0`). As the MiSTer MRA loader, parts are found by CRC in
  the MRA's zip list, clone zip first.
- Refactoring (favoured over a third hard-coded file list): new
  `basys3/tools/make_kangaroo_roms.py` reads the set's MRA (indices 0, 1, 2, 5, 6,
  `repeat` fill parts), finds each part by CRC, checks size and CRC, and writes the
  `.mem` files as before. `make_kangaroo_roms.sh` keeps the SET table (MRA path, DIP
  default) and the package. `kangaroo` and `fnkyfish` keep their output, compared
  byte for byte before and after.
- `KANGAROO_MCU_PRESENT` from bit 1 of the MRA mod byte (index 5), as before.
  Kangaroo DIP default 00 for the clones (MRA default).
- `ROMZIP` (comma-separated) still overrides the zip list. The `unzip/` directory is
  no longer used.
- Makefile `help`, `basys3/README.md` (sets, requirements), creation patches.
- Checks: `make roms` for all five sets (CRC checks), `make check`. Build and
  hardware test by the user, one set at a time.

## 3l. Bitstream per set (user, 2026-11-16)

User: name the bitstream after the set, as Zaxxon names it after `SAMPLES`.

- `make bitstream` copies the run output to `basys3/kangaroo_basys3_<SET>.bit`, so the
  bitstreams of several sets can exist side by side.
- `make_kangaroo_roms.sh` writes the set name into `basys3/roms/.done` (was empty).
  When `SET` differs from it, the Makefile regenerates the ROM files first
  (`make bitstream SET=...` needs no separate `make roms`).
- `make load SET=...` loads that set's bitstream. It builds it when missing, and
  rebuilds it when older than its inputs only while the ROM files are of that set.
- `make clean` removes the per-set bitstreams. `.gitignore`: `/basys3/*.bit`.
- Makefile `help` rewritten in the Zaxxon layout. README build section.

## 3m. Shared Basys 3 shell (2026-11-19, forks/shell/SPEC.md step 3)

- First attempt stopped: the wrapper uses two clocks. The core, the scan doubler input
  registers, the keyboard, the synchronizers and the DAC run at 10 MHz (`clock_10`),
  the scan doubler and the VGA output registers at 40 MHz (`clock_40`, 4 x the 10 MHz
  pixel rate). The shell then ran everything on one `clk_sys`.
- Decision (user, 2026-11-19, option A): the shell got a second clock input `clk_vid`
  for the scan doubler and the VGA output registers. Kangaroo maps `clk_sys =>
  clock_10`, `clk_vid => clock_40`: the same clock domains as before.
- `kangaroo_basys3.vhd` (372 to 256 lines): clock, reset (`reset_n <= not reset`, the
  shell's reset), inputs (sw12 service), DIP switches, `kangaroo_dispatcher`, shell
  instance (`AUDIO_BITS => 16`, `AUDIO_SIGNED => true`, `SYNC_HIGH => true`, LEDs off).
  Colours: the top 6 bits of the core's 8 (`video_x(7 downto 2)`, as before, no
  `expand6`). Removed: video path, keyboard, synchronizers, button and stick mapping,
  signed to offset binary conversion (the shell's `AUDIO_SIGNED` is the same MSB
  inversion), DAC, JA, LEDs.
- `machine.conf` `B3_SHELL=1`, `.xpr` entries `imports/basys3_shell/`,
  `basys3/README.md` section "Board side" (creation patch regenerated, header names
  it). The XDC refers to no wrapper cell.
- Checks: `make elab`, `make check` passed. Build and hardware test (shell spec
  section 7) by the user.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-07 | survey, spec, machine.conf   | archive cached, SHA-256      |
| 2026-11-07 | base port (3a), build        | bitstream, timing met        |
| 2026-11-09 | hardware test                | no picture, no sound (user)  |
| 2026-11-09 | T80 WAIT_n (3b), build       | bitstream, timing met        |
| 2026-11-09 | hardware test                | no picture, no sound (user)  |
| 2026-11-09 | reset polarity (3c), build   | picture, sound, wrong colours|
| 2026-11-09 | scan doubler 40 MHz (3d)     | bitstream, timing met        |
| 2026-11-09 | hardware test                | colours right (user)         |
| 2026-11-09 | READMEs                      | basys3 README, root section  |
| 2026-11-10 | Funky Fish (3g), build       | bitstream, timing met        |
| 2026-11-10 | hardware test (fnkyfish)     | runs, switches as MRA (user) |
| 2026-11-10 | sw1 down = upright           | good (user)                  |
| 2026-11-13 | basys3/ at repo root (3i)    | check, elab, build by user   |
| 2026-11-15 | Pmod swap (3j)               | check, elab, build by user   |
| 2026-11-16 | alternative sets (3k)        | roms (5 sets), check         |
| 2026-11-16 | bitstream per set (3l)       | make -n, check               |
| 2026-11-18 | kangarooa/l/b hardware       | all pass (user)              |
| 2026-11-19 | shared shell (3m)            | stopped: two clocks          |
| 2026-11-19 | shared shell, clk_vid (3m)   | elab, check, build by user   |
| 2026-11-19 | shell build, hardware        | pass (user), setup/hold met  |
| 2026-11-19 | shared third-party (step 4)  | scanline fix, check passed   |
| 2026-11-19 | step 4 build, hardware       | pass (user), WNS 19.755, WHS |
|            | scanlines sw14               | 0.051                        |
