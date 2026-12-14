# Donkey Kong 3 (MiSTer) Basys 3 port: porting specification

Status: base port written (2026-12-14): Basys 3 project, ROM generator; `make elab`,
`make audit`, `make check` passed, ROM files equal the zip. Passes on hardware
(user, 2026-12-14, section 3b); timing met after the audio crossing fix (WNS 15.646
ns, WHS 0.047 ns). MiSTer build (`make quartus`) not run. Selected from `forks/MiSTer-devel/SURVEY.md` section 7.3, rank 8 (user,
2026-12-14: "go for it"); decisions A-L approved as proposed, C1 (user, 2026-12-14:
"As proposed (C1)").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-DonkeyKong3_MiSTer>            |
| Commit     | `ee6c35acf1e5c373d535658e6fd45f2a883261b2` (2026-05-30, merge #13      |
|            | "audio-patch")                                                         |
| SRC_DIR    | `rtl`; root files `Arcade-DonkeyKong3.sv`, `files.qip`,                |
|            | `Arcade-DonkeyKong3.sdc`                                               |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-DonkeyKong3.sv` is the MiSTer `emu`;     |
|            | core module `dkong3_top` (`rtl/dkong3_top.v`)                          |
| Romsets    | one MRA: `dkong3` (`Donkey Kong 3 (US).mra`)                           |
| License    | no root `LICENSE`. Core Verilog by gaz68 (2020), no licence header;    |
|            | `README.txt` credits Katsumi Degawa (dkong), T80 and T65 (BSD-style);  |
|            | `rtl/apu.sv` (NES APU, Kitrinx) "This code is GPLv3"                    |

Fork tree: `MiSTer-devel/Arcade-DonkeyKong3_MiSTer`, cloned 2026-12-14, branch
`Port-to-Basys-3` from `master` at the commit above. Last core changes upstream
2026-05-26 to 2026-05-30 (reset and NMI synchronizers, SDC, PLL revert). Line
endings LF (no CRLF files).

## 2. Survey (2026-12-14)

- Core: gaz68 (July 2020), Verilog, module `dkong3_top` below `emu`. Not the Donkey
  Kong core (Katsumi Degawa) beyond style and naming: new video, DMA, address
  decoder PROM, sound board. `emu` holds the MiSTer parts (`hps_io`, `pll`,
  `arcade_video`, `screen_rotate`) and modules `joy8way` (opposite directions on a
  keyboard: the last pressed wins) and `shortpulse` (coin pulse, 2^20 `clk_sys`
  cycles, about 43 ms, after release).
- Files (`files.qip`): 15 `rtl/dkong3_*.v`, `rtl/z80ip_t.v` (wrapper of `T80as`,
  `rtl/t80asd_ip/`), `rtl/t65/` (T65, VHDL), `rtl/apu.sv`, `rtl/dpram.vhd`
  (Quartus `altsyncram` wrapper, same file as Donkey Kong upstream `737a576`).
- Clocks: three PLL outputs, three domains (MiSTer values):
  - `clk_sys` 24.576 MHz: video, `dkong3_hv_count` (`W_CLK_12M`, pixel 6.144 MHz =
    `H_CNT[0]`), ROM/RAM, `emu`.
  - `clk_main` 4 MHz (PLL 3.9992): Z80 (`T80as`, `CEN` tied '1' inside, no clock
    enable). Some RAM on `~I_MCPU_CLK` (`dkong3_main.v:237`).
  - `clk_sub` 21.477 MHz (PLL 21.4607, NES NTSC master): both 2A03 (T65 with
    `cpu_ce` every 12 cycles, 1.79 MHz, plus APU), sound ROM and RAM.
  - Crossings: 2-FF synchronizers (Z80 data, VBLANK NMI, `4E_Q` strobes, both
    resets) added upstream 2026-05; the SDC sets `set_max_delay 46.5` on the
    synchronizer inputs and false paths on the reset synchronizers.
  - Logic-made clocks: `W_CLK_12M` (`dkong3_hv_count`) and others to list at
    `make elab` (as Donkey Kong, section 3c of its spec).
- Video: 4/4/4 RGB, syncs active low (`O_VGA_HSYNCn/VSYNCn`), `O_HBLANK` delayed 8
  pixels in `emu` (`hbl` shift on `ce_vid`, as Donkey Kong). 256 pixels wide. Vertical
  (cw, MRA). `flip_screen` (OSD "Flip Screen", `status[7]`), `H_OFFSET`/`V_OFFSET`
  (OSD, 0 by default).
- Sound: two Ricoh 2A03 (T65 + NES APU from NES_MiSTer), `O_SOUND_DAT` 16 bits
  signed, mono. `emu` mutes the output for 2^21 `clk_sys` cycles (85 ms) after
  reset.
- Memory: ROMs and PROMs in `dkong3_roms.v` module `DLROM` (inferred `reg` array,
  written through `dn_addr/dn_data/dn_wr`, index 0 only):
  - 0x00000-0x0FFFF: main CPU 7B, 7C, 7D, 7E (8 KB each), tile ROM 3P, 3N (4 KB),
    sprite ROM 7C, 7D, 7E, 7F (4 KB), sound ROM 5L; 0x10000 sound ROM 6H (8 KB).
  - 0x12000 CLUT PROM 1D (512 x 8), 0x12200 1C (512 x 4), 0x12400 2N (256 x 4),
    0x12500 address decoder PROM 5E (32 x 8).
  - RAM: `dkong3_bram.v`, `dpram` instances (Z80 RAM, VRAM, object RAM, sound RAM,
    line buffer `double_scan`).
  - Index 254: DIP banks `sw[0]`, `sw[1]` (active high, MRA default `00,00`). Bank 1:
    lives, extra life, additional life, difficulty. Bank 2: coinage (bits 8-10),
    test mode (bit 14), cabinet (bit 15).
- Inputs: `I_SW1` = {test, start 2, start 1, jump, D, U, L, R} active low; `I_SW2`
  = {1, 1, coin pulse, player 2}. One button ("Spray", MRA). No second button: no
  CX78+ option (rule, `docs/cx78-two-button.md` section 4).
- Resources (estimate): ROM 75,040 bytes (16 files, `~/Documents/roms/dkong3.zip`
  matches the MRA list) about 19 block RAM tiles; RAM about 4 to 6 tiles; total about
  25 of 50. LUTs: Z80, two T65, two APU: not estimated (open, first `make elab`
  and build). DSP: none expected.
- Local romsets (`~/Documents/roms`): `dkong3.zip` (MRA set). Not in an MRA:
  `dkong3b.zip`, `dkong3j.zip`.
- Vivado issues found by reading (to confirm with `make elab`): `altsyncram` in
  `dpram.vhd`; `DLROM`/`DLROMB` `parameter AW, parameter DW` without defaults
  (Verilog-2005 allows it in SystemVerilog only; check xvlog).

## 3. Plan and decisions

Decisions (user, 2026-12-14, all as proposed, clock option C1):

- A. ROMs at build time: core patch `ROM_INIT` (default 0, MiSTer unchanged) on
  `dkong3_top`, passed to the modules that instantiate ROMs (`dkong3_main`,
  `dkong3_video` and below, `dkong3_sound`, `dkong3_adec`), and an init file per
  `DLROM` instance (`$readmemh` through `rom_mem.v` or a `DLROM` parameter, as
  Donkey Kong `dkong_rom_init`). `dn_wr` tied to 0. A flag, not names alone: `DLROM`
  is shared Verilog, Quartus would read the names.
- B. RAM: `DERIVED dpram.vhd:dpram_vivado.vhd`, Donkey Kong copy (same upstream
  file), without its ROM package.
- C. Clocks, one MMCM. An MMCM output cannot reach 4 MHz (minimum 600 / 128 = 4.69
  MHz). Options:
  - C1 (proposed): MMCM VCO 860 MHz (100 / 5 x 43): O0 35 = 24.571 MHz (-186 ppm,
    `clk_sys`), O1 40 = 21.500 MHz (+1058 ppm, `clk_sub`; MiSTer -770 ppm), O2 43 =
    20.000 MHz, divided by 5 in a register to 4.000 MHz (`clk_main`, BUFG,
    XDC generated clock), as Mr. Do! derived clocks. MiSTer path unchanged.
  - C2: core patch, Z80 on `clk_sys` with a clock enable every 6 cycles (4.096 MHz,
    +2.4 %): one domain fewer, rule-conforming (clock enables), larger patch
    (`T80as` `CEN`, `~I_MCPU_CLK` RAM, `dkong3_main` timing).
  - Alternative VCO 1160 MHz: `clk_sys` -1047 ppm, `clk_sub` +196 ppm, 4 MHz exact.
- D. Video: shell `clk_vid` = `clk_sys` (scan doubler samples at clk_sys / 4 =
  6.14 MHz, the pixel rate), `expand6` on 4-bit colour, `HBLANK` 8-pixel delay as
  `emu`, syncs active low (shell default). `H_OFFSET`/`V_OFFSET` 0.
- E. Picture sideways (not rotated, `rotate_fb` put aside). Flip on sw11
  (`flip_screen`), as Congo Bongo and BurgerTime.
- F. Controls: stick or arrows, fire or Left Ctrl (spray), btnU coin, btnL/btnR
  start 1/2, player 2 on player 1. Test (held several seconds): btnD and F2 (shell
  SPEC section 13). `joy8way` and `shortpulse`: core patch moving both from
  `Arcade-DonkeyKong3.sv` to `rtl/` files (added to `files.qip`), used by `emu` and
  the wrapper (one copy, as Lady Bug `joyonedir`).
- G. DIP bank 1 (lives, extra life, additional life, difficulty): MRA default `00`
  xor sw0-sw7. Bank 2 constant `00` (1 coin 1 credit, test off, upright).
- H. Sets: `dkong3` only. Clones `dkong3b`, `dkong3j` (local zips, no MRA) not
  proposed.
- I. Audio: 16 bits signed, `SYS_MHZ` from `clk_sys`; reset mute as `emu`
  (wrapper).
- J. Timing constraints: the SDC crossings as XDC (`set_max_delay -datapath_only`
  on the synchronizer inputs, `set_false_path` to the reset synchronizers), clock
  groups for the three domains; generated clocks for the logic-made clocks found at
  `make elab`.
- K. License: no upstream root `LICENSE`; port MIT `LICENSE` at the root, list of
  third-party licences (gaz68 core without a stated licence, T80 and T65
  BSD-style, `apu.sv` GPL-3.0). The GPL-3.0 part makes the bitstream a combined
  GPL-3.0 work: README and LICENSE state it.
- L. No high score (none upstream), no pause.

### 3a. Base port (2026-12-14)

- Deviation from A, recorded as a refactor (org rule): no `ROM_INIT` core patch. The
  Basys 3 build uses a derived copy `dkong3_roms_vivado.v` of `rtl/dkong3_roms.v`
  (`DERIVED`, as `dpram_vivado.vhd`): `DLROM` gets a parameter `INIT_FILE`
  (`$readmemh`), each of the 16 ROM/PROM instances names its file. The MiSTer files
  stay unchanged (no flag through `dkong3_top`, `dkong3_main`, `dkong3_adec`,
  `dkong3_video`, `dkong3_vram`, `dkong3_obj`, `dkong3_col_pal`, `dkong3_sound`, nine
  ROM modules); `rom_mem.v` not needed. In the copy `DLROM`/`DLROMB` `AW`, `DW` get
  defaults (a parameter without a default is SystemVerilog).
- Core patches: `dkong3_input_helpers` (`joy8way`, `shortpulse` moved unchanged from
  `Arcade-DonkeyKong3.sv`, added to `files.qip` before it), `fork_gitignore`,
  `readme_basys3_section`. Creation patches: `joy8way_new`, `shortpulse_new`,
  `fork_makefile` (Mr. Do! form, one set), `fork_license` (Lady Bug form, APU GPL-3.0
  noted), `dkong3_basys3_readme`, `dkong3_build_tcl`, `dkong3_roms_sh`,
  `dkong3_roms_py`.
- `machine.conf`: MMCM D 5, M 43, O0 35 (24.571 MHz), O1 40 (21.5 MHz), O2 43 (20
  MHz). `DERIVED` `dpram.vhd:dpram_vivado.vhd`, `dkong3_roms.v:dkong3_roms_vivado.v`.
  `B3_SHELL=1`. No `B3_COMMON`.
- `dpram_vivado.vhd`: the RAM part of the Donkey Kong copy (no ROM, no package).
- ROM generator `make_dkong3_roms.py`: index 0 through a model of the `DLROM` write
  decode (`dn_addr[16:0]`), 16 `.mem` files (1C, 2N low nibble), package
  `dkong3_roms_pkg` (`DIP_DEFAULT_1`, `DIP_DEFAULT_2`, MRA `00,00`).
- Wrapper `dkong3_basys3.vhd`: `clk_wiz_0` three outputs; `clk_main_div` (20 MHz / 5,
  high 2 of 5) on a BUFG as `I_CLK_4M`; `joy8way` on U/D/L/R, `shortpulse` on coin;
  `I_SW1`/`I_SW2` as `emu` (player 2 on player 1); test = btnD (2-FF synchronized,
  shell `btnD` '0') or F2 (`fn_pulse(1)`); DIP bank 1 `DIP_DEFAULT_1 xor sw(7:0)`,
  bank 2 `DIP_DEFAULT_2`; `flip_screen` sw11; `dn_*`, offsets 0; `HBLANK` 8-pixel
  delay and 85 ms reset mute as `emu`; shell `AUDIO_BITS` 16 signed, `SYS_MHZ` 24,
  `clk_vid` = `clk_sys`, `expand6`.
- XDC: Pengo master file; generated clock `clk_main` (`clk_main_div_reg`, `-edges {1
  5 11}`); the SDC crossings as `set_max_delay -datapath_only 46.5` to the
  synchronizer inputs in `dkong3_sound` and `set_false_path` to the reset
  synchronizers in `dkong3_top` (cell names by pattern, to confirm in the first
  build). Other clock pairs timed as related MMCM clocks (as Quartus with
  `derive_pll_clocks`).
- Project: `.xpr` from the Lady Bug form, 56 sources (qip order).
  `dkong3_adec.v`, `dkong3_dma.v`, `dkong3_sound.v`, `dkong3_vram.v` as
  SystemVerilog (`SFType="SVerilog"`): declarations in unnamed blocks (Synth 8-1873,
  found by `make elab`), as Donkey Kong. No SystemVerilog keywords in them. No core
  change.
- `make audit`: 11 VHDL inputs left open from Verilog (Vivado ties them to 0):
  `enable_b` of the single-port `dpram` instances (port B unused), `DLROMB` (not
  instantiated), T65 `Abort_n` (unused in `T65.vhd`), `SO_n` (edge detector, a
  constant 0 gives no edge). No change.

### 3b. First build and hardware test (user, 2026-12-14)

- Hardware (user, verbatim): "works as advertised." (picture, sound, controls, DIP
  switches, test mode).
- Build: 4,367 LUTs (21 %), 24.5 block RAM tiles (49 %), 1 DSP. Synthesis of the four
  SystemVerilog files and `apu.sv` passed. One critical warning (Timing 38-282,
  timing failed); the XDC cell patterns matched (no XDC critical warning).
- Timing: WNS -11.113 ns, 60 failing endpoints, all `clk_out2` (sound, 21.5 MHz) to
  `clk_out1` (24.571 MHz): the core sample `O_SOUND_DAT` (APU registers on
  `I_SUBCLK`) into the shell audio gain register (`shell/gain_prod_reg`) without a
  synchronizer (requirement 5.8 ns, the closest edge pair). WHS 0.050 ns. Intra-clock
  slack positive on all clocks. On MiSTer the sample goes to the framework audio path
  (other clock).
- Fix (wrapper): the sample is held every 32 sound clocks (672 kHz) with a toggle;
  `clk_sys` takes it when the 2-FF synchronized toggle changes (sample stable 32 sound
  clocks). XDC: `set_max_delay -datapath_only 40.0` on `xfer_tog` to `tog_meta` and
  `sample_hold` to `sample_sys`. `make diffs`, `make elab`, `make check` passed.
- Rebuild (user, 2026-12-14): "rebuilt, timing met, sound good". Routed WNS 15.646
  ns, WHS 0.047 ns, 0 failing endpoints.
- Logic-made clocks unconstrained (`check_timing` no_clock 208 pins): roots
  `dkong3/hv/H_CNT_r_reg[0]` (`W_CLK_12M`), `H_CNT_r_reg[1,3,10]`, `V_CLK`,
  `V_BLANK`, `vid/sprites/CLK_3E`, `CLK_4L`, `W_4L_Q`, `W_5F2_Q[0,2]`. As Donkey Kong
  (open item there): not declared; paths from and to them are not timed.

Open:

- Generated clocks for the logic-made clocks (as Donkey Kong, open).
- MiSTer build (`make quartus`): not run.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-14 | clone, survey, plan          | decisions A-L open           |
| 2026-12-14 | decisions A-L                | approved, C1 (user)          |
| 2026-12-14 | `make roms`                  | 16 ROM files equal the zip   |
| 2026-12-14 | `make elab`                  | Synth 8-1873 in 4 files, set |
|            |                              | SystemVerilog; then pass     |
| 2026-12-14 | `make audit`                 | 11 open inputs, reviewed     |
| 2026-12-14 | `make check`                 | pass                         |
| 2026-12-14 | bitstream (user)             | WNS -11.113 (audio crossing) |
| 2026-12-14 | hardware (user)              | pass                         |
| 2026-12-14 | audio transfer fix (3b)      | elab, check pass             |
| 2026-12-14 | rebuild, hardware (user)     | WNS 15.646, WHS 0.047; sound |
|            |                              | good                         |
