// Equivalence test bench (dev only, PORTING_SPEC.md section 3d): the upstream core
// (ref_exerion_fpga, by run.sh) and, with `define DUT, the clock-enable rewrite
// (exerion_fpga of excore_vivado.v), same clocks and inputs. Clocks 20, 40 and
// 53.333 MHz with common rising edges, as from the MMCM. The reference picture is
// taken at each rising edge of its pixel clock (clk2_6MHZ) at (pixH - 88, pixV);
// frames from DUMP on are written as frame_<n>.ppm (424 x 256, not rotated).
// With DUT, the rewrite's pixel stream (at its pixel enable) is compared pixel by
// pixel with the reference stream: RGB, H_SYNC, V_SYNC, H_BLANK, V_BLANK.
//
// Plusargs: FRAMES=<n> (default 2), COIN=<frame> START=<frame> (pulse of HOLD frames
// from that frame, default 4; default none), DUMP=<frame> (default FRAMES), EVERY=<n> (write
// every n-th frame from DUMP, default 1).
`timescale 1ns/1ps

module exerion_equiv_tb;

reg clk20 = 1, clk40 = 1, clk53 = 1;
always #25.000 clk20 = ~clk20;
always #12.500 clk40 = ~clk40;
always #9.375  clk53 = ~clk53;

integer frames, coin_f, start_f, dump_f, every, hold, i;
initial begin
  if (!$value$plusargs("FRAMES=%d", frames)) frames = 2;
  if (!$value$plusargs("COIN=%d", coin_f)) coin_f = -1;
  if (!$value$plusargs("START=%d", start_f)) start_f = -1;
  if (!$value$plusargs("DUMP=%d", dump_f)) dump_f = frames;
  if (!$value$plusargs("EVERY=%d", every)) every = 1;
  if (!$value$plusargs("HOLD=%d", hold)) hold = 4;
  $display("FRAMES %0d COIN %0d START %0d HOLD %0d DUMP %0d EVERY %0d", frames, coin_f,
    start_f, hold, dump_f, every);
end

// Registers without an initial value start at 0, as on the FPGA; in xsim they would
// stay X (clock dividers, counters, latches written by the CPU).
`define INIT0_REF(c) \
  c.U2A_A.q = 0; c.U2A_A.q_immediate = 0; \
  c.U2A_B.q = 0; c.U2A_B.q_immediate = 0; \
  c.U2B_A.q = 0; c.U2B_A.q_immediate = 0; \
  c.rpixelbusH = 0; \
  c.rpixelbusV = 0; \
  c.vramaddr = 0; \
  c.u7K_data = 0; \
  c.vramdata0out = 0; \
  c.Z80A_databus_in = 0; \
  c.clksp_20MHZ = 0; \
  c.clksp_10MHZ = 0; \
  c.clksp_10MHZn = 0; \
  c.AYclk_cen = 0; \
  c.cpuclk_3p33 = 0; \
  c.cpuclk_3p33n = 0; \
  c.ayclk_1p66 = 0; \
  c.SNHI = 0; \
  c.rSSEL = 0; \
  c.fgramaddr = 0; \
  c.U7L = 0; \
  c.U8K = 0; \
  c.fglayeraddr = 0; \
  c.game2UP = 0; \
  c.char_ROMA12 = 0; \
  c.U8L_A76 = 0; \
  c.CD54 = 0; \
  c.Z80A_IO2 = 0; \
  c.spnH4CA = 0; \
  c.spnH8CA = 0; \
  c.U11H_cnt = 0; \
  c.U12H_cnt = 0; \
  c.CHLF = 0; \
  c.sROM_A11 = 0; \
  c.sROM_A10 = 0; \
  c.sROM_A9 = 0; \
  c.CHDN = 0; \
  c.sROM_A4 = 0; \
  c.sROM_A3 = 0; \
  c.sROM_A2 = 0; \
  c.U8H_Q = 0; \
  c.spbitdata_10 = 0; \
  c.spbitdata_11 = 0; \
  c.U9H_A_nq = 0; \
  c.U9F_A_q = 0; \
  c.U9F_B_nq = 0; \
  c.U12P_H0 = 0; \
  c.U12P_CA0 = 0; \
  c.U12P_CA1 = 0; \
  c.U12P_Y2 = 0; \
  c.U12P_BIG = 0; \
  c.U12P_UDPNT = 0; \
  c.U12P_RLINV = 0; \
  c.U12P_UDINV = 0; \
  c.BIG1 = 0; \
  c.UDINV1 = 0; \
  c.sum1 = 0; \
  c.sum2 = 0; \
  c.sum3 = 0; \
  c.sum4 = 0; \
  c.UDPNT = 0; \
  c.BIG2 = 0; \
  c.UDINV2 = 0; \
  c.ERS = 0; \
  c.CD3 = 0; \
  c.CD2 = 0; \
  c.CD1 = 0; \
  c.CD0 = 0; \
  c.U12_Q = 0; \
  c.spramaddrb_10_cnt = 0; \
  c.spramaddrb_11_cnt = 0; \
  c.ZB = 0; \
  c.P = 0; \
  c.spRAMbit0 = 0; \
  c.spRAMsel = 0; \
  c.U11H_cnt2 = 0; \
  c.U12H_cnt2 = 0; \
  c.spramaddr_cntz3 = 0; \
  c.tmrmask = 0; \
  c.tmrcounter = 0; \
  c.IOA0 = 0; \
  c.IOA1 = 0; \
  c.IOA2 = 0; \
  c.IOA3 = 0; \
  c.nCOIN = 0; \
  c.RAMA_WR = 0; \
  c.RAMB_WR = 0; \
  c.nVDSP = 0; \
  c.nHDSP = 0; \
  c.clr_addr = 0; \
  c.sp_clr_addr = 0; \
  c.bg_clr_addr = 0; \
  c.ex_bg.Z80B_databus_in = 0; \
  c.ex_bg.U3K_Q = 0; \
  c.ex_bg.BG4BaddrL = 0; \
  c.ex_bg.BG4BaddrH = 0; \
  c.ex_bg.BG4DaddrL = 0; \
  c.ex_bg.BG4DaddrH = 0; \
  c.ex_bg.BG4EaddrL = 0; \
  c.ex_bg.BG4EaddrH = 0; \
  c.ex_bg.BG4HaddrL = 0; \
  c.ex_bg.BG4HaddrH = 0; \
  c.ex_bg.BG4BaddrL_base = 0; \
  c.ex_bg.BG4DaddrL_base = 0; \
  c.ex_bg.BG4EaddrL_base = 0; \
  c.ex_bg.BG4HaddrL_base = 0; \
  c.ex_bg.U5B_out = 0; \
  c.ex_bg.U5D_out = 0; \
  c.ex_bg.U5E_out = 0; \
  c.ex_bg.U5H_out = 0; \
  c.ex_bg.U8T_B.Q_current = 0; \
  c.ex_bg.U8T_B.Preset_bar_previous = 0; \
  c.ex_bg.L8.count_regl = 0; \
  c.ex_bg.L8.count_regh = 0; \
  c.ex_bg.L8.store_LO = 0; \
  c.ex_bg.L8.store_HI = 0; \
  c.ex_bg.L8.one_shot = 0; \
  c.ex_bg.L8.one_shot_clear = 0; \
  c.ex_bg.L8.ena = 0; \
  c.ex_bg.L9.count_regl = 0; \
  c.ex_bg.L9.count_regh = 0; \
  c.ex_bg.L9.store_LO = 0; \
  c.ex_bg.L9.store_HI = 0; \
  c.ex_bg.L9.one_shot = 0; \
  c.ex_bg.L9.one_shot_clear = 0; \
  c.ex_bg.L9.ena = 0; \
  c.ex_bg.L10.count_regl = 0; \
  c.ex_bg.L10.count_regh = 0; \
  c.ex_bg.L10.store_LO = 0; \
  c.ex_bg.L10.store_HI = 0; \
  c.ex_bg.L10.one_shot = 0; \
  c.ex_bg.L10.one_shot_clear = 0; \
  c.ex_bg.L10.ena = 0; \
  c.ex_bg.L11.count_regl = 0; \
  c.ex_bg.L11.count_regh = 0; \
  c.ex_bg.L11.store_LO = 0; \
  c.ex_bg.L11.store_HI = 0; \
  c.ex_bg.L11.one_shot = 0; \
  c.ex_bg.L11.one_shot_clear = 0; \
  c.ex_bg.L11.ena = 0;

`define INIT0_DUT(c) \
  c.U2A_A.q = 0; c.U2A_A.q_immediate = 0; \
  c.U2A_B.q = 0; c.U2A_B.q_immediate = 0; \
  c.U2B_A.q = 0; c.U2B_A.q_immediate = 0; \
  c.rpixelbusH = 0; \
  c.rpixelbusV = 0; \
  c.vramaddr = 0; \
  c.u7K_data = 0; \
  c.vramdata0out = 0; \
  c.Z80A_databus_in = 0; \
  c.clksp_20MHZ = 0; \
  c.clksp_10MHZ = 0; \
  c.clksp_10MHZn = 0; \
  c.AYclk_cen = 0; \
  c.cpuclk_3p33 = 0; \
  c.cpuclk_3p33n = 0; \
  c.ayclk_1p66 = 0; \
  c.SNHI = 0; \
  c.rSSEL = 0; \
  c.fgramaddr = 0; \
  c.U7L = 0; \
  c.U8K = 0; \
  c.fglayeraddr = 0; \
  c.game2UP = 0; \
  c.char_ROMA12 = 0; \
  c.U8L_A76 = 0; \
  c.CD54 = 0; \
  c.Z80A_IO2 = 0; \
  c.spnH4CA = 0; \
  c.spnH8CA = 0; \
  c.U11H_cnt = 0; \
  c.U12H_cnt = 0; \
  c.CHLF = 0; \
  c.sROM_A11 = 0; \
  c.sROM_A10 = 0; \
  c.sROM_A9 = 0; \
  c.CHDN = 0; \
  c.sROM_A4 = 0; \
  c.sROM_A3 = 0; \
  c.sROM_A2 = 0; \
  c.U8H_Q = 0; \
  c.spbitdata_10 = 0; \
  c.spbitdata_11 = 0; \
  c.U9H_A_nq = 0; \
  c.U9F_A_q = 0; \
  c.U9F_B_nq = 0; \
  c.U12P_H0 = 0; \
  c.U12P_CA0 = 0; \
  c.U12P_CA1 = 0; \
  c.U12P_Y2 = 0; \
  c.U12P_BIG = 0; \
  c.U12P_UDPNT = 0; \
  c.U12P_RLINV = 0; \
  c.U12P_UDINV = 0; \
  c.BIG1 = 0; \
  c.UDINV1 = 0; \
  c.sum1 = 0; \
  c.sum2 = 0; \
  c.sum3 = 0; \
  c.sum4 = 0; \
  c.UDPNT = 0; \
  c.BIG2 = 0; \
  c.UDINV2 = 0; \
  c.ERS = 0; \
  c.CD3 = 0; \
  c.CD2 = 0; \
  c.CD1 = 0; \
  c.CD0 = 0; \
  c.U12_Q = 0; \
  c.spramaddrb_10_cnt = 0; \
  c.spramaddrb_11_cnt = 0; \
  c.ZB = 0; \
  c.P = 0; \
  c.spRAMbit0 = 0; \
  c.spRAMsel = 0; \
  c.U11H_cnt2 = 0; \
  c.U12H_cnt2 = 0; \
  c.spramaddr_cntz3 = 0; \
  c.tmrmask = 0; \
  c.tmrcounter = 0; \
  c.IOA0 = 0; \
  c.IOA1 = 0; \
  c.IOA2 = 0; \
  c.IOA3 = 0; \
  c.nCOIN = 0; \
  c.RAMA_WR = 0; \
  c.RAMB_WR = 0; \
  c.nVDSP = 0; \
  c.nHDSP = 0; \
  c.clr_addr = 0; \
  c.sp_clr_addr = 0; \
  c.bg_clr_addr = 0; \
  c.ex_bg.Z80B_databus_in = 0; \
  c.ex_bg.U3K_Q = 0; \
  c.ex_bg.BG4BaddrL = 0; \
  c.ex_bg.BG4BaddrH = 0; \
  c.ex_bg.BG4DaddrL = 0; \
  c.ex_bg.BG4DaddrH = 0; \
  c.ex_bg.BG4EaddrL = 0; \
  c.ex_bg.BG4EaddrH = 0; \
  c.ex_bg.BG4HaddrL = 0; \
  c.ex_bg.BG4HaddrH = 0; \
  c.ex_bg.BG4BaddrL_base = 0; \
  c.ex_bg.BG4DaddrL_base = 0; \
  c.ex_bg.BG4EaddrL_base = 0; \
  c.ex_bg.BG4HaddrL_base = 0; \
  c.ex_bg.U5B_out = 0; \
  c.ex_bg.U5D_out = 0; \
  c.ex_bg.U5E_out = 0; \
  c.ex_bg.U5H_out = 0; \
  c.ex_bg.L8.count_regl = 0; \
  c.ex_bg.L8.count_regh = 0; \
  c.ex_bg.L8.store_LO = 0; \
  c.ex_bg.L8.store_HI = 0; \
  c.ex_bg.L8.one_shot = 0; \
  c.ex_bg.L8.one_shot_clear = 0; \
  c.ex_bg.L8.ena = 0; \
  c.ex_bg.L9.count_regl = 0; \
  c.ex_bg.L9.count_regh = 0; \
  c.ex_bg.L9.store_LO = 0; \
  c.ex_bg.L9.store_HI = 0; \
  c.ex_bg.L9.one_shot = 0; \
  c.ex_bg.L9.one_shot_clear = 0; \
  c.ex_bg.L9.ena = 0; \
  c.ex_bg.L10.count_regl = 0; \
  c.ex_bg.L10.count_regh = 0; \
  c.ex_bg.L10.store_LO = 0; \
  c.ex_bg.L10.store_HI = 0; \
  c.ex_bg.L10.one_shot = 0; \
  c.ex_bg.L10.one_shot_clear = 0; \
  c.ex_bg.L10.ena = 0; \
  c.ex_bg.L11.count_regl = 0; \
  c.ex_bg.L11.count_regh = 0; \
  c.ex_bg.L11.store_LO = 0; \
  c.ex_bg.L11.store_HI = 0; \
  c.ex_bg.L11.one_shot = 0; \
  c.ex_bg.L11.one_shot_clear = 0; \
  c.ex_bg.L11.ena = 0; \
  c.P_d = 0; \
  c.U12H_cnt1_d = 0; \
  c.ex_bg.nr2UP_d = 0; \
  c.ex_bg.U8T_B_q = 0;

// The rewrite starts from the state of the reference at 1 ns, after the X to 0/1
// edges of time 0 (the reference counts one pixel clock edge there); the extra
// registers of the rewrite from the signals they follow.
`define COPY_STATE(d, r) \
  d.U2A_A.q = r.U2A_A.q; \
  d.U2A_A.q_immediate = r.U2A_A.q_immediate; \
  d.U2A_B.q = r.U2A_B.q; \
  d.U2A_B.q_immediate = r.U2A_B.q_immediate; \
  d.U2B_A.q = r.U2B_A.q; \
  d.U2B_A.q_immediate = r.U2B_A.q_immediate; \
  d.rpixelbusH = r.rpixelbusH; \
  d.rpixelbusV = r.rpixelbusV; \
  d.vramaddr = r.vramaddr; \
  d.u7K_data = r.u7K_data; \
  d.vramdata0out = r.vramdata0out; \
  d.Z80A_databus_in = r.Z80A_databus_in; \
  d.clksp_20MHZ = r.clksp_20MHZ; \
  d.clksp_10MHZ = r.clksp_10MHZ; \
  d.clksp_10MHZn = r.clksp_10MHZn; \
  d.AYclk_cen = r.AYclk_cen; \
  d.cpuclk_3p33 = r.cpuclk_3p33; \
  d.cpuclk_3p33n = r.cpuclk_3p33n; \
  d.ayclk_1p66 = r.ayclk_1p66; \
  d.SNHI = r.SNHI; \
  d.rSSEL = r.rSSEL; \
  d.fgramaddr = r.fgramaddr; \
  d.U7L = r.U7L; \
  d.U8K = r.U8K; \
  d.fglayeraddr = r.fglayeraddr; \
  d.game2UP = r.game2UP; \
  d.char_ROMA12 = r.char_ROMA12; \
  d.U8L_A76 = r.U8L_A76; \
  d.CD54 = r.CD54; \
  d.Z80A_IO2 = r.Z80A_IO2; \
  d.spnH4CA = r.spnH4CA; \
  d.spnH8CA = r.spnH8CA; \
  d.U11H_cnt = r.U11H_cnt; \
  d.U12H_cnt = r.U12H_cnt; \
  d.CHLF = r.CHLF; \
  d.sROM_A11 = r.sROM_A11; \
  d.sROM_A10 = r.sROM_A10; \
  d.sROM_A9 = r.sROM_A9; \
  d.CHDN = r.CHDN; \
  d.sROM_A4 = r.sROM_A4; \
  d.sROM_A3 = r.sROM_A3; \
  d.sROM_A2 = r.sROM_A2; \
  d.U8H_Q = r.U8H_Q; \
  d.spbitdata_10 = r.spbitdata_10; \
  d.spbitdata_11 = r.spbitdata_11; \
  d.U9H_A_nq = r.U9H_A_nq; \
  d.U9F_A_q = r.U9F_A_q; \
  d.U9F_B_nq = r.U9F_B_nq; \
  d.U12P_H0 = r.U12P_H0; \
  d.U12P_CA0 = r.U12P_CA0; \
  d.U12P_CA1 = r.U12P_CA1; \
  d.U12P_Y2 = r.U12P_Y2; \
  d.U12P_BIG = r.U12P_BIG; \
  d.U12P_UDPNT = r.U12P_UDPNT; \
  d.U12P_RLINV = r.U12P_RLINV; \
  d.U12P_UDINV = r.U12P_UDINV; \
  d.BIG1 = r.BIG1; \
  d.UDINV1 = r.UDINV1; \
  d.sum1 = r.sum1; \
  d.sum2 = r.sum2; \
  d.sum3 = r.sum3; \
  d.sum4 = r.sum4; \
  d.UDPNT = r.UDPNT; \
  d.BIG2 = r.BIG2; \
  d.UDINV2 = r.UDINV2; \
  d.ERS = r.ERS; \
  d.CD3 = r.CD3; \
  d.CD2 = r.CD2; \
  d.CD1 = r.CD1; \
  d.CD0 = r.CD0; \
  d.U12_Q = r.U12_Q; \
  d.spramaddrb_10_cnt = r.spramaddrb_10_cnt; \
  d.spramaddrb_11_cnt = r.spramaddrb_11_cnt; \
  d.ZB = r.ZB; \
  d.P = r.P; \
  d.spRAMbit0 = r.spRAMbit0; \
  d.spRAMsel = r.spRAMsel; \
  d.U11H_cnt2 = r.U11H_cnt2; \
  d.U12H_cnt2 = r.U12H_cnt2; \
  d.spramaddr_cntz3 = r.spramaddr_cntz3; \
  d.tmrmask = r.tmrmask; \
  d.tmrcounter = r.tmrcounter; \
  d.IOA0 = r.IOA0; \
  d.IOA1 = r.IOA1; \
  d.IOA2 = r.IOA2; \
  d.IOA3 = r.IOA3; \
  d.nCOIN = r.nCOIN; \
  d.RAMA_WR = r.RAMA_WR; \
  d.RAMB_WR = r.RAMB_WR; \
  d.nVDSP = r.nVDSP; \
  d.nHDSP = r.nHDSP; \
  d.clr_addr = r.clr_addr; \
  d.sp_clr_addr = r.sp_clr_addr; \
  d.bg_clr_addr = r.bg_clr_addr; \
  d.ex_bg.Z80B_databus_in = r.ex_bg.Z80B_databus_in; \
  d.ex_bg.U3K_Q = r.ex_bg.U3K_Q; \
  d.ex_bg.BG4BaddrL = r.ex_bg.BG4BaddrL; \
  d.ex_bg.BG4BaddrH = r.ex_bg.BG4BaddrH; \
  d.ex_bg.BG4DaddrL = r.ex_bg.BG4DaddrL; \
  d.ex_bg.BG4DaddrH = r.ex_bg.BG4DaddrH; \
  d.ex_bg.BG4EaddrL = r.ex_bg.BG4EaddrL; \
  d.ex_bg.BG4EaddrH = r.ex_bg.BG4EaddrH; \
  d.ex_bg.BG4HaddrL = r.ex_bg.BG4HaddrL; \
  d.ex_bg.BG4HaddrH = r.ex_bg.BG4HaddrH; \
  d.ex_bg.BG4BaddrL_base = r.ex_bg.BG4BaddrL_base; \
  d.ex_bg.BG4DaddrL_base = r.ex_bg.BG4DaddrL_base; \
  d.ex_bg.BG4EaddrL_base = r.ex_bg.BG4EaddrL_base; \
  d.ex_bg.BG4HaddrL_base = r.ex_bg.BG4HaddrL_base; \
  d.ex_bg.U5B_out = r.ex_bg.U5B_out; \
  d.ex_bg.U5D_out = r.ex_bg.U5D_out; \
  d.ex_bg.U5E_out = r.ex_bg.U5E_out; \
  d.ex_bg.U5H_out = r.ex_bg.U5H_out; \
  d.ex_bg.L8.count_regl = r.ex_bg.L8.count_regl; \
  d.ex_bg.L8.count_regh = r.ex_bg.L8.count_regh; \
  d.ex_bg.L8.store_LO = r.ex_bg.L8.store_LO; \
  d.ex_bg.L8.store_HI = r.ex_bg.L8.store_HI; \
  d.ex_bg.L8.one_shot = r.ex_bg.L8.one_shot; \
  d.ex_bg.L8.one_shot_clear = r.ex_bg.L8.one_shot_clear; \
  d.ex_bg.L8.ena = r.ex_bg.L8.ena; \
  d.ex_bg.L9.count_regl = r.ex_bg.L9.count_regl; \
  d.ex_bg.L9.count_regh = r.ex_bg.L9.count_regh; \
  d.ex_bg.L9.store_LO = r.ex_bg.L9.store_LO; \
  d.ex_bg.L9.store_HI = r.ex_bg.L9.store_HI; \
  d.ex_bg.L9.one_shot = r.ex_bg.L9.one_shot; \
  d.ex_bg.L9.one_shot_clear = r.ex_bg.L9.one_shot_clear; \
  d.ex_bg.L9.ena = r.ex_bg.L9.ena; \
  d.ex_bg.L10.count_regl = r.ex_bg.L10.count_regl; \
  d.ex_bg.L10.count_regh = r.ex_bg.L10.count_regh; \
  d.ex_bg.L10.store_LO = r.ex_bg.L10.store_LO; \
  d.ex_bg.L10.store_HI = r.ex_bg.L10.store_HI; \
  d.ex_bg.L10.one_shot = r.ex_bg.L10.one_shot; \
  d.ex_bg.L10.one_shot_clear = r.ex_bg.L10.one_shot_clear; \
  d.ex_bg.L10.ena = r.ex_bg.L10.ena; \
  d.ex_bg.L11.count_regl = r.ex_bg.L11.count_regl; \
  d.ex_bg.L11.count_regh = r.ex_bg.L11.count_regh; \
  d.ex_bg.L11.store_LO = r.ex_bg.L11.store_LO; \
  d.ex_bg.L11.store_HI = r.ex_bg.L11.store_HI; \
  d.ex_bg.L11.one_shot = r.ex_bg.L11.one_shot; \
  d.ex_bg.L11.one_shot_clear = r.ex_bg.L11.one_shot_clear; \
  d.ex_bg.L11.ena = r.ex_bg.L11.ena; \
  d.pixH = r.pixH; \
  d.pixV = r.pixV; \
  d.cen40cnt = r.cen40cnt; \
  d.cencnt = r.cencnt; \
  d.U10nRCO = r.U10nRCO; \
  d.P_d = r.P[4:1]; \
  d.U12H_cnt1_d = r.U12H_cnt[1]; \
  d.ex_bg.nr2UP_d = r.nr2UP; \
  d.ex_bg.U8T_B_q = r.ex_bg.U8T_B.Q_current; \
  d.ex_bg.SLD_d = r.ex_bg.SLD; \
  d.ex_bg.CDCK_d = r.ex_bg.CDCK; \
  d.ex_bg.SNHI_d = r.SNHI; \
  d.IO1_d = r.IO1; \
  d.IO2_d = r.IO2; \
  d.ex_bg.L8.load_d = !r.ex_bg.SLD[8]; \
  d.ex_bg.L9.load_d = !r.ex_bg.SLD[9]; \
  d.ex_bg.L10.load_d = !r.ex_bg.SLD[10]; \
  d.ex_bg.L11.load_d = !r.ex_bg.SLD[11];

// RAM contents start at 0, as the block RAM.
`define RAM0(c) \
  for (i = 0; i < 2048; i = i + 1) begin \
    c.U6N_VRAM.ram[i] = 0; c.ex_bg.U4V_Z80B_RAM.ram[i] = 0; \
  end \
  for (i = 0; i < 512; i = i + 1) begin \
    c.sprites_10.ram[i] = 0; c.sprites_11.ram[i] = 0; \
  end \
  for (i = 0; i < 128; i = i + 1) c.U11SR.ram[i] = 0; \
  for (i = 0; i < 16; i = i + 1) c.ex_bg.U6UT_BG_RAM.ram[i] = 0;
initial begin
  #0;
  `INIT0_REF(ref)
  `RAM0(ref)
`ifdef DUT
  `INIT0_DUT(dut)
  `RAM0(dut)
  #1;
  `COPY_STATE(dut, ref)
`endif
end

reg reset_n = 0;
integer rcnt = 0;
always @(posedge clk20) begin
  rcnt <= rcnt + 1;
  if (rcnt == 200) reset_n <= 1;
end

// inputs, active low: [8] coin, [7] start 2, [6] start 1, [5] fire 2, [4] fire,
// [3] left, [2] right, [1] down, [0] up
integer frame = 0;
wire coin  = coin_f  >= 0 && frame >= coin_f  && frame < coin_f + hold;
wire start = start_f >= 0 && frame >= start_f && frame < start_f + hold;
wire [8:0] controls = ~{coin, 1'b0, start, 6'b0};
wire [7:0] dip1 = 8'h0A;
wire [7:0] dip2 = 8'h00;

wire [2:0] r_r, g_r;
wire [1:0] b_r;
wire hs_r, vs_r, hb_r, vb_r, pix_r;
wire signed [15:0] snd_r;

ref_exerion_fpga ref(
  .clk_sys(clk20), .clk_sys40(clk40), .clkaudio(clk53),
  .RED(r_r), .GREEN(g_r), .BLUE(b_r), .core_pix_clk(pix_r),
  .H_SYNC(hs_r), .V_SYNC(vs_r), .H_BLANK(hb_r), .V_BLANK(vb_r),
  .RESET_n(reset_n), .pause(1'b0), .FLIP(1'b0), .CONTROLS(controls),
  .DIP1(dip1), .DIP2(dip2),
  .dn_addr(25'd0), .dn_wr(1'b0), .dn_data(8'd0),
  .audio_l(snd_r), .audio_r(),
  .hs_address(16'd0), .hs_data_out(), .hs_data_in(8'd0), .hs_write(1'b0)
);

`ifdef DUT
wire [2:0] r_d, g_d;
wire [1:0] b_d;
wire hs_d, vs_d, hb_d, vb_d;
wire signed [15:0] snd_d;

exerion_fpga dut(
  .clk_sys(clk20), .clk_sys40(clk40), .clkaudio(clk53),
  .RED(r_d), .GREEN(g_d), .BLUE(b_d), .core_pix_clk(),
  .H_SYNC(hs_d), .V_SYNC(vs_d), .H_BLANK(hb_d), .V_BLANK(vb_d),
  .RESET_n(reset_n), .pause(1'b0), .FLIP(1'b0), .CONTROLS(controls),
  .DIP1(dip1), .DIP2(dip2),
  .dn_addr(25'd0), .dn_wr(1'b0), .dn_data(8'd0),
  .audio_l(snd_d), .audio_r(),
  .hs_address(16'd0), .hs_data_out(), .hs_data_in(8'd0), .hs_write(1'b0)
);

// Comparison, mid-cycle: video outputs at each clk_sys40 cycle, CPU address buses and
// sound at each clkaudio cycle. First 10 differences per group printed.
wire [11:0] vid_r = {r_r, g_r, b_r, hs_r, vs_r, hb_r, vb_r};
wire [11:0] vid_d = {r_d, g_d, b_d, hs_d, vs_d, hb_d, vb_d};
wire [47:0] cpu_r = {ref.Z80A_addrbus, ref.ex_bg.Z80B_addrbus, snd_r};
wire [47:0] cpu_d = {dut.Z80A_addrbus, dut.ex_bg.Z80B_addrbus, snd_d};
integer vdiff = 0, cdiff = 0, vcyc = 0;
always @(negedge clk40) if (reset_n) begin
  vcyc = vcyc + 1;
  if (vid_d !== vid_r) begin
    if (vdiff < 10)
      $display("diff video %0t ns frame %0d pixH %0d pixV %0d: dut %h ref %h", $time / 1000,
        frame, ref.pixH, ref.pixV, vid_d, vid_r);
    vdiff = vdiff + 1;
  end
end
always @(negedge clk53) if (reset_n) begin
  if (cpu_d !== cpu_r) begin
    if (cdiff < 10)
      $display("diff cpu %0t ns frame %0d: dut %h ref %h", $time / 1000, frame, cpu_d, cpu_r);
    cdiff = cdiff + 1;
  end
end
`endif

// Reads of the inputs by the reference main CPU (IN1 A000, IN2 A800, IN3 B000) per frame.
integer rd_in1 = 0, rd_in3 = 0;
reg rd_prev = 1;
always @(posedge clk53) begin
  if (!ref.Z80_RD && rd_prev && ref.Z80A_addrbus[15:11] == 5'b10100) rd_in1 = rd_in1 + 1;
  if (!ref.Z80_RD && rd_prev && ref.Z80A_addrbus[15:11] == 5'b10110) rd_in3 = rd_in3 + 1;
  rd_prev = ref.Z80_RD;
end

// reference picture
localparam W = 424, H = 256;
reg [7:0] fb[0:W*H-1];
integer fh, nonblack;
reg [8:0] ph;
reg [7:0] pv, pv_prev = 0;
reg [255:0] fname;
always @(posedge pix_r) begin
  ph = ref.pixH;
  pv = ref.pixV;
  if (ph >= 88) fb[pv*W + (ph - 88)] <= {r_r, g_r, b_r};
  if (pv == 0 && pv_prev == 255) begin
    frame = frame + 1;
    $display("frame %0d at %0t ns, PC area %h, reads IN1 %0d IN3 %0d", frame, $time / 1000,
      ref.Z80A_addrbus, rd_in1, rd_in3);
    rd_in1 = 0; rd_in3 = 0;
    $display("probe: A %h clr %h ZA %h ZB %h ZC %h nH %b nV %b rgb %h BA %h cen %h",
      ref.Z80A_addrbus, ref.clr_addr, ref.ZA, ref.ZB, ref.ZC, ref.nHDSP, ref.nVDSP,
      {r_r, g_r, b_r}, ref.ex_bg.Z80B_addrbus, ref.cencnt);
    if (frame >= dump_f && (frame - dump_f) % every == 0) begin
      $sformat(fname, "frame_%0d.ppm", frame);
      fh = $fopen(fname, "w");
      $fwrite(fh, "P3\n%0d %0d\n7\n", W, H);
      nonblack = 0;
      for (i = 0; i < W*H; i = i + 1) begin
        $fwrite(fh, "%0d %0d %0d\n", fb[i][7:5], fb[i][4:2], {fb[i][1:0], fb[i][1]});
        if (fb[i] != 0) nonblack = nonblack + 1;
      end
      $fclose(fh);
      $display("frame %0d written, %0d non-black pixels", frame, nonblack);
    end
    if (frame >= frames) begin
`ifdef DUT
      $display("RESULT: %0d frames, %0d of %0d video cycles differ, %0d CPU/sound cycles differ",
        frame, vdiff, vcyc, cdiff);
`else
      $display("RESULT: %0d frames", frame);
`endif
      $finish;
    end
  end
  pv_prev = pv;
end

initial begin
  #(64'd1000000 * (frames + 2) * 20);
  $display("RESULT: timeout at frame %0d", frame);
  $finish;
end

endmodule
