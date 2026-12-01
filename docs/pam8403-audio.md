# PAM8403A audio adapter (spec)

Status: proposed (user, 2026-11-30). Not built, not tested.

## 1. Scope

- Alternative to the Digilent PmodAMP2: the PMOD-AUDIO v1.2 board (PAM8403A
  class-D amplifier) on the same Pmod header, mono (user, 2026-11-30).
- Same FPGA signal as the PmodAMP2: the 1-bit delta-sigma output of the shell `dac`
  on Pmod pin 1 (`AIN`). No HDL or XDC change, existing bitstreams drive it.
- An adapter between the Pmod pin and the board input adds the reconstruction
  low-pass of the PmodAMP2, same components, same corner (user, 2026-11-30).
- Header per port, as the PmodAMP2: JA (MiSTer-devel ports, shell), JXADC (other
  ports). README section 2.

## 2. Sources

Not in the repository (third-party documents). Local copies in `~/tmp/datasheets/`
and `/tmp` (user supplied).

| Document                    | Source                                                |
|-----------------------------|-------------------------------------------------------|
| PAM8403 datasheet, DS36439  | <https://www.diodes.com/datasheet/download/PAM8403.pdf> |
| Rev. 2-3, September 2020    |                                                       |
| PmodAMP2 reference manual   | Digilent, Rev. B board, 2012-08-02                    |
| PmodAMP2 schematic, 500-233 | Digilent, Rev. B.0, 12/22/2011 (user supplied)        |
| PMOD-AUDIO v1.2 schematic   | user supplied                                         |
| XAPP154                     | Xilinx, "Virtex Synthesizable Delta-Sigma DAC"        |

## 3. PAM8403A

- Diodes status NRND, successor PAM8406: no effect on boards in hand.
- Chip marking (user, 2026-11-30): `PAM8403A` / `THD02517`. The second line fits the
  datasheet format `XATYWWLL` (user): internal code T, assembly H, testing D, year 0,
  week 25, internal code 17. The `A` suffix is not in the datasheet ordering
  information. Diodes figures used.

| Item         | Value (datasheet)                                             |
|--------------|---------------------------------------------------------------|
| Amplifier    | stereo class-D, filterless, bridged outputs (BTL), 260 kHz    |
| Supply       | 2.5-5.5 V, UVLO off at 2.0 V, on at 2.2 V                     |
| Gain         | 2 x RF / Ri, RF 142 kΩ internal. 24 dB maximum at Ri 18 kΩ    |
| Input        | AC-coupled, range -0.3 V to VDD + 0.3 V                       |
| /SHDN, /MUTE | active low, internal pull-ups                                 |
| Quiescent    | 8 mA at 3.0 V, 10 mA at 3.6 V, no load                        |
| Efficiency   | 83 % at 4 Ω, 87 % at 8 Ω (5 V, 10 % THD)                      |

Output power per channel, 1 kHz:

| VDD   | 4 Ω, 1 % THD | 4 Ω, 10 % THD | 8 Ω, 1 % THD | 8 Ω, 10 % THD |
|-------|--------------|---------------|--------------|---------------|
| 3.2 V | 0.85 W       | 1.3 W         | 0.45 W       | 0.6 W         |
| 3.6 V | 1.3 W        | 1.6 W         | 0.72 W       | 0.9 W         |
| 5.0 V | 2.5 W        | 3.2 W         | 1.4 W        | 1.8 W         |

## 4. PMOD-AUDIO v1.2 board (schematic)

- J1: 12-pin Pmod header. Pin 1 `IL`, pin 2 `IR`, GND and 3V3 on both rows.
- Left input: `IL` to the top of R2 50 kΩ potentiometer (volume, other end GND),
  wiper through C2 1 µF and R1 22 kΩ to INL.
- Right input path (C3, R2 22 kΩ) not placed (grey on the schematic): INR unused.
  `IR` goes to the 3.5 mm jack only.
- 3.5 mm jack ("Headphone"): wired to `IL` and `IR`, an input (line in), parallel to
  the Pmod pins.
- /SHDN and /MUTE tied to 3V3. VREF C1 1 µF. Supply C4 100 µF, C5 10 µF, C6 1 µF.
- J2: left output only (OUTL_P, OUTL_N), bridged. Mono on the left channel.
- No low-pass at the input: the potentiometer and the coupling capacitor only.

Gain with R1 22 kΩ: 2 x 142 / 22, about 12.9 (22 dB), if the 22 kΩ is the whole Ri.
If the internal 18 kΩ adds, 2 x 142 / 40, about 7.1 (17 dB). Input clip level at the
wiper (BTL output about 3.3 V peak at 3.3 V supply): about 0.26 to 0.46 V peak.

## 5. Adapter

### 5a. PmodAMP2 input filter (schematic 500-233)

```
AIN --- R1 330 ---+--- R2 330 ---+--- C3 1 µF --- SSM2377 IN+
                  |              |
               C1 4700 pF     C2 4700 pF
                  |              |
                 GND            GND
```

- IN- has the same network from GND (R3, R4, C4, C5, C6), a balanced input.
- Two-pole RC ladder, R 330 Ω, C 4700 pF, RC = 1.551 µs, single-pole frequency
  1 / (2π RC) = 102.6 kHz. Ladder response 1 / (1 + 3sRC + (sRC)²), -3 dB at
  ωRC = 0.374: about 38 kHz, -40 dB per decade above.
- No attenuation: the full 0 to 3.3 V swing reaches the SSM2377 at 6 dB gain
  (GAIN '1', shell).

### 5b. Adapter network

Same ladder, between Pmod pin 1 and the board's J1 pin 1 (`IL`):

```
Pmod 1 --- R1 330 ---+--- R2 330 ---+--- board J1 pin 1 (IL, 50 kΩ pot)
                     |              |
                  C1 4700 pF     C2 4700 pF
                     |              |
                    GND            GND
```

- Load: the 50 kΩ potentiometer. Against the 330 Ω stages the corner shift is under
  2 %: about 38 kHz, as the PmodAMP2.
- The DAC runs at `clk_sys` (6 to 24.576 MHz per port), -40 dB per decade from
  38 kHz puts its noise well down.
- Level: the board potentiometer. Full-scale audio at the pot top is about 1.65 V
  peak. Clipping above a wiper fraction of about 16 to 28 % (section 4).
- Optional, if the usable potentiometer range is too short: a series resistor
  between the ladder and `IL` (for example 220 kΩ gives about 0.3 V peak at the
  pot top). Decision after the bench test (user).
- C 4700 pF: C0G/NP0 preferred (stable with voltage and temperature).

### 5c. Pmod pins

| Pmod pin | PmodAMP2 use | Adapter                                           |
|----------|--------------|---------------------------------------------------|
| 1        | `AIN`        | ladder (5b) to board J1 pin 1 (`IL`)              |
| 2        | `GAIN`       | not connected (board `IR`, jack only)             |
| 3        | not used     | not connected                                     |
| 4        | `SHUTD`      | not connected (/SHDN tied high on the board)      |
| 5, 11    | GND          | board GND, ladder ground                          |
| 6, 12    | VCC 3.3 V    | board 3V3 (section 6)                             |

- Pmod pin 2 not passed through: the shell drives it '1' (PmodAMP2 GAIN). On the
  board it would put 3.3 V DC on the jack's `IR` contact.
- The board's 3.5 mm jack is parallel to `IL`: no source plugged in while the FPGA
  drives the input.

## 6. Supply

- Pmod VCC 3.3 V (option A, user, 2026-11-30): no extra wiring. Output about 1.3 W
  into 4 Ω at 10 % THD, 0.85 W at 1 % THD (datasheet, 3.2 V).
- Current budget from the Pmod 3.3 V: 1 A (user, 2026-11-30).
- Estimate, one channel driven, full-scale sine, BTL swing about 3.3 V peak (losses
  ignored, an upper bound):

| Speaker | Peak load current | Average supply current (85 % efficiency) |
|---------|-------------------|------------------------------------------|
| 4 Ω     | about 0.8 A       | about 0.5 A                              |
| 8 Ω     | about 0.4 A       | about 0.25 A                             |

- Both within 1 A. 8 Ω preferred: half the current, less rail droop at peaks. Game
  audio is rarely full-scale sine, the averages are lower.
- Speaker impedance unknown: sized for the 4 Ω worst case (user, 2026-11-30).
- Not used: external 5 V (option B, full output, common ground).

## 7. Differences from the PmodAMP2

- sw15 audio off has no effect: /SHDN tied high on the board, Pmod pin 4 not
  connected. Mute by the potentiometer.
- Gain fixed by the board (17 to 22 dB) against 6 dB: level set by the potentiometer.
- Single-ended input (`IL` to GND) against the PmodAMP2 balanced input.
- Speaker terminals (J2) against the PmodAMP2 3.5 mm output jack.
- Same: FPGA signal, reconstruction filter (components and corner), mono output.

## 8. Open items

| Item                         | Owner | Status                                 |
|------------------------------|-------|----------------------------------------|
| Board schematic reading      | user  | to confirm (section 4)                 |
| Chip marking                 | user  | PAM8403A / THD02517, line 2 fits       |
| Supply option A or B         | user  | A, Pmod 3.3 V (2026-11-30)             |
| Pmod 3.3 V current budget    | user  | 1 A (2026-11-30), within (section 6)   |
| PmodAMP2 filter corner       |       | about 38 kHz, 2 poles (section 5a)     |
| Adapter values               |       | PmodAMP2 ladder (section 5b)           |
| Series resistor (optional)   | user  | after the bench test                   |
| Hardware test                | user  | open                                   |
| README section 2, 3 mention  |       | after the hardware test                |
