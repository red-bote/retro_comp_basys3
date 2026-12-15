# Bomb Jack (MiSTer) Basys 3 port: porting specification

Status: base port passes on hardware (user, 2026-12-15, section 3a). Build: 3946 LUTs,
1965 registers, 34.5 BRAM tiles, 1 DSP; WNS 7.937 ns, WHS 0.050 ns (`metrics.csv`). Decisions A-J approved
as proposed (user, 2026-12-15: "cloned, go ahead with the base port"). Selected from
`forks/MiSTer-devel/SURVEY.md` section 7.3, rank 14 (user, 2026-12-15: "yes, start
the BombJack spec").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-BombJack_MiSTer>               |
| Commit     | `cc821f3cc203be311825c8ec5f98079c74f8a80e` (2025-12-09, "Update sys")  |
| SRC_DIR    | `rtl`; root files `Arcade-BombJack.sv`, `files.qip`                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-BombJack.sv` is the MiSTer `emu`; core   |
|            | entity `bombjack_top` (`rtl/bombjack_top.vhd`)                         |
| Romsets    | one MRA, `releases/Bomb Jack.mra`, set `bombjack` (MAME 0.220)         |
| License    | no root `LICENSE`. Core VHDL by "Alex" (Papilio Bomb Jack), MiSTer port |
|            | by Sorgelig; T80 (Daniel Wallner), YM2149 (MikeJ); terms in headers    |

Survey clone: `~/tmp/bombjack_survey` (2026-12-15, full history, not tracked). Last
core change upstream: 2024-08-04 (sprite glitch fix, blanking tweak, CRT adjust, 60 Hz
option); 2025 commit is `sys`. Fork tree: `MiSTer-devel/Arcade-BombJack_MiSTer`, cloned by
the user 2026-12-15, branch `Port-to-Basys-3` at the commit above.

## 2. Survey (2026-12-15)

- Core: VHDL. `bombjack_top` (clock enables, 10 video ROM `dpram`s) -> `BOMB_JACK`
  (`rtl/bombjack/bombjack.vhd`): main Z80 `T80sed` (`cpu_3K`), `PROG_ROMS` (5 program
  ROM `dpram`s), RAMs 1E, 1H, `switches`, `timing`, `sprite_gen` (RAM 3EF),
  `sprite_position` (two `sprite_buff` with `RAM4X`), `char_gen` (RAM 6LM),
  `bgnd_tiles`, `palette` (RAMs 6AB, 6C), `audio` (sound Z80 `T80sed` `cpu_34F`, ROM
  3H, RAM 3K), `psgs` (3 x `YM2149_linmix`).
- Files (`files.qip`): 29 VHDL files (`rtl/dpram.vhd`, `rtl/memory/*`, `rtl/T80/*`
  without `T80_RegX.vhd`, `rtl/ym2149/YM2149_linmix.vhd`, `rtl/bombjack/*` without
  `p8_palette_no_brams.vhd`, `rtl/bombjack_top.vhd`), `rtl/hvsync_gen.v`, and the
  MiSTer-only `hiscore.v`, `pause.v`, `Arcade-BombJack.sv`.
- Memories: all 9 memory files use the Quartus `altsyncram` (`rtl/dpram.vhd` and the 8
  `rtl/memory/ram_*.vhd`, `ram4x.vhd`). `ram_1e`, `ram_6lm`: dual port (port B for the
  hiscore). `ram4x`: single port, 2K declared, 256 used (address bits 10-8 tied 0).
- Clocks (`bombjack_top.vhd` `gen_clk`, on `clk_48M`, async reset):
  - `clk_12M` = `ctr_even(1)`: a logic-made 12 MHz clock. Almost every process of the
    core runs on it, on both edges (`rising_edge`, `falling_edge`, `wait until`), and
    it clocks port B of all ROM `dpram`s and the core RAMs.
  - `clk_6M_en` = `ctr_even(2)`: a 6 MHz square wave, used as an enable in the core
    and as a clock in `sprite_buff` (`U_6X` rising edge, `U2X` falling edge).
  - `clk_4M_en` = `ctr_odd(2)` (counter to 11): 4 MHz Z80 clock enable, high for
    4 of 12 cycles.
  - `clk_48M`: download port A of the ROMs, hiscore port B, the clock counters.
  - MiSTer `emu`: PLL 48 MHz `clk_sys`; "Game Speed 60Hz" reconfigures the PLL
    (`pll_cfg`, overclock).
- Video: 4/4/4 colour, `O_HBLANK`, `O_VBLANK`. Syncs: the core `VGA_HS`/`VGA_VS` are
  not used by `emu`; `hvsync_gen` (`rtl/hvsync_gen.v`, `HS_POS 32`, `VS_POS 13`) makes
  them from the blanks with `ce_pix` (48/8 = 6 MHz) and the OSD H/V offsets.
  Vertical game (MRA `vertical (cw)`), `screen_rotate` on MiSTer HDMI only; flip
  `status[23]` to the core `flip_screen`.
- Audio: `audio` 8 bits unsigned (`AUDIO_S = 0`), from the three YM2149 mixed.
- ROM loading: at run time, `dn_addr` 17 bits, `dn_addr(16 downto 13)` selects an
  8 KB slot, each slot one `dpram` (13 x 8). MRA image (128 KB, 4 KB parts doubled):

| Slot | Image           | Part (size)            | ROM / entity                        |
|------|-----------------|------------------------|-------------------------------------|
| 0    | 0x00000-0x01FFF | `01_h03t` (8 KB)       | 3H sound program, `audio`           |
| 1    | 0x02000-0x03FFF | `02_p04t` (4 KB x 2)   | 4P characters, read 4 KB            |
| 2-4  | 0x04000-0x09FFF | `03_e08t`, `04_h08t`,  | 8E, 8H, 8K background tiles, read   |
|      |                 | `05_k08t` (4 KB x 2)   | 4 KB                                |
| 5-7  | 0x0A000-0x0FFFF | `06_l08t`, `07_n08t`,  | 8L, 8N, 8R tiles/sprites (24 bits   |
|      |                 | `08_r08t` (8 KB)       | wide together)                      |
| 8-C  | 0x10000-0x19FFF | `09_j01b`-`13.1r`      | 1J, 1L, 1M, 1N, 1R main program,    |
|      |                 | (8 KB x 5)             | `PROG_ROMS`                         |
| D-F  | 0x1A000-0x1FFFF | `14_j07b`-`16_m07b`    | 7J, 7L, 7M background map           |
|      |                 | (8 KB x 3)             |                                     |

  `rom index="3"`: hiscore configuration (MiSTer only). Local `~/roms/bombjack.zip`:
  16 files, 114,688 bytes, every MRA CRC present (2026-12-15).
- DIP switches: none in the MRA (`<switches>` empty). OSD bits in `emu`: demo sounds,
  lives (2), cabinet, enemy number and speed (2), bird speed (2), bonus life (3): 11
  bits. Coin A/B and special coin tied 0 in `bombjack_top` (1 coin 1 credit). The
  OSD item "Bonus 500k/750k" (`status[11:10]`) is not connected.
- Inputs: active high, separate signals per player (`p1_*`, `p2_*`: start, coin,
  jump, up, down, left, right); `p1_coin` and `p2_coin` both from `m_coin`. 8-way
  joystick, 1 button, 2 players alternating.
- Hiscore (nvram 166 bytes), pause, 60 Hz speed, CRT H/V adjust: MiSTer features.
- Screening (tools on the survey clone, no project):
  - `audit_defaults.py`: no finding (no Verilog instance of a VHDL entity in the core;
    `emu` not used).
  - `verilog_lint.py unnamed-decl`: `pause.v:77` only (not in the Basys 3 project).
    `no-default-param`: none.
  - `ROM dpram` instances omit `enable_a` (VHDL default 1): VHDL to VHDL, Vivado
    applies the default. To confirm in `make audit` on the project.
- Block RAM estimate (not measured): ROMs 112 KB = about 25 RAMB36 at minimum; with 8
  KB ROMs in 2 tiles each and 4 KB ROMs in 1: 28 tiles. RAMs 1E, 1H, 3EF, 3K, 6AB, 6C,
  6LM (2 KB each, 7 x RAMB18 = 3.5 tiles), `RAM4X` x 2 (256 bytes, LUT RAM or 1
  tile), palette, shell scan doubler (about 2-4). Total about 34-37 of 50 tiles.
  Xevious: 28.5, Mario Bros: 21.

## 3. Plan (approved as proposed, user, 2026-12-15)

Approach as the other MiSTer VHDL cores (Galaga, Xevious), on the shared shell
(`B3_SHELL=1`). Decisions proposed by the agent, approved by the user:

- A. Fork tree `MiSTer-devel/Arcade-BombJack_MiSTer`, branch `Port-to-Basys-3` from the
  commit of section 1; clone by the user (agent git policy).
- B. Romset: `bombjack.zip`, MRA parts by CRC (one set).
- C. Clock: MMCM VCO 1200 MHz, 48 MHz core clock (MiSTer `clk_sys`), 24 MHz scan
  doubler clock (4 x the 6 MHz pixel rate): `MMCM_D=1`, `MMCM_M=12`, `MMCM_O0=25`,
  `MMCM_O1=50` (Mario Bros, Dig Dug). Shell `SYS_MHZ => 48`. No 60 Hz option.
- D. Logic-made clocks `clk_12M` and `clk_6M_en` kept as in upstream (no core change),
  declared in the XDC with `create_generated_clock` on the counter registers
  (`ctr_even_reg[1]` divide 4, `ctr_even_reg[2]` divide 8), as Bagman, Burger Time,
  Centipede. Rewriting the core to clock enables on 48 MHz would change every process
  (both edges used) and is not proposed. Risk: hold and clock-crossing paths between
  `clk_48M` and the generated clocks (download port A, hiscore port B: idle on the
  Basys 3), to check in the first build (WHS, `check_timing`).
- E. ROM init: core patch `bombjack_rom_init`: generic `ROM_INIT` (default 0) on
  `bombjack_top`, passed to `BOMB_JACK`, `PROG_ROMS`, `audio`; with 1 each ROM
  `dpram` gets generic `init_file` (`bombjack_<chip>`), read by `dpram_vivado.vhd`
  through `rom_mem.v` (Mario Bros, Xevious). `rtl/dpram.vhd` declares `init_file`
  (unused). 4 KB ROMs: `rom_mem` depth 4096 (address bit 12 tied 0 upstream).
- F. Memories: `DERIVED` Vivado copies of the 9 `altsyncram` files: `dpram.vhd` ->
  `dpram_vivado.vhd` (as the other ports), and the 8 `rtl/memory/ram_*.vhd` ->
  inferred block RAM with the same entity names and ports. Alternative, refactoring:
  one shared inferred RAM entity in the Basys 3 sources wrapped by 8 thin entities;
  proposed: 8 `DERIVED` copies of one pattern (no core change, `make diffs` keeps each
  as a patch), recorded here if changed.
- G. Inputs: player 1 from the shell (keyboard, JXADC joystick, buttons): arrows,
  Left Ctrl jump, 1/2 start, 5 coin. Player 2 controls: same as player 1 (alternating
  game, one control set on the cabinet in upright mode). Proposal: `p2_*` from the
  same signals as `p1_*`, as MiSTer does for the coin.
- H. DIP switches: sw0-sw10 (11 bits, switch up inverts the default): sw0 demo sounds,
  sw1-sw2 lives, sw3 cabinet, sw4-sw5 enemies, sw6-sw7 bird speed, sw8-sw10 bonus
  life. Defaults as the MiSTer OSD defaults (demo sounds on, 3 lives, upright, easy,
  easy, none). sw11 flip screen (Burger Time, Centipede).
- I. Video: syncs from `rtl/hvsync_gen.v` (in the project, offsets 0), `ce_pix` 48/8
  in the wrapper as `emu`; 4-bit colour expanded to the shell's 6 bits. Vertical
  picture shown unrotated (as Xevious, Galaga): monitor turned or game sideways.
- J. Audio: shell `AUDIO_BITS => 8`, `AUDIO_SIGNED => false`.

Expected core patches (Vivado differences, to confirm by `make elab`, `make audit`,
synthesis check): none found by the screening besides E.

## 3a. Base port (2026-12-15)

- `machine.conf`: Mario Bros MMCM settings (48, 24 MHz), `PRJ=TOP=bombjack_basys3`,
  `DERIVED` with 9 entries (`dpram.vhd`, `memory/ram_*.vhd`, `memory/ram4x.vhd` to
  `*_vivado.vhd`).
- Core patch `bombjack_rom_init` (decision E): generic `ROM_INIT : boolean := false`
  on `bombjack_top`, `BOMB_JACK`, `PROG_ROMS`, `audio`; function `rom_file` gives the
  `init_file` name of the 16 ROM `dpram`s (`bombjack_<chip>`) or "". The instances
  become `entity work.dpram` (VRFC 10-2945, as Xevious). `rtl/dpram.vhd` declares
  `init_file` (unused). `rtl/bombjack/bombjack.vhd` was CRLF upstream: normalized by
  the pipeline (`forks/SPEC.md` section 6).
- `dpram_vivado.vhd`: the Mario Bros copy, package `bombjack_roms_pkg`. 4 KB ROMs held
  at 4096 words (`rom_mem` `DEPTH`), address bit 12 tied 0 upstream.
- RAM copies (decision F): 8 `*_vivado.vhd` written by one generator (agent scratch
  script, not tracked): the entity text of the original, an inferred RAM with the
  altsyncram settings of the file (single or bidirectional dual port, clock enable
  only where `clock_enable_input_* = NORMAL`, unregistered output, new data on read
  during write). `ram_6lm` port A: no clock enable (BYPASS), `enable_a` unused as in
  the original. One shared entity behind 8 thin wrappers was not done: 8 derived files
  keep each upstream file a separate patch (`make diffs`).
- `make roms` (`basys3/tools/make_bombjack_roms.sh`, `.py`, from Mario Bros): parts by
  CRC from `bombjack.zip`, routed by `dn_addr(16:13)` to 16 ROM files (4 KB ROMs: first
  half of their slot). Checked: the 16 files equal the zip parts (2026-12-15).
- Wrapper `bombjack_basys3.vhd`: MMCM (48, 24 MHz), `bombjack_top` with `ROM_INIT =>
  true`, inputs active high, player 2 from the player 1 controls and both coins from
  coin (decision G), DIP switches sw0-sw10 and flip sw11 (decision H; demo sounds and
  cabinet inverted so that down is the OSD default), `ce_pix` 48/8 and `hvsync_gen`
  (`HS_POS 32`, `VS_POS 13`, offsets 0) as `emu`, declared as a component (Mario Bros
  build 2 lesson). Shell `AUDIO_BITS => 8`, `AUDIO_SIGNED => false`, `SYNC_HIGH =>
  true`, `SYS_MHZ => 48`. `clk_6M` output unused.
- XDC: Mario Bros constraints plus `create_generated_clock` `clk_12M` on
  `bombjack/ctr_even_reg[1]` (divide 4) and `clk_6M` on `bombjack/ctr_even_reg[2]`
  (divide 8) (decision D). Register names to confirm in the synthesis check.
- `.xpr` (from the Mario Bros `.xpr`, source list replaced, structure after the
  wrapper entry unchanged: `sources_1` `Config`, `constrs_1`): shell, clk_wiz,
  `rom_mem.v`, T80 (6 files, `T80sed`), `YM2149_linmix.vhd`, 16 ROM files and package,
  9 memory copies, 12 `rtl/bombjack/*.vhd` (not `p8_palette_no_brams.vhd`),
  `bombjack_top.vhd`, `hvsync_gen.v`, wrapper: 58 entries. Not in the project:
  `hiscore.v`, `pause.v`, `rtl/memory/*.vhd` and `rtl/dpram.vhd` (originals).
- `fork_gitignore.patch`: the Burger Time patch verbatim (same CRLF upstream file, as
  Burnin' Rubber); the patch written by `make corepatch` from the LF file did not
  apply in `make check`.
- Fork files: `Makefile` (from Mario Bros, dependencies `rtl` tree), `LICENSE`,
  `basys3/build.tcl`, `basys3/README.md`, `README.txt` section, `.gitignore` entries.
- Checks (2026-12-15): `make elab` passed (warnings: missing timescales only), `make
  audit` no finding, `make check` passed.

First build (user, 2026-12-15): hardware pass. Timing met: generated clocks `clk_12M`
(4013 endpoints, WNS 35.772, WHS 0.081) and `clk_6M` (36) found on the XDC register
names; `check_timing`: no `no_clock`, `generated_clocks` or `unconstrained_internal`
items (only board port I/O delays, as every port). Worst inter-clock: `clk_12M` to
`clk_48M` WNS 7.937 ns; worst hold `clk_12M` to `clk_6M` 0.050 ns. Block RAM 34.5 of 50
tiles (estimate 34-37), the largest port so far.

## 4. Status

| Date       | Step                        | Result                       |
|------------|-----------------------------|------------------------------|
| 2026-12-15 | survey, spec, plan          | decisions A-J open (user)    |
| 2026-12-15 | base port (3a)              | roms, elab, audit, check     |
|            |                             | passed                       |
| 2026-12-15 | build 1, hardware (user)    | pass; WNS 7.937, WHS 0.050,  |
|            |                             | 34.5 BRAM tiles              |
