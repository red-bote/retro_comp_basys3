# Atari Tetris (MiSTer) Basys 3 port: porting specification

Status: survey and plan (sections 2-3), decisions A-L proposed, open for the user.
Selected from `forks/MiSTer-devel/SURVEY.md` section 7.3 (rank 16; user, 2026-12-15:
`atetris.zip` supplied after the recommendation). No fork tree, `machine.conf` or
patches yet.

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-ATetris_MiSTer> (GitHub        |
|            | spelling checked with `gh api`)                                        |
| Commit     | `e40df8751d166efa10f98f31b1deee07d478bd6a` (2026-07-30, "Change        |
|            | rotation from vertical to horizontal (#16)")                           |
| SRC_DIR    | `rtl`; root files `Arcade-AtariTetris.sv` (MiSTer `emu` and `HVGEN`),  |
|            | `files.qip`                                                            |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-AtariTetris.sv` is the MiSTer `emu`;     |
|            | core module `FPGA_ATETRIS` (`rtl/FPGA_ATetris.v`)                      |
| Romsets    | one MRA: `releases/Tetris.mra` (`atetris`)                             |
| License    | root `LICENSE`: GPL-3.0. Core by MiSTer-X (2019). T65 (Daniel Wallner, |
|            | FPGAArcade). POKEY by Mark Watson (2013, header: free for              |
|            | non-commercial use). `rtl/fourWay` GPL-2.0                             |

Survey clone: `~/tmp/atetris_survey` (2026-12-15, full history, not tracked). Last
core (`rtl/`) change upstream: 2021-04-05 ("Add nvram save/load and pause"); later
commits change `emu`, the MRA and `sys/`.

## 2. Survey (2026-12-15)

- Core: Verilog, `rtl/FPGA_ATetris.v` (457 lines): `FPGA_ATETRIS` with
  `ATETRIS_CLKGEN`, `ATETRIS_ROMAXS` (program ROM banking through
  `ATARI_SLAPSTIK1`, `rtl/ATARI_SLAPSTIK1.v`), `ATETRIS_RAMS` (work RAM, NVRAM),
  `ATETRIS_VIDEO` (one playfield, video RAMs, palette RAM), `ATETRIS_SOUND` (two
  POKEYs, which also read the inputs), `ATETRIS_IRQWDT` (IRQ from `VPOS`, watchdog),
  `CPU6502W` (T65 in 6502 mode), `PokeyW`, `DSEL4x8`. Memories: `rtl/DPRAMs.v`
  (`DPRAMrw`, `RAM_B`, `DPRAM_B`, `DLROM`, plain Verilog arrays). No Quartus
  megafunction in the core.
- Files (`files.qip`): `rtl/Pokey/Pokey.qip` (12 VHDL files), `rtl/t65/t65.qip` (4
  files: `T65_Pack`, `T65_MCode`, `T65_ALU`, `T65`), `FPGA_ATetris.v`, `DPRAMs.v`,
  `ATARI_SLAPSTIK1.v`, `Arcade-AtariTetris.sv`. `rtl/fourWay/*.sv` is included by the
  `emu` (`enhanced4wayjoy`); `rtl/pll*` MiSTer only.
- POKEY source: Mark Watson's VHDL POKEY (Atari 800 core family). Not used by an
  earlier port: Missile Command, Centipede, Crystal Castles and Asteroids use other
  POKEY sources. T65 differs in version from the Centipede and Burger Time copies.
- Clock: `MCLK` 14.318 MHz (`emu` PLL `clk_14M`). Clocks made in logic, used as
  clocks (`ATETRIS_CLKGEN`, counter `clkdiv[2:0]` on `MCLK`):
  - `PCLK = clkdiv[0]`, 7.159 MHz: pixel clock, video RAM port A, `HVGEN`,
    `negedge PCLK` palette index register.
  - `CPUCL = clkdiv[2]`, 1.790 MHz: T65. `DEVCL = ~CPUCL`: ROM, RAMs, slapstic,
    POKEYs (`ENABLE_179` = 1: the POKEY runs at 1.79 MHz), IRQ and watchdog.
  - `PCLKx2 = MCLK`; `CRCL = ~PCLKx2` (graphics ROM), palette RAM on `~PCLKx2`.
- Video: `POUT` 8 bits (3/3/2, palette RAM) at `PCLK`. `HVGEN` in `emu`: `HPOS`,
  `VPOS` (inputs of the core), 336 x 240 visible, 456 x 262 total (15.7 kHz, 60 Hz),
  blanks, syncs (active low, reset 1), position offsets `HOFFS`/`VOFFS` (OSD, default
  0). MRA and `emu` horizontal since #16. Shell scan doubler: 1024 samples per line,
  456 needed.
- Audio: `AOUT` 16 bits unsigned, `{snd0 + snd1 (9 bits), 7'h0}` (`AUDIO_S = 0`).
- Inputs: `INP[10:0]` negative logic: self test, coin 2, coin 1, P2 left, right,
  down, rotate, P1 left, right, down, rotate. `emu` ORs start 1 into P1 rotate and
  start 2 into P2 rotate (the game starts with the rotate button). Up not used.
  `enhanced4wayjoy` with the OSD default `Diagonal = Default` (`m_mode` 0,
  `MODE_DISABLED`): direction inputs pass through, one register stage
  (`diagonal.sv:58`). 2 players simultaneous. Self test: OSD option, no DIP switches
  (MRA `<switches>` empty).
- NVRAM: `DPRAM_B #(9,255)` 512 bytes, initial 0xFF, MiSTer load and save through
  `hs_*` (MRA `nvram index="4"`). Pause: T65 `rdy`, watchdog hold.
- ROM loading: at run time into two `DLROM #(16,8)` (write port `ROMCL`/`ROMAD`
  17 bits/`ROMDT`/`ROMEN`). Image (`releases/rommap.txt`):

| Image           | Instance          | Size, width | Part (CRC)                     |
|-----------------|-------------------|-------------|--------------------------------|
| 0x00000-0x0FFFF | `prom` (`DEVCL`)  | 64 KB x 8   | `136066-1100.45f` (2acbdb09)   |
| 0x10000-0x1FFFF | `crom` (`CRCL`)   | 64 KB x 8   | `136066-1101.35a` (84a1939f)   |

  128 KB. Local `~/roms/atetris.zip` (2026-12-15): 2 of 2 MRA CRCs, 64 KB each.
- Screening (tools on the survey clone, no project):
  - `verilog_lint.py no-default-param`: `DPRAMs.v:92` (`DLROM #(parameter AW,
    parameter DW)`): Synth 8-2510 in Verilog mode. File type SystemVerilog needed.
  - `unnamed-decl`, `fwdref`: no finding.
  - `FPGA_ATetris.v` `ATETRIS_RAMS`: `hs_address` port 9 bits, connected to 12 bits
    in `FPGA_ATETRIS` (upper bits dropped, upstream). `DPRAMrw` array width fixed at
    8 bits (`DW` only used for ports; all instances `DW = 8`).
- Block RAM estimate (not measured): `prom`, `crom` 64 KB each (16 RAMB36 each),
  work RAM 4 KB (1), video RAMs 2 x 2 KB (1), palette 256 x 8 and NVRAM 512 x 8 (1),
  shell (about 2-3): about 36-38 of 50 tiles. Program ROM is the largest single use;
  QSPI not needed.

## 3. Plan (proposal, for user decision)

Approach as RallyX (same author, same `DLROM` and `HVGEN` pattern), on the shared
shell (`B3_SHELL=1`). Decisions proposed by the agent, open for the user:

- A. Fork tree `MiSTer-devel/Arcade-ATetris_MiSTer`, branch `Port-to-Basys-3` from the
  commit of section 1; clone by the user (agent git policy).
- B. Set: `atetris` only (one MRA). No `SET` variable (Mario Bros, BombJack form).
- C. Clocks: two outputs of one MMCM, `MMCM_D=7`, `MMCM_M=60.125` (VCO 858.93 MHz):
  `CLK_MHZ` 14.3155 (`MMCM_O0=60`, core `MCLK`, shell `clk_sys`, `SYS_MHZ => 14`) and
  `CLK2_MHZ` 28.631 (`MMCM_O1=30`, shell `clk_vid`, 4 x the 7.159 MHz pixel rate;
  Naughty Boy, Kangaroo precedent). Both integer divides of one VCO, 2:1 related.
  -0.02 % against 14.31818 MHz.
- D. Logic-made clocks kept as upstream (no core change), declared in the XDC with
  `create_generated_clock`: `PCLK` (`cgen/clkdiv_reg[0]`, divide 2), `CPUCL`
  (`cgen/clkdiv_reg[2]`, divide 8; `DEVCL` its inverse through a LUT). Names to
  confirm in synthesis (`check_timing` no_clock 0, the RallyX lesson). `~PCLKx2`
  is the MMCM clock inverted: no constraint.
- E. ROM init: core patch `atetris_rom_init`: parameter `ROM_INIT` (default 0, MiSTer
  unchanged) on `FPGA_ATETRIS`; `DLROM` gets parameter `INIT_FILE` (default empty)
  with `$readmemh` in a `generate` branch (RallyX text). Two ROM files:
  `atetris_prg.mem`, `atetris_chr.mem`, written by `make roms`
  (`make_atetris_roms.sh`/`.py`, MRA parts by CRC).
- F. `DPRAMs.v`: file type SystemVerilog in the `.xpr` (no core change).
- G. Video: `HVGEN` of `emu` as a `DERIVED` copy `../Arcade-AtariTetris.sv:hvgen.v`
  (module `emu` removed), `HOFFS`/`VOFFS` tied to 0, clocked by `PCLK`; declared in
  the VHDL wrapper as a component. 3/3/2 colour expanded by the shell package.
- H. Inputs: player 1 from the shell: arrows (left, right, down), Left Ctrl rotate,
  `1` start 1 ORed into P1 rotate as `emu`, `5`/btnU coin 1. `2` start 2 into P2
  rotate as `emu`. P2 directions and coin 2 inactive (one JXADC joystick; the game
  runs one player alone). `enhanced4wayjoy` not used: with the MiSTer default mode
  it passes the directions through (section 2); `rtl/fourWay` (GPL-2.0) stays out of
  the project.
- I. Self test on sw0 (OSD option `Self-Test`, default off = down).
- J. NVRAM: `hs_write` 0, contents from the initial 0xFF at each configuration (no
  save on the Basys 3; the MiSTer first start is the same). Pause 0.
- K. Audio: shell `AUDIO_BITS => 16`, `AUDIO_SIGNED => false` (`AOUT` as `emu`).
- L. License: upstream root `LICENSE` GPL-3.0: the port license in `basys3/LICENSE`
  (MIT for the port files), root `LICENSE` unchanged (Dig Dug, RallyX precedent).
  The POKEY header's non-commercial clause noted in `basys3/README.md`.

Expected core patches: `atetris_rom_init` (E). Others to confirm by `make elab`,
`make audit`, the synthesis check.

## 4. Status

| Date       | Step                        | Result                       |
|------------|-----------------------------|------------------------------|
| 2026-12-15 | survey, spec, plan          | decisions A-L open (user)    |
