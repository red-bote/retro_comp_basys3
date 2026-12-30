#!/usr/bin/env python3
# List VHDL entity inputs with a default value that a Verilog or SystemVerilog instance
# leaves unconnected (port omitted or ".port()").
#
# Vivado synthesis ties such an input to 0. xsim and Quartus use the VHDL default. A
# default other than 0 then changes the design on Vivado only (Time Pilot: T80s
# WAIT_n, BUSRQ_n, NMI_n, INT_n held low, black screen). Lines marked CHECK have a
# default other than 0 and need review. Positional and ".*" instances are listed for
# review as well.
#
# Usage: audit_defaults.py <.xpr | directory> ...
#   .xpr: the HDL files of the project. Directory: all HDL files below it.
# Exit status 0. Not covered: VHDL component declarations of Verilog modules.

import glob
import os
import re
import sys

HDL_VHDL = (".vhd", ".vhdl")
HDL_V = (".v", ".sv")


def strip_vhdl(t):
    return re.sub(r"--[^\n]*", "", t)


def strip_v(t):
    # One pass: "//***" does not open a block comment.
    return re.sub(r"//[^\n]*|/\*.*?\*/", "", t, flags=re.S)


def balanced(t, i):
    # Index after the ')' that matches the '(' at t[i].
    depth = 0
    for j in range(i, len(t)):
        if t[j] == "(":
            depth += 1
        elif t[j] == ")":
            depth -= 1
            if depth == 0:
                return j + 1
    return len(t)


def vhdl_entities(path):
    # Entity name -> {port: (direction, default or None)}.
    t = strip_vhdl(open(path, errors="replace").read())
    out = {}
    port_re = re.compile(r"\bport\s*\(", re.I)
    end_re = re.compile(r"\bend\b", re.I)
    for m in re.finditer(r"\bentity\s+(\w+)\s+is\b", t, re.I):
        pm = port_re.search(t, m.end())
        em = end_re.search(t, m.end())
        if not pm or (em and pm.start() > em.start()):
            continue
        body = t[pm.end():balanced(t, pm.end() - 1) - 1]
        ports = {}
        for decl in body.split(";"):
            d = re.match(r"\s*([\w\s,]+?)\s*:\s*(in|out|inout|buffer)\b(.*)", decl,
                         re.I | re.S)
            if not d:
                continue
            default = None
            if ":=" in d.group(3):
                default = " ".join(d.group(3).split(":=", 1)[1].split())
            for n in d.group(1).split(","):
                ports[n.strip().lower()] = (d.group(2).lower(), default)
        out[m.group(1).lower()] = ports
    return out


def instances(path, names):
    # (entity, instance, line, port list text) of each instance of a VHDL entity.
    t = strip_v(open(path, errors="replace").read())
    inst_re = re.compile(r"\s*(\w+)\s*\(")
    semi_re = re.compile(r"\s*;")
    for m in re.finditer(r"\b(\w+)\b", t):
        if m.group(1).lower() not in names:
            continue
        i = m.end()
        while i < len(t) and t[i].isspace():
            i += 1
        if i < len(t) and t[i] == "#":
            p = t.find("(", i)
            if p < 0:
                continue
            i = balanced(t, p)
        im = inst_re.match(t, i)
        if not im:
            continue
        end = balanced(t, im.end() - 1)
        if not semi_re.match(t, end):
            continue
        line = t.count("\n", 0, m.start()) + 1
        yield m.group(1).lower(), im.group(1), line, t[im.end():end - 1]


def xpr_files(xpr):
    pr = os.path.dirname(os.path.abspath(xpr))
    src = os.path.join(pr, os.path.basename(xpr)[:-4] + ".srcs")
    files = []
    for p in re.findall(r'File Path="([^"]+)"', open(xpr).read()):
        files.append(os.path.normpath(p.replace("$PSRCDIR", src).replace("$PPRDIR", pr)))
    return [f for f in files if os.path.exists(f)]


def dir_files(d):
    return [f for f in glob.glob(os.path.join(d, "**", "*"), recursive=True)
            if f.endswith(HDL_VHDL + HDL_V)]


def is_zero(default):
    return default is not None and re.fullmatch(
        r"'0'|\(\s*others\s*=>\s*'0'\s*\)|0|false|x\"0+\"|\"0+\"", default, re.I)


def audit(files):
    ents = {}
    for f in files:
        if f.endswith(HDL_VHDL):
            ents.update(vhdl_entities(f))
    for f in files:
        if not f.endswith(HDL_V):
            continue
        rel = os.path.relpath(f)
        for ent, inst, line, body in instances(f, ents):
            if re.search(r"\.\*", body):
                print("%s:%d: %s %s: .* connection, CHECK" % (rel, line, ent, inst))
            if not re.search(r"\.\s*\w+\s*\(", body):
                print("%s:%d: %s %s: positional, CHECK" % (rel, line, ent, inst))
                continue
            conn = {}
            for c in re.finditer(r"\.\s*(\w+)\s*\(", body):
                conn[c.group(1).lower()] = body[c.end():balanced(body, c.end() - 1) - 1]
            for p, (d, default) in ents[ent].items():
                if d != "in" or default is None or conn.get(p, "").strip():
                    continue
                print("%s:%d: %s %s: %s %s, default %s%s" % (
                    rel, line, ent, inst, p, "omitted" if p not in conn else "empty",
                    default, "" if is_zero(default) else ", CHECK"))


for arg in sys.argv[1:]:
    audit(xpr_files(arg) if arg.endswith(".xpr") else dir_files(arg))
