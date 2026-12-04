// psm_store.sv — PSM frame: the program store (shared by PSM-E and PSM-L)
//
// DEPTH words of W bits in flops, one write port (the bus) and RPORTS combinational read ports (same clock): one per
// SM in both types (RPORTS = 2), both SMs fetch every clock (todo/spec-questions.md, PSM frame and "PSM clock and
// timing"). The store is WRITE-ONLY from the bus (owner 2026-12-01, as the RP2040): no bus read-back port. The read address is 7 bits (the encoding reserves the 7th PC bit, 128 words later): an
// address >= DEPTH reads 0. The store has NO reset (owner 2026-12-01, both PSM types; saves ~20% of the storage
// cells and the 2048 + 1024 reset wires; to become a declared no-reset store when the new register declarations
// land): its content after reset is undefined until the bus writes a word. Firmware
// loads the program before it enables an SM. Opcode 0 stays illegal in both types (a word written 0 stops the SM on
// its fetch). The engines fetch every clock, also while disabled; they use the word only while the SM runs (the
// debug read-out SMn_INSTR may show garbage, X in simulation, for an unwritten word).
// A read in the clock of a write to the same word returns the old word.
// Whether a write is allowed while an SM runs is decided by the block (PSM-E: anytime; PSM-L: refused while enabled).

`default_nettype none

module psm_store #(
    parameter int W      = 32,
    parameter int DEPTH  = 64,     // <= 128 (the read address is 7 bits)
    parameter int AW     = 6,      // write address width (6: 64 words, 7: 128)
    parameter int RPORTS = 2
) (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  wr_en,
    input  wire [AW-1:0]         wr_addr,
    input  wire [W-1:0]          wr_data,
    input  wire [RPORTS*7-1:0]   rd_addr,   // port p = rd_addr[7p +: 7]
    output logic [RPORTS*W-1:0]  rd_data    // port p = rd_data[Wp +: W]
);

localparam int RAW = (DEPTH > 1) ? $clog2(DEPTH) : 1;   // read index width inside the 7-bit port address

logic [W-1:0] mem [DEPTH];

// No reset: plain storage flops (rst_n kept in the port list for the frame's uniform hookup, unused)
/* verilator lint_off UNUSEDSIGNAL */
wire unused_rst_n = rst_n;
/* verilator lint_on UNUSEDSIGNAL */

always_ff @(posedge clk) begin
    if (wr_en && (32'(wr_addr) < DEPTH))
        mem[wr_addr] <= wr_data;
end

always_comb begin
    for (int p = 0; p < RPORTS; p++) begin
        if (32'(rd_addr[7*p +: 7]) < DEPTH)
            rd_data[W*p +: W] = mem[rd_addr[7*p +: RAW]];
        else
            rd_data[W*p +: W] = '0;
    end
end

endmodule

`default_nettype wire
