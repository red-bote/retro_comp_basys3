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

Scramble and Defender: sw12 up selects a two-button CX78+ (Atari 7800) pad. The port
top drives JXADC pin 7 (JXADC 4) high as the button supply and reads pins 7-9 (JXADC
4-6) itself, so JXADC 4 is an inout. Vivado then leaves the shell's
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
(`MiSTer-devel/Arcade-Centipede_MiSTer/PORTING_SPEC.md` section 3). Candidate second
user: Missile Command (own `ps2_mouse` in the other session, not in this checkout).

- Need: a USB mouse on the USB-HID host connector, in place of the keyboard. The
  PIC24 presents it as a PS/2 mouse, which streams packets only after the host sends
  the enable command `F4`. The shell PS/2 path is receive only (`ps2_clk`, `ps2_dat`
  inputs, `io_ps2_keyboard`).
- Generics `PS2_MOUSE : boolean := false` and `SYS_MHZ : natural := 24` (the
  `clk_sys` rate, for the mouse host timing). False: shell unchanged (keyboard).
  True: keyboard decoder replaced by a PS/2 mouse host; `kbd_joy`, `fn_pulse`,
  `fn_toggle` zero (buttons and JXADC stick unchanged).
- New ports, outputs only, so existing tops stay unchanged (outputs left
  unassociated):

| Port         | Dir | Meaning                                                    |
|--------------|-----|------------------------------------------------------------|
| `ps2_clk_oe` | out | '1': pull PS2Clk low (open drain), '0' when `PS2_MOUSE` false |
| `ps2_dat_oe` | out | '1': pull PS2Data low                                      |
| `mouse`      | out | 25 bits, MiSTer `ps2_mouse` format: bit 24 toggles per     |
|              |     | packet, 23-16 Y delta, 15-8 X delta, 7-0 status byte       |

- Port top with a mouse: board ports `PS2Clk`, `PS2Data` as `inout`,
  `PS2Clk <= '0' when ps2_clk_oe = '1' else 'Z'` (same for data); the shell keeps
  reading the pins through its synchronizers. XDC: pull-ups as now.
- Mouse host (new shell-owned VHDL, MIT): after reset and a power-up delay, send `FF`
  (reset), wait for `FA`, `AA`, `00`; send `F4`, wait for `FA`; then receive 3-byte
  packets (11-bit frames, parity checked), packet alignment from bit 3 of the first
  byte. Timeout restarts the sequence (mouse plugged in later). Host-to-device frame:
  clock low at least 100 us, data low (start), release clock, shift 8 data bits,
  parity, stop on the device clock, read the acknowledge bit.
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
  configuration); one keyboard port unchanged (Pac-Man).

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
