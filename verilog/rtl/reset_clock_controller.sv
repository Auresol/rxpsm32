// hw-proj: GENERATE HEADER BEGIN
module reset_clock_controller #(
    parameter [4:0] DELAY_SYSTEM = 5'd16
) (
    // Port list: hw-proj rewrites it on every run from the YAML (edit the spec, not this list)
    // APB slave interface (APB4 byte strobes: psel per slave from the bridge; no pprot) bus interface
    input  wire clk,
    input  wire [31:0] paddr,
    input  wire psel,
    input  wire penable,
    input  wire pwrite,
    input  wire [31:0] pwdata,
    input  wire [3:0] pstrb,
    output wire [31:0] prdata,
    output wire pready,
    output wire pslverr,

    // Module ports
    input  wire clk_pin,
    input  wire tck_pin,
    input  wire rosc,
    input  wire strap_clk,
    output wire clk_clk,
    output wire clk_tck,
    output wire [1:0] ready_clk,
    output wire [1:0] lost_clk,
    output wire [1:0] lost_now_clk,
    output wire range_clk,
    output wire [1:0] lost_evt,
    output wire tick_clk,
    output wire meas_done,
    output wire clkout,
    input  wire por_n,
    input  wire resetb,
    input  wire watchdog_req,
    input  wire ndmreset,
    input  wire hart_reset_req_0,
    input  wire hart_reset_req_1,
    input  wire dmihardreset_req,
    output wire rst_n_debug,
    output wire rst_n_debug_dmi,
    output wire rst_n_debug_tck,
    output wire rst_n_watchdog,
    output wire rst_n_system,
    output wire rst_n_xip,
    output wire rst_n_core0,
    output wire rst_n_core1,
    output wire done_system,
    output wire done_core0,
    output wire done_core1,
    output wire rst_n_psme0,
    output wire rst_n_psml0,
    output wire rst_n_psmshr0,
    output wire rst_n_uart0,
    output wire rst_n_spi0,
    output wire rst_n_timer0,
    output wire rst_n_dma0,
    output wire rst_n_adc0,
    output wire rst_n_mlacc0,
    output wire rst_n_uart1,
    output wire rst_n_spi1,
    output wire rst_n_i2c0,
    output wire fence_req_core0,
    input  wire fence_ack_core0,
    output wire rst_n_core0_fence,
    output wire fence_req_core1,
    input  wire fence_ack_core1,
    output wire rst_n_core1_fence,
    output wire fence_req_dma0,
    input  wire fence_ack_dma0,
    output wire rst_n_dma0_fence,
    output wire fence_req_mlacc0,
    input  wire fence_ack_mlacc0,
    output wire rst_n_mlacc0_fence
);
// hw-proj: GENERATE HEADER END

    // hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    // Bus stage
    wire        bus_wr;       // write strobe, valid with bus_wdata
    wire        bus_rd;       // read strobe
    wire [11:0] bus_addr;     // register address of the data phase (the byte lane is 0)
    wire [31:0] bus_wdata;    // write data
    reg  [31:0] bus_rdata;    // read data, driven by the read mux
    wire        bus_miss;     // a transfer at an offset no register is at: answered ERROR
    wire        bus_refused;  // a write the zone refuses whole (ERROR; no strobe, no field changes, no stall): a verb, a narrow write, a gate then: error, an error line

    // Strobes: which register the bus writes or reads
    wire wen_reset;                          // write enable of RESET
    wire wen_reason;                         // write enable of REASON
    wire wen_chip_reset;                     // write enable of CHIP_RESET
    wire wen_clk_clk_ctrl;                   // write enable of CLK_CLK_CTRL
    wire wen_clk_clk_lost;                   // write enable of CLK_CLK_LOST
    wire wen_clk_clk_ready;                  // write enable of CLK_CLK_READY
    wire wen_clk_clk_range;                  // write enable of CLK_CLK_RANGE
    wire wen_clk_clk_range_lo_clk_pin_rosc;  // write enable of CLK_CLK_RANGE_LO_CLK_PIN_ROSC
    wire wen_clk_clk_range_hi_clk_pin_rosc;  // write enable of CLK_CLK_RANGE_HI_CLK_PIN_ROSC
    wire wen_clk_clk_div;                    // write enable of CLK_CLK_DIV
    wire wen_cycles_clk_pin;                 // write enable of CYCLES_CLK_PIN
    wire wen_cycles_rosc;                    // write enable of CYCLES_ROSC
    wire wen_clk_meas_ctrl;                  // write enable of CLK_MEAS_CTRL
    wire wen_clk_meas_n;                     // write enable of CLK_MEAS_N
    wire wen_clk_meas_status;                // write enable of CLK_MEAS_STATUS
    wire wen_clkout;                         // write enable of CLKOUT

    // Register field wires: read them in your logic, drive the ones marked
    wire        reset_psme0;                         // RESET.PSME0 [0:0] rw
    wire        reset_psme0_reset;                   // RESET.PSME0 [0:0] rw source reset: set, drive it in your logic
    wire        reset_psml0;                         // RESET.PSML0 [1:1] rw
    wire        reset_psml0_reset;                   // RESET.PSML0 [1:1] rw source reset: set, drive it in your logic
    wire        reset_psmshr0;                       // RESET.PSMSHR0 [2:2] rw
    wire        reset_psmshr0_reset;                 // RESET.PSMSHR0 [2:2] rw source reset: set, drive it in your logic
    wire        reset_uart0;                         // RESET.UART0 [3:3] rw
    wire        reset_uart0_reset;                   // RESET.UART0 [3:3] rw source reset: set, drive it in your logic
    wire        reset_spi0;                          // RESET.SPI0 [4:4] rw
    wire        reset_spi0_reset;                    // RESET.SPI0 [4:4] rw source reset: set, drive it in your logic
    wire        reset_timer0;                        // RESET.TIMER0 [5:5] rw
    wire        reset_timer0_reset;                  // RESET.TIMER0 [5:5] rw source reset: set, drive it in your logic
    wire        reset_dma0;                          // RESET.DMA0 [6:6] rw
    wire        reset_dma0_reset;                    // RESET.DMA0 [6:6] rw source reset: set, drive it in your logic
    wire        reset_core0;                         // RESET.CORE0 [7:7] rw
    wire        reset_core0_boot;                    // RESET.CORE0 [7:7] rw source boot: clear, drive it in your logic
    wire        reset_core0_reset;                   // RESET.CORE0 [7:7] rw source reset: clear, drive it in your logic
    wire        reset_core1;                         // RESET.CORE1 [8:8] rw
    wire        reset_core1_boot;                    // RESET.CORE1 [8:8] rw source boot: clear, drive it in your logic
    wire        reset_core1_reset;                   // RESET.CORE1 [8:8] rw source reset: clear, drive it in your logic
    wire        reset_adc0;                          // RESET.ADC0 [9:9] rw
    wire        reset_adc0_reset;                    // RESET.ADC0 [9:9] rw source reset: set, drive it in your logic
    wire        reset_xip;                           // RESET.XIP [10:10] rw
    wire        reset_xip_boot;                      // RESET.XIP [10:10] rw source boot: clear, drive it in your logic
    wire        reset_xip_reset;                     // RESET.XIP [10:10] rw source reset: clear, drive it in your logic
    wire        reset_mlacc0;                        // RESET.MLACC0 [11:11] rw
    wire        reset_mlacc0_reset;                  // RESET.MLACC0 [11:11] rw source reset: set, drive it in your logic
    wire        reset_uart1;                         // RESET.UART1 [12:12] rw
    wire        reset_uart1_reset;                   // RESET.UART1 [12:12] rw source reset: set, drive it in your logic
    wire        reset_spi1;                          // RESET.SPI1 [13:13] rw
    wire        reset_spi1_reset;                    // RESET.SPI1 [13:13] rw source reset: set, drive it in your logic
    wire        reset_i2c0;                          // RESET.I2C0 [14:14] rw
    wire        reset_i2c0_reset;                    // RESET.I2C0 [14:14] rw source reset: set, drive it in your logic
    wire        reset_done_psme0;                    // RESET_DONE.PSME0 [0:0] ro, drive it in your logic
    wire        reset_done_psml0;                    // RESET_DONE.PSML0 [1:1] ro, drive it in your logic
    wire        reset_done_psmshr0;                  // RESET_DONE.PSMSHR0 [2:2] ro, drive it in your logic
    wire        reset_done_uart0;                    // RESET_DONE.UART0 [3:3] ro, drive it in your logic
    wire        reset_done_spi0;                     // RESET_DONE.SPI0 [4:4] ro, drive it in your logic
    wire        reset_done_timer0;                   // RESET_DONE.TIMER0 [5:5] ro, drive it in your logic
    wire        reset_done_dma0;                     // RESET_DONE.DMA0 [6:6] ro, drive it in your logic
    wire        reset_done_core0;                    // RESET_DONE.CORE0 [7:7] ro, drive it in your logic
    wire        reset_done_core1;                    // RESET_DONE.CORE1 [8:8] ro, drive it in your logic
    wire        reset_done_adc0;                     // RESET_DONE.ADC0 [9:9] ro, drive it in your logic
    wire        reset_done_xip;                      // RESET_DONE.XIP [10:10] ro, drive it in your logic
    wire        reset_done_mlacc0;                   // RESET_DONE.MLACC0 [11:11] ro, drive it in your logic
    wire        reset_done_uart1;                    // RESET_DONE.UART1 [12:12] ro, drive it in your logic
    wire        reset_done_spi1;                     // RESET_DONE.SPI1 [13:13] ro, drive it in your logic
    wire        reset_done_i2c0;                     // RESET_DONE.I2C0 [14:14] ro, drive it in your logic
    wire        reason_por_n_set;                    // REASON.POR_N [0:0] w1c source set: set, drive it in your logic
    wire        reason_por_n;                        // REASON.POR_N [0:0] w1c status
    wire        reason_resetb_set;                   // REASON.RESETB [1:1] w1c source set: set, drive it in your logic
    wire        reason_resetb;                       // REASON.RESETB [1:1] w1c status
    wire        reason_watchdog_req_set;             // REASON.WATCHDOG_REQ [2:2] w1c source set: set, drive it in your logic
    wire        reason_watchdog_req;                 // REASON.WATCHDOG_REQ [2:2] w1c status
    wire        reason_ndmreset_set;                 // REASON.NDMRESET [3:3] w1c source set: set, drive it in your logic
    wire        reason_ndmreset;                     // REASON.NDMRESET [3:3] w1c status
    wire        reason_hart_reset_req_0_set;         // REASON.HART_RESET_REQ_0 [4:4] w1c source set: set, drive it in your logic
    wire        reason_hart_reset_req_0;             // REASON.HART_RESET_REQ_0 [4:4] w1c status
    wire        reason_hart_reset_req_1_set;         // REASON.HART_RESET_REQ_1 [5:5] w1c source set: set, drive it in your logic
    wire        reason_hart_reset_req_1;             // REASON.HART_RESET_REQ_1 [5:5] w1c status
    wire        reason_dmihardreset_req_set;         // REASON.DMIHARDRESET_REQ [6:6] w1c source set: set, drive it in your logic
    wire        reason_dmihardreset_req;             // REASON.DMIHARDRESET_REQ [6:6] w1c status
    wire        reason_chip_reset_set;               // REASON.CHIP_RESET [7:7] w1c source set: set, drive it in your logic
    wire        reason_chip_reset;                   // REASON.CHIP_RESET [7:7] w1c status
    wire        chip_reset_trigger;                  // CHIP_RESET.TRIGGER [0:0] wf, strobe wen_chip_reset
    wire        clk_clk_ctrl_src;                    // CLK_CLK_CTRL.SRC [0:0] rw
    wire        clk_clk_ctrl_src_taken;              // CLK_CLK_CTRL.SRC [0:0] rw source taken: load, drive it in your logic
    wire        clk_clk_ctrl_src_taken_next;         // CLK_CLK_CTRL.SRC [0:0] rw source taken value, drive it in your logic
    wire        clk_clk_ctrl_src_reset;              // CLK_CLK_CTRL.SRC [0:0] rw source reset: load, drive it in your logic
    wire        clk_clk_ctrl_src_reset_next;         // CLK_CLK_CTRL.SRC [0:0] rw source reset value, drive it in your logic
    wire        clk_clk_ctrl_boot;                   // CLK_CLK_CTRL.BOOT [1:1] ro, drive it in your logic
    wire [2:0]  clk_clk_ctrl_div;                    // CLK_CLK_CTRL.DIV [4:2] ro, drive it in your logic
    wire [1:0]  clk_clk_selected_selected;           // CLK_CLK_SELECTED.SELECTED [1:0] ro, drive it in your logic
    wire [1:0]  clk_clk_available_available;         // CLK_CLK_AVAILABLE.AVAILABLE [1:0] ro, drive it in your logic
    wire [1:0]  clk_clk_lost_lost_set;               // CLK_CLK_LOST.LOST [1:0] w1c source set: set, drive it in your logic
    wire [1:0]  clk_clk_lost_lost;                   // CLK_CLK_LOST.LOST [1:0] w1c status
    wire [1:0]  clk_clk_ready_ready_set;             // CLK_CLK_READY.READY [1:0] w1c source set: set, drive it in your logic
    wire [1:0]  clk_clk_ready_ready;                 // CLK_CLK_READY.READY [1:0] w1c status
    wire        clk_clk_range_clk_pin_rosc_set;      // CLK_CLK_RANGE.CLK_PIN_ROSC [0:0] w1c source set: set, drive it in your logic
    wire        clk_clk_range_clk_pin_rosc;          // CLK_CLK_RANGE.CLK_PIN_ROSC [0:0] w1c status
    wire [13:0] clk_clk_range_lo_clk_pin_rosc_lo;    // CLK_CLK_RANGE_LO_CLK_PIN_ROSC.LO [13:0] rw
    wire [13:0] clk_clk_range_hi_clk_pin_rosc_hi;    // CLK_CLK_RANGE_HI_CLK_PIN_ROSC.HI [13:0] rw
    wire [2:0]  clk_clk_div_div_clk_pin;             // CLK_CLK_DIV.DIV_CLK_PIN [2:0] rw
    wire        clk_clk_div_div_clk_pin_reset;       // CLK_CLK_DIV.DIV_CLK_PIN [2:0] rw source reset: load, drive it in your logic
    wire [2:0]  clk_clk_div_div_clk_pin_reset_next;  // CLK_CLK_DIV.DIV_CLK_PIN [2:0] rw source reset value, drive it in your logic
    wire [2:0]  clk_clk_div_div_rosc;                // CLK_CLK_DIV.DIV_ROSC [5:3] rw
    wire        clk_clk_div_div_rosc_reset;          // CLK_CLK_DIV.DIV_ROSC [5:3] rw source reset: load, drive it in your logic
    wire [2:0]  clk_clk_div_div_rosc_reset_next;     // CLK_CLK_DIV.DIV_ROSC [5:3] rw source reset value, drive it in your logic
    wire [11:0] cycles_clk_pin_cycles;               // CYCLES_CLK_PIN.CYCLES [11:0] rw
    wire [11:0] cycles_rosc_cycles;                  // CYCLES_ROSC.CYCLES [11:0] rw
    wire [7:0]  clk_meas_ctrl_src;                   // CLK_MEAS_CTRL.SRC [7:0] rw
    wire [7:0]  clk_meas_ctrl_ref;                   // CLK_MEAS_CTRL.REF [15:8] rw
    wire        clk_meas_ctrl_start;                 // CLK_MEAS_CTRL.START [16:16] wf, strobe wen_clk_meas_ctrl
    wire        clk_meas_ctrl_abort;                 // CLK_MEAS_CTRL.ABORT [17:17] wf, strobe wen_clk_meas_ctrl
    wire [23:0] clk_meas_n_n;                        // CLK_MEAS_N.N [23:0] rw
    wire [31:0] clk_meas_count_count;                // CLK_MEAS_COUNT.COUNT [31:0] ro, drive it in your logic
    wire        clk_meas_status_done_set;            // CLK_MEAS_STATUS.DONE [0:0] w1c source set: set, drive it in your logic
    wire        clk_meas_status_done;                // CLK_MEAS_STATUS.DONE [0:0] w1c status
    wire        clk_meas_status_busy;                // CLK_MEAS_STATUS.BUSY [1:1] ro, drive it in your logic
    wire [7:0]  clkout_src;                          // CLKOUT.SRC [7:0] rw
    wire [7:0]  clkout_div;                          // CLKOUT.DIV [15:8] rw
    wire        clkout_en;                           // CLKOUT.EN [16:16] rw
    wire        clkout_switching;                    // CLKOUT.SWITCHING [17:17] ro, drive it in your logic

    // Field flops
    reg         reg_reset_psme0;
    reg         reg_reset_psml0;
    reg         reg_reset_psmshr0;
    reg         reg_reset_uart0;
    reg         reg_reset_spi0;
    reg         reg_reset_timer0;
    reg         reg_reset_dma0;
    reg         reg_reset_core0;
    reg         reg_reset_core1;
    reg         reg_reset_adc0;
    reg         reg_reset_xip;
    reg         reg_reset_mlacc0;
    reg         reg_reset_uart1;
    reg         reg_reset_spi1;
    reg         reg_reset_i2c0;
    reg         reg_reason_por_n;
    reg         reg_reason_resetb;
    reg         reg_reason_watchdog_req;
    reg         reg_reason_ndmreset;
    reg         reg_reason_hart_reset_req_0;
    reg         reg_reason_hart_reset_req_1;
    reg         reg_reason_dmihardreset_req;
    reg         reg_reason_chip_reset;
    reg         reg_clk_clk_ctrl_src;
    reg  [1:0]  reg_clk_clk_lost_lost;
    reg  [1:0]  reg_clk_clk_ready_ready;
    reg         reg_clk_clk_range_clk_pin_rosc;
    reg  [13:0] reg_clk_clk_range_lo_clk_pin_rosc_lo;
    reg  [13:0] reg_clk_clk_range_hi_clk_pin_rosc_hi;
    reg  [2:0]  reg_clk_clk_div_div_clk_pin;
    reg  [2:0]  reg_clk_clk_div_div_rosc;
    reg  [11:0] reg_cycles_clk_pin_cycles;
    reg  [11:0] reg_cycles_rosc_cycles;
    reg  [7:0]  reg_clk_meas_ctrl_src;
    reg  [7:0]  reg_clk_meas_ctrl_ref;
    reg  [23:0] reg_clk_meas_n_n;
    reg         reg_clk_meas_status_done;
    reg  [7:0]  reg_clkout_src;
    reg  [7:0]  reg_clkout_div;
    reg         reg_clkout_en;

    // Controller reset
    wire rcc_rst_n;  // the controller's own reset: asserted by a self_reset source, released on clk
    wire rcc_rst_h;  // the same, active high: an inverter cell, a leaf of the hold cones and of the set or clear of the hand flops

    // Source activity and requests
    wire act_por_n;               // source por_n is active (active high)
    wire act_resetb;              // source resetb is active (active high)
    reg  act_watchdog_req;        // source watchdog_req is active (active high)
    wire act_ndmreset;            // source ndmreset is active (active high)
    wire act_hart_reset_req_0;    // source hart_reset_req_0 is active (active high)
    wire act_hart_reset_req_1;    // source hart_reset_req_1 is active (active high)
    reg  act_dmihardreset_req;    // source dmihardreset_req is active (active high)
    reg  act_chip_reset;          // source chip_reset is active (active high)
    reg  sact_por_n;              // por_n active, seen on clk
    reg  sact_resetb;             // resetb active, seen on clk
    reg  sact_watchdog_req;       // watchdog_req active, seen on clk
    reg  sact_ndmreset;           // ndmreset active, seen on clk
    reg  sact_hart_reset_req_0;   // hart_reset_req_0 active, seen on clk
    reg  sact_hart_reset_req_1;   // hart_reset_req_1 active, seen on clk
    reg  sact_dmihardreset_req;   // dmihardreset_req active, seen on clk
    reg  sact_chip_reset;         // chip_reset active, seen on clk
    reg  taken_watchdog_req;      // watchdog_req: the run has started, its capture flop is not yet cleared
    reg  sin_watchdog_req;        // watchdog_req input, seen on clk
    reg  taken_dmihardreset_req;  // dmihardreset_req: the run has started, its capture flop is not yet cleared
    reg  sin_dmihardreset_req;    // dmihardreset_req input, seen on clk
    reg  req_por_n;               // request of por_n, sticky until its run starts
    reg  req_resetb;              // request of resetb, sticky until its run starts
    reg  req_watchdog_req;        // request of watchdog_req, sticky until its run starts
    reg  req_ndmreset;            // request of ndmreset, sticky until its run starts
    reg  req_hart_reset_req_0;    // request of hart_reset_req_0, sticky until its run starts
    reg  req_hart_reset_req_1;    // request of hart_reset_req_1, sticky until its run starts
    reg  req_dmihardreset_req;    // request of dmihardreset_req, sticky until its run starts
    reg  req_chip_reset;          // request of chip_reset, sticky until its run starts
    wire go_por_n;                // the run of por_n starts
    wire go_resetb;               // the run of resetb starts
    wire go_watchdog_req;         // the run of watchdog_req starts
    wire go_ndmreset;             // the run of ndmreset starts
    wire go_hart_reset_req_0;     // the run of hart_reset_req_0 starts
    wire go_hart_reset_req_1;     // the run of hart_reset_req_1 starts
    wire go_dmihardreset_req;     // the run of dmihardreset_req starts
    wire go_chip_reset;           // the run of chip_reset starts

    // Group holds and waits
    reg  hold_debug;      // group debug is held; set by any source that asserts it, cleared by the sequencer
    reg  hold_debug_dmi;  // group debug_dmi is held; set by any source that asserts it, cleared by the sequencer
    reg  hold_debug_tck;  // group debug_tck is held; set by any source that asserts it, cleared by the sequencer
    reg  hold_watchdog;   // group watchdog is held; set by any source that asserts it, cleared by the sequencer
    reg  hold_system;     // group system is held; set by any source that asserts it, cleared by the sequencer
    reg  hold_xip;        // group xip is held; set by any source that asserts it, cleared by the sequencer
    reg  hold_core0;      // group core0 is held; set by any source that asserts it, cleared by the sequencer
    reg  hold_core1;      // group core1 is held; set by any source that asserts it, cleared by the sequencer

    // Master reset fence
    reg  fq_core0;   // fence request of core0 (the output fence_req_core0)
    reg  fa_core0;   // the crossbar has answered the fence of core0; kept until the unit is released
    reg  fr_core0;   // a partial source asked to reset core0; waits for the answer
    reg  fb_core0;   // a RESET bit held core0; kept until the unit is asserted
    reg  fq_core1;   // fence request of core1 (the output fence_req_core1)
    reg  fa_core1;   // the crossbar has answered the fence of core1; kept until the unit is released
    reg  fr_core1;   // a partial source asked to reset core1; waits for the answer
    reg  fb_core1;   // a RESET bit held core1; kept until the unit is asserted
    reg  fq_dma0;    // fence request of dma0 (the output fence_req_dma0)
    reg  fa_dma0;    // the crossbar has answered the fence of dma0; kept until the unit is released
    reg  fb_dma0;    // a RESET bit held dma0; kept until the unit is asserted
    reg  fq_mlacc0;  // fence request of mlacc0 (the output fence_req_mlacc0)
    reg  fa_mlacc0;  // the crossbar has answered the fence of mlacc0; kept until the unit is released
    reg  fb_mlacc0;  // a RESET bit held mlacc0; kept until the unit is asserted

    // Software resets
    wire sw_act;     // a reset_software source is active: asserts the peripherals at once
    wire sw_seen;    // the same, seen on clk: loads the RESET bits
    wire sw_hold;    // a reset_software source asserted the peripherals; held until the RESET bits are loaded
    reg  sw_seen_d;  // sw_seen (or the taken run of a pulse source) one clk later: the RESET bits are loaded

    // Sequencer
    reg        seq_run;         // 1: walking a release list, 0: idle
    reg  [2:0] run_src;         // the source whose list is walked
    reg  [1:0] run_step;        // the step of that list
    reg  [4:0] step_cnt;        // clk cycles since the step began, saturating
    reg  [7:0] step_mask;       // the groups of the step, bit n = group n
    reg        step_last;       // the step is the last of the list
    reg  [7:0] step_early;      // the groups of the earlier steps of the list, bit n = group n
    wire       skip_debug;      // another source with a request or an active input also asserts debug: leave it held
    wire       skip_debug_dmi;  // another source with a request or an active input also asserts debug_dmi: leave it held
    wire       skip_debug_tck;  // another source with a request or an active input also asserts debug_tck: leave it held
    wire       skip_watchdog;   // another source with a request or an active input also asserts watchdog: leave it held
    wire       skip_system;     // another source with a request or an active input also asserts system: leave it held
    wire       skip_xip;        // another source with a request or an active input also asserts xip: leave it held
    wire       skip_core0;      // another source with a request or an active input also asserts core0: leave it held
    wire       skip_core1;      // another source with a request or an active input also asserts core1: leave it held
    wire       due_debug;       // the delay and the wait of debug are over
    wire       due_debug_dmi;   // the delay and the wait of debug_dmi are over
    wire       due_debug_tck;   // the delay and the wait of debug_tck are over
    wire       due_watchdog;    // the delay and the wait of watchdog are over
    wire       due_system;      // the delay and the wait of system are over
    wire       due_xip;         // the delay and the wait of xip are over
    wire       due_core0;       // the delay and the wait of core0 are over
    wire       due_core1;       // the delay and the wait of core1 are over
    wire       hclr_debug;      // clear hold_debug
    wire       hclr_debug_dmi;  // clear hold_debug_dmi
    wire       hclr_debug_tck;  // clear hold_debug_tck
    wire       hclr_watchdog;   // clear hold_watchdog
    wire       hclr_system;     // clear hold_system
    wire       hclr_xip;        // clear hold_xip
    wire       hclr_core0;      // clear hold_core0
    wire       hclr_core1;      // clear hold_core1
    wire       ok_debug;        // debug does not hold up the step
    wire       ok_debug_dmi;    // debug_dmi does not hold up the step
    wire       ok_debug_tck;    // debug_tck does not hold up the step
    wire       ok_watchdog;     // watchdog does not hold up the step
    wire       ok_system;       // system does not hold up the step
    wire       ok_xip;          // xip does not hold up the step
    wire       ok_core0;        // core0 does not hold up the step
    wire       ok_core1;        // core1 does not hold up the step
    wire       step_early_ok;   // every group of an earlier step is released or skipped
    wire       step_done;       // every group of the step is finished
    wire       seq_abort;       // the running source asked again: start its list over

    // Clock muxes
    wire        sel_clk;        // source in use by clk, on clk
    reg         bootl_clk;      // the level of the strap pad of clk, latched while the power-on reset is held: 1 picks clk_pin, 0 picks rosc
    wire        bootx_clk;      // the source the strap picked: the reset value of SRC, the enables and the selection of clk
    reg         bootld_clk;     // high from the reset until the first edge of clk after it: SRC loads the picked index
    wire [1:0]  stat1_clk;      // enables of clk seen on clk, first flop
    wire [1:0]  stat2_clk;      // enables of clk seen on clk, second flop: CLK_CLK_SELECTED
    wire        want_clk_0;     // clk: source clk_pin should run
    wire        en1_clk_0;      // want_clk_0 on the falling edge of clk_pin, first flop
    wire        en_clk_0;       // enable of the gate of clk_pin, second flop
    wire        gclk_clk_0;     // clk_pin through its gate
    wire        want_clk_1;     // clk: source rosc should run
    wire        en1_clk_1;      // want_clk_1 on the falling edge of rosc, first flop
    wire        en_clk_1;       // enable of the gate of rosc, second flop
    wire        gclk_clk_1;     // rosc through its gate
    wire        mclk_clk;       // the muxed clock of clk, the OR of its gated clocks: the domain clock is this through the gate of the divider
    wire [2:0]  dlv_clk;        // the divider of the source of clk that is enabled, on the muxed clock: the AND-OR of the field of each source with its enable (adr/clock-failover/divider-belongs-to-the-source)
    reg         dran_clk;       // a pulse of the muxed clock of clk has come since the divider was restarted (the reset, or a gap with no source enabled): low until the first pulse of a source
    wire        dfirst_clk;     // the pulse of the muxed clock of clk that comes now is the first of the source: the period is the divider of the source, not the one taken before
    reg  [2:0]  dnt_clk;        // the period of the divider of clk in muxed clock pulses, taken from the divider of the source that runs at the first pulse and at every wrap of the count
    reg  [2:0]  dcnt_clk;       // muxed clock pulses of clk since the period began: the gate is open for the pulse that starts at 0; held at 0 while no source is enabled
    wire        dwrap_clk;      // the pulse of the muxed clock of clk now ending is the last of the period
    reg         dhold_clk;      // the gate of the divider of clk is held shut: a flop on the falling edge of the muxed clock, high while the count is not 0, clear while no source is enabled
    wire        den_clk;        // enable of the gate of the divider of clk: the next pulse passes when the count is 0, and the first pulse of a source always passes
    reg         w0_dirty_clk;   // clk_pin_rosc: firmware wrote LO or HI since the last request: another round is due
    reg         w0_req_clk;     // clk_pin_rosc: request on clk: high from the start of a round until the acknowledge is seen
    reg  [1:0]  w0_acks_clk;    // clk_pin_rosc: the acknowledge through two flops on clk
    reg         w0_ack_clk;     // clk_pin_rosc: acknowledge on the judge's clock: high from the copy until req is seen low (0 in the formal flavor)
    reg  [2:0]  w0_rsy_clk;     // clk_pin_rosc: req through two flops on clk_pin, and one more to see it rise
    reg  [13:0] w0_lo_clk;      // clk_pin_rosc: LO as the judge clk_pin has it
    reg  [13:0] w0_hi_clk;      // clk_pin_rosc: HI as the judge clk_pin has it
    reg  [12:0] w0_cyc_clk;     // clk_pin_rosc: cycles of clk_pin in the window
    reg  [12:0] w0_fl_clk;      // clk_pin_rosc: flips of the watched bit counted in the window
    wire [13:0] w0_fln_clk;     // clk_pin_rosc: the flips of the window with this cycle's
    wire        w0_end_clk;     // clk_pin_rosc: the last cycle of the window
    wire        w0_bad_clk;     // clk_pin_rosc: the flips of the window are outside LO..HI
    reg  [4:0]  w0_row_clk;     // clk_pin_rosc: bad windows in a row, up to windows_in_a_row
    reg         w0_rtog_clk;    // clk_pin_rosc: toggles on clk_pin when the verdict is reached: the event of RANGE
    reg  [2:0]  w0_seen_clk;    // clk_pin_rosc: that toggle through two flops on clk, and one more to see a change: it sets the bit of RANGE
    reg  [7:0]  pre_clk_0;      // prescaler on clk_pin: counts its edges, the judges watch one bit each
    reg  [7:0]  pre_clk_1;      // prescaler on rosc: counts its edges, the judges watch one bit each
    reg  [2:0]  tsync_clk_0_1;  // clk_pin judged by rosc: the watched bit of the prescaler through two flops on rosc, and one more to see a flip
    reg  [10:0] scnt_clk_0_1;   // clk_pin judged by rosc: flips counted, up to 1024
    reg         pflag_clk_0_1;  // clk_pin judged by rosc: the count is full, the source is present
    reg         larm_clk_0_1;   // clk_pin judged by rosc: a flip was seen and the source has not been marked lost since
    reg  [10:0] lcnt_clk_0_1;   // clk_pin judged by rosc: cycles of rosc since the last flip, up to 1024
    /* verilator lint_off SYNCASYNCNET */  // lflag_clk_0_1: an asynchronous clear and data on a clock by design (adr/clock-failover/lost-clears-the-enable-asynchronously)
    reg         lflag_clk_0_1;  // clk_pin judged by rosc: the source is lost: a live verdict, set after cycles without a flip and gone with the next flip
    /* verilator lint_on SYNCASYNCNET */
    reg         lpend_clk_0_1;  // clk_pin judged by rosc: the request of the event of LOST on rosc: set by a verdict, cleared when the acknowledge is seen
    reg         ldirt_clk_0_1;  // clk_pin judged by rosc: a verdict came while a round of the request was under way: another round follows
    reg  [1:0]  lack_clk_0_1;   // clk_pin judged by rosc: the acknowledge (the third flop of the request on clk) through two flops on rosc
    reg  [2:0]  ltsn_clk_0_1;   // clk_pin judged by rosc: the request through two flops on clk, and one more: its rise sets LOST, and the third flop is the acknowledge
    reg  [2:0]  tsync_clk_1_0;  // rosc judged by clk_pin: the watched bit of the prescaler through two flops on clk_pin, and one more to see a flip
    reg  [10:0] scnt_clk_1_0;   // rosc judged by clk_pin: flips counted, up to 1024
    reg         pflag_clk_1_0;  // rosc judged by clk_pin: the count is full, the source is present
    reg         larm_clk_1_0;   // rosc judged by clk_pin: a flip was seen and the source has not been marked lost since
    reg  [9:0]  lcnt_clk_1_0;   // rosc judged by clk_pin: cycles of clk_pin since the last flip, up to 800
    /* verilator lint_off SYNCASYNCNET */  // lflag_clk_1_0: an asynchronous clear and data on a clock by design (adr/clock-failover/lost-clears-the-enable-asynchronously)
    reg         lflag_clk_1_0;  // rosc judged by clk_pin: the source is lost: a live verdict, set after cycles without a flip and gone with the next flip
    /* verilator lint_on SYNCASYNCNET */
    reg         lpend_clk_1_0;  // rosc judged by clk_pin: the request of the event of LOST on clk_pin: set by a verdict, cleared when the acknowledge is seen
    reg         ldirt_clk_1_0;  // rosc judged by clk_pin: a verdict came while a round of the request was under way: another round follows
    reg  [1:0]  lack_clk_1_0;   // rosc judged by clk_pin: the acknowledge (the third flop of the request on clk) through two flops on clk_pin
    reg  [2:0]  ltsn_clk_1_0;   // rosc judged by clk_pin: the request through two flops on clk, and one more: its rise sets LOST, and the third flop is the acknowledge
    wire [1:0]  countedv_clk;   // clk: a judge counted the flips of the source, one bit per source
    wire [1:0]  availv_clk;     // clk: the source is AVAILABLE: counted by a judge, or the boot source from the reset, and no judge holds a lost verdict on it
    wire [1:0]  bforce_clk;     // clk: the boot source reads AVAILABLE from the reset on (until a judge calls it lost, with failover:), one bit per source
    wire        bforce_clk_0;   // clk: the forced AVAILABLE of clk_pin: set by the reset for the boot source, cleared by its LOST event on clk, never set again; 0 for the others
    wire        bforce_clk_1;   // clk: the forced AVAILABLE of rosc: set by the reset for the boot source, cleared by its LOST event on clk, never set again; 0 for the others
    /* verilator lint_off SYNCASYNCNET */  // lostv_clk: an asynchronous clear and data on a clock by design (adr/clock-failover/lost-clears-the-enable-asynchronously)
    wire [1:0]  lostv_clk;      // clk: a judge calls the source lost
    /* verilator lint_on SYNCASYNCNET */
    wire [1:0]  pseen1_clk;     // clk: present seen on clk, first flop
    wire [1:0]  pseen2_clk;     // clk: present seen on clk, second flop: CLK_CLK_AVAILABLE
    wire [1:0]  pseen3_clk;     // clk: present seen on clk, one clk later: its rising edge sets CLK_CLK_READY

    // Tick
    wire [11:0] trow_clk;   // the row of the source that runs in clk, clocks per microsecond in sixteenths
    reg  [11:0] trowq_clk;  // the live row one clk ago
    wire [2:0]  tdv_clk;    // DIV of clk as the tick uses it (the clock is the muxed clock divided by it)
    reg  [2:0]  tdvq_clk;   // that, one clk ago
    wire [12:0] tstp_clk;   // what the accumulator adds a clock: 16 * DIV sixteenths of a source cycle
    wire        tchg_clk;   // the live row or DIV changed: a switch of the source, a write of a row or of DIV; the accumulator starts again
    wire [12:0] teff_clk;   // the row as it is used: a row below 16 counts as 16, one tick per clock
    wire [12:0] tsum_clk;   // the accumulator plus one clock (16 * DIV sixteenths of a source cycle)
    wire        thit_clk;   // a microsecond is over: the sum has reached the row (not in the clock the row changed)
    wire [12:0] trem_clk;   // what is left of the sum after a tick
    reg  [12:0] tacc_clk;   // the fraction of a microsecond that has gone by, in sixteenths of a clock
    reg         tq_clk;     // the tick of clk, one clk wide: tick_clk

    // Clock measurement
    wire        meas_start;        // a write of 1 to CLK_MEAS_CTRL.START
    wire        meas_abort;        // a write of 1 to CLK_MEAS_CTRL.ABORT: the measurement ends without DONE
    reg         meas_go;           // one clk after START: the registers written with it are there, they are taken now
    reg  [7:0]  meas_src_q;        // SRC taken at START
    reg  [7:0]  meas_ref_q;        // REF taken at START
    reg  [23:0] meas_n_q;          // N taken at START
    reg         meas_busy;         // a measurement is running: CLK_MEAS_STATUS.BUSY
    reg         meas_run;          // the window is open: the flips of REF and SRC are counted
    wire [24:0] meas_nv;           // N as a number of REF cycles: 0 is 2^24
    wire [24:0] meas_tgt;          // the flips of REF's prescaler bit that end the window: N / 2^k of REF, rounded up
    wire        meas_rfl;          // the bit of the prescaler of REF flipped (seen on clk)
    wire        meas_sfl;          // the bit of the prescaler of SRC flipped (seen on clk)
    reg  [24:0] meas_rcnt;         // flips of REF counted in the window
    reg  [31:0] meas_scnt;         // flips of SRC counted in the window; CLK_MEAS_COUNT is this times 2^k
    wire        meas_end;          // the window ends in this clk: DONE is set and BUSY cleared
    reg  [2:0]  meas_sy_clk_pin;   // bit 7 of the prescaler of clk_pin through two flops on clk, and one more to see a flip
    wire        meas_fl_clk_pin;   // clk_pin: the watched bit flipped
    reg  [5:0]  meas_pre_tck_pin;  // prescaler on tck_pin (no judge has one): counts its edges, CLK_MEAS watches bit 5
    reg  [2:0]  meas_sy_tck_pin;   // bit 5 of the prescaler of tck_pin through two flops on clk, and one more to see a flip
    wire        meas_fl_tck_pin;   // tck_pin: the watched bit flipped
    reg  [2:0]  meas_sy_rosc;      // bit 7 of the prescaler of rosc through two flops on clk, and one more to see a flip
    wire        meas_fl_rosc;      // rosc: the watched bit flipped
    reg  [7:0]  meas_pre_clk_clk;  // prescaler on clk_clk (no judge has one): counts its edges, CLK_MEAS watches bit 7
    reg  [2:0]  meas_sy_clk_clk;   // bit 7 of the prescaler of clk_clk through two flops on clk, and one more to see a flip
    wire        meas_fl_clk_clk;   // clk_clk: the watched bit flipped
    reg  [5:0]  meas_pre_clk_tck;  // prescaler on clk_tck (no judge has one): counts its edges, CLK_MEAS watches bit 5
    reg  [2:0]  meas_sy_clk_tck;   // bit 5 of the prescaler of clk_tck through two flops on clk, and one more to see a flip
    wire        meas_fl_clk_tck;   // clk_tck: the watched bit flipped

    // Clock out
    reg  [7:0] co_src_q;    // SRC taken on clk, while every clock is off
    reg  [7:0] co_div_q;    // DIV taken on clk, while every clock is off
    reg        co_en_q;     // EN taken on clk: a clock is wanted
    wire       co_diff;     // SRC, DIV or EN differs from what is taken: a change waits
    reg        co_qd;       // the taken EN one clk ago
    wire       co_busy;     // some clock of the mux has its first or its second enable flop set
    reg  [1:0] co_busy_sy;  // that, seen on clk through two flops
    wire       co_on;       // some clock of the mux is enabled
    reg  [1:0] co_on_sy;    // that, seen on clk through two flops
    wire       co_take;     // every clock is off and has been for two clk: the new SRC, DIV and EN are taken
    wire       co_wait;     // a clock is wanted and none runs yet
    wire       co_want_0;   // clk_pin should run: it is the one chosen and no other is enabled
    reg        co_s1_0;     // co_want_0 on the falling edge of clk_pin, first flop
    reg        co_en_0;     // enable of the gate of clk_pin, second flop
    wire       co_gclk_0;   // clk_pin through its gate
    wire       co_lost_0;   // a judge calls clk_pin lost: its enables are cleared at once
    wire       co_want_1;   // tck_pin should run: it is the one chosen and no other is enabled
    reg        co_s1_1;     // co_want_1 on the falling edge of tck_pin, first flop
    reg        co_en_1;     // enable of the gate of tck_pin, second flop
    wire       co_gclk_1;   // tck_pin through its gate
    wire       co_want_2;   // rosc should run: it is the one chosen and no other is enabled
    reg        co_s1_2;     // co_want_2 on the falling edge of rosc, first flop
    reg        co_en_2;     // enable of the gate of rosc, second flop
    wire       co_gclk_2;   // rosc through its gate
    wire       co_lost_2;   // a judge calls rosc lost: its enables are cleared at once
    wire       co_want_3;   // clk_clk should run: it is the one chosen and no other is enabled
    reg        co_s1_3;     // co_want_3 on the falling edge of clk_clk, first flop
    reg        co_en_3;     // enable of the gate of clk_clk, second flop
    wire       co_gclk_3;   // clk_clk through its gate
    wire       co_want_4;   // clk_tck should run: it is the one chosen and no other is enabled
    reg        co_s1_4;     // co_want_4 on the falling edge of clk_tck, first flop
    reg        co_en_4;     // enable of the gate of clk_tck, second flop
    wire       co_gclk_4;   // clk_tck through its gate
    wire       co_clk;      // the clock the mux gives: the OR of the gated clocks
    wire       co_any;      // some clock of the mux is enabled
    wire       co_rst_n;    // the reset of the divider: the controller's, and no clock enabled
    wire [8:0] co_n;        // the divider: DIV as taken, with 0 as 256
    wire [8:0] co_hi;       // cycles of the clock the output stays high: floor(n / 2)
    reg  [8:0] co_cnt;      // cycles of the clock since the output period began
    reg        co_q;        // the divided clock, from a flop

    // Sources by priority, and the groups each step of each release list releases
    localparam [2:0] SRC_POR_N = 3'd0;                      // source por_n
    localparam [2:0] SRC_RESETB = 3'd1;                     // source resetb
    localparam [2:0] SRC_WATCHDOG_REQ = 3'd2;               // source watchdog_req
    localparam [2:0] SRC_NDMRESET = 3'd3;                   // source ndmreset
    localparam [2:0] SRC_HART_RESET_REQ_0 = 3'd4;           // source hart_reset_req_0
    localparam [2:0] SRC_HART_RESET_REQ_1 = 3'd5;           // source hart_reset_req_1
    localparam [2:0] SRC_DMIHARDRESET_REQ = 3'd6;           // source dmihardreset_req
    localparam [2:0] SRC_CHIP_RESET = 3'd7;                 // source chip_reset
    localparam [7:0] REL_POR_N_0 = 8'b00001111;             // por_n step 0: debug, debug_dmi, debug_tck, watchdog
    localparam [7:0] REL_POR_N_1 = 8'b00110000;             // por_n step 1: system, xip
    localparam [7:0] REL_POR_N_2 = 8'b11000000;             // por_n step 2: core0, core1
    localparam [7:0] REL_RESETB_0 = 8'b00111000;            // resetb step 0: system, watchdog, xip
    localparam [7:0] REL_RESETB_1 = 8'b11000000;            // resetb step 1: core0, core1
    localparam [7:0] REL_WATCHDOG_REQ_0 = 8'b00110000;      // watchdog_req step 0: system, xip
    localparam [7:0] REL_WATCHDOG_REQ_1 = 8'b11000000;      // watchdog_req step 1: core0, core1
    localparam [7:0] REL_NDMRESET_0 = 8'b00111000;          // ndmreset step 0: system, watchdog, xip
    localparam [7:0] REL_NDMRESET_1 = 8'b11000000;          // ndmreset step 1: core0, core1
    localparam [7:0] REL_HART_RESET_REQ_0_0 = 8'b01000000;  // hart_reset_req_0 step 0: core0
    localparam [7:0] REL_HART_RESET_REQ_1_0 = 8'b10000000;  // hart_reset_req_1 step 0: core1
    localparam [7:0] REL_DMIHARDRESET_REQ_0 = 8'b00000010;  // dmihardreset_req step 0: debug_dmi
    localparam [7:0] REL_CHIP_RESET_0 = 8'b00111000;        // chip_reset step 0: system, watchdog, xip
    localparam [7:0] REL_CHIP_RESET_1 = 8'b11000000;        // chip_reset step 1: core0, core1

    // APB strobes, address and write data; the answer on the bus
    assign bus_wr    = psel & penable &  pwrite & ~bus_refused;
    assign bus_rd    = psel & penable & ~pwrite;
    assign bus_addr  = {paddr[11:2], 2'b0};
    assign bus_wdata = (pstrb == 4'hF) ? pwdata :
          (pstrb[1:0] == 2'b11 || pstrb[3:2] == 2'b11) ? {2{pstrb[0] ? pwdata[15:0] : pwdata[31:16]}} :
          {4{pstrb[0] ? pwdata[7:0] : pstrb[1] ? pwdata[15:8] : pstrb[2] ? pwdata[23:16] : pwdata[31:24]}};
    // refuse, then stall, then land: a write that answers ERROR changes nothing in its register (no field, no strobe), and a refused write never waits
    assign bus_refused = bus_miss
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h100)) && ((clk_clk_available_available & (2'd1 << bus_wdata[0])) == 2'd0))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h120)) && (bus_wdata[2:0] == 3'h0 || bus_wdata[2:0] == 3'h5 || bus_wdata[2:0] == 3'h6 || bus_wdata[2:0] == 3'h7))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h120)) && (bus_wdata[5:3] == 3'h0 || bus_wdata[5:3] == 3'h5 || bus_wdata[5:3] == 3'h6 || bus_wdata[5:3] == 3'h7));
    assign prdata  = bus_rdata;
    // an offset no register is at: the stage answers ERROR
    assign bus_miss = (bus_rd | (psel & penable &  pwrite))
          && !(bus_addr == 12'h000
               || bus_addr == 12'h004
               || bus_addr == 12'h008
               || bus_addr == 12'h00C
               || bus_addr == 12'h100
               || bus_addr == 12'h104
               || bus_addr == 12'h108
               || bus_addr == 12'h10C
               || bus_addr == 12'h110
               || bus_addr == 12'h114
               || bus_addr == 12'h118
               || bus_addr == 12'h11C
               || bus_addr == 12'h120
               || bus_addr == 12'h124
               || bus_addr == 12'h128
               || bus_addr == 12'h12C
               || bus_addr == 12'h130
               || bus_addr == 12'h134
               || bus_addr == 12'h138
               || bus_addr == 12'h13C);
    assign pready  = 1'b1;   // no wait states
    assign pslverr = bus_refused;   // ERROR: a refused write (bus_refused: an offset no register is at, a narrow write, an alias verb with a 1 for a field with no flop, a gate then: error or an error line of the register), which changes nothing

    // Which register is being written or read
    // write enable per register
    assign wen_reset = bus_wr && (bus_addr == 12'h000);
    assign wen_reason = bus_wr && (bus_addr == 12'h008);
    assign wen_chip_reset = bus_wr && (bus_addr == 12'h00C);
    assign wen_clk_clk_ctrl = bus_wr && (bus_addr == 12'h100);
    assign wen_clk_clk_lost = bus_wr && (bus_addr == 12'h10C);
    assign wen_clk_clk_ready = bus_wr && (bus_addr == 12'h110);
    assign wen_clk_clk_range = bus_wr && (bus_addr == 12'h114);
    assign wen_clk_clk_range_lo_clk_pin_rosc = bus_wr && (bus_addr == 12'h118);
    assign wen_clk_clk_range_hi_clk_pin_rosc = bus_wr && (bus_addr == 12'h11C);
    assign wen_clk_clk_div = bus_wr && (bus_addr == 12'h120);
    assign wen_cycles_clk_pin = bus_wr && (bus_addr == 12'h124);
    assign wen_cycles_rosc = bus_wr && (bus_addr == 12'h128);
    assign wen_clk_meas_ctrl = bus_wr && (bus_addr == 12'h12C);
    assign wen_clk_meas_n = bus_wr && (bus_addr == 12'h130);
    assign wen_clk_meas_status = bus_wr && (bus_addr == 12'h138);
    assign wen_clkout = bus_wr && (bus_addr == 12'h13C);

    // Field flops: reset, hardware, bus writes
    // rw and wo fields, and the ro fields only hardware writes: reset, hardware tiers, writes from the bus, alias effects
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            reg_reset_psme0 <= 1'b1;
            reg_reset_psml0 <= 1'b1;
            reg_reset_psmshr0 <= 1'b1;
            reg_reset_uart0 <= 1'b1;
            reg_reset_spi0 <= 1'b1;
            reg_reset_timer0 <= 1'b1;
            reg_reset_dma0 <= 1'b1;
            reg_reset_core0 <= 1'b0;
            reg_reset_core1 <= 1'b0;
            reg_reset_adc0 <= 1'b1;
            reg_reset_xip <= 1'b0;
            reg_reset_mlacc0 <= 1'b1;
            reg_reset_uart1 <= 1'b1;
            reg_reset_spi1 <= 1'b1;
            reg_reset_i2c0 <= 1'b1;
            reg_clk_clk_ctrl_src <= 1'b0;
            reg_clk_clk_range_lo_clk_pin_rosc_lo <= 14'h0013;
            reg_clk_clk_range_hi_clk_pin_rosc_hi <= 14'h0401;
            reg_clk_clk_div_div_clk_pin <= 3'h1;
            reg_clk_clk_div_div_rosc <= 3'h2;
            reg_cycles_clk_pin_cycles <= 12'h140;
            reg_cycles_rosc_cycles <= 12'h100;
            reg_clk_meas_ctrl_src <= 8'h00;
            reg_clk_meas_ctrl_ref <= 8'h00;
            reg_clk_meas_n_n <= 24'h000000;
            reg_clkout_src <= 8'h00;
            reg_clkout_div <= 8'h01;
            reg_clkout_en <= 1'b0;
        end else begin
            if (reset_psme0_reset) reg_reset_psme0 <= 1'b1;
            if (reset_psml0_reset) reg_reset_psml0 <= 1'b1;
            if (reset_psmshr0_reset) reg_reset_psmshr0 <= 1'b1;
            if (reset_uart0_reset) reg_reset_uart0 <= 1'b1;
            if (reset_spi0_reset) reg_reset_spi0 <= 1'b1;
            if (reset_timer0_reset) reg_reset_timer0 <= 1'b1;
            if (reset_dma0_reset) reg_reset_dma0 <= 1'b1;
            if (reset_core0_boot) reg_reset_core0 <= 1'b0;
            if (reset_core1_boot) reg_reset_core1 <= 1'b0;
            if (reset_adc0_reset) reg_reset_adc0 <= 1'b1;
            if (reset_xip_boot) reg_reset_xip <= 1'b0;
            if (reset_mlacc0_reset) reg_reset_mlacc0 <= 1'b1;
            if (reset_uart1_reset) reg_reset_uart1 <= 1'b1;
            if (reset_spi1_reset) reg_reset_spi1 <= 1'b1;
            if (reset_i2c0_reset) reg_reset_i2c0 <= 1'b1;
            if (clk_clk_ctrl_src_taken) reg_clk_clk_ctrl_src <= clk_clk_ctrl_src_taken_next;
            if (wen_reset) reg_reset_psme0 <= bus_wdata[0:0];
            if (wen_reset) reg_reset_psml0 <= bus_wdata[1:1];
            if (wen_reset) reg_reset_psmshr0 <= bus_wdata[2:2];
            if (wen_reset) reg_reset_uart0 <= bus_wdata[3:3];
            if (wen_reset) reg_reset_spi0 <= bus_wdata[4:4];
            if (wen_reset) reg_reset_timer0 <= bus_wdata[5:5];
            if (wen_reset) reg_reset_dma0 <= bus_wdata[6:6];
            if (wen_reset) reg_reset_core0 <= bus_wdata[7:7];
            if (wen_reset) reg_reset_core1 <= bus_wdata[8:8];
            if (wen_reset) reg_reset_adc0 <= bus_wdata[9:9];
            if (wen_reset) reg_reset_xip <= bus_wdata[10:10];
            if (wen_reset) reg_reset_mlacc0 <= bus_wdata[11:11];
            if (wen_reset) reg_reset_uart1 <= bus_wdata[12:12];
            if (wen_reset) reg_reset_spi1 <= bus_wdata[13:13];
            if (wen_reset) reg_reset_i2c0 <= bus_wdata[14:14];
            if (wen_clk_clk_ctrl) reg_clk_clk_ctrl_src <= bus_wdata[0:0];
            if (wen_clk_clk_range_lo_clk_pin_rosc) reg_clk_clk_range_lo_clk_pin_rosc_lo <= bus_wdata[13:0];
            if (wen_clk_clk_range_hi_clk_pin_rosc) reg_clk_clk_range_hi_clk_pin_rosc_hi <= bus_wdata[13:0];
            if (wen_clk_clk_div) reg_clk_clk_div_div_clk_pin <= bus_wdata[2:0];
            if (wen_clk_clk_div) reg_clk_clk_div_div_rosc <= bus_wdata[5:3];
            if (wen_cycles_clk_pin) reg_cycles_clk_pin_cycles <= bus_wdata[11:0];
            if (wen_cycles_rosc) reg_cycles_rosc_cycles <= bus_wdata[11:0];
            if (wen_clk_meas_ctrl) reg_clk_meas_ctrl_src <= bus_wdata[7:0];
            if (wen_clk_meas_ctrl) reg_clk_meas_ctrl_ref <= bus_wdata[15:8];
            if (wen_clk_meas_n) reg_clk_meas_n_n <= bus_wdata[23:0];
            if (wen_clkout) reg_clkout_src <= bus_wdata[7:0];
            if (wen_clkout) reg_clkout_div <= bus_wdata[15:8];
            if (wen_clkout) reg_clkout_en <= bus_wdata[16:16];
            if (reset_core0_reset) reg_reset_core0 <= 1'b0;
            if (reset_core1_reset) reg_reset_core1 <= 1'b0;
            if (reset_xip_reset) reg_reset_xip <= 1'b0;
            if (clk_clk_ctrl_src_reset) reg_clk_clk_ctrl_src <= clk_clk_ctrl_src_reset_next;
            if (clk_clk_div_div_clk_pin_reset) reg_clk_clk_div_div_clk_pin <= clk_clk_div_div_clk_pin_reset_next;
            if (clk_clk_div_div_rosc_reset) reg_clk_clk_div_div_rosc <= clk_clk_div_div_rosc_reset_next;
        end
    end

    // w1c fields: set by hardware, cleared by writing 1
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            reg_reason_por_n <= 1'b1;
            reg_reason_resetb <= 1'b0;
            reg_reason_watchdog_req <= 1'b0;
            reg_reason_ndmreset <= 1'b0;
            reg_reason_hart_reset_req_0 <= 1'b0;
            reg_reason_hart_reset_req_1 <= 1'b0;
            reg_reason_dmihardreset_req <= 1'b0;
            reg_reason_chip_reset <= 1'b0;
            reg_clk_clk_lost_lost <= 2'h0;
            reg_clk_clk_ready_ready <= 2'h0;
            reg_clk_clk_range_clk_pin_rosc <= 1'b0;
            reg_clk_meas_status_done <= 1'b0;
        end else begin
            reg_reason_por_n <= (reg_reason_por_n & ~(wen_reason ? bus_wdata[0:0] : 1'h0)) | reason_por_n_set;
            reg_reason_resetb <= (reg_reason_resetb & ~(wen_reason ? bus_wdata[1:1] : 1'h0)) | reason_resetb_set;
            reg_reason_watchdog_req <= (reg_reason_watchdog_req & ~(wen_reason ? bus_wdata[2:2] : 1'h0)) | reason_watchdog_req_set;
            reg_reason_ndmreset <= (reg_reason_ndmreset & ~(wen_reason ? bus_wdata[3:3] : 1'h0)) | reason_ndmreset_set;
            reg_reason_hart_reset_req_0 <= (reg_reason_hart_reset_req_0 & ~(wen_reason ? bus_wdata[4:4] : 1'h0)) | reason_hart_reset_req_0_set;
            reg_reason_hart_reset_req_1 <= (reg_reason_hart_reset_req_1 & ~(wen_reason ? bus_wdata[5:5] : 1'h0)) | reason_hart_reset_req_1_set;
            reg_reason_dmihardreset_req <= (reg_reason_dmihardreset_req & ~(wen_reason ? bus_wdata[6:6] : 1'h0)) | reason_dmihardreset_req_set;
            reg_reason_chip_reset <= (reg_reason_chip_reset & ~(wen_reason ? bus_wdata[7:7] : 1'h0)) | reason_chip_reset_set;
            reg_clk_clk_lost_lost <= (reg_clk_clk_lost_lost | clk_clk_lost_lost_set) & ~(wen_clk_clk_lost ? bus_wdata[1:0] : 2'h0);
            reg_clk_clk_ready_ready <= (reg_clk_clk_ready_ready | clk_clk_ready_ready_set) & ~(wen_clk_clk_ready ? bus_wdata[1:0] : 2'h0);
            reg_clk_clk_range_clk_pin_rosc <= (reg_clk_clk_range_clk_pin_rosc | clk_clk_range_clk_pin_rosc_set) & ~(wen_clk_clk_range ? bus_wdata[0:0] : 1'h0);
            reg_clk_meas_status_done <= (reg_clk_meas_status_done | clk_meas_status_done_set) & ~(wen_clk_meas_status ? bus_wdata[0:0] : 1'h0);
        end
    end

    // Fields connected to their flops, the write data and the module ports
    assign reset_psme0 = reg_reset_psme0;
    assign reset_psml0 = reg_reset_psml0;
    assign reset_psmshr0 = reg_reset_psmshr0;
    assign reset_uart0 = reg_reset_uart0;
    assign reset_spi0 = reg_reset_spi0;
    assign reset_timer0 = reg_reset_timer0;
    assign reset_dma0 = reg_reset_dma0;
    assign reset_core0 = reg_reset_core0;
    assign reset_core1 = reg_reset_core1;
    assign reset_adc0 = reg_reset_adc0;
    assign reset_xip = reg_reset_xip;
    assign reset_mlacc0 = reg_reset_mlacc0;
    assign reset_uart1 = reg_reset_uart1;
    assign reset_spi1 = reg_reset_spi1;
    assign reset_i2c0 = reg_reset_i2c0;
    assign reason_por_n = reg_reason_por_n;
    assign reason_resetb = reg_reason_resetb;
    assign reason_watchdog_req = reg_reason_watchdog_req;
    assign reason_ndmreset = reg_reason_ndmreset;
    assign reason_hart_reset_req_0 = reg_reason_hart_reset_req_0;
    assign reason_hart_reset_req_1 = reg_reason_hart_reset_req_1;
    assign reason_dmihardreset_req = reg_reason_dmihardreset_req;
    assign reason_chip_reset = reg_reason_chip_reset;
    assign clk_clk_ctrl_src = reg_clk_clk_ctrl_src;
    assign clk_clk_lost_lost = reg_clk_clk_lost_lost;
    assign clk_clk_ready_ready = reg_clk_clk_ready_ready;
    assign clk_clk_range_clk_pin_rosc = reg_clk_clk_range_clk_pin_rosc;
    assign clk_clk_range_lo_clk_pin_rosc_lo = reg_clk_clk_range_lo_clk_pin_rosc_lo;
    assign clk_clk_range_hi_clk_pin_rosc_hi = reg_clk_clk_range_hi_clk_pin_rosc_hi;
    assign clk_clk_div_div_clk_pin = reg_clk_clk_div_div_clk_pin;
    assign clk_clk_div_div_rosc = reg_clk_clk_div_div_rosc;
    assign cycles_clk_pin_cycles = reg_cycles_clk_pin_cycles;
    assign cycles_rosc_cycles = reg_cycles_rosc_cycles;
    assign clk_meas_ctrl_src = reg_clk_meas_ctrl_src;
    assign clk_meas_ctrl_ref = reg_clk_meas_ctrl_ref;
    assign clk_meas_n_n = reg_clk_meas_n_n;
    assign clk_meas_status_done = reg_clk_meas_status_done;
    assign clkout_src = reg_clkout_src;
    assign clkout_div = reg_clkout_div;
    assign clkout_en = reg_clkout_en;

    assign chip_reset_trigger = bus_wdata[0:0];
    assign clk_meas_ctrl_start = bus_wdata[16:16];
    assign clk_meas_ctrl_abort = bus_wdata[17:17];

    // Read mux: bus_rdata by register address
    always_comb begin
        bus_rdata = 32'h0;
        if (bus_rd) begin
            case (bus_addr)
                12'h000: begin
                    bus_rdata[0:0] = reset_psme0;
                    bus_rdata[1:1] = reset_psml0;
                    bus_rdata[2:2] = reset_psmshr0;
                    bus_rdata[3:3] = reset_uart0;
                    bus_rdata[4:4] = reset_spi0;
                    bus_rdata[5:5] = reset_timer0;
                    bus_rdata[6:6] = reset_dma0;
                    bus_rdata[7:7] = reset_core0;
                    bus_rdata[8:8] = reset_core1;
                    bus_rdata[9:9] = reset_adc0;
                    bus_rdata[10:10] = reset_xip;
                    bus_rdata[11:11] = reset_mlacc0;
                    bus_rdata[12:12] = reset_uart1;
                    bus_rdata[13:13] = reset_spi1;
                    bus_rdata[14:14] = reset_i2c0;
                end
                12'h004: begin
                    bus_rdata[0:0] = reset_done_psme0;
                    bus_rdata[1:1] = reset_done_psml0;
                    bus_rdata[2:2] = reset_done_psmshr0;
                    bus_rdata[3:3] = reset_done_uart0;
                    bus_rdata[4:4] = reset_done_spi0;
                    bus_rdata[5:5] = reset_done_timer0;
                    bus_rdata[6:6] = reset_done_dma0;
                    bus_rdata[7:7] = reset_done_core0;
                    bus_rdata[8:8] = reset_done_core1;
                    bus_rdata[9:9] = reset_done_adc0;
                    bus_rdata[10:10] = reset_done_xip;
                    bus_rdata[11:11] = reset_done_mlacc0;
                    bus_rdata[12:12] = reset_done_uart1;
                    bus_rdata[13:13] = reset_done_spi1;
                    bus_rdata[14:14] = reset_done_i2c0;
                end
                12'h008: begin
                    bus_rdata[0:0] = reason_por_n;
                    bus_rdata[1:1] = reason_resetb;
                    bus_rdata[2:2] = reason_watchdog_req;
                    bus_rdata[3:3] = reason_ndmreset;
                    bus_rdata[4:4] = reason_hart_reset_req_0;
                    bus_rdata[5:5] = reason_hart_reset_req_1;
                    bus_rdata[6:6] = reason_dmihardreset_req;
                    bus_rdata[7:7] = reason_chip_reset;
                end
                12'h00C: begin
                    // no readable fields
                end
                12'h100: begin
                    bus_rdata[0:0] = clk_clk_ctrl_src;
                    bus_rdata[1:1] = clk_clk_ctrl_boot;
                    bus_rdata[4:2] = clk_clk_ctrl_div;
                end
                12'h104: begin
                    bus_rdata[1:0] = clk_clk_selected_selected;
                end
                12'h108: begin
                    bus_rdata[1:0] = clk_clk_available_available;
                end
                12'h10C: begin
                    bus_rdata[1:0] = clk_clk_lost_lost;
                end
                12'h110: begin
                    bus_rdata[1:0] = clk_clk_ready_ready;
                end
                12'h114: begin
                    bus_rdata[0:0] = clk_clk_range_clk_pin_rosc;
                end
                12'h118: begin
                    bus_rdata[13:0] = clk_clk_range_lo_clk_pin_rosc_lo;
                end
                12'h11C: begin
                    bus_rdata[13:0] = clk_clk_range_hi_clk_pin_rosc_hi;
                end
                12'h120: begin
                    bus_rdata[2:0] = clk_clk_div_div_clk_pin;
                    bus_rdata[5:3] = clk_clk_div_div_rosc;
                end
                12'h124: begin
                    bus_rdata[11:0] = cycles_clk_pin_cycles;
                end
                12'h128: begin
                    bus_rdata[11:0] = cycles_rosc_cycles;
                end
                12'h12C: begin
                    bus_rdata[7:0] = clk_meas_ctrl_src;
                    bus_rdata[15:8] = clk_meas_ctrl_ref;
                end
                12'h130: begin
                    bus_rdata[23:0] = clk_meas_n_n;
                end
                12'h134: begin
                    bus_rdata[31:0] = clk_meas_count_count;
                end
                12'h138: begin
                    bus_rdata[0:0] = clk_meas_status_done;
                    bus_rdata[1:1] = clk_meas_status_busy;
                end
                12'h13C: begin
                    bus_rdata[7:0] = clkout_src;
                    bus_rdata[15:8] = clkout_div;
                    bus_rdata[16:16] = clkout_en;
                    bus_rdata[17:17] = clkout_switching;
                end
                default: ;
            endcase
        end
    end

    // Bus signals nothing in this zone reads, read here on purpose
    wire _unused = &{1'b0, paddr[31:12], paddr[1:0], bus_wdata[31:24]};

    // Domain clocks, straight from the sources
    assign clk_tck = tck_pin;  // fixed: never muxed or gated

    // Controller reset: asserted by a self_reset source, released on clk
    wire rcc_arst_n = por_n;
    reg  rcc_ff1, rcc_ff2;
    always_ff @(posedge clk or negedge rcc_arst_n) begin
        if (!rcc_arst_n) begin
            rcc_ff1 <= 1'b0;
            rcc_ff2 <= 1'b0;
        end else begin
            rcc_ff1 <= 1'b1;
            rcc_ff2 <= rcc_ff1;
        end
    end
    assign rcc_rst_n = rcc_ff2;

    // chip_reset: one cycle after a write of 1 to CHIP_RESET.TRIGGER
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) act_chip_reset <= 1'b0;
        else             act_chip_reset <= (act_chip_reset && !sact_chip_reset) || (wen_chip_reset && chip_reset_trigger);
    end

    // Source activity of the level sources, polarity applied once
    hwp_async_inv u_async_act_por_n (.a(por_n), .y(act_por_n));
    hwp_async_inv u_async_act_resetb (.a(resetb), .y(act_resetb));
    assign act_ndmreset = ndmreset;
    assign act_hart_reset_req_0 = hart_reset_req_0;
    assign act_hart_reset_req_1 = hart_reset_req_1;

    // Pulse sources: a sticky flop set by the input, cleared when the run has started and the input is over
    reg sin1_watchdog_req;
    always_ff @(posedge clk or posedge watchdog_req) begin
        if (watchdog_req) act_watchdog_req <= 1'b1;
        else if ((taken_watchdog_req && !sin_watchdog_req) || !rcc_rst_n) act_watchdog_req <= 1'b0;  // the run has started and the input has been seen over
    end
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            sin1_watchdog_req <= 1'b0;
            sin_watchdog_req <= 1'b0;
            taken_watchdog_req <= 1'b0;
        end else begin
            sin1_watchdog_req <= watchdog_req;  // the input on clk, through two flops
            sin_watchdog_req <= sin1_watchdog_req;
            if (go_watchdog_req) taken_watchdog_req <= 1'b1;  // the run has started: the flop is cleared once the input is over
            else if (taken_watchdog_req && !sin_watchdog_req) taken_watchdog_req <= 1'b0;  // and from then on a pulse is a new request
        end
    end

    reg sin1_dmihardreset_req;
    always_ff @(posedge clk or posedge dmihardreset_req) begin
        if (dmihardreset_req) act_dmihardreset_req <= 1'b1;
        else if ((taken_dmihardreset_req && !sin_dmihardreset_req) || !rcc_rst_n) act_dmihardreset_req <= 1'b0;  // the run has started and the input has been seen over
    end
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            sin1_dmihardreset_req <= 1'b0;
            sin_dmihardreset_req <= 1'b0;
            taken_dmihardreset_req <= 1'b0;
        end else begin
            sin1_dmihardreset_req <= dmihardreset_req;  // the input on clk, through two flops
            sin_dmihardreset_req <= sin1_dmihardreset_req;
            if (go_dmihardreset_req) taken_dmihardreset_req <= 1'b1;  // the run has started: the flop is cleared once the input is over
            else if (taken_dmihardreset_req && !sin_dmihardreset_req) taken_dmihardreset_req <= 1'b0;  // and from then on a pulse is a new request
        end
    end

    // Sources seen on clk through two flops
    reg sync1_por_n;
    reg sync1_resetb;
    reg sync1_watchdog_req;
    reg sync1_ndmreset;
    reg sync1_hart_reset_req_0;
    reg sync1_hart_reset_req_1;
    reg sync1_dmihardreset_req;
    reg sync1_chip_reset;
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            sync1_por_n <= 1'b0;
            sact_por_n <= 1'b0;
            sync1_resetb <= 1'b0;
            sact_resetb <= 1'b0;
            sync1_watchdog_req <= 1'b0;
            sact_watchdog_req <= 1'b0;
            sync1_ndmreset <= 1'b0;
            sact_ndmreset <= 1'b0;
            sync1_hart_reset_req_0 <= 1'b0;
            sact_hart_reset_req_0 <= 1'b0;
            sync1_hart_reset_req_1 <= 1'b0;
            sact_hart_reset_req_1 <= 1'b0;
            sync1_dmihardreset_req <= 1'b0;
            sact_dmihardreset_req <= 1'b0;
            sync1_chip_reset <= 1'b0;
            sact_chip_reset <= 1'b0;
        end else begin
            sync1_por_n <= act_por_n;
            sact_por_n <= sync1_por_n;
            sync1_resetb <= act_resetb;
            sact_resetb <= sync1_resetb;
            sync1_watchdog_req <= act_watchdog_req && !taken_watchdog_req;
            sact_watchdog_req <= sync1_watchdog_req;
            if (go_watchdog_req) begin  // the pulse is taken: its copy in the pipe goes too
                sync1_watchdog_req <= 1'b0;
                sact_watchdog_req <= 1'b0;
            end
            sync1_ndmreset <= act_ndmreset;
            sact_ndmreset <= sync1_ndmreset;
            sync1_hart_reset_req_0 <= act_hart_reset_req_0;
            sact_hart_reset_req_0 <= sync1_hart_reset_req_0;
            sync1_hart_reset_req_1 <= act_hart_reset_req_1;
            sact_hart_reset_req_1 <= sync1_hart_reset_req_1;
            sync1_dmihardreset_req <= act_dmihardreset_req && !taken_dmihardreset_req;
            sact_dmihardreset_req <= sync1_dmihardreset_req;
            if (go_dmihardreset_req) begin  // the pulse is taken: its copy in the pipe goes too
                sync1_dmihardreset_req <= 1'b0;
                sact_dmihardreset_req <= 1'b0;
            end
            sync1_chip_reset <= act_chip_reset;
            sact_chip_reset <= sync1_chip_reset;
        end
    end

    // Requests: sticky, set by an active source, cleared when its run starts
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            req_por_n <= 1'b1;
            req_resetb <= 1'b0;
            req_watchdog_req <= 1'b0;
            req_ndmreset <= 1'b0;
            req_hart_reset_req_0 <= 1'b0;
            req_hart_reset_req_1 <= 1'b0;
            req_dmihardreset_req <= 1'b0;
            req_chip_reset <= 1'b0;
        end else begin
            if (sact_por_n) req_por_n <= 1'b1;
            if (go_por_n) req_por_n <= 1'b0;
            if (sact_resetb) req_resetb <= 1'b1;
            if (go_resetb) req_resetb <= 1'b0;
            if (sact_watchdog_req) req_watchdog_req <= 1'b1;
            if (go_watchdog_req) req_watchdog_req <= 1'b0;
            if (sact_ndmreset) req_ndmreset <= 1'b1;
            if (go_ndmreset) req_ndmreset <= 1'b0;
            if (sact_hart_reset_req_0) req_hart_reset_req_0 <= 1'b1;
            if (go_hart_reset_req_0) req_hart_reset_req_0 <= 1'b0;
            if (sact_hart_reset_req_1) req_hart_reset_req_1 <= 1'b1;
            if (go_hart_reset_req_1) req_hart_reset_req_1 <= 1'b0;
            if (sact_dmihardreset_req) req_dmihardreset_req <= 1'b1;
            if (go_dmihardreset_req) req_dmihardreset_req <= 1'b0;
            if (sact_chip_reset) req_chip_reset <= 1'b1;
            if (go_chip_reset) req_chip_reset <= 1'b0;
        end
    end

    // REASON: a bit is set while its source's request is pending
    assign reason_por_n_set = req_por_n;
    assign reason_resetb_set = req_resetb;
    assign reason_watchdog_req_set = req_watchdog_req;
    assign reason_ndmreset_set = req_ndmreset;
    assign reason_hart_reset_req_0_set = req_hart_reset_req_0;
    assign reason_hart_reset_req_1_set = req_hart_reset_req_1;
    assign reason_dmihardreset_req_set = req_dmihardreset_req;
    assign reason_chip_reset_set = req_chip_reset;

    // Group holds: set by any active source that asserts the group, cleared by the sequencer
    hwp_async_inv u_async_rcc_rst_h (.a(rcc_rst_n), .y(rcc_rst_h));
    wire hset_debug;
    hwp_async_or2 u_async_hset_debug_0 (.a(act_por_n), .b(rcc_rst_h), .y(hset_debug));
    wire hset_debug_dmi;
    wire async_hset_debug_dmi_0;
    hwp_async_or2 u_async_hset_debug_dmi_0 (.a(act_dmihardreset_req), .b(act_por_n), .y(async_hset_debug_dmi_0));
    hwp_async_or2 u_async_hset_debug_dmi_1 (.a(async_hset_debug_dmi_0), .b(rcc_rst_h), .y(hset_debug_dmi));
    wire hset_debug_tck;
    hwp_async_or2 u_async_hset_debug_tck_0 (.a(act_por_n), .b(rcc_rst_h), .y(hset_debug_tck));
    wire hset_watchdog;
    wire async_hset_watchdog_0;
    hwp_async_or2 u_async_hset_watchdog_0 (.a(act_chip_reset), .b(act_ndmreset), .y(async_hset_watchdog_0));
    wire async_hset_watchdog_1;
    hwp_async_or2 u_async_hset_watchdog_1 (.a(act_resetb), .b(act_por_n), .y(async_hset_watchdog_1));
    wire async_hset_watchdog_2;
    hwp_async_or2 u_async_hset_watchdog_2 (.a(async_hset_watchdog_0), .b(async_hset_watchdog_1), .y(async_hset_watchdog_2));
    hwp_async_or2 u_async_hset_watchdog_3 (.a(async_hset_watchdog_2), .b(rcc_rst_h), .y(hset_watchdog));
    wire hset_system;
    wire async_hset_system_0;
    hwp_async_or2 u_async_hset_system_0 (.a(act_chip_reset), .b(act_ndmreset), .y(async_hset_system_0));
    wire async_hset_system_1;
    hwp_async_or2 u_async_hset_system_1 (.a(act_watchdog_req), .b(act_resetb), .y(async_hset_system_1));
    wire async_hset_system_2;
    hwp_async_or2 u_async_hset_system_2 (.a(act_por_n), .b(rcc_rst_h), .y(async_hset_system_2));
    wire async_hset_system_3;
    hwp_async_or2 u_async_hset_system_3 (.a(async_hset_system_0), .b(async_hset_system_1), .y(async_hset_system_3));
    hwp_async_or2 u_async_hset_system_4 (.a(async_hset_system_3), .b(async_hset_system_2), .y(hset_system));
    wire hset_xip;
    wire async_hset_xip_0;
    hwp_async_or2 u_async_hset_xip_0 (.a(act_chip_reset), .b(act_ndmreset), .y(async_hset_xip_0));
    wire async_hset_xip_1;
    hwp_async_or2 u_async_hset_xip_1 (.a(act_watchdog_req), .b(act_resetb), .y(async_hset_xip_1));
    wire async_hset_xip_2;
    hwp_async_or2 u_async_hset_xip_2 (.a(act_por_n), .b(rcc_rst_h), .y(async_hset_xip_2));
    wire async_hset_xip_3;
    hwp_async_or2 u_async_hset_xip_3 (.a(async_hset_xip_0), .b(async_hset_xip_1), .y(async_hset_xip_3));
    hwp_async_or2 u_async_hset_xip_4 (.a(async_hset_xip_3), .b(async_hset_xip_2), .y(hset_xip));
    wire hset_core0;
    wire async_hset_core0_0;
    hwp_async_and2 u_async_hset_core0_0 (.a(fr_core0), .b(fa_core0), .y(async_hset_core0_0));
    wire async_hset_core0_1;
    hwp_async_or2 u_async_hset_core0_1 (.a(act_chip_reset), .b(act_ndmreset), .y(async_hset_core0_1));
    wire async_hset_core0_2;
    hwp_async_or2 u_async_hset_core0_2 (.a(act_watchdog_req), .b(act_resetb), .y(async_hset_core0_2));
    wire async_hset_core0_3;
    hwp_async_or2 u_async_hset_core0_3 (.a(act_por_n), .b(async_hset_core0_0), .y(async_hset_core0_3));
    wire async_hset_core0_4;
    hwp_async_or2 u_async_hset_core0_4 (.a(async_hset_core0_1), .b(async_hset_core0_2), .y(async_hset_core0_4));
    wire async_hset_core0_5;
    hwp_async_or2 u_async_hset_core0_5 (.a(async_hset_core0_3), .b(rcc_rst_h), .y(async_hset_core0_5));
    hwp_async_or2 u_async_hset_core0_6 (.a(async_hset_core0_4), .b(async_hset_core0_5), .y(hset_core0));
    wire hset_core1;
    wire async_hset_core1_0;
    hwp_async_and2 u_async_hset_core1_0 (.a(fr_core1), .b(fa_core1), .y(async_hset_core1_0));
    wire async_hset_core1_1;
    hwp_async_or2 u_async_hset_core1_1 (.a(act_chip_reset), .b(act_ndmreset), .y(async_hset_core1_1));
    wire async_hset_core1_2;
    hwp_async_or2 u_async_hset_core1_2 (.a(act_watchdog_req), .b(act_resetb), .y(async_hset_core1_2));
    wire async_hset_core1_3;
    hwp_async_or2 u_async_hset_core1_3 (.a(act_por_n), .b(async_hset_core1_0), .y(async_hset_core1_3));
    wire async_hset_core1_4;
    hwp_async_or2 u_async_hset_core1_4 (.a(async_hset_core1_1), .b(async_hset_core1_2), .y(async_hset_core1_4));
    wire async_hset_core1_5;
    hwp_async_or2 u_async_hset_core1_5 (.a(async_hset_core1_3), .b(rcc_rst_h), .y(async_hset_core1_5));
    hwp_async_or2 u_async_hset_core1_6 (.a(async_hset_core1_4), .b(async_hset_core1_5), .y(hset_core1));

    always_ff @(posedge clk or posedge hset_debug) begin
        if (hset_debug)      hold_debug <= 1'b1;
        else if (hclr_debug) hold_debug <= 1'b0;
    end

    always_ff @(posedge clk or posedge hset_debug_dmi) begin
        if (hset_debug_dmi)      hold_debug_dmi <= 1'b1;
        else if (hclr_debug_dmi) hold_debug_dmi <= 1'b0;
    end

    always_ff @(posedge clk or posedge hset_debug_tck) begin
        if (hset_debug_tck)      hold_debug_tck <= 1'b1;
        else if (hclr_debug_tck) hold_debug_tck <= 1'b0;
    end

    always_ff @(posedge clk or posedge hset_watchdog) begin
        if (hset_watchdog)      hold_watchdog <= 1'b1;
        else if (hclr_watchdog) hold_watchdog <= 1'b0;
    end

    always_ff @(posedge clk or posedge hset_system) begin
        if (hset_system)      hold_system <= 1'b1;
        else if (hclr_system) hold_system <= 1'b0;
    end

    always_ff @(posedge clk or posedge hset_xip) begin
        if (hset_xip)      hold_xip <= 1'b1;
        else if (hclr_xip) hold_xip <= 1'b0;
    end

    always_ff @(posedge clk or posedge hset_core0) begin
        if (hset_core0)      hold_core0 <= 1'b1;
        else if (hclr_core0) hold_core0 <= 1'b0;
    end

    always_ff @(posedge clk or posedge hset_core1) begin
        if (hset_core1)      hold_core1 <= 1'b1;
        else if (hclr_core1) hold_core1 <= 1'b0;
    end

    // Group resets: asserted by the hold, released two edges of the group's clock later
    wire held_debug = hold_debug;
    reg  [1:0] sync_debug;
    always_ff @(posedge clk or posedge held_debug) begin
        if (held_debug) sync_debug <= 2'b00;
        else            sync_debug <= {sync_debug[0], 1'b1};
    end
    assign rst_n_debug = sync_debug[1];

    wire held_debug_dmi = hold_debug_dmi;
    reg  [1:0] sync_debug_dmi;
    always_ff @(posedge clk or posedge held_debug_dmi) begin
        if (held_debug_dmi) sync_debug_dmi <= 2'b00;
        else                sync_debug_dmi <= {sync_debug_dmi[0], 1'b1};
    end
    assign rst_n_debug_dmi = sync_debug_dmi[1];

    wire held_debug_tck = hold_debug_tck;
    reg  [1:0] sync_debug_tck;
    always_ff @(posedge clk_tck or posedge held_debug_tck) begin
        if (held_debug_tck) sync_debug_tck <= 2'b00;
        else                sync_debug_tck <= {sync_debug_tck[0], 1'b1};
    end
    assign rst_n_debug_tck = sync_debug_tck[1];

    wire held_watchdog = hold_watchdog;
    reg  [1:0] sync_watchdog;
    always_ff @(posedge clk or posedge held_watchdog) begin
        if (held_watchdog) sync_watchdog <= 2'b00;
        else               sync_watchdog <= {sync_watchdog[0], 1'b1};
    end
    assign rst_n_watchdog = sync_watchdog[1];

    wire held_system = hold_system;
    reg  [1:0] sync_system;
    always_ff @(posedge clk or posedge held_system) begin
        if (held_system) sync_system <= 2'b00;
        else             sync_system <= {sync_system[0], 1'b1};
    end
    assign rst_n_system = sync_system[1];
    assign done_system = rst_n_system;

    wire held_xip;
    hwp_async_or2 u_async_held_xip_0 (.a(hold_xip), .b(reset_xip), .y(held_xip));
    reg  [1:0] sync_xip;
    always_ff @(posedge clk or posedge held_xip) begin
        if (held_xip) sync_xip <= 2'b00;
        else          sync_xip <= {sync_xip[0], 1'b1};
    end
    assign rst_n_xip = sync_xip[1];

    wire held_core0;
    wire async_held_core0_0;
    hwp_async_and2 u_async_held_core0_0 (.a(fa_core0), .b(fb_core0), .y(async_held_core0_0));
    hwp_async_or2 u_async_held_core0_1 (.a(hold_core0), .b(async_held_core0_0), .y(held_core0));
    reg  [1:0] sync_core0;
    (* keep *) always_ff @(posedge clk or posedge held_core0) begin // keep on both processes: opt_merge merges a flop into an identical one unless both are kept
        if (held_core0) sync_core0 <= 2'b00;
        else            sync_core0 <= {sync_core0[0], 1'b1};
    end
    reg sync_core0_fence; // rst_n_core0_fence: a copy of the unit's reset for its port fences only: same clock, same clear, one load
    (* keep *) always_ff @(posedge clk or posedge held_core0) begin
        if (held_core0) sync_core0_fence <= 1'b0;
        else            sync_core0_fence <= sync_core0[0];
    end
    assign rst_n_core0 = sync_core0[1];
    assign rst_n_core0_fence = sync_core0_fence;
    assign done_core0 = rst_n_core0;

    wire held_core1;
    wire async_held_core1_0;
    hwp_async_and2 u_async_held_core1_0 (.a(fa_core1), .b(fb_core1), .y(async_held_core1_0));
    hwp_async_or2 u_async_held_core1_1 (.a(hold_core1), .b(async_held_core1_0), .y(held_core1));
    reg  [1:0] sync_core1;
    (* keep *) always_ff @(posedge clk or posedge held_core1) begin // keep on both processes: opt_merge merges a flop into an identical one unless both are kept
        if (held_core1) sync_core1 <= 2'b00;
        else            sync_core1 <= {sync_core1[0], 1'b1};
    end
    reg sync_core1_fence; // rst_n_core1_fence: a copy of the unit's reset for its port fences only: same clock, same clear, one load
    (* keep *) always_ff @(posedge clk or posedge held_core1) begin
        if (held_core1) sync_core1_fence <= 1'b0;
        else            sync_core1_fence <= sync_core1[0];
    end
    assign rst_n_core1 = sync_core1[1];
    assign rst_n_core1_fence = sync_core1_fence;
    assign done_core1 = rst_n_core1;

    // Fence stage of each fenced unit: ask the crossbar, assert when it has answered
    // core0: a partial source or a RESET bit asks; the crossbar answers; then the reset is asserted
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            fq_core0 <= 1'b0;
            fa_core0 <= 1'b0;
            fr_core0 <= 1'b0;
            fb_core0 <= 1'b0;
        end else begin
            if (sact_hart_reset_req_0 || reset_core0) fq_core0 <= 1'b1;
            else if (fa_core0 && rst_n_core0) fq_core0 <= 1'b0;
            if (fa_core0 && rst_n_core0) fa_core0 <= 1'b0;
            else if (fq_core0 && fence_ack_core0) fa_core0 <= 1'b1;
            if (sact_hart_reset_req_0) fr_core0 <= 1'b1;
            else if (fa_core0) fr_core0 <= 1'b0;
            if (reset_core0) fb_core0 <= 1'b1;
            else if (fa_core0) fb_core0 <= 1'b0;
        end
    end
    assign fence_req_core0 = fq_core0;

    // core1: a partial source or a RESET bit asks; the crossbar answers; then the reset is asserted
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            fq_core1 <= 1'b0;
            fa_core1 <= 1'b0;
            fr_core1 <= 1'b0;
            fb_core1 <= 1'b0;
        end else begin
            if (sact_hart_reset_req_1 || reset_core1) fq_core1 <= 1'b1;
            else if (fa_core1 && rst_n_core1) fq_core1 <= 1'b0;
            if (fa_core1 && rst_n_core1) fa_core1 <= 1'b0;
            else if (fq_core1 && fence_ack_core1) fa_core1 <= 1'b1;
            if (sact_hart_reset_req_1) fr_core1 <= 1'b1;
            else if (fa_core1) fr_core1 <= 1'b0;
            if (reset_core1) fb_core1 <= 1'b1;
            else if (fa_core1) fb_core1 <= 1'b0;
        end
    end
    assign fence_req_core1 = fq_core1;

    // dma0: a partial source or a RESET bit asks; the crossbar answers; then the reset is asserted
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            fq_dma0 <= 1'b1;
            fa_dma0 <= 1'b1;
            fb_dma0 <= 1'b1;
        end else begin
            if (sw_seen) fq_dma0 <= 1'b1; else if (1'b0 || reset_dma0) fq_dma0 <= 1'b1;
            else if (fa_dma0 && rst_n_dma0) fq_dma0 <= 1'b0;
            if (sw_seen) fa_dma0 <= 1'b1; else if (fa_dma0 && rst_n_dma0) fa_dma0 <= 1'b0;
            else if (fq_dma0 && fence_ack_dma0) fa_dma0 <= 1'b1;
            if (sw_seen) fb_dma0 <= 1'b1; else if (reset_dma0) fb_dma0 <= 1'b1;
            else if (fa_dma0) fb_dma0 <= 1'b0;
        end
    end
    assign fence_req_dma0 = fq_dma0;

    // mlacc0: a partial source or a RESET bit asks; the crossbar answers; then the reset is asserted
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            fq_mlacc0 <= 1'b1;
            fa_mlacc0 <= 1'b1;
            fb_mlacc0 <= 1'b1;
        end else begin
            if (sw_seen) fq_mlacc0 <= 1'b1; else if (1'b0 || reset_mlacc0) fq_mlacc0 <= 1'b1;
            else if (fa_mlacc0 && rst_n_mlacc0) fq_mlacc0 <= 1'b0;
            if (sw_seen) fa_mlacc0 <= 1'b1; else if (fa_mlacc0 && rst_n_mlacc0) fa_mlacc0 <= 1'b0;
            else if (fq_mlacc0 && fence_ack_mlacc0) fa_mlacc0 <= 1'b1;
            if (sw_seen) fb_mlacc0 <= 1'b1; else if (reset_mlacc0) fb_mlacc0 <= 1'b1;
            else if (fa_mlacc0) fb_mlacc0 <= 1'b0;
        end
    end
    assign fence_req_mlacc0 = fq_mlacc0;

    // reset_software sources: active at once, and seen on clk
    wire async_sw_act_0;
    hwp_async_or2 u_async_sw_act_0 (.a(act_por_n), .b(act_resetb), .y(async_sw_act_0));
    wire async_sw_act_1;
    hwp_async_or2 u_async_sw_act_1 (.a(act_watchdog_req), .b(act_ndmreset), .y(async_sw_act_1));
    wire async_sw_act_2;
    hwp_async_or2 u_async_sw_act_2 (.a(async_sw_act_0), .b(async_sw_act_1), .y(async_sw_act_2));
    hwp_async_or2 u_async_sw_act_3 (.a(async_sw_act_2), .b(act_chip_reset), .y(sw_act));
    assign sw_seen = sact_por_n || sact_resetb || sact_watchdog_req || sact_ndmreset || sact_chip_reset;

    // sw_hold: set at once by a reset_software source, cleared once the RESET bits are loaded
    // sw_hold: set at once by a source, cleared one clk after the RESET bits loaded (the set wins): a hand flop, the set and the reset are its two asynchronous controls
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) sw_seen_d <= 1'b0;
        else             sw_seen_d <= sw_seen || taken_watchdog_req;
    end
    hwp_async_dffsr u_async_ff_sw_hold (.clk(clk), .d(sw_hold & ~sw_seen_d), .s(sw_act), .r(rcc_rst_h), .q(sw_hold));

    // RESET bits: set by the software sources for a peripheral, cleared for a core
    assign reset_psme0_reset = sw_seen;
    assign reset_psml0_reset = sw_seen;
    assign reset_psmshr0_reset = sw_seen;
    assign reset_uart0_reset = sw_seen;
    assign reset_spi0_reset = sw_seen;
    assign reset_timer0_reset = sw_seen;
    assign reset_dma0_reset = sw_seen;
    assign reset_core0_boot = 1'b1;  // boot core: clears itself one cycle after it is written
    assign reset_core0_reset = sw_seen;
    assign reset_core1_boot = 1'b0;
    assign reset_core1_reset = sw_seen;
    assign reset_adc0_reset = sw_seen;
    assign reset_xip_boot = 1'b0;
    assign reset_xip_reset = sw_seen;
    assign reset_mlacc0_reset = sw_seen;
    assign reset_uart1_reset = sw_seen;
    assign reset_spi1_reset = sw_seen;
    assign reset_i2c0_reset = sw_seen;

    // Clock mux: the source chosen by SRC, out-of-range values ignored
    // clk: the level of the pad strap_clk, latched while the power-on reset is held (rcc_arst_n, the raw por: it needs no clock, which a dead boot source would not give) and closed at its release
    always_latch begin
        if (!rcc_arst_n) bootl_clk = strap_clk;
    end
    assign bootx_clk = bootl_clk ? 1'd0 : 1'd1;  // open: clk_pin, grounded: rosc
    assign clk_clk_ctrl_boot = bootx_clk;  // BOOT of CLK_CLK_CTRL
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) bootld_clk <= 1'b1;
        else bootld_clk <= 1'b0;
    end
    // clk: the reset while the latch is high and while it is low, the set and the clear of the flops that reset to the pick (hand flops: a reset to a signal is an asynchronous load no library maps)
    wire async_ln_st_clk;
    hwp_async_inv u_async_ln_st_clk (.a(bootl_clk), .y(async_ln_st_clk));
    wire aset_hi_clk;
    hwp_async_and2 u_async_aset_hi_clk_0 (.a(rcc_rst_h), .b(bootl_clk), .y(aset_hi_clk));
    wire aset_lo_clk;
    hwp_async_and2 u_async_aset_lo_clk_0 (.a(rcc_rst_h), .b(async_ln_st_clk), .y(aset_lo_clk));
    assign clk_clk_ctrl_src_taken = bootld_clk;  // SRC takes the picked index on the first edge after the reset
    assign clk_clk_ctrl_src_taken_next = bootx_clk;
    assign clk_clk_ctrl_src_reset = sw_seen;
    assign clk_clk_ctrl_src_reset_next = bootx_clk;  // strap: the index the pad picked at power-on
    // sel_clk: the source in use resets to the pick: hand flops per bit; it follows SRC once bootld_clk is down
    hwp_async_dffsr u_async_ff_sel_clk (.clk(clk), .d((!bootld_clk) ? clk_clk_ctrl_src : sel_clk), .s(aset_lo_clk), .r(aset_hi_clk), .q(sel_clk));

    // Clock mux: a source should run when chosen and every other one is off
    assign want_clk_0 = (sel_clk == 1'd0) && !(en_clk_1 || en1_clk_1);
    assign want_clk_1 = (sel_clk == 1'd1) && !(en_clk_0 || en1_clk_0);

    // Clock mux: the enable of each source, two flops on that source's falling edge
    // en1_clk_0, en_clk_0: the reset sets or clears them by the pick of the strap: hand flops on the falling edge of clk_pin
    hwp_async_dffsr_n u_async_ff_en1_clk_0 (.clk(clk_pin), .d(want_clk_0), .s(aset_hi_clk), .r(aset_lo_clk), .q(en1_clk_0));
    hwp_async_dffsr_n u_async_ff_en_clk_0 (.clk(clk_pin), .d(en1_clk_0), .s(aset_hi_clk), .r(aset_lo_clk), .q(en_clk_0));
    // en1_clk_1, en_clk_1: the reset sets or clears them by the pick of the strap: hand flops on the falling edge of rosc
    hwp_async_dffsr_n u_async_ff_en1_clk_1 (.clk(rosc), .d(want_clk_1), .s(aset_lo_clk), .r(aset_hi_clk), .q(en1_clk_1));
    hwp_async_dffsr_n u_async_ff_en_clk_1 (.clk(rosc), .d(en1_clk_1), .s(aset_lo_clk), .r(aset_hi_clk), .q(en_clk_1));

    // Clock mux: the gates, and the clock of the domain as their OR
    clk_gate u_gate_clk_0 (
        .clk(clk_pin),
        .en(en_clk_0),
        .gclk(gclk_clk_0)
    );
    clk_gate u_gate_clk_1 (
        .clk(rosc),
        .en(en_clk_1),
        .gclk(gclk_clk_1)
    );
    clk_gate u_div_clk (
        .clk(mclk_clk),
        .en(den_clk),
        .gclk(clk_clk)
    );

    clk_gate u_co_gate_0 (
        .clk(clk_pin),
        .en(co_en_0),
        .gclk(co_gclk_0)
    );
    clk_gate u_co_gate_1 (
        .clk(tck_pin),
        .en(co_en_1),
        .gclk(co_gclk_1)
    );
    clk_gate u_co_gate_2 (
        .clk(rosc),
        .en(co_en_2),
        .gclk(co_gclk_2)
    );
    clk_gate u_co_gate_3 (
        .clk(clk_clk),
        .en(co_en_3),
        .gclk(co_gclk_3)
    );
    clk_gate u_co_gate_4 (
        .clk(clk_tck),
        .en(co_en_4),
        .gclk(co_gclk_4)
    );
    assign mclk_clk = |{gclk_clk_1, gclk_clk_0};

    // Clock divider: a DIV field per source, the one that runs, a counter on the muxed clock restarted by the gap of a switch and the enable of the gate that passes one pulse in DIV
    // clk: DIV_<SOURCE> of CLK_CLK_DIV, one per source; a write outside 1..4 is answered with ERROR by the register zone and changes nothing; a reset_software source forces every field to its own reset value
    assign clk_clk_div_div_clk_pin_reset = sw_seen;
    assign clk_clk_div_div_clk_pin_reset_next = 3'd1;  // clk_pin
    assign clk_clk_div_div_rosc_reset = sw_seen;
    assign clk_clk_div_div_rosc_reset_next = 3'd2;  // rosc
    assign clk_clk_ctrl_div = (|clk_clk_selected_selected) ? (({3{clk_clk_selected_selected[0]}} & clk_clk_div_div_clk_pin) | ({3{clk_clk_selected_selected[1]}} & clk_clk_div_div_rosc)) : ((sel_clk == 1'd0) ? clk_clk_div_div_clk_pin : clk_clk_div_div_rosc);  // CLK_CLK_CTRL.DIV: the divider of the source that runs, read only
    assign dlv_clk = ({3{en_clk_0}} & clk_clk_div_div_clk_pin) | ({3{en_clk_1}} & clk_clk_div_div_rosc);  // the divider of the source whose gate is enabled
    // the restart: the reset, and a gap with no source enabled, clear the count, the flag and the hold of the gate (hand cells: one enable changes at a time)
    wire drst_n_clk;
    wire async_drst_n_clk_0;
    hwp_async_or2 u_async_drst_n_clk_0 (.a(en_clk_0), .b(en_clk_1), .y(async_drst_n_clk_0));
    hwp_async_and2 u_async_drst_n_clk_1 (.a(rcc_rst_n), .b(async_drst_n_clk_0), .y(drst_n_clk));
    assign dfirst_clk = !dran_clk;  // the first pulse of the muxed clock after a restart takes its period from the divider of the source now enabled
    assign dwrap_clk = ({1'b0, dcnt_clk} + 4'd1) >= {1'b0, dfirst_clk ? dlv_clk : dnt_clk};  // the pulse now ending is the last of the period
    always_ff @(posedge mclk_clk or negedge drst_n_clk) begin
        if (!drst_n_clk) begin
            dcnt_clk <= 3'd0;
            dnt_clk <= 3'd1;
            dran_clk <= 1'b0;
        end else begin
            dran_clk <= 1'b1;
            if (dwrap_clk) dcnt_clk <= 3'd0;
            else dcnt_clk <= dcnt_clk + 3'd1;
            if (dfirst_clk || dwrap_clk) dnt_clk <= dlv_clk;  // the divider of the source that runs is taken at the first pulse and at the wrap only: a change of its field starts at a period boundary
        end
    end
    // the enable of the gate: the inverse of a flop on the falling edge, so it changes only while the muxed clock is low; high while the count is 0, the next pulse passes; the restart opens it for the first pulse of a source
    always_ff @(negedge mclk_clk or negedge drst_n_clk) begin
        if (!drst_n_clk) dhold_clk <= 1'b0;
        else dhold_clk <= (dcnt_clk != 3'd0);
    end
    assign den_clk = !dhold_clk;

    // Clock mux: SELECTED, the enables seen on clk through two flops
    // stat1_clk, stat2_clk: reset to the one-hot of the pick: hand flops per bit
    hwp_async_dffsr u_async_ff_stat1_clk_0 (.clk(clk), .d(en_clk_0), .s(aset_hi_clk), .r(aset_lo_clk), .q(stat1_clk[0]));
    hwp_async_dffsr u_async_ff_stat1_clk_1 (.clk(clk), .d(en_clk_1), .s(aset_lo_clk), .r(aset_hi_clk), .q(stat1_clk[1]));
    hwp_async_dffsr u_async_ff_stat2_clk_0 (.clk(clk), .d(stat1_clk[0]), .s(aset_hi_clk), .r(aset_lo_clk), .q(stat2_clk[0]));
    hwp_async_dffsr u_async_ff_stat2_clk_1 (.clk(clk), .d(stat1_clk[1]), .s(aset_lo_clk), .r(aset_hi_clk), .q(stat2_clk[1]));
    assign clk_clk_selected_selected = stat2_clk;

    // Monitor: a prescaler on each source's own clock
    always_ff @(negedge clk_pin or negedge rcc_rst_n) begin
        if (!rcc_rst_n) pre_clk_0 <= 8'd0;
        else pre_clk_0 <= pre_clk_0 + 8'd1;
    end
    always_ff @(negedge rosc or negedge rcc_rst_n) begin
        if (!rcc_rst_n) pre_clk_1 <= 8'd0;
        else pre_clk_1 <= pre_clk_1 + 8'd1;
    end

    // Monitor: the watched bit of each judged source, synchronised on the judge's clock
    always_ff @(negedge rosc or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            tsync_clk_0_1 <= 3'b000;
        end else begin
            tsync_clk_0_1 <= {tsync_clk_0_1[1:0], pre_clk_0[7]};
        end
    end
    always_ff @(negedge clk_pin or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            tsync_clk_1_0 <= 3'b000;
        end else begin
            tsync_clk_1_0 <= {tsync_clk_1_0[1:0], pre_clk_1[3]};
        end
    end

    // Monitor: a judge counts the flips of a source and calls it present, a LOST verdict clears both
    wire async_ln_scnt_clk_0_1;
    hwp_async_inv u_async_ln_scnt_clk_0_1 (.a(lostv_clk[0]), .y(async_ln_scnt_clk_0_1));
    wire arst_n_scnt_clk_0_1;
    hwp_async_and2 u_async_arst_n_scnt_clk_0_1_0 (.a(rcc_rst_n), .b(async_ln_scnt_clk_0_1), .y(arst_n_scnt_clk_0_1));
    always_ff @(negedge rosc or negedge arst_n_scnt_clk_0_1) begin
        if (!arst_n_scnt_clk_0_1) begin
            scnt_clk_0_1 <= 11'd0;
            pflag_clk_0_1 <= 1'b0;
        end else begin
            if (scnt_clk_0_1 == 11'd1024) pflag_clk_0_1 <= 1'b1;
            else if (tsync_clk_0_1[1] != tsync_clk_0_1[2]) scnt_clk_0_1 <= scnt_clk_0_1 + 11'd1;
        end
    end
    wire async_ln_scnt_clk_1_0;
    hwp_async_inv u_async_ln_scnt_clk_1_0 (.a(lostv_clk[1]), .y(async_ln_scnt_clk_1_0));
    wire arst_n_scnt_clk_1_0;
    hwp_async_and2 u_async_arst_n_scnt_clk_1_0_0 (.a(rcc_rst_n), .b(async_ln_scnt_clk_1_0), .y(arst_n_scnt_clk_1_0));
    always_ff @(negedge clk_pin or negedge arst_n_scnt_clk_1_0) begin
        if (!arst_n_scnt_clk_1_0) begin
            scnt_clk_1_0 <= 11'd0;
            pflag_clk_1_0 <= 1'b0;
        end else begin
            if (scnt_clk_1_0 == 11'd1024) pflag_clk_1_0 <= 1'b1;
            else if (tsync_clk_1_0[1] != tsync_clk_1_0[2]) scnt_clk_1_0 <= scnt_clk_1_0 + 11'd1;
        end
    end

    // Monitor: a judge marks a source lost after cycles without a flip, until the next flip
    always_ff @(negedge rosc or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            larm_clk_0_1 <= 1'b0;
            lcnt_clk_0_1 <= 11'd0;
            lflag_clk_0_1 <= 1'b0;
            lpend_clk_0_1 <= 1'b0;
            ldirt_clk_0_1 <= 1'b0;
            lack_clk_0_1 <= 2'b00;
        end else begin
            if (tsync_clk_0_1[1] != tsync_clk_0_1[2]) begin
                larm_clk_0_1 <= 1'b1;
                lcnt_clk_0_1 <= 11'd0;
                lflag_clk_0_1 <= 1'b0;  // the source runs again: the verdict goes by itself
            end else if (larm_clk_0_1) begin
                if (lcnt_clk_0_1 == 11'd1023) begin
                    larm_clk_0_1 <= 1'b0;
                    lcnt_clk_0_1 <= 11'd0;
                    lflag_clk_0_1 <= 1'b1;
                end else lcnt_clk_0_1 <= lcnt_clk_0_1 + 11'd1;
            end
            // the event of LOST: a four-phase request and acknowledge with clk, a verdict is recorded in the edge it rises (pend, or dirty while a round is under way)
            lack_clk_0_1 <= {lack_clk_0_1[0], ltsn_clk_0_1[2]};
            if (lpend_clk_0_1) begin
                if (lack_clk_0_1[1]) lpend_clk_0_1 <= 1'b0;  // clk has seen the request
                if ((!(tsync_clk_0_1[1] != tsync_clk_0_1[2]) && larm_clk_0_1 && lcnt_clk_0_1 == 11'd1023)) ldirt_clk_0_1 <= 1'b1;
            end else if (!lack_clk_0_1[1] && (ldirt_clk_0_1 || (!(tsync_clk_0_1[1] != tsync_clk_0_1[2]) && larm_clk_0_1 && lcnt_clk_0_1 == 11'd1023))) begin  // idle, and clk has dropped the acknowledge: a round
                lpend_clk_0_1 <= 1'b1;
                ldirt_clk_0_1 <= 1'b0;
            end else if ((!(tsync_clk_0_1[1] != tsync_clk_0_1[2]) && larm_clk_0_1 && lcnt_clk_0_1 == 11'd1023)) ldirt_clk_0_1 <= 1'b1;
        end
    end
    always_ff @(negedge clk_pin or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            larm_clk_1_0 <= 1'b0;
            lcnt_clk_1_0 <= 10'd0;
            lflag_clk_1_0 <= 1'b0;
            lpend_clk_1_0 <= 1'b0;
            ldirt_clk_1_0 <= 1'b0;
            lack_clk_1_0 <= 2'b00;
        end else begin
            if (tsync_clk_1_0[1] != tsync_clk_1_0[2]) begin
                larm_clk_1_0 <= 1'b1;
                lcnt_clk_1_0 <= 10'd0;
                lflag_clk_1_0 <= 1'b0;  // the source runs again: the verdict goes by itself
            end else if (larm_clk_1_0) begin
                if (lcnt_clk_1_0 == 10'd799) begin
                    larm_clk_1_0 <= 1'b0;
                    lcnt_clk_1_0 <= 10'd0;
                    lflag_clk_1_0 <= 1'b1;
                end else lcnt_clk_1_0 <= lcnt_clk_1_0 + 10'd1;
            end
            // the event of LOST: a four-phase request and acknowledge with clk, a verdict is recorded in the edge it rises (pend, or dirty while a round is under way)
            lack_clk_1_0 <= {lack_clk_1_0[0], ltsn_clk_1_0[2]};
            if (lpend_clk_1_0) begin
                if (lack_clk_1_0[1]) lpend_clk_1_0 <= 1'b0;  // clk has seen the request
                if ((!(tsync_clk_1_0[1] != tsync_clk_1_0[2]) && larm_clk_1_0 && lcnt_clk_1_0 == 10'd799)) ldirt_clk_1_0 <= 1'b1;
            end else if (!lack_clk_1_0[1] && (ldirt_clk_1_0 || (!(tsync_clk_1_0[1] != tsync_clk_1_0[2]) && larm_clk_1_0 && lcnt_clk_1_0 == 10'd799))) begin  // idle, and clk has dropped the acknowledge: a round
                lpend_clk_1_0 <= 1'b1;
                ldirt_clk_1_0 <= 1'b0;
            end else if ((!(tsync_clk_1_0[1] != tsync_clk_1_0[2]) && larm_clk_1_0 && lcnt_clk_1_0 == 10'd799)) ldirt_clk_1_0 <= 1'b1;
        end
    end

    // Monitor: the flags of a source over its judges, AVAILABLE, LOST, READY and the lines
    assign countedv_clk[0] = |{pflag_clk_0_1};
    assign lostv_clk[0] = lflag_clk_0_1;
    assign countedv_clk[1] = |{pflag_clk_1_0};
    assign lostv_clk[1] = lflag_clk_1_0;
    assign availv_clk = ~lostv_clk & (countedv_clk | bforce_clk);  // AVAILABLE: counted by a judge, or the boot source until a judge calls it lost, and no lost verdict
    assign clk_clk_available_available = pseen2_clk;
    assign clk_clk_lost_lost_set = {|{(ltsn_clk_1_0[1] & ~ltsn_clk_1_0[2])}, |{(ltsn_clk_0_1[1] & ~ltsn_clk_0_1[2])}};  // the request of a judge rose on clk (a four-phase handshake with the judge): LOST is an event no short verdict hides
    assign lost_clk = clk_clk_lost_lost;  // one interrupt line per source
    assign lost_now_clk = lostv_clk;  // the live lost verdict, ASYNCHRONOUS to every clock (no flop or logic of any clock behind it; glitch-free: an asynchronous set may use it, adr/rcc-lost-now/)
    assign clk_clk_ready_ready_set = pseen2_clk & ~pseen3_clk;  // a rising edge of AVAILABLE seen on clk, the boot source's forced bit not (the flops reset to it)
    assign ready_clk = clk_clk_ready_ready;  // one interrupt line per source that became available
    assign lost_evt = clk_clk_lost_lost_set;  // a one-clk pulse in the cycle LOST[x] is set: the event, not the level

    // Monitor: the forced bit of the boot source, and the flags seen on clk
    hwp_async_dffsr u_async_ff_bforce_clk_0 (.clk(clk), .d(bforce_clk_0 & ~clk_clk_lost_lost_set[0]), .s(aset_hi_clk), .r(aset_lo_clk), .q(bforce_clk_0));
    hwp_async_dffsr u_async_ff_bforce_clk_1 (.clk(clk), .d(bforce_clk_1 & ~clk_clk_lost_lost_set[1]), .s(aset_lo_clk), .r(aset_hi_clk), .q(bforce_clk_1));
    assign bforce_clk = {bforce_clk_1, bforce_clk_0};
    // pseen1_clk, pseen2_clk, pseen3_clk: reset to the one-hot of the pick: hand flops per bit
    hwp_async_dffsr u_async_ff_pseen1_clk_0 (.clk(clk), .d(availv_clk[0]), .s(aset_hi_clk), .r(aset_lo_clk), .q(pseen1_clk[0]));
    hwp_async_dffsr u_async_ff_pseen1_clk_1 (.clk(clk), .d(availv_clk[1]), .s(aset_lo_clk), .r(aset_hi_clk), .q(pseen1_clk[1]));
    hwp_async_dffsr u_async_ff_pseen2_clk_0 (.clk(clk), .d(pseen1_clk[0]), .s(aset_hi_clk), .r(aset_lo_clk), .q(pseen2_clk[0]));
    hwp_async_dffsr u_async_ff_pseen2_clk_1 (.clk(clk), .d(pseen1_clk[1]), .s(aset_lo_clk), .r(aset_hi_clk), .q(pseen2_clk[1]));
    hwp_async_dffsr u_async_ff_pseen3_clk_0 (.clk(clk), .d(pseen2_clk[0]), .s(aset_hi_clk), .r(aset_lo_clk), .q(pseen3_clk[0]));
    hwp_async_dffsr u_async_ff_pseen3_clk_1 (.clk(clk), .d(pseen2_clk[1]), .s(aset_lo_clk), .r(aset_hi_clk), .q(pseen3_clk[1]));
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            ltsn_clk_0_1 <= 3'b000;
            ltsn_clk_1_0 <= 3'b000;
        end else begin
            ltsn_clk_0_1 <= {ltsn_clk_0_1[1:0], lpend_clk_0_1};
            ltsn_clk_1_0 <= {ltsn_clk_1_0[1:0], lpend_clk_1_0};
        end
    end

    // Range window: a count of the judged source's flips per window of the judge's cycles, bounds from registers, M bad windows in a row set a bit of RANGE
    // clk_pin_rosc: clk_pin and rosc (rosc judged by clk_pin), window 4096 cycles of clk_pin, flips of bit 3 of its prescaler, band 19..1025 at reset
    // LO and HI cross to the judge by a four-phase request and acknowledge: a write sets dirty; req rises when dirty is set and the last round is over (ack seen low), clearing dirty; req falls when ack is seen high.
    // A write during a round leaves dirty set, so another round follows and the judge always ends with the last pair.
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            w0_dirty_clk <= 1'b0;
            w0_req_clk <= 1'b0;
            w0_acks_clk <= 2'b00;
        end else begin
            w0_acks_clk <= {w0_acks_clk[0], w0_ack_clk};
            if (wen_clk_clk_range_lo_clk_pin_rosc || wen_clk_clk_range_hi_clk_pin_rosc) w0_dirty_clk <= 1'b1;
            if (w0_dirty_clk && !w0_req_clk && !w0_acks_clk[1]) begin
                w0_req_clk <= 1'b1;
                w0_dirty_clk <= wen_clk_clk_range_lo_clk_pin_rosc || wen_clk_clk_range_hi_clk_pin_rosc;  // a write in this very cycle needs another round
            end else if (w0_req_clk && w0_acks_clk[1]) w0_req_clk <= 1'b0;
        end
    end
    assign w0_fln_clk = {1'b0, w0_fl_clk} + {13'd0, tsync_clk_1_0[1] != tsync_clk_1_0[2]};  // the flips of the window with this cycle's
    assign w0_end_clk = w0_cyc_clk == 13'd4095;  // the last cycle of the window
    assign w0_bad_clk = w0_fln_clk < {1'b0, w0_lo_clk} || w0_fln_clk > {1'b0, w0_hi_clk};  // a bad window: the flips are outside LO..HI
    always_ff @(negedge clk_pin or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            w0_rsy_clk <= 3'b000;
            w0_ack_clk <= 1'b0;
            w0_lo_clk <= 14'd19;
            w0_hi_clk <= 14'd1025;
            w0_cyc_clk <= 13'd0;
            w0_fl_clk <= 13'd0;
            w0_row_clk <= 5'd0;
            w0_rtog_clk <= 1'b0;
        end else begin
            w0_rsy_clk <= {w0_rsy_clk[1:0], w0_req_clk};
            if (!w0_rsy_clk[1]) w0_ack_clk <= 1'b0;
            if (w0_rsy_clk[1] && !w0_rsy_clk[2]) begin  // req rose: take the pair, start again, acknowledge
                w0_ack_clk <= 1'b1;
                w0_lo_clk <= clk_clk_range_lo_clk_pin_rosc_lo;
                w0_hi_clk <= clk_clk_range_hi_clk_pin_rosc_hi;
                w0_cyc_clk <= 13'd0;
                w0_fl_clk <= 13'd0;
                w0_row_clk <= 5'd0;
            end else if (!pflag_clk_1_0 || lostv_clk[1] || lostv_clk[0]) begin  // the pair is not armed, or a source of it is lost: no window
                w0_cyc_clk <= 13'd0;
                w0_fl_clk <= 13'd0;
                w0_row_clk <= 5'd0;
            end else if (w0_end_clk) begin
                w0_cyc_clk <= 13'd0;
                w0_fl_clk <= 13'd0;
                if (!w0_bad_clk) w0_row_clk <= 5'd0;
                else if (w0_row_clk != 5'd4) begin
                    w0_row_clk <= w0_row_clk + 5'd1;
                    if (w0_row_clk == 5'd3) w0_rtog_clk <= ~w0_rtog_clk;  // the verdict: an event, as LOST
                end
            end else begin
                w0_cyc_clk <= w0_cyc_clk + 13'd1;
                w0_fl_clk <= w0_fln_clk[0+:13];
            end
        end
    end
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) w0_seen_clk <= 3'b000;
        else w0_seen_clk <= {w0_seen_clk[1:0], w0_rtog_clk};
    end
    assign clk_clk_range_clk_pin_rosc_set = w0_seen_clk[1] != w0_seen_clk[2];  // a change of the toggle of the judge seen on clk: the bit of the pair is set
    assign range_clk = {clk_clk_range_clk_pin_rosc};  // one interrupt line per pair

    // Tick: an accumulator on clk gives a one-cycle enable every microsecond, from the row of the running source
    assign trow_clk = ({12{stat2_clk[0]}} & cycles_clk_pin_cycles) | ({12{stat2_clk[1]}} & cycles_rosc_cycles);  // the row of the source that runs
    assign tdv_clk = clk_clk_ctrl_div;  // DIV, as the divider of the domain has it
    assign tstp_clk = {6'd0, tdv_clk, 4'd0};  // 16 * DIV sixteenths of a source cycle a clock
    assign tchg_clk = (trow_clk != trowq_clk) || (tdv_clk != tdvq_clk);  // a switch of the source, a write of a row or of DIV
    assign teff_clk = ({1'b0, trow_clk} < tstp_clk) ? tstp_clk : {1'b0, trow_clk};  // a row below 16 * DIV ticks every clock
    assign tsum_clk = tacc_clk + tstp_clk;
    assign thit_clk = (tsum_clk >= teff_clk) && !tchg_clk;
    assign trem_clk = tsum_clk - teff_clk;
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            tacc_clk <= 13'd0;
            tq_clk <= 1'b0;
            trowq_clk <= 12'd0;
            tdvq_clk <= 3'd0;
        end else begin
            trowq_clk <= trow_clk;
            tdvq_clk <= tdv_clk;
            tq_clk <= thit_clk;
            tacc_clk <= tchg_clk ? 13'd0 : (thit_clk ? trem_clk : tsum_clk);
        end
    end
    assign tick_clk = tq_clk;

    // CLK_MEAS: the flips of one prescaler bit per clock seen on clk, a window of REF flips, a count of SRC flips
    assign meas_done = clk_meas_status_done;  // one interrupt line
    assign meas_start = wen_clk_meas_ctrl && clk_meas_ctrl_start;  // a write of 1 to CLK_MEAS_CTRL.START
    assign meas_abort = wen_clk_meas_ctrl && clk_meas_ctrl_abort;  // a write of 1 to CLK_MEAS_CTRL.ABORT
    assign clk_meas_status_busy = meas_busy;

    // per clock: a prescaler on the clock itself when no judge has one, and its bit k through two flops on clk
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) meas_sy_clk_pin <= 3'b000;
        else meas_sy_clk_pin <= {meas_sy_clk_pin[1:0], pre_clk_0[7]};
    end
    assign meas_fl_clk_pin = meas_sy_clk_pin[1] != meas_sy_clk_pin[2];  // k = 7: a flip every 2^7 cycles of clk_pin
    always_ff @(negedge tck_pin or negedge rcc_rst_n) begin
        if (!rcc_rst_n) meas_pre_tck_pin <= 6'd0;
        else meas_pre_tck_pin <= meas_pre_tck_pin + 6'd1;
    end
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) meas_sy_tck_pin <= 3'b000;
        else meas_sy_tck_pin <= {meas_sy_tck_pin[1:0], meas_pre_tck_pin[5]};
    end
    assign meas_fl_tck_pin = meas_sy_tck_pin[1] != meas_sy_tck_pin[2];  // k = 5: a flip every 2^5 cycles of tck_pin
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) meas_sy_rosc <= 3'b000;
        else meas_sy_rosc <= {meas_sy_rosc[1:0], pre_clk_1[7]};
    end
    assign meas_fl_rosc = meas_sy_rosc[1] != meas_sy_rosc[2];  // k = 7: a flip every 2^7 cycles of rosc
    always_ff @(negedge clk_clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) meas_pre_clk_clk <= 8'd0;
        else meas_pre_clk_clk <= meas_pre_clk_clk + 8'd1;
    end
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) meas_sy_clk_clk <= 3'b000;
        else meas_sy_clk_clk <= {meas_sy_clk_clk[1:0], meas_pre_clk_clk[7]};
    end
    assign meas_fl_clk_clk = meas_sy_clk_clk[1] != meas_sy_clk_clk[2];  // k = 7: a flip every 2^7 cycles of clk_clk
    always_ff @(negedge clk_tck or negedge rcc_rst_n) begin
        if (!rcc_rst_n) meas_pre_clk_tck <= 6'd0;
        else meas_pre_clk_tck <= meas_pre_clk_tck + 6'd1;
    end
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) meas_sy_clk_tck <= 3'b000;
        else meas_sy_clk_tck <= {meas_sy_clk_tck[1:0], meas_pre_clk_tck[5]};
    end
    assign meas_fl_clk_tck = meas_sy_clk_tck[1] != meas_sy_clk_tck[2];  // k = 5: a flip every 2^5 cycles of clk_tck

    assign meas_rfl = (meas_ref_q == 8'd0) ? meas_fl_clk_pin : (meas_ref_q == 8'd1) ? meas_fl_tck_pin : (meas_ref_q == 8'd2) ? meas_fl_rosc : (meas_ref_q == 8'd3) ? meas_fl_clk_clk : (meas_ref_q == 8'd4) ? meas_fl_clk_tck : 1'b0;
    assign meas_sfl = (meas_src_q == 8'd0) ? meas_fl_clk_pin : (meas_src_q == 8'd1) ? meas_fl_tck_pin : (meas_src_q == 8'd2) ? meas_fl_rosc : (meas_src_q == 8'd3) ? meas_fl_clk_clk : (meas_src_q == 8'd4) ? meas_fl_clk_tck : 1'b0;
    assign meas_nv = (meas_n_q == 24'd0) ? 25'd16777216 : {1'b0, meas_n_q};  // N = 0 is 2^24 cycles
    assign meas_tgt = (meas_ref_q == 8'd0) ? ((meas_nv + 25'd127) >> 7) : (meas_ref_q == 8'd1) ? ((meas_nv + 25'd31) >> 5) : (meas_ref_q == 8'd2) ? ((meas_nv + 25'd127) >> 7) : (meas_ref_q == 8'd3) ? ((meas_nv + 25'd127) >> 7) : (meas_ref_q == 8'd4) ? ((meas_nv + 25'd31) >> 5) : 25'd0;  // ceil(N / 2^k) flips of REF
    assign clk_meas_count_count = (meas_src_q == 8'd0) ? (meas_scnt << 7) : (meas_src_q == 8'd1) ? (meas_scnt << 5) : (meas_src_q == 8'd2) ? (meas_scnt << 7) : (meas_src_q == 8'd3) ? (meas_scnt << 7) : (meas_src_q == 8'd4) ? (meas_scnt << 5) : 32'd0;  // each flip of SRC is 2^k cycles of it
    assign meas_end = meas_run && meas_rfl && !meas_abort && !meas_start && (meas_rcnt + 25'd1 == meas_tgt);  // the flip of REF that is the last of the window
    assign clk_meas_status_done_set = meas_end;

    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            meas_src_q <= 8'd0;
            meas_ref_q <= 8'd0;
            meas_n_q <= 24'd0;
            meas_busy <= 1'b0;
            meas_go <= 1'b0;
            meas_run <= 1'b0;
            meas_rcnt <= 25'd0;
            meas_scnt <= 32'd0;
        end else begin
            meas_go <= meas_start && !meas_abort;  // the registers written with START are there a clk later
            if (meas_go) begin  // taken now: nothing under the running measurement changes, the counts start again
                meas_src_q <= clk_meas_ctrl_src;
                meas_ref_q <= clk_meas_ctrl_ref;
                meas_n_q <= clk_meas_n_n;
                meas_rcnt <= 25'd0;
                meas_scnt <= 32'd0;
                meas_run <= 1'b1;
            end else if (meas_run) begin
                if (meas_rfl) meas_rcnt <= meas_rcnt + 25'd1;
                if (meas_sfl) meas_scnt <= meas_scnt + 32'd1;
            end
            if (meas_start) meas_run <= 1'b0;  // a START restarts: the old window is over, the new one opens when its registers are taken
            if (meas_start) meas_busy <= 1'b1;
            else if (meas_end) meas_busy <= 1'b0;
            if (meas_abort) begin  // ABORT: no DONE, the count so far stays
                meas_busy <= 1'b0;
                meas_run <= 1'b0;
            end else if (meas_end) meas_run <= 1'b0;
        end
    end

    // CLKOUT: a glitch-free mux of the selectable clocks, a divider held in reset while none is on, the pad signal clkout
    assign co_want_0 = co_en_q && (co_src_q == 8'd0) && !(co_en_1 || co_s1_1 || co_en_2 || co_s1_2 || co_en_3 || co_s1_3 || co_en_4 || co_s1_4);
    assign co_lost_0 = lostv_clk[0];
    wire async_ln_co_en_0;
    hwp_async_inv u_async_ln_co_en_0 (.a(co_lost_0), .y(async_ln_co_en_0));
    wire arst_n_co_en_0;
    hwp_async_and2 u_async_arst_n_co_en_0_0 (.a(rcc_rst_n), .b(async_ln_co_en_0), .y(arst_n_co_en_0));
    always_ff @(negedge clk_pin or negedge arst_n_co_en_0) begin
        if (!arst_n_co_en_0) begin
            co_s1_0 <= 1'b0;
            co_en_0 <= 1'b0;
        end else begin
            co_s1_0 <= co_want_0;
            co_en_0 <= co_s1_0;
        end
    end
    assign co_want_1 = co_en_q && (co_src_q == 8'd1) && !(co_en_0 || co_s1_0 || co_en_2 || co_s1_2 || co_en_3 || co_s1_3 || co_en_4 || co_s1_4);
    always_ff @(negedge tck_pin or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            co_s1_1 <= 1'b0;
            co_en_1 <= 1'b0;
        end else begin
            co_s1_1 <= co_want_1;
            co_en_1 <= co_s1_1;
        end
    end
    assign co_want_2 = co_en_q && (co_src_q == 8'd2) && !(co_en_0 || co_s1_0 || co_en_1 || co_s1_1 || co_en_3 || co_s1_3 || co_en_4 || co_s1_4);
    assign co_lost_2 = lostv_clk[1];
    wire async_ln_co_en_2;
    hwp_async_inv u_async_ln_co_en_2 (.a(co_lost_2), .y(async_ln_co_en_2));
    wire arst_n_co_en_2;
    hwp_async_and2 u_async_arst_n_co_en_2_0 (.a(rcc_rst_n), .b(async_ln_co_en_2), .y(arst_n_co_en_2));
    always_ff @(negedge rosc or negedge arst_n_co_en_2) begin
        if (!arst_n_co_en_2) begin
            co_s1_2 <= 1'b0;
            co_en_2 <= 1'b0;
        end else begin
            co_s1_2 <= co_want_2;
            co_en_2 <= co_s1_2;
        end
    end
    assign co_want_3 = co_en_q && (co_src_q == 8'd3) && !(co_en_0 || co_s1_0 || co_en_1 || co_s1_1 || co_en_2 || co_s1_2 || co_en_4 || co_s1_4);
    always_ff @(negedge clk_clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            co_s1_3 <= 1'b0;
            co_en_3 <= 1'b0;
        end else begin
            co_s1_3 <= co_want_3;
            co_en_3 <= co_s1_3;
        end
    end
    assign co_want_4 = co_en_q && (co_src_q == 8'd4) && !(co_en_0 || co_s1_0 || co_en_1 || co_s1_1 || co_en_2 || co_s1_2 || co_en_3 || co_s1_3);
    always_ff @(negedge clk_tck or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            co_s1_4 <= 1'b0;
            co_en_4 <= 1'b0;
        end else begin
            co_s1_4 <= co_want_4;
            co_en_4 <= co_s1_4;
        end
    end
    assign co_clk = |{co_gclk_4, co_gclk_3, co_gclk_2, co_gclk_1, co_gclk_0};
    // some clock is enabled: only one at a time (a tree of hand cells: it holds the divider's reset)
    wire async_co_any_0;
    hwp_async_or2 u_async_co_any_0 (.a(co_en_4), .b(co_en_3), .y(async_co_any_0));
    wire async_co_any_1;
    hwp_async_or2 u_async_co_any_1 (.a(co_en_2), .b(co_en_1), .y(async_co_any_1));
    wire async_co_any_2;
    hwp_async_or2 u_async_co_any_2 (.a(async_co_any_0), .b(async_co_any_1), .y(async_co_any_2));
    hwp_async_or2 u_async_co_any_3 (.a(async_co_any_2), .b(co_en_0), .y(co_any));
    assign co_on = |{co_en_4, co_en_3, co_en_2, co_en_1, co_en_0};
    assign co_busy = |{co_en_4, co_en_3, co_en_2, co_en_1, co_en_0, co_s1_4, co_s1_3, co_s1_2, co_s1_1, co_s1_0};  // a clock is enabled or about to be

    assign co_diff = (clkout_src != co_src_q) || (clkout_div != co_div_q) || (clkout_en != co_en_q);
    assign co_take = co_diff && !co_en_q && !co_qd && !co_busy_sy[1] && !co_busy_sy[0];  // nothing is on, nor was it a moment ago
    assign co_wait = co_en_q && (co_src_q < 8'd5) && !co_on_sy[1];  // a clock is wanted and none runs yet
    assign clkout_switching = co_diff || co_wait;  // a change waits, or the clock it wants does not run
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            co_src_q <= 8'd0;
            co_div_q <= 8'd1;
            co_en_q <= 1'b0;
            co_qd <= 1'b0;
            co_busy_sy <= 2'b00;
            co_on_sy <= 2'b00;
        end else begin
            co_busy_sy <= {co_busy_sy[0], co_busy};
            co_on_sy <= {co_on_sy[0], co_on};
            co_qd <= co_en_q;
            if (co_diff && co_en_q) co_en_q <= 1'b0;  // a change: the wanted clock is dropped first
            if (co_take) begin  // and when every enable is off the new ones are taken
                co_src_q <= clkout_src;
                co_div_q <= clkout_div;
                co_en_q <= clkout_en;
            end
        end
    end

    // held in reset while no clock is enabled: the first pulse after a switch is a full one
    hwp_async_and2 u_async_co_rst_n_0 (.a(rcc_rst_n), .b(co_any), .y(co_rst_n));
    assign co_n = (co_div_q == 8'd0) ? 9'd256 : {1'b0, co_div_q};  // DIV 0 divides by 256
    assign co_hi = {1'b0, co_n[8:1]};  // floor(n / 2)
    always_ff @(posedge co_clk or negedge co_rst_n) begin
        if (!co_rst_n) begin
            co_cnt <= 9'd0;
            co_q <= 1'b0;
        end else begin
            co_cnt <= ((co_cnt + 9'd1) >= co_n) ? 9'd0 : (co_cnt + 9'd1);
            co_q <= co_cnt < co_hi;
        end
    end
    assign clkout = (co_n == 9'd1) ? co_clk : co_q;  // DIV 1 is the muxed clock itself

    // Peripheral resets: asserted by the RESET bit or sw_hold, released two edges of clk later
    wire held_psme0;
    hwp_async_or2 u_async_held_psme0_0 (.a(reset_psme0), .b(sw_hold), .y(held_psme0));
    reg  [1:0] sync_psme0;
    always_ff @(posedge clk or posedge held_psme0) begin
        if (held_psme0) sync_psme0 <= 2'b00;
        else            sync_psme0 <= {sync_psme0[0], 1'b1};
    end
    assign rst_n_psme0 = sync_psme0[1];
    wire held_psml0;
    hwp_async_or2 u_async_held_psml0_0 (.a(reset_psml0), .b(sw_hold), .y(held_psml0));
    reg  [1:0] sync_psml0;
    always_ff @(posedge clk or posedge held_psml0) begin
        if (held_psml0) sync_psml0 <= 2'b00;
        else            sync_psml0 <= {sync_psml0[0], 1'b1};
    end
    assign rst_n_psml0 = sync_psml0[1];
    wire held_psmshr0;
    hwp_async_or2 u_async_held_psmshr0_0 (.a(reset_psmshr0), .b(sw_hold), .y(held_psmshr0));
    reg  [1:0] sync_psmshr0;
    always_ff @(posedge clk or posedge held_psmshr0) begin
        if (held_psmshr0) sync_psmshr0 <= 2'b00;
        else              sync_psmshr0 <= {sync_psmshr0[0], 1'b1};
    end
    assign rst_n_psmshr0 = sync_psmshr0[1];
    wire held_uart0;
    hwp_async_or2 u_async_held_uart0_0 (.a(reset_uart0), .b(sw_hold), .y(held_uart0));
    reg  [1:0] sync_uart0;
    always_ff @(posedge clk or posedge held_uart0) begin
        if (held_uart0) sync_uart0 <= 2'b00;
        else            sync_uart0 <= {sync_uart0[0], 1'b1};
    end
    assign rst_n_uart0 = sync_uart0[1];
    wire held_spi0;
    hwp_async_or2 u_async_held_spi0_0 (.a(reset_spi0), .b(sw_hold), .y(held_spi0));
    reg  [1:0] sync_spi0;
    always_ff @(posedge clk or posedge held_spi0) begin
        if (held_spi0) sync_spi0 <= 2'b00;
        else           sync_spi0 <= {sync_spi0[0], 1'b1};
    end
    assign rst_n_spi0 = sync_spi0[1];
    wire held_timer0;
    hwp_async_or2 u_async_held_timer0_0 (.a(reset_timer0), .b(sw_hold), .y(held_timer0));
    reg  [1:0] sync_timer0;
    always_ff @(posedge clk or posedge held_timer0) begin
        if (held_timer0) sync_timer0 <= 2'b00;
        else             sync_timer0 <= {sync_timer0[0], 1'b1};
    end
    assign rst_n_timer0 = sync_timer0[1];
    wire held_dma0;
    wire async_held_dma0_0;
    hwp_async_and2 u_async_held_dma0_0 (.a(fa_dma0), .b(fb_dma0), .y(async_held_dma0_0));
    hwp_async_or2 u_async_held_dma0_1 (.a(async_held_dma0_0), .b(sw_hold), .y(held_dma0));
    reg  [1:0] sync_dma0;
    (* keep *) always_ff @(posedge clk or posedge held_dma0) begin // keep on both processes: opt_merge merges a flop into an identical one unless both are kept
        if (held_dma0) sync_dma0 <= 2'b00;
        else           sync_dma0 <= {sync_dma0[0], 1'b1};
    end
    reg sync_dma0_fence; // rst_n_dma0_fence: a copy of the unit's reset for its port fences only: same clock, same clear, one load
    (* keep *) always_ff @(posedge clk or posedge held_dma0) begin
        if (held_dma0) sync_dma0_fence <= 1'b0;
        else           sync_dma0_fence <= sync_dma0[0];
    end
    assign rst_n_dma0 = sync_dma0[1];
    assign rst_n_dma0_fence = sync_dma0_fence;
    wire held_adc0;
    hwp_async_or2 u_async_held_adc0_0 (.a(reset_adc0), .b(sw_hold), .y(held_adc0));
    reg  [1:0] sync_adc0;
    always_ff @(posedge clk or posedge held_adc0) begin
        if (held_adc0) sync_adc0 <= 2'b00;
        else           sync_adc0 <= {sync_adc0[0], 1'b1};
    end
    assign rst_n_adc0 = sync_adc0[1];
    wire held_mlacc0;
    wire async_held_mlacc0_0;
    hwp_async_and2 u_async_held_mlacc0_0 (.a(fa_mlacc0), .b(fb_mlacc0), .y(async_held_mlacc0_0));
    hwp_async_or2 u_async_held_mlacc0_1 (.a(async_held_mlacc0_0), .b(sw_hold), .y(held_mlacc0));
    reg  [1:0] sync_mlacc0;
    (* keep *) always_ff @(posedge clk or posedge held_mlacc0) begin // keep on both processes: opt_merge merges a flop into an identical one unless both are kept
        if (held_mlacc0) sync_mlacc0 <= 2'b00;
        else             sync_mlacc0 <= {sync_mlacc0[0], 1'b1};
    end
    reg sync_mlacc0_fence; // rst_n_mlacc0_fence: a copy of the unit's reset for its port fences only: same clock, same clear, one load
    (* keep *) always_ff @(posedge clk or posedge held_mlacc0) begin
        if (held_mlacc0) sync_mlacc0_fence <= 1'b0;
        else             sync_mlacc0_fence <= sync_mlacc0[0];
    end
    assign rst_n_mlacc0 = sync_mlacc0[1];
    assign rst_n_mlacc0_fence = sync_mlacc0_fence;
    wire held_uart1;
    hwp_async_or2 u_async_held_uart1_0 (.a(reset_uart1), .b(sw_hold), .y(held_uart1));
    reg  [1:0] sync_uart1;
    always_ff @(posedge clk or posedge held_uart1) begin
        if (held_uart1) sync_uart1 <= 2'b00;
        else            sync_uart1 <= {sync_uart1[0], 1'b1};
    end
    assign rst_n_uart1 = sync_uart1[1];
    wire held_spi1;
    hwp_async_or2 u_async_held_spi1_0 (.a(reset_spi1), .b(sw_hold), .y(held_spi1));
    reg  [1:0] sync_spi1;
    always_ff @(posedge clk or posedge held_spi1) begin
        if (held_spi1) sync_spi1 <= 2'b00;
        else           sync_spi1 <= {sync_spi1[0], 1'b1};
    end
    assign rst_n_spi1 = sync_spi1[1];
    wire held_i2c0;
    hwp_async_or2 u_async_held_i2c0_0 (.a(reset_i2c0), .b(sw_hold), .y(held_i2c0));
    reg  [1:0] sync_i2c0;
    always_ff @(posedge clk or posedge held_i2c0) begin
        if (held_i2c0) sync_i2c0 <= 2'b00;
        else           sync_i2c0 <= {sync_i2c0[0], 1'b1};
    end
    assign rst_n_i2c0 = sync_i2c0[1];

    // RESET_DONE reads the released state
    assign reset_done_psme0 = rst_n_psme0;
    assign reset_done_psml0 = rst_n_psml0;
    assign reset_done_psmshr0 = rst_n_psmshr0;
    assign reset_done_uart0 = rst_n_uart0;
    assign reset_done_spi0 = rst_n_spi0;
    assign reset_done_timer0 = rst_n_timer0;
    assign reset_done_dma0 = rst_n_dma0;
    assign reset_done_core0 = rst_n_core0;
    assign reset_done_core1 = rst_n_core1;
    assign reset_done_adc0 = rst_n_adc0;
    assign reset_done_xip = rst_n_xip;
    assign reset_done_mlacc0 = rst_n_mlacc0;
    assign reset_done_uart1 = rst_n_uart1;
    assign reset_done_spi1 = rst_n_spi1;
    assign reset_done_i2c0 = rst_n_i2c0;

    // Which source runs next: the first candidate in priority order, when idle
    assign go_por_n = !seq_run && (req_por_n && !sact_por_n);
    assign go_resetb = !seq_run && (req_resetb && !sact_resetb) && !((req_por_n && !sact_por_n));
    assign go_watchdog_req = !seq_run && req_watchdog_req && !((req_por_n && !sact_por_n) || (req_resetb && !sact_resetb));
    assign go_ndmreset = !seq_run && (req_ndmreset && !sact_ndmreset) && !((req_por_n && !sact_por_n) || (req_resetb && !sact_resetb) || req_watchdog_req);
    assign go_hart_reset_req_0 = !seq_run && (req_hart_reset_req_0 && !sact_hart_reset_req_0) && !((req_por_n && !sact_por_n) || (req_resetb && !sact_resetb) || req_watchdog_req || (req_ndmreset && !sact_ndmreset));
    assign go_hart_reset_req_1 = !seq_run && (req_hart_reset_req_1 && !sact_hart_reset_req_1) && !((req_por_n && !sact_por_n) || (req_resetb && !sact_resetb) || req_watchdog_req || (req_ndmreset && !sact_ndmreset) || (req_hart_reset_req_0 && !sact_hart_reset_req_0));
    assign go_dmihardreset_req = !seq_run && req_dmihardreset_req && !((req_por_n && !sact_por_n) || (req_resetb && !sact_resetb) || req_watchdog_req || (req_ndmreset && !sact_ndmreset) || (req_hart_reset_req_0 && !sact_hart_reset_req_0) || (req_hart_reset_req_1 && !sact_hart_reset_req_1));
    assign go_chip_reset = !seq_run && (req_chip_reset && !sact_chip_reset) && !((req_por_n && !sact_por_n) || (req_resetb && !sact_resetb) || req_watchdog_req || (req_ndmreset && !sact_ndmreset) || (req_hart_reset_req_0 && !sact_hart_reset_req_0) || (req_hart_reset_req_1 && !sact_hart_reset_req_1) || req_dmihardreset_req);

    // The groups of the current step, from the tables
    always_comb begin
        step_mask = 8'b00000000;
        step_last = 1'b1;
        step_early = 8'b00000000;
        case (run_src)
            SRC_POR_N: begin
                case (run_step)
                    2'd0: begin
                        step_mask = REL_POR_N_0;
                        step_last = 1'b0;
                    end
                    2'd1: begin
                        step_mask = REL_POR_N_1;
                        step_last = 1'b0;
                        step_early = REL_POR_N_0;
                    end
                    2'd2: begin
                        step_mask = REL_POR_N_2;
                        step_early = REL_POR_N_0 | REL_POR_N_1;
                    end
                    default: ;
                endcase
            end
            SRC_RESETB: begin
                case (run_step)
                    2'd0: begin
                        step_mask = REL_RESETB_0;
                        step_last = 1'b0;
                    end
                    2'd1: begin
                        step_mask = REL_RESETB_1;
                        step_early = REL_RESETB_0;
                    end
                    default: ;
                endcase
            end
            SRC_WATCHDOG_REQ: begin
                case (run_step)
                    2'd0: begin
                        step_mask = REL_WATCHDOG_REQ_0;
                        step_last = 1'b0;
                    end
                    2'd1: begin
                        step_mask = REL_WATCHDOG_REQ_1;
                        step_early = REL_WATCHDOG_REQ_0;
                    end
                    default: ;
                endcase
            end
            SRC_NDMRESET: begin
                case (run_step)
                    2'd0: begin
                        step_mask = REL_NDMRESET_0;
                        step_last = 1'b0;
                    end
                    2'd1: begin
                        step_mask = REL_NDMRESET_1;
                        step_early = REL_NDMRESET_0;
                    end
                    default: ;
                endcase
            end
            SRC_HART_RESET_REQ_0: begin
                case (run_step)
                    2'd0: step_mask = REL_HART_RESET_REQ_0_0;
                    default: ;
                endcase
            end
            SRC_HART_RESET_REQ_1: begin
                case (run_step)
                    2'd0: step_mask = REL_HART_RESET_REQ_1_0;
                    default: ;
                endcase
            end
            SRC_DMIHARDRESET_REQ: begin
                case (run_step)
                    2'd0: step_mask = REL_DMIHARDRESET_REQ_0;
                    default: ;
                endcase
            end
            SRC_CHIP_RESET: begin
                case (run_step)
                    2'd0: begin
                        step_mask = REL_CHIP_RESET_0;
                        step_last = 1'b0;
                    end
                    2'd1: begin
                        step_mask = REL_CHIP_RESET_1;
                        step_early = REL_CHIP_RESET_0;
                    end
                    default: ;
                endcase
            end
            default: ;
        endcase
    end

    // Groups another pending source also asserts are skipped
    assign skip_debug = (run_src != SRC_POR_N && (req_por_n || sact_por_n));
    assign skip_debug_dmi = (run_src != SRC_POR_N && (req_por_n || sact_por_n))
        || (run_src != SRC_DMIHARDRESET_REQ && (req_dmihardreset_req || sact_dmihardreset_req));
    assign skip_debug_tck = (run_src != SRC_POR_N && (req_por_n || sact_por_n));
    assign skip_watchdog = (run_src != SRC_POR_N && (req_por_n || sact_por_n))
        || (run_src != SRC_RESETB && (req_resetb || sact_resetb))
        || (run_src != SRC_NDMRESET && (req_ndmreset || sact_ndmreset))
        || (run_src != SRC_CHIP_RESET && (req_chip_reset || sact_chip_reset));
    assign skip_system = (run_src != SRC_POR_N && (req_por_n || sact_por_n))
        || (run_src != SRC_RESETB && (req_resetb || sact_resetb))
        || (run_src != SRC_WATCHDOG_REQ && (req_watchdog_req || sact_watchdog_req))
        || (run_src != SRC_NDMRESET && (req_ndmreset || sact_ndmreset))
        || (run_src != SRC_CHIP_RESET && (req_chip_reset || sact_chip_reset));
    assign skip_xip = (run_src != SRC_POR_N && (req_por_n || sact_por_n))
        || (run_src != SRC_RESETB && (req_resetb || sact_resetb))
        || (run_src != SRC_WATCHDOG_REQ && (req_watchdog_req || sact_watchdog_req))
        || (run_src != SRC_NDMRESET && (req_ndmreset || sact_ndmreset))
        || (run_src != SRC_CHIP_RESET && (req_chip_reset || sact_chip_reset));
    assign skip_core0 = (run_src != SRC_POR_N && (req_por_n || sact_por_n))
        || (run_src != SRC_RESETB && (req_resetb || sact_resetb))
        || (run_src != SRC_WATCHDOG_REQ && (req_watchdog_req || sact_watchdog_req))
        || (run_src != SRC_NDMRESET && (req_ndmreset || sact_ndmreset))
        || (run_src != SRC_HART_RESET_REQ_0 && (req_hart_reset_req_0 || sact_hart_reset_req_0))
        || (run_src != SRC_CHIP_RESET && (req_chip_reset || sact_chip_reset));
    assign skip_core1 = (run_src != SRC_POR_N && (req_por_n || sact_por_n))
        || (run_src != SRC_RESETB && (req_resetb || sact_resetb))
        || (run_src != SRC_WATCHDOG_REQ && (req_watchdog_req || sact_watchdog_req))
        || (run_src != SRC_NDMRESET && (req_ndmreset || sact_ndmreset))
        || (run_src != SRC_HART_RESET_REQ_1 && (req_hart_reset_req_1 || sact_hart_reset_req_1))
        || (run_src != SRC_CHIP_RESET && (req_chip_reset || sact_chip_reset));

    // Groups whose delay and wait are over
    assign due_debug = 1'b1;
    assign due_debug_dmi = 1'b1;
    assign due_debug_tck = 1'b1;
    assign due_watchdog = 1'b1;
    assign due_system = step_cnt >= DELAY_SYSTEM;
    assign due_xip = 1'b1;
    assign due_core0 = (run_src != SRC_HART_RESET_REQ_0 || fa_core0);
    assign due_core1 = (run_src != SRC_HART_RESET_REQ_1 || fa_core1);

    // Releases the sequencer asks for: the groups of the step that are due
    assign hclr_debug = seq_run && step_mask[0] && !skip_debug && due_debug && step_early_ok;
    assign hclr_debug_dmi = seq_run && step_mask[1] && !skip_debug_dmi && due_debug_dmi && step_early_ok;
    assign hclr_debug_tck = seq_run && step_mask[2] && !skip_debug_tck && due_debug_tck && step_early_ok;
    assign hclr_watchdog = seq_run && step_mask[3] && !skip_watchdog && due_watchdog && step_early_ok;
    assign hclr_system = seq_run && step_mask[4] && !skip_system && due_system && step_early_ok;
    assign hclr_xip = seq_run && step_mask[5] && !skip_xip && due_xip && step_early_ok;
    assign hclr_core0 = seq_run && step_mask[6] && !skip_core0 && due_core0 && step_early_ok;
    assign hclr_core1 = seq_run && step_mask[7] && !skip_core1 && due_core1 && step_early_ok;

    // A step is finished when every group of it is skipped, released or no_wait
    assign ok_debug = !step_mask[0] || skip_debug || (due_debug && rst_n_debug);
    assign ok_debug_dmi = !step_mask[1] || skip_debug_dmi || (due_debug_dmi && rst_n_debug_dmi);
    assign ok_debug_tck = !step_mask[2] || skip_debug_tck || due_debug_tck;
    assign ok_watchdog = !step_mask[3] || skip_watchdog || (due_watchdog && rst_n_watchdog);
    assign ok_system = !step_mask[4] || skip_system || (due_system && rst_n_system);
    assign ok_xip = !step_mask[5] || skip_xip || (due_xip && rst_n_xip);
    assign ok_core0 = !step_mask[6] || skip_core0 || (due_core0 && rst_n_core0);
    assign ok_core1 = !step_mask[7] || skip_core1 || (due_core1 && rst_n_core1);
    assign step_early_ok = (!step_early[0] || skip_debug || rst_n_debug)
        && (!step_early[1] || skip_debug_dmi || rst_n_debug_dmi)
        && (!step_early[2] || skip_debug_tck || !hold_debug_tck)
        && (!step_early[3] || skip_watchdog || rst_n_watchdog)
        && (!step_early[4] || skip_system || rst_n_system)
        && (!step_early[5] || skip_xip || rst_n_xip)
        && (!step_early[6] || skip_core0 || rst_n_core0)
        && (!step_early[7] || skip_core1 || rst_n_core1);
    assign step_done = &{ok_debug, ok_debug_dmi, ok_debug_tck, ok_watchdog, ok_system, ok_xip, ok_core0, ok_core1} && step_early_ok;
    assign seq_abort = seq_run && ((run_src == SRC_POR_N && req_por_n) || (run_src == SRC_RESETB && req_resetb) || (run_src == SRC_WATCHDOG_REQ && req_watchdog_req) || (run_src == SRC_NDMRESET && req_ndmreset) || (run_src == SRC_HART_RESET_REQ_0 && req_hart_reset_req_0) || (run_src == SRC_HART_RESET_REQ_1 && req_hart_reset_req_1) || (run_src == SRC_DMIHARDRESET_REQ && req_dmihardreset_req) || (run_src == SRC_CHIP_RESET && req_chip_reset));

    // Sequencer: idle, then walk the release list of the picked source, step by step
    always_ff @(posedge clk or negedge rcc_rst_n) begin
        if (!rcc_rst_n) begin
            seq_run  <= 1'b0;
            run_src  <= 3'd0;
            run_step <= 2'd0;
            step_cnt <= 5'd0;
        end else if (!seq_run) begin
            // idle: a go strobe takes its source (at most one is high) and starts at step 0
            if (|{go_por_n, go_resetb, go_watchdog_req, go_ndmreset, go_hart_reset_req_0, go_hart_reset_req_1, go_dmihardreset_req, go_chip_reset}) begin
                seq_run  <= 1'b1;
                run_step <= 2'd0;
                step_cnt <= 5'd0;
            end
            if (go_por_n) run_src <= SRC_POR_N;
            if (go_resetb) run_src <= SRC_RESETB;
            if (go_watchdog_req) run_src <= SRC_WATCHDOG_REQ;
            if (go_ndmreset) run_src <= SRC_NDMRESET;
            if (go_hart_reset_req_0) run_src <= SRC_HART_RESET_REQ_0;
            if (go_hart_reset_req_1) run_src <= SRC_HART_RESET_REQ_1;
            if (go_dmihardreset_req) run_src <= SRC_DMIHARDRESET_REQ;
            if (go_chip_reset) run_src <= SRC_CHIP_RESET;
        end else if (seq_abort) begin
            // the running source asked again: back to idle, its request starts the list over (adr/reset-controller/request-during-run-restarts)
            seq_run <= 1'b0;
        end else if (step_done) begin
            // the step is finished: the next one, or idle after the last
            step_cnt <= 5'd0;
            if (step_last) seq_run <= 1'b0;
            else            run_step <= run_step + 2'd1;
        end else if (step_cnt != 5'b11111) begin
            step_cnt <= step_cnt + 5'd1;
        end
    end

    // hw-proj: GENERATE END

endmodule
