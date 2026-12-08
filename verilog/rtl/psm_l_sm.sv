// The 32-bit PSM-L instruction engine. Its generated decoder is defined in
// version/v1-1/doc/psm_l.yaml. PWM scheduling lives outside this engine.

`default_nettype none

module psm_l_sm #(
    parameter int DEPTH = 128
) (
    input  wire         clk,
    input  wire         rst_n,

    input  wire         run,          // CTRL.SMn_ENABLE (cleared by the block on illegal_stop / halt_stop)
    input  wire         restart,      // CTRL.SM_RESTART pulse
    input  wire         tick,         // this SM's prescaler tick (timed wait)

    // Program store read port
    output wire [6:0]   pc_o,
    input  wire [31:0]  instr_in,

    // FIFOs (32-bit)
    input  wire [2:0]   tx_level,
    input  wire [63:0]  tx_data,
    output logic [1:0]  tx_pop,
    input  wire [2:0]   rx_room,
    output logic [1:0]  rx_push,
    output logic [63:0] rx_data,

    // Event unit
    input  wire [7:0]   ev_pending,
    output logic        ev_consume,
    output logic [7:0]  ev_consume_mask,

    // Scheduler
    output logic        stage_we,
    output logic [3:0]  stage_slot,
    output logic [63:0] stage_val,
    output logic        commit,
    input  wire  [7:0]  direct_mask,
    input  wire  [2:0]  side_base,
    input  wire  [2:0]  side_count,
    input  wire         in_right,
    input  wire         out_right,
    input  wire  [2:0]  in_base,
    input  wire  [2:0]  out_base,
    output logic [7:0]  direct_out,
    output logic [7:0]  direct_oe,

    // mov sources
    input  wire  [15:0] src_counter,
    input  wire  [31:0] src_status,
    input  wire  [31:0] src_timestamp,
    input  wire  [31:0] src_levels,   // the 24 registered channel levels
    input  wire  [31:0] src_forced,   // the 24 channels forced by the latches
    input  wire  [31:0] src_oe,       // the 24 registered output enables

    input  wire  [7:0]  capture_pins,
    input  wire         capture_trigger,
    input  wire  [1:0]  capture_bus_cmd,
    output wire  [31:0] capture_result,

    // CPU-visible flags (shared by the block)
    output logic        irqf_set,
    output logic        irqf_clr,
    output logic [2:0]  irqf_num,

    output logic [3:0]  emit,         // registered one-clock pulses (the clock after the emit)

    // Shared registers (array style): write = this SM must own word k
    // (else illegal); read = the current value (no consume, never stalls)
    output logic        mb_wr_req,
    output logic [2:0]  mb_wr_idx,
    output logic [31:0] mb_wr_data,
    input  wire         mb_wr_err,
    output logic [2:0]  mb_rd_idx,
    input  wire  [31:0] mb_rd_data,

    // Status / debug
    output logic        illegal_stop, // combinational, one clock: stop on an illegal instruction (clear SMn_ENABLE, set ILLEGAL)
    output logic        halt_stop,    // combinational, one clock: stop on halt (clear SMn_ENABLE, set HALTED)
    output wire  [31:0] instr_o,      // the word at the PC (SMn_INSTR, read-only)
    output logic [2:0]  stall_code,   // DBG_STATE.STALL: 0 none, 1 wait, 2 pull on empty TX, 3 push on full RX
    output logic        stalled,      // the current instruction is waiting
    output logic [7:0]  last_match,
    output logic        timeout_f,
    output logic [15:0] tcnt_o,
    output wire  [255:0] regs_o       // {r3, r2, y, x}
);

    logic [6:0]  pc;
    logic [31:0] instr;
    logic [31:0] word_at_pc;
    // Unbuilt addresses (PC >= DEPTH) read as 0 = illegal.
    assign word_at_pc = (32'(pc) >= DEPTH) ? 32'h00000000 : instr_in;
    // The program store has no reset (owner 2026-12-01): an unwritten word is undefined (X in simulation). The
    // decode sees the word only in a clock the SM executes (run, no SM_RESTART); else it decodes 0 (illegal, never
    // executed: the execute block checks restart / run first), so no state of a stopped SM, and none of its data
    // outputs (rx_data, stage_*, irqf_num, mb_*), takes a value from the store.
    assign instr   = (run && !restart) ? word_at_pc : 32'h00000000;
    assign pc_o    = pc;
    assign instr_o = word_at_pc;     // SMn_INSTR read-out: the raw word, undefined until written

// isa-scaffold: GENERATE BEGIN

    // Program counter controls, driven outside the zone
    logic pc_stall;
    logic pc_jump;
    logic [6:0] pc_target;

    // Fields of the instruction word
    /* verilator lint_off UNUSEDSIGNAL */
    logic [3:0] f_opcode;
    logic f_side_en;
    logic [3:0] f_side_val;
    logic [6:0] f_addr;
    logic [2:0] f_jsel;
    logic [1:0] f_ra;
    logic [1:0] f_ev_sel;
    logic [2:0] f_ev_k;
    logic [7:0] f_ev_mask;
    logic f_ev_all;
    logic [1:0] f_t_reg;
    logic [3:0] f_emit_mask;
    logic f_irq_clear;
    logic [2:0] f_irq_num;
    logic [3:0] f_mov_dest;
    logic [3:0] f_mov_src;
    logic f_mov_mb;
    logic [2:0] f_mbox_k;
    logic [1:0] f_mb_r;
    logic f_mb_dir;
    logic [2:0] f_imm_rd;
    logic [15:0] f_imm16;
    logic f_fifo_nb;
    logic [2:0] f_fifo_r;
    logic f_fifo_wide;
    logic [3:0] f_slot;
    logic [1:0] f_stage_r;
    logic [2:0] f_ctl;
    logic [1:0] f_alu_op;
    logic f_alu_sh;
    logic [1:0] f_alu_rd;
    logic [1:0] f_alu_rs;
    logic f_sh_dir;
    logic [5:0] f_sh_n;
    logic [2:0] f_io_op;
    logic [1:0] f_io_r;
    logic [2:0] f_pin_count;
    logic [5:0] f_shift_count;
    logic [7:0] f_set_byte;
    logic [2:0] f_pin_lane;
    logic f_pin_level;
    logic [1:0] f_pin_t_reg;
    /* verilator lint_on UNUSEDSIGNAL */

    // Named field values
    /* verilator lint_off UNUSEDPARAM */
    localparam logic [1:0] PSML_RA_X = 2'd0;
    localparam logic [1:0] PSML_RA_Y = 2'd1;
    localparam logic [1:0] PSML_RA_R2 = 2'd2;
    localparam logic [1:0] PSML_RA_R3 = 2'd3;
    localparam logic PSML_EV_ALL_ANY = 1'd0;
    localparam logic PSML_EV_ALL_ALL = 1'd1;
    localparam logic [1:0] PSML_T_REG_X = 2'd0;
    localparam logic [1:0] PSML_T_REG_Y = 2'd1;
    localparam logic [1:0] PSML_T_REG_R2 = 2'd2;
    localparam logic [1:0] PSML_T_REG_R3 = 2'd3;
    localparam logic PSML_IRQ_CLEAR_SET = 1'd0;
    localparam logic PSML_IRQ_CLEAR_CLEAR = 1'd1;
    localparam logic [3:0] PSML_MOV_DEST_X = 4'd1;
    localparam logic [3:0] PSML_MOV_DEST_Y = 4'd2;
    localparam logic [3:0] PSML_MOV_DEST_ISR = 4'd6;
    localparam logic [3:0] PSML_MOV_DEST_OSR = 4'd7;
    localparam logic [3:0] PSML_MOV_DEST_R2 = 4'd8;
    localparam logic [3:0] PSML_MOV_DEST_R3 = 4'd9;
    localparam logic [3:0] PSML_MOV_SRC_PINS = 4'd0;
    localparam logic [3:0] PSML_MOV_SRC_X = 4'd1;
    localparam logic [3:0] PSML_MOV_SRC_Y = 4'd2;
    localparam logic [3:0] PSML_MOV_SRC_NULL = 4'd3;
    localparam logic [3:0] PSML_MOV_SRC_OE = 4'd4;
    localparam logic [3:0] PSML_MOV_SRC_CAPTURED = 4'd5;
    localparam logic [3:0] PSML_MOV_SRC_ISR = 4'd6;
    localparam logic [3:0] PSML_MOV_SRC_OSR = 4'd7;
    localparam logic [3:0] PSML_MOV_SRC_R2 = 4'd8;
    localparam logic [3:0] PSML_MOV_SRC_R3 = 4'd9;
    localparam logic [3:0] PSML_MOV_SRC_STATUS = 4'd10;
    localparam logic [3:0] PSML_MOV_SRC_TIMESTAMP = 4'd11;
    localparam logic [3:0] PSML_MOV_SRC_FORCED = 4'd12;
    localparam logic [3:0] PSML_MOV_SRC_COUNTER = 4'd13;
    localparam logic [3:0] PSML_MOV_SRC_PENDING = 4'd14;
    localparam logic [3:0] PSML_MOV_SRC_LEVELS = 4'd15;
    localparam logic [1:0] PSML_MB_R_X = 2'd0;
    localparam logic [1:0] PSML_MB_R_Y = 2'd1;
    localparam logic [1:0] PSML_MB_R_R2 = 2'd2;
    localparam logic [1:0] PSML_MB_R_R3 = 2'd3;
    localparam logic PSML_MB_DIR_READ = 1'd0;
    localparam logic PSML_MB_DIR_WRITE = 1'd1;
    localparam logic [2:0] PSML_IMM_RD_X = 3'd0;
    localparam logic [2:0] PSML_IMM_RD_Y = 3'd1;
    localparam logic [2:0] PSML_IMM_RD_R2 = 3'd2;
    localparam logic [2:0] PSML_IMM_RD_R3 = 3'd3;
    localparam logic [2:0] PSML_IMM_RD_ISR = 3'd4;
    localparam logic [2:0] PSML_IMM_RD_OSR = 3'd5;
    localparam logic [2:0] PSML_FIFO_R_X = 3'd0;
    localparam logic [2:0] PSML_FIFO_R_Y = 3'd1;
    localparam logic [2:0] PSML_FIFO_R_R2 = 3'd2;
    localparam logic [2:0] PSML_FIFO_R_R3 = 3'd3;
    localparam logic [2:0] PSML_FIFO_R_ISR = 3'd4;
    localparam logic [2:0] PSML_FIFO_R_OSR = 3'd5;
    localparam logic [3:0] PSML_SLOT_PERIOD = 4'd0;
    localparam logic [3:0] PSML_SLOT_CMP0 = 4'd1;
    localparam logic [3:0] PSML_SLOT_CMP1 = 4'd2;
    localparam logic [3:0] PSML_SLOT_CMP2 = 4'd3;
    localparam logic [3:0] PSML_SLOT_CMP3 = 4'd4;
    localparam logic [3:0] PSML_SLOT_CMP4 = 4'd5;
    localparam logic [3:0] PSML_SLOT_CMP5 = 4'd6;
    localparam logic [3:0] PSML_SLOT_CMP6 = 4'd7;
    localparam logic [3:0] PSML_SLOT_CMP7 = 4'd8;
    localparam logic [3:0] PSML_SLOT_CMP_LO = 4'd9;
    localparam logic [3:0] PSML_SLOT_CMP_HI = 4'd10;
    localparam logic [3:0] PSML_SLOT_ADC_PHASE = 4'd13;
    localparam logic [3:0] PSML_SLOT_MODE = 4'd14;
    localparam logic [1:0] PSML_STAGE_R_X = 2'd0;
    localparam logic [1:0] PSML_STAGE_R_Y = 2'd1;
    localparam logic [1:0] PSML_STAGE_R_R2 = 2'd2;
    localparam logic [1:0] PSML_STAGE_R_R3 = 2'd3;
    localparam logic [1:0] PSML_ALU_RD_X = 2'd0;
    localparam logic [1:0] PSML_ALU_RD_Y = 2'd1;
    localparam logic [1:0] PSML_ALU_RD_R2 = 2'd2;
    localparam logic [1:0] PSML_ALU_RD_R3 = 2'd3;
    localparam logic [1:0] PSML_ALU_RS_X = 2'd0;
    localparam logic [1:0] PSML_ALU_RS_Y = 2'd1;
    localparam logic [1:0] PSML_ALU_RS_R2 = 2'd2;
    localparam logic [1:0] PSML_ALU_RS_R3 = 2'd3;
    localparam logic [1:0] PSML_IO_R_X = 2'd0;
    localparam logic [1:0] PSML_IO_R_Y = 2'd1;
    localparam logic [1:0] PSML_IO_R_R2 = 2'd2;
    localparam logic [1:0] PSML_IO_R_R3 = 2'd3;
    localparam logic [1:0] PSML_PIN_T_REG_X = 2'd0;
    localparam logic [1:0] PSML_PIN_T_REG_Y = 2'd1;
    localparam logic [1:0] PSML_PIN_T_REG_R2 = 2'd2;
    localparam logic [1:0] PSML_PIN_T_REG_R3 = 2'd3;
    /* verilator lint_on UNUSEDPARAM */

    // Decoded instruction flags
    logic is_jmp;
    logic is_jmp_zero;
    logic is_jmp_nz;
    logic is_jmp_dec;
    logic is_jmp_bit0;
    logic is_jmp_nbit0;
    logic is_jmp_neg;
    logic is_jmp_nneg;
    logic is_jmp_match;
    logic is_jmp_pending;
    logic is_jmp_timeout;
    logic is_wait;
    logic is_wait_t;
    logic is_emit;
    logic is_irq;
    logic is_mov;
    logic is_mov_from_mbox;
    logic is_mov_to_mbox;
    logic is_movi;
    logic is_pull;
    logic is_pull_else;
    logic is_push;
    logic is_push_else;
    logic is_stage;
    logic is_commit;
    logic is_halt;
    logic is_nop;
    logic is_capture_now;
    logic is_capture_arm;
    logic is_capture_wait;
    logic is_capture_clear;
    logic is_and;
    logic is_or;
    logic is_xor;
    logic is_shr;
    logic is_shl;
    logic is_pull64;
    logic is_push64;
    logic is_in_pins;
    logic is_in_reg;
    logic is_in_null;
    logic is_out_pins;
    logic is_out_pindirs;
    logic is_out_reg;
    logic is_out_null;
    logic is_set_pins;
    logic is_set_pindirs;
    logic is_wait_pin;
    logic is_wait_pin_t;
    logic is_jmp_pin;
    logic is_illegal;

    // Field slices of instr
    assign f_opcode = instr[23:20];
    assign f_side_en = instr[28];
    assign f_side_val = instr[27:24];
    assign f_addr = instr[6:0];
    assign f_jsel = instr[11:9];
    assign f_ra = instr[8:7];
    assign f_ev_sel = instr[11:10];
    assign f_ev_k = instr[9:7];
    assign f_ev_mask = instr[7:0];
    assign f_ev_all = instr[8];
    assign f_t_reg = instr[10:9];
    assign f_emit_mask = instr[3:0];
    assign f_irq_clear = instr[3];
    assign f_irq_num = instr[2:0];
    assign f_mov_dest = instr[7:4];
    assign f_mov_src = instr[3:0];
    assign f_mov_mb = instr[11];
    assign f_mbox_k = instr[10:8];
    assign f_mb_r = instr[1:0];
    assign f_mb_dir = instr[2];
    assign f_imm_rd = instr[18:16];
    assign f_imm16 = instr[15:0];
    assign f_fifo_nb = instr[9];
    assign f_fifo_r = instr[13:11];
    assign f_fifo_wide = instr[10];
    assign f_slot = instr[5:2];
    assign f_stage_r = instr[1:0];
    assign f_ctl = instr[2:0];
    assign f_alu_op = instr[11:10];
    assign f_alu_sh = instr[9];
    assign f_alu_rd = instr[8:7];
    assign f_alu_rs = instr[6:5];
    assign f_sh_dir = instr[10];
    assign f_sh_n = instr[5:0];
    assign f_io_op = instr[14:12];
    assign f_io_r = instr[8:7];
    assign f_pin_count = instr[2:0];
    assign f_shift_count = instr[5:0];
    assign f_set_byte = instr[7:0];
    assign f_pin_lane = instr[9:7];
    assign f_pin_level = instr[10];
    assign f_pin_t_reg = instr[6:5];

    // Decode: opcode match and legal fields
    assign is_jmp = ((instr & 32'he0ffff80) == 32'h100000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_zero = ((instr & 32'he0fffe00) == 32'h100200)
        && (f_ra == PSML_RA_X || f_ra == PSML_RA_Y || f_ra == PSML_RA_R2 || f_ra == PSML_RA_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_nz = ((instr & 32'he0fffe00) == 32'h100400)
        && (f_ra == PSML_RA_X || f_ra == PSML_RA_Y || f_ra == PSML_RA_R2 || f_ra == PSML_RA_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_dec = ((instr & 32'he0fffe00) == 32'h100600)
        && (f_ra == PSML_RA_X || f_ra == PSML_RA_Y || f_ra == PSML_RA_R2 || f_ra == PSML_RA_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_bit0 = ((instr & 32'he0fffe00) == 32'h100800)
        && (f_ra == PSML_RA_X || f_ra == PSML_RA_Y || f_ra == PSML_RA_R2 || f_ra == PSML_RA_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_nbit0 = ((instr & 32'he0fffe00) == 32'h100a00)
        && (f_ra == PSML_RA_X || f_ra == PSML_RA_Y || f_ra == PSML_RA_R2 || f_ra == PSML_RA_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_neg = ((instr & 32'he0fffe00) == 32'h100c00)
        && (f_ra == PSML_RA_X || f_ra == PSML_RA_Y || f_ra == PSML_RA_R2 || f_ra == PSML_RA_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_nneg = ((instr & 32'he0fffe00) == 32'h100e00)
        && (f_ra == PSML_RA_X || f_ra == PSML_RA_Y || f_ra == PSML_RA_R2 || f_ra == PSML_RA_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_match = ((instr & 32'he0fffc00) == 32'h200000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_pending = ((instr & 32'he0fffc00) == 32'h200400)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_timeout = ((instr & 32'he0ffff80) == 32'h200800)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_wait = ((instr & 32'he0fffe00) == 32'h300000)
        && (f_ev_all == PSML_EV_ALL_ANY || f_ev_all == PSML_EV_ALL_ALL)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_wait_t = ((instr & 32'he0fff800) == 32'h400000)
        && (f_ev_all == PSML_EV_ALL_ANY || f_ev_all == PSML_EV_ALL_ALL)
        && (f_t_reg == PSML_T_REG_X || f_t_reg == PSML_T_REG_Y || f_t_reg == PSML_T_REG_R2 || f_t_reg == PSML_T_REG_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_emit = ((instr & 32'he0fffff0) == 32'h500000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_irq = ((instr & 32'he0fffff0) == 32'h600000)
        && (f_irq_clear == PSML_IRQ_CLEAR_SET || f_irq_clear == PSML_IRQ_CLEAR_CLEAR)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_mov = ((instr & 32'he0ffff00) == 32'h700000)
        && (f_mov_dest == PSML_MOV_DEST_X || f_mov_dest == PSML_MOV_DEST_Y || f_mov_dest == PSML_MOV_DEST_ISR || f_mov_dest == PSML_MOV_DEST_OSR || f_mov_dest == PSML_MOV_DEST_R2 || f_mov_dest == PSML_MOV_DEST_R3)
        && (f_mov_src == PSML_MOV_SRC_PINS || f_mov_src == PSML_MOV_SRC_X || f_mov_src == PSML_MOV_SRC_Y || f_mov_src == PSML_MOV_SRC_NULL || f_mov_src == PSML_MOV_SRC_OE || f_mov_src == PSML_MOV_SRC_CAPTURED || f_mov_src == PSML_MOV_SRC_ISR || f_mov_src == PSML_MOV_SRC_OSR || f_mov_src == PSML_MOV_SRC_R2 || f_mov_src == PSML_MOV_SRC_R3 || f_mov_src == PSML_MOV_SRC_STATUS || f_mov_src == PSML_MOV_SRC_TIMESTAMP || f_mov_src == PSML_MOV_SRC_FORCED || f_mov_src == PSML_MOV_SRC_COUNTER || f_mov_src == PSML_MOV_SRC_PENDING || f_mov_src == PSML_MOV_SRC_LEVELS)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_mov_from_mbox = ((instr & 32'he0fff8fc) == 32'h700800)
        && (f_mb_r == PSML_MB_R_X || f_mb_r == PSML_MB_R_Y || f_mb_r == PSML_MB_R_R2 || f_mb_r == PSML_MB_R_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_mov_to_mbox = ((instr & 32'he0fff8fc) == 32'h700804)
        && (f_mb_r == PSML_MB_R_X || f_mb_r == PSML_MB_R_Y || f_mb_r == PSML_MB_R_R2 || f_mb_r == PSML_MB_R_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_movi = ((instr & 32'he0f80000) == 32'h800000)
        && (f_imm_rd == PSML_IMM_RD_X || f_imm_rd == PSML_IMM_RD_Y || f_imm_rd == PSML_IMM_RD_R2 || f_imm_rd == PSML_IMM_RD_R3 || f_imm_rd == PSML_IMM_RD_ISR || f_imm_rd == PSML_IMM_RD_OSR)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_pull = ((instr & 32'he0ffc7ff) == 32'h900000)
        && (f_fifo_r == PSML_FIFO_R_X || f_fifo_r == PSML_FIFO_R_Y || f_fifo_r == PSML_FIFO_R_R2 || f_fifo_r == PSML_FIFO_R_R3 || f_fifo_r == PSML_FIFO_R_ISR || f_fifo_r == PSML_FIFO_R_OSR)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_pull_else = ((instr & 32'he0ffc780) == 32'h900200)
        && (f_fifo_r == PSML_FIFO_R_X || f_fifo_r == PSML_FIFO_R_Y || f_fifo_r == PSML_FIFO_R_R2 || f_fifo_r == PSML_FIFO_R_R3 || f_fifo_r == PSML_FIFO_R_ISR || f_fifo_r == PSML_FIFO_R_OSR)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_push = ((instr & 32'he0ffc7ff) == 32'ha00000)
        && (f_fifo_r == PSML_FIFO_R_X || f_fifo_r == PSML_FIFO_R_Y || f_fifo_r == PSML_FIFO_R_R2 || f_fifo_r == PSML_FIFO_R_R3 || f_fifo_r == PSML_FIFO_R_ISR || f_fifo_r == PSML_FIFO_R_OSR)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_push_else = ((instr & 32'he0ffc780) == 32'ha00200)
        && (f_fifo_r == PSML_FIFO_R_X || f_fifo_r == PSML_FIFO_R_Y || f_fifo_r == PSML_FIFO_R_R2 || f_fifo_r == PSML_FIFO_R_R3 || f_fifo_r == PSML_FIFO_R_ISR || f_fifo_r == PSML_FIFO_R_OSR)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_stage = ((instr & 32'he0ffffc0) == 32'hb00000)
        && (f_slot == PSML_SLOT_PERIOD || f_slot == PSML_SLOT_CMP0 || f_slot == PSML_SLOT_CMP1 || f_slot == PSML_SLOT_CMP2 || f_slot == PSML_SLOT_CMP3 || f_slot == PSML_SLOT_CMP4 || f_slot == PSML_SLOT_CMP5 || f_slot == PSML_SLOT_CMP6 || f_slot == PSML_SLOT_CMP7 || f_slot == PSML_SLOT_CMP_LO || f_slot == PSML_SLOT_CMP_HI || f_slot == PSML_SLOT_ADC_PHASE || f_slot == PSML_SLOT_MODE)
        && (f_stage_r == PSML_STAGE_R_X || f_stage_r == PSML_STAGE_R_Y || f_stage_r == PSML_STAGE_R_R2 || f_stage_r == PSML_STAGE_R_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_commit = ((instr & 32'he0ffffff) == 32'hc00000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_halt = ((instr & 32'he0ffffff) == 32'hc00001)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_nop = ((instr & 32'he0ffffff) == 32'hc00002)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_capture_now = ((instr & 32'he0ffffff) == 32'hc00003)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_capture_arm = ((instr & 32'he0ffffff) == 32'hc00004)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_capture_wait = ((instr & 32'he0ffffff) == 32'hc00005)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_capture_clear = ((instr & 32'he0ffffff) == 32'hc00006)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_and = ((instr & 32'he0fffe1f) == 32'hd00000)
        && (f_alu_rd == PSML_ALU_RD_X || f_alu_rd == PSML_ALU_RD_Y || f_alu_rd == PSML_ALU_RD_R2 || f_alu_rd == PSML_ALU_RD_R3)
        && (f_alu_rs == PSML_ALU_RS_X || f_alu_rs == PSML_ALU_RS_Y || f_alu_rs == PSML_ALU_RS_R2 || f_alu_rs == PSML_ALU_RS_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_or = ((instr & 32'he0fffe1f) == 32'hd00400)
        && (f_alu_rd == PSML_ALU_RD_X || f_alu_rd == PSML_ALU_RD_Y || f_alu_rd == PSML_ALU_RD_R2 || f_alu_rd == PSML_ALU_RD_R3)
        && (f_alu_rs == PSML_ALU_RS_X || f_alu_rs == PSML_ALU_RS_Y || f_alu_rs == PSML_ALU_RS_R2 || f_alu_rs == PSML_ALU_RS_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_xor = ((instr & 32'he0fffe1f) == 32'hd00800)
        && (f_alu_rd == PSML_ALU_RD_X || f_alu_rd == PSML_ALU_RD_Y || f_alu_rd == PSML_ALU_RD_R2 || f_alu_rd == PSML_ALU_RD_R3)
        && (f_alu_rs == PSML_ALU_RS_X || f_alu_rs == PSML_ALU_RS_Y || f_alu_rs == PSML_ALU_RS_R2 || f_alu_rs == PSML_ALU_RS_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_shr = ((instr & 32'he0fffe40) == 32'hd00200)
        && (f_alu_rd == PSML_ALU_RD_X || f_alu_rd == PSML_ALU_RD_Y || f_alu_rd == PSML_ALU_RD_R2 || f_alu_rd == PSML_ALU_RD_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_shl = ((instr & 32'he0fffe40) == 32'hd00600)
        && (f_alu_rd == PSML_ALU_RD_X || f_alu_rd == PSML_ALU_RD_Y || f_alu_rd == PSML_ALU_RD_R2 || f_alu_rd == PSML_ALU_RD_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_pull64 = ((instr & 32'he0ffc7ff) == 32'h900400)
        && (f_fifo_r == PSML_FIFO_R_X || f_fifo_r == PSML_FIFO_R_Y || f_fifo_r == PSML_FIFO_R_R2 || f_fifo_r == PSML_FIFO_R_R3 || f_fifo_r == PSML_FIFO_R_ISR || f_fifo_r == PSML_FIFO_R_OSR)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_push64 = ((instr & 32'he0ffc7ff) == 32'ha00400)
        && (f_fifo_r == PSML_FIFO_R_X || f_fifo_r == PSML_FIFO_R_Y || f_fifo_r == PSML_FIFO_R_R2 || f_fifo_r == PSML_FIFO_R_R3 || f_fifo_r == PSML_FIFO_R_ISR || f_fifo_r == PSML_FIFO_R_OSR)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_in_pins = ((instr & 32'he0fffff8) == 32'he00000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_in_reg = ((instr & 32'he0fffe40) == 32'he01000)
        && (f_io_r == PSML_IO_R_X || f_io_r == PSML_IO_R_Y || f_io_r == PSML_IO_R_R2 || f_io_r == PSML_IO_R_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_in_null = ((instr & 32'he0ffffc0) == 32'he02000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_out_pins = ((instr & 32'he0fffff8) == 32'he03000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_out_pindirs = ((instr & 32'he0fffff8) == 32'he04000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_out_reg = ((instr & 32'he0fffe40) == 32'he05000)
        && (f_io_r == PSML_IO_R_X || f_io_r == PSML_IO_R_Y || f_io_r == PSML_IO_R_R2 || f_io_r == PSML_IO_R_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_out_null = ((instr & 32'he0ffffc0) == 32'he06000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_set_pins = ((instr & 32'he0ffff00) == 32'hf00000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_set_pindirs = ((instr & 32'he0ffff00) == 32'hf01000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_wait_pin = ((instr & 32'he0fff87f) == 32'hf02000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_wait_pin_t = ((instr & 32'he0fff81f) == 32'hf03000)
        && (f_pin_t_reg == PSML_PIN_T_REG_X || f_pin_t_reg == PSML_PIN_T_REG_Y || f_pin_t_reg == PSML_PIN_T_REG_R2 || f_pin_t_reg == PSML_PIN_T_REG_R3)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));
    assign is_jmp_pin = ((instr & 32'he0fff800) == 32'hf04000)
        && (f_side_en != 1'd0 || (f_side_val == 4'd0));

    // Illegal: no instruction matched
    assign is_illegal = ~(is_jmp | is_jmp_zero | is_jmp_nz | is_jmp_dec | is_jmp_bit0 | is_jmp_nbit0 | is_jmp_neg | is_jmp_nneg | is_jmp_match | is_jmp_pending | is_jmp_timeout | is_wait | is_wait_t | is_emit | is_irq | is_mov | is_mov_from_mbox | is_mov_to_mbox | is_movi | is_pull | is_pull_else | is_push | is_push_else | is_stage | is_commit | is_halt | is_nop | is_capture_now | is_capture_arm | is_capture_wait | is_capture_clear | is_and | is_or | is_xor | is_shr | is_shl | is_pull64 | is_push64 | is_in_pins | is_in_reg | is_in_null | is_out_pins | is_out_pindirs | is_out_reg | is_out_null | is_set_pins | is_set_pindirs | is_wait_pin | is_wait_pin_t | is_jmp_pin);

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
        assert ($onehot({is_jmp, is_jmp_zero, is_jmp_nz, is_jmp_dec, is_jmp_bit0, is_jmp_nbit0, is_jmp_neg, is_jmp_nneg, is_jmp_match, is_jmp_pending, is_jmp_timeout, is_wait, is_wait_t, is_emit, is_irq, is_mov, is_mov_from_mbox, is_mov_to_mbox, is_movi, is_pull, is_pull_else, is_push, is_push_else, is_stage, is_commit, is_halt, is_nop, is_capture_now, is_capture_arm, is_capture_wait, is_capture_clear, is_and, is_or, is_xor, is_shr, is_shl, is_pull64, is_push64, is_in_pins, is_in_reg, is_in_null, is_out_pins, is_out_pindirs, is_out_reg, is_out_null, is_set_pins, is_set_pindirs, is_wait_pin, is_wait_pin_t, is_jmp_pin, is_illegal})) else $error("isa-scaffold: instr %h decodes to not exactly one flag", instr);
    end
`endif

// isa-scaffold: GENERATE END

    // ------------------------------------------------------------ registers
    localparam logic [2:0] DATA_ISR = 3'd4, DATA_OSR = 3'd5;
    logic [63:0] r [4];
    logic [63:0] isr, osr;
    logic [7:0] direct_level_q, direct_oe_q;
    logic issued;

    function automatic logic [63:0] data_value(input logic [2:0] index);
        case (index)
            DATA_ISR: data_value = isr;
            DATA_OSR: data_value = osr;
            default:  data_value = r[index[1:0]];
        endcase
    endfunction

    function automatic logic [63:0] low_mask(input logic [6:0] count);
        low_mask = ~64'd0 >> (7'd64 - count);
    endfunction

    function automatic logic [7:0] rotate_lanes(input logic [7:0] value,
                                                input logic [2:0] count);
        rotate_lanes = (value << count) | (value >> (4'd8 - {1'b0, count}));
    endfunction

    assign regs_o = {r[3], r[2], r[1], r[0]};

    // mov location code -> register index (x 1, y 2, r2 8, r3 9)
    function automatic logic [2:0] loc_idx(input logic [3:0] l);
        case (l)
            4'd1:    loc_idx = 3'd0;
            4'd2:    loc_idx = 3'd1;
            4'd8:    loc_idx = 3'd2;
            4'd6:    loc_idx = DATA_ISR;
            4'd7:    loc_idx = DATA_OSR;
            default: loc_idx = 3'd3;
        endcase
    endfunction

    wire [7:0] input_view = rotate_lanes(capture_pins, 3'd0 - in_base);
    wire [7:0] side_mask = 8'((9'd1 << side_count) - 9'd1) << side_base;
    wire [7:0] side_bits = {4'b0, f_side_val} << side_base;
    wire side_invalid = f_side_en && ((side_count > 3'd4) ||
                         ({1'b0, side_count} + {1'b0, side_base} > 4'd8) ||
                         (|(side_mask & ~direct_mask)));

    localparam logic [1:0] CAP_NOW = 2'd1, CAP_ARM = 2'd2, CAP_CLEAR = 2'd3;
    wire [1:0] capture_instr_cmd = side_invalid ? 2'd0 :
                                   is_capture_now ? CAP_NOW :
                                   is_capture_arm ? CAP_ARM :
                                   is_capture_clear ? CAP_CLEAR : 2'd0;
    wire [1:0] capture_cmd = (capture_bus_cmd != 0) ? capture_bus_cmd : capture_instr_cmd;
    logic capture_armed, capture_valid, capture_overrun;
    logic [23:0] capture_sample;
    wire take_capture = (capture_cmd == CAP_NOW) ||
                        ((capture_armed || capture_cmd == CAP_ARM) && capture_trigger);

    assign capture_result = {capture_valid, capture_overrun, capture_armed,
                             5'd0, capture_sample};

    // Capture runs on the block clock, including while the SM is stalled or halted.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            capture_armed   <= 1'b0;
            capture_valid   <= 1'b0;
            capture_overrun <= 1'b0;
            capture_sample  <= '0;
        end else if (restart || capture_cmd == CAP_CLEAR) begin
            capture_armed   <= 1'b0;
            capture_valid   <= 1'b0;
            capture_overrun <= 1'b0;
            capture_sample  <= '0;
        end else if (take_capture) begin
            capture_armed   <= 1'b0;
            capture_valid   <= 1'b1;
            capture_overrun <= capture_overrun | capture_valid;
            capture_sample  <= {src_counter, capture_pins};
        end else if (capture_cmd == CAP_ARM) begin
            capture_armed <= 1'b1;
        end
    end

    logic [63:0] mov_val;
    always_comb begin
        case (f_mov_src)
            4'd0:    mov_val = {56'b0, input_view};
            4'd6:    mov_val = isr;
            4'd7:    mov_val = osr;
            4'd1:    mov_val = r[0];
            4'd2:    mov_val = r[1];
            4'd8:    mov_val = r[2];
            4'd9:    mov_val = r[3];
            4'd10:   mov_val = {32'b0, src_status};
            4'd11:   mov_val = {32'b0, src_timestamp};
            4'd4:    mov_val = {32'b0, src_oe};
            PSML_MOV_SRC_CAPTURED: mov_val = {32'b0, capture_result};
            4'd12:   mov_val = {32'b0, src_forced};
            4'd13:   mov_val = {48'b0, src_counter};
            4'd14:   mov_val = {56'b0, ev_pending};
            4'd15:   mov_val = {32'b0, src_levels};
            default: mov_val = 64'h0;            // null (3); others are illegal
        endcase
    end

    // -------------------------------------------------------- wait logic
    wire [7:0] ev_hit_any = ev_pending & f_ev_mask;
    wire       ev_hit     = f_ev_all ? ((ev_pending & f_ev_mask) == f_ev_mask) : (|ev_hit_any);
    wire [7:0] ev_take    = f_ev_all ? f_ev_mask : ev_hit_any;
    wire       pin_wait = is_wait_pin || is_wait_pin_t;
    wire       timed_wait = is_wait_t || is_wait_pin_t;
    wire       pin_hit = capture_pins[f_pin_lane] == f_pin_level;
    wire [15:0] t_load = pin_wait ? r[f_pin_t_reg][15:0] : r[f_t_reg][15:0];

    wire [6:0] pin_count = (f_pin_count == 0) ? 7'd8 : 7'(f_pin_count);
    wire [6:0] shift_count = (f_shift_count == 0) ? 7'd64 : 7'(f_shift_count);
    wire [6:0] in_count = is_in_pins ? pin_count : shift_count;
    wire [6:0] out_count = (is_out_pins || is_out_pindirs) ? pin_count : shift_count;
    wire [63:0] in_data = is_in_pins ? {56'b0, input_view} :
                          is_in_reg ? r[f_io_r] : 64'd0;
    wire [63:0] in_bits = in_data & low_mask(in_count);
    wire [63:0] out_bits = out_right ? (osr & low_mask(out_count)) :
                          (osr >> (7'd64 - out_count));
    wire [7:0] out_mask = rotate_lanes(8'(low_mask(pin_count)), out_base) & direct_mask;
    wire [7:0] out_levels = rotate_lanes(out_bits[7:0], out_base);
    wire [1:0] fifo_count = f_fifo_wide ? 2'd2 : 2'd1;
    logic in_shift, out_shift;


    logic        t_active;               // a timed wait has loaded its deadline
    logic [15:0] tcnt;
    assign tcnt_o = tcnt;

    // Compare writes target a scheduled lane. The mode word ignores direct lanes.
    wire [3:0] stage_m1     = f_slot - 4'd1;
    wire       stage_is_cmp = (f_slot >= 4'd1) && (f_slot <= 4'd8);
    wire       stage_bad    = stage_is_cmp && direct_mask[stage_m1[2:0]];

    wire active = run;

    // ---------------------------------------------------------- execute
    // Combinational controls; the register / state updates follow below.
    logic        do_illegal, do_halt, wr_en, retire_wait, expire, t_start;
    assign illegal_stop = do_illegal;
    assign halt_stop    = do_halt;
    logic [2:0]  wr_idx;
    logic [63:0] wr_val;

    always_comb begin
        pc_stall        = 1'b0;
        pc_jump         = 1'b0;
        pc_target       = f_addr;
        tx_pop          = 2'd0;
        rx_push         = 2'd0;
        rx_data         = data_value(f_fifo_r);
        ev_consume      = 1'b0;
        ev_consume_mask = 8'h00;
        stage_we        = 1'b0;
        stage_slot      = f_slot;
        stage_val       = r[f_stage_r];
        commit          = 1'b0;
        irqf_set        = 1'b0;
        irqf_clr        = 1'b0;
        irqf_num        = f_irq_num;
        mb_wr_req       = 1'b0;
        mb_wr_idx       = f_mbox_k;
        mb_wr_data      = r[f_mb_r][31:0];
        mb_rd_idx       = f_mbox_k;
        do_illegal      = 1'b0;
        do_halt         = 1'b0;
        wr_en           = 1'b0;
        wr_idx          = 3'd0;
        wr_val          = 64'h0;
        retire_wait     = 1'b0;
        expire          = 1'b0;
        t_start         = 1'b0;
        stalled         = 1'b0;
        stall_code      = 3'd0;
        direct_out      = direct_level_q;
        direct_oe       = direct_oe_q;
        in_shift        = 1'b0;
        out_shift       = 1'b0;

        if (restart) begin
            // SM_RESTART keeps the PC (PSM-E / PIO rule); nothing executes in its clock
            pc_stall = 1'b1;
        end else if (!active) begin
            pc_stall = 1'b1;
        end else if (is_illegal || side_invalid || (is_stage && stage_bad)) begin
            do_illegal = 1'b1;
            pc_stall   = 1'b1;
        end else begin
            // jumps
            if (is_jmp) pc_jump = 1'b1;
            if (is_jmp_zero) pc_jump = (r[f_ra] == 64'h0);
            if (is_jmp_nz)   pc_jump = (r[f_ra] != 64'h0);
            if (is_jmp_dec) begin
                pc_jump = (r[f_ra] != 64'h0);
                wr_en   = 1'b1;
                wr_idx  = 3'(f_ra);
                wr_val  = r[f_ra] - 64'd1;
            end
            // single-register bit tests (owner 2026-12-03, req-psml-7): bit 0, bit 63
            if (is_jmp_bit0)  pc_jump =  r[f_ra][0];
            if (is_jmp_nbit0) pc_jump = !r[f_ra][0];
            if (is_jmp_neg)   pc_jump =  r[f_ra][63];
            if (is_jmp_nneg)  pc_jump = !r[f_ra][63];
            if (is_jmp_match)   pc_jump = last_match[f_ev_k];
            if (is_jmp_pending) pc_jump = ev_pending[f_ev_k];
            if (is_jmp_timeout) pc_jump = timeout_f;
            if (is_jmp_pin) pc_jump = pin_hit;

            // waits (a match always wins, also on the deadline clock)
            if (is_wait || is_wait_t || pin_wait) begin
                if (pin_wait ? pin_hit : ev_hit) begin
                    retire_wait     = 1'b1;
                    ev_consume      = !pin_wait;
                    ev_consume_mask = ev_take;
                end else if (timed_wait && !t_active && t_load == 16'd0) begin
                    expire = 1'b1;
                end else if (timed_wait && t_active && tick && tcnt == 16'd1) begin
                    // the D-th tick after the issue clock (PSM-E's count: exactly D ticks)
                    expire = 1'b1;
                end else begin
                    pc_stall   = 1'b1;
                    stalled    = 1'b1;
                    stall_code = 3'd1;
                    t_start    = timed_wait & ~t_active;
                end
            end

            if (is_capture_wait && !capture_valid) begin
                pc_stall   = 1'b1;
                stalled    = 1'b1;
                stall_code = 3'd1;
            end

            // emit is registered below; irq flags
            if (is_irq) begin
                irqf_set = ~f_irq_clear;
                irqf_clr =  f_irq_clear;
            end

            // mov / movi
            if (is_mov) begin
                wr_en  = 1'b1;
                wr_idx = loc_idx(f_mov_dest);
                wr_val = mov_val;
            end
            if (is_mov_from_mbox) begin
                wr_en     = 1'b1;
                wr_idx    = 3'(f_mb_r);
                wr_val    = {32'b0, mb_rd_data};
            end
            if (is_mov_to_mbox) begin
                mb_wr_req = 1'b1;
                if (mb_wr_err) begin
                    do_illegal = 1'b1;
                    pc_stall   = 1'b1;
                end
            end
            if (is_movi) begin
                wr_en  = 1'b1;
                wr_idx = f_imm_rd;
                wr_val = {48'b0, f_imm16};
            end
            // bitwise (owner 2026-12-03, req-psml-43): one clock, rd = rd op rs / rd shifted by n
            if (is_and | is_or | is_xor | is_shr | is_shl) begin
                wr_en  = 1'b1;
                wr_idx = 3'(f_alu_rd);
                wr_val = is_and ? (r[f_alu_rd] & r[f_alu_rs])
                       : is_or  ? (r[f_alu_rd] | r[f_alu_rs])
                       : is_xor ? (r[f_alu_rd] ^ r[f_alu_rs])
                       : is_shr ? (r[f_alu_rd] >> f_sh_n)
                       :          (r[f_alu_rd] << f_sh_n);
            end

            // FIFOs
            if (is_pull || is_pull_else || is_pull64) begin
                if (tx_level >= 3'(fifo_count)) begin
                    tx_pop = fifo_count;
                    wr_en  = 1'b1;
                    wr_idx = f_fifo_r;
                    wr_val = f_fifo_wide ? tx_data : {32'b0, tx_data[31:0]};
                end else if (is_pull_else) begin
                    pc_jump = 1'b1;
                end else begin
                    pc_stall   = 1'b1;
                    stalled    = 1'b1;
                    stall_code = 3'd2;
                end
            end
            if (is_push || is_push_else || is_push64) begin
                if (rx_room >= 3'(fifo_count))
                    rx_push = fifo_count;
                else if (is_push_else)
                    pc_jump = 1'b1;
                else begin
                    pc_stall   = 1'b1;
                    stalled    = 1'b1;
                    stall_code = 3'd3;
                end
            end

            in_shift = is_in_pins || is_in_reg || is_in_null;
            out_shift = is_out_pins || is_out_pindirs || is_out_reg || is_out_null;
            if (is_out_reg) begin
                wr_en  = 1'b1;
                wr_idx = 3'(f_io_r);
                wr_val = out_bits;
            end
            if (is_set_pins)
                direct_out = (direct_out & ~direct_mask) | (f_set_byte & direct_mask);
            if (is_set_pindirs)
                direct_oe = (direct_oe & ~direct_mask) | (f_set_byte & direct_mask);
            if (is_out_pins)
                direct_out = (direct_out & ~out_mask) | (out_levels & out_mask);
            if (is_out_pindirs)
                direct_oe = (direct_oe & ~out_mask) | (out_levels & out_mask);
            if (f_side_en && !issued && !do_illegal)
                direct_out = (direct_out & ~side_mask) | (side_bits & side_mask);

            if (is_stage) stage_we = 1'b1;
            if (is_commit) commit = 1'b1;
            if (is_halt) begin
                do_halt  = 1'b1;    // the block clears SMn_ENABLE; the PC stays on the halt (as on an illegal word)
                pc_stall = 1'b1;
            end
            // nop: nothing
        end
    end

    // ------------------------------------------------------ state updates
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < 4; i++) r[i] <= 64'h0;
            isr <= '0;
            osr <= '0;
            direct_level_q <= '0;
            direct_oe_q <= '0;
            issued <= 1'b0;
            last_match <= 8'h00;
            timeout_f  <= 1'b0;
            t_active   <= 1'b0;
            tcnt       <= 16'h0;
            emit       <= 4'h0;
        end else begin
            emit      <= (active & ~restart & is_emit & ~side_invalid) ? f_emit_mask : 4'h0;

            direct_level_q <= direct_out;
            direct_oe_q <= direct_oe;
            issued <= active && !restart && pc_stall && !do_illegal && !do_halt;

            if (in_shift)
                isr <= in_right ? ((isr >> in_count) | (in_bits << (7'd64 - in_count))) :
                                  ((isr << in_count) | in_bits);
            if (out_shift)
                osr <= out_right ? (osr >> out_count) : (osr << out_count);
            if (wr_en) begin
                case (wr_idx)
                    DATA_ISR: isr <= wr_val;
                    DATA_OSR: osr <= wr_val;
                    default:  r[wr_idx[1:0]] <= wr_val;
                endcase
            end

            if (restart) begin
                // SM_RESTART: the timed-wait state; PC, registers, LAST_MATCH and TIMEOUT stay
                t_active   <= 1'b0;
                tcnt       <= 16'h0;
            end else begin
                if (retire_wait) begin
                    last_match <= pin_wait ? 8'd0 : ev_take;
                    timeout_f  <= 1'b0;
                    t_active   <= 1'b0;
                end
                if (expire) begin
                    last_match <= 8'h00;
                    timeout_f  <= 1'b1;
                    t_active   <= 1'b0;
                    tcnt       <= 16'h0;
                end
                if (t_start) begin
                    t_active <= 1'b1;
                    tcnt     <= t_load;
                end else if (t_active && stalled && tick && tcnt != 16'h0)
                    tcnt <= tcnt - 16'd1;   // ticks left (the expiry tick takes the last one)
                // a disabled SM drops a half-done timed wait
                if (!run)
                    t_active <= 1'b0;
            end
        end
    end

endmodule

`default_nettype wire
