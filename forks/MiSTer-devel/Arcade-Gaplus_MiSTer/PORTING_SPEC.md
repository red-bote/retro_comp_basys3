# Gaplus (MiSTer) Basys 3 port: porting specification

Status: base port (set `gaplus`) passes on hardware (2026-12-11; rebuild passed
2026-12-15, `metrics.csv`). Galaga 3 sets
(section 6): `galaga3` passes on hardware (2026-12-11); `galaga3a`, `galaga3c`,
`galaga3m` not tested.

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Gaplus_MiSTer>                 |
| Commit     | `718b413dc67337319f42b492a8d305bcf772b694` (2026-08-08)                |
| SRC_DIR    | `rtl`                                                                  |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Gaplus.sv` is the MiSTer `emu`           |
| License    | GPL-3.0 (`LICENSE`), same as the other Namco/MiSTer-X cores            |

## 2. Survey

- Core: MiSTer-X (2019), Verilog. Top `rtl/fpga_gaplus.v` (`FPGA_GAPLUS`).
  Namco Galaga/Gaplus hardware: three MC6809 CPUs (main `GAPLUS_MAIN`, sub
  `GAPLUS_SUB`, sound `GAPLUS_SOUND`, all `rtl/mc6809/mc6809i.v`), Namco WSG sound
  (`wsg_aux.v`), PCM samples (`pcmplayer`), star field, sprite/background video
  (`gaplus_video.v`, `gaplus_sprite.v`, `gaplus_stargen.v`), shared memory
  (`gaplus_srams.v`).
- Games: one core, one MRA (`releases/Galaga 3 - Gaplus (GP2 Rev B).mra`), set
  `gaplus`. No `MODEL` input, no DIP switch options in the MRA.
- Clocking: one `MCLK` 49.125 MHz (MiSTer PLL, `CLK50M`). A 5-bit `CLKS` counter
  (`fpga_gaplus.v`) makes the rest in logic:

  | Signal    | Counter bit | Frequency  | Used by                                 |
  |-----------|-------------|------------|-----------------------------------------|
  | `CLK25M`  | `CLKS[0]`   | 24.5625    | `VCLK_x4`, has no port of its own       |
  | `CLK12M5` | `CLKS[1]`   | 12.28125   | `VCLK_x2`                               |
  | `CLK6M25` | `CLKS[2]`   | 6.140625   | `VCLK_x1` = pixel clock `PCLK`          |
  | `CLK3M125`| `CLKS[3]`   | 3.0703125  | `CPUCLKx2`: main and sound CPU `clkx2`, sub `~CLKS[3]` |
  | `CLK1M60` | `CLKS[4]`   | 1.53515625 | `CPUCLK`, drives no logic               |

  The WSG (`CLK24M`) runs on `VCLK_x4`; its counter bits 6 and 9 clock the waveform
  read and the PCM player (`AUX_CL`).

  Pixel clock `PCLK` = `VCLK_x1` = 6.140625 MHz; the sprite/background engines run on
  `VCLK_x4` = 24.5625 MHz.
- Sync generator `HVGEN` is part of the MiSTer top `Arcade-Gaplus.sv`, not of `rtl/`:
  288 x 224 visible, 512 x 512 total, syncs active low, `HBLK`/`VBLK` active high.
  Screen 288 x 224, vertical game (rotated).
- ROM loading: at run time into nineteen `DLROM` instances (`rtl/roms.v`, a plain
  Verilog RAM), 18-bit `ROMAD`, cut as follows (byte offsets in the MRA download image
  `e2614b32e75059ceb914800e879f4fad`, 0x20900 bytes):

  | Image range       | Size   | Instance / purpose                     | MRA part            |
  |-------------------|--------|----------------------------------------|---------------------|
  | 0x00000-0x01FFF   | 8 KB   | `mrom0` main CPU program               | gp2-4.8d            |
  | 0x02000-0x03FFF   | 8 KB   | `mrom1` main CPU program               | gp2-3b.8c           |
  | 0x04000-0x05FFF   | 8 KB   | `mrom2` main CPU program               | gp2-2b.8b           |
  | 0x06000-0x07FFF   | 8 KB   | `isn` sound CPU program                | gp2-1.4b            |
  | 0x08000-0x09FFF   | 8 KB   | `srom0` sub CPU program                | gp2-8.11d           |
  | 0x0A000-0x0BFFF   | 8 KB   | `srom1` sub CPU program                | gp2-7.11c           |
  | 0x0C000-0x0DFFF   | 8 KB   | `srom2` sub CPU program                | gp2-6.11b           |
  | 0x0E000-0x0FFFF   | 8 KB   | `bgch` background characters           | gp2-5.8s            |
  | 0x10000-0x11FFF   | 8 KB   | `spch` sprite characters 0             | gp2-11.11p          |
  | 0x12000-0x13FFF   | 8 KB   | `spch` sprite characters 1             | gp2-10.11n          |
  | 0x14000-0x15FFF   | 8 KB   | `spch` sprite characters 2             | gp2-12.11r          |
  | 0x16000-0x17FFF   | 8 KB   | `spch` sprite characters 3             | gp2-9.11m           |
  | 0x18000-0x1FFFF   | 32 KB  | `pcm` PCM samples (ROMAD[17:15]=011)   | inline in the MRA   |
  | 0x20000-0x201FF   | 512 x 4| `clut1l` sprite CLUT, low nibble       | gp2-6.6p            |
  | 0x20200-0x203FF   | 512 x 4| `clut1h` sprite CLUT, high nibble      | gp2-5.6n            |
  | 0x20400-0x204FF   | 256 x 4| `clut0` character CLUT                 | gp2-7.6s            |
  | 0x20500-0x205FF   | 256 x 4| palette red                            | gp2-3.1p            |
  | 0x20600-0x206FF   | 256 x 4| palette green                          | gp2-1.1n            |
  | 0x20700-0x207FF   | 256 x 4| palette blue                           | gp2-2.2n            |
  | 0x20800-0x208FF   | 256 x 4| WSG waveforms                          | gp2-4.3f            |

  Small ROMs are 4 bits wide (low nibble of `ROMDT`). The MRA's main-program parts
  (`gp2-4.8d`, `gp2-3b.8c`, `gp2-2b.8b`, `gp2-8.11d`, `gp2-6.11b`) are found by CRC in
  the older clone `gapluso.zip`; the rest (and the inline PCM) in `gaplus.zip`. The
  concatenation of parts in MRA order reproduces the MRA's md5, so the generator can
  build the image from both zips (or a merged `gaplus.zip`).
- Altera megafunctions: `BUF64_53.v` (64 x 64, dual port, registered read) and
  `LBUF512_9.v` (512 x 9, bidir dual port, registered write data and read) are used by
  the sprite line buffers (`gaplus_sprite.v`). The rest of `rams.v`
  (`DPRAM_1024V`, `DPRAM_2048`, `DPRAM_2048V`) is already inferable Verilog.
- Video: 12-bit colour (4/4/4) from `PALT_ROM`, 15 kHz, picture sideways (vertical).
- Audio: 8-bit unsigned `SOUT`, one WSG (8 channels) plus PCM.
- Controls: one/two players, 8-way, one fire button; coin, start, pause.
- Emu top: reset `RESET | status[0] | buttons[1] | ioctl_download`, pause toggle on
  joystick bit 8 or OSD. DIP switches from the OSD (`status`): difficulty `DIFF`
  (status[10:8]), life `LIFE` (status[12:11]), bonus `EXTD` (status[15:13]), round
  advance `ADVN` (status[16]), demo sound `DEMO` (status[17]), service `SERV`
  (status[18]). Flip `status[21]`. No MRA switches.

## 3. Plan

1. `machine.conf`: `BOARD_TOP` empty, `B3_DIR=basys3`, MMCM 49.125 MHz (`MCLK`) and
   24.5625 MHz (`CLK2_MHZ`) from one VCO, `DERIVED` `hvgen.v`, `buf64_53_vivado.v`,
   `lbuf512_9_vivado.v`.
2. ROMs at build time (as Druaga, section 3a of that spec): core patch `gaplus_rom_init`
   with parameter `ROM_INIT` (default 0, MiSTer unchanged) through `FPGA_GAPLUS`,
   `GAPLUS_MAIN`, `GAPLUS_SUB`, `GAPLUS_VIDEO` and `GAPLUS_SOUND`, and a `$readmemh`
   init file on each `DLROM` (`DLROM` gets parameter `INIT` and defaults for `AW`/`DW`,
   as `druaga_rom_init`). `make roms` builds the MRA image from `gaplus.zip` +
   `gapluso.zip` (or a merged set) and cuts it by the ranges of section 2 into
   `gaplus_<name>.mem` files; 4-bit ROMs keep the low nibble.
3. `HVGEN`: derived copy of `Arcade-Gaplus.sv` reduced to the `HVGEN` module (GPL-3.0
   as upstream), instantiated by the wrapper on the core's pixel clock `PCLK`.
4. `BUF64_53` / `LBUF512_9`: inferable Verilog replacements (`DERIVED`, new module
   files), matching the registered ports (64 x 64 registered read; 512 x 9 registered
   write data with registered read), as the Druaga `DPRAM*` wrappers.
5. Wrapper `gaplus_basys3.vhd`: inputs as the MiSTer top (one/two control sets), DIP
   switches on slide switches (difficulty/life/bonus/advance/demo/service), flip sw11,
   scan doubler, 15 kHz sw13, scanlines sw14, joystick on JXADC (J3/L3/M2/N2/K3, pull
   ups), PmodAMP2 on JA, audio off sw15. Audio 8-bit unsigned, `SYNC_HIGH` false
   (`HVGEN` syncs active low), shell instance on 24.5625 MHz.
6. Clocks: the core's `CLKS` counter bits drive logic clocks (`VCLK_x4/x2/x1`,
   `CPUCLK*`, `E`/`Q` inside the 6809s as in Druaga). Constrain them with
   generated-clock constraints and check the routed design
   (`forks/tools/dev/xdc_check.tcl`); WNS/WHS must not be negative. See open
   question A.
7. One bitstream per set, `basys3/gaplus_basys3_<SET>.bit` (Makefile as Druaga).
8. Checks: `make elab`, `make check`, `make roms`; build by the user.

## 4. Open questions

- A. Clocking: the core makes divided clocks in logic and clocks the 6809s on `E`/`Q`
  (`mc6809`). Follow the Druaga port (keep the core clocks, add generated-clock
  constraints and check `E`/`Q` as there), or rewrite the derived clocks to single
  MMCM-domain clock enables (`clk_en`) as the hard rule in `AGENTS.md` asks, which is
  invasive for three 6809s? Decision (user, 2026-12-11): follow Druaga. Deviation from
  the clock-enable rule, recorded here: the core clocks stay upstream (core-file rule,
  `forks/SPEC.md` section 1); revisit only if hold/timing fails.
- B. ROM source: the shipped MRA resolves the main-program parts in `gapluso.zip`, not
  `gaplus.zip` (the md5 matches only with `gapluso`). Documentation: `make roms` needs
  both split zips, or a merged `gaplus.zip`, in `ROMDIR`. Decision (user, 2026-12-11):
  add the Galaga 3 sets (`galaga3`, `galaga3a`, `galaga3m`) too, as a second step after
  the base port: no MRA upstream, so the image layout comes from MAME, and the custom
  I/O differences (`INTF2` comment "Serv.Mode(Gal3)") need a check first.

## 5. Base port (set `gaplus`)

- Core patch `patches/gaplus_rom_init.patch`: `ROM_INIT` (default 0) in `FPGA_GAPLUS`,
  `GAPLUS_MAIN`, `GAPLUS_SUB`, `GAPLUS_VIDEO`, `GAPLUS_SOUND`, `pcmplayer` and the ROM
  modules of `roms.v`; `DLROM` gets `INIT` and defaults for `AW`/`DW`. Twenty `.mem`
  files, `gaplus_<instance>.mem` (`mrom0-2`, `snd`, `srom0-2`, `bgch`, `spch0-3`,
  `pcm`, `clut1l`, `clut1h`, `clut0`, `palr`, `palg`, `palb`, `wave`).
- Derived: `hvgen.v` (HVGEN only, unchanged), `buf64_53_vivado.v` (simple dual port
  64 x 64, read address and output registered, latency 2), `lbuf512_9_vivado.v` (true
  dual port 512 x 9, read enable per port, new data on read during write, latency 2).
- Wrapper `gaplus_basys3.vhd`: core `ROM_INIT => 1`, `MCLK` 49.125 MHz, `HVGEN` on
  `PCLK`, blanks from `HVGEN` undelayed (see below), shell `AUDIO_BITS 8`, `SYS_MHZ 24` on
  24.5625 MHz. `INP0 = {fire, left, down, right, up}`, `INP1 = INP0`, `INP2 = {coin,
  start2, start1}`, `PAUSE` 0. Switches (down = MiSTer OSD default 0, the value is the
  OSD option index):

  | Switch  | Core input        | OSD option     |
  |---------|-------------------|----------------|
  | sw0-2   | `DSW1[6:4]` DIFF  | Difficulty     |
  | sw3-4   | `DSW0[7:6]` LIFE  | Life           |
  | sw5-7   | `DSW1[2:0]` EXTD  | Bonus Life     |
  | sw8     | `DSW1[3]` ADVN    | Round Advance  |
  | sw9     | `DSW0[3]` DEMO    | Demo Sound     |
  | sw11    | `FLIP`            | Flip           |
  | sw12    | `DSW1[7]`, `DSW2[1]` inverted (SERV) | Service Mode |

  Coinage `COIA`/`COIB` 00, cabinet upright (`DSW2[0]` 1). Not confirmed with the user
  yet; changeable in the wrapper.
- Core patch `patches/gaplus_warm_reset.patch` (after the first hardware test): btnC
  froze the game; only reconfiguration recovered. Cause (upstream, `cpu6809` in
  `gaplus_cpus.v`): `rE`/`rQ` are held at 0 while `irst` is high, and `mc6809i` samples
  `nRESET` only on the falling edge of E, so no CPU takes the reset. The main CPU runs
  on, while `_SUBRESET` is set again and holds the sub and sound CPUs, which the main
  CPU releases only at boot. Fix: parameter `RESET_E` (default 0, upstream behaviour)
  through `FPGA_GAPLUS`, `GAPLUS_MAIN`, `GAPLUS_SUB`, `GAPLUS_SOUND` to `cpu6809`; 1 keeps
  `nRESET` low for the first 3 E periods after `irst`. The Q-before-E start order of
  upstream #22 is unchanged. The wrapper sets 1. MiSTer likely has the same defect on
  its reset (not testable here); the parameter keeps its default path.
- Left column (hardware test 2, user): a column or two missing on the left. Cause: the
  wrapper delayed `HBLK`/`VBLK` 1 `pclk`, copied from Druaga 3d. In this `HVGEN`,
  `oRGB`, `HBLK` and `VBLK` are registered on the same edge from the same internal
  blanks (`hblk_i`, `vblk_i`), so they are aligned; the delay made the shell blank the
  first picture column. Fix: blanks to the shell undelayed.
- XDC: generated clocks `clks0-3` on `core/CLKS_reg[n]/Q`, 6809 `Q`/`E` for main,
  sub (on `~CLKS[3]`) and sound CPU, WSG counter bits 6 and 9. Pin paths to be checked
  with `check_timing` after the first build.
- ROMs: `make_gaplus_roms.sh`/`.py`: MRA image from `gaplus.zip` + `gapluso.zip` by
  CRC, md5 check against the MRA, cut by the table of section 2.
- BRAM estimate: 12 x 8 KB + 32 KB PCM = 32 RAMB36 for the large ROMs, plus core RAMs,
  line buffers and scan doubler. Close to the 50 RAMB36 limit; verify after synthesis.

## 6. Galaga 3 sets (survey 2026-12-11)

Source: MAME `src/mame/namco/gaplus.cpp` (master, read 2026-12-11).

- All Galaga 3 sets are MAME clones of `gaplus` with the same image layout as section 2
  (regions `maincpu` 0xA000-0xFFFF, `sub`, `sub2`, `gfx1`, `gfx2`, `proms`, `namco`).
  They differ only in the program ROMs, `gfx1` and the two sprite CLUT PROMs.
- Custom I/O: machine `gaplus` (Galaga 3) and `gapluso` (`gaplus`, `gaplusa`) both map
  56XX at 0x6800 and 58XX at 0x6810 (only `gaplusd` swaps them). Difference: Galaga 3
  reads service mode on the 62XX (`IN2` bit 3), `gaplus` on DSW SW2:1. The core feeds
  both from `SERV` (`DSW1[7]`, `DSW2[1]` inverted = `INTF2` "Serv.Mode(Gal3)"). No core
  change.
- DIP switches: as `gaplus` except bonus life (`DSWB_LOW` bits 2-0) per input set:
  `gaplus` default raw 7, `galaga3a` (used by `galaga3c`) default raw 2, `galaga3m`
  default raw 0. Raw = inverted switch value (MiSTer status 0 = raw 7).
- Parts replacing those of the `gaplus` MRA (image position = MRA part):

  | MRA part (gaplus)   | galaga3 (GP3 rev D) | galaga3a (rev C) | galaga3c (set 4) | galaga3m (set 5) |
  |---------------------|---------------------|------------------|------------------|------------------|
  | gp2-4.8d e525d75d   | 10d7f64c            | 10d7f64c         | f4845e7f         | e392704e         |
  | gp2-3b.8c d77840a4  | 962411e8            | 962411e8         | 86fac687         | 86fac687         |
  | gp2-2b.8b b3cb90db  | ecc01bdb            | f72d6fc5         | f1b00073         | f1b00073         |
  | gp2-8.11d 42b9fd7c  | f5e056d1            | f5e056d1         | 9ec3dce5         | 9ec3dce5         |
  | gp2-6.11b 75b18652  | 026491b6            | 026491b6         | 6a2942c5         | 6a2942c5         |
  | gp2-5.8s f3d19987   | 8d4dcebf            | 8d4dcebf         | 8d4dcebf         | 8d4dcebf         |
  | gp2-6.6p 6f99c2da   | d48c0eef            | d48c0eef         | d48c0eef         | d48c0eef         |
  | gp2-5.6n c7d31657   | 417ba0dc            | 417ba0dc         | 417ba0dc         | 417ba0dc         |

  Inline PCM, sound CPU, sprite ROMs, palette, `clut0` and waveforms as `gaplus`.
- Local romsets (`ROMDIR`, older MAME naming): `gaplus.zip` holds the GP3 rev D program
  ROMs; `galaga3.zip` holds gp3-2c (rev C), `gfx1`, CLUTs; `galaga3a.zip` holds the
  current `galaga3c` set; `galaga3m.zip` the `galaga3m` set. All four sets above are
  complete by CRC; `galaga3b` (GP3) is not (5 ROMs missing), not added.

Plan:
1. ROM generator: SET table entries `galaga3`, `galaga3a`, `galaga3c`, `galaga3m`, each
   the `gaplus` MRA with the CRC substitutions above (no MRA upstream, no md5; every
   part CRC is checked). Zips searched by CRC: `gaplus`, `gapluso`, `galaga3`,
   `galaga3a`, `galaga3c`, `galaga3m` where present in `ROMDIR`.
2. DIP defaults per set (platform rule `dip <= DEFAULT xor sw`): the generator writes
   `gaplus_roms_pkg.vhd` with the bonus-life default (`EXTD`, switch value: `gaplus`,
   `galaga3`, `galaga3a` 0; `galaga3c` 5; `galaga3m` 7); the wrapper XORs sw5-7 with it.
3. Makefile help, README set table, `.xpr` with the package.
4. Checks: `make roms` per set, `make elab`, `make check`; build and hardware test of
   each set by the user.

## 7. Status

| Date       | Step                        | Result                         |
|------------|-----------------------------|--------------------------------|
| 2026-12-11 | survey, plan (sections 2-3) | written; questions A-B open    |
| 2026-12-11 | questions A-B               | A: follow Druaga; B: galaga3 sets after the base port |
| 2026-12-11 | base port (section 5)       | `make elab`, `make check`, `make roms` (md5) pass |
| 2026-12-11 | hardware test 1             | playable; btnC reset hangs (fix: `gaplus_warm_reset`, rebuild pending) |
| 2026-12-11 | hardware test 2             | btnC reset pass; left column lost (fix: blanks undelayed, rebuild pending) |
| 2026-12-11 | hardware test 3             | pass (user): picture complete, btnC reset |
| 2026-12-11 | Galaga 3 survey (section 6) | 4 sets complete by CRC; no core change |
| 2026-12-11 | Galaga 3 sets (section 6, plan 1-3) | `make roms` all 5 sets, `make elab`, `make check` pass |
| 2026-12-11 | hardware, `galaga3`         | pass (user)                    |
| 2026-12-15 | rebuild `gaplus` (user)     | hardware pass; WNS 1.459, WHS 0.051, 8580 LUT, 40.5 BRAM; no_clock 0 |
