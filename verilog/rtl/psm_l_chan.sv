// psm_l_chan.sv — PSM-L output stage: 8 channels.
//
// Per channel c (owner SM o = owner[c]):
//   mode (owner's active MODE[2c+1:2c]): 0 PWM (counter_o < cmp_o[c]),
//   1 forced low, 2 forced high, 3 off (OE 0).
// Pair p (channels 2p / 2p+1) with pair_en[p]: complementary. Channel 2p's
// owner, mode and compare drive BOTH: 2p = ref, 2p+1 = NOT ref, with dead time
// dt[p] (owner of 2p's prescaled ticks) inserted on every rising edge of either
// output (both outputs low in between). Mode off = both OE 0; low = 2p low,
// 2p+1 high; high = 2p high, 2p+1 low. Channel 2p+1's own cmp/mode are unused.
// Inhibit: force_sync[c] (from the latches) puts the safe state on the channel
// (after the dead time logic, so a forced channel never waits for it).
// The result is registered (glitch-free outputs, one clock).
// ASYNC PATH: force_async[c] (combinational from the trip pad) overrides the
// registered value with the safe state, after the flops: see psm_l_trip.

`default_nettype none

module psm_l_chan (
    input  wire         clk,
    input  wire         rst_n,

    input  wire [7:0]   owner,        // bit c = 1: SM1 owns channel c
    input  wire [15:0]  counter0,
    input  wire [15:0]  counter1,
    input  wire [127:0] cmp0,         // SM0 active compares
    input  wire [127:0] cmp1,
    input  wire [15:0]  mode0,        // SM0 active modes
    input  wire [15:0]  mode1,
    input  wire [1:0]   tick,         // prescaler ticks SM0 / SM1 (dead time unit)

    input  wire [3:0]   pair_en,
    input  wire [31:0]  dt,           // [8p+7:8p] dead time of pair p, prescaled ticks

    input  wire [15:0]  safe,         // [2c+1:2c] 0 low, 1 high, 2/3 off
    input  wire [7:0]   force_sync,
    input  wire [7:0]   force_async,  // ASYNC PATH, combinational

    output wire [7:0]   ch_out,
    output wire [7:0]   ch_oe,
    output wire [7:0]   lvl_q,        // registered levels before the async override
    output wire [7:0]   oe_q
);

    // ------------------------------------------------ raw level per channel
    logic [7:0] raw_lvl, raw_oe;
    always_comb begin
        for (int c = 0; c < 8; c++) begin
            logic [15:0] cn, cm;
            logic [1:0]  md;
            cn = owner[c] ? counter1 : counter0;
            cm = owner[c] ? cmp1[16*c +: 16] : cmp0[16*c +: 16];
            md = owner[c] ? mode1[2*c +: 2] : mode0[2*c +: 2];
            case (md)
                2'd0:    begin raw_lvl[c] = (cn < cm); raw_oe[c] = 1'b1; end
                2'd1:    begin raw_lvl[c] = 1'b0;      raw_oe[c] = 1'b1; end
                2'd2:    begin raw_lvl[c] = 1'b1;      raw_oe[c] = 1'b1; end
                default: begin raw_lvl[c] = 1'b0;      raw_oe[c] = 1'b0; end
            endcase
        end
    end

    // ---------------------------------------------- pairing + dead time
    logic [7:0] pr_lvl, pr_oe;
    genvar p;
    generate
        for (p = 0; p < 4; p++) begin : g_pair
            wire       ref_l = raw_lvl[2*p];
            wire       ref_e = raw_oe[2*p];
            wire       ptick = owner[2*p] ? tick[1] : tick[0];
            wire [7:0] d     = dt[8*p +: 8];
            logic       prev;
            logic [7:0] dcnt;
            wire        same = (ref_l == prev);
            // dcnt: ticks seen since the last change of ref (saturating at d)
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    prev <= 1'b0;
                    dcnt <= 8'd0;
                end else begin
                    prev <= ref_l;
                    if (!same)
                        dcnt <= ptick ? 8'd1 : 8'd0;
                    else if (ptick && dcnt < d)
                        dcnt <= dcnt + 8'd1;
                end
            end
            wire ok = (d == 8'd0) | (same & (dcnt >= d));
            always_comb begin
                if (pair_en[p]) begin
                    pr_lvl[2*p]   =  ref_l & ok;
                    pr_lvl[2*p+1] = ~ref_l & ok;
                    pr_oe[2*p]    = ref_e;
                    pr_oe[2*p+1]  = ref_e;
                end else begin
                    pr_lvl[2*p]   = raw_lvl[2*p];
                    pr_lvl[2*p+1] = raw_lvl[2*p+1];
                    pr_oe[2*p]    = raw_oe[2*p];
                    pr_oe[2*p+1]  = raw_oe[2*p+1];
                end
            end
        end
    endgenerate

    // ------------------------------------------------- safe state forcing
    logic [7:0] safe_lvl, safe_oe;
    always_comb
        for (int c = 0; c < 8; c++) begin
            safe_lvl[c] = (safe[2*c +: 2] == 2'd1);
            safe_oe[c]  = ~safe[2*c+1];
        end

    logic [7:0] out_q, oen_q;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            out_q <= 8'h00;
            oen_q <= 8'h00;          // reset: undriven until the first clock
        end else begin
            out_q <= (force_sync & safe_lvl) | (~force_sync & pr_lvl);
            oen_q <= (force_sync & safe_oe)  | (~force_sync & pr_oe);
        end
    end

    assign lvl_q = out_q;
    assign oe_q  = oen_q;

    // *** ASYNCHRONOUS TRIP PATH: combinational override after the flops ***
    assign ch_out = (force_async & safe_lvl) | (~force_async & out_q);
    assign ch_oe  = (force_async & safe_oe)  | (~force_async & oen_q);

endmodule

`default_nettype wire
