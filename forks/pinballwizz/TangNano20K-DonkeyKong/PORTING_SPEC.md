# Donkey Kong Basys 3 port: porting specification

Status (2026-11-03): stage 1 (direct port) built and running on hardware, re-authored
sample ROM and multi-channel sample player in the core (both builds), `make check` and
`make gowin` passed, committed (`794fc59`) and pushed to the fork
`red-bote/TangNano20K-DonkeyKong`. Next: stage 2 clock enables, sound CPU decay,
low-pass filter, sound switches, DKJr mixer (section 4).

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

## 2a. Sound analysis (2026-11-02)

Method as DKJr PORTING_SPEC 2.7. Script: agent scratchpad `dkcorr.py`, `dkwalk.py`
(not kept).

- Sample data: upstream `tools/dk_wave.bin` (39,168 bytes, 8-bit unsigned, centred on
  `0x80`), identical to upstream `proms/snd/dkong_wav.vhd` (`addr(15 downto 0)`, full
  16-bit address, no 13-bit cut as in the DKJr Tang build).
- Origin: MAME `dkong` sample set from `douglaslassance/mame-setup` `samples/dkong.zip`
  (Git LFS, SHA-256 `28949f4b...625725`, 5 WAVs, 11,025 Hz 8-bit mono, dated
  2004-09-24). No decimation, sample rate as the ROM.

  | WAV         | Frames | ROM offset | Correlation          | Note                    |
  |-------------|--------|------------|----------------------|-------------------------|
  | jump        | 7721   | `0x1000`   | 1.000                | exact                   |
  | dkstomp     | 5970   | `0x3000`   | 1.000                | exact                   |
  | run03       | 2081   | `0x0000`   | 0.999                | from WAV sample 177     |
  | run01       | 2065   | -          | < 0.52               | not in the ROM          |
  | run02       | 2048   | -          | < 0.75               | not in the ROM          |

- ROM map (activity above +-3 of `0x80`):

  | Range             | Content           | Used by the player          |
  |-------------------|-------------------|-----------------------------|
  | `0x0000-0x07D5`   | walk (run03)      | yes, 2006 B, active 57-1378 |
  | `0x1000-0x2E29`   | jump              | yes, 7722 B (full)          |
  | `0x3000-0x474E`   | stomp (dkstomp)   | yes, 5967 B (full)          |
  | `0x5000-0x98FF`   | 3 segments, loud  | no, origin not identified   |

  `0x5000-0x98FF`: active `0x5000-0x603B`, `0x61F0-0x7DAF`, `0x7EEE-0x98FF` (peaks
  127, clipping), not in the MAME `dkong` set, not in the DKJr ROM.
- Player: `dkong_wav_sound.vhd` (instance `analog_sound`), one channel, one byte per
  2228 `I_CLK_24576M` cycles (11,030 Hz, MAME 11,025 Hz).
- Triggers: CPU writes, data bit 0, 6H latch `0x7D00-0x7D07` (`dkong_adec` U_6H,
  `W_1C_Q2`). Start on the 1 to 0 edge of the latch bit.

  | Sample | Trigger         | Start    | Priority (`status1`) | Interrupts      |
  |--------|-----------------|----------|----------------------|-----------------|
  | walk   | `0x7D00` 6H[0]  | `0x0000` | `011`                | stomp           |
  | jump   | `0x7D01` 6H[1]  | `0x1000` | `111`                | walk, stomp     |
  | stomp  | `0x7D02` 6H[2]  | `0x3000` | `001`                | nothing         |

  A trigger starts only if its code exceeds the playing one: a walk during a walk, a
  stomp during a walk or jump, and anything during a jump are ignored. Walk occupies
  the player 182 ms per step (active 120 ms).
- Other sound latches: 6H[5:3] and 5H[0] (`0x7D80`, sound CPU interrupt) form
  `W_SOUND_CNT` (8035 T0, T1, P2.5, INT). 3D latch (4 bits, `0x7C00`) is the tune
  number read by the 8035 (`S_D1`).
- Digital sound: 8035 P1 (`I8035_PAI`) straight to the mixer, no envelope. The DAC-08
  discharge circuit (DKJr: gaz68 `dkongjr_dac`, decay enable P2.7) is not modelled.
- Mixer: `'0' & sample + digital`, limiter `0x080-0x17F`, 12.288 MHz, 1-bit DAC
  (`dac.vhd`). Both `O_SOUND_OUT_L/R` carry the same signal.
- MAME 0.110 (`historic-mame` tag `mame0110`, `src/sndhrdw/dkong.c`, `dkong_sh1_w`):
  walk/jump/stomp on sample channels 0/1/2 (overlapping), start when the latch bit
  changes to nonzero (0 to 1). Walk rotates over `sample_order = {1,2,1,2,0,1,0}`
  (run02, run03, run02, run03, run01, run02, run01), counter modulo 7. Driver comment:
  7D02 "boom (gorilla stomps foot)".
- User decisions (2026-11-02): three walk sounds, three channels as MAME, trigger edge
  kept as the core (1 to 0), changed to 0 to 1 (as MAME) after the counter analysis.
- Sample sets:
  - User `~/roms/samples/dkong.zip` (SHA-256 `556800ad...dbd9aaf`): 1999 set,
    `effect00/01/02.wav` (11,025 Hz 8-bit) = run03, jump, dkstomp (correlation 0.999,
    0.997, 0.998). One walk sound only. `readme.txt` names dithsworld.cjb.net.
  - Agent download `/tmp/dk_samples/s.zip`: Git LFS media URL
    `media.githubusercontent.com/media/douglaslassance/mame-setup/main/samples/dkong.zip`
    (same repository as the DKJr analysis), 2004 set with run01-03.
  - User replaced `~/roms/samples/dkong.zip` with the 2004 set (2026-11-02, SHA-256
    `28949f4b...625725`, verified).

### 2b. Three-channel sample player (design, 2026-11-02)

- Sample ROM generated by `make roms` from the user's MAME sample zip (`SAMPLEZIP`,
  default `${ROMDIR:-~/roms}/samples/dkong.zip`), not tracked (gitignored like the
  PROM VHDL). Upstream `dkong_wav.vhd` stays for the Tang build.
  - `tools/make_dkong_samples.py` (new, python3): reads the WAV `data` chunks (8-bit
    mono 11,025 Hz, checked), writes `dkong_samples.bin`, slots padded with `0x80`,
    WAVs not trimmed (leading silence played as MAME does), cut to the slot size.
  - `make_vhdl_prom` writes `proms/dkong_samples.vhd` (entity `dkong_samples`).

  | Slot | Address         | WAV         | Frames | Cut  |
  |------|-----------------|-------------|--------|------|
  | 0    | `0x0000-0x07FF` | run01       | 2065   | 17   |
  | 1    | `0x0800-0x0FFF` | run02       | 2048   | 0    |
  | 2    | `0x1000-0x17FF` | run03       | 2081   | 33   |
  | 3    | `0x1800-0x2FFF` | dkstomp     | 5970   | 0    |
  | 4    | `0x3000-0x4FFF` | jump        | 7721   | 0    |

  Cut frames are trailing silence (active parts end at 1257, 1416, 1398).
- Player `basys3/dkong_wav3.vhd` (new, Basys 3 only): three channels (walk, jump,
  stomp), one ROM read per channel per sample (time-multiplexed, 4 clocks each),
  11,030 Hz tick (2228 clocks), each channel plays its whole slot. A trigger restarts
  its channel (MAME `sample_start`). Walk rotation `{1,2,1,2,0,1,0}` (slot index),
  counter modulo 7. Triggers 6H[2:0], 2-FF synchronized. Edge history: 1 to 0, then
  0 to 1 (MAME), back to 1 to 0 on 2026-11-03 (user decision, 0 to 1 TBD, see 2e).
  Output: sum of the signed channels.
- Schematic check (2026-11-03, TKG4-13 CPU board schematic, agent reading of the
  scan):
  - Page 2: 6H LS259 outputs Q0-Q5 each pass an LS04 inverter (6J). `CLR` (pin 15) is
    on the reset line shared with 5H and 3D (outputs 0 after reset).
  - Page 3, rows F-H, columns 10-15: three LS05 open-collector inverters (6L, pins
    9/8 with R36 1K, 13/12 with R32 10K, 11/10 with R10 10K pull-ups) drive the analog
    effect circuits through series capacitors (C25 3.3u, C21 1u, C18 1u) with clamp
    diodes to ground (D5, D4, D9) into C1815 transistor bases (Q2, Q5 and the Q6
    network). Only a rising LS05 output passes a positive pulse to a base.
  - Chain: 6H Q, LS04 (6J), LS05 (6L): LS05 output follows Q (released when Q = 1).
    The circuits fire on Q 0 to 1, the sound request. The 6J to 6L connection crosses
    the page boundary and is inferred, not traced.
  - Consequence: the 0 to 1 edge of `dkong_wav3` matches the board. The 1 to 0 edge of
    the core player and the gaz68 player does not. The schematic shows no trigger at
    reset (Q held 0 by `CLR`, a falling LS05 output is clamped). The power-on start
    reproduces the gaz68 ports, not a documented board behaviour (power-up transients
    of the LS05 outputs and pull-ups not analysed).
- Power-on start (2026-11-03, user decision): walk, jump and stomp start once after reset
  (`por_start`), as the gaz68 MiSTer core player and the DKJr port, whose edge detectors
  (`W_DMA_TRIG` reset 0, input `~6H`) see the cleared latch as an edge. The game program
  requests no sound at reset (`0x011B`). Walk at power-on uses rotation entry 0 (slot 1).
  Applies also to btnC reset.
- Fix (2026-11-03): a trigger during the ROM reads of a sample tick skipped the first
  byte and output one stale sample. Triggers are now held (`pend`) until the reads are
  done (at most 12 clocks). Simulation: power-on start of all three channels, walk
  slots 1 (power-on), then 2,1,2,0,1,0,1. Full design elaborates. `make check` passed.
  Build and listening test pending.
- Power-on start removed (2026-11-03, user decision after the schematic check):
  `por_start` deleted, 0 to 1 edge kept, `pend` fix kept. Simulation: no channel
  active before the first trigger, walk slots 1,2,1,2,0,1,0, jump and stomp start on
  their triggers. Full design elaborates. `make check` passed. Build and listening
  test pending.
- MAME discrete model (2026-11-03, mamedev/mame master `src/mame/nintendo/dkong_a.cpp`
  `dkong2b_discrete`, `src/devices/sound/disc_inp.hxx`, `disc_flt.hxx`):
  - Trigger inputs `DS_SOUND0/1/2_INV` (6J outputs, `DISCRETE_INPUT_NOT`) start at 1
    (latch 0). The trigger stages (`DISCRETE_RCDISC_MODULATED`, coupling capacitor
    `m_v_cap = 0` at reset) fire on INV 1 to 0 (latch 0 to 1), no trigger at reset.
    Confirms the 0 to 1 edge.
  - Stomp and jump have an envelope capacitor after the trigger transistor
    (`DISCRETE_RCDISC2`, `m_v_out = 0` at reset): stomp C20 3.3u charged through
    R8+R7 110K (tau 0.36 s), jump C17 4.7u through R30+R29 110K (tau 0.52 s). A
    trigger discharges the capacitor, the sound plays while it recharges. At power-on
    the capacitors start discharged, the same state as just after a trigger: stomp and
    jump sound once. Walk has no envelope capacitor (trigger stage into a CR filter):
    silent at power-on.
  - This is a power-up condition of the capacitors, physically plausible on the board
    (uncharged at power-on), not a latch or trigger effect. It corrects the earlier
    reading "no sound at reset" (trigger stage only). In MAME a hard reset re-runs
    the discrete reset, so it also sounds then.
  - The jump VCO (555, control voltage from `DS_SOUND1_INV`) runs at its idle setting
    at power-on, so the power-on jump differs in pitch from a triggered jump. A sample
    player can only approximate it with the normal jump sample.
  - Walk at power-on: the MAME trigger stage output is 0 from the first step (no
    envelope, coupling capacitor and input at rest), so no walk chirp. On a board a
    short pulse through C25 during the supply ramp is possible but not modelled.
  - Implemented (2026-11-03, user decision): `dkong_wav3` starts jump and stomp once
    after reset (`por_start`, power-on and btnC as a MAME hard reset), walk not.
    Superseded the same day (next item).
- Reverted (2026-11-03, user decision): `por_start` removed (no sound at reset), trigger
  edge back to 1 to 0 (`go := pend or (trig_d and not trig_s)`), as the core player
  and the gaz68 player. `pend` fix kept. 0 to 1 and the power-on sounds documented as
  known differences (2e) and possible later additions. Simulation: no channel active
  after reset, walk slots 1,2,1,2,0,1,0, jump and stomp on their triggers. Full design
  elaborates. `make check` passed. Build and listening test pending.
- Placement: wrapper level. `dkong_main` gets outputs `O_SOUND_DIG` (8035 DAC data
  `W_D_S_DAT`) and `O_SOUND_TRIG` (`W_6H_Q(2 downto 0)`), added to
  `dkong_main_io.patch`. The wrapper mixes digital + samples with the upstream
  limiter (`clamp(dig + samples, 0, 255)`) into `dac.vhd`. The core player and its
  mixer output `O_SOUND_OUT_L/R` stay for the Tang build. In the Basys 3 build they
  are unused (synthesis removes the upstream player and `dkong_wav`).
- `python3` becomes a build requirement of `make roms`.
- Implemented 2026-11-02: `make_dkong_samples.py`, PROM script step 4 (run: slots as
  in the table), `dkong_wav3.vhd`, `dkong_main` outputs, wrapper mixer (`snd_sum`,
  limiter, `dac.vhd`), `.xpr` (+2 files), `Makefile` (`dkong_samples` in `GEN_PROMS`).
  Patches: `dkong_main_io` (regenerated), `dkong_proms_sh`, `fork_makefile`, new
  `dkong_samples_py`, `dkong_wav3`. `xelab` of the design: no errors. Simulation
  (agent scratchpad `tb_wav3.vhd`, xsim): 8 walk triggers start slots 1,2,1,2,0,1,0,1,
  jump and stomp start during a walk (3 channels active), output = sum. `make check`
  passed. Build and listening test pending.
- Main CPU sound code (agent hand disassembly of `dkong_prog.bin`, 2026-11-02, not
  verified in MAME):
  - `0x011B` (init): writes 0 to `0x7D00-0x7D07`, `0x7D80`, `0x7C00` and clears the
    request counters `0x6080-0x608B`. No sound request at reset.
  - `0x00E0` (per call, returns while `0x6007` is nonzero): for each of the 8 bits
    `0x7D00-0x7D07`, counter `0x6080+i` nonzero: decrement, write 1, else write 0. A
    request holds its latch bit at 1 for the counter's number of calls, then 0.
  - `0x00FA`: tune number from `0x608B`/`0x6089` to `0x7C00` (3D latch). `0x7D80` = 1
    while counter `0x6088` is nonzero (8035 interrupt).
  - `0x00E0` is called once per NMI (handler `0x0066`, NMI from VBLANK, about 60.6 Hz:
    6.144 MHz / 384 / 264).
  - Counter values (all 3):

    | Sound | Counter  | Set at (`ld ...,3`)                                  |
    |-------|----------|------------------------------------------------------|
    | walk  | `0x6080` | `0x1D8F`                                             |
    | jump  | `0x6081` | `0x1BAC`                                             |
    | stomp | `0x6082` | `0x044B`, `0x0B43`, `0x0B8C`, `0x18BC`, `0x19CD`     |

    A request sets the bit to 1 at the next NMI, keeps it for 3 NMIs and writes 0 at
    the 4th: the 1 to 0 edge comes 3 frames (about 49.5 ms) after the 0 to 1 edge. A
    new request within those 3 frames extends the pulse (no new edge, MAME and core
    alike).
  - Consequence: MAME starts a sample at the request (0 to 1), the core player and
    `dkong_wav3` (1 to 0) 49.5 ms later, for walk, jump and stomp. `dkong_wav3`
    changed to 0 to 1 (user decision 2026-11-02), the core player unchanged.
- Event names (walk, jump, stomp) from the MAME WAV names and the core comments
  (`Foot` = stomp). Not verified against the MAME driver or schematics.

### 2e. Known differences from the board (sound)

Reference: TKG4-13 CPU board schematic and MAME `dkong2b_discrete` (2b, 2026-11-03).
Current Basys 3 build: gaz68 player (`dkong_wav_gaz68.v`, 2f: samples, 1 to 0 trigger,
walk, jump and stomp at every reset).

| Item           | Board, MAME discrete     | Basys 3 build             |
|----------------|--------------------------|---------------------------|
| Trigger edge   | 0 to 1 (request)         | 1 to 0, 3 frames later    |
| Power-on sound | jump, stomp (empty caps) | walk, jump, stomp (reset) |
| Sound shape    | 555 VCO, osc., noise, RC | fixed samples (MAME 2004) |
| Walk variation | circuit interaction      | run01-03 rotation         |
| Retrigger      | partly charged cap       | sample restarts           |
| 8035 envelope  | DAC-08 discharge (P2.7)  | none (upstream core)      |
| Mix levels     | board mixing network     | core limiter              |

To be evaluated:
- 0 to 1 trigger (TBD): matches the schematic (6H, LS04 6J, LS05 6L, capacitor-coupled
  transistor stages fire on a rising LS05 output) and MAME (`dkong_sh1_w` of the sample
  driver, `DISCRETE_RCDISC_MODULATED` of the discrete model). Change: edge test
  `I_DMA_TRIG(trig_s[n])` instead of `~trig_s[n]` in `dkong_wav_gaz68.v` (DKJr alike).
  Kept at 1 to 0 for now, as the upstream core
  player, red-bote and the DKJr ports (user decision 2026-11-03).
- 8035 decay (`dkongjr_dac`), discrete model (2d).

Power-on reset (POR) behaviour, findings 2026-11-03:
- MAME (`dkong2b_discrete`) plays jump and stomp at power-on and on a hard reset, not
  walk. Cause: the envelope capacitors after the trigger transistors (jump C17 4.7u,
  stomp C20 3.3u, recharged through 110K, tau 0.52 s and 0.36 s) start at 0 V
  (`DISCRETE_RCDISC2` reset `m_v_out = 0`), the state right after a trigger. The
  trigger stages themselves do not fire at reset (latch cleared, inputs at rest).
  Walk has no envelope capacitor: silent.
- On the board the capacitors are also uncharged at power-on, so the same jump and
  stomp are expected. A board reset without power cycling does not discharge them.
  A walk chirp from the supply ramp (C25 pull-up) is possible but not modelled
  anywhere.
- Explanations attributing the sound to floating latches or CPU start-up (pasted web
  text, unsourced, also names an AY-3-8910 that the board does not have) do not match
  the MAME model.
- The gaz68 player (red-bote, DKJr 4-channel) plays walk, jump and land/stomp at every
  reset as a side effect of its edge detector reset value (`W_DMA_TRIG` 0, input
  `~6H` 1). The DKJr 1-channel player (Degawa) plays jump. Neither models the
  capacitors.
- Basys 3 build: walk, jump and stomp at every reset (power-on and btnC), side effect
  of the gaz68 player as in the DKJr port (2f, user decision). Not the board model
  (jump and stomp only, power cycle only). Possible later additions: jump and stomp
  only (e.g. walk trigger held until the first game write), or the capacitor initial
  state in a discrete model (2d).
  The jump oscillator pitch at power-on (idle control voltage) differs from a normal
  jump and cannot be reproduced with samples.

### 2f. gaz68 sample player (design, 2026-11-03)

User decision 2026-11-03: replace `dkong_wav3` by the gaz68 player used in the DKJr
port, for one player across the ports (maintainability, refactoring over minimal
change). gaz68 file unmodified, including its reset behaviour (user decision).

- `basys3/dkongjr_wav_dma.v`: copy of the DKJr port file
  (`TN20K-DonkeyKongJR/src/dkongjr_verilog/dkongjr_wav_dma.v`: gaz68
  `dkongjr_wav_sound.v`, commit `c38f456`, renamed, `VOL_EN` default 0, no DSP). No
  license stated.
- `basys3/dkong_wav_gaz68.v` (new, replaces `dkong_wav3.vhd`, same ports `I_CLK`,
  `I_RSTn`, `I_TRIG[2:0]`, `O_SAMPLE[9:0]`, so the wrapper changes only the entity
  name):
  - three `dkongjr_wav_dma` channels, triggers `~I_TRIG[n]` (1 to 0 of 6H, as DKJr),
    `I_DIV` 2229 (11,025 Hz), no stop input.
  - addresses and lengths (last sample of the slot, ROM `dkong_samples` 0x5000 bytes):
    walk `{2'b00, multsample, 11'h000}` length `0x07FF`, stomp `0x1800` length `0x17FF`,
    jump `0x3000` length `0x1FFF`.
  - walk rotation `multsample` {1,2,1,2,0,1,0} stepped on each walk trigger, as DKJr.
  - ROM time sharing: own 4-bit phase counter, one step per 4 clocks (as the core
    H counter at 6.144 MHz in DKJr), address mux at phases 0/2/4, channel data taken
    at 1/3/5. No core `H_CNT` port needed.
  - `O_SAMPLE` = sum of the three 16-bit channels, bits [17:8] (same scale as the
    previous 8-bit-based sum).
- Reset: walk, jump and stomp start at every reset (gaz68 detector reset value),
  documented in 2e.
- `dkong_wav3.vhd` and `dkong_wav3.patch` removed. `.xpr`: `dkong_wav3.vhd` replaced
  by the two Verilog files.
- Implemented 2026-11-03: patches `dkong_wav_dma` (player copy), `dkong_wav_gaz68`
  (glue), wrapper instance `dkong_wav_gaz68` (`snd_wav` std_logic_vector), `make diffs`.
  Simulation (agent scratchpad `tb_gaz68.v`, xsim): jump and stomp (and walk, slot 0)
  start after reset, walk triggers then slots 1,2,1,2,0,1,0,1, jump and stomp on their
  triggers, 59 walk samples equal to the ROM image (`dkong_samples.bin`). Full design
  elaborates. `make check` passed. Build and listening test pending.

### 2g. Re-authored sample ROM (design, 2026-11-03)

User decisions 2026-11-03: track a re-authored `tools/dk_wave.bin` on `Port-to-Basys-3`
with a new compact layout, re-authored by the tooling from the MAME sample zip when
present. The sample player stays at wrapper level (`dkong_wav_gaz68.v`, origin: own
glue around gaz68's `dkongjr_wav_dma`, see 2f).

- Layout (20,480 bytes, `0x80` padding, WAVs not trimmed): run01 `0x0000`, run02
  `0x0800`, run03 `0x1000`, dkstomp `0x1800`, jump `0x3000` (as `dkong_samples`, 2b).
  The unidentified upstream region `0x5000-0x98FF` is dropped.
- `tools/make_dkong_samples.py` writes `tools/dk_wave.bin` (was `dkong_samples.bin` in
  `tools/unzip/`). `make_dkong_proms.sh`: with `SAMPLEZIP` or `ROMDIR/samples/dkong.zip`
  present, re-author `tools/dk_wave.bin`, else keep the tracked one. Then always
  `make_vhdl_prom` to `proms/snd/dkong_wav.vhd` (entity `dkong_wav`, `addr(14 downto 0)`).
  Both files tracked. `dkong_samples.vhd` dropped (Basys 3 player reads `dkong_wav`).
- Core (both builds), patch `dkong_wave_layout.patch`:
  - `dkong_main.vhd`: `ROM_WAV` `addr => wav_addr(14 downto 0)` (was 15 downto 0).
  - `dkong_wav_sound.vhd` (Tang core player): slot bases walk `0x1000` (run03, as
    upstream), jump `0x3000`, stomp `0x1800` instead of `0x0000`, `0x1000`, `0x3000`.
    Lengths unchanged (fit the slots). Walk now includes run03's leading silence
    (235 samples, 21 ms, not trimmed). Tang build changes: `make gowin` and a Tang test.
- Binary patch: `dkong_wave_samples.patch` (git format, `GIT binary patch` for
  `dk_wave.bin`, text diff for `dkong_wav.vhd`). Tooling refactor: `apply_patches.sh`
  applies patches containing `GIT binary patch` with `git apply` (GNU `patch` cannot),
  forks/SPEC.md updated. MAME-derived sample data is then in the fork and in the
  metadata patch (upstream already ships its own sample data the same way).
- Implemented 2026-11-03: `make_dkong_samples.py` writes `tools/dk_wave.bin`,
  `make_dkong_proms.sh` re-authors it when the zip is present and always writes
  `proms/snd/dkong_wav.vhd` (entity `dkong_wav`, `addr(14 downto 0)`), `dkong_samples`
  removed (`.xpr`, `Makefile`), glue ROM entity `dkong_wav`. Patches:
  `dkong_wave_samples` (git binary, 327 KB), `dkong_wave_layout`, regenerated
  `dkong_proms_sh`, `dkong_samples_py`, `fork_makefile`, `dkong_wav_gaz68`, `make diffs`.
  Simulation: Basys 3 player as in 2f (59 walk samples equal to `dk_wave.bin`); Tang
  core player first addresses stomp `0x1801`, walk `0x1001`, jump `0x3001` (agent
  scratchpad `tb_core_wav.vhd`, also shows its jump at reset). Full design elaborates.
  `make check` passed (binary patch applied by `git apply`). Pending: Basys 3 build and
  listening test, `make gowin`, Tang hardware test.
- Docs 2026-11-03: `basys3/README.md` (creation patch `dkong_basys3_readme`: build with
  `SAMPLEZIP`, IO, DIP, core changes, sound and known differences, third-party table,
  license as stated in the file headers), upstream README section
  (`readme_basys3_section`), LICENSE exclusions (core GPL-3.0 per headers, gaz68 player,
  MAME sample data), wrapper header license line (core GPL-3.0 per headers). Resource
  table pending the next build.

### 2h. Upstream PRs and Tang build integrity (plan, 2026-11-03)

User goal (2026-11-03): submit PRs to pinballwizz for fixes and improvements that
apply to the Tang build, and keep the Tang build of `Port-to-Basys-3` building (no
Tang hardware available, so build checks only).

- Rule: every core patch keeps the Tang project building. `make gowin` after each core
  change, results (errors, resources, timing) recorded in section 5. Pending for the
  current state (`dkong_wave_layout` changes the Tang player).
- One concern per patch (existing rule): each PR is one patch cherry-picked onto
  upstream `main`.
- Classification of the current patches:

  | Patch                      | For the Tang build                   | PR            |
  |----------------------------|--------------------------------------|---------------|
  | `dkong_col_rom_port`       | fix, illegal partial association     | yes           |
  | `dkong_scanlines_signal`   | portability, no change               | yes           |
  | `dkong_main_io`            | ports with defaults, no change       | with consumer |
  | `dkong_wave_samples/layout`| ROM 39 to 20 KB, all MAME samples    | with player   |
  | `tools_prom_src`, `*_sh/py`| Linux ROM generation                 | yes           |
  | wrapper, XDC, `.xpr` etc.  | Basys 3 only                         | no            |

- Decision (user, 2026-11-03): sound improvements go into the core so the Tang build
  gets them: gaz68 player (three walk sounds, overlapping effects), and next turn the
  8035 decay, low-pass filter and DKJr mixer.
  - Files to `src/dkong/` (`dkong_wav_gaz68.v`, `dkongjr_wav_dma.v`), added to the
    Tang `.gprj`.
  - `dkong_main` generic `SND_EXT` (default 0: upstream player and mixer), generate
    branch with the gaz68 player feeding the core mixer. Tang top and Basys 3 wrapper
    set `SND_EXT => 1` (Tang only if `make gowin` fits and meets timing).
  - Wrapper sound block reverts to the core output `O_SOUND_OUT_L`. `O_SOUND_DIG`,
    `O_SOUND_TRIG` removed from `dkong_main_io`.
  - Gowin: mixed VHDL/Verilog as in the DKJr Tang project, component declaration for
    the Verilog module in `dkong_main`.
- `make gowin` (2026-11-03, current state with `dkong_wave_layout`): first run failed,
  the Tang `.gprj` expects `proms/snd/dkong_cpu1.vhd`, `dkong_cpu2.vhd` and the PROM
  script wrote them to `proms/`. Fixes: PROM script moves them to `proms/snd/`
  (`.gitignore` `/*/proms/snd/dkong_cpu*.vhd`, `.xpr`, `Makefile` paths), `gowin.sh`
  copies PROM VHDL from subdirectories. Second run: 0 errors (synthesis 29 warnings,
  place and route 20 warnings), bitstream produced, 70 s. Baseline: logic 3265/20736
  (16 %), registers 1209 (8 %), CLS 2144 (21 %). Fmax of the derived clocks: 6.144 MHz
  domain 64.7 MHz, 3.072 MHz domain 50.4 MHz, others above 140 MHz. The upstream
  project has no timing constraints: Gowin reports 586 setup and 258 hold violated
  endpoints against its default 100 MHz, not meaningful for these clocks.
- Move into the core, implemented 2026-11-03:
  - `src/dkong/dkong_wav_gaz68.v`, `src/dkong/dkongjr_wav_dma.v` (moved from `basys3/`,
    creation patches `dkong_wav_gaz68`, `dkong_wav_dma`).
  - `dkong_sound_ext.patch`: `dkong_main` generic `SND_EXT` (default 0), component
    declaration of the Verilog module, `snd_ext_on` generate: player on
    `I_CLK_24576M`, `I_RESETn`, `W_6H_Q(2 downto 0)`; mixer `dig + sample` limited to
    0..255 in offset binary (unsigned arithmetic, the file uses std_logic_arith and
    numeric_std together); `dac_in` selects it, `snd_ext_off` keeps `dac_di`.
  - `dkong_main_io.patch`: `O_SOUND_DIG`, `O_SOUND_TRIG` removed.
  - `tang_snd_ext.patch`: Tang top `generic map (SND_EXT => 1)` (top normalized to LF),
    `.gprj` with the two Verilog files.
  - Basys 3 wrapper: `SND_EXT => 1`, audio from `O_SOUND_OUT_L`, wrapper mixer and DAC
    removed. `.xpr` paths to `src/dkong/`.
  - Results: Basys 3 design elaborates. `make gowin`: 0 errors (synthesis 23 warnings,
    place and route 20), core player `analog_sound` and `ROM_WAV` swept (unused), logic
    3580/20736 (18 %, baseline 16 %), registers 1340 (9 %), BSRAM 42/46 (92 %, baseline
    not recorded), main clock (rPLL 25 MHz) Fmax 118 MHz, 3.072 MHz domain 46.9 MHz.
    `make check` passed. Pending: Basys 3 build and listening test, Tang hardware
    test (not available).
- Conventions (user, 2026-11-03):
  - Imported sources keep their names and are changed minimally: `dkongjr_wav_dma.v`
    keeps gaz68's Author line and the provenance note, the glue keeps the name
    `dkong_wav_gaz68`. gaz68 is credited there and in the READMEs only; other comments
    describe the function ("multi-channel sample player": `dkongjr_wav_dma` supports up
    to 8 channels, DK uses 3, DKJr 4).
  - Files mixing tabs and spaces (e.g. the Tang top): new or edited lines follow the
    neighbouring lines, untouched lines are not reformatted. Tang top line 87:
    ` SND_EXT        => 1    -- ...` as the port map lines around it.
- Sample source verification (2026-11-03): `make_dkong_samples.py` holds the source URL
  (douglaslassance/mame-setup `samples/dkong.zip`, zip SHA-256 `28949f4b...625725`) and
  the SHA-256 of each of the 5 WAVs, warns on a different set (then `dk_wave.bin`
  differs from the tracked file). Run with the user's zip: no warning, `dk_wave.bin`
  unchanged. The zip itself is not tracked: `dk_wave.bin` already holds its sample
  data, the WAV headers add nothing, and MAME sample sets are distributed separately
  from MAME with no stated license.
- PR set after the move: `dkong_col_rom_port`, `dkong_scanlines_signal`, tools, and the
  sound set `dkong_wave_samples` + `dkong_wave_layout` + `dkong_wav_dma` +
  `dkong_wav_gaz68` + `dkong_sound_ext` + `tang_snd_ext` (enabling it in the Tang top is
  the maintainer's choice). `dkong_main_io` stays Basys 3 support (ports with defaults).

### 2i. Sound options and scanlines on switches (design, 2026-11-03)

User decisions 2026-11-03: decay and filter as DKJr, switchable, no 1-channel option (a
second 20 KB sample ROM, Tang BSRAM 42/46, not distinguishable by ear in DKJr),
scanlines in 4 levels.

| Switch   | Function                          |
|----------|-----------------------------------|
| sw0-sw7  | DIP switches                      |
| sw8, sw9 | free                              |
| sw10     | 8035 decay off                    |
| sw11     | low-pass filter off               |
| sw12     | reserved                          |
| sw13     | 15 kHz video                      |
| sw14     | scanlines, 50 %, 31 kHz only      |
| sw15     | audio off                         |

- Revised switch scheme (user, 2026-11-04, `.agent/rules/30-hdl-conventions.md`), wrapper
  only: sw15 audio off, sw14 scanlines (50 %, via a `scanlines` signal), sw13 15 kHz,
  sound options counting down from sw12 with the same switch per function as DKJr:
  sw12 reserved, sw11 filter off, sw10 decay off (`snd_opt <= sw(10) & sw(11) & '0'`, the
  core encoding of `I_SND_OPT` unchanged), DIP sw0-sw7. PmodAMP2 GAIN fixed at low gain
  (`JXADC(1) <= '1'`). README switch tables updated. `make elab`, `make diffs`,
  `make check` passed (no core change, no `make gowin`).
- `dkong_main` inputs (Basys 3 support, defaults keep the Tang top unchanged):
  `I_SND_OPT(2 downto 0)` default `"000"` (DKJr encoding: [0] reserved, [1] filter
  off, [2] decay off), `I_SCANLINES(1 downto 0)` default `"00"` driving the scandoubler
  `scanlines` signal.
- `src/dkong/dkong_snd_ext.v` (new, Verilog, after the DKJr `snd_ext` branch): the
  multi-channel player (`dkong_wav_gaz68`), 8035 DAC data widened to 16-bit signed,
  decay `dkongjr_dac` (enable 8035 P2.7 low), `iir_2nd_order` (1916 Hz, 48 kHz), 19-bit
  mix of samples (`O_SAMPLE` << 8) and digital sound, 16-bit limiter, 8-bit unsigned
  out to `dac.vhd`. Replaces the 8-bit mix of 2h in the `snd_ext_on` generate.
- `src/dkong/dkongjr_dac.sv`, `src/dkong/dkongjr_iir_filter.v`: copies of the DKJr port
  files (gaz68 MiSTer core, `use_dsp = "no"`), credited in their headers.
- Tang: `SND_EXT => 1` gets decay and filter on (inputs at default). `.gprj` gets the
  three files. `make gowin` decides (SystemVerilog file, resources).

- Implemented 2026-11-03: `dkong_main_io` (+`I_SND_OPT`, `I_SCANLINES`,
  `scanlines <= I_SCANLINES`), `dkong_sound_ext` (generate instantiates
  `dkong_snd_ext`, component), new `dkong_snd_ext_v`, `dkong_dac`, `dkong_iir_filter`
  (creation patches, the filter file without final newline), `tang_snd_ext` (`.gprj`
  +3 files), wrapper `I_SND_OPT => sw(10 downto 8)`, `I_SCANLINES => sw(12 downto 11)`,
  `.xpr` +3 files, README (switch table, sound, third-party), LICENSE.
- Results: Basys 3 design elaborates (xvlog `-sv` for `dkongjr_dac.sv`). `make gowin`:
  0 errors, logic 3870/20736 (19 %), registers 1416, BSRAM 42/46, DSP 3.5/24 (Gowin
  maps the filter multiplies to DSP), main clock Fmax 106.9 MHz (25 MHz needed).
  `make check` passed. Build 2026-11-03 13:42 (user): LUT 3337, FF 1350, BRAM 19, DSP 0,
  WNS 15.453, WHS 0.080, verified good on hardware (user). Nested clone removed (user).
  Pending: Tang hardware test (not available).
- `pal1_rom` "swept" (Gowin NL0002) in the Tang build, examined 2026-11-03: present since
  the re-authored 20 KB sample ROM (bisect over the core patches: only
  `dkong_wave_samples` + `dkong_wave_layout` trigger it, also with `SND_EXT => 0`).
  Upstream uses 46/46 BSRAM with PAL2 in 128 LUTs and PAL1 at 4 registers, the fork 42/46
  with PAL2 in one BSRAM. PAL1 and PAL2 share address and clock: read as a merge of the
  two palette PROMs, not a loss of red (netlist encrypted in the Gowin Education
  edition, no Tang hardware: not confirmed).
- Tooling 2026-11-03: `check.sh` and `gowin.sh` skip directories in the file list (the
  fork commit `9b5556f` contained a nested clone of the fork as a gitlink at
  `TangNano20K-DonkeyKong/`). The user removed it from the fork history on 2026-11-04
  (`9b5556f`, `f5d5d31` rewritten as `794fc59`, `688b4e2`, final tree identical). The
  directory skip stays in the tools.

### Clock enables (stage 2): maybe/todo

Not planned now (user, 2026-11-03). Considered when DKJr-like faults appear in the
Basys 3 build: garbled or blinking sprites, colour bleeding or flicker between tile
columns, placement-dependent changes between builds, hold violations or long
implementation runs. Approach then as DKJr 2.8 (one 24.576 MHz clock with enables,
generic for the Tang clocks).

### 2c. Discrete sound in logic: existing work (survey 2026-11-03)

- `MiSTer-devel/Arcade-DonkeyKong_MiSTer` (master `737a576`): `rtl/dkong_soundboard.sv`
  has walk as a discrete model (`rtl/mister-discrete/dk_walk.sv`: inverter
  oscillator, 555 VCO with control voltage, slew limiter, mixer, RC filters, 48 kHz
  sample enable), selectable against samples (`use_emulated_sfx`, commit `f9302ae`,
  2024-01). Jump and stomp remain samples (`dkong_wav_sound.sv`). Digital sound uses the
  gaz68 `dkongjr_dac` decay and IIR filter. Walk enable `~W_6H_Q[0]` (level).
- `jopdorp/MiSTer-Discrete` (GPL-3.0, Jegor van Opdorp, last push 2024-02): library of
  simplified subcircuit models (`astable_555_vco`, `invertor_square_wave_oscilator`,
  RC low/high pass, `resistive_two_way_mixer`, `rate_of_change_limiter`, `LFSR`,
  `Log2highacc`, `natural_log`), testbenches writing csv/wav, Falstad reference
  circuits, `dk_walk` example. No jump or stomp model. Not an energy-based simulation.
- `guljam/Arcade-Galaxian_MiSTer-Audio-Fix` (2026-10): Galaxian sound as a MAME discrete
  model (example of the MAME-derived approach, not Donkey Kong).
- Forum reports (misterfpga.org "Donkey Kong: Walking Sound Hack?" thread, unverified):
  emulated stomp/jump compared by ear, plans to extend MiSTer Discrete to DK sounds.
- Licenses: MiSTer-Discrete and the MiSTer DK core GPL-3.0, MAME `dkong_a.cpp` and the
  discrete library BSD-3-Clause.
- Gap: no FPGA model of the DK jump and stomp circuits found. Needed beyond
  MiSTer-Discrete: RC discharge envelope (`RCDISC2`), trigger stage
  (`RCDISC_MODULATED`), diode mixer, `RCINTEGRATE`, LFSR noise counter, DAC-08 decay
  (available as gaz68 `dkongjr_dac`).

### 2d. Deferred: discrete sound model (plan, 2026-11-03, not started)

Goal: replace the samples by a logic model of the TKG4-13 walk, jump and stomp
circuits and add the DAC-08 decay, closer to the board than samples (per-trigger
variation, power-on pitch, retrigger behaviour, no sample set). User: write up for
later (2026-11-03).

1. Walk: reuse `dk_walk.sv` and its MiSTer-Discrete modules (GPL-3.0, Jegor van
   Opdorp) as in the MiSTer DK core, provenance recorded. License question of the
   pinballwiz port applies (2026-11-03, deferred).
2. Jump and stomp: new modules after MAME `dkong2b_discrete` (BSD-3-Clause), in the
   MiSTer-Discrete conventions (48 kHz `audio_clk_en`, 16-bit signed, VCC = 2^14):
   trigger stage (`RCDISC_MODULATED`), envelope (`RCDISC2`, C17/C20, starts discharged
   at reset), 555 VCO with control-voltage mixer, inverter oscillator (jump), LFSR noise
   and counter (stomp), diode mixer, `RCINTEGRATE`, output scaling. Fixed-point
   coefficients precomputed, no DSP.
3. Reference: Python port of the MAME graph (double precision), checked against MAME
   audio (`mame dkong -wavwrite`) for each effect and for power-on. Fixed-point Python
   model to choose word widths. HDL testbenches compared with the fixed-point model.
4. DAC-08 decay: gaz68 `dkongjr_dac` (enable 8035 P2.7), as DKJr and the MiSTer core.
5. Integration: wrapper mixer, the gaz68 sample player kept selectable on a free
   switch (sw11 or sw12) as fallback. Without the samples `make roms` no longer needs
   the sample zip.
6. Effort: several days. Risk: 555 control-voltage interaction (MAME custom mixer),
   fixed-point precision of the long time constants (k about 4e-5 at 48 kHz).

## 3. Decisions (user, 2026-11-02)

1. Fork: plain upstream clone at `pinballwiz/TangNano20K-DonkeyKong`, branch
   `Port-to-Basys-3`. GitHub fork `red-bote/TangNano20K-DonkeyKong` created
   2026-11-03 (user): `origin` = the fork, `upstream` = pinballwizz (renamed by
   hand, `gh repo fork` did not rewire the clone). The dev tools take `META` from
   `upstream`. PRs: branch off `upstream/main`, one patch per PR (2h).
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
- Build 1 (user, 2026-11-02 14:59): synthesis failed, Synth 8-2398 at
  `dkong_main.vhd:659`, literal `"00"` on the Verilog scandoubler port `scanlines`
  (as DKJr wrapper). Fix: `dkong_scanlines_signal.patch` (signal `scanlines`).
  `make check` passed. Remaining synthesis warnings of note: Synth 8-1565 (expressions
  such as `not CLK_24M` as port actuals in `dkong_main`, `dkong_obj`, `dkong_vram`,
  accepted), Synth 8-6901 (`scandoubler_new.v` identifiers used before declaration).
- Not yet: Vivado build, hardware test, `basys3/README.md`, upstream README section,
  `make gowin`.

## 3b. Backlog: scanline levels (user, 2026-11-11)

- The scan doubler selects the scanline levels one bit too low (bits 4..1 of each
  6-bit colour for 1/2), so the top colour bit is lost on scanlines (sw14 up).
  Same bug as the MiST import fixed in the MiSTer-devel Congo Bongo port (its section
  3b, `basys3/mist_scandoubler_new.patch`): 1/2 = `{1'b0, c[5:1]}`,
  1/4 = `{2'b00, c[5:2]}`, 3/4 = their sum.
- Fix: core patch on `src/scandoubler_new.v` (upstream file of this repository,
  `I_SCANLINES`).
- To look at the next time this port is changed (not hardware tested).

## 4. Plan

1. User: clone upstream, create branch `Port-to-Basys-3`.
2. `machine.conf`, `make fetch`, `make project`.
3. Core patches: inferred RAM, clock enables, DIP, video.
4. Wrapper, XDC, PROM script, `build.tcl`, `Makefile`.
5. Build, hardware test, `make diffs`, `make check`, `make gowin`.
6. Todo (2026-11-03): scanlines on/off. `scandoubler_new.v` input `scanlines`
   (00 off, 01 25 %, 10 50 %, 11 75 %) is constant `"00"` in `dkong_main.vhd`. Add a
   `dkong_main` input (default `"00"`, Tang unchanged, in `dkong_main_io.patch`) and
   drive it from a free switch (sw11/sw12), 31 kHz output only.
7. Todo: discrete sound model (2d, deferred).
8. Next (user, 2026-11-03): sound CPU decay, low-pass filter, DKJr mixer, switches
   and scanlines (2i, in the core). Clock enables: maybe/todo (2i).
9. Pending: Basys 3 build and listening test (gaz68 player, re-authored ROM), resource
   table in `basys3/README.md`, `make metrics`, `make gowin`, Tang test, commits.
10. Done (2026-11-12): the "Resource use" section of `basys3/README.md` is replaced by a
   short Clock section. Build figures are tracked in `metrics.csv` only.

## 5. Status

| Date       | Step                          | Result                               |
|------------|-------------------------------|--------------------------------------|
| 2026-11-02 | upstream survey, spec draft   | decisions in section 3               |
| 2026-11-02 | `machine.conf`                | written                              |
| 2026-11-02 | stage 1 sources, patches      | elaboration ok, check passed         |
| 2026-11-02 | build 1 (user)                | synth error, fixed                   |
| 2026-11-02 | sound analysis (2a)           | decisions in 2a                      |
| 2026-11-02 | 3-channel player (2b)         | sim ok, check passed                 |
| 2026-11-03 | build (user), `dkong_wav3`    | timing met, looks good               |
| 2026-11-03 | gaz68 player (2f)             | sim ok, check passed                 |
| 2026-11-03 | sample ROM (2g), docs         | sim ok, check passed                 |
| 2026-11-03 | `make gowin` (agent)          | passed after `proms/snd` fix         |
| 2026-11-03 | player into core (2h)         | gowin passed, check passed           |
| 2026-11-03 | commit `9b5556f` (user)       | one commit, pushed to fork           |
| 2026-11-03 | sound options, scanlines (2i) | gowin passed, check passed           |
| 2026-11-03 | build 13:42 (user), hardware  | verified good (user)                 |
| 2026-11-04 | history rewrite (user)        | gitlink purged: `794fc59`, `688b4e2` |
