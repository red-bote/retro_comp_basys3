#!/usr/bin/env python3
# Stress programs for the equivalence bench (run.sh STRESS=1): replaces the start of the
# main program (performan_ep0.mem) and of the sound program (performan_ep2.mem) in the
# current directory. Each frame the main CPU writes new sprite entries, text, background
# and attribute RAM data, scroll, sprite colour port and shared RAM (contents: bytes of
# the program ROM); the sound CPU writes all registers of both AY-3-8910 in its NMI and
# reads their ports.
# Usage: stress.py


class Asm:
    """Code bytes with labels (absolute, or relative with 'r:')."""

    def __init__(self):
        self.mem, self.labels, self.refs, self.pc = {}, {}, [], 0

    def org(self, a):
        self.pc = a

    def label(self, name):
        self.labels[name] = self.pc

    def b(self, code, ref=None):
        for x in bytes.fromhex(code):
            if self.pc in self.mem:
                raise SystemExit("error: code overlap at %04x" % self.pc)
            self.mem[self.pc] = x
            self.pc += 1
        if ref:
            self.refs.append((self.pc, ref))
            self.pc += 1 if ref.startswith("r:") else 2

    def patch(self, name):
        for a, ref in self.refs:
            if ref.startswith("r:"):
                self.mem[a] = (self.labels[ref[2:]] - a - 1) & 0xFF
            else:
                self.mem[a], self.mem[a + 1] = (self.labels[ref] & 0xFF,
                                                self.labels[ref] >> 8)
        with open(name) as f:
            words = f.read().split()
        for a, x in self.mem.items():
            words[a] = "%02x" % x
        with open(name, "w") as f:
            f.write("\n".join(words) + "\n")


m = Asm()
m.b("c3", "start")
m.org(0x200)                            # clear of the interrupt vector 0038
m.label("start")
m.b("f3 310088 d300 d306 ed56")         # di; ld sp,8800; sound off, int off; im 1
m.b("d301 d304 d303 d30c")              # sound on, sprites off
m.b("210040 110090 010002 edb0")        # background 9000-91FF
m.b("210045 1100b0 010002 edb0")        # text B000-B1FF
m.b("210050 1100a0 010002 edb0")        # sprites A000-A1FF
m.b("af 320080 320088")                 # frame count 8000, shared 8800
m.b("d305 d307 fb")                     # sprites on, int on; ei
m.label("loop")
m.b("3a0088 320180 210280 34 7e e607 47")  # read shared RAM; counter 8002
m.label("w")
m.b("10", "r:w")
m.b("18", "r:loop")
m.org(0x38)
m.b("c3", "isr")
m.org(0x100)
m.label("isr")
m.b("f5 c5 d5 e5 d306")                 # push; int off
m.b("210080 34 7e 6f 2640 29 7c e67f f640 67")  # hl = 4000 | count * 2
m.b("1100a0 010004 edb0")               # 1 KB of sprites
m.b("3a0080 6f 2660 1100b0 018000 edb0")   # 128 bytes of text
m.b("1100b8 018000 edb0")               # 128 bytes of text attributes
m.b("110090 018000 edb0")               # 128 bytes of background
m.b("3a0080 87 87 87 3200a8 3201a8 3202a8")  # scroll
m.b("e608 28", "r:col")
m.b("d30d 18", "r:cold")
m.label("col")
m.b("d30c")                             # sprite colour port
m.label("cold")
m.b("3a0080 320088 321088")             # shared RAM
m.b("d307 e1 d1 c1 f1 fb c9")
m.patch("performan_ep0.mem")

s = Asm()
s.b("310090 210001 221089 af 32e0a0 32f0a0")   # ld sp,9000; table 8910; timer on
s.label("loop")
s.b("3a0088 320289 210389 34 18", "r:loop")
s.org(0x66)
s.b("c3", "nmi")
s.org(0x90)
s.label("nmi")
s.b("f5 c5 d5 e5 32f0a0 32e0a0 2a1089 1600")
s.label("reg")
for chip in ("80", "90"):
    s.b("7a 32%sa0 7e 23 e63f 32%sa0" % (chip, "%02x" % (int(chip, 16) + 2)))
    s.b("3a%sa0 5f" % ("%02x" % (int(chip, 16) + 1)))
s.b("7b 322089")
s.b("14 7a fe10 20", "r:reg")
s.b("2a1089 012300 09 7c e61f 67 221089")      # next data
for chip in (0x80, 0x90):               # mixer: tone and noise on, ports as inputs
    s.b("3e07 32%02xa0 3a1089 e63f 32%02xa0" % (chip, chip + 2))
    for port in (0x0E, 0x0F):
        s.b("3e%02x 32%02xa0 3a%02xa0 32%02x89" % (port, chip, chip + 1, port + chip))
s.b("e1 d1 c1 f1 ed45")
s.patch("performan_ep2.mem")
