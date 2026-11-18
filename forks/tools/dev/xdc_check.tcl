# Check constraints against a routed checkpoint without a build (forks/SPEC.md section 4):
# opens <dcp>, reads <xdc> (e.g. new generated clocks), writes check_timing and the
# timing summary to <report>. Run from /tmp. Nothing is written next to the checkpoint.
#   vivado -mode batch -source xdc_check.tcl -tclargs <dcp> <xdc> <report>

if { [llength $argv] != 3 } {
    puts "ERROR: usage: -tclargs <dcp> <xdc> <report>"
    exit 2
}
lassign $argv dcp xdc report

open_checkpoint $dcp
read_xdc $xdc
check_timing -verbose -file $report
report_timing_summary -max_paths 10 -file $report -append
puts "xdc_check: report in $report"
close_design
