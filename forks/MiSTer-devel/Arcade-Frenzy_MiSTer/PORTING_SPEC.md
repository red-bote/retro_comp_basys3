# Frenzy (MiSTer) Basys 3 port: porting specification

Status: ported, hardware pass (user, 2026-12-16: "looks good").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Frenzy_MiSTer>                 |
| Commit     | `e74813f74344985caa5f9dac472a07dd974f99ea` (2024-05-27)                |
| SRC_DIR    | `rtl` (`dpram.vhd` at the repository root, CRLF)                       |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-Frenzy.sv` is the MiSTer `emu`           |
| Romsets    | `Frenzy (Rev RA1).mra` (set `frenzy`)                                  |

## 2. Survey (2026-12-16, clone by the agent on user request)

- User, 2026-12-16: "go for Frenzy". Clone in `MiSTer-devel/Arcade-Frenzy_MiSTer`,
  branch `Port-to-Basys-3` from the commit above.
- Core: Dar's Berzerk core (`rtl/berzerk.vhd`, `berzerk_sound_fx.vhd`,
  `berzerk_speech.vhd`, `video_gen.vhd`, `gen_ram.vhd`, T80 `T80se`), compared with
  the archive of the Berzerk port (`96dc6d6`, fetched to the job's temporary
  directory, read only): `berzerk_speech.vhd` and `gen_ram.vhd` equal; differences:
  - `berzerk.vhd` (about 110 lines): Frenzy memory map (program ROM 1 16 KB at
    0x0000-0x3FFF, program ROM 2 4 KB at 0xC000-0xCFFF, CMOS RAM `mosram` at
    0xF800-0xFBFF), download decode, inputs F4-F6 read 0x01, `dbg_cpu_di` output
    not commented out, no `hcnt_r` register.
  - `video_gen.vhd`: `hblank` at `hcnt` 8 / 456 (Berzerk 7 / 455).
  - `berzerk_sound_fx.vhd`: one process sensitivity list.
  - `dpram.vhd`: at the repository root, older form.
- Clocks: MiSTer PLL 40 MHz (`clk_sys`: download, NVRAM) and 10 MHz (`clock_10`,
  core). `cpu_clock` made in logic from `hcnt` (Berzerk: generated clock in the XDC).
- ROM loading: run time, index 0 (`dn_addr` 16 bits). MRA image (40 KB): ROM1-ROM4
  (4 x 4 KB, `program1` 0x0000-0x3FFF), ROM5 four times (0x4000-0x7FFF, `program2`
  4 KB decodes 0x4000-0x4FFF), speech `e169-1cvo`, `e169-2cvo` (0x8000-0x8FFF,
  `speech_rom` 4 KB). `prom.6e` of the zip not used by the core.
- NVRAM: `mosram` (1 KB CMOS RAM, settings and high scores) saved and restored by
  the MiSTer `nvram` module (index 4); MRA index 3 is that module's configuration,
  not RAM contents. Without a saved file `mosram` starts with the RAM's power-up
  contents.
- DIP switches: no `<switches>` in the MRA; OSD options (status bits, default 0):
  `dip_f3` = {language (2), 0, 0, bonus life (4: none, 1k-15k)}, `dip_f2` =
  {0000, crosshair, input test, colour test, colour test}. Cabinet (status 12) to
  the `cocktail` port. Colour mode Bright/Dark (status 16) in the MiSTer top.
- Controls: 8-way joystick, one fire button, start 1/2, coin.
- Block RAM estimate: program ROMs 20 KB, speech 4 KB, video and colour RAM,
  `mosram`: about 10 of 50.

## 3. Plan and assumptions (approved by the user, 2026-12-16: "As proposed")

Approach as the Berzerk port, on the shared shell.

- A. Fresh port, one set `frenzy`, no `SET` variable.
- B. Clocks as Berzerk: one MMCM, VCO 600 MHz, 20 MHz (scan doubler, 4 x 5 MHz
  pixel) and 10 MHz (core). `clk_sys` of the core on 10 MHz (only the unused
  download and NVRAM ports use it).
- C. `cpu_clock` kept as upstream, generated clock in the XDC (Berzerk XDC; the
  register name checked by `make elab` and the build's `check_timing`).
- D. Core change `frenzy_rom_init` as `berzerk_rom_init`: generic `ROM_INIT`
  (default false) on `berzerk` and `berzerk_speech`, ROM contents names as `dpram`
  generic `init_file`, `entity` keyword on the three ROM instances, `init_file`
  declared in the root `dpram.vhd` (CRLF kept). `dpram_vivado.vhd` (DERIVED) from
  the root `dpram.vhd`.
- E. DIP switches (down = MiSTer default 0): sw0-sw3 bonus life, sw4-sw5 language,
  sw6 colour test, sw7 input test, sw8 crosshair. Upright.
- F. Controls: player 2 on the player 1 controls; fire Left Ctrl or joystick fire
  (one button: no CX78+ mode). Coin btnU, btnD and key 5.
- G. Colours: Berzerk `colour3`, sw12 dark colours (MiSTer colour mode Dark).
- H. `vblank` to the shell changed only at the rising edge of `hblank` (Berzerk 3b
  fix, `hblank_d`, `vblank_h`), checked with FRAME on hardware.
- I. `mosram` not saved (no NVRAM on the Basys 3): high scores and settings kept
  until power-off.
- J. Pause, NVRAM ports, cocktail tied off; debug outputs open.

Steps: `machine.conf` (pin archive); meta patches from Berzerk; core patch;
wrapper `frenzy_basys3.vhd`; XDC; `.xpr`; ROM scripts from the MRA image through a
model of the download decode; `make roms`, `make elab`, `make audit`, `make check`;
build and hardware test by the user.

## 3a. Base port (2026-12-16)

- `machine.conf`: Berzerk's, archive pinned (SHA-256 of the GitHub zip of
  `e74813f`), `DERIVED=../dpram.vhd:dpram_vivado.vhd` (the root `dpram.vhd`; paths
  in `DERIVED` are relative to `SRC_DIR`); derived patch
  `basys3/dpram_to_dpram_vivado.patch` from Berzerk's (source path
  `rtl/../dpram.vhd`). Berzerk's and Frenzy's `dpram.vhd` differ only in line
  endings (CRLF here), so the Vivado copy is Berzerk's.
- Meta patches seeded from Berzerk (renamed): wrapper, XDC, `.xpr`, `Makefile`,
  `build.tcl`, ROM scripts, READMEs, `LICENSE`; `fork_gitignore` Berzerk's
  unchanged (upstream `.gitignore` equal).
- Core patch `frenzy_rom_init` (assumption D): Berzerk's change on Frenzy's files;
  contents names `frenzy_prog1` (16 KB), `frenzy_prog2` (4 KB), `frenzy_spch`
  (4 KB); `dpram.vhd` hunk with CRLF.
- `readme_basys3_section`: section in `README.txt`.
- ROM generator: Frenzy decode (`prog_rom_1_cs` 0x0000-0x3FFF, `prog_rom_2_cs`
  0x4000-0x4FFF, `spch_rom_1_cs` 0x8000-0x8FFF), no CRC aliases; the MRA path in
  the shell script. Three files compared with the zip parts (`1c-0`..`5d-3`,
  `6d-4`, `1c` + `2c`): equal.
- Wrapper `frenzy_basys3.vhd`: `dip_f2 = "0000" & sw8 & sw7 & sw6 & sw6`,
  `dip_f3 = sw5 & sw4 & "00" & sw3..sw0` (MiSTer top mapping, assumption E);
  `dbg_cpu_di` open; `vblank_h` comment for 8 pixels (Frenzy `hblank` 8/456).
- XDC: Berzerk's generated clock `cpu_clock` on `berzerk/video_gen/hcnt_reg[0]`
  (same instance names).
- Checks: `make roms`; `make elab` passed (no warnings); `make audit`: no findings;
  `make check` passed.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | clone, survey, plan          | approved (section 3)         |
| 2026-12-16 | base port (3a)               | roms, elab, audit, check     |
| 2026-12-16 | build, hardware test (user)  | pass; WNS 37.547, WHS 0.067, |
|            |                              | 2404 LUT, 10 BRAM, 1 DSP     |
