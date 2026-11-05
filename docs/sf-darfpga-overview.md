# Basys 3 machine ports: developer overview (sf-darfpga)

Status: 2026-10-26. Scope: the 11 Dar-core machine implementations maintained in
the single combined repository at <https://github.com/red-bote/sf-darfpga>.

General platform architecture, Basys 3 hardware resources, standard peripheral pinouts,
firmware policies, and engineering best practices are documented in
[`README.md`](../README.md).

## 1. Dar SourceForge Archive Handling

- **Archive Provenance**: Each machine's upstream archive URL and SHA-256 checksum are
  defined in `machine.conf`. The developer tool `make fetch` downloads the zip and
  verifies the checksum, hard-failing on any mismatch.
- **Selective Normalization**: Only files modified by patches are normalized (LF line
  endings, standardized indentation). Unmodified files remain byte-identical to the
  upstream archive (preserving original CRLF endings) so repository diffs reflect only
  functional changes.
- **PROM Script Conversion**: Dar's upstream Windows batch scripts (`.bat`) are
  converted to POSIX bash scripts via creation patches
  (`contrib/patches/*_proms_sh.patch`). The PROM generation tool (`make_vhdl_prom`) is
  compiled directly from C source included in the archive.
- **Third-Party Modules**: HDL modules not present in the upstream archive (such as the
  MiST scandoubler) are maintained in `contrib/third_party/mist/` pinned to a specific
  upstream commit (`mist-devel/mist-modules@147aa5c`). Any port-specific modifications
  are applied via tracked patches.

## 2. Top-Level Wrapper Implementation

Dar cores originally target the Terasic DE10-Lite (Altera MAX 10 FPGA). Ports adapt the
top-level entity using one of two methods:

1. **Wrapper**: When the upstream top-level entity avoids board-specific primitives and
   presents neutral ports, it is instantiated inside a clean Basys 3 wrapper.
2. **Patched Copy** (standard case): The upstream board top (e.g. `<stem>_de10_lite.vhd`)
   is normalized, copied to the project source directory, and edited to bind to Basys 3
   interfaces. Differences are maintained as a tracked patch
   (`contrib/basys3/<stem>_de10_lite_to_basys3.patch`).

The wrapper encapsulates:
- Clock generation via Vivado `clk_wiz_0` (100 MHz board oscillator input to machine
  target MHz).
- Reset synchronization (held in reset until the MMCM asserts `locked`).
- MAME key scancode decoding merged with joystick (Pmod JA) and pushbutton inputs.
- PWM delta-sigma audio accumulator driving PmodAMP2 (Pmod JXADC).
- Video output routing (native 31 kHz core output or MiST scandoubler).

## 3. Machine Implementations Status and Resources

All 11 implementations have been verified through clean clone builds and hardware
testing (2026-10-23/24) on Digilent Basys 3 hardware:

| Machine Title | Target Clock | Video Path | BRAM Tiles | Upstream Patches |
|---|---|---|---|---|
| Bagman | 12.288 MHz | Internal line doubler | 16 (32 %) | 1 |
| Berzerk | 10.000 MHz | Internal line doubler | 8.5 (17 %) | 1 |
| Burnin' Rubber | 12.000 MHz | MiST scandoubler | 16 (32 %) | 1 |
| Galaga | 36.864 MHz | MiST scandoubler | 15 (30 %) | 3 |
| Kick / Kickman | 40.000 MHz | Native 31 kHz | 25.5 (51 %) | 0 |
| Pooyan | 24.576 MHz | MiST scandoubler | 18 (36 %) | 3 |
| Popeye | 40.320 MHz | Native 31 kHz | 22.5 (45 %) | 2 |
| Satan's Hollow | 40.000 MHz | Native 31 kHz | 35.5 (71 %) | 0 |
| Sky Skipper | 40.320 MHz | Native 31 kHz | 18.5 (37 %) | 1 |
| Solar Fox | 40.000 MHz | Native 31 kHz | 25.5 (51 %) | 0 |
| Time Pilot | 24.576 MHz | MiST scandoubler | 19 (38 %) | 2 |

*(Upstream patches exclude PROM-script creation patches present in all targets.)*

## 4. Clock Domain Classifications

The machine implementations fall into three clocking categories:

- **Fully Synchronous Single Domain**: Pooyan, Time-Pilot, Popeye, and Sky-skipper run on
  a single MMCM output clock domain, using synchronous clock enables for lower-rate CPU,
  audio, and video cycles.
- **Single Clock with Core Latches**: Kick, Satan-Hollow, and Solar-Fox operate on a
  single MMCM clock domain but contain internal transparent latches within the upstream
  MCR core logic.
- **Register-Generated Clock Domains**: Galaga, Bagman, Berzerk, and Burnin-Rubber
  contain flip-flop-divided clock nets within the upstream core logic. These are primary
  candidates for future refactoring to synchronous single-domain clock enables.

## 5. Open Items and Roadmap

- **15 kHz Video Output**: Verify 15 kHz composite video output on CRT hardware via sw13.
- **MCR Stereo Audio**: Investigate dual-channel audio output for Midway MCR machines
  (Kick, Satan's Hollow, Solar Fox) using a stereo audio Pmod (such as PmodAMP3).
- **Non-Volatile Configuration**: Implement standard `make flash` targets to automate
  Quad-SPI configuration memory programming across the repository.
- **Documentation**: Add joystick DB9 adapter wiring diagrams to machine documentation.
- **Single-Domain Conversions**: Refactor register-clocked cores (Galaga, Bagman, Berzerk,
  Burnin-Rubber) to single synchronous clock domains.
