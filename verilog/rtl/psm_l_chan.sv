// psm_l_chan.sv — PSM-L output stage: 24 channels, each holding its own compare and mode sets (adr
// peripherals/psm-l-one-block-4sm-24ch, owner 2026-12-03).
//
// Per channel c: CHc_CFG gives the owner SM o (0-3), the local slot index L (0-11; 12-15 = reachable by no stage)
// and the safe state. The channel keeps STAGED / PENDING / ACTIVE copies of its compare (16 bits) and mode (2 bits):
//   - a stage write of SM o with slot cmp<L> (slot L + 1) writes the staged compare; slot mode_lo (14) writes the staged
//     mode from bits 2L+1:2L of the staged word when L < 8, slot mode_hi (15) from bits 2(L-8)+1:2(L-8) when 8 <= L < 12;
//   - load[o] (the owner's commit accepted) copies STAGED to PENDING; take[o] (the owner's period boundary with a pending
//     set) copies PENDING to ACTIVE. Both in one clock: ACTIVE takes the old PENDING, PENDING the STAGED (as the old
//     per-SM scheduler). A stage of another SM, or of a slot that is not this channel's, changes nothing here.
//   - mode (ACTIVE): 0 PWM (counter_o < cmp), 1 forced low, 2 forced high, 3 off (OE 0).
// Pair p (channels 2p / 2p+1, p 0-11) with pair_en[p]: complementary. Channel 2p's owner, mode and compare drive BOTH:
// 2p = ref, 2p+1 = NOT ref, with dead time dt[p] (prescaled ticks of channel 2p's owner) inserted on every rising edge
// of either output (both outputs low in between). Mode off = both OE 0; low = 2p low, 2p+1 high; high = 2p high,
// 2p+1 low. Channel 2p+1's own compare and mode are unused while paired.
// Inhibit: force_sync[c] (from the latches) puts the safe state on the channel (after the dead time logic, so a forced
// channel never waits for it). The result is registered (glitch-free outputs, one clock).
// ASYNC PATH: force_async[c] (combinational from the trip pad) overrides the registered value with the safe state,
// after the flops: see psm_l_trip.
// Reset: compare 0, mode PWM in every set (req-psml-20): an owned channel of an enabled SM drives 0 % PWM.

`default_nettype none

module psm_l_chan #(
    parameter int NCH = 24,
    parameter int NSM = 4
) (
    input  wire              clk,
    input  wire              rst_n,

    // Per channel configuration (CHc_CFG)
    input  wire [2*NCH-1:0]  owner,        // [2c+1:2c] the owner SM of channel c
    input  wire [4*NCH-1:0]  local_idx,    // [4c+3:4c] the owner's local slot index of channel c (12-15: none)
    input  wire [2*NCH-1:0]  safe,         // [2c+1:2c] 0 low, 1 high, 2/3 off

    // Per SM n: the stage bus, the commit / boundary pulses, the counter and the tick
    input  wire [NSM-1:0]    stage_we,
    input  wire [4*NSM-1:0]  stage_slot,   // [4n+3:4n]
    input  wire [16*NSM-1:0] stage_val,    // [16n+15:16n]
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

    localparam logic [3:0] SLOT_MODE_LO = 4'd14;
    localparam logic [3:0] SLOT_MODE_HI = 4'd15;

    // ------------------------------------------------ per channel: the sets and the raw level
    logic [NCH-1:0] raw_lvl, raw_oe;
    genvar c;
    generate
        for (c = 0; c < NCH; c++) begin : g_ch
            wire [1:0]  o   = owner[2*c +: 2];
            wire [3:0]  l   = local_idx[4*c +: 4];
            wire        we  = stage_we[o];
            wire [3:0]  sl  = stage_slot[4*o +: 4];
            wire [15:0] val = stage_val[16*o +: 16];
            wire        l_cmp  = (l < 4'd12);
            wire        hit_cmp = we & l_cmp & (sl == l + 4'd1);
            wire        hit_mlo = we & (sl == SLOT_MODE_LO) & (l < 4'd8);
            wire        hit_mhi = we & (sl == SLOT_MODE_HI) & (l >= 4'd8) & l_cmp;
            wire [2:0]  lm  = l[2:0];                            // field index inside the staged mode word: L (mode_lo) or L - 8 (mode_hi), the low 3 bits of L
            wire [1:0]  mval = val[2*lm +: 2];

            logic [15:0] cmp_s, cmp_p, cmp_q;
            logic [1:0]  mode_s, mode_p, mode_q;
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    cmp_s <= 16'd0;  cmp_p <= 16'd0;  cmp_q <= 16'd0;
                    mode_s <= 2'd0;  mode_p <= 2'd0;  mode_q <= 2'd0;
                end else begin
                    if (hit_cmp)           cmp_s  <= val;
                    if (hit_mlo | hit_mhi) mode_s <= mval;
                    if (take[o]) begin
                        cmp_q  <= cmp_p;
                        mode_q <= mode_p;
                    end
                    if (load[o]) begin
                        cmp_p  <= cmp_s;
                        mode_p <= mode_s;
                    end
                end
            end
            assign cmp_a[16*c +: 16] = cmp_q;
            assign mode_a[2*c +: 2]  = mode_q;

            wire [15:0] cn = counter[16*o +: 16];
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
            wire [1:0] po    = owner[2*(2*p) +: 2];
            wire       ptick = tick[po];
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
    logic [NCH-1:0] safe_lvl, safe_oe;
    always_comb
        for (int k = 0; k < NCH; k++) begin
            safe_lvl[k] = (safe[2*k +: 2] == 2'd1);
            safe_oe[k]  = ~safe[2*k+1];
        end

    logic [NCH-1:0] out_q, oen_q;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            out_q <= '0;
            oen_q <= '0;             // reset: undriven until the first clock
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
