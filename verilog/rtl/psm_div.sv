// psm_div.sv — PSM frame: the SM clock divider (PSM-E fractional INT 16 + FRAC 8; PSM-L integer, FRAC_W = 0)
//
// tick is a one-clock enable: the SM advances in a clock where tick is 1. Divide by div_int + div_frac / 2^FRAC_W
// system clocks; div_int 0 means 2^INT_W. The fraction is accumulated: every period load (a tick or a restart) adds
// div_frac to the accumulator, and the carry of that addition makes the period being loaded one clock longer.
// 2.5 gives periods 2, 3, 2, 3, ... from the start: after a restart (the restart loads the first period, 2, and
// acc = frac) and after reset (the first enabled clock ticks and loads 2 with acc 0 + frac). BUG-0227: the restart
// used to clear the accumulator without adding the fraction, so the first two periods after it were 2, 2.
// 1.0 ticks every clock. en 0 holds the phase and gives no tick (a disabled or paused SM keeps its state).
// restart: no tick in its clock, the next tick comes div_int (+ carry) clocks later, so SMs restarted together
// with the same divider tick together. After reset the first enabled clock ticks.
// div_int / div_frac are read when a period is loaded (at a tick or a restart): a new divider applies from the
// next period.

`default_nettype none

module psm_div #(
    parameter int INT_W  = 16,
    parameter int FRAC_W = 8     // 0: integer only (div_frac is then 1 bit, ignored)
) (
    input  wire                                clk,
    input  wire                                rst_n,
    input  wire                                en,
    input  wire                                restart,
    input  wire [INT_W-1:0]                    div_int,
    input  wire [((FRAC_W > 0) ? FRAC_W : 1)-1:0] div_frac,
    output wire                                tick
);

logic [INT_W:0] cnt;    // clocks left in this period, 1 = this clock ticks
logic           carry;  // the fraction carries into the period loaded now (at a tick or a restart)

wire [INT_W:0] int_eff = (div_int == '0) ? {1'b1, {INT_W{1'b0}}} : {1'b0, div_int};

assign tick = en && !restart && (cnt == (INT_W + 1)'(1));

generate
    if (FRAC_W > 0) begin : g_frac
        logic [FRAC_W-1:0] acc;
        // a restart loads the first period from an empty accumulator: 0 + div_frac never carries
        wire  [FRAC_W:0]   sum = {1'b0, (restart ? {FRAC_W{1'b0}} : acc)} + {1'b0, div_frac};
        assign carry = sum[FRAC_W];
        always_ff @(posedge clk or negedge rst_n) begin
            if (!rst_n)                acc <= '0;
            else if (restart || tick)  acc <= sum[FRAC_W-1:0];
        end
    end else begin : g_int
        assign carry = 1'b0;
        /* verilator lint_off UNUSEDSIGNAL */
        wire unused_frac = |div_frac;
        /* verilator lint_on UNUSEDSIGNAL */
    end
endgenerate

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        cnt <= (INT_W + 1)'(1);
    else if (restart)
        cnt <= int_eff + {{INT_W{1'b0}}, carry};
    else if (tick)
        cnt <= int_eff + {{INT_W{1'b0}}, carry};
    else if (en)
        cnt <= cnt - 1'b1;
end

endmodule

`default_nettype wire
