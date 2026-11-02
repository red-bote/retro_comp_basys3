# Synthesis only (synth_1) of a Basys 3 project copy, for build-time comparisons
# (forks/SPEC.md section 5). Run from /tmp on a copy, never on the fork itself:
#   vivado -mode batch -source synth.tcl -tclargs <xpr>
# The .xpr Path placeholder is replaced in place and not restored (copy only).

if { [llength $argv] != 1 } {
    puts "ERROR: usage: -tclargs <xpr>"
    exit 2
}
set xpr [file normalize [lindex $argv 0]]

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
reset_run synth_1
set t0 [clock seconds]
launch_runs synth_1 -jobs 4
wait_on_run synth_1
puts "synth_1 PROGRESS [get_property PROGRESS [get_runs synth_1]], wall [expr {[clock seconds] - $t0}] s"
close_project
