// psm_event_unit.sv — PSM frame: the event slots of one SM (todo/spec-questions.md, PSM-E events + event hub,
// "PSM-L RTL review" and "owner agree all", 2026-12-01)
//
// SLOTS slots, each with an enable and a line number (SELW = 4 bits): 0 = none, 1..NCH = the hub channels
// (evch[NCH:1], NCH <= 8; the hub is combinational, a source in clock n is on its channel in clock n), 9..15 = the
// block's LOCAL lines (local_ev[7:1]: select 8 + i reads local_ev[i]). A number between NCH and 9 reads nothing.
// - Pulse line (level bit 0): the line is already one clock per occurrence (the hub makes the edges), so NO edge
//   detection here: every clock the line is high sets the slot's sticky pending bit. Two pulses on consecutive
//   clocks are two arrivals (the second merges if the first is still pending). A line high when the slot is
//   enabled counts.
// - Level line (level bit 1): pending follows the line (one clock later, like a pulse), consume does nothing.
// A slot that is disabled or selects none / an unbuilt number is not pending.
// pending is a flop: an arrival in clock n is visible in clock n+1. consume (with consume_mask) clears the masked
// pending bits at the clock edge; an arrival in the consume clock keeps (sets) its bit: set wins, for the next wait.
// merged (sticky per slot): an arrival while the slot was already pending and not being consumed in that clock.
// merged_clr clears; a merge in the clock of the clear wins.

`default_nettype none

module psm_event_unit #(
    parameter int NCH   = 8,    // hub channels, <= 8 (selects 9..15 are the local lines)
    parameter int SLOTS = 8,
    parameter int SELW  = 4
) (
    input  wire                     clk,
    input  wire                     rst_n,
    input  wire [NCH:1]             evch,
    input  wire [NCH:1]             evch_level,
    input  wire [7:1]               local_ev,      // local line i = select 8 + i
    input  wire [7:1]               local_level,   // 1 = level line
    input  wire [SLOTS-1:0]         slot_en,
    input  wire [SLOTS*SELW-1:0]    slot_sel,
    output logic [SLOTS-1:0]        pending,
    input  wire                     consume,
    input  wire [SLOTS-1:0]         consume_mask,
    output logic [SLOTS-1:0]        merged,
    input  wire [SLOTS-1:0]         merged_clr
);

// All selectable lines: 1..NCH hub, 9..15 local
logic [15:1] all_ev, all_lvl;
always_comb begin
    all_ev  = '0;
    all_lvl = '0;
    for (int c = 1; c <= NCH; c++) begin
        all_ev[c]  = evch[c];
        all_lvl[c] = evch_level[c];
    end
    for (int i = 1; i <= 7; i++) begin
        all_ev[8 + i]  = local_ev[i];
        all_lvl[8 + i] = local_level[i];
    end
end

logic [SLOTS-1:0] valid, line, lvl, clr;

// Line mux per slot (a compare per line)
always_comb begin
    for (int k = 0; k < SLOTS; k++) begin
        valid[k] = 1'b0;
        line[k]  = 1'b0;
        lvl[k]   = 1'b0;
        for (int c = 1; c <= 15; c++) begin
            if (slot_en[k] && (32'(slot_sel[SELW*k +: SELW]) == c) && (c <= NCH || c >= 9)) begin
                valid[k] = 1'b1;
                line[k]  = all_ev[c];
                lvl[k]   = all_lvl[c];
            end
        end
        clr[k] = consume && consume_mask[k];
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        pending <= '0;
        merged  <= '0;
    end else begin
        for (int k = 0; k < SLOTS; k++) begin
            if (!valid[k])
                pending[k] <= 1'b0;
            else if (lvl[k])
                pending[k] <= line[k];
            else
                pending[k] <= line[k] | (pending[k] & ~clr[k]);
            merged[k] <= (merged[k] & ~merged_clr[k]) | (valid[k] & line[k] & ~lvl[k] & pending[k] & ~clr[k]);
        end
    end
end

endmodule

`default_nettype wire
