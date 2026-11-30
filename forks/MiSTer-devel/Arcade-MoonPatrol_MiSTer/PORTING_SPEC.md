# Moon Patrol (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a), build and hardware test passed (user, 2026-11-21).
Assumptions A-H of section 3 to be confirmed by the user (user, 2026-11-20: go for
Moon Patrol).

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-MoonPatrol_MiSTer>             |
| Commit     | `ff2845ca7db5e7faf0201fe90d0fac5b5d3cd24a` (2026-09-16)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-MoonPatrol.sv` is the MiSTer `emu`       |
| Romsets    | one MRA, `Moon Patrol.mra`, set `mpatrol`                              |

## 2. Survey (2026-11-20, user clone)

- Core: PACE framework (layers target, project, platform, common video blocks, record
  types for the interfaces), Irem M52 platform, MiSTer port. Sound board by Dar
  (`moon_patrol_sound_board.vhd`): cpu68 (6803, `cpu68_GS_march_2020_falling_edge`),
  two `YM2149` (`ym_2149_linmix.vhd`), MSM5205 ADPCM model. Main CPU T80se via
  `Z80.vhd` (clock enable 3.072 MHz from `clk_sys`).
- Top `target_top.vhd`: `clock_30`, `clock_v` (video), `clock_3p58` (sound), download
  port, `JOY`, `JOY2`, `AUDIO` (signed 13-bit), 4-bit RGB, syncs and blanking.
- Clocking (MiSTer PLL): 30 MHz (`clk_sys`), 48 MHz (`clk_vid`, MiSTer video), 3.58 MHz
  (`clk_snd`). `clock_v` = `clk_6`, a register of the MiSTer top (48 MHz / 8, negative
  edge): the video controller and the ROM and VRAM video ports run on it. Logic-made
  clocks in the sound board: `clock_div(0)` (1.79 MHz: ports, IRQ, ADPCM latch, ROM
  and RAM clocks), `clock_div(1)` (`cpu_clock`, 0.89 MHz: cpu68, both `YM2149`).
- ROM loading: at run time (`dn_addr` 16-bit, `ioctl_index` 0) into nine `dpram`
  (Quartus `altsyncram`, as Bagman with defaults on `address_b` and `clock_b`).
  MRA download image (48 KB, 12 parts of 4 KB):

| Image         | Part       | Instance          | Decode (dn_addr)   |
|---------------|------------|-------------------|--------------------|
| 0x0000-0x3FFF | mpa-1..4   | `rom_inst`        | (15:14) = 00       |
| 0x4000-0x4FFF | mpe-5.3e   | `char1_rom_inst`  | (15:12) = 0100     |
| 0x5000-0x5FFF | mpe-4.3f   | `char2_rom_inst`  | (15:12) = 0101     |
| 0x6000-0x6FFF | mpb-2.3m   | `sprite1_rom_inst`| (15:12) = 0110     |
| 0x7000-0x7FFF | mpb-1.3n   | `sprite2_rom_inst`| (15:12) = 0111     |
| 0x8000-0x8FFF | mpe-3.3h   | `bg1_rom_inst`    | (15:12) = 1000     |
| 0x9000-0x9FFF | mpe-2.3k   | `bg2_rom_inst`    | (15:12) = 1001     |
| 0xA000-0xAFFF | mpe-1.3l   | `bg3_rom_inst`    | (15:12) = 1010     |
| 0xB000-0xBFFF | mp-s1.1a   | `cpu_prog_rom`    | (15:12) = 1011     |

- Colour PROMs: not in the download, constants in `platform_variant_pkg.vhd`.
- Sprite ROMs: port a is shared by the download (`clk_sys`, `dn_addr`) and the video
  read (`clk_video`, sprite address), selected by `rst_sys`: a clock multiplexer in
  logic (`spr_clk`).
- `dpram` instances without the `entity` keyword (Vivado VRFC 10-2945): the eight
  platform ROMs, the sound ROM and the sound RAM (`cpu_ram`).
- VHDL-2008 only (`xvhdl` without `--2008`, 2026-11-20): `platform.vhd` (`else
  generate`, `'high` of a variable), `video_mixer.vhd` (lines 34, 51). The other PACE
  files compile as VHDL-93. Vivado synthesis reads `.vhd` files as VHDL-93 unless the
  file type is VHDL 2008 (`.xpr`: `<FileInfo SFType="VHDL2008">`). `Graphics.VHD`
  (upper case) is VHDL for Vivado (`tools/dev/file_types.tcl`). The Quartus project
  sets VHDL 2008 for all files (`files.qip`: `VHDL_INPUT_VERSION VHDL_2008`).
- `platform.vhd` uses `count'high` on an integer variable: Vivado `xvhdl` rejects it
  also as VHDL-2008 (VRFC 10-1264).
- DIP switches: fixed in `input_mapper.vhd` (`inputs(3)` = 11111110: 1 coin 1 credit,
  10/30/50K, 3 lives, `inputs(4)` = 11111100). `switches_i` not driven. No MRA
  switches, no MiSTer menu entries.
- Inputs: `JOY` = {coin, start, jump, fire, up, down, left, right}, active high, P1
  and P2 the same joystick in the MiSTer top (`joystick_0 | joystick_1`). Left slow,
  right fast, button 1 fire, button 2 jump.
- Video: 4 bits per colour, syncs active low (to check in the build), blanking active
  high. `palmode` (PAL timing), `hs_offset`, `vs_offset`: MiSTer menu, 0.
- Audio: signed 13-bit.
- Hiscore, pause: MiSTer features, tied off.
- Local romset `~/roms/mpatrol.zip`: the 12 MRA parts present (and the colour PROMs).

## 3. Plan and assumptions

Approach as the Bagman and Pooyan ports, on the shared shell.

Assumptions (user to confirm):

- A. Fresh and independent port, one set, no `SET` variable.
- B. Clocks: one MMCM, VCO 600 MHz, four outputs: 14.328 MHz (fractional, the Pooyan
  setting), 30 MHz (`clock_30`), 6 MHz (`clock_v`, in place of the MiSTer `clk_6`
  register) and 24 MHz (scan doubler, 4 x 6 MHz). `clock_3p58` = 14.328 MHz / 4
  (3.582 MHz) from a register of the top: the MMCM has no output below 4.69 MHz.
- C. Logic-made clocks declared in the XDC as generated clocks: `clock_3p58` (top),
  `clock_div(0)` and `clock_div(1)` (sound board). Sound domain (14.328 MHz and its
  generated clocks) asynchronous to the 30/6/24 MHz domain (`set_clock_groups`), as
  Pooyan.
- D. Core changes: generic `ROM_INIT` through `target_top`, `pace`, `platform` and the
  sound board. `rom_file` names `mpatrol_prog`, `mpatrol_ch1/ch2`, `mpatrol_sp1/sp2`,
  `mpatrol_bg1/bg2/bg3`, `mpatrol_snd`. `entity` keyword on the ten `dpram`
  instances. Sprite ROM port a: video address and clock only with `ROM_INIT` (no
  clock multiplexer). The PACE framework files unchanged.
- E. VHDL 2008 file type for all core VHDL files in the `.xpr`, as the Quartus project
  (no core change for the language). `make elab` (`xvhdl --2008`) then checks the
  standard synthesis uses. `count'high` replaced by its range bound (own patch).
- F. DIP switches as MiSTer: fixed in `input_mapper.vhd` (no Basys 3 switches).
- G. Controls: fire Left Ctrl and the stick button, jump X and stick up (a one-button
  stick needs a jump input), left slow, right fast. Player 2 on the player 1 controls.
  Coin 2 not used.
- H. No flip, no `palmode`, offsets 0.

## 3a. Base port

- `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, `CLK_MHZ=14.328`,
  `CLK2_MHZ=30`, `CLK3_MHZ=6`, `CLK4_MHZ=24`, `MMCM_D=1`, `MMCM_M=6`,
  `MMCM_O0=41.875`, `MMCM_O1=20`, `MMCM_O2=100`, `MMCM_O3=25` (first port with four
  outputs), `DERIVED=dpram.vhd:dpram_vivado.vhd`, `NEW_SRCS="rom_mem.v"`,
  `B3_SHELL=1`.
- Core patch `moonpatrol_rom_init`: generic `ROM_INIT` (default false) on
  `target_top`, `pace`, `platform`, `moon_patrol_sound_board`, `rom_file` names of
  assumption D, `entity` keyword on the ten `dpram` instances, sprite ROM port a
  without the download side under `ROM_INIT`, `init_file` declared in `dpram.vhd`.
- Core patch `platform_count_high`: `count'high` replaced by `CLK0_FREQ_MHz * 100`.
- `make roms` (`basys3/tools/make_moonpatrol_roms.sh`, `.py`, from Berzerk): download
  image routed through a model of the core's download decode, coverage checked.
- `dpram_vivado.vhd`: the Berzerk copy, port defaults of the Moon Patrol `dpram`
  (`address_b`, `clock_b`).
- Wrapper `moonpatrol_basys3.vhd`: MMCM (four outputs), `div_3p58` register (clock_14
  / 4), inputs as the MiSTer top with jump also on up, `target_top`, shell
  (`AUDIO_BITS => 13`, `AUDIO_SIGNED`, `SYNC_HIGH`, `clk_sys` 30 MHz, `clk_vid`
  24 MHz). Syncs active high: `iremm52_video_controller` (the controller `Graphics`
  uses) drives them high during sync.
- XDC: generated clocks `clock_3p58` (`div_3p58_reg[1]`, /4), `snd_div0`
  (`moonpatrol/moon_patrol_sound_board/clock_div_reg[0]`, /2), `snd_cpu_clock`
  (`.../clock_div_reg[1]`, /4), `set_clock_groups -asynchronous`: `clk_out1` against
  `clk_out2`-`clk_out4`.
- `.gitignore`: upstream equal to Pengo's, Pengo `fork_gitignore.patch`.
- `LICENSE`: upstream list PACE (pacedev.net), sound board (Dar), 6800 CPU (John
  Kent), T80, YM2149 model (MikeJ).
- `.xpr` derived from the Burger Time project (scratchpad script): the `files.qip`
  list without `dpram.vhd`, `hiscore.v`, `pause.v` and the MiSTer top, all core VHDL
  as `SFType="VHDL2008"`, the nine `.mem` files, the package, `dpram_vivado`, top.
- Dev tools: `tools/dev/file_types.tcl` (new), `xpr_elab.py` takes extensions in any
  case (`Graphics.VHD`), `forks/SPEC.md`.
- Checks: `make roms` (nine ROM files equal the zip parts), `make elab` (no
  warnings), `make check` passed. Scan for logical operators on vectors of different
  lengths (Synth 8-509): none found (`T80.vhd` already has `ioq and "000000111"`).

## 3b. Vertical sync offset on sw8-sw11 (user, 2026-11-29)

- Hardware (user, FRAME build, Sylvania): bottom of the outline not visible with the
  monitor V position at its limit.
- Core timing (`iremm52_video_controller.vhd`), 31 kHz output lines (doubled):

| Item                          | Port         | VGA 640x480 |
|-------------------------------|--------------|-------------|
| Total lines                   | 564, 56.7 Hz | 525, 60 Hz  |
| Displayed lines               | 496          | 480         |
| Sync start to first displayed | 24           | 35          |
| Last displayed to sync start  | 40           | 10          |

- Options: A `vs_offset` on switches, B crop to 240 lines, C no change. User: A,
  sw8-sw11.
- Change (top only, no core patch): core input `vs_offset` = sw(11 downto 8), signed,
  all down = 0 as MiSTer. Vertical sync moves by the value in core lines (-8 to +7, 2
  output lines each), relative to the picture. sw8-sw10 up: sync later, picture up on
  the monitor. sw11 up: -8 added, picture down. The switches are not synchronised:
  a change can disturb sync for one frame.
- Result (user, Sylvania): bottom visible with +7. Top and bottom not visible at
  once (496 lines). Crop to 240 lines (option B) not pursued (user, 2026-11-29).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-20 | survey, plan                 | assumptions to the user      |
| 2026-11-20 | base port (3a)               | elab, check, build by user   |
| 2026-11-21 | build, hardware test (user)  | pass, WNS 3.864, WHS 0.057   |
| 2026-11-21 | worst setup path             | clk_out2 (30 MHz) to         |
|            |                              | clk_out4 (24 MHz), edges     |
|            |                              | 8.33 ns apart                |
| 2026-11-21 | utilization                  | 15 block RAM tiles           |
| 2026-11-21 | generated clocks             | all three found (no "No      |
|            |                              | valid object")               |
| 2026-11-26 | xsim FRAME, 2 frames         | pass, 248 x 240,             |
|            |                              | outline complete             |
| 2026-11-29 | FRAME build, hardware (user) | bottom of frame not visible  |
|            |                              | (Sylvania, V position at     |
|            |                              | max)                         |
| 2026-11-29 | vs_offset on sw8-sw11 (3b)   | elab, check passed, build by |
|            |                              | user                         |
| 2026-11-29 | vs_offset build, hardware    | bottom visible with sw8-sw10 |
|            | (user, Sylvania)             | up (+7). Top and bottom not  |
|            |                              | visible at once: about 16 V  |
|            |                              | position steps between them  |
| 2026-11-29 | 496 lines vs monitor (3b)    | left as is (user): sw8-sw11  |
|            |                              | kept, no crop                |
