# Mario Bros. (MiSTer) Basys 3 port: porting specification

Status: base port complete, hardware pass (user, 2026-12-14: "works as advertised").
Build: 4940 LUTs, 1685 registers, 21 BRAM tiles, 7 DSPs; WNS 5.806 ns, WHS 0.060 ns
(`metrics.csv`). Decisions B and
G (user, 2026-12-14: "use Rev G from both zips, player 2 unconnected"); A, C-F, H-J
approved as proposed (user, 2026-12-14: "cloned, go ahead with the base port").
Selected from `forks/MiSTer-devel/SURVEY.md` section 7.3, rank 9 (user, 2026-12-14:
"yes, start the Mario Bros spec"). No fork tree, `machine.conf` or patches yet.

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-MarioBros_MiSTer>              |
| Commit     | `a934eecfb83a18f68b14c52380f3bfda153dcc99` (2024-08-05, "Release       |
|            | 20240802")                                                             |
| SRC_DIR    | `rtl`; root files `Arcade-MarioBros.sv`, `dpram.vhd`, `files.qip`      |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-MarioBros.sv` is the MiSTer `emu`; core  |
|            | module `mario_top` (`rtl/mario_top.v`)                                 |
| Romsets    | one MRA, `releases/Mario Bros. (US, Rev G).mra`, set `mario`           |
| License    | no root `LICENSE`. Core Verilog in the Katsumi Degawa Donkey Kong      |
|            | style (headers in the files); T48 (Arnim Laeuger, `rtl/t48/COPYING`),  |
|            | T80, `mario_iir_filter.v` (MIT)                                        |

Survey clone: `~/tmp/mario_survey` (2026-12-14, full history, not tracked). Last core
change upstream: 2021-09-25 (hiscore autosave); 2024 commits are `sys` and releases.
Fork tree: `MiSTer-devel/Arcade-MarioBros_MiSTer`, cloned by the user 2026-12-14,
branch `Port-to-Basys-3` at the commit above.

## 2. Survey (2026-12-14)

- Core: Verilog, `mario_top` with `mario_main` (T80pa Z80, address decoder PROM 5P),
  `mario_video` (`mario_vram`, `mario_obj`, `mario_col_pal`), `mario_sound`
  (`m58715ip`: T48 core as the M58715/i8039 sound CPU, `mario_sound_digital`,
  `mario_sound_analog` with three IIR filters, `mario_wav_sound` samples,
  `mario_sound_mixer`). Same structure and author style as the Donkey Kong cores
  (`forks/MiSTer-devel/Arcade-DonkeyKong_MiSTer/`).
- Files (`files.qip`): `rtl/*.v` (19 listed), `rtl/t48/T48.qip`, `rtl/T80/T80.qip`,
  root `dpram.vhd`. `rtl/dkong3_sub.v` present, not in `files.qip`.
- Clock: one clock, `I_CLK_48M` 48 MHz (MiSTer PLL `clk_sys`, also `arcade_video`).
  Every `always` block runs on it or on the download clock (same net); clock enables
  `cen24p/n`, `cen12p/n`, `cen6`, `cen4p/n` (Z80 4 MHz), `cen11` (sound). No
  logic-made clocks found. Transparent latches: `mario_logic.v` lines 83 and 121
  (`always @(I_G or I_Sel or O_Q)`), combinational block `mario_obj.v` line 405.
- Video: 3/3/2 colour, `O_VGA_HSYNCn`/`O_VGA_VSYNCn` active low, `O_PIX` pixel clock
  flag (6 MHz, sampled by `emu` into `ce_vid`), `O_HBLANK` delayed 8 pixels in `emu`
  (`hbl` shift register). 256 pixels wide, horizontal (MRA), `screen_rotate` for the
  vertical option only.
- Audio: `O_SOUND_DAT` 16-bit signed. Analog sound volume `I_ANLG_VOL` (OSD
  `status[16:13]`, 0 = 100 %).
- ROM loading: at run time (`dn_addr` 17 bits, `dn_wr`, index 0) into `DLROM`
  (Verilog `reg` array, `mario_roms.v`) and `dpram` (VHDL, root `dpram.vhd`, for the
  wave ROM) instances. MRA download image (80 KB):

| Image           | Parts                         | Module / instance                 |
|-----------------|-------------------------------|-----------------------------------|
| 0x00000-0x05FFF | 7F, 7E, 7D program (8 KB x 3) | `MAIN_ROM` `mrom7f/7e/7d`         |
| 0x06000-0x07FFF | 3F, 3J tiles (4 KB x 2)       | `VID_ROM` `vidrom3f/3j`           |
| 0x08000-0x08FFF | 7C program (4 KB)             | `MAIN_ROM` `mrom7c`               |
| 0x09000-0x0EFFF | 7M-7U sprites (4 KB x 6)      | `OBJ_ROM` `objrom7m`-`7u`         |
| 0x0F000-0x0FFFF | 6K sound program (4 KB)       | `SUB_EXT_ROM` `srom5k`            |
| 0x10000-0x101FF | 4P colour PROM (512 B)        | `CLUT_PROM_512_8` `prom4p`        |
| 0x10200-0x1021F | 5P address decoder PROM       | `ADEC_PROM` `prom5b`              |
| 0x10220-0x10FFF | fill 00 (3552 B)              | none                              |
| 0x11000-0x13FFF | inline samples (12 KB): skid, | `WAV_ROM` `wav_rom` (`dpram`      |
|                 | Mario run, Luigi run          | 13 x 16 bits, 16-bit words)       |

- Samples: inline hex in the MRA (12,288 bytes, 22 kHz 16-bit signed), no romset
  data. `WAV_ROM` pairs bytes into words at `dn_addr[16:1] - 0x8800`.
- Sound CPU internal ROM (M58715, 2 KB) not dumped: `SUB_INT_ROM` holds two bytes
  (MAME workaround), and `SUB_EXT_ROM` returns 01 at 0x001 ("8039 hack").
- DIP switches: MRA one bank, `switches default="0"` (lives, coin/credit, extra
  life, difficulty), `I_DIPSW = sw[0]` (not inverted in `emu`).
- Inputs: active low bytes `I_SW1`, `I_SW2` built in `emu`: player 1 left, right, jump,
  start 1/2, test; player 2 left, right, jump; coin. `joy2way` filter (left and right
  pressed together, keyboard). Two players simultaneous (MRA), separate controls.
- Hiscore (MRA nvram 233 bytes) and pause: MiSTer features.
- Romset (local `~/roms`): `mario.zip` does not match the MRA. The MRA (Rev G) needs
  `tma1-c-7e_g.7e` (CRC `116b3856`) and `tma1-c-4p.4p` (`afc9bd41`); `mario.zip` holds
  `tma1-c-7e_f.7e` (`94fb60d6`) and `tma1-c-4p_1.4p` (`8187d286`), the other 13 parts
  match. Both missing CRCs are in `~/roms/marioo.zip` (a clone zip with 5 files). So
  `ROMZIP=mario.zip,marioo.zip` gives every MRA part; `mario.zip` alone is a different
  revision (MAME naming of the local set: Rev F). Not checked which MAME version wrote
  the local zips.
- Screening (tools on the survey clone, no project):
  - `audit_defaults.py`: `mario_main.v:74` T80pa `busrq_n` connected empty, default
    '1': Vivado ties it to 0 (bus request held, CPU stopped; Time Pilot precedent).
    Needs a tie to 1. `out0`, `r800_mode`, `dirset`, `dir`: default 0, no change.
  - `verilog_lint.py unnamed-decl`: `mario_vram.v` lines 59, 112, 165, 209 and
    `pause.v` 77, declarations in unnamed blocks (Synth 8-1873 when read as Verilog).
  - `verilog_lint.py fwdref`: `mario_main.v:226` (`W_DMAS_D`), `mario_top.v` 118, 171,
    173, `mario_video.v:64`: forward references (Synth 8-992 class, `forks/SPEC.md`
    section 5.1: no change made for these in other ports).
  - `m58715ip.v:124` connects `.p2_low_imp_o()` on `t48_core` (DK `vivado_port_names`
    case, VRFC 10-8333).
  - `rtl/T80/T80.vhd` identical to the DK upstream file: DK `t80_vector_widths`
    applies (Synth 8-509).
- Block RAM estimate (not measured): ROMs about 64.5 KB in `DLROM` plus the wave ROM
  (8K x 16 = 16 KB declared, 12 KB used): about 20 RAMB36 for ROMs, plus core RAMs,
  T48 RAM and the shell. Burnin' Rubber (52 KB) placed at 16.5 tiles.
- DSP: three IIR filters with multipliers in `mario_iir_filter.v` (`always @(*)`).

## 3. Plan and decisions

Approach as the Donkey Kong port (same core family), on the shared shell
(`B3_SHELL=1`). Decisions proposed by the agent; B and G chosen by the user, the
others approved as proposed (2026-12-14):

- A. Fork tree `MiSTer-devel/Arcade-MarioBros_MiSTer`, branch `Port-to-Basys-3` from
  the commit of section 1; clone by the user (agent git policy).
- B. Romset (user, 2026-12-14): Rev G, the MRA as upstream. Parts by CRC from
  `mario.zip` and `marioo.zip`: the ROM script reads the MRA zip plus `marioo.zip` by
  default, `ROMZIP` overrides. Rev F (`mario.zip` alone) not supported.
- C. Clock: MMCM VCO 1200 MHz, 48 MHz core clock (MiSTer `clk_sys`), 24 MHz scan
  doubler clock (4 x the 6 MHz pixel rate): `MMCM_D=1`, `MMCM_M=12`, `MMCM_O0=25`,
  `MMCM_O1=50` (the Dig Dug settings). Shell `SYS_MHZ => 48`.
- D. ROM init: core patch `mario_rom_init`: parameter `ROM_INIT` (default 0) on
  `mario_top`, passed down to `DLROM`, which reads a `$readmemh` file per instance when
  set (or the `rom_mem.v` of `B3_COMMON`, as the other ports); wave ROM through the
  `dpram` copy `dpram_vivado.vhd` (`DERIVED`). `dpram.vhd` is at the repository root,
  outside `SRC_DIR`: check `DERIVED` with a path outside `SRC_DIR` (`../dpram.vhd`) in
  the base port; tooling change if it does not work (recorded in `forks/SPEC.md`).
  Wave ROM held at 6K words (12 KB) if the reader stays below it (to check, as DK
  `wav_rom`).
- E. Vivado fixes as patches, each matching what Quartus does: T80pa `busrq_n` tied to
  1 (`vivado_t80_inputs`), `.p2_low_imp_o()` removed (`vivado_port_names`),
  `t80_vector_widths` (from DK). `mario_vram.v`, `pause.v`: file type SystemVerilog
  in the `.xpr` (no core change), or named blocks if synthesis requires.
- F. Analog sound volume `I_ANLG_VOL` fixed at 0 (100 %, MiSTer default); audio 16-bit
  signed to the shell (`AUDIO_BITS => 16`, `AUDIO_SIGNED => true`, as DK).
- G. Player 2 controls (two players simultaneous): no shell precedent (Bagman Squash
  not supported for the same reason). Options for the user:
  - G1. Player 2 not connected: one player, two-player games with an idle player 2.
  - G2. Player 2 on the JXADC joystick, player 1 on the keyboard: needs the shell to
    expose the keyboard and joystick inputs separately (shell change, generic with
    default unchanged for the other forks).
  - G3. Player 2 on separate keyboard keys (MAME defaults D, G, A): shell change as G2.
  Decision (user, 2026-12-14): G1, player 2 not connected (`I_SW2` player 2 bits
  inactive). G2/G3 not planned.
- H. DIP switches: sw0-sw7 = MRA bank (lives, coin/credit, extra life, difficulty),
  switch up inverts the MRA default bit (default 00). Test input (`btn_test`) 1
  (inactive).
- I. `joy2way` filter of `emu` kept in the wrapper (keyboard left and right pressed
  together), as the MiSTer top.
- J. Hiscore and pause tied off; `hbl` 8-pixel blank delay of `emu` kept in the
  wrapper.

Verification plan: `make roms` (ROM files equal the zip parts, samples equal the MRA
inline data), `make elab`, `make audit`, `make check`; synthesis and hardware test by
the user; `make quartus REF=<commit>` per `forks/SPEC.md` section 1 (core files
change).

## 3a. Base port (2026-12-14)

- `machine.conf`: Dig Dug MMCM settings (48, 24 MHz), `PRJ=TOP=mario_basys3`,
  `DERIVED=../dpram.vhd:dpram_vivado.vhd`. `DERIVED` with a path outside `SRC_DIR`
  works with the existing tools (`paths.sh` joins `$ROOT/$SRC_DIR/../dpram.vhd`; patch
  `basys3/dpram_to_dpram_vivado.patch`); no tooling change.
- Core patch `mario_rom_init` (decision D): parameter `ROM_INIT` (default 0) on
  `mario_top`, passed through `mario_main`, `mario_adec`, `mario_video`, `mario_vram`,
  `mario_obj`, `mario_col_pal`, `mario_sound`, `mario_sound_digital`,
  `mario_sound_analog` to the ROM modules of `mario_roms.v`. `DLROM` gets parameter
  `INIT_FILE` (default empty): when set, a `generate` branch adds `initial $readmemh`
  on the upstream array; the default elaborates the upstream module unchanged. The 15
  `DLROM` instances name `mario_<chip>.mem` with `ROM_INIT`. Wave ROM `dpram`: generic
  `init_file` `mario_wav` (through `dpram_vivado.vhd` and `rom_mem.v`, held at 6,144
  words: the reader uses words 0x0000-0x17FF). `dpram.vhd` declares `init_file`
  (unused). Design choice: `$readmemh` in `DLROM` (Verilog array, one file changed)
  instead of routing the 15 ROMs through `dpram` as DK.
- Core patches, Vivado differences (decision E, each as Quartus behaves):
  - `vivado_t80_inputs`: T80pa `BUSRQ_n` tied to 1 (connected empty, Vivado 0).
  - `vivado_port_names`: `mario_top.v` connected `I_ANLG_VOL` of `mario_sound` twice,
    the second time empty (`.I_ANLG_VOL()`, VRFC 10-3633, found by `make elab`), the
    empty one removed; `.p2_low_imp_o()` removed in `m58715ip.v`. Not verified which
    of the two connections Quartus binds: if the empty one, the MiSTer OSD volume
    option has no effect there; the Basys 3 ties the volume to 0 (100 %), which is also
    the value of an open input. To check with `make quartus` (backlog).
  - `vivado_rom_enables` (found by `make audit`): wave ROM `dpram` `enable_a`,
    `enable_b` connected to 1 (omitted, VHDL default 1; Vivado 0: samples never read).
    The other `make audit` CHECK lines: `mario_bram.v` lines 53, 79, 105, 132, 220,
    284, 311 `enable_b` on B ports without address or data connections (unused), and
    `DLROMB` (module not instantiated): no change.
  - `t80_vector_widths`: DK patch text (same `T80.vhd`).
  - `mario_vram.v`, `mario_dma.v` (found by `make elab` lint): file type
    SystemVerilog in the `.xpr` (no core change). `pause.v`, `hiscore.v` not in the
    project (MiSTer top only).
  - `mario_roms.v`: file type SystemVerilog in the `.xpr` (first build, 2026-12-14:
    Synth 8-2510 at lines 32, 57, `DLROM`/`DLROMB` `#(parameter AW,parameter DW)`
    without default values, not allowed in Verilog mode). `make elab` compiles `.v`
    files as SystemVerilog and did not report it (`forks/SPEC.md` section 5,
    `elab`). No other core file has parameters without defaults.
    Since 2026-12-14 `make elab` reports it (`verilog_lint.py no-default-param`).
- Wrapper (build 2, 2026-12-14): `mario_top` was instantiated as `entity
  work.mario_top`; synthesis cannot type the literals (`"0000"`, `(others => '0')`,
  `'0'`) on the ports of a Verilog module (Synth 8-2396, 8-2398, 8-2784). Now a VHDL
  `component` declaration, as the DK wrapper. `make elab` (xelab) accepted the entity
  form: a second difference between `elab` and synthesis in this port.
- `.xpr` (synthesis check, 2026-12-14): the agent script that wrote the file list
  replaced everything from the first to the last `<File>` entry of the Burger Time
  `.xpr`; the last one is the XDC in `constrs_1`. The `sources_1` `<Config>`
  (`TopModule`) and the `constrs_1` fileset were missing (Project 1-127 bad
  constraints, `synth_design -top {}`). Restored from the Burger Time `.xpr`; the
  structure after the wrapper entry now equals it. Builds 1 and 2 ran without the XDC.
  Neither `make elab` nor `make check` reports a missing constraints fileset.
- Synthesis check (`tools/dev/synth.tcl`, 2 threads, copy in `/tmp`, 2026-12-14):
  completed, 0 errors, 0 critical warnings, 129 s. 5029 LUTs, 1687 registers, 246
  F7 muxes, 21 BRAM tiles (17 RAMB36, 8 RAMB18), 7 DSPs. One latch (Synth 8-327):
  `W_8K_Q` in `mario_obj.v:411`, a transparent latch (74LS373 8K) in the upstream
  design, as on MiSTer; no change. Implementation, timing open (user build).
- `make roms` (`basys3/tools/make_mario_roms.sh`, `.py`): download image from the MRA
  (parts by CRC in `mario.zip` and `marioo.zip`, decision B), routed through a model of
  the 17-bit download decode of `mario_roms.v`; 15 byte ROMs and the wave ROM as
  16-bit words. Package `mario_roms_pkg`: `rom_depth`, `rom_width`, `MARIO_SW0`.
- Wrapper `mario_basys3.vhd`: MMCM (48, 24 MHz), `mario_top` with `ROM_INIT => 1`,
  `I_SW1`/`I_SW2` as `emu` (active low; test, player 2 inactive, decision G),
  `joy2way` of `emu` in VHDL (decision I), DIP `MARIO_SW0 xor sw(7:0)` (not inverted,
  as `emu`, decision H), `I_ANLG_VOL` 0, hiscore and pause tied off, `hbl` 8-pixel
  blank delay of `emu` (decision J). Shell `AUDIO_BITS => 16`, `AUDIO_SIGNED => true`,
  `SYS_MHZ => 48`, syncs active low.
- XDC: Burger Time constraints without its generated clocks (none in this core).
- `.xpr`: shell, clk_wiz, `rom_mem.v`, T80 (6 files, as DK), T48 (25 files, as DK),
  16 ROM files and package, `dpram_vivado.vhd`, 20 core Verilog files of `files.qip`
  (not `hiscore.v`, `pause.v`), wrapper.
- Fork files: `Makefile` (from Burnin' Rubber; dependencies `rtl/T80`, `rtl/t48`,
  `rtl/*.v`, `dpram.vhd`), `LICENSE` (DK text), `basys3/build.tcl`,
  `basys3/README.md`, `README.md` section, `.gitignore` entries.
- Checks (2026-12-14): `make roms` (15 ROM files equal the zip parts, wave ROM equals
  the 12,288 MRA sample bytes), `make elab` passed (warnings: port width
  differences as in the MiSTer build, unconnected outputs, missing timescales),
  `make audit` (section above), `make check` passed.

First build (build 3, 2026-12-14): WNS 5.806 ns, WHS 0.060 ns; hardware pass
(user). Open: `make quartus REF=a934eec` (core files changed, `I_ANLG_VOL` binding;
`forks/SPEC.md` section 7 backlog).

## 4. Status

| Date       | Step                        | Result                       |
|------------|-----------------------------|------------------------------|
| 2026-12-14 | survey, plan (sections 2-3) | decisions A-J open           |
| 2026-12-14 | decisions B, G (user)       | Rev G from both zips; P2 off |
| 2026-12-14 | base port (3a)              | roms, elab, audit, check     |
|            |                             | pass                         |
| 2026-12-14 | build 1 (user)              | synthesis failed, Synth      |
|            |                             | 8-2510 `mario_roms.v`; file  |
|            |                             | type SV, elab, check pass    |
| 2026-12-14 | build 2 (user)              | synthesis failed, Synth      |
|            |                             | 8-2396/8-2784 in wrapper;    |
|            |                             | core as component, elab,     |
|            |                             | check pass                   |
| 2026-12-14 | synthesis check (agent)     | `.xpr` without constrs_1 and |
|            |                             | top; restored, elab, check   |
|            |                             | pass                         |
| 2026-12-14 | synthesis check (agent)     | 0 errors, 0 critical; 129 s; |
|            |                             | 5029 LUT, 1687 FF, 21 BRAM,  |
|            |                             | 7 DSP; 1 latch mario_obj     |
| 2026-12-14 | build 3, hardware (user)    | pass; WNS 5.806, WHS 0.060   |
