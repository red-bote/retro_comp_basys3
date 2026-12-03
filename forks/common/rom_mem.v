//-------------------------------------------------------------------------------
// Dual-port ROM with contents from a $readmemh file, for Basys 3 builds
//-------------------------------------------------------------------------------
//
// 11/11/2026: initial Basys 3 release by Red~Bote
//
//-------------------------------------------------------------------------------
// License: MIT (see LICENSE)
//-------------------------------------------------------------------------------
//
// DEPTH words of DW bits in a 2^AW address range, loaded from MEM_FILE at synthesis.
// Reads at or beyond DEPTH give 0. Read latency 1 clock, clock enable per port.
//
// XPM = 0 (default): ROM inferred from an array. Vivado maps it to block RAM, or to
// LUTs when small, and analyses its contents. Much faster than VHDL constant tables
// (DK Jr: over an hour as constants), but slow for a large ROM: 55 KB took 20 min.
//
// XPM = 1: Xilinx parameterized macro, MEMORY_OPTIMIZATION "false", so Vivado maps
// the file to block RAM without that analysis (the same 55 KB: 16 s). It always uses
// block RAM, and a DEPTH that is not a power of two takes the block RAM of the next
// power of two. PORT_B = 1: xpm_memory_dprom. PORT_B = 0: xpm_memory_sprom, q_b is 0.
// Vivado 2020.2 crashes on an xpm_memory_dprom whose port B is unused: use PORT_B = 0
// for a single-port ROM.
//
//-------------------------------------------------------------------------------

module rom_mem #(
    parameter AW = 16,
    parameter DW = 8,
    parameter DEPTH = 65536,
    parameter MEM_FILE = "none",
    parameter XPM = 0,
    parameter PORT_B = 1
) (
    input           clk_a,
    input           en_a,
    input  [AW-1:0] addr_a,
    output [DW-1:0] q_a,
    input           clk_b,
    input           en_b,
    input  [AW-1:0] addr_b,
    output [DW-1:0] q_b
);

generate
if (!XPM) begin : g_inferred

    reg [DW-1:0] mem [0:DEPTH-1];
    reg [DW-1:0] ra;
    reg [DW-1:0] rb;

    initial $readmemh(MEM_FILE, mem);

    always @(posedge clk_a)
        if (en_a) ra <= (addr_a < DEPTH) ? mem[addr_a] : {DW{1'b0}};

    always @(posedge clk_b)
        if (en_b) rb <= (addr_b < DEPTH) ? mem[addr_b] : {DW{1'b0}};

    assign q_a = ra;
    assign q_b = rb;

end else begin : g_xpm

    wire [DW-1:0] da;
    wire [DW-1:0] db;
    // Address at or beyond DEPTH, registered with the read.
    reg beyond_a = 1'b0;
    reg beyond_b = 1'b0;

    if (PORT_B) begin : g_dp

        xpm_memory_dprom #(
            .ADDR_WIDTH_A(AW),
            .ADDR_WIDTH_B(AW),
            .AUTO_SLEEP_TIME(0),
            .CLOCKING_MODE("independent_clock"),
            .ECC_MODE("no_ecc"),
            .MEMORY_INIT_FILE(MEM_FILE),
            .MEMORY_INIT_PARAM(""),
            .MEMORY_OPTIMIZATION("false"),
            .MEMORY_PRIMITIVE("block"),
            .MEMORY_SIZE(DEPTH * DW),
            .MESSAGE_CONTROL(0),
            .READ_DATA_WIDTH_A(DW),
            .READ_DATA_WIDTH_B(DW),
            .READ_LATENCY_A(1),
            .READ_LATENCY_B(1),
            .READ_RESET_VALUE_A("0"),
            .READ_RESET_VALUE_B("0"),
            .RST_MODE_A("SYNC"),
            .RST_MODE_B("SYNC"),
            .USE_MEM_INIT(1),
            .WAKEUP_TIME("disable_sleep")
        ) mem (
            .clka(clk_a),
            .ena(en_a),
            .addra(addr_a),
            .douta(da),
            .regcea(1'b1),
            .rsta(1'b0),
            .clkb(clk_b),
            .enb(en_b),
            .addrb(addr_b),
            .doutb(db),
            .regceb(1'b1),
            .rstb(1'b0),
            .sleep(1'b0),
            .injectsbiterra(1'b0),
            .injectdbiterra(1'b0),
            .injectsbiterrb(1'b0),
            .injectdbiterrb(1'b0),
            .sbiterra(),
            .dbiterra(),
            .sbiterrb(),
            .dbiterrb()
        );

    end else begin : g_sp

        xpm_memory_sprom #(
            .ADDR_WIDTH_A(AW),
            .AUTO_SLEEP_TIME(0),
            .ECC_MODE("no_ecc"),
            .MEMORY_INIT_FILE(MEM_FILE),
            .MEMORY_INIT_PARAM(""),
            .MEMORY_OPTIMIZATION("false"),
            .MEMORY_PRIMITIVE("block"),
            .MEMORY_SIZE(DEPTH * DW),
            .MESSAGE_CONTROL(0),
            .READ_DATA_WIDTH_A(DW),
            .READ_LATENCY_A(1),
            .READ_RESET_VALUE_A("0"),
            .RST_MODE_A("SYNC"),
            .USE_MEM_INIT(1),
            .WAKEUP_TIME("disable_sleep")
        ) mem (
            .clka(clk_a),
            .ena(en_a),
            .addra(addr_a),
            .douta(da),
            .regcea(1'b1),
            .rsta(1'b0),
            .sleep(1'b0),
            .injectsbiterra(1'b0),
            .injectdbiterra(1'b0),
            .sbiterra(),
            .dbiterra()
        );

        assign db = {DW{1'b0}};

    end

    always @(posedge clk_a)
        if (en_a) beyond_a <= (addr_a >= DEPTH);

    always @(posedge clk_b)
        if (en_b) beyond_b <= (addr_b >= DEPTH);

    assign q_a = beyond_a ? {DW{1'b0}} : da;
    assign q_b = beyond_b ? {DW{1'b0}} : db;

end
endgenerate

endmodule
