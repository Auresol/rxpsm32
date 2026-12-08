// psm_l_sched.sv — PSM-L per-SM scheduler: the 16-bit period counter on the
// SM's prescaled tick, the staged / pending / active PERIOD and ADC PHASE, the
// commit at the period boundary, the ADC trigger and the missed-update count.
// The compares and modes live in the channels (psm_l_chan, adr
// peripherals/psm-l-one-block-4sm-24ch): this module tells them when to load
// (commit accepted) and when to take (boundary with a pending set).
//
// Notes and edge cases: todo/psm/psm_l_rtl_notes.md (section "Scheduler").
//
// Counter: counts 0 .. P-1 on ticks (P = active PERIOD; P = 0 or 1 = a period
// of one tick), then wraps to 0: the wrap is the PERIOD BOUNDARY.
//
// Sets: STAGED (written by `stage`, slot 0 period / 13 adc_phase here; the
// channel slots are the channels'), PENDING (a snapshot of STAGED taken by
// `commit`), ACTIVE (what the counter uses). At a boundary a valid PENDING
// becomes ACTIVE (commit_applied). A commit while PENDING is valid (and that
// clock is not a boundary that consumes it) is DROPPED, the first is kept,
// OVERRUN sets (sticky). A commit in the very clock of a boundary is pending
// for the NEXT boundary. restart = CTRL.CLKDIV_RESTART: the counter goes to 0
// and the missed count clears; the sets and a pending commit stay. en = the
// SMn_ENABLE value the CPU last wrote (an illegal / halt stop of the engine
// leaves it on).
// Missed update: each boundary with no pending set applied while missed_en is
// on also pulses missed_p into a sticky flag (the CPU hears it before K trips).

`default_nettype none

module psm_l_sched (
    input  wire         clk,
    input  wire         rst_n,

    input  wire         en,           // the CPU-written SMn_ENABLE: counter runs
    input  wire         restart,      // CLKDIV_RESTART: counter 0 (sets and pending kept)
    input  wire         tick,         // this SM's prescaler tick

    // From the engine
    input  wire         stage_we,
    input  wire [3:0]   stage_slot,   // 0 period, 13 adc_phase (1-12 and 14-15 are the channels')
    input  wire [15:0]  stage_val,
    input  wire         commit,

    // Missed update
    input  wire         missed_en,
    input  wire [7:0]   missed_k,     // 0 = off
    input  wire         overrun_clr,  // W1C of the sticky overrun flag
    input  wire         missed_clr,   // W1C of the sticky missed-update flag

    output logic [15:0] counter,
    output logic [15:0] period_a,
    output logic [15:0] adc_a,

    output wire         boundary,     // pulse: the counter wrapped
    output wire         load,         // pulse (combinational): commit accepted, STAGED -> PENDING (the channels too)
    output wire         take,         // pulse (combinational): boundary with a pending set, PENDING -> ACTIVE (the channels too)
    output logic        commit_applied, // pulse (registered): pending became active
    output logic        pending_v,
    output logic        overrun,      // sticky
    output logic        adc_trig,     // pulse (registered)
    output wire         missed_trip,  // pulse (combinational): the boundary tick at which the count reaches K = the event clock (req-psml-33: the latches read set the clock after)
    output logic        missed_flag,  // sticky: a boundary without an applied update while missed_en
    output logic [7:0]  missed_cnt
);

    localparam logic [3:0] SLOT_PERIOD = 4'd0;
    localparam logic [3:0] SLOT_ADC    = 4'd13;

    // ---------------------------------------------------------------- sets
    logic [15:0] period_s, adc_s;
    logic [15:0] period_p, adc_p;

    // ------------------------------------------------------------- counter
    wire        at_end   = ({16'b0, counter} + 32'd1) >= {16'b0, period_a};
    assign      boundary = en & tick & at_end;
    wire [15:0] cnt_next = at_end ? 16'd0 : counter + 16'd1;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 16'd0;
            adc_trig <= 1'b0;
        end else begin
            adc_trig <= 1'b0;
            if (restart)
                counter <= 16'd0;
            else if (en & tick) begin
                counter <= cnt_next;
                // ADC trigger: the clock in which the counter takes the phase
                // value (phase >= period never fires)
                adc_trig <= (cnt_next == adc_a);
            end
        end
    end

    // ------------------------------------------------------- staged set
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            period_s <= 16'd0;
            adc_s    <= 16'hffff;
        end else if (stage_we) begin
            if (stage_slot == SLOT_PERIOD) period_s <= stage_val;
            if (stage_slot == SLOT_ADC)    adc_s    <= stage_val;
        end
    end

    // ------------------------------------------------- pending + active
    assign take = boundary & pending_v;              // pending -> active this clock
    assign load = commit & (~pending_v | take);      // commit accepted (snapshot)

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pending_v      <= 1'b0;
            overrun        <= 1'b0;
            commit_applied <= 1'b0;
            period_p <= 16'd0;  adc_p <= 16'hffff;
            period_a <= 16'd0;  adc_a <= 16'hffff;
        end else begin
            commit_applied <= take;
            if (overrun_clr)
                overrun <= 1'b0;
            if (commit & pending_v & ~take)
                overrun <= 1'b1;

            if (take) begin
                period_a <= period_p;
                adc_a    <= adc_p;
            end

            if (load) begin
                pending_v <= 1'b1;
                period_p  <= period_s;
                adc_p     <= adc_s;
            end else if (take)
                pending_v <= 1'b0;
        end
    end

    // ----------------------------------------------------- missed update
    // At each boundary with no update applied the count goes up; at K the
    // trip pulses once and the count holds; an applied commit, restart,
    // disable or K = 0 clear it.
    assign missed_trip = ~(restart | ~en | ~missed_en | (missed_k == 8'd0) | take)
                     & boundary & (missed_cnt != missed_k) & (missed_cnt + 8'd1 == missed_k);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            missed_cnt  <= 8'd0;
            missed_flag <= 1'b0;
        end else begin
            // the sticky flag: set wins over a W1C of the same clock
            if (boundary & ~take & missed_en)
                missed_flag <= 1'b1;
            else if (missed_clr)
                missed_flag <= 1'b0;
            if (restart | ~en | ~missed_en | (missed_k == 8'd0) | take)
                missed_cnt <= 8'd0;
            else if (boundary && missed_cnt != missed_k) begin
                missed_cnt <= missed_cnt + 8'd1;
            end
        end
    end

endmodule

`default_nettype wire
