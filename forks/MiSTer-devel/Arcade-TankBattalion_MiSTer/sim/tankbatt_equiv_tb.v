//-------------------------------------------------------------------------------
// Equivalence bench of the clock-enable copy (dev only, PORTING_SPEC.md section 3a): the
// upstream core (ref_Tankb_fpga, written by run.sh) and the copy of the fork, same ROM files
// and inputs, compared at each clock without offset: RGB, syncs, blanks, CPU bus, sound.
//   FRAMES=<n>  COIN=<frame>  WRITE=<frame>  (frame_<n>.txt, one hex digit BGR per pixel)
//-------------------------------------------------------------------------------
`timescale 1ns/1ps
module tankbatt_equiv_tb;

reg clk = 0, reset_n = 0;
always #27.1 clk = ~clk;

integer frames = 10, coin = 100000, wfr = -1, frame = 0, f = 0, lit = 0;
integer vdiff = 0, cdiff = 0, adiff = 0, n = 0, wr = 0, spr = 0;
integer smin = 32767, smax = -32768;
reg [9:0] ctl = 0;
wire [1:0] r, g, b, hs, vs, hb, vb;
wire signed [15:0] a0, a1;

`define P(i, a) .CLK_18M(clk), .RED(r[i]), .GREEN(g[i]), .BLUE(b[i]), .H_SYNC(hs[i]), \
    .V_SYNC(vs[i]), .H_BLANK(hb[i]), .V_BLANK(vb[i]), .RESET_n(reset_n), \
    .CONTROLS(~ctl), .DIP(8'h8F), .audio_l(a), .audio_r()

Tankb_fpga dut (`P(1, a1));
ref_Tankb_fpga refc (`P(0, a0), .dn_addr(14'd0), .dn_wr(1'b0), .dn_data(8'd0));

initial begin
    if (!$value$plusargs("FRAMES=%d", frames)) frames = 10;
    if (!$value$plusargs("COIN=%d", coin)) coin = 100000;
    if (!$value$plusargs("WRITE=%d", wfr)) wfr = -1;
    $readmemh("tankbatt_1a.mem", refc.icA1.rom);
    $readmemh("tankbatt_1b.mem", refc.icB1.rom);
    $readmemh("tankbatt_1c.mem", refc.icC1.rom);
    $readmemh("tankbatt_1d.mem", refc.icD1.rom);
    $readmemh("tankbatt_2k.mem", refc.icK2.rom);
    $readmemh("tankbatt_l3.mem", refc.icL3.rom);
    #10000 @(negedge clk) reset_n = 1;
end

reg vb_d = 1;
reg [255:0] name;
wire [6:0] v0 = {r[0], g[0], b[0], hs[0], vs[0], hb[0], vb[0]};
wire [6:0] v1 = {r[1], g[1], b[1], hs[1], vs[1], hb[1], vb[1]};
wire [24:0] c0 = {refc.A, refc.cpudata_out, refc.r_w};
wire [24:0] c1 = {dut.A, dut.cpudata_out, dut.r_w};
always @(negedge clk) if (reset_n) begin
    n = n + 1;
    if (v0 !== v1) begin
        vdiff = vdiff + 1;
        if (vdiff < 4) $display("diff video %0d clock %0d ref %b dut %b", frame, n, v0, v1);
    end
    if (c0 !== c1) begin
        cdiff = cdiff + 1;
        if (cdiff < 4) $display("diff CPU %0d clock %0d ref %h dut %h", frame, n, c0, c1);
    end
    if (a0 !== a1) begin
        adiff = adiff + 1;
        if (adiff < 4) $display("diff sound %0d clock %0d ref %0d dut %0d", frame, n, a0, a1);
    end
    if (!dut.r_w) wr = wr + 1;
    if (!dut.E3_q) spr = spr + 1;
    if (a1 < smin) smin = a1;
    if (a1 > smax) smax = a1;
    if (dut.ce_6m && !hb[1] && !vb[1]) begin
        if (r[1] | g[1] | b[1]) lit = lit + 1;
        if (frame == wfr) $fwrite(f, "%h", {b[1], g[1], r[1]});
    end
    if (dut.ce_6m && dut.ce_h8 && !dut.H256star && dut.H256 && frame == wfr && !vb[1])
        $fwrite(f, "\n");
    vb_d <= vb[1];
    if (!vb_d && vb[1]) begin
        $display("frame %0d lit %0d writes %0d sprite %0d sound %0d..%0d diffs %0d %0d %0d",
                 frame, lit, wr, spr, smin, smax, vdiff, cdiff, adiff);
        $fflush;
        if (frame == wfr) $fclose(f);
        frame = frame + 1;
        if (frame == wfr) begin
            $sformat(name, "frame_%0d.txt", frame);
            f = $fopen(name, "w");
        end
        lit = 0; wr = 0; spr = 0; smin = 32767; smax = -32768;
        ctl[7] <= frame >= coin && frame < coin + 6;
        ctl[5] <= frame >= coin + 20 && frame < coin + 26;
        ctl[4] <= frame >= coin + 60 && frame[3];
        ctl[3:0] <= frame >= coin + 60 ? 4'b0001 << frame[6:5] : 4'd0;
        if (frame == frames) begin
            $display("RESULT %0d frames, diffs video %0d CPU %0d sound %0d", frame, vdiff,
                     cdiff, adiff);
            $finish;
        end
    end
end

endmodule
