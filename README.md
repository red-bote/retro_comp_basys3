# retro-comp-basys3

Guidance, specifications, and architecture documentation for porting FPGA implementations
of historical computing and digital logic hardware architectures to the Digilent
Basys 3 board.

## 1. Platform Architecture and Positioning

The Basys 3 retro-computing environment targets a pure FPGA platform (AMD Artix-7
`xc7a35tcpg236-1`).

Unlike SoC-based retro-computing systems (such as AMD Zynq or Intel Cyclone V SoC on
MiSTer) that feature hard ARM processor subsystems running Linux and dynamic on-screen
core loaders from SD cards, the Basys 3 platform contains no integrated CPU, no onboard
operating system, and no runtime loader.

Each machine implementation is compiled into a dedicated, self-contained bitstream.
Bitstreams are loaded into FPGA SRAM from a host workstation over USB-JTAG using
`openFPGALoader` (`make load`) or programmed into non-volatile Quad-SPI configuration
flash (`make flash`).

### Zero-External-Memory Model
The platform operates with no external memory controllers: every rom and RAM of each
historical machine resides strictly in on-chip Block RAM (BRAM). This keeps designs free
from external SDRAM controllers and complex bus arbitration. The Artix-7 35T provides
50 tiles (1,800 Kbit) of BRAM, accommodating machines that fit within this capacity.

| Platform                     | Architecture & Memory                            |
|------------------------------|--------------------------------------------------|
| Basys 3 (these ports)        | Pure FPGA (Artix-7 35T); BRAM only               |
| DE10-Lite (Dar source board) | Pure FPGA (MAX 10); on-chip memory & SDRAM       |
| MiSTer (DE10-Nano)           | Cyclone V SoC (Dual ARM Cortex-A9); DDR3 & SDRAM |
| Tang Nano 20K                | Gowin GW2AR-18; embedded SDRAM                   |

| Platform                     | Configuration Model                |
|------------------------------|------------------------------------|
| Basys 3 (these ports)        | Host PC tethered via USB-JTAG      |
| DE10-Lite (Dar source board) | USB-Blaster from host PC           |
| MiSTer (DE10-Nano)           | Self-hosted Linux OS & SD card OSD |
| Tang Nano 20K                | USB-JTAG from host PC              |

Notes:
- Basys 3: Onboard VGA, USB keyboard host, switches, Pmods.
- DE10-Lite: Upstream Dar cores target it.
- MiSTer: Large core library; dynamic loading.
- Tang Nano 20K: Low cost; Gowin toolchain.

## 2. Basys 3 Hardware and Resource Budget

Digilent Basys 3 specification (AMD Artix-7 `xc7a35tcpg236-1`):

| Resource      | Basys 3 Hardware                         |
|---------------|------------------------------------------|
| Logic Cells   | 20,800 LUT6, 41,600 Flip-Flops           |
| Block RAM     | 50 x 36 Kbit tiles (1,800 Kbit total)    |
| Clocking      | 100 MHz oscillator; MMCM / PLL           |
| Video         | VGA, 4 bits per color (12-bit RGB)       |
| Keyboard      | USB-HID host (PIC24 MCU presenting PS/2) |
| Pmods         | JA, JB, JC, JXADC (12-pin headers)       |
| User IO       | 16 slide switches, 5 buttons, 16 LEDs    |
| Configuration | USB-JTAG; 32 Mbit Quad-SPI flash         |

| Resource      | Allocation for Machine Ports                |
|---------------|---------------------------------------------|
| Logic Cells   | 9-23 % LUT typical                          |
| Block RAM     | 8.5-35.5 tiles (17-71 %); all roms and RAM  |
| Clocking      | One MMCM output per machine; clock enables  |
| Video         | 31 kHz progressive VGA; 15 kHz TV option    |
| Keyboard      | MAME scancode decoding in wrapper           |
| Pmods         | JA joystick dongle, JXADC PmodAMP2 audio    |
| User IO       | Switches and buttons for controls and DIPs  |
| Configuration | SRAM loading (`make load`) or Quad-SPI boot |

Pmods: ports not yet migrated keep the joystick on JXADC and the audio on JA.

Development prerequisites:
- Linux host workstation.
- AMD/Xilinx Vivado 2020.2 (no-cost standard edition).
- Tools: gcc, unzip, make, git, and `openFPGALoader`
  (<https://github.com/trabucayre/openFPGALoader>).
- Machine firmware romsets supplied by the user (section 4).

USB-JTAG connection (`make load`):
- JTAG loading into SRAM works with the mode jumper JP1 in any position. JP1 only
  selects the configuration source at power-on.
- In a Linux guest under VirtualBox, the Basys 3 can drop from the guest. These
  settings may reduce this:
  - VM USB controller USB 3.0 (xHCI) (VM powered off, Settings, USB). With the
    USB 1.1 (OHCI) controller the FT2232H runs at 12 Mbit/s; the board dropped
    repeatedly and openFPGALoader failed with `unable to configure bitbang mode`.
    With xHCI it runs at 480 Mbit/s (`lsusb -t`: `xhci_hcd`, `480M`) and these stopped
    (macOS host, VirtualBox 7.2, 2026-12-04). Depending on the VirtualBox version, xHCI
    needs the Extension Pack of the same version.
  - USB autosuspend off in the guest: add `usbcore.autosuspend=-1` to
    `GRUB_CMDLINE_LINUX_DEFAULT` in `/etc/default/grub`, run `sudo update-grub`,
    reboot.
  - A permanent VirtualBox USB device filter (VM Settings, USB) for the Basys 3:
    Vendor ID `0403`, Product ID `6010` (Digilent FTDI FT2232H).
- `tools/openfpgaloader_log.sh` logs each `openFPGALoader` run (exit code, device
  present before and after) to compare disconnect rates: link it as
  `~/.local/bin/openFPGALoader` (ahead of the real binary in `PATH`), then
  `tools/openfpgaloader_log.sh --stats`.

## 3. Standard Peripherals and IO Interface

| Peripheral   | Board Connection                         |
|--------------|------------------------------------------|
| Video        | Onboard VGA connector                    |
| Audio        | Digilent PmodAMP2 on Pmod JXADC          |
| Keyboard     | USB-HID port (PS/2 emulation)            |
| Joystick     | Pmod JA header                           |
| Buttons      | Pushbuttons btnC, btnU, btnD, btnL, btnR |
| DIP Switches | Slide switches sw0 to sw12               |

Interface Details:
- Video: 31 kHz progressive VGA (scandoubler or native core path). Slide switch sw13
  selects 15 kHz TV output (composite sync on HS), sw14 scanlines (revised scheme).
- Audio: Single-bit first-order delta-sigma PWM on JXADC1 (`AIN`). Slide switch sw15
  selects shutdown (`SHUTD`), `GAIN` fixed at low gain (revised scheme, older ports: sw14
  gain).
- Keyboard: Decoded in wrapper using standard MAME keys (arrows, Left Ctrl button 1, Left
  Alt button 2, Space button 3, 1/2 start, 5/6 coin; E0 prefix ignored).
- Joystick: Custom Pmod-to-Atari DB9 adapter (pins 1/2/3/4/7 = right/left/down/up/fire,
  active low, internal FPGA pull-ups; CX40 compatible).
- Buttons: btnC = reset (and MMCM lock hold); btnU/btnD = coin; btnL = start 1; btnR =
  start 2.
- DIP Switches: `dip <= DEFAULT xor sw` (switch down = upstream default); mapped to
  machine DIP settings.

USB keyboards:
- The onboard PIC24 host translates the keyboard to PS/2. It supports HID boot
  protocol keyboards without a built-in hub. Compatibility depends on the PIC24
  firmware, not on the port bitstream.
- Known to work: Dell 413c:2112.
- Known incompatible: iHome IH-K1010B (1a2c:0e24). Key presses are sporadic and the
  board's BUSY LED (LD16) pulses about every 0.5 s while the keyboard is idle (no
  device: LD16 dark, a working keyboard: one quick flash per HID report). Its
  descriptors are a standard boot keyboard (two HID interfaces, 98 mA, 10 ms
  polling), so the cause is the device and PIC24 interaction, not visible from a PC.
- To check a keyboard on Linux: `lsusb -t` (hub, interfaces), `lsusb -v -d <vid:pid>`
  (boot subclass 1, protocol 1 on interface 0).

## 4. Firmware Policy (Roms)

- Original machine firmware (roms) is protected by manufacturer copyrights and is never
  committed, distributed, or hosted in these repositories.
- Users supply their own romsets (standard zip archives) in `ROMDIR` (default `~/roms`).
- Generated PROM VHDL, memory initializers, and synthesized bitstreams containing rom
  data are strictly gitignored and must not be published.

## 5. Development Protocol and Repository Layout

Every machine implementation is structured as an independent repository that reproduces
the port from pristine upstream source archives:

```
upstream zip (URL + SHA-256)
  -> extract and normalize patched files only (LF, indent whitespace)
  -> contrib/patches/*.patch            (upstream core fixes, PROM script)
  -> contrib/basys3/*.patch             (Basys 3 top from board top, XDC, .xpr)
  -> make roms                          (generates PROM VHDL from user romset)
  -> make bitstream / make load         (synthesis and FPGA configuration)
```

### Standard Repository Structure (`contrib/`)
- `machine.conf`: Per-machine configuration (archive URL, SHA-256, board top, clock).
- `contrib/SPEC.md`: Normative specification (layout, lifecycle, conventions; identical
  across repositories).
- `contrib/tools/user/`: End-user build scripts (`roms.sh`, `bitstream.sh`, `load.sh`,
  `clean.sh`, `open.sh`).
- `contrib/tools/dev/`: Developer regeneration tools (`fetch.sh`, `normalize.sh`,
  `apply_patches.sh`, `project.sh`, `diffs.sh`, `check.sh`).
- `contrib/third_party/`: Pristine non-upstream dependencies (Digilent master XDC,
  MiST scandoubler).
- `contrib/patches/`: Upstream core patches and PROM script creation patch.
- `contrib/basys3/`: Top-level wrapper patch, project XDC patch, and `.xpr` patch.

## 6. Engineering Best Practices and Lessons Learned

### 6.1 Discrete Input Conditioning
- Asynchronous inputs (PS/2 clock and data, JA joystick pins, pushbuttons) pass
  through 2-FF synchronizers (`*_meta`, `*_s` with `ASYNC_REG`) clocked by the system
  domain to prevent metastability.
- Slide switches represent static configuration (DIP settings, audio mute/gain, video
  mode) and do not pass through synchronizers.
- Debouncing logic is applied sparingly, only where hardware testing reveals false edge
  triggering on full-clock edge detectors (e.g. Galaga fire button strobe).

### 6.2 Synchronous Single-Clock Domain Design
- Implement a single MMCM domain per machine derived from the 100 MHz board oscillator.
- Legacy cores frequently employ ripple dividers (flip-flop clocking another flip-flop)
  or gated clocks. Replace these with synchronous clock enables (`clk_en` pulses asserted
  for one system clock period).
- Eliminating secondary clock nets avoids complex clock domain crossing (CDC) paths and
  false timing violations in Vivado.

### 6.3 System Clock Determination and Vivado MMCM
- Base clock frequencies are derived from original schematics and crystal marks (`XTAL`).
  Where schematics are ambiguous, MAME driver source serves as a primary reference.
- Configure the Artix-7 MMCM with VCO frequencies strictly within the recommended
  operating range of 600 MHz to 1200 MHz (speed grade -1).
- Prefer integer multiplier (`CLKFBOUT_MULT_F`) and divider (`DIVCLK_DIVIDE`,
  `CLKOUT0_DIVIDE_F`) pairs that achieve the target frequency within 0.1% while preserving
  standard VGA horizontal (31.0 to 32.0 kHz) and vertical (56 to 61 Hz) refresh rates.

### 6.4 Synthesis Runtime Reduction and DSP48 Management
- Avoid inferring DSP48E1 slices for small arithmetic logic (counters, small multipliers,
  coordinate addition).
- Attach `(* use_dsp = "no" *)` attributes in HDL where Vivado synthesis maps simple
  arithmetic to DSP blocks. This frees DSP blocks for digital audio filters, avoids
  routing congestion, and reduces synthesis and implementation runtimes.

## 7. Upstream Sources

### SourceForge DarFPGA (`sf-darfpga`)
Ports of historical machine implementations originally authored by Dar (`darfpga`) on
SourceForge, maintained within the single combined repository at
<https://github.com/red-bote/sf-darfpga>:

| Machine Title (First Usage) | Shortname | Original Manufacturer / Rights | Core Author |
|---|---|---|---|
| Bagman | Bagman | © 1982 Valadon Automation (licensed to Stern) | Dar |
| Berzerk | Berzerk | © 1980 Stern Electronics, Inc. | Dar |
| Burnin' Rubber | Burnin' Rubber | © 1982 Data East Corporation | Dar |
| Galaga | Galaga | © 1981 Namco Ltd. (mfg. by Bally Midway) | Dar |
| Kick / Kickman | Kick | © 1981 Midway Mfg. Co. | Dar |
| Pooyan | Pooyan | © 1982 Konami Industry Co., Ltd. | Dar |
| Popeye | Popeye | © 1982 Nintendo Co., Ltd. | Dar |
| Satan's Hollow | Satan's Hollow | © 1982 Midway Mfg. Co. | Dar |
| Sky Skipper | Sky Skipper | © 1981 Nintendo Co., Ltd. | Dar |
| Solar Fox | Solar Fox | © 1981 Midway Mfg. Co. | Dar |
| Time Pilot | Time Pilot | © 1982 Konami Industry Co., Ltd. | Dar |

Detailed information on DarFPGA archive handling, PROM script generation, and machine
implementation status is documented in
[`docs/sf-darfpga-overview.md`](docs/sf-darfpga-overview.md).

### Pinballwizz (`pinballwizz`)
Fork of `https://github.com/pinballwizz/TangNano20K-DonkeyKongJr`, branch
`Port-to-Basys-3`:
- Machine Title: Donkey Kong Junior (© 1982 Nintendo Co., Ltd.)
- Target: Porting from Sipeed Tang Nano 20K (Gowin GW2AR-18) to Digilent Basys 3.
- Fork metadata, patches and status: `forks/pinballwizz/TangNano20K-DonkeyKongJr/`
  (`PORTING_SPEC.md`); fork layout: `forks/SPEC.md`.

Porting analysis, BRAM memory budgeting, and clock derivation notes are documented in
[`docs/pinballwizz-overview.md`](docs/pinballwizz-overview.md).

## 8. Documentation Index

- `docs/sf-darfpga-overview.md`: DarFPGA ports (archive handling, PROM scripts, clock
  domains, machine status).
- `docs/pinballwizz-overview.md`: Pinballwizz ports (porting analysis, BRAM budget,
  clocks).
- `docs/host-setup.md`: VirtualBox guest host setup (Vivado 2020.2 dependencies, USB-JTAG,
  sizing, open items).
- `docs/audio-levels.md`: audio levels of the ports (inventory, draft).
- `docs/pam8403-audio.md`: PAM8403A audio adapter (spec, proposed).
- `docs/cx78-two-button.md`: Atari CX78+ two-button input (spec, in use).
- `docs/cx30-paddle.md`: Atari CX30 paddle input (spec, backlog).
- `docs/hiscore-flash.md`: high score saving in the configuration flash (spec, on hold).
- `forks/SPEC.md`: fork layout, metadata, dev lifecycle.
- `forks/shell/SPEC.md`: shared Basys 3 HDL shell.
- `tools/SPEC.md`: host tools (`openfpgaloader_log.sh`).
- `forks/pinballwizz/TangNano20K-DonkeyKongJr/PORTING_SPEC.md`: Donkey Kong Jr. fork
  (design intent, patches, status).
