// Test bench of the Basys 3 top level missile_basys3 (dev only, not part of the fork),
// for the functional simulation netlist of a synthesis checkpoint (funcsim_netlist.tcl)
// or the RTL. 100 MHz clock, all switches and buttons released, PS/2 and JXADC pulled
// up. Samples the VGA output every 50 ns (20 MHz, 31 kHz mode) and writes per frame
// (vsync falling edge) to +TRACE (default trace.txt):
//   F <frame> <lit samples> <hash>
// +PPM_EVERY=<n> writes every n-th frame as vga_<n>.ppm (640 x 528, 4 bits per colour).
// +FRAMES=<n> frames (default 120).
//
// Run: sim/run_top.sh <netlist.v> <work dir> [<plusarg> ...]
`timescale 1 ps / 1 ps

module missile_basys3_tb;

    reg clk = 1'b0;
    wire [3:0] vga_r, vga_g, vga_b;
    wire hsync, vsync;
    wire ps2_clk, ps2_dat;
    wire [3:0] ja;
    wire [15:0] led;

    pullup (ps2_clk);
    pullup (ps2_dat);

    always #5000 clk = ~clk; // 100 MHz

    missile_basys3 dut (
        .clk(clk),
        .btnC(1'b0),
        .btnU(1'b0),
        .btnD(1'b0),
        .btnL(1'b0),
        .btnR(1'b0),
        .sw(16'h0000),
        .vga_r(vga_r),
        .vga_g(vga_g),
        .vga_b(vga_b),
        .hsync(hsync),
        .vsync(vsync),
        .ps2_clk(ps2_clk),
        .ps2_dat(ps2_dat),
        .JA(ja),
        .JXADC(5'b11111),
        .led(led)
    );

    integer frames, ppm_every, fd, ppm, i;
    integer frame = 0, x = 0, y = 0, div = 0, lit = 0;
    reg [31:0] hash = 0;
    reg hs_last = 1'b1, vs_last = 1'b1;
    reg [11:0] pix [0:640*528-1];
    reg [8*64-1:0] trace, name;

    initial begin
        if (!$value$plusargs("FRAMES=%d", frames)) frames = 120;
        if (!$value$plusargs("PPM_EVERY=%d", ppm_every)) ppm_every = 0;
        if (!$value$plusargs("TRACE=%s", trace)) trace = "trace.txt";
        fd = $fopen(trace, "w");
        for (i = 0; i < 640 * 528; i = i + 1)
            pix[i] = 12'h000;
`ifdef RTL
        // RTL only (define RTL, with pokey_noise_filter_sim.v): POKEY keyboard scanner
        // xsim workaround, as missile_tb.sv.
        force dut.u_missile.pokey.gen_normal_scan.pokey_keyboard_scanner1.my_key = 1'b0;
        force dut.u_missile.pokey.keyboard_response = 2'b11;
        // Registers without reset or initial value: 0, as in the FPGA (as missile_tb.sv).
        dut.u_missile.sync_circuit.hcnt = 0;
        dut.u_missile.sync_circuit.vcnt = 0;
        dut.u_missile.sync_circuit.h_sync = 0;
        dut.u_missile.sync_circuit.v_sync = 0;
        dut.u_missile.sync_circuit.h_blank = 0;
        dut.u_missile.sync_circuit.v_blank = 0;
        dut.u_missile.sync_circuit.s_A7_1 = 0;
        dut.u_missile.sync_circuit.s_A7_2_n = 0;
        dut.u_missile.sync_circuit.s_B8 = 0;
        dut.u_missile.tb_count_v = 0;
        dut.u_missile.tb_count_h = 0;
        for (i = 0; i < 16384; i = i + 1)
            dut.u_missile.ram.mem[i] = 8'h00;
        for (i = 0; i < 8; i = i + 1)
            dut.u_missile.L7.mem[i] = 4'h0;
`endif
    end

    always @(posedge clk) begin
        div = (div == 4) ? 0 : div + 1;
        if (div == 0) begin
            if (x < 640 && y < 528)
                pix[y * 640 + x] = {vga_r, vga_g, vga_b};
            if ({vga_r, vga_g, vga_b} != 12'h000)
                lit = lit + 1;
            hash = hash * 31 + {vga_r, vga_g, vga_b, hsync, vsync};
            x = x + 1;
            if (!hsync && hs_last) begin
                x = 0;
                y = y + 1;
            end
            hs_last = hsync;
            if (!vsync && vs_last) begin
                $fdisplay(fd, "F %0d %0d %08x", frame, lit, hash);
                $fflush(fd);
                if (ppm_every > 0 && frame % ppm_every == 0) begin
                    $sformat(name, "vga_%0d.ppm", frame);
                    ppm = $fopen(name, "w");
                    $fdisplay(ppm, "P3 640 528 15");
                    for (i = 0; i < 640 * 528; i = i + 1)
                        $fdisplay(ppm, "%0d %0d %0d", pix[i][11:8], pix[i][7:4], pix[i][3:0]);
                    $fclose(ppm);
                end
                frame = frame + 1;
                y = 0;
                lit = 0;
                hash = 0;
                if (frame == frames) begin
                    $fclose(fd);
                    $finish;
                end
            end
            vs_last = vsync;
        end
    end

endmodule
