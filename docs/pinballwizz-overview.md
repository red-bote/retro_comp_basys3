# Basys 3 machine ports: developer overview (pinballwizz)

Status: 2026-10-26. Scope: upcoming port of the Pinballwizz FPGA implementation
targeting the Digilent Basys 3 board.

General platform architecture, Basys 3 hardware resources, standard peripheral pinouts,
firmware policies, and engineering best practices are documented in
[`README.md`](../README.md).

## 1. Upstream Source

- Upstream repository: <https://github.com/pinballwizz/TangNano20K-DonkeyKongJr>
- Machine Title: Donkey Kong Junior
- Rights & Attribution: © 1982 Nintendo Co., Ltd.
- Original Core Author / Port: pinballwizz
- Original Hardware Target: Sipeed Tang Nano 20K (Gowin GW2AR-LV18QN88PC6/I5)

## 2. Target Platform

- Target Board: Digilent Basys 3 (AMD Artix-7 `xc7a35tcpg236-1`).
- Toolchain: AMD/Xilinx Vivado 2020.2 (no-cost edition).
- Configuration: Host PC tethered over USB-JTAG via `openFPGALoader` (`make load`)
  into SRAM, or Quad-SPI flash programming (`make flash`).
- Target IO:
  - Video: Onboard VGA (4 bits per color).
  - Keyboard: USB-HID host (PIC24 presenting PS/2 protocol).
  - Joystick: Pmod JA (custom Atari DB9 dongle, active low, internal pull-ups).
  - Audio: Digilent PmodAMP2 on Pmod JXADC (single-bit delta-sigma PWM).
  - Controls: btnC reset, btnU/D coin, btnL/R start, switches from sw0 for DIPs, machine
    options down from sw12, sw13-sw15 video and audio
    (`.agent/rules/30-hdl-conventions.md`).

## 3. Porting Analysis Checklist

### 3.1 Memory Model & BRAM Budget
- The Tang Nano 20K utilizes embedded 64 Mbit SDRAM. The Basys 3 target architecture
  operates strictly with on-chip BRAM (1,800 Kbit / 50 tiles of 36 Kbit).
- Audit memory requirements: verify that all roms, video line buffers, and CPU RAM fit
  within the Artix-7 35T BRAM budget to maintain the zero-external-memory policy.

### 3.2 Clocking & MMCM
- Discard board-specific Gowin PLL settings.
- Derive native system clock frequencies from original schematics and the MAME driver
  `XTAL` definitions.
- Solve Artix-7 MMCM parameters (VCO between 600 MHz and 1200 MHz) with integer ratios.
- Implement synchronous clock enables rather than ripple divider nets.

### 3.3 Audio & Samples
- Investigate audio implementation in upstream core (discrete logic vs sample playback).
- Where discrete sound or samples are used, verify audio clock derivation against
  first-source documentation or MAME references.

### 3.4 Repository Protocol
- Upstream fork: `https://github.com/red-bote/DonkeyKongJr-Basys3` (or equivalent).
- The fork carries only the user build; dev tools, specs and patches are in
  [`forks/`](../forks/SPEC.md) (user decision 2026-10-28). Donkey Kong Jr.:
  [`forks/pinballwizz/TangNano20K-DonkeyKongJr/`][dkjr-spec].

[dkjr-spec]: ../forks/pinballwizz/TangNano20K-DonkeyKongJr/PORTING_SPEC.md
