# Lady Bug (MiSTer) Basys 3 port: porting specification

Status: passes on hardware (user, 2026-12-14), four sets: picture, sound, DIP
switches, Dorodon decrypt, CX78+ fire and bomb (sw12). Routed timing met (section 3c).
MiSTer build (`make quartus`) not run. Selected from `forks/MiSTer-devel/SURVEY.md` section 7.3,
rank 12 (user, 2026-12-14: "so on to ladybug?"); decisions A-I approved as proposed
(user, 2026-12-14: "go ahead with the base port").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-LadyBug_MiSTer>                |
| Commit     | `09cd297c277525f55a500086d56ed550577a8789` (2025-12-09, "Update sys")  |
| SRC_DIR    | `rtl`; root files `Arcade-LadyBug.sv`, `files.qip`                     |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-LadyBug.sv` is the MiSTer `emu`; core    |
|            | entity `ladybug` (`rtl/ladybug.vhd`)                                   |
| Romsets    | four MRAs: `ladybug`, `snapjack`, `cavenger`, `dorodon`                |
| License    | no root `LICENSE`. Lady Bug VHDL (Arnim Laeuger 2005-2006) BSD-style;  |
|            | `sn76489` GPL-2.0 (`rtl/sound/sn76489/COPYING`); T80 BSD-style         |

Fork tree: `MiSTer-devel/Arcade-LadyBug_MiSTer`, cloned 2026-12-14, branch
`Port-to-Basys-3` from `master` at the commit above. Last core change upstream
2024-06-20 (Snap Jack tile glitch fix, #22).

## 2. Survey (2026-12-14)

- Core: Arnim Laeuger's FPGA Lady Bug (Papilio Plus), ported to MiSTer by Sorgelig
  (2017); Snap Jack, Cosmic Avenger, Dorodon merged 2021. VHDL, entity `ladybug`
  below `emu` (unlike Mr. Do!, no split needed). `emu` holds the MiSTer parts
  (`hps_io`, `pll`, `arcade_video`, `screen_rotate`, `pause`, `hiscore`) and module
  `joyonedir` (4-way filter, Lady Bug set only).
- Files (`files.qip`): `rtl/ladybug*.vhd` (17), `ttl_175`, `ttl_393`, `dpram`,
  `spram` (Quartus `altsyncram` wrappers), `rtl/cpu/` (T80, T80a), `rtl/sound/`
  (sound unit, `sn76489`), `pause.v`, `hiscore.v`. `rtl/ROM/prom_*.vhd` commented out
  in `files.qip` (unused).
- Clock: one domain, `clk_sys` 20 MHz. `ladybug_clk` makes clock enables (10, 5, 4
  MHz) from it; every process is on `clk_20mhz_i` (no logic-made clocks). PLL also
  makes `clk_40` for `arcade_video` only. CPU and SN76489 4 MHz, pixel enable 5 MHz
  (`O_PIXCE`). MAME rates not checked (open).
- Video: 2 bits per channel (6-bit RGB), syncs active low (`hsync_n_o`,
  `vsync_n_o`), blanks. Lady Bug, Dorodon vertical (ccw, MRA); Snap Jack, Cosmic
  Avenger horizontal.
- Flip: `flip_screen_q` (CPU write, cocktail) used in `ladybug_char.vhd` only (tile
  h/v counters). The sprite path has no reference to it: how sprites follow the
  cocktail flip is not known (open, relevant to decision C).
- Sound: two SN76489 (Arnim Laeuger), `O_AUDIO` 8 bits signed, mono.
- Memory: every ROM, PROM and RAM is a `dpram`/`spram` instance (`altsyncram`).
  ROMs and PROMs are loaded through `dn_addr/dn_data/dn_wr/dn_index`:
  - Index 0 (`ladybug.vhd`): 0x0000-0x5FFF three 8 KB CPU ROMs, 0x6000/0x7000
    sprite ROM low/high (4 KB each), 0x8000/0x9000 char ROM low/high.
  - Index 2: 0x000 sprite PROM F4, 0x020 RGB PROM K1, 0x040 sprite PROM C4 (32 bytes
    each, `ladybug_sprite.vhd`, `ladybug_rgb.vhd`), 0x100-0x1FF opcode decrypt table
    (`ladybug_cpu_unit.vhd`, used on M1 fetches): identity table in three MRAs, a
    literal table in the Dorodon MRA (no zip file).
  - Index 1: set number `mod` (0 Lady Bug, 1 Snap Jack, 2 Cosmic Avenger, 4 Dorodon;
    4 has no `localparam`, default branch). Used in `emu` only: `joyonedir` for
    Lady Bug, `landscape` for Snap Jack and Cosmic Avenger.
  - Index 254: DIP bank 1 (`m_dip[0]`, inverted). Bank 2 constant in the core
    (`price_dip_block_2_c`). MRA defaults: `20` (Lady Bug, Dorodon), `38` (Snap Jack,
    Cosmic Avenger).
  - Index 3: high score configuration (`hiscore`).
- Inputs: two players, active low (`but_*_s(1 downto 0)`), coin, fire (bomb on
  Snap Jack/Cosmic Avenger), start 1/2, tilt.
- Resources (estimate): ROM 40 KB + 96 bytes PROM + 256 bytes decrypt table; RAM
  1 KB + 1 KB + 2 x 1 K x 4 + 4 KB. About 26 RAMB18 (13 block RAM of 50). DSP 0.
- Local romsets (`~/Documents/roms`): `ladybug.zip`, `snapjack.zip`,
  `cavenger.zip`, `dorodon.zip` (the four MRA sets, files as the MRAs). Not in an
  MRA: `dorodon2.zip`, `ladybugb.zip`, `ladybugg.zip` (clones).
- Vivado issues found by reading (to confirm with `make elab`): `altsyncram`
  wrappers (`dpram`, `spram`), T80 version (`T80a`) entity references.

## 3. Plan and decisions

Decisions (user, 2026-12-14, all as proposed):

- A. Memory: Vivado models of `dpram`/`spram` (`NEW_SRCS`, as Mr. Do!), core patch
  adding a generic `INIT_FILE` (default "": MiSTer unchanged) to `dpram`, passed at
  the 11 ROM/PROM/decrypt instances (`ladybug.vhd`, `ladybug_cpu_unit.vhd`,
  `ladybug_rgb.vhd`, `ladybug_sprite.vhd`). `dn_wr` tied to 0.
- B. Sets: one bitstream per set, `make roms SET=` (as TP84, Gyruss): ladybug
  (default), snapjack, cavenger, dorodon. Generator decodes the MRA (index 0 and 2,
  Dorodon table from the MRA literal). Set constant in the wrapper from a generated
  file or generic (to fix at port time).
- C. Picture sideways (not rotated), as Mr. Do!. Flip for top on the left: not
  proposed until the sprite flip path is understood (section 2).
- D. Controls: stick or arrows, fire or Left Ctrl, B (bomb) on the second button,
  btnU coin, btnL/btnR start 1/2, player 2 on player 1. Lady Bug: 4-way filter
  `joyonedir`.
- E. `joyonedir`: core patch moving the module from `Arcade-LadyBug.sv` to
  `rtl/joyonedir.sv` (added to `files.qip`), used by `emu` and the wrapper (one
  copy; refactor preferred over a wrapper copy).
- F. DIP bank 1: MRA default per set (`20` or `38`, active-low `DF` or `C7` to the
  core), sw0-sw7 invert it. Bank 2: core constant (unchanged).
- G. High scores not saved, no pause (`pause` 0, `hs_*` 0).
- H. Clocks: MMCM 100 to 20 MHz (VCO 1000 MHz, 100 / 1 x 10, O0 50), `clk_sys` 20
  MHz to core and shell, `clk_vid` 20 MHz (scan doubler samples at 5 MHz, the pixel
  rate). `SYS_MHZ` 20.
- I. License: no upstream root `LICENSE`; port MIT `LICENSE` at the root, list of
  third-party licences (BSD-style Lady Bug VHDL, GPL-2.0 `sn76489`, T80).

### 3a. Base port (2026-12-14)

- Core patches (`patches/`):
  - `ladybug_rom_init`: `dpram` generic `init_file` (default "", unused by the
    Quartus `altsyncram` architecture), set at the 11 ROM, PROM and decrypt
    instances (`ladybug_cpu1-3`, `ladybug_sprite_l/u`, `ladybug_char_l/u`,
    `ladybug_prom_f4/k1/c4`, `ladybug_decrypt`); entity keyword on the seven
    `ladybug.vhd` ROM instances.
  - Deviation from A (refactoring, simpler): no `ROM_INIT` flag through the hierarchy
    (Pengo has one). The names are passed on both boards; the MiSTer `dpram` does
    not read `init_file`, so its build is unchanged. Saves a generic in six
    entities (`ladybug`, `ladybug_machine`, `ladybug_cpu_unit`,
    `ladybug_video_unit`, `ladybug_rgb`, `ladybug_sprite`).
  - `ladybug_entity_keyword`: `ladybug_rams.vhd` (2 `dpram`, 3 `spram`).
  - `ladybug_joyonedir` + creation patch `joyonedir_new`: decision E.
  - `fork_gitignore`, `readme_basys3_section` (`README.txt`).
  - Root files `Arcade-LadyBug.sv`, `files.qip`, `.gitignore` keep the upstream CRLF
    line ends (the corepatch base of files outside `SRC_DIR` is not normalized).
- Creation patches: `fork_makefile` (Gyruss form, `SET`), `fork_license` (root
  `LICENSE`, decision I), `ladybug_basys3_readme`, `ladybug_build_tcl`,
  `ladybug_roms_sh`, `ladybug_roms_py`.
- ROM generator: MRA per `SET`, index 0 and 2 decoded as `dn_addr`/`dn_index`
  (`ladybug.vhd`, `ladybug_sprite.vhd`, `ladybug_rgb.vhd`, `ladybug_cpu_unit.vhd`),
  inline parts (fill, decrypt table) included. Package `ladybug_roms_pkg`:
  `rom_depth`, `DIP_DEFAULT` (MRA switches default), `GAME` (MRA index 1).
  Checked: all four sets generate; Lady Bug files equal the zip (identity decrypt
  table).
- `DERIVED`: `dpram_vivado.vhd` (Pengo copy, package `ladybug_roms_pkg`),
  `spram_vivado.vhd` (inferred single-port RAM, write first). `B3_COMMON`
  `rom_mem.v`.
- Wrapper `ladybug_basys3.vhd`: `clk_wiz_0` 20 MHz to core and shell (`clk_vid` =
  `clk_sys`), `SYS_MHZ` 20, audio 8 bits signed, syncs active low (shell default).
  Inputs as the MiSTer top, player 2 on player 1, bomb on joy bit 8 (keyboard X)
  and the CX78+ pad (3b), `joyonedir` used for `GAME` = 0. DIP bank 1 `not
  (DIP_DEFAULT xor sw(7 downto 0))`. `dn_*`, `pause`, `hs_*` tied off.
- XDC: master file as Pengo (single MMCM clock, no generated clocks); JXADC 5/6
  `PULLDOWN` for the CX78+ pad (3b), same file as Time Pilot '84.
- Project: `make project` (MMCM 20 MHz), `.xpr` from the Pengo form (58 sources).

### 3b. CX78+ two-button pad (2026-12-14)

- User rule (2026-12-14): "anytime there is a second button there should be a switch
  option for cx78 controller compatibility as has been done previously." Second
  button: bomb (Snap Jack, Cosmic Avenger; Lady Bug and Dorodon do not read it).
- As Time Pilot '84 (`docs/cx78-two-button.md` section 4): sw12 up drives JXADC 4
  (pin 7) high through an IOBUF, JXADC 6/5 (pins 9/8, `PULLDOWN`) = left/right =
  fire/bomb, 2-FF synchronized on `clock_20`; sw12 down = CX40, pin 7 fire = fire.
  Keyboard keys OR'd. Shell `LED_EXT`: led1 fire, led0 bomb (adapter check). JXADC
  port `inout (6 downto 0)`, the shell reads `stick_in`. Applies to all four sets.
- README IO table and hardware line updated.

### 3c. Build and hardware test (user, 2026-12-14)

- Routed timing (`basys3/ladybug_basys3_<SET>_timing.rpt`), no failing endpoints:

  | Set      | WNS (ns) | WHS (ns) |
  |----------|----------|----------|
  | ladybug  | 16.116   | 0.100    |
  | snapjack | 13.310   | 0.068    |
  | cavenger | 16.904   | 0.071    |
  | dorodon  | 16.963   | 0.078    |

- Hardware (user, verbatim): "Picture good, all. Dorodon all good. Snap/Cosmic: fire
  and bomb works as advertised. Sound/switches all good". Lady Bug and Dorodon
  sideways (MRA vertical ccw), not rotated (decision C).

Open:

- MAME clock rates against upstream (survey).
- MiSTer build (`make quartus`): not run.
- Picture rotation: frame buffer `rotate_fb` discussed (2026-12-14), put aside
  (user).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-14 | clone, survey, plan          | decisions A-I open           |
| 2026-12-14 | decisions A-I                | approved as proposed (user)  |
| 2026-12-14 | `make elab`                  | pass (timescale warnings)    |
| 2026-12-14 | `make audit`                 | pass                         |
| 2026-12-14 | `make roms`, four sets       | ladybug files equal the zip  |
| 2026-12-14 | `make check`                 | pass                         |
| 2026-12-14 | CX78+ pad on sw12 (3b)       | elab, audit, check pass      |
| 2026-12-14 | bitstream, four sets (user)  | timing met (3c)              |
| 2026-12-14 | hardware, four sets (user)   | pass: picture, sound, DIPs,  |
|            |                              | Dorodon, CX78+ fire/bomb     |
