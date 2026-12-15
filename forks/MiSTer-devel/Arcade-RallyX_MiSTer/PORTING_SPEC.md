# Rally-X (MiSTer) Basys 3 port: porting specification

Status: ported, hardware pass both sets (user, 2026-12-15); timing clean with the
sprite clocks (section 3a, section 4). Decisions A-K approved as proposed (user,
2026-12-15: "cloned, go ahead with the base port"); J changed in the base port
(section 3a). Selected from `forks/MiSTer-devel/survey.csv` (class A, outside the section 7.3
shortlist; user, 2026-12-15: "yes, start the RallyX spec").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-RallyX_MiSTer>                 |
| Commit     | `abd3c3840d689aa3121b7dcaa52260f3a7a48feb` (2026-06-01, "Replace BANG  |
|            | sample with netlist-derived audio (#14)")                              |
| SRC_DIR    | `rtl`; root files `Arcade-RallyX.sv` (MiSTer `emu` and `HVGEN`),       |
|            | `files.qip`                                                            |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-RallyX.sv` is the MiSTer `emu`; core     |
|            | module `fpga_NRX` (`rtl/fpga_nrx.v`)                                   |
| Romsets    | two MRAs: `New Rally-X.mra` (`nrallyx`), `Rally-X (32k Ver).mra`       |
|            | (`rallyx`)                                                             |
| License    | root `LICENSE`: GPL-3.0. Core by MiSTer-X (2005, from the Spartan-3    |
|            | version); T80 (Daniel Wallner)                                         |

Survey clone: `~/tmp/rallyx_survey` (2026-12-15, full history, not tracked). Last
core change upstream: 2026-06-01 (`nrx_bang.v`: the BANG sound from a netlist model,
no sample ROM). Fork tree: `MiSTer-devel/Arcade-RallyX_MiSTer`, cloned by the user
2026-12-15, branch `Port-to-Basys-3` at the commit above.

## 2. Survey (2026-12-15)

- Core: Verilog. `fpga_NRX`: T80s Z80 (`CLK_n` = `CCLK`), program ROM, work RAM,
  interrupt and latch logic, `NRX_VIDEO` (tilemaps, `NRX_SPRITE` with line buffer,
  colour lookup, palette), `NRX_SOUND` (Namco 3-voice wave sound generator `NPSG_*`,
  wave ROM, `NRX_BANG`). Memories: `rtl/rams.v` (`GSPRAM`, `GDPRAM`, `GLINEBUF`,
  `DLROM`, plain Verilog arrays) and `rtl/LINEBUF.v` (Quartus `altsyncram`, 1024 x 9,
  bidirectional dual port, used by `LINEBUF1024_9` in `rams.v`). `rtl/dpram.vhd` is
  listed in `files.qip` and not instantiated.
- Files (`files.qip`): `rtl/LINEBUF.qip` (`LINEBUF.v`), 6 T80 files (`T80s`),
  `rams.v`, `nrx_video.v`, `nrx_sprite.v`, `nrx_bang.v`, `nrx_sound.v`, `fpga_nrx.v`,
  `dpram.vhd`, MiSTer-only `pause.v`, `hiscore.v`, `Arcade-RallyX.sv`.
- Clock: one PLL clock, 24.576 MHz (`clk_24M` = `clk_sys`, `CLK24M`; the original
  board crystal 18.432 MHz is not used, the core runs from a 24.576 MHz master as the
  Pac-Man era MiSTer-X cores). Clocks made in logic from it, used as clocks:
  - `fpga_nrx.v`: `_CCLK` counter, `CCLK = _CCLK[2]` 3.072 MHz: Z80, work RAM,
    CPU-side latches and RAM ports (`posedge CCLK`). `CCLKx2` declared, unused.
  - `nrx_video.v`: `VCLKx2` (toggle on 24.576 MHz, 12.288 MHz), `VCLK` (toggle on
    `VCLKx2`, 6.144 MHz pixel clock, `PCLK`). `colorlt` ROM on `~VCLKx4` (the
    falling edge of the master clock).
  - `nrx_sprite.v`: `posedge VCLKx2`, `negedge VCLK`, line buffer port B on
    `~VCLKx2`.
  - `nrx_sound.v`: `ccnt` counter, `SCLKx8 = ccnt[4]` (768 kHz, wave ROM, `negedge`),
    `SCLK = ccnt[7]` (96 kHz, voices, mixer).
  - `emu` `HVGEN` (in `Arcade-RallyX.sv`): `posedge PCLK`, 288 x 224 visible.
- Video: `POUT` 8 bits (3/3/2) from the palette ROM, at `PCLK`; `emu` expands to 12
  bits (`{oPIX[7:6],2'b00,oPIX[5:3],1'b0,oPIX[2:0],1'b0}`). `HVGEN` in `emu` makes
  `HPOS`, `VPOS` (inputs of the core), blanks and syncs (active low, `HSYN`/`VSYN`
  reset 1). MRA `horizontal` (the game is vertical on the original cabinet; this core
  shows it horizontal, 288 x 224).
- Audio: `SND` 8 bits unsigned (`{2'b0, bang_out} + 3 x 4-bit voices`).
- Inputs: `CTR1`, `CTR2` negative logic: coin, start, up, down, right, left, smoke,
  cabinet (bit 0 of `CTR2`). 4-way joystick, one button. Upright: player 2 controls
  ORed into player 1 (`bCabinet` = 0). Pause: `WAIT_n`.
- DIP switches: one byte, MRA `<switches>` (bits 0 service, 1-2 bonus life, 3-5
  difficulty and cars, 6-7 coinage), `DSW = ~dips` in `emu`. No MRA default given
  (`default` attribute missing): all bits 0 in the OSD.
- ROM loading: at run time into `DLROM` instances (Verilog arrays, write port
  `ROMCL`/`ROMAD`/`ROMDT`/`ROMEN`, 16-bit address). Image (`releases/rommap.txt`):

| Image         | Module / instance        | Size, width | nrallyx parts       | rallyx parts |
|---------------|--------------------------|-------------|---------------------|--------------|
| 0x0000-0x3FFF | `cpurom` (`fpga_nrx`)    | 16 KB x 8   | prg1-4 (4 KB, 2 KB  | 1b, 1e, 1h,  |
|               |                          |             | halves interleaved) | 1k           |
| 0x4000-0x4FFF | `chrrom` (video)         | 4 KB x 8    | chg1, chg2 (2 KB)   | 8e           |
| 0x5000-0x50FF | `dotrom` (video)         | 256 x 8     | rx1-6.8m            | rx1-6.8m     |
| 0x5100-0x51FF | `wrom` (sound)           | 256 x 4     | rx1-5.3p            | rx1-5.3p     |
| 0x5200-0x52FF | `colorlt` (video)        | 256 x 4     | nrx1-7.8p           | rx1-7.8p     |
| 0x5300-0x531F | `palette` (video)        | 32 x 8      | nrx1-1.11n          | rx1-1.11n    |

  About 21 KB. Local `~/roms` (2026-12-15): `nrallyx.zip` 10 of 10 MRA CRCs,
  `rallyx.zip` 9 of 9. Both sets use the same core and decode.
- Hiscore (nvram 8 bytes), pause: MiSTer features.
- Screening (tools on the survey clone, no project):
  - `verilog_lint.py no-default-param`: `rams.v` lines 31, 50, 71, 92 (`GSPRAM`,
    `GDPRAM`, `GLINEBUF`, `DLROM` `#(parameter AW,parameter DW)`): Synth 8-2510 in
    Verilog mode (Mario Bros build 1). File type SystemVerilog needed.
  - `unnamed-decl`: `pause.v` only (not in the project).
  - `audit_defaults.py`: core no finding (`sys/` not in the project). T80s
    `BUSRQ_n`, `NMI_n` tied to 1 in `fpga_nrx.v`.
- Block RAM estimate (not measured): `cpurom` 16 KB (4 RAMB36), `chrrom` 4 KB (1),
  video RAMs 2 x 2 KB, work RAM 2 KB, line buffer 1024 x 9 (about 2 tiles), small ROMs
  in LUTs or RAMB18, shell (about 2-4): about 10-12 of 50 tiles.

## 3. Plan (approved as proposed, user, 2026-12-15)

Approach as the other MiSTer Verilog cores (Mario Bros, Gaplus), on the shared shell
(`B3_SHELL=1`). Decisions proposed by the agent, approved by the user:

- A. Fork tree `MiSTer-devel/Arcade-RallyX_MiSTer`, branch `Port-to-Basys-3` from the
  commit of section 1; clone by the user (agent git policy).
- B. Sets: both MRAs, `SET=nrallyx` (default, the MiSTer README title) and
  `SET=rallyx`, one bitstream per set (`make roms SET=...`, as Xevious).
- C. Clock: one MMCM output, 24.576 MHz (`CLK_MHZ=24.576`, the Donkey Kong setting),
  core clock and scan doubler clock (4 x the 6.144 MHz pixel rate). Shell
  `SYS_MHZ => 24` (DK).
- D. Logic-made clocks kept as upstream (no core change), declared in the XDC with
  `create_generated_clock` (Bagman, Burger Time, Centipede, BombJack): `CCLK`
  (`_CCLK_reg[2]`, divide 8), `VCLKx2` (divide 2), `VCLK` (divide 4), `SCLKx8`
  (`ccnt_reg[4]`, divide 32), `SCLK` (`ccnt_reg[7]`, divide 256). Names to confirm in
  synthesis. Rewriting to clock enables would change every module and is not proposed.
- E. ROM init: core patch `rallyx_rom_init`: parameter `ROM_INIT` (default 0, MiSTer
  unchanged) on `fpga_NRX`, passed to `NRX_VIDEO`, `NRX_SOUND`, `NPSG_WAV`; `DLROM` gets
  parameter `INIT_FILE` (default empty: upstream array unchanged) with `$readmemh` in a
  `generate` branch, as Mario Bros. Six ROM files per set: `rallyx_cpu`, `_chr`,
  `_dot`, `_wav`, `_clut`, `_pal`.
- F. `rams.v` (and the files that need it after `make elab`): file type SystemVerilog
  in the `.xpr` (no core change), as Mario Bros `mario_roms.v`.
- G. `LINEBUF.v`: `DERIVED` copy `linebuf_vivado.v`, inferred 1024 x 9 dual-port RAM
  with the `altsyncram` settings of the file (registered addresses, unregistered
  outputs, port A read and clear-on-read write, port B write).
- H. Video: `HVGEN` of `emu` as a `DERIVED` copy from `../Arcade-RallyX.sv` (Gaplus
  precedent: `../Arcade-Gaplus.sv:hvgen.v`), clocked by `PCLK`, declared in the VHDL
  wrapper as a component (Mario Bros build 2). 3/3/2 colour expanded by the shell
  package. Picture horizontal as the MRA.
- I. Inputs: player 1 from the shell (arrows, Left Ctrl smoke, 1/2 start, 5 coin);
  upright cabinet, player 2 controls inactive, as `emu` with one controller. Pause not
  connected.
- J. DIP switches: sw0-sw7, `DSW = not (MRA default xor sw)` as `emu` (`DSW =
  ~dips`). The MRAs give no `default`: all switches down = all OSD bits 0 (1 coin 1
  credit, bonus life hard, difficulty per set, service off). Service on sw0 as in the
  DIP byte (bit 0), not on sw12, to keep the byte layout; to confirm by the user.
- K. Audio: shell `AUDIO_BITS => 8`, `AUDIO_SIGNED => false`.
- License: upstream root `LICENSE` GPL-3.0: the port license in `basys3/LICENSE` (MIT
  for the port files), root `LICENSE` unchanged (Dig Dug, Gaplus precedent).

Expected core patches: `rallyx_rom_init` (E). Others to confirm by `make elab`, `make
audit`, the synthesis check.

## 3a. Base port (2026-12-15)

- `machine.conf`: `CLK_MHZ=24.576` (one MMCM output, Donkey Kong), `PRJ=TOP=
  rallyx_basys3`, `DERIVED="LINEBUF.v:linebuf_vivado.v ../Arcade-RallyX.sv:hvgen.v"`.
  No `B3_COMMON`: `rom_mem.v` not needed (the ROMs are `DLROM` arrays).
- Core patch `rallyx_rom_init` (decision E): parameter `ROM_INIT` (default 0) on
  `fpga_NRX`, `NRX_VIDEO`, `NRX_SOUND`, `NPSG_WAV`; `DLROM` parameter `INIT_FILE`
  (default empty, `generate` branch with `$readmemh`, the Mario Bros text); six `DLROM`
  instances name `rallyx_cpu`, `_chr`, `_dot`, `_wav`, `_clut`, `_pal` `.mem`.
- `rams.v`: file type SystemVerilog in the `.xpr` (decision F; `make elab` lint would
  report it otherwise). No other core change: `make elab` and `make audit` found none.
- `linebuf_vivado.v` (decision G): inferred 1024 x 9 dual-port RAM, same module and
  ports, contents 0 at start.
- `hvgen.v` (decision H): header lines and module `HVGEN` of `Arcade-RallyX.sv`
  unchanged, module `emu` removed.
- `make roms` (`make_rallyx_roms.sh`, `.py`; `SET=nrallyx` default, `rallyx`; Xevious
  set handling): MRA parts by CRC with `offset`/`length` (New Rally-X program halves),
  decode of section 2, 4-bit ROMs as the low nibble. Checked against the zip parts
  (2026-12-15): 6 of 6 files equal for each set.
- Decision J changed (agent, 2026-12-15): "all switches down = all bits 0" is not the
  MiSTer default for New Rally-X: its difficulty dip maps the first option to value 6
  (`values="6,7"`). `make roms` writes the package `rallyx_roms_pkg` with
  `RALLYX_DIPS`, the DIP byte of the first option of each MRA dip (New Rally-X 0x30,
  Rally-X 0x00); the wrapper uses `DSW = not (RALLYX_DIPS xor sw(7:0))`, switch up
  inverts the default bit (Mario Bros form). Service mode on sw0 as proposed.
- Wrapper `rallyx_basys3.vhd`: clk_wiz 24.576 MHz to core, ROM port, shell `clk_sys`
  and `clk_vid`; `fpga_NRX` and `HVGEN` as components; `CTR1`/`CTR2` as `emu`
  (negative logic, upright, player 2 and coin 2 inactive, start 2 in `CTR2`); colour
  through `HVGEN` `iRGB`/`oRGB` as `emu`, 3/3/2 to the shell; shell `AUDIO_BITS => 8`,
  `AUDIO_SIGNED => false`, `SYS_MHZ => 24`, syncs active low. `LAMP` unused.
- XDC: Mario Bros constraints plus 5 generated clocks: `cclk` (`rallyx/_CCLK_reg[2]`,
  /8), `vclkx2` (`rallyx/video/VCLKx2_reg`, /2), `vclk` (`rallyx/video/VCLK_reg`, /2 of
  `vclkx2`), `sclkx8` (`rallyx/sound/ccnt_reg[4]`, /32), `sclk` (`ccnt_reg[7]`,
  /256). Register names confirmed by the first build (2026-12-15).
- XDC fix (2026-12-15, user approved): first build `check_timing` no_clock 145, the
  sprite engine counter clocks (`rtl/nrx_sprite.v`, own `clkcnt` on `VCLKx4`) not
  declared. Added `spclkx2` (`rallyx/video/speng/clkcnt_reg[0]`, /2) and `spclk`
  (`clkcnt_reg[1]`, /4). Rebuild: no_clock 0, unconstrained endpoints 0.
- `.xpr` (from the Mario Bros `.xpr`, source list replaced): shell, clk_wiz, T80 (6
  files, `T80s`), 6 ROM files and `rallyx_roms_pkg.vhd`, `linebuf_vivado.v`,
  `hvgen.v`, `rams.v` (SVerilog), `nrx_bang.v`, `nrx_sound.v`, `nrx_sprite.v`,
  `nrx_video.v`, `fpga_nrx.v`, wrapper. Not in the project: `rtl/LINEBUF.v`,
  `rtl/dpram.vhd` (unused upstream), `hiscore.v`, `pause.v`.
- License: `basys3/LICENSE` (MIT for the port, Dig Dug text with the shell
  third-party list), root `LICENSE` (GPL-3.0) unchanged.
- Fork files: `Makefile` (Xevious form with `SET`), `basys3/build.tcl`,
  `basys3/README.md`, `README.md` section, `.gitignore` entries (upstream file LF,
  `make corepatch` patch applies).
- Checks (2026-12-15): `make elab` passed (warnings: upstream `ROMAD` widths on
  `DLROM` `AD1`, missing timescales), `make audit` no finding, `make check` passed.

Open: none.

## 4. Status

| Date       | Step                        | Result                       |
|------------|-----------------------------|------------------------------|
| 2026-12-15 | survey, spec, plan          | decisions A-K open (user)    |
| 2026-12-15 | base port (3a)              | roms (2 sets), elab, audit,  |
|            |                             | check passed                 |
| 2026-12-15 | first build `nrallyx` (user)| hardware pass; WNS 9.774,    |
|            |                             | WHS 0.020; 2304 LUT, 1142    |
|            |                             | FF, 9 BRAM, 1 DSP; no_clock  |
|            |                             | 145 (sprite clocks)          |
| 2026-12-15 | XDC: sprite clocks          | check passed                 |
| 2026-12-15 | rebuild `nrallyx` (user)    | hardware pass both sets;     |
|            |                             | WNS 9.846, WHS 0.070; 2308   |
|            |                             | LUT, 1142 FF, 9 BRAM, 1 DSP; |
|            |                             | no_clock 0 (metrics.csv)     |
