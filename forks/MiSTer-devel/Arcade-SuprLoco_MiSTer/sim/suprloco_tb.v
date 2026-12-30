//-------------------------------------------------------------------------------
// Frame bench of the Super Locomotive core top of the fork (dev only, PORTING_SPEC.md
// section 3a): line and frame timing, writes of both CPUs, sound range, pictures.
//   FRAMES=<n>  COIN=<frame>  WRITE=<first frame>  STEP=<frames between pictures>
//   Pictures: frame_<n>.txt, one line per picture line, three octal digits R, G, B per
//   pixel.
//-------------------------------------------------------------------------------
`timescale 1ns/1ps
module suprloco_tb;

reg clk = 0, rst_n = 0;
always #12.5 clk = ~clk;

integer frames = 10, coin = 100000, first = 100000, step = 1;
integer frame = 0, f = 0, lit = 0, mwr = 0, swr = 0, smin = 32767, smax = -32768;
integer clks = 0, line_clks = 0, lines = 0, vis = 0;
reg [7:0] p1 = 8'hFF, sys = 8'hFF;
wire hs_n, vs_n, hb_n, vb_n, cen, den;
wire [2:0] r, g, b;
wire signed [15:0] snd;
reg hs_d = 1, vb_d = 0, hb_d = 0, mwr_d = 1, swr_d = 1;
reg writing = 0;
reg [255:0] name;

SuprLoco_top dut (
    .i_EMU_CLK40M(clk),
    .i_EMU_INITRST_n(rst_n),
    .i_EMU_SOFTRST_n(rst_n),
    .o_HSYNC_n(hs_n),
    .o_VSYNC_n(vs_n),
    .o_CSYNC_n(),
    .o_HBLANK_n(hb_n),
    .o_VBLANK_n(vb_n),
    .o_VIDEO_CEN(cen),
    .o_VIDEO_DEN(den),
    .o_VIDEO_R(r),
    .o_VIDEO_G(g),
    .o_VIDEO_B(b),
    .o_SOUND(snd),
    .i_P1_BTN(p1),
    .i_P2_BTN(p1),
    .i_SYS_BTN(sys),
    .i_DIPSW1(8'h00),
    .i_DIPSW2(8'h7C)
);

// RAM contents at power-on: zero as in the FPGA. Undefined tilemap RAM contents reach the
// tilemap sequencer address (scroll latch) and hold the main CPU in a wait state.
integer k;
initial begin
    for (k = 0; k < 2048; k = k + 1) begin
        dut.u_mainram.RAM[k] = 0;
        dut.u_tmram.RAM[k] = 0;
        dut.u_sndram.RAM[k] = 0;
    end
    for (k = 0; k < 1024; k = k + 1) begin
        dut.u_objramhi.RAM[k] = 0;
        dut.u_objramlo.RAM[k] = 0;
    end
    for (k = 0; k < 512; k = k + 1) begin
        dut.u_obj_evenbuf.RAM[k] = 0;
        dut.u_obj_oddbuf.RAM[k] = 0;
    end
end

initial begin
    if (!$value$plusargs("FRAMES=%d", frames)) frames = 10;
    if (!$value$plusargs("COIN=%d", coin)) coin = 100000;
    if (!$value$plusargs("WRITE=%d", first)) first = 100000;
    if (!$value$plusargs("STEP=%d", step)) step = 1;
    #10000 @(negedge clk) rst_n = 1;
end

always @(negedge clk) if (rst_n) begin
    clks = clks + 1;
    mwr_d <= dut.mcpu_wr_n;
    swr_d <= dut.scpu_wr_n;
    if (mwr_d && !dut.mcpu_wr_n) mwr = mwr + 1;
    if (swr_d && !dut.scpu_wr_n) swr = swr + 1;
    if (snd < smin) smin = snd;
    if (snd > smax) smax = snd;
    hs_d <= hs_n;
    if (hs_d && !hs_n) begin
        line_clks = clks;
        clks = 0;
        lines = lines + 1;
    end
    if (cen) begin
        hb_d <= hb_n;
        if (hb_n && vb_n) begin
            vis = vis + 1;
            if (r | g | b) lit = lit + 1;
            if (writing) $fwrite(f, "%0o%0o%0o", r, g, b);
        end
        if (hb_d && !hb_n && vb_n && writing) $fwrite(f, "\n");
        vb_d <= vb_n;
        if (vb_d && !vb_n) begin
            $display("frame %0d line %0d clocks, %0d lines, visible %0d lit %0d, main writes %0d sound writes %0d, sound %0d..%0d",
                     frame, line_clks, lines, vis, lit, mwr, swr, smin, smax);
            $fflush;
            if (writing) $fclose(f);
            frame = frame + 1;
            writing = frame >= first && (frame - first) % step == 0;
            if (writing) begin
                $sformat(name, "frame_%0d.txt", frame);
                f = $fopen(name, "w");
            end
            lines = 0; vis = 0; lit = 0; mwr = 0; swr = 0; smin = 32767; smax = -32768;
            sys[0] <= !(frame >= coin && frame < coin + 6);
            sys[4] <= !(frame >= coin + 20 && frame < coin + 26);
            p1[4] <= !(frame >= coin + 80 && frame[4]);
            p1[2] <= !(frame >= coin + 80);
            if (frame == frames) $finish;
        end
    end
end

endmodule
