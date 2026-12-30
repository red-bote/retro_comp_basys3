#!/usr/bin/env python3
# State of a MAME run for the bench (run.sh STATE=1): writes state_*.mem to the current
# directory. Dump, 0x1101 bytes: memory 8000-87FF (video RAM), 8800-8FFF (work RAM), the
# last write to each address A000-A0FF, the bits of the latch A000-A007.
# Usage: state.py <dump> <game variant, hex>
import sys

with open(sys.argv[1], "rb") as f:
    dump = f.read()
if len(dump) != 0x1101:
    sys.exit("error: %s is %d bytes, expected %d" % (sys.argv[1], len(dump), 0x1101))
exciting_soccer = int(sys.argv[2], 16) >= 8
# Sprite codes and colours: 8800 (Exciting Soccer, 4 bpp) or 8FF0.
attr = 0x800 if exciting_soccer else 0xFF0
for name, start, size in (("vram", 0, 0x800), ("spr", 0x1060, 16), ("spr2", 0x1040, 16),
                          ("attr", attr, 16), ("latch", 0x1100, 1)):
    with open("state_%s.mem" % name, "w") as f:
        f.write("".join("%02x\n" % b for b in dump[start:start + size]))
