# Galaxian (MiSTer) Basys 3 port: porting specification

Status: base port written (2026-12-14, sections 3a, 3b): `make elab`, `make audit`,
`make check` passed, ROM files for all 17 sets. Build 2 (`galaxian`) timing met.
Decisions A-L approved (user, 2026-12-14: "As proposed, shared input module for F").
Passes on hardware: Galaxian, Moon Cresta (user, 2026-12-15, section 3b); other
sets not tested. MiSTer build (`make quartus`) not run (user: run only on
request). Selected from
`forks/MiSTer-devel/SURVEY.md` section 7.3, rank 13 (user, 2026-12-14: "go ahead with
Galaxian"; rank 9 Mario Bros. done elsewhere, user: "coming from across the street").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Galaxian_MiSTer>               |
| Commit     | `e6b4dc5e7a89b2f9aceeed338eab71ea9b5624aa` (2026-08-29, "Move clone to |
|            | alternatives (#66)")                                                   |
| SRC_DIR    | `rtl`; root files `Arcade-Galaxian.sv`, `files.qip`; `ROM/` (sample    |
|            | ROMs `FIR.vhd`, `HIT.vhd`)                                             |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Galaxian.sv` is the MiSTer `emu`; core   |
|            | entity `galaxian` (`rtl/galaxian.vhd`)                                 |
| Romsets    | 17 MRAs (section 2)                                                    |
| License    | no root `LICENSE`. Core VHDL (c) 2004 Katsumi Degawa, "freeware for    |
|            | non-commercial use"; T80 BSD-style                                     |

Fork tree: `MiSTer-devel/Arcade-Galaxian_MiSTer`, cloned 2026-12-14, branch
`Port-to-Basys-3` from `master` at the commit above. Line endings: 20 files CRLF,
including `Arcade-Galaxian.sv`, `files.qip`, `.gitignore`, the `rtl/*.vhd` files;
`README.txt` LF. The tooling normalizes the patched `rtl/` files to LF
(`normalize.sh`); the patched root files keep CRLF (their patches carry it).

## 2. Survey (2026-12-14)

- Core: Katsumi Degawa's FPGA Galaxian (2004, Moon Cresta hardware model `mc_*`),
  MiSTer port by Sorgelig (2017), sets added later. VHDL, entity `galaxian` below
  `emu`. `emu` holds `hps_io`, `pll`, `arcade_video`, `screen_rotate`, `pause`,
  `hiscore`, the set decode from the MRA `mod` byte, and the input mapping per set
  (eight `sw0_*`/`sw1_*` pairs, a `mod_*` multiplexer). `reg mod_porter` is not
  declared in `emu` (assigned and used; Quartus accepts it).
- Files (`files.qip`): `ROM/HIT.vhd`, `ROM/FIR.vhd` (8 KB sample ROMs as VHDL
  constants), `rtl/T80/` (`T80se`), `spram`, `dpram` (Quartus `altsyncram`
  wrappers), `sine_package`, 13 `mc_*.vhd`, `kb_synth.vhd` (King and Balloon speech:
  second Z80 and 8 KB ROM, always instantiated), `ttl_*`, `hiscore.v`, `pause.v`.
  `mc_video.vhd`, `mc_inport.vhd`, `galaxian.vhd` compiled as VHDL-2008.
  `mc_clocks.vhd` not in `files.qip`.
- Clocks: PLL 48 MHz (`arcade_video` only), 12 MHz (`clk_sys`, `W_CLK_12M`), 6 MHz
  (`W_CLK_6M`, pixel). The CPU (`T80se`) runs on 6 MHz with a clock enable every
  second cycle (3 MHz). PCB: XTAL 18.432 MHz, pixel 6.144 MHz, CPU 3.072 MHz: the
  MiSTer clocks are 2.3 % slow. SDC: multicycle 2 (setup), 1 (hold) from 12 MHz to
  6 MHz. Logic-made clocks (`HSYNC`, `W_V_BL`, `W_SRCLK`, `W_COLLn`, `W_PITCH`,
  `CLK_1AB` and others) in `mc_*`.
- Video: 3/3/3 RGB (`W_R/G/B`), `W_H_SYNC`, `W_V_SYNC`, `HBLANK`, `VBLANK` (polarity
  to check at port time). All 17 sets vertical: cw except Devil Fish, Moon Cresta,
  Omega, Orbitron, Victory, Lucky Today (ccw, `rotate_ccw_orig` in `emu`).
  `Flip_Vertical` input (OSD "Flip Vertical").
- Sound: `W_SDAT_A`, `_B`, `_C` (8 bits unsigned), mixed in `emu` to 11 bits
  (`{b,2'b0} + a + {c,1'b0}`), unsigned. `mc_sound_b` plays `FIR`/`HIT`.
- Memory: every ROM and RAM a `dpram`/`spram` instance. Index 0 download
  (`dn_addr[15:0]`):
  - Program `mc_roms` (32 KB, `dn_addr(15)` = 0, 0x0000-0x7FFF; writes in the gfx
    and palette ranges also land there).
  - Tile/sprite ROMs `h_rom` 0x4000, `k_rom` 0x5000 (4 KB each; Port Man 0x5000,
    0x6000).
  - Palette PROM `clut` 0x6000-0x601F (Port Man 0x7000).
  - King and Balloon speech ROM 0x7000-0x8FFF (`kb_synth`, address bit 12
    inverted).
  - Index 1: `mod` byte (set). Index 254: three DIP bytes `sw[0]`, `sw[1]` (masks
    ANDed with the inputs) and `sw[2]` (`m_dip`). Index 3: high scores.
- Sets (MRA, `mod`, rotation, buttons, DIP default, local zip in `~/Documents/roms`):

  | MRA                        | Set       | mod | Rot | Btn | DIP      | Local  |
  |----------------------------|-----------|-----|-----|-----|----------|--------|
  | Galaxian (Namco, Set 1)    | galaxian  | 0   | cw  | 1   | 1F,1F,04 | yes    |
  | Moon Cresta (Galaxian) [bl]| mooncrgx  | 1   | ccw | 1   | 1F,5F,04 | yes    |
  | Azurian Attack             | azurian   | 2   | cw  | 2   | 7F,1F,04 | yes    |
  | Black Hole                 | blkhole   | 3   | cw  | 1   | FF,1F,02 | yes    |
  | Catacomb                   | catacomb  | 4   | cw  | 1   | FF,DF,04 | yes    |
  | Port Man (bootleg)         | porter    | 5   | cw  | 1   | FF,3F,07 | yes    |
  | Devil Fish (Galaxian)      | devilfsg  | 6   | ccw | 1   | FF,5F,00 | yes    |
  | King and Balloon (US)      | kingball  | 7   | cw  | 1   | 1F,1F,04 | yes    |
  | Mr. Do Nightmare           | mrdonight | 8   | cw  | 1   | FF,1F,04 | inline |
  | Clean Sweep                | cleansweep| 8   | cw  | 0   | FF,1F,00 | inline |
  | Orbitron                   | orbitron  | 10  | ccw | 1   | FF,5F,00 | yes    |
  | Pisces                     | pisces    | 11  | cw  | 1   | FF,1F,00 | yes    |
  | UniWar S                   | uniwars   | 12  | cw  | 1   | 1F,1F,00 | yes    |
  | Victory                    | victorycb | 13  | ccw | 1   | FF,FF,F7 | yes    |
  | War of the Bugs            | warofbug  | 14  | cw  | 1   | DF,3F,F2 | yes    |
  | Moon Quasar                | moonqsr   | 15  | cw  | 1   | DF,7F,04 | yes    |
  | Lucky Today                | luctoday  | 17  | ccw | 1   | FF,1F,04 | yes    |

  Mr. Do Nightmare and Clean Sweep carry their data inline in the MRA (homebrew).
  Local check (2026-12-14, part CRCs against `~/Documents/roms`, after three romset
  updates): all 15 zip-based sets complete, 2 inline. `victory.zip` is MAME
  `victory` (Exidy, other hardware), not used.
  `mod` 16 (Triple Draw) has no MRA.
- Inputs: active high into the masks; per-set bit layouts in `emu`. Player 2 inputs
  are the same joystick (`m_*_2` = `joy`). Azurian: MRA 2 buttons, `emu` maps both
  `sw0_azurian` button bits to fire (`m_fire_2` = `joy[4]`).
- DIP bits: spread over the three bytes, e.g. Galaxian bits 5-7 (cabinet, test,
  service), 14-15 (coinage), 16-18 (bonus, lives): 8 bits; Moon Cresta 3 bits.
- Resources (estimate): program 32 KB (8 RAMB36), gfx 8 KB (2), speech 8 KB (2),
  `FIR`/`HIT` 16 KB as constants (4), RAM about 3 KB (2): about 18 of 50 tiles. Two
  T80. DSP: none expected.
- Vivado issues found by reading (to confirm with `make elab`): `altsyncram`
  (`dpram`, `spram`), `work.dpram` instances without the `entity` keyword
  (`galaxian.vhd`, `mc_video.vhd`, `mc_col_pal.vhd`, `mc_bram.vhd`,
  `kb_synth.vhd`), VHDL-2008 files, `FIR`/`HIT` as VHDL constants (synthesis time).

## 3. Plan and decisions (approved, user, 2026-12-14; E amended, M added 2026-12-15)

- A. Memory: Vivado copies of `dpram`/`spram` (`DERIVED`, Lady Bug copies: same
  upstream files except the Lady Bug `init_file` patch). Core patch: `dpram` generic
  `init_file` (default "", MiSTer unchanged), names at the five ROM instances
  (`mc_roms`, `h_rom`, `k_rom`, `clut`, speech ROM), as Lady Bug. `dn_wr` 0. Entity
  keyword on `work.dpram`/`work.spram` instances if Vivado needs it.
- B. Sets: one bitstream per set, `make roms SET=` (MRA setname, default
  `galaxian`), the 17 MRAs. Generator: index 0 through a model of the download
  decode (Port Man offsets), inline parts (homebrew), `mod` from index 1, the three
  DIP defaults, package `galaxian_roms_pkg` (`GAME` = mod, DIP defaults, DIP switch
  map).
- C. Clocks: one MMCM, VCO 725 MHz (100 / 1 x 7.25): O0 29.5 = 24.576 MHz (scan
  doubler `clk_vid`, 4 x pixel), O1 59 = 12.288 MHz (`W_CLK_12M`), O2 118 = 6.144 MHz
  (`W_CLK_6M`), each +11 ppm of the PCB 18.432 MHz XTAL rates (MiSTer 12/6 MHz, 2.3 %
  slow). XDC: the SDC multicycle 12 to 6 MHz. Logic-made clocks: as Donkey Kong
  (after the first build).
  Changed (user, 2026-12-15, option 2 of three): VCO 614.29 MHz (100 / 7 x 43):
  O0 25 = 24.571 MHz, O1 50 = 12.286 MHz, O2 100 = 6.143 MHz, -186 ppm (0.019 %).
  Cause: rebuild after the joystick fix, WHS -0.085 ns on one 12 to 6 MHz path
  (`mc_adec/W_9N_Q_reg[6]` to `mc_vid/W_6P_Q_reg[5]`, fast corner), clock
  uncertainty 0.248 ns mostly MMCM discrete jitter of the fractional multiplier
  7.25. Not taken: post-route `phys_opt_design -directive ExploreWithHoldFix` (keeps
  the jitter), no change (breaks the no negative WHS rule).
- D. Video: `expand6` on 3-bit colour (`abc` to `abcabc`), sync polarity per the
  core (check at port time), shell `clk_vid` 24.576 MHz.
- E. Picture sideways (not rotated, `rotate_fb` put aside). Flip (`Flip_Vertical`)
  on sw11. Amended (user, 2026-12-15, after the Moon Cresta test: "invert sw11 for
  all five ccw sets"): `Flip_Vertical` flips both axes (`mc_adec.vhd` `O_H_FLIP`,
  `O_V_FLIP`, `mc_video.vhd` `W_H_POSI`), a 180 degree turn; the sets MiSTer rotates
  counter-clockwise (`rotate_ccw_orig`: Moon Cresta, Devil Fish, Orbitron, Victory,
  Lucky Today; Omega has no MRA) came out upside down against the clockwise sets.
  The wrapper drives `Flip_Vertical` = sw11 xor `rotate_ccw_orig` (same set list as
  `emu`), so with sw11 down every set is upright with the monitor turned the same
  way. Wrapper only, core unchanged.
- M. Control rotation (user, 2026-12-15: "monitor upright; rotate controls on sw12,
  Galaxian only for now"). With the monitor upright the picture is sideways and the
  directions are 90 degrees off the screen (user: "L/R and U/D axes are swapped").
  MiSTer rotates the controls on VGA output (upstream `README.txt`). sw12 up: the
  wrapper maps screen directions to game directions; sw12 down: as pressed (monitor
  turned). Mapping, assumed from the MRA convention ("vertical (cw)": the picture
  turned clockwise to stand, game up at the screen's left) and the sw11 inversion
  of E (every set in the clockwise orientation with sw11 down): sw11 down, screen
  up/down/left/right = game right/left/up/down; sw11 up (180 degrees), screen
  up/down/left/right = game left/right/down/up. Hardware (user, 2026-12-15, "Moon
  Cresta and Galaxian both require F12 up to get the right mapping", F12 read as
  sw12 as before): the mapping is right with sw12 up on both sets; "sw11 up also
  correct". Then sw12 inverted (user, 2026-12-15: "invert sw12 so down is the
  correct mapping"): sw12 down = rotated (default, upright monitor), sw12 up = as
  pressed. Other vertical ports: not changed (user).
  Superseded (2026-12-15, user: "yes portrait, apply the fix and drop sw12"): the
  wrapper read the shell joystick bits in the wrong order (bit 0 as right; shell
  and `kbd_joystick.vhd`: 0 up, 1 down, 2 left, 3 right). That mislabel was the
  reported axis swap; "sw12 down" undid it for left/right only and inverted up/down
  (wrong in the seven sets that read up/down: azurian, orbitron, devilfsh,
  mrdonigh, victory, warofbug, porter). The user's monitor is portrait with the game
  upright, so no rotation is needed. Now: bits read in shell order, sw12 option
  removed; sw11 down = as pressed, sw11 up (180 degrees) = all four directions
  inverted. Galaxian and Moon Cresta left/right unchanged against the hardware pass.
- F. Inputs per set: core patch moving the `emu` mapping (`sw0_*`, `sw1_*`, the
  `mod_*` multiplexer, the set decode) unchanged into a new `rtl/galaxian_inputs.sv`,
  used by `emu` and the wrapper (one copy, as Lady Bug `joyonedir`); `mod_porter`
  declared there. Alternative (not taken): a VHDL copy in the wrapper (no MiSTer
  change, two copies). MiSTer build not checked (`make quartus` only on request).
- G. DIP switches: the bits the set's MRA defines (in bit order, at most 8) on
  sw0-sw7, switch up inverts the MRA default bit; other bits at the MRA default.
  Table per set in `basys3/README.md`.
- H. Azurian second button: the MRA lists 2 buttons, `emu` drives both from fire.
  To check against MAME at port time; with a distinct second button, the CX78+ pad on
  sw12 for that set (rule, `docs/cx78-two-button.md` section 4); otherwise none.
  Result (MAME `galaxian.cpp`, `INPUT_PORTS_START( azurian )`, read 2026-12-14): IN0
  0x20 `IPT_BUTTON1`, 0x40 `IPT_BUTTON1 PORT_COCKTAIL`, no `IPT_BUTTON2`. The second
  bit is the cocktail player's fire: no second button, no CX78+ option.
- I. Audio: the `emu` mix (11 bits unsigned), shell `AUDIO_BITS` 11, `AUDIO_SIGNED`
  false.
- J. Test/service (`m_test`, sets with a test bit): btnD (held) and F2, shell SPEC
  section 13.
- K. No high scores, no pause (`pause_cpu_n` 1, `hs_*` 0).
- L. License: port MIT `LICENSE` at the root; third-party list (Katsumi Degawa core
  "freeware for non-commercial use", T80 BSD-style, `FIR`/`HIT` sample data
  upstream). The non-commercial term applies to the bitstream.

## 3a. Base port (2026-12-14)

Fork files (uncommitted):

- Core patches (`patches/`): `galaxian_rom_init` (dpram `init_file`, names
  `galaxian_cpu`, `galaxian_gfx_h`, `galaxian_gfx_k`, `galaxian_clut`,
  `galaxian_speech`, entity keyword at these instances), `galaxian_entity_keyword`
  (`mc_bram.vhd`), `galaxian_case_others` (`when others => null` in the Devil Fish
  address remap case of `galaxian.vhd`: `make elab` error VRFC 10-2335, Quartus
  accepts the incomplete case), `galaxian_inputs` and `galaxian_inputs_new`
  (decision F), `fork_gitignore`, `readme_basys3_section`.
- Decision F as built: `rtl/galaxian_inputs.sv` holds the registered set decode (the
  18 `mod_*` flags, one clock after `set_id`, as the `emu` always block) and the
  `sw0_*`/`sw1_*` mapping and multiplexer, lines unchanged except `sw[0]`, `sw[1]` as
  ports `sw_0`, `sw_1` and `mod` as port `set_id` (`mod` is a VHDL reserved word, the
  Basys 3 top declares the component). `emu` keeps the `mod` register (index 1
  download) and `rotate_ccw_orig`, `m_dip`; the unused `mod_chewingg` is dropped;
  `mod_porter` (undeclared upstream) is now an output of the module.
- New fork files: `Makefile`, `LICENSE`, `basys3/README.md` (per-set DIP tables from
  the MRAs), `basys3/build.tcl` (Lady Bug copy), `basys3/tools/make_galaxian_roms.sh`
  (SET = MRA setname, the MRA found by `<setname>`) and `.py`.
- Generator: index 0 image through a model of the download decode (section 2). A
  ROM's length is its highest written address + 1 (program ROM 24608 bytes for most
  sets: the gfx and palette bytes below 0x8000 land in `mc_roms` as on MiSTer;
  King and Balloon 32768). Every `.mem` file is written; a ROM of length 0 gets one
  placeholder byte and `rom_depth` 0, so `dpram_vivado` builds it as a RAM never
  written (the speech ROM outside King and Balloon; Port Man writes its palette at
  0x7000, so its speech ROM gets 32 bytes, as on MiSTer). DIP: `DIP_DEFAULT` (24
  bits, MRA bytes sw[0], sw[1], sw[2]), `DIP_SW_BIT` (bit per slide switch, 24 none).
  All 17 sets generate (`ROMDIR=~/Documents/roms`).
- Basys 3 copies (`DERIVED`): `dpram_vivado.vhd` (Lady Bug copy, package
  `galaxian_roms_pkg`, `data_a` without default as the Galaxian `dpram`),
  `spram_vivado.vhd` (new: inferable single-port RAM with clock enable; the Galaxian
  `spram` has generics `addr_width_g`/`data_width_g` and `clken`, unlike Lady Bug).
- Wrapper `galaxian_basys3.vhd`: `clk_wiz_0` 24.576/12.288/6.144 MHz;
  `galaxian_inputs` on `clock_12` (MiSTer `clk_sys`), `set_id` = `GAME`, player 2 =
  player 1; DIP vector = `DIP_DEFAULT` with slide switch i inverting bit
  `DIP_SW_BIT(i)`, bytes to `sw_0`, `sw_1`, `W_DIP_DI`; `m_test` = btnD (2-FF) or F2,
  shell `btnD` '0'; `Flip_Vertical` = sw11; audio the `emu` mix, 11 bits unsigned;
  shell `clk_sys` = `clk_vid` = 24.576 MHz (`SYS_MHZ` 24), syncs active low (core
  `W_H_SYNC`, `W_V_SYNC` inverted), blanks active high.
- Service: the `emu` mask `sw[0][7] & m_test` passes btnD/F2 only with the set's
  Service DIP on (Galaxian, King and Balloon, UniWar S: sw2). Upstream behaviour,
  kept; in `basys3/README.md`.
- XDC: the upstream SDC multicycle (setup 2, hold 1, `-start`) from `clk_out2`
  (12.288 MHz) to `clk_out3` (6.144 MHz). Logic-made clocks undeclared (after the
  first build, as Donkey Kong).
- Project: 44 files; `mc_video.vhd`, `mc_inport.vhd`, `galaxian.vhd` VHDL-2008 (as
  `files.qip`); T80 files `T80_Pack`, `T80_ALU`, `T80_MCode`, `T80_Reg`, `T80`,
  `T80se`; `ROM/FIR.vhd`, `ROM/HIT.vhd` unchanged (VHDL constant tables, 8 KB each).
  Risk: synthesis time of the constant tables (DK Jr precedent, `rom_mem.v` header);
  if the first build is slow, a Basys 3 copy reading `.mem` files is the fallback.
- Checks: `make elab` passed (after `galaxian_case_others`), `make audit` no
  findings, `make check` passed.

## 3b. First build (2026-12-14)

- Build 1 (user, `SET=galaxian`): synthesis failed, Synth 8-509 in `rtl/T80/T80.vhd`
  (`ioq and x"7"`, 9 and 4 bits; `xelab` accepts it). Missed in the survey although
  Donkey Kong, Pooyan, Scramble, Mr. Do! and TP84 carry the same fix. Core patch
  `t80_vector_widths` (as Mr. Do!): mask `"000000111"`. A scan of the other core
  files for logical operators on vectors of different lengths found none.
  `make elab`, `make check` passed.
- Build 2 (user, 2026-12-14, `SET=galaxian`): "rebuilt, timing met". Routed WNS
  29.496 ns, WHS 0.069 ns, 0 failing endpoints (2809). 2615 LUTs, 1192 registers, 17
  BRAM tiles, 1 DSP (shell gain). Synthesis 6 min: the `FIR`/`HIT` constant tables
  are no issue (risk in 3a closed). The speech ROM RAM of non-King and Balloon sets
  is removed by constant propagation (Synth 8-5785), as intended.
- Critical warning Synth 8-5796 "RAM (mc_vidi_19) has conflicting writes using
  multiple ports": the 4-byte `bank` register array in `mc_video.vhd` (one write
  port, `I_DRIVER_WR`; reads at fixed indexes 0-2 for the Moon Cresta sprite/tile
  bank). Vivado reports it on a RAM with several read ports; Pengo has the same
  warning (`u_audio`) and passed on hardware. Core unchanged. Galaxian does not use
  `bank`; to confirm with the Moon Cresta set (`mooncrgx`) on hardware.
- Hardware (user, 2026-12-15): Moon Cresta sw11 of opposite sense to Galaxian;
  decision E amended (sw11 inverted for the counter-clockwise sets). Then the axes
  swapped with the monitor upright: decision M (sw12 control rotation). Galaxian and
  Moon Cresta: controls right (sw12 rotated, sw11 both positions), "sound and
  switches good". sw12 inverted afterwards.
- Rebuild (user, 2026-12-15): "rebuilt, sw12 down correct, moon cresta graphics
  good". Routed WNS/WHS (ns): galaxian 30.516/0.049, mooncrgx 30.026/0.039; azurian
  29.872/0.108 (built 07:14, before the sw12 inversion; not reported tested). The
  Synth 8-5796 warning (`bank`, 3b) has no visible effect: Moon Cresta graphics
  good. Other 15 sets: not tested on hardware.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-14 | clone, survey, plan          | decisions A-L open           |
| 2026-12-14 | ROM check (three updates)    | 15 zip sets complete, 2      |
|            |                              | inline                       |
| 2026-12-14 | decisions A-L                | approved, F shared module    |
| 2026-12-14 | base port (3a)               | elab, audit, check pass;     |
|            |                              | bitstream open               |
| 2026-12-14 | build 1 (user): Synth 8-509  | T80 patch (3b), check pass   |
| 2026-12-14 | build 2 (user), galaxian     | WNS 29.496, WHS 0.069;       |
|            |                              | hardware open                |
| 2026-12-15 | sw11 inverted for ccw sets   | elab, check pass; rebuild    |
|            | (E amended)                  | open                         |
| 2026-12-15 | sw12 control rotation (M)    | elab, check pass             |
| 2026-12-15 | hardware (user): galaxian,   | sw12 up mapping right on     |
|            | mooncrgx                     | both, sw11 up right; sound,  |
|            |                              | switches good                |
| 2026-12-15 | sw12 inverted (down rotated) | elab, check pass             |
| 2026-12-15 | rebuild, hardware (user)     | galaxian, mooncrgx pass;     |
|            |                              | WNS >= 30.026, WHS >= 0.039  |
| 2026-12-15 | joystick bit order fixed,    | elab, check pass             |
|            | sw12 dropped (M superseded)  |                              |
| 2026-12-15 | rebuild, hardware (user)     | porter up/down good; galaxian|
|            |                              | WNS 29.966, WHS -0.085 (fail)|
|            |                              | porter WNS 30.105, WHS 0.060 |
| 2026-12-15 | MMCM 100 / 7 x 43 (C)        | elab, check pass             |
| 2026-12-15 | rebuild galaxian (user)      | WNS 29.716, WHS 0.074 (12 to |
|            |                              | 6 MHz WHS 0.074); porter not |
|            |                              | rebuilt (725 MHz build)      |
