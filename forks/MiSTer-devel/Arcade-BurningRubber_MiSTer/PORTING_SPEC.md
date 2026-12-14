# Burnin' Rubber (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a) passes on hardware (user, 2026-12-14: "works as
advertised"). Routed timing met (section 3b). MiSTer build (`make quartus`) not run. Selected from
`forks/MiSTer-devel/SURVEY.md` section 7.3, rank 10 (user, 2026-12-14: "yes, start the
Burning Rubber spec"); decisions A-H approved as proposed (user, 2026-12-14: "cloned, go
ahead with the base port").

## 1. Upstream

| Item       | Value                                                                  |
|------------|------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-BurningRubber_MiSTer>          |
| Commit     | `55212a978597f011152a70861cb21b26ec8b3e1f` (2026-07-14, "Add RBF")     |
| SRC_DIR    | `rtl`; root files `Arcade-BurningRubber.sv`, `files.qip`               |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                         |
| Board top  | none for the Basys 3: `Arcade-BurningRubber.sv` is the MiSTer `emu`;   |
|            | core entity `burnin_rubber` (`rtl/burnin_rubber.vhd`)                  |
| Romsets    | one MRA, `releases/Burnin' Rubber.mra`, set `brubber`                  |
| License    | no root `LICENSE`. Core VHDL by Dar (DarFPGA); T65 (MikeJ), YM2149     |
|            | (MikeJ), `gen_ram` (Peter Wendrich): headers in the files              |

Survey clone: `~/tmp/brubber_survey` (2026-12-14, full history, not tracked). Last core
changes upstream: 2026-04-17 video flip (#18), 2026-07-14 `burnin_rubber.vhd` (8 lines,
with the RBF and `sys` update, #19). Fork tree: `MiSTer-devel/Arcade-BurningRubber_MiSTer`,
cloned by the user 2026-12-14, branch `Port-to-Basys-3` at the commit above.

## 2. Survey (2026-12-14)

- Core: Dar's Burnin' Rubber (Data East, 1982; Bump 'n' Jump hardware), the same
  family and structure as Burger Time (`forks/MiSTer-devel/Arcade-BurgerTime_MiSTer/`).
  VHDL, entity `burnin_rubber` below `emu`.
- Files (`files.qip`): `rtl/burnin_rubber.vhd`, `rtl/burnin_rubber_sound.vhd`,
  `rtl/dpram.vhd`, `rtl/gen_ram.vhd`, `rtl/YM2149_linmix_sep.vhd`, `rtl/cpu/T65*.vhd`,
  `rtl/pause.v`, `rtl/hiscore.v`.
- Identical to the Burger Time upstream (`eae5fda`): `dpram.vhd`, `gen_ram.vhd`,
  `YM2149_linmix_sep.vhd`, `T65_MCode.vhd`, `T65_ALU.vhd`, `T65_Pack.vhd`. `T65.vhd`
  differs (12 diff lines, not reviewed). `burnin_rubber_sound.vhd` differs from
  `burger_time_sound.vhd` by 34 diff lines.
- Clocks: one clock `clock_12` 12 MHz (MiSTer PLL `clk_sys`; the PLL also makes
  `clk_24`, `clk_48` for `arcade_video`). `clock_6` toggle register as pixel and clock
  enable; `cpu_ena` (main 6502) at 12 MHz / 16 = 750 kHz. `clock_12n` (inverted clock)
  for RAMs, ROM read ports and one video process. Sound board as Burger Time:
  `clock_500K` (counter bit, 12 MHz / 24) and `ayx_clock` (counter bit, 12 MHz / 8),
  logic-made.
- Pause on the sound clock: `burnin_rubber.vhd` maps `clock_12 => clock_12 and not
  paused` into `burnin_rubber_sound`. An expression as a port actual is VHDL-2008;
  Vivado reads `.vhd` as VHDL-93 by default (to check in `make elab`, decision F).
- Main CPU opcode decrypt: bits 5 and 6 swapped on `cpu_sync` fetches
  (`cpu_di_dec`), inside the core.
- ROM loading: at run time (`dn_addr` 16 bits, `dn_wr`, index 0) into `dpram`
  instances. MRA download image (52 KB, part order of the MRA):

| Image         | Parts                    | Instance            | Decode (dn_addr)    |
|---------------|--------------------------|---------------------|---------------------|
| 0x0000-0x3FFF | `brubber.12c`, `.12d`    | `program_rom` (16K) | (15:14) = 00        |
| 0x4000-0x5FFF | `bnj4e.bin`              | `fg_sp_graphx_1`    | (15:13) = 010       |
| 0x6000-0x7FFF | `bnj4f.bin`              | `fg_sp_graphx_2`    | (15:13) = 011       |
| 0x8000-0x9FFF | `bnj4h.bin`              | `fg_sp_graphx_3`    | (15:13) = 100       |
| 0xA000-0xAFFF | `bnj10e.bin`             | `bg_graphx_1`       | (15:12) = 1010      |
| 0xB000-0xBFFF | `bnj10f.bin`             | `bg_graphx_2`       | (15:12) = 1011      |
| 0xC000-0xCFFF | `bnj6c.bin` sound        | sound `program_rom` | (15:12) = 1100      |

- RAMs: `wram` 2 KB (`dpram`, port A for `hiscore`), `fg_ram_low`/`high`,
  `background_ram`, `sprite_buffer_ram`, `color_ram` (`gen_ram`), sound RAM 2 KB.
- Block RAM estimate (not measured): ROMs 52 KB, about 13 tiles; RAMs and shell a few
  more. Burger Time (64 KB image) is the reference.
- DIP switches: MRA `switches default="80,00"`. `emu` passes `dip_sw1 = ~dsw[0]`
  (coinage slot 1/2, cabinet bit 7) and `dip_sw2 = ~(dsw[1] & 0x1F)` (lives, bonus,
  continue, difficulty).
- Inputs: active high; one fire button, 8-way joystick, two players alternating
  (both player inputs from the same `joy` in `emu`), `coin2` from the second MiSTer
  joystick.
- Video: 3/3/2 colour, syncs from the core, pixel 6 MHz (`clock_6`), picture vertical
  (MRA `rotation vertical (cw)`). Flip: `flip` input (OSD, #18) XOR `cocktail_flip`
  (CPU write, enabled by `dip_sw1(7)`).
- Audio: 11-bit unsigned (`audio_out`), two AY-3-8910 (YM2149 model), 6502 sound CPU.
- Hiscore (MRA index 5, NVRAM 624 bytes) and pause: MiSTer features.
- Local romset: `~/roms/brubber.zip`, 8 parts, 53248 bytes; CRCs match the MRA.
  `~/roms/bnj.zip` (Bump 'n' Jump) present, not used by this core's MRA.

## 3. Plan and decisions

Approach as the Burger Time port, on the shared shell (`B3_SHELL=1`). Decisions
proposed by the agent, approved by the user (2026-12-14):

- A. Fork tree `MiSTer-devel/Arcade-BurningRubber_MiSTer`, branch `Port-to-Basys-3`
  from the commit of section 1; clone by the user (agent git policy).
- B. One set, `brubber`, no `SET` variable. `bnj` (Bump 'n' Jump) out of scope: needs
  a check of its ROM layout against the core (open).
- C. Clocks as Burger Time: MMCM 12 MHz core clock, 24 MHz scan doubler clock
  (`CLK_MHZ=12`, `CLK2_MHZ=24`, `MMCM_D=1`, `MMCM_M=6`, `MMCM_O0=50`, `MMCM_O1=25`).
- D. Logic-made sound clocks (`clock_500K`, `ayx_clock`) kept as upstream, declared
  as generated clocks in the XDC (Burger Time precedent; register names from the
  first synthesis).
- E. ROM init: core patch `brubber_rom_init` as `btime_rom_init`: generic `ROM_INIT`
  (default false) on `burnin_rubber` and `burnin_rubber_sound`, `rom_file` names on the
  seven ROM instances. `DERIVED=dpram.vhd:dpram_vivado.vhd`, reused from Burger Time
  (same upstream `dpram.vhd`).
- F. Pause clock expression: `paused` tied to '0' in the wrapper. If Vivado rejects
  the port actual expression (VHDL-93), the minimal fix to choose with the user: set
  `burnin_rubber.vhd` to VHDL-2008 in the `.xpr` only (no core change), or a core
  patch behind a generic (default: upstream expression).
- G. DIP switches: sw0-sw4 = MRA bank 2 (lives, bonus, continue, difficulty), switch
  up inverts the MRA default bit. Bank 1 (coinage, cabinet) fixed at the MRA default
  (`0x80`, upright). As Burger Time E.
- H. Flip on sw11 (`flip`), hiscore and pause tied off, `coin2` 0. Joystick on Pmod
  JXADC, PmodAMP2 on Pmod JA (`forks/SPEC.md` section 2, MiSTer-devel standard).
  Fire on the CX78+ button and keyboard as the other single-button ports.

Verification plan: `make roms` (seven ROM files equal the zip parts), `make elab`,
`make check`; synthesis and hardware test by the user; `make quartus REF=<commit>` per
`forks/SPEC.md` section 1 if a core file changes.

## 3a. Base port (2026-12-14)

- `machine.conf`: values of Burger Time (section 3, C, E), `PRJ=TOP=burnin_rubber_basys3`,
  `PROM_SCRIPT=make_burnin_rubber_roms.sh`, `ZIP_SHA256` of the pinned archive.
- Core patch `brubber_rom_init` (decision E): generic `ROM_INIT` (default false) on
  `burnin_rubber` and `burnin_rubber_sound`, `rom_file` names and the `entity` keyword
  on the seven ROM instances, `init_file` declared in `dpram.vhd` (unused).
- `make roms` (`basys3/tools/make_burnin_rubber_roms.sh`, `.py`, derived from Burger
  Time): download image from the MRA, routed through a model of the 16-bit download
  decode (section 2 table), coverage checked against the decode. Package
  `burnin_rubber_roms_pkg`: `rom_depth`, `BRUBBER_SW0/1` (MRA default `80,00`).
- Wrapper `burnin_rubber_basys3.vhd`: MMCM (12, 24 MHz), core with `ROM_INIT => true`,
  shell (`AUDIO_BITS => 11`, `SYS_MHZ => 12`, syncs active low). `dip_sw1 = not
  BRUBBER_SW0`, `dip_sw2 = not ((BRUBBER_SW1 xor sw4..0) and 1F)` (as `emu`). `flip`
  on sw11, `paused`, hiscore inputs and `coin2` tied to 0, `dn_*` tied off.
- XDC: Burger Time constraints, generated clocks on
  `burnin_rubber/burnin_rubber_sound/clock_div2_reg[4]` (/24) and `clock_div1_reg[2]`
  (/8). Register names taken from Burger Time (same sound code): to confirm in the
  first synthesis (critical warning if not found).
- `.xpr` derived from Burger Time: same shell, T65, YM2149, `gen_ram`; seven ROM files,
  package, `dpram_vivado.vhd` (Burger Time copy, package renamed).
- Fork files as Burger Time: `Makefile`, `LICENSE`, `basys3/build.tcl` (identical but
  names), `basys3/README.md`, `README.txt` section. `fork_gitignore.patch` is the
  Burger Time patch unchanged: the upstream `.gitignore` is the same (CRLF) file;
  `corepatch` on it gave a patch that `check` does not apply.
- Decision F: `make elab` (xvhdl) accepts `clock_12 and not paused` as a port actual
  in the VHDL-93 file. Synthesis acceptance open (first build).
- Checks (2026-12-14): `make roms` (seven ROM files equal the zip parts), `make elab`
  passed (warnings: missing timescale of `rom_mem.v`, `scandoubler_new.v`, as other
  ports), `make audit` no findings, `make check` passed.

## 3b. First build (user, 2026-12-14)

- Bitstream built (fork commit `141bc96`), `metrics.csv` row written.
- Synthesis accepts the pause clock expression (decision F closed, no change).
- Both generated clocks found (`clock_500k` 0.5 MHz, `ayx_clock` 1.5 MHz in the clock
  summary); no critical warnings in the run logs.
- Placed: 2166 LUTs, 1488 registers, 16.5 block RAM tiles (33 %), 5 DSP.
  Routed: WNS 28.163 ns, WHS 0.049 ns.
- Hardware (user): "works as advertised". Individual items (orientation, each DIP
  switch, sound) not reported separately.

## 4. Status

| Date       | Step                        | Result                       |
|------------|-----------------------------|------------------------------|
| 2026-12-14 | survey, plan (sections 2-3) | decisions A-H approved       |
| 2026-12-14 | base port (3a)              | roms, elab, audit, check     |
|            |                             | pass                         |
| 2026-12-14 | build, hardware test (user) | pass, WNS 28.163, WHS 0.049  |
