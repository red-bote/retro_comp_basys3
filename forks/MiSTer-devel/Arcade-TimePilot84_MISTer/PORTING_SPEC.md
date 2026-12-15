# Time Pilot '84 (MiSTer) Basys 3 port: porting specification

Status: passes on hardware (user, 2026-12-13): game runs, CX78+ shot and missile
buttons work. Committed by the user. Assumptions A-I approved by the user (2026-12-11,
"give it a go").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-TimePilot84_MISTer>            |
| Commit     | `9b32de7a750d556b1e9b1df927c27e0c0fb9ec28` (2026-07-14)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-TimePilot84.sv` is the MiSTer `emu`      |
| Romsets    | one MRA, `Time Pilot '84 (Set 1).mra`, set `tp84`                      |
| License    | MIT headers (Ace et al.); SN76489 GPL-2.0 (`rtl/sound/SN76489/COPYING`); |
|            | no root `LICENSE` file                                                 |

Fork tree: `MiSTer-devel/Arcade-TimePilot84_MISTer`, branch `Port-to-Basys-3` at the
pinned commit. Fork tree, meta directory and `machine.conf` keep the upstream
repository name `Arcade-TimePilot84_MISTer` (GitHub spelling; `env.sh` derives `META`
from the remote URL, `ZIP_ROOT` is the archive root). Corrected 2026-12-15: the
fork tree was recorded as `_MiSTer`.

## 2. Survey (2026-12-11)

- Core: Time Pilot '84 by Ace, ElectronAsh, Enforcer, loloC2C, Kitrinx; same author
  and structure as the Time Pilot port (`Arcade-TimePilot_MiSTer`, the template).
  SystemVerilog. Top `rtl/TimePilot84.sv`, main board `TimePilot84_CPU.sv` (two
  `mc6809is` 6809s, main `u12G` and sub `u12E`, Konami customs `k082` video timing,
  `k083`, `k502`, `k503` in `rtl/custom/`), sound board `TimePilot84_SND.sv` (T80s
  `A9`, three `sn76489_top`, PCB low-pass filters `tp84_lpf*`, `jt49_dcrm2`),
  `jtframe_frac_cen.v`, ROMs in `ram_rom/rom_loader.sv` (one module per ROM,
  `dpram_dc`), RAM `spram.vhd`.
- Clocking: one clock `clk_49m` (49.152 MHz MiSTer PLL); all logic on it with clock
  enables: CPUs (`mc6809is` `fallE_en`/`fallQ_en`, T80s `CEN`), pixel `cen_6m`
  (6.144 MHz), sound `jtframe_frac_cen` (60/824: 3.579 MHz Z80, 1.79 MHz SN76489). The
  MiSTer `underclock` option reconfigures the PLL (status bit 21, default off).
- `k503`: with the macro `MISTER_K503` (Quartus `VERILOG_MACRO "MISTER_K503=1"`) the
  sprite latches run on `clk_49m` with `H4` edge detection; without it on `h_cnt[2]`
  edges (a logic-made clock). Same as Time Pilot.
- ROM loading: at run time (`ioctl_addr`, `ioctl_index` 0) into `dpram_dc`, decode in
  module `selector`. MRA download image (MAME sizes, 0x18500 bytes):

| Image           | Part         | Module            | Use               | Size |
|-----------------|--------------|-------------------|-------------------|------|
| 0x00000-0x01FFF | 388_f04.7j   | `eprom_1`         | main CPU          | 8 KB |
| 0x02000-0x03FFF | 388_05.8j    | `eprom_2`         | main CPU          | 8 KB |
| 0x04000-0x05FFF | 388_f06.9j   | `eprom_3`         | main CPU          | 8 KB |
| 0x06000-0x07FFF | 388_07.10j   | `eprom_4`         | main CPU          | 8 KB |
| 0x08000-0x09FFF | 388_f08.10d  | `eprom_5`         | sub CPU           | 8 KB |
| 0x0A000-0x0BFFF | 388j13.6a    | `eprom_6`         | sound Z80         | 8 KB |
| 0x0C000-0x0DFFF | 388_h02.2j   | `eprom_7`         | tiles             | 8 KB |
| 0x0E000-0x0FFFF | 388_d01.1j   | `eprom_8`         | tiles             | 8 KB |
| 0x10000-0x17FFF | 388_e09-e12  | `eprom_9`-`12`    | sprites           | 4 x 8 KB |
| 0x18000-0x182FF | 388d14/15/16 | `color_prom_1-3`  | palette R, G, B   | 3 x 256 |
| 0x18300-0x183FF | 388d18.1f    | `tile_lut_prom`   | tile colour LUT   | 256  |
| 0x18400-0x184FF | 388j17.16c   | `sprite_lut_prom` | sprite colour LUT | 256  |

  Uses (main/sub/sound/graphics) from the MAME `tp84` regions; to confirm against
  `TimePilot84_CPU.sv` and `_SND.sv` with the ROM generator. Index 1: one byte, 00
  (`is_set3` 0). Index 3: 32 bytes of hiscore configuration (not used). About 24
  RAMB36 for the EPROMs.
- DIP switches: 16 bits, `dip_sw = {~dip_sw[1], ~dip_sw[0]}`, MRA default `00,25`:
  `dip_sw[0]` coinage A (bits 0-3) and B (bits 4-7); `dip_sw[1]` lives (bits 0-1),
  cabinet (bit 2, 1 upright), bonus (bits 3-4), difficulty (bits 5-6), attract sound
  (bit 7). Default 0x25: 3 lives, upright, 10K/50K, normal, attract sound off.
- Inputs: active low into the core: coin 1/2, start 1/2, two joysticks, P1 shot and
  missile (and a spare), P2 shot and missile, service.
- Video: 4 bits per colour, weighted to 8 bits in the MiSTer top (table `tp84_color`,
  measured resistor DAC), syncs from `k082` (polarity to check in elab), `hblank`,
  `vblank`, `ce_pix`. Vertical game (cw). `h_center`, `v_center`: MiSTer menu.
- Audio: signed 16-bit. Reset input active low.
- Hiscore, pause: MiSTer features, to tie off (`hs_*` 0, `pause` 1 = run).
- Vivado risks known from Time Pilot (`PORTING_SPEC.md` sections 2 and 5 there), to
  check: T80s `A9` instance leaves `WAIT_n`, `NMI_n`, `BUSRQ_n` unconnected (Vivado ties
  them to 0, forks/SPEC backlog note); T80 vector widths (`T80.vhd`); `T80s.vhd`
  `work.T80` instance; signals used before their declaration (Synth 8-992, not shown
  by `make elab`); procedural assignments to `wire`; output ports connected to
  concatenations with constants.
- Local romset: `tp84.zip` (17 MRA parts by CRC), `tp84a.zip`, `tp84b.zip` added by
  the user (2026-12-11).

## 3. Plan and assumptions

Approach as the Time Pilot port, on the shared shell.

Assumptions (approved by the user, 2026-12-11):

- A. Fresh port, one set `tp84` (Set 1), no `SET` variable, `is_set3` 0.
- B. Clocks as Time Pilot: one MMCM, 49.1667 MHz `clk_49m` and 24.5833 MHz (scan
  doubler, 4 x the 6.146 MHz pixel rate). No `underclock` (input 0).
- C. Verilog define `MISTER_K503=1` in the project: no logic-made clock, no generated
  clock in the XDC.
- D. Core changes: parameter `ROM_INIT` (default 0) through `TimePilot84`,
  `TimePilot84_CPU`, `TimePilot84_SND` and the ROM modules of `rom_loader.sv`
  (`init_file` names `tp84_ep1`-`tp84_ep12`, `tp84_cp1`-`tp84_cp3`, `tp84_tl`,
  `tp84_sl` with `ROM_INIT`, upstream value without); `vivado_t80s_inputs` (`A9`
  `WAIT_n`, `NMI_n`, `BUSRQ_n` tied to 1); the other Time Pilot Vivado fixes where
  `make elab` or the first synthesis shows them.
- E. `dpram_dc_vivado.vhd` (DERIVED): inferable dual-port RAM, ROM contents from the
  `make roms` files by `init_file` name (`rom_mem.v`, `B3_COMMON`), as Time Pilot.
- F. DIP switches: sw0-sw7 XOR the MRA default of `dip_sw[1]` (0x25: lives, cabinet,
  bonus, difficulty, attract sound), coinage `dip_sw[0]` at its default (1 coin 1
  credit).
- G. Colours: the MiSTer `tp84_color` table to 8 bits, the upper 6 bits to the shell.
- H. Controls: player 2 on the player 1 controls; shot on fire button 1, missile on
  button 2; coin on btnU and key 5; service on btnD (held), as Time Pilot.
- I. Hiscore, pause, screen centering tied off (centering 0).

Steps: `make fetch`, `make project`; core patches; derived `dpram_dc_vivado.vhd`;
wrapper `timepilot84_basys3.vhd`; XDC (Time Pilot's, no generated clocks); `.xpr` with
the `MISTER_K503` define; ROM scripts (MRA image, routed through a model of
`selector`); creation patches; `make elab`, `make check`; `make roms` once `tp84.zip`
is available; build and hardware test by the user.

## 3a. Base port

- `machine.conf`: as Time Pilot (MMCM, `DERIVED` `dpram_dc_vivado.vhd`, `B3_COMMON`
  `rom_mem.v`, `B3_SHELL`). The meta directory name follows the remote URL
  (`_MISTer`).
- Core patches:
  - `timepilot84_rom_init` (assumption D): `ROM_INIT` through `TimePilot84`,
    `TimePilot84_CPU`, `TimePilot84_SND` and the 17 ROM modules of `rom_loader.sv`.
  - `t80s_entity_keyword`, `t80_vector_widths`: Time Pilot's patches, unchanged
    (same T80 files and paths).
  - `sn76489_entity_keyword`: eight `work.sn76489_*` instances without the `entity`
    keyword (VRFC 10-2945, found by `make elab`).
  - `snd_procedural_logic`: `sn0_sound` assigned in `always_comb`, declared `wire`
    (VRFC 10-1280, found by `make elab`); declaration line made `logic`.
  - `vivado_output_ports`: `jtframe_frac_cen` `cen` connected to a concatenation with
    `8'bZZZZZZZZ` (VRFC 10-3423, found by `make elab`).
  - `vivado_t80s_inputs`: sound Z80 `A9` `WAIT_n`, `NMI_n`, `BUSRQ_n` tied to 1.
  - `vivado_declare_first` (removed 2026-12-13, see build 2): signals used in a port
    connection or on the left of `assign` before their declaration (Synth 8-992 risk,
    not shown by `make elab`), found by a scan of the SystemVerilog sources (46
    forward references, 10 in port connections or assignments): `mirq`, `sirq`,
    `sprite_k083_flip`, `tilerom_A`, `spriterom_A`, `tile_lut_A`, `sprite_lut_A`,
    `sprite_lbuff0_D`, `sprite_lbuff1_D` (CPU), `n_irq` (SND). The other 36 are
    right-hand-side uses (resolved, Synth 8-6901).
  - `vivado_sn_ce_reg`: see build 2 below.
  - `readme_basys3_section`, `fork_gitignore`; creation patches `fork_makefile`,
    `fork_license`, `timepilot84_build_tcl`, `timepilot84_roms_sh`,
    `timepilot84_roms_py`, `timepilot84_basys3_readme`.
- `make audit`: only `A9` `out0` omitted (default 0, as Time Pilot) and `dpram_dc`
  write ports and `byteena` (not used by the Vivado copy).
- `dpram_dc_vivado.vhd`: Time Pilot's derived patch, package renamed
  `timepilot84_roms_pkg`.
- ROM generator: download image routed through a model of `selector`, coverage
  checked; 17 files equal the zip parts.
- Wrapper `timepilot84_basys3.vhd` (from Time Pilot's): 4-bit colour through the
  `tp84_color` table, DIP bank 2 = 0x25 xor sw0-sw7, shot on fire 1, missile on
  button 2 (key X), spare button released, `pause` 1 (main CPU `nHALT`, run),
  `is_set3` 0, service btnD, audio signed 16-bit at 49.167 MHz.
- XDC: Time Pilot's (no generated clocks). `.xpr`: rtl VHDL as VHDL 2008, define
  `MISTER_K503`.
- Not checked before the build: BRAM count, timing, the sprite and tile pictures.
- Build 1 (user, 2026-12-11): synthesis error Synth 8-1873 "declarations not allowed in
  unnamed block", `mc6809is.v:539` (`reg old_sample` inside `always ... begin`). Legal
  SystemVerilog, not Verilog-2001; Vivado synthesis reads `.v` as Verilog-2001.
  Fix without a core change: `mc6809is.v` as `SVerilog` in the `.xpr` (file type, as
  Quartus accepts it). A scan of the other `.v` sources found no other case.
  `make elab` did not show it: `xpr_elab.py` compiles every `.v` as SystemVerilog
  (comment there: "Vivado synthesis accepts SV constructs in .v files", not true for
  this construct). Tooling gap, to the user; closed 2026-12-13: `make elab` runs
  `verilog_lint.py unnamed-decl` (`forks/SPEC.md`).
- Build 2 (user, 2026-12-13): synthesis completed (RAMB36E1 25, RAMB18E1 11, of 50
  RAMB36), write_bitstream stopped on DRC LUTLP-1. Two faults:
  - Synth 8-992 on `mD_in`, `sD_in` (CPU) and `sound_Din` (SND), taken then as 8-bit
    CPU data buses made 1-bit nets. Missed by the base-port scan (multi-line
    declarations); the rescan finds only these three. Added to `vivado_declare_first`.
    Correction (2026-12-13): no evidence that 8-992 cuts the width. Time Pilot
    recorded unchanged cell counts with and without its `vivado_declare_first` ("8-992
    not the cause"), and hardware-tested forks build with 8-992 on multi-bit buses
    (Crystal Castles `rom_to_cpu` [7:0], `ic11Ahi`/`ic11Alo` [3:0]; Donkey Kong
    `W_AREF` [2:0]; DK Jr `multsample` [2:0]). User decision (2026-12-13): remove
    `vivado_declare_first` (here and in Time Pilot), MiSTer core files as upstream
    there. Removed: fork reverse-patched, `make check`, `make elab` pass; rebuild and
    hardware test of tp84 by the user pending.
  - Combinational loop at the three SN76489 chip enables: `n_snX_ce = ~cs_snX &
    snX_ready`, `ready_o` is '1' while `ce_n_i` is '1' (`sn76489_latch_ctrl.vhd`): a
    latch that holds the chip selected after the CPU select ends until ready. User
    decision: a core patch rather than an XDC waiver ("changing/patching the mister
    core is preferable to choosing an inferior solution/workaround just to avoid a
    patch"). `vivado_sn_ce_reg`: new parameter `SN_CE_REG` (`TimePilot84`,
    `TimePilot84_SND`), 1 in the wrapper: the hold is a 49 MHz register,
    `hold <= ~ce_n & ~ready`, `ce_n = ~(cs | hold)`. The enable stays low one 20 ns
    clock longer than the loop after ready, with `we_n` = ready = 1 (no second
    write). Default 0 keeps the upstream loop (MiSTer path unchanged). Refactoring
    choice recorded per org rule: synchronous form over a waiver.
- CX78+ two-button pad (user, 2026-12-13: "map missile to the joystick's second
  button (cx78 gamepad) ... sw12 to select it"). Wrapper and XDC as Defender
  (`docs/cx78-two-button.md` section 4): sw12 up drives JXADC 4 (pin 7) high
  through an IOBUF, JXADC 6/5 (pins 9/8, `PULLDOWN`) = left/right = shot/missile,
  2-FF synchronized on `clock_49`; sw12 down = CX40, pin 7 fire = shot. Keyboard
  keys OR'd. Shell `LED_EXT`: led1 shot, led0 missile (adapter check). `make elab`,
  `make check` pass; hardware: both buttons work (user, 2026-12-13).

## 3b. Sets tp84a, tp84b (user, 2026-12-13)

- No MRA upstream for sets 2 and 3. As Gaplus' Galaga 3 sets: `SET=<tp84 | tp84a |
  tp84b>` in the Makefile, one bitstream and timing summary per set
  (`timepilot84_basys3_<SET>.bit`), `.done` holds the set; `make_timepilot84_roms.py`
  `SUBST` replaces Set 1 MRA parts by CRC with a clone ROM or its 8 KB half.
- tp84a (MAME split set `tp84a.zip`): `388_f05.8j`, `388_f07.10j` for `388_05.8j`,
  `388_07.10j` (7 and 2 bytes differ), sprite lookup PROM `388d17.16c` for
  `388j17.16c` (5 bytes differ).
- tp84b (`tp84b.zip`): 16 KB ROMs. `388j02.2j`, `388j09.12a`, `388j11.14a` halves are
  byte-equal to the Set 1 tile and sprite ROMs (read from `tp84.zip`). `388j05.8j`
  low/high = main CPU 0x8000/0xA000 (`tp84_ep1`/`ep2`), `388j07.10j` = 0xC000/0xE000
  (`ep3`/`ep4`), `388j08.10d` = sub CPU (`ep5`). Evidence for the halves order: main
  reset vector 0xB66D, its code writes 0x1C00 (set 3 main latch, `is_set3` decode)
  where Set 1 writes 0x3000; sub reset vector 0xE000. Set 3 main CPU address map:
  `IS_SET3` constant in the generated `timepilot84_roms_pkg`, wrapper `is_set3 =>
  IS_SET3` (as Gaplus' DIP default in its package, no build generic).
- Assumption: DIP switches and controls of tp84a, tp84b as tp84 (MAME uses the tp84
  input ports for both, from memory, not checked against the source). Confirmed by
  hardware test (user, 2026-12-13).
- Checked: `make roms` for the three sets, 13 ROM files compared with their zip parts
  or halves, Set 1 files unchanged; `make elab` with the tp84 and tp84b packages;
  `make check`. Build and hardware test of tp84a, tp84b: pass (user, 2026-12-13).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-11 | fork clone, survey, plan     | assumptions A-I to the user  |
| 2026-12-11 | base port (3a)               | roms, elab, audit, check; build by user |
| 2026-12-12 | build 1 (user)               | Synth 8-1873 `mc6809is.v`; fix: SVerilog file type; elab, check; build by user |
| 2026-12-13 | build 2 (user)               | Synth 8-992 data buses, LUTLP-1 SN76489 loop; fixes: declare_first, `vivado_sn_ce_reg`; elab, check; build by user |
| 2026-12-13 | CX78+ pad on sw12            | elab, check; build and pad test by user |
| 2026-12-13 | hardware, `tp84`, CX78+ pad  | pass (user): both buttons work; committed |
| 2026-12-13 | sets tp84a, tp84b (3b)       | roms, elab (tp84, tp84b), check; build by user |
| 2026-12-13 | `vivado_declare_first` removed | check, elab; rebuild and test by user |
| 2026-12-13 | hardware retest (user)       | pass; committed |
| 2026-12-13 | hardware, tp84a, tp84b (user) | pass |
