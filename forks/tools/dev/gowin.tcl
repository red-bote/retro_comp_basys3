# Gowin batch build (synthesis, place and route, bitstream) of a Gowin project; run by
# gowin.sh with gw_sh. The project file comes from the environment (GPRJ).

if { ![info exists ::env(GPRJ)] } {
    puts "ERROR: GPRJ not set (path to the .gprj)"
    exit 2
}
open_project $::env(GPRJ)
run all
