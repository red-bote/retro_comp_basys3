# Gyruss (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a), build and hardware test passed (user, 2026-12-13):
9102 LUT, 32 block RAM, 61 DSP, WNS 1.240, WHS 0.030. Set gyrussce (section 3b):
build and hardware test passed (user, 2026-12-13), WNS 1.793, WHS 0.026. Assumptions A-J approved
(user, 2026-12-13). Selected from `forks/MiSTer-devel/SURVEY.md` section 7.3, rank 7 (user, 2026-12-13: "clone
gyruss and survey it").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Gyruss_MiSTer>                 |
| Commit     | `7265c6f3e8dcec97fdbbd24f07c55d7c514b34e7` (2026-10-30)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Gyruss.sv` is the MiSTer `emu`           |
| Romsets    | one MRA, `releases/Gyruss.mra`, set `gyruss`                           |
| License    | MIT headers (Ace, Kitrinx, Soltan_G42); T48 BSD-style (Arnim Laeuger); |
|            | JT49 GPL-3.0 (`rtl/sound/jt49/LICENSE`); no root `LICENSE` file        |

Fork tree: `MiSTer-devel/Arcade-Gyruss_MiSTer`, cloned 2026-12-13, branch
`Port-to-Basys-3` from `main` at the commit above. Meta directory
`forks/MiSTer-devel/Arcade-Gyruss_MiSTer` (remote URL name, same case).

## 2. Survey (2026-12-13)

- Core: Gyruss by Ace (MIT), same author and structure as Time Pilot and Time Pilot
  '84. SystemVerilog. Top `rtl/Gyruss.sv`, main board `Gyruss_CPU.sv`, sound board
  `Gyruss_SND.sv`, ROMs in `ram_rom/rom_loader.sv` (one module per ROM, `dpram_dc`),
  RAM `spram.vhd`.
  - Main CPU: T80s `u13G` (Z80, `cen_3m`), with `k501` (as Time Pilot, file identical).
  - Sub CPU: `KONAMI1` `u18F`, a wrapper over `mc6809isk.v`: the `mc6809is` core of
    TP84 plus parameter `IS_KONAMI1` and an `OP` input. The wrapper decrypts the
    opcode, `D xor {A1, 0, ~A1, 0, A3, 0, ~A3, 0}`. No new CPU core.
  - Video: `k082` timing, two `k083`, `k502`, `k503`. Files identical to the TP84
    upstream (except `k083.sv`, differs).
  - Sound: T80s `u6B` (3.579 MHz); five `jt49_bus` AY-3-8910 (Time Pilot JT49, files
    identical); `t8039_notri` `u7H` i8039 at 8 MHz (T48, svn revision 295 of 2009;
    DK and DK Jr carry the 2006 CVS revision, so their T48 patches do not apply
    as-is); 15 `jt49_dcrm2`.
  - Audio filters: 18 switchable `gyruss_lpf_light/medium/heavy` (AY 1 and 2, three
    per channel) and 2 anti-alias `gyruss_lpf`. Each is an `iir_1st_order` with three
    18 x 16 products.
- Shared files identical to the TP84 upstream: T80 (all six files), `dpram_dc.vhd`,
  `spram.vhd`, `k082`, `k502`, `k503`, `hiscore.v`, `jtframe_frac_cen.v`,
  `audio_iir_filter.v`. The TP84 and Time Pilot T80 patches (`t80s_entity_keyword`,
  `t80_vector_widths`) should apply unchanged; to confirm with `make port`.
- Clocking: one clock `clk_49m` (49.152 MHz MiSTer PLL), clock enables for CPUs, pixel,
  sound (`jtframe_frac_cen`, 60/824 and 42/258). `underclock` (MiSTer status bit 21)
  reconfigures the PLL and switches the dividers; default off.
- Logic-made clocks:
  - `k503` `H4` = `h_cnt[2]`: Quartus macro `MISTER_K503=1` in the `.qsf` selects
    `clk_49m` with edge detection, as TP84.
  - `Gyruss_SND.sv:409`: `always_ff @(negedge i8039_ale)` latches the i8039 ROM address
    `A[7:0]`. ALE is a T48 output: a logic-made clock. DK Jr precedent:
    `dkongjr_sync_clocks.patch`, ALE falling edge detected on the system clock behind
    a parameter.
  - `Gyruss_SND.sv:210`: `n_irq` with asynchronous set from `irq_clr` (logic). As in
    TP84, which passes on hardware with it.
- ROM loading: at run time (`ioctl_addr`) into `dpram_dc`, decode in module
  `selector`. Download image 0x17220 bytes (92.5 KB):

| Image           | Part        | Module            | Use                 | Size   |
|-----------------|-------------|-------------------|---------------------|--------|
| 0x00000-0x05FFF | gyrussk.1-3 | `eprom_1`-`3`     | main Z80            | 3 x 8 KB |
| 0x06000-0x07FFF | gyrussk.9   | `eprom_4`         | KONAMI-1 sub CPU    | 8 KB   |
| 0x08000-0x09FFF | gyrussk.4   | `eprom_5`         | tiles               | 8 KB   |
| 0x0A000-0x11FFF | gyrussk.6, 5, 8, 7 | `eprom_6`-`9` | sprites          | 4 x 8 KB |
| 0x12000-0x15FFF | gyrussk.1a, 2a | `eprom_10`-`11` | sound Z80          | 2 x 8 KB |
| 0x16000-0x16FFF | gyrussk.3a  | `eprom_12`        | i8039               | 4 KB   |
| 0x17000-0x170FF | gyrussk.pr2 | `tile_lut_prom`   | tile colour LUT     | 256    |
| 0x17100-0x171FF | gyrussk.pr1 | `sprite_lut_prom` | sprite colour LUT   | 256    |
| 0x17200-0x1721F | gyrussk.pr3 | `color_prom`      | palette             | 32     |

  Uses from the instance sites in `Gyruss_CPU.sv` and `Gyruss_SND.sv`. Index 3: hiscore
  configuration (not used).
- RAM: main `spram` 3 x 2 KB, shared `dpram_dc` 2 KB, `spram` (4, 10) x 4, sprite line
  buffers (4, 8) x 2, sound `spram` (4, 10) x 2.
- Resources, estimate from the TP84 build (8064 LUT, 30.5 block RAM, 19 DSP, with 6 IIR
  filters, two 6809, one Z80, three SN76489):
  - Block RAM: ROM 92.5 KB against TP84 97 KB, similar RAM: about 30 of 50.
  - DSP: 20 IIR filters, about 3 DSP each: about 60 of 90. Fits; the largest DSP use
    of the ports. Inference to LUTs or a time-shared filter is the fallback, not
    planned.
  - LUT: one 6809, two Z80, T48, five AY against two 6809, one Z80, three SN76489:
    estimate 40-55 %.
- DIP switches: 24 bits, `dip_sw = {~dip_sw[2], ~dip_sw[1], ~dip_sw[0]}`, MRA default
  `00,34,00`:
  - bank 0: coinage A (bits 0-3), B (bits 4-7).
  - bank 1 (0x34): lives (bits 0-1), cabinet (bit 2, 1 upright), bonus (bit 3,
    30K/90K/60K+), difficulty (bits 4-6, value 3), attract sound (bit 7, off).
  - bank 2 (0x00): attract music (bit 0, off), bits 1-7 unused.
- Inputs: active low into the core: coin 1/2, start 1/2, two 4-way joysticks, one fire
  button per player, service. One button: no CX78+ second button needed.
- Video: 3 bits red, 3 bits green, 2 bits blue, weighted to 8 bits in the MiSTer top
  (`gyruss_color_rg`, `gyruss_color_b`, measured resistor DAC). Syncs from `k082`,
  `hblank`, `vblank`, `ce_pix`. Vertical game (cw). `h_center`, `v_center`: MiSTer
  menu. Flip Screen (status bit 65) is the MiSTer DDRAM framebuffer (`frame_flip.sv`,
  `MISTER_FB`), outside `Gyruss.sv`; the core has no flip input.
- Audio: stereo, signed 16-bit `sound_l` (AY 2, 5, i8039), `sound_r` (AY 1, 3, 4).
  The shell has one channel.
- Hiscore, pause: MiSTer features, to tie off (`hs_*` 0, `pause` 0 in `Gyruss.sv`
  terms: run).
- Vivado risks, checked by `verilog_lint.py` and from the TP84 and Time Pilot ports:
  - `unnamed-decl`: `mc6809isk.v:546` (as `mc6809is.v` in TP84: file type SystemVerilog
    in the `.xpr`); `pause.v:77` (MiSTer top only, not in the Basys 3 project).
  - `fwdref`: 29 hits in `Gyruss_CPU.sv` and `Gyruss_SND.sv`, the TP84 pattern.
    Benign per `forks/SPEC.md` (no patch, as TP84 after `vivado_declare_first` was
    removed).
  - T80s inputs left unconnected: `u6B` `WAIT_n`, `NMI_n`, `BUSRQ_n`; `u13G` `INT_n`,
    `BUSRQ_n`. Vivado ties them to 0 (`vivado_t80s_inputs`, Time Pilot section 5).
  - Output ports connected to concatenations with constants: `sound_cen` `cen`,
    `i8039_cen` `cen`, `u7H` `p2_o` (`vivado_output_ports`, VRFC 10-3423).
  - Procedural assignments to `wire`: `timer_val` (`always_comb`, declared `wire`),
    `ay1A_sound` .. `ay2C_sound`, to confirm with `make elab` (`snd_procedural_logic`).
- Local romset: `gyruss.zip` in `ROMDIR`, all 15 MRA parts by CRC. `gyrussce.zip`
  (Centuri, MAME split clone): `gya-1.bin`-`gya-3.bin`, 3 x 8 KB, the main Z80 ROMs.
  A `SET` variable as TP84 3b is possible later; not in this plan (added: 3b).

## 3. Plan and assumptions (approved by the user, 2026-12-13)

Approach as TP84 and Time Pilot, on the shared shell.

- A. Fresh port, one set `gyruss`, no `SET` variable (gyrussce added later, 3b).
- B. Clocks as TP84: one MMCM, 49.1667 MHz `clk_49m` and 24.5833 MHz scan doubler
  clock. No `underclock` (input 0).
- C. Verilog define `MISTER_K503=1` in the project, as TP84.
- D. Core changes, behind parameters with the upstream default where they change
  behaviour:
  - `gyruss_rom_init`: parameter `ROM_INIT` (default 0) through `Gyruss`,
    `Gyruss_CPU`, `Gyruss_SND` and the ROM modules of `rom_loader.sv`.
  - `vivado_ale_latch`: parameter (default 0, upstream `negedge i8039_ale`); 1 = latch
    on `clk_49m` (section 3a; the DK Jr precedent detects the ALE edge).
  - `vivado_t80s_inputs`, `t80s_entity_keyword`, `t80_vector_widths`,
    `vivado_output_ports`, `snd_procedural_logic`: as TP84, where `make elab` or the
    first synthesis shows them.
- E. `dpram_dc_vivado.vhd` (DERIVED), `rom_mem.v` (`B3_COMMON`), as TP84.
- F. DIP switches: sw0-sw7 XOR bank 1 default 0x34 (lives, cabinet, bonus, difficulty,
  attract sound); bank 0 coinage and bank 2 attract music at their defaults.
- G. Colours: the MiSTer `gyruss_color_rg` and `gyruss_color_b` tables to 8 bits, the
  upper 6 bits to the shell (its colour input width).
- H. Controls: player 2 on the player 1 controls; fire on the joystick fire button
  (CX40; CX78+ in its 2600 mode, `docs/cx78-two-button.md` section 3; no sw12 mode);
  coin on btnU and key 5; service on btnD (held), as Time Pilot.
- I. Audio: `(sound_l + sound_r) / 2` to the shell (16-bit signed, `AUDIO_SIGNED`).
- J. Hiscore, pause, screen centering tied off. No screen flip.

Steps: create branch `Port-to-Basys-3`; `machine.conf` (pin `ZIP_URL`, `ZIP_SHA256`);
`make port` base from TP84 meta files; core patches; wrapper `gyruss_basys3.vhd`; XDC;
`.xpr` (`MISTER_K503`, `mc6809isk.v` SystemVerilog); ROM scripts from the MRA image
through a model of `selector`; `make elab`, `make check`, `make roms`; build and
hardware test by the user.

## 3a. Base port (2026-12-13)

- `machine.conf`: as TP84 (MMCM, `DERIVED` `dpram_dc_vivado.vhd`, `B3_COMMON`
  `rom_mem.v`, `B3_SHELL`), archive pinned (SHA-256 of the GitHub zip of `7265c6f`).
- Templates: Time Pilot (one set, one fire button) for the wrapper, XDC, `Makefile`,
  `build.tcl`, ROM shell script, READMEs; TP84 for the ROM generator. The `.xpr`
  patch written from the Gyruss source list in the Time Pilot entry format, then
  `make diffs`.
- Core patches (glob order; each recorded with `make corepatch` on the earlier ones):
  - `gyruss_rom_init` (assumption D): `ROM_INIT` through `Gyruss`, `Gyruss_CPU`,
    `Gyruss_SND` and the 15 ROM modules of `rom_loader.sv`, `init_file` names
    `gyruss_ep1`-`gyruss_ep12`, `gyruss_cp`, `gyruss_tl`, `gyruss_sl`.
  - `snd_procedural_logic`: `timer_val`, `ay1A_sound`-`ay2C_sound` declared `logic`.
  - `t80s_entity_keyword`, `t80_vector_widths`: Time Pilot's patches, unchanged.
  - `vivado_ale_latch`: parameter `ALE_SYNC` through `Gyruss` and `Gyruss_SND`. 1: the
    address register loads `i8039_Dout` on `clk_49m` while ALE is high, so it holds the
    value of the last cycle with ALE high when ALE falls (a transparent latch, as an
    LS373 address latch). Chosen over the DK Jr falling-edge detect, which loads one
    `clk_49m` cycle after the fall, when the T48 may already drive the next bus value.
    0 (default): upstream `negedge i8039_ale`.
  - `vivado_output_ports`: `sound_cen`, `i8039_cen` `cen`, `u7H` `p2_o`, `u11D` and
    `u12D` `IOB_out` (VRFC 10-3423; the `IOB_out` cases found by `make elab`). The
    `p2_o` assign sits after the `eprom_12` instance: placed before it, its hunk
    overlapped the `gyruss_rom_init` hunk and the patches did not apply in glob order.
  - `vivado_t80s_inputs`: `u13G` `INT_n`, `BUSRQ_n`; `u6B` `WAIT_n`, `NMI_n`, `BUSRQ_n`
    tied to 1.
- Wrapper `gyruss_basys3.vhd` (from Time Pilot): `ROM_INIT => 1`, `ALE_SYNC => 1`,
  `dip_sw = not (x"00" & (x"34" xor sw(7 downto 0)) & x"00")`, colour level tables,
  stereo `(sound_l + sound_r) / 2` (17-bit sum, shifted), `hs_access` 0.
- `dpram_dc_vivado.vhd`: Time Pilot's derived copy, package `gyruss_roms_pkg`.
- `.xpr`: 84 sources (T48 25 VHDL files incl. `t48_tb_pack-p.vhd`, used by `alu.vhd`
  and `decoder.vhd`), `mc6809isk.v` SystemVerilog, define `MISTER_K503`.
- ROM generator `make_gyruss_roms.py`: the MRA image (0x17220 bytes) through a model
  of `selector`; 15 files compared with their zip parts: equal.
- Checked: `make elab` (with the unnamed-block lint), `make audit` (only `dpram_dc`
  `byteena`, unused by the Vivado copy, and T80s `out0`, default 0, as TP84), `make
  check`. Build (user, 2026-12-13): 9102 LUT, 4475 FF, 32 block RAM, 61 DSP of 90;
  ALE_SYNC latch model confirmed by the hardware test (sound present).

## 3b. Set gyrussce (user, 2026-12-13)

- No MRA upstream. As TP84 3b: `SET=<gyruss | gyrussce>` in the Makefile, one
  bitstream and timing summary per set (`gyruss_basys3_<SET>.bit`,
  `gyruss_basys3_<SET>_timing.rpt`; the base port's `gyruss_basys3.bit` is no longer
  written, `make clean` still removes it), `.done` holds the set;
  `make_gyruss_roms.py` `SUBST` replaces MRA parts by CRC with clone ROMs.
- gyrussce (MAME `gyruss.cpp`, split set `gyrussce.zip`): `gya-1.11j`, `gya-2.12j`,
  `gya-3.13j` for `gyrussk.1`-`gyrussk.3` (main Z80). All other ROMs and PROMs equal
  the parent's (MAME CRCs), read from `gyruss.zip`.
- DIP default per set: constant `DIP_DEFAULT` in the generated `gyruss_roms_pkg`
  (as TP84's `IS_SET3`), wrapper `dip_sw = not (x"00" & (DIP_DEFAULT xor sw) &
  x"00")`. gyruss 34 (MRA default). gyrussce 4C (user, 2026-12-13: MRA default with
  MAME's gyrussce changes): MAME `gyrussce` inputs change two DSW2 defaults, bonus
  life to the second table (60k/140k/80k+, bit 3 set) and difficulty 5 to 6 (one step
  harder, MRA field bits 4-6 3 to 4). The value 5C stated when the choice was put to
  the user was an arithmetic error (two steps); 4C applies the stated rule. Bonus
  tables of gyrussce: 50k/120k/70k+, 60k/140k/80k+ (MAME).
- Controls of gyrussce as gyruss (MAME `PORT_INCLUDE( gyruss )`).
- Checked: `make roms` for both sets, 15 ROM files of each compared with their zip
  parts (gyrussce ep1-ep3 with `gya-1`-`gya-3` and different from gyruss, other files
  equal to gyruss); `make elab` with the gyrussce package; `make check`. Build
  (user, 2026-12-13): 9103 LUT, 32 block RAM, 61 DSP, WNS 1.793, WHS 0.026; hardware
  test passed.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-13 | clone, survey, plan          | assumptions A-J approved     |
| 2026-12-13 | base port (3a)               | roms, elab, audit, check; build by user |
| 2026-12-13 | build, hardware test (user)  | pass, WNS 1.240, WHS 0.030   |
| 2026-12-13 | set gyrussce (3b)            | roms, elab, check; build by user |
| 2026-12-13 | hardware, gyrussce (user)    | pass, WNS 1.793, WHS 0.026   |
