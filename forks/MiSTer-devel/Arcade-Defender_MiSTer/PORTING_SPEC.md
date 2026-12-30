# Defender Basys 3 port: porting specification

Status: base port (3a, 3b) built and tested by the user (CX78+, CX40, keyboard).
Colony 7 and Mayday (3d): built and tested by the user.
Fork on branch `Port-to-Basys-3`.
Second two-button port for the CX78+ (`retro_comp_basys3/docs/cx78-two-button.md`).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Defender_MiSTer>                 |
| Commit     | `42bfefc8ab777a3ab3de3d48f8688c4564095246` (2026-12-09)                  |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-Defender.sv` is the MiSTer `emu` top       |
| Romset     | `defender.zip` (MAME, all MRA CRCs match), local in `~/roms`             |

## 2. Survey (2026-11-16, clone in `MiSTer-devel/`)

- Core by Dar (darfpga, 2017), VHDL. Header: educational use, no redistribution of
  synthesized files with roms. CPUs by John Kent: `cpu09l_128a.vhd` (6809, main),
  `cpu68.vhd` (6800, sound, GPL). `pia6821.vhd`, `gen_ram.vhd`, `dpram.vhd` (syntiac,
  inferable, no initial contents), `CEGen.vhd`.
- Sets: one core, MRA `mod` byte (`rom index="1"`): Defender 0, Colony 7 1, Mayday 2,
  Jin 3. This port: Defender. Other sets later, per user.
- Clocking: the core runs on `clock_6` (6 MHz) on both edges: `rising_edge(clock_6)`,
  `rising_edge(clock_6n)` with `clock_6n <= not clock_6`, and falling-edge processes
  in `cpu09`, `cpu68` and `CEGen`. CPU and sound CPU rates are enables of `clock_6`:
  `cpu_ce` 2 per 6 pixels (6809), `ce_089` = 6 MHz x 89/600 (6808, 0.89 MHz). The ROM
  download port `dn_clk` is `clk_sys` 24 MHz. The MiSTer video output runs on 48 MHz.
- Video: 384 pixels x 260 lines at 6 MHz, 15.625 kHz, 60.1 Hz, horizontal game. 3/3/2
  colour from a 16-entry palette RAM. Syncs active low.
- Sound: 8-bit unsigned `audio_out` (Williams sound board, 6808 and PIA DAC).
- ROM loading: at run time through `ioctl` index 0 (`dn_addr`, `dn_wr`, `dn_data`)
  into writable `dpram` instances:

  | Range     | ROM                                  | Size   | Instance                 |
  |-----------|--------------------------------------|--------|--------------------------|
  | 0000-6FFF | main program, 7 pages of 4 KB        | 28 KB  | `cpu_prog_rom` (32 KB)   |
  | 7000-71FF | `decoder.2` (CPU to video address)   | 512 B  | `cpu_video_addr_decoder` |
  | 7200-73FF | `decoder.3` (video scan address)     | 512 B  | `video_scan_addr_decoder`|
  | 7400-74FF | CMOS RAM defaults (MRA hex part)     | 256 x 4| `cmos_ram`               |
  | 8000-8FFF | `defend.snd` (2 KB, twice)           | 4 KB   | `snd_rom`                |

  The MRA concatenates the parts in this layout. The CMOS defaults (bookkeeping, high
  scores, game adjustments) are literal hex in the MRA, not in the romset.
- RAMs: video/work RAM 3 x 16 KB (`gen_ram`), palette 16 B, CMOS 256 x 4, sound 128 B.
- Block RAM estimate (RAMB36): program ROM 8, video RAM 12, decoders, CMOS and sound
  ROM about 3, scan doubler 1: about 24 of 50.
- Inputs: `input0` (coin, high score reset, advance, auto up), `input1` and `input2`,
  active high, ORed with the DIP bytes `sw[0..2]` (Defender MRA: no DIPs). Defender
  `input1`, bits 7 to 0 (MAME `IN1`): down, reverse, start 1, start 2, hyperspace,
  smart bomb, thrust, fire. `input2` bit 0: up.
- Control modes of the MiSTer top (`status[7:6]`):
  - Mode 1: reverse = left or right, thrust = button B.
  - Mode 2: direction-relative. `defender_state` (core output, CPU write of FD to
    A0BB, the ship facing) selects: joystick toward the facing direction = thrust,
    away = reverse.
  - Cabinet: thrust and reverse on buttons.
- Not ported: `nvram.v` (hiscore, MRA `nvram` 256 B), `pause.v`, the other sets.

## 3. Plan (user, 2026-11-16)

### 3a. Base port

- Fork: branch `Port-to-Basys-3` (user). Metadata here, layout as the other
  MiSTer-devel ports: `B3_DIR=basys3`, project `basys3/defender_basys3.xpr`,
  `basys3/tools/`, `basys3/roms/`, `machine.conf`, archive in `dloads/`.
- Clock (user, 2026-11-16: two MMCM outputs): one MMCM, VCO 600 MHz (M 6, D 1),
  outputs 6.000 MHz (O 100) for the core and 24.000 MHz (O 25) for the scan doubler,
  exact 1:4, phase aligned. Exception to the one-clock rule: the core uses both edges
  of `clock_6` and stays unchanged (refactor to 24 MHz enables rejected: falling-edge
  logic in both CPUs, the PIAs and the video). The 24 MHz domain samples the core
  video with a 6 MHz enable. Related clocks, timed by Vivado, no `set_clock_groups`.
- ROMs at build time (`defender_rom_init.patch`): `defender` generic `ROM_INIT`,
  `init_file` on the ROM and CMOS `dpram` instances (`rom_file` function in the
  architecture, as Scramble's `scramble_pack.rom_file`). `dpram.vhd` declares
  `init_file` (unused). The derived Vivado copy `dpram_vivado.vhd` (`DERIVED`) maps an
  instance with `init_file` to `ram_mem.v` (`NEW_SRCS`): true dual-port RAM with write
  ports and `$readmemh` contents. The CMOS RAM needs both (defaults and CPU writes), so
  one module serves ROMs (writes tied low) and the CMOS RAM. Scramble's `rom_mem.v`
  (read only) does not fit. CMOS changes are lost at power-off
  (`docs/hiscore-flash.md`).
- `basys3/tools/make_defender_roms.sh`: parts by name in the MRA order with repeats,
  the CMOS hex part read from the MRA file (`xxd -r -p`), cut into the ranges of
  section 2: `defender_prog` (32 KB as the download), `_dec2`, `_dec3`, `_cmos` (low
  nibble), `_snd`. `.done` with the set name. Makefile `SET` kept for later sets.
- Wrapper `defender_basys3.vhd`: PS/2 keyboard, buttons (coin, start), scan doubler
  (31.25 kHz VGA, sw13 15 kHz), scanlines (sw14), delta-sigma DAC (8-bit) to the
  PmodAMP2 on JA, sw15 audio off. Pmod layout as the MiSTer-devel ports: joystick on
  JXADC, amp on JA.
- Vivado errors: instances by entity name without `entity` (VRFC 10-2945). The three
  `work.dpram` lines get the keyword in `defender_rom_init.patch` (same lines),
  `work.CEGen` in `williams_entity_keyword.patch`. Synthesis-only errors (as the
  Scramble T80) show at the first build.
- Audio (user, 2026-11-17): level as the core gives it, a bit loud, left as is. No
  `AUDIO_SHIFT` gain option as Scramble (user).
- Wrapper inputs: registered on `clock_6` as the MiSTer top (`in0` to `in2`), from the
  24 MHz synchronizers and keyboard (related clocks). `input0`: coin only (high score
  reset, advance, auto up not mapped). Core syncs active low, to the scan doubler as
  they are. 3/3/2 colour repeated to 6 bits.

### 3b. CX78+ controls (user, 2026-11-16)

| Joystick / button   | Function                                                |
|---------------------|---------------------------------------------------------|
| right, left         | toward the ship facing: thrust, away from it: reverse   |
| up, down            | up, down (not while button B is held)                   |
| up + button B       | hyperspace                                              |
| down + button B     | smart bomb                                              |
| button A            | fire                                                    |

- Thrust and reverse direction-relative (user, 2026-11-16), as MiSTer Mode 2, from
  the core output `defender_state` (ship facing). Requested as right = thrust, left =
  reverse, changed by the user to the relative mapping.
- Button B with up or down: hyperspace or smart bomb, vertical movement suppressed
  while B is held (user). Button B alone: no function.
- Joystick direction and button combinations: approved by the user for this machine
  (`.agent/rules/30-hdl-conventions.md`).
- Button A: left button (DB9 9), button B: right button (DB9 5), as Scramble.
- sw12 joystick mode as Scramble (user): down (default) CX40, fire = fire. Up CX78+,
  pin 7 driven high, two buttons.
- Keyboard: arrows, Left Ctrl fire, X as button B (hyperspace / smart bomb with up /
  down), keys as the joystick.

### 3c. Shared Basys 3 shell (2026-11-19, `forks/shell/SPEC.md` step 3)

- `machine.conf` `B3_SHELL=1`, the `.xpr` lists `imports/basys3_shell/`
  `basys3_shell_pkg.vhd` and `basys3_shell.vhd`.
- Shell generics: `AUDIO_BITS => 8`, `SYNC_HIGH => false` (default, core syncs active
  low), `LED_EXT => true`. Shell `clk_sys` = `clock_24` (core on `clock_6`, as
  before). Colours by `expand6` (3/3/2, same bit replication as before).
- `defender_basys3.vhd` 372 to 278 lines. Kept in the top: JXADC drive (pin 7 with
  sw12 up, others `Z`), pad synchronizer `JXADC(6 downto 4)`, `pad_a`/`pad_b` (sw12
  mode), fire A = shell fire 1 or `pad_a`, fire B = shell fire 2 or `pad_b`, control
  Mode 2 mapping, input registers on `clock_6`, LEDs through `led_in`.
- Same behaviour: the shell's fire 1 adds `not JXADC(4)` (synchronized), equal to the
  CX40 term of `pad_a` with sw12 down. With sw12 up, pin 7 is driven high and reads 1,
  no contribution.
- `basys3/README.md`: section "Board side".
- Checks: `make elab`, `make check` passed (baseline check passed before the edit).

### 3d. Colony 7 and Mayday (user, 2026-11-20)

- One game per bitstream, `make roms SET=<set>`, as the Robotron port: `defender`
  (default), `colony7` (`Colony 7 (Set 1).mra`), `mayday` (`Mayday (Set 1).mra`).
  Jin: not in scope. Romsets `colony7.zip`, `mayday.zip` (MRA CRCs). The variants
  `colony7a`, `maydaya`, `maydayb` have no MRA: not supported.
- Refactor (favored over a per-set part list in the shell script):
  `basys3/tools/make_defender_roms.py` reads the MRA index 0 (parts by CRC from the
  zips the MRA names, inline hex, repeats) and index 1 (game number, the `mod` byte)
  as `make_robotron_roms.py`. It cuts the image at the ranges of section 2 into the
  same five `.mem` files and writes the package `defender_roms_pkg.vhd`
  (`DEFENDER_GAME`, no rom data) into `basys3/roms/`. `make_defender_roms.sh` selects
  the MRA by `SET` and calls it. The old CMOS `awk` and the fixed Defender part list
  go away.
- Image layouts (MRA): Colony 7 program 28 KB, `cs10.bin` decoder 2, `decoder.3`,
  CMOS zero, `cs11.bin` twice. Mayday program 28 KB, decoders as MRA inline hex, CMOS
  zero, `ic28-8.bin` twice.
- `.xpr`: `roms/defender_roms_pkg.vhd` added (generated by `make roms`, as Robotron).
- Wrapper: inputs and the core `mayday` input by `DEFENDER_GAME`, as the MiSTer top
  (`Arcade-Defender.sv`). Defender (0) unchanged.

  | Set      | Controls                                                         |
  |----------|------------------------------------------------------------------|
  | Colony 7 | 8-way stick. A fire, B bomb. sw0 lives, sw1 bonus (DIP byte 0)   |
  | Mayday   | right, up, down. A fire, B alone back fire, B with up or down    |
  |          | Mayday (no vertical movement while B is held). Core `mayday` = 1 |

  Colony 7: `input1` = B, A, start 1, start 2, up, left, right, down. `input2` bit 0
  (third button, unnamed in the MRA) 0. `input0` bits 1-0 = sw1-sw0 (MRA DIPs, both
  down = MRA default). Mayday: `input1` = down, 0, start 1, start 2, back fire,
  Mayday, right, fire. `input2` bit 0 = up. Left not used (as the MiSTer top).
- Colony 7 is vertical (ccw): shown sideways, no rotation (user, as Robotron's
  Sinistar and Playball). Core input `flip` = 1 for Colony 7 (`DEFENDER_GAME` x"01"),
  the cocktail mirror on both axes: top on the left, as the cw ports (user,
  2026-11-26, shell SPEC section 17). Upstream equivalent: OSD Flip Screen
  (`core_flip`). Hardware: top on the left (user, 2026-11-26).
- `basys3/README.md`: sets, controls per set, `make roms SET=`.

### 3e. Jin (user, 2026-11-30)

- `make roms SET=jin`: `releases/Jin.mra` (Falcon 1982), romset `jin.zip`, index 1
  game 3 (MiSTer `mod_jin`). `make_defender_roms.py` accepts game 3, the shell script
  and the Makefile help take `jin`.
- Wrapper, as the MiSTer top (`mod_jin`):
  - `input1` = B, A, start 1, start 2, right, left, down, up. 8-way stick, two
    buttons (MRA `Button 1`, `Button 2`, no function names).
  - `input0`: coin, advance, auto up (as Defender).
  - Core `extvbl` = 1: vblank from line 495 instead of 502 (`rtl/defender.vhd`, the
    only use). The wrapper drove `extvbl` '0' before, now per game.
  - DIP switches (MRA `<switches>`, DIP byte 2, MiSTer `sw[2] | input2`): bit 3 lives
    (3, 4), bits 6-5 level complete (55 %, 65 %, 75 %, 85 %). sw0 lives, sw2-sw1
    level complete, OR'd onto `input2` bits 3 and 6-5. All down = MRA default (3
    lives, 55 %).
- Jin is vertical (cw): shown sideways, no rotation, core `flip` 0: top on the left,
  as the cw ports (section 3d, shell SPEC section 17).
- `basys3/README.md`: set table, controls, sw0-sw2 for Jin.

### 3f. CX40 fire pin 7 IOBUF (user, 2026-12-02)

- Finding (Xevious `PORTING_SPEC.md` section 3c): JXADC 4 as an inferred tristate
  ('1' with sw12 up, else 'Z'), read by the wrapper (`pad_meta`) and by the shell,
  left the shell's `stick_meta_reg[4]` without a driver (critical warning Opt
  31-430). The wrapper reads pin 7 itself (`pad_s(0)`), so the fire worked. The
  shell's pin 7 input was undriven.
- Fix as Xevious: explicit IOBUF (`jxadc4_buf`, unisim), `jxadc4_in` feeds the shell
  (`stick_in`) and `pad_meta`.
- `make elab`, `make diffs`, `make check` passed. Build and hardware test by the user
  (CX40 fire with sw12 down, CX78+ buttons with sw12 up).

### 3g. Colony 7 display flip removed (user, 2026-12-07)

- Finding: the core input `flip` mirrors the scan only (`vid_flip <= screen_ctrl xor
  flip`). The game still sees `screen_ctrl` = 0 and draws for the upright scan. The
  board's own cocktail flip (`screen_ctrl`) also switches the CPU address decoder
  PROM, the game takes it into account. Same scan mismatch as the Robotron fork
  flip, which caused object dropout in Playball and artifacts in Sinistar (Robotron
  `PORTING_SPEC.md` sections 3f, 3g).
- Colony 7: no artifacts reported, no test without flip.
- Decision (user, 2026-12-07): no flip for Colony 7, top on the right, as MiSTer with
  rotation off and OSD Flip Screen off.
- Change: top `flip` signal removed, core input `flip` mapped to '0' (upstream
  input, not a fork patch). Header, comment, README updated.

### 3h. Upstream re-pin and tree regeneration (user, 2026-12-29)

- Pinned commit `041e62c` (2026-07-15) replaced by `42bfefc` (2026-12-09), the HEAD of
  the local clone. `ZIP_URL`, `ZIP_SHA256`, `ZIP_ROOT` updated, archive contents equal to
  the commit.
- Upstream change: `Arcade-Defender.sv` only (MiSTer top, OSD Flip Screen for Colony 7).
  Not in the Basys 3 project. No patch regenerated.
- Fork tree regenerated with `make port`, set `defender` built by the agent (user
  request). Results: section 5.

## 4. Open items

- Jin (3e): hardware pass (user, 2026-11-30). Closed.
- Closed (user, 2026-11-24): Colony 7 trackball or USB mouse todo (2026-11-20) dropped.
  MAME `colony7` (`williams/williams.cpp`) reads a digital joystick (IN0 bits 0-3) and
  two buttons, no trackball or dial. The MiSTer top and the MRA (8-way) do the same.
  MAME Button 3 (IN1 bit 0, MiSTer `m_fire_c` on `input2` bit 0) stays unmapped on the
  Basys 3. Its function is not documented in MAME or the MRA.
- Not pursued (user, 2026-11-26): USB mouse buttons for Colony 7 (shell `PS2_MOUSE`,
  as Missile Command). It would remove the keyboard (one USB-HID device) and needs mouse
  movement converted to joystick directions.

## 5. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-16 | survey of the clone, plan    | spec draft                   |
| 2026-11-16 | plan (user)                  | clock, controls, sw12 chosen |
| 2026-11-16 | base port (3a, 3b)           | elab, check passed           |
| 2026-11-17 | build, hardware (user)       | controls, sw12, sound work   |
| 2026-11-19 | shared shell (3c)            | elab, check, build by user   |
| 2026-11-19 | shell build, hardware        | pass (user), setup/hold met  |
| 2026-11-19 | shared third-party (step 4)  | scanline fix, check passed   |
| 2026-11-19 | step 4 build, hardware       | pass (user), WNS 36.497, WHS |
|            | scanlines sw14               | 0.105                        |
| 2026-11-20 | Colony 7, Mayday (3d)        | Defender ROM files equal to  |
|            |                              | old script, elab (3 sets),   |
|            |                              | check passed                 |
| 2026-11-23 | Colony 7, Mayday build,      | pass (user)                  |
|            | hardware                     |                              |
| 2026-11-24 | Colony 7 controls (MAME)     | joystick, no trackball, todo |
|            |                              | dropped (user)               |
| 2026-11-24 | advance on btnD (shell SPEC  | elab, check passed, build by |
|            | 13), shell import updated    | user                         |
| 2026-11-24 | Williams coin door as        | elab, check passed, build by |
|            | Robotron: advance btnD/F2,   | user                         |
|            | auto up sw11/F1 toggle       |                              |
| 2026-11-26 | FRAME option, sw14 inverted  | elab, check passed           |
|            | (shell SPEC 15, 16)          |                              |
| 2026-11-26 | Colony 7 core flip = 1 (top  | check, elab passed, hardware |
|            | on the left)                 | pass (user)                  |
| 2026-11-30 | Jin (3e)                     | make roms SET=jin (game 3,   |
|            |                              | CMOS zero), elab, check      |
|            |                              | passed                       |
| 2026-11-30 | Jin build, hardware          | pass (user)                  |
| 2026-12-02 | CX40 fire pin 7 IOBUF        | elab, check passed, build by |
|            |                              | user                         |
| 2026-12-02 | IOBUF build, hardware        | pass (user)                  |
| 2026-12-07 | Colony 7 flip removed (3g)   | diffs done, check pending    |
|            |                              | (concurrent build)           |
| 2026-12-29 | re-pin to `42bfefc` (3h),    | elab, audit, check passed    |
|            | tree regenerated             | (closes the 3g check)        |
| 2026-12-29 | build `defender` (agent)     | WNS 31.532, WHS 0.069, no    |
|            |                              | critical warnings, hardware  |
|            |                              | test pending                 |
