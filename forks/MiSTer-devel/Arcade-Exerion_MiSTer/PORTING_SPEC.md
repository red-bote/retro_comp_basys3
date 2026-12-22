# Exerion (MiSTer) Basys 3 port: porting specification

Status: base port done (3a), synthesis-only check passed after Vivado core fixes
(3b); bitstream build and hardware test by the user next.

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

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-21 | clone, survey, plan          | plan proposed (section 3)    |
| 2026-12-21 | plan, B option 1             | approved (user)              |
| 2026-12-21 | base port, elab, audit, check| passed                       |
| 2026-12-21 | synthesis run 1              | failed, Synth 8-91 (3b)      |
| 2026-12-21 | synthesis run 2              | 4 loops, z bit (3b)          |
| 2026-12-21 | latch form, z bit 0; run 3   | passed, no loop              |
