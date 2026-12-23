# Exerion (MiSTer) Basys 3 port: porting specification

Status: hardware pass after the clock-enable rewrite (sections 3d-3f).

Selected outside the shortlist of `forks/MiSTer-devel/SURVEY.md` 7.3 (user,
2026-12-21: "exerion is good", from the agent's list of unported class A cores
without spinner, paddle or gun).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Exerion_MiSTer>                  |
| Commit     | `6321d04f2c990a0509d21fbf9f03bd8969f8e907` (2026-12-11)                  |
| SRC_DIR    | `rtl`; root file `Arcade-Exerion.sv` (MiSTer `emu`); `modules/cpu-T80`,  |
|            | `modules/sound-jt49`                                                     |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project, Verilog                  |
| Board top  | none for the Basys 3; core `exerion_fpga` (`rtl/excore.v`)               |
| Romset     | `exeriont` (one MRA, "Exerion (Taito)"; parent `exerion`)                |
| License    | root `LICENSE` GPL-3.0; jtframe files and jt49 GPL-3.0; T80 BSD-style    |

## 2. Survey (2026-12-21, agent, clone `MiSTer-devel/Arcade-Exerion_MiSTer`, branch `Port-to-Basys-3` from the commit above)

- Core by Anton Gale: a gate-level model of the Jaleco board schematic (TTL modules
  in `rtl/ttl_chips.v`). Z80 x2 (`T80pa`: main, background), AY x2 (`jt49_bus`,
  `jtframe_jt49_filters`, FIR table `firjt49.hex`), mono sound on both channels.
- Clocks (MiSTer PLL from 50 MHz): `clk_sys` 20 MHz, `clk_sys40` 40 MHz, `clkaudio`
  53.333 MHz (both Z80 with `CEN_p`/`CEN_n` 3.33 MHz, AY 1.67 MHz enables). Board
  XTAL 19.968 MHz (MAME); MiSTer uses 20.
- Derived and gated clocks inside the core (about 30 processes):
  - `clk2_6MHZ` (6.67 MHz pixel clock, `ls107` divider on `clk_sys`, inverted):
    video counters, sprite and background logic; also `core_pix_clk`, the MiSTer
    `ce_pix`.
  - Counter bits and strobes: `pixH[1]`, `pixH[2]`, `P[1..4]`, `SLD[0..7]`, `CDCK`,
    `nVDSP`, `sp10_CK`, `sp11_CK`, `spnH4CA`, `U10nRCO`; CPU I/O strobes `IO1`, `IO2`.
  - Combinational clocks: `L4B/D/E/H_clk2 = nr2UP ^ BG4xaddrL[1]`.
  - Asynchronous set/reset: `U9F_A_q` (`posedge U10nRCO or negedge RAMB or negedge
    spRAMsel`), `U9F_B_nq`.
- ROMs (`rtl/rom_loader.sv`, `eprom_1`-`eprom_8` on `dpram_dc`, download by
  address, `selector`): bg graphics 4 x 8 KB (0x00000-0x07FFF), sprites 16 KB
  (0x08000), bg program 8 KB (0x0C000), fg characters 8 KB (0x0E000), main program
  24 KB (0x10000, in a 32 KB block). About 88 KB. The file's header comment gives
  older addresses (bg program 0x0A000); the selector is used. MRA applies 11 byte
  patches to the main program.
- PROMs: `rtl/exer_roms.v` `$readmemh("roms/prom*.txt")` from files in the upstream
  repository (5 PROMs, 32-256 entries); the MRA's `prom5.4p`/`prom6.4s` are the
  Taito main program, not colour PROMs.
- RAMs: `dpram_dc.vhd` (Quartus `altsyncram`, Z80A work RAM), `exer_ram.v`
  (`m6116_ram`, `m2114_ram`, `m2511_ram_4`, `ls89_ram_x2`: inferable arrays).
- Video: 3/3/2 RGB, active-low syncs to `arcade_video` (`HSync(~hs)`). Vertical
  (cw). `FLIP` input (OSD flip XOR the game's cocktail flip).
- Inputs: `CONTROLS` 9 bits active low `{coin, start2, start1, shoot2, shoot, left,
  right, down, up}`; `DIP1 = sw[1]`, `DIP2 = sw[2]` (MRA bits 8-18, 11 bits; default
  `FF,0A,00`). 8-way joystick, two buttons.
- Not core: `hiscore.v`, `pause.v` (MiSTer top), `screen_rotate`.
- `files.qip` names `modules/cpu-t80` (directory `cpu-T80`): Quartus on a
  case-insensitive file system only; not used by the Basys 3 project.
- Romsets local: `exerion.zip`, `exeriont.zip` (merged set as the MRA).
- Line endings: LF.

## 3. Plan and assumptions (approved, 2026-12-21)

Approved by the user, 2026-12-21: "go with keeping upstream clocks, run the synthesis
check" (B option 1; synthesis-only check before the build).

- A. Set: `exeriont` (one MRA). `make roms` applies the MRA parts and patches.
- B. Clocking (user decision):
  1. (Recommended) Keep the upstream clocks and the derived clocks unchanged, as the
     Centipede, Missile Command and DK Jr ports. One MMCM, VCO 960 MHz (100 / 5 x
     48), all outputs exact: O0 48 -> 20 MHz `clk_sys`, O1 24 -> 40 MHz `clk_sys40`,
     O2 18 -> 53.333 MHz `clkaudio`, O3 36 -> 26.667 MHz shell `clk_vid` (4 x
     6.667 MHz). XDC: generated clock for `clk2_6MHZ`; the other derived clocks
     checked with `check_timing` and constrained only where the report needs it.
     Core patch only on an observed fault (Centipede 3c precedent).
  2. Rewrite the derived clocks to clock enables on `clk_sys`/`clk_sys40`: core
     patch over about 30 processes and the `ls107` / `ttl_7474` models, xsim
     comparison against the upstream core. Cleaner timing; large change to a
     gate-level model.
- C. Pixel rate 6.667 MHz (20 / 3); the shell samples at `clk_vid` / 4 = 6.667 MHz.
- D. ROMs: `DERIVED=rom_loader.sv:rom_loader_vivado.sv`: `eprom_1`-`eprom_8` keep
  their ports, `dpram_dc` replaced by `rom_mem.v` (`B3_COMMON`, one clock latency)
  with `exerion_<rom>.mem` files; the download ports stay unconnected inside.
  `DERIVED=dpram_dc.vhd:dpram_dc_vivado.vhd` (inferable dual-port RAM, as the
  Phoenix `dpram_vivado.vhd`). PROM text files and `firjt49.hex` added to the
  `.xpr` as upstream (`$readmemh` paths unchanged).
  `make_exerion_roms.py`: `.mem` per ROM from the MRA image (patches applied).
- E. Wrapper `exerion_basys3.vhd` (new): `CONTROLS` from the shell joystick bits;
  button 1 (shoot) Left Ctrl, Space, JXADC fire, CX78+ left; button 2 (shoot2) X,
  CX78+ right; coin, starts as the other ports.
- F. CX78+ two-button pad on sw12 (TP84 form).
- G. DIP switches: sw0-sw10 = MRA bits 8-18 (`DIP1` bits 0-7, `DIP2` bits 0-2),
  down = MRA default (`DIP1 x"0A"`, `DIP2 x"00"`).
- H. Video: 3/3/2 to the shell's 4-bit guns (bit replication); syncs as the MiSTer
  top (active low into `arcade_video`). Orientation (shell SPEC 17): cw game,
  `FLIP` '0' (top on the left), checked on hardware.
- I. Sound: `audio_l` (16 bit signed; `audio_r` equal).
- J. Not ported: high score, pause.
- K. Fork files: `Makefile` (`SET ?= exeriont`), root `LICENSE` note (GPL-3.0
  upstream; Basys 3 additions per `.agent/rules` copyright), `README.md` section,
  `.gitignore`, `basys3/build.tcl`, `basys3/README.md`, `make_exerion_roms.sh`/`.py`.

Steps: `machine.conf` (pin archive, four MMCM outputs); derived ROM loader and RAM;
wrapper; `make roms`, `make elab`, `make audit`, `make check`; synthesis-only check
if the user agrees; build and hardware test by the user.

## 3a. Base port (2026-12-21)

- `machine.conf`: four MMCM outputs from VCO 960 MHz (D 5, M 48): O0 48 -> 20 MHz
  `clk_sys`, O1 36 -> 26.6667 MHz `clk_vid`, O2 24 -> 40 MHz, O3 18 -> 53.3333 MHz;
  `DERIVED` `rom_loader.sv` and `dpram_dc.vhd`; `B3_COMMON="rom_mem.v"`;
  `B3_SHELL=1`; archive pinned (`modules/` included, no submodules).
- Meta seeded from Phoenix. Upstream has a root `LICENSE` (GPL-3.0): the port's MIT
  terms in `basys3/LICENSE` (10-Yard Fight form, `fork_license` patch creates it);
  `.gitignore` and `README.md` patches written for this repository.
- `rom_loader_vivado.sv` (D): in `eprom_1`-`eprom_8` the download `dpram_dc` replaced
  by `rom_mem` (`exerion_eprom<n>.mem`, `PORT_B` 0); module ports and the extra
  output register of `eprom_1`-`eprom_4` unchanged; `selector` and the unused
  `color_prom_*` modules unchanged.
- `dpram_dc_vivado.vhd`: the Gyruss / Time Pilot copy (same `dpram_dc.vhd`) cut to
  the RAM branch (no `init_file`, no package).
- `make_exerion_roms.py`: image 0x16000 from the MRA parts, MRA `<patch>` bytes
  applied (checked: 0x10244 = FE); 8 `.mem` files; package `exerion_roms_pkg`
  (`DIP1_DEFAULT` 0A, `DIP2_DEFAULT` 00, `GAME`).
- Wrapper `exerion_basys3.vhd` (Phoenix form): `CONTROLS` active low as the MiSTer
  top; `DIP1 = DIP1_DEFAULT xor sw(7..0)`, `DIP2 = DIP2_DEFAULT xor sw(10..8)`;
  `FLIP` '0'; syncs active low into the shell (core `H_SYNC`, `V_SYNC` active low);
  3-3-2 RGB `expand6`; `audio_l` 16 bit signed; shell `clk_sys` 20 MHz.
- `.xpr`: T80 (`modules/cpu-T80`, `T80pa`), jt49 (`modules/sound-jt49/hdl`), jtframe
  filters and `firjt49.hex`, core files, `rtl/roms/*.txt` PROM files, 8 `.mem` files.
- Checks: `make roms` (`exeriont`); `make elab` passed (unconnected `m1_n`, `IOA_in`
  warnings, upstream); `make audit`: CHECK items only for `byteena` (not used by the
  Vivado RAM copy) and the uninstantiated `color_prom_*` modules; T80 `dir`,
  `dirset`, `out0`, `r800_mode` default '0'. `make diffs`; `make check` passed.
- Note: `pixH <= 9'b00101100z` (excore.v line count reload): the `z` bit; Quartus
  and Vivado both read it as 0 (count from 88).

## 3b. Synthesis-only check (2026-12-21)

- Run 1: `synth_design` failed: Synth 8-91 "ambiguous clock in event control"
  (`rtl/excore.v` line 484; line 483 same form). The two flip-flops with
  asynchronous preset/clear (`U9F_A_q`, `U9F_B_nq`) assign through `?:`; Vivado
  needs `if`/`else`. All `$readmemh` files found (`.mem`, `rtl/roms/*.txt`).
- Fix: core patch `vivado_async_flops` (`rtl/excore.v`): `if (!RAMB) ... else if
  (!spRAMsel) ... else ...` and `if (!RAMB) U9F_B_nq <= 0; else U9F_B_nq <=
  ~spnH8CA` (upstream `~(1)` = 0 under preset). Same function; MiSTer unaffected.
  Vivado compatibility fix, not a behaviour change (plan B option 1 holds).
- Run 2 (with the fix): `synth_design` completed. 24 RAMB36 + 9 RAMB18 (28.5
  tiles), 5987 LUT, 3768 FF, 1 LDCE (`U9F_A`, preset and clear), 9 BUFG, 2 DSP. All
  `$readmemh` files read. 4 critical warnings Synth 8-295 (timing loop):
  `check_timing` on the checkpoint (`xdc_check.tcl`): 4 combinational loops in
  `core/U2A_A/one_shot_clear_*` LUTs = the four `async_preset_counter` instances
  (`rtl/ttl_chips.v`, background layers L8-L11): `always @(*) one_shot <= (load |
  one_shot) & !one_shot_clear`, a set/reset latch from combinational feedback.
  `write_bitstream` stops on DRC LUTLP-1 for such loops (TP84 build 2, BluePrint
  builds 1-2).
- `pixH <= 9'b00101100z`: Vivado builds `pixH_tristate_oe_reg[0..3]` registers, which
  drive the clock pins of the logic on `pixH[1]`, `pixH[2]`; no message in the log.
  The upstream comment gives the count "from 88 to 511" (88 = `9'b001011000`, z bit
  0).
- `check_timing` no_clock: 1255 pins on derived clocks (pixel clock `U2A_A/q_reg`,
  `P_reg`, `clksp_10MHZ_reg`, `cpuclk_3p33_reg`, Z80 address bits, `SLD`, ...),
  untimed. Upstream SDC: `derive_pll_clocks` only (the MiSTer build leaves them
  untimed too).
- User decision (2026-12-21: "use the latch form and patch the z bit to 0"):
  - `vivado_one_shot_latch` (`rtl/ttl_chips.v`): `if (one_shot_clear) one_shot <= 0;
    else if (load) one_shot <= 1;` in `always @(*)`: the same set/reset equation
    (clear dominant), a latch (LDCE) instead of LUT feedback. Unconditional (same
    function on Quartus).
  - `vivado_async_flops` (`rtl/excore.v`) extended: `pixH <= 9'b001011000` (z bit 0,
    count from 88 as the upstream comment).
  - Derived clocks stay untimed, as upstream (B option 1).
- Run 3 (both fixes): `synth_design` completed, 0 critical warnings, 0 errors.
  `check_timing`: loops 0, latch loops 0; no `pixH_tristate` registers. 24 RAMB36 + 9
  RAMB18 (28.5 tiles), 5973 LUT, 3767 FF, 5 LDCE (4 `one_shot` latches, `U9F_A`),
  8 BUFG, 2 DSP. Derived clocks untimed (no_clock), as upstream.

## 3c. Build 1 and hardware test (user, 2026-12-22)

- User: "There is video display glitching." Details (user): entire screen; sprites
  and tiles ghosted / mirrored left-right; during game play; btnC no change; game
  otherwise works (coin, play, sound).
- Routed timing (`basys3/exerion_basys3_exeriont_timing.rpt`): WNS -1.723 ns, TNS
  -33.728 ns, 31 failing endpoints, WHS 0.038. Intra-clock all met (53.333 MHz WNS
  1.714). Failing: `clk_out4` (53.333) -> `clk_out1` (20 MHz), requirement 6.25 ns
  (93.75 -> 100 ns edges):
  - 29: audio, `core/u_filters1/u_fir/l_out_reg` (53.333) into the shell volume
    multiplier `shell/gain_prod_reg` (DSP48, shell `clk_sys` 20 MHz). Wrapper
    clocking: the core's audio comes from `clkaudio`, the shell runs on 20 MHz.
  - 2: reset, `shell/core_rst_reg` (20 MHz) into the Z80A asynchronous clears
    (`WZ_reg` CLR, 53.333 MHz).
  - None on the video path; the video logic on the derived clocks is untimed.
- Trial generated clocks on the routed checkpoint (`xdc_check.tcl`, untracked XDC in
  `/tmp/exerion_rt`): pixel clock `pix6` (`core/U2A_A/q_reg/Q`, ls107 on the falling
  20 MHz edge, divide 3), sprite pulses `sp10`/`sp10n` (`clksp_10MHZ(n)_reg`, 40 MHz,
  edges 1 3 9), `cpu3`, `ay1`. Hold fails into the derived domains:

  | From     | To    | WHS (ns) | Failing / total |
  |----------|-------|----------|-----------------|
  | 40 MHz   | pix6  | -3.543   | 132 / 132       |
  | 20 MHz   | pix6  | -3.298   | 47 / 63         |
  | 53.3 MHz | pix6  | -3.657   | 16 / 16         |
  | sp10     | pix6  | -1.687   | 18 / 18         |
  | 20 MHz   | sp10  | -2.783   | 26 / 26         |
  | 40 MHz   | sp10  | -3.183   | 16 / 24         |
  | 53.3 MHz | sp10  | -2.611   | 32 / 32         |
  | 53.3 MHz | cpu3  | -4.507   | 4 / 4           |

  Endpoints (top 10 per group): sprite line-buffer address counters
  (`spramaddrb_10/11_cnt`, gated clocks `sp10_CK`/`sp11_CK`), `spbitdata_10/11`,
  `U11H`/`U12H` counters, background address latches (`BG4xaddr*`), the `one_shot`
  latches, `IOA0-3`.
- Cause: the derived clocks leave fabric registers or LUTs through a BUFG or local
  routing, 3-4 ns after the MMCM clock edge that launches their data: data launched
  at the same edge reaches some capture registers before the derived edge (new
  value), others after (old value), per bit and per route. In a zero-delay
  simulation the derived edge follows in a later delta (new value). Same class as
  Centipede 3c, over many more clocks, and gated clocks (`sp10_CK = clksp_10MHZ |
  U9F_B_nq | U9F_A_q` muxed with the pixel clock) besides.
- User decision (2026-12-22: "go with the clock enable rewrite"): decision B option 2
  replaces option 1: derived and gated clocks of the core rewritten to clock enables
  on the MMCM clocks, checked by xsim against the upstream core. Wrapper: audio
  resampled to the shell clock, reset synchronized per clock domain. Design and
  steps: section 3d.

## 3d. Clock-enable rewrite (design, 2026-12-22)

- Files: `DERIVED` copies `rtl/excore.v:excore_vivado.v`,
  `rtl/exer_background.v:exer_background_vivado.v` (forks `SPEC.md` 3e, Centipede
  `trackball_vivado.v`), in the `.xpr` in place of the core files. `rtl/excore.v`
  and `rtl/ttl_chips.v` return to upstream: the core patches `vivado_async_flops`
  and `vivado_one_shot_latch` (3b) are withdrawn, their changes move into the
  derived copies. The derived copies do not instantiate `ls107`,
  `async_preset_counter` or `ttl_7474`. Refactoring over effort: one Basys 3 copy
  per file instead of `ifdef` blocks over about 30 processes.
- Clock domains of the derived core:
  - `clk_sys40` (40 MHz): all video logic. The `clk_sys` (20 MHz) processes of the
    core move here with enables `ce20p` / `ce20n` (virtual 20 MHz rising / falling
    edge, a toggle register); the core no longer uses `clk_sys`.
  - `clkaudio` (53.333 MHz): both Z80s, both AY, filters, as upstream.
  - Every edge of a derived or gated clock becomes an enable on its base clock.
- Transform per derived-clock process, two forms:
  - Look-ahead: the edge computed from the state before the base edge (pixel clock
    from the `ls107` pair, `clksp_10MHZ(n)`, `cpuclk_3p33`, `ayclk_1p66`): the
    process runs at the same base edge. Same result as the zero-delay simulation
    where its data does not change at that edge.
  - Edge detection (`x & ~x_d`): the process runs one base cycle later and reads
    the values after the edge, as the simulation does; its outputs are one cycle
    late. Used for edges of signals derived from other derived-clock registers
    (`P[1-4]`, `SLD`, `CDCK`, `L4x_clk1/2`, `U12H_cnt[1]`, `U10nRCO`, `spnH4CA`).
  - Asynchronous preset/clear (`U9F_A`, `U9F_B`, `U8T_B`): synchronous on
    `clk_sys40`; `RAMB` (decode of the Z80A address, `clkaudio`) registered there.
  - `one_shot` (set/reset latch): register on `clk_sys40`.
  - `IO1`, `IO2` (latches clocked by a decode of the Z80A address): `clkaudio`,
    edge detection of the decode, data `Z80A_databus_out` (stable until the next
    T80 enable, 8 `clkaudio` cycles).
  - Gated line-buffer clocks and write strobes (`sp10/11_CK`, `sp10/11_WE`): from
    the enables, aligned with the address counters.
- Verification (dev only): `sim/run.sh`, `sim/exerion_equiv_tb.v` (Bank Panic
  pattern): reference = pristine upstream `rtl/` (modules renamed `ref_*`; the
  `pixH` z bit as 0, xsim would propagate X), device = the derived copies; same
  ROM images (`.mem`), clocks with common rising edges (as the MMCM), inputs.
  Compared per pixel (each core's pixel clock): RGB, syncs, blanks; and per CPU
  cycle: Z80A address and data; audio. Frames written as PPM for inspection.
  Mismatches analyzed per process; result recorded here.
- Wrapper (3c failing paths): audio registered on `clock_20` before the shell;
  reset synchronized into `clkaudio` and `clk_sys40` (2 flip-flops each).
- Steps: (1) harness with the reference only (pictures, run time per frame);
  (2) derived copies; (3) equivalence runs, fixes; (4) elab, check, synthesis
  check with generated-clock check (no derived clocks left: `check_timing`
  no_clock 0); (5) user build and hardware test.

## 3e. Clock-enable rewrite (implementation, 2026-12-22)

- `rtl/excore.v`, `rtl/ttl_chips.v` restored to upstream (`patch -R` of the two core
  patches, compared with the pinned archive); `patches/vivado_async_flops.patch`,
  `patches/vivado_one_shot_latch.patch` removed. `machine.conf` `DERIVED` adds
  `excore.v:excore_vivado.v exer_background.v:exer_background_vivado.v`; `.xpr` lists
  the copies in place of the core files. `make diffs`: `excore_to_excore_vivado`,
  `exer_background_to_exer_background_vivado`. `make check`, `make elab` passed.
- Per process (3d forms):

  | Process (upstream clock)                   | Form, enable                            |
  |--------------------------------------------|-----------------------------------------|
  | pixel (`clk2_6MHZ`), `ZB`, colour          | look-ahead, `pce`                       |
  | `nCOIN` (`posedge nVDSP`)                  | look-ahead, `nVDSP_nx`                  |
  | `vramdata0out`, `u7K_data`, `U7L` (`pixH`) | look-ahead, `pixH_nx`                   |
  | `clksp_10MHZ` rise / fall, `clksp_10MHZn`  | look-ahead, `cen40cnt[1:0]` 0/1/2       |
  | `U9F_A` (`U10nRCO`), `U9F_B` (`spnH4CA`)   | look-ahead, next values                 |
  | `P[1-4]` registers                         | edge detection (`P_d`)                  |
  | `U8H_Q` (`negedge U12H_cnt[1]`)            | edge detection                          |
  | line-buffer counters (`sp10/11_CK`)        | look-ahead, zero-delay steps            |
  | `IOA0-3` (`cpuclk_3p33`), timer (`ayclk`)  | look-ahead, `cencnt`                    |
  | `IO1`, `IO2` latches                       | edge detection on `clkaudio`            |
  | `U3K_Q` (`CDCK`), `BG4x` H/base (`SLD`)    | edge detection                          |
  | `U8T_B` (`SNHI`, clear `nVDSP`)            | edge detection, register                |
  | `U5x_out`, layer counters (`L4x_clk1/2`)   | look-ahead `BG4xaddrL_nx`, `nr2UP` edge |
  | `one_shot`, load (`async_preset_counter`)  | register; load edge detection           |

  `pce = U2A_Aq & ~U2A_Aqi`: the pixel clock rises at this `clk_sys40` edge.
  Unchanged: `ls107` pixel divider (clk_sys rising and falling edges), the `clk_sys`
  processes (`rpixelbusH/V`, `SNHI`, `rSSEL`, `fgramaddr`, `U8K`, ROM `u6k`, PROM
  `L8`). `clk2_6MHZ` stays as a level (line-buffer write strobes, `SLSE`).
- Wrapper: reset (shell, `clock_20`) through 2 registers on `clock_53`; sound
  registered on `clock_20` before the shell.
- Equivalence (`sim/run.sh`, `sim/exerion_equiv_tb.v`; 34 s per frame with both
  cores, 14 s reference only): registers without an initial value set to 0 (as on
  the FPGA), RAMs 0; the rewrite takes the reference state at 1 ns (the reference
  counts one pixel clock edge at the X to 1 transition of time 0). Run 1 (5 frames,
  no input): 0 of 3256449 video cycles and 0 CPU/sound cycles differ. These frames
  show only text: the game spends about 170 frames in its start-up (5FE0 vertical
  blank wait called with C = 60, security chip check on AY 12V port A, 5 x 20 frame
  waits) before it reads the start button; backgrounds and sprites need a longer run.
- Synthesis-only check (agent, 2026-12-22): 0 critical warnings, 0 errors. 24
  RAMB36 + 9 RAMB18, 5943 LUT, 3801 FF, no latch, 5 BUFG (MMCM outputs only), 2 DSP.
  `check_timing` on the checkpoint: no_clock 0, generated_clocks 0, loops 0, latch
  loops 0, unconstrained internal endpoints 0: every register on an MMCM clock.
  Estimated timing (synthesis, before placement): setup WNS +0.255 ns (40 to 53.333
  MHz crossing, 6.25 ns requirement; 53.333 to 40 MHz +1.681 ns); hold negative before
  routing (-0.214 ns, the router adds delay). Routed figures from the user build.

## 3f. Build 2 and hardware test (user, 2026-12-22)

- Build of the clock-enable rewrite (3e): routed WNS +0.464 ns, WHS +0.047 ns, 5065
  LUT, 3814 FF, 8 LUTRAM, 28.5 BRAM, 2 DSP (`metrics.csv`).
- Hardware (user): "Looks good"; the build 1 ghosting gone.
- The long equivalence run (gameplay, about 300 frames, 2.8 h) was not run; hardware
  test passed first. Backlog item if a fault appears.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-21 | clone, survey, plan          | plan proposed (section 3)    |
| 2026-12-21 | plan, B option 1             | approved (user)              |
| 2026-12-21 | base port, elab, audit, check| passed                       |
| 2026-12-21 | synthesis run 1              | failed, Synth 8-91 (3b)      |
| 2026-12-21 | synthesis run 2              | 4 loops, z bit (3b)          |
| 2026-12-21 | latch form, z bit 0; run 3   | passed, no loop              |
| 2026-12-22 | build 1, hardware (user)     | video glitches, WNS -1.723   |
| 2026-12-22 | clock-enable rewrite         | approved (user), in progress |
| 2026-12-22 | rewrite, check, elab, sim    | 5 frames, 0 differences (3e) |
| 2026-12-22 | build 2, hardware (user)     | pass, WNS +0.464 (3f)        |
