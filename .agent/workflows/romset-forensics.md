---
description: Find which romset zip provides a ROM/PROM file expected by a PROM script
---

# Romset forensics

`ROMDIR` (default `~/roms`) is read-only territory; never extract into the repository.

1. Scan for the file name (case-insensitive):
   `for z in ~/roms/*.zip; do unzip -Z1 "$z" | grep -qi '<name>' && echo "$z"; done`
2. Compare candidates without extracting: `unzip -p <zip> <member> | md5sum`.
   Identical hashes across sets mean one shared device.
3. Decide:
   - Prefer the copy inside the machine's own romset over an extra zip dependency.
   - Name mismatches between the upstream script and the romset: rename during rom
     preparation, with the mapping documented in the README.
   - A genuine second romset (e.g. parent + clone with unprotected program roms) becomes a
     comma-separated `ROMSET`.
4. Keep rom preparation idempotent (guarded renames). Never copy rom content into tracked
   files.

Precedent: the Midway MCR color PROM `82s123.12d` ships inside several MCR sets with
identical content; the PROM script takes it from the machine's own zip.
