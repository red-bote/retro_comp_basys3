# Dig Dug Basys 3 port: porting specification

Status: base port passes on hardware (user, 2026-12-01, section 3a). Selected from
`forks/MiSTer-devel/SURVEY.md` section 7.3, rank 2 (user, 2026-12-01).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-DigDug_MiSTer>                   |
| Commit     | `3022bcc3e18b0284b9473f1e0d45c136e676e5c9` (2026-07-02)                  |
| ZIP_SHA256 | from `make fetch`                                                        |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-DigDug.sv` is the MiSTer `emu` top         |
| Romsets    | `digdug.zip` (MRA `Dig Dug (Rev 2).mra`, MAME 0.220), one MRA            |
| License    | `LICENSE`: GPL-3.0                                                       |

## 2. Survey (2026-12-01, agent, local clone `MiSTer-devel/Arcade-DigDug_MiSTer`,
master at `3022bcc`, clean)

- Core by MiSTer-X (2017, "FPGA DigDug for XILINX Spartan-6"), MiSTer port 2019.
  Verilog. Top module `FPGA_DIGDUG` (`rtl/FPGA_DIGDUG.v`).
- CPUs: three Z80 as TV80 (`rtl/cpu/tv80*.v`, Verilog, Guy Hutchison), through
  `CPUCORE` (`rtl/cpucore.v`). Not the T80 (VHDL) of the other Namco and Konami
  ports: the T80 patches of earlier ports do not apply.
- Namco customs: 51xx/53xx I/O as logic (`DIGDUG_CUSIO.v`, `DIGDUG_IODEV.v`). The
  romset's `51xx.bin`, `53xx.bin` and `136007.109` are not used.
- Sound: Namco WSG, 3 channels (`rtl/wsg.v`), `SOUT` 8 bits unsigned.
- Clocking: one master clock `MCLK` 48 MHz. The core divides it into logic-made
  clocks (register outputs used as clocks):

  | Net (module)                     | Rate     | Source                         |
  |----------------------------------|----------|--------------------------------|
  | `CLK24M` = `DEV_CL` (`CPUARB`)   | 24 MHz   | `clkdiv[0]`                    |
  | `CLK12M` (`CPUARB`)              | 12 MHz   | `clkdiv[1]`, both edges used   |
  | `CPU0CL`, `CPU1CL`, `CPU2CL`     | 3 MHz    | registers on `CLK12M`, phased  |
  | `VCLKx2` (`DIGDUG_VIDEO`)        | 12 MHz   | `clkdiv[1]`, inverted for ROMs |
  | `VCLK`, `PCLK` = `~VCLK`         | 6 MHz    | `clkdiv[2]`, both edges used   |
  | `WSGCLKx4` (`WSGCLKGEN`)         | 96 kHz   | register on `CLK48M` (comment) |
  | `PCMCLK` (`WSGCORE`)             | divided  | from `WSGCLKx4`                |
  | `clkdiv[3]` (`DIGDUG_CLATCH`)    | 1.5 MHz  | counter on `CL` (24 MHz)       |

  `ROMCL` (`clk_sys` on MiSTer, 24.576 MHz) writes the downloaded ROMs only.
- Video: `HVGEN.v` (in `rtl/`, instantiated by the MiSTer top) on `PCLK` 6 MHz: 384
  pixels per line (15.625 kHz), 263 lines (59.4 Hz), 288 x 224 visible. Syncs active
  low. `POUT` 8 bits, 3/3/2 (MiSTer top: `{oPIX[7:6],..}` to 4/4/4). Vertical game
  (MRA `vertical (cw)`), `V_FLIP` input.
- ROMs: 11 `DLROM`/`DLROMe` instances (`dprams.v`, write port `ROMCL`), loaded through
  `ROMAD[15:0]`, `ROMDT`, `ROMEN` (`ioctl` index 0):

  | Offset    | MRA parts                      | Size   | Instance                   |
  |-----------|--------------------------------|--------|----------------------------|
  | 0000-3FFF | `dd1a.1`-`dd1a.4`              | 16 KB  | `DIGDUG_CORES` `rom0`      |
  | 4000-7FFF | `dd1.15`, `.14`, `.13`, `.12`  | 16 KB  | `DIGDUG_SPRITE` `spchip`   |
  | 8000-9FFF | `dd1a.5`, `dd1a.6`             | 8 KB   | `rom1`                     |
  | A000-AFFF | `dd1.7`                        | 4 KB   | `rom2`                     |
  | B000-BFFF | `dd1.10b`                      | 4 KB   | `DIGDUG_VIDEO` `bgscrn`    |
  | C000-CFFF | `dd1.11`                       | 4 KB   | `bgchip`                   |
  | D000-D7FF | `dd1.9`                        | 2 KB   | `fgchip`                   |
  | D800-D8FF | `136007.110`                   | 256 B  | `FPGA_DIGDUG` `wave`       |
  | D900-D9FF | `136007.111`                   | 256 B  | `spclut`                   |
  | DA00-DAFF | `136007.112`                   | 256 B  | `bgclut`                   |
  | DB00-DB1F | `136007.113`                   | 32 B   | `palet`                    |

  Total 55 KB, all in block RAM. No MRA `patch` entries.
- RAM: `DPR2KV` x 4 (`DIGDUG_IODEV`), `LBUF1K` (sprite line buffer), `dpram`. Block
  RAM estimate (RAMB36): ROMs about 15, RAMs about 4, shell 1-2: about 21 of 50.
- Inputs (MiSTer top, active high): `INP0` = service, coin 2/1, start 2/1, pump 2/1.
  `INP1` = player 2 and player 1 up/right/down/left. Player 2 on the player 1
  controls (upright, `bCabinet` 0).
- DIP switches (MiSTer top, from the OSD): `DSW0` = {lives, bonus, coin B},
  `DSW1` = {coin A, freeze, demo sound, continue, cabinet, difficulty}. Defaults:
  coin A and B 1 coin 1 credit, difficulty medium, 3 lives, bonus M3 (OSD order),
  continue no, demo sound off (first OSD options), freeze 1, upright.
- High scores: `hiscore.v` and an MRA config (index 3, 37 bytes `nvram`). `pause.v`:
  MiSTer pause. The flash high score work is on hold (`docs/hiscore-flash.md`).
- Local romset `~/roms/digdug.zip`: all 18 CRCs of the MRA match.
- Other files: `verilator/` (simulation, not used), `rtl/pll*` (Quartus, not used).

## 3. Plan (proposal, for user decision)

1. Tooling: `machine.conf` as Crystal Castles (`BOARD_TOP` empty, `B3_DIR=basys3`,
   `B3_SHELL=1`). MMCM VCO 1200 MHz: `CLK_MHZ=48` (`MMCM_O0=25`, core `MCLK`) and
   `CLK2_MHZ=24` (`MMCM_O1=50`, scan doubler at 4 x the 6 MHz pixel rate). Branch
   `Port-to-Basys-3` at `3022bcc` (user creates it, or approves the agent doing so).
2. ROMs at build time: core patch, parameter `ROM_INIT` (default 0) on
   `FPGA_DIGDUG`, passed down to the 11 ROM instances, `INIT_FILE` on `DLROM` and
   `DLROMe` (`$readmemh` when not empty), `.mem` files per region from `make roms`
   (MRA parts by CRC, as Crystal Castles).
3. Clocks (decision A): keep the upstream logic-made clocks and declare them in the
   XDC as generated clocks (Bagman, Moon Patrol, Centipede precedent). Alternative:
   convert to clock enables on `MCLK` (larger core patch, refactor). Proposal: XDC
   first, refactor only on timing or hardware failures.
4. Wrapper `digdug_basys3.vhd` on the shell: `FPGA_DIGDUG` and `HVGEN` (component
   declarations), `AUDIO_BITS` 8, RGB 3/3/2 to 6 bits (`expand6`), syncs active low.
   Picture sideways, as Pac-Man and Pooyan (decision B).
5. Inputs: JXADC CX40 joystick and keyboard arrows (4-way), pump on stick fire and
   Left Ctrl. btnL start 1, btnR start 2, btnU/btnD coin 1. Player 2 on the player 1
   controls (upright, as MiSTer). Test switch: sw12 up (decision C, shell SPEC
   section 13).
6. DIP switches (decision D), proposal as Donkey Kong: sw0-sw7 invert the default
   bits of `DSW0` (coin B, bonus, lives), sw8-sw9 difficulty, sw10 continue, sw11
   vertical flip (`V_FLIP`). Coin A, demo sound (off), freeze (1) and cabinet
   (upright) fixed.
7. High scores and pause: `hiscore.v` and `pause.v` not instantiated, `PAUSE` 0,
   `hs_*` tied off (decision E: flash saving stays on hold).
8. Checks: `make elab`, `make audit`, `make diffs`, `make check`. Bitstream by the
   user.

Decisions for the user:

- A. Clocks: generated clocks in the XDC (proposal), or clock enables (refactor).
- B. Picture sideways (proposal), as the other vertical ports.
- C. Service: btnD held (Time Pilot, Pooyan) or sw12.
- D. DIP mapping as item 6.
- E. High scores not saved (proposal).

Answered (user, 2026-12-01): A generated clocks in the XDC. C sw12 (shell SPEC
section 13: the Dig Dug service input is the latched test switch, MiSTer OSD "Service
Mode" on/off. The btnD proposal did not follow that rule). D as item 6. Branch
`Port-to-Basys-3` created by the agent. B and E as proposed (not objected).

## 3a. Base port (2026-12-01)

- Fork tree: `MiSTer-devel/Arcade-DigDug_MiSTer`, branch `Port-to-Basys-3` at
  `3022bcc` (created by the agent, user approval). `machine.conf`, `make fetch`
  (SHA-256 `75e93105...`), first `make project`.
- Core patch `digdug_rom_init`: parameter `ROM_INIT` (default 0) on `FPGA_DIGDUG`,
  passed to `DIGDUG_CORES`, `DIGDUG_VIDEO`, `DIGDUG_SPRITE`. `DLROM` and `DLROMe` get
  `INIT_FILE` (`$readmemh` when not empty). The 11 instances `digdug_<instance>.mem`
  with `ROM_INIT` 1. Download ports kept (tied off in the wrapper).
- ROM script `basys3/tools/make_digdug_roms.sh` / `.py` (from Crystal Castles): MRA
  parts by CRC, image (0xDB20 bytes) cut by the `ROMAD` decode into 11 files. 4-bit
  ROMs (`wave`, `bgclut`): low nibble, one hex digit per line. Checked with the local
  `digdug.zip`.
- Wrapper `digdug_basys3.vhd` on the shell: component declarations for `FPGA_DIGDUG`
  and `HVGEN` (instance labels `core`, `hvgen_i`). `SYS_MHZ` 48, `AUDIO_BITS` 8,
  syncs active low (`HVGEN`), RGB as the MiSTer top (`POUT` bbgggrrr) to 6 bits with
  `expand6`. Inputs and DIP switches as section 3 items 5 and 6: `DSW0` default
  0x99, `DSW1` default 0x3E (OSD defaults of the MiSTer top), sw0-sw7 XOR `DSW0`,
  sw8-sw9 XOR difficulty (bits 1-0), sw10 XOR continue (bit 3), sw11 `V_FLIP`, sw12
  test switch (`INP0` bit 7). `PAUSE` and `hs_*` tied off, `hiscore.v` and `pause.v`
  not in the project.
- XDC: Pooyan pins (same top ports), generated clocks on the core registers:
  `arb/clkdiv_reg[0]` (24 MHz), `arb/clkdiv_reg[1]` (12 MHz), `arb/CPU0CL_reg`,
  `CPU1CL_reg`, `CPU2CL_reg` (3 MHz, `-edges` {1 3 9}, {3 5 11}, {5 7 13} of the 12 MHz
  clock: high one cycle, one cycle apart), `video/clkdiv_reg[1]`, `[2]` (12, 6 MHz),
  `wsg/cgen/out_reg` (/500), `wsg/core/outclk_reg` (/4), `clats/clkdiv_reg[3]`
  (/16 of 24 MHz). Pin names from the RTL, not yet checked against a synthesized
  netlist: to check in the first build (critical warnings on unmatched pins).
  `video/clkdiv[1:0]` equals `arb/clkdiv[1:0]`: synthesis may merge them (equivalent
  registers), then the `vclk_x2` pin is not found.
- `.xpr`: 36 sources (imports, 11 `.mem` files, `rtl/cpu/*.v`, `rtl/*.v` except
  `pll.v`, `hiscore.v`, `pause.v`, the wrapper). `rtl/` files SystemVerilog
  (`DLROM` parameters without defaults, Crystal Castles precedent). No SystemVerilog
  keywords in the core outside comments.
- Fork files: `Makefile` (from Crystal Castles), `basys3/build.tcl`, `basys3/LICENSE`
  (MIT for the port, upstream `LICENSE` GPL-3.0, TV80 MIT), `basys3/README.md`,
  `.gitignore` entries, `readme.txt` section (upstream has no `README.md`).
- Checks: `make roms`, `make elab` (passed, one timescale warning of
  `scandoubler_new.v`), `make audit` (no findings), `make diffs`, `make check` passed.
  Synthesis not run (user build).
- Open for the first build and hardware test: generated clock pins, timing (WNS
  and WHS), the derived clock phase (Centipede 3c), picture orientation and colours,
  sound, DIP defaults.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-01 | survey, spec, plan           | decisions answered (user)    |
| 2026-12-01 | base port (3a)               | elab, audit, check passed,   |
|            |                              | build by user                |
| 2026-12-01 | build, hardware test (user)  | pass                         |
