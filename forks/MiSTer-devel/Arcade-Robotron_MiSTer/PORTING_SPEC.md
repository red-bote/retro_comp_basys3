# Robotron (MiSTer, Williams 2nd generation) Basys 3 port: porting specification

Status: base port (section 3a), `make elab` and `make check` passed. Build and hardware
test by the user. Assumptions of section 3 to be confirmed by the user (user,
2026-11-19: proceed on reasonable assumptions, revisit later. 2026-11-20: Robotron
skipped, the other games with Joust the default).

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Robotron_MiSTer>               |
| Commit     | `a83916f9c054ff7c1e9dc9746cc2a1b2bebe69cf` (2026-10-07)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Robotron.sv` is the MiSTer `emu`         |
| Romsets    | 9 MRAs (section 2)                                                     |

## 2. Survey (2026-11-19, user clone)

- Core: Williams 2nd generation board (blitter), VHDL and Verilog. Top
  `rtl/williams_soc.vhd`, main CPU `mc6809is.v`, sound board
  `williams_sound_board.vhd` (`cpu68.vhd`, 6802), CVSD speech `hc55564.vhd`, ROMs
  `williams_rom.vhd`, RAM `williams_ram.vhd` (video RAM 2 x 64K x 4 `gen_ram`, CMOS
  1 KB `dpram`), blitter `sc1.vhd`. `williams_rom` and `williams_ram` are instantiated
  in the MiSTer top, not in the soc. `dpram.vhd` equals the Defender upstream file.
- Clocking: MiSTer PLL, `clk_sys` 12 MHz, `clk_vid` 48 MHz (MiSTer video path only).
  The CPU and video use clock enables. No logic-made clocks. Pixel rate 6 MHz
  (`ce_pix` = every second `clk_sys`).
- Video: 3/3/2 colour, syncs active low. The MiSTer top makes HBlank and VBlank from
  pixel and line counters (pixel counter from the end of HS, HBlank at pixel 336 to 40,
  VBlank at line 254 to 14).
- Games: one core, game selected at run time by the MRA mod byte (`mod`, index 1):
  0 Robotron, 1 Joust, 2 Splat!, 3 Bubbles, 4 Stargate, 5 Alien Arena, 6 Sinistar,
  7 Playball, 8/9 Blaster. Per-game input mapping in `Arcade-Robotron.sv`.
- ROM loading: at run time (`dl_addr` 25-bit). Download decode:

| Image           | Contents                    | Instance                    |
|-----------------|-----------------------------|-----------------------------|
| 0x00000-0x0BFFF | program, 12 x 4 KB          | `low_rom` (17), `fixed_rom` |
| 0x0C000-0x0CFFF | sound program               | `snd_rom`, `snd_rom_r` (12) |
| 0x0D000-0x0D3FF | CMOS defaults (MRA inline)  | CMOS `dpram` (10)           |
| 0x0D400-0x0D7FF | `decoder.4`, `decoder.6`    | video address decoders (9)  |
| 0x0E000-0x11FFF | speech (Sinistar, Playball) | `spch_rom` (14)             |
| 0x12000-0x127FF | blitter remap (Blaster)     | `sc1` remap (11, 4-bit)     |
| 0x20000-0x4FFFF | banked program (Blaster)    | `low_rom`, `high_rom` (16)  |

- Block RAM as upstream: `low_rom` 128 KB, `high_rom` 64 KB, `fixed_rom` 32 KB, video
  RAM 64 KB, speech 16 KB, two sound ROMs: about 310 KB, above the 225 KB of the
  xc7a35t. `fixed_rom`, `high_rom`, the remap and `snd_rom_r` serve Blaster only. A
  non-Blaster game reads `low_rom` at 0x0000-0xBFFF only (fixed address map).
- Inputs: Robotron and Splat! use two 4-way sticks per player (move, fire direction).
  Joust (2-way, flap), Bubbles (8-way), Alien Arena (8-way, 2 buttons), Sinistar
  (49-way analog, fire, bomb), Playball (left/right, start buttons as game buttons),
  Stargate (6 buttons, MiSTer mode with the ship facing `sg_state` as Defender).
- DIP switches: none in the MRAs (default 00). Auto up and advance on `SW` bits 0, 1.
- Audio: 8-bit sound board DAC, 16-bit CVSD speech. The MiSTer top filters both (boxcar,
  high-pass, speech 2nd-order low-pass) in `Arcade-Robotron.sv` and `williams_audio.vhd`.
- `hc55564.vhd` indexes the result of a type conversion (Vivado VRFC 10-435, also with
  `--2008`, Quartus accepts it).
- Local romsets (`~/roms`): all nine MRAs present (joust, robotron, bubbles, splat,
  stargate, alienar/alienaru, sinistar, playball, blaster). The survey of 2026-11-19
  reported splat and stargate missing: wrong, corrected 2026-11-20.

## 3. Plan and assumptions

Assumptions (user to confirm):

- A. One game per bitstream (`SET`), as Pac-Man. Games: joust (default), bubbles,
  stargate, alienar, sinistar, playball.
- B. Not supported: Robotron and Splat! (second stick for the fire direction, user
  2026-11-20: skip), Blaster (its ROMs, about 288 KB with the video RAM, do not fit).
- C. Block RAM: memories sized per game at build time (`rom_depth`, `rom_ram` from the
  generated package) in the Vivado `dpram` copy: `low_rom` held at 48 KB, memories a
  game does not read left out (length 0). No derived `williams_rom` (the plan of
  2026-11-19): the per-game sizing in `dpram_vivado.vhd` covers it without one.
- D. CMOS defaults from the MRA inline part (0x0D000), as initial contents of the CMOS
  RAM, as the Defender port. No save.
- E. Clocks as Burger Time: MMCM 12 MHz core clock, 24 MHz scan doubler clock (4 x the
  6 MHz pixel rate).
- F. Inputs: the shell stick and buttons A (Left Ctrl) and B (X), CX78+ pad on JXADC
  with sw12 as the Defender port. Player 2 of Joust and Alien Arena not connected.
  Stargate: thrust and reverse from the ship facing, B with up/down hyperspace/smart
  bomb, B alone inviso. Sinistar: digital stick on the 49-way inputs (MiSTer `dmx`,
  `dmy`). Auto up F1, advance F2.
- G. Audio: sound board DAC, plus the upper 8 bits of the speech for the games with
  speech (Sinistar, Playball), unfiltered. The MiSTer filters left out.
- H. Vertical games (Sinistar, Playball) shown sideways (no rotation). Top at the
  right (ccw), the other shell ports at the left. No change at first (user,
  2026-11-26). Core flip for the display fetch: section 3c (user, 2026-11-30).

## 3a. Base port

- `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, `CLK_MHZ=12`, `CLK2_MHZ=24`
  (MMCM settings of Burger Time), `DERIVED=dpram.vhd:dpram_vivado.vhd`,
  `NEW_SRCS="rom_mem.v ram_mem.v"`, `B3_SHELL=1`.
- Core patch `williams_rom_init`: generic `ROM_INIT` (default false) on
  `williams_soc`, `williams_cpu`, `sc1`, `williams_rom`, `williams_ram`, `rom_file`
  names `williams_prog/fixed/high/snd/snd_r/spch/cmos/dec4/dec6/remap` on the dpram
  instances, `init_file` declared in `dpram.vhd` (unused).
- Core patch `hc55564_conversion_index`: intermediate variable for the indexed type
  conversion (same result).
- `dpram_vivado.vhd`: `init_file` with `rom_ram`: `ram_mem.v` (CMOS). With
  `rom_depth` > 0: `rom_mem.v`, XPM above 4 KB (port a read, fast synthesis), inferred
  otherwise. With `rom_depth` = 0: no memory, outputs 0.
- `make roms` (`basys3/tools/make_robotron_roms.sh`, `.py`): MRA of `SET`, download
  image routed through a model of the core's download decode, coverage checked for the
  range each memory holds. Package `robotron_roms_pkg`: `WILLIAMS_GAME`, `HAS_SPEECH`,
  `rom_depth`, `rom_ram`. Zips from every `zip=` of the MRA (Playball takes the
  decoders from robotron.zip).
- Wrapper `robotron_basys3.vhd`: MMCM (12, 24 MHz), soc, `williams_rom`,
  `williams_ram` (inverted clock as the MiSTer top), input mapping per game (case on
  `WILLIAMS_GAME`), blanking counters as the MiSTer top, CX78+ pad, shell
  (`AUDIO_BITS => 9`, `clk_vid` 24 MHz, syncs active low, `LED_EXT`).
- XDC: the Defender port XDC (JXADC 7 pins). `.xpr` derived from the Burger Time
  project (shell imports, core sources, the ten ROM files and the package).
  `mc6809is.v` has file type SystemVerilog in the `.xpr` (`SFType="SVerilog"`): it
  declares registers in unnamed `begin` blocks (Synth 8-1873 as Verilog). No core
  patch. `make elab` compiles all Verilog with `-sv` and did not show it.
- Fork files as the Pengo port (`Makefile` with `SET` as Pac-Man, `.gitignore`,
  `LICENSE`, `build.tcl`, `basys3/README.md`, `README.md` section).
- Checks: `make roms` for the six games (Joust files equal the zip parts: program,
  sound, decoders), `make elab` (Joust, no warnings), `make check` passed.

Block RAM estimate (36 Kb blocks): video RAM 16, program 16 (XPM, next power of two),
sound ROM 1, CMOS, decoders and sound RAM about 2, speech 4 (Sinistar, Playball):
about 35 to 39 of 50. Joust build: 36 tiles. Critical warning Opt 31-430 on
`shell/stick_meta_reg[4]` (JXADC(4) driven for the CX78+ pad), as Defender.

## 3b. Blank alignment (2026-11-24, forks/shell/SPEC.md section 14)

- Static review and one-line xsim: the top's hblank (upstream copy, `pcnt` from
  the hsync edge) changes on odd `clock_12` edges, RGB on even ones. The scan doubler
  keeps the even `pcnt` sample, upstream `arcade_video` the odd one. The 296-pixel
  window is 1 pixel right of upstream. The core blanks 300 pixels internally, so no
  stale pixel is shown.
- Not visible on hardware (user). No change. Candidate fix: video_r/g/b delayed 1
  `clock_12` in the top (an hblank delay does not move the window).
- Playball (user, 2026-11-24): compared with MAME, about 2 more lines at the top and
  about 5 fewer at the bottom (5-line diamond rows counted).
  - xsim (3 frames, video_address at each vblank edge): vblank falls at line 6
    column 60 and rises at line 246 column 60 (in hblank). Shown: lines 7 to 246,
    240 lines, equal to MAME `williams_base` `set_raw(MASTER_CLOCK*2/3, 512, 6, 298,
    260, 7, 247)`. Vsync: lines 248 to 251 (`video_address(13 downto 8) = 111110`).
  - MAME `playball`: `set_visarea(6, 298-1, 8, 240-1)`, lines 8 to 239, ROT270
    (`src/mame/williams/williams.cpp`, master 2026-11-24).
  - The port does not lose bottom lines against these figures. Open: orientation of
    the comparison (MAME rotates the picture 270 degrees, the port shows it unrotated:
    MAME rows are raster columns), MAME version. No change.
  - User (2026-11-25): top and bottom refer to a landscape monitor, scanlines
    horizontal.
  - 31 kHz frame from the core timing, doubled (derived from the HDL, not measured):
    active 480, front porch 2, vsync 8, back porch 30, total 520 lines. VGA 640x480:
    10, 2, 33, total 525. Sync start to first active line: 38 against 35. A monitor
    that places a 480-line window 35 lines after sync start shows 3 black lines at
    the top and drops the last 3 (1.5 core lines). Hypothesis, not confirmed.
  - User (2026-11-25), MAME `-norotate`, 5-line diamond rows: MAME top about 4.5
    rows, bottom 3 to 3.5 rows. Port on the Dell, 31 kHz: top 5 rows, bottom 2 rows
    and 3 lines. Port against MAME: about +2.5 lines at the top, -2 to -4.5 at the
    bottom, total visible about equal. Expected from the line windows (7-246 against
    8-239): +1 and +7, total +8. Open: the Dell drops lines, or MAME line numbers
    differ from the core counter.
  - Original hardware: `williams_cpu.vhd` blanks horizontally only. The vertical
    window (lines 7-246) is the MiSTer top's choice (`Arcade-Robotron.sv`, `lcnt`
    14/254), equal to the MAME default. MAME is not a reference here (user).
  - Test (user, 2026-11-25): shell option FRAME (forks/shell/SPEC.md section 15).
    Port top generic `FRAME`, `build.tcl` in the Scramble form (generic list
    argument), Makefile `FRAME=1` (bitstream `_frame`), README. xsim
    (`~/tmp/blank_skew/tb_frame.v`, 3 frames): 240 displayed lines, 296 samples
    each. First and last line all marked, other lines marked at samples 65 and 360
    (first and last displayed) only. Frame 1 after start: last line not marked (no
    previous count).

## 3c. Display flip for Sinistar and Playball (user, 2026-11-30)

Goal: top of the picture at the left, as the other vertical games on the shell (shell
SPEC section 17). The core has no flip. The game flip bit (`screen_control`, cocktail
player 2) switches both decoder PROMs: `decoder.6` (video line) and `decoder.4` (CPU
address). It changes the CPU memory map, so it is not usable as a display flip.

Display fetch (`williams_cpu.vhd`): per 1 MHz step, three reads at clock_12 phases 0,
4, 8 (banks 00, 01, 10), address = bank, `video_prom_address` (line, `decoder.6`),
`video_address(5 downto 0)` (column). Each byte: two pixels, high nibble first.
`decoder.6` (CRC 83faf25e, all sets): screen_control 0: line i to i - 1, 1: i to
254 - i. Visible lines 7-246 map onto themselves in both halves. Visible columns:
bank 00 3-51, bank 01 3-50, bank 10 2-50.

Change (core patch `williams_flip`, new input `flip`, default 0: MiSTer unchanged):

- Line: `decoder.6` input bit 8 = `screen_control xor flip` (mirrored line from the
  PROM).
- Column: 53 - column, bank order 10, 01, 00, nibbles swapped. Visible window maps
  onto itself (bank 10 column 2 to bank 00 column 51).
- Not changed: video counter, syncs, blanking, interrupts, CPU and blitter access,
  `video_visible` (screen position). Blaster paths (line 0 and 7 background, erase
  behind) not reviewed with flip: the top sets flip only for Sinistar and Playball.
- `williams_soc.vhd`: `flip` passed through. Top: flip = 1 for MOD_SINISTAR,
  MOD_PLAYBALL (constant, as Colony 7). No switch (sw11 is auto up).
- Verification: xsim (`~/tmp/blank_skew/tb_flip.v`, `run_flip.sh`, `cmp_flip.py`),
  Playball, video RAM seeded with an address pattern (simulation copy of
  `gen_ram.vhd`), one frame with flip forced 0 and 1. Byte per screen position (line,
  column, bank slot) compared with the mirrored position of the other run, nibbles
  swapped: 35040 visible positions, 34847 match. The 193 others: memory columns 3-4
  only, one side 00 in each case (98 and 95). Probable cause, not confirmed: the game
  writes there during the frame, and the two runs read the position at different
  times. Confirmation (simulation with video RAM writes logged): backlog (user,
  2026-12-04). Hardware: Sinistar, Playball pass, top on the left (user, 2026-11-30).
  Playball flip removed on 2026-12-03 (object dropout, section 3f).

## 3d. CX40 fire pin 7 IOBUF (user, 2026-12-02)

- Finding (Xevious `PORTING_SPEC.md` section 3c): JXADC 4 as an inferred tristate
  ('1' with sw12 up, else 'Z'), read by the wrapper (`pad_meta`) and by the shell,
  left the shell's `stick_meta_reg[4]` without a driver (critical warning Opt
  31-430). The wrapper reads pin 7 itself (`pad_s(0)`), so the fire worked. The
  shell's pin 7 input was undriven.
- Fix as Xevious: explicit IOBUF (`jxadc4_buf`, unisim), `jxadc4_in` feeds the shell
  (`stick_in`) and `pad_meta`.
- `make elab`, `make diffs`, `make check` passed. Build and hardware test by the user
  (CX40 fire with sw12 down, CX78 buttons with sw12 up).

## 3e. Audio level -6 dB (user, 2026-12-03)

- Finding (`docs/audio-levels.md`): the games without speech sent `audio & '0'`, the
  8-bit sound board DAC doubled, to the 9-bit shell DAC. Louder than the other ports
  on hardware (user). The speech games (Sinistar, Playball) send `'0' & audio` plus
  the speech.
- Change: `'0' & audio` in all games without speech, the same sound board level as
  the speech games. `make elab`, `make diffs`, `make check` passed. Build and
  listening test by the user.

## 3f. Playball ball dropout, flip removed (user, 2026-12-03)

- Symptom (user, hardware, 2026-12-03 build): the big ball disappears and reappears
  as it crosses some screen areas. Sinistar: not seen. Not seen in the 2026-11-30
  Playball test (user, "pretty sure").
- Timing: the last project run (Sinistar) meets timing, WNS 26.4 ns. No core
  change after 2026-11-30 in the video or blitter path (IOBUF, `rom_mem`, audio,
  shell only).
- `robotron_basys3_playball_frame.bit` (2026-11-25, before the flip): no dropout
  (user). Playball with flip forced 0: no dropout (user). Cause: the flip of
  section 3c.
- Mechanism: with flip the display reads line 254 - i while the beam is at line i.
  The video counter ($CB00) and the interrupts (`irq_4ms` = line bit 5,
  `count_240` = line >= 240) still report line i. Williams games erase and redraw
  objects in video RAM away from the beam, so the reversed scan catches objects
  between erase and redraw. The 193 differing positions of the section 3c xsim fit
  this.
- MAME trace (0.242, Lua taps, `~/tmp/playball_trace/trace.lua`, 60 s attract,
  92018 blits after start-up): blit start (`$CA00`) beam line against the
  destination top line y. Per 16-line bin of (y - beam) mod 256: 0-15: 249, 240-255:
  54, 224-239: 1801, the others 3400 to 11800. The game draws ahead of and behind
  the beam (beam 0-63: lines 96-255, beam 128-159: lines 0-127) and keeps the top
  line about 16 lines clear of it.
- Candidates:
  - A, half-frame shift of the CPU line: dropped before a build. The game times its
    redraws per 64-line band, so the band order stays reversed inside each half.
  - A', CPU line = 238 - line for $CB00, `irq_4ms`, `count_240` (core input
    `beam_rev`, Playball only, worktree build): elab passed. Hardware (user,
    2026-12-03): blinking and artifacts, in other places. Removed.
  - B, frame buffer (core fetch unflipped, read mirrored): about 5 BRAM36 for a
    half frame (objects crossing the middle line can show twice or not at all for
    one frame), about 9 or more for a whole frame. BRAM in use: 40 of 50 tiles
    (Sinistar run). Not done.
  - C, no flip for Playball: chosen (user, 2026-12-03).
- Change: top `flip` = 1 for Sinistar only. Playball shows the top on the right, as
  MiSTer with rotation off ("Horz" or direct video: `screen_rotate` not used, the
  core has no flip option). Core patch `williams_flip` unchanged (Sinistar).
  README: core change bullet, flip for Sinistar only. "Video and audio" bullet:
  Playball top on the right. `make diffs`, `make check`, `make elab` passed.
- Open: Sinistar keeps the flip. A redraw race there was not seen in play (user),
  and was not checked with a trace. Closed by section 3g.

## 3g. Sinistar artifacts, display flip removed (user, 2026-12-07)

- Symptom (user, hardware): artifacts in Sinistar with the flip of section 3c.
- Test build, flip forced 0 for all games: no artifacts (user, 2026-12-07). Cause:
  the flip, the same mechanism as section 3f.
- Decision (user, 2026-12-07): no display flip in the Robotron fork. Sinistar and
  Playball show the top on the right, as MiSTer with rotation off. Same decision
  for Colony 7 (Defender `PORTING_SPEC.md` section 3g).
- Refactoring (org rule, user choice 2026-12-07): the flip has no user, so it is
  removed rather than tied to 0. Core patch `williams_flip` deleted,
  `williams_cpu.vhd` and `williams_soc.vhd` back to upstream (patch reversed).
  Top: signal `flip`, its assignment and port map entry removed, header and comment
  updated. README: core change bullet and the vertical game text updated. A later
  frame buffer (section 3f, option B) mirrors the unflipped core output and does
  not need the core flip.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-19 | survey, plan (sections 2-3)  | assumptions A-F open         |
| 2026-11-20 | base port (3a)               | elab, check, build by user   |
| 2026-11-20 | build (user)                 | Synth 8-1873 in mc6809is.v   |
| 2026-11-20 | mc6809is.v as SystemVerilog  | check, build by user         |
| 2026-11-20 | build joust, stargate (user) | pass, WNS 27.904, WHS 0.049  |
| 2026-11-20 | LICENSE upstream list        | fixed (Kangaroo text)        |
| 2026-11-24 | blank alignment (3b)         | 1 px right of upstream, no   |
|            |                              | change (user)                |
| 2026-11-24 | coin door as Defender: btnD  | elab, check passed, build by |
|            | advance, sw11 auto up, F1    | user                         |
|            | toggle (was pulse), shell    |                              |
|            | import updated               |                              |
| 2026-11-24 | Playball vertical window     | xsim: lines 7-246 (MAME      |
|            |                              | default), no change, open    |
| 2026-11-25 | FRAME option (shell, top,    | elab (both), xsim pass,      |
|            | build.tcl, Makefile, README) | diffs, check passed, build   |
|            |                              | by user                      |
| 2026-11-25 | Playball FRAME build (user)  | outline complete (Sylvania), |
|            |                              | 1907FPT: left edge lost, no  |
|            |                              | change, Playball window      |
|            |                              | closed                       |
| 2026-11-30 | display flip (3c): core      | xsim 34847 of 35040 match    |
|            | patch williams_flip, top,    | (rest: columns 3-4, see 3c), |
|            | README                       | check, elab passed, build by |
|            |                              | user                         |
| 2026-11-30 | Sinistar, Playball hardware  | pass (user), top on the left |
| 2026-12-02 | CX40 fire pin 7 IOBUF        | elab, check passed, build by |
|            |                              | user                         |
| 2026-12-02 | IOBUF build, hardware        | pass (user)                  |
| 2026-12-03 | audio -6 dB without speech   | elab, check passed, build by |
|            | (3e)                         | user                         |
| 2026-12-03 | audio -6 dB, hardware        | pass (user)                  |
| 2026-12-03 | Playball dropout (user)      | cause: flip (3f), fix A'     |
|            |                              | failed, flip removed (C)     |
| 2026-12-03 | Playball no flip, F5 FRAME,  | pass (user), top on the      |
|            | F6/F7 volume, hardware       | right                        |
| 2026-12-07 | Sinistar artifacts (user),   | cause: flip (3g), flip and   |
|            | no-flip test build           | core patch removed, diffs,   |
|            |                              | check passed                 |
