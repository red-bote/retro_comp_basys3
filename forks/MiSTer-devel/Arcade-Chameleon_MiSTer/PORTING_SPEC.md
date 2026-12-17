# Chameleon Basys 3 port: porting specification

Status: ported, hardware pass (user, 2026-12-17).
Selected outside the shortlist of `../SURVEY.md` (user, 2026-12-17: clone after the
agent recommendation; the recommendation did not include the frame buffer of the
MiSTer top, section 2).

## 1. Upstream

- `MiSTer-devel/Arcade-Chameleon_MiSTer`, HEAD `0476befe1fe73872255b49981740e03426bf83a4`
  (2025-12-09), user clone `MiSTer-devel/Arcade-Chameleon_MiSTer` (branch `master`).
- Core: Pierco, Verilog, "a beta port" (`Readme.md`: "fix joysticks, they are weird
  for now"). `files.qip`: `t65` (Verilog T65), `clk_en.v`, `core.v`, `dpram.v`,
  `gfx.v`, `ram.v` (not instantiated), `spram.sv` (Quartus `altsyncram`, 128 x 8 /
  32 x 32 mixed width), `video.v`, `sn76489_audio.vhd`.
- Line endings: CRLF in `core.v`, `dpram.v`, `ram.v`, `sn76489_audio.vhd`,
  `Readme.md`, `.gitignore`, `files.qip`, the MRA, the top; LF in `gfx.v`, `video.v`,
  `clk_en.v`, `spram.sv`, `t65/*`.
- MiSTer top `Arcade-Chameleon.sv`: PLL 42 MHz `clk_sys`; `video` on `clk_vid`, a
  `clk_en #(7)` pulse used as a clock (5.25 MHz); a double-buffered frame buffer
  `reg [7:0] vram[256*256*2:0]` written on `color_ready` at `{vv, hh}`, buffers
  swapped on `posedge frame` (logic-made clock), read at `{vcount, hcount}` while
  `VGA_DE`; DIP `p1 = sw[0]`, `p2 = {startA, startB, ~coinA, ~coinB, sw[1][3:0]}`;
  `j1/j2 = {3'b0, button, left, right, down, up}` (joystick bits 5, 2, 3, 1, 0);
  audio `sound1` music (left), `sound2` effects (right), 11 bit signed, OSD mute.
- MRA `releases/Chameleon.mra`: `chameleo.zip`, 17 parts (11 files), horizontal,
  DIP default `00,00`; switches: bit 0 cabinet, 3-1 coin A, 5-4 lives (3, ?, inf, 5),
  6 coin B, 7 warm-up instructions, 8 warm-up, 9 warm-up language, 11 demo sounds.
- License: `LICENSE` GPL-2.0; T65 and SN76489 (BSD-3) headers.

## 2. Survey (agent reading, 2026-12-17)

### Clocks

| Source        | Upstream                          | Rate at 42 MHz         |
|---------------|-----------------------------------|------------------------|
| `clk_sys`     | PLL                               | 42 MHz                 |
| main CPU      | `clk_en #(56)` (t65 `Enable`)     | 0.737 MHz              |
| audio CPU     | `clk_en #(69)`                    | 0.6 MHz                |
| SN76489       | `clk_en #(11)`                    | 3.5 MHz                |
| pixel (top)   | `clk_en #(7)`, used as a clock    | 5.25 MHz               |

Logic-made clocks: `core.v` `always @(posedge clk_en_7)` (main CPU NMI on coin) and
`posedge clk_en_6` (audio CPU IRQ on the sound latch); in the top `video` on
`clk_vid` and the buffer swap on `posedge frame`. The renderer `gfx` runs on
`clk_sys` free, not tied to the video timing.

### Rendering

`gfx` draws a whole 256 x 256 frame into the frame buffer (background, then 32
sprites over it) and pulses `frame`; it takes about 20 ms (agent estimate: 65536
pixels at 12 clocks, plus sprites), the display frame about 17.5 ms (336 x 273
pixels at 5.25 MHz). Display: `hb` low `hcount` 1-255, `vb` low lines 16-238: 256
x 224 visible; `hs` 271-294, `vs` 249-251 (active low); line 64 us (15.6 kHz), frame
57.2 Hz. A single buffer would show the background pass erasing sprites (flicker) and
tearing: the double buffer is required.

### Memory instances (`dpram`: altsyncram, address and output registered, 2 clocks;
`rden` gates `q`)

| Instance       | Size                    | Image range | Contents                  |
|----------------|-------------------------|-------------|---------------------------|
| `mcpu_rom`     | 64 KB (16 bit)          | 0000-7FFF   | at ROM 4000-BFFF (32 KB); |
|                |                         |             | 0000-3FFF zero, read by   |
|                |                         |             | the CPU at 2000-3FFF      |
| `acpu_rom1-3`  | 3 x 4 KB                | 8000-AFFF   | chamel3, 2, 1             |
| `gfx_rom1/2`   | 2 x 8 KB                | B000-EFFF   | chamel8, 9 (2 KB halves   |
|                |                         |             | reordered by the MRA)     |
| `col_rom`      | 64 bytes                | F000-F03F   | chambprm, chamaprm        |
| `mcpu_ram`     | 4 KB, 2 ports           |             |                           |
| `acpu_ram`     | 512 bytes               |             |                           |
| `mcpu_spr_ram` | 128 x 8 / 32 x 32       |             | `spram.sv`                |

All 17 MRA parts present in `~/roms/chameleo.zip` (CRC check).

### Block RAM budget (50 tiles of 36 Kb; shell about 1, from Pleiads)

| Item                                   | Tiles   |
|----------------------------------------|---------|
| frame buffer, 2 x 256 x 256 x 8 (top)  | 32      |
| frame buffer, 2 x 256 x 224 x 8        | 28      |
| `mcpu_rom` 64 KB as upstream           | 16      |
| `mcpu_rom` as 32 KB                    | 8       |
| acpu ROMs, gfx ROMs                    | 3 + 4   |
| RAMs                                   | 1.5     |
| shell                                  | 1       |

- As upstream (32 + 16 + 9.5): 57.5, does not fit.
- Visible lines only and 32 KB program ROM (28 + 8 + 9.5): 45.5, fits with 4.5
  tiles margin.
- Single buffer (14 + 8 + 9.5): 31.5, fits; flicker and tearing (above).

## 3. Plan

Decisions (user, 2026-12-17: "go ahead with the two visible-line buffers and 32 KB
ROM": A-H as proposed).


- A. Clock: one MMCM, 100 MHz x 10.5 = VCO 1050 MHz; 42 MHz (O 25, `clk_sys`) and
  21 MHz (O 50, `clk_vid` = 4 x 5.25 MHz). Exact, rates as MiSTer.
- B. Frame buffer: new Basys 3 source `chameleo_fb.v` (`NEW_SRCS`): two buffers of
  256 x 224 x 8 (rows 16-239, the visible lines), written on `color_ready` at `{vv,
  hh}` (rows outside 16-239 dropped), swapped at the rising edge of `frame` detected
  on `clk_sys`, read at `{vcount, hcount}` in the display. 28 tiles. The `video`
  module runs on `clk_sys` with the `clk_en #(7)` pulse as an enable (Basys 3 copy
  or instance in the wrapper; no core file changed).
- C. Program ROM 32 KB: core patch `chameleo_mcpu_rom`: `mcpu_rom` 15 bit, CPU
  address minus 0x4000, data 0 for CPU addresses 2000-3FFF (as the zero contents
  upstream). Saves 8 tiles; without it the port does not fit with B.
- D. Clock enables: core patch `chameleo_clock_enables`: the two `posedge clk_en_7`
  / `clk_en_6` processes on `clk_sys` with `if (clk_en_7)` / `if (clk_en_6)`.
- E. ROM contents: core patch `chameleo_rom_init`: `INIT_FILE` on `dpram.v` (Mr.
  Jong pattern), names in `core.v`; Vivado copies `dpram_vivado.v` (Mr. Jong copy)
  and `spram_vivado.v` (mixed width 128 x 8 / 32 x 32, inferred) as `DERIVED`.
- F. Inputs: as the MiSTer top: up/down/left/right, button (Left Ctrl, Space, JA
  fire); start 1/2, coin A; coin B unused. Player 2 (`j2`) uses the player 1
  controls. The upstream README notes the joysticks as "weird": kept, checked on
  hardware.
- G. DIP switches: sw0-7 = `p1` (MRA byte 0), sw8-11 = `p2[3:0]` (MRA byte 1, bits
  8-11), default 00,00 (all down). Audio: `sound1 + sound2` mixed to one 12-bit
  signed channel.
- H. Fork files: `Makefile` (`SET ?= chameleo`), `basys3/LICENSE` (upstream GPL-2.0
  kept), `basys3/README.md`, `Readme.md` section, `.gitignore` (LF),
  `basys3/build.tcl`, `make_chameleo_roms.sh`/`.py`. Video: horizontal, no rotation;
  3-3-2 by `expand6`.

## 3a. Base port

- `machine.conf`: `CLK_MHZ=42` (O0 25), `CLK2_MHZ=21` (O1 50), `MMCM_D=1`,
  `MMCM_M=10.5` (`CLKFBOUT_MULT_F` 10.500 in the generated clock wizard),
  `DERIVED="dpram.v:dpram_vivado.v spram.sv:spram_vivado.v video.v:video_vivado.v"`,
  `NEW_SRCS="chameleo_fb.v"`, `B3_SHELL=1`.
- Core patches on `core.v`, written in this order (glob order; later patches are
  based on the earlier ones; `core.v`, `dpram.v` normalized to LF):
  - `chameleo_clock_enables` (D): `always @(posedge clk_sys) if (clk_en_7)` /
    `if (clk_en_6)`.
  - `chameleo_mcpu_rom` (C): `dpram #(15,8)`, address `{A15, bt14, A13:0} - 4000`
    (15 bit), download from 0; `rden_a` low for 0000-3FFF (zero upstream).
  - `chameleo_rom_init` (E): `INIT_FILE` on `dpram.v`; names `chameleo_mcpu`,
    `_acpu1-3`, `_gfx1`, `_gfx2`, `_col`.
- `dpram_vivado.v`: Mr. Jong copy (same module). `spram_vivado.v`: byte array
  128 x 8, port b `{4k+3 ... 4k}`, two clocks, port b write not implemented (unused).
  `video_vivado.v`: `rtl/video.v` with `ce`.
- `chameleo_fb.v` (B): 28 banks of 4096 x 8 (`ram_style` block), linear address
  `buffer x 57344 + (row - 16) x 256 + column`, bank = address bits 16-12; write on
  `color_ready` for rows 16-239; swap at the rising edge of `frame` on `clk_sys`;
  read two clocks, syncs and blanks delayed by two clocks.
- Wrapper `chameleo_basys3.vhd` (Mr. Jong derived): `clk_en` (DIV 7) pixel enable,
  `video`, `chameleo_fb`, core `vs` from the undelayed video `vs`; inputs `j1 = j2 =
  "000" & button & L & R & D & U`, button = fire or start 2, `p2 = button & start1 &
  not coin & '1' & dip1`; `p1 = DIP0_DEFAULT xor sw(7:0)`, `dip1 = DIP1_DEFAULT(3:0)
  xor sw(11:8)`; audio `sound1 + sound2` 12 bit signed; typed signals on the Verilog
  ports (Mr. Jong lesson).
- `make roms`: part `offset`/`length` support (gfx halves reordered by the MRA,
  checked against `chamel8.bin`); `mcpu` = chamel4-7 (32 KB, checked); package
  `DIP0_DEFAULT`, `DIP1_DEFAULT`.
- `.xpr`: `t65_pack.v` left out (compilation-unit parameters, copied into each T65
  module); `ram.v` not instantiated.
- Checks: `make roms`, `make elab` (first run: `clk_en` of this core has no `clk`
  output, wrapper fixed), `make audit` (no finding), `make diffs`, `make check`
  passed. Block RAM, LUT figures and timing come with the first build: the frame
  buffer banking (28 tiles) is checked in the utilization report.

## 3b. Build 1 and hardware test

- Build 1 (user, 07:51): WNS 12.686 ns, WHS 0.049 ns; 2275 LUT, 46.5 block RAM tiles
  of 50 (estimate 45.5, section 2), `metrics.csv`.
- Hardware (user, 2026-12-17): "input axes on both keyboard and stick are reversed".
  Cause (agent): the wrapper took `j1` as `{button, left, right, down, up}` in the
  shell bit order (0 up, 1 down, 2 left, 3 right); the MiSTer top's joystick bits are
  0 right, 1 left, 2 down, 3 up, so `j1` is `{button, down, up, left, right}`. Fixed
  in the wrapper (`joy_BBBBFRLDU(1), (0), (2), (3)`); elab, check passed.
- Build 2 (user, 08:11): WNS 12.626 ns, WHS 0.056 ns, 46.5 block RAM tiles. Hardware
  (user, 2026-12-17): "all four directions now match on both the keyboard and the
  stick, this one is ready to ship".

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-17 | survey, spec                 | frame buffer finding;        |
|            |                              | decisions A-H to confirm     |
| 2026-12-17 | decisions (user)             | A-H (B, C as proposed)       |
| 2026-12-17 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-17 | build 1, hardware (user)     | timing met, 46.5 BRAM; axes  |
|            |                              | swapped; wrapper fixed       |
| 2026-12-17 | build 2, hardware (user)     | timing met; pass             |
