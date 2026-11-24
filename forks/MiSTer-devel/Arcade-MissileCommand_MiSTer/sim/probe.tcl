# xsim batch script (dev only): print signal values at a list of times. Needs an xelab
# snapshot with -debug all.
#   PROBE_TIMES    space-separated absolute times in ns, ascending (default 1000)
#   PROBE_SIGNALS  space-separated hierarchical signal paths, e.g. /missile_basys3_tb/vsync
# Usage: PROBE_TIMES="1000 20000" PROBE_SIGNALS="..." xsim <snapshot> -tclbatch probe.tcl
set times {1000}
set signals {}
if {[info exists ::env(PROBE_TIMES)]} {
    set times $::env(PROBE_TIMES)
}
if {[info exists ::env(PROBE_SIGNALS)]} {
    set signals $::env(PROBE_SIGNALS)
}
set now 0
foreach t $times {
    run [expr {$t - $now}] ns
    set now $t
    foreach s $signals {
        puts "PROBE $t ns $s = [get_value -radix hex $s]"
    }
    flush stdout
}
quit
