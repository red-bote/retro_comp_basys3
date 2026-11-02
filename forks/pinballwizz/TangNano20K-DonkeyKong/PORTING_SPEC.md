# Donkey Kong Basys 3 port: porting specification

Status: stage 1 (direct port) sources complete, `make check` passed (2026-11-02). First
Vivado build and hardware test pending.

## 1. Upstream

| Item       | Value                                                              |
|------------|--------------------------------------------------------------------|
| Repository | <https://github.com/pinballwizz/TangNano20K-DonkeyKong>            |
| Commit     | `d28b417b843134b742264290c721548ba204caba` (2025-12-27)            |
| Archive    | `archive/d28b417b843134b742264290c721548ba204caba.zip`             |
| ZIP_SHA256 | `54703c0bf5875c405809068b33a591e095dea9eca8f3ae84f67db6e8d93cce3f` |
| SRC_DIR    | `TN20K-DonkeyKong`                                                 |
| Board top  | `src/TN20K-DonkeyKong.vhd` (entity `dkong_tn20k`)                  |
| Romset     | `dkong.zip` (MAME), supplied by the user                           |
| License    | none in the repository, core headers: freeware, non-commercial     |

Survey (clone in `/tmp/dk_survey`):

- Core: Katsumi Degawa Donkey Kong, VHDL (`src/dkong/*.vhd`, 9 files). The DKJr port
  core is the gaz68 Verilog derivative. DKJr core patches do not apply. The fault
  classes and fixes carry over (DKJr PORTING_SPEC 2.5-2.8).
- CPUs: T80 (`src/t80`, `T80as`), T48 (`src/t48`, `i8035ip.vhd`).
- Gowin primitives: `Gowin_rPLL` (board top), `Gowin_SP`, `Gowin_SP2`, `Gowin_SP3`,
  `Gowin_SP5`, `Gowin_DPB` (`dkong_main`, `dkong_obj`, `dkong_vram`, `i8035ip`).
- Clocks: board top derives `clock_12` from `clock_25` by a toggle FF. Core clocks on
  data-derived signals: `H_CNT_r(0)`, `V_CLK`, `I_H_CNT(0/2/6/9)`, `CLK_4PN`, `CLK_4L`,
  `CLK_5L`, `CLK_3E`, `W_5F2_Q(0/2)`, `W_VBLK`, `W_1C_Q0`, `I8035_ALE`, and
  `falling_edge` processes on `CLK_24M`/`CLK_12M`.
- Video: scandoubler inside `dkong_main` (`scandoubler_new.v`), VGA out only.
- Sound: two 1-bit DAC outputs (`O_SOUND_OUT_L/R`). Walk/jump/foot samples from
  `tools/dk_wave.bin` (39168 bytes), already converted upstream to
  `proms/snd/dkong_wav.vhd` (tracked upstream, not romset-derived).
- DIP switches: constant `W_DIP` in `dkong_main.vhd` (3 lives, bonus 7000).
- PROM script: `tools/make_dkong_proms.bat` (Windows, `make_vhdl_prom.exe`). It
  names `dk_wav.bin`, the file is `dk_wave.bin` (upstream inconsistency, no effect
  while `dkong_wav.vhd` is tracked).
- Romset: `~/roms/dkong.zip` holds all 15 files the `.bat` names.
- Tang clock: 48 MHz input (`Clock_48`), rPLL 100 MHz and 25 MHz (`clock_25` drives
  the 24.576 MHz core input).

## 2. Design intent (proposed, from the DKJr port)

- Layout per `forks/SPEC.md`: fork with `Makefile`, PROM shell script, `build.tcl`,
  `.xpr`. Metadata in `retro_comp_basys3/forks/pinballwizz/TangNano20K-DonkeyKong/`.
- Clock: MMCM 100 MHz to 24.576 MHz. Stage 1 keeps the derived core clocks (12.288
  MHz toggle FF, data-derived clocks). Stage 2 converts them to clock enables (DKJr
  2.8 result: impl 447 s to 42 s), Tang keeps its clocks via a generic (`CLK_CE`).
- Memories: inferred RAM in place of the Gowin primitives (DKJr `xilinx_ram`
  pattern), shared with the Tang build if Gowin infers them, else a generic.
- Inputs: USB keyboard (PS/2 emulation), buttons, joystick on Pmod JA (DKJr 2.9).
- DIP switches sw0-sw7 (core patch replacing the `W_DIP` constant).
- Video: sw13 31 kHz / 15 kHz as DKJr (core change: expose native video).
- Audio: PmodAMP2 on Pmod JXADC (DKJr 2.9). Mix of the two DAC outputs: open.
- Shared tools: `make_vhdl_prom` from DE2-Xevious (as DKJr), PROM script
  `make_dkong_proms.sh`.

## 3. Decisions (user, 2026-11-02)

1. Fork: plain upstream clone (`origin` = pinballwizz upstream) at
   `pinballwiz/TangNano20K-DonkeyKong`, branch `Initial-port-to-Basys3`. GitHub fork
   later (then `upstream` remote or `META=pinballwizz/TangNano20K-DonkeyKong`).
2. Clocking: direct port first (MMCM, inferred RAM, derived clocks kept), build and
   hardware test, then clock enable conversion as a second stage (DKJr 2.8 pattern).
3. First release scope: DIP on sw0-sw7, 15 kHz option (sw13), joystick on Pmod JA,
   PmodAMP2 on Pmod JXADC (all as DKJr).
4. Sound improvements (sample player, decay): out of scope for now (not asked).

## 3a. Stage 1 implementation (2026-11-02)

- Clone `pinballwiz/TangNano20K-DonkeyKong` (user), `make fetch`, `make project`.
- Wrapper `dkong_basys3.vhd` (from the board top, DKJr wrapper layout):
  - MMCM `clk_wiz_0` 24.576 MHz (`reset` tied to signal `mmcm_reset`, '0', for
    elaboration), reset = btnC or not locked.
  - 12.288 MHz: toggle FF on `clk_sys`, as the Tang top (derived clock kept, stage 1).
  - Keyboard (2-FF synchronized PS/2), buttons, joystick JA 1/2/3/4/7 (synchronized).
  - DIP `"10000000" xor sw(7:0)`. sw13: scandoubler (31 kHz) or native video with
    composite sync on HS. Core `O_SOUND_OUT_L` (1-bit DAC) to JXADC1, GAIN/SHUTD as
    DKJr. VGA 3/3/2 bits widened to 4 bits by MSB repetition.
- `basys3/xilinx_ram.vhd`: entities `Gowin_SP` (64x9), `Gowin_SP2` (256x6),
  `Gowin_SP3` (2048x8), `Gowin_SP5` (64x8), `Gowin_DPB` (2048x8, two clocks, shared
  variable). One-cycle read, output held during a write.
- XDC: DKJr project XDC (same ports and pins).
- `.xpr`: 60 files. Upstream `gowin_*.vhd` excluded. `t48_tb_pack-p.vhd` included
  (used by `alu.vhd`, `decoder.vhd`).
- Core patches: `dkong_main_io.patch` (I_DIP_SW, native video outputs),
  `dkong_col_rom_port.patch` (2N PROM full data association, VRFC 10-3599).
- Creation patches: `fork_gitignore`, `fork_license` (third-party list without the
  DKJr sound files), `fork_makefile`, `dkong_build_tcl`, `dkong_proms_sh`,
  `tools_prom_src`, `dkong_xilinx_ram`. `make diffs`: wrapper, XDC, `.xpr` patches.
- PROM script: `make roms` equivalent run, 12 PROM VHDL files in `proms/`.
- Check: `xvlog`/`xvhdl --2008` and `xelab` of the full design in `/tmp/dk_xsim`:
  snapshot built, no errors or warnings. `make check` passed.
- Not yet: Vivado build, hardware test, `basys3/README.md`, upstream README section,
  `make gowin`.

## 4. Plan

1. User: clone upstream, create branch `Initial-port-to-Basys3`.
2. `machine.conf`, `make fetch`, `make project`.
3. Core patches: inferred RAM, clock enables, DIP, video.
4. Wrapper, XDC, PROM script, `build.tcl`, `Makefile`.
5. Build, hardware test, `make diffs`, `make check`, `make gowin`.

## 5. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-02 | upstream survey, spec draft  | decisions in section 3       |
| 2026-11-02 | `machine.conf`               | written                      |
| 2026-11-02 | stage 1 sources, patches     | elaboration ok, check passed |
