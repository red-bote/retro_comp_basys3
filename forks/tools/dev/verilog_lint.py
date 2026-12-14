#!/usr/bin/env python3
# Verilog/SystemVerilog checks for constructs that Quartus accepts and Vivado synthesis
# rejects or reads differently, and that xvlog (make elab) does not report.
#
#   unnamed-decl  Declaration in an unnamed procedural begin-end block of a file that
#                 Vivado synthesis reads as Verilog (.v without SFType="SVerilog" in
#                 the .xpr): Synth 8-1873, synthesis stops. Legal SystemVerilog, so
#                 xvlog in sv mode (make elab) accepts it (Time Pilot '84 mc6809is.v,
#                 2026-12-12). Exit status 1 on a finding (make elab).
#   no-default-param
#                 Module header parameter (#(parameter AW, ...)) without a default
#                 value in a file that Vivado synthesis reads as Verilog: Synth 8-2510,
#                 synthesis stops. Legal SystemVerilog, so xvlog in sv mode (make elab)
#                 accepts it (Mario Bros mario_roms.v DLROM, 2026-12-14). Exit status 1
#                 on a finding (make elab).
#   fwdref        Identifier in an instance port connection or on the left of an
#                 assign, declared later in the module: Vivado makes an implicit 1-bit
#                 net at the first use (Synth 8-992 warning only), a wider bus is cut
#                 to 1 bit (Time Pilot, Time Pilot '84 data buses). Lines marked CHECK
#                 have a declared width over 1 bit. Exit status 0 (make audit).
#
# Usage: verilog_lint.py <unnamed-decl | no-default-param | fwdref> <.xpr | directory> ...
#   .xpr: the Verilog files of the project and their file types. Directory: all .v and
#   .sv files below it (.v read as Verilog).

import glob
import os
import re
import sys

KEYWORDS = set("""
always always_comb always_ff always_latch and assign automatic begin bit buf byte case
casex casez cmos deassign default defparam disable edge else end endcase endfunction
endgenerate endmodule endprimitive endspecify endtable endtask event for force forever
fork function generate genvar highz0 highz1 if ifnone initial inout input int integer
join join_any join_none large localparam logic longint macromodule medium module nand
negedge nmos nor not notif0 notif1 or output parameter pmos posedge primitive pull0
pull1 pulldown pullup rcmos real realtime reg release repeat rnmos rpmos rtran rtranif0
rtranif1 scalared shortint signed small specify specparam strong0 strong1 supply0
supply1 table task time tran tranif0 tranif1 tri tri0 tri1 triand trior trireg unique
unsigned var vectored wait wand weak0 weak1 while wire wor xnor xor
""".split())
DECL_LOCAL = {"reg", "wire", "integer", "real", "time", "realtime", "logic", "bit",
              "byte", "int", "shortint", "longint", "genvar"}
DECL_NET = {"wire", "reg", "logic", "tri", "integer", "bit", "byte", "int", "input",
            "output", "inout"}
WIDE_TYPES = {"integer", "byte", "int", "shortint", "longint"}
TOKEN = re.compile(r"\d*\s*'[sS]?[bBoOdDhH]\s*[0-9a-fA-FxXzZ_?]+|\d[\d_.]*"
                   r"|[A-Za-z_$][\w$]*|\\\S+|\S")


def strip(text):
    # Comments, strings and compiler directive lines blanked, newlines kept.
    def blank(m):
        return re.sub(r"[^\n]", " ", m.group(0))
    text = re.sub(r'/\*.*?\*/|//[^\n]*|"(?:\\.|[^"\\\n])*"', blank, text, flags=re.S)
    text = re.sub(r"(?m)^[ \t]*`[^\n]*", blank, text)
    return re.sub(r"`\w+", blank, text)


def tokens(text):
    # (token, offset) pairs.
    return [(m.group(0), m.start()) for m in TOKEN.finditer(text)]


def line_of(text, off):
    return text.count("\n", 0, off) + 1


def xpr_files(xpr):
    # (path, is_systemverilog) for the Verilog files of the project.
    ppr = os.path.dirname(os.path.abspath(xpr))
    psrc = os.path.join(ppr, os.path.splitext(os.path.basename(xpr))[0] + ".srcs")
    text = open(xpr).read()
    out = []
    for m in re.finditer(r'<File Path="([^"]+)">(.*?)</File>', text, re.S):
        p = m.group(1).replace("$PPRDIR", ppr).replace("$PSRCDIR", psrc)
        p = os.path.normpath(p)
        low = p.lower()
        if low.endswith(".sv"):
            out.append((p, True))
        elif low.endswith(".v"):
            out.append((p, 'SFType="SVerilog"' in m.group(2)))
    return out


def dir_files(d):
    out = []
    for ext in ("v", "sv"):
        for p in glob.glob(os.path.join(d, "**", "*." + ext), recursive=True):
            out.append((p, ext == "sv"))
    return sorted(out)


def unnamed_decl(path):
    # Line numbers of declarations inside unnamed procedural begin-end blocks.
    text = strip(open(path, errors="replace").read())
    tk = tokens(text)
    found = []
    stack = []          # frames: [kind, procedural, named]
    pending = False     # after always/initial: the next block is procedural
    paren = 0
    for i, (t, off) in enumerate(tk):
        nxt = tk[i + 1][0] if i + 1 < len(tk) else ""
        top_proc = bool(stack) and stack[-1][1]
        if t == "(":
            paren += 1
        elif t == ")":
            paren = max(0, paren - 1)
        elif t in ("always", "always_ff", "always_comb", "always_latch", "initial",
                   "final"):
            pending = True
        elif t in ("function", "task"):
            stack.append(["func", True, True])
        elif t in ("endfunction", "endtask"):
            while stack and stack.pop()[0] != "func":
                pass
        elif t in ("begin", "fork"):
            stack.append(["block", pending or top_proc, nxt == ":"])
            pending = False
        elif t in ("case", "casex", "casez", "randcase"):
            stack.append(["case", pending or top_proc, True])
            pending = False
        elif t in ("end", "join", "join_any", "join_none", "endcase"):
            want = "case" if t == "endcase" else "block"
            frame = None
            while stack:
                frame = stack.pop()
                if frame[0] == want:
                    break
            # "always if (c) begin ... end else begin ...": the else branch is
            # procedural as well.
            if frame and frame[1] and not (stack and stack[-1][1]) and nxt == "else":
                pending = True
        elif t == ";" and paren == 0 and pending and not top_proc:
            pending = False
        elif t == "endmodule":
            stack, pending, paren = [], False, 0
        elif (t in DECL_LOCAL and paren == 0 and stack and stack[-1][0] == "block"
              and stack[-1][1] and not stack[-1][2]):
            found.append(line_of(text, off))
    return found


def no_default_param(path):
    # (line, name) of module header parameters without a default value.
    text = strip(open(path, errors="replace").read())
    tk = tokens(text)
    found = []
    for i, (t, off) in enumerate(tk):
        if t not in ("module", "macromodule") or i + 3 >= len(tk):
            continue
        if tk[i + 2][0] != "#" or tk[i + 3][0] != "(":
            continue
        e = balanced(tk, i + 3)
        for part in split_commas(tk[i + 4:e - 1]):
            words = [x for x in part if x[0] not in ("parameter", "localparam")]
            if not words or any(x[0] == "=" for x in part):
                continue
            # Name: the last identifier, after an optional type and range.
            ids = [x for x in names(words) if x[0] not in ("integer", "real", "signed",
                                                          "unsigned", "time")]
            if ids:
                found.append((line_of(text, ids[-1][1]), ids[-1][0]))
    return found


def balanced(tk, i, op="(", cl=")"):
    # Index after the token that closes tk[i] (an opening op).
    depth = 0
    for j in range(i, len(tk)):
        if tk[j][0] == op:
            depth += 1
        elif tk[j][0] == cl:
            depth -= 1
            if depth == 0:
                return j + 1
    return len(tk)


def names(tk):
    # Identifiers outside [...] in a token list, keywords and system names left out.
    out, depth = [], 0
    for t, off in tk:
        if t == "[":
            depth += 1
        elif t == "]":
            depth -= 1
        elif depth == 0 and re.match(r"[A-Za-z_]", t) and t not in KEYWORDS:
            out.append((t, off))
    return out


def split_commas(tk):
    parts, cur, depth = [], [], 0
    for x in tk:
        if x[0] in "([{":
            depth += 1
        elif x[0] in ")]}":
            depth -= 1
        if x[0] == "," and depth == 0:
            parts.append(cur)
            cur = []
        else:
            cur.append(x)
    parts.append(cur)
    return parts


def fwdref(path):
    # (use line, name, kind, declaration line, wide) per forward reference.
    text = strip(open(path, errors="replace").read())
    tk = tokens(text)
    found = []
    i = 0
    while i < len(tk):
        if tk[i][0] not in ("module", "macromodule"):
            i += 1
            continue
        # Header: name, optional #(...), optional (...), ';'.
        j = i + 2
        if j < len(tk) and tk[j][0] == "#":
            j = balanced(tk, j + 1)
        if j < len(tk) and tk[j][0] == "(":
            j = balanced(tk, j)
        while j < len(tk) and tk[j][0] != ";":
            j += 1
        start = j + 1
        end = start
        while end < len(tk) and tk[end][0] != "endmodule":
            end += 1
        body = tk[start:end]
        i = end + 1
        # Function and task bodies left out: local declarations, no instances.
        keep, skip = [], False
        for t in body:
            if t[0] in ("function", "task"):
                skip = True
            if not skip:
                keep.append(t)
            if t[0] in ("endfunction", "endtask"):
                skip = False
        body = keep
        decl = {}       # name -> (offset, wide)
        uses = {}       # name -> (offset, kind)
        k, paren = 0, 0
        while k < len(body):
            t, off = body[k]
            if t == "(":
                paren += 1
            elif t == ")":
                paren -= 1
            if paren == 0 and t in DECL_NET:
                e = k
                while e < len(body) and body[e][0] != ";":
                    e += 1
                stmt = body[k:e]
                m = 0
                wide = False
                while m < len(stmt) and (stmt[m][0] in DECL_NET or stmt[m][0] in
                                         ("signed", "unsigned", "var", "[")):
                    wide |= stmt[m][0] in WIDE_TYPES
                    if stmt[m][0] == "[":
                        wide = True
                        m = balanced(stmt, m, "[", "]")
                    else:
                        m += 1
                for part in split_commas(stmt[m:]):
                    if part and re.match(r"[A-Za-z_]", part[0][0]):
                        decl.setdefault(part[0][0], (part[0][1], wide))
                k = e + 1
                continue
            if t == "." and k + 2 < len(body) and body[k + 2][0] == "(":
                e = balanced(body, k + 2)
                for n, o in names(body[k + 3:e - 1]):
                    uses.setdefault(n, (o, "port connection"))
                k = e
                continue
            if t == "assign" and paren == 0:
                e = k + 1
                while e < len(body) and body[e][0] not in ("=", ";"):
                    e += 1
                for n, o in names(body[k + 1:e]):
                    uses.setdefault(n, (o, "assign"))
                k = e
                continue
            k += 1
        for n, (uo, kind) in uses.items():
            if n in decl and decl[n][0] > uo:
                found.append((line_of(text, uo), n, kind, line_of(text, decl[n][0]),
                              decl[n][1]))
    return sorted(found)


def main():
    checks = ("unnamed-decl", "no-default-param", "fwdref")
    if len(sys.argv) < 3 or sys.argv[1] not in checks:
        sys.exit("usage: verilog_lint.py <%s> <.xpr | directory> ..." % " | ".join(checks))
    check = sys.argv[1]
    files = []
    for a in sys.argv[2:]:
        files += dir_files(a) if os.path.isdir(a) else xpr_files(a)
    status = 0
    for path, is_sv in files:
        if not os.path.exists(path):
            continue
        if check == "unnamed-decl":
            if is_sv:
                continue
            for ln in unnamed_decl(path):
                print("ERROR: %s:%d: declaration in an unnamed block, file read as Verilog "
                      "by synthesis (Synth 8-1873): name the block or set the file type "
                      "SystemVerilog" % (path, ln))
                status = 1
        elif check == "no-default-param":
            if is_sv:
                continue
            for ln, n in no_default_param(path):
                print("ERROR: %s:%d: parameter %s without a default value, file read as "
                      "Verilog by synthesis (Synth 8-2510): set the file type "
                      "SystemVerilog" % (path, ln, n))
                status = 1
        else:
            for ln, n, kind, dl, wide in fwdref(path):
                print("%s:%d: %s in %s before its declaration (line %d)%s"
                      % (path, ln, n, kind, dl, ", wider than 1 bit, CHECK" if wide else ""))
    sys.exit(status)


if __name__ == "__main__":
    main()
