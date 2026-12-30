//-------------------------------------------------------------------------------
// ROM in LUTs with contents from a $readmemh file, for the Basys 3 build
//-------------------------------------------------------------------------------
//
// 12/29/2026: initial Basys 3 release by Red~Bote
//
//-------------------------------------------------------------------------------
// License: MIT (see basys3/LICENSE)
//-------------------------------------------------------------------------------
//
// 2^AW words of DW bits, read latency 1 clock. For ROMs that do not fit in the block
// RAM: 8 KB take about 1000 LUTs. ROMs in block RAM: rom_mem.v.
//
//-------------------------------------------------------------------------------

module rom_lut #(
    parameter AW = 13,
    parameter DW = 8,
    parameter MEM_FILE = "none"
) (
    input               clk,
    input      [AW-1:0] addr,
    output reg [DW-1:0] q
);

    (* rom_style = "distributed" *) reg [DW-1:0] mem [0:(1 << AW)-1];

    initial $readmemh(MEM_FILE, mem);

    always @(posedge clk)
        q <= mem[addr];

endmodule
