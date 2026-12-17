# Basys 3 shell: specification

Status: agreed (2026-11-19, section 9). Steps 1-3 done (section 6), all nine ports on
the shell passed the hardware test. Step 4 done (2026-11-19), the five ports with the
new scan doubler fix passed the hardware test. Migration complete.

A shared HDL shell for the Basys 3 ports: the board-side logic every wrapper repeats
(input synchronizers, keyboard, joystick, scan doubler, VGA, audio DAC, LEDs) in one
entity, maintained once, copied byte-identical into each fork. Each port keeps a thin
top: clock, core instance, input and DIP mapping, core-specific extras.

This is a refactor for maintainability (organization rule: favour refactoring over
effort and risk, document it). It changes no core and no MiSTer build.

## 1. Survey (2026-11-19, MiSTer-devel forks)

Ten wrappers (`basys3/<prj>.srcs/sources_1/new/<prj>.vhd`), 333 to 432 lines each.
Against the Pac-Man wrapper, 235 to 256 lines of each are identical.

| Port            | Clock (MHz) | DAC bits | LEDs used     | Extra blocks           |
|-----------------|-------------|----------|---------------|------------------------|
| Congo Bongo     | 24          | 16       | none          |                        |
| DK Jr           | 24.576      | 16       | none          |                        |
| Druaga          | 49.125      | 8        | none          | `HVGEN`                |
| Kangaroo        | 10          | 16       | none          | `kangaroo_dispatcher`  |
| Pac-Man         | 24.324      | 10       | none          |                        |
| Zaxxon          | 24          | 16       | led15 samples | wave ROM, flash reader |
| Scramble (1)    | 24.576      | 10       | led0-1 pads   |                        |
| Defender (1)    | 24          | 8        | led0-1 pads   |                        |
| Naughty Boy     | 12          | 12       | none          |                        |
| Missile Cmd (1) | 20          | 6        | led15, led0-2 | `ps2_mouse`, trackball |

(1) Started in another session. Scramble and Defender picked up for the shell
(section 9).

Common to all: board port list, `clk_wiz_0`, 2-FF synchronizers (`ASYNC_REG`),
`io_ps2_keyboard`, `kbd_joystick` (not Missile Command), `scandoubler`, 15 kHz option,
`dac` to the PmodAMP2 on JA, switch convention sw15 audio off, sw14 scanlines, sw13
15 kHz, sw0-sw7 DIP switches (most ports).

Drift found:

- `scandoubler_new.v` exists in two versions. Congo Bongo, DK Jr, Druaga and Pac-Man
  have the scanline colour fix (bit selects one bit too low). Zaxxon, Kangaroo, Naughty
  Boy, Scramble, Defender and Missile Command do not.
- The third-party imports (`dac.vhd`, `io_ps2_keyboard.vhd`, `kbd_joystick.vhd`,
  `scandoubler_new.v`) are copied into each fork's metadata
  (`<user>/<repo>/third_party/`), ten copies each.
- Board changes (Pmod swap 2026-11-15, scan doubler fix, comment style) were made per
  wrapper, ten times.

## 2. Scope

- The MiSTer-devel forks of section 1, Scramble and Defender included (user,
  2026-11-19: picked up from the other session).
- Not in scope: Missile Command (work in progress in the other session), the
  pinballwizz forks, the contrib machine repos, the cores, the MiSTer builds, clock
  generation.

## 3. Split

| Part                  | Contents                                                  |
|-----------------------|-----------------------------------------------------------|
| Shell `basys3_shell`  | reset, synchronizers, keyboard, joystick merge, scan      |
|                       | doubler, 15 kHz path, VGA registers, audio DAC, JA        |
|                       | PmodAMP2 pins, LEDs                                       |
| Port top `<prj>`      | board entity (unchanged port list), `clk_wiz_0`, clock    |
|                       | enables, core instance, input polarity and mapping, DIP   |
|                       | switches, flip, colour expansion, core extras             |

The MMCM stays in the port top: the frequency differs per core (`CLK_MHZ`), and
`clk_wiz_0` is generated per fork by the dev tools.

## 4. Shell interface (draft)

Generics:

| Generic         | Type     | Meaning                                              |
|-----------------|----------|------------------------------------------------------|
| `AUDIO_BITS`    | natural  | width of `audio`                                     |
| `AUDIO_SIGNED`  | boolean  | `audio` two's complement (shell converts to offset)  |
| `SYNC_HIGH`     | boolean  | core syncs active high                               |
| `LED_EXT`       | boolean  | `led_in` drives the LEDs, else LEDs off              |

The joystick is on JXADC and the PmodAMP2 on JA (all MiSTer-devel ports), not a
generic.

Ports (besides the board pins the shell drives or reads, passed through from the port
top: buttons, sw15-sw13, VGA, PS/2, JA, JXADC, LEDs). The port top reads sw0-sw12
itself (static, no synchronizer).

| Port                    | Dir | Meaning                                         |
|-------------------------|-----|-------------------------------------------------|
| `clk_sys`               | in  | core clock: input registers, keyboard, DAC      |
| `clk_vid`               | in  | scan doubler, VGA output, 4 x pixel rate        |
| `locked`                | in  | MMCM lock                                       |
| `reset`                 | out | btnC or not locked                              |
| `r`, `g`, `b`           | in  | 6 bits each, expanded by the port top           |
| `hs`, `vs`              | in  | core syncs (`SYNC_HIGH`)                        |
| `hblank`, `vblank`      | in  | blanking, black in the shell                    |
| `audio`                 | in  | `AUDIO_BITS`, `AUDIO_SIGNED`                    |
| `joy`                   | out | `BBBBFRLDU`, keyboard or Pmod or buttons        |
| `fn_pulse`, `fn_toggle` | out | keyboard function keys                          |
| `led_in`                | in  | LEDs when `LED_EXT`                             |

Package `basys3_shell_pkg`: `to_sl`, colour expansion `expand6(v)` (bit
replication as the wrappers do now: `abc` to `abcabc`, `ab` to `ababab`). The shell is
instantiated as an entity (no component).

Fixed in the shell (from the current wrappers): button mapping (btnU/btnD coin,
btnL/btnR start 1/2, btnC reset), sw15 audio off, sw14 scanlines (31 kHz only), sw13
15 kHz with composite sync on HS, PmodAMP2 gain low.

Ports that do not fit stay on their own code for that part: Druaga (`HVGEN` before
the scan doubler, to check).

Scramble, Defender, Time Pilot '84, Lady Bug and NinjaKun: sw12 up selects a two-button CX78+
(Atari 7800) pad. The port top drives JXADC pin 7 (JXADC 4) high as the button supply
and reads pins 7-9 (JXADC 4-6) itself, so JXADC 4 is an inout. Vivado then leaves the shell's
`stick_meta_reg[4]` without a D driver (DRC REQP-1571 warning). The top handles the
fire button in both modes, hardware test passed (2026-11-19).

## 5. Files and distribution

- Master: `retro_comp_basys3/forks/shell/` (`basys3_shell.vhd`,
  `basys3_shell_pkg.vhd`, this spec). Shared third-party sources once in
  `retro_comp_basys3/forks/third_party/<party>/` (mist, arnim, syntiac, pinballwizz),
  pristine, replacing the per-fork copies. The scan doubler fix is the patch
  `third_party/mist/scandoubler_new.patch` beside the original.
- Done in step 4: `tools/dev/paths.sh` `shared_imports` (with `B3_SHELL=1`), the
  import is the master plus its patch. `make diffs` stops when an import differs
  (`diffs.sh`), `make check` regenerates and compares. A per-fork file of the same
  party and name takes precedence (none in the shell ports).
- Fork copy: `basys3/<prj>.srcs/sources_1/imports/basys3_shell/` and the third-party
  files in `.../imports/<party>/` as now. Byte-identical to the master.
- Done in step 2: `machine.conf` key `B3_SHELL=1`, `tools/dev/paths.sh`
  `shell_imports` (listed with the third-party imports, patch `/dev/null`).
  `make project` copies the master, `make check` regenerates and compares (a changed
  copy fails: "content differs"), `make diffs` stops with an error on a changed copy.
  Both checked with a deliberate change (2026-11-19). `forks/SPEC.md` section 5.1.
- `.agent/templates/basys3_wrapper_header.vhd`: shell line in the header.

## 6. Migration

One port per step, in this order:

1. Shell from the Pac-Man wrapper (newest, scan doubler fix, Pmod swap), `make elab`.
2. Pac-Man on the shell: `make check`, `make elab`, build, hardware test. Reference.
3. DK Jr, Congo Bongo, Zaxxon, Kangaroo, Naughty Boy, Druaga, Scramble, Defender.
4. Per-fork `third_party/` copies removed from the metadata (Missile Command keeps
   its copies).

Scan doubler: no separate scanline fix (user, 2026-11-19). The scan doubler stays a
per-fork third-party import (with or without the fix) until step 4. With the shared
third-party sources of step 4 there is one version, the one with the fix, so Zaxxon,
Kangaroo, Naughty Boy, Scramble and Defender get it then: scanline colours (sw14) to
check there.
LED use moves to `led_in`.

Per port: spec section in its `PORTING_SPEC.md`, patches regenerated, `make check`.

## 7. Tests per port

| Test                        | Pass                                              |
|-----------------------------|---------------------------------------------------|
| `make check`, `make elab`   | passed                                            |
| Build                       | setup and hold met, `no_clock` not higher         |
| 31 kHz VGA, sw14 scanlines  | picture, colours, scanlines                       |
| sw13 15 kHz                 | composite sync on HS (monitor at hand)            |
| Keyboard, JXADC stick       | moves, fire, coin, start                          |
| Buttons                     | btnU/btnD coin, btnL/btnR start, btnC reset       |
| Audio, sw15                 | sound, off with sw15 up                           |
| DIP switches, flip          | as before                                         |

## 8. Risks

- A shell change touches every port: rebuild and retest each (about 5 to 30 min per
  build).
- Generics may grow with port quirks: a port that needs more than a generic keeps that
  part in its top.
- Scan doubler pixel rate: `clk_vid` = 4 x pixel rate. Most ports give `clk_sys` to
  both clock inputs. Naughty Boy (12, 24 MHz) and Kangaroo (10, 40 MHz) run the scan
  doubler and the VGA output on a faster clock of the same MMCM, as their wrappers did.

## 9. Decisions (user, 2026-11-19)

1. MiSTer-devel forks only, no pinballwizz phase.
2. No separate scanline fix (section 6).
3. Scramble and Defender in scope, Missile Command not (work in progress).
4. Name `basys3_shell`, location `forks/shell/`.
5. Second clock input `clk_vid` (option A, after Naughty Boy and Kangaroo stopped on
   their two board clocks). The other ports map `clk_vid` to the `clk_sys` clock (same
   logic). All migrated ports rebuilt after this change.

## 10. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-19 | survey, draft spec           | open questions to the user   |
| 2026-11-19 | decisions (section 9)        | scope set, step 1 next       |
| 2026-11-19 | step 1: shell, package       | xelab passed (both generic   |
|            |                              | sets), step 2 next           |
| 2026-11-19 | step 2: tools, Pac-Man top   | elab, check passed, build by |
|            | (421 to 299 lines)           | user                         |
| 2026-11-19 | step 2: Pac-Man hardware     | pass (user), step 3 next     |
| 2026-11-19 | step 3: DK Jr, Congo Bongo,  | elab, check passed, build by |
|            | Zaxxon, Druaga, Scramble,    | user                         |
|            | Defender                     |                              |
| 2026-11-19 | step 3: Naughty Boy,         | stopped: two board clocks,   |
|            | Kangaroo                     | decision by the user         |
| 2026-11-19 | clk_vid port (section 9.5),  | xelab passed, tops updated   |
|            | 7 migrated tops              |                              |
| 2026-11-19 | step 3: 9 ports, diffs,      | passed                       |
|            | elab, check                  |                              |
| 2026-11-19 | step 3: 9 ports built        | setup and hold met, WHS min  |
|            |                              | 0.012 ns (Congo Bongo)       |
| 2026-11-19 | step 3: 9 ports hardware     | pass (user), step 4 next     |
| 2026-11-19 | step 4: shared third-party,  | diffs, elab, check passed (9 |
|            | per-fork copies removed      | ports), drift stop checked,  |
|            |                              | build by user                |
| 2026-11-19 | step 4: Zaxxon, Scramble,    | setup and hold met, pass     |
|            | Defender, Naughty Boy,       | (user), scanlines sw14,      |
|            | Kangaroo rebuilt, hardware   | migration complete           |

## 11. PS/2 mouse option (proposal, 2026-11-20)

Status: approved (user, 2026-11-20), implemented. First user: Centipede
(`MiSTer-devel/Arcade-Centipede_MiSTer/PORTING_SPEC.md` section 3).

- Need: a USB mouse on the USB-HID host connector, in place of the keyboard. The
  PIC24 presents it as a PS/2 mouse, which streams packets only after the host sends
  the enable command `F4`. The shell PS/2 path is receive only (`ps2_clk`, `ps2_dat`
  inputs, `io_ps2_keyboard`).
- Generics `PS2_MOUSE : boolean := false` and `SYS_MHZ : natural := 24` (the
  `clk_sys` rate, for the mouse host timing). False: shell unchanged (keyboard).
  True: both the keyboard decoder and a PS/2 mouse host are built; input `mouse_sw`
  selects between them at run time (section 19.6). Keyboard mode: mouse host in reset,
  mouse packets `0`. Mouse mode: keyboard decoder sees idle lines, `kbd_joy`,
  `fn_pulse`, `fn_toggle` and `kbd_btn` zero, F5 outline unavailable. Buttons and the
  JXADC stick are unchanged.
- Ports:

| Port         | Dir | Meaning                                                    |
|--------------|-----|------------------------------------------------------------|
| `mouse_sw`   | in  | `PS2_MOUSE` only: '1' mouse, '0' keyboard (default '0')    |
| `kbd_btn`    | out | keyboard mouse buttons: (2) Space, (1) X, (0) Left Ctrl;   |
|              |     | '0' outside keyboard mode                                  |
| `ps2_clk_oe` | out | '1': pull PS2Clk low (open drain), '0' when `PS2_MOUSE`    |
|              |     | false or keyboard mode                                     |
| `ps2_dat_oe` | out | '1': pull PS2Data low                                      |
| `mouse`      | out | 25 bits, MiSTer `ps2_mouse` format: bit 24 toggles per     |
|              |     | packet, 23-16 Y delta, 15-8 X delta, 7-0 status byte;      |
|              |     | `0` in keyboard mode                                       |

  Outputs only except `mouse_sw`, so keyboard tops need no port map change (outputs
  left unassociated, input defaulted).
- Port top with a mouse: board ports `PS2Clk`, `PS2Data` as `inout`,
  `PS2Clk <= '0' when ps2_clk_oe = '1' else 'Z'` (same for data); the shell keeps
  reading the pins through its synchronizers. XDC: pull-ups as now.
- Mouse host (new shell-owned VHDL, MIT): after reset and a power-up delay, send `FF`
  (reset), wait for `FA`, `AA`, `00`; send `F4`, wait for `FA`; then receive 3-byte
  packets (11-bit frames, parity checked), packet alignment from bit 3 of the first
  byte. Timeout restarts the sequence (mouse plugged in later). Host-to-device frame:
  clock low at least 100 us, data low (start), release clock, shift 8 data bits,
  parity, stop on the device clock, read the acknowledge bit. `mouse_sw = '0'` holds
  the host in reset so the keyboard has the connector.
- Files: entity `basys3_ps2_mouse` in `basys3_shell.vhd`, before `basys3_shell`
  (implementation, 2026-11-20). A separate file was the proposal; VHDL analysis needs
  the entity also in the unelaborated `generate` branch, so a separate file would have
  to be added to the `.xpr` of every shell port. One file: no `.xpr` change, no
  `paths.sh` change. Clock line filtered (8 samples), frames checked (start, odd
  parity, stop), 2 ms gap ends a partial frame. Shell `reset` (btnC, MMCM lock)
  restarts the sequence.
- Checks (2026-11-20): new shell copied into the 14 other shell forks; `make elab`
  passed in all, `make check` passed in 12. DK and Pac-Man fail `check` on their
  wrapper and XDC only: their metadata gained the QSPI high-score changes (commits
  `26e378a`, `f712f07`) after those trees were ported, so the trees predate the
  patches (not the shell). Re-port pending. Centipede (mouse): `make elab`, `make check`
  passed. Rebuild of every shell port pending (section 8).
- Effect on the other ports: shell file changes, generic default false, behaviour
  unchanged; `make check` and a rebuild per port (section 8).
- Tests: Centipede with a USB mouse (movement both axes, button 1, plug in after
  configuration) and with a keyboard (sw10 down, arrows and Left Ctrl); one keyboard
  port unchanged (Pac-Man).

## 12. Backlog: btnC needed after JTAG load (user, 2026-11-23, parked)

- Observation (user): on a second work environment (macOS host, Xubuntu guest in
  VirtualBox) every bitstream needs btnC after `make load` / openFPGALoader. Without
  it the state varies between machines and between loads of the same bitstream: white
  screen, or frozen picture. Not seen in the first environment.
- Not caused by the 2026-11-20 HDL changes: Naughty Boy built on 2026-11-20 11:45
  (shell before section 11) shows it too (A/B load, user). Not caused by
  `usbcore.autosuspend=-1` in the guest (USB power management of the host side only).
  openFPGALoader reports `done 1` on these loads.
- Candidate fix, not applied: reset held for 2^20 `clk_sys` cycles after `locked`
  rises (about 87 ms at 12 MHz), counter restarted when `locked` falls, in the shell
  (all ports). Today `rst <= btnC or not locked` releases a few microseconds after the
  MMCM locks.
- Parked (user) until the difference between the two environments is understood
  (host, VirtualBox USB controller OHCI vs xHCI, cable, board, JP1 position).
- 2026-12-04 (user): Naughty Boy, Centipede and Galaga start without btnC in the
  macOS / VirtualBox environment. The VM now has the USB 3.0 (xHCI) controller, the
  Basys 3 FTDI at 480 Mbit/s; on 2026-11-23 it had only the USB 1.1 (OHCI) controller
  (12 Mbit/s), with repeated disconnects and failed JTAG inits. `usbcore.autosuspend=-1`
  in both. Correlation with the USB controller, cause not established. Candidate fix
  not needed for now; reopen if btnC is needed again.
- 2026-12-04 (user): VirtualBox USB device filter 0403:6010 added, VM rebooted: the
  board attached to the VM at boot, a bitstream loaded and started without btnC.

## 13. Service and test inputs (user, 2026-11-24)

- Momentary inputs (service credit, advance, self test while held): btnD. The port
  top synchronizes btnD (2 FF, `ASYNC_REG`) and passes '0' as `btnD` to the shell,
  so coin stays on btnU and key 5 only.
- Latched inputs (test mode, auto up): sw12, up = on. Exception (user, 2026-11-24):
  ports with the CX78+ pad selector on sw12 (Scramble, Defender, Time Pilot '84,
  Robotron, Lady Bug, NinjaKun, `docs/cx78-two-button.md`) use sw11.
- Keyboard, where a port has it: F2 advance (held, `fn_pulse(1)`), F1 auto up
  (toggle, `fn_toggle(0)`), ORed with btnD and the switch.
- Ports: Time Pilot (service, btnD), Pooyan (service, btnD), Centipede and Missile
  Command (self test, sw12. Missile Command moved from btnD, user, 2026-11-24: the
  cabinet test switch is latched, on while the coin door is open), Defender and
  Robotron (Williams coin door: advance btnD/F2, auto up sw11/F1). Congo Bongo,
  Kangaroo, Zaxxon: service credit on sw12 (before this rule, not changed).
- A shell import older than the PS2_MOUSE option fails `make check` (content
  differs). Updated: Time Pilot, Defender, Pooyan, Robotron (2026-11-24).

## 14. Blank alignment survey (2026-11-24, investigation only)

Trigger: Centipede lost its right pixel column (RGB registered half a pixel after
hblank, fixed in the Centipede top by a 1-clock hblank/vblank delay).

Mechanism:
- The shell registers r/g/b at `clk_sys`, forced black while `hblank` or `vblank`
  is '1'. The scan doubler keeps one of these samples per pixel (`ce_x1`).
- The `ce_x1` phase is reset by the falling edge of `sd_hs_n`, so the kept sample
  within a pixel is fixed per port by the core's hsync timing.
- RGB later than hblank at the kept sample: the last lit column is blanked, one
  blank column is shown at the left edge. RGB earlier: the reverse.
- With the 15 kHz output (sw13 up) every `clk_sys` sample is shown, so a sub-pixel
  lag shows as a half-width edge column.

Method: static review of the RGB and blank paths of the 19 other shell ports
(register stages from the pixel counter, sample phase, upstream `arcade_video`
use). Naughty Boy and Robotron simulated over one line: full top in xsim, the core
graphics forced lit, the samples the scan doubler stores logged (test bench and
scripts in `~/tmp/blank_skew/`, not tracked).

| Port            | Result (VGA)                                | 15 kHz              |
|-----------------|---------------------------------------------|---------------------|
| Naughty Boy     | RGB 1 pixel late: last lit column blanked   | as VGA              |
|                 | (simulated: hcnt 090), black hcnt 0F0 shown |                     |
| Robotron        | 296-pixel window 1 pixel right of upstream  | not reviewed        |
|                 | (simulated), no stale pixel                 |                     |
| Pac-Man, Pengo  | aligned                                     | last column at half |
|                 |                                             | width (2 clk lag)   |
| Missile Command | RGB 1 pixel late, the blanked column is a   | as VGA              |
|                 | copy of column 0, all 256 columns shown     |                     |
| BurgerTime      | aligned at the kept phase (same crop as     | not reviewed        |
|                 | upstream), RGB and blank on opposite edges  |                     |
| DK Jr.          | aligned for both outcomes of a clock race   | not reviewed        |
| Time Pilot      | aligned, 1-clock PROM lag not sampled       | not reviewed        |
| Druaga          | aligned, shell blank tied '0' (blanks to    | aligned             |
|                 | the shell 2026-12-07, Druaga spec 3d)       |                     |
| Bagman, Berzerk, Congo Bongo, Defender, DK, Kangaroo, Moon Patrol, Pooyan,  |
| Scramble, Zaxxon: aligned                                                     |

Notes:
- The static method did not reproduce the Centipede clip (different structure:
  mixed falling-edge stages, hsync with asynchronous reset). Medium-confidence rows
  (BurgerTime, Pac-Man, Pengo, Missile Command) are not simulated.
- Naughty Boy simulation: `ena_pix` (inout port, no initial value) stays U in xsim.
  Forced to 0 for 1 us. The FPGA starts it at 0.
- Robotron: the shell keeps the even `pcnt` sample, upstream the odd one. The core
  blanks 300 pixels internally, so both 296-pixel windows show core pixels.

Decision (user, 2026-11-24): no visible issue on Naughty Boy or Robotron hardware.
No change. Candidate fixes, not applied:
- Naughty Boy: hblank/vblank delayed 3 `clock_12` in the top (Centipede pattern).
- Robotron: video_r/g/b delayed 1 `clock_12` in the top, or the blank compares one
  clock earlier. An hblank delay does not move the window.
- Pac-Man, Pengo (15 kHz only): hblank/vblank delayed 2 `clk_sys`.

Follow-up (user hardware test, 2026-11-24):
- Pop Flamer (Naughty Boy core) missed 1 or 2 right columns. Naughty Boy fix applied
  (user): blanking delayed 3 `clock_12`, xsim pass (Naughty Boy PORTING_SPEC 3g).
- Playball: 2 bottom lines missing compared with MAME (user). xsim of the vertical
  window: lines 7 to 246 of the Williams video counter (vblank changes at column 60,
  in hblank), equal to the MAME default `set_raw(..., 260, 7, 247)`. MAME `playball`
  overrides it with `set_visarea(6, 297, 8, 239)`. Open (Robotron PORTING_SPEC 3b).
- Missile Command: "may be clipping a few columns" (user). Open, check with the self
  test picture (sw12).

## 15. FRAME option: displayed window outline (user, 2026-11-25)

Purpose: show on the monitor whether it displays every line and pixel the shell
outputs. Trigger: Playball bottom lines (section 14 follow-up), compared with MAME,
which is not a reference for the original hardware (Robotron PORTING_SPEC 3b).

Interface:
- Superseded (2026-12-09, section 19.5): no `FRAME` generic, F5 or `frame_sw`.
- Shell generic `FRAME : boolean := false`. Port top generic `FRAME` (default
  false), passed to the shell. Off: no logic, the build is unchanged.
- Build: `make bitstream FRAME=1`. The Makefile passes `FRAME=true` as a top-level
  generic to `build.tcl` (generic list argument, Scramble form, set for this run
  only). Bitstream name gets `_frame`.

Function:
- White (all 6 bits of r/g/b) on the first and last displayed line and on the first
  and last displayed pixel of each line. Displayed: hblank and vblank '0'.
- Pixels: the samples the scan doubler stores. A replica of its `ce_x1` divider
  (`clk_vid`, reset by the falling edge of `sd_hs_n`) counts the displayed samples
  per line. The last pixel is the count of the previous line minus 1.
- Lines: displayed lines per frame, counted in the same way. The last line is the
  count of the previous frame minus 1. The first frame after start has no last line
  mark.
- Test: Robotron xsim, 3 frames (Robotron PORTING_SPEC 3b), pass.
- 15 kHz output (sw13 up): the same marks, about 1 pixel wide (marks change at
  `ce_x1`, the output shows every `clk_vid` sample).

Rollout: shell and Robotron first (user, 2026-11-25), the other forks after the
Playball hardware test. Done: Robotron, Naughty Boy (xsim pass, Makefile aligned to
named bitstreams), Missile Command (no xsim, see its PORTING_SPEC 4). 2026-11-26 (user):
all other forks, one at a time: shell import, top generic `FRAME`, common `build.tcl`
(all 20 byte-identical), Makefile `FRAME=1` (named form: `_<SET>_frame`, plain form:
`_frame`, Scramble after `_a<n>`, Zaxxon `_<SAMPLES>_frame`), README bullet, patches
regenerated. `make check` and `make elab` (with and without FRAME) passed for all 20.
No xsim beyond Robotron and Naughty Boy. Hardware test by the user.
Hardware (user, 2026-11-26, Sylvania): Pop Flamer and Missile Command outlines
complete after manual H position. About half a pixel of the left or right outline
column lost depending on the H position: the LCD sampling of the analog line, not
the port. Right edge items of section 14 closed.

Hardware result (user, 2026-11-25, Playball, Dell 1907FPT): top and bottom outline
visible, 4.5 diamond rows at the bottom (MAME 3 to 3.5). The vertical loss of section
14 was the other monitor. Left edge not visible, horizontal position at its limit.

31 kHz horizontal timing (Robotron xsim, `tb_frame.v`, us from hsync start):

| Item               | Port  | VGA 640x480 |
|--------------------|-------|-------------|
| Sync width         | 2.00  | 3.81        |
| First active pixel | 5.42  | 5.72        |
| End of active      | 30.12 | 31.14       |
| Line period        | 32.00 | 31.78       |

The picture starts 0.30 us (about 4 core pixels) before the standard active window
and ends 1.0 us before its end.

Result (user, 2026-11-25): Sylvania monitor, after auto adjust, whole Playball
outline visible. The left edge loss is specific to the 1907FPT. No timing change.
Candidate, not applied: shell generic `VGA_DELAY` (31 kHz RGB delayed in `clk_vid`
cycles, Robotron 16 at 24 MHz: picture 6.08 to 30.79 us).

## 16. Scanlines on by default (user, 2026-11-26)

- sw14 down (default): scanlines on. sw14 up: off. Was the reverse (sections 4, 7).
  31 kHz output only, as before.
- Kangaroo (user): looks better without scanlines, sw14 up.
- Applied with the FRAME rollout (section 15), all 20 forks (2026-11-26): shell import,
  top header (`sw14 scanlines off`), README row (`sw14 up | scanlines off (down: on,
  31 kHz only)`).
- Ports outside the shell: unchanged for now (user, 2026-11-26). The exception is noted
  in `.agent/rules/30-hdl-conventions.md` (slide switch scheme).

## 17. Vertical game orientation, sw11 flip (user, 2026-11-26, survey)

Problem (user, 2026-11-24): Naughty Boy appeared rotated the other way than "the
others". Goal: the same orientation for all vertical games with sw11 down.

Method (2026-11-26): static. The ports show the native raster (no rotation).
Upstream MiSTer rotation (`screen_rotate`, `rotate_ccw`, framework `flip`) and the
MRA `<rotation>` give the native direction. The survey table predicted the top from
these. Its predictions were withdrawn after the hardware check below. The table is
replaced by the summary in section 17.1.

### 17.1 Summary (2026-12-04)

Top: side of a landscape monitor that shows the top of the game picture, sw11 down
(Xevious: sw10 off). seen: observed on hardware (user). pred.: from the sources
only. cw, ccw: MiSTer native rotation. fw flip: MiSTer framework flip when rotated.

| Port         | Games             | Native      | Basys 3              | Top          |
|--------------|-------------------|-------------|----------------------|--------------|
| Bagman       | all               | cw          | native               | left (seen)  |
| BurgerTime   | all               | cw          | native               | left (seen)  |
| Centipede    | all               | ccw         | core flip (default)  | left (seen)  |
| CongoBongo   | all               | cw          | native               | left (seen)  |
| DonkeyKong   | all               | cw          | native               | left (seen)  |
| DonkeyKongJr | all               | cw          | native               | left (seen)  |
| Druaga       | all               | cw          | native               | left (seen)  |
| NaughtyBoy   | all               | cw          | native               | left (seen)  |
| Pacman       | puckman, mspacman | cw          | native               | left (seen)  |
|              | and others        |             |                      |              |
|              | dremshpr, vanvan  | ccw         | not built            | -            |
| Pengo        | all               | cw          | native               | left (seen)  |
| Pooyan       | all               | cw          | native               | left (seen)  |
| Scramble     | all sets          | cw          | native               | left (seen)  |
| Zaxxon       | all               | cw          | native               | left (seen)  |
| Kangaroo     | all               | cw, fw flip | native               | left (seen)  |
| TimePilot    | all               | cw, fw flip | native               | left (seen)  |
| Galaga       | all               | cw          | native, sw11 flip    | left (seen)  |
| Xevious      | all               | cw          | native, sw10 flip    | left (seen)  |
| DigDug       | all               | cw          | native, sw11 V_FLIP  | left (seen)  |
| Defender     | Colony 7          | ccw         | native, flip removed | right        |
| Robotron     | Sinistar          | ccw         | native, flip removed | right (seen) |
|              | Playball          | ccw         | native, flip removed | right (seen) |

Horizontal, not affected: Berzerk, Moon Patrol, Missile Command, Crystal Castles,
the horizontal Defender and Robotron sets.

- All ports show the core raster without rotation. Core flip in Centipede only (ccw,
  the board's own flip).
- cw = top on the left: seen for all cw ports. Naughty Boy, Pac-Man, Kangaroo,
  Time Pilot (2026-11-26). Bagman, BurgerTime, CongoBongo, DigDug, DonkeyKong,
  DonkeyKongJr, Druaga, Galaga, Pengo, Pooyan, Scramble, Xevious, Zaxxon
  (2026-12-07). No predicted entries left.
- fw flip (Kangaroo, Time Pilot) does not mean the opposite orientation.
- Galaga, Xevious, Dig Dug: ported after the survey. Expected top on the left (cw).
  Dig Dug, Galaga, Xevious seen left (2026-12-07). The flip screen switch rotates the
  picture by 180 degrees.
- Williams bitmap games (Colony 7, Sinistar, Playball): accepted exception, top on
  the right (user, 2026-12-04 Playball, 2026-12-07 Sinistar and Colony 7), as MiSTer
  with rotation off. A scan-only flip reverses the display order against the game's
  drawing, which follows the beam: object dropout in Playball, artifacts in Sinistar
  (Robotron PORTING_SPEC sections 3f, 3g). Colony 7: same flip type, removed without
  a test (Defender PORTING_SPEC section 3g). The tile and sprite ports use the board's
  own cocktail flip, which the games take into account. Candidate if revisited: frame
  buffer.

### 17.2 History (2026-11-26 to 2026-11-30)

Hardware (user, 2026-11-26), sw11 down: top at the left for Naughty Boy, Pac-Man,
Kangaroo, Time Pilot, Centipede. Top at the right for Playball, Sinistar, Colony 7.
The prediction was wrong for Kangaroo and Time Pilot: the upstream framework flip
when rotated does not mean an opposite native raster. Predictions from the upstream
flip are withdrawn, the observation is the reference. Naughty Boy agrees with the
majority.

Different from the majority: the ccw games (Colony 7, Sinistar, Playball).
- Colony 7: the Defender core has a `flip` input (`vid_flip <= screen_ctrl xor
  flip`, scan counters mirrored). The port ties it to 0. Candidate: flip = 1 for
  Colony 7 (set constant).
- Sinistar, Playball: the Williams core (`williams_cpu.vhd`) has no flip. Candidate:
  core patch, mirrored video memory address and pixel order for the display fetch
  only (CPU timing, interrupts and the line counter unchanged), plus the blank window.
  Needs xsim. Alternative: no change, documented.

Decision (user, 2026-11-26):
- Target: top at the left for all vertical games on the shell.
- Colony 7: core flip = 1 (`DEFENDER_GAME` x"01"), applied. Hardware:
  top on the left (user, 2026-11-26).
- Sinistar, Playball: no change at first (2026-11-26). Core patch applied
  (user, 2026-11-30): Robotron PORTING_SPEC section 3c. Hardware: top on the left
  (user, 2026-11-30). Playball flip removed (2026-12-03), Sinistar and Colony 7
  flips removed (2026-12-07), section 17.1.

## 18. Audio level meter (user, 2026-12-03)

Purpose: measure each game's audio level on hardware for the normalization in
`docs/audio-levels.md` section 4.

- Input: the DAC input `dac_in` (offset binary, `AUDIO_BITS` wide), left-justified to
  16 bits. Level = |x - DC|, saturated to 15 bits, relative to the DAC full scale.
- DC level (user, 2026-12-03): running mean of x, DC += (x - DC) / 16384 per sample
  (time constant 0.3 to 0.7 s), loaded with x at reset. It replaces the range
  midpoint 0x8000 of the first version: cores whose silence is not at mid-range
  read too high there (Robotron 9-bit `'0' & audio`: all 16 LEDs in attract mode).
  The amplifier input blocks DC, so the level is the AC part the speaker plays.
  Hardware, Robotron: bar follows the sound (user, 2026-12-03).
- Peak: maximum level, held until reset or the next F8 press.
- Average: mean level over 65536 samples, updated continuously.
- Display: the 16 LEDs as a bar, about 3 dB per LED (48 dB range). The meter
  replaces the normal LED use (`LED_EXT`) while on.
- Activation (user, 2026-12-03): F8 (`fn_pulse(7)`), always built in, cycles off,
  peak, average. A press clears the peak. Mode kept over btnC.
- Mouse ports (Centipede, Crystal Castles, Missile Command): no keyboard, no meter.
- Sampling: one sample every 512 `clk_sys` cycles (12 to 30 MHz: 23 to 59 kHz), the
  average over 65536 samples (1.1 to 2.8 s).
- Bar: n LEDs at about -48 + 3n dBFS (n = 16: -2.5 dBFS and above). Steps
  alternate 2.5 and 3.5 dB (MSB position and the next bit).

## 19. Developer keyboard controls (user, 2026-12-03)

Purpose: developer and test functions on F keys instead of switches or build
options. Volume for speakers without a volume control, and a way to find each
port's default gain (`docs/audio-levels.md` section 4). FRAME without a separate
build. Keyboard ports only. The mouse ports (Centipede, Crystal Castles, Missile
Command) have no keyboard and keep the switches and build options.

Keys (user, 2026-12-03). `kbd_joystick` holds `fn_pulse(n)` high while the key is
down, so one press is one step (rising edge, typematic repeat ignored). Wrappers use
F1 (`fn_toggle(0)`) and F2 (`fn_pulse(1)`) only: Defender and Robotron Auto-Up (as
sw11) and Advance (as btnD).

| Key | Signal      | Function                            |
|-----|-------------|-------------------------------------|
| F5  | fn_pulse(4) | FRAME outline on or off             |
| F6  | fn_pulse(5) | volume down 3 dB                    |
| F7  | fn_pulse(6) | volume up 3 dB                      |
| F8  | fn_pulse(7) | level meter off, peak, average (18) |

### 19.1 Volume (gain)

- Range (user, 2026-12-03): -24 to +12 dB in 3 dB steps, 13 settings. Index 0 to 12,
  0 dB = index 8.
- Gain stage: y = DC + m x (x - DC) / 64, saturated to 0 to 65535. x: the DAC input
  left-justified to 16 bits (as the meter). DC: the meter's DC level (section 18).
  Scaling around DC changes only the AC part, so unsigned cores with silence away
  from mid-range (Robotron) keep their DC level. 0 dB (m = 64): y = x, bit-exact.
- Multiplier m = round(64 x 10^(dB / 20)), 255 for +12 dB:

| dB  | -24 | -21 | -18 | -15 | -12 | -9 | -6 | -3 | 0  | +3 | +6  | +9  | +12 |
|-----|-----|-----|-----|-----|-----|----|----|----|----|----|-----|-----|-----|
| m   | 4   | 6   | 8   | 11  | 16  | 23 | 32 | 45 | 64 | 90 | 128 | 181 | 255 |

- DAC: driven by y, 16 bits wide for all ports (now `AUDIO_BITS` wide). Ports with
  `AUDIO_BITS` < 16 get the extra low bits from the gain, `AUDIO_BITS` > 16 does not
  occur (`docs/audio-levels.md` section 2).
- Meter (section 18): measures y - DC, the level after the gain. Peak at 16 LEDs:
  clipping possible above 0 dB.
- Default: shell generic `AUDIO_GAIN : integer := 0` (dB, multiple of 3, -24 to
  +12), the power-on setting. Set per port in the wrapper (later, per user decision
  from the measurements). It would replace the Scramble `AUDIO_SHIFT` and the Naughty
  Boy and Robotron wrapper gains.
- Setting kept over btnC, lost on reconfiguration (no NVRAM).
- Display: after F6 or F7 the LEDs show the setting for about 1 s, a bar of index + 1
  LEDs (0 dB: 9 LEDs). It overrides the meter and `LED_EXT` for that time.
- Mouse ports: no keys, the gain is `AUDIO_GAIN`.
- Cost: one 17 x 8 bit multiply (DSP48 or LUTs) and the m table, in `clk_sys`.
- Implementation (2026-12-03): in the meter process. Stage 1 registers d x m and the
  DC level, stage 2 adds and saturates into `gain_y` (DAC input, 2 `clk_sys` cycles
  latency). The 1 s display counts `SYS_MHZ` x 10^6 cycles. `assert` on
  `AUDIO_GAIN` (failure outside the range or not a multiple of 3).
- xsim (2026-12-03, `~/tmp/gain_tb/tb_gain.vhd`, 9-bit unsigned triangle 128 +/- 100,
  200000 cycles): 0 dB: y = x, all samples. -6 dB: peak |y - DC| 6400 of 12801.
  +12 dB: y 0 to 65535, clipped. Pass.
- Fork elab: the 22 other shell forks passed with the DC-level meter version
  (before the gain stage). With the gain stage: elab Robotron and Xevious passed,
  check passed for all 24 shell forks.
- Hardware, Robotron (user, 2026-12-03): F6/F7 change the volume, the LEDs show the
  setting. Pass.

### 19.2 FRAME on F5

- Keyboard ports (`PS2_MOUSE` false): FRAME logic (section 15) always built. F5
  toggles the outline. Off at power-on, the state kept over btnC.
- Mouse ports (user, 2026-12-03): unchanged, `make bitstream FRAME=1` as now.
  Superseded by section 19.5 (2026-12-09): sw10 through `frame_sw`; then by section
  19.6 (2026-12-10): sw10 selects keyboard/mouse, no `frame_sw`.
- Shell generic `FRAME` stays (mouse ports): logic built when `FRAME` or not
  `PS2_MOUSE`. Outline on at power-on when `FRAME`.
- Refactoring (org rule, user, 2026-12-03): keyboard ports drop the `FRAME=1`
  build path. Per fork: Makefile `FRAME=1` and the `_frame` bitstream names
  (including the Scramble and Zaxxon forms), the top generic `FRAME`, the README
  bullet (now F5), patches regenerated. `build.tcl` stays byte-identical (generic
  list argument, used by other generics). Fewer bitstream variants and Makefile
  cases, at a cost of about 100 LUTs and 60 flip-flops per port.
- Timing: the white mux is one logic level in `clk_vid` before the scan doubler.
  Checked on the first build of the fullest ports (Xevious, Galaga).
- Hardware, F5 outline after monitor auto adjust (user, 2026-12-07, Sylvania SF150,
  keyboard ports, rechecked where marked). Left, top and right outline edges visible
  in all ports. Result: the bottom edge.

  | Port         | Bottom edge | How                                       |
  |--------------|-------------|-------------------------------------------|
  | Bagman       | yes         | auto adjust, 1st attempt (recheck)        |
  | Berzerk      | yes         | auto adjust, 1st attempt (recheck)        |
  | BurgerTime   | yes         | auto adjust, several attempts (1)         |
  | CongoBongo   | yes         | auto adjust, 1st attempt (recheck)        |
  | Defender     | yes         | auto adjust, 2 to 3 attempts              |
  | DigDug       | yes         | manual V position, about +8 steps (2)     |
  | DonkeyKong   | yes         | auto adjust, 1st attempt                  |
  | DonkeyKongJr | yes         | auto adjust, 1st attempt                  |
  | Druaga       | yes         | auto adjust, 2nd attempt                  |
  | Galaga       | no          | about 8 lines lost at V position max (3)  |
  | Kangaroo     | yes         | auto adjust                               |
  | MoonPatrol   | no          | lost at V position max (3)                |
  | NaughtyBoy   | yes         | auto adjust                               |
  | Pacman       | yes         | auto adjust                               |
  | Pengo        | yes         | auto adjust                               |
  | Pooyan       | yes         | auto adjust                               |
  | Robotron     | yes         | auto adjust, several attempts, btnC reset |
  | Scramble     | yes         | auto adjust                               |
  | TimePilot    | yes         | auto adjust                               |
  | Xevious      | yes         | auto adjust, several attempts             |
  | Zaxxon       | yes         | auto adjust, 1st attempt (recheck) (4)    |

  (1) About 8 bottom lines lost after the first auto adjust. Manual V position moved
  the loss between top and bottom (about 8 lines either way), both edges never
  visible together. Full outline after several auto adjust attempts with btnC
  resets, V position then at about 90 % of maximum.
  (2) Auto adjust never gave the full outline.
  (3) Galaga: auto adjust sets V position to about 25 %, about 16 lines lost; at V
  position maximum about 8 lines still lost. Before auto adjust the left edge was
  cropped (at least 8 lines). MoonPatrol: several rows lost after auto adjust, bottom
  edge not visible at V position maximum. Both confirmed on recheck.
  (4) First pass: bottom edge visible only after V position raised several steps by
  hand.
- Observation: the result for one port varies between auto adjust attempts
  (BurgerTime, Zaxxon). Candidate cause, not verified: the vertical active window of
  some cores near the limit of the SF150 mode detection. Next step proposed: vertical
  timing per core in xsim (vsync to first and last active line), compared with VGA
  640x480, as the horizontal table of section 15.
- Static analysis (2026-12-07, sources only, wrapper ties applied, switches down).
  VGA output lines (core lines x 2), active window from the vsync leading edge. The
  shell passes core sync and blank through the scandoubler, syncs active low. Its
  line latency not analysed (same shift for all ports). Sync edges inside a line:
  +/- 1 line (DigDug, BurgerTime, Kangaroo).

  | Port        | Total | Vsync | Back porch | Active | Front porch | Active    | Bottom |
  |-------------|-------|-------|------------|--------|-------------|-----------|--------|
  | VGA 640x480 | 525   | 2     | 33         | 480    | 10          | 35..514   |        |
  | DigDug      | 526   | 14    | 58         | 448    | 6           | 72..519   | manual |
  | MoonPatrol  | 564   | 6     | 24         | 496    | 38          | 30..525   | no     |
  | Zaxxon      | 528   | 4     | 58         | 448    | 18          | 62..509   | varies |
  | BurgerTime  | 544   | 6     | 30         | 480    | 28          | 36..515   | varies |
  | Galaga      | 528   | 16    | 24         | 448    | 40          | 40..487   | no     |
  | Xevious     | 528   | 16    | 28         | 448    | 36          | 44..491   | yes    |
  | Pacman      | 528   | 16    | 32         | 448    | 32          | 48..495   | yes    |
  | Pengo       | 528   | 16    | 32         | 448    | 32          | 48..495   | yes    |
  | Kangaroo    | 520   | 8     | 24         | 480    | 8           | 32..511   | yes    |
  | NaughtyBoy  | 512   | 14    | 32         | 448    | 18          | 46..493   | yes    |
  | Robotron    | 520   | 8     | 30         | 480    | 2           | 38..517   | yes    |

  Sources: DigDug `HVGEN.v`, MoonPatrol `iremm52_video_controller.vhd` (`vs_offset`
  on sw11-sw8 in the wrapper), Zaxxon `zaxxon.vhd`, BurgerTime `burger_time.vhd`
  (`orig_vtiming` 1), Galaga and Xevious `gen_video.vhd` (`v_offset` 0, 18.4375 MHz
  / 3, 384 pixels, 60.6 Hz), Pacman `pacman.vhd`, Pengo `pengo.vhd`, Kangaroo
  `Kangaroo_CPU.sv`, NaughtyBoy `naughty_boy_video.vhd`, Robotron wrapper vblank
  (`lcnt` 14/254).
  - Explained by the numbers: MoonPatrol, 496 active lines, more than 480.
  - Not explained: Galaga and Xevious differ only in vblank (Galaga 4 output lines
    earlier, the same sync and line rate). Galaga fails, Xevious passes. Galaga ends
    before Xevious, so a window that is too low does not cover it. Zaxxon ends
    inside the VGA window, Robotron ends 3 lines past it and passes.
  - Long back porch (58 lines, DigDug, Zaxxon): fits the two ports that need manual V
    position. Unconfirmed.
  - Result: the static timing does not explain the Galaga loss. Candidates, not
    verified: content-dependent auto adjust (edge detection on the picture), or a
    difference outside the vertical timing.
- Implementation (2026-12-03): `fr_on` (clk_sys, init `FRAME`, F5 rising edge
  toggles, not reset by btnC), 2-FF synchronizer to `clk_vid` (`ASYNC_REG`), gates
  `fr_mark`. `frame_gen` built when `FRAME or not PS2_MOUSE`.
- Fork refactoring done for the 21 keyboard forks (script, 2026-12-03): Makefile
  (ports with only FRAME: `GENERICS` removed, `build.tcl` called with the `.xpr`
  only, so the empty generic list clears the `.xpr` generics as before), top
  header line, generic and map entry (ports with FRAME as the only generic: the
  `generic` clause removed), `basys3/README.md`: FRAME bullet removed, IO table
  rows F5, F6 / F7, F8 added (F6 to F8 were not documented in step 1). Kangaroo and
  Naughty Boy IO tables widened by 3 columns for the F8 row.
- Patches: `make diffs` for the 21, plus `creation_patch.py` for
  `fork_makefile.patch` (FRAME lines removed from the headers) and the
  `*_basys3_readme.patch` files (creation patches, not covered by `make diffs`).
  Check passed for all 24 shell forks. Elab passed: Robotron, Scramble, Zaxxon
  (keyboard, other generics kept), Centipede (mouse). Hardware, Robotron Playball
  (user, 2026-12-03): F5 outline on/off, pass. Xevious build (2026-12-04,
  `xevious`): WNS 8.438 ns, WHS 0.062 ns, all constraints met.
- Not changed: the `*_build_tcl.patch` headers "Optional top-level generics for the
  run (FRAME)" in 14 keyboard forks (header text only, `build.tcl` unchanged).

### 19.3 Switch survey (closed, user, 2026-12-08)

| Switch | Use                               | Keyboard candidate            |
|--------|-----------------------------------|-------------------------------|
| sw15   | PmodAMP2 off                      | no, needed without keyboard   |
| sw14   | scanlines                         | possible                      |
| sw13   | 31 kHz or 15 kHz                  | no, picture without keyboard  |
| sw12   | JXADC pin 4 output (3 ports)      | no, hardware setup            |
| sw10   | Naughty Boy gain, others per port | Naughty Boy: replaced by 19.1 |
| sw11   | flip (17), Williams Auto-Up       | possible, Williams: F1 exists |

Naughty Boy sw10 (user, 2026-12-07): freed, the x8 gain is fixed in the wrapper
(`docs/audio-levels.md` section 5.1).

Decision (user, 2026-12-08): closed, no switch moves to a key. sw14 and sw11 stay
switches (setting kept over power cycles, mouse ports without keyboard). Reopen
when a port needs more switches.

### 19.4 Order

1. Gain stage and F6/F7 in the shell, the meter after the gain. Elab and check on
   all shell forks, hardware test on one port.
2. F5 FRAME in the shell, then the per-fork refactoring, one `forks:` commit for
   the tools side and one commit per fork.
3. Default gains from the measurements, `AUDIO_GAIN` per port (user decision).

Status (2026-12-04): steps 1 and 2 done (hardware pass, commit state in git). Next:
step 3, F8 peak and average per game into `docs/audio-levels.md`, then the
`AUDIO_GAIN` defaults.

Status (2026-12-07): step 3 measured (21 ports), `AUDIO_GAIN` per port accepted,
implementation in `docs/audio-levels.md` section 5.1.

### 19.5 Outline on a switch for mouse ports, FRAME removed (user, 2026-12-09)

Superseded (2026-12-10, section 19.6): mouse ports get a keyboard option, F5 returns,
`frame_sw` removed.

- Trigger: Missile Command todo (user): mouse speed switches dropped, the outline (F5
  on keyboard ports) on a switch. Centipede included (user). Mouse ports have no
  keyboard, so no F5.
- Shell input `frame_sw : in std_logic := '0'`, outline on while high. Synchronized
  with the F5 state: `fr_on_meta <= fr_on or frame_sw` (2-FF chain into `clk_vid`).
  Default '0': keyboard ports need no port map change.
- Outline logic always built (`frame_gen` a `block`, `frame_off` removed). Mouse
  ports: about 100 LUTs and 60 flip-flops more; keyboard ports unchanged.
- Shell generic `FRAME` removed (refactoring, org rule, user decision): no port
  passes it after the two mouse ports drop the `FRAME=1` build path. `fr_on` starts
  at '0'. The local `to_sl` function is removed (only used for the `FRAME` inits).
- Mouse ports, sw10 up = outline:
  - Missile Command: `MOUSE_SPEED` top generic, default "11" (200 %), sw11-10 speed
    removed, sw11 unused (Missile Command `PORTING_SPEC.md` 3h).
  - Centipede: `MOUSE_SPEED` top generic, default "010" (400 %), sw10 speed removed
    (Centipede `PORTING_SPEC.md` 3f).
  - Both: `FRAME` top generic, Makefile `FRAME`, `GENERICS` and `_frame` name
    removed (keyboard-port form of 19.2: `build.tcl` called with the `.xpr` only,
    `build.tcl` unchanged), README bullet removed, IO table row for sw10.
- Shell copied to the local shell forks (Centipede, Missile Command, Pengo, DK, DK Jr):
  `make check` and `make elab` passed (2026-12-09). Shell forks without a local
  clone take the copy at their next `make project`; `make check` flags a differing
  copy.
- Hardware (user, 2026-12-09): Missile Command pass. Centipede: gaps in the top and
  bottom edges, cause in the port (core vblank changes inside the displayed line),
  fixed in its top (Centipede `PORTING_SPEC.md` 3g), retest pass. Keyboard port: Pengo F5
  outline pass (user, 2026-12-09).

### 19.6 Keyboard and mouse on a switch for mouse ports (user, 2026-12-10)

- Trigger (user): a mouse port should also take a keyboard. `PS2_MOUSE` becomes a
  compile-time capability; a port input `mouse_sw` selects mouse or keyboard at run
  time. The outline returns to F5 in keyboard mode; `frame_sw` is removed.
- Shell, `PS2_MOUSE = true`:
  - Keyboard decoder and mouse host both instantiated. `mouse_sw = '0'` (keyboard):
    mouse host held in reset, `mouse`, `ps2_clk_oe`, `ps2_dat_oe` zero. `mouse_sw =
    '1'` (mouse): keyboard clock and data inputs forced idle, `kbd_joy`, `fn_pulse`,
    `fn_toggle`, `kbd_btn` zero.
  - `kbd_btn : out std_logic_vector(2 downto 0)`: keyboard mouse buttons, (2) Space,
    (1) X, (0) Left Ctrl; `0` outside keyboard mode. The top maps them where it uses
    mouse buttons.
  - `mouse_sw : in std_logic := '0'`; outputs default, so keyboard ports change only
    the shell copy.
  - Outline: `frame_sw` removed, `fr_on_meta <= fr_on`. F5 works in keyboard mode,
    as on keyboard ports.
- Tops (Centipede, Missile Command): `frame_sw => sw(10)` becomes `mouse_sw =>
  sw(10)` plus `kbd_btn`; sw10 up = mouse, down = keyboard (F5). Buttons: Centipede
  fire = mouse left or Left Ctrl. Missile Command left / centre / right = Left Ctrl /
  Space / X in keyboard mode; joystick or Left Ctrl fire stays on the centre base,
  with keyboard Ctrl masked from it so it fires the left base only.
- READMEs: keyboard controls, sw10 function, no outline switch.
- Checks (2026-12-10): shell copies updated in the five local shell forks (Centipede,
  Missile Command, Pengo, DK, DK Jr); `make elab` Centipede, Missile Command and Pengo
  passed; `make check` passed in all five. Build and hardware test passed (user,
  2026-12-10: Centipede, Missile Command, Crystal Castles).

## 20. Core reset hold in the shell (user, 2026-12-04)

Purpose: one start-up measure for all shell forks against state left by clock edges
before MMCM lock (Xevious double POST, `forks/SPEC.md` section 7). The 1 ms core
reset hold of the Xevious and Galaga wrappers moves into the shell (user decision:
shell, not wrapper). Safe clock startup (`CLK_SAFE`) is removed from all forks.

- Finding (Xevious split test, `forks/SPEC.md` section 7): `CLK_SAFE` alone or the
  reset hold alone prevents the double POST.
- Choice (user, 2026-12-04): reset hold only, one measure, not both.
  - With `CLK_SAFE` the `clk_sys` BUFGCE opens 8 clocks after `locked`.
    `rst <= btnC or not locked` ends before the first clock edge, so registers reset
    synchronously never see it. `CLK_SAFE` alone leaves that gap.
  - The hold gives synchronous and asynchronous resets 16384 stable clock edges. It
    lives in one file, `clk_wiz_0` stays plain BUFG, `machine.conf` needs no flag.
  - Accepted: registers without reset (core and shell) are clocked by the unlocked
    MMCM output before lock. The core reset covers state with a reset value.
- Shell change: `reset` (output) asserted asynchronously by `btnC or not locked`,
  released synchronously after 16384 `clk_sys` cycles (0.33 ms at 49 MHz, 1.6 ms at
  10 MHz). A fixed count: `SYS_MHZ` is set in 6 of 24 wrappers only (default 24).
  The internal `rst` (meter, keyboard) unchanged.
- Wrappers: Xevious and Galaga hold removed, the core takes the shell `reset` again.
  Other wrappers unchanged (they already pass the shell `reset` to the core, Donkey
  Kong and Pac-Man ORed with the high score reset).
- Refactoring: `CLK_SAFE=1` removed from the Xevious and Galaga `machine.conf`, their
  `clk_wiz_0` regenerated with `make project` (plain BUFG). The `CLK_SAFE` option in
  `project.sh` and `clk_wiz.tcl` stays for a core that needs it.
- Superseded (2026-12-04, same day): `CLK_SAFE=1` in all 24 plus the shell hold
  (diffs and check passed for all 24), reverted before commit for the choice above.
- Finding: `SYS_MHZ` default 24 in 18 wrappers that run `clk_sys` at 10 to 49 MHz.
  The volume display (section 19.1, `SYS_MHZ` x 10^6 cycles) lasts 0.5 to 2.4 s
  there. PS/2 mouse timing also uses it (the 3 mouse ports set it).
- Change (user, 2026-12-04): `SYS_MHZ` set in the 18 wrappers, the `clk_sys` rate
  rounded down (as DigDug 48, Galaga 18): Berzerk, Kangaroo 10. Bagman, BurgerTime,
  NaughtyBoy, Pooyan, Robotron 12. CongoBongo, Defender, DonkeyKong,
  DonkeyKongJunior, Druaga, Pacman, Pengo, Scramble, Zaxxon 24 (no effect, stated).
  MoonPatrol 30. TimePilot 49. All 24 shell wrappers now set it.
  Diffs and check passed for the 18, elab passed for Robotron, MoonPatrol, TimePilot.
  Hardware (user, 2026-12-04): volume display time on F6/F7 as intended, pass.
- Done (2026-12-04): `make project` for all 24 (0 BUFGCE, the 22 `clk_wiz_0` equal
  to the committed files), check passed for all 24, Xevious and Galaga diffs, Xevious
  elab passed.
- Hardware (user, 2026-12-04): Xevious, about 10 loads, no double POST. btnC reset:
  single POST, game restarts.
- Hardware (user, 2026-12-07), rebuilt forks, one JTAG load each: single POST, no
  btnC: Bagman, Berzerk, BurgerTime, Centipede, CongoBongo, CrystalCastles,
  Defender, DigDug, DonkeyKongJr, DonkeyKong, Druaga,
  Galaga, Kangaroo, MissileCommand, MoonPatrol, NaughtyBoy, Pacman,
  Pengo, Pooyan, Robotron (joust), Scramble, TimePilot, Xevious, Zaxxon.

## 21. Keyboard timeout scaled to clk_sys (user, 2026-12-14)

- Symptom (user, hardware, Mr. Do!): joystick works, keyboard does not.
- Cause: `io_ps2_keyboard` drops a partial frame after 5000 `clk` ticks without a
  bit (100 us at 50 MHz, its comment). A PS/2 bit takes 60 to 100 us (10 to 16.7
  kHz). Mr. Do! runs `clk_sys` at 98 MHz (`SYS_MHZ` 98, first port above 49): 51 us,
  so the counter resets before every bit and no scan code completes. Ports at 10 to
  49 MHz: 102 to 500 us, not affected.
- Change: patch `third_party/syntiac/io_ps2_keyboard.patch` (original kept, as the
  scan doubler fix, section 5), generic `TIMEOUT_TICKS` default 5000. Shell constant
  `KBD_TIMEOUT` = max(5000, 100 x `SYS_MHZ`): 5000 for every port up to 50 MHz
  (unchanged), 9800 for Mr. Do!.
- Not changed: the decoder clock glitch filter (15 ticks, 150 ns at 98 MHz).
- Distribution: shell and patched decoder copied into the 12 shell fork trees on disk
  (Centipede, CrystalCastles, DonkeyKong, DonkeyKongJunior, Druaga, Gaplus, Gyruss,
  MissileCommand, MrDo, Pengo, TimePilot84, TimePilot). Other shell forks get them at
  their next `make project`.
- Hardware (user, 2026-12-14): Mr. Do! keyboard works.
