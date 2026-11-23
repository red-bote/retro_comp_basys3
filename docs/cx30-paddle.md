# Atari CX30 paddle input (spec)

Status: backlog (user, 2026-11-16), with the Arkanoid port. Adapter revision built
by the user (section 3 as drawn, its own adapter), no HDL yet. First port: Arkanoid.

## 1. Scope

- Input for ball-and-paddle games: a pair of Atari 2600 CX30 paddles on a dedicated
  CX30 Pmod adapter, separate from the joystick adapter (user, 2026-11-16).
- Per port, not part of the standard port set: the few ports that use a paddle or
  spinner include the reader module. Joystick ports are unchanged.
- A paddle port supports the CX30 adapter only, no joystick (user, 2026-11-16): the
  DB9 left/right lines are the paddle fire buttons, no mode selection.
- Candidates (section 6): Arkanoid, Breakout, Super Breakout.

## 2. CX30 electrical

Each paddle is a 1 MΩ linear potentiometer wired as a variable resistor from the
supply (DB9 pin 7) to its pot line. The 2600 holds the timing capacitor (68 nF) in
the console: it discharges the capacitor, then counts the time until the input
switches while the capacitor charges through the paddle.

| DB9 pin | Signal                       |
|---------|------------------------------|
| 3       | fire, paddle B               |
| 4       | fire, paddle A               |
| 5       | pot, paddle B                |
| 9       | pot, paddle A                |
| 7       | supply (3.3 V on the Pmod)   |
| 8       | GND                          |

## 3. Adapter revision

Per pot line, on the adapter:

```
DB9 pin 9 (pot A) ──[1 kΩ]──┬── Pmod pin 8 (FPGA)
                            │
                          [10 nF]
                            │
                           GND
(DB9 pin 5, pot B: same, to Pmod pin 9)
```

- 10 nF: the input crosses the LVCMOS33 threshold after about 6 to 9 ms at 1 MΩ, one
  reading per 60 Hz frame. 68 nF would take about 60 ms.
- 1 kΩ: limits the discharge current at a 0 Ω knob position to 3.3 mA.
- Fire lines: DB9 pins 3 and 4 use the existing left/right joystick lines.
- Pmod pins 8 and 9 of the joystick header (user, 2026-11-16).

| Header layout                    | Pmod pin 8 | Pmod pin 9 |
|----------------------------------|------------|------------|
| Joystick on JXADC (MiSTer-devel) | M3 (XA2_N) | M1 (XA3_N) |
| Joystick on JA (other ports)     | K2         | H2         |

- XDC: pot lines without pull-up, LVCMOS33, bidirectional.

### 3a. Adapter wiring

Pmod plug (2 x 6, right angle) to a DB9 male connector (as on the 2600, the paddle
cable ends in a DB9 female). Parts: two 1 kΩ resistors, two 10 nF capacitors (C0G or
film, stable over temperature), RC pairs next to the Pmod pins.

```
 Pmod                                                  DB9 male
 pin 1  (right) ------------------------------------- pin 4  fire, paddle A
 pin 2  (left)  ------------------------------------- pin 3  fire, paddle B
 pin 8  (pot A) ---+---[1 kΩ]------------------------ pin 9  pot, paddle A
                   |
                [10 nF]
                   |
                  GND
 pin 9  (pot B) ---+---[1 kΩ]------------------------ pin 5  pot, paddle B
                   |
                [10 nF]
                   |
                  GND
 pin 6, 12 (3.3 V) ---------------------------------- pin 7  paddle supply
 pin 5, 11 (GND) ------------------------------------ pin 8  GND
 pins 3, 4, 7, 10 unused                              pins 1, 2, 6 unused
```

| Pmod pin | JXADC (MiSTer-devel) | JA (other ports) | Use    | XDC                 |
|----------|----------------------|------------------|--------|---------------------|
| 1        | J3                   | J1               | fire A | pull-up             |
| 2        | L3                   | L2               | fire B | pull-up             |
| 8        | M3                   | K2               | pot A  | no pull-up, inout   |
| 9        | M1                   | H2               | pot B  | no pull-up, inout   |

- Fire buttons short their line to GND, the FPGA pull-ups hold it high otherwise.
- 3.3 V instead of the 2600's 5 V on pin 7: the reader measures the charge time only.
- The joystick adapter uses Pmod pins 1 to 4 and 7. A paddle port reads only this
  adapter (section 1).

## 4. Reader module (`paddle_rc`)

Two channels, one clock (the port's system clock), generic clock frequency.

Per channel and frame:

1. Discharge: drive the pin low for 100 µs (5 time constants of 1 kΩ x 10 nF).
2. Measure: release the pin (high impedance), count clock cycles until the 2-FF
   synchronized input reads '1', timeout 15 ms. Only the first transition counts
   (slow edge, no input hysteresis).
3. Output: count scaled to the port's range, with calibration of the minimum and
   maximum count and a filter against pot noise.

Outputs:

- Absolute position per paddle (e.g. 8 bits), for cores that read a potentiometer.
- Optional quadrature encoder (A/B) from the position change, for cores that read a
  spinner (relative).

## 5. Verification

- Adapter: resistance from DB9 pin 7 to pins 5 and 9 between about 0 and 1 MΩ over
  the knob range.
- Simulation of the module with an RC input model (count versus resistance).
- Hardware: position on the LEDs or 7-segment display before a game port uses it.

## 6. Candidate ports

MiSTer cores, all in `MiSTer-devel`:

| Game                        | Core                          | Core input               |
|-----------------------------|-------------------------------|--------------------------|
| Arkanoid (1986 Taito)       | `Arcade-Arkanoid_MISTer`      | spinner (A/B quadrature) |
| Breakout (1976 Atari)       | `Arcade-Breakout_MiSTer`      | paddle, spinner, stick   |
| Super Breakout (1978 Atari) | `Arcade-SuperBreakout_MiSTer` | to check                 |

- Arkanoid: the core's top `Arkanoid.sv` takes `spinner[1:0]`, an A/B quadrature
  pair. The MiSTer top converts mouse or USB spinner movement into that pattern, the
  paddle position would take the same path. ROMs about 160 KB (program 64 KB,
  graphics 96 KB, PROMs), within the 225 KB of block RAM. The MC68705 MCU is not
  implemented (MRA with patched ROMs).
- Breakout, Super Breakout: the arcade machines used a potentiometer, so the absolute
  position maps directly.

## 7. Decisions

- Adapter as section 3, 10 nF and 1 kΩ, Pmod pins 8 and 9 (user, 2026-11-16).
- First port: Arkanoid (user, 2026-11-16), its `PORTING_SPEC.md` in
  `forks/MiSTer-devel/Arcade-Arkanoid_MISTer/`.
