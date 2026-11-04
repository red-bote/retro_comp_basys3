# Generate the clk_wiz_0 MMCM (100 MHz in, one or two outputs) in a scratch project
# (SPEC.md section 3, step 7.4). project.sh copies clk_wiz_0.v and
# clk_wiz_0_clk_wiz.v from <work_dir>/clk_wiz_0/ into the project.
#
# Usage: vivado -mode batch -source clk_wiz.tcl -tclargs <work_dir> <part> <out_mhz>
#            [<out2_mhz> <divclk_divide> <clkfbout_mult> <clkout0_divide> <clkout1_divide>]
# One output: the Clocking Wizard chooses the MMCM settings. Two outputs (machine.conf
# CLK2_MHZ, MMCM_D, MMCM_M, MMCM_O0, MMCM_O1): the given settings are used, so both
# outputs come from one VCO in an exact ratio (e.g. a video clock locked to the system
# clock). The settings are checked against the requested frequencies.

set n [llength $argv]
if { $n != 3 && $n != 8 } {
    puts "ERROR: usage: -tclargs <work_dir> <part> <out_mhz>\
        \[<out2_mhz> <divclk_divide> <clkfbout_mult> <clkout0_divide> <clkout1_divide>\]"
    exit 2
}
lassign $argv work_dir part out_mhz out2_mhz div mult o0 o1

create_project clk_wiz_gen $work_dir -part $part -force
create_ip -name clk_wiz -vendor xilinx.com -library ip -version 6.0 \
    -module_name clk_wiz_0 -dir $work_dir
set cfg [list \
    CONFIG.PRIMITIVE {MMCM} \
    CONFIG.PRIM_SOURCE {Single_ended_clock_capable_pin} \
    CONFIG.CLKIN1_JITTER_PS {50.0} \
    CONFIG.CLKOUT1_USED {true} \
    CONFIG.CLKOUT1_REQUESTED_OUT_FREQ $out_mhz \
    CONFIG.USE_PHASE_ALIGNMENT {true} \
]
if { $n == 8 } {
    set vco [expr {100.0 * $mult / $div}]
    if { $vco < 600.0 || $vco > 1200.0 } {
        puts "ERROR: VCO $vco MHz outside 600-1200 MHz"
        exit 1
    }
    foreach {req o} [list $out_mhz $o0 $out2_mhz $o1] {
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
}
set_property -dict $cfg [get_ips clk_wiz_0]
if { $n == 8 } {
    foreach {key want} [list MMCM_DIVCLK_DIVIDE $div MMCM_CLKFBOUT_MULT_F $mult \
                            MMCM_CLKOUT0_DIVIDE_F $o0 MMCM_CLKOUT1_DIVIDE $o1] {
        set got [get_property CONFIG.$key [get_ips clk_wiz_0]]
        if { $got != $want } {
            puts "ERROR: clk_wiz $key = $got, expected $want"
            exit 1
        }
    }
}
generate_target all [get_ips clk_wiz_0]
close_project
