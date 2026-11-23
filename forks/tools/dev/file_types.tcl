# Report the Vivado file type of source files, in a scratch project (run from /tmp):
#   vivado -mode batch -source file_types.tcl -tclargs <proj_dir> <part> <file> ...
#     [-2008 <file> ...] [-define <NAME=value> ...]
# Files after -2008 are set to FILE_TYPE "VHDL 2008". Values after -define are set as
# the Verilog defines of sources_1 (verilog_define). The project in <proj_dir> stays on
# disk, so its .xpr shows how the file types and defines are recorded.

if { [llength $argv] < 3 } {
    puts "ERROR: usage: -tclargs <proj_dir> <part> <file> ... \[-2008 <file> ...\]\
          \[-define <NAME=value> ...\]"
    exit 2
}
set proj_dir [lindex $argv 0]
set part [lindex $argv 1]
set files {}
set files_2008 {}
set defines {}
set target files
foreach a [lrange $argv 2 end] {
    if { $a eq "-2008" } {
        set target files_2008
    } elseif { $a eq "-define" } {
        set target defines
    } elseif { $target eq "defines" } {
        lappend defines $a
    } else {
        lappend $target [file normalize $a]
    }
}

create_project file_types $proj_dir -part $part -force
add_files -norecurse [concat $files $files_2008]
foreach f $files_2008 {
    set_property FILE_TYPE {VHDL 2008} [get_files $f]
}
foreach f [concat $files $files_2008] {
    puts "FILE_TYPE [get_property FILE_TYPE [get_files $f]]: $f"
}
if { [llength $defines] > 0 } {
    set_property verilog_define $defines [get_filesets sources_1]
    puts "verilog_define: [get_property verilog_define [get_filesets sources_1]]"
}
close_project
