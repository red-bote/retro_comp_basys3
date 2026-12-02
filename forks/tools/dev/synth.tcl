# Synthesis only (synth_1) of a Basys 3 project copy, for build-time comparisons
# (forks/SPEC.md section 5). Run from /tmp on a copy, never on the fork itself:
#   vivado -mode batch -source synth.tcl -tclargs <xpr> [<threads>] [<option> ...]
# The .xpr Path placeholder is replaced in place and not restored (copy only).
# <threads>: synthesis in this Vivado process (no synth_1 run process) with
# general.maxThreads <threads>, then a utilization report. For a host that a full
# parallel build overloads; runs under a memory cap stay in one process tree.
# <option> (with <threads>, synthesis in this process), for experiments:
#   flatten=<rebuilt|full|none>  synth_design -flatten_hierarchy
#   top=<entity>                 another top, e.g. the core alone
#   generic=<NAME=value>         a top-level generic (repeatable)
#   ooc                          out-of-context mode (no I/O buffers)
#   opt                          opt_design after synthesis (e.g. Opt 31-430 checks)
#   dcp=<file>                   write a checkpoint at the end (net_drivers.tcl)

if { [llength $argv] < 1 } {
    puts "ERROR: usage: -tclargs <xpr> \[<threads>\] \[<option> ...\]"
    exit 2
}
set xpr [file normalize [lindex $argv 0]]
set threads [lindex $argv 1]
set opts {}
set top ""
set opt 0
set dcp ""
foreach o [lrange $argv 2 end] {
    if { [regexp {^flatten=(.+)$} $o -> v] } {
        lappend opts -flatten_hierarchy $v
    } elseif { [regexp {^top=(.+)$} $o -> v] } {
        set top $v
    } elseif { [regexp {^generic=(.+)$} $o -> v] } {
        lappend opts -generic $v
    } elseif { $o eq "ooc" } {
        lappend opts -mode out_of_context
    } elseif { $o eq "opt" } {
        set opt 1
    } elseif { [regexp {^dcp=(.+)$} $o -> v] } {
        set dcp [file normalize $v]
    } else {
        puts "ERROR: unknown option $o"
        exit 2
    }
}
if { [llength $opts] > 0 || $top ne "" || $opt || $dcp ne "" } {
    if { $threads eq "" } {
        puts "ERROR: options need <threads>"
        exit 2
    }
}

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
    # synth_design -top changes the project's top: restored below.
    set fileset_top [get_property top [current_fileset]]
    if { $top eq "" } {
        set top $fileset_top
    }
    synth_design -top $top -part [get_property part [current_project]] {*}$opts
    set_property top $fileset_top [current_fileset]
    report_utilization -file [file dirname $xpr]/synth_utilization.rpt
    puts "synth_design done, wall [expr {[clock seconds] - $t0}] s"
    if { $opt } {
        opt_design
        puts "opt_design done, wall [expr {[clock seconds] - $t0}] s"
    }
    if { $dcp ne "" } {
        write_checkpoint -force $dcp
    }
} else {
    reset_run synth_1
    launch_runs synth_1 -jobs 4
    wait_on_run synth_1
    puts "synth_1 PROGRESS [get_property PROGRESS [get_runs synth_1]], wall [expr {[clock seconds] - $t0}] s"
}
close_project
