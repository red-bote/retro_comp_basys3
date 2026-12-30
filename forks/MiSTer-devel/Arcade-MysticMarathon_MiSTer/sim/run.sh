#!/bin/bash
# Equivalence simulation of the Mystic Marathon Basys 3 copies (dev only, PORTING_SPEC.md
# section 3a): mysticm_equiv_tb.vhd with the upstream core (pinned archive, library ref)
# and the copies of the fork (library work). Bench edits of the upstream core: the entity
# keyword in the dpram instances, no port B write in dpram (unused, a second driver of the
# memory signal gives undefined contents in simulation), vertical timing of the copy.
#   fork      fork tree (make roms and make project done)
#   work dir  new or empty directory for the xsim outputs
#   generics  FRAMES=<n> COIN=<frame> PICT=<frame>
#   FAST=1    both cores: power-on delay, RAM test and ROM test skipped (changed bytes in
#             the ROM copies of the work dir), RAMs start at zero. The tests take hundreds
#             of frames, without picture and sound.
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
S="$FORK/basys3/mysticm_basys3.srcs/sources_1"
mkdir -p "$WORK"
cd "$WORK"
unzip -q -o "$ZIP" "$ZIP_ROOT/rtl/*" -d ref
R=ref/$ZIP_ROOT/rtl
cp "$FORK"/basys3/roms/*.mem .
GEN_RAM="$R/gen_ram.vhd"
# Replaces one byte of the program ROM: <address E000-FFFF> <old> <new>.
poke() {
    local n=$(($1 - 0xE000 + 1))
    [ "$(sed -n "${n}p" mysticm_prog2.mem)" = "$2" ] || { echo "error: ROM $1" >&2; exit 1; }
    sed -i "${n}s/.*/$3/" mysticm_prog2.mem
}
if [ "${FAST:-0}" = 1 ]; then
    poke 0xF033 40 00    # delay count 4000 -> 0010
    poke 0xF034 00 10
    poke 0xF047 54 00    # BRA to the RAM test -> next instruction
    poke 0xF05D 7e 12    # JMP to the ROM test -> NOP
    poke 0xF05E f2 12
    poke 0xF05F fe 12
    GEN_RAM=gen_ram_zero.vhd
    sed 's/^\([[:space:]]*signal ram *: *[a-zA-Z_]*\) *;/\1 := (others => (others => '"'0'"'));/' \
        "$R/gen_ram.vhd" > "$GEN_RAM"
    ! cmp -s "$R/gen_ram.vhd" "$GEN_RAM" || { echo "error: gen_ram edit" >&2; exit 1; }
fi
# Download image, zero in the unused areas. The upper 8 KB of bank a repeat bank_a_hi.
part() {
    cat "mysticm_$1.mem"
}
{
    part graph3
    part sound
    part graph1
    part graph2
    part bank_a_lo
    part bank_a_hi
    part bank_a_hi
    part bank_b
    part bank_c
    part bank_d
    part prog2
    part decoder
} > image.mem
[ "$(wc -l < image.mem)" = 172544 ] || { echo "error: image length" >&2; exit 1; }
for f in williams2 mystic_marathon_sound_board; do
    sed 's/: work\.dpram/: entity work.dpram/' "$R/$f.vhd" > "ref_$f.vhd"
done
# Vertical window and sync of the copy (PORTING_SPEC.md section 3b).
sed -i -e 's/if    vcnt = 502 then vblank/if    vcnt = 504 then vblank/' \
    -e 's/elsif vcnt = 260 then vblank/elsif vcnt = 264 then vblank/' \
    -e 's/if vcnt = 502 then$/if vcnt = 506 then/' ref_williams2.vhd
[ "$(grep -cE 'vcnt = (504|264|506) then' ref_williams2.vhd)" = 3 ] ||
    { echo "error: vertical timing edit" >&2; exit 1; }
sed '/addr_b))) *<= *d_b;/d' "$R/dpram.vhd" > ref_dpram.vhd
! cmp -s "$R/dpram.vhd" ref_dpram.vhd || { echo "error: dpram edit" >&2; exit 1; }
"$bin/xvhdl" -work ref "$GEN_RAM" "$R"/{mystic_marathon_cmos_ram,pia6821}.vhd ref_dpram.vhd \
    "$R"/{cpu09l_128,cpu68_2}.vhd > xvhdl_ref.out
"$bin/xvhdl" -2008 -work ref ref_mystic_marathon_sound_board.vhd ref_williams2.vhd \
    >> xvhdl_ref.out
"$bin/xvlog" "$S"/imports/basys3_common/{rom_mem,rom_lut}.v > xvlog.out
"$bin/xvhdl" "$GEN_RAM" "$R"/{mystic_marathon_cmos_ram,pia6821}.vhd \
    "$S"/new/{cpu09l_128,cpu68_2,pia6821_ce}_vivado.vhd \
    "$S/new/mystic_marathon_sound_board_vivado.vhd" "$S/new/williams2_vivado.vhd" \
    "$HERE/mysticm_equiv_tb.vhd" > xvhdl.out
args=()
for g in "$@"; do args+=(-generic_top "$g"); done
"$bin/xelab" -debug off -timescale 1ns/1ps -L xpm -L ref ${args[@]+"${args[@]}"} \
    mysticm_equiv_tb -s mysticm_equiv_tb > xelab.out
"$bin/xsim" mysticm_equiv_tb -R > xsim.out
grep -E '^(diff|frame|RESULT)' xsim.out
