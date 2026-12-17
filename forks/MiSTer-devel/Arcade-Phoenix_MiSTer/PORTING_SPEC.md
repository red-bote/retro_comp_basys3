# Phoenix (MiSTer) Basys 3 port: porting specification

Status: hardware pass (section 3b), phoenix and pleiads. Romset `phoenix.zip` in
`ROMDIR`.

Selected outside the shortlist of `forks/MiSTer-devel/SURVEY.md` 7.3 (user,
2026-12-17: "Phoenix is good", after the agent recommendation): the Dar Phoenix core,
already ported as Pleiads (`forks/MiSTer-devel/Arcade-Pleiads_MiSTer/`).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Phoenix_MiSTer>                  |
| Commit     | `17edc4cf319f572d01d1339b8d0e93463c310516` (2025-12-09)                  |
| SRC_DIR    | `rtl`; root file `Arcade-Phoenix.sv` (MiSTer `emu`)                      |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project, VHDL                     |
| Board top  | none for the Basys 3; core entity `phoenix` (`rtl/phoenix.vhd`)          |
| Romsets    | `Phoenix (Amstar, Set 1).mra` (`phoenix`), `Pleiads (Tehkan).mra`        |
|            | (`pleiads`)                                                              |
| License    | no `LICENSE` file; headers: Dar (Phoenix core), T80 (Daniel Wallner),    |
|            | `gen_ram` (syntiac), `hiscore.v` / `pause.v` (MiSTer, not used here)     |

## 2. Survey (2026-12-17, agent, clone `MiSTer-devel/Arcade-Phoenix_MiSTer`, branch `Port-to-Basys-3` from the commit above)

- Same core as the Pleiads port (`Arcade-Pleiads_MiSTer` at `5911ea8`, compared with
  its pinned archive, CR stripped): 17 of 21 `rtl/` HDL files equal (T80 set,
  `gen_ram`, `palette_0`, `palette_1`, `phoenix_effect2`, `_effect3`, `_music`,
  `phoenix_video`, PLL). Different:
  - `cpu/T8080se.vhd`: port `READY` renamed `WAIT_N` (same function).
  - `dpram.vhd`: port b register settings `address_reg_b`, `indata_reg_b`,
    `wrcontrol_wraddress_reg_b` commented out (Quartus defaults); same ports and
    generics (`addr_width_g`, `data_width_g`).
  - `phoenix_effect1.vhd`: trigger polarity `'0'` (Pleiads `'1'`), upstream change.
  - `phoenix.vhd`: new `pause` input (`WAIT_N <= rdy and not pause`); high score
    port `hs_*`; `frgnd_ram` is a `dpram` (port b for the high score) instead of
    `gen_ram`.
  - Only in Phoenix: `hiscore.v`, `pause.v` (MiSTer top only).
- Line endings: CRLF in `dpram.vhd`, `.gitignore` (as Pleiads); `phoenix.vhd`,
  `phoenix_video.vhd`, `README.txt` LF.
- MiSTer top `Arcade-Phoenix.sv`: as Pleiads. PLL `clk_sys` 11 MHz (core), 22, 44
  MHz (video); `dip_switch = {status[12] cabinet, 0, 0, 0, status[14:13] bonus,
  status[9:8] lives}` (OSD, default 0: 3 lives, 3k/30k, upright); `flip_screen =
  status[15]` (default off); players 1 and 2 ORed: left, right, fire, barrier,
  start 1/2, coin; pause button; `audio` 12 bit unsigned; `audio_select` 0.
- MRA `phoenix`: `phoenix.zip`, 12 parts (16 KB program, 2 x 2 KB background, 2 x 2
  KB foreground), image 0x6000, same layout as Pleiads; vertical (cw), no switches,
  2-way joystick, 2 buttons (fire, barrier).
- Palettes: `palette_0` / `palette_1` equal the low 128 bytes (bits 2-0) of the
  Phoenix colour PROMs `mmi6301.ic40` / `mmi6301.ic41` (local `phoenix.zip`, not in
  the MRA). The colours are Phoenix's; the Pleiads port uses the same tables (its
  section 2 guess confirmed).
- Local romsets: `phoenix.zip` complete (14 files, the two PROMs not used). Also
  local, no MRA in this repository: `phoenixa`, `phoenixb`, `phoenixc`, `phoenixt`,
  `phoenix3`, `condor`, `falcon`, `griffon`, `nextfase`, `capitol`, `pleiadbl`,
  `pleiadce`.
- Block RAM: as Pleiads (8 tiles measured).

## 3. Plan and assumptions (approved, 2026-12-17)

Approved by the user, 2026-12-17: "go for it".

Approach as the Pleiads port (same core, same MiSTer top); meta seeded from it.

- A. Sets: `make roms SET=` (MRA setname): `phoenix` (default), `pleiads` (the MRA of
  this repository; the Pleiads port stays the reference for that game). MAME clones
  without an MRA: not supported.
- B. Clock: one MMCM, VCO 1100 MHz (100 x 11): 11 MHz core `clk` (O0 100), 22 MHz
  shell `clk_vid` (O1 50). Exact, as MiSTer and Pleiads.
- C. ROMs: `DERIVED=dpram.vhd:dpram_vivado.vhd` (Pleiads copy: ROM via `rom_mem.v`
  when `init_file` is set, RAM otherwise, both ports writable). Core patch
  `phoenix_rom_init`: `init_file` generic on `dpram.vhd`, names `phoenix_prog`,
  `_bg0`, `_bg1`, `_fg0`, `_fg1` and the `entity` keyword on the 5 ROM instances
  (Pleiads `pleiads_rom_init`, rebased on this `phoenix.vhd`). `frgnd_ram` stays a
  RAM (`init_file` empty), port b tied off (no high score).
- D. Core patch `vivado_palette_port` (Pleiads, `phoenix_video.vhd` equal): palette
  outputs as full-width signals.
- E. Inputs: left / right (arrows, joystick), fire (Left Ctrl, Space), barrier
  (joystick down, X), start 1/2, coin (5, btnU, btnD), btnL / btnR start; player 2
  on the player 1 controls (ORed, as MiSTer). New against Pleiads: CX78+ two-button
  pad with sw12 up (TP84 form: left button fire, right button barrier; `JXADC`
  `inout(6:0)`, pull-downs on pins 8, 9). Autofire generic kept (upstream default).
- F. DIP switches and flip (Pleiads form): `dip <= DIP_DEFAULT xor sw(7:0)`,
  default 0: sw0-1 lives (3, 4, 5, 6), sw2-3 bonus (3k/30k ... 6k/60k), sw7 cabinet;
  sw4-6 unused (0 as MiSTer). sw8 `flip_screen`, down = off: cw game, top on the
  left (Pleiads hardware result).
- G. Video, sound: as Pleiads (2-2-2 colour through `expand6`, syncs inverted for
  the shell, `hblank_bg`, `vblank`; audio 12 bit unsigned, shell `SYS_MHZ` 11).
- H. No pause, no high scores: `pause` 0, `hs_address`, `hs_data_in`, `hs_write` 0.
- I. Fork files: `Makefile` (`SET ?= phoenix`), root `LICENSE` (MIT, no upstream
  LICENSE), `README.txt` section, `.gitignore` entries (CRLF file, normalized as
  Pleiads), `basys3/build.tcl`, `basys3/README.md`, `make_phoenix_roms.sh` / `.py`.

Steps: `machine.conf` (pin archive); meta seeded from Pleiads; core patches rebased;
wrapper with CX78+; `make roms` (`phoenix`, `pleiads`), `make elab`, `make audit`,
`make check`; build and hardware test by the user.

## 3a. Base port

- `machine.conf`: Pleiads values (`CLK_MHZ=22`, `CLK2_MHZ=11`, D 1, M 11, O0 50, O1
  100, `DERIVED=dpram.vhd:dpram_vivado.vhd`, `B3_COMMON="rom_mem.v"`, `B3_SHELL=1`);
  archive pinned, `ZIP_SHA256=cf6e8335...841c`.
- Meta seeded from the Pleiads port (names `pleiads` -> `phoenix`).
- Core patch `phoenix_rom_init` (C): rebased by hand (Pleiads patch context differs:
  `frgnd_ram` hunk, offsets); `dpram.vhd` normalized to LF.
- Core patch `vivado_palette_port` (D): regenerated (line offsets only).
- `dpram_vivado.vhd`: the Pleiads derived patch does not apply here (port b register
  settings commented out in this `dpram.vhd`, so the altsyncram hunk context
  differs). Rebuilt from the Pleiads pinned archive plus its patches (entity part
  equal to this `dpram.vhd` with `init_file`), header adapted; patch regenerated
  against this `dpram.vhd`. `frgnd_ram` (no `init_file`) takes the RAM branch, both
  ports.
- Wrapper `phoenix_basys3.vhd`: Pleiads wrapper plus `pause => '0'`, `hs_*` tied off
  (`hs_data_out` open signal), CX78+ (E: TP84 form, `JXADC` inout(6:0), IOBUF on
  pin 7, `pad_meta`/`pad_s`, LEDs 1/0 via `LED_EXT`), fire `or pad_a`, barrier `or
  pad_b`.
- XDC: Pleiads copy plus `PULLDOWN` on `JXADC[5]`, `JXADC[6]`.
- Fork files: `Makefile` and `make_phoenix_roms.sh` list `phoenix`, `pleiads`;
  `basys3/README.md` sets, CX78+, palette origin (section 2).
- Checks: `make roms` `phoenix` (5 files equal to the zip parts) and `pleiads`;
  `make elab` passed (timescale warnings only); `make audit` no finding; `make diffs`;
  `make check` passed.

## 3b. Build 1 and hardware test

- Build 1 (user, `phoenix`, 08:25): WNS 38.221 ns, WHS 0.077 ns; 2104 LUT, 1143 FF,
  8 block RAM tiles, 3 DSP (`metrics.csv`). As Pleiads build 1 (2104 LUT, 1137 FF).
- Hardware (user, 2026-12-17): "phoenix and pleiads both checkout out". Only the
  `phoenix` bitstream is in the fork tree; the `pleiads` build is not recorded.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-17 | clone, survey, plan          | plan proposed (section 3)    |
| 2026-12-17 | plan                         | approved (user)              |
| 2026-12-17 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-17 | build 1, hardware (user)     | timing met; pass (phoenix,   |
|            |                              | pleiads)                     |
