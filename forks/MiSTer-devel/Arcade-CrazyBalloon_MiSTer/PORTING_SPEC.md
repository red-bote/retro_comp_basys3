# Crazy Balloon Basys 3 port: porting specification

Status: plan (section 3) approved (user, 2026-12-23), base port (section 3a)
hardware pass (user, 2026-12-24).
Selected outside the shortlist of `../SURVEY.md` 7.3 (user, 2026-12-23: "start the next
port", rank 3 of the agent's effort ranking after Poly Play).

## 1. Upstream

- `MiSTer-devel/Arcade-CrazyBalloon_MiSTer`, HEAD
  `7ea1d4527c199f0908101088de55f9f6fe130dd0` (2025-12-11). Archive SHA-256
  `fbcd92b5e140d5c5148f0c177260a6b36b59f26e09b7fd67dd1f8224e153aada`. Fork tree
  `MiSTer-devel/Arcade-CrazyBalloon_MiSTer`, branch `Port-to-Basys-3`.
- Core: Mike Coates, VHDL: `CrazyBalloon.vhd`, `CrazyBalloon_video.vhd`,
  `CrazyBalloon_audio.vhd`, `ne555v.vhd` (clock divider), `samples.vhd`, `bram.vhd`
  (`altsyncram`), `cpu/` (T80as).
- Line endings: CRLF in `rtl/`, except `cpu/T80as.vhd` (LF). LF in `README.txt`,
  `.gitignore`.
- License: no `LICENSE` file, no license text in the core files. T80: BSD-style.
- Set: `crbaloon` only. Romset in `ROMDIR` complete, 8 of 8 CRCs as the MRA.

## 2. Survey (agent reading and MAME 0.285, 2026-12-23)

### Clocks

One PLL clock of 9.987 MHz (`CLK`). Other clocks are made in logic:

| Clock                    | Source                     | Used by                       |
|--------------------------|----------------------------|-------------------------------|
| `PIX_CLK` 4.9935 MHz     | divider bit 0              | video, collision              |
| `CPU_CLK` 2.49675 MHz    | divider bit 1              | T80as (both edges), I/O ports |
| `WAVE_CLK` 22.05 kHz     | `NE555V`, falling `CLK`    | samples, laugh, output sum    |
| `AUDIO_CLK` 48 kHz pulse | `NE555V`, falling `CLK`    | enable, and clock of `left4J` |
| `W_4J_L_OUT` 4488 Hz     | `NE555V` from `AUDIO_CLK`  | laugh sweep                   |
| `hcnt(5)`, `W_2CD_LDn`   | video counter, tone reload | tone generator                |

The project rule requires clock enables in place of these clocks.

### Memory

| Memory               | Size     | Tiles (RAMB36) |
|----------------------|----------|----------------|
| Program ROM          | 16 KB    | 4              |
| Characters, sprites  | 2 x 2 KB | 1              |
| Work, video, colour  | 2.5 KB   | 1.5            |
| Samples, 35135 x 16  | 70 KB    | 17 to 18       |

Estimate: 24 to 25 tiles plus 2 to 4 for the shell, of 50.

### Video

- 320 x 264 at 4.9935 MHz: 15.60 kHz, 59.11 Hz (MAME: 262 lines, 59.56 Hz). 256 x 224
  visible, vertical game, 16 colours.
- Orientation, compared with the MAME native raster of the title screen (video RAM drawn
  with the core's formula): 20 of 57344 pixels differ when rotated by 180 degrees (the
  balloon, not drawn in the comparison), 15606 otherwise. MAME `rotate=90` has the top on
  the left, so the core has the top on the right.
- The core's flip input turns the background only, not the balloon. The collision
  register holds the last hit in beam order. A reversed scan inside the core would change
  the reported position.

### Inputs and outputs

- One joystick (8-way), no button, coin, start 1 and 2. Second player: cocktail only.
- 8 DIP switches: test, cabinet, lives (2), bonus life, coinage (3). MRA default 0x87,
  equal to the MAME defaults.
- Sound: signed 16 bit. Tone generator, laugh, three samples from a cabinet. Tone and
  laugh together reach 38400, above the 32767 of the signed output: the sum wraps in the
  upstream core. Whether the game plays both at once is not known.

## 3. Plan

Decisions (proposed, agent; approved, user, 2026-12-23, with E option 1, frame buffer):

- A. Set: `crbaloon`.
- B. Clocks: one MMCM, VCO 968.75 MHz (D 2, M 19.375): 9.98711 MHz (O1 97) for the core,
  19.9742 MHz (O0 48.5) for shell and scan doubler, which needs 4 x the pixel rate
  (corrected during the implementation, first proposal 39.9485 MHz). +0.001 % to the PLL
  value.
- C. Clock enables (refactor): all clocks made in logic become enables on `CLK`, in
  `DERIVED` copies of `CrazyBalloon.vhd`, `CrazyBalloon_video.vhd`,
  `CrazyBalloon_audio.vhd`, `ne555v.vhd` and `T80as.vhd` (rising and falling enable). As
  Exerion 3d. The upstream files stay unchanged.
- D. Memory: `bram.vhd` as a `DERIVED` copy with ROM contents from `make roms`.
  `samples.vhd` is replaced by `samples_vivado.vhd`: a table of 35135 VHDL constants is
  slow in Vivado (DK Jr), `make roms` writes it as two files.
- E. Orientation, one of:
  1. Frame buffer in the wrapper, top on the left as the other vertical ports, sw11 up =
     top on the right. Two buffers of 256 x 224 x 4 bits, 14 to 16 tiles, picture one
     frame late. Total 40 to 45 of 50 tiles. The core and its collision logic stay as is.
  2. Core raster, top on the right, as Sinistar, Playball and Colony 7. No added block
     RAM. sw11 unused.
  Recommended: 1, for the common orientation (`../../shell/SPEC.md` section 17).
- F. Inputs: shell standard for directions, coin, start. Player 1 and 2 directions both
  from the one joystick. sw(7:0) = DIP switches, default 0x87 with all switches down.
- G. Sound: `AUDIO_SIGNED => true`. The possible wrap of the sum stays as upstream unless
  heard on hardware.
- H. Checks: `make roms`, `elab`, `audit`, `diffs`, `check`. xsim: the derived core
  against the upstream core (as Exerion), and the picture against MAME. Build and
  hardware test by the user.

## 3a. Base port (2026-12-24)

Files, in `basys3/crazyballoon_basys3.srcs/sources_1/new/`:

| File                            | Content                                             |
|---------------------------------|-----------------------------------------------------|
| `crazyballoon_basys3.vhd`       | wrapper                                             |
| `CrazyBalloon_vivado.vhd`       | copy: enables for CPU, I/O registers, tone          |
| `CrazyBalloon_video_vivado.vhd` | copy: pixel enable, balloon address (below)         |
| `CrazyBalloon_audio_vivado.vhd` | copy: enables for all sound clocks                  |
| `ne555v_vivado.vhd`             | copy: rising edge, enable input, `rise` output      |
| `T80as_vivado.vhd`              | copy: `CEN_P`, `CEN_N` for the two CPU clock edges  |
| `bram_vivado.vhd`               | copy: inferred RAM, ROM from `rom_mem.v`            |
| `samples_vivado.vhd`            | new: samples, ROMs of 32768 and 4096 words          |
| `frame_flip.vhd`                | new: two frame buffers, sw11 up = order of the core |

- `PIX_CLK` and `CPU_CLK` stay as ports, used as levels: the enables follow from the two
  bits of the clock divider. Processes run at the same `CLK` edge as upstream. Sound
  clocks of `NE555V` (falling `CLK` edge upstream): half a clock later.
- Balloon address: upstream tests `H_OFF` for -1. `H_OFF` comes from an unsigned 8-bit
  difference (0 to 255), so by the VHDL standard the branch is never taken and xsim shows
  no balloon. Copy: 255. That the MiSTer build works because Quartus compares 8 bits is an
  assumption, not checked.
- `O_VSYNC` is active low, `O_HSYNC` active high: inverted in the wrapper for the shell
  (found in the top-level simulation).

Checks (agent):

- `make roms`, `elab`, `audit` (no finding), `diffs`, `check`: passed.
- `sim/run.sh`, complete core against the upstream core, 170 frames, coin and start: 0
  differences in 28861204 clocks, video and sound. Reference with ROMs through the
  download port, device with the `.mem` files.
- `TB=unit sim/run.sh`, video and audio modules with random registers, 20 frames: 0
  differences in 3210241 clocks. Balloon: 106 lit pixels, shape as the ROM.
- Frames of that run after `frame_flip` against the MAME native raster (top on the left):
  14 of 15 frames equal to a MAME frame in all 57344 pixels. Frame 20, during the
  start-up screen fill, has no equal frame (854 pixels differ from the closest).
- Top level, VGA pins: 31.21 kHz, 528 lines, 59.11 Hz, `hsync` low 1.40 us, `vsync` low
  192 us, picture 512 samples wide.
- Not simulated: a complete game (about 25 min for the first balloon), DIP switches,
  player 2, sw11 up. Balloon position not compared with MAME.
- Build 1 (user, 2026-12-24): WNS 39.266 ns, WHS 0.046 ns, 2074 LUT, 41.5 of 50 block RAM
  tiles.
- Hardware (user, 2026-12-24): "works on hardware". Orientation, sounds, DIP switches,
  player 2 and sw11 not reported one by one.

## 4. Status

| Date       | Step                       | Result                   |
|------------|----------------------------|--------------------------|
| 2026-12-23 | clone, branch, archive pin | `7ea1d45`                |
| 2026-12-23 | survey, plan               | approved (user), E1      |
| 2026-12-24 | base port                  | elab, check, xsim: 3a    |
| 2026-12-24 | build 1, hardware (user)   | pass                     |
