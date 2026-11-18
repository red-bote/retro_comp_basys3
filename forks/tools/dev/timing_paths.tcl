# Report the setup and hold paths between two clocks of a routed checkpoint (forks/SPEC.md
# section 4). Run from /tmp. Nothing is written next to the checkpoint.
#   vivado -mode batch -source timing_paths.tcl -tclargs <dcp> <from clock> <to clock> <report> [<paths>]
# <paths>: number of paths per check (default 50), one path per endpoint.

if { [llength $argv] < 4 || [llength $argv] > 5 } {
    puts "ERROR: usage: -tclargs <dcp> <from clock> <to clock> <report> \[<paths>\]"
    exit 2
}
lassign $argv dcp from to report paths
if { $paths eq "" } {
    set paths 50
}

open_checkpoint $dcp
set fc [get_clocks $from]
set tc [get_clocks $to]
report_timing -from $fc -to $tc -delay_type min -max_paths $paths -nworst 1 \
    -unique_pins -sort_by slack -file $report
report_timing -from $fc -to $tc -delay_type max -max_paths $paths -nworst 1 \
    -unique_pins -sort_by slack -file $report -append
puts "timing_paths: report in $report"
close_design
