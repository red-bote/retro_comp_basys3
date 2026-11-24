# xsim batch script (dev only): run in steps of STEP_TIME (environment, default 100 us)
# and print the simulation time after each step, to find where time stops advancing.
# Usage: STEP_TIME="100 us" STEP_COUNT=50 xsim <snapshot> -tclbatch step_time.tcl
set step "100 us"
set count 50
if {[info exists ::env(STEP_TIME)]} {
    set step $::env(STEP_TIME)
}
if {[info exists ::env(STEP_COUNT)]} {
    set count $::env(STEP_COUNT)
}
for {set i 0} {$i < $count} {incr i} {
    run {*}$step
    puts "STEP $i [current_time]"
    flush stdout
}
quit
