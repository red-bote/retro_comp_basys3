#!/usr/bin/env python3
# Still picture for the bench (run.sh STATE=<file>): a main program that loads a dump of
# 9000-A7FF (background, attributes, sprites; for example from a MAME run) and holds it,
# for a comparison with the picture of MAME. Replaces the start of performan_ep0.mem and
# performan_ep0b.mem in the current directory. Scroll 0, sprite colour port 0.
# Usage: state.py <dump, 0x1800 bytes>
import sys

with open(sys.argv[1], "rb") as f:
    dump = f.read()
if len(dump) != 0x1800:
    sys.exit("error: %s is %d bytes, expected 6144" % (sys.argv[1], len(dump)))
code = bytes.fromhex(
    "f3 310088 d300 d306 d304 d303 d30c"    # di; sound, int, sprites off
    "af 3200a8 3201a8 3202a8 d301"          # scroll 0; display on
    "210040 110090 010018 edb0"             # 9000-A7FF from 4000
    "d305 18fe")                            # sprites on; hold
for name, data in (("performan_ep0.mem", code), ("performan_ep0b.mem", dump)):
    with open(name) as f:
        words = f.read().split()
    words[:len(data)] = ["%02x" % b for b in data]
    with open(name, "w") as f:
        f.write("\n".join(words) + "\n")
