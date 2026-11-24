# xsim batch script (dev only): run to PTRACE_AT (environment, default 0 ns), then
# trace the executed processes for 1 ns, to locate a zero-delay oscillation. Needs an
# xelab snapshot with -debug all.
# Usage: PTRACE_AT="2695 us" xsim <snapshot> -tclbatch ptrace.tcl > ptrace.out
set at "0 ns"
if {[info exists ::env(PTRACE_AT)]} {
    set at $::env(PTRACE_AT)
}
run {*}$at
ptrace on
run 1 ns
quit
