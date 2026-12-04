// psm_l_sched.sv — PSM-L per-SM scheduler: the 16-bit period counter on the
// SM's prescaled tick, the staged / pending / active output sets, commit at the
// period boundary, the ADC trigger phase and the missed-update count.
//
// Notes and edge cases: todo/psm/psm_l_rtl_notes.md (section "Scheduler").
//
// Counter: counts 0 .. P-1 on ticks (P = active PERIOD; P = 0 or 1 = a period
// of one tick), then wraps to 0: the wrap is the PERIOD BOUNDARY.
// A channel output in PWM mode is (counter < CMP): CMP 0 = 0 %, CMP >= P = 100 %
// (the clamp falls out of the compare; no other clamping is needed).
//
// Sets: STAGED (written by `stage`, one 16-bit slot at a time; keeps its
// values), PENDING (a snapshot of STAGED taken by `commit`), ACTIVE (what the
// outputs use). At a boundary a valid PENDING becomes ACTIVE (commit_applied).
// A commit while PENDING is valid (and that clock is not a boundary that
// consumes it) is DROPPED, the first is kept, OVERRUN sets (sticky).
// A commit in the very clock of a boundary is pending for the NEXT boundary.
// restart = CTRL.CLKDIV_RESTART (alignment pass 2026-12-01: the prescaler and
// period phase restart; SM_RESTART no longer touches the scheduler): the
// counter goes to 0 and the missed count clears; the sets and a pending commit
// stay. en = the SMn_ENABLE value the CPU last wrote (an illegal / halt stop of
// the engine leaves it on).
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
    input  wire [3:0]   stage_slot,   // 0 period, 1..8 cmp0..7, 9 adc_phase, 10 mode
    input  wire [15:0]  stage_val,
    input  wire         commit,

    // Missed update
    input  wire         missed_en,
    input  wire [7:0]   missed_k,     // 0 = off
    input  wire         overrun_clr,  // W1C of the sticky overrun flag
    input  wire         missed_clr,   // W1C of the sticky missed-update flag

    output logic [15:0] counter,
    output logic [15:0] period_a,
    output logic [127:0] cmp_a,       // [16c+15:16c] active compare of channel c
    output logic [15:0] adc_a,
    output logic [15:0] mode_a,       // [2c+1:2c] 0 PWM, 1 low, 2 high, 3 off

    output wire         boundary,     // pulse: the counter wrapped
    output logic        commit_applied, // pulse (registered): pending became active
    output logic        pending_v,
    output logic        overrun,      // sticky
    output logic        adc_trig,     // pulse (registered)
    output logic        missed_trip,  // pulse (registered)
    output logic        missed_flag,  // sticky: a boundary without an applied update while missed_en
    output logic [7:0]  missed_cnt
);

    // ---------------------------------------------------------------- sets
    logic [15:0] period_s, adc_s, mode_s;
    logic [15:0] cmp_s [8];
    logic [15:0] period_p, adc_p, mode_p;
    logic [15:0] cmp_p [8];
    logic [15:0] cmp_q [8];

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
    wire [3:0] slot_m1 = stage_slot - 4'd1;
    wire [2:0] cmp_idx = slot_m1[2:0];
    wire       _unused_sch = &{1'b0, slot_m1[3]};
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            period_s <= 16'd0;
            adc_s    <= 16'hffff;
            mode_s   <= 16'h0000;
            for (int i = 0; i < 8; i++) cmp_s[i] <= 16'd0;
        end else if (stage_we) begin
            case (stage_slot)
                4'd0:    period_s <= stage_val;
                4'd9:    adc_s    <= stage_val;
                4'd10:   mode_s   <= stage_val;
                default: if (stage_slot >= 4'd1 && stage_slot <= 4'd8)
                             cmp_s[cmp_idx] <= stage_val;
            endcase
        end
    end

    // ------------------------------------------------- pending + active
    wire take = boundary & pending_v;              // pending -> active this clock
    wire load = commit & (~pending_v | take);      // commit accepted (snapshot)

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pending_v      <= 1'b0;
            overrun        <= 1'b0;
            commit_applied <= 1'b0;
            period_p <= 16'd0;  adc_p <= 16'hffff;  mode_p <= 16'h0000;
            period_a <= 16'd0;  adc_a <= 16'hffff;  mode_a <= 16'h0000;
            for (int i = 0; i < 8; i++) begin
                cmp_p[i] <= 16'd0;
                cmp_q[i] <= 16'd0;
            end
        end else begin
            commit_applied <= take;
            if (overrun_clr)
                overrun <= 1'b0;
            if (commit & pending_v & ~take)
                overrun <= 1'b1;

            if (take) begin
                period_a <= period_p;
                adc_a    <= adc_p;
                mode_a   <= mode_p;
                for (int i = 0; i < 8; i++) cmp_q[i] <= cmp_p[i];
            end

            if (load) begin
                pending_v <= 1'b1;
                period_p  <= period_s;
                adc_p     <= adc_s;
                mode_p    <= mode_s;
                for (int i = 0; i < 8; i++) cmp_p[i] <= cmp_s[i];
            end else if (take)
                pending_v <= 1'b0;
        end
    end

    always_comb
        for (int c = 0; c < 8; c++) cmp_a[16*c +: 16] = cmp_q[c];

    // ----------------------------------------------------- missed update
    // At each boundary with no update applied the count goes up; at K the
    // trip pulses once and the count holds; an applied commit, restart,
    // disable or K = 0 clear it.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            missed_cnt  <= 8'd0;
            missed_trip <= 1'b0;
            missed_flag <= 1'b0;
        end else begin
            missed_trip <= 1'b0;
            // the sticky flag: set wins over a W1C of the same clock
            if (boundary & ~take & missed_en)
                missed_flag <= 1'b1;
            else if (missed_clr)
                missed_flag <= 1'b0;
            if (restart | ~en | ~missed_en | (missed_k == 8'd0) | take)
                missed_cnt <= 8'd0;
            else if (boundary && missed_cnt != missed_k) begin
                missed_cnt <= missed_cnt + 8'd1;
                if (missed_cnt + 8'd1 == missed_k)
                    missed_trip <= 1'b1;
            end
        end
    end

endmodule

`default_nettype wire
