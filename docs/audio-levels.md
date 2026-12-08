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

Average column (user, 2026-12-07): low end = lowest reading before the average decays
to 0 in quiet passages, so it carries little information. The high end is the typical
loud-play level. Peak and average high end are the values for the gain choice.
Readings vary between sessions by up to 2 to 3 LEDs (DonkeyKong 15 then 13).

| Port           | Peak LEDs | Average LEDs | Notes                                      |
|----------------|-----------|--------------|--------------------------------------------|
| Bagman         | 15        | 1-9          | No LED 16. Boot single POST. Rechecked.    |
| Berzerk        | 13        | 1-7          | No LED 16. Boot single POST. Rechecked.    |
| BurgerTime     | 15        | 6-10         | No LED 16. Boot single POST. Rechecked.    |
| CongoBongo     | 12        | 3-9          | No LED 16. Boot single POST. Rechecked     |
|                |           |              | (first: 13).                               |
| Defender       | 16        | 5-15         | LED 16 (full-scale 8-bit DAC). Very loud.  |
|                |           |              | Boot single POST. Rechecked.               |
| DigDug         | 16        | 3-13         | LED 16. Loud. Boot single POST. Rechecked. |
| DonkeyKong     | 13        | 1-9          | No LED 16. Boot single POST. led14 (save   |
|                |           |              | restored) on. Rechecked (first: 15, 4-13). |
| DonkeyKongJr   | 16        | up to 13     | LED 16. Boot single POST. Rechecked        |
|                |           |              | (first: 15, 4-13).                         |
| Druaga         | 15        | up to 10     | Set mappy. No LED 16. Boot single POST.    |
|                |           |              | Rechecked.                                 |
| Galaga         | 14        | 4-9          | No dominant value. Set galagamw. No LED    |
|                |           |              | 16. Boot single POST.                      |
| Kangaroo       | 12        | 5-10         | No LED 16. Boot single POST.               |
| MoonPatrol     | 12        | 2-9          | No LED 16. Boot single POST.               |
| NaughtyBoy     | 15        | 2-11         | No LED 16. Boot single POST. sw10 down     |
|                |           |              | (x8).                                      |
| Pacman         | 16        | 3-11         | Set mspacman. LED 16. Boot single POST.    |
| Pengo          | 16        | 3-14         | LED 16. Boot single POST.                  |
| Pooyan         | 10        | 3-7          | No LED 16. Boot single POST.               |
| Robotron       | 16        | 3-13         | Set joust. LED 16. Boot single POST.       |
| Scramble       | 16        | 7-13         | Default set (scrambles). LED 16. Boot      |
|                |           |              | single POST.                               |
| TimePilot      | 15        | 2-11         | No LED 16. Boot single POST.               |
| Xevious        | 14        | 8-10         | No LED 16. Boot single POST.               |
| Zaxxon         | 10        | 5-10         | No LED 16. Boot single POST.               |

Next: from the table, one `AUDIO_GAIN` per port (multiple of 3 dB) to bring the
peaks to a common level below full scale (section 4 item 3, target per user
decision). It replaces the Scramble `AUDIO_SHIFT` and the Naughty Boy and Robotron
wrapper gains (shell SPEC 19.1).

Reminder (user, 2026-12-07): decide Naughty Boy sw10 together with the `AUDIO_GAIN`
choice. The sw10 gain (x8, +18 dB, down) would be replaced by `AUDIO_GAIN` plus
F6/F7, which frees sw10 (shell SPEC 19.3). Measured with sw10 down.

### 5.1 `AUDIO_GAIN` per port (2026-12-07, table accepted by the user)

Target (user, 2026-12-07): peak 15 LEDs (about -3 dBFS). Rule: `AUDIO_GAIN` =
3 x (15 - peak) dB, within -24 to +12. Where two sessions differ, the higher
peak counts (no clipping on the louder reading).

| Port           | Peak | AUDIO_GAIN | Expected | Note              |
|----------------|------|------------|----------|-------------------|
| Bagman         | 15   | 0          | 15       |                   |
| Berzerk        | 13   | +6         | 15       |                   |
| BurgerTime     | 15   | 0          | 15       |                   |
| CongoBongo     | 12   | +9         | 15       | first reading 13  |
| Defender       | 16   | -3         | 15?      | 16 is open-ended  |
| DigDug         | 16   | -3         | 15?      | 16 is open-ended  |
| DonkeyKong     | 13   | 0          | 13-15    | first reading 15  |
| DonkeyKongJr   | 16   | -3         | 15?      | first reading 15  |
| Druaga         | 15   | 0          | 15       |                   |
| Galaga         | 14   | +3         | 15       |                   |
| Kangaroo       | 12   | +9         | 15       |                   |
| MoonPatrol     | 12   | +9         | 15       |                   |
| NaughtyBoy     | 15   | 0          | 15       | see below         |
| Pacman         | 16   | -3         | 15?      | 16 is open-ended  |
| Pengo          | 16   | -3         | 15?      | 16 is open-ended  |
| Pooyan         | 10   | +12        | 14       | +15 out of range  |
| Robotron       | 16   | -3         | 15?      | 16 is open-ended  |
| Scramble       | 16   | +3         | 15?      | see below         |
| TimePilot      | 15   | 0          | 15       |                   |
| Xevious        | 14   | +3         | 15       |                   |
| Zaxxon         | 10   | +12        | 14       | +15 out of range  |

- Peak 16: the meter reads -2.5 dBFS and above, so the true peak is unknown (it can
  be clipped in the core or the 8-bit DAC range). -3 dB is the minimum. Verify on
  hardware (below), -6 dB if it still reads 16.
- Pooyan, Zaxxon: +12 is the range limit, they stay 1 LED below the target.
- Boost (+6 to +12): based on about 1 minute of play. A louder event later in the
  game is clipped by the gain stage (saturated, no wrap).
- Scramble: `AUDIO_SHIFT` (x2, saturated at the 10-bit top, not around the DC
  level) removed, `AUDIO_GAIN` +3 instead (net -3 dB from the measured state).
  Without the shift the peak is 14 or more, so +3 is provisional.
- Naughty Boy: the wrapper x8 (+18 dB, sw10 down) exceeds the +12 limit. Options:
  (a) x8 fixed in the wrapper, sw10 removed, `AUDIO_GAIN` 0 (peak 15).
  (b) x8 removed, sw10 removed, `AUDIO_GAIN` +12 (peak about 9 + 4 = 13).
  (c) as now, sw10 kept, `AUDIO_GAIN` 0.
  Decision (user, 2026-12-07): (a).
- Robotron: the 9-bit `'0' & audio` path stays, `AUDIO_GAIN` -3 on top.
- Mouse ports (Centipede, Crystal Castles, Missile Command): not measured (no
  meter), `AUDIO_GAIN` 0.

Hardware verification before any rebuild (current bitstreams): set the proposed
gain with F6/F7 (each press 3 dB, the LED bar shows the setting, 9 LEDs = 0 dB),
then F8 peak over about 1 minute of play. Expected: 15 LEDs (14 for Pooyan and
Zaxxon). Not possible for Scramble and Naughty Boy (the wrapper gain is built in).

Implementation (2026-12-07):
- `AUDIO_GAIN => <dB>` in the shell generic map of the 15 wrappers with a gain
  other than 0. The 0 dB ports keep the shell default.
- Scramble: `AUDIO_SHIFT` generic and the shift logic removed from the wrapper, the
  core output goes to the shell as is. Makefile: `AUDIO_SHIFT`, `GENERICS` and the
  `_a<n>` bitstream variant removed (bitstream `scramble_basys3_<SET>.bit`).
  README: the build option and the x2 sound note replaced by the gain. `build.tcl`
  keeps its optional generics argument (shared form).
- Naughty Boy: the x8 gain without the sw10 condition, sw10 unused. Header, README
  IO table and sound section updated.
- `make diffs`, `creation_patch.py` for the Scramble Makefile and README patches,
  `make check` for the 15, `make elab` for Scramble, Naughty Boy and one boosted
  port. Hardware: peaks at about 15 LEDs (user).
- Done (2026-12-07): diffs and check passed for the 16 forks, elab passed for
  Scramble, Naughty Boy and Zaxxon. Hardware pending.
- Hardware verification (2026-12-08 decision): case by case, when a core is built
  and loaded for other work. F8 peak and port recorded in the table above.
