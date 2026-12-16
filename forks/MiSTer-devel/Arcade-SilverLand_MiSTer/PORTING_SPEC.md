# SilverLand Basys 3 port: porting specification

Status: ported, hardware pass (user, 2026-12-16).
Selected outside the shortlist of `../SURVEY.md` (user, 2026-12-16: clone after the
agent recommendation; Crazy Climber core, CrazyKong refactor reusable).

## 1. Upstream

- `MiSTer-devel/Arcade-SilverLand_MiSTer`, HEAD `45e673e1be62cef87ab0ccc9d89585118f0123d7`
  (2025-12-09), user clone `MiSTer-devel/Arcade-SilverLand_MiSTer` (branch `master`).
- Core: DarFPGA Crazy Climber (June 2018), Silver Land variant. `files.qip`: `rtl/cpu`
  (T80 0247: `T80s`, `T80`, `T80_*`; `T80se` present, not in `files.qip`),
  `cclimber_palette`, `cclimber_big_sprite_palette`, `dpram`, `gen_ram`,
  `ym_2149_linmix`, `video_gen`, `crazy_climber_sound`, `crazy_climber`. All `rtl`
  VHDL files CRLF; `README.txt`, `.gitignore`, `files.qip` LF.
- Same core as `Arcade-RiverPatrol_MiSTer` (River Patrol adds an opcode decryption
  table and a second work RAM; sound file identical) and `Arcade-CrazyClimber_MiSTer`.
- MiSTer top `Arcade-SilverLand.sv`: `clock_12 = clk_sys & ce_12` (gated 12 MHz pulse
  clock from `clk_sys`), `dn_clk = clk_sys`; `m_dip = {3'b000, status[12],
  status[9:8], 2'b00}` (lives in bits 3-2; cabinet `status[12]`, its menu line
  commented out: 0); `joy = joystick_0`; core inputs right, left, fire per player
  (no up/down), coin, start 1/2; audio 16 bit unsigned.
- Upstream README: "THERE ARE KNOWN TRANSPARENCY PROBLEMS".
- License: no LICENSE file; DarFPGA, T80 (Wallner), YM2149 (MikeJ), gen_ram
  (syntiac) headers.

## 2. Survey (agent reading, 2026-12-16)

### Clocks

| Clock            | Source                                  | Rate     | Users                      |
|------------------|-----------------------------------------|----------|----------------------------|
| `clock_12`       | input                                   | 12 MHz   | video, sprites, registers  |
| `clock_12n`      | `not clock_12`                          | 12 MHz   | all memories (port b)      |
| `ena_pixel`      | `crazy_climber` toggle                  | 6 MHz ce | `video_gen`, pixel logic   |
| `cpu_clock`      | `video_gen`, `not hcnt(0)` (combinational) | 3 MHz | `T80s` `CLK_n`, interrupt  |
|                  |                                         |          | enable latch (falling),    |
|                  |                                         |          | sound regs, sample ROM b   |
| `clock_1_5mhz`   | `crazy_climber_sound` `hdiv(0)`         | 1.5 MHz  | `ym2149` `CLK`             |
| `clock_750khz`   | `hdiv(1)`                               | 750 kHz  | sample frequency counter   |
| `frequency_tick` | register in the 750 kHz domain          | variable | sample address counter     |

The sound board is the CrazyKong one (same processes, `dn_clk` on the sample ROM
port a). `cpu_clock` rises after the 12 MHz edge with `ena_pixel` = 1 and `hcnt(0)`
= 1, falls after the edge with `ena_pixel` = 1 and `hcnt(0)` = 0.

### Memory and download image

- Download decode (`dn_addr` 16 bit): program `dpram` (15 bit, 32 KB) at
  0x0000-0x7FFF, tile ROMs `tile_bit0`/`tile_bit1` (12 bit) at 0x8000, 0x9000, big
  sprite ROMs (11 bit) at 0xA000, 0xA800; sample ROM (`crazy_climber_sound`, 13 bit)
  decodes 0x8000-0x9FFF, the tile ROM range.
- MRA `Silver Land` (`silvland`, zips `rpatrol.zip|silvland.zip`), 14 parts, image
  0xB000 bytes (agent check: all parts found by CRC in the local zips):

| Offset | Size  | Content                                                   |
|--------|-------|-----------------------------------------------------------|
| 0x0000 | 24 KB | program 7.2r, 8.1n, rp3.4f (`rpatrol.zip` sci3.bin), 10.2n, |
|        |       | 11.1r, 12.2k                                              |
| 0x6000 | 8 KB  | 7.2r, 8.1n repeated (fill of the 32 KB program `dpram`)   |
| 0x8000 | 8 KB  | tiles 6.6n, 5.6l / 4.6k, 3.6h                             |
| 0xA000 | 4 KB  | big sprite 2.6c, 1.6a                                     |

- Samples: the MRA has no sample ROM; on MiSTer the sample ROM receives the tile ROM
  bytes. The sample output is commented out upstream (`sound_sample` = AY only), so
  its contents do not reach the audio.
- Palettes: PROM data in the upstream VHDL (`cclimber_palette.vhd` 64 bytes,
  `cclimber_big_sprite_palette.vhd` 32 bytes), not in the MRA. Agent check against
  `silvland.zip`: the big sprite palette equals `mb7051.1t`; the main palette equals
  `mb7051.1v` then `mb7051.1u` except 4 bytes (offsets 8, 24, 36, 56: F6 in place of
  00), upstream commits "fixed colors", "fixed palette".
- RAMs: `gen_ram` work RAM 1 KB, tile RAM 1 KB, color RAM 1 KB, big sprite RAM
  256 B, sprite line buffer (array).
- Block RAM estimate: program 8 tiles, tiles 2, big sprite 1, sample ROM 0-2, RAMs
  2-3, shell 2-4: about 16-20 of 50.

### Video

- `video_gen` as CrazyKong: `hcnt` 128-511 (384 pixels at 6 MHz), `vcnt` 248-511
  (264 lines): 15.625 kHz (31.25 kHz doubled), **59.2 Hz**. `hblank` 136-263, `vblank`
  lines 496-272 (256 x 224 active). `vcnt` changes at `hcnt` 175, inside `hblank`.
- Syncs active low. RGB 3-3-2. Horizontal game.

## 3. Plan

Decisions (user, 2026-12-16: "sounds good": A-H as proposed).


- A. Set: `silvland` only (one MRA). `make roms` (CrazyKong / TraverseUSA model):
  parts by CRC from `rpatrol.zip` and `silvland.zip`, `.mem` per instance (program,
  tile 0/1, big sprite 0/1), package `silvland_roms_pkg` (`DIP_DEFAULT`, `GAME`).
  `ROMSET=silvland.zip`.
- B. Clocks: one MMCM, VCO 600 MHz (D 1, M 6): 24 MHz (scan doubler, O 25) and
  12 MHz (`clock_12`, O 50), as CrazyKong. `dn_clk` tied to `clock_12`.
- C. Clock enables (CrazyKong C1 refactor, favored for maintainability): core patch
  replacing `cpu_clock` by `cpu_ena` (`ena_pixel and hcnt(0)`) and `cpu_ena_f`
  (`ena_pixel and not hcnt(0)`): `T80se` with `CLKEN`, interrupt enable latch on
  `cpu_ena_f`; sound board as CrazyKong `ckong_clock_enables` (`hdiv`, 750 kHz,
  `frequency_tick`, sample ROM on `clock_12`, `ym2149` on `clock_12` with `ENA`).
  `files.qip`: `T80se.vhd` added. `clock_12n` (inverted clock of the memories) kept:
  same net, falling edge.
- D. Sample ROM: no contents (output unused upstream; Vivado removes it). Deviation
  from MiSTer (tile bytes there), no audible effect. Alternative: load the MiSTer
  bytes (2 tiles).
- E. Palettes: upstream VHDL kept (the "fixed" palette, as MiSTer), not the PROMs of
  the romset.
- F. Inputs: left/right (arrows, JA stick), fire (Left Ctrl, Space, JA fire), coin,
  start 1/2 as the shell standard; player 2 on the player 1 controls; up/down unused
  (core has none). `cabinet` 0 (upright, MiSTer default).
- G. DIP switches: `dip_sw = DIP_DEFAULT xor sw(7:0)`, default `x"00"` (MiSTer status
  0, the MRA has no default): sw2-3 lives (3, 4, 5, 6), other bits tied 0 on MiSTer
  (labels per MAME, not checked).
- H. Shell: `AUDIO_BITS => 16`, `AUDIO_SIGNED => false`, `SYS_MHZ => 12`, `clk_vid`
  24 MHz, syncs active low, RGB 3-3-2 through `expand6`. Picture not rotated
  (horizontal game).

## 3a. Base port

- `machine.conf`: CrazyKong values (`CLK_MHZ=24`, `CLK2_MHZ=12`, `MMCM_D=1`,
  `MMCM_M=6`, `MMCM_O0=25`, `MMCM_O1=50`), `DERIVED=dpram.vhd:dpram_vivado.vhd`,
  `B3_COMMON="rom_mem.v"`, `B3_SHELL=1`; no `NEW_SRCS`.
- Core patch `silvland_clock_enables` (C): `video_gen` `cpu_ena = ena_pixel and
  hcnt(0)`, `cpu_ena_f = ena_pixel and not hcnt(0)` in place of the combinational
  `cpu_clock = not hcnt(0)`; `T80se` (`CLK_n => clock_12`, `CLKEN => cpu_ena`);
  interrupt enable latch on `cpu_ena_f` (asynchronous clear kept); sound board as
  `ckong_clock_enables` with a new input `clock_12`; `files.qip`: `T80se.vhd`.
- Core patch `silvland_rom_init`: `init_file` on `dpram`; names `silvland_prog`,
  `silvland_tile0/1`, `silvland_bspr0/1` with the `entity` keyword; sample ROM with
  the keyword only (no contents, D). Same procedure as CrazyKong 3a: the sample ROM
  hunks of both patches are 7 lines apart; `silvland_clock_enables` written with the
  `rom_init` edits reverted, `silvland_rom_init` on top of it.
- `dpram_vivado.vhd`: TraverseUSA copy (ROMs over the whole address range, no
  package); an instance without contents is a RAM (sample ROM).
- `make roms` (`make_silvland_roms.sh`, `.py`): image 0xB000 bytes, five `.mem` files
  (program 32 KB, tiles 4 KB x2, big sprite 2 KB x2), package `silvland_roms_pkg`
  (`DIP_DEFAULT` x"00", `GAME`).
- Wrapper `silvland_basys3.vhd` (CrazyKong derived): `dn_clk => clock_12`, `dn_*`
  tied 0, right/left/fire for both players, fire on JA fire, Left Ctrl or Space,
  `cabinet => '0'`, `dip = DIP_DEFAULT xor sw(7:0)`, shell as CrazyKong.
- XDC: CrazyKong copy. `.xpr`: section 1 file list, top `silvland_basys3`.
- Fork files: `Makefile` (`SET ?= silvland`), `LICENSE` (gen_ram added), `.gitignore`
  (LF upstream: 13 lines added), `README.txt` section, `basys3/README.md`,
  `basys3/build.tcl`.
- Checks: `make roms`, `make elab` (lint included), `make audit` (no finding), `make
  diffs`, `make check` passed.

## 3b. Build 1 and hardware test

- Build 1 (user, 13:36): WNS 31.449 ns, WHS 0.074 ns; 2067 LUT, 1156 FF, 14.5 block
  RAM tiles, 1 DSP (`metrics.csv`). Block RAM below the 16-20 estimate (section 2).
- Hardware (user, 2026-12-16): "works as advertised".

## 4. Status

| Date       | Item                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | survey, spec                 | decisions A-H to confirm     |
| 2026-12-16 | decisions (user)             | A-H                          |
| 2026-12-16 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-16 | build 1, hardware (user)     | timing met; pass             |
