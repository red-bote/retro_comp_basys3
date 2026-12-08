# Donkey Kong Jr. Basys 3 port: porting specification

Donkey Kong Jr. (© 1982 Nintendo Co., Ltd.), FPGA core by Katsumi Degawa, Tang Nano 20K
port by pinballwiz.org (<https://github.com/pinballwizz/TangNano20K-DonkeyKongJr>).
Shortname: DKJr.

Fork layout, metadata and dev lifecycle: `retro_comp_basys3/forks/SPEC.md`. Fork:
`pinballwiz/TangNano20K-DonkeyKongJr` (branch `Port-to-Basys-3`). This document holds
the machine-specific design intent and the open items of the port.

## 1. Upstream

| Item           | Value                                                            |
|----------------|------------------------------------------------------------------|
| Source         | GitHub archive of a pinned commit (`contrib_SPEC.md` 2.1)        |
| Commit         | `42d785403c26cc775d37f73102ff20872abdd15f` (2026-10-27)          |
| `ZIP_SHA256`   | `6610c3b5...0f442710` (archive fetched 2026-10-27)               |
| `ZIP_ROOT`     | `TangNano20K-DonkeyKongJr-<commit>`                              |
| Board top      | `TN20K-DonkeyKongJR/src/TN20K-DonkeyKongJR.vhd`                  |
| Core           | `src/dkongjr_verilog/*.v`, T80 (`src/t80asd/`), T48 (`src/t48/`) |
| Gowin-specific | `gowin_rpll.vhd`, `gowin_sp*.v`, `gowin_dpb1.v`, `.cst` (unused) |
| PROM tool      | `tools/tools_prom_src/` (third party, L3)                        |
| PROM script    | `basys3/unzip/make_dkongjr_proms.sh` (port of the `.bat`)        |
| Romset         | `dkongjr.zip` (`dkj.5b`, `v_7c.bin`, `c-2e.bpr`, ...)            |
| Derived data   | `proms/ROMWAV.vhd`, `tools/dkj_wave.bin` (tracked upstream)      |

- The upstream `.bat` uses other rom names (`djr1-c_5b_f-2.5b`, ...); the `.sh` uses the
  `dkongjr.zip` names (R1).
- Derived data: sample data shipped and tracked by the upstream.

`ROMWAV`: the project imports the upstream `proms/ROMWAV.vhd` in place
(`$PPRDIR/../proms/ROMWAV.vhd`); it is not copied or regenerated into `basys3/proms/`.

## 2. Design intent

### 2.1 Clock

- Core input `I_CLK_24576M`: nominal 24.576 MHz; derives 12.288, 6.144, 3.072 MHz
  internally (`dkongjr_main.v:149-151`). Tang Nano 20K board top drives it with 25 MHz.
- Decision (2026-10-27): solve the MMCM for the nominal 24.576 MHz. `CLK_MHZ=24.576`.
- clk_wiz solve: 100 MHz x 34.250 / 5 / 27.875 = 24.57399 MHz, -83 ppm, VCO 685 MHz,
  Pk-to-Pk jitter 448.3 ps (clk_wiz report).
- Alternative not taken (manual solve, would need a `clk_wiz.tcl` override not in the
  shared tooling): 100 x 7.250 / 1 / 29.500 = 24.576271 MHz, +11 ppm, VCO 725 MHz.
- MAME master clock relation (24.576 MHz vs MAME `XTAL`) not verified.
- Core generates clocks in logic (`~W_CLK_12288M`, `W_H_CNT[n]` used as clocks). This
  conflicts with the single-domain rule (`.agent/rules/30-hdl-conventions.md`, Clocks);
  conversion to clock enables is a core patch, done in stages.
- Routed timing of the first bitstream (2026-10-27): 922 register pins with no clock,
  2590 unconstrained endpoints; WNS 16.132 ns / WHS 0.037 ns cover 496 endpoints only.
- Stage 1 (S1, `patches/dkongjr_obj_clock_enables.patch`): sprite fetch
  registers 8H, 6J, 8N (74xx109 inlined, async reset on `I_H_CNT[9]` kept) and latch 6H
  on the `CLK_24M` falling edge with enables from 5F2 (`W_5F2_RISE = W_5F2_QB & ~W_5F2_Q`;
  6H enable `~W_5F2_Q[1]`). Semantics: capture the value before the edge on which the
  5F2 strobe rises (synchronous / TTL behaviour).
- Stage 2a (S2, `patches/dkongjr_colour_clock_enables.patch`): tile colour and
  palette paths on `CLK_24M` rising edge with enables. `dkongjr_vram.v`: `CLK_2M`
  (enable `CLK_12M`, the inverted 12 MHz port), `prev`/`O_COL` (enable
  `I_H_CNT[0] & ~CLK_12M`, H_CNT[0] falling), 2N PROM clocked by `CLK_24M`.
  `dkongjr_col_pal.v`: `W_1EF_Q` (enable `~CLK_6M & CLK_12M`, CLK_6M rising),
  self-reset `I_CMPBLKn | W_1EF_Q[0]` replaced by `W_1EF_Q <= I_CMPBLKn ? D : 0`, palette
  PROMs clocked by `CLK_24M`. `dkongjr_main.v`: `CLK_24M` port of both modules.
  Pixel colour now follows 1EF by one `CLK_24M` cycle (40.7 ns).
- Stage 2b (S3, same patch as S1): sprite X counter `W_3E_Q` on the `CLK_24M` falling
  edge with enable `CLK_3E_D & ~CLK_3E` (CLK_3E rising); `CLK_3E` stays a register and
  drives only the 2EH write enable. Load value `W_78K_Q` captured before the edge.
- Remaining derived clocks, only if faults remain: `CLK_4L`/`W_4L_Q`, `CLK_5L`/`W_5L_Q`
  (combinational clock, sprite scan into 7M), `W_VFC_CNT`, `CLK_12M` edges.

### 2.2 Inputs

- Keyboard (2026-10-29): upstream `src/kbd_joystick.vhd`, instantiated as in the board
  top (clock `clk_sys`). Refactoring: replaces the wrapper-side decode of 2026-10-27,
  which differed only by key 6 as a second coin. DKJr has one coin input (`I_C1`, coin
  1 and 2 share one line), so key 6 is dropped. Keys: arrows, left Ctrl jump, 1/2
  start, 5 coin. F0 marks a release. E0 clears the release flag but is never between F0
  and the key code, so keypad 8/2/4/6 equal the arrows (and right Ctrl equals left
  Ctrl). Built and tested on hardware 2026-10-29 (user), WNS 15.489 ns, WHS 0.122 ns.
- `ps2_clk`/`ps2_dat` pass 2-FF synchronizers (`ps2_*_meta`, `ps2_*_s`) before
  `io_ps2_keyboard`, which sampled them directly.
- Buttons and JXADC (2026-10-27): 2-FF synchronizers on `clk_sys` (`btn_meta`/`btn_s`,
  `stick_meta`/`stick_s`, `ASYNC_REG`), ORed with the `kbd_joystick` output `kbd_joy` into
  `joy_BBBBFRLDU`. The core port map keeps the board top text (2026-10-29, replaces the
  `ctl(7:0)` vector, renaming only). btnU/btnD coin, btnL start 1, btnR start 2, btnC
  reset. JXADC 1/2/3/4/7 = right/left/down/up/jump, active low, XDC pull-ups. JXADC
  drives P1 and P2 inputs (user decision), as the keyboard does. Joystick moved to JA
  1/2/3/4/7 (2.9).

### 2.3 DIP switches

- Decision (2026-10-27): map DIPs in the wrapper; no core patch.
- Board top default: `I_DIP_SW => "10000000"`.
- Wrapper: `dip_sw <= "10000000" xor sw(7 downto 0)`; switch down = board top default.
- Bit map (`dkongjr_inport.v:43-61`): 1:0 lives (3/4/5/6), 3:2 bonus
  (10000/15000/20000/25000), 6:4 coinage (1/1 .. 5/1), 7 cabinet (0 table, 1 upright).
  Default: 3 lives, bonus 10000, 1 coin 1 credit, upright.

### 2.4 Video, audio

- Video: core 3-bit RGB duplicated to 6 bit, MiST `scandoubler` (upstream
  `src/scandoubler_new.v`), upper 4 bits to VGA; `hsync`/`vsync` from the scandoubler.
- Blanking (user decision 2026-10-27): no wrapper gating with `O_H_BLANK`/`O_V_BLANK`.
  The core blanks by clearing 1EF (palette entry 0) with `L_CMPBLKn` (`W_6K_Q[6]`),
  which is latched at tile boundaries and aligned with the tile pipeline, as in the
  original hardware. The board-top gating with the raw `H_BLANK` cut the last tile
  column (V1).
- Core timing (`dkongjr_hv_count.v`): 1536 `CLK_24M` per line (16.0 kHz), 264 lines
  (60.6 Hz), sync active low; RGB 3/3/2 (`O_VGA_B = {W_B, W_B[0]}`). Scandoubler
  output: 32.0 kHz, 60.6 Hz.
- sw13 (2026-10-28): down = scandoubler output (31 kHz VGA); up = native core video
  (15 kHz TV), composite sync `M_HSYNC and M_VSYNC` on `hsync`, `vsync` high. Outputs
  registered on `clk_sys`; sw13 static, not synchronized.
- Audio: upstream `dac.vhd` (1-bit) to PmodAMP2 AIN `JA(0)` (JA1); sw14 up = GAIN
  active (`JA(1)` = JA2, active low); sw15 up = SHUTD (`JA(3)` = JA4); `JA(2)` = '0'.
  dB values per GAIN level not verified against the PmodAMP2/SSM2377 datasheet.
  PmodAMP2 moved to JXADC 1/2/4 (2.9).

### 2.5 Memories

- Upstream instantiates Gowin IP wrappers (`Gowin_SP1`-`SP5`, `Gowin_DPB1`;
  `src/gowin_*.v`) from `dkongjr_bram.v` and `i8035ip.v`.
- Port (2026-10-29): the core RAM files stay upstream; `basys3/xilinx_ram.v`
  (port-authored, creation patch `dkongjr_xilinx_ram.patch`) provides modules with the
  Gowin IP names and ports as inferred RAM for Vivado. The Tang Nano 20K project keeps
  the Gowin IP.
- History: `dkongjr_inferred_ram.patch` (2026-10-28) replaced the Gowin instances in
  the core; the Gowin EDA rejected it (PA2122: inferred dual-port BSRAM in
  `WRITE_MODE0 = 2'b10`, read-before-write, not supported by GW2AR DPB); dropped
  2026-10-29 (user decision).
- Behaviour kept from the Gowin configuration (`src/gowin_*.v` defparams, semantics not
  verified against Gowin UG285): READ_MODE 0 (one-cycle synchronous read), WRITE_MODE
  00 (output held during a write); reset and `oce` tied off, not modeled.

### 2.6 Tang Nano 20K build (shared core files)

The Tang Nano 20K project files are unchanged; three shared core patches apply to its
build. `make gowin` (Gowin EDA, `/tools/Gowin/IDE/bin/gw_sh`, 2026-10-29): synthesis 0
errors (57 warnings), place and route 0 errors (13 warnings), bitstream produced;
logic 3381/20736 (17 %), registers 1188, BSRAM 43/46. Timing report not reviewed; no
hardware test.

| Patch (dkongjr_...)    | Tang Nano 20K effect                     | Risk |
|------------------------|------------------------------------------|------|
| `main_rom_wires`       | `reg` to `wire`, legal for both          | none |
| `colour_clock_enables` | `CLK_24M` port wired in `dkongjr_main.v` | low  |
| `obj_clock_enables`    | deterministic capture                    | low  |
| `sync_clocks`          | `CLK_CE = 0`: original clocks, enables 1 | low  |

### 2.7 Wave samples (investigation 2026-10-28)

- Data: upstream `tools/dkj_wave.bin` (49,152 bytes, 8-bit unsigned, centred on
  `0x80`), converted to upstream `proms/ROMWAV.vhd` (`addr(15 downto 0)`).
- Origin (2026-10-30):
  - Agent comparison: 8-bit conversion of gaz68's `releases/dkj_wave.bin`
    (98,304 bytes, 16-bit signed LE, 11,025 Hz, `gaz68/Arcade-DonkeyKongJunior_MiSTer`
    commit `c38f456`, 2019-10-13). 48,497 of 49,152 samples equal the high byte + 0x80,
    the rest differ by 1. Generator not documented.
  - Agent correlation (2026-10-30): MAME `dkongjr` sample zip from
    `douglaslassance/mame-setup` `samples/dkongjr.zip` (Git LFS, SHA-256
    `73b9e512...8e5a11`, 12 WAVs, 22,050 Hz 16-bit mono, dated 1996-12-24). Each WAV
    decimated 2:1 (even samples), cut to its ROM bank, best match over the whole ROM:

    | WAV        | ROM offset | Corr. 16-bit | Corr. 8-bit | Gain (ROM/WAV) |
    |------------|------------|--------------|-------------|----------------|
    | walk0-2    | 0x0000-1000| 0.999-1.000  | 0.999-1.000 | 0.84           |
    | climb0-2   | 0x1800-2800| 0.936-0.953  | 0.936-0.953 | 0.77-0.81      |
    | jump       | 0x3000     | 1.000        | 1.000       | 1.00           |
    | land       | 0x5000     | 1.000        | 1.000       | 0.79           |
    | drop       | 0x7000     | 0.996        | 0.996       | 0.83           |
    | death, roar, snapjaw | -  | < 0.14     | < 0.14      | not in the ROM |

    Walk/climb WAVs (2206 samples after decimation) are cut to 2048 in the ROM, jump
    (9457) to 8192. Script: agent scratchpad `wavcorr.py` (not kept).
  - User-supplied analysis, consistent with the above: gaz68's bank derives from
    MAME's former `dkongjr` sample WAVs (22,050 Hz, 16-bit mono: walk0-2, climb0-2,
    jump, land, fall), downsampled 2:1, sliced into power-of-two banks with per-bank
    gain. Correlation against the mame2003-plus sample archive about 0.999
    (walk/jump/land/fall) and 0.94-0.95 (climb) at zero lag. Sample set separate from
    `dkongjr.zip`, removed from MAME in 0.122u2. Sources:
    <https://samples.mameworld.info/>,
    <https://archive.org/download/MAME_2016_Arcade_Romsets/samples/dkongjr.zip>.
- Player: `dkongjr_wav_sound.v` (instance `Analog_sound` in `dkongjr_main.v`), one
  byte per 2228 `CLK_24M` cycles (11.03 kHz). Commented-out DMA instances
  (`dkongjr_main.v` 760-918) give the same start addresses.
- Triggers: CPU writes, data bit 0. 6H latch `0x7D00-0x7D07`, 5H latch
  `0x7D80-0x7D87` (`U_1C`, `AB[9:7]`).

| Sample         | Trigger                 | Start     | Active data | Played |
|----------------|-------------------------|-----------|-------------|--------|
| walk/climb 0-5 | `0x7D00` (6H[0]) 1 to 0 | `n*0x800` | 916-1086 B  | 500 B  |
| jump           | `0x7D01` (6H[1]) 1 to 0 | `0x3000`  | 7709 B      | 7712 B |
| land           | `0x7D02` (6H[2]) 1 to 0 | `0x5000`  | 6533 B      | 5968 B |
| fall           | `0x7D81` (5H[1]) 0 to 1 | `0x7000`  | 20011 B     | 5968 B |

- Walk/climb slot: `multsample` steps 1, 2, 1, 2, 0, 1, 0 per walk trigger; `0x7D07`
  (6H[7]) = 1 selects slots 0-2, 0 selects slots 3-5 (`multsample+3`).
- Address width: `ROMWAV.addr <= WAV_ROM_A[12:0]` (upstream: "reduced from 15:0 to fit
  tn20k"): only `0x0000-0x1FFF` reachable; jump, land, fall and walk slots 4-5 read
  walk data. The module needs 16 bits (maximum `0x8750` with the current counts).
- Play lengths: walk 500 B of about 1000 (`Walk_cnt` 0x1F4; commented 0x7D0), land 5968
  of 6533, fall 5968 of 20011 (`Fall_cnt` = `Foot_cnt` 0x1750).
- Mapping of triggers to machine events (walk, jump, land, fall) taken from the core
  comments; not verified against MAME or schematics.
- Full address applied 2026-10-30 (user decision): `dkongjr_main` parameter `WAV_AW`
  (default 13, Tang Nano 20K unchanged), Basys 3 wrapper `generic map (WAV_AW => 16)`,
  patch `dkongjr_wav_rom_address.patch` (merged into `dkongjr_wav_samples.patch`
  2026-10-30). Build 2026-10-30: block RAM unchanged at
  33/50 tiles (the +10 tile estimate did not hold), LUTs 2284, WNS 15.392 ns, WHS
  0.090 ns. Listening test passed (user, 2026-10-30).
- Play lengths applied 2026-10-30 (user decision, trial): `dkongjr_main` parameters
  `WAV_WALK_CNT`, `WAV_JUMP_CNT`, `WAV_LAND_CNT`, `WAV_FALL_CNT` (defaults as upstream:
  0x1F4, 0x1E20, 0x1750, 0x1750), passed to `dkongjr_wav_sound` (`Walk_cnt`, `Jump_cnt`,
  `Foot_cnt`, `Fall_cnt`). `ad_cnt`/`end_cnt` widened 13 to 15 bits, fall address uses
  `ad_cnt[14:12]`. Basys 3: 0x7FF, 0x1FFF, 0x1FFF, 0x4FFF (last sample of each slot,
  gaz68 lengths 0x800/0x2000/0x2000/0x5000). Risk: a walk trigger during a playing walk
  sample is ignored (Degawa player priority), 186 ms per step may drop steps.
- Hardware test 2026-10-31 (user): fall played the full 1.8 s regardless of the fall
  duration. Cause: Degawa's player starts fall on the 5H[1] rising edge but never stops
  it. gaz68's channel stops on 5H[1] low (`I_DMA_STOP(~W_5H_Q[1])`, commented-out code
  in `dkongjr_main.v`). Upstream's 0.54 s cap hid this. Fix in `dkongjr_wav_sound.v`:
  while fall plays (`status1[3]`), 5H[1] low stops it (`ad_cnt <= end_cnt`), both builds
  (user decision). Build 2026-10-31: LUTs 2282, registers 1027, block RAM 33,
  WNS 15.200 ns, WHS 0.122 ns. Listening test passed (user, 2026-10-31).
- Four-channel sample player (gaz68): built 2026-10-31 (metrics row "gaz68 4-channel
  player": dsp 0, LUT +188, FF +191, xbound_s 401), parked untested on branch
  `wip-4ch-player` in both repositories (user decision).
- Digital sound decay (2026-10-31, user decision, no DSP):
  - Tang port dropped the gaz68 `dkongjr_dac` (DAC-08 discharge, R20/C32/Q4): notes
    hold at a constant level instead of decaying. Enable: sound CPU P2.7 low
    (`I_DECAY_EN(~I8035_PBI[7])`), 48 kHz exponential steps.
  - `src/dkongjr_verilog/dkongjr_dac.sv` = gaz68 file (commit `c38f456`, no license),
    `(* use_dsp = "no" *)` on `snd_out` (16x9 multiply, input low byte 0, so about
    8x9 in LUTs). Creation patch `dkongjr_dac.patch`, SFType SVerilog in the `.xpr`.
  - `dkongjr_main` parameter `DIG_DECAY` (default 0), generate `dig_decay`/`dig_direct`,
    mixer input `W_D_S_OUT`. Input `{~d[7], d[6:0], 8'h00}` (gaz68: `{2{...}}`, 0.4%
    level difference). Wrapper `DIG_DECAY => 1`.
  - `dkongjr_wav_samples.patch` merged into `dkongjr_sound.patch` (both edit the
    `dkongjr_main` header).
  - Build 2026-10-31 15:07: dsp 0, LUT 2467 (+185), WNS 15.632, WHS 0.079. Decay
    audible and correct (user). Sprites garbled in this build, clean in the 11:54
    build without the decay: placement-sensitive races in the sprite logic (842
    registers without clock, 2547 unconstrained endpoints in check_timing).
- Sprite clock enables, stage 3 (2026-10-31): the remaining `dkongjr_obj.v` processes
  on derived clocks moved to `CLK_24M` with enables (`dkongjr_obj_clock_enables.patch`):
  6N, 6M (`negedge CLK_12M`, now `if (CLK_12M)`), 7H, 6K, 8CD, 8EF (`posedge CLK_12M`,
  now `if (~CLK_12M)`), VFC (`negedge I_H_CNT[9]`, now edge detect one 24M cycle later,
  VF_CNT changes only at H 576-640). `CLK_12M` = `H_CNT_r[0]`, a CLK_24M register.
  Build 2026-10-31 15:58: sprites clean, decay correct (user). no_clock 842 to 777,
  unconstrained endpoints 2547 to 2474, WNS 15.257, WHS 0.045. Synthesis 1126 s
  (baseline 811 s), cross-boundary step 1077 s (763 s): see metrics.csv.
- Synthesis time A/B (2026-10-31, `tools/dev/synth.tcl`, synthesis only, /tmp copies,
  run one after the other):

  | Run   | Design         | xbound elapsed | xbound cpu | synth elapsed | LUT (synth) |
  |-------|----------------|----------------|------------|---------------|-------------|
  | build | decay on 15:58 | 1077           | 1076       | 1126          | 2472 (impl) |
  | A     | decay on       | 530            | 702        | 868           | 2534        |
  | B     | decay off      | 954            | 847        | 995           | 2345        |

  The decay does not explain the increase (B slower than A). The same design varies
  530-1077 s. Under load elapsed exceeded cpu (B). Decay cost: about 190 LUT, 60 FF.
- Sound options on switches (2026-11-01, user decision):
  - `dkongjr_main` parameter `SND_EXT` (replaces `DIG_DECAY`, 0 Tang, 1 Basys 3) and new
    input `I_SND_OPT[4:0]` (Basys 3 `sw(12 downto 8)`, unsynchronized like the DIP
    switches): [0] one-channel player, [1] filter off, [2] decay off, [4:3] sample
    volume 00 100%, 01 75% (`x/2 + x/4`), 10 50%, 11 off. Defaults (switches down)
    as gaz68 except volume (gaz68 default 70%).
  - `snd_ext` generate: both players (Degawa instance always present, gaz68 four
    channels from `wip-4ch-player`), ROM address muxed by [0], decay
    (`dkongjr_dac.sv`) and filter (`dkongjr_iir_filter.v`, Gregory Hogan, MIT,
    `use_dsp = "no"` on `out32`, constant coefficients) on the 16-bit digital
    sound, 19-bit mix, 16-bit limiter, 8-bit output. `snd_basic` = upstream mixer.
  - Tang top `TN20K-DonkeyKongJR.vhd`: `I_SND_OPT => "00000"` (`tang_top_snd_opt.patch`,
    one line, tabs kept, its one CRLF line converted to LF).
  - Normalization changed (forks/SPEC.md section 6): upstream files keep tabs.
  - Patches: `dkongjr_sound` (main, wav_sound), creation `dkongjr_wav_dma`,
    `dkongjr_dac`, `dkongjr_iir_filter`, `tang_top_snd_opt`.
  - Listening (user, 2026-11-01): filter and decay clearly audible and beneficial, one
    effect dramatically affected without the decay. Sample volume 100/75/50 % not
    distinguishable, only off: volume removed (2026-11-01, user decision),
    `I_SND_OPT[2:0]` on sw8-sw10, sw11/sw12 free, Tang tie-off `"000"`. 1/4-channel
    player not distinguishable by ear, kept switchable (default 4 channels).
  - Builds 2026-11-01 08:12 and 09:01 (metrics.csv): dsp 5. The filter multiplies
    (x0-x2, y0, y1) were mapped to DSP48 despite `use_dsp = "no"` on `out32` (the
    attribute does not reach the intermediate multiply operators). Moved to module
    level on `iir_1st_order`/`iir_2nd_order`. LUT 2826 (+354 over decay + stage 3).
  - Build 2026-11-01 09:42: dsp 0 (no DSP report in synth log), LUT 3406 (filter in
    LUTs: +580), FF 1447, WNS 14.430, WHS 0.022 (positive, thin).
- Generated clocks (2026-11-01, XDC): `clk_12m`/`clk_6m`/`clk_3m`/`clk_1m5` on
  `dkongjr/hv/H_CNT_r_reg[0..3]/Q` (divide 2/4/8/16, exact: H wraps at 1536). Sprites
  clean again (user, 2026-11-01). no_clock 793 to 75, unconstrained 2474 to 37. Timing
  not met: 4 hold violations clk_12m to clk_6m (fabric-routed derived clocks, skew
  about 1.7 ns): `VID_ROM2_DO[4]` to `vram/reg_4N[4]` (-0.565 ns), sound ROM data
  `Digtal_sound/DO[0,2,3]` to the T48 ALU (-0.027 to -0.528 ns). impl_s 506 (router
  hold fixing).
- Hold fixes (2026-11-01, user decision: fix, no waiver):
  - `dkongjr_vram.v` 4P/4N shift registers: `posedge CLK_4PN` (6.144 MHz) to
    `posedge CLK_24M` with `CLK_4PN_EN = ~H_CNT[0] & ~CLK_12M` (H_CNT_r[1:0] = 01, the
    vram CLK_12M is inverted). Both builds (`dkongjr_colour_clock_enables.patch`).
  - T48 `xtal_en_i` (clock_ctrl XTAL processes gated), I8035IP `I_CLK_EN` (core enable
    `xtal3 & I_CLK_EN`, data RAM ce). `dkongjr_main` `T48_CE` (0 Tang: 6.144 MHz clock,
    enable 1, unchanged; 1 Basys 3: CLK_24M, enable `~H_CNT[0] & W_CLK_12288M`).
    `t48_xtal_enable.patch` (T48 BSD, modified).
  - Build 2026-11-01 11:13: all timing constraints met (WNS 8.943, WHS 0.066, no
    violations), dsp 0, LUT 3393, no_clock 75. impl_s still 447 (was about 40 before
    the generated clocks): the router spends time on hold across the fabric-routed
    derived clocks. Superseded by 2.8.
  `make gowin` passed (user, 2026-11-02, with 2.8).
- Derived clocks still in the core: see 2.8.

### 2.8 Clock enable conversion, CE (2026-11-02)

Goal: impl_s back to about 40 s (447 s on 2026-11-01). Cause: four BUFG clocks
driven from `H_CNT_r[0..3]` flip-flops (fabric source, skew against the MMCM clock);
the router pads hold on every crossing. The XDC generated clocks made these paths
timed (no_clock 793 to 75), which started the hold work. The refactor is chosen over a
waiver or multicycle exceptions for maintainability (single-clock rule,
`.agent/rules/30-hdl-conventions.md`).

Derived clock loads, build 2026-11-01 11:13 (clock utilization report):

| Clock (source)            | Loads | Users                                           |
|---------------------------|-------|-------------------------------------------------|
| `clk_12m` (`H_CNT_r[0]`)  | 197   | main ROM fetch FSM, 8 PROMs, 4 RAMs, walk       |
|                           |       | sample select, wave address mux, `dac_di`;      |
|                           |       | adec 5H/6H/4H; sound 4C, DO, sound ROM;         |
|                           |       | hv `V_CLK`/`H_BLANK`; vram 2N-side RAM          |
| `clk_6m` (`H_CNT_r[1]`)   | 42    | sprite DMA                                      |
| `clk_3m` (`H_CNT_r[2]`)   | 259   | Z80 `T80as` (both edges), adec 7F1/7F2 WAIT     |
| `clk_1m5` (`H_CNT_r[3]`)  | 1     | vram `I_H_CNT[2]` counter                       |
| local (no BUFG, untimed)  | 75    | hv `V_CLK` (V counter), T48 `ALE` (4F latch),   |
|                           |       | adec `W_VBLK` (NMI), `W_1C_Q[0]` (3D latch),    |
|                           |       | vram `I_H_CNT[6]`                               |

Method (as S1-S3, T48 `xtal_en_i`): each process moves to `posedge CLK_24M` with an
enable true in the `CLK_24M` cycle before the original edge. Derived edges follow
`H_CNT_r` transitions, so the enables are decodes of `H_CNT_r[3:0]` (rising edge of
`H_CNT_r[n]`: bits `[n-1:0]` all 1 and bit n 0, falling edge: bits `[n:0]` all 1).
Captured values are the values before the edge, as in hardware. Data-derived clocks
(`V_CLK`, `ALE`, `W_VBLK`, `W_1C_Q[0]`) become edge detects (one `CLK_24M` cycle of
latency, as `W_VFC_CNT` in S3).

Planned stages (each a build and hardware check):

1. 12 MHz: main, adec, sound, hv, vram. PROMs clocked by `CLK_24M` without enable
   (generated entities have no enable port): the fetch FSM samples the PROM outputs
   one cycle after the read, the same data as before; direct users of PROM data
   (`dkongjr_wav_dma` via `do_dkongjr_wav`) analysed per phase.
2. 6 MHz and 3 MHz: sprite DMA; `T80as` with `CEN_p`/`CEN_n` (the `T80` core already
   has `CEN`, the wrapper adds both-edge enables); adec 7F1/7F2.
3. Local clocks: edge detects; vram `I_H_CNT[2]`/`[6]` counters.
4. XDC: remove the four `create_generated_clock` lines.

Decisions (user, 2026-11-02): all stages 1-4. Tang Nano 20K keeps the derived clocks:
`T48_CE` renamed to `CLK_CE` (refactor, one parameter for all converted logic; 0 Tang,
1 Basys 3). The agent builds after each stage, the user checks hardware.

Implementation (`dkongjr_main.v`): clock/enable pairs per derived edge, constant
selected by `CLK_CE`:

| Pair                   | CLK_CE = 0       | CLK_CE = 1 enable (before the edge) |
|------------------------|------------------|-------------------------------------|
| `W_CLK12P`, `W_CE12P`  | `W_CLK_12288M`   | `~H_CNT_r[0]`                       |
| `W_CLK12N`, `W_CE12N`  | `~W_CLK_12288M`  | `H_CNT_r[0]`                        |
| `W_CLK6P`, `W_CE6P`    | `W_H_CNT[0]`     | `H_CNT_r[1:0] == 01`                |
| `W_CLK3P`, `W_CE3P`    | `W_H_CNT[1]`     | `H_CNT_r[2:0] == 011`               |
| `W_CLK3N`, `W_CE3N`    | `~W_H_CNT[1]`    | `H_CNT_r[2:0] == 111`               |

With `CLK_CE = 0` every enable is 1 and every clock is the original one. RAM wrappers
(`dkongjr_bram.v`) get a clock enable port ANDed into the RAM `ce` (not into the
output gate).

Results:

- Stage 1 (2026-11-02, build 09:50): `dkongjr_main.v` (fetch phases, PROMs, RAMs
  3C4C/3B4B/3A4A/6PR, walk sample select, wave address mux, `dac_di`),
  `dkongjr_adec.v` 5H/6H/4H, `dkongjr_sound.v` 4C and DO, `dkongjr_hv_count.v`
  H blank/sync, `dkongjr_vram.v` 2PR RAM, `dkongjr_bram.v` enable ports. `clk_12m`
  without loads. All constraints met, WNS 12.570, WHS 0.055, no_clock 75, impl_s 76
  (was 447). Not checked on hardware (user asked for stages 2-4 first).
- Stages 2-4 (2026-11-02, one build, user request):
  - Pairs `W_CLK3P`/`W_CE3P`, `W_CLK3N`/`W_CE3N`, `W_CLK15P`/`W_CE15P` (`H_CNT_r[3:0]
    == 0111`).
  - Sprite DMA (`dkongjr_dma.v`, gaz68): `I_CLK_EN`, clock `W_CLK6P`. The upstream
    comment "3.072 Mhz" on its clock `W_H_CNT[0]` corrected to 6.144 MHz.
  - `T80as.vhd`: ports `CLK_F`, `CEN_p`, `CEN_n`. Rising edge processes on `CLK_n`
    gated by `CEN_p` (also the `T80` `CEN`), falling edge processes on `CLK_F` rising
    gated by `CEN_n`. Tang: `CLK_F = ~W_H_CNT[1]`, enables 1.
  - adec 7F1 (`I_CLK_EN`), 7F2 (`I_CLKF`, `I_CLKF_EN`). Async clear by `I_VBLK_n` kept.
  - Data-derived clocks, parameter `CLK_CE` in `dkongjr_adec`, `dkongjr_sound`,
    `dkongjr_hv_count`:
    - hv V counter and V blank: enable `W_CE12P & H_CNT == V_CL_P & ~V_CLK`, the
      cycle in which `V_CLK` is set (no latency).
    - adec NMI (`W_VBLK` rise) and 3D latch (`W_1C_Q[0]` rise): edge detects on
      `I_CLK24M`, one cycle (40.7 ns) later than the original edge.
    - sound 4F latch (`ALE` fall): edge detect, one cycle later. The sound ROM is read
      at the next 12.288 MHz falling edge, so DO still samples the new address.
  - vram 2K1 (`W_VRAMBUSY`): `I_CLK15P`/`I_CE15P`, async clear by `I_H_CNT[9]` kept.
    2K2 (`W_ESBLK`, `posedge I_H_CNT[6]`) unchanged: output unconnected, removed by
    synthesis.
  - XDC: the four `create_generated_clock` lines removed.
  - Build 2026-11-02 11:53: one clock (MMCM `clk_out1`, 1525 loads), no BUFG from
    fabric, no local clocks. no_clock 0, unconstrained endpoints 0, all constraints
    met, WNS 14.012, WHS 0.068, LUT 3420, FF 1435, dsp 0, impl_s 42 (goal met).
    Hardware (user, 2026-11-02): looks and sounds good.
  - Patch `dkongjr_sync_clocks.patch` (named to apply after `dkongjr_sound.patch`,
    which adds `T48_CE`). `dkongjr_sound.v`: its 5 CRLF lines converted to LF (now a
    patched file, forks/SPEC.md section 6). `make check` passed. `make gowin` passed
    (user, 2026-11-02, `CLK_CE` 0). Committed (user, 2026-11-02).
### 2.9 Pmod swap (2026-11-02)

User decision: joystick on Pmod JA, PmodAMP2 on Pmod JXADC, fixed in the XDC (no
option for the previous map).

| Signal                | Before          | After             |
|-----------------------|-----------------|-------------------|
| joystick R/L/D/U/jump | JXADC 1/2/3/4/7 | JA 1/2/3/4/7      |
| AMP2 AIN              | JA1             | JXADC1 (XA1_P J3) |
| AMP2 GAIN             | JA2             | JXADC2 (XA2_P L3) |
| AMP2 SHUTD            | JA4             | JXADC4 (XA4_P N2) |

- Wrapper ports: `JA : in (4 downto 0)` (JA1-4, JA7), `JXADC : out (3 downto 0)`
  (XA1_P-XA4_P). JXADC3 driven '0', as JA3 before. Synchronizer and joystick decode
  unchanged apart from the port name. Refactor: `jx_meta`/`jx_s` renamed
  `stick_meta`/`stick_s` (names no longer tied to the header).
- XDC: JA1-4, JA7 with `PULLUP true`, JA8-10 commented out. JXADC 1-4 outputs, no
  pull-up, JXADC 7-10 commented out.
- Docs: wrapper header, `basys3/README.md` Hardware and IO, 2.2, 2.4. Patches
  regenerated: `make diffs` (wrapper, XDC), `dkongjr_basys3_readme.patch` (creation
  patch). `xvhdl` on the wrapper: no errors on the changed lines. `make check` passed.
- Build and hardware check pending.

## 3. Build error analysis

Log: `TN20K-DonkeyKongJR/basys3/dkongjr_basys3.runs/synth_1/runme.log`, run of
2026-10-27 09:14, 3 errors.

- E1
  - Location: wrapper `I_DIP_SW`
  - Error: Synth 8-2784 / 8-2398, 8 visible types
  - Cause: aggregate as actual of a Verilog port
  - Resolution: fixed: signal `dip_sw`
- E2
  - Location: wrapper `scanlines`
  - Error: Synth 8-2398 near `"00"`
  - Cause: literal actual on a Verilog port
  - Resolution: fixed: signal `scanlines`
- E3
  - Location: wrapper (earlier runs)
  - Error: Synth 8-1031 `o_hsync`
  - Cause: resolved before 09:14
  - Resolution: none

Defects found by inspection:

| #  | Item                                                 | Resolution              |
|----|------------------------------------------------------|-------------------------|
| D1 | `.xpr` listed only `ROMWAV`; 11 PROM entities absent | fixed: added            |
| D2 | `basys3/proms/*.vhd`: 12 copies of `ROMWAV.vhd`      | regenerated             |
| D3 | PROM script passed paths as entity names             | fixed: bare name, `mv`  |
| D4 | PROM script outside `<UNZIP_DIR>`                    | fixed: moved            |
| D5 | `hsync`, `vsync` undriven                            | fixed                   |
| D6 | project XDC pin constraints commented                | fixed: 67 ports         |
| D7 | `led` debug uses `CLOCK_FREQ = 27E6`                 | open, debug only        |
| R1 | `.bat` rom names differ from `dkongjr.zip`           | fixed: `.sh` names      |
| E4 | `reg do_dkongjr_*` on PROM outputs, Synth 8-685      | fixed: `wire`, patch    |
| E5 | `dkongjr_bram.v`, `i8035ip.v` mixed VHDL/Verilog     | fixed: `gowin_ram.v`    |
| E6 | `t48_core` not in the project                        | fixed: `src/t48` added  |
| E7 | debug `led` width 12 to 16, Synth 8-690              | fixed                   |
| E8 | `Gowin_DPB1` output reset, Synth 8-2914              | fixed: reset removed    |
| S1 | sprite shapes garbled                                | stage 1 (2.1)           |
| S2 | tile colour bleed, left band; flicker                | stage 2a (2.1)          |
| S3 | sprite segments at screen left edge                  | stage 2b (2.1)          |
| V1 | last tile column on the right missing                | core blank only (2.4)   |
| I1 | btnU/D/L/R and JXADC not connected                   | wrapper inputs (2.2)    |
| V2 | sw13 not wired (no 15 kHz output)                    | native path, sw13 (2.4) |
| A1 | sw14 on JA3 (unused); GAIN JA2 tied low              | sw14 to JA2 (2.4)       |
| W1 | `OBJ_ROM_A[11:0]` to 11-bit ROM7C-7F `addr`          | expected warning        |

Details:

- D2: placeholder `basys3/proms/ROMWAV.vhd` removed; the project imports the upstream
  `proms/ROMWAV.vhd`.
- D3: `make_vhdl_prom` takes the entity name from its output argument.
- E4: `dkongjr_main.v:208-215`; accepted by Gowin; `dkongjr_main_rom_wires.patch`.
- E5: in-place `src/` edits (uncommitted) put VHDL bodies in Verilog modules; Vivado
  auto-disabled both files; `src/` reverted 2026-10-27; RAM models in 2.5.
- E6: `src/t48/*.vhd` imported in place, except entity-only `syn_ram-e.vhd`.
- E8: all upstream instances tie reset low.
- S1 (hardware 2026-10-27): tiles and colours correct, sprite shapes garbled,
  positions correct. 8H (ROM row bits), 6H (code bits), 6J, 8N clocked by 5F2 outputs
  that change on the same `CLK_24M` edge as `W_HD` and the 7M RAM output.
- S2 (hardware 2026-10-27, after S1): first tile columns on the left show a darker
  colour bleeding into white letters; purple score box flickers. Same-edge races:
  1EF (`CLK_6M`) vs palette PROMs (`~CLK_12M`); 2N address (`H_CNT[8:4]`) vs 2N PROM
  clock and `O_COL` capture. Left-band localisation routing-dependent.
- S3 (hardware 2026-10-27, after S2): jungle stage, a block of about 6 x 12 pixels of
  Kong's chest missing/blinking, matching pixels in a 6 x 2 strip at the left screen
  edge; title screen, Junior blinks and a part of his sprite appears at the left edge
  aligned with "HIGH SCORE". X counter `W_3E_Q` loaded on `CLK_3E`, which rises on the
  `CLK_24M` edge on which the 7M RAM output (load value) changes.
- V1, I1 (hardware 2026-10-27, after S3): sprites clean; last strip of tiles on the right
  lost; btnU/D/L/R and JXADC joystick without function.

Synthesis warnings of note (upstream core, no change; review if hardware test fails):

- Synth 8-7071/8-7023 `I_RSTn` of `dkongjr_dma` unconnected: `dkongjr_main.v:429`
- Synth 8-689 width 4 to 5 `O_3D_Q`: `dkongjr_main.v:519`
- Synth 8-689 width 4 to 8 `col_rom` `data`: `dkongjr_vram.v:134`
- Synth 8-689 width 32 to 3 `I_MSAMPLE`: `dkongjr_main.v:958`
- Synth 8-327 latch `W_6H_Q_reg`: `dkongjr_obj.v:241`
- Synth 8-5640 `stack_high_o` missing in component declaration: `t48_comp_pack-p.vhd:131`
- Synth 8-689 width 12 to 11, ROM7C-7F (W1): `dkongjr_main.v:238-256`
- Synth 8-6901 identifier used before declaration (19): `dkongjr_main.v`, `scandoubler.v`

## 3a. Backlog: scanline levels (user, 2026-11-11)

- The scan doubler selects the scanline levels one bit too low (bits 4..1 of each
  6-bit colour for 1/2), so the top colour bit is lost on scanlines (sw14 up).
  Same bug as the MiST import fixed in the MiSTer-devel Congo Bongo port (its section
  3b, `basys3/mist_scandoubler_new.patch`): 1/2 = `{1'b0, c[5:1]}`,
  1/4 = `{2'b00, c[5:2]}`, 3/4 = their sum.
- Fix: core patch on `src/scandoubler_new.v` (upstream file of this repository).
- To look at the next time this port is changed (not hardware tested).

## 4. Layout deviations from `forks/SPEC.md`

| Item              | Spec                        | Current                             |
|-------------------|-----------------------------|-------------------------------------|
| core patches      | `patches/` here, normalized | 4 patches, applied in fork (L1)     |
| project sources   | upstream in place           | in place; `new/` = wrapper only     |
| wrapper, XDC, xpr | `basys3/*.patch` here       | 3 patches (L4)                      |
| third-party HDL   | `third_party/<party>/` here | none (upstream `scandoubler_new.v`) |
| fork-only files   | creation patches here       | 3 patches (L3)                      |
| wrapper layout    | minimal diff to board top   | re-indented, 4 spaces (L5)          |

- L1 (2026-10-28): `dkongjr_colour_clock_enables.patch` (S2),
  `dkongjr_inferred_ram.patch` (2.5), `dkongjr_main_rom_wires.patch` (E4),
  `dkongjr_obj_clock_enables.patch` (S1, S3), applied in glob order to
  `src/dkongjr_verilog/` in the fork after normalization (forks/SPEC.md section 6:
  line endings only; trailing whitespace kept). Six upstream files modified and
  tracked in the fork (candidate pull-request content). The series reproduces them.
- L2 (2026-10-28): the `.xpr` imports the upstream sources in place
  (`$PPRDIR/../src/...`, 23 entries); the 23 copies and `gowin_ram.v` in
  `sources_1/new/` removed.
- L3 (2026-10-28): creation patches `dkongjr_proms_sh.patch` (PROM script, mode
  100755; since 2026-10-29 at `tools/make_dkongjr_proms.sh`, output to the upstream
  `proms/` for both projects), `dkongjr_build_tcl.patch` (`basys3/build.tcl`),
  `tools_prom_src.patch`
  (only `make_vhdl_prom.c`; darfpga, pinballwizz/DE2-Xevious commit `a5d9eedb`;
  `duplicate_byte.c`, `doc_compilation.txt`, `ATTRIBUTION.md` dropped, user),
  `dkongjr_basys3_readme.patch` (`basys3/README.md`); `readme_basys3_section.patch`
  (upstream `README.md`). Attribution of third-party additions: `basys3/README.md`;
  meta markdown only in `retro_comp_basys3` (user, 2026-10-28).
- L4 (2026-10-28): `make diffs` wrote `basys3/TN20K-DonkeyKongJR_to_basys3.patch`,
  `dkongjr_basys3_xdc.patch`, `dkongjr_basys3_xpr.patch`; wrapper tabs expanded first
  (VHDL rule, section 6 of `forks/SPEC.md`), reducing the wrapper patch from 304 to 208
  changed lines.
- L5 (2026-10-29, user decision): wrapper re-indented to 4 spaces with
  `vhdl_formatter.py --indent 4`, trailing whitespace removed, blank line before each
  body section separator. Refactoring for readability over minimal diff. The wrapper
  patch grows from 166 to 375 changed lines, whitespace-only beyond the functional
  changes (`diff -w`).
- Fork scripting (2026-10-28): `Makefile` (roms, bitstream, load), PROM script (tool
  compile, rom unzip, PROM VHDL), `basys3/build.tcl`; `contrib/tools/user/` replaced
  (xpr helpers moved to `forks/tools/dev/`).
- Removed from the fork 2026-10-28: `machine.conf` (now here), dev tools, patches, this
  spec, `contrib/SPEC.md`
  (now `retro_comp_basys3/forks/contrib_SPEC.md`), archive cache (now `dloads/` here),
  project copies, unused `kbd_joystick.vhd` copy, duplicate `basys3/srcs/`, ROMWAV
  placeholder copies, repo-root `make_vhdl_prom`.

## 5. Plan

1. Done 2026-10-27: E1, E2, D1, D3-D6; DIP mapping; MMCM 24.576 MHz.
2. Done 2026-10-27: R1; `make roms` (11 PROM entities, distinct content).
3. Done 2026-10-27: hardware faults S1-S3, V1, I1 fixed; keyboard decode (2.2);
   hardware test of B6 good so far (user).
4. Layout conformance (section 4, run from `retro_comp_basys3/forks/` with `FORK=`):
   done 2026-10-28 (L1-L4, C2).
5. Remaining derived clocks (2.1), only on observed faults; audio and DIP switch test.
6. Done (2026-11-04): revised switch scheme (user,
   `.agent/rules/30-hdl-conventions.md`), wrapper only. sw15 audio off, sw14 scanlines
   (50 %, `scanlines` signal), sw13 15 kHz, sound options counting down from sw12, same
   switch per function as DK: sw12 one-channel player, sw11 filter off, sw10 decay off
   (`snd_opt <= sw(10) & sw(11) & sw(12)`, core encoding of `I_SND_OPT` unchanged), DIP
   sw0-sw7. PmodAMP2 GAIN fixed at low gain (`JXADC(1) <= '1'`). Clock wizard `reset`
   tied to a `'0'` signal (was unconnected, `xelab` rejects it). README switch tables
   updated. `make elab`, `make diffs`, `make check` passed (no core change, no `make
   gowin`).
   One-channel player switch dropped (user, 2026-11-04): `snd_opt <= sw(10) & sw(11) &
   '0'`, always the four-channel player, sw12 reserved. Wrapper tie-off only, the core
   keeps the option (`I_SND_OPT(0)`, Tang default unchanged).
7. Done (2026-11-12): the "Resource use" section of `basys3/README.md` is replaced by a
   short Clock section. Build figures are tracked in `metrics.csv` only.

## 6. Status

| Date             | Item                                 | Result                       |
|------------------|--------------------------------------|------------------------------|
| 2026-10-27       | synth_1                              | failed, E1, E2               |
| 2026-10-27       | wrapper, XDC, xpr, MMCM, PROM script | edited                       |
| 2026-10-27       | `make roms`                          | failed, R1                   |
| 2026-10-27       | `make roms` after R1 fix             | passed                       |
| 2026-10-27 09:43 | RTL elaboration (user)               | failed, E4                   |
| 2026-10-27 09:53 | synth_1 (user)                       | failed, E5                   |
| 2026-10-27       | `src/` in-place edits                | reverted (user)              |
| 2026-10-27       | synth_1 (agent)                      | failed, E7                   |
| 2026-10-27 10:15 | synth_1 (agent)                      | failed, E8                   |
| 2026-10-27 10:29 | synth_1 (agent)                      | passed (B1)                  |
| 2026-10-27       | bitstream (user), hardware           | sprites garbled (S1)         |
| 2026-10-27 11:52 | `make bitstream` (agent), S1         | passed (B2)                  |
| 2026-10-27       | hardware (user), S1 build            | sprites ok; S2               |
| 2026-10-27 13:22 | `make bitstream` (user), S2          | passed (B3)                  |
| 2026-10-27       | hardware (user), S2 build            | colours ok; S3               |
| 2026-10-27 14:02 | `make bitstream` (agent), S3         | passed (B4)                  |
| 2026-10-27       | hardware (user), S3 build            | sprites ok; V1, I1           |
| 2026-10-27 14:44 | `make bitstream` (agent), V1, I1     | passed (B5)                  |
| 2026-10-27 15:02 | `make bitstream` (agent), keyboard   | passed (B6)                  |
| 2026-10-27       | hardware (user), B6                  | good so far (user)           |
| 2026-10-28       | clean, roms, bitstream (user)        | passed; hardware as expected |
| 2026-10-28 09:58 | `make bitstream` (agent), in place   | passed (B7)                  |
| 2026-10-28       | hardware (user), B7                  | superseded by B8             |
| 2026-10-28       | `make check` (forks), in place       | failed as expected (C1)      |
| 2026-10-28 11:12 | make roms, bitstream (agent), B8     | passed; `.xpr` unchanged     |
| 2026-10-28       | hardware (user), B8                  | passed                       |
| 2026-10-28       | `make diffs`, `make check` (forks)   | check passed (C2)            |
| 2026-10-28 12:37 | `make bitstream` (agent), V2, A1     | passed (B9)                  |
| 2026-10-28       | hardware (user), B9                  | passed (sw13, sw14, sw15)    |
| 2026-10-28       | LICENSE, READMEs, tool trim; check   | check passed (C3)            |
| 2026-10-28       | fresh clone: port, check, roms       | passed (C4)                  |
| 2026-11-04       | README branch name; `make check`     | README ok; `.xpr` differs C5 |
| 2026-11-04       | `.xpr` restored; `make check`        | passed (C5)                  |
| 2026-11-04       | amend, branch renamed (user)         | `15ba8a0`, was `aec2a09`     |

Build results:

- B1: 0 errors, 0 critical warnings, 31 warnings; LUT 2321 (11.16 %), FF 992 (2.38 %),
  BRAM tile 33/50 (66.00 %), DSP 0.
- B2: 30 warnings, latch 6H removed; WNS 15.884 ns, WHS 0.111 ns (540 endpoints);
  no_clock 900 (was 922), unconstrained 2566 (was 2590); LUT 2251, BRAM tile 33/50.
- B3: WNS 15.944 ns, WHS 0.107 ns (595 endpoints); no_clock 875, unconstrained 2533;
  the run left the `.xpr` `Path` localized (re-normalized 2026-10-27).
- B4: 0 errors, 30 warnings; WNS 15.837 ns, WHS 0.156 ns (627 endpoints); no_clock 867,
  unconstrained 2517; LUT 2261, BRAM tile 33/50. `bitstream.sh` restore failed
  (`/tmp/dkongjr_basys3_bitstream/saved.xpr` missing at the end of the run, cause not
  identified); `.xpr` re-normalized, no change besides `Path`.
- B5: WNS 14.994 ns, WHS 0.122 ns (636 endpoints); `.xpr` restored by `bitstream.sh`.
- B6: 0 errors, 30 warnings; WNS 15.645 ns, WHS 0.059 ns (640 endpoints); no_clock 867,
  unconstrained 2516; LUT 2250, BRAM tile 33/50; `.xpr` restored by `bitstream.sh`.
- B7: core sources in place, patched in the fork, inferred RAM (no `gowin_ram.v`);
  0 errors, 30 warnings, no Gowin references; WNS 15.862 ns, WHS 0.085 ns (640
  endpoints); LUT 2248, LUT as memory 81, BRAM tile 33/50 (same RAM mapping as B6).
- C1: core sources and copies match (L1, L2). Remaining: PROM script and 4
  `tools_prom_src` files only in the fork (no creation patches, L3); wrapper, XDC,
  `.xpr` content (no `basys3/*.patch` yet).
- B8: minimal fork scripting (`Makefile`, PROM script, `basys3/build.tcl`); `make roms`
  compiled the tool and wrote 11 PROM files; `make bitstream` passed; tracked `.xpr`
  byte-identical to its pre-build copy.
- C2: the fork tree under `TN20K-DonkeyKongJR/` equals the pinned upstream archive +
  normalization + 7 patches in `patches/` + project regenerated from the 3 patches in
  `basys3/` (file sets and contents of all non-ignored files).
- B9: sw13 video select, sw14 on JA2; 0 errors, 30 warnings; WNS 14.259 ns, WHS
  0.071 ns (654 endpoints). Found after the build: the fork `.xpr` had an absolute
  `Path` and two `sim_1` options (`TopModule`, `TopLib`) from a Vivado GUI session
  between 11:46 and 12:19; `make diffs` had recorded them. `.xpr` re-normalized, the two
  options removed, `.xpr` patch regenerated (414 changed lines), `make check` passed.
- C3: 9 patches in `patches/`, 3 in `basys3/`; `LICENSE` rescoped to the Basys 3 port
  files; `basys3/README.md` new; Basys 3 section in the upstream `README.md`.
- C4: fork root files as creation patches (`fork_makefile`, `fork_gitignore`,
  `fork_license`); 12 patches. Fresh clone of the upstream (commit `42d7854`) in
  `/tmp`: `make port` then `make check` passed; non-ignored file set and contents equal
  the working fork; `make roms` produced 11 PROM files. `make corepatch` regenerated
  the 4 core patches byte-identical.
- C5 (2026-11-04): branch rename to `Port-to-Basys-3`, `readme_basys3_section` regenerated
  (one line). `make check`: `README.md` equal; `dkongjr_basys3.xpr` differs. The fork
  `.xpr` committed in `aec2a09` carries an absolute `Path`, a different file order and
  `FileInfo` differences (`dkongjr_dac.sv`, `xilinx_ram.v`) against
  `basys3/dkongjr_basys3_xpr.patch`. Present before the rename. Cause: a Vivado save in
  `aec2a09` (entry order, absolute `Path`, `SFType="SVerilog"` dropped from
  `dkongjr_dac.sv`). The patch output equals the `.xpr` of `820e07a`. Resolution (user,
  2026-11-04): `.xpr` restored to that content and folded with the README line into
  `aec2a09` (amend); `make check` passed on a fresh clone with an `upstream` remote.
