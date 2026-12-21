# BluePrint (MiSTer) Basys 3 port: porting specification

Status: hardware pass (section 3c): blueprnt, saturnzi, grasspin. Romsets `blueprnt.zip`,
`saturnzi.zip`, `grasspin.zip` in `ROMDIR` (user update, 2026-12-17).

Selected outside the shortlist of `forks/MiSTer-devel/SURVEY.md` 7.3 (user,
2026-12-17: "How about blueprint?", from the agent's list of one-stick class A
cores). RodimusFVC core, same framework as Kyugo (`Arcade-Kyugo_MiSTer`).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-BluePrint_MiSTer>                |
| Commit     | `0b2bb3968e897783960e74300dcbfaab697feda6` (2026-12-13)                  |
| SRC_DIR    | `rtl`; root file `Arcade-BluePrint.sv` (MiSTer `emu`)                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project, SystemVerilog            |
| Board top  | none for the Basys 3; core `blueprint_dispatcher` (`rtl/`)               |
| Romsets    | `Blue Print.mra` (`blueprnt`), `Saturn.mra` (`saturnzi`),                |
|            | `Grasspin.mra` (`grasspin`), `_alternatives/_Blue Print/Blue Print       |
|            | (Jaleco).mra` (`blueprntj`)                                              |
| License    | no root `LICENSE`; headers: Rodimus MIT (dispatcher, boards, packages);  |
|            | `t80sv` BSD-style, `ay8910sv` BSD-3, `frac_cen` MIT (own LICENSE files)  |

## 2. Survey (2026-12-17, agent, clone `MiSTer-devel/Arcade-BluePrint_MiSTer`, branch `Port-to-Basys-3` from the commit above)

- Shared Rodimus files equal to the Kyugo port's upstream: `ram_rom/dpram_dc.sv`,
  `chip_pool_pkg.sv`, `t80sv_all.sv`, `ay8910sv.sv`, `ay8910sv_fleet.sv`,
  `frac_cen.sv`, `mister_custom/controllers.sv`.
- Core `blueprint_dispatcher.sv`: Z80 x2 (`t80sv`), AY-3-8910 x2, boards
  `BluePrint_CPU.sv` (main, video) and `BluePrint_SND.sv`; one clock `clk_40m`.
  - ROMs: 14 blocks of 4 KB from the MRA index 0 download (`ioctl_addr[15:12]`):
    0-5 main, 6-7 tiles, 8-A sprites R/B/G, B sound 1, D sound 2; block C not
    instanced (reads FF). `dpram_dc` per block, registered address, one clock to q.
  - RAM pool: 8 `dpram_dc` (2 KB, 1 KB x 3, 256 B x 4).
  - Ports: `p1_controls`, `p2_controls`, `dip_sw[15:0]`, `grasspin`, `crt_flip`,
    `h_center`, `v_center`, `pause`, `hs_*` (high score on work RAM port b), ioctl.
- Clocks (`BluePrint_CPU.sv`): pixel enable 5 MHz (40 / 8); CPU 3.5 MHz
  (`frac_cen` 7/80); sound board `frac_cen` from 40 MHz. Line 320 pixels, 264 lines:
  15.625 kHz, 59.2 Hz. Active area 256 x 224. Syncs active high.
- Colour: 5 bits per gun, resistor-weighted (MiSTer top `gun8`: 0x19, 0x24, 0x35,
  0x40, 0x4D), not binary.
- Sound: `sound` 16 bit signed.
- MiSTer top `Arcade-BluePrint.sv`:
  - PLL 40 MHz only.
  - Inputs through `controllers.sv`: `ctl_ids` (control ids from `joystick_0/1`),
    `ctl_joy4way` (`game_flags[0]`), `ctl_coin_impulse` (`game_flags[2]`),
    `ctl_port_map` (NP 6, `BASE_MODE` 1) maps ids to the port bits with the per-game
    tables of the MRA index 1 (`game_var`, `game_flags`, idle bytes, DIP selects,
    in-map). DIP bytes from the MRA `switches` (index 254).
  - `grasspin` = `game_var == 1`.
  - Not core: artwork (`rtl/art/`, DDR3 frame buffer), `screen_rotate`, `pause`,
    `hiscore`, rack test toggle.
- MRAs (config bytes, switches; Saturn setname `saturnzi`, read as `zi` in the
  first survey, corrected 2026-12-17):

  | Set        | game_var | flags | DIP default | Buttons | DIP bits used          |
  |------------|----------|-------|-------------|---------|------------------------|
  | `blueprnt` | 0        | 10    | 00 C3 D5    | 1       | 2, 9-14, 16-17, 19-21  |
  | `saturnzi` | 0        | 10    | 3D FD       | 2       | 1, 6-7, 9, 10          |
  | `grasspin` | 1        | 10    | 7F 9F       | 2       | 5-9, 13, 14            |

  All vertical (ccw), 8-way joystick, 2 players alternating.
- Local romsets: `blueprnt.zip` (12 files, all MRA CRCs). User update 2026-12-17:
  `saturnzi.zip` (13 files) and `grasspin.zip` (12 files), all MRA CRCs. Not
  local: `blueprntj.zip`.
- Line endings: CRLF only in `rtl/pll.v`, `rtl/pll/pll_0002.v` (not used).
- Block RAM estimate: ROMs 13 x 4 KB (13 tiles, 52 KB), RAMs about 4 tiles, shell
  2-4: about 20 of 50.

## 3. Plan and assumptions (approved, 2026-12-17)

Approved by the user, 2026-12-17: "yes proceed as planned".

Approach as the Kyugo port (same framework); the input path reuses the upstream
`controllers.sv` modules unchanged.

- A. Sets: `make roms SET=` (MRA setname): `blueprnt` (default), `saturnzi`
  (Saturn), `grasspin`, `blueprntj` (generated when the romset is present;
  not local, not tested).
- B. Clock: one MMCM, VCO 1000 MHz (100 x 10): 40 MHz core (O0 25), 20 MHz shell
  `clk_vid` (O1 50, 4 x the 5 MHz pixel rate). Exact, as MiSTer.
- C. ROMs: `DERIVED=blueprint_dispatcher.sv:blueprint_dispatcher_vivado.sv`: the 13
  ROM `dpram_dc` blocks replaced by `rom_mem.v` (`B3_COMMON`, `$readmemh`, one clock
  latency as `dpram_dc`; SDRAM-latency rule not involved, MiSTer uses block RAM);
  ioctl ports and download removed; block C reads FF as upstream.
  `DERIVED=ram_rom/dpram_dc.sv:dpram_dc_vivado.sv` (Kyugo copy, same source file) for
  the RAM pool. `make_blueprint_roms.py` writes one `.mem` per block and the package
  (config bytes, DIP default, switch table, `GRASSPIN`).
- D. Inputs: wrapper instantiates `ctl_ids`, `ctl_joy4way`, `ctl_coin_impulse`,
  `ctl_port_map` (NP 6, IDW 7, BASE_MODE 1) from `controllers.sv` with the package
  tables, as the MiSTer top. MiSTer joystick bits from the shell: directions (arrows,
  JXADC), button 1 (Left Ctrl, Space, JXADC fire, CX78+ left), button 2 (X, CX78+
  right; Saturn, Grasspin), coin, start 1/2 (keys, btnU/btnD, btnL/btnR). Player 2
  directions and buttons = player 1 (`joy1`), coin and start only on `joy0`
  (`ctl_ids` ORs `joy1[9]` into start 2). `kb` 0 (no `ctl_keyboard`).
- E. CX78+ two-button pad on sw12 (TP84 form, as Phoenix).
- F. DIP switches: sw0-sw11 take the MRA DIP bits in MRA order (generator table,
  up to 12 bits): `blueprnt` uses all 12; a switch up inverts its bit against the
  MRA default. Per-set table in `basys3/README.md`. No flip switch (all 12 switches
  are DIPs; cabinet DIP for cocktail).
- G. Video: `gun8` weights as the MiSTer top, top 6 bits per gun into the shell.
  Syncs inverted for the shell. `h_center`, `v_center` 0. Vertical (ccw):
  `crt_flip '1'` (Kyugo form, top of the picture on the left, shell SPEC 17).
- H. Sound: 16 bit signed into the shell.
- I. Not ported: pause (0), high score (`hs_*` tied off), artwork, rack test (id 0).
- J. Fork files: `Makefile` (`SET ?= blueprnt`), root `LICENSE` (Kyugo form),
  `README.md` section, `.gitignore` entries, `basys3/build.tcl`,
  `basys3/README.md`, `make_blueprint_roms.sh` / `.py`.

Steps: `machine.conf` (pin archive); meta seeded from Kyugo; derived dispatcher;
wrapper; `make roms` (`blueprnt`, `saturnzi`, `grasspin`), `make elab`, `make
audit`, `make check`; build and hardware test by the user.

## 3a. Base port

- `machine.conf`: `CLK_MHZ=40`, `CLK2_MHZ=20`, D 1, M 10, O0 25, O1 50; `DERIVED`
  dispatcher and `ram_rom/dpram_dc.sv`; `NEW_SRCS="blueprint_inputs.sv"`;
  `B3_COMMON="rom_mem.v"`; `B3_SHELL=1`; archive pinned
  (`ZIP_SHA256=5200eb83...2626`).
- Meta seeded from Kyugo (names `kyugo` -> `blueprint`); `fork_gitignore` applies
  unchanged (upstream `.gitignore` also lacks the final newline).
  `readme_basys3_section` rebased on `README.md` (Kyugo: `README.MD`).
- `blueprint_dispatcher_vivado.sv` (C): ROM `dpram_dc` blocks replaced by `rom_mem`
  (`MEM_FILE` `blueprint_rom<hex block>.mem`, `PORT_B` 0), ioctl ports removed.
  ROM file names checked with an xsim run (first byte of each of the 13 blocks).
- `dpram_dc_vivado.sv`: Kyugo derived patch, applies unchanged (same source file).
- `blueprint_inputs.sv` (new, D): `ctl_joy4way` x2, `ctl_coin_impulse` x2, `ctl_ids`,
  `ctl_port_map` (NP 6, IDW 7, BASE_MODE 1), control id vector as the MiSTer top
  (players 3-4, right sticks, rack test, keyboard ids 0).
- `make_blueprint_roms.py`: 13 `.mem` files (4 KB); package `blueprint_roms_pkg`
  (`GRASSPIN`, `GAME_FLAGS`, `PORT_IDLE`, `PORT_SEL`, `IN_MAP`, `DIP_BYTES`,
  `SW_BIT`). Prints the switch assignment.
- Wrapper `blueprint_basys3.vhd` (Kyugo form): `joy0`/`joy1` MiSTer bits, button 1
  Left Ctrl, Space, JXADC fire, CX78+ left; button 2 X, CX78+ right; DIP bytes
  `DIP_BYTES` with `sw(n)` XOR on bit `SW_BIT(n)`; `crt_flip '1'`; `gun8` weights,
  top 6 bits; shell `SYS_MHZ` 40, `SYNC_HIGH`, 16 bit signed.
- XDC: Kyugo copy (CX78+ pull-downs). `.xpr`: Kyugo file list edited (boards, inputs,
  `controllers.sv`, `rom_mem.v`, 13 `.mem` files).
- Licence: `controllers.sv` is not MIT (permissive, notice retained); `LICENSE` and
  `basys3/README.md` name it.
- Checks: `make roms` `blueprnt` (13 blocks equal to the zip parts and fill),
  `saturnzi`, `grasspin`; `make elab` passed (t80sv `OUT0` unconnected warnings, as
  Kyugo); `make audit` no finding; `make diffs`; `make check` passed.

## 3b. Builds 1-2 (user, 2026-12-17: "build errored out", "still errored out")

- Synthesis: 12 timing loops (Synth 8-295), each a LUT2 at the wrapper DIP XOR
  (`blueprint_basys3.vhd`, `dip_bytes`) feeding its own input. Implementation: DRC
  LUTLP-1 on `inputs/port_map/dip_bytes[n]`, `write_bitstream` stopped. The 12 bits
  are exactly `SW_BIT` of `blueprnt`.
- First reading (agent): `ctl_port_map` declares `dip_bytes` `input tri0`. Fix 1: a
  `DERIVED` copy `controllers_vivado.sv` without `tri0`. Build 2 (user, 2026-12-17:
  "still errored out"): the run used the copy, the same 12 loops. Reading wrong;
  fix 1 reverted (copy, `DERIVED` entry, `.xpr` path and README text removed; the
  MiSTer `controllers.sv` used unchanged, as decision D).
- Second reading (agent): Vivado mis-synthesizes the variable read-modify-write in
  the wrapper process. Fix 2 (per-bit `for ... generate`): synthesis-only check
  (user request "go for it", `forks/tools/dev/synth.tcl` on a `/tmp` copy) gave
  the same 12 loops. Reading wrong.
- Cause (found from the fix 2 check, `dip_bytes_<n>_inferred`): VHDL names ignore
  case. The wrapper signal `dip_bytes` hides the package constant `DIP_BYTES`, so
  `DIP_BYTES(j) xor sw(n)` read the signal itself: a loop on each switch bit, a
  self-assignment (no logic) on the others. `make elab` accepts it (legal VHDL).
- Fix 3: signal renamed `dip_sw_bytes`; the original process restored (fix 2
  removed). Synthesis-only check: `synth_design` completed, no timing loop, no
  critical warning. `make elab` passed, `make audit` no finding, `make diffs`,
  `make check` passed. Not implemented (no bitstream run by the agent).

## 3c. Build 3 and hardware test

- Builds (user, 2026-12-17): `blueprnt` 11:41, `saturnzi` 11:56, `grasspin` 12:32.
  `grasspin`: WNS 8.784 ns, WHS 0.039 ns; 4653 LUT, 2238 FF, 17.5 block RAM tiles,
  1 DSP (`metrics.csv`). Block RAM below the estimate of about 20 (section 2).
- Hardware (user, 2026-12-17): "all tested, all good".

## 3d. DIP bit ranges (user, 2026-12-20: "fix blueprint too")

- `make_blueprint_roms.py` read MRA `bits="first,last"` as two single bits; the MiSTer
  MRA format gives a range (found in the Vastar port, `bcruzm12` `bits="4,7"`). Now
  expanded as a range. No BluePrint MRA has a range over more than two bits: package
  output for `blueprnt`, `saturnzi`, `grasspin` byte-identical before and after
  (`blueprntj` romset not local). `make check` passed. No rebuild needed.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-17 | clone, survey, plan          | plan proposed (section 3)    |
| 2026-12-17 | plan                         | approved (user)              |
| 2026-12-17 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-17 | build 1 (user)               | failed: DIP loops (3b)       |
| 2026-12-17 | build 2 (user)               | failed: same; fix 1 wrong,   |
|            |                              | reverted; fix 2, not built   |
| 2026-12-17 | synthesis check (agent)      | fix 2 same loops; cause: name|
|            |                              | clash; fix 3 synth clean     |
| 2026-12-17 | build 3, hardware (user)     | timing met; pass (blueprnt,  |
|            |                              | saturnzi, grasspin)          |
