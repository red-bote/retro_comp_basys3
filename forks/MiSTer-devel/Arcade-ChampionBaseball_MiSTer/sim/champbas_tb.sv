//-------------------------------------------------------------------------------
// Core bench of the Champion Base Ball port (dev only, PORTING_SPEC.md section 3a): the
// core with the ROM files of make roms. Writes frames as frame_<n>.ppm.
//   FRAMES=<n> FIRST=<n> EVERY=<n>  frames to run, frames to write
//   VARIANT=<hex> DSW=<hex>         game and DIP switches (run.sh: from the package)
//   COIN=<frame>                    coin for 6 frames, start 1 30 frames later
//   FLIP=1                          picture turned by 180 degrees
//   STATE=1                         RAM and registers from state_*.mem (state.py), CPUs
//                                   held in reset
//-------------------------------------------------------------------------------
`timescale 1ns/1ps
module champbas_tb;

reg clk = 0;
always #10.173 clk = ~clk;
reg reset = 1;
integer frames = 3, first = 0, every = 1, coin = 100000, flip = 0, state = 0;
integer frame = 0, px = 0, f = 0, clocks = 0, xs = 0;
reg [7:0] variant = 0, dsw = 8'hFF, system = 8'hFF;
wire hs, vs, hb, vb, ce;
wire [7:0] r, g, b;
wire signed [15:0] audio;
integer amin = 0, amax = 0;
reg vb_d = 1;

championbaseball_dispatcher #(
    .MAIN_FILE("champbas_main.mem"), .AUDIO_FILE("champbas_audio.mem"),
    .MCU_FILE("champbas_mcu.mem"), .PROM_FILE("champbas_prom.mem"),
    .GFX1_FILE("champbas_gfx1.mem"), .GFX2_FILE("champbas_gfx2.mem"),
    .GFX3_FILE("champbas_gfx3.mem"), .PAL_FILE("champbas_pal.mem"),
    .OPAQUE_FILE("champbas_opaque.mem")
) dut (
    .reset(reset), .clk_49m(clk), .p1(8'hFF), .p2(8'hFF), .dsw(dsw), .system(system),
    .video_hsync(hs), .video_vsync(vs), .video_hblank(hb), .video_vblank(vb), .ce_pix(ce),
    .video_r(r), .video_g(g), .video_b(b), .sound_l(audio), .sound_r(),
    .ioctl_addr(25'd0), .ioctl_data(8'd0), .ioctl_wr0(1'b0), .variant(variant),
    .hs_addr(16'd0), .hs_din(8'd0), .hs_dout(), .hs_we(1'b0), .hs_active(1'b0),
    .crt_flip(flip != 0), .pause(1'b0)
);

// State of MAME: video RAM, sprite registers, work RAM bytes 0-F of the sprite page,
// latch (bits 0-7 of the 74LS259).
reg [7:0] st_vram [0:2047], st_spr [0:15], st_spr2 [0:15], st_attr [0:15], st_latch [0:0];
integer i;
// Memories without a reset: 0 at the start, as in the FPGA (undefined in xsim). Talbot
// counts its first delay with register E before it is loaded.
initial begin
    for (i = 0; i < 8; i = i + 1) begin
        dut.z80_0.u.u0.RegsH[i] = 0; dut.z80_0.u.u0.RegsL[i] = 0;
        dut.z80_1.u.u0.RegsH[i] = 0; dut.z80_1.u.u0.RegsL[i] = 0;
    end
    for (i = 0; i < 1024; i = i + 1) dut.mcu_0.shared_ram[i] = 0;
    for (i = 0; i < 256; i = i + 1) dut.mcu_0.u_mcu.dram[i] = 0;
    for (i = 0; i < 16; i = i + 1) begin
        dut.main_board.spriteram[i] = 0; dut.main_board.spriteram2[i] = 0;
        dut.main_board.spr_attr_live[i] = 0;
    end
end

initial begin
    void'($value$plusargs("FRAMES=%d", frames));
    void'($value$plusargs("FIRST=%d", first));
    void'($value$plusargs("EVERY=%d", every));
    void'($value$plusargs("VARIANT=%h", variant));
    void'($value$plusargs("DSW=%h", dsw));
    void'($value$plusargs("COIN=%d", coin));
    void'($value$plusargs("FLIP=%d", flip));
    void'($value$plusargs("STATE=%d", state));
    #2000 reset = 0;
    if (state != 0) begin
        $readmemh("state_vram.mem", st_vram);
        $readmemh("state_spr.mem", st_spr);
        $readmemh("state_spr2.mem", st_spr2);
        $readmemh("state_attr.mem", st_attr);
        $readmemh("state_latch.mem", st_latch);
        force dut.z80_0.RESET_n = 1'b0;
        force dut.z80_1.RESET_n = 1'b0;
        force dut.main_board.mainlatch = st_latch[0];
        for (i = 0; i < 2048; i = i + 1) dut.ram_3.g_ram.mem[i] = st_vram[i];
        for (i = 0; i < 16; i = i + 1) begin
            dut.main_board.spriteram[i] = st_spr[i];
            dut.main_board.spriteram2[i] = st_spr2[i];
            dut.main_board.spr_attr_live[i] = st_attr[i];
        end
    end
end

always @(negedge clk) if (!reset) begin
    clocks <= clocks + 1;
    if (audio < amin) amin = audio;
    if (audio > amax) amax = audio;
    if (^{r, g, b} === 1'bx && !vb && !hb) xs = xs + 1;
    vb_d <= vb;
    if (vb_d && !vb) begin
        px = 0;
        if (frame >= first && (frame - first) % every == 0) begin
            f = $fopen($sformatf("frame_%0d.ppm", frame), "w");
            $fwrite(f, "P3 256 224 255\n");
        end
    end
    if (!vb && !hb && ce) begin
        px = px + 1;
        if (f != 0) $fwrite(f, "%0d %0d %0d\n", r, g, b);
    end
    if (!vb_d && vb) begin
        if (f != 0) $fclose(f);
        f = 0;
        $display("frame %0d px %0d clocks %0d audio %0d..%0d x %0d pc %h snd %h mcu %h",
                 frame, px, clocks, amin, amax, xs, dut.z80_0_o.a, dut.z80_1_o.a,
                 dut.mcu_addr);
        clocks <= 0; amin = 0; amax = 0; xs = 0;
        frame = frame + 1;
        system[2] <= !(frame >= coin && frame < coin + 6);
        system[0] <= !(frame >= coin + 30 && frame < coin + 36);
        if (frame == frames) $finish;
    end
end

endmodule
