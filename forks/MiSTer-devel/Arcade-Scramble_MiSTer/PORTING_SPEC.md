# Scramble Basys 3 port: porting specification

Status: base port (3a, 3b) built and tested by the user (CX78+), sw12 joystick mode. Fork
on branch `master` (user: create `Port-to-Basys-3`). First two-button port for the
CX78+ (`retro_comp_basys3/docs/cx78-two-button.md`).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Scramble_MiSTer>                 |
| Commit     | `52b7b50711cbdef12cbbd7b37326bb61dff1928e` (2026-10-25)                  |
| ZIP_SHA256 | `d2d29f145857d573657f417cb2ffd3ee5caf255ccc55ec1ae213e56d128840c7`       |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-Scramble.sv` is the MiSTer `emu` top       |
| Romsets    | `scramble.zip`, `scobra.zip` (MAME, MRA parts by CRC), local in `~/roms` |

## 2. Survey (2026-11-16, clone in `MiSTer-devel/`)

- Core by MikeJ (fpgaarcade, 2007), VHDL, BSD-style licence (`rtl/scramble_top.vhd`
  header). One core for 21 sets (`mod` byte, MRA `rom index="1"`), mapped in the
  MiSTer top to a hardware select `I_HWSEL` (`rtl/scramble_pack.vhd`): Scramble 0,
  Super Cobra 2.
- Hardware: main Z80 and sound Z80 (T80s), two AY-3-8910 (`YM2149_linmix_sep.vhd`),
  i8255 PPIs (`i82c55.vhd`), sound filters with `MULT18X18.vhd` (inferable multiply).
- Clocking: one clock `clk_sys` 24.576 MHz (PLL from 50 MHz) with enables: `ena_12`
  (/2), `ena_6` and `ena_6b` (/4, pixel 6.144 MHz), `ena_1_79` (/14, 1.755 MHz sound
  CPU). Meets the Basys 3 one-clock rule.
- ROM loading: at run time through `ioctl` index 0 (`dl_addr`, `dl_wr`, `dl_data`)
  into writable `dpram` instances:

  | Range     | ROM                    | Size  | Instance                       |
  |-----------|------------------------|-------|--------------------------------|
  | 0000-7FFF | main CPU program       | 32 KB | `pgm_rom` (`scramble.vhd`)     |
  | 8000-9FFF | sound CPU program      | 8 KB  | `snd_rom` (`scramble_audio`)   |
  | A000-BFFF | object ROM 0           | 8 KB  | `scramble_video.vhd`           |
  | C000-DFFF | object ROM 1           | 8 KB  | `scramble_video.vhd`           |
  | E000-E01F | colour PROM            | 32 B  | `col_rom`                      |
  | E020-E03F | colour PROM 2          | 32 B  | `col_rom2` (other sets)        |

  The MRA concatenates the parts in this layout (repeats fill unused space).
- `dpram.vhd`, `dpram2.vhd`: inferable VHDL, no `altsyncram`. No initial contents.
- RAMs: main 2 KB (`dpram2`), video 1 KB, object 256 B, sprite 2 KB, sound 1 KB.
- Block RAM estimate (RAMB36): ROMs 14, RAMs about 3, scan doubler 1: about 18 of 50.
- Inputs: four 8-bit ports `I_PA` to `I_PD`, active low, each ANDed with a DIP byte
  (`sw[0..3]`, OSD index 254). Scramble and Super Cobra use the default mapping:

  | Port | Bits 7 to 0                                                     |
  |------|-----------------------------------------------------------------|
  | PA   | coin, 0, left, right, shoot, 0, bomb, up                        |
  | PB   | start 1, start 2, left, right, shoot, bomb, 0, 0                |
  | PC   | 0, down, 0, up, 0, 0, 0, down                                   |
  | PD   | 0xFF                                                            |

- DIP switches (MRA defaults): Scramble `FF,FC,F1`: lives (bits 8, 9), coinage
  (17, 18), cabinet (19). Super Cobra `FF,FD,F3`: continue (8), lives (9), coinage
  (17, 18), cabinet (19).
- Video: 3/3/2 colour expanded to 8 bits per channel, 15 kHz, vertical game (picture
  sideways on a monitor). The MiSTer top rotates (`screen_rotate`, frame buffer).
- Sound: 10-bit unsigned `O_AUDIO`.
- Not ported: `hiscore.v` (MRA `nvram` 33 bytes, see `docs/hiscore-flash.md`),
  `pause.v`, SDRAM background picture (`sdram.sv`, `ioctl` index 2), spinner sets.

## 3. Plan (user, 2026-11-16: go ahead)

### 3a. Base port

- Fork: branch `Port-to-Basys-3` (user). Metadata here, layout as the other
  MiSTer-devel ports: `B3_DIR=basys3`, project `basys3/scramble_basys3.xpr`,
  `basys3/tools/`, `basys3/roms/`, `machine.conf`, archive in `dloads/`.
- Clock: one MMCM output, 24.574 MHz (Clocking Wizard: D 5, M 34.25, O 27.875,
  -0.008 %) for the core. The scan doubler runs on the same clock: 24.576 MHz is
  4x the 6.144 MHz pixel rate, as Zaxxon (24 MHz, 6 MHz pixel). No second clock.
- ROMs at build time (`scramble_rom_init.patch`): `scramble_top` generic `ROM_INIT`,
  passed to `scramble`, `scramble_video`, `scramble_audio`. The ROM `dpram` instances
  get a third generic `init_file` from `scramble_pack.rom_file` (one function in the
  package instead of one per file). `dpram.vhd` declares `init_file` (unused). The
  derived Vivado copy `dpram_vivado.vhd` (`DERIVED`) loads `<init_file>.mem` through
  `rom_mem.v` (`NEW_SRCS`), as Zaxxon. Full-size ROMs, no length package.
- `basys3/tools/make_scramble_roms.sh`: parts by name in the MRA order with repeats,
  cut into the ROM ranges of section 2: `scramble_pgm`, `_snd`, `_obj0`, `_obj1`,
  `_col`, `_col2` (zeros, not used by these sets). Writes `scramble_roms_pkg.vhd`
  (`SCRAMBLE_MOD`) and `.done` with the set name.
- Scramble romsets: the MRA (`Scramble (Stern, Set 1).mra`) is for the Stern set
  `scrambles`, a MAME clone set: program and graphics ROMs in `scrambles.zip`, sound
  ROMs and colour PROM in the parent `scramble.zip` (all MRA CRCs match, user
  provided `scrambles.zip` 2026-11-16). `SET=scrambles` (default, user 2026-11-16)
  reads both zips. `SET=scramble` builds the MAME parent set (Konami): program ROMs
  `s1.2d` to `s8.2p`, graphics `c1.5h`, `c2.5f` in the same layout, hardware select
  0, to confirm on hardware. Super Cobra: all MRA CRCs match `scobra.zip`.
- Vivado errors (`scramble_entity_keyword.patch`, `t80_entity_keyword.patch` and
  `t80_vector_widths.patch` as Zaxxon). T80 `ioq` mask `x"7"` on a 9-bit vector
  (Synth 8-509, first build, user 2026-11-16): padded to 9 bits. `xelab` does not
  report it, only synthesis. Entity keyword: instances `<label> : work.<entity>`
  without `entity` (VRFC 10-2945). The ROM instance lines get the keyword in the
  ROM_INIT patch, so the two patches do not touch the same lines and each
  regenerates on top of the other. `MC_STARS` is defined after `SCRAMBLE_VIDEO` in
  the same file: component declaration instead of `entity work.` (not analysed yet
  at the instance).
- `MULT18X18.vhd` wraps the Altera `lpm_mult` (black box in Vivado): derived copy
  `mult18x18_vivado.vhd` with an inferred signed multiply (DSP48).
- Set selection per bitstream (`SET`, as Kangaroo section 3l): the wrapper derives
  `I_HWSEL` (0, 2) and the DIP defaults from `SCRAMBLE_MOD`. Both sets use the default
  input mapping. Bitstream `basys3/scramble_basys3_<SET>.bit`.
- Wrapper `scramble_basys3.vhd` (`sources_1/new/`): clock enables as the MiSTer top
  (`ce_12`, `ce_6p`, `ce_6n`, `ce_1p79` = clk / 14), PS/2 keyboard (Left Ctrl shoot,
  X bomb: `kbd_joystick` has no Alt), CX78+ two-button input (3b), buttons (btnU/btnD
  coin, btnL/btnR start), scan doubler (31 kHz VGA, sw13 15 kHz), scanlines (sw14),
  delta-sigma DAC (10-bit) to the PmodAMP2 on JA, sw15 audio off. `FlipVertical`,
  `pause`, the download and hiscore ports tied inactive.
- DIP switches (user, 2026-11-16: fine): switch up inverts the MRA default bit.
  sw0-sw7 DIP byte 1 (`I_PB` mask), sw8-sw11 DIP byte 2 bits 0-3 (`I_PC` mask).
  Used: sw0, sw1 (lives, Super Cobra continue), sw9, sw10 (coinage), sw11 (cabinet).
- Audio gain (user, 2026-11-16: volume low on hardware, digital gain chosen over the
  PmodAMP2 GAIN pin): wrapper generic `AUDIO_SHIFT` (default 1, x2), the core output
  shifted left before the DAC, saturated at full scale. Comparison builds (user,
  2026-11-17: x1, x2, x4): `make bitstream AUDIO_SHIFT=<n>` sets the generic through
  `build.tcl` (second argument, `<name>=<value>` list, fileset generic) and names the
  bitstream `<PRJ>_<SET>_a<n>.bit`. Refactoring: a build option instead of edited
  copies, reusable by the other ports. The core level is as on MiSTer
  (`{audio, 6'd0}`, MiSTer volume control), the sum of two AY chips with headroom.
- Superseded (user, 2026-12-07): `AUDIO_SHIFT` removed from the wrapper, Makefile
  and README, the shell `AUDIO_GAIN` +3 dB instead (`docs/audio-levels.md` section
  5.1). Bitstream `scramble_basys3_<SET>.bit`, no `_a<n>` variant.
- Gain x2 default (user, 2026-11-17, after the hardware comparison of x1, x2, x4: x4
  first, then x2).
- Video: upper 6 bits per channel into the scan doubler, upper 4 to the VGA. Core
  syncs active high, inverted for the scan doubler.

### 3b. CX78+ two buttons

- Joystick on JXADC (MiSTer-devel layout): directions on Pmod 1 to 4 as the other
  ports. Pmod 7 (K3) output high. Pmod 8 (M3, DB9 5, right button) and Pmod 9 (M1,
  DB9 9, left button) inputs with pull-down, active high.
- Button roles (user, 2026-11-16): left button (DB9 9, Pmod 9, JXADC(6)) shoot, right
  button (DB9 5, Pmod 8, JXADC(5)) bomb.
- `JXADC` is `inout (6 downto 0)`: 0-3 inputs with pull-ups, 5 and 6 inputs with
  `PULLDOWN true`.
- Controller mode on sw12 (user, 2026-11-16, the spare switch):

  | sw12           | Pmod 7 (DB9 6)            | Pmod 8, 9 (DB9 5, 9) | Fire        |
  |----------------|---------------------------|----------------------|-------------|
  | down (default) | input, `PULLUP true`, low | ignored              | CX40        |
  | up             | driven '1', CX78+ supply  | read                 | CX78+ L, R  |

  CX40 mode is the default: nothing on the connector is driven at power-up (unused
  connector pins as inputs with a defined pull). The CX40 fire button gives shoot and
  bomb together (user, option 2). A CX78+ in its 2600 mode works in CX40 mode (user,
  tested). JXADC(4) is read through the pad synchronizer. led1 / led0 show shoot / bomb
  from the pad in both modes.

### 3c. Shared Basys 3 shell (2026-11-19, `forks/shell/SPEC.md` step 3)

- `machine.conf` `B3_SHELL=1`, the `.xpr` lists `imports/basys3_shell/`
  `basys3_shell_pkg.vhd` and `basys3_shell.vhd`.
- Shell generics: `AUDIO_BITS => 10`, `SYNC_HIGH => true`, `LED_EXT => true`. Colours:
  `video_r(7 downto 2)` (and g, b) as before, not `expand6`.
- `scramble_basys3.vhd` 413 to 321 lines. Kept in the top: JXADC drive (pin 7 with
  sw12 up, others `Z`), pad synchronizer `JXADC(6 downto 4)`, `pad_shoot`/`pad_bomb`
  (sw12 mode), shoot = shell fire 1 or `pad_shoot`, bomb = shell fire 2 or
  `pad_bomb`, LEDs through `led_in`, `AUDIO_SHIFT` gain before the shell's DAC, DIP
  bytes on sw0-sw11.
- Same behaviour: the shell's fire 1 adds `not JXADC(4)` (synchronized), equal to the
  CX40 term of `pad_shoot` with sw12 down. With sw12 up, pin 7 is driven high and
  reads 1, no contribution.
- `basys3/README.md`: section "Board side".
- Checks: `make elab`, `make check` passed (baseline check passed before the edit).

### 3d. CX40 fire pin 7 IOBUF (user, 2026-12-02)

- Finding (Xevious `PORTING_SPEC.md` section 3c): JXADC 4 as an inferred tristate
  ('1' with sw12 up, else 'Z'), read by the wrapper (`pad_meta`) and by the shell,
  left the shell's `stick_meta_reg[4]` without a driver (critical warning Opt
  31-430). The wrapper reads pin 7 itself (`pad_s(0)`), so the fire worked. The
  shell's pin 7 input was undriven.
- Fix as Xevious: explicit IOBUF (`jxadc4_buf`, unisim), `jxadc4_in` feeds the shell
  (`stick_in`) and `pad_meta`.
- `make elab`, `make diffs`, `make check` passed. Build and hardware test by the user
  (CX40 fire with sw12 down, CX78+ buttons with sw12 up).

## 4. Open items

- User: branch `Port-to-Basys-3`, build and hardware test of both sets.
- Further sets (Frogger, Amidar, ...): later, per user.

## 5. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-16 | survey of the clone, plan    | spec written                 |
| 2026-11-16 | base port (3a, 3b)           | elab, check passed           |
| 2026-11-16 | build (user)                 | synthesis error, T80 ioq     |
| 2026-11-16 | T80 vector widths, scrambles | elab, check passed           |
| 2026-11-16 | build, hardware (user)       | CX78+ shoot and bomb work    |
| 2026-11-16 | sw12 CX40 / CX78+ mode       | elab, check passed           |
| 2026-11-16 | sw12 mode, hardware (user)   | CX40, CX78+ (both modes) work|
| 2026-11-16 | audio gain x2 (volume low)   | elab, check passed           |
| 2026-11-17 | AUDIO_SHIFT build option     | x1, x2, x4 built, timing met |
| 2026-11-17 | gain x2 default (user)       | elab, check passed           |
| 2026-11-19 | shared shell (3c)            | elab, check, build by user   |
| 2026-11-19 | shell build, hardware        | pass (user), setup/hold met  |
| 2026-11-19 | shared third-party (step 4)  | scanline fix, check passed   |
| 2026-11-19 | step 4 build, hardware       | pass (user), WNS 22.340, WHS |
|            | scanlines sw14               | 0.035                        |
| 2026-11-26 | FRAME option, sw14 inverted  | check, elab passed, build by |
|            | (shell SPEC 15, 16), generics| user                         |
|            | AUDIO_SHIFT and FRAME        |                              |
| 2026-12-02 | CX40 fire pin 7 IOBUF        | elab, check passed, build by |
|            |                              | user                         |
| 2026-12-02 | IOBUF build, hardware        | pass (user)                  |
| 2026-12-03 | shared rom_mem.v (forks     | pass (user)                  |
|            | SPEC.md), hardware           |                              |
| 2026-12-07 | AUDIO_SHIFT removed,         | diffs, check, elab,          |
|            | AUDIO_GAIN +3 (shell)        | build by user                |
