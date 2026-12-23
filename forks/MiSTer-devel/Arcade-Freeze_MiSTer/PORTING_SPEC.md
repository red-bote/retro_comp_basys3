# Freeze Basys 3 port: porting specification

Status: base port (section 3a), hardware pass, all three sets
(user, 2026-12-23).
Selected outside the shortlist of `../SURVEY.md` 7.3 (user, 2026-12-23: "start the
Freeze port", from the agent's effort ranking of the unported class A cores).

## 1. Upstream

- `MiSTer-devel/Arcade-Freeze_MiSTer`, HEAD `5ce17bdcef2143894f43ef1e6b588f688a9a4d38`
  (2026-08-09). Fork tree `MiSTer-devel/Arcade-Freeze_MiSTer`, branch
  `Port-to-Basys-3`.
- Core: Pierco (Pierre Cornier), Verilog: `core.v`, `decode.v`, `mcpu/`, `scpu/`,
  `video/`, `fw/` (`ram.v`, `dpram.v`, `clk_en.v`, `hvgen.v`), two TV80 (`tv80s`), one
  JT49. Same author and helper modules as Mr. Jong (template of this plan).
- CRLF: MiSTer top, `pll.v`, `pll_0002.v`, `fw/ram.v`, `fw/dpram.v`, `fw/hvgen.v`,
  `fw/rising_edge.v`, `fw/falling_edge.v`, `mcpu/decrypt.v`, `video/video.v`.
- License: `LICENSE` GPL-2.0; TV80 and JT49 headers.
- Upstream `Readme.md` TODO: "Some of the H/V switches are not working" (the CPU
  always clears the flip register), "Cocktail mode works on Jack", "HS/VS timings are
  certainly wrong".

| Set        | Machine              | Index 1 | Romset in `ROMDIR`           |
|------------|----------------------|---------|------------------------------|
| `freeze`   | Freeze               | 0       | complete, 13 CRCs match      |
| `jack`     | Jack the Giantkiller | 1       | complete, 13 CRCs match      |
| `zzyzzyxx` | Zzyzzyxx             | 2       | missing                      |
| `sucasino` | Super Casino         | 3       | missing                      |
| `tripool`  | Tri-Pool             | 4       | complete, 10 CRCs match (added by the user, 2026-12-23) |

## 2. Survey (agent reading, 2026-12-23)

### Clocks

One PLL output, `clk_sys` 48 MHz. All core logic on `posedge clk_sys` with clock
enables: no logic-made clock, no clock-enable refactor.

| Source             | Upstream             | Rate              | MAME 0.285 (`-listxml`) |
|--------------------|----------------------|-------------------|-------------------------|
| main, sound CPU    | `clk_en #(15)`       | 48 / 16 = 3 MHz   | 3 MHz                   |
| AY                 | same, `sel` 0 (/2)   | 1.5 MHz           | 1.5 MHz                 |
| pixel              | `clk_en #(7)`        | 48 / 8 = 6 MHz    | 6 MHz                   |
| sound timer (IOB)  | `clk_en #(512)`      | 48 / 513 = 93.6 kHz | not in `-listxml`     |

The timer rate is the same for all sets; upstream comment "512 seems not fast enough".
Not compared with a reference. Kept as upstream.

### Memory

Image (index 0, 0xE000 bytes):

| Range         | Instance                               | Size  | Tiles |
|---------------|----------------------------------------|-------|-------|
| 0x0000-0x3FFF | `mcpu_rom1` `ram #(14,8)`              | 16 KB | 4     |
| 0x4000-0x7FFF | `mcpu_rom2` `ram #(14,8)` (CPU 0xC000) | 16 KB | 4     |
| 0x8000-0x9FFF | `scpu_rom` `ram #(13,8)`               | 8 KB  | 2     |
| 0xA000-0xBFFF | `gfx_rom1` `dpram #(13,8)`, 2 ports    | 8 KB  | 2     |
| 0xC000-0xDFFF | `gfx_rom2` `dpram #(13,8)`, 2 ports    | 8 KB  | 2     |

- RAMs: `mcpu_ram`, `scpu_ram` 8 KB each (4 tiles), `vram`, `cram` 1 KB each (1 tile),
  palette and four sprite RAMs 32 x 8 (LUT or half tiles).
- Estimate: 19 tiles, plus up to 2.5 for the small RAMs and 2-4 for the shell, of 50.
- Sprite line buffer `sb` (512 x 5, `video.v`): two writes at different addresses in
  exclusive branches and one registered read. If Vivado does not infer a RAM: 2560
  flip-flops plus multiplexers. Fits, to check in the first build log.
- Encryption input of `decrypt` tied to 0 upstream.

### Video

- 384 x 264 at 6 MHz: 15.625 kHz, 59.19 Hz, visible 256 x 224. `hs`, `vs` active low,
  `hb`, `vb` active high. Colour 3-3-2.
- MAME rotates the machine by 90 degrees; the MiSTer top rotates the core picture
  counter-clockwise. The core therefore scans rotated by 180 degrees against MAME.
  Expected on the Basys 3 without a change: top on the right (`shell/SPEC.md` 17.1).

### Inputs (active high)

- Port bits by the MAME driver (field dump, MAME 0.285). The MiSTer top's names (MRA
  buttons, `CONF_STR`) do not match them:

| Port | `freeze`                   | `jack`                     | `tripool`                  |
|------|----------------------------|----------------------------|----------------------------|
| `p0` | 5 coin, 1 start 2, 0 start 1 | 6 coin 1, 5 coin 2, 1 start 2, 0 start 1 | as `jack`; 4, 3, 2 = game C, B, A |
| `p1` | 1 left, 0 right            | 3-0 left, right, down, up; 7-4 player 2 | as `jack`     |
| `p2` | 1 button 1, 0 button 2     | 1 button 2, 0 button 1     | 4-0 shot left, right, down, up, center |
| `p3` | unused                     | player 2 buttons as `p2`   | player 2 buttons as `p2`   |

- `p3` is undriven in the MiSTer top.
- `p1` bits 3-0 (player 1), 7-4 (player 2): `freeze` up, down, left, right; `jack`
  left, right, down, up.
- MAME: two buttons for both sets (the MRAs give `num_buttons` 1).
- DIP, MRA default 00: `freeze` DSW1; `jack` DSW1, and DSW2 bit 0 cabinet (0
  cocktail), bits 5-7 service, invulnerability, 255 lives. MAME default for the `jack`
  cabinet: 1 (upright).

### Unconnected inputs

`mcpu_nmi_n`, `scpu_nmi_n` are implicit, undriven nets. `tv80_core.v` resets
`Oldnmi_n` to 0 and needs a 1 to 0 edge: a constant level gives no NMI. No patch.

## 3. Plan

Decisions (proposed, agent; approved, user, 2026-12-23, with `tripool` added):

- A. Sets: `freeze` (default), `jack` and `tripool` (user, 2026-12-23). `zzyzzyxx` and
  `sucasino` are refused by the script (no romset).
- B. Clock: one MMCM, VCO 960 MHz (D 5, M 48): 48 MHz `clk_sys` (O0 20), 24 MHz scan
  doubler (O1 40, 4 x 6 MHz). As Mr. Jong, whose TV80 met timing at 48 MHz.
- C. ROM contents: core patch `freeze_rom_init`: parameter `INIT_FILE` (default empty)
  on `ram.v` and `dpram.v`, file names on the five instances. `dpram_vivado.v`
  (`DERIVED`) replaces the `altsyncram` file, same 2-clock latency.
- D. `TV80_REFRESH`: core patch `freeze_tv80_refresh`, `ifndef`/`define` in `tv80s.v`
  and `tv80_core.v`, independent of the compile order (as Mr. Jong decision G).
- E. Orientation: core patch `freeze_flip`: parameter `FLIP` (default 0, upstream) on
  `core.v` and `video.v` that inverts `vflip` and `hflip` together. The Basys 3 top
  sets 1: top on the left, as the other vertical tile and sprite ports. Uses the
  core's own cocktail flip path. The flip DIP is no alternative (upstream TODO).
  To check on hardware: sprite alignment in the flipped picture.
  Alternative: no patch, top on the right.
- F. Inputs: directions per set from a `GAME` constant of the `make roms` package;
  player 2 on the player 1 controls; button 1 on Left Ctrl and JXADC fire, button 2 on
  X; CX78+ on sw12 (left button 1, right button 2); coin A, start 1/2 as the shell
  standard; coin B and `p3` 0.
- G. Switches: sw0-sw7 = DSW1 bits 0-7 `xor` 00. DSW2: `freeze` 00; `jack`, `tripool` 01
  (upright, MAME default) against 00 (cocktail) in the MRA, because cocktail flips
  the picture for player 2. sw11: DSW2 bit 5, `jack` service mode. The two cheat
  DIPs are not mapped.
- H. Shell: `AUDIO_BITS => 10`, `AUDIO_SIGNED => false`, `SYS_MHZ => 48`, `LED_EXT` for
  the pad buttons; `hs`, `vs` polarity as the Mr. Jong top.
- I. Checks: `make roms` (both sets), `make elab`, `make audit`, `make diffs`,
  `make check`. `make quartus` not run (user rule, 2026-12-14). Build and hardware
  test by the user.

## 3a. Base port

- Core patches:
  - `freeze_rom_init` (C), `freeze_tv80_refresh` (D), `freeze_flip` (E).
  - `freeze_encryption_width`, not in the plan: `core.v` connects `1'b0` to the 8-bit
    port `encryption` of `decrypt`. In xsim bits 7-1 stay open, the `case` (no default)
    matches nothing, and the main CPU fetches unknown opcodes (bench below: 11518 in
    frame 1, 0 with `8'd0`). The treatment by Vivado synthesis was not tested. Quartus
    extends the constant with zeros: no change for MiSTer.
- `dpram_vivado.v`: Mr. Jong copy. XDC: Exerion copy (JXADC 7 pins). Wrapper
  `freeze_basys3.vhd`: Exerion CX78+ structure, one input `generate` per `GAME`.
- Inputs (F) follow the MAME bits of section 2, not the MiSTer top.
- `tripool` (agent choice; hardware pass, user, 2026-12-23): the shell keyboard has no keys for
  five shot buttons. Button 1 = center; with button 2 held the directions work the shot
  buttons up, down, left, right in place of the joystick. F1, F2, F3 = game A, B, C.
- Checks (2026-12-23): `make roms` (three sets), `make elab` (three sets; `freeze` again
  after the last core change; warnings: upstream port widths, unconnected
  `map_rom_addr`), `make audit` (no finding), `make diffs`, `make check` passed.
- Video check (scratch bench, not tracked): video, colour, palette and sprite RAM of
  MAME frame 300 loaded into the core, one frame rendered with `FLIP` 1, both CPUs in
  reset. All three sets: 0 of 57344 pixels differ from the MAME screen turned by 90
  degrees, top on the left. The `tripool` frame is a symmetric grid and does not show
  the orientation.
- Flip register: in MAME all three sets settle on "clear" (1500 frames traced), as
  assumed by decision E.
- CPU check: `sim/run.sh` (`freeze_tb.v`), 10 frames per set, inputs idle: no unknown
  opcode, both CPUs run, flip register "clear". Video RAM written by `freeze` and `jack`,
  not yet by `tripool`. Sound output not checked.
- Build (user, 2026-12-23, `freeze`, `metrics.csv`): WNS 4.370 ns, WHS 0.023 ns; 12480
  LUT (60 %), 4068 FF, 23 BRAM (46 %), 1 DSP. Vivado dissolves the line buffer `sb`
  into registers. No change needed for fit or timing.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-23 | clone, branch, archive pin   | `5ce17bd`                    |
| 2026-12-23 | survey, plan                 | approved (user), + `tripool` |
| 2026-12-23 | base port                    | elab, audit, check, xsim: 3a |
| 2026-12-23 | hardware test (user)         | pass, all three sets         |
