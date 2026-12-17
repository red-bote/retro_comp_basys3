# NinjaKun Basys 3 port: porting specification

Status: hardware pass, all three sets (user, 2026-12-17).
Selected outside the shortlist of `../SURVEY.md` (user, 2026-12-17: "ninjakun sounds
good", agent alternative after RiverPatrol).

## 1. Upstream

- `MiSTer-devel/Arcade-NinjaKun_MiSTer`, HEAD `e63fce74e051019bea27f3d4145aeedefe574768`
  (2025-12-09). User clone at `MiSTer-devel/MiSTer-devel/Arcade-NinjaKun_MiSTer`
  (nested; the fork tools expect `MiSTer-devel/Arcade-NinjaKun_MiSTer`: to be moved by
  the user before the port).
- Core: "FPGA NinjaKun" by MiSTer-X (2011, 2019), Raiders5 and Nova 2001 added from
  MiST (Mike S). Verilog, T80 0242 (`T80s`), YM2149 (MikeJ, `YM2149_linmix_sep.vhd`),
  `dpram.vhd` (inferred, sprite line buffer). `hiscore.v`, `pause.v` used by the MiSTer
  top only; `ninjakun_romarb.v` not in `files.qip`. Files LF except `rtl/pll.v`,
  `.gitignore` (CRLF). `` `include "rtl/defs.v" `` (hardware type defines) in four
  files: path relative to the project root.
- License: GPL-3.0 (`LICENSE`); T80 and YM2149 headers.
- MiSTer top `Arcade-NinjaKun.sv`: `clk_48M` (PLL) to the core `MCLK`; `clk_sys` =
  the core's `CLK24M` output (a divided clock); `HVGEN` (video counters, syncs, blanks)
  on the core's `PCLK`; `hwtype` from download index 1; DIP bytes from index 254;
  Nova 2001 palette from the image at 0x18000 (32 bytes, `PALWR` into the palette RAM
  port b); inputs per `hwtype` (active low); audio 16 bit unsigned, mono; hiscore and
  pause modules.

## 2. Survey (agent reading, 2026-12-17)

### Clocks

All core clocks are made in logic from `MCLK` (48 MHz) by `NINJAKUN_CLKGEN`
(`CLKDIV`, 4-bit counter):

| Clock          | Source                       | Rate   | Users                              |
|----------------|------------------------------|--------|------------------------------------|
| `MCLK`         | input                        | 48 MHz | `CLKDIV` only                      |
| `CLK24M`/`SHCLK`/`VCLKx4` | `CLKDIV[0]`       | 24 MHz | CPU ROMs, shared RAM, CPU mux,     |
|                |                              |        | inputs, VRAM/sprite RAM CPU ports, |
|                |                              |        | PSG (with `ENA`), sprite engine,   |
|                |                              |        | line buffer, scroll registers      |
| `VRAMCL`       | `~CLKDIV[0]`                 | 24 MHz | VRAM/sprite RAM video ports,       |
|                |                              |        | sprite ROM (`~VCLKx4`)             |
| `VCLK`         | `CLKDIV[2]`                  | 6 MHz  | FG/BG scanline, palette port b     |
| `PCLK`         | `~CLKDIV[2]`                 | 6 MHz  | FG/BG ROMs (`~VCLK`), MiSTer HVGEN |
| `CLK3M`        | `CLKDIV[3]`                  | 3 MHz  | IRQ generator                      |
| `CP0CL`/`CP1CL`| registers on negedge `SHCLK` | 3 MHz  | the two `T80s` (`CLK_n = ~CPxCL`), |
|                | (`PHASE` 0-2, 4-6)           |        | interleaved on one shared bus      |
| `ROMCL`        | MiSTer `clk_sys`             | 24 MHz | ROM download ports                 |

Each derived edge is one `CLKDIV` value at a `MCLK` edge (agent reading): posedge
`SHCLK` = `CLKDIV[0]` 0 before the edge, posedge `VRAMCL` = 1; posedge `VCLK` =
`CLKDIV[2:0]` 011; posedge `PCLK` = 111; posedge `CLK3M` = `CLKDIV[3:0]` 0111; the
CPU clock edges follow `PHASE` on the `VRAMCL` edges.

### Memory and download image

- Image (`releases/rommap.txt`, `rtl/roms.v`): 0x00000 GFX1 (FG and sprites, 32 KB),
  0x08000 GFX2 (BG, 32 KB), 0x10000 CPU0 (32 KB), 0x18000 CPU1 (32 KB).
- `NJFGROM`, `NJBGROM`: four `DLROM #(14,8)` each (16 KB arrays, 8 KB written per
  array: the write address bit 15 is the region bit). `NJFGROM` is instanced twice
  (`sprom` on `~VCLKx4`, `fgrom` on `~VCLK`), the same contents. Read address bit 13:
  FG 0; BG the written half (1 for Ninjakun); sprites `PTNO[8]` (Raiders5 only, the
  unwritten half reads 0 on MiSTer).
- `NJC0ROM`, `NJC1ROM`: `DLROM #(15,8)`, 32 KB each.
- RAMs: shared RAM 2 KB, FG VRAM 2 x 1 KB, BG VRAM 2 x 1 KB, sprite RAM 2 KB, palette
  512 B, sprite line buffer 1 KB.
- MRAs (MAME 0.220), all parts found by CRC in the local `~/roms` (agent check):

| Set        | Zip            | `hwtype` | Image   | DIP default | Notes                      |
|------------|----------------|----------|---------|-------------|----------------------------|
| `ninjakun` | `ninjakun.zip` | 0        | 0x20000 | FC,C7       | CPU1 = own 8 KB + CPU0     |
|            |                |          |         |             | parts 2-4                  |
| `raiders5` | `raiders5.zip` | 1        | 0x20000 | FE,F7       | 16 KB parts, repeats       |
| `nova2001` | `nova2001.zip` | 2        | 0x18020 | FE,F7       | GFX2 = GFX1; no CPU1;      |
|            |                |          |         |             | palette PROM 32 B          |

- Block RAM estimate (agent): ROMs as upstream 5 x 32 KB = 40 tiles (with the 64 KB
  arrays trimmed to 32 KB); RAMs about 4; shell 1-2: 45-46 of 50. With one graphics
  ROM shared by FG and sprites (two read ports, decision D): 37-38.

### Video

`HVGEN` (MiSTer top): `hcnt` 0-342, 471-511 (384 pixels at 6 MHz: 15.625 kHz), `vcnt`
0-242, 492-511 (263 lines: 59.4 Hz); visible 256 x 192 (`hcnt` 16-272, `vcnt` 16-207);
syncs active low at its outputs (`HSYN`, `VSYN` low in the sync; the MiSTer top
inverts them for `arcade_video`). Pixel: 8-bit palette
data to 4-4-4 (`{oPIX[7:6],oPIX[1:0]}`, ...). Horizontal games.

### Sound

Two YM2149 on `SHCLK` with `ENA` (6 MHz Ninjakun/Raiders5, 4 MHz Nova 2001), six
channels summed: 12 bit, `SNDOUT = {SND, SND[3:0]}` 16 bit unsigned.

## 3. Plan

Decisions (user, 2026-12-17: "Approved": A-J as proposed, with the note under G).


- A. Sets: `ninjakun` (default, built first); `nova2001` and `raiders5` from the same
  build by `SET` (ROM files and package differ only), generated, built on request.
  `make roms`: MRA image by CRC, `.mem` per ROM instance, package `ninjakun_roms_pkg`
  (`HWTYPE`, `DIP1_DEFAULT`, `DIP2_DEFAULT`, `GAME`). `ROMSET=ninjakun.zip`.
- B. Clocks: one MMCM, VCO 960 MHz (D 5, M 48): 48 MHz (`MCLK`, O 20) and 24 MHz
  (scan doubler, 4 x the 6 MHz pixel rate, O 40), as Mr. Jong.
- C. Clock enables (core patch, refactor favored for maintainability): `CLKGEN` keeps
  `CLKDIV` on `MCLK` and gives one enable per derived edge (section 2); every process
  on a derived clock runs on `MCLK` with its enable; `Z80IP` uses `T80se` with
  `CLKEN` (`files.qip`: `T80se.vhd` added); ROM and RAM modules get a clock enable
  input. Same edge order as upstream (each register samples the values from before
  the `MCLK` edge, as the derived clocks did). Large patch (about 10 files).
- D. Graphics ROMs: arrays trimmed to the written 8 KB each (13-bit address, data 0
  when the read address bit 13 is not the written half, as upstream); FG and sprites
  read one `NJFGROM` through two ports (new Basys 3 module, saves 8 tiles). Alternative:
  two copies as upstream (about 46 tiles, little margin).
- E. ROM contents: `INIT_FILE` parameter on `DLROM` (empty: MiSTer download kept);
  palette RAM `INIT_FILE` for the Nova 2001 PROM (first 32 bytes; the download write
  path stays for MiSTer). Download ports tied off on the Basys 3.
- F. Video: `HVGEN` copied from the MiSTer top into a new Basys 3 file with a pixel
  enable; core `PH`, `PV` from it; syncs inverted to active low for the shell; 8-bit
  pixel to 4-4-4 as the MiSTer top, then `expand6`.
- G. Inputs (active low into the core, per `HWTYPE` as the MiSTer top): move on
  arrows and JA stick; shot on Space or JA fire; jump on Left Ctrl or X; Ninjakun only:
  stick up also jumps (2-way game, the core reads no up; JA has one fire button);
  coin, start 1/2 as the shell standard; player 2 on the player 1 controls; service
  off; cabinet from the DIP byte.
  - Note (user, 2026-12-17): MAME has player button 1 on Ctrl and button 2 on Alt.
    The shell keyboard decoder (`kbd_joystick.vhd`, third-party, byte-identical in
    all forks) has no Alt key (Left Ctrl, X, Space only); the mapping above stays.
    MAME order on Ctrl/Alt needs an Alt key in the shared decoder (shell change, all
    forks): not in this port.
- H. DIP switches: sw0-sw7 = DSW1 bits 0-7, sw8-sw12 = DSW2 bits 0-4, each `xor` the
  MRA default; DSW2 bits 5-7 fixed at the default (Ninjakun: free play, infinite lives
  not switchable). Nova 2001: DSW2 bit 7 = service off, as the MiSTer top.
- I. Not ported: hiscore save (`hiscore.v`), pause (`pause.v`); core `hs_*`, `pause`
  inputs tied 0.
- J. Shell: `AUDIO_BITS => 16`, `AUDIO_SIGNED => false`, `SYS_MHZ => 48`, `clk_vid`
  24 MHz; RGB 4-4-4 widened to 6 bit; picture not rotated.

## 3a. Base port

- Clone moved by the agent to `MiSTer-devel/Arcade-NinjaKun_MiSTer` (2026-12-17).
- `machine.conf`: Mr. Jong clock values (`CLK_MHZ=48`, `CLK2_MHZ=24`, D 5, M 48, O0 20,
  O1 40), `NEW_SRCS="ninjakun_hvgen.v"`, `B3_SHELL=1`; archive SHA-256 `86d544df...`.
- Core patches (glob order, created in this order):
  - `ninjakun_clock_enables` (C): `CLKGEN` enables `CE_SH` (`CLKDIV[0]` 0),
    `CE_SHN` (1), `CE_V` (`CLKDIV[2:0]` 3), `CE_VN` (7), `CE_3M` (`CLKDIV` 7); the
    divided clocks kept as outputs for the MiSTer top. CPU mux: `PHASE` on `CE_SHN`,
    CPU enables `CE_SHN & PHASE == 2 / 6` (the former `CPxCL` falling edges);
    `Z80IP` on `T80se` (`CLK_n = MCLK`, `CLKEN`). Clock enable inputs on `DLROM`
    (read port), `DPRAM800/400/200`, `VDPRAM400x2`, `dpram.vhd` (`en_a`, `en_b`,
    default 1), inputs, IRQ generator, PSG (`ENA & CE`), scroll registers, FG/BG
    scanline, sprite engine and line buffer (`VCLK` level kept as data). FG VRAM
    hiscore port on `CE_SH` (was the clock mux `hs_access ? ROMCL : SHCLK`). Line
    buffer `q_a` left open (upstream drives the output with `8'd0`: xelab VRFC
    10-3423). `files.qip`: `T80se.vhd`.
  - `ninjakun_gfx_rom` (D): `DLROM #(13,8)`, write address `WAD[14:2]`, data 0 when
    the registered read address bit 13 is not the written half (FG/sprite 0, BG 1);
    one `NJFGROM` read on `CE_SHN` (sprites) and on `CE_SH & VCLK` (FG address,
    `CLKDIV` 4 and 6), FG data register loaded on `CE_VN` (agent timing check: the
    sprite engine samples at the even `CLKDIV` edges, after the odd sprite reads).
  - `ninjakun_rom_init` (E): `DLROM`/`DPRAM200` `INIT_FILE`, parameter `ROMINIT`
    from `FPGA_NINJAKUN` (`ninjakun_cpu0/1`, `_fg0-3`, `_bg0-3`, `_pal`); `DLROM`
    `AW`, `DW` defaults (Synth 8-2510, found by `make elab`).
  - `ninjakun_t80se`: creation of `rtl/cpu/T80se.vhd`, the upstream file of
    Arcade-RiverPatrol_MiSTer (T80 0242 top level; `T80.vhd` identical), LF.
- `ninjakun_hvgen.v`: `HVGEN` with an enable made from the core's `PCLK` level (low
  4 cycles; the fourth is `CE_VN`).
- Wrapper `ninjakun_basys3.vhd`: core generic `ROMINIT => 1`; typed tie-offs for the
  download, palette, hiscore and pause inputs; `CTR1-3` per `HWTYPE_SET` as the MiSTer
  top; `DSW2` bit 7 = 1 for Nova 2001 (service off); RGB 4-4-4 `{b, g, r}`.
- Decision G as built: button 1 = shell fire (`joy(4)`: Left Ctrl or JA fire) or
  Space; button 2 = X, and stick up for Ninja-Kun. Deviation from the G text (jump
  on Left Ctrl): the shell fire bit carries Left Ctrl and JA fire together, so Left
  Ctrl cannot be button 2 without losing JA fire; button 1 on Ctrl matches MAME (user
  note). Confirmed (user, 2026-12-17: "keep this button layout, with jump on X and
  stick up").
- `make roms`: image padded to 128 KB; graphics arrays by `(a[0] << 1) | a[13]`,
  address `{a[14], a[12:1]}`; package `HWTYPE_SET`, `DIP1_DEFAULT`, `DIP2_DEFAULT`.
  All three sets written (ninjakun `00`/`FC,C7`, raiders5 `01`/`FE,F7`, nova2001
  `10`/`FE,F7`); CPU0 file equals ninja-1 to ninja-4 (agent check).
- `.xpr`: `hiscore.v`, `pause.v`, `ninjakun_romarb.v`, `T80s.vhd` not listed.
- Build 1 (user, 09:49): synthesis failed, Synth 8-1766 "cannot open include file
  rtl/defs.v". An `IncludeDirs` option written into the `.xpr` (`$PPRDIR/..`) was not
  applied by Vivado (no include directory in the synth run script), while `make elab`
  passed with an `xpr_elab.py` change that passed it to `xvlog`. Fix: core patch
  `ninjakun_include_path` (`` `include "defs.v" ``, resolved next to the including
  file); `IncludeDirs` removed from the `.xpr`, the `xpr_elab.py` change reverted
  (it made elab pass where synthesis fails). Quartus resolution of the new path not
  checked (`make quartus` not run). elab, diffs, check passed.
- Checks: `make roms` (three sets), `make elab` passed (after the line buffer and
  `DLROM` default fixes), `make audit`: `dpram ldbuf` positional (Verilog to VHDL),
  checked by the agent against the entity order (clk, en, we, addr, d, q per port);
  `make diffs`, `make check` passed. Not built.

## 3b. CX78+ two-button mode (user request, 2026-12-17)

- Request: CX78+ controller mode, pad button 2 = jump (`docs/cx78-two-button.md`, rule
  2026-12-14). Selector switch: sw12 (user choice, 2026-12-17, as Scramble, Defender,
  Time Pilot '84, Lady Bug). All 16 switches were in use; DSW2 bit 4 (Ninja-Kun,
  Raiders5: Allow Continue; Nova 2001: unused) is now fixed at the MRA default.
- Wrapper as Time Pilot '84: JXADC port `inout (6 downto 0)`; pin 7 (JXADC 4) through
  an `IOBUF`, driven high with sw12 up; pins 8, 9 (JXADC 5, 6) `PULLDOWN` in the XDC,
  2-FF synchronized; left (pin 9) = button 1, right (pin 8) = button 2, ORed with
  the keyboard and CX40 inputs. Shell `LED_EXT`: pad buttons on led1/led0.
- Checks: `make elab`, `make diffs`, `make check` passed.

## 3c. Build 2 and hardware result (user, 2026-12-17)

- Builds (one bitstream per set, include-path fix and CX78+ mode):

  | Set      | WNS (ns) | WHS (ns) |
  |----------|----------|----------|
  | ninjakun | 6.329    | 0.068    |
  | nova2001 | 5.882    | 0.058    |
  | raiders5 | 6.347    | 0.012    |

- raiders5 (`make metrics`): 3776 LUT, 1788 FF, 64 LUTRAM, 37 BRAM (estimate 37-38),
  1 DSP.
- Hardware: all three sets tested good (user, 2026-12-17).

## 4. Status

| Date       | Item                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-17 | survey, spec                 | decisions A-J to confirm;    |
|            |                              | clone to be moved            |
| 2026-12-17 | decisions (user)             | A-J; MAME Ctrl/Alt note (G)  |
| 2026-12-17 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-17 | button layout (user)         | G as built confirmed         |
| 2026-12-17 | build 1 (user)               | synthesis: include path;     |
|            |                              | fixed (ninjakun_include_path)|
| 2026-12-17 | CX78+ mode (user)            | sw12; DSW2 bit 4 fixed       |
| 2026-12-17 | build 2, hardware (user)     | all 3 sets pass; 37 BRAM     |
