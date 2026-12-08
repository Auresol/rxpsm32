// Scheduled lane state, complementary dead time, direct lane selection,
// and a common trip override. Lane c is owned by SM c/8 and indexed by c%8.

`default_nettype none

module psm_l_chan #(
    parameter int NCH = 32,
    parameter int NSM = 4
) (
    input  wire              clk,
    input  wire              rst_n,

    // Per channel configuration (CHc_CFG)
    input  wire [NCH-1:0]    direct_mask,
    input  wire [NCH-1:0]    direct_level,
    input  wire [NCH-1:0]    direct_oe,
    input  wire [2*NCH-1:0]  safe,         // [2c+1:2c] 0 low, 1 high, 2/3 off

    // Per SM n: the stage bus, the commit / boundary pulses, the counter and the tick
    input  wire [NSM-1:0]    stage_we,
    input  wire [4*NSM-1:0]  stage_slot,   // [4n+3:4n]
    input  wire [64*NSM-1:0] stage_val,    // [64n+63:64n]
    input  wire [NSM-1:0]    load,         // commit accepted: STAGED -> PENDING of the SM's channels
    input  wire [NSM-1:0]    take,         // boundary with a pending set: PENDING -> ACTIVE
    input  wire [16*NSM-1:0] counter,      // [16n+15:16n]
    input  wire [NSM-1:0]    tick,         // prescaler ticks (dead time unit)

    input  wire [NCH/2-1:0]  pair_en,
    input  wire [4*NCH-1:0]  dt,           // [8p+7:8p] dead time of pair p, prescaled ticks

    input  wire [NCH-1:0]    force_sync,
    input  wire [NCH-1:0]    force_async,  // ASYNC PATH, combinational

    output wire [NCH-1:0]    ch_out,
    output wire [NCH-1:0]    ch_oe,
    output wire [NCH-1:0]    lvl_q,        // registered levels before the async override
    output wire [NCH-1:0]    oe_q,
    output wire [16*NCH-1:0] cmp_a,        // [16c+15:16c] active compare of channel c (CHc_STATUS)
    output wire [2*NCH-1:0]  mode_a        // [2c+1:2c] active mode of channel c
);

    localparam logic [3:0] SLOT_CMP_LO = 4'd9;
    localparam logic [3:0] SLOT_CMP_HI = 4'd10;
    localparam logic [3:0] SLOT_MODE = 4'd14;

    // ------------------------------------------------ per channel: the sets and the raw level
    logic [NCH-1:0] raw_lvl, raw_oe;
    genvar c;
    generate
        for (c = 0; c < NCH; c++) begin : g_ch
            localparam int OWNER = c / 8;
            localparam int LANE = c % 8;
            wire        we  = stage_we[OWNER] & ~direct_mask[c];
            wire [3:0]  sl  = stage_slot[4*OWNER +: 4];
            wire [63:0] val = stage_val[64*OWNER +: 64];
            wire        hit_cmp = we & (sl == 4'(LANE + 1));
            wire        hit_group = we & (sl == ((LANE < 4) ? SLOT_CMP_LO : SLOT_CMP_HI));
            wire        hit_mode = we & (sl == SLOT_MODE);
            wire [1:0]  mval = val[2*LANE +: 2];

            logic [15:0] cmp_s, cmp_p, cmp_q;
            logic [1:0]  mode_s, mode_p, mode_q;
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    cmp_s <= 16'd0;  cmp_p <= 16'd0;  cmp_q <= 16'd0;
                    mode_s <= 2'd0;  mode_p <= 2'd0;  mode_q <= 2'd0;
                end else begin
                    if (hit_cmp || hit_group)
                        cmp_s <= hit_group ? val[16*(LANE % 4) +: 16] : val[15:0];
                    if (hit_mode) mode_s <= mval;
                    if (take[OWNER]) begin
                        cmp_q  <= cmp_p;
                        mode_q <= mode_p;
                    end
                    if (load[OWNER]) begin
                        cmp_p  <= cmp_s;
                        mode_p <= mode_s;
                    end
                end
            end
            assign cmp_a[16*c +: 16] = cmp_q;
            assign mode_a[2*c +: 2]  = mode_q;

            wire [15:0] cn = counter[16*OWNER +: 16];
            always_comb begin
                case (mode_q)
                    2'd0:    begin raw_lvl[c] = (cn < cmp_q); raw_oe[c] = 1'b1; end
                    2'd1:    begin raw_lvl[c] = 1'b0;         raw_oe[c] = 1'b1; end
                    2'd2:    begin raw_lvl[c] = 1'b1;         raw_oe[c] = 1'b1; end
                    default: begin raw_lvl[c] = 1'b0;         raw_oe[c] = 1'b0; end
                endcase
            end
        end
    endgenerate

    // ---------------------------------------------- pairing + dead time
    logic [NCH-1:0] pr_lvl, pr_oe;
    genvar p;
    generate
        for (p = 0; p < NCH/2; p++) begin : g_pair
            wire       ref_l = raw_lvl[2*p];
            wire       ref_e = raw_oe[2*p];
            wire       ptick = tick[p / 4];
            wire [7:0] d     = dt[8*p +: 8];
            logic       prev;
            logic [7:0] dcnt;
            // req-psml-24 (owner 2026-12-04): the start of driving counts as a change. A pair taken over from reset or from the
            // safe state (a latch force of either channel just released: the first clock with no force) holds both outputs 0
            // for D ticks, the tick of that clock counted, like a change of ref. D 0 holds nothing. Reset counts as forced.
            wire        pforce = force_sync[2*p] | force_sync[2*p+1];
            logic       pforce_q;
            wire        takeover = ~pforce & pforce_q;
            wire        same = (ref_l == prev) & ~takeover;
            // dcnt: ticks seen since the last change of ref (saturating at d)
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    prev <= 1'b0;
                    dcnt <= 8'd0;
                    pforce_q <= 1'b1;
                end else begin
                    prev <= ref_l;
                    pforce_q <= pforce;
                    if (!same)
                        dcnt <= ptick ? 8'd1 : 8'd0;
                    else if (ptick && dcnt < d)
                        dcnt <= dcnt + 8'd1;
                end
            end
            wire ok = (d == 8'd0) | (same & (dcnt >= d));
            always_comb begin
                if (pair_en[p] && !(|direct_mask[2*p +: 2])) begin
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
    logic [NCH-1:0] safe_lvl, safe_oe;
    always_comb
        for (int k = 0; k < NCH; k++) begin
            safe_lvl[k] = (safe[2*k +: 2] == 2'd1);
            safe_oe[k]  = ~safe[2*k+1];
        end

    wire [NCH-1:0] lane_level = (direct_mask & direct_level) | (~direct_mask & pr_lvl);
    wire [NCH-1:0] lane_oe = (direct_mask & direct_oe) | (~direct_mask & pr_oe);
    logic [NCH-1:0] out_q, oen_q;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            out_q <= '0;
            oen_q <= '0;             // reset: undriven until the first clock
        end else begin
            out_q <= (force_sync & safe_lvl) | (~force_sync & lane_level);
            oen_q <= (force_sync & safe_oe)  | (~force_sync & lane_oe);
        end
    end

    assign lvl_q = out_q;
    assign oe_q  = oen_q;

    // *** ASYNCHRONOUS TRIP PATH: combinational override after the flops ***
    assign ch_out = (force_async & safe_lvl) | (~force_async & out_q);
    assign ch_oe  = (force_async & safe_oe)  | (~force_async & oen_q);

endmodule

`default_nettype wire
