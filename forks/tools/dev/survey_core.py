#!/usr/bin/env python3
# Static Basys 3 feasibility screening of MiSTer arcade cores
# (forks/MiSTer-devel/SURVEY.md, Tier 1). One CSV row per repository on stdout.
#
# ROM size per set: the MAME machine of the MRA setname, by region group (program,
# graphics incl. PROMs, sound data, other, PLDs not counted). Sets not in MAME: MRA
# rom index 0, each part sized by its "length" attribute, its inline bytes, or its
# CRC in the ROM size map (mame -listxml, zips). MRA sums include fill parts and run
# larger (Irem M62 10-Yard Fight: MRA 642 KB, MAME 129 KB). The smallest set decides
# the class. Graphics ROMs are read per pixel and stay in block RAM, program and sound
# ROMs can move to the QSPI flash (class B). No ROM data is read into the output.
#
# Usage: survey_core.py --mame <listxml> [--romdir <dir>] <clone> ...

import argparse
import csv
import glob
import os
import re
import sys
import xml.etree.ElementTree as ET
import zipfile

KB = 1024
# Basys 3: 225 KB block RAM. ROMs up to about 160 KB leave room for the core RAMs and
# the shell (Donkey Kong: ROMs and samples about 34 of 50 RAMB36).
BRAM_ROM_KB = 160
BRAM_TIGHT_KB = 200
# QSPI flash 4 MB, the xc7a35t bitstream takes about 2.1 MB.
QSPI_FREE_KB = 1800
# Class B: graphics ROMs (incl. PROMs) up to this size in block RAM, the rest in QSPI.
GFX_BRAM_KB = 150

CPUS = [
    ("Z80", r"\bt80|tv80|jtframe_z80|\bfz80|\bnz80"),
    ("6502", r"\bt65\b|t65_|bc6502|cpu65|r65c02|ag_6502|\bm6502|arlet|\bcpu6502"),
    ("6809", r"mc6809|cpu09|\b6809|cpu6809|jtframe_6809|kc6809|konami_cpu|hd6309"),
    ("68000", r"fx68k|tg68|\bm68k|j68|ao68000"),
    ("8080", r"\bvm80|i8080|t8080|k580"),
    ("8048", r"\bt48|i8039|t8039|mcs48|t8048"),
    ("8051", r"mc8051|\bt51\b|t8051|i8051|jtframe_8751|mcs51"),
    ("6800", r"cpu68\b|m6801|m6803|mc6801|cpu6800|hd63701|m6800\b"),
    ("6805", r"m6805|68705|m68705"),
    ("2650", r"s2650|signetics"),
    ("TMS9900", r"tms99"),
    ("V30", r"\bv30|nec_v|v33\b|\bv20"),
    ("8086", r"8086|80186|80188|s80x86|\bz8086"),
    ("SH2", r"\bsh2|sh7"),
    ("ARM", r"\barm7|\barm_"),
    ("TMS320", r"tms3201|tms3202|tms320"),
    ("Z8000", r"z8000|z8001|z8002"),
]
SOUND = [
    ("YM2151", r"jt51|ym2151"),
    ("OPN", r"\bjt03|\bjt12|\bjt10|ym2203|ym2608|ym2610|ym2612"),
    ("OPL", r"jtopl|ym3812|ym3526|y8950|ymf262"),
    ("OKI6295", r"jt6295|msm6295|oki6295"),
    ("AY", r"\bjt49|ym2149|ay8910|ay_3_8910|ay3819|ay_3_8912"),
    ("POKEY", r"pokey"),
    ("SN76489", r"sn76489|sn76496|jt89"),
    ("MSM5205", r"msm5205|jt5205"),
    ("speech", r"tms5220|tms5200|sp0256|vlm5030|hc55516|hc55564|s14001|upd7759"),
    ("samples", r"\bwav|samples"),
    ("K007232", r"k007232|jt007232"),
    ("QSound", r"qsound"),
]
# Classes set by review where the static rules cannot see the reason.
OVERRIDES = {
    "Arcade-LaserdiscGames_MiSTer": ("C", "laserdisc video stream"),
}
SKIP_DIRS ={"sys", "releases", ".git", "doc", "docs"}
HDL_EXT = (".v", ".sv", ".vhd", ".vhdl", ".vh", ".svh")


# MAME ROM region name -> group. First match wins.
GROUPS = [
    ("plds", r"pld|pal\b|gal\b"),
    ("sound", r"sample|adpcm|oki|ym|upd|vlm|speech|msm|wave|pcm|voice|k007232|tms5"),
    ("graphics", r"gfx|sprite|tile|char|bg|fg|obj|scroll|text|video|layer|plane|prom|"
                 r"color|clut|palette|lookup|lut"),
    ("program", r"cpu|mcu|main|sub|audio|sound|slave|master|z80|6809|68k"),
]


def region_group(region):
    for name, p in GROUPS:
        if re.search(p, region, re.I):
            return name
    return "other"


def size_map(listxml, romdir):
    # CRC -> size, and MAME machine -> {region group: bytes}.
    m, machines = {}, {}
    for _, el in ET.iterparse(listxml):
        if el.tag == "rom":
            crc, size = el.get("crc"), el.get("size")
            if crc and size:
                m[int(crc, 16)] = int(size)
        elif el.tag == "machine":
            groups = {}
            for rom in el.iter("rom"):
                size = rom.get("size")
                if rom.get("status") == "nodump" or not size:
                    continue
                g = region_group(rom.get("region", ""))
                groups[g] = groups.get(g, 0) + int(size)
            machines[el.get("name")] = groups
            el.clear()
    for z in glob.glob(os.path.join(romdir or "", "*.zip")) if romdir else []:
        try:
            for info in zipfile.ZipFile(z).infolist():
                m.setdefault(info.CRC, info.file_size)
        except (zipfile.BadZipFile, OSError):
            pass
    return m, machines


def num(s, default=0):
    try:
        return int(str(s).strip(), 0)
    except ValueError:
        try:
            return int(str(s).strip(), 16)
        except ValueError:
            return default


def part_size(part, sizes):
    # Bytes of one part, None when unknown.
    repeat = num(part.get("repeat", "1"), 1) or 1
    if part.get("length"):
        return num(part.get("length")) * repeat
    if part.get("crc"):
        s = sizes.get(num("0x" + part.get("crc")))
        if s is None:
            return None
        return (s - num(part.get("offset", "0"))) * repeat
    if part.text and part.text.strip():
        return len(part.text.split()) * repeat
    return None


def mra_rom(path, sizes):
    # (set name, ROM bytes, unknown part count, rotation, buttons) of one MRA.
    try:
        root = ET.parse(path).getroot()
    except ET.ParseError:
        return None
    def rom_bytes(indexes):
        total, unknown = 0, 0
        for rom in root.iter("rom"):
            if indexes is not None and rom.get("index", "0") not in indexes:
                continue
            for part in rom.iter("part"):
                if list(part):
                    continue
                s = part_size(part, sizes)
                if s is None:
                    unknown += 1
                else:
                    total += s
        return total, unknown

    total, unknown = rom_bytes({"0"})
    if total < 64 and not unknown:
        # Index 0 empty or a header only (Killer Instinct: ROMs and disk image in
        # index 1): all indexes.
        total, unknown = rom_bytes(None)
    setname = (root.findtext("setname") or os.path.basename(path)[:-4]).strip()
    rotation = (root.findtext("rotation") or "").strip()
    names = ""
    for b in root.iter("buttons"):
        names = b.get("names", "")
    buttons = [n for n in names.split(",") if n.strip() and not re.search(
        r"start|coin|pause|service|test|tilt|-", n, re.I)]
    return setname, total, unknown, rotation, len(buttons)


def core_files(clone):
    out = []
    for dp, dns, fns in os.walk(clone):
        dns[:] = [d for d in dns if d not in SKIP_DIRS]
        out += [os.path.join(dp, f) for f in fns if f.lower().endswith(HDL_EXT)]
    return out


def read(path):
    try:
        return open(path, errors="replace").read()
    except OSError:
        return ""


def find(patterns, text):
    return [name for name, p in patterns if re.search(p, text, re.I)]


def top_sv(clone):
    tops = [f for f in glob.glob(os.path.join(clone, "*.sv"))
            if os.path.basename(f).lower().startswith("arcade")]
    return tops or glob.glob(os.path.join(clone, "*.sv"))


# Top-level modules that use DDRAM or the framebuffer for MiSTer display options only
# (rotation, artwork overlay): not needed by the core.
DISPLAY_ONLY = {"screen_rotate", "artwork", "arcade_video", "video_freak",
                "video_mixer", "gamma_corr", "pause", "hiscore"}


def ext_memory(clone, files):
    # SDRAM/DDRAM/framebuffer use by the core: memory controller files outside sys/,
    # or a module instance in the top with SDRAM_/DDRAM_/FB_ connections (display
    # option modules excluded).
    sdram = ddram = fb = False
    for f in files:
        b = os.path.basename(f).lower()
        if b.startswith("sdram") or "_sdram" in b:
            sdram = True
        if b.startswith("ddram") or "_ddram" in b or b.startswith("ddr_"):
            ddram = True
    for f in top_sv(clone):
        for stmt in strip_comments(read(f)).split(";"):
            m = re.match(r"\s*(\w+)\s*(#\s*\(.*?\))?\s*\w+\s*\(", stmt, re.S)
            if not m or m.group(1) in ("assign", "always", "wire", "reg", "module",
                                       "if", "else", "localparam", "parameter"):
                continue
            mod = m.group(1).lower()
            if mod in DISPLAY_ONLY:
                continue
            star = re.search(r"\.\*", stmt)
            if re.search(r"\.SDRAM_", stmt) or (star and "sdram" in mod):
                sdram = True
            if re.search(r"\.DDRAM_", stmt) or (star and "ddr" in mod):
                ddram = True
            if re.search(r"\.FB_EN\b", stmt):
                fb = True
    return sdram, ddram, fb


def strip_comments(t):
    t = re.sub(r"/\*.*?\*/", "", t, flags=re.S)
    return re.sub(r"//[^\n]*", "", t)


def controls(clone):
    text = " ".join(strip_comments(read(f)) for f in top_sv(clone))
    out = []
    for name, p in [("spinner", r"spinner"), ("paddle", r"paddle"),
                    ("analog", r"joystick_l_analog|joystick_analog|analog_"),
                    ("gun", r"lightgun|\bgun_"), ("mouse", r"ps2_mouse|mouse_")]:
        if re.search(p, text, re.I):
            out.append(name)
    return out


def classify(rom_kb, gfx_kb, unknown, sdram, ddram, fb, vector, cpus):
    heavy = [c for c in cpus if c in ("68000", "V30", "8086", "SH2", "ARM", "TMS320")]
    if rom_kb is None or unknown:
        return "D", "ROM size unknown"
    if rom_kb > BRAM_ROM_KB + QSPI_FREE_KB:
        return "C", "ROM above block RAM and free QSPI"
    if vector:
        # MiSTer draws the vectors into a DDRAM framebuffer. A low-resolution
        # framebuffer in block RAM is an option to evaluate.
        return "D", "vector display, framebuffer"
    if fb:
        return "C", "framebuffer in the core"
    if heavy:
        return "D", "logic size: " + "/".join(heavy)
    # MiSTer SDRAM/DDRAM often holds only the ROMs (Moon Patrol, Scramble, Zaxxon:
    # block RAM on the Basys 3). Runtime use is not visible statically: noted.
    note = " ".join(n for n, f in (("SDRAM", sdram), ("DDRAM", ddram)) if f)
    note = note + " in MiSTer" if note else ""
    if rom_kb <= BRAM_ROM_KB:
        return "A", note
    if rom_kb <= BRAM_TIGHT_KB:
        return "A", ", ".join(n for n in ("tight block RAM", note) if n)
    if gfx_kb is None:
        return "B", ", ".join(n for n in ("ROM in QSPI, region split unknown", note) if n)
    if gfx_kb <= GFX_BRAM_KB:
        return "B", ", ".join(n for n in ("program/sound ROM in QSPI", note) if n)
    return "C", "graphics ROM above block RAM"


def survey(clone, sizes, machines):
    repo = os.path.basename(os.path.normpath(clone))
    sets = []
    for m in sorted(glob.glob(os.path.join(clone, "releases", "**", "*.mra"),
                              recursive=True)):
        r = mra_rom(m, sizes)
        if r:
            sets.append(r)
    files = core_files(clone)
    text = " ".join(os.path.relpath(f, clone).replace("/", " ")
                    for f in files) + " " + " ".join(
        " ".join(re.findall(r"^\s*(?:module|entity)\s+\w+", read(f), re.M | re.I))
        for f in files)
    cpus = find(CPUS, text)
    sound = find(SOUND, text)
    hdl_kb = sum(os.path.getsize(f) for f in files) // KB
    sdram, ddram, fb = ext_memory(clone, files)
    # Per set: (name, bytes, region groups or None). MAME machine when known, else the
    # MRA sum when all its parts are sized.
    sized = []
    for s in sets:
        groups = machines.get(s[0].lower())
        if groups:
            sized.append((s[0], sum(v for k, v in groups.items() if k != "plds"),
                          groups))
        elif not s[2]:
            sized.append((s[0], s[1], None))
    best = min(sized, key=lambda s: s[1]) if sized else None
    largest = max(sized, key=lambda s: s[1]) if sized else None
    rom_kb = best[1] / KB if best else None
    groups = best[2] if best else None
    gfx_kb = groups.get("graphics", 0) / KB if groups else None
    vector = bool(re.search(r"\bavg|\bdvg|vector|\bvg_|mathbox", text, re.I))
    # No set sized: ROM size unknown.
    cls, why = classify(rom_kb, gfx_kb, 0 if best else 1, sdram, ddram, fb, vector,
                        cpus)
    if not sets:
        cls, why = "D", "no MRA"
    if repo in OVERRIDES:
        cls, why = OVERRIDES[repo]
    return {
        "repo": repo,
        "class": cls,
        "reason": why,
        "sets": len(sets),
        "smallest_set": best[0] if best else "",
        "rom_kb_min": "%.1f" % rom_kb if rom_kb is not None else "",
        "rom_kb_max": "%.1f" % (largest[1] / KB) if largest else "",
        "rom_source": ("mame" if groups else "mra") if best else "",
        # MRA sum of the same set: larger than MAME with samples (not in MAME ROM
        # sets, DK Jr) or fill parts.
        "mra_kb": "%.1f" % (next(s[1] for s in sets if s[0] == best[0]) / KB)
        if best else "",
        "program_kb": "%.1f" % (groups.get("program", 0) / KB) if groups else "",
        "graphics_kb": "%.1f" % gfx_kb if gfx_kb is not None else "",
        "sound_kb": "%.1f" % (groups.get("sound", 0) / KB) if groups else "",
        "other_kb": "%.1f" % (groups.get("other", 0) / KB) if groups else "",
        "unknown_parts": sum(s[2] for s in sets),
        "sdram": int(sdram),
        "ddram": int(ddram),
        "framebuffer": int(fb),
        "vector": int(vector),
        "cpus": " ".join(cpus),
        "sound": " ".join(sound),
        "hdl_kb": hdl_kb,
        "vertical": int(any("vertical" in s[3].lower() for s in sets)),
        "buttons": max([s[4] for s in sets], default=0),
        "controls": " ".join(controls(clone)),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mame", required=True)
    ap.add_argument("--romdir")
    ap.add_argument("clones", nargs="+")
    a = ap.parse_args()
    sizes, machines = size_map(a.mame, a.romdir)
    w = None
    for c in a.clones:
        row = survey(c, sizes, machines)
        if w is None:
            w = csv.DictWriter(sys.stdout, fieldnames=list(row), lineterminator="\n")
            w.writeheader()
        w.writerow(row)


main()
