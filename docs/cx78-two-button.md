# Atari CX78+ two-button input (spec)

Status: in use (user, 2026-11-16). First port: Scramble, CX40 and CX78+ tested.

## 1. Scope

- Two independent fire buttons from an Atari CX78+ gamepad (7800 two-button mode) on
  the joystick adapter, for ports of games with two buttons (e.g. Scramble, Super
  Cobra).
- Per port: only two-button ports drive the 7800 mode. All other ports read DB9 pin 6
  as the single fire button, unchanged.
- The CX30 paddles use their own adapter (`cx30-paddle.md`).

## 2. CX78+ electrical (user, 2026-11-16)

- Each button connects DB9 pin 6 to its own line: pin 9 (left button) or pin 5
  (right button). Assignment per the 7800 references, to confirm on the pad.
- Pins 5 and 9 go to ground (DB9 pin 8) through 620 Ω inside the pad.
- Pin 6 as an input (2600 mode): either button pulls it low through 620 Ω, one fire
  button. Pin 6 driven high (7800 mode): a pressed button lifts its line high, the
  two buttons read separately.
- Supply: DB9 pin 7, 3.3 V on the adapter (pad works in joystick mode, user).

## 3. Adapter

| DB9 pin | Signal                | Pmod pin   | Change                  |
|---------|-----------------------|------------|-------------------------|
| 1 to 4  | up, down, left, right | 4, 3, 2, 1 | none                    |
| 6       | fire / button supply  | 7          | 220 Ω in series (user)  |
| 5       | right button          | 8          | none (connected)        |
| 9       | left button           | 9          | none (connected)        |
| 7       | supply                | VCC        | none                    |
| 8       | ground                | GND        | none                    |

- DB9 5 on Pmod 8, DB9 9 on Pmod 9 (user, 2026-11-16).
- 220 Ω: protects a driven pin 6 when a CX40 joystick fires (short to ground, about
  13 mA). With the CX78+, a pressed button reads about 2.3 V (220 Ω and 620 Ω), above
  the LVCMOS33 high threshold (2.0 V).
- One-button ports: pin 6 input with pull-up, the 220 Ω does not change the reading.

FPGA pins per header layout:

| Header layout                    | Pmod 7 (DB9 6) | Pmod 8 (DB9 5) | Pmod 9 (DB9 9) |
|----------------------------------|----------------|----------------|----------------|
| Joystick on JXADC (MiSTer-devel) | K3 (XA1_N)     | M3 (XA2_N)     | M1 (XA3_N)     |
| Joystick on JA (other ports)     | H1             | K2             | H2             |

## 4. Two-button port

- Rule (user, 2026-12-14): every port of a game with a second button gets the CX78+
  switch option below.
- Controller mode on a spare switch (sw12 in the first port, user 2026-11-16):
  - Down (default), CX40 mode: Pmod 7 input with `PULLUP true`, fire active low.
    Nothing on the connector is driven at power-up. A CX78+ in its 2600 mode also
    works here (tested, user 2026-11-16).
  - Up, CX78+ mode: Pmod 7 output, driven high (LVCMOS33), the button supply.
- Pmod 8, 9: inputs with `PULLDOWN true` (released state with no pad connected) in both
  modes, read in CX78+ mode, active high.
- Pmod 7, 8, 9: 2-FF synchronizers.
- Directions: Pmod 1 to 4 as in the other ports (inputs, pull-ups, active low).
- A CX40 joystick in CX78+ mode: directions work, fire does not register (the 220 Ω
  limits the current into the driven pin).
- Button roles per game (e.g. left fire, right bomb), keyboard keys as in MAME. The
  CX40 fire button in CX40 mode per game (Scramble: shoot and bomb together).

## 5. Verification

- Adapter: with the pad on the powered adapter and pin 6 at 3.3 V, pins 5 and 9 read
  about 2.3 V when pressed, 0 V when released.
- Hardware: both buttons on the LEDs in the first two-button port, then in a game.

## 6. Candidate ports

- `MiSTer-devel/Arcade-Scramble_MiSTer` (MikeJ, Sorgelig): Scramble, Super Cobra
  (shoot, bomb), and about 20 sets on the same hardware (Frogger, Amidar, ...).
  First port (2026-11-16): `forks/MiSTer-devel/Arcade-Scramble_MiSTer/PORTING_SPEC.md`.
- `MiSTer-devel/Arcade-Defender_MiSTer` (Dar): Defender, button A fire, button B with
  up or down for hyperspace or smart bomb. Second port (2026-11-16):
  `forks/MiSTer-devel/Arcade-Defender_MiSTer/PORTING_SPEC.md`.
- `MiSTer-devel/Arcade-TimePilot84_MISTer`: shot, missile (2026-12-13, as Defender):
  `forks/MiSTer-devel/Arcade-TimePilot84_MISTer/PORTING_SPEC.md`.
- `MiSTer-devel/Arcade-LadyBug_MiSTer`: fire, bomb (2026-12-14, as Time Pilot '84):
  `forks/MiSTer-devel/Arcade-LadyBug_MiSTer/PORTING_SPEC.md`.
- `MiSTer-devel/Arcade-NinjaKun_MiSTer`: shot, jump (2026-12-17, as Time Pilot '84;
  sw12, DSW2 bit 4 fixed at the default):
  `forks/MiSTer-devel/Arcade-NinjaKun_MiSTer/PORTING_SPEC.md`.
- `MiSTer-devel/Arcade-SEGASYS1_MiSTer` (larger).
