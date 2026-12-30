//-------------------------------------------------------------------------------
// Equivalence bench of the clock-enable rewrite (dev only, PORTING_SPEC.md section 3a):
// the upstream core (ref_performan_fpga, by run.sh) and the copies of the fork, same ROM
// files and inputs. The rewrite's pixel side is one 32 MHz clock later. Compared at each
// 32 MHz clock: RGB, syncs, blanks (offset 1); both CPU buses at their clock edge;
// the sound outputs when stable. The last two numbers of a frame line are the
// sound CPU and the sound outputs (different/compared); the first sound CPU
// sample (reset) differs.
// Lit and sprite pixels: a comparison of empty pictures has no meaning.
// Undefined reference sound (no start value upstream) is not compared.
//   FRAMES=<n> FIRST=<n> EVERY=<n>  frames to run, frames to write (frame_<n>.txt)
//   COIN=<frame>                    coin for 6 frames, start 1 30 frames later
//   MOVE=1                          joystick and buttons from 60 frames after the coin
//   FLIP=1  LINE=<n>                picture flip, line length input DEBUG3 (default 2)
// `define NOREF: the rewrite only.
//-------------------------------------------------------------------------------
`timescale 1ns/1ps
module performan_equiv_tb;

reg clk32 = 0, clk8 = 0, clk4 = 0;
integer k = 0;
// edges of the three clocks in one time step, before any register update, as registers on
// MMCM clocks
always begin
    #15.625;
    clk32 = 1;
    clk8 = (k % 4) < 2;
    clk4 = (k % 8) < 4;
    k = k + 1;
    #15.625;
    clk32 = 0;
end

reg reset_n = 0;
integer frames = 10, first = 0, every = 1, coin = 100000, move = 0, flip = 0, line = 2;
integer frame = 0, f = 0, vdiff = 0, cdiff = 0, adiff = 0, sdiff = 0, sn = 0, px = 0;
integer vfirst = -1;
integer rd = 0;
integer smin = 1023, smax = 0, lit = 0, spr = 0;
reg [8:0] controls = 0;

`define PORTS(n) \
    .clkm_master(clk32), .pcb(8'd4), .DEBUG1(8'd0), .DEBUG2(8'd3), .DEBUG3(line[7:0]), \
    .DEBUG4(8'd0), .DEBUG5(8'd0), .DEBUG6(8'd4), .RED(r[n]), .GREEN(g[n]), .BLUE(b[n]), \
    .core_pix_clk(pc[n]), .H_SYNC(hs[n]), .V_SYNC(vs[n]), .H_BLANK(hb[n]), \
    .V_BLANK(vb[n]), .RESET_n(reset_n), .flip(flip != 0), .pause(1'b0), \
    .CONTROLS(~controls), .DIP1(8'hFF), .DIP2(8'hFF), .dn_addr(25'd0), .dn_wr(1'b0), \
    .dn_data(8'd0), .audio_l(al[n]), .audio_r(ar[n]), .hs_address(16'd0), \
    .hs_data_out(), .hs_data_in(8'd0), .hs_write(1'b0)

wire [3:0] r [0:1], g [0:1], b [0:1];
wire [1:0] pc, hs, vs, hb, vb;
wire [15:0] al [0:1], ar [0:1];

performan_fpga dut (`PORTS(1));
wire [15:0] vdut = {r[1], g[1], b[1], hs[1], vs[1], hb[1], vb[1]};

`ifndef NOREF
ref_performan_fpga refc (.clkaudio(clk4), .clkf_cpu(clk8), `PORTS(0));
// registers without a start value upstream
initial begin
    #1;
    refc.U6Q_out = 0; refc.clk_counter = 0; refc.clk_counter_7G = 0;
    refc.clk_counter_8F = 0;
    // after the false edges of the derived clocks at the dividers' start value
    #4;
    refc.HPIX = 0; refc.VCNT = 0; refc.LINE_CLK2 = 0;
    refc.VPIX = 0; refc.HSCRL = 0; refc.VSCRL_sum_in = 0; refc.HPIXSCRL = 0;
    refc.COLOUR_REG = 0;
    refc.slap_sprites.ROM18_addr = 0; refc.slap_sprites.SPR_ROM1617_ADDR = 0;
    refc.slap_sprites.S2_U1F_out = 0; refc.slap_sprites.HPIX_LT = 0;
    refc.slap_sprites.SPR_VPOS_D = 0; refc.slap_sprites.SPR_IDX_D = 0;
    refc.slap_sprites.SPR_HPOS_D = 0; refc.slap_sprites.SPR_EXT_D = 0;
    refc.slap_sprites.SP_PX_SEL_D = 0; refc.slap_sprites.SP_PX_D = 0;
    refc.slap_sprites.LINEA_PIXEL = 0; refc.slap_sprites.LINEB_PIXEL = 0;
    refc.slap_sprites.SPR_CNT = 0; refc.slap_sprites.S2_U9D.q1 = 0;
    refc.slap_sprites.S2_U7B.q1 = 0; refc.slap_sprites.S2_U7B.q2 = 0;
    refc.slap_sprites.SPR_VPIX_CNT = 0; refc.slap_sprites.SPR_VPOS_CNT = 0;
    refc.slap_sprites.SPR_32K_HI = 0; refc.slap_sprites.LNBF_CNT = 0;
end
wire [15:0] vref = {r[0], g[0], b[0], hs[0], vs[0], hb[0], vb[0]};
reg [15:0] vref_d = 0;
always @(negedge clk32) begin
    vref_d <= vref;
    if (reset_n && frame > 0 && vdut !== vref_d) begin
        vdiff = vdiff + 1;
        if (vfirst < 0) begin
            vfirst = frame;
            $display("diff video frame %0d time %0t ref %h dut %h vcnt %0d hpix %0d", frame,
                     $time, vref_d, vdut, dut.VCNT, dut.HPIX);
        end
    end
end
wire [27:0] cref = {refc.Z80A_addrbus, refc.Z80A_databus_out, refc.Z80_MREQ, refc.Z80_RD,
                    refc.Z80_WR, refc.Z80M_IOREQ};
wire [27:0] cdut = {dut.Z80A_addrbus, dut.Z80A_databus_out, dut.Z80_MREQ, dut.Z80_RD,
                    dut.Z80_WR, dut.Z80M_IOREQ};
wire [26:0] aref = {refc.CPU_AUA, refc.AUD_out, refc.AUIMREQ, refc.AURD, refc.AUWR};
wire [26:0] adut = {dut.CPU_AUA, dut.AUD_out, dut.AUIMREQ, dut.AURD, dut.AUWR};
reg [26:0] aref_d = 0;
always @(negedge clk32) if (reset_n) begin
    aref_d <= aref;
    if (cref !== cdut) begin
        cdiff = cdiff + 1;
        if (cdiff == 1) $display("diff main CPU frame %0d time %0t ref %h dut %h", frame,
                                 $time, cref, cdut);
    end
    if (aref_d !== adut) begin
        adiff = adiff + 1;
        if (adiff == 1) $display("diff sound CPU frame %0d time %0t ref %h dut %h", frame,
                                 $time, aref_d, adut);
    end
end

// Sound: compared while both outputs are stable for 3 us. jt49 adds the three channels in
// a 1 us sequence; with a clock enable the sum differs during a transition.
// Reference: no tick of the jt49 dividers during reset (clk_en is always 1 upstream, the
// generators would count one tick more, a constant shift of 4 us).
always @(refc.AU_ENABLE_d) if (refc.AU_ENABLE_d) begin
    release refc.AY_1_S2_U11G.u_jt49.u_cen.cen16;
    release refc.AY_1_S2_U11G.u_jt49.u_cen.cen256;
    release refc.AY_2_S2_11J.u_jt49.u_cen.cen16;
    release refc.AY_2_S2_11J.u_jt49.u_cen.cen256;
end else begin
    force refc.AY_1_S2_U11G.u_jt49.u_cen.cen16 = 0;
    force refc.AY_1_S2_U11G.u_jt49.u_cen.cen256 = 0;
    force refc.AY_2_S2_11J.u_jt49.u_cen.cen16 = 0;
    force refc.AY_2_S2_11J.u_jt49.u_cen.cen256 = 0;
end
genvar c;
generate for (c = 0; c < 2; c = c + 1) begin : snd
    reg [9:0] vr = 0, vd = 0;
    integer st = 0, bad = 0, n = 0;
    wire [9:0] sr = c ? ar[0][14:5] : al[0][14:5];
    wire [9:0] sd = c ? ar[1][14:5] : al[1][14:5];
    always @(negedge clk32) if (reset_n && ^sr !== 1'bx) begin
        vr <= sr;
        vd <= sd;
        st <= (sr === vr && sd === vd) ? st + 1 : 0;
        if (st == 96) begin
            n = n + 1;
            if (sr !== sd) begin
                bad = bad + 1;
                if (bad == 1) $display("diff sound output %0d value %0d time %0t dut %0d %0d",
                                       c, n, $time, sd, sr);
            end
        end
    end
end endgenerate
// Registers of both AY, once per 4 us while no write is in progress.
integer rdiff = 0, rn = 0, ri;
always @(negedge clk32) if (reset_n && k % 128 == 0 && refc.AY_1_SEL && refc.AY_2_SEL) begin
    for (ri = 0; ri < 14; ri = ri + 1) begin
        rn = rn + 1;
        if (refc.AY_1_S2_U11G.u_jt49.regarray[ri] !== dut.AY_1_S2_U11G.u_jt49.regarray[ri]
            || refc.AY_2_S2_11J.u_jt49.regarray[ri] !== dut.AY_2_S2_11J.u_jt49.regarray[ri])
            rdiff = rdiff + 1;
    end
end
always @(*) sdiff = snd[0].bad + snd[1].bad;
always @(*) sn = snd[0].n + snd[1].n;
always @(*) rd = rdiff;
`endif

initial begin
    i_args;
    #1000 reset_n = 1;
end
task i_args;
    begin
        if (!$value$plusargs("FRAMES=%d", frames)) frames = 10;
        if (!$value$plusargs("FIRST=%d", first)) first = 0;
        if (!$value$plusargs("EVERY=%d", every)) every = 1;
        if (!$value$plusargs("COIN=%d", coin)) coin = 100000;
        if (!$value$plusargs("MOVE=%d", move)) move = 0;
        if (!$value$plusargs("FLIP=%d", flip)) flip = 0;
        if (!$value$plusargs("LINE=%d", line)) line = 2;
    end
endtask

reg pc_d = 1, vb_d = 1, hb_d = 1;
reg [255:0] name;
always @(negedge clk32) if (reset_n) begin
    pc_d <= pc[1];
    if (al[1][14:5] + ar[1][14:5] < smin) smin = al[1][14:5] + ar[1][14:5];
    if (al[1][14:5] + ar[1][14:5] > smax) smax = al[1][14:5] + ar[1][14:5];
    // a pixel is sampled at the end of its high phase
    if (pc_d && !pc[1]) begin
        vb_d <= vb[1];
        hb_d <= hb[1];
        if (vb_d && !vb[1] && frame >= first && (frame - first) % every == 0) begin
            $sformat(name, "frame_%0d.txt", frame);
            f = $fopen(name, "w");
        end
        if (!vb[1] && !hb[1]) begin
            px = px + 1;
            if ({r[1], g[1], b[1]} != 0) lit = lit + 1;
            if (dut.COLOUR_REG[7]) spr = spr + 1;
            if (f != 0) $fdisplay(f, "%h%h%h", r[1], g[1], b[1]);
        end
        else if (!vb[1] && !hb_d && f != 0) $fdisplay(f, "L");
        if (!vb_d && vb[1]) begin
            if (f != 0) $fclose(f);
            f = 0;
            $display("frame %0d px %0d sound %0d..%0d diffs video %0d main %0d",
                     frame, px, smin, smax, vdiff, cdiff);
            $display("    lit pixels %0d sprite pixels %0d", lit, spr);
            $display("    sound CPU %0d outputs %0d/%0d registers %0d", adiff, sdiff, sn, rd);
            $fflush;
            px = 0; lit = 0; spr = 0; smin = 1023; smax = 0;
            frame = frame + 1;
            controls[8] <= frame >= coin && frame < coin + 6;
            controls[6] <= frame >= coin + 30 && frame < coin + 36;
            if (move != 0 && frame >= coin + 60) begin
                controls[3:0] <= 4'b0001 << ((frame / 32) % 4);
                controls[5:4] <= {frame[5], frame[3]};
            end
            if (frame == frames) begin
                $display("RESULT %0d frames, diffs video %0d main %0d sound %0d %0d/%0d",
                         frame, vdiff, cdiff, adiff, sdiff, sn);
                $finish;
            end
        end
    end
end

endmodule
