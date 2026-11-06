<!-- ==================== TEMPLATE USAGE (delete this block when used) ===================
README for a Basys 3 build of a machine: `<SRC_DIR>/basys3/README.md` in a fork
(creation patch), or the machine README of a DarFPGA-zip repository.
- Replace every <placeholder>. Delete sections and rows that do not apply.
- 90 columns max, fixed-width tables (columns padded), no semicolons joining clauses,
  no em dashes.
- Reader: the user who clones and builds. State what the build does and how to start.
  No goals that are a given, no test history (it goes in the spec), no resource or
  timing figures (`make metrics`, `metrics.csv`), no implementation detail beyond the
  Clock and VGA sections.
- "port" means the upstream board version only ("based on <board> port"). Say "Basys 3
  version" for this build and "inputs and outputs" for HDL ports.
- Maker citation: year and maker only, no (c) sign or company suffix, e.g.
  "(1981 Nintendo)", "(1982 Midway)".
- Links: upstream repository URL only, no commit hashes or checksums. Commits are
  pinned in `machine.conf`, the spec and patch headers.
- "not tested" marks a feature not verified on hardware (e.g. 15 kHz output).
- Clock: one short paragraph. Name the clock and how the core divides it. Give the
  reason for anything not obvious (generated-clock constraints, a second clock), and
  backlog items in one sentence.
- Core changes: one line per patch, problem first, then the change and the files.
- No remarks about the upstream board build (unconnected outputs, defaults, what it was
  or was not tested with). The upstream README section covers that.
- Third-party additions: one bullet per file or group, file (author): function, origin.
     =============================================================================== -->
# <Machine> - Digilent Basys 3

<Machine> (<year> <maker>), FPGA core by <core author>, based on <board> port by
pinballwiz.org (<https://github.com/pinballwizz/<repo>>).

## Hardware

- Digilent Basys 3 (Artix-7 `xc7a35tcpg236-1`).
- VGA monitor (<640x480, >31 kHz), or a 15 kHz TV/CRT (sw13, not tested).
- USB keyboard on the Basys 3 USB-HID host port.
- Optional: Atari-style joystick on Pmod JA, Digilent PmodAMP2 on Pmod JXADC.

## Build

Requirements:

- Vivado 2020.2, gcc, make, unzip, openFPGALoader.
- Romset `<romset>.zip`.

```
make roms        # compile make_vhdl_prom, unzip ~/roms/<romset>.zip, write PROM VHDL
make bitstream   # Vivado batch build of basys3/<prj>_basys3.xpr
make load        # program the xc7 in JTAG mode (jumper JP1 in the JTAG position)
make clean       # remove roms, PROM VHDL and Vivado outputs
```

- `ROMDIR=<dir>` or `ROMZIP=<zip>` selects the romset.
- `VIVADO=<path>` selects the Vivado binary.

## IO

| Input           | Function                                      |
|-----------------|-----------------------------------------------|
| Arrow keys      | move                                          |
| Left Ctrl       | <fire>                                        |
| 1 / 2           | start 1 player / 2 players                    |
| 5               | coin                                          |
| btnU, btnD      | coin                                          |
| btnL / btnR     | start 1 player / 2 players                    |
| btnC            | reset                                         |
| JA 1/2/3/4/7    | joystick right/left/down/up/<fire> (active low) |
| sw0-sw<n>       | DIP switches (down = default, see below)      |
| sw12 up         | test mode                                     |
| sw13 down       | 31 kHz VGA                                    |
| sw13 up         | 15 kHz TV, composite sync on HS (not tested)  |
| sw14 up         | scanlines, alternate lines at 50 %, 31 kHz    |
| sw15 up         | audio off (PmodAMP2 shutdown)                 |

DIP switches (switch up inverts the default bit):

| Bits | Setting   | Default         |
|------|-----------|-----------------|
| <b>  | <setting> | <default>       |

## Clock

The core runs on one <f> MHz clock (original board <f> MHz) <with clock enables | from
which <list> are derived>. <Reason for anything not obvious.> <Backlog item.>

## VGA

<Only where the VGA output differs from the core scan doubler: timing, clock, picture
size.>

## Core changes for the Basys 3 port

Changes to the core files in `<src dir>/` (shared with the <board> project):

- <Problem>: <change> (`<file>`).

## Third-party additions

- `tools/tools_prom_src/src/make_vhdl_prom.c` (darfpga): PROM-to-VHDL converter,
  unmodified, from <https://github.com/pinballwizz/DE2-Xevious>.
- `<path>` (<author>): <function>, <origin and changes>.

## License

- The additions and changes made for the Basys 3 port are MIT licensed.
- Core files (`<src dir>/*`): (c) <author>, terms as stated in their headers. Other code
  keeps the terms stated in its files. `make_vhdl_prom.c` states no license.
- Roms and anything generated from them (PROM VHDL, bitstreams) are not distributed.
