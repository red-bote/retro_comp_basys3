# Jailbreak Basys 3 port: porting specification

Status: built (2026-12-30) after the VLM5030 rework (section 3b). Picture,
controls, sound effects and speech work on hardware (user, 2026-12-30).
Selected by the user (2026-12-29: "keep going on all those, skip/defer the port if any
roadblocks"). Decisions below are the agent's, not reviewed by the user.

## 1. Upstream

- `MiSTer-devel/Arcade-Jailbreak_MiSTer`, HEAD `99836a8cdecd4beb40d7ef5094a3dbc09929c213`
  (2025-12-09). Fork tree `MiSTer-devel/Arcade-Jailbreak_MiSTer`, branch
  `Port-to-Basys-3`.
- Core: blackwine, Ace, MiSTer-X. MC6809E (Greg Miller), SN76489 and VLM5030 (Arnim
  Laeuger), filters (Jose Tejada, jt49_dcrm2). LF line endings.
- License: `LICENSE` in the root directory, MIT terms in the core headers.
- Romset `jailbrek.zip`: complete against the MRA CRCs (2026-12-29).

## 2. Survey (agent, 2026-12-29)

- One clock, 49.152 MHz, clock enables. Sprite ROMs and the line buffer latch on the
  inverted clock (half-period paths, 10 ns).
- KONAMI-1 at 1.536 MHz, 005849 video, SN76489, VLM5030 (gate level).
- ROM 145 KB (137 KB used, VLM5030 ROM 8 KB). Estimate 38 of 50 block RAM.
- Video: 384 x 264 at 6.144 MHz (16.0 kHz, 60.6 Hz), horizontal, 12 bits RGB.
- Vivado items (known from Gyruss, Juno First, Time Pilot '84): `dpram_dc` is an
  altsyncram, output ports on concatenations with constants, `work.` instances without
  `entity` in SN76489, SN76489 ready loop (LUTLP-1), VLM5030 inputs with default 1 left
  open.

## 3. Plan

- A. Clock: MMCM settings of Time Pilot '84: 49.167 MHz, 24.583 MHz (scan doubler).
- B. `DERIVED` copies for all changes of section 2. Upstream core files unchanged.
  - VLM5030 clock (2026-12-29): the first build on 49 MHz had WNS -9.4 ns, all 418 failing
    paths from the VLM5030, and Vivado stopped in `phys_opt_design`. The model needs a
    free-running clock of at least 2 x OSC (file header). It runs on the 24.583 MHz clock,
    enable divider 120/824 in place of 60/824 (3.58 MHz in both cases).
  - Rejected: multicycle constraint. The register file and the adder latches use level
    enables on every clock, a late enable edge could write the wrong register.
- C. High scores, pause and the 60 Hz option not used.
- D. Two buttons: CX78+ option on sw12 (TP84 template).
- E. Checks: `roms`, `elab`, `audit`, `diffs`, `check`. Build by the agent, hardware test
  by the user.

## 3a. Roadblock: VLM5030 timing (2026-12-29)

`vlm5030_gl.vhd` is a gate-level model with level enables. Vivado infers transparent
latches in series: paths continue through several latches in one clock period.

| VLM5030 clock | Worst slack | Failing paths  | Source                              |
|---------------|-------------|----------------|-------------------------------------|
| 49.17 MHz     | -9.4 ns     | 418            | build 1, `phys_opt_design` crash    |
| 24.58 MHz     | -13.9 ns    | 400 or more    | build 2 placed, build stopped       |
| 12.29 MHz     | -32.5 ns    | 476            | estimate on the placed checkpoint   |

285 of the 400 paths read at 24.58 MHz end in the 49 MHz domain. A lower clock does not
close the timing. Options (user to decide):

- A. Rework of the latches to clocked registers in a `DERIVED` copy of the model, with an
  equivalence simulation.
- B. Build without speech.
- C. Port stays deferred.

User decision (2026-12-30): option A.

## 3b. VLM5030 on clock enables (2026-12-30)

- Correction of section 3a: the source has no latches. Every register is an enabled
  flip-flop, but the edge is inside the functions `rising_edge` and `falling_edge` for the
  record type `t_clk` (`vlm5030_pack.vhd`). The netlist of build 2 had 175 latches
  (LD, LDC, LDP) with gates from these functions, the netlist of build 3 has none.
- `DERIVED` copies `vlm5030_gl_vivado.vhd` (entity `vlm5030_gl_ce`) and
  `vlm5030_subcircuits_vivado.vhd` (`vlm5030_*_ce`). `vlm5030_pack.vhd` unchanged:
  - 28 processes on `t_clk`: `rising_edge(i_clk)` with the `rise` or `fall` enable.
  - 12 of them have an asynchronous set or reset from logic: now synchronous, up to one
    clock later. The model has 6 or 7 clocks per oscillator period.
  - One clock everywhere, no clock through a record.
- Refactoring over a constraint (multicycle, latch analysis off): the copies meet the
  one-domain rule, and the timing is analysed in full.
- Bench `sim/run.sh`: upstream model against the copies with the speech ROM, outputs
  compared at each oscillator enable (`o_a`, `o_me_l`, `o_mte`, `o_bsy`, `o_tst4`,
  `o_dao`, `o_audio`), undefined values included.

| Run (default ratio 824/120)   | Oscillator clocks | Audio changes | Differences |
|-------------------------------|-------------------|---------------|-------------|
| phrase 1, 5 ms, then reset    | 21850             | 5             | 0           |
| phrase 2, 50 ms, then reset   | 182950            | 352           | 0           |
| phrases 1 to 3, 150 ms each,  | 1616650           | 3545          | 0           |
| start during speech, ratio 3  |                   |               |             |

- Timing after the rework: VLM5030 domain 27.9 ns slack before placement (build 2:
  -13.9 ns placed). The worst path of build 3 is in the KONAMI-1 (49 MHz).

## 4. Status

| Date       | Step                 | Result                                    |
|------------|----------------------|-------------------------------------------|
| 2026-12-29 | `elab`, `audit`      | passed, no finding                        |
| 2026-12-29 | `diffs`, `check`     | passed                                    |
| 2026-12-29 | build                | no bitstream, section 3a                  |
| 2026-12-30 | `elab`, `diffs`      | passed, VLM5030 copies                    |
| 2026-12-30 | `audit`              | 4 CHECK lines: `byteena` of `dpram_dc`,   |
|            |                      | not used in the copy                      |
| 2026-12-30 | `check`              | passed                                    |
| 2026-12-30 | equivalence          | 0 differences, section 3b                 |
| 2026-12-30 | build 3 `jailbrek`   | WNS 0.853, WHS 0.092, 39 BRAM, 4063 LUT   |
| 2026-12-30 | hardware test (user) | speech, picture, controls and sound       |
|            |                      | effects work                              |
