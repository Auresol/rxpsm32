// psm_l_trip.sv — PSM-L safety path: two inhibit (trip) latches, the trip pad
// conditioning (2-flop synchroniser + glitch filter), the block-wide inhibit
// sources, rearm, cause bits, TRIPPED pulses, the per-channel forcing mask,
// and the ASYNCHRONOUS trip path (combinational from the pad).
//
// Decisions: todo/spec-questions.md "PSM-L safety path" (topic B) and topic C;
// notes and every choice made here: todo/psm/psm_l_rtl_notes.md.
//
// Latch k (k = 0, 1):
//   - leaves reset SET with cause RESET (the block starts inhibited);
//   - set by its trip pad (filtered level, TRIPn_CFG.EN) -> forces the channels
//     of TRIPn_CFG.MASK; set by any block-wide source (software, debug halt,
//     illegal, missed update, clock lost) -> forces ALL channels;
//   - cleared only by a rearm (TRIP_REARM bit k or CTRL.ARM for both), which
//     is REFUSED while a level source of that latch is still active (the clock-lost verdict among them).
// TRIPPED k pulses once for every set of latch k: a set from clear, and a set in the clock of an accepted rearm
// (a pulse source there; the latch stays set, its causes restart from that source).
// Clock lost (BUG-0267, owner 2026-12-03 fix A): clk_lost is rcc's lost verdict of the pin clock, a level ASYNCHRONOUS to clk
// (clk may be that very pin clock, stopped). With CLK_LOST_EN it sets lost_hold at once, with no clk edge; the hold forces every
// channel through the asynchronous path (force_async), so the outputs go safe while clk is stopped. Once clk runs, the hold's rise
// (two flops) sets both latches with cause CLK_LOST; the verdict (two flops) is a level source, so a rearm is refused while it is
// high, and an accepted rearm clears the hold.
// Cause bits (per latch, sticky, cleared by a successful rearm of that latch):
//   0 PAD, 1 SW, 2 DBG, 3 ILLEGAL, 4 MISSED, 5 CLK_LOST, 6 RESET, 7 ML (the ML accelerator's trip request, owner
//   2026-12-03: a block-wide pulse source, enabled by INHIBIT_CFG.ML_EN before it reaches this module).

`default_nettype none

module psm_l_trip (
    input  wire        clk,
    input  wire        rst_n,

    // Trip pads (raw, asynchronous)
    input  wire [1:0]  trip_in,

    // Configuration per trip input
    input  wire [1:0]  trip_en,      // the pad may set its latch / force (async path too)
    input  wire [1:0]  trip_pol,     // 1 = active low pad
    input  wire [1:0]  async_en,     // asynchronous forcing path enabled
    input  wire [15:0] filter_n,     // [8k+7:8k]: pulses shorter than N clocks ignored (0 = no filter)
    input  wire [63:0] trip_mask,    // [32k+31:32k]: channels forced by trip k (TRIPk_MASK)

    // Block-wide sources (set BOTH latches)
    input  wire        src_sw,       // software inhibit bit (level)
    input  wire        src_dbg,      // a halted hart whose DBG_INHIBIT bit is set (level)
    input  wire        src_illegal,  // an SM stopped on illegal while ILLEGAL_EN (level: FDEBUG flag)
    input  wire        src_missed,   // missed-update trip: the event clock itself (the boundary tick at which the count reaches K), combinational pulse
    input  wire        src_sw_ev,    // INHIBIT_SW: the clock the bus write of 1 completes (pulse; the level src_sw follows one clock later)
    input  wire        src_illegal_ev, // an SM executes an illegal word with ILLEGAL_EN (pulse in the clock FDEBUG.ILLEGAL is set; the level src_illegal follows)
    input  wire        clk_lost,     // rcc's lost verdict of the pin clock: a level, asynchronous to clk (BUG-0267)
    input  wire        clk_lost_en,
    input  wire        src_ml,       // mlacc0's trip request while ML_EN (pulse)

    // Rearm requests (one clock pulses from the register write)
    input  wire [1:0]  rearm,

    output wire [1:0]  latch,        // latch state, 1 = tripped (inhibited)
    output wire [15:0] cause,        // [8k+7:8k] cause bits of latch k
    output wire [1:0]  tripped,      // one-clock pulse when a latch goes 0 -> 1
    output wire        rearm_refused,// pulse: a rearm request was refused
    output wire [1:0]  src_active,   // combinational: a level source of latch k is active (rearm refused)
    output wire [1:0]  trip_filt,    // filtered (conditioned) trip levels, active high
    output wire [31:0] force_sync,   // channels forced to their safe state by the latches
    output wire [31:0] force_async   // ASYNC PATH: combinational from trip_in (see below)
);

    // -----------------------------------------------------------------------
    // Synchroniser (2 flops) + glitch filter per trip input.
    // Filter: the synchronised (polarity-corrected) level must stay active for
    // N consecutive clocks before the filtered level goes active; it goes
    // inactive as soon as the synchronised level is inactive. N = 0: no filter.
    // Latency pad -> latch: 2 (sync) + N (filter) + 1 (latch) clocks.
    logic [1:0] sync1, sync2;
    logic [7:0] fcnt [2];
    logic [1:0] filt_q;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync1 <= 2'b00;
            sync2 <= 2'b00;
        end else begin
            sync1 <= trip_in ^ trip_pol;
            sync2 <= sync1;
        end
    end

    genvar k;
    generate
        for (k = 0; k < 2; k++) begin : g_filt
            wire [7:0] n = filter_n[8*k +: 8];
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    fcnt[k]   <= 8'd0;
                    filt_q[k] <= 1'b0;
                end else if (!sync2[k]) begin
                    fcnt[k]   <= 8'd0;
                    filt_q[k] <= 1'b0;
                end else begin
                    if (fcnt[k] != 8'hff)
                        fcnt[k] <= fcnt[k] + 8'd1;
                    // fcnt counts the clocks the level was active BEFORE this one
                    if (fcnt[k] + 9'd1 >= {1'b0, n})
                        filt_q[k] <= 1'b1;
                end
            end
        end
    endgenerate

    // N = 0 bypasses the filter flop (one clock less).
    wire [1:0] filt = { (filter_n[15:8] == 8'd0) ? sync2[1] : filt_q[1],
                        (filter_n[7:0]  == 8'd0) ? sync2[0] : filt_q[0] };
    assign trip_filt = filt;

    // -----------------------------------------------------------------------
    // Clock lost: the hold, set without a clock (BUG-0267)
    // lost_hold is hw-proj's hand flop hwp_async_dffsr (sky130 dfbbp, as rcc's sw_hold): an asynchronous set (lost_set) and an
    // asynchronous reset (~rst_n), the set wins (a pin dead in reset keeps the channels forced). BUG-0274: one asynchronous control
    // loading lost_set is a flop sky130 has no cell for. CLK_LOST_EN is a flop on clk, steady while clk is stopped; a glitch of the
    // AND of the two unrelated flops can only set the hold, the safe direction. The path lost_set -> force_async -> ch_out/ch_oe is
    // outside the clk domain: it shares the trip pads' asynchronous-path constraint.
    wire  lost_set = clk_lost & clk_lost_en;
    wire  lost_clear;                                   // an accepted rearm (below)
    wire  lost_hold;
    hwp_async_dffsr u_lost_hold (.clk(clk), .d(lost_hold & ~lost_clear), .s(lost_set), .r(~rst_n), .q(lost_hold));

    // the hold and the verdict into clk (two flops each); the hold's rise sets the latches, the verdict refuses a rearm
    logic [1:0] lost_hold_s, lost_set_s;
    logic       lost_hold_q;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lost_hold_s <= 2'b0;
            lost_set_s  <= 2'b0;
            lost_hold_q <= 1'b0;
        end else begin
            lost_hold_s <= {lost_hold_s[0], lost_hold};
            lost_set_s  <= {lost_set_s[0], lost_set};
            lost_hold_q <= lost_hold_s[1];
        end
    end
    wire clk_lost_rise = lost_hold_s[1] & ~lost_hold_q;

    // -----------------------------------------------------------------------
    // Latches
    // cause bit order: 0 PAD, 1 SW, 2 DBG, 3 ILLEGAL, 4 MISSED, 5 CLK_LOST, 6 RESET, 7 ML
    localparam int C_RST = 6;

    logic [1:0] latch_q;
    logic [7:0] cause_q [2];
    logic [1:0] tripped_q;
    logic [1:0] refused;

    // req-psml-33 latency: the latches read set the clock after the event clock. Software and illegal have an event pulse
    // (src_sw_ev / src_illegal_ev, the clock the bit is written) so the latch reads set in the clock the bit reads 1; the levels
    // stay for the sticky cause and for the rearm refusal (blk_active).
    wire [7:0] blk_set = { src_ml, 1'b0, clk_lost_rise, src_missed, src_illegal | src_illegal_ev, src_dbg, src_sw | src_sw_ev, 1'b0 };
    // level sources that block a rearm (pulse sources cannot be "active")
    wire       blk_active = src_sw | src_dbg | src_illegal | lost_set_s[1];
    logic [1:0] rearm_ok;                               // an accepted rearm of latch k (clears the clock-lost hold)
    assign lost_clear = |rearm_ok;
    // req-psml-34 (owner 2026-12-04): a rearm is all or nothing. When a level source of ANY latch the write names is active,
    // neither latch is rearmed (CTRL.ARM names both). The pad level is per latch.
    wire [1:0] act_v = { blk_active | (trip_en[1] & filt[1]), blk_active | (trip_en[0] & filt[0]) };
    wire       rearm_block = |(rearm & act_v);

    generate
        for (k = 0; k < 2; k++) begin : g_latch
            wire       pad_set = trip_en[k] & filt[k];
            wire [7:0] set_v   = blk_set | {7'b0, pad_set};
            wire       active  = blk_active | pad_set;
            wire       any_set = |set_v;
            wire       do_rearm = rearm[k] & ~rearm_block;
            assign src_active[k] = active;
            assign rearm_ok[k]   = do_rearm;

            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    latch_q[k]   <= 1'b1;
                    cause_q[k]   <= 8'b1 << C_RST;
                    tripped_q[k] <= 1'b0;
                    refused[k]   <= 1'b0;
                end else begin
                    // a source in the rearm clock wins (the rearm is refused: active). A PULSE source (missed
                    // update, clock lost) in the clock of an accepted rearm re-sets the latch: that is a new set
                    // and pulses TRIPPED like any other (BUG-0228: it used to give no pulse, the latch never
                    // being seen clear).
                    tripped_q[k] <= any_set & (~latch_q[k] | do_rearm);
                    refused[k]   <= rearm[k] & rearm_block;
                    if (any_set) begin
                        latch_q[k] <= 1'b1;
                        cause_q[k] <= (do_rearm ? 8'b0 : cause_q[k]) | set_v;
                    end else if (do_rearm) begin
                        latch_q[k] <= 1'b0;
                        cause_q[k] <= 8'b0;
                    end
                end
            end
        end
    endgenerate

    assign latch         = latch_q;
    assign cause         = {cause_q[1], cause_q[0]};
    assign tripped       = tripped_q;
    assign rearm_refused = |refused;

    // A latch set by a block-wide cause forces every channel; set by its pad
    // only, it forces its mask.
    wire [1:0] blk_cause = { |cause_q[1][7:1], |cause_q[0][7:1] };
    assign force_sync =
          ({32{latch_q[0]}} & (trip_mask[31:0]  | {32{blk_cause[0]}}))
        | ({32{latch_q[1]}} & (trip_mask[63:32] | {32{blk_cause[1]}}));

    // -----------------------------------------------------------------------
    // *** ASYNCHRONOUS TRIP PATH (combinational, no clock) ***
    // The raw pad, polarity-corrected, forces the masked channels to their
    // safe state directly at the output (psm_l_chan), bypassing the
    // synchroniser, the filter and the latch. Needs its own timing
    // constraint (pad -> ch_out/ch_oe, max delay), like a set_max_delay
    // through-path; it is a false path for the clk domain. The synchronised
    // path above still sets the latch, which then holds the outputs.
    // The clock-lost hold forces every channel the same way (BUG-0267): it is set without clk.
    assign force_async =
          {32{lost_hold}}
        | ({32{async_en[0] & trip_en[0] & (trip_in[0] ^ trip_pol[0])}} & trip_mask[31:0])
        | ({32{async_en[1] & trip_en[1] & (trip_in[1] ^ trip_pol[1])}} & trip_mask[63:32]);

endmodule

`default_nettype wire
