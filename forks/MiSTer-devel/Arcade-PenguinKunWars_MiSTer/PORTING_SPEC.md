# PenguinKunWars Basys 3 port: porting specification

Status: hardware pass (user, 2026-12-17).
Selected outside the shortlist of `../SURVEY.md` (user, 2026-12-17: "ready for the
next port", agent recommendation: UPL family of NinjaKun).

## 1. Upstream

- `MiSTer-devel/Arcade-PenguinKunWars_MiSTer`, HEAD
  `80bd097b3ba6c5a4b49d7cdfe93c8d9e9bb8917e` (2025-07-23). User clone nested at
  `MiSTer-devel/MiSTer-devel/`; moved by the agent to
  `MiSTer-devel/Arcade-PenguinKunWars_MiSTer` (2026-12-17, as NinjaKun).
- Core: "FPGA Penguin-Kun Wars" by MiSTer-X (2012, 2020). Verilog, T80 0242 (`T80s`,
  files identical to the NinjaKun copy), YM2149 modified by MiSTer-X
  (`YM2149_linmix_sep_mod.vhd`, entity `YM2149m`: register writes on a second clock
  `ACLK`), `DPRAM1024.v` (Quartus `altsyncram`, sprite line buffer). Files LF except
  the `.qsf` (CRLF). No `.gitignore` entries for a Basys 3 build.
- License: GPL-2.0 (`LICENSE`); T80 and YM2149 headers.
- MiSTer top `Arcade-PenguinKunWars.sv`: `clk_48M` (PLL) to the core `clk48M` and
  `clk_sys`; `PKWARS_HVGEN` (in `rtl/`) on the core's `PCLK` with menu offsets;
  `EXCITE` from the menu (CPU clock doubled); DIP byte from index 254; inputs active
  low; audio 16 bit unsigned, mono.

## 2. Survey (agent reading, 2026-12-17)

### Clocks

`PKWARS_CLKGEN`: 4-bit `CLKDIV` on `MCLK` (48 MHz). Derived clocks and their users:

| Clock      | Source             | Users (edge)                                        |
|------------|--------------------|-----------------------------------------------------|
| `VCLKx4`   | `CLKDIV[0]`, 24 MHz| sprite engine, line buffer read (rise); ROM `PHASE`  |
|            |                    | (fall); line buffer write (fall)                    |
| `VRAMCL`   | `~VCLKx4`          | BG VRAM and sprite RAM video ports (rise)            |
| `VCLK`     | `CLKDIV[2]`, 6 MHz | BG scanline, sprite output, palette ROM (rise)      |
| `PCLK`     | `~VCLK`            | HVGEN in the MiSTer top (rise)                      |
| `CLK6M`    | `CLKDIV[2]`        | `CPUCLx2` with `EXCITE` off                          |
| `CLK12M`   | `CLKDIV[1]`        | `CPUCLx2` with `EXCITE` on                           |
| `CLK3M`    | `CLKDIV[3]`        | `PSGCL` toggle (rise): PSG clock 1.5 MHz             |
| `CPUCLx2`  | 6 or 12 MHz        | work RAM, VRAM CPU ports, PSG `ACLK`, sprite DMA     |
|            |                    | (rise and fall)                                     |
| `CPUCL`    | toggle on `CPUCLx2`| IRQ logic (rise), T80s (`CLK_n = ~CPUCL`: fall)      |
| `clk48M`   | master             | ROM reads (rise); ROM data latch, `sd` (fall)        |

### Memory and download image

Download image (MRA index 0, 104 KB, MAME region order):

| Range            | Content                        | Core array                   |
|------------------|--------------------------------|------------------------------|
| 0x00000-0x0FFFF  | gfx (pkwar.01y-04y, 4 x 16 KB)  | `CHR0-3`, 4 x 16 KB, address |
|                  |                                | `{a[15:14], a[12:0], a[13]}`  |
| 0x10000-0x17FFF  | program (pkwar.01r, 02r)       | `PRG0` 32 KB                 |
| 0x18000-0x19FFF  | program (pkwar.03r, at 0xE000) | `PRG1` 8 KB                  |
| 0x1A000-0x1A01F  | palette PROM (pkwar.col)       | `PAL` 32 bytes               |

Block RAM estimate: CHR 16, PRG 10, RAMs (work 2 KB, BG VRAM 2 x 1 KB, sprite RAM
2 x 2 KB, line buffer 1 KB) about 4, palette in LUTs: about 30 of 50 tiles. All
graphics arrays are filled (no trimming as in NinjaKun). Region order checked with
`pkunwar.zip` (user, 2026-12-17): image 0x10000-0x17FFF equals pkwar.01r + 02r, palette
equals pkwar.col (agent check after `make roms`).

### Video

`PKWARS_HVGEN`: 384 x 261 at 6 MHz, 15.625 kHz, 59.9 Hz, 256 x 192 visible (blanks
from the counters), syncs active low at its outputs (inverted for `arcade_video`).
Pixel 12 bit `{b, g, r}` from the palette byte (`PKWARS_VIDEO`). Horizontal.

### Sound

Two `YM2149m`: `CLK` = `PSGCL` (1.5 MHz), `ACLK` = `CPUCLx2` (register writes);
outputs `O_AUDIO`/`O_CHAN` latched per channel on the falling `PSGCL` edge; sum 13 bit
to `SND[15:4]`, unsigned. PSG ports: inputs (`CTR1` with VBLANK, `CTR2`), DIP byte.

### Controls

Left, right, one button (throw), start 1/2, coin. No up/down, no second button: the
CX78+ rule (`docs/cx78-two-button.md`) does not apply.

## 3. Plan

Decisions (user, 2026-12-17: "approved": A-I as proposed).

- A. Set: `pkunwar` only (one MRA). `make roms`: MRA image by CRC, `.mem` per ROM
  array, package `pkunwar_roms_pkg` (`DIP_DEFAULT` x"FB"). `ROMSET=pkunwar.zip`.
- B. Clocks: one MMCM as NinjaKun (VCO 960 MHz, D 5, M 48): 48 MHz (`clk48M`, O 20)
  and 24 MHz (scan doubler, O 40).
- C. Clock enables (core patch, refactor as NinjaKun, favored for maintainability):
  `CLKGEN` keeps `CLKDIV` and adds one enable per derived edge; every process on a
  derived clock runs on `clk48M` with its enable; `CPUCL` stays a register (its
  toggle on the `CPUCLx2` enable), the CPU and IRQ logic run on the `CPUCL` edge
  enables; `Z80IP` uses `T80se` (`CLKEN`; `rtl/T80/T80se.vhd` created as the NinjaKun
  copy, `T80.qip` line added); `YM2149m` gets an `ACLK` enable input `ACE` (default 1)
  for its register-write processes and runs `CLK`, `ACLK` on `clk48M`
  (`ENA` = PSG enable); the ROM data latch and `sd` stay on the falling edge of
  `clk48M` as upstream (half-cycle path, 10.4 ns: no change of the fetch order).
  `EXCITE` keeps both CPU rates.
- D. Line buffer: `DPRAM1024.v` (`altsyncram`) replaced on the Basys 3 by a new file
  `pkunwar_dpram1024.v` (inferred, same module name, ports and latency, enables
  added); the Quartus file stays for MiSTer and is left out of the `.xpr`.
- E. ROM contents: `INIT_FILE` parameter on `DLROM` (empty: MiSTer download kept); a
  parameter `ROMINIT` (default 0) from `FPGA_PKWARS` names the files. Download ports
  tied off on the Basys 3.
- F. Video: `PKWARS_HVGEN` copied into a new Basys 3 file with a pixel enable (as
  NinjaKun), offsets 0; syncs active low into the shell; RGB 4-4-4 to `expand6`.
- G. Inputs (active low, as the MiSTer top): left/right on arrows and JXADC stick;
  throw on Left Ctrl, JXADC fire or Space (MAME button 1 on Ctrl); start 1/2, coin
  as the shell standard; player 2 on the player 1 controls (as the MiSTer top with
  one joystick).
- H. Switches: sw0-sw7 = DSW bits 0-7 `xor` the MRA default (FB); sw8 up = Excite
  mode (CPU clock doubled, MiSTer menu option), down = off (default).
- I. Shell: `AUDIO_BITS => 16`, `AUDIO_SIGNED => false`, `SYS_MHZ => 48`, `clk_vid`
  24 MHz; picture not rotated.

## 3a. Base port

- `machine.conf`: NinjaKun clock values, `DERIVED="DPRAM1024.v:pkunwar_dpram1024.v"`,
  `NEW_SRCS="pkunwar_hvgen.v"`, `B3_SHELL=1`; archive SHA-256 `2f235612...`.
- Core patches (glob order, created in this order):
  - `pkunwar_clock_enables` (C): `CLKGEN` enables `CE_X4` (`CLKDIV[0]` 0), `CE_X4N`
    (1), `CE_V` (`CLKDIV[2:0]` 3), `CE_VN` (7), `CE_12` (`CLKDIV[1:0]` 1), `CE_12N`
    (3), `CE_3` (`CLKDIV` 7). `CPUCLx2` rise/fall enables by `EXCITE`; `CPUCL`
    register toggled on the rise enable, CPU on its fall (`T80se`), IRQ on its rise.
    Work RAM, VRAM CPU ports, sprite DMA on `CPUCLx2` enables (`~DMACL` ports on the
    fall). `PSGCL` toggled on `CE_3`; `YM2149m` `CLK`, `ACLK` on clk48M, `ENA` = PSG
    rise, new port `ACE` (default 1) = `CPUCLx2` rise for `p_waddr`, `p_wdata` (in
    place of `ENA` there); channel latch on the PSG fall. Video: BG, sprite output on
    `CE_V`; sprite engine on `CE_X4`; ROM `PHASE` on `CE_X4N`; palette ROM read on
    `CE_V`; VRAM video ports on `CE_X4N`. Clock-enable inputs added to `DLROM` (read),
    `DPRAM800/400`, `VDPRAM400x2`. Line buffer: both `DPRAM1024` clocks clk48M, writes
    gated (port a clear on `CE_X4`, port b on `CE_X4N`), port a read every cycle
    (agent analysis in the `PKWARS_SPRITE.v` comment: same value at the `CE_V` use).
    ROM data latch and `sd` on the falling clk48M edge as upstream. `T80.qip`:
    `T80se.vhd`.
  - `pkunwar_rom_init` (E): `DLROM` `INIT_FILE` and `AW`, `DW` defaults, `ROMINIT`
    from `FPGA_PKWARS` (`pkunwar_chr0-3`, `_prg0/1`, `_pal`).
  - `pkunwar_t80se`: creation of `rtl/T80/T80se.vhd` (NinjaKun copy).
- `pkunwar_dpram1024.v` (D): `DPRAM1024` inferred, address and output registered,
  new data on a same-port write.
- `pkunwar_hvgen.v` (F): `PKWARS_HVGEN` with the enable made from the `PCLK` level (as
  NinjaKun); offsets from the wrapper, 0.
- Wrapper `pkunwar_basys3.vhd`: `ROMINIT => 1`; `CTR1`, `CTR2` as the MiSTer top; DSW
  `xor` sw0-7; `EXCITE` = sw8; typed tie-offs for the download and offsets.
- `make roms`: image 0x1A020 bytes; graphics arrays by `(a[0] << 1) | a[13]`, address
  `{a[15:14], a[12:1]}`; package `DIP_DEFAULT` x"FB".
- Checks: `make roms`, `make elab` (warnings: upstream address width truncations),
  `make audit` (no findings), `make diffs`, `make check` passed. Not built.

## 3b. Build 1 and hardware result (user, 2026-12-17)

- Build 1 (`make metrics`): WNS 3.018 ns, WHS 0.046 ns; 2444 LUT, 1487 FF, 40 LUTRAM, 30 BRAM
  (estimate about 30), 1 DSP.
- Hardware: "Looks good" (user, 2026-12-17), recorded as a pass. Excite mode (sw8)
  coverage not stated.
- Fork branch at the build: `main` (README names `Port-to-Basys-3`).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-17 | clone (user), moved (agent)  | `80bd097`                    |
| 2026-12-17 | spec, decisions A-I          | approved (user)              |
| 2026-12-17 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-17 | build 1, hardware (user)     | pass; 30 BRAM                |
