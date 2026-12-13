# Time Pilot (MiSTer) Basys 3 port: porting specification

Status: black screen (section 4) traced to Vivado tying unconnected T80s inputs to 0
(section 5): core patch `vivado_t80s_inputs`. Build and hardware test passed (user,
2026-11-24). Assumptions A-H of section 3 confirmed (user, 2026-11-24).

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-TimePilot_MiSTer>              |
| Commit     | `5a148e2b2a94ddfbcaef4348f4416a4ed15cec7c` (2025-12-09)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-TimePilot.sv` is the MiSTer `emu`        |
| Romsets    | one MRA, `Time Pilot.mra`, set `timeplt`                               |

## 2. Survey (2026-11-21, clone by the agent on user request)

- Core: Time Pilot by Ace (2021), SystemVerilog, MIT: a new design (README credits:
  original core design by Dar). Not the Dar VHDL core the Pooyan port derives from
  (assumed before the clone, corrected). Top `rtl/TimePilot.sv`, main
  board `TimePilot_CPU.sv` (T80s, Konami customs `k082` video timing, `k083`, `k501`,
  `k502`, `k503`, `k526`, `k528` in `rtl/custom/`), sound board `TimePilot_SND.sv`
  (T80s, two `jt49`, filters), `jtframe_frac_cen.v`, ROMs in `ram_rom/rom_loader.sv`
  (one module per ROM, `dpram_dc` instances), RAM `spram.vhd` (inferable).
- Clocking: one clock, `clk_49m` (49.152 MHz, MiSTer PLL), clock enables for the CPUs,
  pixel (`cen_6m`, 6.144 MHz) and sound (`jtframe_frac_cen` 30/824: 1.7897 MHz). The
  MiSTer `underclock` option reconfigures the PLL (status bit 21, default off).
- `k503`: with the macro `MISTER_K503` (set in the Quartus project, `VERILOG_MACRO
  "MISTER_K503=1"`) the sprite latches run on `clk_49m`, without it on `h_cnt[2]`
  edges (a logic-made clock). With the macro: no logic-made clock in the core.
- ROM loading: at run time (`ioctl_addr`, `ioctl_index` 0) into `dpram_dc` (Quartus
  `altsyncram`, generic `init_file` already present, default " "). Decode in module
  `selector` (address ranges). MRA download image (53824 bytes):

| Image         | Part         | Module            | Size   |
|---------------|--------------|-------------------|--------|
| 0x0000-0x1FFF | tm1          | `eprom_1`         | 8 KB   |
| 0x2000-0x3FFF | tm2          | `eprom_2`         | 8 KB   |
| 0x4000-0x5FFF | tm3          | `eprom_3`         | 8 KB   |
| 0x6000-0x7FFF | tm6          | `eprom_4` (tiles) | 8 KB   |
| 0x8000-0x9FFF | tm4          | `eprom_5` (spr.)  | 8 KB   |
| 0xA000-0xBFFF | tm5          | `eprom_6` (spr.)  | 8 KB   |
| 0xC000-0xCFFF | tm7          | `eprom_7` (sound) | 4 KB   |
| 0xD000-0xD0FF | timeplt.e12  | `tile_lut_prom`   | 256    |
| 0xD100-0xD1FF | timeplt.e9   | `sprite_lut_prom` | 256    |
| 0xD200-0xD21F | timeplt.b5   | `color_prom_1`    | 32     |
| 0xD220-0xD23F | timeplt.b4   | `color_prom_2`    | 32     |

- LUT PROMs: 4-bit data on an 8-bit `dpram_dc` (default `width_a`), port widths differ
  in the instance (to check in elab and synthesis).
- T80: `T80.vhd` line 601 `ioq and x"7"` (9-bit and 4-bit operands): Vivado Synth
  8-509, as Pooyan (patch `t80_vector_widths` there).
- Quartus file types: `tp_lpf_light/medium/heavy.v` as SystemVerilog, other `.v` as
  Verilog, VHDL 2008.
- DIP switches: 16 bits, `dip_sw = {~sw[1], ~sw[0]}`, MRA default `00,34`: `sw[0]`
  coinage A and B, `sw[1]` lives (bits 0-1), cabinet (bit 2, 1 upright), bonus (bit 3),
  difficulty (bits 4-6), attract sound (bit 7).
- Inputs: active low into the core, two joysticks, fire, coin 1/2, start 1/2, service.
- Video: 5 bits per colour, weighted to 8 bits in the MiSTer top (Paulb-nl table),
  syncs active low (`n_hsync`, `n_vsync` of `k082`), blanking active high. Vertical
  game (cw). `h_center`, `v_center`: MiSTer menu.
- Audio: signed 16-bit. Reset input active low.
- Hiscore, pause: MiSTer features, tied off.
- Local romset `~/roms/timeplt.zip`: the 11 MRA parts present.
- Vivado rejects (found by `make elab`, accepted by Quartus): procedural assignments
  to `wire` signals (`TimePilot_SND.sv`: `timer_val`, `ay*_sound`, VRFC 10-1280),
  output ports connected to concatenations with constant bits (`k526` `ROM`,
  `color_prom_1` `DATA`, `jtframe_frac_cen` `cen`, VRFC 10-3423), `T80s.vhd` instance
  `u0 : work.T80` (VRFC 10-2945).
- Found in the first build (black screen, 2449 LUTs, 1040 registers): signals used in
  a port connection or continuous assignment before their declaration. Vivado makes
  an implicit 1-bit net there (Synth 8-992, 13 signals: `z80_Din`, `k501_Din`,
  `sound_Din`, `vram_wram_A`, `sprite_lbuff0_D`, `sprite_lbuff1_D`, `n_wait`,
  `n_k501_enable`, `n_vram_wram_wr`, `vram_wram_sel`, `n_nmi`, `sprite_k083_flip`,
  `n_irq`), so the CPU data buses were 1 bit wide. `make elab` (`xelab`) resolves the
  later declaration and does not show it. Forward references in expressions only
  (Synth 8-6901 without 8-992) are resolved by Vivado (as `sd_out` in
  `scandoubler_new.v`).
  Correction (2026-12-13): the 1-bit claim was not confirmed. Cell counts were
  unchanged with `vivado_declare_first` (status 2026-11-23), the black screen was the
  T80s inputs (section 5), and Crystal Castles, Donkey Kong and DK Jr pass on hardware
  with 8-992 on multi-bit buses. User decision (2026-12-13): `vivado_declare_first`
  removed (also in Time Pilot '84), `TimePilot_CPU.sv` and `TimePilot_SND.sv`
  declarations as upstream. Fork tree recreated by `make port` (clone at the pinned
  commit), patch reversed, `make check` and `make elab` pass.

## 3. Plan and assumptions

Approach as the Berzerk and Moon Patrol ports, on the shared shell.

Assumptions (confirmed by the user, 2026-11-24):

- A. Fresh and independent port, one set, no `SET` variable.
- B. Clocks: one MMCM, `DIVCLK_DIVIDE` 3, `CLKFBOUT_MULT_F` 29.5 (VCO 983.33 MHz),
  49.1667 MHz (/20, `clk_49m`, 0.03 % above 49.152 MHz) and 24.5833 MHz (/40, scan
  doubler, 4 x the 6.146 MHz pixel rate). No `underclock` (input 0).
- C. Verilog define `MISTER_K503=1` in the project (as Quartus): no logic-made clock,
  no generated clock in the XDC.
- D. Core changes: parameter `ROM_INIT` (default 0) through `TimePilot`,
  `TimePilot_CPU`, `TimePilot_SND` and the ROM modules of `rom_loader.sv`, `init_file`
  names `tp_ep1`-`tp_ep7`, `tp_tl`, `tp_sl`, `tp_cp1`, `tp_cp2` with `ROM_INIT`, " "
  (upstream) without. T80 vector widths fixed (Pooyan patch, own file path).
- E. `dpram_dc_vivado.vhd` (DERIVED): inferable dual-port RAM, ROM contents from the
  `make roms` files by `init_file` name (`rom_mem.v`).
- F. DIP switches: sw0-sw7 XOR the MRA default of `sw[1]` (lives, cabinet, bonus,
  difficulty, attract sound), coinage `sw[0]` at its default (1 coin 1 credit).
- G. Colours: the MiSTer weighting table to 8 bits, the upper 6 bits to the shell.
- H. Player 2 on the player 1 controls. Service not wired. Changed (user,
  2026-11-24): service on btnD (held), as Missile Command self test: the top
  synchronizes btnD and passes '0' as `btnD` to the shell. Coin on btnU and key 5.

## 3a. Base port

- `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, `CLK_MHZ=49.16667`,
  `CLK2_MHZ=24.58333`, `MMCM_D=3`, `MMCM_M=29.5` (first fractional multiply),
  `MMCM_O0=20`, `MMCM_O1=40`, `DERIVED=ram_rom/dpram_dc.vhd:dpram_dc_vivado.vhd`,
  `NEW_SRCS="rom_mem.v"`, `B3_SHELL=1`.
- Core patches: `timepilot_rom_init` (assumption D), `t80_vector_widths`,
  `vivado_declare_first` (the 13 signals declared after the port list; removed
  2026-12-13, section 2),
  `t80s_entity_keyword`, `snd_procedural_logic` (`wire` to `logic`),
  `vivado_output_ports` (vector wire on the port, used bits assigned; named to sort
  after `timepilot_rom_init`, whose lines its context holds), `readme_basys3_section`
  (`README.md`).
- `make roms` (`basys3/tools/make_timepilot_roms.sh`, `.py`, from Moon Patrol):
  download image routed through a model of `selector`, coverage checked.
- `dpram_dc_vivado.vhd`: generics and ports of `dpram_dc.vhd`, inferable RAM or
  `rom_mem` by `init_file` name (package `timepilot_roms_pkg`).
- Wrapper `timepilot_basys3.vhd`: MMCM, `TimePilot` by component declaration
  (SystemVerilog module), DIP switches and inputs as the MiSTer top, colour weighting
  `weight6`, shell (`AUDIO_BITS => 16`, `AUDIO_SIGNED`, `clk_sys` 49.167 MHz,
  `clk_vid` 24.583 MHz, syncs active low).
- XDC: the Berzerk XDC without generated clocks.
- `.xpr` derived from the Burger Time project (scratchpad script): `files.qip` list
  without the MiSTer top, `hiscore.v`, `pause.v`, `dpram_dc.vhd`. VHDL as VHDL 2008,
  `tp_lpf_*.v` as `SVerilog`, `<Define Name="MISTER_K503" Val="1"/>` in `sources_1`.
- Dev tools: `file_types.tcl -define`, `xpr_elab.py` passes the project defines to
  `xvlog` (`forks/SPEC.md`).
- `.gitignore`: upstream equal to Pengo's, Pengo `fork_gitignore.patch`. `LICENSE`:
  upstream list Ace, T80, JT49 (Jotego), filters (Gregory Hogan), ROM loader.
- Checks: `make roms` (11 ROM files equal the zip parts), `make elab` passed (width
  mismatch and unconnected port warnings of upstream instances: the 4-bit LUT PROMs
  on 8-bit `dpram_dc`, constant port widths), `make check` passed.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-21 | survey, plan                 | assumptions to the user      |
| 2026-11-21 | base port (3a)               | elab, check, build by user   |
| 2026-11-23 | build, hardware test (user)  | black screen. Cause: Synth   |
|            |                              | 8-992 implicit 1-bit nets    |
| 2026-11-23 | `vivado_declare_first`       | elab, check passed, build by |
|            |                              | user                         |
| 2026-11-23 | build, hardware test (user)  | black screen, cell counts    |
|            |                              | unchanged (8-992 not the     |
|            |                              | cause). Sound Z80 and ROM    |
|            |                              | removed by synthesis, main   |
|            |                              | board present. On hold       |
|            |                              | (user). Open: sync or black  |
|            |                              | picture, simulation          |
| 2026-11-24 | board check (user)           | black picture, monitor sync  |
|            |                              | 640x480 61 Hz                |
| 2026-11-24 | top-level RTL sim, 3 frames  | Z80 runs, VGA lit frames 1-2 |
|            | (VRAM zeroed, section 5)     | (core picture present)       |
| 2026-11-24 | netlist sim (section 5)      | black, main Z80 BusAck after |
|            |                              | first opcode                 |
| 2026-11-24 | `vivado_t80s_inputs`, shell  | elab, check passed, build by |
|            | import updated               | user                         |
| 2026-11-24 | build, hardware test (user)  | pass                         |
| 2026-11-24 | service on btnD (H), README  | elab, check passed, build by |
|            | core changes bullet          | user                         |
| 2026-11-26 | hardware retest (user)       | pass, top at the left (shell |
|            |                              | SPEC section 17)             |
| 2026-12-13 | `vivado_declare_first`       | check, elab passed; build    |
|            | removed (section 2)          | and test by user             |
| 2026-12-13 | hardware retest (user)       | pass; committed              |

## 5. Black screen: simulation (2026-11-24)

- Scratch test benches in `~/tmp/tp_sim` (not tracked): top level, 100 MHz, all inputs
  released, VGA lit samples per frame. RTL from the `make elab` libraries, about 130 s
  per frame.
- RTL with the upstream `spram.vhd`: core RGB X (VRAM without initial value, X in
  xsim, 0 in the FPGA). With a simulation copy initialized to 0: VGA lit in frames 1
  and 2, the core draws.
- Netlist (funcsim of the user's synth_1 checkpoint, same test bench): VGA black in
  frames 0-2, as the hardware.
- Main Z80 (`E3`, T80s): fetches C3 (JP) at 0000, then `BusAck` 1 at 5.9 us and no
  further address. RTL: JP 07B1, then runs.
- Cause: `BUSRQ_n` and `INT_n` of `E3` are not connected in `TimePilot_CPU.sv`.
  T80s declares them with default '1'. Vivado ties unconnected inputs of a VHDL
  entity instantiated from SystemVerilog to 0, not to the defaults (xsim and Quartus
  use the defaults). Sound Z80 (`C8`, `TimePilot_SND.sv`): `WAIT_n`, `NMI_n`,
  `BUSRQ_n` the same, which is why synthesis removed it.
- Fix, core patch `vivado_t80s_inputs`: the unconnected inputs tied to 1 in both
  instances. Build and hardware test passed (user, 2026-11-24).
- Shell import `basys3_shell.vhd` updated to the shared shell (PS2_MOUSE option added
  after this port, `make check` reported the difference). The wrapper does not use
  the new ports.
- Other forks with SystemVerilog or Verilog instances of T80 entities (to check
  when ported): Donkey Kong (`dkong_top.v`), Kangaroo, Time Pilot '84
  (`TimePilot84_SND.sv`). Pole Position, DECO Cassette, SNK6502: own chip pools.
- Checks: `make check`, `make elab` passed (2026-11-24).
