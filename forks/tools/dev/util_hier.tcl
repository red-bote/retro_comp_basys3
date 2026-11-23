# Hierarchical utilization of a checkpoint (run from /tmp), e.g. to find logic that
# synthesis removed:
#   vivado -mode batch -source util_hier.tcl -tclargs <dcp> <out.txt> [<depth>]
# Writes report_utilization -hierarchical, to <depth> levels (default 4).

if { [llength $argv] < 2 } {
    puts "ERROR: usage: -tclargs <dcp> <out.txt> \[<depth>\]"
    exit 2
}
lassign $argv dcp out depth
if { $depth eq "" } {
    set depth 4
}
open_checkpoint $dcp
report_utilization -hierarchical -hierarchical_depth $depth -file $out
close_design
