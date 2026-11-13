# Synthesis only (synth_1) of a Basys 3 project copy, for build-time comparisons
# (forks/SPEC.md section 5). Run from /tmp on a copy, never on the fork itself:
#   vivado -mode batch -source synth.tcl -tclargs <xpr> [<threads>]
# The .xpr Path placeholder is replaced in place and not restored (copy only).
# <threads>: synthesis in this Vivado process (no synth_1 run process) with
# general.maxThreads <threads>, then a utilization report. For a host that a full
# parallel build overloads; runs under a memory cap stay in one process tree.

if { [llength $argv] < 1 || [llength $argv] > 2 } {
    puts "ERROR: usage: -tclargs <xpr> \[<threads>\]"
    exit 2
}
set xpr [file normalize [lindex $argv 0]]
set threads [lindex $argv 1]

set fh [open $xpr r]
fconfigure $fh -translation lf
set text [read $fh]
close $fh
if { ![regsub {(<Project [^>]*Path=")[^"]*"} $text "\\1[string map {& \\&} $xpr]\"" text] } {
    puts "ERROR: no Project Path attribute in $xpr"
    exit 2
}
set fh [open $xpr w]
fconfigure $fh -translation lf
puts -nonewline $fh $text
close $fh

open_project $xpr
set t0 [clock seconds]
if { $threads ne "" } {
    set_param general.maxThreads $threads
    synth_design -top [get_property top [current_fileset]] -part [get_property part [current_project]]
    report_utilization -file [file dirname $xpr]/synth_utilization.rpt
    puts "synth_design done, wall [expr {[clock seconds] - $t0}] s"
} else {
    reset_run synth_1
    launch_runs synth_1 -jobs 4
    wait_on_run synth_1
    puts "synth_1 PROGRESS [get_property PROGRESS [get_runs synth_1]], wall [expr {[clock seconds] - $t0}] s"
}
close_project
