// The ML accelerator (doc/mlacc.yaml, todo/ml-accel/README.md). SCAFFOLD (session 2026-12-02, owner: "scaffold all this,
// revise later"): the register zone is generated; the logic below is a stub. No sequencer and no datapath yet: the AHB master
// stays IDLE, STATUS / CAUSE / RESULT / SCORE read 0, done_evt never pulses. The interrupt is already its final form.

`default_nettype none

// hw-proj: GENERATE HEADER BEGIN
module mlacc #(
    parameter BUFA = 256,  // Activation buffer A bytes (owner 2026-12-03: a parameter, default 256): the inputs and the outputs of L1 / L3; a multiple of 16
    parameter BUFB = 64,  // Activation buffer B bytes (owner 2026-12-03: a parameter, default 64): the outputs of L0 / L2; a multiple of 16
    parameter NLAYER = 4  // Layer descriptors (L0..L3)
) (
    // Port list: hw-proj rewrites it on every run from the YAML (edit the spec, not this list)
    // APB slave interface (APB4 byte strobes: psel per slave from the bridge; no pprot) bus interface
    input  wire clk,
    input  wire rst_n,
    input  wire [31:0] paddr,
    input  wire psel,
    input  wire penable,
    input  wire pwrite,
    input  wire [31:0] pwdata,
    input  wire [3:0] pstrb,
    output wire [31:0] prdata,
    output wire pready,
    output wire pslverr,

    // mem master interface
    output wire [31:0] m_haddr,
    output wire m_hwrite,
    output wire [1:0] m_htrans,
    output wire [2:0] m_hsize,
    output wire [31:0] m_hwdata,
    input  wire [31:0] m_hrdata,
    input  wire m_hready,
    input  wire m_hresp,

    // Mailbox
    input  wire [127:0] mb_words,  // psmshr0.words[255:128]: boxes 4-7 (box 4+j at [32j +: 32]); with IN_CFG.SRC 1 box 4+j is converted to int8 input j at the start of a run (INj_COND)
    input  wire [3:0] mb_written,  // psmshr0.written[7:4]: bit j a one-clock pulse the clock after box 4+j was stored (requests)

    // Result
    output wire res_wr,  // one-clock pulse, registered: write res_word into mailbox word res_idx (psmshr0's ext writer port, code 8), at the run ends RES_CFG.WHEN picks. psmshr0's EVSRC lines wake the PSMs (adr psm-mailbox-v2)
    output wire [2:0] res_idx,  // the box of the result: RES_CFG.WORD; with RES_CFG.PAIR and a run that served a request of box 4+j, box j
    output wire [31:0] res_word,  // the result word, the same as RESWORD
    output wire trip_req,  // one-clock pulse, registered: a run ended (DONE or ERR) with TRIP_CFG.HIT_EN and its envelope hit, or a SRC_HIT bit in TRIP_CFG.SRC_MASK. To psml0 ml_trip (the one PSM-L block since adr peripherals/psm-l-one-block-4sm-24ch): with its INHIBIT_CFG.ML_EN it trips both latches (owner 2026-12-03)
    input  wire res_err,  // psmshr0.ext_wr_err: the write was refused (OWNERk is not 8, or k >= N); sets STATUS.RERR

    // DMA
    output wire in_dreq,  // the bulk input FIFO has room (not full), for a channel whose source is never empty (memory, a core). A channel from a PSM RX FIFO is paced by the PSM's own RX line instead

    // Interrupt
    output wire mlacc_irq,  // (STATUS.DONE & INTE.DONE) | (STATUS.ERR & INTE.ERR) | (STATUS.OVR & INTE.OVR) | (STATUS.HIT & INTE.HIT) | (STATUS.CHG & INTE.CHG)

    // Events
    output wire done_evt,  // one-clock pulse, registered: the clock after a run ends with DONE (the result written)
    output wire chg_evt  // one-clock pulse, registered: the clock after a run ends with DONE and a decision that differs from the previous one (STATUS.CHG)
);
// hw-proj: GENERATE HEADER END

    // hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    // Bus stage
    wire        bus_wr;     // write strobe, valid with bus_wdata
    wire        bus_rd;     // read strobe
    wire [11:0] bus_addr;   // register address of the data phase (the byte lane is 0)
    wire [31:0] bus_wdata;  // write data
    reg  [31:0] bus_rdata;  // read data, driven by the read mux
    wire        bus_miss;   // a transfer at an offset no register is at: answered ERROR

    // Strobes: which register the bus writes or reads
    wire wen_ctrl;         // write enable of CTRL
    wire wen_status;       // write enable of STATUS
    wire wen_inte;         // write enable of INTE
    wire wen_nlayers;      // write enable of NLAYERS
    wire wen_decide;       // write enable of DECIDE
    wire wen_thresh;       // write enable of THRESH
    wire wen_conf;         // write enable of CONF
    wire wen_in_cfg;       // write enable of IN_CFG
    wire wen_env;          // write enable of ENV
    wire wen_out_idx;      // write enable of OUT_IDX
    wire wen_in_data;      // write enable of IN_DATA
    wire wen_in_sow;       // write enable of IN_SOW
    wire wen_fifo_offset;  // write enable of FIFO_OFFSET
    wire wen_fifo_cond;    // write enable of FIFO_COND
    wire wen_res_cfg;      // write enable of RES_CFG
    wire wen_trip_cfg;     // write enable of TRIP_CFG
    wire wen_env_min0;     // write enable of ENV_MIN0
    wire wen_env_min1;     // write enable of ENV_MIN1
    wire wen_env_min2;     // write enable of ENV_MIN2
    wire wen_env_min3;     // write enable of ENV_MIN3
    wire wen_env_max0;     // write enable of ENV_MAX0
    wire wen_env_max1;     // write enable of ENV_MAX1
    wire wen_env_max2;     // write enable of ENV_MAX2
    wire wen_env_max3;     // write enable of ENV_MAX3
    wire wen_in0_cond;     // write enable of IN0_COND
    wire wen_in1_cond;     // write enable of IN1_COND
    wire wen_in2_cond;     // write enable of IN2_COND
    wire wen_in3_cond;     // write enable of IN3_COND
    wire wen_l0_waddr;     // write enable of L0_WADDR
    wire wen_l1_waddr;     // write enable of L1_WADDR
    wire wen_l2_waddr;     // write enable of L2_WADDR
    wire wen_l3_waddr;     // write enable of L3_WADDR
    wire wen_l0_shape;     // write enable of L0_SHAPE
    wire wen_l1_shape;     // write enable of L1_SHAPE
    wire wen_l2_shape;     // write enable of L2_SHAPE
    wire wen_l3_shape;     // write enable of L3_SHAPE
    wire wen_l0_cfg;       // write enable of L0_CFG
    wire wen_l1_cfg;       // write enable of L1_CFG
    wire wen_l2_cfg;       // write enable of L2_CFG
    wire wen_l3_cfg;       // write enable of L3_CFG

    // Register field wires: read them in your logic, drive the ones marked
    wire         ctrl_en;                  // CTRL.EN [0:0] rw
    wire         ctrl_start;               // CTRL.START [1:1] wf, strobe wen_ctrl
    wire         ctrl_run_now;             // CTRL.RUN_NOW [2:2] wf, strobe wen_ctrl
    wire         ctrl_flush;               // CTRL.FLUSH [3:3] wf, strobe wen_ctrl
    wire         status_busy;              // STATUS.BUSY [0:0] ro, drive it in your logic
    wire         status_done_set;          // STATUS.DONE [1:1] w1c source set: set, drive it in your logic
    wire         status_done;              // STATUS.DONE [1:1] w1c status
    wire         status_err_set;           // STATUS.ERR [2:2] w1c source set: set, drive it in your logic
    wire         status_err;               // STATUS.ERR [2:2] w1c status
    wire         status_ovr_set;           // STATUS.OVR [3:3] w1c source set: set, drive it in your logic
    wire         status_ovr;               // STATUS.OVR [3:3] w1c status
    wire         status_hit_set;           // STATUS.HIT [4:4] w1c source set: set, drive it in your logic
    wire         status_hit;               // STATUS.HIT [4:4] w1c status
    wire         status_chg_set;           // STATUS.CHG [5:5] w1c source set: set, drive it in your logic
    wire         status_chg;               // STATUS.CHG [5:5] w1c status
    wire         status_rerr_set;          // STATUS.RERR [6:6] w1c source set: set, drive it in your logic
    wire         status_rerr;              // STATUS.RERR [6:6] w1c status
    wire         status_window;            // STATUS.WINDOW [8:8] ro, drive it in your logic
    wire [2:0]   cause_code;               // CAUSE.CODE [2:0] ro, drive it in your logic
    wire         inte_done;                // INTE.DONE [0:0] rw
    wire         inte_err;                 // INTE.ERR [1:1] rw
    wire         inte_ovr;                 // INTE.OVR [2:2] rw
    wire         inte_hit;                 // INTE.HIT [3:3] rw
    wire         inte_chg;                 // INTE.CHG [4:4] rw
    wire [2:0]   nlayers_count;            // NLAYERS.COUNT [2:0] rw
    wire [7:0]   result_class;             // RESULT.CLASS [7:0] ro, drive it in your logic
    wire         result_conf;              // RESULT.CONF [8:8] ro, drive it in your logic
    wire [31:0]  score_value;              // SCORE.VALUE [31:0] ro, drive it in your logic
    wire [1:0]   decide_mode;              // DECIDE.MODE [1:0] rw
    wire [31:0]  thresh_value;             // THRESH.VALUE [31:0] rw
    wire [31:0]  margin_value;             // MARGIN.VALUE [31:0] ro, drive it in your logic
    wire [31:0]  conf_min;                 // CONF.MIN [31:0] rw
    wire         in_cfg_src;               // IN_CFG.SRC [0:0] rw
    wire         in_cfg_auto;              // IN_CFG.AUTO [1:1] rw
    wire         in_cfg_any;               // IN_CFG.ANY [2:2] rw
    wire [1:0]   in_cfg_pack;              // IN_CFG.PACK [5:4] rw
    wire [3:0]   in_cfg_wmask;             // IN_CFG.WMASK [11:8] rw
    wire [8:0]   in_stat_bytes;            // IN_STAT.BYTES [8:0] ro, drive it in your logic
    wire [3:0]   in_stat_level;            // IN_STAT.LEVEL [19:16] ro, drive it in your logic
    wire [3:0]   in_stat_pend;             // IN_STAT.PEND [27:24] ro, drive it in your logic
    wire [1:0]   env_mode;                 // ENV.MODE [1:0] rw
    wire         env_gate;                 // ENV.GATE [2:2] rw
    wire         env_clear;                // ENV.CLEAR [3:3] wf, strobe wen_env
    wire [7:0]   env_margin;               // ENV.MARGIN [15:8] rw
    wire [4:0]   env_k;                    // ENV.K [20:16] rw
    wire [15:0]  env_flags_flags;          // ENV_FLAGS.FLAGS [15:0] ro, drive it in your logic
    wire [4:0]   env_flags_count;          // ENV_FLAGS.COUNT [20:16] ro, drive it in your logic
    wire [7:0]   out_idx_idx;              // OUT_IDX.IDX [7:0] rw
    wire [31:0]  out_data_value;           // OUT_DATA.VALUE [31:0] ro, drive it in your logic
    wire [31:0]  mask0_bits;               // MASK0.BITS [31:0] ro, drive it in your logic
    wire [31:0]  mask1_bits;               // MASK1.BITS [31:0] ro, drive it in your logic
    wire [31:0]  in_data_data;             // IN_DATA.DATA [31:0] wf, strobe wen_in_data
    wire [31:0]  in_sow_data;              // IN_SOW.DATA [31:0] wf, strobe wen_in_sow
    wire [31:0]  fifo_offset_offset;       // FIFO_OFFSET.OFFSET [31:0] rw
    wire [4:0]   fifo_cond_shift;          // FIFO_COND.SHIFT [4:0] rw
    wire         fifo_cond_signed;         // FIFO_COND.SIGNED [8:8] rw
    wire [31:0]  runs_count;               // RUNS.COUNT [31:0] ro, drive it in your logic
    wire [2:0]   res_cfg_word;             // RES_CFG.WORD [2:0] rw
    wire         res_cfg_pair;             // RES_CFG.PAIR [6:6] rw
    wire [1:0]   res_cfg_when;             // RES_CFG.WHEN [5:4] rw
    wire         trip_cfg_hit_en;          // TRIP_CFG.HIT_EN [0:0] rw
    wire [7:0]   trip_cfg_src_mask;        // TRIP_CFG.SRC_MASK [15:8] rw
    wire         resword_boxreq;           // RESWORD.BOXREQ [0:0] ro, drive it in your logic
    wire         resword_err;              // RESWORD.ERR [1:1] ro, drive it in your logic
    wire         resword_chg;              // RESWORD.CHG [2:2] ro, drive it in your logic
    wire         resword_conf;             // RESWORD.CONF [3:3] ro, drive it in your logic
    wire         resword_hit;              // RESWORD.HIT [4:4] ro, drive it in your logic
    wire [2:0]   resword_req;              // RESWORD.REQ [7:5] ro, drive it in your logic
    wire [7:0]   resword_class;            // RESWORD.CLASS [15:8] ro, drive it in your logic
    wire [7:0]   resword_src_hit;          // RESWORD.SRC_HIT [23:16] ro, drive it in your logic
    wire [7:0]   resword_tag;              // RESWORD.TAG [31:24] ro, drive it in your logic
    wire [127:0] env_min_value;            // ENV_MIN%s.VALUE [31:0] rw (dim=4 array)
    wire [3:0]   env_min_value_load;       // ENV_MIN%s.VALUE [31:0] rw (dim=4 array) source load: load, drive it in your logic
    wire [127:0] env_min_value_load_next;  // ENV_MIN%s.VALUE [31:0] rw (dim=4 array) source load value, drive it in your logic
    wire [127:0] env_max_value;            // ENV_MAX%s.VALUE [31:0] rw (dim=4 array)
    wire [3:0]   env_max_value_load;       // ENV_MAX%s.VALUE [31:0] rw (dim=4 array) source load: load, drive it in your logic
    wire [127:0] env_max_value_load_next;  // ENV_MAX%s.VALUE [31:0] rw (dim=4 array) source load value, drive it in your logic
    wire [95:0]  in_cond_offset;           // IN%s_COND.OFFSET [23:0] rw (dim=4 array)
    wire [19:0]  in_cond_shift;            // IN%s_COND.SHIFT [28:24] rw (dim=4 array)
    wire [3:0]   in_cond_signed;           // IN%s_COND.SIGNED [31:31] rw (dim=4 array)
    wire [127:0] l_waddr_addr;             // L%s_WADDR.ADDR [31:0] rw (dim=4 array)
    wire [35:0]  l_shape_k;                // L%s_SHAPE.K [8:0] rw (dim=4 array)
    wire [35:0]  l_shape_n;                // L%s_SHAPE.N [24:16] rw (dim=4 array)
    wire [7:0]   l_cfg_prec;               // L%s_CFG.PREC [1:0] rw (dim=4 array)
    wire [19:0]  l_cfg_shift;              // L%s_CFG.SHIFT [12:8] rw (dim=4 array)
    wire [3:0]   l_cfg_relu;               // L%s_CFG.RELU [16:16] rw (dim=4 array)
    wire [3:0]   l_cfg_bias;               // L%s_CFG.BIAS [17:17] rw (dim=4 array)

    // Field flops
    reg         reg_ctrl_en;
    reg         reg_status_done;
    reg         reg_status_err;
    reg         reg_status_ovr;
    reg         reg_status_hit;
    reg         reg_status_chg;
    reg         reg_status_rerr;
    reg         reg_inte_done;
    reg         reg_inte_err;
    reg         reg_inte_ovr;
    reg         reg_inte_hit;
    reg         reg_inte_chg;
    reg  [2:0]  reg_nlayers_count;
    reg  [1:0]  reg_decide_mode;
    reg  [31:0] reg_thresh_value;
    reg  [31:0] reg_conf_min;
    reg         reg_in_cfg_src;
    reg         reg_in_cfg_auto;
    reg         reg_in_cfg_any;
    reg  [1:0]  reg_in_cfg_pack;
    reg  [3:0]  reg_in_cfg_wmask;
    reg  [1:0]  reg_env_mode;
    reg         reg_env_gate;
    reg  [7:0]  reg_env_margin;
    reg  [4:0]  reg_env_k;
    reg  [7:0]  reg_out_idx_idx;
    reg  [31:0] reg_fifo_offset_offset;
    reg  [4:0]  reg_fifo_cond_shift;
    reg         reg_fifo_cond_signed;
    reg  [2:0]  reg_res_cfg_word;
    reg         reg_res_cfg_pair;
    reg  [1:0]  reg_res_cfg_when;
    reg         reg_trip_cfg_hit_en;
    reg  [7:0]  reg_trip_cfg_src_mask;
    reg  [31:0] reg_env_min0_value;
    reg  [31:0] reg_env_min1_value;
    reg  [31:0] reg_env_min2_value;
    reg  [31:0] reg_env_min3_value;
    reg  [31:0] reg_env_max0_value;
    reg  [31:0] reg_env_max1_value;
    reg  [31:0] reg_env_max2_value;
    reg  [31:0] reg_env_max3_value;
    reg  [23:0] reg_in0_cond_offset;
    reg  [4:0]  reg_in0_cond_shift;
    reg         reg_in0_cond_signed;
    reg  [23:0] reg_in1_cond_offset;
    reg  [4:0]  reg_in1_cond_shift;
    reg         reg_in1_cond_signed;
    reg  [23:0] reg_in2_cond_offset;
    reg  [4:0]  reg_in2_cond_shift;
    reg         reg_in2_cond_signed;
    reg  [23:0] reg_in3_cond_offset;
    reg  [4:0]  reg_in3_cond_shift;
    reg         reg_in3_cond_signed;
    reg  [31:0] reg_l0_waddr_addr;
    reg  [31:0] reg_l1_waddr_addr;
    reg  [31:0] reg_l2_waddr_addr;
    reg  [31:0] reg_l3_waddr_addr;
    reg  [8:0]  reg_l0_shape_k;
    reg  [8:0]  reg_l0_shape_n;
    reg  [8:0]  reg_l1_shape_k;
    reg  [8:0]  reg_l1_shape_n;
    reg  [8:0]  reg_l2_shape_k;
    reg  [8:0]  reg_l2_shape_n;
    reg  [8:0]  reg_l3_shape_k;
    reg  [8:0]  reg_l3_shape_n;
    reg  [1:0]  reg_l0_cfg_prec;
    reg  [4:0]  reg_l0_cfg_shift;
    reg         reg_l0_cfg_relu;
    reg         reg_l0_cfg_bias;
    reg  [1:0]  reg_l1_cfg_prec;
    reg  [4:0]  reg_l1_cfg_shift;
    reg         reg_l1_cfg_relu;
    reg         reg_l1_cfg_bias;
    reg  [1:0]  reg_l2_cfg_prec;
    reg  [4:0]  reg_l2_cfg_shift;
    reg         reg_l2_cfg_relu;
    reg         reg_l2_cfg_bias;
    reg  [1:0]  reg_l3_cfg_prec;
    reg  [4:0]  reg_l3_cfg_shift;
    reg         reg_l3_cfg_relu;
    reg         reg_l3_cfg_bias;

    // FIFOs (adr/fifo/): read fifo_<name>_full, _empty, _level and _threshold in your logic, drive the ends no field claims
    wire        fifo_in_push;   // FIFO in push, drive it in your logic: a push while full is ignored
    wire [36:0] fifo_in_wdata;  // FIFO in push data, drive it in your logic
    wire        fifo_in_pop;    // FIFO in pop, drive it in your logic: a pop while empty is ignored
    wire [36:0] fifo_in_rdata;  // FIFO in oldest word, shown before the pop; read it in your logic
    wire        fifo_in_full;   // FIFO in is full
    wire        fifo_in_empty;  // FIFO in is empty
    wire [3:0]  fifo_in_level;  // FIFO in words held, 0 to the depth 8
    wire        fifo_in_flush;  // FIFO in flush, driven by the zone: a write of 1 to CTRL.FLUSH
    reg  [3:0]  fifo_in_wptr;   // FIFO in write pointer, one bit more than an index into the storage
    reg  [3:0]  fifo_in_rptr;   // FIFO in read pointer, one bit more than an index into the storage

    // APB strobes, address and write data; the answer on the bus
    assign bus_wr    = psel & penable &  pwrite;
    assign bus_rd    = psel & penable & ~pwrite;
    assign bus_addr  = {paddr[11:2], 2'b0};
    assign bus_wdata = (pstrb == 4'hF) ? pwdata :
          (pstrb[1:0] == 2'b11 || pstrb[3:2] == 2'b11) ? {2{pstrb[0] ? pwdata[15:0] : pwdata[31:16]}} :
          {4{pstrb[0] ? pwdata[7:0] : pstrb[1] ? pwdata[15:8] : pstrb[2] ? pwdata[23:16] : pwdata[31:24]}};
    assign prdata  = bus_rdata;
    // an offset no register is at: the stage answers ERROR
    assign bus_miss = (bus_rd | bus_wr)
          && !(bus_addr == 12'h000
               || bus_addr == 12'h004
               || bus_addr == 12'h008
               || bus_addr == 12'h00C
               || bus_addr == 12'h010
               || bus_addr == 12'h014
               || bus_addr == 12'h018
               || bus_addr == 12'h01C
               || bus_addr == 12'h020
               || bus_addr == 12'h038
               || bus_addr == 12'h03C
               || bus_addr == 12'h024
               || bus_addr == 12'h02C
               || bus_addr == 12'h030
               || bus_addr == 12'h034
               || bus_addr == 12'h060
               || bus_addr == 12'h064
               || bus_addr == 12'h068
               || bus_addr == 12'h06C
               || bus_addr == 12'h080
               || bus_addr == 12'h084
               || bus_addr == 12'h0D0
               || bus_addr == 12'h0D4
               || bus_addr == 12'h0BC
               || bus_addr == 12'h0B4
               || bus_addr == 12'h0B8
               || bus_addr == 12'h0B0
               || bus_addr == 12'h040
               || bus_addr == 12'h044
               || bus_addr == 12'h048
               || bus_addr == 12'h04C
               || bus_addr == 12'h050
               || bus_addr == 12'h054
               || bus_addr == 12'h058
               || bus_addr == 12'h05C
               || bus_addr == 12'h0C0
               || bus_addr == 12'h0C4
               || bus_addr == 12'h0C8
               || bus_addr == 12'h0CC
               || bus_addr == 12'h100
               || bus_addr == 12'h110
               || bus_addr == 12'h120
               || bus_addr == 12'h130
               || bus_addr == 12'h104
               || bus_addr == 12'h114
               || bus_addr == 12'h124
               || bus_addr == 12'h134
               || bus_addr == 12'h108
               || bus_addr == 12'h118
               || bus_addr == 12'h128
               || bus_addr == 12'h138);
    assign pready  = 1'b1;   // no wait states
    assign pslverr = bus_miss;   // ERROR: a transfer at an offset no register is at

    // Which register is being written or read
    // write enable per register
    assign wen_ctrl = bus_wr && (bus_addr == 12'h000);
    assign wen_status = bus_wr && (bus_addr == 12'h004);
    assign wen_inte = bus_wr && (bus_addr == 12'h00C);
    assign wen_nlayers = bus_wr && (bus_addr == 12'h010);
    assign wen_decide = bus_wr && (bus_addr == 12'h01C);
    assign wen_thresh = bus_wr && (bus_addr == 12'h020);
    assign wen_conf = bus_wr && (bus_addr == 12'h03C);
    assign wen_in_cfg = bus_wr && (bus_addr == 12'h024);
    assign wen_env = bus_wr && (bus_addr == 12'h030);
    assign wen_out_idx = bus_wr && (bus_addr == 12'h060);
    assign wen_in_data = bus_wr && (bus_addr == 12'h080);
    assign wen_in_sow = bus_wr && (bus_addr == 12'h084);
    assign wen_fifo_offset = bus_wr && (bus_addr == 12'h0D0);
    assign wen_fifo_cond = bus_wr && (bus_addr == 12'h0D4);
    assign wen_res_cfg = bus_wr && (bus_addr == 12'h0B4);
    assign wen_trip_cfg = bus_wr && (bus_addr == 12'h0B8);
    assign wen_env_min0 = bus_wr && (bus_addr == 12'h040);
    assign wen_env_min1 = bus_wr && (bus_addr == 12'h044);
    assign wen_env_min2 = bus_wr && (bus_addr == 12'h048);
    assign wen_env_min3 = bus_wr && (bus_addr == 12'h04C);
    assign wen_env_max0 = bus_wr && (bus_addr == 12'h050);
    assign wen_env_max1 = bus_wr && (bus_addr == 12'h054);
    assign wen_env_max2 = bus_wr && (bus_addr == 12'h058);
    assign wen_env_max3 = bus_wr && (bus_addr == 12'h05C);
    assign wen_in0_cond = bus_wr && (bus_addr == 12'h0C0);
    assign wen_in1_cond = bus_wr && (bus_addr == 12'h0C4);
    assign wen_in2_cond = bus_wr && (bus_addr == 12'h0C8);
    assign wen_in3_cond = bus_wr && (bus_addr == 12'h0CC);
    assign wen_l0_waddr = bus_wr && (bus_addr == 12'h100);
    assign wen_l1_waddr = bus_wr && (bus_addr == 12'h110);
    assign wen_l2_waddr = bus_wr && (bus_addr == 12'h120);
    assign wen_l3_waddr = bus_wr && (bus_addr == 12'h130);
    assign wen_l0_shape = bus_wr && (bus_addr == 12'h104);
    assign wen_l1_shape = bus_wr && (bus_addr == 12'h114);
    assign wen_l2_shape = bus_wr && (bus_addr == 12'h124);
    assign wen_l3_shape = bus_wr && (bus_addr == 12'h134);
    assign wen_l0_cfg = bus_wr && (bus_addr == 12'h108);
    assign wen_l1_cfg = bus_wr && (bus_addr == 12'h118);
    assign wen_l2_cfg = bus_wr && (bus_addr == 12'h128);
    assign wen_l3_cfg = bus_wr && (bus_addr == 12'h138);

    // Field flops: reset, hardware, bus writes
    // rw and wo fields, and the ro fields only hardware writes: reset, hardware tiers, writes from the bus, alias effects
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_ctrl_en <= 1'b0;
            reg_inte_done <= 1'b0;
            reg_inte_err <= 1'b0;
            reg_inte_ovr <= 1'b0;
            reg_inte_hit <= 1'b0;
            reg_inte_chg <= 1'b0;
            reg_nlayers_count <= 3'h0;
            reg_decide_mode <= 2'h0;
            reg_thresh_value <= 32'h00000000;
            reg_conf_min <= 32'h00000000;
            reg_in_cfg_src <= 1'b0;
            reg_in_cfg_auto <= 1'b0;
            reg_in_cfg_any <= 1'b0;
            reg_in_cfg_pack <= 2'h0;
            reg_in_cfg_wmask <= 4'h0;
            reg_env_mode <= 2'h0;
            reg_env_gate <= 1'b0;
            reg_env_margin <= 8'h00;
            reg_env_k <= 5'h00;
            reg_out_idx_idx <= 8'h00;
            reg_fifo_offset_offset <= 32'h00000000;
            reg_fifo_cond_shift <= 5'h00;
            reg_fifo_cond_signed <= 1'b0;
            reg_res_cfg_word <= 3'h0;
            reg_res_cfg_pair <= 1'b0;
            reg_res_cfg_when <= 2'h0;
            reg_trip_cfg_hit_en <= 1'b0;
            reg_trip_cfg_src_mask <= 8'h00;
            reg_env_min0_value <= 32'h00000000;
            reg_env_min1_value <= 32'h00000000;
            reg_env_min2_value <= 32'h00000000;
            reg_env_min3_value <= 32'h00000000;
            reg_env_max0_value <= 32'h00000000;
            reg_env_max1_value <= 32'h00000000;
            reg_env_max2_value <= 32'h00000000;
            reg_env_max3_value <= 32'h00000000;
            reg_in0_cond_offset <= 24'h000000;
            reg_in0_cond_shift <= 5'h00;
            reg_in0_cond_signed <= 1'b0;
            reg_in1_cond_offset <= 24'h000000;
            reg_in1_cond_shift <= 5'h00;
            reg_in1_cond_signed <= 1'b0;
            reg_in2_cond_offset <= 24'h000000;
            reg_in2_cond_shift <= 5'h00;
            reg_in2_cond_signed <= 1'b0;
            reg_in3_cond_offset <= 24'h000000;
            reg_in3_cond_shift <= 5'h00;
            reg_in3_cond_signed <= 1'b0;
            reg_l0_waddr_addr <= 32'h00000000;
            reg_l1_waddr_addr <= 32'h00000000;
            reg_l2_waddr_addr <= 32'h00000000;
            reg_l3_waddr_addr <= 32'h00000000;
            reg_l0_shape_k <= 9'h000;
            reg_l0_shape_n <= 9'h000;
            reg_l1_shape_k <= 9'h000;
            reg_l1_shape_n <= 9'h000;
            reg_l2_shape_k <= 9'h000;
            reg_l2_shape_n <= 9'h000;
            reg_l3_shape_k <= 9'h000;
            reg_l3_shape_n <= 9'h000;
            reg_l0_cfg_prec <= 2'h0;
            reg_l0_cfg_shift <= 5'h00;
            reg_l0_cfg_relu <= 1'b0;
            reg_l0_cfg_bias <= 1'b0;
            reg_l1_cfg_prec <= 2'h0;
            reg_l1_cfg_shift <= 5'h00;
            reg_l1_cfg_relu <= 1'b0;
            reg_l1_cfg_bias <= 1'b0;
            reg_l2_cfg_prec <= 2'h0;
            reg_l2_cfg_shift <= 5'h00;
            reg_l2_cfg_relu <= 1'b0;
            reg_l2_cfg_bias <= 1'b0;
            reg_l3_cfg_prec <= 2'h0;
            reg_l3_cfg_shift <= 5'h00;
            reg_l3_cfg_relu <= 1'b0;
            reg_l3_cfg_bias <= 1'b0;
        end else begin
            if (wen_ctrl) reg_ctrl_en <= bus_wdata[0:0];
            if (wen_inte) reg_inte_done <= bus_wdata[0:0];
            if (wen_inte) reg_inte_err <= bus_wdata[1:1];
            if (wen_inte) reg_inte_ovr <= bus_wdata[2:2];
            if (wen_inte) reg_inte_hit <= bus_wdata[3:3];
            if (wen_inte) reg_inte_chg <= bus_wdata[4:4];
            if (wen_nlayers) reg_nlayers_count <= bus_wdata[2:0];
            if (wen_decide) reg_decide_mode <= bus_wdata[1:0];
            if (wen_thresh) reg_thresh_value <= bus_wdata[31:0];
            if (wen_conf) reg_conf_min <= bus_wdata[31:0];
            if (wen_in_cfg) reg_in_cfg_src <= bus_wdata[0:0];
            if (wen_in_cfg) reg_in_cfg_auto <= bus_wdata[1:1];
            if (wen_in_cfg) reg_in_cfg_any <= bus_wdata[2:2];
            if (wen_in_cfg) reg_in_cfg_pack <= bus_wdata[5:4];
            if (wen_in_cfg) reg_in_cfg_wmask <= bus_wdata[11:8];
            if (wen_env) reg_env_mode <= bus_wdata[1:0];
            if (wen_env) reg_env_gate <= bus_wdata[2:2];
            if (wen_env) reg_env_margin <= bus_wdata[15:8];
            if (wen_env) reg_env_k <= bus_wdata[20:16];
            if (wen_out_idx) reg_out_idx_idx <= bus_wdata[7:0];
            if (wen_fifo_offset) reg_fifo_offset_offset <= bus_wdata[31:0];
            if (wen_fifo_cond) reg_fifo_cond_shift <= bus_wdata[4:0];
            if (wen_fifo_cond) reg_fifo_cond_signed <= bus_wdata[8:8];
            if (wen_res_cfg) reg_res_cfg_word <= bus_wdata[2:0];
            if (wen_res_cfg) reg_res_cfg_pair <= bus_wdata[6:6];
            if (wen_res_cfg) reg_res_cfg_when <= bus_wdata[5:4];
            if (wen_trip_cfg) reg_trip_cfg_hit_en <= bus_wdata[0:0];
            if (wen_trip_cfg) reg_trip_cfg_src_mask <= bus_wdata[15:8];
            if (wen_env_min0) reg_env_min0_value <= bus_wdata[31:0];
            if (wen_env_min1) reg_env_min1_value <= bus_wdata[31:0];
            if (wen_env_min2) reg_env_min2_value <= bus_wdata[31:0];
            if (wen_env_min3) reg_env_min3_value <= bus_wdata[31:0];
            if (wen_env_max0) reg_env_max0_value <= bus_wdata[31:0];
            if (wen_env_max1) reg_env_max1_value <= bus_wdata[31:0];
            if (wen_env_max2) reg_env_max2_value <= bus_wdata[31:0];
            if (wen_env_max3) reg_env_max3_value <= bus_wdata[31:0];
            if (wen_in0_cond) reg_in0_cond_offset <= bus_wdata[23:0];
            if (wen_in0_cond) reg_in0_cond_shift <= bus_wdata[28:24];
            if (wen_in0_cond) reg_in0_cond_signed <= bus_wdata[31:31];
            if (wen_in1_cond) reg_in1_cond_offset <= bus_wdata[23:0];
            if (wen_in1_cond) reg_in1_cond_shift <= bus_wdata[28:24];
            if (wen_in1_cond) reg_in1_cond_signed <= bus_wdata[31:31];
            if (wen_in2_cond) reg_in2_cond_offset <= bus_wdata[23:0];
            if (wen_in2_cond) reg_in2_cond_shift <= bus_wdata[28:24];
            if (wen_in2_cond) reg_in2_cond_signed <= bus_wdata[31:31];
            if (wen_in3_cond) reg_in3_cond_offset <= bus_wdata[23:0];
            if (wen_in3_cond) reg_in3_cond_shift <= bus_wdata[28:24];
            if (wen_in3_cond) reg_in3_cond_signed <= bus_wdata[31:31];
            if (wen_l0_waddr) reg_l0_waddr_addr <= bus_wdata[31:0];
            if (wen_l1_waddr) reg_l1_waddr_addr <= bus_wdata[31:0];
            if (wen_l2_waddr) reg_l2_waddr_addr <= bus_wdata[31:0];
            if (wen_l3_waddr) reg_l3_waddr_addr <= bus_wdata[31:0];
            if (wen_l0_shape) reg_l0_shape_k <= bus_wdata[8:0];
            if (wen_l0_shape) reg_l0_shape_n <= bus_wdata[24:16];
            if (wen_l1_shape) reg_l1_shape_k <= bus_wdata[8:0];
            if (wen_l1_shape) reg_l1_shape_n <= bus_wdata[24:16];
            if (wen_l2_shape) reg_l2_shape_k <= bus_wdata[8:0];
            if (wen_l2_shape) reg_l2_shape_n <= bus_wdata[24:16];
            if (wen_l3_shape) reg_l3_shape_k <= bus_wdata[8:0];
            if (wen_l3_shape) reg_l3_shape_n <= bus_wdata[24:16];
            if (wen_l0_cfg) reg_l0_cfg_prec <= bus_wdata[1:0];
            if (wen_l0_cfg) reg_l0_cfg_shift <= bus_wdata[12:8];
            if (wen_l0_cfg) reg_l0_cfg_relu <= bus_wdata[16:16];
            if (wen_l0_cfg) reg_l0_cfg_bias <= bus_wdata[17:17];
            if (wen_l1_cfg) reg_l1_cfg_prec <= bus_wdata[1:0];
            if (wen_l1_cfg) reg_l1_cfg_shift <= bus_wdata[12:8];
            if (wen_l1_cfg) reg_l1_cfg_relu <= bus_wdata[16:16];
            if (wen_l1_cfg) reg_l1_cfg_bias <= bus_wdata[17:17];
            if (wen_l2_cfg) reg_l2_cfg_prec <= bus_wdata[1:0];
            if (wen_l2_cfg) reg_l2_cfg_shift <= bus_wdata[12:8];
            if (wen_l2_cfg) reg_l2_cfg_relu <= bus_wdata[16:16];
            if (wen_l2_cfg) reg_l2_cfg_bias <= bus_wdata[17:17];
            if (wen_l3_cfg) reg_l3_cfg_prec <= bus_wdata[1:0];
            if (wen_l3_cfg) reg_l3_cfg_shift <= bus_wdata[12:8];
            if (wen_l3_cfg) reg_l3_cfg_relu <= bus_wdata[16:16];
            if (wen_l3_cfg) reg_l3_cfg_bias <= bus_wdata[17:17];
            if (env_min_value_load[0]) reg_env_min0_value <= env_min_value_load_next[0*32 +: 32];
            if (env_min_value_load[1]) reg_env_min1_value <= env_min_value_load_next[1*32 +: 32];
            if (env_min_value_load[2]) reg_env_min2_value <= env_min_value_load_next[2*32 +: 32];
            if (env_min_value_load[3]) reg_env_min3_value <= env_min_value_load_next[3*32 +: 32];
            if (env_max_value_load[0]) reg_env_max0_value <= env_max_value_load_next[0*32 +: 32];
            if (env_max_value_load[1]) reg_env_max1_value <= env_max_value_load_next[1*32 +: 32];
            if (env_max_value_load[2]) reg_env_max2_value <= env_max_value_load_next[2*32 +: 32];
            if (env_max_value_load[3]) reg_env_max3_value <= env_max_value_load_next[3*32 +: 32];
        end
    end

    // w1c fields: set by hardware, cleared by writing 1
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_status_done <= 1'b0;
            reg_status_err <= 1'b0;
            reg_status_ovr <= 1'b0;
            reg_status_hit <= 1'b0;
            reg_status_chg <= 1'b0;
            reg_status_rerr <= 1'b0;
        end else begin
            reg_status_done <= (reg_status_done & ~(wen_status ? bus_wdata[1:1] : 1'h0)) | status_done_set;
            reg_status_err <= (reg_status_err & ~(wen_status ? bus_wdata[2:2] : 1'h0)) | status_err_set;
            reg_status_ovr <= (reg_status_ovr & ~(wen_status ? bus_wdata[3:3] : 1'h0)) | status_ovr_set;
            reg_status_hit <= (reg_status_hit & ~(wen_status ? bus_wdata[4:4] : 1'h0)) | status_hit_set;
            reg_status_chg <= (reg_status_chg & ~(wen_status ? bus_wdata[5:5] : 1'h0)) | status_chg_set;
            reg_status_rerr <= (reg_status_rerr & ~(wen_status ? bus_wdata[6:6] : 1'h0)) | status_rerr_set;
        end
    end

    // Fields connected to their flops, the write data and the module ports
    assign ctrl_en = reg_ctrl_en;
    assign status_done = reg_status_done;
    assign status_err = reg_status_err;
    assign status_ovr = reg_status_ovr;
    assign status_hit = reg_status_hit;
    assign status_chg = reg_status_chg;
    assign status_rerr = reg_status_rerr;
    assign inte_done = reg_inte_done;
    assign inte_err = reg_inte_err;
    assign inte_ovr = reg_inte_ovr;
    assign inte_hit = reg_inte_hit;
    assign inte_chg = reg_inte_chg;
    assign nlayers_count = reg_nlayers_count;
    assign decide_mode = reg_decide_mode;
    assign thresh_value = reg_thresh_value;
    assign conf_min = reg_conf_min;
    assign in_cfg_src = reg_in_cfg_src;
    assign in_cfg_auto = reg_in_cfg_auto;
    assign in_cfg_any = reg_in_cfg_any;
    assign in_cfg_pack = reg_in_cfg_pack;
    assign in_cfg_wmask = reg_in_cfg_wmask;
    assign env_mode = reg_env_mode;
    assign env_gate = reg_env_gate;
    assign env_margin = reg_env_margin;
    assign env_k = reg_env_k;
    assign out_idx_idx = reg_out_idx_idx;
    assign fifo_offset_offset = reg_fifo_offset_offset;
    assign fifo_cond_shift = reg_fifo_cond_shift;
    assign fifo_cond_signed = reg_fifo_cond_signed;
    assign res_cfg_word = reg_res_cfg_word;
    assign res_cfg_pair = reg_res_cfg_pair;
    assign res_cfg_when = reg_res_cfg_when;
    assign trip_cfg_hit_en = reg_trip_cfg_hit_en;
    assign trip_cfg_src_mask = reg_trip_cfg_src_mask;
    assign env_min_value[0*32 +: 32] = reg_env_min0_value;
    assign env_min_value[1*32 +: 32] = reg_env_min1_value;
    assign env_min_value[2*32 +: 32] = reg_env_min2_value;
    assign env_min_value[3*32 +: 32] = reg_env_min3_value;
    assign env_max_value[0*32 +: 32] = reg_env_max0_value;
    assign env_max_value[1*32 +: 32] = reg_env_max1_value;
    assign env_max_value[2*32 +: 32] = reg_env_max2_value;
    assign env_max_value[3*32 +: 32] = reg_env_max3_value;
    assign in_cond_offset[0*24 +: 24] = reg_in0_cond_offset;
    assign in_cond_shift[0*5 +: 5] = reg_in0_cond_shift;
    assign in_cond_signed[0*1 +: 1] = reg_in0_cond_signed;
    assign in_cond_offset[1*24 +: 24] = reg_in1_cond_offset;
    assign in_cond_shift[1*5 +: 5] = reg_in1_cond_shift;
    assign in_cond_signed[1*1 +: 1] = reg_in1_cond_signed;
    assign in_cond_offset[2*24 +: 24] = reg_in2_cond_offset;
    assign in_cond_shift[2*5 +: 5] = reg_in2_cond_shift;
    assign in_cond_signed[2*1 +: 1] = reg_in2_cond_signed;
    assign in_cond_offset[3*24 +: 24] = reg_in3_cond_offset;
    assign in_cond_shift[3*5 +: 5] = reg_in3_cond_shift;
    assign in_cond_signed[3*1 +: 1] = reg_in3_cond_signed;
    assign l_waddr_addr[0*32 +: 32] = reg_l0_waddr_addr;
    assign l_waddr_addr[1*32 +: 32] = reg_l1_waddr_addr;
    assign l_waddr_addr[2*32 +: 32] = reg_l2_waddr_addr;
    assign l_waddr_addr[3*32 +: 32] = reg_l3_waddr_addr;
    assign l_shape_k[0*9 +: 9] = reg_l0_shape_k;
    assign l_shape_n[0*9 +: 9] = reg_l0_shape_n;
    assign l_shape_k[1*9 +: 9] = reg_l1_shape_k;
    assign l_shape_n[1*9 +: 9] = reg_l1_shape_n;
    assign l_shape_k[2*9 +: 9] = reg_l2_shape_k;
    assign l_shape_n[2*9 +: 9] = reg_l2_shape_n;
    assign l_shape_k[3*9 +: 9] = reg_l3_shape_k;
    assign l_shape_n[3*9 +: 9] = reg_l3_shape_n;
    assign l_cfg_prec[0*2 +: 2] = reg_l0_cfg_prec;
    assign l_cfg_shift[0*5 +: 5] = reg_l0_cfg_shift;
    assign l_cfg_relu[0*1 +: 1] = reg_l0_cfg_relu;
    assign l_cfg_bias[0*1 +: 1] = reg_l0_cfg_bias;
    assign l_cfg_prec[1*2 +: 2] = reg_l1_cfg_prec;
    assign l_cfg_shift[1*5 +: 5] = reg_l1_cfg_shift;
    assign l_cfg_relu[1*1 +: 1] = reg_l1_cfg_relu;
    assign l_cfg_bias[1*1 +: 1] = reg_l1_cfg_bias;
    assign l_cfg_prec[2*2 +: 2] = reg_l2_cfg_prec;
    assign l_cfg_shift[2*5 +: 5] = reg_l2_cfg_shift;
    assign l_cfg_relu[2*1 +: 1] = reg_l2_cfg_relu;
    assign l_cfg_bias[2*1 +: 1] = reg_l2_cfg_bias;
    assign l_cfg_prec[3*2 +: 2] = reg_l3_cfg_prec;
    assign l_cfg_shift[3*5 +: 5] = reg_l3_cfg_shift;
    assign l_cfg_relu[3*1 +: 1] = reg_l3_cfg_relu;
    assign l_cfg_bias[3*1 +: 1] = reg_l3_cfg_bias;

    assign ctrl_start = bus_wdata[1:1];
    assign ctrl_run_now = bus_wdata[2:2];
    assign ctrl_flush = bus_wdata[3:3];
    assign env_clear = bus_wdata[3:3];
    assign in_data_data = bus_wdata[31:0];
    assign in_sow_data = bus_wdata[31:0];

    // FIFOs: ends, flags, level, threshold
    // FIFO in: depth 8, 37 bits. Push: your logic drives fifo_in_push and fifo_in_wdata. Pop: your logic drives fifo_in_pop and reads fifo_in_rdata.
    // fifo_in_rdata shows the oldest word before the pop: a read takes it, the pop moves the read pointer at the end of the cycle. A push while full is
    // ignored and a pop while empty is ignored; both in one cycle happen, except only the pop when full and only the push when empty.
    // fifo_in_flush: a write of 1 to CTRL.FLUSH. A flush empties the FIFO in one cycle (both pointers to 0: empty and level 0 the next cycle) and wins over a push and a pop of the same
    // cycle: A PUSH IN THE SAME CYCLE AS A FLUSH IS DROPPED.
    assign fifo_in_flush = wen_ctrl & ctrl_flush;
    assign fifo_in_empty = (fifo_in_wptr == fifo_in_rptr);
    assign fifo_in_full = (fifo_in_wptr[3] != fifo_in_rptr[3]) && (fifo_in_wptr[2:0] == fifo_in_rptr[2:0]);
    assign fifo_in_level = fifo_in_wptr - fifo_in_rptr;

    // FIFOs: storage and pointers
    // FIFO in: 8 words of 37 bits with no reset (a word is read only after it was pushed), a write and a read pointer with one bit more than an index
    reg [36:0] fifo_in_mem [0:7];
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fifo_in_wptr <= 4'h0;
            fifo_in_rptr <= 4'h0;
        end else begin
            if (fifo_in_flush) begin   // flush: empty, and a push or pop of this cycle is dropped
                fifo_in_wptr <= 4'h0;
                fifo_in_rptr <= 4'h0;
            end else begin
                if (fifo_in_push && !fifo_in_full) fifo_in_wptr <= fifo_in_wptr + 4'd1;
                if (fifo_in_pop && !fifo_in_empty) fifo_in_rptr <= fifo_in_rptr + 4'd1;
            end
        end
    end
    always_ff @(posedge clk) begin
        if (fifo_in_push && !fifo_in_full) fifo_in_mem[fifo_in_wptr[2:0]] <= fifo_in_wdata;
    end
    assign fifo_in_rdata = fifo_in_mem[fifo_in_rptr[2:0]];

    // Read mux: bus_rdata by register address
    always_comb begin
        bus_rdata = 32'h0;
        if (bus_rd) begin
            case (bus_addr)
                12'h000: begin
                    bus_rdata[0:0] = ctrl_en;
                end
                12'h004: begin
                    bus_rdata[0:0] = status_busy;
                    bus_rdata[1:1] = status_done;
                    bus_rdata[2:2] = status_err;
                    bus_rdata[3:3] = status_ovr;
                    bus_rdata[4:4] = status_hit;
                    bus_rdata[5:5] = status_chg;
                    bus_rdata[6:6] = status_rerr;
                    bus_rdata[8:8] = status_window;
                end
                12'h008: begin
                    bus_rdata[2:0] = cause_code;
                end
                12'h00C: begin
                    bus_rdata[0:0] = inte_done;
                    bus_rdata[1:1] = inte_err;
                    bus_rdata[2:2] = inte_ovr;
                    bus_rdata[3:3] = inte_hit;
                    bus_rdata[4:4] = inte_chg;
                end
                12'h010: begin
                    bus_rdata[2:0] = nlayers_count;
                end
                12'h014: begin
                    bus_rdata[7:0] = result_class;
                    bus_rdata[8:8] = result_conf;
                end
                12'h018: begin
                    bus_rdata[31:0] = score_value;
                end
                12'h01C: begin
                    bus_rdata[1:0] = decide_mode;
                end
                12'h020: begin
                    bus_rdata[31:0] = thresh_value;
                end
                12'h038: begin
                    bus_rdata[31:0] = margin_value;
                end
                12'h03C: begin
                    bus_rdata[31:0] = conf_min;
                end
                12'h024: begin
                    bus_rdata[0:0] = in_cfg_src;
                    bus_rdata[1:1] = in_cfg_auto;
                    bus_rdata[2:2] = in_cfg_any;
                    bus_rdata[5:4] = in_cfg_pack;
                    bus_rdata[11:8] = in_cfg_wmask;
                end
                12'h02C: begin
                    bus_rdata[8:0] = in_stat_bytes;
                    bus_rdata[19:16] = in_stat_level;
                    bus_rdata[27:24] = in_stat_pend;
                end
                12'h030: begin
                    bus_rdata[1:0] = env_mode;
                    bus_rdata[2:2] = env_gate;
                    bus_rdata[15:8] = env_margin;
                    bus_rdata[20:16] = env_k;
                end
                12'h034: begin
                    bus_rdata[15:0] = env_flags_flags;
                    bus_rdata[20:16] = env_flags_count;
                end
                12'h060: begin
                    bus_rdata[7:0] = out_idx_idx;
                end
                12'h064: begin
                    bus_rdata[31:0] = out_data_value;
                end
                12'h068: begin
                    bus_rdata[31:0] = mask0_bits;
                end
                12'h06C: begin
                    bus_rdata[31:0] = mask1_bits;
                end
                12'h080: begin
                    // no readable fields
                end
                12'h084: begin
                    // no readable fields
                end
                12'h0D0: begin
                    bus_rdata[31:0] = fifo_offset_offset;
                end
                12'h0D4: begin
                    bus_rdata[4:0] = fifo_cond_shift;
                    bus_rdata[8:8] = fifo_cond_signed;
                end
                12'h0BC: begin
                    bus_rdata[31:0] = runs_count;
                end
                12'h0B4: begin
                    bus_rdata[2:0] = res_cfg_word;
                    bus_rdata[6:6] = res_cfg_pair;
                    bus_rdata[5:4] = res_cfg_when;
                end
                12'h0B8: begin
                    bus_rdata[0:0] = trip_cfg_hit_en;
                    bus_rdata[15:8] = trip_cfg_src_mask;
                end
                12'h0B0: begin
                    bus_rdata[0:0] = resword_boxreq;
                    bus_rdata[1:1] = resword_err;
                    bus_rdata[2:2] = resword_chg;
                    bus_rdata[3:3] = resword_conf;
                    bus_rdata[4:4] = resword_hit;
                    bus_rdata[7:5] = resword_req;
                    bus_rdata[15:8] = resword_class;
                    bus_rdata[23:16] = resword_src_hit;
                    bus_rdata[31:24] = resword_tag;
                end
                12'h040: begin
                    bus_rdata[31:0] = env_min_value[31:0];
                end
                12'h044: begin
                    bus_rdata[31:0] = env_min_value[63:32];
                end
                12'h048: begin
                    bus_rdata[31:0] = env_min_value[95:64];
                end
                12'h04C: begin
                    bus_rdata[31:0] = env_min_value[127:96];
                end
                12'h050: begin
                    bus_rdata[31:0] = env_max_value[31:0];
                end
                12'h054: begin
                    bus_rdata[31:0] = env_max_value[63:32];
                end
                12'h058: begin
                    bus_rdata[31:0] = env_max_value[95:64];
                end
                12'h05C: begin
                    bus_rdata[31:0] = env_max_value[127:96];
                end
                12'h0C0: begin
                    bus_rdata[23:0] = in_cond_offset[23:0];
                    bus_rdata[28:24] = in_cond_shift[4:0];
                    bus_rdata[31:31] = in_cond_signed[0:0];
                end
                12'h0C4: begin
                    bus_rdata[23:0] = in_cond_offset[47:24];
                    bus_rdata[28:24] = in_cond_shift[9:5];
                    bus_rdata[31:31] = in_cond_signed[1:1];
                end
                12'h0C8: begin
                    bus_rdata[23:0] = in_cond_offset[71:48];
                    bus_rdata[28:24] = in_cond_shift[14:10];
                    bus_rdata[31:31] = in_cond_signed[2:2];
                end
                12'h0CC: begin
                    bus_rdata[23:0] = in_cond_offset[95:72];
                    bus_rdata[28:24] = in_cond_shift[19:15];
                    bus_rdata[31:31] = in_cond_signed[3:3];
                end
                12'h100: begin
                    bus_rdata[31:0] = l_waddr_addr[31:0];
                end
                12'h110: begin
                    bus_rdata[31:0] = l_waddr_addr[63:32];
                end
                12'h120: begin
                    bus_rdata[31:0] = l_waddr_addr[95:64];
                end
                12'h130: begin
                    bus_rdata[31:0] = l_waddr_addr[127:96];
                end
                12'h104: begin
                    bus_rdata[8:0] = l_shape_k[8:0];
                    bus_rdata[24:16] = l_shape_n[8:0];
                end
                12'h114: begin
                    bus_rdata[8:0] = l_shape_k[17:9];
                    bus_rdata[24:16] = l_shape_n[17:9];
                end
                12'h124: begin
                    bus_rdata[8:0] = l_shape_k[26:18];
                    bus_rdata[24:16] = l_shape_n[26:18];
                end
                12'h134: begin
                    bus_rdata[8:0] = l_shape_k[35:27];
                    bus_rdata[24:16] = l_shape_n[35:27];
                end
                12'h108: begin
                    bus_rdata[1:0] = l_cfg_prec[1:0];
                    bus_rdata[12:8] = l_cfg_shift[4:0];
                    bus_rdata[16:16] = l_cfg_relu[0:0];
                    bus_rdata[17:17] = l_cfg_bias[0:0];
                end
                12'h118: begin
                    bus_rdata[1:0] = l_cfg_prec[3:2];
                    bus_rdata[12:8] = l_cfg_shift[9:5];
                    bus_rdata[16:16] = l_cfg_relu[1:1];
                    bus_rdata[17:17] = l_cfg_bias[1:1];
                end
                12'h128: begin
                    bus_rdata[1:0] = l_cfg_prec[5:4];
                    bus_rdata[12:8] = l_cfg_shift[14:10];
                    bus_rdata[16:16] = l_cfg_relu[2:2];
                    bus_rdata[17:17] = l_cfg_bias[2:2];
                end
                12'h138: begin
                    bus_rdata[1:0] = l_cfg_prec[7:6];
                    bus_rdata[12:8] = l_cfg_shift[19:15];
                    bus_rdata[16:16] = l_cfg_relu[3:3];
                    bus_rdata[17:17] = l_cfg_bias[3:3];
                end
                default: ;
            endcase
        end
    end

    // Bus signals nothing in this zone reads, read here on purpose
    wire _unused = &{1'b0, paddr[31:12], paddr[1:0], fifo_in_level, fifo_in_rdata};

    // Wires of the children
    // children: bufa (mlacc_buf)
    wire         bufa_wr_en;      // in
    wire         bufa_wr_word;    // in
    wire [7:0]   bufa_wr_addr;    // in
    wire [31:0]  bufa_wr_data;    // in
    wire [3:0]   bufa_rd_chunk;   // in
    wire [127:0] bufa_rd_data;    // out

    // children: bufb (mlacc_buf)
    wire         bufb_wr_en;      // in
    wire         bufb_wr_word;    // in
    wire [5:0]   bufb_wr_addr;    // in
    wire [31:0]  bufb_wr_data;    // in
    wire [1:0]   bufb_rd_chunk;   // in
    wire [127:0] bufb_rd_data;    // out

    // children: dp (mlacc_dp)
    wire         dp_in_valid;     // in
    wire [31:0]  dp_in_w;         // in
    wire [127:0] dp_in_act;       // in
    wire         dp_in_plane;     // in
    wire         dp_in_hi;        // in
    wire         dp_in_neg;       // in
    wire         dp_in_first;     // in
    wire         dp_in_dbl;       // in
    wire         dp_in_last;      // in
    wire [4:0]   dp_rq_shift;     // in
    wire         dp_rq_relu;      // in
    wire [31:0]  dp_in_bias;      // in
    wire         dp_row_valid;    // out
    wire [31:0]  dp_row_sum;      // out
    wire [7:0]   dp_row_q;        // out

    // children: envc (mlacc_env)
    wire [127:0] envc_x;          // in
    wire [127:0] envc_env_min;    // in
    wire [127:0] envc_env_max;    // in
    wire [7:0]   envc_margin;     // in
    wire [15:0]  envc_flags;      // out
    wire [4:0]   envc_count;      // out
    wire [127:0] envc_new_min;    // out
    wire [127:0] envc_new_max;    // out

    // children: post (mlacc_post)
    wire         post_clear;      // in
    wire         post_row_valid;  // in
    wire [31:0]  post_row_sum;    // in
    wire [31:0]  post_thresh;     // in
    wire [7:0]   post_best_idx;   // out
    wire [31:0]  post_best_sum;   // out
    wire [31:0]  post_second_sum; // out
    wire [31:0]  post_margin;     // out
    wire [31:0]  post_first_sum;  // out
    wire [8:0]   post_rows;       // out
    wire [63:0]  post_mask;       // out

    // Instances of the children
    // children: bufa (mlacc_buf)
    mlacc_buf #(.BYTES(BUFA)) u_bufa (
        .clk(clk),
        .wr_en(bufa_wr_en),
        .wr_word(bufa_wr_word),
        .wr_addr(bufa_wr_addr),
        .wr_data(bufa_wr_data),
        .rd_chunk(bufa_rd_chunk),
        .rd_data(bufa_rd_data)
    );

    // children: bufb (mlacc_buf)
    mlacc_buf #(.BYTES(BUFB)) u_bufb (
        .clk(clk),
        .wr_en(bufb_wr_en),
        .wr_word(bufb_wr_word),
        .wr_addr(bufb_wr_addr),
        .wr_data(bufb_wr_data),
        .rd_chunk(bufb_rd_chunk),
        .rd_data(bufb_rd_data)
    );

    // children: dp (mlacc_dp)
    mlacc_dp u_dp (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(dp_in_valid),
        .in_w(dp_in_w),
        .in_act(dp_in_act),
        .in_plane(dp_in_plane),
        .in_hi(dp_in_hi),
        .in_neg(dp_in_neg),
        .in_first(dp_in_first),
        .in_dbl(dp_in_dbl),
        .in_last(dp_in_last),
        .rq_shift(dp_rq_shift),
        .rq_relu(dp_rq_relu),
        .in_bias(dp_in_bias),
        .row_valid(dp_row_valid),
        .row_sum(dp_row_sum),
        .row_q(dp_row_q)
    );

    // children: envc (mlacc_env)
    mlacc_env u_envc (
        .clk(clk),
        .x(envc_x),
        .env_min(envc_env_min),
        .env_max(envc_env_max),
        .margin(envc_margin),
        .flags(envc_flags),
        .count(envc_count),
        .new_min(envc_new_min),
        .new_max(envc_new_max)
    );

    // children: post (mlacc_post)
    mlacc_post u_post (
        .clk(clk),
        .rst_n(rst_n),
        .clear(post_clear),
        .row_valid(post_row_valid),
        .row_sum(post_row_sum),
        .thresh(post_thresh),
        .best_idx(post_best_idx),
        .best_sum(post_best_sum),
        .second_sum(post_second_sum),
        .margin(post_margin),
        .first_sum(post_first_sum),
        .rows(post_rows),
        .mask(post_mask)
    );

    // hw-proj: GENERATE END


    // ------------------------------------------------------------------------------------------------------------------------
    // Inputs (owner 2026-12-03, mailbox design)
    //  - bulk (SRC 0): IN_DATA / IN_SOW -> FIFO in ({SOW, PSTRB, word}) -> buffer A at the window's count (IN_STAT.BYTES).
    //    One buffer write a clock: a whole word when its 4 lanes are enabled, none of it taken yet, the address word aligned
    //    and 4 bytes fit; else one byte (the lowest lane left). Window size: L0_SHAPE.K (0 or above BUFA: BUFA). A write
    //    while the FIFO is full is dropped and sets STATUS.OVR; the bus is never stalled. IN_CFG.PACK 1 / 2 (req-ml-20):
    //    16- or 32-bit values, one a clock through the shared converter (FIFO_OFFSET / FIFO_COND) as one int8 byte; a
    //    value with a lane missing gives no input.
    //  - mailbox (SRC 1, S_LOAD): box 4+j = [31:24] TAG | [23:0] value -> int8 input j = clamp((value - OFFSET) >> SHIFT)
    //    (INj_COND), one box a clock through the shared converter (load_k 0..3), then inputs 4-15 cleared (load_k 4..6).
    // ------------------------------------------------------------------------------------------------------------------------
    localparam int AWA = $clog2(BUFA);

    // run control state
    localparam [1:0] S_IDLE = 2'd0,   // no run
                     S_LOAD = 2'd1,   // SRC 1: boxes 0-7 converted into inputs 0-7, inputs 8-15 cleared (10 clocks)
                     S_ENV  = 2'd2,   // the envelope over buffer A bytes 0-15 (one clock)
                     S_NET  = 2'd3;   // the network: the sequencer runs the layers (network engine below)
    reg  [1:0] state;
    reg  [3:0] load_k;                          // S_LOAD: 0-7 the box being converted, 8-9 the words cleared
    wire       busy     = (state != S_IDLE);
    wire       flush_wr = wen_ctrl & ctrl_flush;
    wire       run_end;                         // a run ends this clock (DONE or ERR): the window restarts

    // ---- bulk FIFO -> buffer A ----
    wire [8:0]  k0       = l_shape_k[8:0];
    wire [8:0]  win_size = (k0 == 9'd0 || k0 > 9'(BUFA)) ? 9'(BUFA) : k0;
    reg  [8:0]  wptr;                           // values of the window in buffer A
    reg  [3:0]  wdone;                          // lanes of the head entry already taken
    wire        q_push = (wen_in_data | wen_in_sow) & (pstrb != 4'h0);   // a write with no byte lane carries no value
    assign fifo_in_push   = q_push;
    assign fifo_in_wdata  = {wen_in_sow, pstrb, wen_in_sow ? in_sow_data : in_data_data};
    assign in_dreq        = !fifo_in_full;
    assign status_ovr_set = q_push & fifo_in_full;
    wire        q_sow    = fifo_in_rdata[36];
    wire [3:0]  q_strb   = fifo_in_rdata[35:32];
    wire [31:0] q_data   = fifo_in_rdata[31:0];
    wire [3:0]  q_left   = q_strb & ~wdone;
    // IN_CFG.PACK 1 / 2 (req-ml-20): one value a clock; PACK 3 (reserved) acts as 2
    wire        pk_wide  = (in_cfg_pack != 2'd0);
    wire        pk_16    = (in_cfg_pack == 2'd1);
    wire        h0_ok    = (q_strb[1:0] == 2'b11) && !wdone[0];      // 16-bit half 0 there, not taken yet
    wire        h1_ok    = (q_strb[3:2] == 2'b11);                   // 16-bit half 1 there (taken last)
    wire        w_has    = pk_16 ? (h0_ok || h1_ok) : (q_strb == 4'hF); // the entry gives a value this clock
    wire        w_half   = !h0_ok;                                   // 16-bit: the half converted this clock
    wire        w_last   = !pk_16 || !(h0_ok && h1_ok);              // no value of the entry is left after this clock

    // ---- the int8 converter, shared: a box in S_LOAD (24-bit, INj_COND), else a bulk value (FIFO_OFFSET / FIFO_COND).
    //      int8 = clamp((value - OFFSET) >>> SHIFT, -128, 127), value and offset signed or unsigned. ----
    wire               cv_box  = (state == S_LOAD);
    wire [31:0]        bx      = mb_words[32 * load_k[1:0] +: 32];
    wire [23:0]        bx_off  = in_cond_offset[24 * load_k[1:0] +: 24];
    wire [15:0]        fv16    = q_data[16 * w_half +: 16];
    wire               cv_sgn  = cv_box ? in_cond_signed[load_k[1:0]] : fifo_cond_signed;
    wire [4:0]         cv_sh   = cv_box ? in_cond_shift[5 * load_k[1:0] +: 5] : fifo_cond_shift;
    wire signed [33:0] cv_v    = cv_box ? (cv_sgn ? {{10{bx[23]}}, bx[23:0]} : {10'd0, bx[23:0]})
                               : pk_16  ? (cv_sgn ? {{18{fv16[15]}}, fv16} : {18'd0, fv16})
                               :          (cv_sgn ? {{2{q_data[31]}}, q_data} : {2'd0, q_data});
    wire signed [33:0] cv_o    = cv_box ? (cv_sgn ? {{10{bx_off[23]}}, bx_off} : {10'd0, bx_off})
                               :          (cv_sgn ? {{2{fifo_offset_offset[31]}}, fifo_offset_offset} : {2'd0, fifo_offset_offset});
    wire signed [33:0] cv_d    = cv_v - cv_o;
    wire signed [33:0] cv_s    = cv_d >>> cv_sh;
    wire [7:0]         cv_in8  = (cv_s > 34'sd127) ? 8'h7F : (cv_s < -34'sd128) ? 8'h80 : cv_s[7:0];
    wire [8:0]  eptr     = (q_sow && wdone == 4'h0) ? 9'd0 : wptr;    // a SOW entry restarts the window
    wire        win_full = (wptr >= win_size);
    wire        fill     = !fifo_in_empty && (eptr < win_size) && !busy && !in_cfg_src && !flush_wr;
    wire        f_word   = !pk_wide && (wdone == 4'h0) && (q_strb == 4'hF) && (eptr[1:0] == 2'd0) && ({1'b0, eptr} + 10'd4 <= {1'b0, win_size});
    wire [1:0]  f_lane   = q_left[0] ? 2'd0 : q_left[1] ? 2'd1 : q_left[2] ? 2'd2 : 2'd3;
    wire        f_lastl  = ((q_left & ~(4'h1 << f_lane)) == 4'h0);
    assign fifo_in_pop = fill && (pk_wide ? w_last : (f_word || f_lastl));

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wptr <= 9'd0; wdone <= 4'h0;
        end else if (flush_wr) begin
            wptr <= 9'd0; wdone <= 4'h0;
        end else begin
            if (fill && pk_wide) begin
                wptr  <= w_has ? eptr + 9'd1 : eptr;    // a value-less entry still restarts the window (SOW)
                wdone <= (pk_16 && !w_last) ? 4'h1 : 4'h0;
            end else if (fill) begin
                if (f_word) begin
                    wptr <= eptr + 9'd4;
                end else begin
                    wptr  <= eptr + 9'd1;
                    wdone <= f_lastl ? 4'h0 : (wdone | (4'h1 << f_lane));
                end
            end
            if (run_end) wptr <= 9'd0;                // the run took the window (no fill while BUSY)
        end
    end

    // ---- mailbox box -> int8 input (input load_k from box 4 + load_k, through the shared converter above) ----
    wire [7:0]         bx_in   = cv_in8;
    wire               ld_box  = (state == S_LOAD) && (load_k < 4'd4);   // load_k 0..3: a byte (inputs 0-3); 4..6: a cleared word (inputs 4-15)

    // buffer A: written by the bulk FIFO (SRC 0), the mailbox load (S_LOAD) or the results of L1 / L3 (S_NET); read at
    // chunk 0 by the envelope, at the sequencer's chunk while L0 / L2 run, else at OUT_DATA's word
    wire        net_wr_a, net_wr_b, net_word;     // network results (defined with the engine)
    wire [8:0]  net_out;
    wire [31:0] net_data;
    assign bufa_wr_en    = (fill && (!pk_wide || w_has)) | (state == S_LOAD) | net_wr_a;
    assign bufa_wr_word  = (state == S_LOAD) ? !ld_box : net_wr_a ? net_word : f_word;
    assign bufa_wr_addr  = (state == S_LOAD) ? (ld_box ? AWA'(load_k[1:0]) : AWA'({load_k[2:0] - 3'd3, 2'b00}))
                         : net_wr_a ? (net_word ? AWA'({net_out, 2'b00}) : AWA'(net_out))
                         : AWA'(eptr);
    assign bufa_wr_data  = (state == S_LOAD) ? (ld_box ? {24'd0, bx_in} : 32'h0000_0000)
                         : net_wr_a ? net_data
                         : f_word ? q_data : pk_wide ? {24'd0, cv_in8} : {24'd0, q_data[8 * f_lane +: 8]};
    localparam int CWA = $clog2(BUFA / 16);
    localparam int CWB = $clog2(BUFB / 16);
    wire        net_rd_a, net_rd_b;               // the sequencer reads its source buffer
    wire [4:0]  net_chunk;
    assign bufa_rd_chunk = (state == S_ENV) ? '0 : net_rd_a ? CWA'(net_chunk) : out_idx_idx[CWA+1:2];

    // ---- box requests (IN_CFG.ANY / WMASK) ----
    // bit j of pend / wm / mb_written: box 4+j (the ML window, adr psm-mailbox-v2)
    reg  [3:0] pend;                            // ANY: one request per box; ALL: the WMASK boxes written
    reg  [1:0] rr_box;                          // ANY: the window box after the last one served
    wire [3:0] wm      = in_cfg_wmask;
    reg  [1:0] pick, low_wm;
    reg        pick_ok;
    integer    bi;
    always @(*) begin
        pick = 2'd0; pick_ok = 1'b0; low_wm = 2'd0;
        for (bi = 3; bi >= 0; bi = bi - 1)
            if (wm[bi]) low_wm = bi[1:0];
        for (bi = 0; bi < 4; bi = bi + 1)
            if (!pick_ok && pend[rr_box + bi[1:0]]) begin pick_ok = 1'b1; pick = rr_box + bi[1:0]; end
    end
    wire       any_trig = in_cfg_any && pick_ok;
    wire       all_trig = !in_cfg_any && (wm != 4'h0) && ((pend & wm) == wm);
    wire [1:0] req_j    = in_cfg_any ? pick : low_wm;   // the requesting box is 4 + req_j

    // ------------------------------------------------------------------------------------------------------------------------
    // Run control: START / RUN_NOW / AUTO, EN aborts
    // ------------------------------------------------------------------------------------------------------------------------
    wire start_sw  = wen_ctrl & ctrl_start;
    wire run_now   = wen_ctrl & ctrl_run_now & ctrl_en;
    wire auto_trig = in_cfg_auto && (in_cfg_src ? (any_trig || all_trig) : win_full);
    wire start     = run_now | (ctrl_en & !busy & (start_sw | auto_trig));
    wire box_start = !run_now && ctrl_en && !busy && !start_sw && in_cfg_auto && in_cfg_src && (any_trig || all_trig);

    // the envelope (S_ENV)
    wire       env_detect = env_mode[1];
    wire       env_learn  = env_mode[0];
    wire [4:0] env_kk     = (env_k == 5'd0) ? 5'd1 : env_k;
    wire       env_hit    = env_detect && (envc_count >= env_kk);
    wire       skip_net   = (nlayers_count == 3'd0) || (env_gate && env_detect && !env_hit);

    assign envc_x       = bufa_rd_data;
    assign envc_env_min = env_min_value;
    assign envc_env_max = env_max_value;
    assign envc_margin  = env_margin;

    // the end of a run, decided in its last clock (the set wires land on the same edge as state <= S_IDLE)
    wire       net_done, net_err;                          // the network engine (below)
    wire [2:0] net_cause;
    wire end_done = run_now ? 1'b0 : (ctrl_en && ((state == S_ENV && skip_net) || (state == S_NET && net_done)));
    wire end_err  = run_now ? 1'b0 : (ctrl_en && state == S_NET && net_err);
    assign status_done_set = end_done;
    assign status_err_set  = end_err;
    assign status_hit_set  = !run_now && ctrl_en && (state == S_ENV) && env_hit;

    // learn and CLEAR load the envelope registers (the hardware wins over a write of the same clock)
    wire env_learn_now = !run_now && ctrl_en && (state == S_ENV) && env_learn;
    wire env_clear_now = wen_env & env_clear & !busy;
    assign env_min_value_load      = {4{env_learn_now | env_clear_now}};
    assign env_max_value_load      = {4{env_learn_now | env_clear_now}};
    assign env_min_value_load_next = env_clear_now ? {16{8'h7F}} : envc_new_min;
    assign env_max_value_load_next = env_clear_now ? {16{8'h80}} : envc_new_max;

    reg  [15:0] flags_q;
    reg  [4:0]  count_q;
    reg  [2:0]  cause_q;
    reg         done_evt_q;
    reg         hit_q;                                       // the run's envelope hit, latched in S_ENV
    reg  [7:0]  tag_q;                                       // the run's TAG, REQ and BOXREQ, taken at its start
    reg  [2:0]  req_q;
    reg         boxreq_q;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= S_IDLE;
            load_k     <= 4'd0;
            pend       <= 4'h0;
            rr_box     <= 2'd0;
            tag_q      <= 8'h00;
            req_q      <= 3'd0;
            boxreq_q   <= 1'b0;
            flags_q    <= 16'h0;
            count_q    <= 5'd0;
            cause_q    <= 3'd0;
            done_evt_q <= 1'b0;
        end else begin
            done_evt_q <= end_done;

            // box requests: a write of a WMASK box is pending until a run serves it (a write in the clock of the
            // start counts for the next one)
            if (flush_wr)
                pend <= 4'h0;
            else if (box_start)
                pend <= (in_cfg_any ? (pend & ~(4'h1 << pick)) : 4'h0) | (mb_written & wm);
            else
                pend <= pend | (mb_written & wm);
            if (box_start && in_cfg_any) rr_box <= pick + 2'd1;
            if (start) begin
                boxreq_q <= box_start;
                req_q    <= box_start ? {1'b1, req_j} : 3'd0;                 // the box number, 4-7
                tag_q    <= box_start ? mb_words[32 * req_j + 24 +: 8] : 8'h00;
            end

            // the run
            if (start) begin
                state  <= in_cfg_src ? S_LOAD : S_ENV;
                load_k <= 4'd0;
            end else if (!ctrl_en) begin
                state  <= S_IDLE;                        // EN 0 aborts: no DONE, no ERR
            end else begin
                case (state)
                    S_LOAD: begin
                        load_k <= load_k + 4'd1;
                        if (load_k == 4'd6) state <= S_ENV;
                    end
                    S_ENV: begin
                        flags_q <= env_detect ? envc_flags : 16'h0;
                        count_q <= env_detect ? envc_count : 5'd0;
                        state   <= skip_net ? S_IDLE : S_NET;
                    end
                    S_NET: begin
                        if (net_err) begin
                            cause_q <= net_cause;
                            state   <= S_IDLE;
                        end else if (net_done) begin
                            state   <= S_IDLE;
                        end
                    end
                    default: ;
                endcase
            end
        end
    end

    assign status_busy     = busy;
    assign status_window   = win_full && !busy && !in_cfg_src;
    assign cause_code      = cause_q;
    assign done_evt        = done_evt_q;
    assign run_end         = end_done | end_err;
    assign in_stat_bytes   = wptr;
    assign in_stat_level   = fifo_in_level;
    assign in_stat_pend    = pend;
    assign env_flags_flags = flags_q;
    assign env_flags_count = count_q;

    // ------------------------------------------------------------------------------------------------------------------------
    // Decision (owner 2026-12-03: full output vector, top-2 margin, act on change)
    // ------------------------------------------------------------------------------------------------------------------------
    // mlacc_post watches the last layer's rows (the engine clears it before them); a DONE run in S_NET ran the network
    wire   net_ran        = (state == S_NET);

    // DECIDE.MODE: 0 argmax, 1 output 0 against THRESH, 2 multi-label (MASK), 3 reserved (as 0)
    wire        m_thr     = (decide_mode == 2'd1);
    wire        m_multi   = (decide_mode == 2'd2);
    wire        thr_hit   = $signed(post_first_sum) > $signed(thresh_value);
    reg  [7:0]  mask_cnt;
    integer     mi;
    always @(*) begin
        mask_cnt = 8'd0;
        for (mi = 0; mi < 64; mi = mi + 1)
            mask_cnt = mask_cnt + {7'd0, post_mask[mi]};
    end
    wire [7:0]  cls_new   = !net_ran ? 8'h00 : m_thr ? {7'd0, thr_hit} : m_multi ? mask_cnt : post_best_idx;
    wire [31:0] score_new = !net_ran ? 32'h0 : m_thr ? post_first_sum : post_best_sum;
    wire [31:0] marg_new  = !net_ran ? 32'h0 : post_margin;
    wire        conf_new  = net_ran && !m_thr && !m_multi && (post_margin >= conf_min);
    wire [63:0] mask_new  = (net_ran && m_multi) ? post_mask : 64'h0;
    wire        hit_new   = (state == S_ENV) ? env_hit : hit_q;
    wire [73:0] dec_new   = {mask_new, cls_new, conf_new, hit_new};
    reg  [73:0] dec_prev;
    reg         dec_have;   // req-ml-14: a decision is recorded (set by the first DONE run, cleared only by reset; FLUSH keeps it)
    wire        chg       = end_done && dec_have && (dec_new != dec_prev);

    reg  [7:0]  class_q;
    reg  [31:0] score_q, margin_q;
    reg  [63:0] mask_q;
    reg         conf_q, chg_evt_q;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            class_q <= 8'h00; score_q <= 32'h0; margin_q <= 32'h0; conf_q <= 1'b0; mask_q <= 64'h0; dec_prev <= 74'd0; dec_have <= 1'b0;
            chg_evt_q <= 1'b0;
        end else begin
            chg_evt_q <= chg;
            if (end_done) begin
                class_q <= cls_new; score_q <= score_new; margin_q <= marg_new; conf_q <= conf_new; mask_q <= mask_new;
                dec_prev <= dec_new; dec_have <= 1'b1;
            end
        end
    end
    assign status_chg_set = chg;
    assign chg_evt        = chg_evt_q;
    assign result_class   = class_q;
    assign result_conf    = conf_q;
    assign score_value    = score_q;
    assign margin_value   = margin_q;
    assign mask0_bits     = mask_q[31:0];
    assign mask1_bits     = mask_q[63:32];

    // ------------------------------------------------------------------------------------------------------------------------
    // Result word (owner 2026-12-03): at every run end (DONE or ERR) for the bus (RESWORD) and, per RES_CFG.WHEN, for the
    // PSMs (res_wr / res_word into box RES_CFG.WORD): {TAG, SRC_HIT, CLASS, REQ, HIT, CONF, CHG, ERR, BOXREQ}
    // ------------------------------------------------------------------------------------------------------------------------
    wire        run_hit   = (state == S_ENV) ? env_hit : hit_q;
    wire [15:0] run_flags = (state == S_ENV) ? (env_detect ? envc_flags : 16'h0) : flags_q;
    // SRC_HIT bit i: input i (box i with SRC 1) flagged by the envelope, or MASK bit i in DECIDE.MODE 2
    wire [7:0]  src_hit_new = run_flags[7:0] | ((net_ran && m_multi) ? post_mask[7:0] : 8'h00);
    reg  [31:0] runs_q;
    reg  [31:0] resword_q;
    reg         res_wr_q, trip_q;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hit_q <= 1'b0; runs_q <= 32'h0; resword_q <= 32'h0; res_wr_q <= 1'b0; trip_q <= 1'b0;
        end else begin
            trip_q   <= run_end && ((trip_cfg_hit_en && run_hit) || ((src_hit_new & trip_cfg_src_mask) != 8'h00));
            res_wr_q <= run_end && (res_cfg_when == 2'd1 || (res_cfg_when == 2'd2 && (run_hit || src_hit_new != 8'h00))
                                     || (res_cfg_when == 2'd3 && chg));
            if (state == S_ENV) hit_q <= env_hit;
            if (flush_wr) runs_q <= 32'h0;
            else if (run_end) runs_q <= runs_q + 32'd1;
            if (run_end)
                resword_q <= {tag_q, src_hit_new, cls_new, req_q, run_hit, conf_new, chg, end_err, boxreq_q};
        end
    end
    assign res_wr          = res_wr_q;
    assign res_word        = resword_q;
    // RES_CFG.PAIR: a run that served a request of box 4+j answers in box j (resword_q holds that run: BOXREQ, REQ)
    assign res_idx         = (res_cfg_pair && resword_q[0]) ? {1'b0, resword_q[6:5]} : res_cfg_word;
    assign trip_req        = trip_q;
    assign status_rerr_set = res_err;
    assign resword_boxreq  = resword_q[0];
    assign resword_err     = resword_q[1];
    assign resword_chg     = resword_q[2];
    assign resword_conf    = resword_q[3];
    assign resword_hit     = resword_q[4];
    assign resword_req     = resword_q[7:5];
    assign resword_class   = resword_q[15:8];
    assign resword_src_hit = resword_q[23:16];
    assign resword_tag     = resword_q[31:24];
    assign runs_count      = runs_q;

    // OUT_DATA: word OUT_IDX of the buffer the last layer writes (L0 / L2: B, L1 / L3: A)
    wire [2:0]   last_layer = nlayers_count - 3'd1;
    wire [127:0] out_chunk  = last_layer[0] ? bufa_rd_data : bufb_rd_data;
    wire [31:0]  out_word   = out_chunk[32 * out_idx_idx[1:0] +: 32];
    wire         out_past   = last_layer[0] ? (out_idx_idx >= 8'(BUFA / 4)) : (out_idx_idx >= 8'(BUFB / 4));
    assign out_data_value   = (nlayers_count == 3'd0 || out_past) ? 32'h0 : out_word;

    // The interrupt: a set status bit with its enable.
    assign mlacc_irq = (status_done & inte_done) | (status_err & inte_err) | (status_ovr & inte_ovr) | (status_hit & inte_hit)
                     | (status_chg & inte_chg);

    // ------------------------------------------------------------------------------------------------------------------------
    // Network engine (2026-12-03): the weight fetcher and the sequencer, in S_NET.
    // Per layer (L0 .. L(NLAYERS-1)): check the descriptor (CAUSE 2 if bad), point the fetcher at Ln_WADDR for N rows of
    // words, then per row take the bias word (CFG.BIAS) and run the row's chunks through mlacc_dp: ternary one word per
    // chunk; int4 / int8 plane-major (sign plane first), the low then the high 16 bits of each word. L0 / L2 read buffer
    // A and write buffer B, L1 / L3 the other way. A hidden layer writes each row's requantised int8 at byte n of its
    // destination; the last layer writes each row's int32 sum at word n (the output vector, OUT_DATA) and feeds mlacc_post.
    // The next layer starts when every row of this one has come out of the datapath.
    // ------------------------------------------------------------------------------------------------------------------------
    localparam [1:0] N_START = 2'd0, N_RUN = 2'd1, N_DRAIN = 2'd2;
    localparam int   FD = 4;                     // prefetch FIFO words
    localparam int   AWB = $clog2(BUFB);
    wire        in_net = (state == S_NET);
    reg  [1:0]  nst;                             // engine step
    reg  [1:0]  lyr;                             // the layer being run
    wire [2:0]  nl       = nlayers_count;
    wire        lyr_last = ({1'b0, lyr} == nl - 3'd1);

    // the layer's descriptor
    wire [31:0] d_waddr = l_waddr_addr[32 * lyr +: 32];
    wire [8:0]  d_k     = l_shape_k[9 * lyr +: 9];
    wire [8:0]  d_n     = l_shape_n[9 * lyr +: 9];
    wire [1:0]  d_prec  = l_cfg_prec[2 * lyr +: 2];
    wire [4:0]  d_shift = l_cfg_shift[5 * lyr +: 5];
    wire        d_relu  = l_cfg_relu[lyr];
    wire        d_bias  = l_cfg_bias[lyr];
    wire        src_a   = !lyr[0];
    wire [9:0]  src_sz  = src_a ? 10'(BUFA) : 10'(BUFB);
    wire [9:0]  dst_sz  = src_a ? 10'(BUFB) : 10'(BUFA);
    wire [4:0]  d_k16   = d_k[8:4];                                       // chunks per row
    wire        d_tern  = (d_prec == 2'd0);
    wire [3:0]  d_bits  = (d_prec == 2'd2) ? 4'd8 : 4'd4;                 // planes of int8 / int4
    wire [6:0]  d_pw    = (d_prec == 2'd2) ? {d_k16, 2'b00} : {1'b0, d_k16, 1'b0};   // plane words per row: bits * K / 32
    wire [6:0]  d_rw    = {6'd0, d_bias} + (d_tern ? {2'd0, d_k16} : d_pw);          // words per row
    wire [15:0] d_words = {7'd0, d_n} * {9'd0, d_rw};
    wire        d_bad   = (nl > 3'd4) || (d_waddr[1:0] != 2'b00) || (d_k == 9'd0) || (d_k[3:0] != 4'd0) || (d_n == 9'd0) || (d_prec == 2'd3)
                       || ({1'b0, d_k} > src_sz)
                       || (lyr_last ? ({d_n, 2'b00} > {1'b0, dst_sz}) : ({1'b0, d_n} > dst_sz));

    // ---- weight fetcher: AHB-Lite reads, NONSEQ one after another, into a FIFO of FD words -------------------------------
    reg  [31:0] fq [0:FD-1];
    reg  [1:0]  fq_rd, fq_wr;
    reg  [2:0]  fq_lvl;
    reg         f_en;           // the fetcher serves the current layer of this run
    reg  [15:0] f_left;         // words still to read
    reg  [31:0] f_addr;
    reg         d_pend;         // a read is in its data phase
    reg         a_hold;         // an address phase was driven while HREADY was low: it must stay
    reg         f_err;          // a read was answered ERROR
    reg         e_first;        // the last clock was the first cycle of an ERROR response (HRESP 1, HREADY 0)
    wire        bus_err  = d_pend && m_hresp;
    wire        bus_idle = !d_pend && !a_hold;
    wire        f_space  = ({1'b0, fq_lvl} + {3'd0, d_pend}) < 4'(FD);
    // a held address phase stays through the first ERROR cycle and is withdrawn (IDLE) only in the second, the one
    // AHB-Lite allows (BUG-0286: it followed the live HRESP and dropped in the first)
    wire        f_issue  = (a_hold && !e_first) || (f_en && in_net && f_left != 16'd0 && f_space && !bus_err && !f_err);
    wire        f_push   = m_hready && d_pend && !m_hresp && f_en && in_net;
    wire        seq_pop;
    wire [31:0] fq_head  = fq[fq_rd];
    wire        fq_have  = (fq_lvl != 3'd0);
    assign m_htrans = f_issue ? 2'b10 : 2'b00;      // NONSEQ / IDLE
    assign m_haddr  = f_addr;
    assign m_hwrite = 1'b0;                         // read-only by design
    assign m_hsize  = 3'b010;                       // words
    assign m_hwdata = 32'h0000_0000;

    // ---- sequencer --------------------------------------------------------------------------------------------------------
    reg  [8:0]  r_cnt;          // rows started
    reg  [8:0]  out_n;          // rows out of the datapath
    reg  [4:0]  c_cnt;          // chunk of the row (of the plane)
    reg  [3:0]  p_cnt;          // plane, 0 = the sign plane
    reg         half;           // bit planes: 0 the low 16 bits of the word, 1 the high
    reg         bias_ok;        // the row's bias word is taken
    reg  [31:0] bias_q;
    wire        start_ok  = in_net && nst == N_START && bus_idle;   // a layer may start this clock
    wire        need_bias = d_bias && !bias_ok;
    wire        last_c    = (c_cnt == d_k16 - 5'd1);
    wire        last_p    = d_tern || (p_cnt == d_bits - 4'd1);
    wire        take      = in_net && nst == N_RUN && fq_have;
    wire        dp_go     = take && !need_bias;
    assign seq_pop = take && (need_bias || d_tern || half);

    assign dp_in_valid = dp_go;
    assign dp_in_w     = fq_head;
    assign dp_in_act   = src_a ? bufa_rd_data : bufb_rd_data;
    assign dp_in_plane = !d_tern;
    assign dp_in_hi    = half;
    assign dp_in_neg   = !d_tern && p_cnt == 4'd0;
    assign dp_in_first = (p_cnt == 4'd0) && (c_cnt == 5'd0);
    assign dp_in_dbl   = !d_tern && p_cnt != 4'd0 && c_cnt == 5'd0;
    assign dp_in_last  = last_c && last_p;
    assign dp_rq_shift = d_shift;
    assign dp_rq_relu  = d_relu;
    assign dp_in_bias  = d_bias ? bias_q : 32'h0;

    assign net_rd_a  = in_net && src_a;
    assign net_rd_b  = in_net && !src_a;
    assign net_chunk = c_cnt;
    wire   res       = in_net && dp_row_valid;
    assign net_wr_a  = res && !src_a;               // L1 / L3 write A
    assign net_wr_b  = res && src_a;                // L0 / L2 write B
    assign net_word  = lyr_last;                    // the last layer stores int32 sums, the others int8
    assign net_out   = out_n;
    assign net_data  = lyr_last ? dp_row_sum : {24'd0, dp_row_q};

    assign post_clear     = start_ok && !d_bad && lyr_last;
    assign post_row_valid = res && lyr_last;
    assign post_row_sum   = dp_row_sum;
    assign post_thresh    = thresh_value;

    assign net_done  = in_net && nst == N_DRAIN && out_n == d_n && lyr_last;
    assign net_err   = in_net && (f_err || (start_ok && d_bad));
    assign net_cause = f_err ? 3'd1 : 3'd2;

    integer fi;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            nst <= N_START; lyr <= 2'd0; f_en <= 1'b0; f_left <= 16'd0; f_addr <= 32'h0; d_pend <= 1'b0;
            a_hold <= 1'b0; f_err <= 1'b0; e_first <= 1'b0; fq_rd <= 2'd0; fq_wr <= 2'd0; fq_lvl <= 3'd0;
            r_cnt <= 9'd0; out_n <= 9'd0; c_cnt <= 5'd0; p_cnt <= 4'd0; half <= 1'b0; bias_ok <= 1'b0; bias_q <= 32'h0;
            for (fi = 0; fi < FD; fi = fi + 1) fq[fi] <= 32'h0;
        end else begin
            // the bus (whatever the engine does: an accepted transfer always completes)
            if (m_hready) begin
                d_pend <= f_issue;
                a_hold <= 1'b0;
                if (f_issue) begin
                    f_addr <= f_addr + 32'd4;
                    if (f_left != 16'd0) f_left <= f_left - 16'd1;
                end
            end else begin
                a_hold <= f_issue;
            end
            e_first <= bus_err && !m_hready;
            if (bus_err && f_en && in_net) f_err <= 1'b1;

            // the FIFO
            if (f_push) begin
                fq[fq_wr] <= m_hrdata;
                fq_wr     <= fq_wr + 2'd1;
            end
            if (seq_pop) fq_rd <= fq_rd + 2'd1;
            fq_lvl <= fq_lvl + {2'd0, f_push} - {2'd0, seq_pop};

            if (!in_net) begin
                // no run in the network (or it was aborted): the engine waits at L0
                nst <= N_START; lyr <= 2'd0; f_en <= 1'b0; f_err <= 1'b0; f_left <= 16'd0;
                fq_rd <= 2'd0; fq_wr <= 2'd0; fq_lvl <= 3'd0;
            end else begin
                if (res) out_n <= out_n + 9'd1;
                case (nst)
                    N_START: if (start_ok && !d_bad) begin
                        f_en <= 1'b1; f_addr <= d_waddr; f_left <= d_words;
                        fq_rd <= 2'd0; fq_wr <= 2'd0; fq_lvl <= 3'd0;
                        r_cnt <= 9'd0; out_n <= 9'd0; c_cnt <= 5'd0; p_cnt <= 4'd0; half <= 1'b0; bias_ok <= 1'b0;
                        nst <= N_RUN;
                    end
                    N_RUN: if (take) begin
                        if (need_bias) begin
                            bias_q  <= fq_head;
                            bias_ok <= 1'b1;
                        end else begin
                            half <= d_tern ? 1'b0 : !half;
                            if (!last_c) begin
                                c_cnt <= c_cnt + 5'd1;
                            end else begin
                                c_cnt <= 5'd0;
                                if (!last_p) begin
                                    p_cnt <= p_cnt + 4'd1;
                                end else begin
                                    p_cnt   <= 4'd0;
                                    bias_ok <= 1'b0;
                                    r_cnt   <= r_cnt + 9'd1;
                                    if (r_cnt == d_n - 9'd1) nst <= N_DRAIN;
                                end
                            end
                        end
                    end
                    N_DRAIN: if (out_n == d_n && !lyr_last) begin
                        lyr  <= lyr + 2'd1;
                        f_en <= 1'b0;
                        nst  <= N_START;
                    end
                    default: nst <= N_START;
                endcase
            end
        end
    end

    // buffer B: written by the results of L0 / L2; read by the sequencer while L1 / L3 run, else at OUT_DATA's word
    assign bufb_wr_en    = net_wr_b;
    assign bufb_wr_word  = net_word;
    assign bufb_wr_addr  = net_word ? AWB'({net_out, 2'b00}) : AWB'(net_out);
    assign bufb_wr_data  = net_data;
    assign bufb_rd_chunk = net_rd_b ? CWB'(net_chunk) : out_idx_idx[CWB+1:2];

    wire _unused_engine = &{1'b0, post_rows, post_second_sum, last_layer[2:1], net_rd_a, net_chunk[4], bx[31:24], run_flags[15:8]};

endmodule
