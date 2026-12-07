# Audio levels of the Basys 3 ports (inventory)

Status: draft (2026-12-03), from the sources. Backlog item "Audio level
normalization" in `forks/SPEC.md` section 7. No hardware measurement yet.

## 1. Signal path

- Core audio output, passed by the wrapper to the shell as `audio` with
  `AUDIO_BITS` = its width (`AUDIO_SIGNED` true: two's complement, converted to
  offset binary by inverting the MSB).
- Shell: sigma-delta DAC over the full `AUDIO_BITS` range, PmodAMP2 on JA, mono.
  Full scale of the DAC = full scale of `audio`, whatever its width.
- So a port is as loud as the core's peak relative to its own output width. A
  wrapper gain changes that.
- MiSTer reference: the top (`Arcade-*.sv`) maps the core output to 16-bit
  `AUDIO_L`, mostly left-justified (`{audio, n'b0}`) or repeated (`{audio, audio}`).
  Both keep the fraction of full scale. The MiSTer volume control comes after.

## 2. Inventory (24 MiSTer-devel ports)

"vs MiSTer": Basys 3 level relative to the MiSTer level at the same volume
setting. 0 dB: the wrapper passes the core output unchanged. Core out: width in
bits, u unsigned, s signed. `AUDIO_BITS` = the width passed to the shell.

| Port           | Core out | Basys 3 to DAC       | MiSTer AUDIO_L      | vs MiSTer |
|----------------|----------|----------------------|---------------------|-----------|
| Bagman         | 13 u     | as is                | {audio, 3'b0}       | 0 dB      |
| Berzerk        | 16 u     | as is                | audio               | 0 dB      |
| BurgerTime     | 11 u     | as is                | {audio, 5'b0}       | 0 dB      |
| Centipede      | 8 u      | as is                | {audio, audio}      | 0 dB      |
| CongoBongo     | 16       | left channel         | audio_l             | 0 dB      |
| CrystalCastles | 8 u      | as is                | {AOUT, AOUT}        | 0 dB      |
| Defender       | 8 u      | as is                | {audio, audio[7:2]} | 0 dB      |
| DigDug         | 8 u      | as is                | {oSND, 8'h0}        | 0 dB      |
| DonkeyKong     | 16 s     | as is                | audio               | 0 dB      |
| DonkeyKongJr   | 16 s     | as is                | audio               | 0 dB      |
| Druaga         | 8 u      | as is                | {oSND, 8'h0}        | 0 dB      |
| Galaga         | 16 u     | as is                | audio               | 0 dB      |
| Kangaroo       | 16 s     | left channel         | audio_l             | 0 dB      |
| MissileCommand | 6 u      | as is                | {audio, audio}      | 0 dB      |
| MoonPatrol     | 13 s     | as is                | {audio, 3'd0}       | 0 dB      |
| NaughtyBoy     | 12 u     | sw10 down: (x-512)*8 | {audio, 4'b0}       | +18 dB    |
|                |          | clipped, 2048 centre |                     | sw10 up 0 |
| Pacman         | 10       | MSB xor MOD_VAN      | {audio, 6'd0}       | 0 dB      |
| Pengo          | 8 u      | as is                | {audio, audio}      | 0 dB      |
| Pooyan         | 11 u     | as is                | {audio, 5'b0}       | 0 dB      |
| Robotron       | 8 u (+16 | '0' & audio, 9 bit   | {audio, 8'd0} + sp, | ~+12 dB   |
|                | speech)  | (+ speech[15:8])     | HPF, >> 3, mixer    | (check)   |
| Scramble       | 10 u     | x 2^AUDIO_SHIFT (1)  | {audio, 6'd0}       | +6 dB     |
| TimePilot      | 16 s     | as is                | audio               | 0 dB      |
| Xevious        | 16 u     | as is                | audio               | 0 dB      |
| Zaxxon         | 16 s     | left channel         | audio_l             | 0 dB      |

Not in the table: the 8 pinballwizz forks (no local clones). Galaga and Xevious mix
three 14-bit Namco channels and the 10-bit sound effects into 16 bits
(`galaga.vhd`, `xevious.vhd`): their peak is set by the core, not the width.

## 3. Findings

- 21 of 24 ports play at the MiSTer level. Differences between them are those of
  the cores (how much of its range each core's mix uses), the same as on MiSTer
  without volume changes.
- 3 ports have a wrapper gain: Scramble (+6 dB, user choice 2026-11-16), Naughty Boy
  (+18 dB with sw10 down), Robotron (about +18 dB without speech, from the 9-bit
  mix. The MiSTer `williams_audio` stage is not checked).
- The sources do not give the actual loudness: that needs the peak and average
  level of each game in play.
- Hardware listening check (user, 2026-12-03): Naughty Boy, Scramble and Donkey Kong
  at a consistent, expected level. Robotron louder than those (volume turned down).
  Robotron without speech: `audio & '0'` doubles the 8-bit DAC value, the speech
  games add `'0' & audio` and the speech, so the DAC part is 6 dB lower there.
- Robotron -6 dB (user, 2026-12-03): the games without speech now use `'0' & audio`
  as the speech games (Robotron `PORTING_SPEC.md` section 3e). About +12 dB over
  MiSTer remains (estimate). Hardware: pass, level as expected (user, 2026-12-03).

## 4. Proposed next steps (for user decision)

1. Level meter in the shell (implemented 2026-12-03, `forks/shell/SPEC.md`
   section 18): F8 cycles off, peak, average. LED bar, about 3 dB per LED. Record
   the LED counts per game in section 5 (during play, attract mode can be silent
   on some boards).
2. From the table: a gain per port, as a shell generic (a shift or a small
   multiplier, saturated), set in each wrapper or `machine.conf`. Replaces the
   Scramble `AUDIO_SHIFT` and the Naughty Boy and Robotron wrapper gains.
3. Target: a common peak level below full scale (e.g. -3 dB), so loud games do
   not clip.

## 5. Measurement (shell SPEC 19.4 step 3, user, 2026-12-07)

Procedure, per keyboard port (21, the mouse ports have no meter). Build with the
current shell, volume untouched (0 dB, the power-on setting).

1. Load, insert a coin, start a game.
2. F8 once (peak, cleared by the press). Play about 1 minute, then read the LED
   count.
3. F8 again (average, about 1 to 3 s window). Read the typical LED count during
   play. F8 a third time turns the meter off.
4. Notes: any LED 16 (possible clipping), switch settings that change the level
   (Naughty Boy sw10, Scramble `AUDIO_SHIFT` is built in), quiet or loud passages.

Bar: n LEDs at about -48 + 3n dBFS. 16 LEDs: -2.5 dBFS and above.

| Port           | Peak LEDs | Average LEDs | Notes                        |
|----------------|-----------|--------------|------------------------------|
| Bagman         |           |              |                              |
| Berzerk        |           |              |                              |
| BurgerTime     |           |              |                              |
| CongoBongo     |           |              |                              |
| Defender       |           |              |                              |
| DigDug         |           |              |                              |
| DonkeyKong     |           |              |                              |
| DonkeyKongJr   |           |              |                              |
| Druaga         |           |              |                              |
| Galaga         |           |              |                              |
| Kangaroo       |           |              |                              |
| MoonPatrol     |           |              |                              |
| NaughtyBoy     |           |              |                              |
| Pacman         |           |              |                              |
| Pengo          |           |              |                              |
| Pooyan         |           |              |                              |
| Robotron       |           |              |                              |
| Scramble       |           |              |                              |
| TimePilot      |           |              |                              |
| Xevious        |           |              |                              |
| Zaxxon         |           |              |                              |

Next: from the table, one `AUDIO_GAIN` per port (multiple of 3 dB) to bring the
peaks to a common level below full scale (section 4 item 3, target per user
decision). It replaces the Scramble `AUDIO_SHIFT` and the Naughty Boy and Robotron
wrapper gains (shell SPEC 19.1).
