# Write the functional simulation netlist of a synthesis checkpoint (dev only).
# Usage: vivado -mode batch -source funcsim_netlist.tcl -tclargs <checkpoint.dcp> <out.v>
lassign $argv dcp out
open_checkpoint $dcp
write_verilog -mode funcsim -force $out
