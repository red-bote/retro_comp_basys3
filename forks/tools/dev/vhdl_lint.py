#!/usr/bin/env python3
# VHDL checks for constructs that Quartus accepts and Vivado synthesis rejects, and that
# xvhdl/xelab (make elab) do not report.
#
#   dup-assoc     Formal associated more than once in one port map or generic map, or
#                 associated both whole and by part (data_o => s, data_o(5) => open):
#                 Synth 8-258 (duplicate port association), synthesis stops. xsim
#                 accepts it (Bosconian bosconian.vhd C07_SYNCGEN clken_posegde_o,
#                 2026-12-15). Exit status 1 on a finding (make elab).
#
# Usage: vhdl_lint.py dup-assoc <.xpr | directory> ...
#   .xpr: the VHDL files of the project (.vhd, .vhdl, any case). Directory: all such
#   files below it.

import glob
import os
import re
import sys


def strip(text):
    # Comments and character literals of parentheses blanked, newlines kept. String
    # literals hold no parentheses that matter here and are kept.
    def blank(m):
        return re.sub(r"[^\n]", " ", m.group(0))
    text = re.sub(r"--[^\n]*", blank, text)
    return re.sub(r"'[()]'", blank, text)


def line_of(text, off):
    return text.count("\n", 0, off) + 1


def xpr_files(xpr):
    ppr = os.path.dirname(os.path.abspath(xpr))
    psrc = os.path.join(ppr, os.path.splitext(os.path.basename(xpr))[0] + ".srcs")
    out = []
    for m in re.finditer(r'<File Path="([^"]+)">', open(xpr).read()):
        p = m.group(1).replace("$PPRDIR", ppr).replace("$PSRCDIR", psrc)
        if p.lower().endswith((".vhd", ".vhdl")):
            out.append(os.path.normpath(p))
    return out


def dir_files(d):
    out = []
    for p in glob.glob(os.path.join(d, "**", "*"), recursive=True):
        if p.lower().endswith((".vhd", ".vhdl")) and os.path.isfile(p):
            out.append(p)
    return sorted(out)


def map_bodies(text):
    # (offset of 'port map' / 'generic map', body text, body offset).
    for m in re.finditer(r"\b(?:port|generic)\s+map\s*\(", text, re.I):
        depth, i = 1, m.end()
        while depth and i < len(text):
            c = text[i]
            if c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
            i += 1
        yield m.start(), text[m.end():i - 1], m.end()


def top_level_split(body, sep):
    # Split at sep outside parentheses: list of (part, offset in body).
    parts, depth, start, i = [], 0, 0, 0
    while i < len(body):
        c = body[i]
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
        elif depth == 0 and body.startswith(sep, i):
            parts.append((body[start:i], start))
            start = i + len(sep)
            i = start
            continue
        i += 1
    parts.append((body[start:], start))
    return parts


def dup_assoc(path):
    # (line, formal, reason) per finding.
    text = strip(open(path, errors="replace").read())
    out = []
    for _, body, boff in map_bodies(text):
        seen = {}
        for elem, eoff in top_level_split(body, ","):
            assoc = top_level_split(elem, "=>")
            if len(assoc) < 2:
                continue  # positional association
            formal = re.sub(r"\s+", "", assoc[0][0]).lower()
            if not formal:
                continue
            base = re.match(r"[a-z_]\w*", formal)
            if not base:
                continue
            ln = line_of(text, boff + eoff + len(elem) - len(elem.lstrip()))
            seen.setdefault(base.group(0), []).append((formal, ln))
        for base, uses in seen.items():
            if len(uses) < 2:
                continue
            forms = [f for f, _ in uses]
            dups = sorted(set(f for f in forms if forms.count(f) > 1))
            for f in dups:
                ln = [l for g, l in uses if g == f][-1]
                out.append((ln, f, "associated %d times" % forms.count(f)))
            if base in forms and any(f != base for f in forms):
                ln = [l for g, l in uses if g != base][-1]
                out.append((ln, base, "associated whole and by part"))
    return out


def main():
    checks = ("dup-assoc",)
    if len(sys.argv) < 3 or sys.argv[1] not in checks:
        sys.exit("usage: vhdl_lint.py <%s> <.xpr | directory> ..." % " | ".join(checks))
    files = []
    for a in sys.argv[2:]:
        files += dir_files(a) if os.path.isdir(a) else xpr_files(a)
    status = 0
    for path in files:
        if not os.path.exists(path):
            continue
        for ln, formal, reason in dup_assoc(path):
            print("ERROR: %s:%d: formal %s %s in one map (Synth 8-258, duplicate port "
                  "association): keep one association" % (path, ln, formal, reason))
            status = 1
    sys.exit(status)


if __name__ == "__main__":
    main()
