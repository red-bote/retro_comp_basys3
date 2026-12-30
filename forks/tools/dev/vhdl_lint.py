#!/usr/bin/env python3
# VHDL checks for constructs that Quartus accepts and Vivado synthesis rejects, and that
# xvhdl/xelab (make elab) do not report.
#
#   dup-assoc     Formal associated more than once in one port map or generic map, or
#                 associated both whole and by part (data_o => s, data_o(5) => open):
#                 Synth 8-258 (duplicate port association), synthesis stops. xsim
#                 accepts it (Bosconian bosconian.vhd C07_SYNCGEN clken_posegde_o,
#                 2026-12-15). Exit status 1 on a finding (make elab).
#   t80-ioq       T80.vhd (versions before the upstream fix) masks the 9-bit
#                 variable ioq with the 4-bit literal x"7" (ioq := (ioq and x"7") xor
#                 ...): Synth 8-509 (operands of different lengths), synthesis stops.
#                 xsim reports it only when the line runs. Fixed in 11 forks by
#                 patch t80_vector_widths ("000000111"); TraverseUSA build 1,
#                 2026-12-16. Exit status 1 on a finding (make elab).
#
#   entity-kw     Instance of a library unit without the entity keyword (u0 : work.T80
#                 port map ...): Synth 8-998, synthesis stops. xsim accepts it (Popeye
#                 build 1, 2026-12-29). Exit status 1 on a finding (make elab).
#
# Usage: vhdl_lint.py <dup-assoc | t80-ioq | entity-kw> <.xpr | directory> ...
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


T80_IOQ = re.compile(r'\bioq\s+and\s+x"7"', re.I)


def t80_ioq(path):
    # (line, text) per finding, comments ignored.
    text = strip(open(path, errors="replace").read())
    return [(line_of(text, m.start()), m.group(0)) for m in T80_IOQ.finditer(text)]


# <label> : work.<unit> followed by generic map or port map. The entity, component and
# configuration keywords, and types in declarations (signal x : work.pkg.t), do not
# match.
ENTITY_KW = re.compile(r'\b(\w+)\s*:\s*(work\.\w+(?:\s*\(\s*\w+\s*\))?)\s+'
                       r'(?:generic|port)\s+map\b', re.I)


def entity_kw(path):
    # (line, label, unit) per finding, comments ignored.
    text = strip(open(path, errors="replace").read())
    return [(line_of(text, m.start()), m.group(1), m.group(2))
            for m in ENTITY_KW.finditer(text)]


def report_dup_assoc(path):
    found = dup_assoc(path)
    for ln, formal, reason in found:
        print("ERROR: %s:%d: formal %s %s in one map (Synth 8-258, duplicate port "
              "association): keep one association" % (path, ln, formal, reason))
    return bool(found)


def report_t80_ioq(path):
    found = t80_ioq(path)
    for ln, _ in found:
        print('ERROR: %s:%d: ioq (9 bits) and x"7" (4 bits) (Synth 8-509, operands of '
              'different lengths): mask "000000111", patch t80_vector_widths'
              % (path, ln))
    return bool(found)


def report_entity_kw(path):
    found = entity_kw(path)
    for ln, label, unit in found:
        print("ERROR: %s:%d: %s : %s without the entity keyword (Synth 8-998): write "
              "%s : entity %s" % (path, ln, label, unit, label, unit))
    return bool(found)


CHECKS = {"dup-assoc": report_dup_assoc, "t80-ioq": report_t80_ioq,
          "entity-kw": report_entity_kw}


def main():
    checks = tuple(CHECKS)
    if len(sys.argv) < 3 or sys.argv[1] not in checks:
        sys.exit("usage: vhdl_lint.py <%s> <.xpr | directory> ..." % " | ".join(checks))
    files = []
    for a in sys.argv[2:]:
        files += dir_files(a) if os.path.isdir(a) else xpr_files(a)
    status = 0
    for path in files:
        if not os.path.exists(path):
            continue
        if CHECKS[sys.argv[1]](path):
            status = 1
    sys.exit(status)


if __name__ == "__main__":
    main()
