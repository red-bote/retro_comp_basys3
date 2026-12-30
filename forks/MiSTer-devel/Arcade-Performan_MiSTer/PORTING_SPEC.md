# Performan Basys 3 port: porting specification

Status: complete. Hardware pass (user, 2026-12-25: "works as advertised"). DIP switches,
sw11, CX78+ pad and 2 players on hardware not reported separately.
Selected as rank 5 of the agent's effort ranking after Arabian (user, 2026-12-24: "yes,
start the Performan port").

## 1. Upstream

- `MiSTer-devel/Arcade-Performan_MiSTer`, HEAD `74652aee6517840c4776ea04fb91cd8f33ec9b88`
  (2026-07-15). Fork tree `MiSTer-devel/Arcade-Performan_MiSTer`, branch
  `Port-to-Basys-3`, no changes.
- Core: Anton Gale, from the Slap Fight core, Verilog, gate-level model of the board (TTL
  modules), same author and form as Exerion. `rtl/perf_core.v` (module `performan_fpga`),
  `perf_sprites.v`, `perf_background.v`, `perf_ram.v`, `ttl_chips.v`, `rom_loader.sv`,
  `dpram_dc.vhd` (`altsyncram`), `T80/` (`T80pa`), `jt49/`.
- Archive SHA-256 `b48335cfbcb6053c5ceb90409ea1b2b44a2fdba97bd27cc2bd2a0e8e598ad904`. Line
  endings LF.
- License: root `LICENSE` GPL-3.0; jt49 GPL-3.0; T80 BSD-style; `rom_loader.sv` MIT.

| Set         | Game                     | Romset                                         |
|-------------|--------------------------|------------------------------------------------|
| `perfrman`  | Performan (Japan)        | `perfrman.zip`: good (MAME 0.285)              |
| `perfrmanu` | Performan (US)           | `ci108r5.1`, `ci09r1.13` in no zip of `ROMDIR` |

## 2. Survey (agent, 2026-12-24)

- Two Z80 (main 4 MHz, sound 2.67 MHz in the core, 2 MHz in MAME), two AY (2 MHz), no
  MCU. ROMs 89 KB: program 32 KB, sound 8 KB, background 24 KB, sprites 24 KB, six small
  PROMs. RGB 4 bits.
- MiSTer clocks: 32 MHz (core), 8 MHz (main Z80), 4 MHz (AY), 34.3 MHz (not used).
- Derived clocks: about 30 processes run on divided clocks or decoded signals (pixel
  clock = 32 MHz / 6, sprite latches, CPU address decodes, asynchronous clears), `U9J`
  is a latch. The same structure gave display faults on Exerion build 1, removed by the
  clock-enable rewrite (`../Arcade-Exerion_MiSTer/PORTING_SPEC.md` 3c to 3f).
- Every core clock is a division of 32 MHz: one clock domain is possible.
- Video as upstream: 352 x 271 at 5.333 MHz: 15.15 kHz, 55.9 Hz (measured in xsim). After
  the scan doubler 30.3 kHz, 55.9 Hz: outside the VGA window of the project (31.0 to
  32.0 kHz, 56 to 61 Hz). MAME: 344 x 270, 57.42 Hz.
- The tuning input `DEBUG3` moves the line reload in steps of 4 pixels: 2 gives 344
  pixels, 15.50 kHz, 57.2 Hz, 31.0 kHz after the scan doubler. The other tuning inputs
  come from the MRA (`pcb` 4, `DEBUG2` 3, `DEBUG6` 4, others 0).
- Orientation: the core without `flip` shows the MAME native raster turned by 180 degrees:
  top on the left. `flip` turns it.
- Inputs: 8-way joystick, two buttons. One control set for both players.
- Sync starts about 1.1 s after reset: the program holds the video counters in reset
  during its self test.
- xsim 2020.2 runs the upstream core, 4 to 8 s per frame, with a bench ROM image that
  skips the self test (1.1 s of game time). Text and title background, sampled frames: 0
  pixels different from MAME, with 352 and with 344 pixels per line. Not reached: sprites,
  game, sound.
- Four nets (`PUR`, `wait_n`, `AUDIOM_OK`, `S2_U9B_D`) are used before their declaration
  with a value (`wire x = ...`). xsim leaves them undriven (Z): no RAM select, the program
  loops. Quartus accepts the form. Vivado synthesis: not checked.
- The shared-variable RAM copy of Exerion (`dpram_dc_vivado.vhd`) returned wrong data in
  xsim (1392 of 32766 ROM bytes), a Verilog model did not. Cause not examined, effect on
  hardware not known (Exerion: hardware pass).
- Block RAM estimate: ROMs 22, RAMs about 8, shell 2 to 4 of 50 tiles.

DIP switches (active low, MRA and MAME defaults FF, FF; MAME difficulty and bonus life
defaults differ):

| Bits        | Function                                                     |
|-------------|--------------------------------------------------------------|
| DSW1 0-2    | coinage                                                      |
| DSW1 3      | demo sounds                                                  |
| DSW1 4      | cabinet                                                      |
| DSW1 5      | intermissions (MAME), test screen (MRA)                      |
| DSW1 6      | service mode (MAME), DIP switch test (MRA)                   |
| DSW2 0-1    | lives 3, 5, 1, 2                                             |
| DSW2 2-3    | difficulty                                                   |
| DSW2 4-7    | bonus life                                                   |

## 3. Plan

Decisions (proposed, agent; approved, user, 2026-12-24: "approved, start the Performan
port"):

- A. Set: `perfrman`. `perfrmanu` accepted by `make roms` (`SET=`), not testable without
  its two ROMs.
- B. Clocks: one MMCM, VCO 960 MHz (D 5, M 48): 32 MHz (O0 30) for the core, 21.333 MHz
  (O1 45) for shell and scan doubler (4 x the pixel rate). Both exact.
- C. Clock-enable rewrite from the start (Exerion decision B option 2): `DERIVED` copies
  of `perf_core.v`, `perf_sprites.v`, `perf_background.v`, all registers on the 32 MHz
  clock, nets declared before use. Refactoring over effort. The upstream core files stay
  unchanged.
- D. `DERIVED` copies of `rom_loader.sv` (contents through `rom_mem.v`, as Exerion) and
  `dpram_dc.vhd` (inferred block RAM, in Verilog as Arabian).
- E. Line length 344 pixels (`DEBUG3` = 2) in place of 352: 31.0 kHz, 57.2 Hz. The frame
  runs 2.3 % faster than on MiSTer, as on the board according to MAME.
- F. Orientation: top on the left with sw11 down, as the other vertical ports, sw11 up
  the other way, with the flip of the core. No frame buffer.
- G. Inputs: shell standard. Button 1 Left Ctrl, Space, joystick fire; button 2 X, second
  button of a CX78+ pad (sw12 up). Player 2 on the same controls.
- H. DIP switches: sw3-0 = DSW2 bits 3-0 (lives, difficulty), sw5-4 = DSW2 bits 5-4 (first
  bonus life), sw6 demo sounds, sw9-7 coinage, sw10 service mode. DSW2 bits 7-6 (repeated
  bonus life), intermissions fixed at their defaults, cabinet fixed.
- I. Sound: both AY summed to mono.
- J. Not in the port: high score saving, pause.
- K. Checks: `make roms`, `elab`, `audit`, `diffs`, `check`; xsim equivalence of the
  rewrite against the unmodified core (Exerion bench form); pictures against MAME; sync
  timing at the VGA pins. Build and hardware test by the user.

## 3a. Clock-enable rewrite (2026-12-24)

Refactoring over effort (decision C): the core has about 40 processes on clocks made in
logic. All registers of the copies run on `clkm_master` (32 MHz).

Enables, from a modulo-8 and a modulo-6 counter:

| Enable   | Clock upstream                    | Phase        |
|----------|-----------------------------------|--------------|
| `ce_cpu` | `clkf_cpu` 8 MHz (main `T80pa`)   | `cnt8` 0, 4  |
| `ce_ay`  | `clkaudio` 4 MHz (AY, NMI timer)  | `cnt8` 0     |
| `nce`    | `clk_6M_1` rise (`pixel_clk` fall)| `cnt6` 1     |
| `pce`    | `pixel_clk` rise                  | `cnt6` 3     |
| `lbce`   | `clk_6M_3` rise (line buffer)     | `cnt6` 5     |
| `mce`    | `maincpuclk_6M` rise (sound CPU)  | `cnt6` 5     |

- CPU side (`ce_cpu`, `ce_ay`) and pixel side fall on different 32 MHz clocks. The pixel
  side is the upstream timing plus one 32 MHz clock: each register reads the values that
  upstream reads after the edge of its derived clock.
- Clocks decoded from registers of the pixel side (`LINE_CLK`, `SPR_LAT_*`, `SPR32_CLK`,
  `SPR_INC_CNT`, `BG_COLOUR_COPY`): `pce` and the decoded condition before the edge.
- Asynchronous clears: a gate on the output and a synchronous clear (`ROM18_addr`,
  `SPR_ROM1617_ADDR`, `SPR_CNT`, `U1C`, `S2_U2A`, `S2_U4A`).
- Port latch `U9J`, scroll register: register with bypass, a write is visible in its own
  clock. Reset of the sound CPU and the AY from the register (no gate in a reset path).
- `S2_U7B` load of the sprite row and line counters: upstream removes the load signal at
  the clock edge that uses it (a hold race, resolved by routing). In the copy the counters
  load.
- jt49: the bus registers run on `clk` without `clk_en`. The bus select is sampled at
  `ce_ay`, the data is not: the Z80 select comes before the data, a sample of old data
  could restart the envelope with a wrong shape. A second register stage or a gate with
  the write strobe moves a write behind a divider tick (tone and noise phase differ from
  upstream).
- `T80`: the NMI edge detector has no `CEN`; the NMI is sampled at `mce`.
- Not in the copies (no load upstream): 68705 flags `U7A`, `pixel_blank`, wait counter of
  the background.

Bench (`sim/run.sh`, `sim/performan_equiv_tb.v`): upstream core and copies, same inputs;
each 32 MHz clock RGB, syncs, blanks and both CPU buses are compared, the sound outputs
when stable for 3 us (jt49 with a clock enable adds the channels in another order during a
transition). `STRESS=1`: programs of `sim/stress.py` with new sprites, text, scroll and
all AY registers in each frame. Edits of the upstream code for the bench are listed in
`sim/prepare.py`: declaration order, nonblocking assignments, delays of the derived
clocks, the load hold, memories and registers zero at the start.

Findings on the bench: without start values the sprite count memory `S2_U2F` stays
undefined and no sprite is drawn, in both models; equal results then have no meaning. The
bench prints the number of lit and sprite pixels.

Results (2026-12-24):

- Stress programs, 16 frames `FLIP` 0 and 3 frames `FLIP` 1, up to 10436 sprite pixels
  per frame: video, main CPU and sound CPU without a difference (one sound CPU sample at
  the start, before the first clock).
- Sound: all registers of both AY equal (8 frames). 850 of 6113 stable output samples
  differ, from 56 ms on: phase of the tone or noise generators. Cause (agent, not proven
  for each sample): upstream can use old bus data for one 4 MHz period.
- MAME states (`STATE=`, RAM dump of the title at frame 300 and of the game at frame
  1000): text and background equal to MAME, colours one to one (MAME models the
  resistor levels, the core has linear 4-bit levels). Sprites are one line off in the
  picture against MAME; the upstream core gives the same picture (0 pixels different),
  also with 352 pixels per line. Kept.
- `forks/tools/dev/audit_defaults.py` did not list the T80 instances of this core: `//***`
  comments opened a block comment. Fixed (one pass over both comment forms); output for
  Exerion, Arabian, Time Pilot '84 and Gyruss unchanged.

## 4. Status

| Date       | Step                       | Result                   |
|------------|----------------------------|--------------------------|
| 2026-12-24 | clone, survey              | `74652ae`                |
| 2026-12-24 | upstream core in xsim      | title equal to MAME      |
| 2026-12-24 | plan                       | approved (user)          |
| 2026-12-24 | port files, patches        | written                  |
| 2026-12-24 | `make roms`                | `perfrman` written       |
| 2026-12-24 | equivalence, MAME pictures | section 3a               |
| 2026-12-24 | `make elab`, `diffs`       | passed                   |
| 2026-12-24 | `make check`               | passed                   |
| 2026-12-24 | `make audit`               | 8 lines, no CHECK        |
| 2026-12-24 | sync timing, simulated     | 31.0 kHz, 57.2 Hz        |
| 2026-12-25 | build (user)               | WNS 9.841, WHS 0.064     |
| 2026-12-25 | hardware test (user)       | pass                     |
