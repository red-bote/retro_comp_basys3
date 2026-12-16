# Juno First (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a); build and hardware test passed (user, 2026-12-16:
"looks good").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-JunoFirst_MiSTer>              |
| Commit     | `da3b6aa2ed593179f77c3532cc71d2d8fc249496` (2026-10-25)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-JunoFirst.sv` is the MiSTer `emu`        |
| Romsets    | `Juno First.mra` (set `junofrst`); alternative: Gottlieb               |
|            | (`releases/_alternatives/`)                                            |

## 2. Survey (2026-12-16, clone by the agent on user request)

- User, 2026-12-16: "go for Juno First". Clone in
  `MiSTer-devel/Arcade-JunoFirst_MiSTer`, branch `Port-to-Basys-3` from the commit
  above.
- Core: Ace's Konami family (Tutankham, Gyruss, Time Pilot), SystemVerilog. Top
  `rtl/JunoFirst.sv`: main board `JunoFirst_CPU.sv` (encrypted 6809 `KONAMI1`, a
  wrapper over `mc6809isk.v`, as Gyruss's sub CPU; hardware blitter; 32 KB bitmap
  video RAM, 4 KB work RAM; customs `k082`, `k083`, `k501`-`k503`), sound board
  `JunoFirst_SND.sv` (T80s Z80 at 1.79 MHz, one `jt49`, i8039 MCU through
  `t8039_notri` (T48, as Gyruss) with an 8-bit DAC, filters). `mc_stars.vhd` is in
  `rtl/` but not instantiated.
- Clocks: two PLLs on MiSTer. `clk_49m` 49.152 MHz (main PLL, `underclock`
  reconfiguration, off by default) and `clk_8m` 8.000 MHz (`pll_sound`) for the
  i8039 and its ROM. The 49 MHz to 8 MHz crossings are synchronized in the core
  (sound latch 2, IRQ level: 2- and 3-stage registers).
- i8039 program address: low byte latched `always @(negedge mcu_ale)`, a
  logic-made clock (Gyruss: patch `vivado_ale_latch`, parameter `ALE_SYNC`).
- i8039 cold-boot workaround (upstream): reset held about 8.4 s after reset
  (`walker_settle`, 2^26 `clk_8m` cycles) plus a 4096-step ROM walk; upstream notes
  the DAC stays silent without it. Effect on the Basys 3: the 8039 (DAC sound) starts
  about 8.4 s after reset or power-up.
- Quartus define `MISTER_K503=1`.
- Video: 5-bit colour, the same Paulb-nl weighting table in the MiSTer top as Time
  Pilot and Tutankham. Vertical game, shown unrotated.
- ROM loading: run time (`ioctl_*`), decode in `selector` (`rom_loader.sv`). MRA:

| Index | Image          | Parts                         | Size  |
|-------|----------------|-------------------------------|-------|
| 0     | 0x00000-0x05FFF | jfa_b9, jfb_b10, jfc_a10 (program) | 24 KB |
| 0     | 0x06000-0x11FFF | jfc1_a4 ... jfc6_a9 (banked)  | 48 KB |
| 0     | 0x12000-0x17FFF | jfs3_c7, jfs4_d7, jfs5_e7 (blitter) | 24 KB |
| 1     | 0x0000-0x0FFF  | jfs1_j3 (sound Z80)           | 4 KB  |
| 2     | 0x0000-0x0FFF  | jfs2_p4 (i8039)               | 4 KB  |

- DIP switches: MRA default `FF,73` (bank 0 coinage 1c/1cr both slots; bank 1
  lives 3, upright, difficulty 1 easiest, demo sounds on). Passed to the core
  without inversion (`{dip_sw[1], dip_sw[0]}`), unlike Tutankham.
- Controls: 4-way joystick, fire and warp (2 buttons); start 1/2, coin.
- Block RAM estimate: 12 x 8 KB ROM (24 RAMB36), sound Z80 and i8039 ROM 4 KB each
  (2), video RAM 32 KB (8), work RAM 4 KB (1), sound RAM 1 KB (0.5): about 36 of 50.
- Known Vivado fixes of the family: `vivado_output_ports` (`jtframe_frac_cen` `cen`
  with `9'bZZZZZZZZZ`, `JunoFirst_SND.sv:97`), `vivado_t80s_inputs` (sound T80s
  `WAIT_n`, `NMI_n`, `BUSRQ_n` unconnected), `vivado_ale_latch`; others where
  `make elab` or synthesis shows them. T80 already has the 9-bit `ioq` mask.

## 3. Plan and assumptions (approved by the user, 2026-12-16: "As proposed, with clock
option B1")

Approach as Tutankham and Gyruss, on the shared shell.

- A. Fresh port, one set `junofrst`, no `SET` variable. Gottlieb set later on
  request.
- B. Clocks: one MMCM, three outputs.
  - B1 (recommended): the Tutankham VCO, `DIVCLK_DIVIDE` 3, `CLKFBOUT_MULT_F` 29.5
    (983.33 MHz): 49.1667 MHz `clk_49m` (/20, +0.03 %), 24.5833 MHz scan doubler
    (/40), 7.9946 MHz `clk_8m` (/123, -0.07 %).
  - B2: VCO 984 MHz (`DIVCLK_DIVIDE` 5, `CLKFBOUT_MULT_F` 49.2): 49.2 MHz (/20,
    +0.10 %), 24.6 MHz (/40), 8.000 MHz exact (/123).
  - `clk_8m` stays a clock, as upstream (no core change to a clock enable). XDC:
    `clk_49m` and `clk_8m` asynchronous clock groups (the core synchronizes the
    crossings), as the M62 `clock_e` group.
- C. Verilog define `MISTER_K503=1`. `mc6809isk.v` file type SystemVerilog (Gyruss).
- D. Core changes, behind parameters with the upstream default:
  - `junofirst_rom_init`: `ROM_INIT` through `JunoFirst`, `JunoFirst_CPU`,
    `JunoFirst_SND`; ROM modules pass contents names as `init_file` (Tutankham's
    `INIT_FILE` form for the shared `eprom_8k`/`eprom_4k` modules).
  - `vivado_ale_latch`: parameter `ALE_SYNC` (default 0, upstream `negedge`); 1 =
    address register loads `mcu_db_o` on `clk_8m` while ALE is high (Gyruss form).
  - `vivado_output_ports`, `vivado_t80s_inputs`, others where elaboration or the
    first synthesis shows them.
  - The cold-boot delay stays as upstream (8039 sound about 8.4 s after reset).
- E. `dpram_dc_vivado.vhd` (DERIVED), `rom_mem.v` (`B3_COMMON`), as Tutankham.
- F. DIP switches: sw0-sw7 XOR bank 1 default 0x73 (lives, cabinet, difficulty,
  demo sounds); bank 0 coinage at 0xFF (1 coin 1 credit).
- G. Colours: the MiSTer weighting table, upper 6 bits to the shell (Tutankham).
- H. Controls: player 2 on the player 1 controls. Keyboard: fire Left Ctrl, warp X.
  Joystick: fire = fire; sw12 CX78+ mode (TP84 form): left button fire, right
  button warp. Coin btnU and key 5, service btnD (held).
- I. Audio: core `sound` (16-bit signed) to the shell, `AUDIO_SIGNED`.
- J. Hiscore, pause, screen centering, flip, `debug_p1` tied off or open.

Steps: `machine.conf` (pin archive, `CLK3_MHZ`, `MMCM_O2`); meta patches from
Tutankham; core patches; wrapper `junofirst_basys3.vhd`; XDC; `.xpr`; ROM scripts
from the MRA images through a model of `selector`; `make roms`, `make elab`,
`make audit`, `make check`; build and hardware test by the user.

## 3a. Base port (2026-12-16)

- `machine.conf`: Tutankham's plus `CLK3_MHZ=7.99458`, `MMCM_O2=123` (clock B1);
  archive pinned (SHA-256 of the GitHub zip of `da3b6aa`).
- Templates: Tutankham for the meta patches, wrapper, XDC, `Makefile`, `build.tcl`,
  ROM scripts, READMEs, `.xpr`. `.xpr`: Tutankham's list with the 14 ROM files,
  without `k084.sv`, `mc6809i.v`, `mc6809e.v`; T48 (25 files) and `KONAMI1.sv`,
  `mc6809isk.v` (SystemVerilog) from the Gyruss project; then `make diffs`.
- Core patches (glob order; the sound board ones recorded one at a time, each on the
  earlier ones):
  - `junofirst_rom_init` (assumption D): `ROM_INIT` through `JunoFirst`,
    `JunoFirst_CPU`, `JunoFirst_SND`; `eprom_8k` and `eprom_4k` parameter
    `INIT_FILE` (default " "); instances `jf_p1`-`jf_p3`, `jf_c1`-`jf_c6`,
    `jf_s3`-`jf_s5`, `jf_snd`, `jf_mcu`. `eprom_7` unused upstream, unchanged.
  - `vivado_ale_latch`: parameter `ALE_SYNC` through `JunoFirst` and
    `JunoFirst_SND`; 1 = `mcu_pcad_latch` loads `mcu_db_o` on `clk_8m` while ALE is
    high (Gyruss form, `clk_8m` instead of `clk_49m`: the T48 runs on `clk_8m`).
  - `vivado_output_ports`: `jtframe_frac_cen` `cen` on a vector wire.
  - `vivado_t80s_inputs`: sound T80s `WAIT_n`, `NMI_n`, `BUSRQ_n` tied to 1.
  - Not needed: `snd_procedural_logic` (no procedural assignment to a wire in
    `JunoFirst_SND.sv`), T80 patches (as Tutankham).
- Wrapper `junofirst_basys3.vhd` (Tutankham form): `clk_out3` = `clk_8m`;
  `ROM_INIT => 1`, `ALE_SYNC => 1`; `dip_sw = (x"73" xor sw(7 downto 0)) & x"FF"`
  (not inverted, as the MiSTer top); fire = Left Ctrl or pad A, warp = X or pad B
  (active low); CX78+ on sw12 (TP84 form); `debug_p1` open; others tied off.
- XDC: Tutankham's plus `set_clock_groups -asynchronous` between `clk_out3` and
  `clk_out1` of `clk_wiz_0` (crossings as upstream, see section 2).
- ROM generator: MRA indexes 0, 1, 2 through a model of `selector`, `sndrom_cs_i`,
  `mcurom_cs_i`; 14 files compared with their zip parts: equal.
- DIP bank 1 bit 7 (demo sounds): MRA `ids` list value 0 as Off, the MRA comment
  and the default 0x73 as on; README states the default bit only (not verified).
- Checks: `make roms`; `make elab` passed (width and unconnected-port warnings of
  upstream instances); `make audit`: only inputs with default 0 and `byteena`;
  `make check` passed.

## 3b. Build and hardware (2026-12-16)

- Build (user, fork commit `a4ffc2e`): WNS 0.192 ns, WHS 0.046 ns; 5652 LUTs (9 LUT
  RAM), 1924 FFs, 37.5 block RAM tiles, 1 DSP (`metrics.csv`). WNS margin small; the
  limiting path not analysed (no timing summary file from the Time Pilot form
  `Makefile`).
- Hardware (user): "looks good".

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | clone, survey, plan          | approved, clocks B1          |
| 2026-12-16 | base port (3a)               | roms, elab, audit, check     |
| 2026-12-16 | build, hardware test (user)  | pass, WNS 0.192, WHS 0.046   |
