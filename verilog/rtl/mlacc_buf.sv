// mlacc_buf: one activation buffer of the ML accelerator mlacc (doc/mlacc_buf.yaml, todo/ml-accel/README.md). Hand-written,
// no GENERATE markers. Owner 2026-12-03: the size is a parameter (mlacc: BUFA 256, BUFB 64).
//
// BYTES signed int8 activations (byte b = activation b). One write port and one read port:
//   write  wr_en with wr_word 1: the 4 bytes of wr_data go to the word at wr_addr with its low 2 bits ignored (byte
//          4i + k <- wr_data[8k +: 8]): inputs loaded from the mailbox or memory, 4 per clock
//          wr_en with wr_word 0: wr_data[7:0] goes to byte wr_addr: one output of a finished row (mlacc_dp row_q)
//   read   rd_data = bytes 16 * rd_chunk .. 16 * rd_chunk + 15, byte 16c + j at [8j +: 8] (the lane order of mlacc_dp
//          in_act); combinational from the flops, so a read in the clock of a write returns the old bytes
// The storage has no reset (flops without reset are smaller): a byte reads undefined until it is written, and the
// sequencer writes every byte a layer reads before that layer runs.
// BYTES must be a multiple of 16 and at least 32 (rd_chunk is at least 1 bit wide).

`default_nettype none

module mlacc_buf #(
    parameter int BYTES = 256,
    parameter int AW    = $clog2(BYTES),     // do not modify
    parameter int CW    = $clog2(BYTES / 16) // do not modify
) (
    input  wire          clk,

    input  wire          wr_en,     // write this clock
    input  wire          wr_word,   // 1: 4 bytes to the word at wr_addr (low 2 bits ignored); 0: wr_data[7:0] to byte wr_addr
    input  wire [AW-1:0] wr_addr,   // byte address
    input  wire [31:0]   wr_data,

    input  wire [CW-1:0] rd_chunk,  // 16-byte chunk to read
    output wire [127:0]  rd_data    // its 16 bytes, byte j of the chunk at [8j +: 8]
);

    reg [7:0] mem [0:BYTES-1];

    // One write process for the whole array (BUG-0266: four processes, one per byte lane, made Vivado build the array as
    // chained LUT logic with combinational loops). The byte addresses are sized expressions (no Verilator width warning).
    always @(posedge clk) begin
        if (wr_en) begin
            if (wr_word) begin
                mem[{wr_addr[AW-1:2], 2'd0}] <= wr_data[7:0];
                mem[{wr_addr[AW-1:2], 2'd1}] <= wr_data[15:8];
                mem[{wr_addr[AW-1:2], 2'd2}] <= wr_data[23:16];
                mem[{wr_addr[AW-1:2], 2'd3}] <= wr_data[31:24];
            end else begin
                mem[wr_addr] <= wr_data[7:0];
            end
        end
    end

    genvar j;
    generate
        for (j = 0; j < 16; j = j + 1) begin : g_rd
            localparam [3:0] JB = j;
            assign rd_data[8 * j +: 8] = mem[{rd_chunk, JB}];
        end
    endgenerate

endmodule

`default_nettype wire
