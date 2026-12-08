# HDL and porting conventions (Basys 3)

## Board IO (all machines)

| Function        | Resource                                               |
|-----------------|--------------------------------------------------------|
| Keyboard        | onboard USB-HID host (PS/2 emulation)                  |
| Joystick        | Pmod JA pins 1/2/3/4/7 = right/left/down/up/fire       |
| Audio           | PmodAMP2 on Pmod JXADC pins 1/2/4 = AIN/GAIN/SHUTD     |
| Video           | onboard VGA                                            |
| Buttons         | btnC reset, btnU/btnD coin, btnL start 1, btnR start 2 |
| DIP switches    | slide switches from sw0 upward                         |
| Machine options | slide switches from sw12 downward                      |

Notes:
- Keyboard: `io_ps2_keyboard` scancodes decoded in the wrapper
- Joystick: wrapper port `JA(4 downto 0)`, active low, XDC pull-ups; a machine without a
  direction may use that pin for a button
- Audio: PWM from the wrapper, wrapper port `JXADC(3 downto 0)`; sw15 up = audio off
  (SHUTD); GAIN fixed at low gain (pin high)
- Video: sw13 down 31 kHz, up 15 kHz TV; sw14 up = scanlines (31 kHz only), shell ports:
  sw14 down = scanlines (see below)
- DIP switches: `dip <= DEFAULT xor sw`: switch down = upstream default; whole settings
  only
- Machine options: e.g. sound options; switch down = default

Pmod assignment (user, 2026-11-05): all ports migrate to the joystick on JA and the
PmodAMP2 on JXADC. Ports not yet migrated keep the joystick on JXADC and the PmodAMP2
on JA.

## Slide switch scheme (revised 2026-11-04)

| Switch         | Use                    | Down         | Up                           |
|----------------|------------------------|--------------|------------------------------|
| sw15           | audio off (all)        | sound on     | muted                        |
| sw14           | scanlines (all)        | off          | alternate lines 50 %, 31 kHz |
| sw13           | display (all)          | 31 kHz VGA   | 15 kHz RGB                   |
| sw12, sw11 ... | options, count down    | core default | option on                    |
| sw0, sw1 ...   | DIP settings, count up | core default | inverted bit                 |

- "all": every machine. Options are machine-specific. Scanlines apply to the 31 kHz
  output only. Replaces sw14 = PmodAMP2 gain
  (user, 2026-11-04), PmodAMP2 GAIN fixed at low gain.
- Exception (user, 2026-11-26): the MiSTer-devel ports on the Basys 3 shell
  (`forks/shell/`, SPEC section 16) invert sw14: down = scanlines on, up = off. All
  other ports keep the table above until converted.
- On the scheme: pinballwizz/TangNano9K-Pacman (first), TangNano20K-DonkeyKong,
  TangNano20K-DonkeyKongJr (sound options sw11 filter off, sw10 decay off, sw12
  reserved, same switch per function in both). Other ports are converted separately.

## Inputs

- Keyboard keys follow MAME defaults: arrows, Left Ctrl button 1, Left Alt button 2,
  Space button 3, 1/2 start, 5 coin, 9 service where used. 6 (coin 2) only for a machine
  with a separate second coin input (not when coin 1 and 2 share one line).
- Decoder: prefer the source board top's decoder module (e.g. `kbd_joystick.vhd`) over
  a wrapper copy, when its mapping fits. F0 marks a release. A decoder must not require
  E0 (requiring E0 loses the arrow keys on the Basys 3 USB-HID PS/2 emulation), so
  keypad 8/2/4/6 alias the arrows. Toggles flip on press and ignore typematic repeat.
- PS/2, JA and buttons pass through 2-FF synchronizers (`*_meta`, `*_s`, `ASYNC_REG`)
  on the clock the core samples with. Slide switches are not synchronized (static
  settings; sw15 drives SHUTD directly).
- Debounce only after an observed fault or for a core that edge-detects an input at full
  clock rate (example: Galaga fire, 14 ms).
- Joystick direction+fire combos only with the user's approval per machine.

## Clocks

- One clock domain where practical: one MMCM output from the 100 MHz oscillator; CPU,
  pixel, sound, keyboard and PWM rates as clock enables, not extra clocks or clocks
  toggled in logic.
- Match the original machine's system clock(s) as closely as practicable: research the
  crystal in the MAME driver (`XTAL(...)`) and schematics; the source board's PLL value
  is a starting point, not the reference. Sound fidelity is a reason to match, not only
  CPU speed.
- Artix-7 MMCM solving: keep the VCO operating frequency within 600 MHz to 1200 MHz
  (speed grade -1). Prefer integer multiplier and divider ratios that achieve the target
  frequency with zero or minimal error and low output jitter.
- VGA window: H 31.0-32.0 kHz, V 56-61 Hz; exceptions are recorded per machine.
- Exception (user, 2026-11-04): a second MMCM output is allowed for a video output whose
  pixel clock cannot be a clock enable of the system clock. Example: the Pac-Man family
  VGA output, 25.595 MHz = 25/24 of the 24.571 MHz system clock.
  - Both clocks come from the same VCO in an exact ratio (MMCM settings in
    `machine.conf`).
  - Data crosses only through a dual-clock line buffer and 2-FF synchronizers. The XDC
    declares the two clocks asynchronous (`set_clock_groups`).
  - Recorded in the machine's spec.
- Routed timing: no negative WNS or WHS.
- Record the MMCM solve (requested and achieved MHz) per machine.

## Basys 3 top level (wrapper)

- Derived from the source board top (e.g. `<stem>_de10_lite.vhd`) as a patch, with
  minimal textual difference from that file.
- Keep the source top's signal names at the core port map. Merged inputs get a new
  name on the source side (e.g. the decoder output), not at the core.
- Board adaptation lives in the wrapper: IO mapping, input conditioning, key mapping,
  polarity, clocking, video/audio output stages. Core sources are patched only when the
  wrapper cannot do it (synthesis fixes, signals not exposed, clock-enable conversion).
- Comments: keep the source's comments; add comments only for significant findings or
  deviations, terse, at the logic they describe (not at declarations), no dates or
  history, no "Dar's <x>" phrasing. Scancode and pin-merge labels stay.
- Header exception: the wrapper header follows
  `.agent/templates/basys3_wrapper_header.vhd`. The wrapper is its own release
  (`<mm/dd/yyyy>: initial Basys 3 release by <Porter>`), credits the source top by file
  name and author, and points to it for its history. The source's release history is
  not copied. Its license notice stays.
- Repeated blank lines collapsed to one.
- Layout exception (user, 2026-10-29): the wrapper is re-indented to 4 spaces
  (`forks/tools/dev/vhdl_formatter.py --indent 4`), trailing whitespace removed,
  section separators at column 0 with a blank line before each body separator. The
  wrapper patch then differs from the board top in most lines, `diff -w` shows the
  functional changes.

## Formatting of new code

- Edits to an existing file follow that file's indentation and layout. Exception: the
  Basys 3 wrapper (see Basys 3 top level).
- New files: 4-space indent, no column alignment (operators, trailing comments, port
  lists), one port connection per line.
- No generated port-direction comments (`//input clk`) in new instances.

## Vivado specifics

- Expression actuals go through signals; `&` inside a type conversion is ambiguous with
  `numeric_std` and `std_logic_unsigned` both visible (Synth 8-944): type the
  concatenation first.
- Literal actuals on Verilog module ports fail at synthesis (Synth 8-2398).
- `check_syntax` is parse-only; it does not catch the two errors above.
- Verilog-2001: local declarations need a named block (HDL 9-345).
- When an upstream swapped vendor RAM primitives for generic RAM, audit each port's
  enable and read latency.
- Reduce synthesis runtimes: avoid unnecessary DSP48 block inference on low-bitwidth
  multipliers or counters; apply `(* use_dsp = "no" *)` where appropriate to keep
  logic in LUTs and speed up place-and-route.
- No cosmetic `.xpr` edits; only functional changes, to keep commit history clean.
