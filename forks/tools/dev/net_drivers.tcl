# Driver cells of nets in a checkpoint (run from /tmp), e.g. to find a net that
# synthesis tied to a constant:
#   vivado -mode batch -source net_drivers.tcl -tclargs <dcp> <pattern> ...
# A pattern names nets (get_nets -hier -filter NAME=~), or with the prefix pin: the
# pins whose nets to show (get_pins -hier -filter NAME=~). Prints each net with the
# leaf driver pins and their REF_NAMEs (through the hierarchy).

if { [llength $argv] < 2 } {
    puts "ERROR: usage: -tclargs <dcp> <pattern> ..."
    exit 2
}
open_checkpoint [lindex $argv 0]
foreach pat [lrange $argv 1 end] {
    if { [string match "pin:*" $pat] } {
        set pins [get_pins -hier -quiet -filter "NAME =~ [string range $pat 4 end]"]
        set nets {}
        foreach p $pins {
            lappend nets [get_nets -quiet -of_objects $p]
        }
    } else {
        set nets [get_nets -hier -quiet -filter "NAME =~ $pat"]
    }
    if { [llength $nets] == 0 } {
        puts "NET $pat: no match"
    }
    foreach n $nets {
        set drv [get_pins -quiet -leaf -of_objects $n -filter {DIRECTION == OUT}]
        set refs {}
        foreach p $drv {
            lappend refs "[get_property REF_NAME [get_cells -of_objects $p]] $p"
        }
        puts "NET $n: [join $refs {, }]"
    }
}
close_design
