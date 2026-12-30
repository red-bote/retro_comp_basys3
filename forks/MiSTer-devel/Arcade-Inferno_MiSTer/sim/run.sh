#!/bin/bash
# Equivalence simulation of the Inferno Basys 3 copies (dev only, PORTING_SPEC.md
# section 3a): inferno_equiv_tb.vhd with the upstream core (pinned archive, library ref)
# and the copies of the fork (library work). Bench edits of the upstream core: the entity
# keyword in the dpram instances, no port B write in dpram (unused, a second driver of the
# memory signal gives undefined contents in simulation), vertical timing of the copy.
#   fork      fork tree (make roms and make project done)
#   work dir  new or empty directory for the xsim outputs
#   generics  FRAMES=<n> COIN=<frame> PICT=<frame>
#   FAST=1    both cores: RAM test and ROM test skipped (changed bytes in the ROM
#             copies of the work dir), RAMs start at zero. The tests take hundreds of
#             frames, without picture and sound.
#
# Usage: [VIVADO=<path>] [FAST=1] run.sh <fork> <work dir> [<generic> ...]
set -euo pipefail

if [ $# -lt 2 ]; then
    echo "usage: run.sh <fork> <work dir> [<generic> ...]" >&2
    exit 2
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
FORK="$(cd "$1" && pwd)"
WORK="$2"
shift 2
bin="$(dirname "${VIVADO:-/tools/Xilinx/Vivado/2020.2/bin/vivado}")"
# shellcheck disable=SC1091
. "$HERE/../machine.conf"
ZIP="$HERE/../dloads/rtl.zip"
[ -f "$ZIP" ] || { echo "error: $ZIP missing (make fetch)" >&2; exit 1; }
S="$FORK/basys3/inferno_basys3.srcs/sources_1"
mkdir -p "$WORK"
cd "$WORK"
unzip -q -o "$ZIP" "$ZIP_ROOT/rtl/*" -d ref
R=ref/$ZIP_ROOT/rtl
cp "$FORK"/basys3/roms/*.mem .
GEN_RAM="$R/gen_ram.vhd"
# Replaces one byte of the program ROM: <address E000-FFFF> <old> <new>.
poke() {
    local n=$(($1 - 0xE000 + 1))
    [ "$(sed -n "${n}p" inferno_prog2.mem)" = "$2" ] || { echo "error: ROM $1" >&2; exit 1; }
    sed -i "${n}s/.*/$3/" inferno_prog2.mem
}
if [ "${FAST:-0}" = 1 ]; then
    poke 0xF08C 2e 00    # BRA to the RAM test -> next instruction
    poke 0xF098 bd 12    # JSR to the ROM test and branch on a fault -> NOP
    poke 0xF099 f5 12
    poke 0xF09A c7 12
    poke 0xF09B 25 12
    poke 0xF09C 15 12
    GEN_RAM=gen_ram_zero.vhd
    sed 's/^\([[:space:]]*signal ram *: *[a-zA-Z_]*\) *;/\1 := (others => (others => '"'0'"'));/' \
        "$R/gen_ram.vhd" > "$GEN_RAM"
    ! cmp -s "$R/gen_ram.vhd" "$GEN_RAM" || { echo "error: gen_ram edit" >&2; exit 1; }
fi
# Download image.
for p in bank_b bank_c bank_d graph1 graph2 graph3 sound prog2 decoder; do
    cat "inferno_$p.mem"
done > image.mem
[ "$(wc -l < image.mem)" = 139776 ] || { echo "error: image length" >&2; exit 1; }
for f in williams2 inferno_sound_board; do
    sed 's/: work\.dpram/: entity work.dpram/' "$R/$f.vhd" > "ref_$f.vhd"
done
# Vertical window and sync of the copy (PORTING_SPEC.md section 3 D).
sed -i -e 's/elsif vcnt = 262 then vblank/elsif vcnt = 264 then vblank/' \
    -e 's/if vcnt = 502 then$/if vcnt = 506 then/' ref_williams2.vhd
[ "$(grep -cE 'vcnt = (504|264|506) then' ref_williams2.vhd)" = 3 ] ||
    { echo "error: vertical timing edit" >&2; exit 1; }
sed '/addr_b))) *<= *d_b;/d' "$R/dpram.vhd" > ref_dpram.vhd
! cmp -s "$R/dpram.vhd" ref_dpram.vhd || { echo "error: dpram edit" >&2; exit 1; }
"$bin/xvhdl" -work ref "$GEN_RAM" "$R"/{inferno_cmos_ram,pia6821}.vhd ref_dpram.vhd \
    "$R"/{cpu09l_128,cpu68_2}.vhd > xvhdl_ref.out
"$bin/xvhdl" -2008 -work ref ref_inferno_sound_board.vhd ref_williams2.vhd \
    >> xvhdl_ref.out
"$bin/xvlog" "$S"/imports/basys3_common/{rom_mem,rom_lut}.v > xvlog.out
"$bin/xvhdl" "$GEN_RAM" "$R"/{inferno_cmos_ram,pia6821}.vhd \
    "$S"/new/{cpu09l_128,cpu68_2,pia6821_ce}_vivado.vhd \
    "$S/new/inferno_sound_board_vivado.vhd" "$S/new/williams2_vivado.vhd" \
    "$HERE/inferno_equiv_tb.vhd" > xvhdl.out
args=()
for g in "$@"; do args+=(-generic_top "$g"); done
"$bin/xelab" -debug off -timescale 1ns/1ps -L xpm -L ref ${args[@]+"${args[@]}"} \
    inferno_equiv_tb -s inferno_equiv_tb > xelab.out
"$bin/xsim" inferno_equiv_tb -R > xsim.out
grep -E '^(diff|frame|RESULT)' xsim.out
