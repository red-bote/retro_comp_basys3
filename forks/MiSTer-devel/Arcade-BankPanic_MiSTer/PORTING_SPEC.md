# BankPanic Basys 3 port: porting specification

Status: ported, hardware pass (user, 2026-12-23).
Selected from `../SURVEY.md` class A (user, 2026-12-17: "bankpanic sounds good").

## 1. Upstream

- `MiSTer-devel/Arcade-BankPanic_MiSTer`, HEAD `e262cf9e1e31163eb4e2dd634d91534e846ed43e`
  (2026-01-10). User clone at `MiSTer-devel/Arcade-BankPanic_MiSTer`; a second clone of
  the same commit, unmodified, at `MiSTer-devel/MiSTer-devel/Arcade-BankPanic_MiSTer`
  (not used; removal left to the user).
- Core: Pierco (Pierre Cornier), PCB-level Verilog (`core.v`, 74xx models, PAL
  equations 315-5074/5075), TV80 (`tv80s`, clock enable `cen`), three SN76489
  (`sn76489_audio.vhd`, enable input), `dpram.v` (Quartus `altsyncram`, 1 clock,
  output registered, `rden` gates `q`), `clk_en.v`. `dpram.v`, `clk_en.v`,
  `sn76489_audio.vhd` identical to the Chameleon upstream files (same author).
  `core.v`, `dpram.v`, `pll.v`, `sn76489_audio.vhd`, `x74138.v` and other files CRLF.
- License: GPL-2.0 (`LICENSE`); TV80 and SN76489 headers.
- MiSTer top `Arcade-BankPanic.sv`: PLL 36 MHz `clk_sys`; download index 0 (ROM
  image), index 1 (`title`: 1 = Combat Hawk, up/down controls), index 254 (DIP);
  inputs active high; `screen_rotate` (Combat Hawk vertical); audio 16 bit unsigned.
- MRAs: `BankPanic.mra` (`bankp`, horizontal, DIP default `fc`), `Combat Hawk.mra`
  (`combh`, vertical ccw, DIP default `f6`, index 1 = 01).

## 2. Survey (agent reading, 2026-12-18)

### Clocks

`clk_sys` 36 MHz. `clk_en #(13)` (2.571 MHz, TV80 `cen`, SN76489 enable) and
`clk_en #(6)` (`clk_en_514`, 5.143 MHz, pixel): registered pulses of a counter
(`cen` high for the clk_sys cycle after the counter reaches `DIV`).

Logic-made clocks in `core.v`:

| Clock        | Users                                                     |
|--------------|-----------------------------------------------------------|
| `clk_en_514` | `always @(posedge clk_en_514)`: PAL 315-5075 (`o13` CPU    |
| (pulse as a  | wait, `rf14-16`), `h0`, `phs`/`v0`, `pv4`/`vb`; `x74161`   |
| clock)       | `u1G`, `u1H` (hcount), `u2H`, `u2I` (scroll)              |
| `vclk`       | `hs & ~phs` (combinational): `x74161` `u1D`, `u1E` (vcount)|

The other processes run on `clk_sys` (several with `if (clk_en_514)`). A process
on `posedge clk_en_514` updates just after the clk_sys edge at which `cen` rises
(edge k) and samples the values after that edge; the `if (clk_en_514)` processes
update at edge k + 1.

### Memory and download image

Image (MRA index 0, 0x20220 bytes):

| Range            | Content                                  | Arrays           |
|------------------|------------------------------------------|------------------|
| 0x00000-0x0FFFF  | CPU ROM (56 KB + 8 KB zero fill)         | 4 x 16 KB        |
| 0x10000-0x13FFF  | FG tiles                                 | 2 x 8 KB         |
| 0x14000-0x1FFFF  | BG tiles                                 | 6 x 8 KB         |
| 0x20000-0x2001F  | palette PROM                             | 32 x 8           |
| 0x20020-0x2011F  | FG colour LUT PROM                       | 256 x 4          |
| 0x20120-0x2021F  | BG colour LUT PROM                       | 256 x 4          |

Block RAM estimate: CPU ROM 16 (4 x 16 KB as upstream), graphics 16, work RAM and
two VRAMs (2 KB each) 1.5, PROMs in LUTs or one tile: about 34 of 50 tiles.

### Video

Core counters (no HVGEN in the top): 320 x 264 at 5.143 MHz (36 / 7), 16.07 kHz,
60.9 Hz, 224 x 224 visible. `hs` active high (16 pixels), `vs` = `vcount[8]`
(low for 8 lines: active low), `hb`, `vb` active high. Pixel 8 bit `{b[1:0],
g[2:0], r[2:0]}` from the palette PROM, `ce_pix` = `clk_en_514`.

### Sound

Three SN76489 on `clk_en_257`, 14 bit each, summed to 16 bit unsigned.

### Controls

Bank Panic: left/right, three buttons (Fire1-3: the three doors), start 1/2,
coin 1/2, service. MAME: buttons 1-3 on Left Ctrl, Left Alt, Space.

## 3. Plan

Decisions (proposed, agent; approved, user, 2026-12-18):

- A. Sets: `bankp` (default). `combh` (Combat Hawk, vertical, up/down controls) not
  built: romset not in `ROMDIR`, and the Basys 3 build has no rotation (picture
  sideways). `make roms` keeps `SET` so it can be added later.
- B. Clocks: one MMCM, VCO 720 MHz (D 5, M 36): 36 MHz (`clk_sys`, O 20, as MiSTer)
  and 20.571 MHz (scan doubler, O 35, 4 x the 36 / 7 pixel rate).
- C. Clock enables (core patch, refactor, as NinjaKun and PenguinKunWars):
  - `clk_en` gets an output `pre` (`cnt == DIV`): the enable of edge k.
  - `posedge clk_en_514` processes on `clk_sys` with `if (pre_514)`: same update edge
    as upstream; sampled values the same as upstream where no sampled `clk_sys`
    register changes at edge k (agent analysis: those registers change at k + 1 or
    later after a pixel step, the CPU at the k + 1 edges).
  - `x74161` gets a clock-enable input `ce` (clock `clk_sys`); `u1G`, `u1H`, `u2H`,
    `u2I` on `pre_514`; `u1D`, `u1E` on the edge at which `hs` rises with `phs` low
    (the former `vclk` rise), from the `hs` next-state logic.
  - Rejected: `if (clk_en_514)` (Chameleon decision D): one clk_sys cycle later than
    upstream, against the `if (clk_en_514)` shift registers and palette register that
    sample `hcount` at edge k + 1.
- D. Verification of C: dev-only xsim (`sim/` in the metadata): upstream `core.v`
  (renamed copy) and the patched core side by side from reset, ROMs from the `make
  roms` files, compare RGB, syncs, blanks and the CPU bus each clk_sys cycle for two
  frames. Runtime measured on the first run; ask before runs over 15 minutes.
- E. ROM contents: core patch: `INIT_FILE` on `dpram.v` (Chameleon pattern), names in
  `core.v` (`bankp_cpu0-3`, `_fg1-2`, `_bg1-6`, `_pal`, `_fglut`, `_bglut`);
  `dpram_vivado.v` (Chameleon copy) as `DERIVED`. Download ports tied off.
- F. Video: core counters as is, `hoffs` 0; `hs` inverted for the shell, `vs` as is;
  RGB 3-3-2 to `expand6` per channel (6 bit from 3 or 2 bits).
- G. Inputs (active high, as the MiSTer top, `title` 0): left/right on arrows and
  JXADC stick; Fire1 on Left Ctrl, JXADC fire; Fire2 on X; Fire3 on Space (MAME
  order Ctrl, Alt, Space; the shell decoder has no Alt key, as NinjaKun decision G);
  CX78+ on sw12 (`docs/cx78-two-button.md`, rule 2026-12-14): left button Fire1,
  right button Fire2 (Fire3 on the keyboard only); start 1/2, coin 1 as the shell
  standard; coin 2, service, KW 0; player 2 on the player 1 controls.
- H. Switches: sw0-sw7 = DSW bits 0-7 `xor` the MRA default (`fc`); sw12 CX78+.
- I. Shell: `AUDIO_BITS => 16`, `AUDIO_SIGNED => false`, `SYS_MHZ => 36`,
  `LED_EXT` for the pad buttons; picture not rotated.

## 3a. Base port

- `machine.conf`: MMCM D 5, M 36, O0 20 (36 MHz), O1 35 (20.571 MHz);
  `DERIVED="dpram.v:dpram_vivado.v"`, `B3_SHELL=1`; archive SHA-256 `59d8ba43...`.
- Core patches (glob order, created in this order):
  - `bankp_clock_enables` (C): `clk_en` output `pre`; `x74161` input `ce`; in
    `core.v` the four `posedge clk_en_514` processes (`o13`/`rf*`, `h0`, `phs`/`v0`,
    `pv4`/`vb`) on `clk_sys` with `if (pre_514)`; `u1G`, `u1H`, `u2H`, `u2I` on
    `pre_514`; `u1D`, `u1E` on `vclk_pre = ~vclk & hs_next & ~phs_next` (`hs_next`
    from the 1C logic, `phs_next` from `pre_514`).
  - `bankp_rom_init` (E): `dpram.v` parameter `INIT_FILE` (Chameleon lines); file
    names on the 15 ROM and PROM instances.
- `dpram_vivado.v` (E): Chameleon copy, header reflowed.
- Wrapper `bankp_basys3.vhd` (F, G, H, I): NinjaKun CX78+ structure (IOBUF on JXADC 4,
  pad sync, `LED_EXT`); `p1`, `p2`, `p3` as the MiSTer top; typed tie-offs for the
  download ports and `hoffs`.
- `make roms`: image 0x20220 bytes; each array gets the bytes the download writes
  into it (last write wins: `cpu3` holds 0xC000-0xEFFF, the rest of the 16 KB zero);
  LUTs 4 bit; package `DIP_DEFAULT` x"FC". `combh` refused by the script.
- Checks: `make roms` (files compared with the zip members), `make elab` (warnings:
  upstream port width, unconnected SN76489 channel outputs), `make audit` (no
  findings), `make diffs`, `make check` passed. Not built.
- Decision D result: `sim/run.sh` (`bankp_equiv_tb.v`): upstream core (modules
  renamed `ref_*`) and patched core, ROM image by the download path, registers
  without a reset value set to 0 in both (xsim X otherwise). 40 frames, coin at
  frame 20, start at 30: 24661975 clk_sys cycles, 0 differing cycles (RGB, blanks,
  syncs, ce_pix, sound, CPU address, data, wr, rd, wait); picture present (84161
  non-black pixels in the last frame). Runtime about 12 min (16 s per frame).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-18 | clone (user)                 | `e262cf9`                    |
| 2026-12-18 | spec, decisions A-I          | approved (user)              |
| 2026-12-18 | base port                    | elab, check, xsim; see 3a    |
| 2026-12-23 | build, hardware (user)       | pass                         |
