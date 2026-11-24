// Test bench of the missile core (dev only, not part of the fork).
// Runs the core with ROM_INIT = 1 (missile_*.mem in the run directory) for +FRAMES
// frames (default 120) and writes one line per frame to +TRACE (default trace.txt):
//   F <frame> <video hash> <CPU write count> <CPU write hash> <audio hash>
// Video hash over the RGB and syncs at each pixel enable, CPU write hash over the
// address and data of each write strobe (s_WRITE_n low on a rising clk_10M edge),
// audio hash over audio_o at each pixel enable. +PPM_EVERY=<n> writes every n-th
// frame as frame_<n>.ppm (320 x 256, blanking included).
// Inputs: coin at frame +COIN (default 200), start 1 at frame +START (default 230),
// held for 10 frames, all others released. The sync counters, the trackball counters,
// the video RAM and the colour RAM start at 0, as in the FPGA.
// Two traces of two core versions are equal when the cores behave the same.
//
// Run: sim/run.sh <rtl dir> <mem dir> <work dir> [<xsim plusargs>]
`timescale 1 ps / 1 ps

module missile_tb;

    reg clk = 1'b0;
    reg ce_5m = 1'b0;
    reg reset = 1'b1;
    reg coin = 1'b0;
    reg start1 = 1'b0;

    wire [7:0] r, g, b;
    wire hs, vs, hb, vb, flip;
    wire [5:0] audio;

    always #50000 clk = ~clk; // 10 MHz

    missile #(.ROM_INIT(1)) dut (
        .clk_10M(clk),
        .ce_5M(ce_5m),
        .reset(reset),
        .pause(1'b0),
        .vtb_dir1(1'b0),
        .vtb_clk1(1'b0),
        .htb_dir1(1'b0),
        .htb_clk1(1'b0),
        .vtb_dir2(1'b0),
        .vtb_clk2(1'b0),
        .htb_dir2(1'b0),
        .htb_clk2(1'b0),
        .coin(coin),
        .p1_start(start1),
        .p2_start(1'b0),
        .p1_fire_l(1'b0),
        .p1_fire_c(1'b0),
        .p1_fire_r(1'b0),
        .p2_fire_l(1'b0),
        .p2_fire_c(1'b0),
        .p2_fire_r(1'b0),
        .in2(8'h00),
        .switches(8'h84),
        .self_test(1'b0),
        .slam(1'b0),
        .flip(flip),
        .r(r),
        .g(g),
        .b(b),
        .h_sync(hs),
        .v_sync(vs),
        .h_blank(hb),
        .v_blank(vb),
        .audio_o(audio),
        .dn_addr(16'h0000),
        .dn_data(8'h00),
        .dn_wr(1'b0),
        .hs_address(14'h0000),
        .hs_data_in(8'h00),
        .hs_data_out(),
        .hs_write(1'b0),
        .hs_access(1'b0)
    );

    integer frames, coin_frame, start_frame, ppm_every;
    integer fd, ppm, i;
    integer frame = 0;
    integer x = 0, y = 0;
    reg [31:0] vhash = 0, whash = 0, ahash = 0, wcount = 0;
    reg vs_last = 1'b0, hs_last = 1'b0, wr_last = 1'b1;
    reg [7:0] pix [0:320*256-1];
    reg [8*64-1:0] trace, name;

    initial begin
        if (!$value$plusargs("FRAMES=%d", frames)) frames = 120;
        if (!$value$plusargs("COIN=%d", coin_frame)) coin_frame = 200;
        if (!$value$plusargs("START=%d", start_frame)) start_frame = 230;
        if (!$value$plusargs("PPM_EVERY=%d", ppm_every)) ppm_every = 0;
        if (!$value$plusargs("TRACE=%s", trace)) trace = "trace.txt";
        fd = $fopen(trace, "w");

        // POKEY keyboard scanner (not used by the game): my_key is assigned twice in a
        // block sensitive to it, which oscillates in zero time in xsim. Forced to 0, the
        // unconnected keyboard input to idle.
        force dut.pokey.gen_normal_scan.pokey_keyboard_scanner1.my_key = 1'b0;
        force dut.pokey.keyboard_response = 2'b11;
        // Registers without reset or initial value: 0, as in the FPGA.
        dut.sync_circuit.hcnt = 0;
        dut.sync_circuit.vcnt = 0;
        dut.sync_circuit.h_sync = 0;
        dut.sync_circuit.v_sync = 0;
        dut.sync_circuit.h_blank = 0;
        dut.sync_circuit.v_blank = 0;
        dut.sync_circuit.s_A7_1 = 0;
        dut.sync_circuit.s_A7_2_n = 0;
        dut.sync_circuit.s_B8 = 0;
        dut.tb_count_v = 0;
        dut.tb_count_h = 0;
        for (i = 0; i < 16384; i = i + 1)
            dut.ram.mem[i] = 8'h00;
        for (i = 0; i < 8; i = i + 1)
            dut.L7.mem[i] = 4'h0;

        repeat (100) @(posedge clk);
        reset = 1'b0;
    end

    always @(posedge clk) begin
        ce_5m <= ~ce_5m;

        // CPU writes.
        if (!dut.s_WRITE_n && wr_last) begin
            wcount = wcount + 1;
            whash = whash * 31 + {dut.s_addr, dut.s_db_out};
        end
        wr_last = dut.s_WRITE_n;

        if (ce_5m && !reset) begin
            vhash = vhash * 31 + {r[7], g[7], b[7], hs, vs};
            ahash = ahash * 31 + audio;
            if (x < 320 && y < 256)
                pix[y * 320 + x] = {r[7], g[7], b[7]};
            x = x + 1;
            if (hs && !hs_last) begin
                x = 0;
                y = y + 1;
            end
            hs_last = hs;

            if (vs && !vs_last) begin
                $fdisplay(fd, "F %0d %08x %0d %08x %08x", frame, vhash, wcount, whash,
                          ahash);
                if (ppm_every > 0 && frame % ppm_every == 0) begin
                    $sformat(name, "frame_%0d.ppm", frame);
                    ppm = $fopen(name, "w");
                    $fdisplay(ppm, "P3 320 256 1");
                    for (i = 0; i < 320 * 256; i = i + 1)
                        $fdisplay(ppm, "%0d %0d %0d", pix[i][2], pix[i][1], pix[i][0]);
                    $fclose(ppm);
                end
                frame = frame + 1;
                y = 0;
                vhash = 0;
                ahash = 0;
                whash = 0;
                wcount = 0;
                coin = (frame >= coin_frame && frame < coin_frame + 10);
                start1 = (frame >= start_frame && frame < start_frame + 10);
                if (frame == frames) begin
                    $fclose(fd);
                    $finish;
                end
            end
            vs_last = vs;
        end
    end

endmodule
