# Mr. Do! (MiSTer) Basys 3 port: porting specification

Status: base port written (2026-12-14): core split, Basys 3 project, ROM generator;
`make elab`, `make audit`, `make check` passed, ROM files equal the zip. Bitstream and
hardware test open (user). Selected from `forks/MiSTer-devel/SURVEY.md` section 7.3,
rank 11 (user, 2026-12-13: "clone mrdo and survey it"); decisions A-H approved as
proposed (user, 2026-12-14: "sounds like the way to go").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-MrDo_MiSTer>                   |
| Commit     | `3d60852b205ded0876a3c5c604786929ae8df4e1` (2025-07-25)                |
| SRC_DIR    | `rtl`; root files `Arcade-MrDo.sv`, `files.qip` changed by patches     |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-MrDo.sv` is the MiSTer `emu`, and it    |
|            | also holds the core logic (section 2)                                  |
| Romsets    | one MRA, `releases/Mr. Do!.mra`, set `mrdo`                            |
| License    | root `LICENSE` GPL-2.0; T80 BSD-style; `SN76496.v` (c) MiSTer-X;       |
|            | other `rtl/` files without headers                                     |

Fork tree: `MiSTer-devel/Arcade-MrDo_MiSTer`, cloned 2026-12-13, branch
`Port-to-Basys-3` from `main` at the commit above. Meta directory
`forks/MiSTer-devel/Arcade-MrDo_MiSTer`. Upstream archive pinned in `machine.conf`
(SHA-256 of the GitHub zip of `3d60852`). Last core change upstream 2022-03-04
(`Arcade-MrDo.sv`, `rtl/`), last `sys` update 2023-03-13.

## 2. Survey (2026-12-13)

- Core: Mr. Do! by Darren Olafson (2021), a model of the Universal board. Verilog and
  SystemVerilog, T80 VHDL. No core module: the game logic (video, sprites, CPU
  decode, ROM and RAM instances, sound) is written inside `emu` in `Arcade-MrDo.sv`
  (lines 242-1527), beside the MiSTer parts (`hps_io`, `arcade_video`,
  `screen_rotate`, `pll`, `pause`, `hiscore`). All earlier MiSTer ports had a core
  module below `emu`, so the wrapper did not use `emu`; here a core module has to be
  made (decision A).
- Files (`files.qip`): `Arcade-MrDo.sv`, `rtl/SN76496.v`, `rtl/ttl74.v`,
  `rtl/ttl161.v`, `rtl/video_timing.v`, `rtl/secret_pal.v`, `rtl/t80/` (T80, T80pa,
  ALU, MCode, Reg; T80 version 350), `rtl/hiscore.v`, `rtl/pause.v`, and Quartus
  `altsyncram` wrappers `rom_8k`, `rom_4k`, `rom_32b`, `ram_dp_1k`, `ram_dp_4k` (`.qip`).
  `rom4k.v` and the `*_bb.v` files are not in the project.
- CPU: T80pa, `CLK` `clk_8M`, `CEN_p` `clk_4M` (a clock used as clock enable), `INT_n`
  low on line 208 (`vert_int_n`, no acknowledge), `WAIT_n` from pause.
- Sound: two `SN76496` (MiSTer-X), clocked by `clk_4M`, asynchronous reset; output
  `sound1 + sound2` 9 bits, `AUDIO_L/R` the upper 8 bits twice, unsigned, mono.
- Protection: `secret_pal` (PAL16R6 U001 model), clocked by `gfx_fg_ram0_wr |
  gfx_fg_ram1_wr` (two `clk_4M` registers ORed: a logic-made clock); read at 0x9803.
  The MRA part `j2-u001` (PAL dump) is in the image but not decoded.
- Video: 12-bit RGB (4 bits per channel, from 8-bit level tables), registered on
  `clk_5M`. `video_timing.v`: 312 x 262 at 4.9 MHz, counters `ttl161` (asynchronous
  clear) clocked by `~clk_5M` and by `hx`, `ttl74` clocked by `h[3]`; syncs active
  high, `hs_offset` (MiSTer H adjust). Vertical game, `rotate_ccw` (MRA: vertical ccw).
  Flip: `user_flip` from DIP bank 2 bit 0 ("not in original hardware") and the
  cocktail flip register at 0x9800.
- Clocks: PLL 98 MHz (`clk_98M`) and 49 MHz (`clk_sys`, only DIP download, `pause`,
  `hiscore`, ROM download). `clk_10M` (9.8), `clk_5M` (4.9), `clk_8M` (8.17), `clk_4M`
  (4.083) are registers toggled by counters on `clk_98M` (no reset of `clk8_count`) and
  are used as clocks, both edges: `posedge clk_10M` (sprites, tiles), `posedge clk_5M`
  (RGB), `posedge clk_4M` (CPU decode, inputs, sound), `~clk_4M`, `~clk_5M`,
  `~clk_10M` (block RAM read clocks, `video_timing`). Logic-made clocks in total:
  `clk_10M`, `clk_5M`, `clk_8M`, `clk_4M`, `hx`, `h[3]`, the `secret_pal` strobe.
- MAME (`universal/mrdo.cpp`): Z80 and both SN76489 at 8.2 MHz / 2 = 4.1 MHz; screen
  19.6 MHz / 4, 312 x 262. Upstream: 98 / 24 = 4.083 MHz (0.4 % low), pixel 98 / 20 =
  4.9 MHz (exact). The Basys 3 MMCM gives 98 MHz exactly (VCO 980 MHz, 100 / 5 x 49),
  and 19.6 MHz for the scan doubler from the same VCO.
- ROM download (MRA index 0): `ioctl_addr[15:12]` selects the ROM: 0x0000-0x7FFF four
  8 KB CPU ROMs (a4, c4, e4, f4), 0x8000-0xDFFF six 4 KB graphics ROMs (s8, u8, r8,
  n8, h5, k5), 0xE000/0xE020/0xE040 the 32-byte PROMs u02, t02 (palette), f10 (sprite
  colour). j10 (timing, 0xE060) and j2-u001 (0xE080) are not decoded. DIP switches:
  index 254, `sw[0]` DSW1, `sw[1]` DSW2, `sw[2][0]` flip; MRA default `FF,FF`.
- Vivado issues found by reading (to confirm with `make elab`):
  - `rgb_comp`: declared `wire`, assigned in `always @(posedge clk_5M)`.
  - T80: `ioq and x"7"` (`T80.vhd:613`) and `u0 : work.T80` (`T80pa.vhd:112`): the
    Time Pilot patches `t80_vector_widths`, `t80s_entity_keyword` apply in content
    (path `rtl/t80/`, re-recorded).
  - `altsyncram` wrappers: replaced by inferable Vivado modules (as `dpram_dc_vivado`).
  - `!==` in synthesizable code (`spr_ram_data !== 0`, `fg !== 0`, `h[2:0] !== 7`,
    `v !== 208`): synthesized as `!=` by Vivado, warning only (to check).
- Inputs: `p1 = ~{0, start2, start1, fire, up, right, down, left}`, `p2 = ~{coin, 0,
  0, fire2, ...}`; player 2 on player 1 (`joy = joystick_0 | joystick_1`). MAME
  `P2` bit 7 is COIN2: the core's one coin is COIN2. No service input on the board.
- DIP switches (MRA, MAME): DSW1 difficulty (bits 0-1), rack test (2, cheat), special
  (3), extra (4), cabinet (5, 1 = cocktail), lives (6-7); DSW2 coin B (0-3), coin A
  (4-7). The MRA default `FF` sets cocktail; MAME's default DSW1 is `DF` (upright).
- High scores (`hiscore.v`, CPU RAM port B), pause (`pause.v`): MiSTer features.
- Resources (estimate): ROM 56 KB + 96 bytes; RAM 4 KB CPU, 5 x 1 KB tile/sprite
  (dual port), sprite line buffers 2 x 256 x 4 bits (registers or LUT RAM). About
  35 RAMB18 (18 block RAM of 50). T80 about 2500 LUT, video logic small. DSP 0.
- Local romsets (`~/Documents/roms`): `mrdo.zip` (14 files; no `j2-u001`, an older
  MAME set; not needed, not decoded). Clones: `mrdofix.zip`, `mrdot.zip`, `mrdoy.zip`,
  `mrdu.zip`, `mrlo.zip` (MAME parents/clones, possible `SET` later as TP84 3b).

## 3. Plan and decisions

Decisions (user, 2026-12-14, all as proposed):

- A. Core module: core patch, the game logic moved from `emu` to `mrdo_core`
  (refactor, preferred over a derived copy or `emu` with stubs: one copy of the logic
  for both boards).
- B. Clocks: upstream logic-made clocks kept, declared as XDC generated clocks.
  Conversion to clock enables (`AGENTS.md` hard rule) only on timing or hardware
  failure.
- C. Picture sideways (not rotated).
- D. Controls: stick or arrows (4-way), stick fire or Left Ctrl, btnU coin, btnL/btnR
  start 1/2, player 2 on player 1, btnD unused (`btnD => '0'` to the shell).
- E. DSW1 default `DF` (MAME, upright), sw0-sw7 invert it; DSW2 fixed `FF`.
- F. High scores not saved, no pause.
- G. Upstream clock rates (CPU and sound 4.083 MHz, pixel 4.9 MHz).
- H. `SRC_DIR=rtl`: `corepatch` and `check` handle repository-level files outside
  `SRC_DIR` (base from the archive, restored before patching), so no change.

### 3a. Base port (2026-12-14)

Core patches (`patches/`):

- `mrdo_core_new`: `rtl/mrdo_core.sv` (new), the game logic of `emu`.
- `mrdo_core_split`: `Arcade-MrDo.sv`, `files.qip`; `emu` instantiates `mrdo_core`.
- `mrdo_rom_init`: `rtl/rom_8k.v`, `rom_4k.v`, `rom_32b.v`, parameter `INIT_FILE`.
- `t80_entity_keyword`: `rtl/t80/T80.vhd` (mcode, alu, Regs), `T80pa.vhd` (u0).
- `t80_vector_widths`: `rtl/t80/T80.vhd`, `ioq` mask 9 bits (Time Pilot patch).
- `fork_gitignore` (`.gitignore`), `readme_basys3_section` (`Readme.md`).
- New files: `fork_makefile` (`Makefile`), `fork_license` (`basys3/LICENSE`),
  `mrdo_basys3_readme`, `mrdo_build_tcl`, `mrdo_roms_sh`, `mrdo_roms_py`
  (`basys3/`).

- Split (refactor, decision A): `mrdo_core.sv` holds lines 242-282 (clock dividers),
  343-357 (input registers), 387-403 (video wires), 430-1527 (video timing to RAMs)
  of upstream `emu`, unchanged except: ports (`reset_clk` for the divider reset, as
  VHDL is case-insensitive and `RESET`/`reset` clash; `dsw1_in`, `dsw2_in`,
  `user_flip_in` for `sw[0]`, `sw[1]`, `sw[2][0]`), `rgb_comp`, `hbl_hx`, `vbl`,
  `hsync`, `vsync`, `sound_mix`, `clk_5M`, `hs_data_out` as outputs. Vivado fixes in
  the moved code: net type `wire` on the ports (`default_nettype none`, VRFC 10-845),
  `rgb_comp` `output reg` (was `wire`, assigned in `always`), `.Stop()` removed from
  the T80pa instance (no such port, VRFC 10-8333). `emu` keeps `hps_io`, `pll`,
  `pause`, `screen_rotate`, `arcade_video`, `hiscore`, the DIP register `sw`, the
  joystick mapping, reset and `AUDIO_*`. The SDC has no hierarchical names
  (`derive_pll_clocks` only), so the MiSTer constraints are unchanged.
- ROMs: `mrdo_core` parameter `ROM_INIT` (default 0) passes `mrdo_<part>.mem` as
  `INIT_FILE` to the 13 ROM instances (`""` with 0). The Quartus modules accept and
  ignore `INIT_FILE` (MiSTer unchanged). Basys 3: `mrdo_mem_vivado.v` (`NEW_SRCS`,
  `basys3/mrdo_mem_vivado_new.patch`) with the same module names and ports:
  `rom_*` simple dual port, `$readmemh` when `INIT_FILE` is set, write port kept
  (tied off by the top); `ram_dp_*` true dual port, write-first per port (altsyncram
  `NEW_DATA_NO_NBE_READ`). The Quartus wrappers are not in the Vivado project.
- ROM generator (`make_mrdo_roms.py`): the MRA image through a model of the
  `ioctl_addr` chip selects; parts at image offset 0xE060 and above (j10, j2-u001)
  are not decoded and may be missing (local `mrdo.zip` lacks j2-u001: notice, then
  skipped). 13 `.mem` files. No set selection (`SET`): one set.
- Wrapper `mrdo_basys3.vhd`: `mrdo_core` (`ROM_INIT => 1`), `clk_98M` and `clk_sys`
  both 98 MHz, `reset_clk '0'` (dividers free-running from configuration), game
  reset from the shell, `hs_offset "0000"`, `user_flip_in '0'`, download, pause and
  high score ports tied off. Shell: `SYS_MHZ 98`, `clk_vid` 19.6 MHz, `SYNC_HIGH`
  true, `AUDIO_BITS 8` unsigned (`sound_mix[8:1]`), RGB `expand6` of 4 bits, `hblank`
  `hbl_hx`, `vblank` `vbl`.
- XDC: Gyruss pin set; generated clocks `clk_10m` (/10), `clk_8m` (/12), `clk_5m`
  (/20), `clk_4m` (/24) on the divider registers; `hx` (`-edges {2 114 626}` of
  `clk_5m`: high 56, low 256 pixels, on the falling edge) and `h3` (`-edges
  {2 18 34}`: modelled as 16 pixels, real rising edges at least 16 apart). The
  `secret_pal` clock (OR of `gfx_fg_ram0_wr`, `gfx_fg_ram1_wr`) has no definition
  (data-dependent strobe; unconstrained as upstream). Pin names are synthesis names,
  to confirm at the first build.
- Project: T80 files as VHDL 2008, `mrdo_core.sv`, `SN76496.v`, `ttl74.v`,
  `ttl161.v`, `video_timing.v`, `secret_pal.v`, 13 ROM files, top `mrdo_basys3`.

Open for the first build:

- Generated clock pin names found (`core/clk_*_reg`, `core/video_timing/k3a_q_reg`,
  `core/video_timing/v4/q_current_reg[3]`), timing (WNS, WHS) at 98 MHz with the
  derived clocks, `check_timing` (the `secret_pal` registers without clock).
- RGB register on `clk_5M` sampled by the shell at 98 MHz and the scan doubler at
  19.6 MHz (phase, Centipede 3c).
- Protection (`secret_pal`): level start passes the check.
- MiSTer build (`make quartus`, Quartus 17.0) of the split: not run (user decision on
  the run time).

### 3b. Keyboard not working (user, hardware, 2026-12-14)

- Symptom: joystick works, keyboard does not.
- Cause: `io_ps2_keyboard` timeout of 5000 ticks is 51 us at 98 MHz, shorter than a
  PS/2 bit (60 to 100 us). Fix in the shell: `forks/shell/SPEC.md` section 21
  (timeout 9800 ticks here, other ports unchanged).
- `make elab`, `make check` passed (Mr. Do!, Gyruss). Hardware (user, 2026-12-14):
  keyboard works.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-13 | clone, survey, plan          | decisions A-H open           |
| 2026-12-14 | decisions A-H                | approved as proposed (user)  |
| 2026-12-14 | `make elab`                  | pass (width, timescale warn) |
| 2026-12-14 | `make audit`                 | pass (no unconnected inputs) |
| 2026-12-14 | `make roms`                  | 13 files equal the zip       |
| 2026-12-14 | `make check`                 | pass                         |
| 2026-12-14 | bitstream, hardware (user)   | picture, sound, stick pass;  |
|            |                              | keyboard fail (3b)           |
| 2026-12-14 | keyboard timeout (3b)        | elab, check pass             |
| 2026-12-14 | rebuild, keyboard (user)     | pass                         |
