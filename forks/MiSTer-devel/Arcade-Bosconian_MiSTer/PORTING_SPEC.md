# Bosconian Basys 3 port: porting specification

Status: ported, hardware pass (user, 2026-12-15). Selected outside the
shortlist of `forks/MiSTer-devel/SURVEY.md` 7.3 (user, 2026-12-15): Namco Z80 x3 board
of the Galaga and Xevious ports.

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Bosconian_MiSTer>                |
| Commit     | `42e116b3b4e1309407c779cf925e36c87c2038de` (2025-12-09)                  |
| ZIP_SHA256 | from `make fetch`                                                        |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-Bosconian.sv` is the MiSTer `emu` top      |
| Romsets    | `bosco.zip` (MRA `Bosconian - Star Destroyer (new version).mra`, MAME    |
|            | 0.220; zips `bosco`, `boscomd`, `namco50`-`namco54`), one MRA            |
| License    | `LICENSE` GPL-2.0. `bosconian.vhd` header (Dar): educational use only,   |
|            | no redistribution of synthesized files with roms. `rtl/luts/*.vhd`       |
|            | (WoS derivative): no commercial use                                      |

## 2. Survey (2026-12-15, agent, clone `~/tmp/bosconian_survey`, master at `42e116b`)

- Core by Nolan Nicholson (video board from the Midway schematics), logic board
  adapted from Dar's Galaga, Namco customs by Wolfgang Scherr (05xx, 52xx hint) and
  Mike Johnson (07xx). VHDL, top entity `bosconian` (`rtl/bosconian.vhd`), video in
  `rtl/bosco_video_render.vhd`.
- Files shared with the Galaga port: `cpu/T80.vhd`, `cpu/T80se.vhd` identical;
  `dpram.vhd` identical to the Galaga upstream; `sound_lpf.vhd` identical; `gen_ram.vhd`,
  `sound_machine.vhd`, `mb88.vhd` differ (`mb88`: `ena_timer` input, 2-bit port
  select). New: `namco_06xx.vhd` (two instances), `namco/namco_03xx`, `_05xx`
  (starfield), `_07xx` (`C07_SYNCGEN`, also in the video), `rtl/luts/` (PROM tables
  2R, 4M, 6B, 7H as VHDL constants, upstream source).
- CPUs: three Z80 (T80se). Namco customs as MB88 CPUs on the romset programs: 51xx
  (I/O), two 50xx (score), 54xx (explosion sound, three `lpf` filters as Galaga),
  52xx (speech from three 4 KB voice ROMs). No sampled sound files: all sound data is
  in the romset.
- Clocking: one clock `clock_18` (MiSTer PLL 18.000 MHz), clock enables; `clock_18n =
  not clock_18` for the RAM and ROM read ports, the 06xx and the I/O process (both
  edges of one clock), as Galaga. `C07_SYNCGEN` uses `g_use_clk_en` or
  `falling_edge(clk)` and `wait until rising_edge(clk)` processes (synthesizable).
  No logic-made clocks found. MiSTer pixel enable 48 MHz / 8 = 6 MHz.
- Video: horizontal (MRA `rotation horizontal`), `arcade_video #(288,8)`: 288 pixels,
  RGB 3/3/2, `video_hsync_n`, `video_vsync_n`, `video_hblank_n`, `video_vblank_n`,
  `video_csync_n`, `video_ce`; `h_offset`, `v_offset` (signed 4 bits). No flip port
  on the entity (OSD flip unused). Sync polarity: names active low, to check in
  elaboration (Galaga section 3c).
- ROMs: `dpram` instances with the `entity` keyword upstream (no Vivado VRFC 10-2945
  patch), loaded through `dn_addr[15:0]`, `dn_data`, `dn_wr`:

  | Offset    | MRA parts                         | Size  | Instance                   |
  |-----------|-----------------------------------|-------|----------------------------|
  | 0000-3FFF | `bos3_1`, `bos1_2`, `bos1_3`,     | 16 KB | `rom_cpu1`                 |
  |           | `bos1_4b`                         |       |                            |
  | 4000-5FFF | `bos1_5c`, `bos3_6`               | 8 KB  | `rom_cpu2`                 |
  | 6000-6FFF | `bos1_7`                          | 4 KB  | `rom_cpu3`                 |
  | 7000-7FFF | `bos1_14`                         | 4 KB  | `i_5D` (chars)             |
  | 8000-8FFF | `bos1_13` (9000-9FFF copy unused) | 4 KB  | `i_5E` (sprites)           |
  | A000-CFFF | `bos1_9`, `bos1_10`, `bos1_11`    | 12 KB | `romvoice0`-`2`            |
  | D000-D7FF | `50xx.bin`                        | 2 KB  | `cs50xx_0_prog`, `_1_prog` |
  | D800-DBFF | `51xx.bin`                        | 1 KB  | `cs51xx_prog`              |
  | DC00-DFFF | `52xx.bin`                        | 1 KB  | `cs52xx_prog`              |
  | E000-E3FF | `54xx.bin`                        | 1 KB  | `cs54xx_prog`              |
  | E400-E4FF | `bos1-5.4m`                       | 256 B | none: `luts/rom_4m.vhd`    |
  | E500-E5FF | `bos1-4.2r`                       | 256 B | `i_2D` (8 x 3 bits)        |

  15 ROM instances, about 55 KB. `romcolor_wren` is decoded and unused (color table
  from the constant LUT).
- RAM: `gen_ram` (bgram1, bgram2, wram 2 KB each; soram 16 x 4; video `i_4J`
  256 x 4, `i_2B` 512 x 2). Block RAM estimate (RAMB36): ROMs about 15, RAMs about 3,
  shell 1-2: about 21 of 50 (Galaga build: 17).
- Inputs (MiSTer top, active high): coin, start, up, down, left, right, fire per
  player, both players from one joystick (`joy = joystick_0 | joystick_1`), 8-way.
  `self_test`, `service` from the OSD DIP block (MRA bits 16, 17).
- DIP switches: MRA `switches default="08,68"`, `dip_switch_a = ~dsw[0]` (6K:
  difficulty bits 0-1, allow continue 2, demo sounds 3, freeze 4, cabinet 7),
  `dip_switch_b = ~dsw[1]` (6J: coinage 8-10, bonus 11-13, lives 14-15).
- High scores: `hiscore.v` (MRA `nvram` index 4, 51 bytes). `pause.v`: MiSTer pause.
- Local romsets (`~/roms`): `bosco.zip` holds all 19 MRA parts, MCU programs
  included (also `namco51.zip`). CRC check in the ROM script.
- Upstream TODO notes (`bosconian.vhd` header): MCU and 06xx clock rates differ from
  MAME, 54xx IRQ duration. Behaviour as MiSTer.

## 3. Plan (proposal, for user decision)

1. Tooling: `machine.conf` as Galaga (`DERIVED=dpram.vhd:dpram_vivado.vhd`,
   `B3_COMMON="rom_mem.v"`, `B3_SHELL=1`). Clocks per decision A: Galaga MMCM, VCO
   885 MHz (D 5, M 44.25): `CLK_MHZ` 18.4375 (`MMCM_O0=48`), `CLK2_MHZ` 24.583
   (`MMCM_O1=36`, 4 x the 6 MHz pixel rate).
2. ROMs at build time, as Galaga `galaga_rom_init`: generic `ROM_INIT` (boolean,
   default false) on `bosconian` and on `bosconian_video` (passed down), function
   `rom_file`, `init_file` names on the 15 ROM `dpram` instances; `dpram.vhd`
   declares `init_file`. Basys 3 copy `dpram_vivado.vhd` from Galaga (check the 3-bit
   `i_2D` instance). `make roms` from the MRA (CRC search over `bosco.zip` and the MCU
   zips present), image cut by the `dn_addr` decode.
3. Wrapper `bosconian_basys3.vhd` on the shell: `bosconian` entity, `SYS_MHZ` 18,
   `AUDIO_BITS` 16 unsigned (`AUDIO_S` 0), RGB 3/3/2 to 6 bits, syncs per elaboration
   check, offsets 0, `pause` 0, hiscore tied off (decision D).
4. Inputs (decision F): JXADC CX40 joystick and keyboard arrows, fire on stick fire
   and Left Ctrl. btnL start 1, btnR start 2, btnU coin 1. Both players on the same
   controls, as MiSTer. Self test sw12 (latched), service btnD (shell SPEC section 13).
5. DIP switches (decision B): sw0-sw7 invert the default bits of `dip_switch_b` (6J:
   coinage, bonus, lives). sw8-sw9 difficulty, sw10 demo sounds, sw11 allow continue
   (bits of `dip_switch_a`). Freeze and cabinet fixed at the MRA defaults.
6. Vivado fixes as found in elaboration and synthesis (Galaga had Synth 8-509, `&`
   before `xor`). Generated clocks not expected.
7. Checks: `make elab`, `make audit`, `make diffs`, `make check`. Bitstream by the
   user.

Decisions for the user:

- A. Clocks: Galaga settings, 18.4375 MHz core (proposal).
- B. DIP mapping as item 5.
- C. Fork tree: user clones `MiSTer-devel/Arcade-Bosconian_MiSTer` to
  `MiSTer-devel/` and creates branch `Port-to-Basys-3` at `42e116b` (as ATetris).
- D. High scores not saved (proposal).
- E. Picture horizontal, 288 x 224 doubled in 640 x 480; vertical placement checked
  on hardware (ATetris VOFFS precedent).
- F. Inputs as item 4.

Answered (user, 2026-12-15): A-F as proposed. C: fork tree cloned by the user.

## 3a. Base port (2026-12-15)

- Fork tree: `MiSTer-devel/Arcade-Bosconian_MiSTer` at `42e116b` (cloned by the
  user; branch `Port-to-Basys-3` to be created by the user, the tree was on `master`).
  `machine.conf` as Galaga, `make fetch` (SHA-256 `0f03a2e0...`), first `make
  project`.
- Core patches:
  - `bosconian_rom_init` (as Galaga `galaga_rom_init`): generic `ROM_INIT` (boolean,
    default false) on `bosconian` and `bosconian_video` (passed down), function
    `rom_file`, `init_file` names on the 15 ROM `dpram` instances (both 50xx read
    `bosconian_50xx`); `dpram.vhd` declares `init_file`.
  - `vivado_partial_open`: `bosco_video_render.vhd` 4N `n03xx` instance with
    `data_o(5) => open` and `data_o(4 downto 0)` to a signal, a partially associated
    formal with actual open (xsim VRFC 10-3628). Signal widened to 6 bits, bit 5
    unused.
  - `vivado_select_others`: `n03xx.vhd` selected assignment over `"000"`-`"111"`
    without `others` (xsim VRFC 10-2335, `std_ulogic` metavalues). Last choice
    `"111"` becomes `others`, same output for 0/1 inputs.
  Both errors are accepted by Quartus; first found by `make elab`.
- `dpram_vivado.vhd` (`DERIVED`): copy of the Galaga file (the upstream `dpram.vhd` is
  identical). `rom_mem.v` from `B3_COMMON`, also for the 3-bit `i_2D`.
- ROM script `basys3/tools/make_bosconian_roms.sh` / `.py` (from Galaga): MRA parts
  by CRC, image 0xE600 bytes cut by the `dn_addr` decode into 13 `.mem` files; the
  radar PROM masked to bits 2-0 (the core loads `d_i(2 downto 0)`). Checked with
  `~/roms/bosco.zip`.
- Wrapper `bosconian_basys3.vhd` on the shell: `entity work.bosconian`, `SYS_MHZ` 18,
  `AUDIO_BITS` 16 unsigned, syncs active low (`bosco_video_render.vhd`
  `hsyncn_o`, `vsyncn_o`), blanks inverted, RGB 3/3/2 to 6 bits. DIP: MRA defaults
  0x08 (6K), 0x68 (6J), XOR with sw0-sw11 per decision B, inverted into the core.
  Service btnD (synchronized, shell `btnD` tied to 0), self test sw12. Offsets 0,
  pause 0.
- XDC: the Galaga file, no generated clocks (one clock with enables).
- `.xpr`: from the Galaga `.xpr`, sources as `files.qip` without `dpram.vhd`,
  `hiscore.v`, `pause.v`, the PLL: 25 `rtl/` files, 13 `.mem` files, `rom_mem.v`,
  `dpram_vivado.vhd`, the wrapper. `sp_palette.vhd` (not in `files.qip`) left out.
- Fork files: `Makefile` (SET `bosco`), `basys3/build.tcl`, `basys3/LICENSE`,
  `basys3/README.md`, `.gitignore` and `Readme.md` (normalized to LF, Basys 3
  entries and section).
- Checks: `make roms`, `make elab` (passed after the two `vivado_*` patches), `make
  audit` (no findings), `make diffs`, `make check` passed. Synthesis not run (user
  build).
- Open for the first build and hardware test: timing, block RAM count (estimate 21),
  sound (WSG, 54xx filters, 52xx speech), vertical placement in 640 x 480, the
  upstream known issues (base explosion level, continue).

## 3b. First build (user, 2026-12-15)

- Synthesis failed: Synth 8-258, duplicate port association for `clken_posegde_o`
  at `bosconian.vhd:745` (4D `C07_SYNCGEN` instance: `=> open`, then `=>
  c07_clken_posedge_s`). Quartus and xsim (`make elab`) accept it.
- Core patch `vivado_duplicate_assoc`: the `=> open` association removed, the signal
  association kept (the MiSTer behaviour: Quartus uses the signal). `make elab`,
  `make check` passed. Rebuild by the user.
- Scan of all VHDL port and generic maps in `rtl/` and the wrapper for formals
  associated more than once (agent, scratch script): no other case.
- Tooling (user, 2026-12-15): the check is now `tools/dev/vhdl_lint.py dup-assoc`,
  run by `make elab` (`forks/SPEC.md` section 5). Finds the upstream case, no finding
  in the 32 local fork projects; Bosconian `make elab` passed with it.
- Build 2 (user, 2026-12-15 15:03): WNS 7.740 ns, WHS 0.034 ns, 0 failing endpoints;
  `check_timing` no_clock 0, unconstrained internal endpoints 0 (no_input_delay 27,
  no_output_delay 31: board I/O, as the other ports). 7317 LUT, 2679 FF, 17.5 block
  RAM (estimate 21), 43 DSP (54xx filters, Galaga 42). `metrics.csv` row. Hardware
  test passed (user, 2026-12-15).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-15 | survey, spec, plan           | decisions answered (user)    |
| 2026-12-15 | base port (3a)               | elab, audit, check passed,   |
|            |                              | build by user                |
| 2026-12-15 | first build: Synth 8-258     | patch, elab, check passed,   |
|            | (3b)                         | rebuild by user              |
| 2026-12-15 | build 2 (user)               | timing met, WNS 7.740, WHS   |
|            |                              | 0.034                        |
| 2026-12-15 | hardware test (user)         | pass                         |
