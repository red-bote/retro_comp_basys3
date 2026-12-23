# Poly Play Basys 3 port: porting specification

Status: base port (section 3a) hardware pass (user, 2026-12-23): Sylvania monitor with
the 60 Hz option on sw12, no picture at 50 Hz (section 3b).
Selected outside the shortlist of `../SURVEY.md` 7.3 (user, 2026-12-23: "start the next
port", rank 2 of the agent's effort ranking after Freeze).

## 1. Upstream

- `MiSTer-devel/Arcade-PolyPlay_MiSTer`, HEAD `f4ba0ca4eb5b18cca0610a491052578cb1b15a81`
  (2025-07-25). Fork tree `MiSTer-devel/Arcade-PolyPlay_MiSTer`, branch
  `Port-to-Basys-3`.
- Core: Niels Lueddecke, VHDL, from the KC87 and KC85/4 cores of beokim: `PolyPlay.vhd`,
  `memcontrol.vhd`, `sysclock.vhd`, `vga/video.vhd`, `periph/` (CTC, PIO, interrupt
  controller, audio, lights), `t80/` (T80se). `periph/sio*.vhd` are not instantiated.
- Line endings LF in `rtl/`, `README.md`, `.gitignore`.
- License: no `LICENSE` file. The core headers permit redistribution with the notice,
  also for the synthesized form (documentation). T80: BSD-style.

| Set         | Machine          | Index 1 | Romset in `ROMDIR`                       |
|-------------|------------------|---------|------------------------------------------|
| `polyplay`  | Poly Play (1985) | 0       | complete, 36 parts, image MD5 as the MRA |
| `polyplay2` | Poly Play 2      | 1       | missing                                  |

## 2. Survey (agent reading, 2026-12-23)

### Clocks

Three clock domains, all processes on the rising edge, no logic-made clock:

| Clock     | MiSTer     | Used by                                              |
|-----------|------------|------------------------------------------------------|
| `cpuclk`  | 50 MHz     | CPU, memory controller, CTC, PIO, interrupts         |
| `vgaclk`  | 10.5 MHz   | `video.vhd`, one pixel per clock                     |
| clk_audio | 24.576 MHz | `audio.vhd` (edge detector), `lights.vhd` (register) |

| Rate            | Upstream (`sysclock.vhd`)         | MAME 0.285                    |
|-----------------|-----------------------------------|-------------------------------|
| CPU, CTC enable | 50 / 20.333 = 2.4590 MHz          | 2.4576 MHz                    |
| NMI             | 100 Hz (constant for 50 MHz)      | 100 Hz (999 in 10 s, traced)  |

- The crossings between `cpuclk` and `vgaclk` go through dual-port RAMs only.
- The dividers are constants for 50 MHz. The memory controller takes 5 clocks after each
  CPU enable: enough at 42 MHz (17 clocks per enable).

### Memory

Image (index 0, 0x9000 bytes):

| Range         | Destination                                       | Size  |
|---------------|---------------------------------------------------|-------|
| 0x0000-0x03FF | `video.vhd` `rom_char` (characters 0-127, mono)   | 1 KB  |
| 0x0400-0x0FFF | `ram_main` 0x0000-0x0BFF (program)                | 3 KB  |
| 0x1000-0x8FFF | `ram_main` 0x1000-0x8FFF (program, game data)     | 32 KB |

- `ram_main`: one 64 KB `sram`, ROM and work RAM (0x0C00-0x0FFF). 16 tiles.
- `rom_char`, three character RAMs (1 KB each), video RAM (2 KB): `dualsram`, 2.5 tiles.
- Estimate: 18.5 tiles plus 2-4 for the shell, of 50.

### Video

- 673 x 313 at 10.5 MHz: 15.60 kHz, 49.85 Hz, visible 512 x 256, horizontal. Syncs and
  blanking active high. Character ROM in white, character RAM one bit per colour.
- 50 Hz frame: outside the platform range (README 6.3, 56 to 61 Hz). Traverse USA
  (50.1 Hz, kept, user 2026-12-16): RCA LED24G45RQ and LG L2000CP synchronize, Dell
  1704FPV does not.
- The CPU has no input from the video counters. Game speed comes from the CTC and the
  NMI, so a different frame rate does not change it.
- Scan doubler: 673 samples per line, line counter 10 bits: fits.

### Inputs and outputs

- PIO port A, MiSTer top and MAME field dump agree: 7 coin (active high), 6 bookkeeping
  (service), 4 down, 3 up, 2 left, 1 right, 0 button (active low). Bit 6 is tied to 1
  in `PolyPlay.vhd`. One joystick, one button, no start button, no DIP switches.
- Light organ: PIO port B bits 2-0, lamp select. On MiSTer three LEDs or the user port.
- Sound: two square waves (CTC channels 0 and 1), left and right, two levels each.

## 3. Plan

Decisions (proposed, agent; approved, user, 2026-12-23, with the 50 Hz frame):

- A. Set: `polyplay`. `polyplay2` is refused by the script until a romset is available;
  the core input `tno` stays connected for it.
- B. Clocks: one MMCM, VCO 1050 MHz (D 1, M 10.5): 42 MHz (O0 25) for `cpuclk`, audio,
  lights, shell and scan doubler (4 x 10.5 MHz), 10.5 MHz (O1 100) for `vgaclk`. Related
  clocks, timed by Vivado. `video.vhd` stays unchanged.
  Alternatives: 50 MHz `cpuclk` as MiSTer puts tight 50/42 MHz crossings into the
  shell; a pixel enable on 42 MHz needs an enable in `video.vhd` and all `dualsram`
  instances.
- C. Core patch `polyplay_clk_rate`: generics on `sysclock.vhd`, set through
  `PolyPlay.vhd`, defaults for 50 MHz. Basys 3: 42 / 17.0909 = 2.45745 MHz (MAME
  -0.01 %), NMI 100 Hz.
- D. ROM contents: core patch `polyplay_rom_init`: generic `init_file` (default empty) on
  `sram.vhd` and `dualsram.vhd`, names on `ram_main` and `rom_char`. The ROM script
  writes `ram_main` in CPU address order.
- E. Frame rate: 50 Hz as upstream, `basys3/README.md` lists the monitors (as Traverse
  USA). Alternative: generics on `video.vhd` for 262 lines, 59.5 Hz, six blank lines;
  game speed unchanged, for monitors without 50 Hz.
- F. Inputs: shell standard for directions, button 1 and coin. Start 1 also works
  button 1. No CX78+ option (one button). sw11 = bookkeeping: core patch
  `polyplay_service`, a port with default '1' in place of the constant bit 6.
- G. Sound: left + right to the mono PmodAMP2, `AUDIO_SIGNED => false`.
- H. Light organ on the board LEDs (`LED_EXT`), lamp select decoded in the wrapper from
  the raw bits (`organ` "01"). Shell: `SYNC_HIGH => true`, `SYS_MHZ => 42`.
- I. Checks: `make roms`, `make elab`, `make audit`, `make diffs`, `make check`, and an
  xsim run of the core against the MAME screen. `make quartus` not run (user rule,
  2026-12-14). Build and hardware test by the user.

## 3a. Base port

- Core patches: `polyplay_clk_rate` (C), `polyplay_rom_init` (D), `polyplay_service` (F),
  and `t80_vector_widths`, not in the plan: the T80 `ioq` mask at 9 bits (Synth 8-509),
  as in 12 other ports.
- `init_file` is declared in the core files and read only by the copies (`DERIVED`):
  `sram_vivado.vhd` with `ram_mem.v` (Crazy Kong copy, XPM RAM with initial contents,
  64 KB, 16 tiles), `dualsram_vivado.vhd` with the shared `rom_mem.v` for `rom_char`.
- Tool change: `machine.conf` `ELAB_VHDL93` (`forks/SPEC.md` section 5). `ctc_channel.vhd`
  and `pio_port.vhd` use `default` as a name, a VHDL-2008 keyword. `make elab` compiled
  all files as VHDL-2008, the Vivado project reads them as VHDL-93. Alternative, not
  done: renaming in the core.
- Audio and lights run on 42 MHz in place of 24.576 MHz: an edge detector and a
  register, no rate depends on it.
- Checks (2026-12-23): `make roms` (`polyplay2` refused), `make elab`, `make audit` (no
  finding), `make diffs`, `make check` passed.
- xsim, `sim/run.sh` (`polyplay_tb.vhd`: whole core, ROM files, Basys 3 clocks and
  dividers), compared with MAME 0.285:

| Run                                | CPU writes to EC00-FFFF    | Last frame, 512 x 256 |
|------------------------------------|----------------------------|-----------------------|
| menu, 8 frames                     | 5804 of 5804 equal         | 0 pixels differ       |
| coin and button, game 1, 28 frames | 16275 of 16275 equal       | 0 pixels differ       |

  - Same order of values on the CTC ports. Work RAM writes not compared: they depend on
    the NMI phase.
  - Rates: CPU enable 2.4574 MHz, NMI 100 Hz, frame 49.84 Hz. Sound channel 0: 64
    level changes per frame for time constant 0x30, 3.2 kHz as calculated.
  - Not covered: sound channel 1, joystick directions, bookkeeping input.
- Build 1 (user, 2026-12-23): WNS 8.605 ns, WHS 0.093 ns, 2460 LUT, 19.5 block RAM
  tiles, no critical warnings.

## 3b. Sylvania monitor: no picture (user, 2026-12-23)

- Hardware (user): no picture on the Sylvania. Other monitors not reported.
- xsim of the complete top level (scratch bench, 31 kHz output): 31.20 kHz lines, 626
  lines, 49.84 Hz, `hsync` low 1.905 us, `vsync` low 192 us, both regular. Lit samples
  of one menu frame at the VGA pins: 186604, 186625 expected from the MAME screen.
  Scan doubler registers `line_toggle`, `scanline` set to 0 in a scratch copy: without
  an initial value they stay unknown in xsim, on the FPGA they power up at 0.
- Reading: the design gives a picture. The frame rate is outside the platform range (56
  to 61 Hz, README 6.3), the probable cause (confirmed by the result below).
- Decision (user, 2026-12-23): 60 Hz option on sw12, down = 50 Hz (upstream timing).
  Changes decision E.
- Core patch `polyplay_video_frame60` (applies after `polyplay_service`): input
  `frame60` (default 0) on `PolyPlay.vhd` and `video.vhd`: 262 lines,
  59.55 Hz, 524 lines after the scan doubler. The upstream sync lines 281-283 do not
  exist in this frame: sync in lines 1-2, picture in 6-261.
- Limit: 512 displayed lines against 480 of the 640 x 480 mode with 525 lines: a monitor
  can cut lines off at the top or bottom.
- Checks (2026-12-23): `make elab`, `audit`, `diffs`, `check` passed. `sim/run.sh`, menu:
  5804 of 5804 screen writes and all pixels equal to MAME at both frame rates. Top level
  with sw12 up: see the table.

| VGA pins, 31 kHz output | sw12 down | sw12 up  |
|-------------------------|-----------|----------|
| line rate               | 31.20 kHz | 31.2 kHz |
| lines per frame         | 626       | 524      |
| frame rate              | 49.84 Hz  | 59.55 Hz |
| `vsync` low             | 192 us    | 128 us   |

- Result (user, 2026-12-23): 60 Hz works on the Sylvania. Cut-off lines at the top or
  bottom, light organ, sound and sw11 not reported.

## 4. Status

| Date       | Step                       | Result                   |
|------------|----------------------------|--------------------------|
| 2026-12-23 | clone, branch, archive pin | `f4ba0ca`                |
| 2026-12-23 | survey, plan               | approved (user), 50 Hz   |
| 2026-12-23 | base port                  | elab, check, xsim: 3a    |
| 2026-12-23 | build 1, hardware (user)   | Sylvania no picture: 3b  |
| 2026-12-23 | 60 Hz option on sw12       | elab, check, xsim: 3b    |
| 2026-12-23 | build 2, hardware (user)   | 60 Hz pass, Sylvania     |
