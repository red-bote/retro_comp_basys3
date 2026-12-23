// Core bench of the Freeze port (dev only, PORTING_SPEC.md section 3a): core.v with the
// Basys 3 memories and ROM files, FLIP 1, inputs idle. Prints one line per frame (CPU
// addresses, video RAM writes, flip register, unknown opcode fetches) and writes the
// last frame to frame.ppm. Plusargs: FRAMES=<n>, DSW2=<hex>.
`timescale 1ns/1ps

module freeze_tb;

reg clk = 0;
always #10 clk = ~clk;

reg reset = 1;
reg [7:0] dsw2;
integer i, f, frames, fr, vram_wr, bad_op;
wire [2:0] r, g;
wire [1:0] b;
wire hb, vb, hs, vs, ce;
wire [9:0] snd;

core #(.FLIP(1)) c(
    .reset(reset), .clk_sys(clk), .dsw1(8'd0), .dsw2(dsw2),
    .p0(8'd0), .p1(8'd0), .p2(8'd0), .p3(8'd0),
    .red(r), .green(g), .blue(b), .hb(hb), .vb(vb), .hs(hs), .vs(vs), .ce_pix(ce),
    .sound(snd), .ioctl_download(1'b0), .ioctl_addr(27'd0), .ioctl_dout(16'd0),
    .ioctl_wr(1'b0)
);

// Power-up state of the FPGA: registers and RAMs without an initial value at 0.
initial begin
    c.video.u_hvgen.hcount = 0; c.video.u_hvgen.vcount = 0; c.video.u_hvgen.hb = 0;
    c.video.u_hvgen.vb = 0; c.video.u_hvgen.hs = 0; c.video.u_hvgen.vs = 0;
    c.video.cnt = 0; c.video.render = 0; c.video.xcl = 0; c.video.xp = 0;
    c.video.xx = 0; c.video.sp_addr = 0; c.video.hd = 0;
    c.video.vflip_r = 0; c.video.hflip_r = 0;
    for (i = 0; i < 512; i = i + 1) c.video.sb[i] = 0;
    for (i = 0; i < 8192; i = i + 1) begin
        c.mcpu_ram.mem[i] = 0; c.scpu_ram.mem[i] = 0;
    end
    for (i = 0; i < 1024; i = i + 1) begin
        c.video.vram.mem[i] = 0; c.video.cram.mem[i] = 0;
    end
    for (i = 0; i < 32; i = i + 1) begin
        c.video.pal.mem[i] = 0;
        c.video.spram0.mem[i] = 0; c.video.spram1.mem[i] = 0;
        c.video.spram2.mem[i] = 0; c.video.spram3.mem[i] = 0;
    end
    c.timer = 0; c.mcpu_sndlatch = 0; c.scpu_int = 0; c.ay_addr = 0;
    c.mcpu.old_vb = 0; c.scpu.old_int = 0; c.mcpu.data_latch = 0; c.scpu.data_latch = 0;
    if (!$value$plusargs("FRAMES=%d", frames)) frames = 10;
    if (!$value$plusargs("DSW2=%h", dsw2)) dsw2 = 0;
    // Keep this print: without it xsim 2020.2 (-debug off) ran with the defaults.
    $display("frame args: FRAMES=%0d DSW2=%h", frames, dsw2);
    fr = 0; vram_wr = 0; bad_op = 0;
    #2000 reset = 0;
end

wire fetch = ~c.mcpu.mcpu_m1_n & ~c.mcpu.mcpu_rd_n;
reg fetch_r = 0, wr_r = 0, vb_r = 0, cap = 0;
always @(posedge clk) begin
    fetch_r <= fetch;
    wr_r <= c.mcpu_wr & c.mcpu_vram_en;
    vb_r <= vb;
    if (~reset & fetch_r & ~fetch & ((^c.mcpu.data_latch) === 1'bx)) bad_op = bad_op + 1;
    if (c.mcpu_wr & c.mcpu_vram_en & ~wr_r) vram_wr = vram_wr + 1;
    if (vb_r & ~vb & fr == frames - 1) begin
        f = $fopen("frame.ppm", "w");
        $fwrite(f, "P3 256 224 255\n");
        cap <= 1;
    end
    if (cap & ce & ~hb & ~vb) $fwrite(f, "%0d %0d %0d\n", r * 36, g * 36, b * 85);
    if (~vb_r & vb) begin
        fr = fr + 1;
        $display("frame %0d main=%h sound=%h vram_wr=%0d flip=%b%b unknown_op=%0d", fr,
                 c.mcpu_ab, c.scpu_ab, vram_wr, c.video.vflip_r, c.video.hflip_r, bad_op);
        if (fr == frames) begin
            if (cap) $fclose(f);
            $finish;
        end
    end
end

endmodule
