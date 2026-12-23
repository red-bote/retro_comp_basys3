#!/usr/bin/env python3
# Compile the sources of a Vivado .xpr with xvlog/xvhdl (VHDL in several passes, so the
# file order does not matter) and elaborate the top with xelab. A quick check for errors
# Vivado elaboration reports (e.g. constructs Gowin accepts) without a synthesis run.
# Writes only to <workdir>.
#
# Usage: xpr_elab.py <xpr> <workdir> <top> [<vivado bin dir> [<NAME=value> ...]]
#        (NAME=value: top-level generics. The top entity is compiled from a copy with
#        these defaults: xelab -generic_top also applies to VHDL units instantiated
#        from Verilog, and fails on them.)
import os
import re
import subprocess
import sys

xpr, work, top = sys.argv[1:4]
V = (sys.argv[4] if len(sys.argv) > 4 else "/tools/Xilinx/Vivado/2020.2/bin").rstrip("/") + "/"
ppr = os.path.dirname(os.path.abspath(xpr))
name = os.path.splitext(os.path.basename(xpr))[0]
psrc = os.path.join(ppr, name + ".srcs")
files = []
# Verilog defines of the project (<Define Name= Val=/>, verilog_define), for xvlog.
defines = []
for n, v in re.findall(r'<Define Name="([^"]+)" Val="([^"]*)"/>', open(xpr).read()):
    defines += ["-d", n + "=" + v]
for p in re.findall(r'<File Path="([^"]+)"', open(xpr).read()):
    p = p.replace("$PPRDIR", ppr).replace("$PSRCDIR", psrc)
    # Extensions in any case (Vivado reads Graphics.VHD as VHDL), .vhdl as .vhd.
    if (p.lower().endswith((".vhd", ".vhdl", ".v", ".sv"))
            and not p.lower().endswith(("_tb.vhd", "_tb.vhdl"))):
        files.append(os.path.normpath(p))
os.makedirs(work, exist_ok=True)
work_abs = os.path.abspath(work)
os.chdir(work)
missing = [f for f in files if not os.path.exists(f)]
for f in missing:
    print("missing:", f)
ver = [f for f in files if f.lower().endswith((".v", ".sv")) and f not in missing]
vhd = [f for f in files if f.lower().endswith((".vhd", ".vhdl")) and f not in missing]
# Synthesis skips "pragma translate_off" ... "translate_on" regions (e.g. the T48 test
# bench hooks, whose package some projects do not ship), xvhdl does not: compile a copy
# of such files with those lines blanked (line numbers kept).
os.makedirs("filtered", exist_ok=True)
for k, f in enumerate(vhd):
    text = open(f, errors="replace").read()
    if not re.search(r"translate_off", text, re.I):
        continue
    out, skip = [], False
    for line in text.split("\n"):
        if re.search(r"--\s*(pragma|synthesis|synopsys)\s+translate_off", line, re.I):
            skip = True
        if skip:
            out.append("")
        else:
            out.append(line)
        if re.search(r"--\s*(pragma|synthesis|synopsys)\s+translate_on", line, re.I):
            skip = False
    g = os.path.join(work_abs, "filtered", "%03d_%s" % (k, os.path.basename(f)))
    open(g, "w").write("\n".join(out))
    vhd[k] = g
# Top-level generics: copy of the top VHDL file with the generic defaults replaced.
for g in sys.argv[5:]:
    gname, gval = g.split("=", 1)
    pat = re.compile(r"(\b%s\s*:\s*[^:;]+:=\s*)[^;)\n]+" % re.escape(gname), re.I)
    for k, f in enumerate(vhd):
        text = open(f, errors="replace").read()
        ent = r"\bentity\s+%s\s+is(.*?)\bend\b" % re.escape(top)
        m = re.search(ent, text, re.I | re.S)
        if not m:
            continue
        head, n = pat.subn(lambda x: x.group(1) + gval, m.group(1), count=1)
        if not n:
            sys.exit("generic %s with a default not found in %s" % (gname, f))
        out = os.path.join(work_abs, "filtered", "top_%s" % os.path.basename(f))
        open(out, "w").write(text[:m.start(1)] + head + text[m.end(1):])
        vhd[k] = out
        break
    else:
        sys.exit("VHDL entity %s not found for generic %s" % (top, gname))
status = 1 if missing else 0
if ver:
    # One compilation unit in .xpr order, SystemVerilog (Vivado synthesis accepts SV
    # constructs in .v files). Environment ELAB_VERILOG (machine.conf, paths relative
    # to the fork root): files compiled as Verilog instead, for a .v that uses an SV
    # keyword as a name (e.g. the T65 port "do" in the Centipede core).
    plain = os.environ.get("ELAB_VERILOG", "").split()
    prj = os.path.join(work_abs, "verilog.prj")
    with open(prj, "w") as fh:
        for f in ver:
            mode = "verilog" if any(f.endswith("/" + p) for p in plain) else "sv"
            fh.write('%s work "%s"\n' % (mode, f))
    r = subprocess.run([V + "xvlog", "--relax"] + defines + ["-prj", prj],
                       capture_output=True, text=True)
    errs = [l for l in r.stdout.splitlines() if l.startswith("ERROR")]
    for e in errs:
        print(e)
    status |= bool(errs)
# VHDL-2008 for all files. Environment ELAB_VHDL93 (machine.conf, paths relative to the
# fork root): files compiled as VHDL-93, the Vivado default for a .vhd, for a file that
# uses a VHDL-2008 keyword as a name (e.g. "default" in the Poly Play core).
vhdl93 = os.environ.get("ELAB_VHDL93", "").split()
pending = vhd[:]
failed = []
for _ in range(8):
    failed = []
    for f in pending:
        std = [] if any(f.endswith("/" + p) for p in vhdl93) else ["--2008"]
        r = subprocess.run([V + "xvhdl"] + std + ["--relax", f], capture_output=True, text=True)
        if "ERROR" in r.stdout:
            failed.append((f, [l for l in r.stdout.splitlines() if l.startswith("ERROR")][:2]))
    if len(failed) == len(pending):
        break
    pending = [f for f, _ in failed]
    if not pending:
        break
for f, e in failed:
    print("xvhdl failed:", f, e)
    status = 1
subprocess.run([V + "xvlog", V + "../data/verilog/src/glbl.v"], capture_output=True)
# xpm: Xilinx parameterized macros (e.g. xpm_memory_dprom in rom_mem.v), precompiled.
r = subprocess.run([V + "xelab", "-debug", "off", "--relax", top, "-L", "unisims_ver", "-L",
                    "unisim", "-L", "xpm", "work.glbl"], capture_output=True, text=True)
built = False
for l in r.stdout.splitlines():
    if l.startswith(("ERROR", "WARNING", "Built")):
        print(l)
    built |= l.startswith("Built")
print("elab: %s" % ("passed" if built and not status else "failed"))
sys.exit(0 if built and not status else 1)
