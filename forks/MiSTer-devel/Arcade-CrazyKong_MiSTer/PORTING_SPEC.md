# CrazyKong Basys 3 port: porting specification

Status: ported, hardware pass, `ckong` and `ckongpt2` (user, 2026-12-16).
Selected outside the shortlist of `../SURVEY.md` (user, 2026-12-16: clone after the
agent recommendation; same DarFPGA family as Bagman).

## 1. Upstream

- `MiSTer-devel/Arcade-CrazyKong_MiSTer`, HEAD `cb5ebe417933cf6d39cd9fe49816ef312beba794`
  (2025-12-09), user clone `MiSTer-devel/Arcade-CrazyKong_MiSTer` (branch `master`).
- Core: DarFPGA Crazy Kong (2014), MiSTer port by Sorgelig. `files.qip`: `rtl/cpu`
  (T80 0247: `T80s`, `T80`, `T80_*`; `T80se` present, unused), `dpram`,
  `ckong_palette`, `ckong_big_sprite_palette` (both commented out in `ckong.vhd`),
  `ckong_sound`, `ym_2149_linmix`, `video_gen`, `ckong`. All `rtl` VHDL files CRLF.
- Relation to Bagman (ported, hardware pass 2026-11-20): `dpram.vhd` identical;
  `video_gen.vhd` differs (Crazy Kong: `csync`, no `hoffset`/`voffset`);
  `ym_2149_linmix.vhd` differs in two sensitivity lists only. `ckong.vhd` carries the
  Bagman sprite addresses as comments.
- MiSTer top `Arcade-CrazyKong.sv`: `clk_sys` 12 MHz (`clock_12mhz`), `clk_48` for
  video; `m_dip = {status[12], 3'b0, status[11:10], status[9:8]}` (lives, bonus,
  cabinet); `joy = joystick_0 | joystick_1` on both players; audio 16 bit unsigned.
  Upstream README: "player two support doesn't work correctly".
- License: no LICENSE file; DarFPGA, T80 (Wallner), YM2149 (MikeJ) headers.

## 2. Survey (agent reading, 2026-12-16)

### Clocks

| Clock            | Source                                   | Rate      | Users                     |
|------------------|------------------------------------------|-----------|---------------------------|
| `clock_12mhz`    | input                                    | 12 MHz    | video, sram, palettes     |
| `enable_clk`     | `video_gen` toggle                       | 6 MHz ce  | pixel (`vce`)             |
| `cpu_clock`      | `video_gen` register, `not hcnt(0)`      | 3 MHz     | `T80s` `CLK_n`, interrupt |
|                  |                                          |           | enable latch (falling),   |
|                  |                                          |           | sound regs, sample ROM b  |
| `clock_1_5mhz`   | `ckong_sound` `hdiv(0)` (falling cpu)    | 1.5 MHz   | `ym2149` `CLK`            |
| `clock_750khz`   | `hdiv(1)`                                | 750 kHz   | sample frequency counter  |
| `frequency_tick` | register in the 750 kHz domain           | variable  | sample address counter    |

MAME (`cclimber.cpp`) uses an 18.432 MHz crystal: CPU 3.072 MHz, pixel 6.144 MHz.
Upstream runs 2.3% slower (12 MHz base).

### Memory and download image

- `sram`: `dpram` 17-bit address, 128 KB; port a download, port b `not clock_12mhz`,
  CPU and video. Download decode `dn_addr(16:13) < 1011`. Sample ROM: `dpram` 13 bit
  (8 KB) at `1011`. Palettes: 64 and 32 bytes at 0x18000, 0x18040.
- MRA `Crazy Kong Part II (Set 1)` (`ckongpt2`), matched by CRC:

| Offset  | Size   | Content                               |
|---------|--------|---------------------------------------|
| 0x00000 | 24 KB  | program ROMs 7-12                     |
| 0x06000 | 40 KB  | fill (CPU RAM and video RAM space)    |
| 0x10000 | 16 KB  | tiles 3-6                             |
| 0x14000 | 8 KB   | big sprite 1-2, twice                 |
| 0x16000 | 8 KB   | samples 13-14 (`ckong_sound`)         |
| 0x18000 | 96 B   | color PROMs v6, u6, t6                |

- Local romsets (`~/roms`, user, 2026-12-16): `ckong.zip` (16 files, replaced the
  earlier zip of older MAME names) and `ckongpt2.zip`. Each matches its MRA by name
  and CRC (agent check). The `ckong` layout equals the table above except the
  program ROMs (falcon7-11, 20 KB, fill from 0x05000) and names.
- Block RAM estimate: `sram` 32 tiles (Bagman decision E, next power of two), sample
  ROM 2, shell scan doubler 2-4: about 38 of 50. `ram_mem.v` sizes the memory to the
  image length (90112 bytes): about 20-22 tiles for `sram`.

### Video

- `hcnt` 128-511 (384 pixels at 6 MHz, 64 us, 15.625 kHz, 31.25 kHz doubled); `vcnt`
  248-511 (264 lines): 16.9 ms, **59.2 Hz** (inside 56-61 Hz, README 6.3).
- `hblank` 136-263, `vblank` lines 497-272: 256 x 224 active. `vcnt` changes at
  `hcnt` 175, inside `hblank`: the TraverseUSA vblank fix (3c there) is not expected
  to apply.
- Syncs active low (MiSTer `~hs`, `~vs`). RGB 3-3-2. Vertical game (cw).

### Sound

`ym2149` (linmix) at 1.5 MHz plus 4-bit samples; `sound_string` 16 bit unsigned.

## 3. Plan

Decisions (user, 2026-12-16: "go ahead with clock enables as proposed": A-H as
proposed, C1).


- A. Sets: `SET ?= ckong` (Kyoei, default, `ckong.zip`) and `ckongpt2`
  (`ckongpt2.zip`); both testable here. `make roms` reads the MRA, parts by name with
  CRC check (Bagman `make_bagman_roms.py` model). `ROMSET=ckong.zip` in
  `machine.conf`.
- B. Clocks: one MMCM, VCO 600 MHz (D 1, M 6): 12 MHz (`clock_12mhz`, O 50) and 24 MHz
  (scan doubler, 4 x 6 MHz, O 25), as Bagman. Upstream rate kept (not 18.432 MHz).
- C. Logic-made clocks:
  - C1 (proposal, refactor): core patch to clock enables on `clock_12mhz`, ZigZag
    precedent (G1): `T80se` with `CLKEN` (3 MHz), interrupt latch, sound registers,
    `hdiv`, frequency counter and sample counter on enables, sample ROM port b on
    `clock_12mhz`, `ym2149` `CLK => clock_12mhz`, `ENA => ce_1p5`. One clock domain,
    no generated clocks in the XDC. Favored for maintainability (org rule).
  - C2: upstream clocks kept, XDC generated clocks for `cpu_clock`, `hdiv(0)`,
    `hdiv(1)`, `frequency_tick` (Bagman decision D). Less change, five clock domains.
- D. `sram`: RAM with initial contents, port b only (Bagman E): `dpram_vivado.vhd` and
  `ram_mem.v` from the Bagman fork; `init_file` generic on `dpram`, ROM names for
  `sram`, sample ROM and the two palettes.
- E. Inputs: arrows/JA joystick 4-way, jump = Space (`kbd_btn(2)`) or JA fire, start
  and coin as the shell standard. Player 2 on player 1 controls (MiSTer `joy`).
- F. DIP switches: `dip_sw = DIP_DEFAULT xor sw(7:0)`; default `x"00"` (MRA has no
  switch default; MiSTer status 0: 3 lives, 7k bonus, upright). sw0-1 lives, sw2-3
  bonus, sw4-6 (tied 0 in MiSTer, coinage per MAME), sw7 cabinet.
- G. Picture not rotated (Bagman precedent).
- H. Shell: `AUDIO_BITS => 16`, `AUDIO_SIGNED => false`, `SYS_MHZ => 12`, `clk_vid`
  24 MHz, syncs active low, RGB 3-3-2 through `expand6`.

## 3a. Base port

- `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, `CLK_MHZ=24`, `CLK2_MHZ=12`,
  `MMCM_D=1`, `MMCM_M=6`, `MMCM_O0=25`, `MMCM_O1=50`,
  `DERIVED=dpram.vhd:dpram_vivado.vhd`, `NEW_SRCS="ram_mem.v"`,
  `B3_COMMON="rom_mem.v"`, `B3_SHELL=1`. Archive SHA-256 from the pinned commit.
- Core patch `ckong_clock_enables` (C1): `video_gen` outputs `cpu_ena` (`not hcnt(0)
  and not enable_clk`, the cycle before the former `cpu_clock` rising edge) and
  `cpu_ena_f` (`hcnt(0) and not enable_clk`, before the falling edge) in place of
  `cpu_clock`. `T80se` (`CLK_n => clock_12mhz`, `CLKEN => cpu_ena`) in place of
  `T80s`. Interrupt enable latch and sound registers, `hdiv` on `cpu_ena_f`;
  `ena_1_5mhz` (`hdiv(0)` = 0), `ena_750khz` (`hdiv` = 01), `ena_tick` (frequency
  counter FF and `frequency_tick` = 0: the former rising edge of `frequency_tick`;
  none while the divider is FF, as upstream). `ym2149` `CLK => clock_12mhz`, `ENA =>
  ena_1_5mhz` (all its generators use `ENA`; the bus register writes run at 12 MHz).
  Sample ROM port b on `clock_12mhz` (read latency 1 cycle of 12 MHz in place of
  1 of 3 MHz). `files.qip`: `T80se.vhd` added (MiSTer build), CRLF to LF.
  - Sampling: the T80 registers now take their inputs before the 12 MHz edge in place
    of just after it; the CPU inputs (`sram_data_to_cpu`, IO, DIP) change on other
    edges (agent reading of the 16-slot `addr_state` sequence), except `cpu_int_n`
    (set on any edge of the last line: one CPU cycle earlier or later at most).
  - Interrupt latch kept with its asynchronous clear (`raz_int_n`, a register).
- Core patch `ckong_rom_init`: `init_file` generic on `dpram` (unused by MiSTer),
  names `ckong_sram`, `ckong_snd`, `ckong_pal`, `ckong_bpal` with the `entity`
  keyword. Generated after `ckong_clock_enables`, which was regenerated with
  `ckong_rom_init` moved aside (the sample ROM hunks are 7 lines apart: each patch
  applies on the other's base only in glob order).
- `dpram_vivado.vhd`, `ram_mem.v`: the Bagman copies, package `ckong_roms_pkg`.
- `make roms` (`basys3/tools/make_ckong_roms.sh`, `.py`, TraverseUSA model): MRA
  index 0, parts by CRC, image 0x18060 bytes cut into `ckong_sram.mem` (0x16000),
  `ckong_snd.mem`, `ckong_pal.mem`, `ckong_bpal.mem`; package with `rom_depth`,
  `rom_ram`, `DIP_DEFAULT` (x"00", no MRA default), `GAME`. Both sets checked.
- Wrapper `ckong_basys3.vhd`: MMCM (24 MHz out 1, 12 MHz out 2), `dip =
  DIP_DEFAULT xor sw(7:0)`, `joy_pcfrldu` (coin, start1/2, fire or Space, R, L, D, U)
  for both players, core with `dn_*` tied to 0, shell (`AUDIO_BITS 16` unsigned,
  `SYS_MHZ 12`, RGB 3-3-2 through `expand6`). No vblank fix: `vcnt` changes inside
  `hblank`.
- XDC: TraverseUSA copy (same ports, no generated clocks). `.xpr`: file list as
  section 2, top `ckong_basys3`.
- Fork files: `Makefile` (`SET ?= ckong`), `LICENSE` (no cpu68, gen_ram), `.gitignore`
  (CRLF to LF, whole file), `README.txt` section, `basys3/README.md`,
  `basys3/build.tcl` (TraverseUSA copy).
- Checks: `make roms` (both sets), `make elab` (lint included), `make audit` (no
  finding), `make diffs`, `make check` passed.

## 3b. Build 1 and hardware test

- Build 1 (user): `ckongpt2` 11:42, `ckong` 12:02; both WNS 32.208 ns, WHS 0.122 ns.
  `ckong`: 2141 LUT, 1224 FF, 27.5 block RAM tiles, 1 DSP (`metrics.csv`). Block RAM
  above the 20-22 tile estimate for `sram` (section 2), inside the 50.
- Hardware (user, 2026-12-16): both sets pass; samples play on both (the sample path
  of the clock-enable patch: `ena_750khz`, `ena_tick`, sample ROM on `clock_12mhz`).

## 4. Status

| Date       | Item                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | survey, spec                 | decisions A-H to confirm     |
| 2026-12-16 | decisions (user)             | A-H, C1                      |
| 2026-12-16 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-16 | build 1, hardware (user)     | timing met; both sets pass,  |
|            |                              | samples play                 |
