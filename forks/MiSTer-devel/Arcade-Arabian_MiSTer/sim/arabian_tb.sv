//-------------------------------------------------------------------------------
// Core bench of the Arabian port (dev only, PORTING_SPEC.md section 3a): the core with
// the ROM files of make roms. Writes frames as frame_<n>.ppm.
//   FRAMES=<n> FIRST=<n> EVERY=<n>  frames to run, frames to write
//   COIN=<frame>                    coin for 6 frames, start 1 30 frames later
//   MOVE=1                          joystick and kick from 60 frames after the coin
//   FLIP=0                          picture as the core (default 1, turned)
//-------------------------------------------------------------------------------
`timescale 1ns/1ps
module arabian_tb;

reg clk = 0;
always #41.667 clk = ~clk;
reg reset_n = 0;
integer frames = 10, first = 0, every = 1, coin = 100000, move = 0, flip = 1;
integer frame = 0, px = 0, f = 0, snd = 0, clocks = 0;
reg signed [15:0] amin = 0, amax = 0;
reg [2:0] in0 = 0;
reg [3:0] com0 = 4'h1, com1 = 0, com2 = 0;
wire hs, vs, hb, vb, ce;
wire [7:0] r, g, b;
wire signed [15:0] audio;
reg vb_d = 1;

arabian_dispatcher #(
    .ROM0_FILE("arabian_rom0.mem"), .ROM1_FILE("arabian_rom1.mem"),
    .ROM2_FILE("arabian_rom2.mem"), .ROM3_FILE("arabian_rom3.mem"),
    .MCU_FILE("arabian_mcu.mem"),
    .GFX_LO_FILE("arabian_gfx_lo.mem"), .GFX_HI_FILE("arabian_gfx_hi.mem")
) dut (
    .reset(reset_n), .clk_12m(clk), .in0(in0), .dsw1(8'h06),
    .com0(com0), .com1(com1), .com2(com2), .com3(4'd0), .com4(4'd0), .com5(4'hD),
    .video_hsync(hs), .video_vsync(vs), .video_hblank(hb), .video_vblank(vb), .ce_pix(ce),
    .video_r(r), .video_g(g), .video_b(b), .sound_l(audio), .sound_r(),
    .ioctl_addr(25'd0), .ioctl_data(8'd0), .ioctl_wr(1'b0), .ioctl_index(8'd0),
    .pause(1'b0), .crt_flip(flip != 0),
    .hs_access(1'b0), .hs_address(16'd0), .hs_data_in(8'd0), .hs_data_out(), .hs_write(1'b0)
);

initial begin
    void'($value$plusargs("FRAMES=%d", frames));
    void'($value$plusargs("FIRST=%d", first));
    void'($value$plusargs("EVERY=%d", every));
    void'($value$plusargs("COIN=%d", coin));
    void'($value$plusargs("MOVE=%d", move));
    void'($value$plusargs("FLIP=%d", flip));
    #2000 reset_n = 1;
end

// a pixel is 2 clocks, sampled in its second clock
reg ce_d = 0;
always @(negedge clk) if (reset_n) begin
    clocks <= clocks + 1;
    if (audio < amin) amin = audio;
    if (audio > amax) amax = audio;
    ce_d <= ce;
    vb_d <= vb;
    if (vb_d && !vb) begin
        px = 0;
        if (frame >= first && (frame - first) % every == 0) begin
            f = $fopen($sformatf("frame_%0d.ppm", frame), "w");
            $fwrite(f, "P3 256 234 255\n");
        end
    end
    if (!vb && !hb && ce) begin
        px = px + 1;
        if (f != 0) $fwrite(f, "%0d %0d %0d\n", r, g, b);
    end
    if (!vb_d && vb) begin
        if (f != 0) $fclose(f);
        f = 0;
        $display("frame %0d px %0d clocks %0d audio %0d..%0d", frame, px, clocks, amin, amax);
        clocks <= 0; amin = 0; amax = 0;
        frame = frame + 1;
        in0[0] <= frame >= coin && frame < coin + 6;
        com0[1] <= frame >= coin + 30 && frame < coin + 36;
        if (move != 0 && frame >= coin + 60) begin
            com1 <= 4'b0001 << ((frame / 32) % 4);
            com2[0] <= frame[3];
        end
        if (frame == frames) $finish;
    end
end

endmodule
