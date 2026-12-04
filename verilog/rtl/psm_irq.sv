// psm_irq.sv — PSM frame: the interrupt block (INTR, IRQ0/IRQ1 with INTE / INTF / INTS)
//
// N sources. set = sticky sources (latched until written 1 in w1c; a set in the clock of the clear wins);
// level_src = live sources, ORed into INTR without latching (FIFO levels, flags the block keeps itself).
// INTR = sticky | level_src; INTSn = (INTR | INTFn) & INTEn; IRQn high while INTSn is not 0 (combinational, as the
// PIO's lines).

`default_nettype none

module psm_irq #(
    parameter int N = 8
) (
    input  wire          clk,
    input  wire          rst_n,
    input  wire [N-1:0]  set,
    input  wire [N-1:0]  level_src,
    input  wire [N-1:0]  w1c,
    input  wire [N-1:0]  inte0,
    input  wire [N-1:0]  inte1,
    input  wire [N-1:0]  intf0,
    input  wire [N-1:0]  intf1,
    output wire [N-1:0]  intr,
    output wire [N-1:0]  ints0,
    output wire [N-1:0]  ints1,
    output wire          irq0,
    output wire          irq1
);

logic [N-1:0] sticky;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        sticky <= '0;
    else
        sticky <= (sticky & ~w1c) | set;
end

assign intr  = sticky | level_src;
assign ints0 = (intr | intf0) & inte0;
assign ints1 = (intr | intf1) & inte1;
assign irq0  = |ints0;
assign irq1  = |ints1;

endmodule

`default_nettype wire
