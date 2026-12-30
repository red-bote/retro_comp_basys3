#!/usr/bin/env python3
# Bench edits of the upstream Performan core, see run.sh. Writes ref_core.v,
# ref_sprites.v, ref_background.v, ttl_chips.v and perf_ram.v to the current directory.
# Without the self test the program file performan_ep0b.mem jumps from 7E35 to the normal
# start.
# Usage: prepare.py <upstream rtl> <self test 0/1>
import re
import sys

rtl, selftest = sys.argv[1], sys.argv[2] == "1"


def rd(name):
    with open("%s/%s" % (rtl, name)) as f:
        return f.read().replace("\r", "")


def hoist(text):
    """Nets with a value: declaration to the top of the module, assign in place."""
    end = text.index(");", text.index("module ")) + 2
    head, body, decl = text[:end], text[end:], []

    def value(m):
        decl.append("wire %s%s %s;" % (m.group(1) or "", m.group(2) or "", m.group(3)))
        return "assign %s = %s" % (m.group(3), m.group(4))

    def plain(m):
        decl.append(m.group(0).strip())
        return ""

    body = re.sub(r"(?m)^[ \t]*wire\s+(signed\s+)?(\[[^\]]+\])?\s*(\w+)\s*=\s*([^;]*;)",
                  value, body)
    body = re.sub(r"(?m)^wire\s+(?:\[[^\]]+\]\s*)?[\w, \t]+;", plain, body)
    return head + "\n" + "\n".join(decl) + "\n" + body


def sub(text, old, new, count=1):
    if text.count(old) != count:
        sys.exit("error: %d x %r" % (text.count(old), old))
    return text.replace(old, new)


core = hoist(rd("perf_core.v"))
for a, b in (("module performan_fpga", "module ref_performan_fpga"),
             ("background_layer slap_background", "ref_background_layer slap_background"),
             ("sprite_layer slap_sprites", "ref_sprite_layer slap_sprites")):
    core = sub(core, a, b)
# Divided clocks 1 ns after the clock that makes them, as in the FPGA: registers of a
# divided clock read the values after the edge.
for clk in ("clk_6M_1", "clk_6M_3", "pixel_clk"):
    core, n = re.subn(r"(?m)^(\s*)assign\s+%s\s*=\s*" % clk, r"\1assign #1 %s=" % clk, core)
    if n != 1:
        sys.exit("error: %s" % clk)
core = sub(core, "maincpuclk_6M<=clk_counter_7G[0];", "maincpuclk_6M<=#1 clk_counter_7G[0];")
# Reset of the sound CPU and the AYs one 32 MHz clock after the port write (a register in
# the rewrite, the latch output upstream).
core = sub(core, ".RESET_n(AU_ENABLE)", ".RESET_n(AU_ENABLE_d)")
core = sub(core, ".rst_n(AU_ENABLE)", ".rst_n(AU_ENABLE_d)", 2)
core = sub(core, "wire  PUR;", "wire  PUR;\nwire AU_ENABLE_d;")
core = sub(core, "assign wait_n", "assign #32 AU_ENABLE_d = AU_ENABLE;\nassign wait_n")
spr = sub(hoist(rd("perf_sprites.v")), "module sprite_layer", "module ref_sprite_layer")
spr = sub(spr, "SP_PX_D = (!SPR_LINEA)", "SP_PX_D <= (!SPR_LINEA)")
# Load of the sprite row and line counters: removed at the clock edge that uses it; held
# 2 ns, the counters load (zero-delay simulation counts and sprites get no position).
spr = sub(spr, "assign S2_U7B_AnQ =", "assign #2 S2_U7B_AnQ =")
bg = sub(hoist(rd("perf_background.v")), "module background_layer",
         "module ref_background_layer")
ttl = sub(rd("ttl_chips.v"), "latch[3:0] = D[3:0]", "latch[3:0] <= D[3:0]")
# Memories start at zero, as block RAM on the FPGA (both models): the sprite count memory
# adds to its own content and stays undefined otherwise.
ram, n = re.subn(r"(?m)^([ \t]*reg\s*\[[^\]]+\]\s*ram\s*\[(\d+):0\];)",
                 r"\1 integer i0; initial for (i0 = 0; i0 <= \2; i0 = i0 + 1) ram[i0] = 0;",
                 rd("perf_ram.v"))
if n == 0:
    sys.exit("error: perf_ram.v")
for name, text in (("perf_ram.v", ram), ("ref_core.v", core), ("ref_sprites.v", spr), ("ref_background.v", bg),
                   ("ttl_chips.v", ttl)):
    with open(name, "w") as f:
        f.write(text)

if not selftest:
    with open("performan_ep0b.mem") as f:
        words = f.read().split()
    code = "d3 00 d3 01 d3 04 d3 03 d3 0c c3 78 01".split()
    words[0x3E35:0x3E35 + len(code)] = code
    with open("performan_ep0b.mem", "w") as f:
        f.write("\n".join(words) + "\n")
