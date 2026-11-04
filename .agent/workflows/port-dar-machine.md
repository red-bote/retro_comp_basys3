---
description: Port a new Dar (darfpga) core to Basys 3 as a patch-based machine repository
---

# Port a Dar machine

Model: the published machine repositories (`contrib/SPEC.md` in each). Rules:
`.agent/rules/`. Companion workflows: `board-top-to-basys3`, `xpr-dependency-closure`,
`romset-forensics`, `vivado-batch-build`.

1. **Specification.** Start a short spec for the machine: source archive, core entity,
   inputs (edge- or level-sampled), DIPs, video path, clock target, expected patches.
2. **Upstream archive.** Locate the zip:
   `https://sourceforge.net/projects/darfpga/files/Software%20VHDL/<folder>/<archive>.zip/download`.
   Download once, compute SHA-256. `SRC_DIR` = the zip's top folder.
3. **Repository.** Copy `Makefile`, `.gitignore`, `LICENSE`, `contrib/SPEC.md`,
   `contrib/tools/`, `contrib/third_party/digilent/` from an existing machine. Write
   `machine.conf`: `MACHINE`, `SRC_DIR`, `ZIP_URL`, `ZIP_SHA256`, `BOARD_TOP`,
   `PRJ_DIR=basys3`, `PRJ=TOP=<stem>_basys3`, `ROMSET`, `UNZIP_DIR`, `PROM_SCRIPT`,
   `PART=xc7a35tcpg236-1`, `CLK_MHZ`.
4. **Baseline.** `make pristine baseline`; the user commits the baseline.
5. **Clock.** From the MAME driver crystal, pick `CLK_MHZ` for one domain that reproduces
   the CPU and sound rates; check the VGA window (H 31.0-32.0 kHz, V 56-61 Hz).
6. **Upstream patches.** One concern each, `#` header, against normalized files (a newly
   patched file is normalized once its patch exists; re-run `make pristine baseline`).
   Typical: Vivado width/sensitivity fixes, sync signals not exposed, clock-enable
   conversion.
7. **PROM script.** Bash port of the upstream `.bat` as a creation patch; it reads
   `MAKE_VHDL_PROM` and `PROM_DIR`.
8. **Third-party HDL.** Pristine file in `contrib/third_party/<party>/` (e.g. MiST
   scandoubler for cores with 15 kHz output only).
9. **Project.** `make patch project`; derive the wrapper (`board-top-to-basys3`); edit the
   XDC (uncomment and rename template lines; JXADC pull-ups); add sources and the top to
   the `.xpr` (`xpr-dependency-closure`); `make diffs`.
10. **Roms and check.** `make roms` (`romset-forensics` if files are missing);
    `make check`.
11. **Docs.** README per `.agent/rules/20-doc-partitioning.md`.
12. **User.** `make bitstream`, `make load`, hardware test: picture on both monitors,
    sw13, every key, each JXADC pin, all buttons, coin on press, reset, each DIP, audio,
    sw14 scanlines, sw15 audio off, machine options from sw12 down.
