// psm_e_sm.sv — PSM-E engine: one state machine (decode, ISR/OSR, autopush/pull, side-set/delay, pins, flags, events)
//
// Sources of the rules: todo/spec-questions.md "PSM decisions (2026-11-30 ...)" (PSM-E program model, events, timed
// wait, side-set/delay, exec kept, debug halt = pause) and the legacy PIO semantics of spec/module/pio_top.adoc that
// PSM-E keeps (req-pio-17..39). Started clean (owner 2026-12-01), not from pio/pio_sm.sv.
// The decode zone between the isa-scaffold markers is GENERATED from the isa: section of version/base/doc/psm_e.yaml:
//     isa-scaffold gen version/base/doc/psm_e.yaml --sv version/base/rtl/soc/peripheral/psm/psm_e_sm.sv
// It holds the fields f_*, the flags is_* / is_illegal and the PC flop (driven here by pc_stall / pc_jump /
// pc_target). Do not edit inside it.
//
// One instruction per clock: the SM's store read port is combinational (fetch_addr = pc, fetch_data the word),
// so fetch, decode and execute are one clock. In a clock the SM does one of:
//   - nothing (disabled, no divider tick, paused by debug halt, SM_RESTART in this clock);
//   - one delay cycle (on a tick, delay_cnt > 0);
//   - executes the current instruction: the word at the PC, or a forced word (SMn_INSTR from the bus: the next
//     clock, whatever the divider and enable; out/mov exec: the next tick).
// An instruction that cannot complete stalls (stalled = 1) and is executed again on every tick until it does.
// Side-set happens on its first tick only (stalled = 0), also when it stalls; the delay starts when it completes.
// Side-set beats an out/set/mov write of the same pin in the same clock. An illegal word (decode is_illegal, or a
// shared-register write the hub refuses) does nothing (no side-set) and pulses illegal_stop: the block clears this
// SM's SMn_ENABLE and sets its sticky ILLEGAL flag; the PC stays on the word.
// EMIT is registered: the emit outputs are high for one clock, the clock after the emit executes (a waiting SM sees
// it pending two clocks after the emit).
// Version psm-e-v2 (ISA v2, adr peripherals/psm-e-isa-v2): r0-r7 in every register field, 5-bit location codes (r4-r7 =
// 13-16), compare jumps on opcode 20, timed pin / gpio / jmppin / irq waits (opcode 21), 32-bit timed-wait deadline,
// alu sra, alui rd = rd op imm10 (signed), mac with byte lanes and dot4.
// `mac rd, ra.bA, rb.bB` takes two ticks: the first multiplies the two int8 lanes into the product register mac_p and
// stalls; the second adds the sign-extended product to rd and completes. `dot4 rd, ra, rb` takes six: one lane product
// per tick into mac_p (ticks 1-4), a running 18-bit sum in mac_s (ticks 2-5), the add to rd on tick 6; the 8 x 8
// multiplier, the 18-bit add and the 32-bit add are never in series. A bus-forced word during the stall makes the
// program's mac / dot4 start over (the forced word may be one itself and overwrite mac_p / mac_s).
// Fix A: a bus write to the store word at this SM's PC (store_hit) clears the program's stall, so the new word runs
// from its first tick and inherits no stall state of the old one.

`default_nettype none

module psm_e_sm #(
    parameter int SM_IDX = 0
) (
    input  wire         clk,
    input  wire         rst_n,

    // Control (frame)
    input  wire         enable,         // CTRL.SMn_ENABLE
    input  wire         tick,           // divider tick (psm_div; 0 while disabled or paused)
    input  wire         pause,          // debug halt pause: hold all state
    input  wire         restart,        // CTRL.SM_RESTART, one clock

    // Configuration
    input  wire [31:0]  execctrl,
    input  wire [31:0]  shiftctrl,
    input  wire [31:0]  pinctrl,
    input  wire [6:0]   wrap_top,
    input  wire [6:0]   wrap_bottom,

    // Program store read port
    output wire [6:0]   fetch_addr,
    input  wire [31:0]  fetch_data,

    // Forced instruction (SMn_INSTR write)
    input  wire         force_vld,
    input  wire [31:0]  force_word,

    // Fix A: the bus writes the store word at this SM's PC in this clock
    input  wire         store_hit,

    // TX FIFO as the SM sees it (joins applied by the block)
    output logic        tx_pop,
    input  wire [31:0]  tx_data,
    input  wire         tx_empty,
    input  wire [3:0]   tx_level,
    // RX FIFO as the SM sees it
    output logic        rx_push,
    output logic [31:0] rx_data,
    input  wire         rx_full,
    input  wire [3:0]   rx_level,
    // RX slots (FJOIN_RX_PUT / FJOIN_RX_GET), the RX FIFO's slot port: slot_idx is the write and the read index
    input  wire [31:0]  slot_rdata,     // slot slot_idx (combinational)
    output logic        slot_we,
    output logic [1:0]  slot_idx,
    output logic [31:0] slot_wdata,

    // Pins (block numbering 0..7; every pin number modulo 8)
    input  wire [7:0]   pin_in,
    output logic [7:0]  out_wmask,      // pin values written this clock (mask + data)
    output logic [7:0]  out_wdata,
    output logic [7:0]  oe_wmask,       // output enables written this clock
    output logic [7:0]  oe_wdata,

    // Legacy irq flags 0-7 of the block
    input  wire [7:0]   irq_flags,
    output logic [7:0]  irq_set,
    output logic [7:0]  irq_clr,

    // Events (this SM's event unit) and EMIT
    input  wire [7:0]   ev_pending,
    output logic        ev_consume,
    output logic [7:0]  ev_consume_mask,
    output logic [3:0]  emit,           // one-clock pulses from a flop, the clock after the emit executes

    // Shared registers (array style): write = this SM must own word k; read = the current value
    output logic        mb_wr_req,
    output logic [2:0]  mb_wr_idx,
    output logic [31:0] mb_wr_data,
    input  wire         mb_wr_err,      // 1: not the owner -> illegal
    output logic [2:0]  mb_rd_idx,
    input  wire [31:0]  mb_rd_data,

    input  wire [31:0]  timestamp,

    // Status
    output logic        illegal_stop,   // one clock: stop this SM, set its ILLEGAL flag
    output logic        txstall,        // FDEBUG.TXSTALL event
    output logic        rxstall,        // FDEBUG.RXSTALL event
    output wire         exec_stalled,   // EXECCTRL.EXEC_STALLED
    output wire [6:0]   pc_out,
    output wire [31:0]  cur_instr,      // SMn_INSTR read: the word at the PC

    // Debug view
    output wire [31:0]  dbg_x,
    output wire [31:0]  dbg_y,
    output wire [31:0]  dbg_r2,
    output wire [31:0]  dbg_r3,
    output wire [31:0]  dbg_r4,
    output wire [31:0]  dbg_r5,
    output wire [31:0]  dbg_r6,
    output wire [31:0]  dbg_r7,
    output wire [31:0]  dbg_isr,
    output wire [31:0]  dbg_osr,
    output logic [31:0] dbg_state,
    output wire [7:0]   last_match_o,
    output wire         timeout_o
);

// ============================================================================
// Location codes (value set loc of the isa table) and register indices
// ============================================================================
localparam logic [4:0] LOC_PINS = 5'd0, LOC_X = 5'd1, LOC_Y = 5'd2, LOC_NULL = 5'd3, LOC_PINDIRS = 5'd4,
                       LOC_PC = 5'd5, LOC_ISR = 5'd6, LOC_OSR = 5'd7, LOC_R2 = 5'd8, LOC_R3 = 5'd9,
                       LOC_STATUS = 5'd10, LOC_TIMESTAMP = 5'd11, LOC_EXEC = 5'd12,
                       LOC_R4 = 5'd13, LOC_R5 = 5'd14, LOC_R6 = 5'd15, LOC_R7 = 5'd16;

// ============================================================================
// Configuration fields (PIO register layout kept where it applies; see todo/psm/psm_e_rtl_notes.md)
// ============================================================================
wire       cfg_side_pindir   = execctrl[29];
wire [4:0] cfg_jmp_pin       = execctrl[28:24];
wire [4:0] cfg_out_en_sel    = execctrl[23:19];
wire       cfg_inline_out_en = execctrl[18];
wire       cfg_out_sticky    = execctrl[17];
wire       cfg_status_irq    = execctrl[5];
wire       cfg_status_sel    = execctrl[4];
wire [3:0] cfg_status_n      = execctrl[3:0];

wire [4:0] cfg_pull_thresh   = shiftctrl[29:25];
wire [4:0] cfg_push_thresh   = shiftctrl[24:20];
wire       cfg_out_shiftdir  = shiftctrl[19];   // 1 = right
wire       cfg_in_shiftdir   = shiftctrl[18];   // 1 = right
wire       cfg_autopull      = shiftctrl[17];
wire       cfg_autopush      = shiftctrl[16];
wire       cfg_rx_put        = shiftctrl[15];
wire       cfg_rx_get        = shiftctrl[14];
wire [4:0] cfg_in_count      = shiftctrl[4:0];  // 0 means 32

wire [2:0] cfg_sideset_count = pinctrl[31:29];
wire [2:0] cfg_set_count     = pinctrl[28:26];
wire [5:0] cfg_out_count     = pinctrl[25:20];
wire [4:0] cfg_in_base       = pinctrl[19:15];
wire [4:0] cfg_sideset_base  = pinctrl[14:10];
wire [4:0] cfg_set_base      = pinctrl[9:5];
wire [4:0] cfg_out_base      = pinctrl[4:0];

wire [5:0] pull_th = (cfg_pull_thresh == 5'd0) ? 6'd32 : {1'b0, cfg_pull_thresh};
wire [5:0] push_th = (cfg_push_thresh == 5'd0) ? 6'd32 : {1'b0, cfg_push_thresh};

/* verilator lint_off UNUSEDSIGNAL */
wire unused_cfg = |{execctrl[31:30], execctrl[16:6], shiftctrl[31:30], shiftctrl[13:5],
                    cfg_jmp_pin[4:3], cfg_in_base[4:3], cfg_sideset_base[4:3], cfg_set_base[4:3], cfg_out_base[4:3]};
/* verilator lint_on UNUSEDSIGNAL */

// ============================================================================
// State
// ============================================================================
logic [6:0]  pc;                // driven by the generated zone
logic [31:0] instr;             // the word executed this clock (decoded by the generated zone)

logic [31:0] rf [8];            // X, Y, R2 to R7 (the reg value set: x 0, y 1, r2 2 .. r7 7)
logic [15:0] mac_p;             // mac / dot4: the last lane product, int8 x int8
logic [17:0] mac_s;             // dot4: the running sum of the lane products
logic [7:0][31:0] rf_packed;    // rf as one packed vector, for src_value (BUG-0324)
logic [2:0]  mac_step;          // dot4: the tick being run (1..5) while stalled
logic [31:0] isr, osr;
logic [5:0]  isc, osc;          // shift counters (osc 32 = OSR empty)
logic [4:0]  delay_cnt;
logic        stalled;           // the current instruction stalled on an earlier tick (side-set done)
logic        force_exec;        // forced_word is the current instruction
logic        force_cpu;         // ... from SMn_INSTR (runs on the next clock); 0 = from out/mov exec (next tick)
logic [31:0] forced_word;
logic        prog_stalled;      // the program's stall, kept while a bus-forced word runs (req-pio-26)
logic [31:0] tcnt;              // timed wait: ticks left (32-bit deadline)
logic [7:0]  last_match;        // LAST_MATCH
logic        timeout_flag;      // the last WAIT ANY/ALL expired
logic [7:0]  sticky_mask;       // OUT_STICKY: the latest out/set/mov pins write
logic [7:0]  sticky_data;

// The program store has no reset (owner 2026-12-01): an unwritten word is undefined (X in simulation). The fetched
// word is used only while it can matter: the SM is enabled, or it stalled on the word earlier (so it executed it:
// SM_RESTART's irq-wait skip and DBG_STATE.STALL read it). A disabled, unstalled SM decodes 0 (illegal, never
// executed: `go` needs enable or a forced word), so no state of a stopped SM takes a value from the store.
wire [31:0] prog_word = (enable || stalled || prog_stalled) ? fetch_data : 32'd0;
wire        prog_is_mac = (prog_word[31:27] == 5'd19);   // the program's word is a mac or dot4 (opcode 19)

assign fetch_addr = pc;
assign instr      = force_exec ? forced_word : prog_word;

// isa-scaffold: GENERATE BEGIN

    // Program counter controls, driven outside the zone
    logic pc_stall;
    logic pc_jump;
    logic [6:0] pc_target;

    // Fields of the instruction word
    /* verilator lint_off UNUSEDSIGNAL */
    logic [4:0] f_opcode;
    logic f_side_en;
    logic [4:0] f_side_val;
    logic [4:0] f_delay;
    logic [6:0] f_addr;
    logic [3:0] f_jsel;
    logic [2:0] f_ra;
    logic [2:0] f_ev_k;
    logic [2:0] f_csel;
    logic [2:0] f_cra;
    logic [2:0] f_crb;
    logic f_bit_pol;
    logic [4:0] f_bit_n;
    logic [2:0] f_bit_ra;
    logic f_wait_pol;
    logic [1:0] f_wait_src;
    logic [4:0] f_wait_index;
    logic f_irq_clear;
    logic f_irq_wait;
    logic [1:0] f_irq_rel;
    logic [2:0] f_irq_num;
    logic [7:0] f_ev_mask;
    logic f_ev_all;
    logic [6:0] f_t_target;
    logic f_t_all;
    logic [2:0] f_t_reg;
    logic [4:0] f_in_src;
    logic [4:0] f_out_dest;
    logic [4:0] f_bit_count;
    logic f_if_full;
    logic f_if_empty;
    logic f_block;
    logic [4:0] f_mov_src;
    logic [1:0] f_mov_op;
    logic [4:0] f_mov_dest;
    logic f_mov_mb;
    logic [4:0] f_mb_src;
    logic [4:0] f_mb_dest;
    logic f_mb_dir;
    logic [2:0] f_mbox_k;
    logic f_rx_dir;
    logic f_rx_by_imm;
    logic [2:0] f_rx_index;
    logic [4:0] f_set_dest;
    logic [10:0] f_set_data;
    logic [15:0] f_imm16;
    logic [2:0] f_imm_rd;
    logic [3:0] f_emit_mask;
    logic [2:0] f_alu_op;
    logic [2:0] f_alu_rd;
    logic [2:0] f_alu_ra;
    logic [2:0] f_alu_rb;
    logic [2:0] f_alui_op;
    logic [2:0] f_alui_rd;
    logic signed [9:0] f_imm10;
    logic f_mac_mode;
    logic [1:0] f_lane_a;
    logic [1:0] f_lane_b;
    /* verilator lint_on UNUSEDSIGNAL */

    // Named field values
    /* verilator lint_off UNUSEDPARAM */
    localparam logic [2:0] PSME_RA_X = 3'd0;
    localparam logic [2:0] PSME_RA_Y = 3'd1;
    localparam logic [2:0] PSME_RA_R2 = 3'd2;
    localparam logic [2:0] PSME_RA_R3 = 3'd3;
    localparam logic [2:0] PSME_RA_R4 = 3'd4;
    localparam logic [2:0] PSME_RA_R5 = 3'd5;
    localparam logic [2:0] PSME_RA_R6 = 3'd6;
    localparam logic [2:0] PSME_RA_R7 = 3'd7;
    localparam logic [2:0] PSME_CRA_X = 3'd0;
    localparam logic [2:0] PSME_CRA_Y = 3'd1;
    localparam logic [2:0] PSME_CRA_R2 = 3'd2;
    localparam logic [2:0] PSME_CRA_R3 = 3'd3;
    localparam logic [2:0] PSME_CRA_R4 = 3'd4;
    localparam logic [2:0] PSME_CRA_R5 = 3'd5;
    localparam logic [2:0] PSME_CRA_R6 = 3'd6;
    localparam logic [2:0] PSME_CRA_R7 = 3'd7;
    localparam logic [2:0] PSME_CRB_X = 3'd0;
    localparam logic [2:0] PSME_CRB_Y = 3'd1;
    localparam logic [2:0] PSME_CRB_R2 = 3'd2;
    localparam logic [2:0] PSME_CRB_R3 = 3'd3;
    localparam logic [2:0] PSME_CRB_R4 = 3'd4;
    localparam logic [2:0] PSME_CRB_R5 = 3'd5;
    localparam logic [2:0] PSME_CRB_R6 = 3'd6;
    localparam logic [2:0] PSME_CRB_R7 = 3'd7;
    localparam logic PSME_BIT_POL_CLEAR = 1'd0;
    localparam logic PSME_BIT_POL_SET = 1'd1;
    localparam logic [2:0] PSME_BIT_RA_X = 3'd0;
    localparam logic [2:0] PSME_BIT_RA_Y = 3'd1;
    localparam logic [2:0] PSME_BIT_RA_R2 = 3'd2;
    localparam logic [2:0] PSME_BIT_RA_R3 = 3'd3;
    localparam logic [2:0] PSME_BIT_RA_R4 = 3'd4;
    localparam logic [2:0] PSME_BIT_RA_R5 = 3'd5;
    localparam logic [2:0] PSME_BIT_RA_R6 = 3'd6;
    localparam logic [2:0] PSME_BIT_RA_R7 = 3'd7;
    localparam logic PSME_WAIT_POL_LOW = 1'd0;
    localparam logic PSME_WAIT_POL_HIGH = 1'd1;
    localparam logic PSME_IRQ_CLEAR_SET = 1'd0;
    localparam logic PSME_IRQ_CLEAR_CLEAR = 1'd1;
    localparam logic PSME_IRQ_WAIT_NOWAIT = 1'd0;
    localparam logic PSME_IRQ_WAIT_WAIT = 1'd1;
    localparam logic [1:0] PSME_IRQ_REL_ABS = 2'd0;
    localparam logic [1:0] PSME_IRQ_REL_REL = 2'd2;
    localparam logic PSME_EV_ALL_ANY = 1'd0;
    localparam logic PSME_EV_ALL_ALL = 1'd1;
    localparam logic PSME_T_ALL_ANY = 1'd0;
    localparam logic PSME_T_ALL_ALL = 1'd1;
    localparam logic [2:0] PSME_T_REG_X = 3'd0;
    localparam logic [2:0] PSME_T_REG_Y = 3'd1;
    localparam logic [2:0] PSME_T_REG_R2 = 3'd2;
    localparam logic [2:0] PSME_T_REG_R3 = 3'd3;
    localparam logic [2:0] PSME_T_REG_R4 = 3'd4;
    localparam logic [2:0] PSME_T_REG_R5 = 3'd5;
    localparam logic [2:0] PSME_T_REG_R6 = 3'd6;
    localparam logic [2:0] PSME_T_REG_R7 = 3'd7;
    localparam logic [4:0] PSME_IN_SRC_PINS = 5'd0;
    localparam logic [4:0] PSME_IN_SRC_X = 5'd1;
    localparam logic [4:0] PSME_IN_SRC_Y = 5'd2;
    localparam logic [4:0] PSME_IN_SRC_NULL = 5'd3;
    localparam logic [4:0] PSME_IN_SRC_ISR = 5'd6;
    localparam logic [4:0] PSME_IN_SRC_OSR = 5'd7;
    localparam logic [4:0] PSME_IN_SRC_R2 = 5'd8;
    localparam logic [4:0] PSME_IN_SRC_R3 = 5'd9;
    localparam logic [4:0] PSME_IN_SRC_STATUS = 5'd10;
    localparam logic [4:0] PSME_IN_SRC_TIMESTAMP = 5'd11;
    localparam logic [4:0] PSME_IN_SRC_R4 = 5'd13;
    localparam logic [4:0] PSME_IN_SRC_R5 = 5'd14;
    localparam logic [4:0] PSME_IN_SRC_R6 = 5'd15;
    localparam logic [4:0] PSME_IN_SRC_R7 = 5'd16;
    localparam logic [4:0] PSME_OUT_DEST_PINS = 5'd0;
    localparam logic [4:0] PSME_OUT_DEST_X = 5'd1;
    localparam logic [4:0] PSME_OUT_DEST_Y = 5'd2;
    localparam logic [4:0] PSME_OUT_DEST_NULL = 5'd3;
    localparam logic [4:0] PSME_OUT_DEST_PINDIRS = 5'd4;
    localparam logic [4:0] PSME_OUT_DEST_PC = 5'd5;
    localparam logic [4:0] PSME_OUT_DEST_ISR = 5'd6;
    localparam logic [4:0] PSME_OUT_DEST_R2 = 5'd8;
    localparam logic [4:0] PSME_OUT_DEST_R3 = 5'd9;
    localparam logic [4:0] PSME_OUT_DEST_EXEC = 5'd12;
    localparam logic [4:0] PSME_OUT_DEST_R4 = 5'd13;
    localparam logic [4:0] PSME_OUT_DEST_R5 = 5'd14;
    localparam logic [4:0] PSME_OUT_DEST_R6 = 5'd15;
    localparam logic [4:0] PSME_OUT_DEST_R7 = 5'd16;
    localparam logic PSME_IF_FULL_PLAIN = 1'd0;
    localparam logic PSME_IF_FULL_IFFULL = 1'd1;
    localparam logic PSME_IF_EMPTY_PLAIN = 1'd0;
    localparam logic PSME_IF_EMPTY_IFEMPTY = 1'd1;
    localparam logic PSME_BLOCK_NOBLOCK = 1'd0;
    localparam logic PSME_BLOCK_BLOCK = 1'd1;
    localparam logic [4:0] PSME_MOV_SRC_PINS = 5'd0;
    localparam logic [4:0] PSME_MOV_SRC_X = 5'd1;
    localparam logic [4:0] PSME_MOV_SRC_Y = 5'd2;
    localparam logic [4:0] PSME_MOV_SRC_NULL = 5'd3;
    localparam logic [4:0] PSME_MOV_SRC_ISR = 5'd6;
    localparam logic [4:0] PSME_MOV_SRC_OSR = 5'd7;
    localparam logic [4:0] PSME_MOV_SRC_R2 = 5'd8;
    localparam logic [4:0] PSME_MOV_SRC_R3 = 5'd9;
    localparam logic [4:0] PSME_MOV_SRC_STATUS = 5'd10;
    localparam logic [4:0] PSME_MOV_SRC_TIMESTAMP = 5'd11;
    localparam logic [4:0] PSME_MOV_SRC_R4 = 5'd13;
    localparam logic [4:0] PSME_MOV_SRC_R5 = 5'd14;
    localparam logic [4:0] PSME_MOV_SRC_R6 = 5'd15;
    localparam logic [4:0] PSME_MOV_SRC_R7 = 5'd16;
    localparam logic [1:0] PSME_MOV_OP_NONE = 2'd0;
    localparam logic [1:0] PSME_MOV_OP_INVERT = 2'd1;
    localparam logic [1:0] PSME_MOV_OP_REVERSE = 2'd2;
    localparam logic [1:0] PSME_MOV_OP_INCREMENT = 2'd3;
    localparam logic [4:0] PSME_MOV_DEST_PINS = 5'd0;
    localparam logic [4:0] PSME_MOV_DEST_X = 5'd1;
    localparam logic [4:0] PSME_MOV_DEST_Y = 5'd2;
    localparam logic [4:0] PSME_MOV_DEST_PINDIRS = 5'd4;
    localparam logic [4:0] PSME_MOV_DEST_PC = 5'd5;
    localparam logic [4:0] PSME_MOV_DEST_ISR = 5'd6;
    localparam logic [4:0] PSME_MOV_DEST_OSR = 5'd7;
    localparam logic [4:0] PSME_MOV_DEST_R2 = 5'd8;
    localparam logic [4:0] PSME_MOV_DEST_R3 = 5'd9;
    localparam logic [4:0] PSME_MOV_DEST_EXEC = 5'd12;
    localparam logic [4:0] PSME_MOV_DEST_R4 = 5'd13;
    localparam logic [4:0] PSME_MOV_DEST_R5 = 5'd14;
    localparam logic [4:0] PSME_MOV_DEST_R6 = 5'd15;
    localparam logic [4:0] PSME_MOV_DEST_R7 = 5'd16;
    localparam logic [4:0] PSME_MB_SRC_PINS = 5'd0;
    localparam logic [4:0] PSME_MB_SRC_X = 5'd1;
    localparam logic [4:0] PSME_MB_SRC_Y = 5'd2;
    localparam logic [4:0] PSME_MB_SRC_NULL = 5'd3;
    localparam logic [4:0] PSME_MB_SRC_ISR = 5'd6;
    localparam logic [4:0] PSME_MB_SRC_OSR = 5'd7;
    localparam logic [4:0] PSME_MB_SRC_R2 = 5'd8;
    localparam logic [4:0] PSME_MB_SRC_R3 = 5'd9;
    localparam logic [4:0] PSME_MB_SRC_STATUS = 5'd10;
    localparam logic [4:0] PSME_MB_SRC_TIMESTAMP = 5'd11;
    localparam logic [4:0] PSME_MB_SRC_R4 = 5'd13;
    localparam logic [4:0] PSME_MB_SRC_R5 = 5'd14;
    localparam logic [4:0] PSME_MB_SRC_R6 = 5'd15;
    localparam logic [4:0] PSME_MB_SRC_R7 = 5'd16;
    localparam logic [4:0] PSME_MB_DEST_PINS = 5'd0;
    localparam logic [4:0] PSME_MB_DEST_X = 5'd1;
    localparam logic [4:0] PSME_MB_DEST_Y = 5'd2;
    localparam logic [4:0] PSME_MB_DEST_PINDIRS = 5'd4;
    localparam logic [4:0] PSME_MB_DEST_PC = 5'd5;
    localparam logic [4:0] PSME_MB_DEST_ISR = 5'd6;
    localparam logic [4:0] PSME_MB_DEST_OSR = 5'd7;
    localparam logic [4:0] PSME_MB_DEST_R2 = 5'd8;
    localparam logic [4:0] PSME_MB_DEST_R3 = 5'd9;
    localparam logic [4:0] PSME_MB_DEST_EXEC = 5'd12;
    localparam logic [4:0] PSME_MB_DEST_R4 = 5'd13;
    localparam logic [4:0] PSME_MB_DEST_R5 = 5'd14;
    localparam logic [4:0] PSME_MB_DEST_R6 = 5'd15;
    localparam logic [4:0] PSME_MB_DEST_R7 = 5'd16;
    localparam logic [4:0] PSME_SET_DEST_PINS = 5'd0;
    localparam logic [4:0] PSME_SET_DEST_X = 5'd1;
    localparam logic [4:0] PSME_SET_DEST_Y = 5'd2;
    localparam logic [4:0] PSME_SET_DEST_PINDIRS = 5'd4;
    localparam logic [4:0] PSME_SET_DEST_PC = 5'd5;
    localparam logic [4:0] PSME_SET_DEST_ISR = 5'd6;
    localparam logic [4:0] PSME_SET_DEST_OSR = 5'd7;
    localparam logic [4:0] PSME_SET_DEST_R2 = 5'd8;
    localparam logic [4:0] PSME_SET_DEST_R3 = 5'd9;
    localparam logic [4:0] PSME_SET_DEST_R4 = 5'd13;
    localparam logic [4:0] PSME_SET_DEST_R5 = 5'd14;
    localparam logic [4:0] PSME_SET_DEST_R6 = 5'd15;
    localparam logic [4:0] PSME_SET_DEST_R7 = 5'd16;
    localparam logic [2:0] PSME_IMM_RD_X = 3'd0;
    localparam logic [2:0] PSME_IMM_RD_Y = 3'd1;
    localparam logic [2:0] PSME_IMM_RD_R2 = 3'd2;
    localparam logic [2:0] PSME_IMM_RD_R3 = 3'd3;
    localparam logic [2:0] PSME_IMM_RD_R4 = 3'd4;
    localparam logic [2:0] PSME_IMM_RD_R5 = 3'd5;
    localparam logic [2:0] PSME_IMM_RD_R6 = 3'd6;
    localparam logic [2:0] PSME_IMM_RD_R7 = 3'd7;
    localparam logic [2:0] PSME_ALU_OP_AND = 3'd0;
    localparam logic [2:0] PSME_ALU_OP_OR = 3'd1;
    localparam logic [2:0] PSME_ALU_OP_XOR = 3'd2;
    localparam logic [2:0] PSME_ALU_OP_SHL = 3'd3;
    localparam logic [2:0] PSME_ALU_OP_SHR = 3'd4;
    localparam logic [2:0] PSME_ALU_OP_ADD = 3'd5;
    localparam logic [2:0] PSME_ALU_OP_SUB = 3'd6;
    localparam logic [2:0] PSME_ALU_OP_SRA = 3'd7;
    localparam logic [2:0] PSME_ALU_RD_X = 3'd0;
    localparam logic [2:0] PSME_ALU_RD_Y = 3'd1;
    localparam logic [2:0] PSME_ALU_RD_R2 = 3'd2;
    localparam logic [2:0] PSME_ALU_RD_R3 = 3'd3;
    localparam logic [2:0] PSME_ALU_RD_R4 = 3'd4;
    localparam logic [2:0] PSME_ALU_RD_R5 = 3'd5;
    localparam logic [2:0] PSME_ALU_RD_R6 = 3'd6;
    localparam logic [2:0] PSME_ALU_RD_R7 = 3'd7;
    localparam logic [2:0] PSME_ALU_RA_X = 3'd0;
    localparam logic [2:0] PSME_ALU_RA_Y = 3'd1;
    localparam logic [2:0] PSME_ALU_RA_R2 = 3'd2;
    localparam logic [2:0] PSME_ALU_RA_R3 = 3'd3;
    localparam logic [2:0] PSME_ALU_RA_R4 = 3'd4;
    localparam logic [2:0] PSME_ALU_RA_R5 = 3'd5;
    localparam logic [2:0] PSME_ALU_RA_R6 = 3'd6;
    localparam logic [2:0] PSME_ALU_RA_R7 = 3'd7;
    localparam logic [2:0] PSME_ALU_RB_X = 3'd0;
    localparam logic [2:0] PSME_ALU_RB_Y = 3'd1;
    localparam logic [2:0] PSME_ALU_RB_R2 = 3'd2;
    localparam logic [2:0] PSME_ALU_RB_R3 = 3'd3;
    localparam logic [2:0] PSME_ALU_RB_R4 = 3'd4;
    localparam logic [2:0] PSME_ALU_RB_R5 = 3'd5;
    localparam logic [2:0] PSME_ALU_RB_R6 = 3'd6;
    localparam logic [2:0] PSME_ALU_RB_R7 = 3'd7;
    localparam logic [2:0] PSME_ALUI_OP_AND = 3'd0;
    localparam logic [2:0] PSME_ALUI_OP_OR = 3'd1;
    localparam logic [2:0] PSME_ALUI_OP_XOR = 3'd2;
    localparam logic [2:0] PSME_ALUI_OP_SHL = 3'd3;
    localparam logic [2:0] PSME_ALUI_OP_SHR = 3'd4;
    localparam logic [2:0] PSME_ALUI_OP_ADD = 3'd5;
    localparam logic [2:0] PSME_ALUI_OP_SUB = 3'd6;
    localparam logic [2:0] PSME_ALUI_OP_SRA = 3'd7;
    localparam logic [2:0] PSME_ALUI_RD_X = 3'd0;
    localparam logic [2:0] PSME_ALUI_RD_Y = 3'd1;
    localparam logic [2:0] PSME_ALUI_RD_R2 = 3'd2;
    localparam logic [2:0] PSME_ALUI_RD_R3 = 3'd3;
    localparam logic [2:0] PSME_ALUI_RD_R4 = 3'd4;
    localparam logic [2:0] PSME_ALUI_RD_R5 = 3'd5;
    localparam logic [2:0] PSME_ALUI_RD_R6 = 3'd6;
    localparam logic [2:0] PSME_ALUI_RD_R7 = 3'd7;
    localparam logic [1:0] PSME_LANE_A_B0 = 2'd0;
    localparam logic [1:0] PSME_LANE_A_B1 = 2'd1;
    localparam logic [1:0] PSME_LANE_A_B2 = 2'd2;
    localparam logic [1:0] PSME_LANE_A_B3 = 2'd3;
    localparam logic [1:0] PSME_LANE_B_B0 = 2'd0;
    localparam logic [1:0] PSME_LANE_B_B1 = 2'd1;
    localparam logic [1:0] PSME_LANE_B_B2 = 2'd2;
    localparam logic [1:0] PSME_LANE_B_B3 = 2'd3;
    /* verilator lint_on UNUSEDPARAM */

    // Decoded instruction flags
    logic is_jmp;
    logic is_jmp_pin;
    logic is_jmp_osre;
    logic is_jmp_zero;
    logic is_jmp_nz;
    logic is_jmp_dec;
    logic is_jmp_eq;
    logic is_jmp_ne;
    logic is_jmp_match;
    logic is_jmp_pending;
    logic is_jmp_timeout;
    logic is_jmp_ltu;
    logic is_jmp_geu;
    logic is_jmp_lt;
    logic is_jmp_ge;
    logic is_jbit;
    logic is_wait_gpio;
    logic is_wait_pin;
    logic is_wait_irq;
    logic is_wait_jmppin;
    logic is_wait_ev;
    logic is_wait_evt;
    logic is_wait_gpio_t;
    logic is_wait_pin_t;
    logic is_wait_irq_t;
    logic is_wait_jmppin_t;
    logic is_in;
    logic is_out;
    logic is_push;
    logic is_pull;
    logic is_mov;
    logic is_mov_to_mbox;
    logic is_mov_from_mbox;
    logic is_mov_rxfifo_y;
    logic is_mov_rxfifo;
    logic is_mov_osr_rxfifo_y;
    logic is_mov_osr_rxfifo;
    logic is_irq;
    logic is_set;
    logic is_movi;
    logic is_movhi;
    logic is_emit;
    logic is_alu;
    logic is_alui;
    logic is_mac;
    logic is_dot4;
    logic is_illegal;

    // Field slices of instr
    assign f_opcode = instr[31:27];
    assign f_side_en = instr[26];
    assign f_side_val = instr[25:21];
    assign f_delay = instr[20:16];
    assign f_addr = instr[6:0];
    assign f_jsel = instr[10:7];
    assign f_ra = instr[13:11];
    assign f_ev_k = instr[15:13];
    assign f_csel = instr[15:13];
    assign f_cra = instr[9:7];
    assign f_crb = instr[12:10];
    assign f_bit_pol = instr[7];
    assign f_bit_n = instr[12:8];
    assign f_bit_ra = instr[15:13];
    assign f_wait_pol = instr[7];
    assign f_wait_src = instr[6:5];
    assign f_wait_index = instr[4:0];
    assign f_irq_clear = instr[6];
    assign f_irq_wait = instr[5];
    assign f_irq_rel = instr[4:3];
    assign f_irq_num = instr[2:0];
    assign f_ev_mask = instr[7:0];
    assign f_ev_all = instr[8];
    assign f_t_target = instr[14:8];
    assign f_t_all = instr[15];
    assign f_t_reg = instr[18:16];
    assign f_in_src = instr[9:5];
    assign f_out_dest = instr[9:5];
    assign f_bit_count = instr[4:0];
    assign f_if_full = instr[1];
    assign f_if_empty = instr[1];
    assign f_block = instr[0];
    assign f_mov_src = instr[4:0];
    assign f_mov_op = instr[6:5];
    assign f_mov_dest = instr[11:7];
    assign f_mov_mb = instr[12];
    assign f_mb_src = instr[4:0];
    assign f_mb_dest = instr[11:7];
    assign f_mb_dir = instr[5];
    assign f_mbox_k = instr[15:13];
    assign f_rx_dir = instr[4];
    assign f_rx_by_imm = instr[3];
    assign f_rx_index = instr[2:0];
    assign f_set_dest = instr[15:11];
    assign f_set_data = instr[10:0];
    assign f_imm16 = instr[15:0];
    assign f_imm_rd = instr[18:16];
    assign f_emit_mask = instr[3:0];
    assign f_alu_op = instr[11:9];
    assign f_alu_rd = instr[8:6];
    assign f_alu_ra = instr[5:3];
    assign f_alu_rb = instr[2:0];
    assign f_alui_op = instr[15:13];
    assign f_alui_rd = instr[12:10];
    assign f_imm10 = instr[9:0];
    assign f_mac_mode = instr[9];
    assign f_lane_a = instr[11:10];
    assign f_lane_b = instr[13:12];

    // Decode: opcode match and legal fields
    assign is_jmp = ((instr & 32'hf800ff80) == 32'h8000000)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_pin = ((instr & 32'hf800ff80) == 32'h8000080)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_osre = ((instr & 32'hf800ff80) == 32'h8000100)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_zero = ((instr & 32'hf800c780) == 32'h8000180)
        && (f_ra == PSME_RA_X || f_ra == PSME_RA_Y || f_ra == PSME_RA_R2 || f_ra == PSME_RA_R3 || f_ra == PSME_RA_R4 || f_ra == PSME_RA_R5 || f_ra == PSME_RA_R6 || f_ra == PSME_RA_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_nz = ((instr & 32'hf800c780) == 32'h8000200)
        && (f_ra == PSME_RA_X || f_ra == PSME_RA_Y || f_ra == PSME_RA_R2 || f_ra == PSME_RA_R3 || f_ra == PSME_RA_R4 || f_ra == PSME_RA_R5 || f_ra == PSME_RA_R6 || f_ra == PSME_RA_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_dec = ((instr & 32'hf800c780) == 32'h8000280)
        && (f_ra == PSME_RA_X || f_ra == PSME_RA_Y || f_ra == PSME_RA_R2 || f_ra == PSME_RA_R3 || f_ra == PSME_RA_R4 || f_ra == PSME_RA_R5 || f_ra == PSME_RA_R6 || f_ra == PSME_RA_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_eq = ((instr & 32'hf800e000) == 32'ha0000000)
        && (f_cra == PSME_CRA_X || f_cra == PSME_CRA_Y || f_cra == PSME_CRA_R2 || f_cra == PSME_CRA_R3 || f_cra == PSME_CRA_R4 || f_cra == PSME_CRA_R5 || f_cra == PSME_CRA_R6 || f_cra == PSME_CRA_R7)
        && (f_crb == PSME_CRB_X || f_crb == PSME_CRB_Y || f_crb == PSME_CRB_R2 || f_crb == PSME_CRB_R3 || f_crb == PSME_CRB_R4 || f_crb == PSME_CRB_R5 || f_crb == PSME_CRB_R6 || f_crb == PSME_CRB_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_ne = ((instr & 32'hf800e000) == 32'ha0002000)
        && (f_cra == PSME_CRA_X || f_cra == PSME_CRA_Y || f_cra == PSME_CRA_R2 || f_cra == PSME_CRA_R3 || f_cra == PSME_CRA_R4 || f_cra == PSME_CRA_R5 || f_cra == PSME_CRA_R6 || f_cra == PSME_CRA_R7)
        && (f_crb == PSME_CRB_X || f_crb == PSME_CRB_Y || f_crb == PSME_CRB_R2 || f_crb == PSME_CRB_R3 || f_crb == PSME_CRB_R4 || f_crb == PSME_CRB_R5 || f_crb == PSME_CRB_R6 || f_crb == PSME_CRB_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_match = ((instr & 32'hf8001f80) == 32'h8000400)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_pending = ((instr & 32'hf8001f80) == 32'h8000480)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_timeout = ((instr & 32'hf800ff80) == 32'h8000500)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_ltu = ((instr & 32'hf800e000) == 32'ha0004000)
        && (f_cra == PSME_CRA_X || f_cra == PSME_CRA_Y || f_cra == PSME_CRA_R2 || f_cra == PSME_CRA_R3 || f_cra == PSME_CRA_R4 || f_cra == PSME_CRA_R5 || f_cra == PSME_CRA_R6 || f_cra == PSME_CRA_R7)
        && (f_crb == PSME_CRB_X || f_crb == PSME_CRB_Y || f_crb == PSME_CRB_R2 || f_crb == PSME_CRB_R3 || f_crb == PSME_CRB_R4 || f_crb == PSME_CRB_R5 || f_crb == PSME_CRB_R6 || f_crb == PSME_CRB_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_geu = ((instr & 32'hf800e000) == 32'ha0006000)
        && (f_cra == PSME_CRA_X || f_cra == PSME_CRA_Y || f_cra == PSME_CRA_R2 || f_cra == PSME_CRA_R3 || f_cra == PSME_CRA_R4 || f_cra == PSME_CRA_R5 || f_cra == PSME_CRA_R6 || f_cra == PSME_CRA_R7)
        && (f_crb == PSME_CRB_X || f_crb == PSME_CRB_Y || f_crb == PSME_CRB_R2 || f_crb == PSME_CRB_R3 || f_crb == PSME_CRB_R4 || f_crb == PSME_CRB_R5 || f_crb == PSME_CRB_R6 || f_crb == PSME_CRB_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_lt = ((instr & 32'hf800e000) == 32'ha0008000)
        && (f_cra == PSME_CRA_X || f_cra == PSME_CRA_Y || f_cra == PSME_CRA_R2 || f_cra == PSME_CRA_R3 || f_cra == PSME_CRA_R4 || f_cra == PSME_CRA_R5 || f_cra == PSME_CRA_R6 || f_cra == PSME_CRA_R7)
        && (f_crb == PSME_CRB_X || f_crb == PSME_CRB_Y || f_crb == PSME_CRB_R2 || f_crb == PSME_CRB_R3 || f_crb == PSME_CRB_R4 || f_crb == PSME_CRB_R5 || f_crb == PSME_CRB_R6 || f_crb == PSME_CRB_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jmp_ge = ((instr & 32'hf800e000) == 32'ha000a000)
        && (f_cra == PSME_CRA_X || f_cra == PSME_CRA_Y || f_cra == PSME_CRA_R2 || f_cra == PSME_CRA_R3 || f_cra == PSME_CRA_R4 || f_cra == PSME_CRA_R5 || f_cra == PSME_CRA_R6 || f_cra == PSME_CRA_R7)
        && (f_crb == PSME_CRB_X || f_crb == PSME_CRB_Y || f_crb == PSME_CRB_R2 || f_crb == PSME_CRB_R3 || f_crb == PSME_CRB_R4 || f_crb == PSME_CRB_R5 || f_crb == PSME_CRB_R6 || f_crb == PSME_CRB_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_jbit = ((instr & 32'hf8000000) == 32'h10000000)
        && (f_bit_ra == PSME_BIT_RA_X || f_bit_ra == PSME_BIT_RA_Y || f_bit_ra == PSME_BIT_RA_R2 || f_bit_ra == PSME_BIT_RA_R3 || f_bit_ra == PSME_BIT_RA_R4 || f_bit_ra == PSME_BIT_RA_R5 || f_bit_ra == PSME_BIT_RA_R6 || f_bit_ra == PSME_BIT_RA_R7)
        && (f_bit_pol == PSME_BIT_POL_CLEAR || f_bit_pol == PSME_BIT_POL_SET)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_wait_gpio = ((instr & 32'hf800ff60) == 32'h18000000)
        && (f_wait_pol == PSME_WAIT_POL_LOW || f_wait_pol == PSME_WAIT_POL_HIGH)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_wait_pin = ((instr & 32'hf800ff60) == 32'h18000020)
        && (f_wait_pol == PSME_WAIT_POL_LOW || f_wait_pol == PSME_WAIT_POL_HIGH)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_wait_irq = ((instr & 32'hf800ff60) == 32'h18000040)
        && (f_wait_pol == PSME_WAIT_POL_LOW || f_wait_pol == PSME_WAIT_POL_HIGH)
        && (f_irq_rel == PSME_IRQ_REL_ABS || f_irq_rel == PSME_IRQ_REL_REL)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_wait_jmppin = ((instr & 32'hf800ff60) == 32'h18000060)
        && (f_wait_pol == PSME_WAIT_POL_LOW || f_wait_pol == PSME_WAIT_POL_HIGH)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_wait_ev = ((instr & 32'hf800fe00) == 32'h20000000)
        && (f_ev_all == PSME_EV_ALL_ANY || f_ev_all == PSME_EV_ALL_ALL)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_wait_evt = ((instr & 32'hf8180000) == 32'h28000000)
        && (f_t_all == PSME_T_ALL_ANY || f_t_all == PSME_T_ALL_ALL)
        && (f_t_reg == PSME_T_REG_X || f_t_reg == PSME_T_REG_Y || f_t_reg == PSME_T_REG_R2 || f_t_reg == PSME_T_REG_R3 || f_t_reg == PSME_T_REG_R4 || f_t_reg == PSME_T_REG_R5 || f_t_reg == PSME_T_REG_R6 || f_t_reg == PSME_T_REG_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_wait_gpio_t = ((instr & 32'hf8188060) == 32'ha8000000)
        && (f_wait_pol == PSME_WAIT_POL_LOW || f_wait_pol == PSME_WAIT_POL_HIGH)
        && (f_t_reg == PSME_T_REG_X || f_t_reg == PSME_T_REG_Y || f_t_reg == PSME_T_REG_R2 || f_t_reg == PSME_T_REG_R3 || f_t_reg == PSME_T_REG_R4 || f_t_reg == PSME_T_REG_R5 || f_t_reg == PSME_T_REG_R6 || f_t_reg == PSME_T_REG_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_wait_pin_t = ((instr & 32'hf8188060) == 32'ha8000020)
        && (f_wait_pol == PSME_WAIT_POL_LOW || f_wait_pol == PSME_WAIT_POL_HIGH)
        && (f_t_reg == PSME_T_REG_X || f_t_reg == PSME_T_REG_Y || f_t_reg == PSME_T_REG_R2 || f_t_reg == PSME_T_REG_R3 || f_t_reg == PSME_T_REG_R4 || f_t_reg == PSME_T_REG_R5 || f_t_reg == PSME_T_REG_R6 || f_t_reg == PSME_T_REG_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_wait_irq_t = ((instr & 32'hf8188060) == 32'ha8000040)
        && (f_wait_pol == PSME_WAIT_POL_LOW || f_wait_pol == PSME_WAIT_POL_HIGH)
        && (f_irq_rel == PSME_IRQ_REL_ABS || f_irq_rel == PSME_IRQ_REL_REL)
        && (f_t_reg == PSME_T_REG_X || f_t_reg == PSME_T_REG_Y || f_t_reg == PSME_T_REG_R2 || f_t_reg == PSME_T_REG_R3 || f_t_reg == PSME_T_REG_R4 || f_t_reg == PSME_T_REG_R5 || f_t_reg == PSME_T_REG_R6 || f_t_reg == PSME_T_REG_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_wait_jmppin_t = ((instr & 32'hf8188060) == 32'ha8000060)
        && (f_wait_pol == PSME_WAIT_POL_LOW || f_wait_pol == PSME_WAIT_POL_HIGH)
        && (f_t_reg == PSME_T_REG_X || f_t_reg == PSME_T_REG_Y || f_t_reg == PSME_T_REG_R2 || f_t_reg == PSME_T_REG_R3 || f_t_reg == PSME_T_REG_R4 || f_t_reg == PSME_T_REG_R5 || f_t_reg == PSME_T_REG_R6 || f_t_reg == PSME_T_REG_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_in = ((instr & 32'hf800fc00) == 32'h30000000)
        && (f_in_src == PSME_IN_SRC_PINS || f_in_src == PSME_IN_SRC_X || f_in_src == PSME_IN_SRC_Y || f_in_src == PSME_IN_SRC_NULL || f_in_src == PSME_IN_SRC_ISR || f_in_src == PSME_IN_SRC_OSR || f_in_src == PSME_IN_SRC_R2 || f_in_src == PSME_IN_SRC_R3 || f_in_src == PSME_IN_SRC_STATUS || f_in_src == PSME_IN_SRC_TIMESTAMP || f_in_src == PSME_IN_SRC_R4 || f_in_src == PSME_IN_SRC_R5 || f_in_src == PSME_IN_SRC_R6 || f_in_src == PSME_IN_SRC_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_out = ((instr & 32'hf800fc00) == 32'h38000000)
        && (f_out_dest == PSME_OUT_DEST_PINS || f_out_dest == PSME_OUT_DEST_X || f_out_dest == PSME_OUT_DEST_Y || f_out_dest == PSME_OUT_DEST_NULL || f_out_dest == PSME_OUT_DEST_PINDIRS || f_out_dest == PSME_OUT_DEST_PC || f_out_dest == PSME_OUT_DEST_ISR || f_out_dest == PSME_OUT_DEST_R2 || f_out_dest == PSME_OUT_DEST_R3 || f_out_dest == PSME_OUT_DEST_EXEC || f_out_dest == PSME_OUT_DEST_R4 || f_out_dest == PSME_OUT_DEST_R5 || f_out_dest == PSME_OUT_DEST_R6 || f_out_dest == PSME_OUT_DEST_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_push = ((instr & 32'hf800fffc) == 32'h40000000)
        && (f_if_full == PSME_IF_FULL_PLAIN || f_if_full == PSME_IF_FULL_IFFULL)
        && (f_block == PSME_BLOCK_NOBLOCK || f_block == PSME_BLOCK_BLOCK)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_pull = ((instr & 32'hf800fffc) == 32'h48000000)
        && (f_if_empty == PSME_IF_EMPTY_PLAIN || f_if_empty == PSME_IF_EMPTY_IFEMPTY)
        && (f_block == PSME_BLOCK_NOBLOCK || f_block == PSME_BLOCK_BLOCK)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_mov = ((instr & 32'hf800f000) == 32'h50000000)
        && (f_mov_dest == PSME_MOV_DEST_PINS || f_mov_dest == PSME_MOV_DEST_X || f_mov_dest == PSME_MOV_DEST_Y || f_mov_dest == PSME_MOV_DEST_PINDIRS || f_mov_dest == PSME_MOV_DEST_PC || f_mov_dest == PSME_MOV_DEST_ISR || f_mov_dest == PSME_MOV_DEST_OSR || f_mov_dest == PSME_MOV_DEST_R2 || f_mov_dest == PSME_MOV_DEST_R3 || f_mov_dest == PSME_MOV_DEST_EXEC || f_mov_dest == PSME_MOV_DEST_R4 || f_mov_dest == PSME_MOV_DEST_R5 || f_mov_dest == PSME_MOV_DEST_R6 || f_mov_dest == PSME_MOV_DEST_R7)
        && (f_mov_op == PSME_MOV_OP_NONE || f_mov_op == PSME_MOV_OP_INVERT || f_mov_op == PSME_MOV_OP_REVERSE || f_mov_op == PSME_MOV_OP_INCREMENT)
        && (f_mov_src == PSME_MOV_SRC_PINS || f_mov_src == PSME_MOV_SRC_X || f_mov_src == PSME_MOV_SRC_Y || f_mov_src == PSME_MOV_SRC_NULL || f_mov_src == PSME_MOV_SRC_ISR || f_mov_src == PSME_MOV_SRC_OSR || f_mov_src == PSME_MOV_SRC_R2 || f_mov_src == PSME_MOV_SRC_R3 || f_mov_src == PSME_MOV_SRC_STATUS || f_mov_src == PSME_MOV_SRC_TIMESTAMP || f_mov_src == PSME_MOV_SRC_R4 || f_mov_src == PSME_MOV_SRC_R5 || f_mov_src == PSME_MOV_SRC_R6 || f_mov_src == PSME_MOV_SRC_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_mov_to_mbox = ((instr & 32'hf8001fe0) == 32'h50001020)
        && (f_mb_src == PSME_MB_SRC_PINS || f_mb_src == PSME_MB_SRC_X || f_mb_src == PSME_MB_SRC_Y || f_mb_src == PSME_MB_SRC_NULL || f_mb_src == PSME_MB_SRC_ISR || f_mb_src == PSME_MB_SRC_OSR || f_mb_src == PSME_MB_SRC_R2 || f_mb_src == PSME_MB_SRC_R3 || f_mb_src == PSME_MB_SRC_STATUS || f_mb_src == PSME_MB_SRC_TIMESTAMP || f_mb_src == PSME_MB_SRC_R4 || f_mb_src == PSME_MB_SRC_R5 || f_mb_src == PSME_MB_SRC_R6 || f_mb_src == PSME_MB_SRC_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_mov_from_mbox = ((instr & 32'hf800107f) == 32'h50001000)
        && (f_mb_dest == PSME_MB_DEST_PINS || f_mb_dest == PSME_MB_DEST_X || f_mb_dest == PSME_MB_DEST_Y || f_mb_dest == PSME_MB_DEST_PINDIRS || f_mb_dest == PSME_MB_DEST_PC || f_mb_dest == PSME_MB_DEST_ISR || f_mb_dest == PSME_MB_DEST_OSR || f_mb_dest == PSME_MB_DEST_R2 || f_mb_dest == PSME_MB_DEST_R3 || f_mb_dest == PSME_MB_DEST_EXEC || f_mb_dest == PSME_MB_DEST_R4 || f_mb_dest == PSME_MB_DEST_R5 || f_mb_dest == PSME_MB_DEST_R6 || f_mb_dest == PSME_MB_DEST_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_mov_rxfifo_y = ((instr & 32'hf800ffff) == 32'h58000000)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_mov_rxfifo = ((instr & 32'hf800fff8) == 32'h58000008)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_mov_osr_rxfifo_y = ((instr & 32'hf800ffff) == 32'h58000010)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_mov_osr_rxfifo = ((instr & 32'hf800fff8) == 32'h58000018)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_irq = ((instr & 32'hf800ff80) == 32'h60000000)
        && (f_irq_clear == PSME_IRQ_CLEAR_SET || f_irq_clear == PSME_IRQ_CLEAR_CLEAR)
        && (f_irq_wait == PSME_IRQ_WAIT_NOWAIT || f_irq_wait == PSME_IRQ_WAIT_WAIT)
        && (f_irq_rel == PSME_IRQ_REL_ABS || f_irq_rel == PSME_IRQ_REL_REL)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_set = ((instr & 32'hf8000000) == 32'h68000000)
        && (f_set_dest == PSME_SET_DEST_PINS || f_set_dest == PSME_SET_DEST_X || f_set_dest == PSME_SET_DEST_Y || f_set_dest == PSME_SET_DEST_PINDIRS || f_set_dest == PSME_SET_DEST_PC || f_set_dest == PSME_SET_DEST_ISR || f_set_dest == PSME_SET_DEST_OSR || f_set_dest == PSME_SET_DEST_R2 || f_set_dest == PSME_SET_DEST_R3 || f_set_dest == PSME_SET_DEST_R4 || f_set_dest == PSME_SET_DEST_R5 || f_set_dest == PSME_SET_DEST_R6 || f_set_dest == PSME_SET_DEST_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_movi = ((instr & 32'hf8180000) == 32'h70000000)
        && (f_imm_rd == PSME_IMM_RD_X || f_imm_rd == PSME_IMM_RD_Y || f_imm_rd == PSME_IMM_RD_R2 || f_imm_rd == PSME_IMM_RD_R3 || f_imm_rd == PSME_IMM_RD_R4 || f_imm_rd == PSME_IMM_RD_R5 || f_imm_rd == PSME_IMM_RD_R6 || f_imm_rd == PSME_IMM_RD_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_movhi = ((instr & 32'hf8180000) == 32'h78000000)
        && (f_imm_rd == PSME_IMM_RD_X || f_imm_rd == PSME_IMM_RD_Y || f_imm_rd == PSME_IMM_RD_R2 || f_imm_rd == PSME_IMM_RD_R3 || f_imm_rd == PSME_IMM_RD_R4 || f_imm_rd == PSME_IMM_RD_R5 || f_imm_rd == PSME_IMM_RD_R6 || f_imm_rd == PSME_IMM_RD_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_emit = ((instr & 32'hf800fff0) == 32'h80000000)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_alu = ((instr & 32'hf800f000) == 32'h88000000)
        && (f_alu_op == PSME_ALU_OP_AND || f_alu_op == PSME_ALU_OP_OR || f_alu_op == PSME_ALU_OP_XOR || f_alu_op == PSME_ALU_OP_SHL || f_alu_op == PSME_ALU_OP_SHR || f_alu_op == PSME_ALU_OP_ADD || f_alu_op == PSME_ALU_OP_SUB || f_alu_op == PSME_ALU_OP_SRA)
        && (f_alu_rd == PSME_ALU_RD_X || f_alu_rd == PSME_ALU_RD_Y || f_alu_rd == PSME_ALU_RD_R2 || f_alu_rd == PSME_ALU_RD_R3 || f_alu_rd == PSME_ALU_RD_R4 || f_alu_rd == PSME_ALU_RD_R5 || f_alu_rd == PSME_ALU_RD_R6 || f_alu_rd == PSME_ALU_RD_R7)
        && (f_alu_ra == PSME_ALU_RA_X || f_alu_ra == PSME_ALU_RA_Y || f_alu_ra == PSME_ALU_RA_R2 || f_alu_ra == PSME_ALU_RA_R3 || f_alu_ra == PSME_ALU_RA_R4 || f_alu_ra == PSME_ALU_RA_R5 || f_alu_ra == PSME_ALU_RA_R6 || f_alu_ra == PSME_ALU_RA_R7)
        && (f_alu_rb == PSME_ALU_RB_X || f_alu_rb == PSME_ALU_RB_Y || f_alu_rb == PSME_ALU_RB_R2 || f_alu_rb == PSME_ALU_RB_R3 || f_alu_rb == PSME_ALU_RB_R4 || f_alu_rb == PSME_ALU_RB_R5 || f_alu_rb == PSME_ALU_RB_R6 || f_alu_rb == PSME_ALU_RB_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_alui = ((instr & 32'hf8000000) == 32'h90000000)
        && (f_alui_op == PSME_ALUI_OP_AND || f_alui_op == PSME_ALUI_OP_OR || f_alui_op == PSME_ALUI_OP_XOR || f_alui_op == PSME_ALUI_OP_SHL || f_alui_op == PSME_ALUI_OP_SHR || f_alui_op == PSME_ALUI_OP_ADD || f_alui_op == PSME_ALUI_OP_SUB || f_alui_op == PSME_ALUI_OP_SRA)
        && (f_alui_rd == PSME_ALUI_RD_X || f_alui_rd == PSME_ALUI_RD_Y || f_alui_rd == PSME_ALUI_RD_R2 || f_alui_rd == PSME_ALUI_RD_R3 || f_alui_rd == PSME_ALUI_RD_R4 || f_alui_rd == PSME_ALUI_RD_R5 || f_alui_rd == PSME_ALUI_RD_R6 || f_alui_rd == PSME_ALUI_RD_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_mac = ((instr & 32'hf800c200) == 32'h98000000)
        && (f_alu_rd == PSME_ALU_RD_X || f_alu_rd == PSME_ALU_RD_Y || f_alu_rd == PSME_ALU_RD_R2 || f_alu_rd == PSME_ALU_RD_R3 || f_alu_rd == PSME_ALU_RD_R4 || f_alu_rd == PSME_ALU_RD_R5 || f_alu_rd == PSME_ALU_RD_R6 || f_alu_rd == PSME_ALU_RD_R7)
        && (f_alu_ra == PSME_ALU_RA_X || f_alu_ra == PSME_ALU_RA_Y || f_alu_ra == PSME_ALU_RA_R2 || f_alu_ra == PSME_ALU_RA_R3 || f_alu_ra == PSME_ALU_RA_R4 || f_alu_ra == PSME_ALU_RA_R5 || f_alu_ra == PSME_ALU_RA_R6 || f_alu_ra == PSME_ALU_RA_R7)
        && (f_lane_a == PSME_LANE_A_B0 || f_lane_a == PSME_LANE_A_B1 || f_lane_a == PSME_LANE_A_B2 || f_lane_a == PSME_LANE_A_B3)
        && (f_alu_rb == PSME_ALU_RB_X || f_alu_rb == PSME_ALU_RB_Y || f_alu_rb == PSME_ALU_RB_R2 || f_alu_rb == PSME_ALU_RB_R3 || f_alu_rb == PSME_ALU_RB_R4 || f_alu_rb == PSME_ALU_RB_R5 || f_alu_rb == PSME_ALU_RB_R6 || f_alu_rb == PSME_ALU_RB_R7)
        && (f_lane_b == PSME_LANE_B_B0 || f_lane_b == PSME_LANE_B_B1 || f_lane_b == PSME_LANE_B_B2 || f_lane_b == PSME_LANE_B_B3)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));
    assign is_dot4 = ((instr & 32'hf800fe00) == 32'h98000200)
        && (f_alu_rd == PSME_ALU_RD_X || f_alu_rd == PSME_ALU_RD_Y || f_alu_rd == PSME_ALU_RD_R2 || f_alu_rd == PSME_ALU_RD_R3 || f_alu_rd == PSME_ALU_RD_R4 || f_alu_rd == PSME_ALU_RD_R5 || f_alu_rd == PSME_ALU_RD_R6 || f_alu_rd == PSME_ALU_RD_R7)
        && (f_alu_ra == PSME_ALU_RA_X || f_alu_ra == PSME_ALU_RA_Y || f_alu_ra == PSME_ALU_RA_R2 || f_alu_ra == PSME_ALU_RA_R3 || f_alu_ra == PSME_ALU_RA_R4 || f_alu_ra == PSME_ALU_RA_R5 || f_alu_ra == PSME_ALU_RA_R6 || f_alu_ra == PSME_ALU_RA_R7)
        && (f_alu_rb == PSME_ALU_RB_X || f_alu_rb == PSME_ALU_RB_Y || f_alu_rb == PSME_ALU_RB_R2 || f_alu_rb == PSME_ALU_RB_R3 || f_alu_rb == PSME_ALU_RB_R4 || f_alu_rb == PSME_ALU_RB_R5 || f_alu_rb == PSME_ALU_RB_R6 || f_alu_rb == PSME_ALU_RB_R7)
        && (f_side_en != 1'd0 || (f_side_val == 5'd0));

    // Illegal: no instruction matched
    assign is_illegal = ~(is_jmp | is_jmp_pin | is_jmp_osre | is_jmp_zero | is_jmp_nz | is_jmp_dec | is_jmp_eq | is_jmp_ne | is_jmp_match | is_jmp_pending | is_jmp_timeout | is_jmp_ltu | is_jmp_geu | is_jmp_lt | is_jmp_ge | is_jbit | is_wait_gpio | is_wait_pin | is_wait_irq | is_wait_jmppin | is_wait_ev | is_wait_evt | is_wait_gpio_t | is_wait_pin_t | is_wait_irq_t | is_wait_jmppin_t | is_in | is_out | is_push | is_pull | is_mov | is_mov_to_mbox | is_mov_from_mbox | is_mov_rxfifo_y | is_mov_rxfifo | is_mov_osr_rxfifo_y | is_mov_osr_rxfifo | is_irq | is_set | is_movi | is_movhi | is_emit | is_alu | is_alui | is_mac | is_dot4);

    // Program counter
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= 7'd0;
        end else if (!pc_stall) begin
            if (pc_jump) pc <= pc_target;
            else pc <= pc + 7'd1;
        end
    end

    // Exactly one instruction flag or is_illegal is set
`ifndef SYNTHESIS
    always_comb begin
        assert ($onehot({is_jmp, is_jmp_pin, is_jmp_osre, is_jmp_zero, is_jmp_nz, is_jmp_dec, is_jmp_eq, is_jmp_ne, is_jmp_match, is_jmp_pending, is_jmp_timeout, is_jmp_ltu, is_jmp_geu, is_jmp_lt, is_jmp_ge, is_jbit, is_wait_gpio, is_wait_pin, is_wait_irq, is_wait_jmppin, is_wait_ev, is_wait_evt, is_wait_gpio_t, is_wait_pin_t, is_wait_irq_t, is_wait_jmppin_t, is_in, is_out, is_push, is_pull, is_mov, is_mov_to_mbox, is_mov_from_mbox, is_mov_rxfifo_y, is_mov_rxfifo, is_mov_osr_rxfifo_y, is_mov_osr_rxfifo, is_irq, is_set, is_movi, is_movhi, is_emit, is_alu, is_alui, is_mac, is_dot4, is_illegal})) else $error("isa-scaffold: instr %h decodes to not exactly one flag", instr);
    end
`endif

// isa-scaffold: GENERATE END

// ============================================================================
// Helpers
// ============================================================================
// Rotate an 8-bit pin vector left by a pin number (modulo 8)
function automatic logic [7:0] rotl8(input logic [7:0] v, input logic [2:0] n);
    rotl8 = (v << n) | (v >> (4'd8 - {1'b0, n}));
endfunction

// Mask of the low n bits, n = 0..8 (n > 8 acts as 8)
function automatic logic [7:0] lowmask8(input logic [5:0] n);
    lowmask8 = (n >= 6'd8) ? 8'hFF : ((8'd1 << n[2:0]) - 8'd1);
endfunction

function automatic logic [31:0] lowmask32(input logic [5:0] n);   // n = 0..32
    lowmask32 = (n >= 6'd32) ? 32'hFFFF_FFFF : ((32'd1 << n[4:0]) - 32'd1);
endfunction

function automatic logic [31:0] rev32(input logic [31:0] v);
    for (int i = 0; i < 32; i++) rev32[i] = v[31 - i];
endfunction

function automatic logic [2:0] reg_of_loc(input logic [4:0] loc);   // x y r2 .. r7 -> 0..7
    case (loc)
        LOC_X:   reg_of_loc = 3'd0;
        LOC_Y:   reg_of_loc = 3'd1;
        LOC_R2:  reg_of_loc = 3'd2;
        LOC_R3:  reg_of_loc = 3'd3;
        LOC_R4:  reg_of_loc = 3'd4;
        LOC_R5:  reg_of_loc = 3'd5;
        LOC_R6:  reg_of_loc = 3'd6;
        default: reg_of_loc = 3'd7;
    endcase
endfunction

// irq index: abs = the flag; rel = the flag number plus the SM number, modulo 4 in the low two bits
function automatic logic [2:0] irq_index(input logic [1:0] rel, input logic [2:0] num);
    irq_index = (rel == 2'b10) ? {num[2], num[1:0] + 2'(SM_IDX)} : num;
endfunction

// ============================================================================
// Values every instruction can read
// ============================================================================
// Pins from IN_BASE (bit i = pin (IN_BASE + i) mod 8), the bits from IN_COUNT up read 0 (req-pio-36)
wire [7:0]  in_rot     = rotl8(pin_in, 3'd0 - cfg_in_base[2:0]);   // in_rot[i] = pin_in[(base + i) mod 8]
wire [31:0] pins_value = {4{in_rot}} & lowmask32((cfg_in_count == 5'd0) ? 6'd32 : {1'b0, cfg_in_count});

// mov status: a FIFO level below STATUS_N, or with STATUS_IRQ a flag (index mode 00 / 10; 01 / 11 name a
// neighbour PSM-E does not have: reads all zeros)
logic [31:0] status_value;
always_comb begin
    logic [1:0] st_mode;
    st_mode = {cfg_status_sel, cfg_status_n[3]};
    if (cfg_status_irq)
        status_value = (!st_mode[0] && irq_flags[irq_index(st_mode, cfg_status_n[2:0])]) ? '1 : '0;
    else if (!cfg_status_sel)
        status_value = (tx_level < cfg_status_n) ? '1 : '0;
    else
        status_value = (rx_level < cfg_status_n) ? '1 : '0;
end

function automatic logic [31:0] src_value(input logic [4:0] loc, input logic [31:0] pv, input logic [31:0] sv,
                                          input logic [31:0] ts, input logic [31:0] i_sr, input logic [31:0] o_sr,
                                          input logic [7:0][31:0] r);   // packed: Yosys refuses unpacked ports (BUG-0324)
    case (loc)
        LOC_PINS:      src_value = pv;
        LOC_ISR:       src_value = i_sr;
        LOC_OSR:       src_value = o_sr;
        LOC_STATUS:    src_value = sv;
        LOC_TIMESTAMP: src_value = ts;
        LOC_X, LOC_Y, LOC_R2, LOC_R3, LOC_R4, LOC_R5, LOC_R6, LOC_R7:
                       src_value = r[reg_of_loc(loc)];
        default:       src_value = 32'd0;    // null
    endcase
endfunction

always_comb
    for (int i = 0; i < 8; i++) rf_packed[i] = rf[i];

// ============================================================================
// When the SM acts
// ============================================================================
wire run_tick  = enable && tick && !pause && !restart;
wire force_now = force_exec && !pause && !restart && (force_cpu || (enable && tick));
wire go        = force_now || (run_tick && !force_exec && (delay_cnt == 5'd0));   // an instruction executes
wire dly       = run_tick && !force_exec && (delay_cnt != 5'd0);                  // a delay cycle

// ============================================================================
// Execute (combinational next state)
// ============================================================================
logic [31:0] n_isr, n_osr;
logic [5:0]  n_isc, n_osc;
logic [4:0]  n_delay;
logic        n_stalled, n_force, n_force_cpu, n_prog_stalled;
logic [31:0] n_fword;
logic [31:0] n_tcnt;
logic [7:0]  n_last;
logic        n_tmo;
logic        rf_we;
logic [2:0]  rf_wi;
logic [15:0] n_mac_p;
logic [17:0] n_mac_s;
logic [2:0]  n_mac_step;
logic [31:0] rf_wd;
logic        osr_written;

logic        done, stall, ill;
logic [3:0]  emit_c;            // emit of this clock (registered into emit)
logic        pc_wr;
logic [6:0]  pc_tgt;
logic        exec_chain;
logic [31:0] exec_word;
logic        has_delay;

// destination dispatch (set / mov / out / mailbox read)
logic        dst_en;
logic [4:0]  dst;
logic [31:0] dst_val;
logic        dst_is_set, dst_is_out;
logic [5:0]  dst_n;

logic [4:0]  src_loc;
logic [31:0] src_v;
logic [5:0]  shift_n;
logic [31:0] out_bits;
logic        out_refill;
logic [31:0] o_src;
logic [5:0]  o_cnt;
logic [31:0] new_isr;
logic [5:0]  new_isc;
logic        take;
logic        wcond;
logic [2:0]  inum;
logic [7:0]  ev_hit;
logic        ev_sat;
logic        ev_all;
logic [7:0]  ev_mask;
logic [31:0] alu_a, alu_b, alu_r;
logic [2:0]  alu_op;
logic [15:0] mac_prod;
logic [31:0] mac_sum;
logic [17:0] mac_acc;
logic [1:0]  mac_la, mac_lb;
logic        tmd;               // a timed pin / gpio / jmppin / irq wait

// pin writes of this clock
logic [7:0]  side_m, side_d;
logic [7:0]  ins_m, ins_d;
logic        ins_oe;
logic        sticky_load, sticky_drop;

always_comb begin
    // ---------------- defaults: hold ----------------
    n_isr = isr;  n_isc = isc;  n_osr = osr;  n_osc = osc;
    n_delay = delay_cnt;  n_stalled = stalled;  n_force = force_exec;  n_force_cpu = force_cpu;
    n_fword = forced_word;  n_prog_stalled = prog_stalled;  n_tcnt = tcnt;  n_last = last_match;
    n_tmo = timeout_flag;
    rf_we = 1'b0;  rf_wi = 3'd0;  rf_wd = 32'd0;
    n_mac_p = mac_p;  n_mac_s = mac_s;  n_mac_step = mac_step;
    osr_written = 1'b0;

    done = 1'b0;  stall = 1'b0;  ill = 1'b0;
    pc_wr = 1'b0;  pc_tgt = 7'd0;
    exec_chain = 1'b0;  exec_word = 32'd0;
    has_delay = 1'b1;

    dst_en = 1'b0;  dst = LOC_NULL;  dst_val = 32'd0;  dst_is_set = 1'b0;  dst_is_out = 1'b0;  dst_n = 6'd0;

    tx_pop = 1'b0;  rx_push = 1'b0;  rx_data = 32'd0;
    slot_we = 1'b0;  slot_idx = 2'd0;  slot_wdata = 32'd0;
    irq_set = 8'd0;  irq_clr = 8'd0;
    ev_consume = 1'b0;  ev_consume_mask = 8'd0;
    emit_c = 4'd0;
    mb_wr_req = 1'b0;  mb_wr_idx = 3'd0;  mb_wr_data = 32'd0;
    mb_rd_idx = 3'd0;
    illegal_stop = 1'b0;  txstall = 1'b0;  rxstall = 1'b0;

    side_m = 8'd0;  side_d = 8'd0;  ins_m = 8'd0;  ins_d = 8'd0;  ins_oe = 1'b0;
    sticky_load = 1'b0;  sticky_drop = 1'b0;

    pc_stall = 1'b1;  pc_jump = 1'b0;  pc_target = pc;

    // operand helpers
    src_loc = is_in ? f_in_src : (is_mov ? f_mov_src : f_mb_src);
    src_v   = src_value(src_loc, pins_value, status_value, timestamp, isr, osr, rf_packed);
    shift_n = (f_bit_count == 5'd0) ? 6'd32 : {1'b0, f_bit_count};
    out_bits = 32'd0;  out_refill = 1'b0;  o_src = osr;  o_cnt = osc;
    new_isr = isr;  new_isc = isc;
    take = 1'b0;  wcond = 1'b0;  inum = 3'd0;
    ev_all  = is_wait_evt ? f_t_all : f_ev_all;
    ev_mask = f_ev_mask;
    ev_hit  = ev_pending & ev_mask;
    ev_sat  = ev_all ? (ev_hit == ev_mask) : (ev_hit != 8'd0);
    alu_op = is_alu ? f_alu_op : f_alui_op;
    alu_a  = is_alu ? rf[f_alu_ra] : rf[f_alui_rd];                  // alui: rd = rd op imm10
    alu_b  = is_alu ? rf[f_alu_rb] : {{22{f_imm10[9]}}, f_imm10};     // two's complement
    case (alu_op)
        3'd0:    alu_r = alu_a & alu_b;
        3'd1:    alu_r = alu_a | alu_b;
        3'd2:    alu_r = alu_a ^ alu_b;
        3'd3:    alu_r = alu_a << alu_b[4:0];
        3'd4:    alu_r = alu_a >> alu_b[4:0];
        3'd5:    alu_r = alu_a + alu_b;                  // modulo 2^32, no carry kept (req-psme-26)
        3'd6:    alu_r = alu_a - alu_b;                  // ra - rb, modulo 2^32, no borrow kept
        default: alu_r = 32'($signed(alu_a) >>> alu_b[4:0]);   // 7 sra: arithmetic shift right
    endcase
    // the lane pair of this tick: mac its lane fields; dot4 lane 0 on its first tick, then lane mac_step
    mac_la = is_dot4 ? (stalled ? mac_step[1:0] : 2'd0) : f_lane_a;
    mac_lb = is_dot4 ? (stalled ? mac_step[1:0] : 2'd0) : f_lane_b;
    // int8 x int8, both sign-extended to 16 bits (the product of two int8 values fits in 16 bits: -128 x -128 = 16384
    // is the largest, -128 x 127 the smallest)
    mac_prod = {{8{rf[f_alu_ra][{mac_la, 3'd7}]}}, rf[f_alu_ra][{mac_la, 3'd0} +: 8]} *
               {{8{rf[f_alu_rb][{mac_lb, 3'd7}]}}, rf[f_alu_rb][{mac_lb, 3'd0} +: 8]};
    // dot4: the running sum plus the last product (4 x 16384 needs 18 bits signed)
    mac_acc = mac_s + {{2{mac_p[15]}}, mac_p};
    // the last tick: rd + the product (mac) or the sum (dot4), modulo 2^32
    mac_sum = rf[f_alu_rd] + (is_dot4 ? {{14{mac_s[17]}}, mac_s} : {{16{mac_p[15]}}, mac_p});
    tmd = is_wait_gpio_t | is_wait_pin_t | is_wait_irq_t | is_wait_jmppin_t;

    if (dly)
        n_delay = delay_cnt - 5'd1;

    if (go) begin
        if (is_illegal) begin
            ill = 1'b1;
        end else if (is_jmp | is_jmp_pin | is_jmp_osre | is_jmp_zero | is_jmp_nz | is_jmp_dec | is_jmp_eq |
                     is_jmp_ne | is_jmp_match | is_jmp_pending | is_jmp_timeout | is_jmp_ltu | is_jmp_geu |
                     is_jmp_lt | is_jmp_ge | is_jbit) begin
            // ---------------- jumps ----------------
            if (is_jmp)         take = 1'b1;
            if (is_jmp_pin)     take = pin_in[cfg_jmp_pin[2:0]];
            if (is_jmp_osre)    take = (osc < pull_th);
            if (is_jmp_zero)    take = (rf[f_ra] == 32'd0);
            if (is_jmp_nz)      take = (rf[f_ra] != 32'd0);
            if (is_jmp_dec) begin
                take  = (rf[f_ra] != 32'd0);
                rf_we = 1'b1;  rf_wi = f_ra;  rf_wd = rf[f_ra] - 32'd1;   // decrement always
            end
            if (is_jmp_eq)      take = (rf[f_cra] == rf[f_crb]);
            if (is_jmp_ne)      take = (rf[f_cra] != rf[f_crb]);
            // compare jumps (req-psme-37): one tick, no register written
            if (is_jmp_ltu)     take = (rf[f_cra] <  rf[f_crb]);
            if (is_jmp_geu)     take = (rf[f_cra] >= rf[f_crb]);
            if (is_jmp_lt)      take = ($signed(rf[f_cra]) <  $signed(rf[f_crb]));
            if (is_jmp_ge)      take = ($signed(rf[f_cra]) >= $signed(rf[f_crb]));
            if (is_jmp_match)   take = last_match[f_ev_k];
            if (is_jmp_pending) take = ev_pending[f_ev_k];
            if (is_jmp_timeout) take = timeout_flag;
            if (is_jbit)        take = (rf[f_bit_ra][f_bit_n] == f_bit_pol);
            pc_wr  = take;
            pc_tgt = f_addr;
            done   = 1'b1;
        end else if (is_wait_gpio | is_wait_pin | is_wait_irq | is_wait_jmppin | tmd) begin
            // ---------------- wait on a pin or a flag, plain or timed (tmd) ----------------
            inum = irq_index(f_irq_rel, f_irq_num);
            if (is_wait_gpio | is_wait_gpio_t)     wcond = pin_in[f_wait_index[2:0]];
            if (is_wait_pin | is_wait_pin_t)       wcond = pin_in[cfg_in_base[2:0] + f_wait_index[2:0]];
            if (is_wait_jmppin | is_wait_jmppin_t) wcond = pin_in[cfg_jmp_pin[2:0] + f_wait_index[2:0]];
            if (is_wait_irq | is_wait_irq_t)       wcond = irq_flags[inum];
            if (wcond == f_wait_pol) begin
                done = 1'b1;
                if ((is_wait_irq | is_wait_irq_t) && f_wait_pol)
                    irq_clr[inum] = 1'b1;    // wait 1 irq clears the flag it saw
                if (tmd) n_tmo = 1'b0;
            end else if (tmd && ((!stalled && rf[f_t_reg] == 32'd0) || (stalled && tcnt == 32'd1))) begin
                // deadline reached: give up, jump to the timeout target (LAST_MATCH untouched)
                done   = 1'b1;
                pc_wr  = 1'b1;
                pc_tgt = f_t_target;
                n_tmo  = 1'b1;
            end else begin
                stall = 1'b1;
                if (tmd)
                    n_tcnt = stalled ? (tcnt - 32'd1) : rf[f_t_reg];
            end
            if (tmd) has_delay = 1'b0;
        end else if (is_wait_ev | is_wait_evt) begin
            // ---------------- wait any / all, plain or timed ----------------
            if (ev_sat) begin
                done            = 1'b1;
                ev_consume      = 1'b1;
                ev_consume_mask = ev_all ? ev_mask : ev_hit;
                n_last          = ev_all ? ev_mask : ev_hit;
                n_tmo           = 1'b0;
            end else if (is_wait_evt && ((!stalled && rf[f_t_reg] == 32'd0) || (stalled && tcnt == 32'd1))) begin
                // deadline reached: give up, jump to the timeout target
                done   = 1'b1;
                pc_wr  = 1'b1;
                pc_tgt = f_t_target;
                n_last = 8'd0;
                n_tmo  = 1'b1;
            end else begin
                stall = 1'b1;
                if (is_wait_evt)
                    n_tcnt = stalled ? (tcnt - 32'd1) : rf[f_t_reg];
            end
            if (is_wait_evt) has_delay = 1'b0;
        end else if (is_in) begin
            // ---------------- in ----------------
            if (!cfg_in_shiftdir)
                new_isr = (shift_n == 6'd32) ? src_v : ((isr << shift_n[4:0]) | (src_v & lowmask32(shift_n)));
            else
                new_isr = (shift_n == 6'd32) ? src_v : ((isr >> shift_n[4:0]) | (src_v << (6'd32 - shift_n)));
            new_isc = ((isc + shift_n) > 6'd32) ? 6'd32 : (isc + shift_n);
            if (cfg_autopush && (new_isc >= push_th)) begin
                if (rx_full) begin
                    stall   = 1'b1;
                    rxstall = 1'b1;
                end else begin
                    done    = 1'b1;
                    rx_push = 1'b1;
                    rx_data = new_isr;
                    n_isr   = 32'd0;
                    n_isc   = 6'd0;
                end
            end else begin
                done  = 1'b1;
                n_isr = new_isr;
                n_isc = new_isc;
            end
        end else if (is_out) begin
            // ---------------- out ----------------
            // autopull: an OSR found empty (count >= PULL_THRESH) is refilled before the shift; empty TX stalls
            out_refill = cfg_autopull && (osc >= pull_th);
            if (out_refill && tx_empty) begin
                stall   = 1'b1;
                txstall = 1'b1;
            end else begin
                done        = 1'b1;
                tx_pop      = out_refill;
                o_src       = out_refill ? tx_data : osr;
                o_cnt       = out_refill ? 6'd0 : osc;
                osr_written = 1'b1;
                if (cfg_out_shiftdir) begin
                    out_bits = o_src & lowmask32(shift_n);
                    n_osr    = (shift_n == 6'd32) ? 32'd0 : (o_src >> shift_n[4:0]);
                end else begin
                    out_bits = (shift_n == 6'd32) ? o_src : (o_src >> (6'd32 - shift_n));
                    n_osr    = (shift_n == 6'd32) ? 32'd0 : (o_src << shift_n[4:0]);
                end
                n_osc = ((o_cnt + shift_n) > 6'd32) ? 6'd32 : (o_cnt + shift_n);
                dst_en = 1'b1;  dst = f_out_dest;  dst_val = out_bits;  dst_is_out = 1'b1;  dst_n = shift_n;
                // an out that empties the OSR refills it in the same clock when TX holds a word
                if (cfg_autopull && !out_refill && (n_osc >= pull_th) && !tx_empty) begin
                    tx_pop = 1'b1;
                    n_osr  = tx_data;
                    n_osc  = 6'd0;
                end
            end
        end else if (is_push) begin
            // ---------------- push ----------------
            if (f_if_full && (isc < push_th)) begin
                done = 1'b1;                          // iffull, not full yet: nothing
            end else if (rx_full) begin
                rxstall = 1'b1;
                if (f_block) stall = 1'b1;
                else begin
                    done  = 1'b1;                     // noblock: the word is dropped, the ISR still cleared
                    n_isr = 32'd0;
                    n_isc = 6'd0;
                end
            end else begin
                done    = 1'b1;
                rx_push = 1'b1;
                rx_data = isr;
                n_isr   = 32'd0;
                n_isc   = 6'd0;
            end
        end else if (is_pull) begin
            // ---------------- pull ----------------
            if (f_if_empty && (osc < pull_th)) begin
                done = 1'b1;                          // ifempty, not empty yet: nothing
            end else if (tx_empty) begin
                if (f_block) begin
                    stall   = 1'b1;
                    txstall = 1'b1;
                end else begin
                    done        = 1'b1;               // noblock on empty: mov osr, x
                    n_osr       = rf[0];
                    n_osc       = 6'd0;
                    osr_written = 1'b1;
                end
            end else begin
                done        = 1'b1;
                tx_pop      = 1'b1;
                n_osr       = tx_data;
                n_osc       = 6'd0;
                osr_written = 1'b1;
            end
        end else if (is_mov) begin
            // ---------------- mov ----------------
            done   = 1'b1;
            dst_en = 1'b1;
            dst    = f_mov_dest;
            case (f_mov_op)
                2'd1:    dst_val = ~src_v;
                2'd2:    dst_val = rev32(src_v);
                2'd3:    dst_val = src_v + 32'd1;
                default: dst_val = src_v;
            endcase
        end else if (is_mov_to_mbox) begin
            // ---------------- mov mbox[k], src (shared register; never stalls) ----------------
            mb_wr_req  = 1'b1;
            mb_wr_idx  = f_mbox_k;
            mb_wr_data = src_v;
            if (mb_wr_err) ill  = 1'b1;
            else           done = 1'b1;
        end else if (is_mov_from_mbox) begin
            // ---------------- mov dst, mbox[k] (current value, no consume, never stalls) ----------------
            done      = 1'b1;
            mb_rd_idx = f_mbox_k;
            dst_en    = 1'b1;
            dst       = f_mb_dest;
            dst_val   = mb_rd_data;
        end else if (is_mov_rxfifo_y | is_mov_rxfifo | is_mov_osr_rxfifo_y | is_mov_osr_rxfifo) begin
            // ---------------- mov rxfifo[i], isr / mov osr, rxfifo[i] (index modulo 4) ----------------
            done     = 1'b1;
            slot_idx = f_rx_by_imm ? f_rx_index[1:0] : rf[1][1:0];
            if (!f_rx_dir) begin
                if (cfg_rx_put) begin
                    slot_we    = 1'b1;
                    slot_wdata = isr;
                end
            end else if (cfg_rx_get) begin
                n_osr       = slot_rdata;
                n_osc       = 6'd0;
                osr_written = 1'b1;
            end
        end else if (is_irq) begin
            // ---------------- irq set / clear / wait ----------------
            inum = irq_index(f_irq_rel, f_irq_num);
            if (f_irq_clear) begin
                done          = 1'b1;
                irq_clr[inum] = 1'b1;
            end else if (!stalled) begin
                irq_set[inum] = 1'b1;                 // set once, on the first tick
                if (f_irq_wait) stall = 1'b1;
                else            done  = 1'b1;
            end else begin
                if (irq_flags[inum]) stall = 1'b1;    // irq wait: until the flag reads 0
                else                 done  = 1'b1;
            end
        end else if (is_set) begin
            // ---------------- set ----------------
            done       = 1'b1;
            dst_en     = 1'b1;
            dst        = f_set_dest;
            dst_val    = {21'd0, f_set_data};             // 11-bit immediate (ISA v2)
            dst_is_set = 1'b1;
        end else if (is_movi | is_movhi) begin
            // ---------------- movi / movhi (no delay field) ----------------
            done      = 1'b1;
            has_delay = 1'b0;
            rf_we     = 1'b1;
            rf_wi     = f_imm_rd;
            rf_wd     = is_movi ? {16'd0, f_imm16} : {f_imm16, rf[f_imm_rd][15:0]};
        end else if (is_emit) begin
            done = 1'b1;
            emit_c = f_emit_mask;
        end else if (is_alu | is_alui) begin
            done  = 1'b1;
            rf_we = 1'b1;
            rf_wi = is_alu ? f_alu_rd : f_alui_rd;
            rf_wd = alu_r;
        end else if (is_mac) begin
            // ---------------- mac: tick 1 multiplies and stalls, tick 2 accumulates ----------------
            if (!stalled) begin
                stall   = 1'b1;
                n_mac_p = mac_prod;
            end else begin
                done  = 1'b1;
                rf_we = 1'b1;
                rf_wi = f_alu_rd;
                rf_wd = mac_sum;
            end
        end else if (is_dot4) begin
            // ---------------- dot4: tick 1 lane 0; ticks 2-4 sum + next lane; tick 5 sum; tick 6 rd += sum ----------------
            if (!stalled) begin
                stall      = 1'b1;
                n_mac_p    = mac_prod;               // lane 0
                n_mac_s    = 18'd0;
                n_mac_step = 3'd1;
            end else if (mac_step != 3'd5) begin
                stall      = 1'b1;
                n_mac_s    = mac_acc;                // + the lane of the tick before
                if (mac_step != 3'd4)
                    n_mac_p = mac_prod;              // lane mac_step (1..3)
                n_mac_step = mac_step + 3'd1;
            end else begin
                done  = 1'b1;
                rf_we = 1'b1;
                rf_wi = f_alu_rd;
                rf_wd = mac_sum;
            end
        end else begin
            ill = 1'b1;                               // unreachable: is_illegal covers every other word
        end

        // ---------------- destination dispatch ----------------
        if (done && dst_en) begin
            case (dst)
                LOC_PINS: begin
                    if (dst_is_set) begin
                        ins_m = rotl8(lowmask8({3'd0, cfg_set_count}), cfg_set_base[2:0]);
                        ins_d = rotl8(dst_val[7:0] & lowmask8({3'd0, cfg_set_count}), cfg_set_base[2:0]);
                    end else if (!(dst_is_out && cfg_inline_out_en && !dst_val[cfg_out_en_sel])) begin
                        ins_m = rotl8(lowmask8(cfg_out_count), cfg_out_base[2:0]);
                        ins_d = rotl8(dst_val[7:0] & lowmask8(cfg_out_count), cfg_out_base[2:0]);
                    end else
                        sticky_drop = 1'b1;          // out pins with the inline enable 0: no write, no re-drive
                    sticky_load = (ins_m != 8'd0);
                end
                LOC_PINDIRS: begin
                    ins_oe = 1'b1;
                    if (dst_is_set) begin
                        ins_m = rotl8(lowmask8({3'd0, cfg_set_count}), cfg_set_base[2:0]);
                        ins_d = rotl8(dst_val[7:0] & lowmask8({3'd0, cfg_set_count}), cfg_set_base[2:0]);
                    end else begin
                        ins_m = rotl8(lowmask8(cfg_out_count), cfg_out_base[2:0]);
                        ins_d = rotl8(dst_val[7:0] & lowmask8(cfg_out_count), cfg_out_base[2:0]);
                    end
                end
                LOC_X, LOC_Y, LOC_R2, LOC_R3, LOC_R4, LOC_R5, LOC_R6, LOC_R7: begin
                    rf_we = 1'b1;
                    rf_wi = reg_of_loc(dst);
                    rf_wd = dst_val;
                end
                LOC_PC: begin
                    pc_wr  = 1'b1;
                    pc_tgt = dst_val[6:0];
                end
                LOC_ISR: begin
                    n_isr = dst_val;
                    n_isc = dst_is_out ? dst_n : 6'd0;       // out isr, n leaves the count at n
                end
                LOC_OSR: begin
                    n_osr       = dst_val;
                    n_osc       = 6'd0;
                    osr_written = 1'b1;
                end
                LOC_EXEC: begin
                    exec_chain = 1'b1;
                    exec_word  = dst_val;
                end
                default: ;                                   // null
            endcase
        end

        // ---------------- side-set: first tick only, also when stalling ----------------
        if (!ill && !stalled && f_side_en && (cfg_sideset_count != 3'd0)) begin
            side_m = rotl8(lowmask8((cfg_sideset_count > 3'd5) ? 6'd5 : {3'd0, cfg_sideset_count}),
                           cfg_sideset_base[2:0]);
            side_d = rotl8({3'd0, f_side_val} & lowmask8((cfg_sideset_count > 3'd5) ? 6'd5 : {3'd0, cfg_sideset_count}),
                           cfg_sideset_base[2:0]);
        end

        // ---------------- completion bookkeeping ----------------
        if (ill) begin
            illegal_stop = 1'b1;
            irq_set = 8'd0;  irq_clr = 8'd0;  tx_pop = 1'b0;  rx_push = 1'b0;  slot_we = 1'b0;
            ev_consume = 1'b0;  emit_c = 4'd0;  rf_we = 1'b0;
            n_isr = isr;  n_isc = isc;  n_osr = osr;  n_osc = osc;  osr_written = 1'b0;
            if (force_exec) begin                     // a forced word is dropped
                n_force        = 1'b0;
                n_stalled      = prog_stalled;
                n_prog_stalled = 1'b0;
            end else
                n_stalled = 1'b0;
        end else if (stall) begin
            n_stalled = 1'b1;
        end else begin                                // done
            n_delay = (exec_chain || !has_delay) ? 5'd0 : f_delay;   // out/mov exec: the executed word's delay
            if (exec_chain) begin
                n_force     = 1'b1;
                n_force_cpu = force_exec ? force_cpu : 1'b0;
                n_fword     = exec_word;
                n_stalled   = 1'b0;
            end else if (force_exec) begin
                n_force        = 1'b0;
                n_stalled      = pc_wr ? 1'b0 : prog_stalled;    // the program's stall is tested again
                n_prog_stalled = 1'b0;
            end else
                n_stalled = 1'b0;
            // PC: a jump moves it; a forced / exec'd word does not advance it; else next or wrap
            if (pc_wr) begin
                pc_stall  = 1'b0;
                pc_jump   = 1'b1;
                pc_target = pc_tgt;
            end else if (!force_exec) begin
                pc_stall = 1'b0;
                if (pc == wrap_top) begin
                    pc_jump   = 1'b1;
                    pc_target = wrap_bottom;
                end
            end
        end
    end

    // autopull in the background: on any tick whose instruction does not write the OSR itself
    if (run_tick && !ill && cfg_autopull && (osc >= pull_th) && !tx_empty && !osr_written && !tx_pop) begin
        tx_pop = 1'b1;
        n_osr  = tx_data;
        n_osc  = 6'd0;
    end

    // SM_RESTART: an SM stalled on its own `irq wait` continues after it (req-pio-28)
    if (restart && ((stalled && !force_exec) || prog_stalled) && prog_word[31:27] == 5'd12 &&
        prog_word[5] && !prog_word[6]) begin
        pc_stall = 1'b0;
        if (pc == wrap_top) begin
            pc_jump   = 1'b1;
            pc_target = wrap_bottom;
        end
    end
end

// ============================================================================
// Pin writes of this clock: side-set beats the instruction's write on the same pin; the OUT_STICKY re-drive is
// below both
// ============================================================================
wire       sticky_on = cfg_out_sticky && enable && !restart && !pause;
wire [7:0] side_out_m = cfg_side_pindir ? 8'd0 : side_m;
wire [7:0] side_oe_m  = cfg_side_pindir ? side_m : 8'd0;
wire [7:0] ins_out_m  = ins_oe ? 8'd0 : ins_m;
wire [7:0] ins_oe_m   = ins_oe ? ins_m : 8'd0;
wire [7:0] fresh_out_m = side_out_m | ins_out_m;
wire [7:0] stk_m      = sticky_on ? (sticky_mask & ~fresh_out_m) : 8'd0;

assign out_wmask = fresh_out_m | stk_m;
assign out_wdata = (side_d & side_out_m) | (ins_d & ins_out_m & ~side_out_m) | (sticky_data & stk_m);
assign oe_wmask  = side_oe_m | ins_oe_m;
assign oe_wdata  = (side_d & side_oe_m) | (ins_d & ins_oe_m & ~side_oe_m);

// ============================================================================
// Flops
// ============================================================================
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        for (int i = 0; i < 8; i++) rf[i] <= 32'd0;
        mac_p        <= 16'd0;
        mac_s        <= 18'd0;
        mac_step     <= 3'd0;
        isr          <= 32'd0;
        isc          <= 6'd0;
        osr          <= 32'd0;
        osc          <= 6'd32;          // the OSR starts empty
        delay_cnt    <= 5'd0;
        stalled      <= 1'b0;
        force_exec   <= 1'b0;
        force_cpu    <= 1'b0;
        forced_word  <= 32'd0;
        prog_stalled <= 1'b0;
        tcnt         <= 32'd0;
        last_match   <= 8'd0;
        timeout_flag <= 1'b0;
        sticky_mask  <= 8'd0;
        sticky_data  <= 8'd0;
        emit         <= 4'd0;
    end else begin
        emit         <= emit_c;
        if (rf_we) rf[rf_wi] <= rf_wd;
        mac_p        <= n_mac_p;
        mac_s        <= n_mac_s;
        mac_step     <= n_mac_step;
        isr          <= n_isr;
        isc          <= n_isc;
        osr          <= n_osr;
        osc          <= n_osc;
        delay_cnt    <= n_delay;
        stalled      <= n_stalled;
        force_exec   <= n_force;
        force_cpu    <= n_force_cpu;
        forced_word  <= n_fword;
        prog_stalled <= n_prog_stalled;
        tcnt         <= n_tcnt;
        last_match   <= n_last;
        timeout_flag <= n_tmo;

        if (restart || !cfg_out_sticky) begin
            sticky_mask <= 8'd0;
        end else if (go && done && sticky_load) begin
            sticky_mask <= ins_m;
            sticky_data <= ins_d;
        end else if (go && done && sticky_drop) begin
            sticky_mask <= 8'd0;
        end

        // SM_RESTART: clear ISR, shift counters, delay, stall, forced word; keep PC, X, Y, R2-R7, OSR contents
        if (restart) begin
            isr          <= 32'd0;
            isc          <= 6'd0;
            osc          <= 6'd32;
            delay_cnt    <= 5'd0;
            stalled      <= 1'b0;
            force_exec   <= 1'b0;
            prog_stalled <= 1'b0;
            tcnt         <= 32'd0;
        end

        // A new SMn_INSTR word: runs on the next clock; it replaces a pending forced word; the program's stall
        // is kept and given back when the word completes. A program stalled in a mac is not: its mac starts over
        // after the word (the word may be a mac and overwrite mac_p)
        if (force_vld) begin
            force_exec  <= 1'b1;
            force_cpu   <= 1'b1;
            forced_word <= force_word;
            stalled     <= 1'b0;
            // the program's stall after this clock: in n_prog_stalled while a forced word stays pending, else
            // in n_stalled (a forced word completing in this clock has already given it back)
            if (restart || prog_is_mac)
                prog_stalled <= 1'b0;
            else
                prog_stalled <= n_force ? n_prog_stalled : n_stalled;
        end

        // Fix A: the bus wrote the word at the PC: the program's stall is dropped (also one kept under a forced word),
        // so the new word starts from its first tick; a forced word that stays held keeps its own stall
        if (store_hit) begin
            prog_stalled <= 1'b0;
            if (!n_force)
                stalled <= 1'b0;
        end
    end
end

// ============================================================================
// Status and debug view
// ============================================================================
assign exec_stalled = force_exec && stalled;
assign pc_out       = pc;
assign cur_instr    = fetch_data;     // raw store word: undefined (X in simulation) until written
assign dbg_x        = rf[0];
assign dbg_y        = rf[1];
assign dbg_r2       = rf[2];
assign dbg_r3       = rf[3];
assign dbg_r4       = rf[4];
assign dbg_r5       = rf[5];
assign dbg_r6       = rf[6];
assign dbg_r7       = rf[7];
assign dbg_isr      = isr;
assign dbg_osr      = osr;
assign last_match_o = last_match;
assign timeout_o    = timeout_flag;

// DBG_STATE: ISR_COUNT 5:0, OSR_COUNT 13:8, STALL 18:16 (0 none, 1 wait, 2 pull / out on empty TX, 3 push / in on
// full RX, 4 irq wait, 5 mac between its ticks; 6-7 reserved), FORCED 20 (a forced / exec'd word is pending), DELAY 28:24
logic [2:0] stall_kind;
always_comb begin
    stall_kind = 3'd0;
    if (stalled) begin
        if (is_wait_gpio | is_wait_pin | is_wait_irq | is_wait_jmppin | is_wait_ev | is_wait_evt | tmd) stall_kind = 3'd1;
        else if (is_pull | is_out)   stall_kind = 3'd2;
        else if (is_push | is_in)    stall_kind = 3'd3;
        else if (is_irq)             stall_kind = 3'd4;
        else if (is_mac | is_dot4)   stall_kind = 3'd5;
    end
    dbg_state = {3'd0, delay_cnt, 3'd0, force_exec, 1'b0, stall_kind, 2'd0, osc, 2'd0, isc};
end

endmodule

`default_nettype wire
