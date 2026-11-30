# Bagman (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a), build and hardware test passed for `bagman` and
`sbagman` (user, 2026-11-20). `pickin`, `botanic` not built. Assumptions A-H of
section 3 to be confirmed by the user (user, 2026-11-20: go for Bagman).

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Bagman_MiSTer>                 |
| Commit     | `da380dbedd27396b6620e8b3cd2f17bfd0cda716` (2026-10-26)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Bagman.sv` is the MiSTer `emu`           |
| Romsets    | five MRAs: Bagman, Super Bagman, Pickin', Botanic, Squash              |

## 2. Survey (2026-11-20, user clone)

- Core: Bagman by Dar (DarFPGA), MiSTer port by Sorgelig, VHDL. Top `rtl/bagman.vhd`,
  CPU T80s (Z80, T80 files equal to the Naughty Boy port, built in Vivado),
  `video_gen.vhd`, two `ym2149` (`ym_2149_linmix.vhd`), speech `bagman_speech.vhd` and
  `plc10_speech_synthetizer.vhd` (TMS5110 model), random generator
  `bagman_pal16r6.vhd`.
- Memory: one `dpram` of 128 KB (`sram`, 17-bit address) holds the CPU space (64 KB,
  program ROM and RAM, all writable by the CPU) and the graphics (0x10000-0x13FFF).
  Video and CPU share port b in 16 time slots, on the falling edge of the 12 MHz clock.
  Port a: MiSTer download and high score. Other `dpram`: palette (64 bytes), speech
  ROMs (2 x 4 KB, port b clock: inverted CPU clock). `dpram` is the Quartus
  `altsyncram` file of Pengo and Berzerk.
- Clocking: MiSTer PLL 12 MHz (`clk_sys`, core master clock), 1 MHz (speech), 48 MHz
  (MiSTer video only). Pixel 6 MHz (`vce`, clock enable), 384 x 264, 15.6 kHz.
  Logic-made clocks:

| Clock          | Source                                 | Rate    | Users              |
|----------------|----------------------------------------|---------|--------------------|
| `cpu_clock`    | `video_gen` register (not `hcnt(0)`)   | 3 MHz   | Z80, misc latch,   |
|                |                                        |         | speech select,     |
|                |                                        |         | speech ROMs (inv.) |
| `x_pixel(1)`   | `video_gen` `hcnt(1)` and not `paused` | 1.5 MHz | both `ym2149`      |
| `vsync`        | `video_gen` register                   | 59 Hz   | `bagman_pal16r6`   |
| `Clk512kHz`    | `bagman_speech`, toggled by `Clk1MHz`  | 500 kHz | speech synthesizer |

- ROM loading: at run time (`dn_addr` 17-bit, `ioctl_index` 0) into the `dpram`s. MRA
  index 1: one byte, the game (`mod`: 0 Bagman, 1 Super Bagman, 2 Pickin', 3 Squash,
  4 Botanic). MRA download image (index 0):

| Image           | Contents                                 | Instance         |
|-----------------|------------------------------------------|------------------|
| 0x00000-0x0FFFF | CPU space: program ROMs, zeros (RAM)     | `sram`           |
| 0x10000-0x13FFF | graphics, two planes of 8 KB             | `sram`           |
| 0x14000-0x14FFF | speech ROM 1 (Bagman, Super Bagman)      | `SpeechRom1`     |
| 0x15000-0x15FFF | speech ROM 2                             | `SpeechRom2`     |
| 0x16000-0x1603F | palette PROMs                            | `palette`        |

- Decode: `sram` `dn_addr(16:14)` < 101, speech `dn_addr(16:12)` = 1_0100, 1_0101,
  palette `dn_addr(16:6)` = 1_0110_0000_00.
- Instances `work.dpram` without the `entity` keyword (Vivado VRFC 10-2945): `palette`,
  `sram`, `SpeechRom1`, `SpeechRom2`.
- DIP switches: one byte, MRA defaults Bagman and Super Bagman F6, Pickin' FD, Botanic
  EB, Squash 5F.
- Inputs: active low, 2 bytes on the `ym2149` ports. Game specific: Super Bagman fire 2
  on the start bit, Botanic bit 1 of player 2 low, Squash two simultaneous players and
  a spinner mode. `mod_pick` (Pickin', Squash, Botanic) selects other DIP and VRAM
  addresses and the second `ym2149` instead of the speech.
- Video: 3-3-2 bits, syncs active low, blanking active high. Vertical game (cw).
- Audio: 13-bit unsigned (`sound_string`).
- Hiscore, pause: MiSTer features, tied off.
- Local romsets (`~/roms`): `bagman.zip` and `pickin.zip` match their MRAs.
  `botanic.zip` held another revision (5 program ROMs and one PROM differ from the MRA).
  No `sbagman.zip`, no `squaitsa.zip`.
- Romsets updated by the user (2026-11-20): `pickin.zip`, `botanic.zip` match their
  MRAs. `sbagman.zip`: 20 ROMs match, 4 of a newer revision (sb5v5, sb6v4, sb7v4,
  sb13v5 in place of the MRA 5.9e 1b1d6b0a, 6.9f ac49cb82, 7.9j 9a1c778d, 13.8d
  944a4453).

## 3. Plan and assumptions

Approach as the Berzerk and Pooyan ports, on the shared shell.

Assumptions (user to confirm):

- A. `SET` selects the game at `make roms`: `bagman` (default), `sbagman`, `pickin`,
  `botanic`. The game byte (MRA index 1) and the DIP default (MRA `switches default`)
  go to the generated package, the top reads them. One bitstream per game.
- B. Squash not supported: two simultaneous players with separate controls and the
  spinner mode (combinational loop in the MiSTer top). No local romset.
- C. Clocks: one MMCM, VCO 600 MHz, 24 MHz (scan doubler, 4 x 6 MHz pixel) and 12 MHz
  (core, the MiSTer `clk_sys`), the Naughty Boy frequencies. The 1 MHz speech clock
  made in the top from the 12 MHz clock (register, divide by 12): the MMCM has no
  1 MHz output.
- D. Logic-made clocks kept as upstream, declared in the XDC as generated clocks
  (section 2 table, and the 1 MHz register of the top).
- E. `sram`: RAM with initial contents (image 0x00000-0x13FFF, 80 KB), port b only
  (port a is the download and high score side). Xilinx macro (fast synthesis), block
  RAM of the next power of two: 128 KB, 32 tiles. About 36 tiles in total of 50.
- F. Super Bagman: fire 2 (keyboard X) on the start bit as MiSTer. Its 4 ROMs of the
  newer revision accepted by `make roms` as a group (all four or none, with a notice)
  in place of the MRA ones (user, 2026-11-20). Compatibility with the other 20 ROMs to
  be shown by the hardware test. Botanic: MRA set 1.
- G. DIP switches: sw0-sw7 XOR the MRA default (all down = MRA default). sw11 flip.
- H. Player 2 on the player 1 controls (MiSTer: `joystick_0 | joystick_1`).

## 3a. Base port

- `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, `CLK_MHZ=24`, `CLK2_MHZ=12`,
  `MMCM_D=1`, `MMCM_M=6`, `MMCM_O0=25`, `MMCM_O1=50`,
  `DERIVED=dpram.vhd:dpram_vivado.vhd`, `NEW_SRCS="rom_mem.v ram_mem.v"`,
  `B3_SHELL=1`.
- Core patch `bagman_rom_init`: generic `ROM_INIT` (default false) on `bagman` and
  `bagman_speech`, `rom_file` names `bagman_sram/pal/spch1/spch2` and the `entity`
  keyword on the four `dpram` instances, `init_file` declared in `dpram.vhd`.
- `make roms` (`basys3/tools/make_bagman_roms.sh`, `.py`): `SET` selects the MRA.
  Download image routed through a model of the core's download decode, coverage
  checked, part `offset` and `length` (Super Bagman). Package `bagman_roms_pkg`:
  `rom_depth`, `rom_ram`, `game_mod` (MRA index 1), `dip_default` (MRA switches
  default). Zips: the MRA-named zips that exist (Super Bagman names two).
- `dpram_vivado.vhd`: the Berzerk copy plus the RAM with initial contents
  (`rom_ram`): `ram_mem.v`, port b only, q_a 0.
- `ram_mem.v` (new, this port): `xpm_memory_spram`, `MEMORY_INIT_FILE`,
  `MEMORY_OPTIMIZATION` false, write-first. The Robotron `ram_mem.v` (inferred
  dual-port, small CMOS RAM) differs in interface. The common name is kept per fork
  (`NEW_SRCS`), each fork has its own copy.
- Wrapper `bagman_basys3.vhd`: MMCM, 1 MHz register, game flags from `game_mod`,
  inputs as the MiSTer top, `dipsw = dip_default xor sw(7:0)`, flip on sw11, core,
  shell (`AUDIO_BITS => 13`, `clk_sys` 12 MHz, `clk_vid` 24 MHz, syncs active low).
- XDC: the Berzerk XDC with five generated clocks: `cpu_clock`
  (`bagman/video/cpu_clock_reg`, /4), `ay_clock` (`bagman/video/hcnt_reg[1]`, /8),
  `vsync_clock` (`bagman/video/vsync_reg`, /202752), `clock_1mhz` (`clock_1mhz_reg`,
  /12), `clk_512k` (`bagman/bagman_speech/Clk512kHz_reg`, /2).
- `.gitignore`: upstream equal to Pengo's, Pengo `fork_gitignore.patch`.
- `LICENSE`: Naughty Boy text, upstream list Dar, T80, YM2149 (MikeJ).
- `.xpr` derived from the Burger Time project: `ram_mem.v`, T80 (`T80_Pack`, `T80_ALU`,
  `T80_MCode`, `T80_Reg`, `T80`, `T80s`), `video_gen`, `ym_2149_linmix`,
  `plc10_speech_synthetizer`, `bagman_pal16r6`, the four `.mem` files, the package,
  `dpram_vivado`, `bagman_speech`, `bagman`, top.
- Checks: `make roms` for `bagman` and `pickin` (Bagman files equal the zip parts),
  `make elab` (no warnings), `make check` passed. Scan for logical operators on
  vectors of different lengths (Synth 8-509): none found. `sbagman`: no local romset.
  `botanic`: local romset of another revision, `make roms` stops (CRC 907f01c7 not
  found).
- Romsets updated (user): `make roms` passes for all four sets. `REVISIONS` in
  `make_bagman_roms.py`: the Super Bagman group of section 2. Super Bagman upper
  program area (0xC000-0xFFFF, part `offset` and `length`) checked against the zip.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-20 | survey, plan                 | assumptions to the user      |
| 2026-11-20 | base port (3a)               | elab, check, build by user   |
| 2026-11-20 | romsets updated, revision    | make roms: all four sets     |
|            | group Super Bagman           |                              |
| 2026-11-20 | build, hardware test bagman  | pass, WNS 34.357, WHS 0.059  |
|            | (user)                       | (route estimate)             |
| 2026-11-20 | build, hardware test sbagman | pass, WNS 32.402, WHS 0.104  |
|            | (user)                       |                              |
| 2026-11-20 | utilization sbagman          | 27.5 block RAM tiles (E: 36  |
|            |                              | estimated)                   |
| 2026-11-20 | generated clocks             | all five found (no "No valid |
|            |                              | object")                     |
| 2026-11-26 | xsim FRAME, 2 frames         | pass, 224 x 256,             |
|            |                              | outline complete             |
| 2026-11-29 | FRAME build, hardware (user) | pass, outline complete       |
