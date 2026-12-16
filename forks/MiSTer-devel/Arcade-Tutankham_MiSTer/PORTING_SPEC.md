# Tutankham (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a); build and hardware test passed (user, 2026-12-16:
"looks good"). Colour weighting (assumption G, changed in 3a) accepted with it.

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Tutankham_MiSTer>              |
| Commit     | `014fdb7efecfcd5a84d10fd53af2b9f98afbf3ec` (2026-10-25)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Tutankham.sv` is the MiSTer `emu`        |
| Romsets    | `Tutankham.mra` (set `tutankhm`); alternatives: Stern, bootleg,       |
|            | Tutankham II (`releases/_alternatives/`)                               |

## 2. Survey (2026-12-16, clone by the agent on user request)

- User, 2026-12-16: "tutankham is a good choice". Clone in
  `MiSTer-devel/Arcade-Tutankham_MiSTer`, branch `Port-to-Basys-3` from the commit
  above.
- Core: Ace's Konami family (as Time Pilot, TP84, Gyruss), SystemVerilog. Top
  `rtl/Tutankham.sv`: main board `Tutankham_CPU.sv` (`mc6809e` from
  `rtl/cpu/MC6809`, `mc6809.v`/`mc6809e.v`/`mc6809i.v`/`mc6809s.v`, as Druaga and
  Gaplus), sound board `TimePilot_SND.sv` (T80s, two `jt49`, `tp_lpf_*` and
  `audio_iir_filter` filters), Konami customs `k082`, `k083`, `k084`, `k501`-`k503`,
  `k526`, `k528` (`rtl/custom/`), `jtframe_frac_cen.v`.
- Clocking: one clock `clk_49m` (49.152 MHz, MiSTer PLL); 6809 E/Q from a 16-state
  counter, pixel enable `cen_6m`, sound `jtframe_frac_cen` 30/824 (1.7897 MHz).
  `underclock` (status bit 21) reconfigures the PLL; off by default.
- Quartus defines: `MISTER_FB=1` (MiSTer framebuffer, not used by the core files),
  `MISTER_K503=1` (as Time Pilot: no logic-made clock).
- Video: 256 x 256 bitmap, 4 bpp, `videoram` 32 KB (`dpram_dc`, widthad 15, CPU port
  A, video read port B); palette 16 registers (RRRGGGBB) in logic; 5-bit colour out
  (`red`, `green`, `blue`). No graphics or colour PROMs. Vertical game (cw), shown
  unrotated (as Gyruss). Flip, scroll from the core.
- ROM loading: at run time (`ioctl_*`, index 0 main board, index 1 sound) into
  `dpram_dc` instances, decode in `selector` (`rom_loader.sv`). MRA image:

| Index | Image         | Parts                       | Module          | Size  |
|-------|---------------|-----------------------------|-----------------|-------|
| 0     | 0x0000-0x5FFF | m1.1h ... j6.6h (6 x 4 KB)  | `rom_m1`-`m6`   | 24 KB |
| 0     | 0x6000-0xEFFF | c1.1i ... c9.9i (9 x 4 KB)  | `bank0`-`bank8` | 36 KB |
| 1     | 0x0000-0x1FFF | s1.7a, s2.8a                | `eprom_7`       | 8 KB  |

- DIP switches: MRA default `00,34`; bank 0 coinage (Credits A, B), bank 1 lives,
  cabinet, bonus, difficulty, attract sound.
- Controls: 4-way joystick; 2-way fire stick (fire left, fire right) and flash bomb
  button. MiSTer: fire left = Left Ctrl, B or right stick left; fire right = A or
  right stick right; flash = X button. Start 1/2 keys 1/2, coin 5/6, service 9.
- Hiscore (`hiscore.v`), pause (`pause.v`), `controllers.sv` (MiSTer input library)
  in the MiSTer top only.
- Block RAM estimate: 15 x 4 KB ROM (15 RAMB36), sound ROM 8 KB (2), video RAM 32 KB
  (8), work RAM 2 KB and sound RAM (about 1): about 26 of 50. DSP: the Gyruss build
  (same sound board) used 61 of 90.
- Known Vivado fixes in the same family (Time Pilot, Gyruss): `snd_procedural_logic`,
  `vivado_output_ports` (`jtframe_frac_cen` output with `8'bZZZZZZZZ`,
  `TimePilot_SND.sv:86`), `vivado_t80s_inputs`, `t80s_entity_keyword`,
  `t80_vector_widths`; `make elab` and the first synthesis show which apply here.

## 3. Plan and assumptions (approved by the user, 2026-12-16: "As proposed")

Approach as Gyruss and Time Pilot, on the shared shell.

- A. Fresh port, one set `tutankhm`, no `SET` variable. Alternatives (Stern,
  bootleg, Tutankham II) later on request.
- B. Clocks as Gyruss: one MMCM, `DIVCLK_DIVIDE` 3, `CLKFBOUT_MULT_F` 29.5 (VCO
  983.33 MHz), 49.1667 MHz `clk_49m` (/20, 0.03 % above 49.152 MHz) and 24.5833 MHz
  scan doubler clock (/40). No `underclock` (input 0).
- C. Verilog define `MISTER_K503=1` in the project.
- D. Core changes, behind parameters with the upstream default:
  - `tutankham_rom_init`: parameter `ROM_INIT` (default 0) through `Tutankham`,
    `Tutankham_CPU`, `TimePilot_SND` and the ROM modules of `rom_loader.sv`
    (`eprom_4k` gets an `INIT_FILE` parameter per instance).
  - Vivado fixes of section 2 where `make elab` or synthesis shows them.
- E. `dpram_dc_vivado.vhd` (DERIVED), `rom_mem.v` (`B3_COMMON`), as Gyruss.
- F. DIP switches: sw0-sw7 XOR bank 1 default 0x34 (lives, cabinet, bonus,
  difficulty, attract sound); bank 0 coinage at its default (1 coin 1 credit).
- G. Colours: the core's 5-bit outputs, upper 4 bits to the shell (12-bit VGA).
  Changed in 3a: the MiSTer weighting table (Paulb-nl, the same as Time Pilot's) to
  8 bits, the upper 6 bits to the shell (`weight6`, the Time Pilot wrapper), as the
  MiSTer top does.
- H. Controls: player 2 on the player 1 controls. Keyboard: fire left Left Ctrl,
  fire right X, flash Space (shell `kbd_btn`). Joystick (JXADC): fire = fire left;
  sw12 CX78+ mode (TP84 form): second button = fire right. Flash bomb on the
  joystick: none (CX40/CX78+ have no third button); keyboard Space only. Coin btnU
  and key 5, service btnD (held), as Time Pilot.
- I. Audio: core `sound` (16-bit signed) to the shell, `AUDIO_SIGNED`.
- J. Hiscore, pause, screen centering tied off. No screen flip (`flip_vertical` 0).

Steps: `machine.conf` (pin `ZIP_URL`, `ZIP_SHA256`); `make port` base from the Gyruss
meta files; core patches; wrapper `tutankham_basys3.vhd`; XDC; `.xpr`
(`MISTER_K503`); ROM scripts from the MRA image through a model of `selector`;
`make elab`, `make check`, `make roms` (needs `tutankhm.zip`); build and hardware test
by the user.

## 3a. Base port (2026-12-16)

- Romset `tutankhm.zip` in `ROMDIR` (user, 2026-12-16).
- `machine.conf`: as Time Pilot (MMCM, `DERIVED` `dpram_dc_vivado.vhd`,
  `B3_COMMON` `rom_mem.v`, `B3_SHELL`), archive pinned (SHA-256 of the GitHub zip of
  `014fdb7`).
- Templates: Time Pilot (one set) for the meta patches, wrapper, `Makefile`,
  `build.tcl`, ROM scripts, READMEs, `.xpr`; TP84 for the CX78+ pad block and the
  XDC (JXADC 5, 6 with pull-downs). The `.xpr` from Time Pilot's with the ROM files,
  `k084.sv`, `mc6809i.v`, `mc6809e.v` (only those two of `rtl/cpu/MC6809`), then
  `make diffs`.
- Core patches (glob order; the sound board ones recorded one at a time, each on the
  earlier ones):
  - `snd_procedural_logic`: `timer_val`, `ay1A_sound`-`ay2C_sound` declared `logic`
    (Time Pilot's change).
  - `tutankham_rom_init` (assumption D): `ROM_INIT` through `Tutankham`,
    `Tutankham_CPU`, `TimePilot_SND`; `eprom_4k` parameter `INIT_FILE` (default " "),
    the 15 instances pass `tut_m1`-`tut_m6`, `tut_c1`-`tut_c9` with `ROM_INIT`;
    `eprom_7` `tut_s`.
  - `vivado_output_ports`: `jtframe_frac_cen` `cen` on a vector wire (VRFC 10-3423).
  - `vivado_t80s_inputs`: sound T80s `WAIT_n`, `NMI_n`, `BUSRQ_n` tied to 1.
  - Not needed: `t80_vector_widths` (upstream T80 already has the 9-bit mask),
    `t80s_entity_keyword` (T80s instantiates the T80 component of `T80_Pack`). The
    main CPU is the `mc6809e` (Verilog), no T80.
- Fork files: `fork_gitignore` (Basys 3 block appended to the upstream list),
  `readme_basys3_section` (`README.MD`), `fork_license` (credits incl. MC6809, Greg
  Miller), `fork_makefile`, `tutankham_build_tcl`, `tutankham_roms_sh`,
  `tutankham_roms_py`, `tutankham_basys3_readme`.
- ROM generator: MRA indexes 0 and 1 through a model of `selector` and `ep7_cs_i`;
  16 files compared with their zip parts (`tut_s` = `s1.7a` + `s2.8a`): equal.
- Wrapper `tutankham_basys3.vhd` (Time Pilot form): `ROM_INIT => 1`,
  `dip_sw = not ((x"34" xor sw(7 downto 0)) & x"00")`, `p1_fire`/`p2_fire` = not
  fire left; `m_fire*_l` Left Ctrl or pad A, `m_fire*_r` X or pad B, `m_flash*` Space
  (shell `kbd_btn(2)`); CX78+ on sw12 (TP84 form, pad state on led1/led0);
  `flip_vertical`, `h_center`, `v_center`, `ioctl_*`, `pause`, `underclock`, `hs_*`
  tied off; shell `AUDIO_BITS 16`, `AUDIO_SIGNED`, `LED_EXT`.
- Checks: `make roms`; `make elab` passed (warnings as Time Pilot: constant widths on
  1-bit ports, unconnected `q_b`, `halt_n`, `IOA_in`); `make audit`: `dpram_dc`
  `byteena` (unused by the Vivado copy) and T80s `out0` (default 0), as Gyruss;
  `make check` passed.

## 3b. Build and hardware (2026-12-16)

- Build (user, fork commit `9541db1`): WNS 1.072 ns, WHS 0.026 ns; 5991 LUTs (8 LUT
  RAM), 2529 FFs, 28 block RAM tiles, 55 DSP of 90 (`metrics.csv`). The Time Pilot
  form `Makefile` writes no timing summary file; figures from `make metrics`.
- Hardware (user): "looks good".

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | clone, survey, plan          | approved (section 3)         |
| 2026-12-16 | base port (3a)               | roms, elab, audit, check     |
| 2026-12-16 | build, hardware test (user)  | pass, WNS 1.072, WHS 0.026   |
