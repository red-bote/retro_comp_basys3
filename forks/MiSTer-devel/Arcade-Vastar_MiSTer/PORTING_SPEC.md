# Vastar (MiSTer) Basys 3 port: porting specification

Status: base port done, synthesis-only check passed (section 3a); Marine Boy clock
fix implemented (section 3b), checks passed; hardware verification complete (user,
2026-12-20).

Selected outside the shortlist of `forks/MiSTer-devel/SURVEY.md` 7.3 (user,
2026-12-17: "vastar works", from the agent's list of one-stick class A cores; Crazy
Climber declined: "crazyclimber ... not so much"). Rodimus core, same framework as
Kyugo and BluePrint (`Arcade-BluePrint_MiSTer`).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Vastar_MiSTer>                   |
| Commit     | `ed1e6fcf989f237ee6b6d98f2d3c02bb955168a8` (2026-12-13)                  |
| SRC_DIR    | `rtl`; root file `Arcade-Vastar.sv` (MiSTer `emu`)                       |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project, SystemVerilog            |
| Board top  | none for the Basys 3; core `vastar_dispatcher` (`rtl/`)                  |
| Romsets    | 18 MRAs in `releases/` (section 2)                                       |
| License    | no root `LICENSE`; headers: Rodimus MIT (dispatcher, boards, packages);  |
|            | `controllers.sv` permissive (notice retained); `t80sv` BSD-style,        |
|            | `ay8910sv` BSD-3, `frac_cen` MIT (own LICENSE files)                     |

## 2. Survey (2026-12-17, agent, clone `MiSTer-devel/Arcade-Vastar_MiSTer`, branch `Port-to-Basys-3` from the commit above)

- Shared Rodimus files equal to the BluePrint port's upstream: `dpram_dc.sv`,
  `chip_pool_pkg.sv`, `ram_pool_pkg.sv`, `t80sv_all.sv`, `ay8910sv.sv`,
  `ay8910sv_fleet.sv`, `frac_cen.sv`, `controllers.sv`.
- Core `vastar_dispatcher.sv`: Z80 x2, AY x2, five boards selected by MRA index 1
  byte 0 (`core_config`): Vastar CPU board (`Vastar_CPU.sv`, with the OVG-40c video
  board and the Zodiack / Espial variants), Marine Boy (`marineb_board.sv`), Funky
  Bee (`funkybee_board.sv`). One clock `clk_49m` (MiSTer PLL 49.152 MHz).
  - ROMs (`rtl/dispatcher/rom_loader.sv`, `dpram_dc` per ROM, download by address):
    main 32 KB (0x00000), sub 8 KB (0x08000), fg tiles 8 KB (0x0A000), sprites 0/1
    8 KB (0x0C000, 0x0E000), bg tiles 8 KB (0x10000 into `bgtile_rom1`, 0x12000
    into `bgtile_rom0`), PROMs R/G/B/unk 256 B (0x14000-0x143FF), OVG PROM 64 B
    (0x14400, register array). Fixed size: 80 KB plus 1 KB.
  - RAM pool: 10 `dpram_dc` (8, 8, 4, 2 KB, 256 B, 1 KB, 4 x 512 B).
  - Ports: `in_ports[39:0]`, board selects (`rot_flip`, `ovg`, `zod`, `percuss`,
    `horz`, `mb`, `fb`, `esp`, `flags2`), `crt_flip`, centring, `pause`, `hs_*`,
    ioctl.
- Pixel rates: Vastar / Funky Bee / Espial 6.144 MHz (49.152 / 8, 384 x 264: 16.0
  kHz, 60.6 Hz); Marine Boy board 6.000 MHz (fractional enable, 384 x 260).
- Colour: Vastar board 5 bits per gun, weighted as BluePrint (`0x19 ... 0x4D`);
  Marine Boy / Funky Bee / Espial 8 bits per gun (`mb_r/g/b`); the MiSTer top selects
  by `mb | fb | esp`.
- Sound: `sound` 16 bit signed.
- MiSTer top `Arcade-Vastar.sv`: inputs `ctl_joy4way` (`game_flags[0]`), `ctl_ids`
  (no coin impulse), `ctl_port_map` (NP 6, IDW 6, BASE_MODE 1), control ids
  `{28'd0, ids}`; DIP bytes from the MRA switches (unset bytes 0); orientation
  `rotate_ccw = ~rot_flip`, `horz` no rotation. Not core: `screen_rotate`, `pause`,
  `hiscore`, `pll_cfg` (reconfiguration not used, `cfg_write` 0).
- MRAs (index 0 parts only, index 1 64 bytes):

  | Set        | Board      | Rotation | Buttons | DIP bits | Local zip |
  |------------|------------|----------|---------|----------|-----------|
  | `bcruzm12` | Marine Boy | cw       | 1       | 11       | yes       |
  | `changes`  | Marine Boy | horiz.   | 0       | 8        | yes       |
  | `dogfight` | Zodiack    | ccw      | 1       | 14       | yes       |
  | `espial`   | Espial     | horiz.   | 2       | 9        | yes       |
  | `funkybee` | Funky Bee  | cw       | 1       | 9        | yes       |
  | `hoccer`   | Marine Boy | cw       | 1       | 8        | yes       |
  | `hopprobo` | Marine Boy | cw       | 1       | 7        | yes       |
  | `marineb`  | Marine Boy | horiz.   | 1       | 7        | yes       |
  | `moguchan` | Zodiack    | ccw      | 2       | 7        | yes       |
  | `netwars`  | Espial     | cw       | 1       | 8        | yes       |
  | `skylancr` | Funky Bee  | cw       | 1       | 8        | yes       |
  | `pprobe`   | Vastar     | cw       | 2       | 12       | no        |
  | `springer` | Marine Boy | ccw      | 1       | 7        | no        |
  | `bounty`   | Zodiack    | horiz.   | 2       | 15       | no        |
  | `percuss`  | Zodiack    | ccw      | 2       | 15       | no        |
  | `vastar`   | Vastar     | cw       | 2       | 14       | no        |
  | `wanted`   | Marine Boy | cw       | 1       | 14       | no        |
  | `zodiack`  | Zodiack    | ccw      | 1       | 7        | no        |

  Board from `core_config`: bit 5 Marine Boy, bit 6 Funky Bee, bit 7 Espial, bit 2
  Zodiack, else Vastar (bit 1 OVG-40c).
- Line endings: as BluePrint (CRLF only in the PLL files, not used).
- Block RAM estimate: ROMs about 22 tiles (main 32 KB 8, six 8 KB blocks 12, PROMs
  2), RAMs about 7, shell 2-4: about 33 of 50.

## 3. Plan and assumptions (approved, 2026-12-17)

Approved by the user, 2026-12-17: "sounds good" (A-K, decision C as proposed,
synthesis-only check before the build).

Approach as the BluePrint port (same framework, same input path).

- A. Sets: `make roms SET=` (MRA setname), all 18 MRAs; default `moguchan` (the
  survey's set; `vastar.zip` not local). Hardware test on the local sets.
- B. Clock: as Kyugo: MMCM VCO 1155 MHz (100 / 5 x 57.75): 49.1489 MHz core (O0
  23.5, MiSTer 49.152, -62 ppm), 24.5745 MHz shell `clk_vid` (O1 47, 4 x 6.144 MHz).
- C. Marine Boy board pixel rate 6.000 MHz: the shell samples at `clk_vid` / 4 =
  6.144 MHz (2.4 % more samples per line: one pixel in about 41 shown twice
  horizontally). Proposed: accept, check on hardware (7 sets, 5 local); a per-set
  pixel clock is a separate change if the picture needs it. **Superseded 2026-12-19:**
  the hardware picture was shaky/jittery; fixed with an exact per-set clock, section
  3b.
- D. ROMs: `DERIVED=vastar_dispatcher.sv:vastar_dispatcher_vivado.sv`: the 11 ROM
  `eprom_*` instances replaced by `rom_mem.v` (`B3_COMMON`, one clock latency as
  `dpram_dc`), the OVG PROM register array initialized by `$readmemh`; ioctl ports
  and `selector` removed (`rom_loader.sv` not in the project).
  `DERIVED=ram_rom/dpram_dc.sv:dpram_dc_vivado.sv` (Kyugo / BluePrint copy).
  `make_vastar_roms.py`: one `.mem` per ROM (`bgtile_rom0` from 0x12000,
  `bgtile_rom1` from 0x10000, as the download), package `vastar_roms_pkg`
  (`core_config` bits, `FLAGS2`, `GAME_FLAGS`, port tables, DIP bytes, switch
  table, `CRT_FLIP`).
- E. Inputs: `vastar_inputs.sv` (new, BluePrint form): `ctl_joy4way` x2, `ctl_ids`,
  `ctl_port_map` (IDW 6), no coin impulse, as the MiSTer top; `controllers.sv`
  unchanged. Button 1 Left Ctrl, Space, JXADC fire, CX78+ left; button 2 X, CX78+
  right; coin, starts as the other ports; player 2 = player 1 directions and
  buttons.
- F. CX78+ two-button pad on sw12 (TP84 form).
- G. DIP switches: sw0-sw11 take the MRA DIP bits in MRA order (BluePrint form);
  sets with more than 12 bits (`dogfight`, `vastar`, `wanted` 14, `bounty`,
  `percuss` 15) keep the last bits at the MRA default (listed by `make roms` and in
  `basys3/README.md`). The wrapper signal name differs from the package constant
  (BluePrint build 1-2 lesson).
- H. Video: Vastar board 5-bit weighted guns, other boards 8 bits, selected by
  `mb | fb | esp` as the MiSTer top; top 6 bits into the shell; syncs active high.
  Orientation (shell SPEC 17, top on the left): `crt_flip` per set, '1' for ccw
  sets (`rot_flip` 0, not `horz`), '0' for cw and horizontal sets (generator).
  Centring 0.
- I. Sound: 16 bit signed into the shell.
- J. Not ported: pause, high score (`hs_*`, `hs_access` 0), screen rotation,
  PLL reconfiguration.
- K. Fork files: `Makefile` (`SET ?= moguchan`), root `LICENSE` (BluePrint form),
  `README.MD` section, `.gitignore`, `basys3/build.tcl`, `basys3/README.md` (sets,
  boards, DIP tables generated per set by `make roms` output), `make_vastar_roms.sh`
  / `.py`.

Steps: `machine.conf` (pin archive); meta seeded from BluePrint; derived
dispatcher; inputs module; wrapper; `make roms` (local sets), `make elab`,
`make audit`, `make check`, synthesis-only check (`synth.tcl`, if the user agrees);
build and hardware test by the user.

## 3a. Base port (2026-12-18)

- `machine.conf`: `CLK_MHZ=49.1489`, `CLK2_MHZ=24.5745`, D 5, M 57.75, O0 23.5, O1 47;
  `DERIVED` dispatcher and `ram_rom/dpram_dc.sv`; `NEW_SRCS="vastar_inputs.sv"`;
  `B3_COMMON="rom_mem.v"`; `B3_SHELL=1`; archive pinned
  (`ZIP_SHA256=4ac86316...d2ca`).
- Meta seeded from BluePrint (names `blueprint` -> `vastar`); `fork_gitignore` and
  `readme_basys3_section` regenerated on the Vastar files (`README.MD`).
- `vastar_dispatcher_vivado.sv` (D): the 11 `eprom_*` ROMs replaced by `rom_mem`
  (`vastar_<rom>.mem`, `PORT_B` 0; `bgtile_rom0` keeps the download's swap: file
  `vastar_bgtile0.mem` = image 0x12000); OVG-40c PROM register array by
  `$readmemh("vastar_ovg_prom.mem")`; ioctl ports and the download selectors removed
  (`rom_loader.sv` not in the project).
- `dpram_dc_vivado.sv`: BluePrint derived patch, applies unchanged.
- `vastar_inputs.sv` (new, E): `ctl_joy4way` x2, `ctl_ids` (plain coins, keyboard ids
  0), `ctl_port_map` (NP 6, IDW 6, BASE_MODE 1), control id vector `{28'd0, ids}` as
  the MiSTer top.
- `make_vastar_roms.py`: 12 `.mem` files cut from the MRA image; package
  `vastar_roms_pkg` (`CORE_CONFIG`, `GAME_FLAGS`, `FLAGS2`, `PORT_IDLE`, `PORT_SEL`,
  `IN_MAP`, `DIP_BYTES`, `SW_BIT`, `CRT_FLIP`). Prints board, orientation and the
  switch assignment.
  - MRA `bits="first,last"` is a range (MiSTer MRA format); the BluePrint generator
    reads it as a list. Vastar generator expands the range (`bcruzm12` coinage
    `4,7` = bits 4-7). BluePrint output not affected (its multi-bit DIPs are
    adjacent pairs); its generator is unchanged.
- Wrapper `vastar_basys3.vhd` (BluePrint form): board selects from `CORE_CONFIG`
  bits, `flags2` from `FLAGS2`, `crt_flip` from `CRT_FLIP`; colour `mb_r/g/b` when
  `CORE_CONFIG(5..7)` has a bit set, else `gun8` weights; top 6 bits; shell
  `SYS_MHZ` 49, `SYNC_HIGH`, 16 bit signed; signal `dip_sw_bytes` (no clash with
  `DIP_BYTES`).
- XDC: BluePrint copy (CX78+ pull-downs). `.xpr`: BluePrint file list edited (five
  board files, 12 `.mem` files).
- `basys3/README.md`: 18 sets (board, orientation), DIP tables per set from the
  MRAs.
- Checks: `make roms` for the 11 local sets (board, `crt_flip` as section 2; image
  80-81 KB); `make elab` passed (timescale warnings only); `make audit` no finding;
  `make diffs`; `make check` passed.
- Synthesis-only check (`synth.tcl`, `moguchan`, copy in `/tmp/vastar_synth`, 147 s):
  0 errors, 0 critical warnings, no timing loop (Synth 8-295) or LUTLP finding.
  20 RAMB36 + 3 RAMB18 (21.5 tiles), 5262 LUT (cells), 1875 FF, 1 DSP (shell).
  The Zodiack board has no bg tile, sprite 1 or 256-byte PROM data (`moguchan` files
  all zero), so Vivado removes those ROMs; Vastar board sets use all of them
  (estimate about 33 tiles).

## 3b. Marine Boy clock (2026-12-19)

Hardware test: the Marine Boy sets (`bcruzm12`, `changes`, `hoccer`, `hopprobo`,
`marineb`) had a shaky/jittery picture; the Vastar, Zodiack, Espial and Funky Bee sets
were clean. The 6.000 MHz fractional pixel enable (125/1024 of 49.1489 MHz) drifts
against the shell's fixed 6.1436 MHz sampling grid (`clk_vid` / 4), so hsync edge
detection moves per line.

Fix (decision C superseded): a second MMCM configuration, selected at synthesis by
`CORE_CONFIG(5)` (Marine Boy):

- `clk_wiz_mb`: VCO 960 MHz (100 / 5 x 48), 48.0 MHz core, 24.0 MHz `clk_vid`
  (exact 6.000 MHz pixel, 3.0 MHz Z80, 1.5 MHz AY, 60.1 Hz frame). Generated with
  `clk_wiz.tcl` (`CLK_WIZ_MODULE=clk_wiz_mb`), tracked as `NEW_SRCS`.
- `marineb_board_basys3.sv` (`DERIVED`): pixel = clk / 8, CPU = pixel / 2,
  AY = pixel / 4. The `.xpr` uses this copy instead of `rtl/boards/marineb/`.
- Non-Marine Boy sets keep `clk_wiz_0` (49.1489 / 24.5745 MHz).
- Checks: `make diffs`, `make check`, `make elab` for a Marine Boy and a non-Marine
  Boy set; hardware verification complete (user, 2026-12-20).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-17 | clone, survey, plan          | plan proposed (section 3)    |
| 2026-12-17 | plan                         | approved (user)              |
| 2026-12-18 | base port, elab, audit, check| passed                       |
| 2026-12-18 | synthesis-only (`moguchan`)  | passed, no timing loop       |
| 2026-12-19 | hardware test (user)         | non-MB ok, MB sets shaky     |
| 2026-12-19 | MB clock fix (3b), checks    | diffs/check/elab passed      |
| 2026-12-20 | hardware verification (user) | complete                     |
