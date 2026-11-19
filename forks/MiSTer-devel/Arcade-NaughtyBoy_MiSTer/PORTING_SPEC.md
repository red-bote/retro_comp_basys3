# Naughty Boy Basys 3 port: porting specification

Status: base port (section 3a), audio gain x8 by default, x1 with sw10 up (section 3b).
Sound on hardware at about the level of the other machines (user, 2026-11-10).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-NaughtyBoy_MiSTer>               |
| Commit     | `519a5a6e2ffc78caffd45eeb03414c651409cade` (2026-07-15)                  |
| ZIP_SHA256 | `52b8f3003f2b2c8b774c127d5e83c24236d747ab0741ccd3815fcab0fefad50e`       |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-NaughtyBoy.sv` is the MiSTer `emu` top     |
| Romsets    | `naughtyb.zip`, Pop Flamer bootleg `popflamen.zip` (local, see 2)        |

## 2. Survey (2026-11-09, user clone)

- Core by darfpga (`rtl/naughty_boy.vhd`, 2025), VHDL, T80se Z80. Sound synthesized
  in logic (`naughty_boy_effect1-4.vhd`, `naughty_boy_noise.vhd`, `tms3615.vhd`), no
  samples. 12-bit audio.
- Clocking: one 12 MHz clock `clock_12` (MiSTer PLL `outclk_0`), pixel enable 6 MHz,
  CPU enable from `hcnt`. `clock_50` unused (tied 0 in the MiSTer top). Logic-made
  clocks:
  - `tms3615` runs on `tms3615_sys_gated` = `hcnt(0)` and not `pause` (its
    `clk_sys`), `clk_snd` sampled there with edge detection.
  - The effects run on `clock_12_snd_gated` = `clock_12` and not `pause`, a gated
    clock (with `pause` tied '0' on the Basys 3 it reduces to `clock_12`).
  - `vcnt(0)` (effect 2) and the `tms3615` note clock are sampled with edge detection,
    not clocks.
  As Mappy: generated-clock constraint for `hcnt(0)` in the XDC (true to source),
  clock-enable conversion to the backlog.
- ROM loading: at run time through `dn_addr` / `dn_wr` / `dn_data` (`ioctl` index 0)
  into `dpram` instances: program 16 KB (`prog`, `dpram (14,8)`), graphics 4 x 4 KB
  (`frgnd_bit0-1`, `bkgnd_bit0-1`). The two palette PROMs are VHDL constants in the
  repository (`prom_palette_1.vhd`, `prom_palette_2.vhd`), not loaded.
- `dpram.vhd`: Quartus `altsyncram`. Vivado needs a derived inferable copy.
- RAM: work RAM, foreground and background RAM (`gen_ram`).
- Block RAM estimate: about 32 KB ROM and a few KB RAM, about 10 of 50 RAMB36 tiles.
- DIP switches: from the OSD (`status`): lives 2-5, difficulty, bonus life, cabinet.
  `dip_switch = {status[12], status[10], 0, 1, status[14:13], status[9:8]}`, default
  (status 0) `x"10"`.
- Inputs: coin, 2 starts, per player left / right / down / up / fire. Flip screen from
  the OSD. Video 15 kHz, 2 bits per colour, picture sideways (vertical game).
- Sets: Naughty Boy (`naughtyb.zip`) and Pop Flamer, bootleg conversion (files
  `pfb2-*.bin`, same layout, same built-in palette). The MRA names `popflamn.zip`, the
  current MAME set is `popflamen` ("Pop Flamer (bootleg on Naughty Boy PCB)", user,
  2026-11-10), local `popflamen.zip`. The local `popflame.zip` is the parent set
  (`ic*.pop` files), not used.

## 3. Plan

1. Tooling: `machine.conf` with `BOARD_TOP` empty (wrapper as a new file, as Kangaroo
   and Zaxxon), `SRC_DIR=rtl`, project in `rtl/basys3/`. MMCM 12 MHz (core) and
   24 MHz (MiST scan doubler, 4 x the 6 MHz pixel rate).
2. ROMs at build time, as Zaxxon: core patch, generic `ROM_INIT` and a ROM name on the
   5 ROM `dpram`s. `make roms SET=naughtyb|popflamen` writes a generated VHDL package
   (ROM contents). Derived `dpram_vivado.vhd`: inferable dual-port RAM with the
   contents from the package. `dpram.vhd` gets the generic declared (unused) so the
   MiSTer build elaborates.
3. Wrapper `naughty_boy_basys3.vhd`: keyboard, buttons, JA joystick, DIPs on switches
   (default `x"10"` xor switches), PmodAMP2 (12-bit audio to a 1-bit DAC), flip on
   sw11, scan doubler at 24 MHz.
4. XDC: generated clock for `hcnt(0)` (tms3615), pin names from the routed reports.
5. Vivado fixes as needed (T80 version, vector widths, as Zaxxon).
6. Later: picture rotation, README, GitHub fork. Refactoring candidate: the ROM
   package generator of Zaxxon as a shared tool for the MiSTer forks (to be agreed).

## 3a. Base port (user, 2026-11-09: go ahead)

- `machine.conf`: `BOARD_TOP` empty, MMCM VCO 600 MHz, 12 MHz (`MMCM_O0=50`) and
  24 MHz (`MMCM_O1=25`), `DERIVED=dpram.vhd:dpram_vivado.vhd`. Third-party imports as
  Zaxxon.
- ROMs: `make roms SET=naughtyb|popflamen` (`rtl/tools/make_naughty_boy_roms.sh`, from
  the Zaxxon script) writes `rtl/roms/naughty_boy_roms_pkg.vhd`: program 16 KB and the
  4 graphics ROMs, cut from the MRA download image (`prog` 0000, `bkgnd_bit0-1`
  4000/5000, `frgnd_bit0-1` 6000/7000). Generated, not committed.
- Core patch `naughty_boy_rom_init`: `naughty_boy` generic `ROM_INIT` (default false),
  third `dpram` generic `rom_file("nb_prog")` etc. on the 5 ROMs, `dpram.vhd` declares
  `init_file` (unused). No Vivado syntax fixes needed (T80 in `rtl/cpu/` has the
  `entity` keyword).
- Derived `dpram_vivado.vhd`: the `altsyncram` replaced by an inferable dual-port RAM
  (same ports, enables, registered address, new data on read during write), contents
  from the package.
- `.xpr`: `naughty_boy.vhd` as VHDL-2008 (expressions in port maps, `wren_a => dn_wr
  and rom20_cs`).
- Wrapper `naughty_boy_basys3.vhd`: player buttons {left, right, down, up, fire} as the
  MiSTer top, player 2 = player 1. DIPs `{sw5, sw4, '0', '1', sw3-2, sw1-0}` (MiSTer
  layout, default x"10"). sw11 flip. Audio unsigned 12-bit to the DAC. Syncs active
  low from the core.
- XDC: `create_generated_clock hcnt0` on `naughty_boy/video_gen/hcnt_i_reg[0]/Q`,
  divide by 4 (3 MHz, the `tms3615` `clk_sys`, 506 registers). Remaining `no_clock` 2:
  `tms3615_clk` is a conditional assignment without a final `else` (`naughty_boy.vhd`),
  inferred as a latch (1 LDCE) whose gate comes from `tms3615_octave`. Only sampled as
  data in `tms3615`. Left as in the source.
- Fork files (creation patches): `Makefile`, `LICENSE`, `.gitignore` (none upstream),
  `rtl/basys3/build.tcl`, `rtl/tools/make_naughty_boy_roms.sh`.
- Build (agent): LUTs 2347, block RAM 10.5 of 50, timing met (WNS +34.257 ns, WHS
  +0.052 ns). `make elab`, `make diffs`, `make check` passed.
- Backlog: `hcnt(0)` clock and the latch to clock enables (refactoring).

## 3b. No sound heard (2026-11-10)

- Hardware test (user): no sound. Zaxxon and Kangaroo sound good on the same
  bench.
- Routed netlist: effects, noise, `tms3615` and the audio adders present, DAC output on
  JXADC1 as Zaxxon.
- Simulation (xsim, core with the ROM package, scratch test bench):
  - `ena_pix` (`naughty_boy_video.vhd`) has no initial value: 'U' in simulation, the
    CPU enable never rises. In hardware the register starts at 0. Forced to 0 at start
    in the test bench (xsim `add_force`). Simulation only.
  - The CPU writes `sound_a` / `sound_b` (15 at boot, then 0, written in the attract
    loop). Audio at boot 497-591, then 512 (silence). No sound from coin or start in
    2.5 s.
  - Level: the output spans about 2 % of the 12-bit range around 512, about 30 dB
    below Zaxxon and Kangaroo on the same DAC. The MiSTer top passes it unscaled
    (`AUDIO_L = {audio, 4'b0000}`).
- Wrapper: sw10 up = gain x8 around 512, clipped to 12 bits, re-centred at 2048
  (sw10 down: the core output unchanged). No core change. Hardware (user): x8 gives
  about the level of the other machines, PmodAMP2 GAIN stays low.
- Then (user, 2026-11-10): x8 the default, sw10 up = x1 (switches down = default).
  Build: timing met (WNS +33.588 ns, WHS +0.073 ns), `make check` passed.
- Build (agent): timing met (WNS +33.490 ns, WHS +0.059 ns). `make elab`, `make diffs`,
  `make check` passed.

## 3c. Backlog: scanline levels (user, 2026-11-10)

- The MiST `scandoubler_new.v` import selects the scanline levels one bit too low
  (bits 4..1 of each 6-bit colour for 1/2), so the top colour bit is lost on scanlines.
  Fixed in the Congo Bongo port (its section 3b). Applied here since 2026-11-19
  (`forks/third_party/mist/scandoubler_new.patch`, shell step 4).
- Hardware (user, 2026-11-10): no visible scanline artefacts in this port (sw14 up).
  To look at the next time this port is changed: apply the same patch.

## 3d. Basys 3 files at the repository root (user, 2026-11-13)

As Zaxxon (its `PORTING_SPEC.md` sections 3i, 3j): `rtl/basys3/` moved to `basys3/`,
`rtl/tools/` and `rtl/roms/` below it, so `rtl/` holds only upstream files and core
patches.

- `machine.conf`: `B3_DIR=basys3`, `UNZIP_DIR=basys3/tools/unzip`.
- `.xpr`: core sources `$PPRDIR/../rtl/...`, ROM files `$PPRDIR/roms/...`. Stale Vivado
  outputs (`.cache`, `.gen`, `.hw`, `.ip_user_files`, `.sim`) removed, `.runs` kept.
- Makefile, `.gitignore`, READMEs, ROM scripts (make_naughty_boy_roms.sh): new paths.
- Comments: wrapper header `Source:` line dropped (no source top). Port comments
  start with a capital letter and end with a period. `ROM_INIT` and `init_file`
  comments of the core patches reworded.
- Patches: creation patches with the new paths, core patches with changed files
  rewritten, `make diffs`.
- Checks: `make check`, `make elab`, `make roms`. Build by the user.

## 3e. Pmod swap: joystick on JXADC, PmodAMP2 on JA (user, 2026-11-15)

User: reverse the Pmod headers of the MiSTer-devel ports (`forks/SPEC.md` section 2).

| Device    | Before                    | After                                         |
|-----------|---------------------------|-----------------------------------------------|
| Joystick  | JA 1/2/3/4/7, `JA` in     | JXADC 1/2/3/4/7 (J3/L3/M2/N2/K3), `JXADC` in  |
| PmodAMP2  | JXADC 1/2/4, `JXADC` out  | JA 1/2/4 (J1/L2/G2), `JA` out                 |

- Wrapper: port directions and widths swapped, joystick synchronizer reads `JXADC`,
  audio drives `JA(3 downto 0)`, header and comments updated.
- XDC: JA and JXADC sections rebuilt from the Digilent master, pull-ups on the
  joystick pins (JXADC).
- README: hardware line and IO table.
- Checks: `make check`, `make elab`. Build and hardware test by the user.

## 3f. Shared Basys 3 shell (2026-11-19, forks/shell/SPEC.md step 3)

- Stopped first (two board clocks). The shell got a `clk_vid` input (user, option A):
  scan doubler and VGA output on `clk_vid`, the rest on `clk_sys`.
- Shell: `clk_sys => clock_12`, `clk_vid => clock_24`, `AUDIO_BITS => 12`,
  `AUDIO_SIGNED`, `SYNC_HIGH`, `LED_EXT` false (syncs active low from the core).
  Colours by `expand6` (2-bit `ab` to `ababab`, as before). Same clock per register as
  the old wrapper.
- Kept in the top: clocks, input and DIP mapping, the sw10 audio gain (12 MHz, before
  the shell's DAC).
- `naughty_boy_basys3.vhd` 333 to 217 lines. `machine.conf` `B3_SHELL=1`, `.xpr`
  entries, README section "Board side" (patch regenerated).
- Checks: `make elab`, `make check` passed. Build and hardware test by the user.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-09 | survey, spec, plan           | approved (user)              |
| 2026-11-09 | base port (3a), build        | bitstream, timing met        |
| 2026-11-10 | hardware test                | no sound heard (user)        |
| 2026-11-10 | simulation, gain sw10 (3b)   | bitstream, timing met        |
| 2026-11-10 | hardware test (sw10 up)      | sound good (user)            |
| 2026-11-10 | x8 default, sw10 up = x1     | bitstream, timing met        |
| 2026-11-10 | READMEs                      | basys3 README, root section  |
| 2026-11-10 | hardware test (popflamen)    | good (user)                  |
| 2026-11-13 | basys3/ at repo root (3d)    | check, elab, build by user   |
| 2026-11-15 | Pmod swap (3e)               | check, elab, build by user   |
| 2026-11-19 | shared shell (3f)            | elab, check, build by user   |
| 2026-11-19 | shell build, hardware        | pass (user), setup/hold met  |
| 2026-11-19 | shared third-party (step 4)  | scanline fix, check passed   |
| 2026-11-19 | step 4 build, hardware       | pass (user), WNS 33.110, WHS |
|            | scanlines sw14               | 0.108                        |
