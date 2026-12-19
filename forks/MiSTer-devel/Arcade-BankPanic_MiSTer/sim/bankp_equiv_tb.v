// Equivalence test bench (dev only, PORTING_SPEC.md decision D): the upstream core
// (modules renamed ref_*, by run.sh) and the patched core (rtl/ of the fork) side by
// side, same clock and inputs. Both get the ROM image by the MiSTer download path
// (ioctl_*, one byte per clock, reset held), then run. Each clk_sys cycle the test
// bench compares the video, sound and CPU bus outputs and counts the cycles that
// differ. The last frame of the patched core is written as frame.ppm (320 x 264,
// one pixel per ce_pix).
//
// Plusargs: FRAMES=<n> (default 2), COIN=<frame> START=<frame> (coin, start 1
// pulse of 4 frames from that frame; default none).
`timescale 1ns/1ps

module bankp_equiv_tb;

reg clk = 0;
always #13.889 clk = ~clk;  // 36 MHz

localparam IMG = 32'h20220;
reg [7:0] img[0:IMG-1];
integer i;
initial begin
  for (i = 0; i < IMG; i = i + 1) img[i] = 8'h00;
  $readmemh("bankp_cpu0.mem", img, 32'h00000, 32'h03FFF);
  $readmemh("bankp_cpu1.mem", img, 32'h04000, 32'h07FFF);
  $readmemh("bankp_cpu2.mem", img, 32'h08000, 32'h0BFFF);
  $readmemh("bankp_cpu3.mem", img, 32'h0C000, 32'h0EFFF);
  $readmemh("bankp_fg1.mem",  img, 32'h10000, 32'h11FFF);
  $readmemh("bankp_fg2.mem",  img, 32'h12000, 32'h13FFF);
  $readmemh("bankp_bg1.mem",  img, 32'h14000, 32'h15FFF);
  $readmemh("bankp_bg2.mem",  img, 32'h16000, 32'h17FFF);
  $readmemh("bankp_bg3.mem",  img, 32'h18000, 32'h19FFF);
  $readmemh("bankp_bg4.mem",  img, 32'h1A000, 32'h1BFFF);
  $readmemh("bankp_bg5.mem",  img, 32'h1C000, 32'h1DFFF);
  $readmemh("bankp_bg6.mem",  img, 32'h1E000, 32'h1FFFF);
  $readmemh("bankp_pal.mem",  img, 32'h20000, 32'h2001F);
  $readmemh("bankp_fglut.mem", img, 32'h20020, 32'h2011F);
  $readmemh("bankp_bglut.mem", img, 32'h20120, 32'h2021F);
end

// Registers without an initial value start at 0, as on the FPGA (and on MiSTer); in
// xsim they would stay X (counters, toggles). Same values in both cores.
`define INIT0(c) \
  c.u1G.Q = 0; \
  c.u1H.Q = 0; \
  c.u1D.Q = 0; \
  c.u1E.Q = 0; \
  c.u2H.Q = 0; \
  c.u2I.Q = 0; \
  c.pxl_clk_en.cen = 0; \
  c.mcpu_clk_en.cen = 0; \
  c.h0 = 0; \
  c.v0 = 0; \
  c.phs = 0; \
  c.pv4 = 0; \
  c.vb = 0; \
  c.hs = 0; \
  c.oldh2 = 0; \
  c.cpusel_n = 0; \
  c.o13 = 0; \
  c.rf13 = 0; \
  c.rf14 = 0; \
  c.rf15 = 0; \
  c.rf16 = 0; \
  c.mcpu_nmi_n = 0; \
  c.oldvb = 0; \
  c.u2J = 0; \
  c.u8H = 0; \
  c.oldh8 = 0; \
  c.load = 0; \
  c.color = 0; \
  c.mcpu_din = 0; \
  c.r3l = 0; \
  c.r2l = 0; \
  c.r4l = 0; \
  c.r3b = 0; \
  c.r3c = 0; \
  c.prcol_set_n = 0; \
  c.prch_set_n = 0; \
  c.pscol_set_n = 0; \
  c.psch_set_n = 0; \
  c.r4a = 0; \
  c.r4k = 0; \
  c.sinv = 0; \
  c.rinv = 0; \
  c.psld_n = 0; \
  c.prld_n = 0; \
  c.sra = 0; \
  c.srb = 0; \
  c.src = 0; \
  c.rra = 0; \
  c.rrb = 0; \
  c.mcpu_nmi_n = 1;
initial begin
  `INIT0(dut)
  `INIT0(ref)
end

integer frames, coin_f, start_f;
initial begin
  if (!$value$plusargs("FRAMES=%d", frames)) frames = 2;
  if (!$value$plusargs("COIN=%d", coin_f)) coin_f = -1;
  if (!$value$plusargs("START=%d", start_f)) start_f = -1;
end

// download, then reset release
reg        reset = 1;
reg        dl = 1;
reg        wr = 0;
reg [26:0] addr = 0;
reg [15:0] dout = 0;
reg [17:0] dli = 0;
always @(posedge clk) begin
  if (dl) begin
    if (dli < IMG) begin
      addr <= dli; dout <= {8'h00, img[dli]}; wr <= 1; dli <= dli + 1;
    end
    else begin
      wr <= 0; dl <= 0;
    end
  end
end
integer rcnt = 0;
always @(posedge clk) if (!dl && reset) begin
  rcnt <= rcnt + 1;
  if (rcnt == 100) reset <= 0;
end

// inputs (active high): coin p1[5], start 1 p2[5]
integer frame = 0;
wire coin  = coin_f  >= 0 && frame >= coin_f  && frame < coin_f + 4;
wire start = start_f >= 0 && frame >= start_f && frame < start_f + 4;
wire [7:0] p1 = {2'b00, coin, 5'b0};
wire [7:0] p2 = {2'b00, start, 5'b0};
wire [7:0] p3 = 8'h00;
wire [7:0] dsw = 8'hFC;
wire [4:0] hoffs = 5'd0;

wire [2:0] r_d, g_d, r_r, g_r;
wire [1:0] b_d, b_r;
wire vb_d, hb_d, vs_d, hs_d, ce_d, vb_r, hb_r, vs_r, hs_r, ce_r;
wire [15:0] snd_d, snd_r;

core dut(
  .reset(reset), .clk_sys(clk), .p1(p1), .p2(p2), .p3(p3), .dsw(dsw),
  .ioctl_index(8'd0), .ioctl_download(dl), .ioctl_addr(addr), .ioctl_dout(dout),
  .ioctl_wr(wr), .red(r_d), .green(g_d), .blue(b_d), .vb(vb_d), .hb(hb_d),
  .vs(vs_d), .hs(hs_d), .ce_pix(ce_d), .hoffs(hoffs), .sound(snd_d)
);

ref_core ref(
  .reset(reset), .clk_sys(clk), .p1(p1), .p2(p2), .p3(p3), .dsw(dsw),
  .ioctl_index(8'd0), .ioctl_download(dl), .ioctl_addr(addr), .ioctl_dout(dout),
  .ioctl_wr(wr), .red(r_r), .green(g_r), .blue(b_r), .vb(vb_r), .hb(hb_r),
  .vs(vs_r), .hs(hs_r), .ce_pix(ce_r), .hoffs(hoffs), .sound(snd_r)
);

wire [63:0] sig_d = {r_d, g_d, b_d, vb_d, hb_d, vs_d, hs_d, ce_d, snd_d,
  dut.mcpu_addr, dut.mcpu_dout, dut.mcpu_wr_n, dut.mcpu_rd_n, dut.mcpu_wait_n};
wire [63:0] sig_r = {r_r, g_r, b_r, vb_r, hb_r, vs_r, hs_r, ce_r, snd_r,
  ref.mcpu_addr, ref.mcpu_dout, ref.mcpu_wr_n, ref.mcpu_rd_n, ref.mcpu_wait_n};

integer cyc = 0, diffs = 0, ce_cnt = 0, nonblack = 0;
reg pvs = 0;
integer px = 0, py = 0, fh;
reg [7:0] fb[0:320*264-1];
always @(posedge clk) if (!reset) begin
  cyc <= cyc + 1;
  if (cyc > (frames + 3) * 700000) begin
    $display("RESULT: no vertical sync after %0d cycles (frame %0d), %0d differing cycles",
      cyc, frame, diffs);
    $finish;
  end
  if (sig_d !== sig_r) begin
    if (diffs < 10)
      $display("diff cycle %0d frame %0d: dut %h ref %h", cyc, frame, sig_d, sig_r);
    diffs = diffs + 1;
  end
  if (ce_d) begin
    ce_cnt <= ce_cnt + 1;
    if (px < 320 && py < 264) fb[py*320+px] <= {r_d, g_d, b_d};
    px <= px + 1;
    if (hs_d && px > 100) begin px <= 0; py <= py + 1; end
  end
  pvs <= vs_d;
  if (pvs && !vs_d) begin
    frame = frame + 1;
    py <= 0;
    $display("frame %0d at cycle %0d, %0d differing cycles", frame, cyc, diffs);
    if (frame > frames) begin
      fh = $fopen("frame.ppm", "w");
      $fwrite(fh, "P3\n320 264\n7\n");
      for (i = 0; i < 320*264; i = i + 1) begin
        $fwrite(fh, "%0d %0d %0d\n", fb[i][7:5], fb[i][4:2], {fb[i][1:0], fb[i][1]});
        if (fb[i] != 0) nonblack = nonblack + 1;
      end
      $fclose(fh);
      $display("RESULT: %0d frames, %0d cycles, %0d differing cycles, %0d non-black pixels",
        frames, cyc, diffs, nonblack);
      $finish;
    end
  end
end

endmodule
