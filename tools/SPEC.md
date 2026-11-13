# Host tools: specification

Status: draft (2026-11-12).

## 1. `openfpgaloader_log.sh`: USB-JTAG disconnect log

### Purpose

The Basys 3 USB-JTAG connection (Digilent FTDI FT2232H, `0403:6010`) drops from the
VirtualBox guest at times, and `make load` then fails. The script records every
`openFPGALoader` run so that the disconnect rate can be compared before and after a
change to the host or guest setup (USB autosuspend, VirtualBox USB device filter).

### Use

- Installed as a `PATH` shim: `~/.local/bin/openFPGALoader` is a symbolic link to the
  script, `~/.local/bin` comes before the real binary in `PATH`. `make load` in every
  machine repository then runs through it with no Makefile change. A shell alias is not
  used: `make` does not see aliases.
- The script finds the real `openFPGALoader` as the first one in `PATH` that is not the
  script itself, or `OFL_REAL=<path>`. It runs it with the same arguments, passes its
  output through and returns its exit code.
- `openfpgaloader_log.sh --stats` prints, per day: runs, failures, runs with the device
  missing before the run, runs with the device missing after the run.

### Log

- CSV, one line per run, at `${OFL_LOG:-$HOME/.local/state/openfpgaloader/usb.csv}`,
  header written when the file is created.
- Columns: `start` (ISO 8601 local time), `seconds` (duration), `exit` (exit code of
  openFPGALoader), `dev_before`, `dev_after` (1 when `lsusb -d 0403:6010` finds the
  device, else 0), `args` (arguments, quoted), `error` (last output line that contains
  "error" or "fail", case-insensitive, quoted, empty when none).
- `--stats` without a log prints a note and exits 0.

### Out of scope

- Kernel log scanning (needs root on some systems).
- Retrying a failed load.

## 2. Status

| Date       | Step                      | Result                       |
|------------|---------------------------|------------------------------|
| 2026-11-12 | spec, script              | draft                        |
