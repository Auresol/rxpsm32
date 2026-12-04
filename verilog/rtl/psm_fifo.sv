// psm_fifo.sv — PSM frame: a synchronous FIFO (TX or RX of one SM)
//
// DEPTH words of W bits (DEPTH <= 7: level is 3 bits). The head is combinational (pop_data shows the oldest word
// while not empty). A push when full and a pop when empty are ignored; push and pop in one clock both happen
// (when not full / not empty as the FIFO is at the start of the clock). clear empties the FIFO (the stored words
// are not erased) and wins over a push or pop of the same clock. Join modes (8 words for one direction) are built
// by the block from two of these (PSM-E: interleaved, see psm_e_top.sv).
//
// Slot access (PSM-E FJOIN_RX_PUT / FJOIN_RX_GET: the RX words used as four plain registers): SP ports, each a
// write (slot_we[p], slot_widx, slot_wdata) and a combinational read (slot_ridx -> slot_rdata) of storage word
// idx, outside the queue pointers (the block does not push or pop the FIFO while it uses the slots; DEPTH >= 4).
// Two writes of one word in a clock: the higher port wins; a slot write wins over a push of the same word. A read
// in the clock of a write returns the old word. clear does not erase the words (slots kept). Unused: tie to 0.
// wipe (2026-12-01, owner fold: a change of FJOIN_RX_PUT / FJOIN_RX_GET clears the RX slot words): every storage word
// becomes 0 at the end of the clock; it wins over a push and a slot write of the same clock. It does not move the
// pointers (the block gives clear in the same clock when it wants the queue emptied too). Unused: tie to 0.

`default_nettype none

module psm_fifo #(
    parameter int W     = 32,
    parameter int DEPTH = 4,
    parameter int SP    = 1        // slot ports
) (
    input  wire          clk,
    input  wire          rst_n,
    input  wire          clear,
    input  wire          wipe,
    input  wire          push,
    input  wire [W-1:0]  push_data,
    output wire          full,
    input  wire          pop,
    output wire [W-1:0]  pop_data,
    output wire          empty,
    output wire [2:0]    level,
    // slot ports, port p = bits [p] / [2p +: 2] / [Wp +: W]
    input  wire [SP-1:0]     slot_we,
    input  wire [2*SP-1:0]   slot_widx,
    input  wire [W*SP-1:0]   slot_wdata,
    input  wire [2*SP-1:0]   slot_ridx,
    output logic [W*SP-1:0]  slot_rdata
);

localparam int AW = (DEPTH > 1) ? $clog2(DEPTH) : 1;

logic [W-1:0]  mem [DEPTH];
logic [AW-1:0] wptr;
logic [AW-1:0] rptr;
logic [2:0]    cnt;

wire do_push = push && !full;
wire do_pop  = pop && !empty;

assign full     = (cnt == 3'(DEPTH));
assign empty    = (cnt == 3'd0);
assign level    = cnt;
assign pop_data = mem[rptr];

function automatic logic [AW-1:0] inc(input logic [AW-1:0] p);
    inc = (p == AW'(DEPTH - 1)) ? '0 : p + 1'b1;
endfunction

// Storage without reset (data only; the pointers say what is valid)
always_ff @(posedge clk) begin
    if (wipe) begin
        for (int i = 0; i < DEPTH; i++)
            mem[i] <= '0;
    end else begin
        if (do_push && !clear)
            mem[wptr] <= push_data;
        for (int p = 0; p < SP; p++)
            if (slot_we[p])
                mem[AW'(slot_widx[2*p +: 2])] <= slot_wdata[W*p +: W];
    end
end

always_comb begin
    for (int p = 0; p < SP; p++)
        slot_rdata[W*p +: W] = mem[AW'(slot_ridx[2*p +: 2])];
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        wptr <= '0;
        rptr <= '0;
        cnt  <= 3'd0;
    end else if (clear) begin
        wptr <= '0;
        rptr <= '0;
        cnt  <= 3'd0;
    end else begin
        if (do_push) wptr <= inc(wptr);
        if (do_pop)  rptr <= inc(rptr);
        case ({do_push, do_pop})
            2'b10:   cnt <= cnt + 3'd1;
            2'b01:   cnt <= cnt - 3'd1;
            default: ;
        endcase
    end
end

endmodule

`default_nettype wire
