# MrJong Basys 3 port: porting specification

Status: ported, hardware pass (user, 2026-12-16).
Selected outside the shortlist of `../SURVEY.md` (user, 2026-12-16: clone after the
agent recommendation; small Verilog core, one clock, local romset complete).

## 1. Upstream

- `MiSTer-devel/Arcade-MrJong_MiSTer`, HEAD `0ccf388cb217e2c92253abac3fec38288f75b13a`
  (2026-12-10), user clone `MiSTer-devel/Arcade-MrJong_MiSTer` (branch `master`).
- Core: Pierco (Pierre Cornier), Verilog. `files.qip`: `rtl/core.v`, `jg_decode.v`,
  `audio/audio.v`, `audio/sn76489_audio.vhd` (the `.v` Yosys conversion beside it is
  not in `files.qip`), `cpu/cpu_ram.v`, `cpu/cpu_rom.v`, `cpu/mcpu.v`,
  `cpu/tv80/TV80.qip` (`tv80_core`, `_alu`, `_mcode`, `_reg`, `tv80n`, `tv80s`),
  `mem/dpram.v` (Quartus `altsyncram`), `mem/ram.v` (inferred), `mem/spram.sv`
  (not instantiated), `tools/clk_en.v`, `falling_edge.v`, `rising_edge.v`,
  `video/hvgen.v`, `vdata.v`, `video.v`; `pll` files.
- Line endings: CRLF in 18 files (`core.v`, `jg_decode.v`, `cpu/*.v`, `mem/ram.v`,
  `mem/dpram.v`, `video/hvgen.v`, `video/vdata.v`, `sn76489_audio.vhd`, top, ...); LF
  in `audio.v`, `clk_en.v`, `video.v`, `tv80/*.v`, `spram.sv`.
- MiSTer top `Arcade-MrJong.sv`: one PLL output `clk_sys` 48 MHz (50 MHz in);
  `CLK_VIDEO = clk_sys`, `ce_pix` from the core; `dsw = sw[0]` (MRA DIP byte);
  inputs active high: `p1 = {b2, coin2, coin1, p1_b1, down, right, left, up}`,
  `p2 = {b2, start2, start1, p2_b1, p2 down, right, left, up}`, `b2` undriven
  (commented out); screen rotation counter-clockwise; `AUDIO_S = 1`,
  `sound_mix` 16 bit (sum of two 14-bit outputs).
- MRA `releases/Mr. Jong.mra`: `mrjong.zip`, 8 parts, vertical (ccw), DIP default
  `f5`; DIP bits: 0 cabinet (cocktail, upright), 1 flip screen, 2 bonus (50k, 30k),
  3 difficulty, 5-4 lives (6, 4, 5, 3), 7-6 coinage (1c/1c, 1c/2c, 1c/3c, 2c/1c).
- License: `LICENSE` GPL-2.0 (upstream); TV80 MIT (Hutchison); SN76489 BSD-3
  (Hagerty).

## 2. Survey (agent reading, 2026-12-16)

### Clocks

| Source         | Upstream                        | Rate at 48 MHz          |
|----------------|---------------------------------|-------------------------|
| `clk_sys`      | PLL                             | 48 MHz                  |
| CPU enable     | `clk_en #(17)` in `mcpu.v`      | 48 / 18 = 2.667 MHz     |
| pixel enable   | `clk_en #(7)` in `hvgen.v`      | 48 / 8 = 6 MHz          |
| SN76489 enable | `clk_en #(18)` in `audio.v`     | 48 / 19 = 2.526 MHz     |

All logic on `posedge clk_sys` with clock enables (`tv80s` `cen`, `sn76489_audio`
`en_clk_psg_i`): no logic-made clock, no clock-enable refactor.

### Memory map and decode (`jg_decode.v`)

- Memory: 0000-7FFF ROM, 8000-87FF RAM1, A000-A7FF RAM2, E000-E3FF video RAM
  (sprite RAM at E000-E03F, 4 x 16 bytes), E400-E7FF colour RAM.
- IO: port 0 write flip (bit 2), read p2; port 1 write SN1, read p1; port 2 write
  SN2, read DSW; port 3 unused.
- NMI: 8 `clk_sys` pulse train at the rising edge of `vb` (`hold_nmi`); no INT.
- `mcpu.v` defines `TV80_REFRESH` (R register used as a random source) before the
  `tv80s` instance; the macro is read in `tv80s.v` and `tv80_core.v`.

### Download image (index 0) and memory instances

| Image range | Part       | Instance                                 | Size       |
|-------------|------------|------------------------------------------|------------|
| 0000-7FFF   | mj00-mj03  | `cpu_rom` `ram #(15,8)`                  | 32 KB      |
| 8000-8FFF   | mj20       | `vdata` `char_rom1` `dpram #(12,8)`      | 4 KB, 2 ports |
| 9000-9FFF   | mj21       | `vdata` `char_rom2` `dpram #(12,8)`      | 4 KB, 2 ports |
| A000-A01F   | mj61       | `vdata` `palette` `ram #(5,16)`          | 32 bytes   |
| A020-A09F   | mj60 (1st 128 of 256) | `vdata` `prom` `ram #(7,8)`   | 128 bytes  |

RAMs: `cpu_ram` 2 x `ram #(11,8)`; `video.v`: `vram`, `cram` `dpram #(10,8)`, four
sprite RAMs `dpram #(4,8)`, sprite line buffer `reg [6:0] dlbuf[511:0]`.
All 8 MRA CRCs present in `~/roms/mrjong.zip` (8 files, 41248 bytes).

Each ROM is a RAM written by `ioctl_wr` during the download. On the Basys 3 the
download inputs are tied 0: without initial contents the ROMs are removed.

### Block RAM estimate (50 tiles of 36 Kb)

| Memory                    | Tiles |
|---------------------------|-------|
| program ROM 32 KB         | 8     |
| char/sprite ROMs 2 x 4 KB | 2     |
| RAM1, RAM2 2 x 2 KB       | 1     |
| vram, cram 2 x 1 KB       | 1     |
| line buffer 512 x 7       | 0.5   |
| palette, PROM, sprite RAM | LUT   |
| shell (scan doubler)      | 2-4   |
| total                     | 15-17 |

### Video (`hvgen.v`)

- 384 x 263 at 6 MHz: 15.625 kHz lines (31.25 kHz doubled), 59.4 Hz frame.
- Visible 240 x 224 (`hb` low 5-244, `vb` low 16-239); `hs` low 308-339, `vs` low
  250-252 (active low). `vcount` changes at `hcount` 383, inside `hblank`.
- Colour: 3-3-2 bits.
- Vertical game, rotated ccw by MiSTer (`screen_rotate`).

## 3. Plan

Decisions (user, 2026-12-16: "go for it": A-H as proposed).


- A. Clock: one MMCM, 100 MHz x 48 / 5 = VCO 960 MHz; `clk_out1` 48 MHz (O0 20,
  `clk_sys`), `clk_out2` 24 MHz (O1 40, `clk_vid` = 4 x 6 MHz pixel rate). Core
  dividers unchanged: rates as MiSTer. Alternative D1 M12 (VCO 1200 MHz, at the -1
  limit): not proposed.
- B. Timing: TV80 at 48 MHz without multicycle constraints. If WNS is negative,
  second step: multicycle constraints on the CPU paths (enable every 18 cycles), not a
  lower `clk_sys` (the 19-cycle sound divider has no exact half).
- C. ROM contents: core patch `mrjong_rom_init`: new parameter `INIT_FILE` (default
  empty, `$readmemh` in an `initial` block only when not empty) on `ram.v` and on
  `dpram.v`; names `mrjong_prog`, `mrjong_char1`, `mrjong_char2`, `mrjong_pal`,
  `mrjong_prom` in `cpu_rom.v` and `vdata.v`. The MiSTer build keeps the download
  (parameter empty). `dpram.v` (`altsyncram`) has a Vivado derivative
  `dpram_vivado.v` (`DERIVED`): inferred true dual-port RAM, same ports and `rden`
  output gating, `INIT_FILE`.
- D. Inputs: player 2 uses the player 1 controls (4 directions, fire); `b2` 0 (unused
  upstream). Fire on JA fire, Left Ctrl, Space. Start 1/2, coin from the shell.
  Coin2 unused (0).
- E. DIP switches: `dip = DIP_DEFAULT xor sw(7:0)`, `DIP_DEFAULT` x"F5" from the MRA
  via the `make roms` package. With `f5` bits 7-6 are 3, the MRA list gives 2c/1c:
  confirmed on hardware (user, 2026-12-16: 2 coins 1 credit).
  Amended (user, 2026-12-16): flip screen (bit 1) on with sw1 down (`FLIP_DEFAULT`
  x"02" in the wrapper), so the picture faces the way of the other vertical ports.
  The MRA default stays in the package.
- F. Video: no rotation (monitor on its side, as CrazyKong). 3-3-2 colour widened by
  the shell `expand6`. `hs`/`vs` active low into the shell, polarity as needed by the
  shell ports of the same kind.
- G. `TV80_REFRESH`: core patch `mrjong_tv80_refresh`: `ifndef`/`define` of the macro
  at the top of `tv80s.v` and `tv80_core.v`, so the R register does not depend on
  the compile order (Vivado orders the files by hierarchy). No change for the MiSTer
  build (macro already defined there; `ifndef` skips it).
- H. Fork files: `Makefile` (`SET ?= mrjong`), `basys3/build.tcl`, `basys3/LICENSE`
  (upstream `LICENSE` GPL-2.0 kept, as Bosconian), `basys3/README.md`, `Readme.md`
  Basys 3 section, `.gitignore` Basys 3 entries, `make_mrjong_roms.sh`/`.py`
  (CrazyKong/SilverLand pattern). Files touched by patches normalized to LF.

## 3a. Base port

- `machine.conf`: `CLK_MHZ=48`, `CLK2_MHZ=24`, `MMCM_D=5`, `MMCM_M=48`, `MMCM_O0=20`,
  `MMCM_O1=40`, `DERIVED=mem/dpram.v:dpram_vivado.v`, `B3_SHELL=1`; no `B3_COMMON`,
  no `NEW_SRCS`.
- Core patch `mrjong_rom_init` (C): `INIT_FILE` on `ram.v` (generate `initial
  $readmemh`) and `dpram.v` (unused there); names in `cpu_rom.v`, `vdata.v`. The four
  files normalized to LF.
- Core patch `mrjong_tv80_refresh` (G): `ifndef`/`define` before the module in
  `tv80s.v`, `tv80_core.v` (LF upstream).
- `dpram_vivado.v`: inferred true dual-port RAM, write-first, address and output
  registered (2 clocks, as `altsyncram` `outdata_reg` CLOCK0), `rden` gating;
  unconnected `wren_b`/`data_b` tied 0 by Vivado (`tri0` upstream).
- `make roms` (`make_mrjong_roms.sh`, `.py`): image 0xA120 bytes; `mrjong_prog`
  (32 KB), `_char1`, `_char2` (4 KB), `_pal` (32), `_prom` (128) `.mem`; package
  `mrjong_roms_pkg` (`DIP_DEFAULT` x"F5", `GAME`).
- Wrapper `mrjong_basys3.vhd`: `core` with `clk_sys` 48 MHz, `ioctl_*` tied 0,
  `p1 = "00" & coin & fire & D & R & L & U`, `p2 = '0' & start2 & start1 & fire &
  D & R & L & U`, `dsw = DIP_DEFAULT xor sw(7:0)`, `ce_pix` open (shell samples on
  `clk_vid`). Audio: `sound_mix(14:0)` into the shell, `AUDIO_BITS` 15 unsigned (sum
  of two unsigned 14-bit mixes; MiSTer `AUDIO_S=1` plays it positive only).
- XDC: SilverLand copy. `.xpr`: shell imports, ROM files, `rtl` (tv80 without
  `tv80n`, `sn76489_audio.vhd`, no `spram.sv`, `falling_edge.v`, `rising_edge.v`:
  not instantiated), `dpram_vivado.v`, top `mrjong_basys3`.
- Fork files: `Makefile` (`SET ?= mrjong`), `basys3/LICENSE`, `basys3/build.tcl`,
  `basys3/README.md`, `Readme.md` section and `.gitignore` entries (both normalized
  to LF).
- Checks: `make roms`, `make elab` (warnings: timescale; port width truncation of
  `ioctl_dout` and the 16-bit palette `q`, upstream), `make audit` (no finding),
  `make diffs`, `make check` passed.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | survey, spec                 | decisions A-H to confirm     |
| 2026-12-16 | decisions (user)             | A-H                          |
| 2026-12-16 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-16 | build 1 (user)               | synthesis error: literals on |
|            |                              | Verilog `core` ports (Synth  |
|            |                              | 8-2784); wrapper: typed      |
|            |                              | `dn_*` signals; elab, check  |
|            |                              | passed                       |
| 2026-12-16 | build 2, hardware (user)     | WNS 3.319, WHS 0.049; pass,  |
|            |                              | flip DIP works               |
| 2026-12-16 | sw1 default flip on (user)   | elab, check passed; not      |
|            |                              | built                        |
| 2026-12-16 | coinage default (user)       | 2c/1c confirmed (MRA list)   |
