# Generate the clk_wiz_0 MMCM (100 MHz in, one to four outputs) in a scratch project
# (SPEC.md section 3, step 7.4). project.sh copies clk_wiz_0.v and
# clk_wiz_0_clk_wiz.v from <work_dir>/clk_wiz_0/ into the project.
#
# Usage: vivado -mode batch -source clk_wiz.tcl -tclargs <work_dir> <part> <out_mhz>
#            [<out2_mhz> <divclk_divide> <clkfbout_mult> <clkout0_divide> <clkout1_divide>
#             [<out3_mhz> <clkout2_divide> [<out4_mhz> <clkout3_divide>]]]
# One output: the Clocking Wizard chooses the MMCM settings. Two to four outputs
# (machine.conf CLK2_MHZ, MMCM_D, MMCM_M, MMCM_O0, MMCM_O1, optional CLK3_MHZ, MMCM_O2,
# CLK4_MHZ, MMCM_O3): the given settings are used, so all outputs come from one VCO in
# exact ratios (e.g. a video clock locked to the system clock). Only output 1
# (CLKOUT0) takes a fractional divide. The settings are checked against the requested
# frequencies.
# A last argument "safe" (machine.conf CLK_SAFE=1) enables the safe clock startup:
# each output goes through a BUFGCE, enabled a few clocks after LOCKED, so the logic
# sees no clock edges before the MMCM locks.
# The module name comes from the environment CLK_WIZ_MODULE (default clk_wiz_0), so a
# second clock configuration (e.g. a per-set pixel clock) can coexist in the project.

set module [expr {[info exists ::env(CLK_WIZ_MODULE)] ? $::env(CLK_WIZ_MODULE) : "clk_wiz_0"}]
set safe 0
if { [lindex $argv end] eq "safe" } {
    set safe 1
    set argv [lrange $argv 0 end-1]
}
set n [llength $argv]
if { $n != 3 && $n != 8 && $n != 10 && $n != 12 } {
    puts "ERROR: usage: -tclargs <work_dir> <part> <out_mhz>\
        \[<out2_mhz> <divclk_divide> <clkfbout_mult> <clkout0_divide> <clkout1_divide>\
        \[<out3_mhz> <clkout2_divide> \[<out4_mhz> <clkout3_divide>\]\]\]"
    exit 2
}
lassign $argv work_dir part out_mhz out2_mhz div mult o0 o1 out3_mhz o2 out4_mhz o3
# requested frequency and divide per output
set outs [list $out_mhz $o0 $out2_mhz $o1]
if { $n >= 10 } { lappend outs $out3_mhz $o2 }
if { $n == 12 } { lappend outs $out4_mhz $o3 }

create_project clk_wiz_gen_$module $work_dir -part $part -force
create_ip -name clk_wiz -vendor xilinx.com -library ip -version 6.0 \
    -module_name $module -dir $work_dir
set cfg [list \
    CONFIG.PRIMITIVE {MMCM} \
    CONFIG.PRIM_SOURCE {Single_ended_clock_capable_pin} \
    CONFIG.CLKIN1_JITTER_PS {50.0} \
    CONFIG.CLKOUT1_USED {true} \
    CONFIG.CLKOUT1_REQUESTED_OUT_FREQ $out_mhz \
    CONFIG.USE_PHASE_ALIGNMENT {true} \
]
if { $n >= 8 } {
    set vco [expr {100.0 * $mult / $div}]
    if { $vco < 600.0 || $vco > 1200.0 } {
        puts "ERROR: VCO $vco MHz outside 600-1200 MHz"
        exit 1
    }
    foreach {req o} $outs {
        set f [expr {$vco / $o}]
        if { abs($f - $req) > 0.001 } {
            puts "ERROR: VCO $vco / $o = $f MHz, requested $req MHz"
            exit 1
        }
    }
    lappend cfg \
        CONFIG.OVERRIDE_MMCM {true} \
        CONFIG.CLKOUT2_USED {true} \
        CONFIG.CLKOUT2_REQUESTED_OUT_FREQ $out2_mhz \
        CONFIG.MMCM_DIVCLK_DIVIDE $div \
        CONFIG.MMCM_CLKFBOUT_MULT_F $mult \
        CONFIG.MMCM_CLKOUT0_DIVIDE_F $o0 \
        CONFIG.MMCM_CLKOUT1_DIVIDE $o1
    if { $n >= 10 } {
        lappend cfg \
            CONFIG.CLKOUT3_USED {true} \
            CONFIG.CLKOUT3_REQUESTED_OUT_FREQ $out3_mhz \
            CONFIG.MMCM_CLKOUT2_DIVIDE $o2
    }
    if { $n == 12 } {
        lappend cfg \
            CONFIG.CLKOUT4_USED {true} \
            CONFIG.CLKOUT4_REQUESTED_OUT_FREQ $out4_mhz \
            CONFIG.MMCM_CLKOUT3_DIVIDE $o3
    }
}
if { $safe } {
    lappend cfg CONFIG.USE_SAFE_CLOCK_STARTUP {true}
}
set_property -dict $cfg [get_ips $module]
if { $safe &&
     [get_property CONFIG.USE_SAFE_CLOCK_STARTUP [get_ips $module]] ne "true" } {
    puts "ERROR: clk_wiz USE_SAFE_CLOCK_STARTUP not set"
    exit 1
}
if { $n >= 8 } {
    set want_cfg [list MMCM_DIVCLK_DIVIDE $div MMCM_CLKFBOUT_MULT_F $mult \
                      MMCM_CLKOUT0_DIVIDE_F $o0 MMCM_CLKOUT1_DIVIDE $o1]
    if { $n >= 10 } { lappend want_cfg MMCM_CLKOUT2_DIVIDE $o2 }
    if { $n == 12 } { lappend want_cfg MMCM_CLKOUT3_DIVIDE $o3 }
    foreach {key want} $want_cfg {
        set got [get_property CONFIG.$key [get_ips $module]]
        if { $got != $want } {
            puts "ERROR: clk_wiz $key = $got, expected $want"
            exit 1
        }
    }
}
generate_target all [get_ips $module]
close_project
