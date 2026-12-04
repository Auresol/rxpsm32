// hw-proj: GENERATE HEADER BEGIN
module gpio #(
    parameter int PINS = 44,
    parameter int FN_OUT = 37,
    parameter int FN_IN = 21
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

    // Pad bundle (adr/pins/pad-bundle-decoded-flag-vectors.md): one bit per pin, 0 is the default; the frame adapter reads it
    output wire [PINS-1:0] pad_out,
    output wire [PINS-1:0] pad_oe,
    output wire [PINS-1:0] pad_ie,
    output wire [PINS-1:0] pad_pull_up,
    output wire [PINS-1:0] pad_pull_down,
    output wire [PINS-1:0] pad_open_drain,
    output wire [PINS-1:0] pad_open_source,
    output wire [PINS-1:0] pad_slow,
    output wire [PINS-1:0] pad_ttl,
    input  wire [PINS-1:0] pad_in,

    // Function ports (C40): the slots are named by the FN_* localparams below
    input  wire [FN_OUT-1:0] fn_out,  // output of each OUT slot, from the function
    input  wire [FN_OUT-1:0] fn_oe,  // output enable of each OUT slot, from the function
    output wire [FN_IN-1:0] fn_in,  // input of each IN slot, to the function

    // Pad events (adr/gpio-spec-features/): pad_irq, the interrupt line of each plain pad; pad_sync, the pad after INOVER for a selector group
    output wire [43:0] pad_irq,
    output wire [43:0] pad_sync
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
    wire wen_ctrl0;              // write enable of CTRL0
    wire wen_ctrl1;              // write enable of CTRL1
    wire wen_ctrl2;              // write enable of CTRL2
    wire wen_ctrl3;              // write enable of CTRL3
    wire wen_ctrl4;              // write enable of CTRL4
    wire wen_ctrl5;              // write enable of CTRL5
    wire wen_ctrl6;              // write enable of CTRL6
    wire wen_ctrl7;              // write enable of CTRL7
    wire wen_ctrl8;              // write enable of CTRL8
    wire wen_ctrl9;              // write enable of CTRL9
    wire wen_ctrl10;             // write enable of CTRL10
    wire wen_ctrl11;             // write enable of CTRL11
    wire wen_ctrl12;             // write enable of CTRL12
    wire wen_ctrl13;             // write enable of CTRL13
    wire wen_ctrl14;             // write enable of CTRL14
    wire wen_ctrl19;             // write enable of CTRL19
    wire wen_ctrl20;             // write enable of CTRL20
    wire wen_ctrl21;             // write enable of CTRL21
    wire wen_ctrl22;             // write enable of CTRL22
    wire wen_ctrl23;             // write enable of CTRL23
    wire wen_ctrl24;             // write enable of CTRL24
    wire wen_ctrl25;             // write enable of CTRL25
    wire wen_ctrl26;             // write enable of CTRL26
    wire wen_ctrl27;             // write enable of CTRL27
    wire wen_ctrl28;             // write enable of CTRL28
    wire wen_ctrl29;             // write enable of CTRL29
    wire wen_ctrl30;             // write enable of CTRL30
    wire wen_ctrl31;             // write enable of CTRL31
    wire wen_ctrl32;             // write enable of CTRL32
    wire wen_ctrl33;             // write enable of CTRL33
    wire wen_ctrl34;             // write enable of CTRL34
    wire wen_ctrl35;             // write enable of CTRL35
    wire wen_ctrl43;             // write enable of CTRL43
    wire wen_out0;               // write enable of OUT0
    wire wen_out1;               // write enable of OUT1
    wire wen_oe0;                // write enable of OE0
    wire wen_oe1;                // write enable of OE1
    wire wen_insel_uart0_rx;     // write enable of INSEL_UART0_RX
    wire wen_insel_uart0_cts;    // write enable of INSEL_UART0_CTS
    wire wen_insel_spi0_miso;    // write enable of INSEL_SPI0_MISO
    wire wen_insel_psml0_trip0;  // write enable of INSEL_PSML0_TRIP0
    wire wen_insel_psml1_trip0;  // write enable of INSEL_PSML1_TRIP0
    wire wen_insel_psml1_trip1;  // write enable of INSEL_PSML1_TRIP1
    wire wen_intr0;              // write enable of INTR0
    wire wen_intr1;              // write enable of INTR1
    wire wen_intr2;              // write enable of INTR2
    wire wen_intr3;              // write enable of INTR3
    wire wen_intr4;              // write enable of INTR4
    wire wen_intr5;              // write enable of INTR5
    wire wen_inte0;              // write enable of INTE0
    wire wen_inte1;              // write enable of INTE1
    wire wen_inte2;              // write enable of INTE2
    wire wen_inte3;              // write enable of INTE3
    wire wen_inte4;              // write enable of INTE4
    wire wen_inte5;              // write enable of INTE5
    wire wen_out0_set;           // write enable of OUT0_SET: the set effect on OUT0
    wire wen_out1_set;           // write enable of OUT1_SET: the set effect on OUT1
    wire wen_out0_clr;           // write enable of OUT0_CLR: the clear effect on OUT0
    wire wen_out1_clr;           // write enable of OUT1_CLR: the clear effect on OUT1
    wire wen_out0_xor;           // write enable of OUT0_XOR: the toggle effect on OUT0
    wire wen_out1_xor;           // write enable of OUT1_XOR: the toggle effect on OUT1
    wire wen_oe0_set;            // write enable of OE0_SET: the set effect on OE0
    wire wen_oe1_set;            // write enable of OE1_SET: the set effect on OE1
    wire wen_oe0_clr;            // write enable of OE0_CLR: the clear effect on OE0
    wire wen_oe1_clr;            // write enable of OE1_CLR: the clear effect on OE1
    wire wen_oe0_xor;            // write enable of OE0_XOR: the toggle effect on OE0
    wire wen_oe1_xor;            // write enable of OE1_XOR: the toggle effect on OE1

    // Register field wires: read them in your logic, drive the ones marked
    wire [2:0] ctrl0_funcsel;            // CTRL0.FUNCSEL [2:0] rw
    wire [1:0] ctrl0_bias;               // CTRL0.BIAS [9:8] rw
    wire [1:0] ctrl0_drive;              // CTRL0.DRIVE [11:10] rw
    wire       ctrl0_ie;                 // CTRL0.IE [12:12] rw
    wire       ctrl0_slow;               // CTRL0.SLOW [13:13] rw
    wire       ctrl0_ttl;                // CTRL0.TTL [14:14] rw
    wire [1:0] ctrl0_inover;             // CTRL0.INOVER [17:16] rw
    wire [1:0] ctrl0_outover;            // CTRL0.OUTOVER [19:18] rw
    wire [1:0] ctrl0_oeover;             // CTRL0.OEOVER [21:20] rw
    wire [2:0] ctrl1_funcsel;            // CTRL1.FUNCSEL [2:0] rw
    wire [1:0] ctrl1_bias;               // CTRL1.BIAS [9:8] rw
    wire [1:0] ctrl1_drive;              // CTRL1.DRIVE [11:10] rw
    wire       ctrl1_ie;                 // CTRL1.IE [12:12] rw
    wire       ctrl1_slow;               // CTRL1.SLOW [13:13] rw
    wire       ctrl1_ttl;                // CTRL1.TTL [14:14] rw
    wire [1:0] ctrl1_inover;             // CTRL1.INOVER [17:16] rw
    wire [1:0] ctrl1_outover;            // CTRL1.OUTOVER [19:18] rw
    wire [1:0] ctrl1_oeover;             // CTRL1.OEOVER [21:20] rw
    wire [2:0] ctrl2_funcsel;            // CTRL2.FUNCSEL [2:0] rw
    wire [1:0] ctrl2_bias;               // CTRL2.BIAS [9:8] rw
    wire [1:0] ctrl2_drive;              // CTRL2.DRIVE [11:10] rw
    wire       ctrl2_ie;                 // CTRL2.IE [12:12] rw
    wire       ctrl2_slow;               // CTRL2.SLOW [13:13] rw
    wire       ctrl2_ttl;                // CTRL2.TTL [14:14] rw
    wire [1:0] ctrl2_inover;             // CTRL2.INOVER [17:16] rw
    wire [1:0] ctrl2_outover;            // CTRL2.OUTOVER [19:18] rw
    wire [1:0] ctrl2_oeover;             // CTRL2.OEOVER [21:20] rw
    wire [2:0] ctrl3_funcsel;            // CTRL3.FUNCSEL [2:0] rw
    wire [1:0] ctrl3_bias;               // CTRL3.BIAS [9:8] rw
    wire [1:0] ctrl3_drive;              // CTRL3.DRIVE [11:10] rw
    wire       ctrl3_ie;                 // CTRL3.IE [12:12] rw
    wire       ctrl3_slow;               // CTRL3.SLOW [13:13] rw
    wire       ctrl3_ttl;                // CTRL3.TTL [14:14] rw
    wire [1:0] ctrl3_inover;             // CTRL3.INOVER [17:16] rw
    wire [1:0] ctrl3_outover;            // CTRL3.OUTOVER [19:18] rw
    wire [1:0] ctrl3_oeover;             // CTRL3.OEOVER [21:20] rw
    wire [2:0] ctrl4_funcsel;            // CTRL4.FUNCSEL [2:0] rw
    wire [1:0] ctrl4_bias;               // CTRL4.BIAS [9:8] rw
    wire [1:0] ctrl4_drive;              // CTRL4.DRIVE [11:10] rw
    wire       ctrl4_ie;                 // CTRL4.IE [12:12] rw
    wire       ctrl4_slow;               // CTRL4.SLOW [13:13] rw
    wire       ctrl4_ttl;                // CTRL4.TTL [14:14] rw
    wire [1:0] ctrl4_inover;             // CTRL4.INOVER [17:16] rw
    wire [1:0] ctrl4_outover;            // CTRL4.OUTOVER [19:18] rw
    wire [1:0] ctrl4_oeover;             // CTRL4.OEOVER [21:20] rw
    wire [2:0] ctrl5_funcsel;            // CTRL5.FUNCSEL [2:0] rw
    wire [1:0] ctrl5_bias;               // CTRL5.BIAS [9:8] rw
    wire [1:0] ctrl5_drive;              // CTRL5.DRIVE [11:10] rw
    wire       ctrl5_ie;                 // CTRL5.IE [12:12] rw
    wire       ctrl5_slow;               // CTRL5.SLOW [13:13] rw
    wire       ctrl5_ttl;                // CTRL5.TTL [14:14] rw
    wire [1:0] ctrl5_inover;             // CTRL5.INOVER [17:16] rw
    wire [1:0] ctrl5_outover;            // CTRL5.OUTOVER [19:18] rw
    wire [1:0] ctrl5_oeover;             // CTRL5.OEOVER [21:20] rw
    wire [2:0] ctrl6_funcsel;            // CTRL6.FUNCSEL [2:0] rw
    wire [1:0] ctrl6_bias;               // CTRL6.BIAS [9:8] rw
    wire [1:0] ctrl6_drive;              // CTRL6.DRIVE [11:10] rw
    wire       ctrl6_ie;                 // CTRL6.IE [12:12] rw
    wire       ctrl6_slow;               // CTRL6.SLOW [13:13] rw
    wire       ctrl6_ttl;                // CTRL6.TTL [14:14] rw
    wire [1:0] ctrl6_inover;             // CTRL6.INOVER [17:16] rw
    wire [1:0] ctrl6_outover;            // CTRL6.OUTOVER [19:18] rw
    wire [1:0] ctrl6_oeover;             // CTRL6.OEOVER [21:20] rw
    wire [2:0] ctrl7_funcsel;            // CTRL7.FUNCSEL [2:0] rw
    wire [1:0] ctrl7_bias;               // CTRL7.BIAS [9:8] rw
    wire [1:0] ctrl7_drive;              // CTRL7.DRIVE [11:10] rw
    wire       ctrl7_ie;                 // CTRL7.IE [12:12] rw
    wire       ctrl7_slow;               // CTRL7.SLOW [13:13] rw
    wire       ctrl7_ttl;                // CTRL7.TTL [14:14] rw
    wire       ctrl7_sync_bypass;        // CTRL7.SYNC_BYPASS [15:15] rw
    wire [1:0] ctrl7_inover;             // CTRL7.INOVER [17:16] rw
    wire [1:0] ctrl7_outover;            // CTRL7.OUTOVER [19:18] rw
    wire [1:0] ctrl7_oeover;             // CTRL7.OEOVER [21:20] rw
    wire [2:0] ctrl8_funcsel;            // CTRL8.FUNCSEL [2:0] rw
    wire [1:0] ctrl8_bias;               // CTRL8.BIAS [9:8] rw
    wire [1:0] ctrl8_drive;              // CTRL8.DRIVE [11:10] rw
    wire       ctrl8_ie;                 // CTRL8.IE [12:12] rw
    wire       ctrl8_slow;               // CTRL8.SLOW [13:13] rw
    wire       ctrl8_ttl;                // CTRL8.TTL [14:14] rw
    wire       ctrl8_sync_bypass;        // CTRL8.SYNC_BYPASS [15:15] rw
    wire [1:0] ctrl8_inover;             // CTRL8.INOVER [17:16] rw
    wire [1:0] ctrl8_outover;            // CTRL8.OUTOVER [19:18] rw
    wire [1:0] ctrl8_oeover;             // CTRL8.OEOVER [21:20] rw
    wire [2:0] ctrl9_funcsel;            // CTRL9.FUNCSEL [2:0] rw
    wire [1:0] ctrl9_bias;               // CTRL9.BIAS [9:8] rw
    wire [1:0] ctrl9_drive;              // CTRL9.DRIVE [11:10] rw
    wire       ctrl9_ie;                 // CTRL9.IE [12:12] rw
    wire       ctrl9_slow;               // CTRL9.SLOW [13:13] rw
    wire       ctrl9_ttl;                // CTRL9.TTL [14:14] rw
    wire       ctrl9_sync_bypass;        // CTRL9.SYNC_BYPASS [15:15] rw
    wire [1:0] ctrl9_inover;             // CTRL9.INOVER [17:16] rw
    wire [1:0] ctrl9_outover;            // CTRL9.OUTOVER [19:18] rw
    wire [1:0] ctrl9_oeover;             // CTRL9.OEOVER [21:20] rw
    wire [2:0] ctrl10_funcsel;           // CTRL10.FUNCSEL [2:0] rw
    wire [1:0] ctrl10_bias;              // CTRL10.BIAS [9:8] rw
    wire [1:0] ctrl10_drive;             // CTRL10.DRIVE [11:10] rw
    wire       ctrl10_ie;                // CTRL10.IE [12:12] rw
    wire       ctrl10_slow;              // CTRL10.SLOW [13:13] rw
    wire       ctrl10_ttl;               // CTRL10.TTL [14:14] rw
    wire       ctrl10_sync_bypass;       // CTRL10.SYNC_BYPASS [15:15] rw
    wire [1:0] ctrl10_inover;            // CTRL10.INOVER [17:16] rw
    wire [1:0] ctrl10_outover;           // CTRL10.OUTOVER [19:18] rw
    wire [1:0] ctrl10_oeover;            // CTRL10.OEOVER [21:20] rw
    wire [2:0] ctrl11_funcsel;           // CTRL11.FUNCSEL [2:0] rw
    wire [1:0] ctrl11_bias;              // CTRL11.BIAS [9:8] rw
    wire [1:0] ctrl11_drive;             // CTRL11.DRIVE [11:10] rw
    wire       ctrl11_ie;                // CTRL11.IE [12:12] rw
    wire       ctrl11_slow;              // CTRL11.SLOW [13:13] rw
    wire       ctrl11_ttl;               // CTRL11.TTL [14:14] rw
    wire       ctrl11_sync_bypass;       // CTRL11.SYNC_BYPASS [15:15] rw
    wire [1:0] ctrl11_inover;            // CTRL11.INOVER [17:16] rw
    wire [1:0] ctrl11_outover;           // CTRL11.OUTOVER [19:18] rw
    wire [1:0] ctrl11_oeover;            // CTRL11.OEOVER [21:20] rw
    wire [2:0] ctrl12_funcsel;           // CTRL12.FUNCSEL [2:0] rw
    wire [1:0] ctrl12_bias;              // CTRL12.BIAS [9:8] rw
    wire [1:0] ctrl12_drive;             // CTRL12.DRIVE [11:10] rw
    wire       ctrl12_ie;                // CTRL12.IE [12:12] rw
    wire       ctrl12_slow;              // CTRL12.SLOW [13:13] rw
    wire       ctrl12_ttl;               // CTRL12.TTL [14:14] rw
    wire       ctrl12_sync_bypass;       // CTRL12.SYNC_BYPASS [15:15] rw
    wire [1:0] ctrl12_inover;            // CTRL12.INOVER [17:16] rw
    wire [1:0] ctrl12_outover;           // CTRL12.OUTOVER [19:18] rw
    wire [1:0] ctrl12_oeover;            // CTRL12.OEOVER [21:20] rw
    wire [2:0] ctrl13_funcsel;           // CTRL13.FUNCSEL [2:0] rw
    wire [1:0] ctrl13_bias;              // CTRL13.BIAS [9:8] rw
    wire [1:0] ctrl13_drive;             // CTRL13.DRIVE [11:10] rw
    wire       ctrl13_ie;                // CTRL13.IE [12:12] rw
    wire       ctrl13_slow;              // CTRL13.SLOW [13:13] rw
    wire       ctrl13_ttl;               // CTRL13.TTL [14:14] rw
    wire       ctrl13_sync_bypass;       // CTRL13.SYNC_BYPASS [15:15] rw
    wire [1:0] ctrl13_inover;            // CTRL13.INOVER [17:16] rw
    wire [1:0] ctrl13_outover;           // CTRL13.OUTOVER [19:18] rw
    wire [1:0] ctrl13_oeover;            // CTRL13.OEOVER [21:20] rw
    wire [2:0] ctrl14_funcsel;           // CTRL14.FUNCSEL [2:0] rw
    wire [1:0] ctrl14_bias;              // CTRL14.BIAS [9:8] rw
    wire [1:0] ctrl14_drive;             // CTRL14.DRIVE [11:10] rw
    wire       ctrl14_ie;                // CTRL14.IE [12:12] rw
    wire       ctrl14_slow;              // CTRL14.SLOW [13:13] rw
    wire       ctrl14_ttl;               // CTRL14.TTL [14:14] rw
    wire       ctrl14_sync_bypass;       // CTRL14.SYNC_BYPASS [15:15] rw
    wire [1:0] ctrl14_inover;            // CTRL14.INOVER [17:16] rw
    wire [1:0] ctrl14_outover;           // CTRL14.OUTOVER [19:18] rw
    wire [1:0] ctrl14_oeover;            // CTRL14.OEOVER [21:20] rw
    wire [2:0] ctrl19_funcsel;           // CTRL19.FUNCSEL [2:0] rw
    wire [1:0] ctrl19_bias;              // CTRL19.BIAS [9:8] rw
    wire [1:0] ctrl19_drive;             // CTRL19.DRIVE [11:10] rw
    wire       ctrl19_ie;                // CTRL19.IE [12:12] rw
    wire       ctrl19_slow;              // CTRL19.SLOW [13:13] rw
    wire       ctrl19_ttl;               // CTRL19.TTL [14:14] rw
    wire [1:0] ctrl19_inover;            // CTRL19.INOVER [17:16] rw
    wire [1:0] ctrl19_outover;           // CTRL19.OUTOVER [19:18] rw
    wire [1:0] ctrl19_oeover;            // CTRL19.OEOVER [21:20] rw
    wire [2:0] ctrl20_funcsel;           // CTRL20.FUNCSEL [2:0] rw
    wire [1:0] ctrl20_bias;              // CTRL20.BIAS [9:8] rw
    wire [1:0] ctrl20_drive;             // CTRL20.DRIVE [11:10] rw
    wire       ctrl20_ie;                // CTRL20.IE [12:12] rw
    wire       ctrl20_slow;              // CTRL20.SLOW [13:13] rw
    wire       ctrl20_ttl;               // CTRL20.TTL [14:14] rw
    wire [1:0] ctrl20_inover;            // CTRL20.INOVER [17:16] rw
    wire [1:0] ctrl20_outover;           // CTRL20.OUTOVER [19:18] rw
    wire [1:0] ctrl20_oeover;            // CTRL20.OEOVER [21:20] rw
    wire [2:0] ctrl21_funcsel;           // CTRL21.FUNCSEL [2:0] rw
    wire [1:0] ctrl21_bias;              // CTRL21.BIAS [9:8] rw
    wire [1:0] ctrl21_drive;             // CTRL21.DRIVE [11:10] rw
    wire       ctrl21_ie;                // CTRL21.IE [12:12] rw
    wire       ctrl21_slow;              // CTRL21.SLOW [13:13] rw
    wire       ctrl21_ttl;               // CTRL21.TTL [14:14] rw
    wire [1:0] ctrl21_inover;            // CTRL21.INOVER [17:16] rw
    wire [1:0] ctrl21_outover;           // CTRL21.OUTOVER [19:18] rw
    wire [1:0] ctrl21_oeover;            // CTRL21.OEOVER [21:20] rw
    wire [2:0] ctrl22_funcsel;           // CTRL22.FUNCSEL [2:0] rw
    wire [1:0] ctrl22_bias;              // CTRL22.BIAS [9:8] rw
    wire [1:0] ctrl22_drive;             // CTRL22.DRIVE [11:10] rw
    wire       ctrl22_ie;                // CTRL22.IE [12:12] rw
    wire       ctrl22_slow;              // CTRL22.SLOW [13:13] rw
    wire       ctrl22_ttl;               // CTRL22.TTL [14:14] rw
    wire [1:0] ctrl22_inover;            // CTRL22.INOVER [17:16] rw
    wire [1:0] ctrl22_outover;           // CTRL22.OUTOVER [19:18] rw
    wire [1:0] ctrl22_oeover;            // CTRL22.OEOVER [21:20] rw
    wire [2:0] ctrl23_funcsel;           // CTRL23.FUNCSEL [2:0] rw
    wire [1:0] ctrl23_bias;              // CTRL23.BIAS [9:8] rw
    wire [1:0] ctrl23_drive;             // CTRL23.DRIVE [11:10] rw
    wire       ctrl23_ie;                // CTRL23.IE [12:12] rw
    wire       ctrl23_slow;              // CTRL23.SLOW [13:13] rw
    wire       ctrl23_ttl;               // CTRL23.TTL [14:14] rw
    wire [1:0] ctrl23_inover;            // CTRL23.INOVER [17:16] rw
    wire [1:0] ctrl23_outover;           // CTRL23.OUTOVER [19:18] rw
    wire [1:0] ctrl23_oeover;            // CTRL23.OEOVER [21:20] rw
    wire [2:0] ctrl24_funcsel;           // CTRL24.FUNCSEL [2:0] rw
    wire [1:0] ctrl24_bias;              // CTRL24.BIAS [9:8] rw
    wire [1:0] ctrl24_drive;             // CTRL24.DRIVE [11:10] rw
    wire       ctrl24_ie;                // CTRL24.IE [12:12] rw
    wire       ctrl24_slow;              // CTRL24.SLOW [13:13] rw
    wire       ctrl24_ttl;               // CTRL24.TTL [14:14] rw
    wire [1:0] ctrl24_inover;            // CTRL24.INOVER [17:16] rw
    wire [1:0] ctrl24_outover;           // CTRL24.OUTOVER [19:18] rw
    wire [1:0] ctrl24_oeover;            // CTRL24.OEOVER [21:20] rw
    wire [2:0] ctrl25_funcsel;           // CTRL25.FUNCSEL [2:0] rw
    wire [1:0] ctrl25_bias;              // CTRL25.BIAS [9:8] rw
    wire [1:0] ctrl25_drive;             // CTRL25.DRIVE [11:10] rw
    wire       ctrl25_ie;                // CTRL25.IE [12:12] rw
    wire       ctrl25_slow;              // CTRL25.SLOW [13:13] rw
    wire       ctrl25_ttl;               // CTRL25.TTL [14:14] rw
    wire [1:0] ctrl25_inover;            // CTRL25.INOVER [17:16] rw
    wire [1:0] ctrl25_outover;           // CTRL25.OUTOVER [19:18] rw
    wire [1:0] ctrl25_oeover;            // CTRL25.OEOVER [21:20] rw
    wire [2:0] ctrl26_funcsel;           // CTRL26.FUNCSEL [2:0] rw
    wire [1:0] ctrl26_bias;              // CTRL26.BIAS [9:8] rw
    wire [1:0] ctrl26_drive;             // CTRL26.DRIVE [11:10] rw
    wire       ctrl26_ie;                // CTRL26.IE [12:12] rw
    wire       ctrl26_slow;              // CTRL26.SLOW [13:13] rw
    wire       ctrl26_ttl;               // CTRL26.TTL [14:14] rw
    wire [1:0] ctrl26_inover;            // CTRL26.INOVER [17:16] rw
    wire [1:0] ctrl26_outover;           // CTRL26.OUTOVER [19:18] rw
    wire [1:0] ctrl26_oeover;            // CTRL26.OEOVER [21:20] rw
    wire [2:0] ctrl27_funcsel;           // CTRL27.FUNCSEL [2:0] rw
    wire [1:0] ctrl27_bias;              // CTRL27.BIAS [9:8] rw
    wire [1:0] ctrl27_drive;             // CTRL27.DRIVE [11:10] rw
    wire       ctrl27_ie;                // CTRL27.IE [12:12] rw
    wire       ctrl27_slow;              // CTRL27.SLOW [13:13] rw
    wire       ctrl27_ttl;               // CTRL27.TTL [14:14] rw
    wire [1:0] ctrl27_inover;            // CTRL27.INOVER [17:16] rw
    wire [1:0] ctrl27_outover;           // CTRL27.OUTOVER [19:18] rw
    wire [1:0] ctrl27_oeover;            // CTRL27.OEOVER [21:20] rw
    wire [2:0] ctrl28_funcsel;           // CTRL28.FUNCSEL [2:0] rw
    wire [1:0] ctrl28_bias;              // CTRL28.BIAS [9:8] rw
    wire [1:0] ctrl28_drive;             // CTRL28.DRIVE [11:10] rw
    wire       ctrl28_ie;                // CTRL28.IE [12:12] rw
    wire       ctrl28_slow;              // CTRL28.SLOW [13:13] rw
    wire       ctrl28_ttl;               // CTRL28.TTL [14:14] rw
    wire [1:0] ctrl28_inover;            // CTRL28.INOVER [17:16] rw
    wire [1:0] ctrl28_outover;           // CTRL28.OUTOVER [19:18] rw
    wire [1:0] ctrl28_oeover;            // CTRL28.OEOVER [21:20] rw
    wire [2:0] ctrl29_funcsel;           // CTRL29.FUNCSEL [2:0] rw
    wire [1:0] ctrl29_bias;              // CTRL29.BIAS [9:8] rw
    wire [1:0] ctrl29_drive;             // CTRL29.DRIVE [11:10] rw
    wire       ctrl29_ie;                // CTRL29.IE [12:12] rw
    wire       ctrl29_slow;              // CTRL29.SLOW [13:13] rw
    wire       ctrl29_ttl;               // CTRL29.TTL [14:14] rw
    wire [1:0] ctrl29_inover;            // CTRL29.INOVER [17:16] rw
    wire [1:0] ctrl29_outover;           // CTRL29.OUTOVER [19:18] rw
    wire [1:0] ctrl29_oeover;            // CTRL29.OEOVER [21:20] rw
    wire [2:0] ctrl30_funcsel;           // CTRL30.FUNCSEL [2:0] rw
    wire [1:0] ctrl30_bias;              // CTRL30.BIAS [9:8] rw
    wire [1:0] ctrl30_drive;             // CTRL30.DRIVE [11:10] rw
    wire       ctrl30_ie;                // CTRL30.IE [12:12] rw
    wire       ctrl30_slow;              // CTRL30.SLOW [13:13] rw
    wire       ctrl30_ttl;               // CTRL30.TTL [14:14] rw
    wire [1:0] ctrl30_inover;            // CTRL30.INOVER [17:16] rw
    wire [1:0] ctrl30_outover;           // CTRL30.OUTOVER [19:18] rw
    wire [1:0] ctrl30_oeover;            // CTRL30.OEOVER [21:20] rw
    wire [2:0] ctrl31_funcsel;           // CTRL31.FUNCSEL [2:0] rw
    wire [1:0] ctrl31_bias;              // CTRL31.BIAS [9:8] rw
    wire [1:0] ctrl31_drive;             // CTRL31.DRIVE [11:10] rw
    wire       ctrl31_ie;                // CTRL31.IE [12:12] rw
    wire       ctrl31_slow;              // CTRL31.SLOW [13:13] rw
    wire       ctrl31_ttl;               // CTRL31.TTL [14:14] rw
    wire [1:0] ctrl31_inover;            // CTRL31.INOVER [17:16] rw
    wire [1:0] ctrl31_outover;           // CTRL31.OUTOVER [19:18] rw
    wire [1:0] ctrl31_oeover;            // CTRL31.OEOVER [21:20] rw
    wire [2:0] ctrl32_funcsel;           // CTRL32.FUNCSEL [2:0] rw
    wire [1:0] ctrl32_bias;              // CTRL32.BIAS [9:8] rw
    wire [1:0] ctrl32_drive;             // CTRL32.DRIVE [11:10] rw
    wire       ctrl32_ie;                // CTRL32.IE [12:12] rw
    wire       ctrl32_slow;              // CTRL32.SLOW [13:13] rw
    wire       ctrl32_ttl;               // CTRL32.TTL [14:14] rw
    wire [1:0] ctrl32_inover;            // CTRL32.INOVER [17:16] rw
    wire [1:0] ctrl32_outover;           // CTRL32.OUTOVER [19:18] rw
    wire [1:0] ctrl32_oeover;            // CTRL32.OEOVER [21:20] rw
    wire [2:0] ctrl33_funcsel;           // CTRL33.FUNCSEL [2:0] rw
    wire [1:0] ctrl33_bias;              // CTRL33.BIAS [9:8] rw
    wire [1:0] ctrl33_drive;             // CTRL33.DRIVE [11:10] rw
    wire       ctrl33_ie;                // CTRL33.IE [12:12] rw
    wire       ctrl33_slow;              // CTRL33.SLOW [13:13] rw
    wire       ctrl33_ttl;               // CTRL33.TTL [14:14] rw
    wire [1:0] ctrl33_inover;            // CTRL33.INOVER [17:16] rw
    wire [1:0] ctrl33_outover;           // CTRL33.OUTOVER [19:18] rw
    wire [1:0] ctrl33_oeover;            // CTRL33.OEOVER [21:20] rw
    wire [2:0] ctrl34_funcsel;           // CTRL34.FUNCSEL [2:0] rw
    wire [1:0] ctrl34_bias;              // CTRL34.BIAS [9:8] rw
    wire [1:0] ctrl34_drive;             // CTRL34.DRIVE [11:10] rw
    wire       ctrl34_ie;                // CTRL34.IE [12:12] rw
    wire       ctrl34_slow;              // CTRL34.SLOW [13:13] rw
    wire       ctrl34_ttl;               // CTRL34.TTL [14:14] rw
    wire [1:0] ctrl34_inover;            // CTRL34.INOVER [17:16] rw
    wire [1:0] ctrl34_outover;           // CTRL34.OUTOVER [19:18] rw
    wire [1:0] ctrl34_oeover;            // CTRL34.OEOVER [21:20] rw
    wire [2:0] ctrl35_funcsel;           // CTRL35.FUNCSEL [2:0] rw
    wire [1:0] ctrl35_bias;              // CTRL35.BIAS [9:8] rw
    wire [1:0] ctrl35_drive;             // CTRL35.DRIVE [11:10] rw
    wire       ctrl35_ie;                // CTRL35.IE [12:12] rw
    wire       ctrl35_slow;              // CTRL35.SLOW [13:13] rw
    wire       ctrl35_ttl;               // CTRL35.TTL [14:14] rw
    wire [1:0] ctrl35_inover;            // CTRL35.INOVER [17:16] rw
    wire [1:0] ctrl35_outover;           // CTRL35.OUTOVER [19:18] rw
    wire [1:0] ctrl35_oeover;            // CTRL35.OEOVER [21:20] rw
    wire [2:0] ctrl43_funcsel;           // CTRL43.FUNCSEL [2:0] rw
    wire [1:0] ctrl43_bias;              // CTRL43.BIAS [9:8] rw
    wire [1:0] ctrl43_drive;             // CTRL43.DRIVE [11:10] rw
    wire       ctrl43_ie;                // CTRL43.IE [12:12] rw
    wire       ctrl43_slow;              // CTRL43.SLOW [13:13] rw
    wire       ctrl43_ttl;               // CTRL43.TTL [14:14] rw
    wire [1:0] ctrl43_inover;            // CTRL43.INOVER [17:16] rw
    wire [1:0] ctrl43_outover;           // CTRL43.OUTOVER [19:18] rw
    wire [1:0] ctrl43_oeover;            // CTRL43.OEOVER [21:20] rw
    wire       out0_p0;                  // OUT0.P0 [0:0] rw
    wire       out0_p1;                  // OUT0.P1 [1:1] rw
    wire       out0_p2;                  // OUT0.P2 [2:2] rw
    wire       out0_p3;                  // OUT0.P3 [3:3] rw
    wire       out0_p4;                  // OUT0.P4 [4:4] rw
    wire       out0_p5;                  // OUT0.P5 [5:5] rw
    wire       out0_p6;                  // OUT0.P6 [6:6] rw
    wire       out0_p7;                  // OUT0.P7 [7:7] rw
    wire       out0_p8;                  // OUT0.P8 [8:8] rw
    wire       out0_p9;                  // OUT0.P9 [9:9] rw
    wire       out0_p10;                 // OUT0.P10 [10:10] rw
    wire       out0_p11;                 // OUT0.P11 [11:11] rw
    wire       out0_p12;                 // OUT0.P12 [12:12] rw
    wire       out0_p13;                 // OUT0.P13 [13:13] rw
    wire       out0_p14;                 // OUT0.P14 [14:14] rw
    wire       out0_p19;                 // OUT0.P19 [19:19] rw
    wire       out0_p20;                 // OUT0.P20 [20:20] rw
    wire       out0_p21;                 // OUT0.P21 [21:21] rw
    wire       out0_p22;                 // OUT0.P22 [22:22] rw
    wire       out0_p23;                 // OUT0.P23 [23:23] rw
    wire       out0_p24;                 // OUT0.P24 [24:24] rw
    wire       out0_p25;                 // OUT0.P25 [25:25] rw
    wire       out0_p26;                 // OUT0.P26 [26:26] rw
    wire       out0_p27;                 // OUT0.P27 [27:27] rw
    wire       out0_p28;                 // OUT0.P28 [28:28] rw
    wire       out0_p29;                 // OUT0.P29 [29:29] rw
    wire       out0_p30;                 // OUT0.P30 [30:30] rw
    wire       out0_p31;                 // OUT0.P31 [31:31] rw
    wire       out1_p32;                 // OUT1.P32 [0:0] rw
    wire       out1_p33;                 // OUT1.P33 [1:1] rw
    wire       out1_p34;                 // OUT1.P34 [2:2] rw
    wire       out1_p35;                 // OUT1.P35 [3:3] rw
    wire       out1_p43;                 // OUT1.P43 [11:11] rw
    wire       oe0_p0;                   // OE0.P0 [0:0] rw
    wire       oe0_p1;                   // OE0.P1 [1:1] rw
    wire       oe0_p2;                   // OE0.P2 [2:2] rw
    wire       oe0_p3;                   // OE0.P3 [3:3] rw
    wire       oe0_p4;                   // OE0.P4 [4:4] rw
    wire       oe0_p5;                   // OE0.P5 [5:5] rw
    wire       oe0_p6;                   // OE0.P6 [6:6] rw
    wire       oe0_p7;                   // OE0.P7 [7:7] rw
    wire       oe0_p8;                   // OE0.P8 [8:8] rw
    wire       oe0_p9;                   // OE0.P9 [9:9] rw
    wire       oe0_p10;                  // OE0.P10 [10:10] rw
    wire       oe0_p11;                  // OE0.P11 [11:11] rw
    wire       oe0_p12;                  // OE0.P12 [12:12] rw
    wire       oe0_p13;                  // OE0.P13 [13:13] rw
    wire       oe0_p14;                  // OE0.P14 [14:14] rw
    wire       oe0_p19;                  // OE0.P19 [19:19] rw
    wire       oe0_p20;                  // OE0.P20 [20:20] rw
    wire       oe0_p21;                  // OE0.P21 [21:21] rw
    wire       oe0_p22;                  // OE0.P22 [22:22] rw
    wire       oe0_p23;                  // OE0.P23 [23:23] rw
    wire       oe0_p24;                  // OE0.P24 [24:24] rw
    wire       oe0_p25;                  // OE0.P25 [25:25] rw
    wire       oe0_p26;                  // OE0.P26 [26:26] rw
    wire       oe0_p27;                  // OE0.P27 [27:27] rw
    wire       oe0_p28;                  // OE0.P28 [28:28] rw
    wire       oe0_p29;                  // OE0.P29 [29:29] rw
    wire       oe0_p30;                  // OE0.P30 [30:30] rw
    wire       oe0_p31;                  // OE0.P31 [31:31] rw
    wire       oe1_p32;                  // OE1.P32 [0:0] rw
    wire       oe1_p33;                  // OE1.P33 [1:1] rw
    wire       oe1_p34;                  // OE1.P34 [2:2] rw
    wire       oe1_p35;                  // OE1.P35 [3:3] rw
    wire       oe1_p43;                  // OE1.P43 [11:11] rw
    wire       in0_p0;                   // IN0.P0 [0:0] ro, drive it in your logic
    wire       in0_p1;                   // IN0.P1 [1:1] ro, drive it in your logic
    wire       in0_p2;                   // IN0.P2 [2:2] ro, drive it in your logic
    wire       in0_p3;                   // IN0.P3 [3:3] ro, drive it in your logic
    wire       in0_p4;                   // IN0.P4 [4:4] ro, drive it in your logic
    wire       in0_p5;                   // IN0.P5 [5:5] ro, drive it in your logic
    wire       in0_p6;                   // IN0.P6 [6:6] ro, drive it in your logic
    wire       in0_p7;                   // IN0.P7 [7:7] ro, drive it in your logic
    wire       in0_p8;                   // IN0.P8 [8:8] ro, drive it in your logic
    wire       in0_p9;                   // IN0.P9 [9:9] ro, drive it in your logic
    wire       in0_p10;                  // IN0.P10 [10:10] ro, drive it in your logic
    wire       in0_p11;                  // IN0.P11 [11:11] ro, drive it in your logic
    wire       in0_p12;                  // IN0.P12 [12:12] ro, drive it in your logic
    wire       in0_p13;                  // IN0.P13 [13:13] ro, drive it in your logic
    wire       in0_p14;                  // IN0.P14 [14:14] ro, drive it in your logic
    wire       in0_p16;                  // IN0.P16 [16:16] ro, drive it in your logic
    wire       in0_p17;                  // IN0.P17 [17:17] ro, drive it in your logic
    wire       in0_p18;                  // IN0.P18 [18:18] ro, drive it in your logic
    wire       in0_p19;                  // IN0.P19 [19:19] ro, drive it in your logic
    wire       in0_p20;                  // IN0.P20 [20:20] ro, drive it in your logic
    wire       in0_p21;                  // IN0.P21 [21:21] ro, drive it in your logic
    wire       in0_p22;                  // IN0.P22 [22:22] ro, drive it in your logic
    wire       in0_p23;                  // IN0.P23 [23:23] ro, drive it in your logic
    wire       in0_p24;                  // IN0.P24 [24:24] ro, drive it in your logic
    wire       in0_p25;                  // IN0.P25 [25:25] ro, drive it in your logic
    wire       in0_p26;                  // IN0.P26 [26:26] ro, drive it in your logic
    wire       in0_p27;                  // IN0.P27 [27:27] ro, drive it in your logic
    wire       in0_p28;                  // IN0.P28 [28:28] ro, drive it in your logic
    wire       in0_p29;                  // IN0.P29 [29:29] ro, drive it in your logic
    wire       in0_p30;                  // IN0.P30 [30:30] ro, drive it in your logic
    wire       in0_p31;                  // IN0.P31 [31:31] ro, drive it in your logic
    wire       in1_p32;                  // IN1.P32 [0:0] ro, drive it in your logic
    wire       in1_p33;                  // IN1.P33 [1:1] ro, drive it in your logic
    wire       in1_p34;                  // IN1.P34 [2:2] ro, drive it in your logic
    wire       in1_p35;                  // IN1.P35 [3:3] ro, drive it in your logic
    wire       in1_p36;                  // IN1.P36 [4:4] ro, drive it in your logic
    wire       in1_p37;                  // IN1.P37 [5:5] ro, drive it in your logic
    wire       in1_p39;                  // IN1.P39 [7:7] ro, drive it in your logic
    wire       in1_p40;                  // IN1.P40 [8:8] ro, drive it in your logic
    wire       in1_p41;                  // IN1.P41 [9:9] ro, drive it in your logic
    wire       in1_p42;                  // IN1.P42 [10:10] ro, drive it in your logic
    wire       in1_p43;                  // IN1.P43 [11:11] ro, drive it in your logic
    wire [1:0] insel_uart0_rx_insel;     // INSEL_UART0_RX.INSEL [1:0] rw
    wire [1:0] insel_uart0_cts_insel;    // INSEL_UART0_CTS.INSEL [1:0] rw
    wire       insel_spi0_miso_insel;    // INSEL_SPI0_MISO.INSEL [0:0] rw
    wire       insel_psml0_trip0_insel;  // INSEL_PSML0_TRIP0.INSEL [0:0] rw
    wire       insel_psml1_trip0_insel;  // INSEL_PSML1_TRIP0.INSEL [0:0] rw
    wire       insel_psml1_trip1_insel;  // INSEL_PSML1_TRIP1.INSEL [0:0] rw
    wire       intr0_p0_level_low;       // INTR0.P0_LEVEL_LOW [0:0] ro, drive it in your logic
    wire       intr0_p0_level_high;      // INTR0.P0_LEVEL_HIGH [1:1] ro, drive it in your logic
    wire       intr0_p0_edge_low_set;    // INTR0.P0_EDGE_LOW [2:2] w1c source set: set, drive it in your logic
    wire       intr0_p0_edge_low;        // INTR0.P0_EDGE_LOW [2:2] w1c status
    wire       intr0_p0_edge_high_set;   // INTR0.P0_EDGE_HIGH [3:3] w1c source set: set, drive it in your logic
    wire       intr0_p0_edge_high;       // INTR0.P0_EDGE_HIGH [3:3] w1c status
    wire       intr0_p1_level_low;       // INTR0.P1_LEVEL_LOW [4:4] ro, drive it in your logic
    wire       intr0_p1_level_high;      // INTR0.P1_LEVEL_HIGH [5:5] ro, drive it in your logic
    wire       intr0_p1_edge_low_set;    // INTR0.P1_EDGE_LOW [6:6] w1c source set: set, drive it in your logic
    wire       intr0_p1_edge_low;        // INTR0.P1_EDGE_LOW [6:6] w1c status
    wire       intr0_p1_edge_high_set;   // INTR0.P1_EDGE_HIGH [7:7] w1c source set: set, drive it in your logic
    wire       intr0_p1_edge_high;       // INTR0.P1_EDGE_HIGH [7:7] w1c status
    wire       intr0_p2_level_low;       // INTR0.P2_LEVEL_LOW [8:8] ro, drive it in your logic
    wire       intr0_p2_level_high;      // INTR0.P2_LEVEL_HIGH [9:9] ro, drive it in your logic
    wire       intr0_p2_edge_low_set;    // INTR0.P2_EDGE_LOW [10:10] w1c source set: set, drive it in your logic
    wire       intr0_p2_edge_low;        // INTR0.P2_EDGE_LOW [10:10] w1c status
    wire       intr0_p2_edge_high_set;   // INTR0.P2_EDGE_HIGH [11:11] w1c source set: set, drive it in your logic
    wire       intr0_p2_edge_high;       // INTR0.P2_EDGE_HIGH [11:11] w1c status
    wire       intr0_p3_level_low;       // INTR0.P3_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       intr0_p3_level_high;      // INTR0.P3_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       intr0_p3_edge_low_set;    // INTR0.P3_EDGE_LOW [14:14] w1c source set: set, drive it in your logic
    wire       intr0_p3_edge_low;        // INTR0.P3_EDGE_LOW [14:14] w1c status
    wire       intr0_p3_edge_high_set;   // INTR0.P3_EDGE_HIGH [15:15] w1c source set: set, drive it in your logic
    wire       intr0_p3_edge_high;       // INTR0.P3_EDGE_HIGH [15:15] w1c status
    wire       intr0_p4_level_low;       // INTR0.P4_LEVEL_LOW [16:16] ro, drive it in your logic
    wire       intr0_p4_level_high;      // INTR0.P4_LEVEL_HIGH [17:17] ro, drive it in your logic
    wire       intr0_p4_edge_low_set;    // INTR0.P4_EDGE_LOW [18:18] w1c source set: set, drive it in your logic
    wire       intr0_p4_edge_low;        // INTR0.P4_EDGE_LOW [18:18] w1c status
    wire       intr0_p4_edge_high_set;   // INTR0.P4_EDGE_HIGH [19:19] w1c source set: set, drive it in your logic
    wire       intr0_p4_edge_high;       // INTR0.P4_EDGE_HIGH [19:19] w1c status
    wire       intr0_p5_level_low;       // INTR0.P5_LEVEL_LOW [20:20] ro, drive it in your logic
    wire       intr0_p5_level_high;      // INTR0.P5_LEVEL_HIGH [21:21] ro, drive it in your logic
    wire       intr0_p5_edge_low_set;    // INTR0.P5_EDGE_LOW [22:22] w1c source set: set, drive it in your logic
    wire       intr0_p5_edge_low;        // INTR0.P5_EDGE_LOW [22:22] w1c status
    wire       intr0_p5_edge_high_set;   // INTR0.P5_EDGE_HIGH [23:23] w1c source set: set, drive it in your logic
    wire       intr0_p5_edge_high;       // INTR0.P5_EDGE_HIGH [23:23] w1c status
    wire       intr0_p6_level_low;       // INTR0.P6_LEVEL_LOW [24:24] ro, drive it in your logic
    wire       intr0_p6_level_high;      // INTR0.P6_LEVEL_HIGH [25:25] ro, drive it in your logic
    wire       intr0_p6_edge_low_set;    // INTR0.P6_EDGE_LOW [26:26] w1c source set: set, drive it in your logic
    wire       intr0_p6_edge_low;        // INTR0.P6_EDGE_LOW [26:26] w1c status
    wire       intr0_p6_edge_high_set;   // INTR0.P6_EDGE_HIGH [27:27] w1c source set: set, drive it in your logic
    wire       intr0_p6_edge_high;       // INTR0.P6_EDGE_HIGH [27:27] w1c status
    wire       intr0_p7_level_low;       // INTR0.P7_LEVEL_LOW [28:28] ro, drive it in your logic
    wire       intr0_p7_level_high;      // INTR0.P7_LEVEL_HIGH [29:29] ro, drive it in your logic
    wire       intr0_p7_edge_low_set;    // INTR0.P7_EDGE_LOW [30:30] w1c source set: set, drive it in your logic
    wire       intr0_p7_edge_low;        // INTR0.P7_EDGE_LOW [30:30] w1c status
    wire       intr0_p7_edge_high_set;   // INTR0.P7_EDGE_HIGH [31:31] w1c source set: set, drive it in your logic
    wire       intr0_p7_edge_high;       // INTR0.P7_EDGE_HIGH [31:31] w1c status
    wire       intr1_p8_level_low;       // INTR1.P8_LEVEL_LOW [0:0] ro, drive it in your logic
    wire       intr1_p8_level_high;      // INTR1.P8_LEVEL_HIGH [1:1] ro, drive it in your logic
    wire       intr1_p8_edge_low_set;    // INTR1.P8_EDGE_LOW [2:2] w1c source set: set, drive it in your logic
    wire       intr1_p8_edge_low;        // INTR1.P8_EDGE_LOW [2:2] w1c status
    wire       intr1_p8_edge_high_set;   // INTR1.P8_EDGE_HIGH [3:3] w1c source set: set, drive it in your logic
    wire       intr1_p8_edge_high;       // INTR1.P8_EDGE_HIGH [3:3] w1c status
    wire       intr1_p9_level_low;       // INTR1.P9_LEVEL_LOW [4:4] ro, drive it in your logic
    wire       intr1_p9_level_high;      // INTR1.P9_LEVEL_HIGH [5:5] ro, drive it in your logic
    wire       intr1_p9_edge_low_set;    // INTR1.P9_EDGE_LOW [6:6] w1c source set: set, drive it in your logic
    wire       intr1_p9_edge_low;        // INTR1.P9_EDGE_LOW [6:6] w1c status
    wire       intr1_p9_edge_high_set;   // INTR1.P9_EDGE_HIGH [7:7] w1c source set: set, drive it in your logic
    wire       intr1_p9_edge_high;       // INTR1.P9_EDGE_HIGH [7:7] w1c status
    wire       intr1_p10_level_low;      // INTR1.P10_LEVEL_LOW [8:8] ro, drive it in your logic
    wire       intr1_p10_level_high;     // INTR1.P10_LEVEL_HIGH [9:9] ro, drive it in your logic
    wire       intr1_p10_edge_low_set;   // INTR1.P10_EDGE_LOW [10:10] w1c source set: set, drive it in your logic
    wire       intr1_p10_edge_low;       // INTR1.P10_EDGE_LOW [10:10] w1c status
    wire       intr1_p10_edge_high_set;  // INTR1.P10_EDGE_HIGH [11:11] w1c source set: set, drive it in your logic
    wire       intr1_p10_edge_high;      // INTR1.P10_EDGE_HIGH [11:11] w1c status
    wire       intr1_p11_level_low;      // INTR1.P11_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       intr1_p11_level_high;     // INTR1.P11_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       intr1_p11_edge_low_set;   // INTR1.P11_EDGE_LOW [14:14] w1c source set: set, drive it in your logic
    wire       intr1_p11_edge_low;       // INTR1.P11_EDGE_LOW [14:14] w1c status
    wire       intr1_p11_edge_high_set;  // INTR1.P11_EDGE_HIGH [15:15] w1c source set: set, drive it in your logic
    wire       intr1_p11_edge_high;      // INTR1.P11_EDGE_HIGH [15:15] w1c status
    wire       intr1_p12_level_low;      // INTR1.P12_LEVEL_LOW [16:16] ro, drive it in your logic
    wire       intr1_p12_level_high;     // INTR1.P12_LEVEL_HIGH [17:17] ro, drive it in your logic
    wire       intr1_p12_edge_low_set;   // INTR1.P12_EDGE_LOW [18:18] w1c source set: set, drive it in your logic
    wire       intr1_p12_edge_low;       // INTR1.P12_EDGE_LOW [18:18] w1c status
    wire       intr1_p12_edge_high_set;  // INTR1.P12_EDGE_HIGH [19:19] w1c source set: set, drive it in your logic
    wire       intr1_p12_edge_high;      // INTR1.P12_EDGE_HIGH [19:19] w1c status
    wire       intr1_p13_level_low;      // INTR1.P13_LEVEL_LOW [20:20] ro, drive it in your logic
    wire       intr1_p13_level_high;     // INTR1.P13_LEVEL_HIGH [21:21] ro, drive it in your logic
    wire       intr1_p13_edge_low_set;   // INTR1.P13_EDGE_LOW [22:22] w1c source set: set, drive it in your logic
    wire       intr1_p13_edge_low;       // INTR1.P13_EDGE_LOW [22:22] w1c status
    wire       intr1_p13_edge_high_set;  // INTR1.P13_EDGE_HIGH [23:23] w1c source set: set, drive it in your logic
    wire       intr1_p13_edge_high;      // INTR1.P13_EDGE_HIGH [23:23] w1c status
    wire       intr1_p14_level_low;      // INTR1.P14_LEVEL_LOW [24:24] ro, drive it in your logic
    wire       intr1_p14_level_high;     // INTR1.P14_LEVEL_HIGH [25:25] ro, drive it in your logic
    wire       intr1_p14_edge_low_set;   // INTR1.P14_EDGE_LOW [26:26] w1c source set: set, drive it in your logic
    wire       intr1_p14_edge_low;       // INTR1.P14_EDGE_LOW [26:26] w1c status
    wire       intr1_p14_edge_high_set;  // INTR1.P14_EDGE_HIGH [27:27] w1c source set: set, drive it in your logic
    wire       intr1_p14_edge_high;      // INTR1.P14_EDGE_HIGH [27:27] w1c status
    wire       intr2_p19_level_low;      // INTR2.P19_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       intr2_p19_level_high;     // INTR2.P19_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       intr2_p19_edge_low_set;   // INTR2.P19_EDGE_LOW [14:14] w1c source set: set, drive it in your logic
    wire       intr2_p19_edge_low;       // INTR2.P19_EDGE_LOW [14:14] w1c status
    wire       intr2_p19_edge_high_set;  // INTR2.P19_EDGE_HIGH [15:15] w1c source set: set, drive it in your logic
    wire       intr2_p19_edge_high;      // INTR2.P19_EDGE_HIGH [15:15] w1c status
    wire       intr2_p20_level_low;      // INTR2.P20_LEVEL_LOW [16:16] ro, drive it in your logic
    wire       intr2_p20_level_high;     // INTR2.P20_LEVEL_HIGH [17:17] ro, drive it in your logic
    wire       intr2_p20_edge_low_set;   // INTR2.P20_EDGE_LOW [18:18] w1c source set: set, drive it in your logic
    wire       intr2_p20_edge_low;       // INTR2.P20_EDGE_LOW [18:18] w1c status
    wire       intr2_p20_edge_high_set;  // INTR2.P20_EDGE_HIGH [19:19] w1c source set: set, drive it in your logic
    wire       intr2_p20_edge_high;      // INTR2.P20_EDGE_HIGH [19:19] w1c status
    wire       intr2_p21_level_low;      // INTR2.P21_LEVEL_LOW [20:20] ro, drive it in your logic
    wire       intr2_p21_level_high;     // INTR2.P21_LEVEL_HIGH [21:21] ro, drive it in your logic
    wire       intr2_p21_edge_low_set;   // INTR2.P21_EDGE_LOW [22:22] w1c source set: set, drive it in your logic
    wire       intr2_p21_edge_low;       // INTR2.P21_EDGE_LOW [22:22] w1c status
    wire       intr2_p21_edge_high_set;  // INTR2.P21_EDGE_HIGH [23:23] w1c source set: set, drive it in your logic
    wire       intr2_p21_edge_high;      // INTR2.P21_EDGE_HIGH [23:23] w1c status
    wire       intr2_p22_level_low;      // INTR2.P22_LEVEL_LOW [24:24] ro, drive it in your logic
    wire       intr2_p22_level_high;     // INTR2.P22_LEVEL_HIGH [25:25] ro, drive it in your logic
    wire       intr2_p22_edge_low_set;   // INTR2.P22_EDGE_LOW [26:26] w1c source set: set, drive it in your logic
    wire       intr2_p22_edge_low;       // INTR2.P22_EDGE_LOW [26:26] w1c status
    wire       intr2_p22_edge_high_set;  // INTR2.P22_EDGE_HIGH [27:27] w1c source set: set, drive it in your logic
    wire       intr2_p22_edge_high;      // INTR2.P22_EDGE_HIGH [27:27] w1c status
    wire       intr2_p23_level_low;      // INTR2.P23_LEVEL_LOW [28:28] ro, drive it in your logic
    wire       intr2_p23_level_high;     // INTR2.P23_LEVEL_HIGH [29:29] ro, drive it in your logic
    wire       intr2_p23_edge_low_set;   // INTR2.P23_EDGE_LOW [30:30] w1c source set: set, drive it in your logic
    wire       intr2_p23_edge_low;       // INTR2.P23_EDGE_LOW [30:30] w1c status
    wire       intr2_p23_edge_high_set;  // INTR2.P23_EDGE_HIGH [31:31] w1c source set: set, drive it in your logic
    wire       intr2_p23_edge_high;      // INTR2.P23_EDGE_HIGH [31:31] w1c status
    wire       intr3_p24_level_low;      // INTR3.P24_LEVEL_LOW [0:0] ro, drive it in your logic
    wire       intr3_p24_level_high;     // INTR3.P24_LEVEL_HIGH [1:1] ro, drive it in your logic
    wire       intr3_p24_edge_low_set;   // INTR3.P24_EDGE_LOW [2:2] w1c source set: set, drive it in your logic
    wire       intr3_p24_edge_low;       // INTR3.P24_EDGE_LOW [2:2] w1c status
    wire       intr3_p24_edge_high_set;  // INTR3.P24_EDGE_HIGH [3:3] w1c source set: set, drive it in your logic
    wire       intr3_p24_edge_high;      // INTR3.P24_EDGE_HIGH [3:3] w1c status
    wire       intr3_p25_level_low;      // INTR3.P25_LEVEL_LOW [4:4] ro, drive it in your logic
    wire       intr3_p25_level_high;     // INTR3.P25_LEVEL_HIGH [5:5] ro, drive it in your logic
    wire       intr3_p25_edge_low_set;   // INTR3.P25_EDGE_LOW [6:6] w1c source set: set, drive it in your logic
    wire       intr3_p25_edge_low;       // INTR3.P25_EDGE_LOW [6:6] w1c status
    wire       intr3_p25_edge_high_set;  // INTR3.P25_EDGE_HIGH [7:7] w1c source set: set, drive it in your logic
    wire       intr3_p25_edge_high;      // INTR3.P25_EDGE_HIGH [7:7] w1c status
    wire       intr3_p26_level_low;      // INTR3.P26_LEVEL_LOW [8:8] ro, drive it in your logic
    wire       intr3_p26_level_high;     // INTR3.P26_LEVEL_HIGH [9:9] ro, drive it in your logic
    wire       intr3_p26_edge_low_set;   // INTR3.P26_EDGE_LOW [10:10] w1c source set: set, drive it in your logic
    wire       intr3_p26_edge_low;       // INTR3.P26_EDGE_LOW [10:10] w1c status
    wire       intr3_p26_edge_high_set;  // INTR3.P26_EDGE_HIGH [11:11] w1c source set: set, drive it in your logic
    wire       intr3_p26_edge_high;      // INTR3.P26_EDGE_HIGH [11:11] w1c status
    wire       intr3_p27_level_low;      // INTR3.P27_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       intr3_p27_level_high;     // INTR3.P27_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       intr3_p27_edge_low_set;   // INTR3.P27_EDGE_LOW [14:14] w1c source set: set, drive it in your logic
    wire       intr3_p27_edge_low;       // INTR3.P27_EDGE_LOW [14:14] w1c status
    wire       intr3_p27_edge_high_set;  // INTR3.P27_EDGE_HIGH [15:15] w1c source set: set, drive it in your logic
    wire       intr3_p27_edge_high;      // INTR3.P27_EDGE_HIGH [15:15] w1c status
    wire       intr3_p28_level_low;      // INTR3.P28_LEVEL_LOW [16:16] ro, drive it in your logic
    wire       intr3_p28_level_high;     // INTR3.P28_LEVEL_HIGH [17:17] ro, drive it in your logic
    wire       intr3_p28_edge_low_set;   // INTR3.P28_EDGE_LOW [18:18] w1c source set: set, drive it in your logic
    wire       intr3_p28_edge_low;       // INTR3.P28_EDGE_LOW [18:18] w1c status
    wire       intr3_p28_edge_high_set;  // INTR3.P28_EDGE_HIGH [19:19] w1c source set: set, drive it in your logic
    wire       intr3_p28_edge_high;      // INTR3.P28_EDGE_HIGH [19:19] w1c status
    wire       intr3_p29_level_low;      // INTR3.P29_LEVEL_LOW [20:20] ro, drive it in your logic
    wire       intr3_p29_level_high;     // INTR3.P29_LEVEL_HIGH [21:21] ro, drive it in your logic
    wire       intr3_p29_edge_low_set;   // INTR3.P29_EDGE_LOW [22:22] w1c source set: set, drive it in your logic
    wire       intr3_p29_edge_low;       // INTR3.P29_EDGE_LOW [22:22] w1c status
    wire       intr3_p29_edge_high_set;  // INTR3.P29_EDGE_HIGH [23:23] w1c source set: set, drive it in your logic
    wire       intr3_p29_edge_high;      // INTR3.P29_EDGE_HIGH [23:23] w1c status
    wire       intr3_p30_level_low;      // INTR3.P30_LEVEL_LOW [24:24] ro, drive it in your logic
    wire       intr3_p30_level_high;     // INTR3.P30_LEVEL_HIGH [25:25] ro, drive it in your logic
    wire       intr3_p30_edge_low_set;   // INTR3.P30_EDGE_LOW [26:26] w1c source set: set, drive it in your logic
    wire       intr3_p30_edge_low;       // INTR3.P30_EDGE_LOW [26:26] w1c status
    wire       intr3_p30_edge_high_set;  // INTR3.P30_EDGE_HIGH [27:27] w1c source set: set, drive it in your logic
    wire       intr3_p30_edge_high;      // INTR3.P30_EDGE_HIGH [27:27] w1c status
    wire       intr3_p31_level_low;      // INTR3.P31_LEVEL_LOW [28:28] ro, drive it in your logic
    wire       intr3_p31_level_high;     // INTR3.P31_LEVEL_HIGH [29:29] ro, drive it in your logic
    wire       intr3_p31_edge_low_set;   // INTR3.P31_EDGE_LOW [30:30] w1c source set: set, drive it in your logic
    wire       intr3_p31_edge_low;       // INTR3.P31_EDGE_LOW [30:30] w1c status
    wire       intr3_p31_edge_high_set;  // INTR3.P31_EDGE_HIGH [31:31] w1c source set: set, drive it in your logic
    wire       intr3_p31_edge_high;      // INTR3.P31_EDGE_HIGH [31:31] w1c status
    wire       intr4_p32_level_low;      // INTR4.P32_LEVEL_LOW [0:0] ro, drive it in your logic
    wire       intr4_p32_level_high;     // INTR4.P32_LEVEL_HIGH [1:1] ro, drive it in your logic
    wire       intr4_p32_edge_low_set;   // INTR4.P32_EDGE_LOW [2:2] w1c source set: set, drive it in your logic
    wire       intr4_p32_edge_low;       // INTR4.P32_EDGE_LOW [2:2] w1c status
    wire       intr4_p32_edge_high_set;  // INTR4.P32_EDGE_HIGH [3:3] w1c source set: set, drive it in your logic
    wire       intr4_p32_edge_high;      // INTR4.P32_EDGE_HIGH [3:3] w1c status
    wire       intr4_p33_level_low;      // INTR4.P33_LEVEL_LOW [4:4] ro, drive it in your logic
    wire       intr4_p33_level_high;     // INTR4.P33_LEVEL_HIGH [5:5] ro, drive it in your logic
    wire       intr4_p33_edge_low_set;   // INTR4.P33_EDGE_LOW [6:6] w1c source set: set, drive it in your logic
    wire       intr4_p33_edge_low;       // INTR4.P33_EDGE_LOW [6:6] w1c status
    wire       intr4_p33_edge_high_set;  // INTR4.P33_EDGE_HIGH [7:7] w1c source set: set, drive it in your logic
    wire       intr4_p33_edge_high;      // INTR4.P33_EDGE_HIGH [7:7] w1c status
    wire       intr4_p34_level_low;      // INTR4.P34_LEVEL_LOW [8:8] ro, drive it in your logic
    wire       intr4_p34_level_high;     // INTR4.P34_LEVEL_HIGH [9:9] ro, drive it in your logic
    wire       intr4_p34_edge_low_set;   // INTR4.P34_EDGE_LOW [10:10] w1c source set: set, drive it in your logic
    wire       intr4_p34_edge_low;       // INTR4.P34_EDGE_LOW [10:10] w1c status
    wire       intr4_p34_edge_high_set;  // INTR4.P34_EDGE_HIGH [11:11] w1c source set: set, drive it in your logic
    wire       intr4_p34_edge_high;      // INTR4.P34_EDGE_HIGH [11:11] w1c status
    wire       intr4_p35_level_low;      // INTR4.P35_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       intr4_p35_level_high;     // INTR4.P35_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       intr4_p35_edge_low_set;   // INTR4.P35_EDGE_LOW [14:14] w1c source set: set, drive it in your logic
    wire       intr4_p35_edge_low;       // INTR4.P35_EDGE_LOW [14:14] w1c status
    wire       intr4_p35_edge_high_set;  // INTR4.P35_EDGE_HIGH [15:15] w1c source set: set, drive it in your logic
    wire       intr4_p35_edge_high;      // INTR4.P35_EDGE_HIGH [15:15] w1c status
    wire       intr5_p43_level_low;      // INTR5.P43_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       intr5_p43_level_high;     // INTR5.P43_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       intr5_p43_edge_low_set;   // INTR5.P43_EDGE_LOW [14:14] w1c source set: set, drive it in your logic
    wire       intr5_p43_edge_low;       // INTR5.P43_EDGE_LOW [14:14] w1c status
    wire       intr5_p43_edge_high_set;  // INTR5.P43_EDGE_HIGH [15:15] w1c source set: set, drive it in your logic
    wire       intr5_p43_edge_high;      // INTR5.P43_EDGE_HIGH [15:15] w1c status
    wire       inte0_p0_level_low;       // INTE0.P0_LEVEL_LOW [0:0] rw
    wire       inte0_p0_level_high;      // INTE0.P0_LEVEL_HIGH [1:1] rw
    wire       inte0_p0_edge_low;        // INTE0.P0_EDGE_LOW [2:2] rw
    wire       inte0_p0_edge_high;       // INTE0.P0_EDGE_HIGH [3:3] rw
    wire       inte0_p1_level_low;       // INTE0.P1_LEVEL_LOW [4:4] rw
    wire       inte0_p1_level_high;      // INTE0.P1_LEVEL_HIGH [5:5] rw
    wire       inte0_p1_edge_low;        // INTE0.P1_EDGE_LOW [6:6] rw
    wire       inte0_p1_edge_high;       // INTE0.P1_EDGE_HIGH [7:7] rw
    wire       inte0_p2_level_low;       // INTE0.P2_LEVEL_LOW [8:8] rw
    wire       inte0_p2_level_high;      // INTE0.P2_LEVEL_HIGH [9:9] rw
    wire       inte0_p2_edge_low;        // INTE0.P2_EDGE_LOW [10:10] rw
    wire       inte0_p2_edge_high;       // INTE0.P2_EDGE_HIGH [11:11] rw
    wire       inte0_p3_level_low;       // INTE0.P3_LEVEL_LOW [12:12] rw
    wire       inte0_p3_level_high;      // INTE0.P3_LEVEL_HIGH [13:13] rw
    wire       inte0_p3_edge_low;        // INTE0.P3_EDGE_LOW [14:14] rw
    wire       inte0_p3_edge_high;       // INTE0.P3_EDGE_HIGH [15:15] rw
    wire       inte0_p4_level_low;       // INTE0.P4_LEVEL_LOW [16:16] rw
    wire       inte0_p4_level_high;      // INTE0.P4_LEVEL_HIGH [17:17] rw
    wire       inte0_p4_edge_low;        // INTE0.P4_EDGE_LOW [18:18] rw
    wire       inte0_p4_edge_high;       // INTE0.P4_EDGE_HIGH [19:19] rw
    wire       inte0_p5_level_low;       // INTE0.P5_LEVEL_LOW [20:20] rw
    wire       inte0_p5_level_high;      // INTE0.P5_LEVEL_HIGH [21:21] rw
    wire       inte0_p5_edge_low;        // INTE0.P5_EDGE_LOW [22:22] rw
    wire       inte0_p5_edge_high;       // INTE0.P5_EDGE_HIGH [23:23] rw
    wire       inte0_p6_level_low;       // INTE0.P6_LEVEL_LOW [24:24] rw
    wire       inte0_p6_level_high;      // INTE0.P6_LEVEL_HIGH [25:25] rw
    wire       inte0_p6_edge_low;        // INTE0.P6_EDGE_LOW [26:26] rw
    wire       inte0_p6_edge_high;       // INTE0.P6_EDGE_HIGH [27:27] rw
    wire       inte0_p7_level_low;       // INTE0.P7_LEVEL_LOW [28:28] rw
    wire       inte0_p7_level_high;      // INTE0.P7_LEVEL_HIGH [29:29] rw
    wire       inte0_p7_edge_low;        // INTE0.P7_EDGE_LOW [30:30] rw
    wire       inte0_p7_edge_high;       // INTE0.P7_EDGE_HIGH [31:31] rw
    wire       inte1_p8_level_low;       // INTE1.P8_LEVEL_LOW [0:0] rw
    wire       inte1_p8_level_high;      // INTE1.P8_LEVEL_HIGH [1:1] rw
    wire       inte1_p8_edge_low;        // INTE1.P8_EDGE_LOW [2:2] rw
    wire       inte1_p8_edge_high;       // INTE1.P8_EDGE_HIGH [3:3] rw
    wire       inte1_p9_level_low;       // INTE1.P9_LEVEL_LOW [4:4] rw
    wire       inte1_p9_level_high;      // INTE1.P9_LEVEL_HIGH [5:5] rw
    wire       inte1_p9_edge_low;        // INTE1.P9_EDGE_LOW [6:6] rw
    wire       inte1_p9_edge_high;       // INTE1.P9_EDGE_HIGH [7:7] rw
    wire       inte1_p10_level_low;      // INTE1.P10_LEVEL_LOW [8:8] rw
    wire       inte1_p10_level_high;     // INTE1.P10_LEVEL_HIGH [9:9] rw
    wire       inte1_p10_edge_low;       // INTE1.P10_EDGE_LOW [10:10] rw
    wire       inte1_p10_edge_high;      // INTE1.P10_EDGE_HIGH [11:11] rw
    wire       inte1_p11_level_low;      // INTE1.P11_LEVEL_LOW [12:12] rw
    wire       inte1_p11_level_high;     // INTE1.P11_LEVEL_HIGH [13:13] rw
    wire       inte1_p11_edge_low;       // INTE1.P11_EDGE_LOW [14:14] rw
    wire       inte1_p11_edge_high;      // INTE1.P11_EDGE_HIGH [15:15] rw
    wire       inte1_p12_level_low;      // INTE1.P12_LEVEL_LOW [16:16] rw
    wire       inte1_p12_level_high;     // INTE1.P12_LEVEL_HIGH [17:17] rw
    wire       inte1_p12_edge_low;       // INTE1.P12_EDGE_LOW [18:18] rw
    wire       inte1_p12_edge_high;      // INTE1.P12_EDGE_HIGH [19:19] rw
    wire       inte1_p13_level_low;      // INTE1.P13_LEVEL_LOW [20:20] rw
    wire       inte1_p13_level_high;     // INTE1.P13_LEVEL_HIGH [21:21] rw
    wire       inte1_p13_edge_low;       // INTE1.P13_EDGE_LOW [22:22] rw
    wire       inte1_p13_edge_high;      // INTE1.P13_EDGE_HIGH [23:23] rw
    wire       inte1_p14_level_low;      // INTE1.P14_LEVEL_LOW [24:24] rw
    wire       inte1_p14_level_high;     // INTE1.P14_LEVEL_HIGH [25:25] rw
    wire       inte1_p14_edge_low;       // INTE1.P14_EDGE_LOW [26:26] rw
    wire       inte1_p14_edge_high;      // INTE1.P14_EDGE_HIGH [27:27] rw
    wire       inte2_p19_level_low;      // INTE2.P19_LEVEL_LOW [12:12] rw
    wire       inte2_p19_level_high;     // INTE2.P19_LEVEL_HIGH [13:13] rw
    wire       inte2_p19_edge_low;       // INTE2.P19_EDGE_LOW [14:14] rw
    wire       inte2_p19_edge_high;      // INTE2.P19_EDGE_HIGH [15:15] rw
    wire       inte2_p20_level_low;      // INTE2.P20_LEVEL_LOW [16:16] rw
    wire       inte2_p20_level_high;     // INTE2.P20_LEVEL_HIGH [17:17] rw
    wire       inte2_p20_edge_low;       // INTE2.P20_EDGE_LOW [18:18] rw
    wire       inte2_p20_edge_high;      // INTE2.P20_EDGE_HIGH [19:19] rw
    wire       inte2_p21_level_low;      // INTE2.P21_LEVEL_LOW [20:20] rw
    wire       inte2_p21_level_high;     // INTE2.P21_LEVEL_HIGH [21:21] rw
    wire       inte2_p21_edge_low;       // INTE2.P21_EDGE_LOW [22:22] rw
    wire       inte2_p21_edge_high;      // INTE2.P21_EDGE_HIGH [23:23] rw
    wire       inte2_p22_level_low;      // INTE2.P22_LEVEL_LOW [24:24] rw
    wire       inte2_p22_level_high;     // INTE2.P22_LEVEL_HIGH [25:25] rw
    wire       inte2_p22_edge_low;       // INTE2.P22_EDGE_LOW [26:26] rw
    wire       inte2_p22_edge_high;      // INTE2.P22_EDGE_HIGH [27:27] rw
    wire       inte2_p23_level_low;      // INTE2.P23_LEVEL_LOW [28:28] rw
    wire       inte2_p23_level_high;     // INTE2.P23_LEVEL_HIGH [29:29] rw
    wire       inte2_p23_edge_low;       // INTE2.P23_EDGE_LOW [30:30] rw
    wire       inte2_p23_edge_high;      // INTE2.P23_EDGE_HIGH [31:31] rw
    wire       inte3_p24_level_low;      // INTE3.P24_LEVEL_LOW [0:0] rw
    wire       inte3_p24_level_high;     // INTE3.P24_LEVEL_HIGH [1:1] rw
    wire       inte3_p24_edge_low;       // INTE3.P24_EDGE_LOW [2:2] rw
    wire       inte3_p24_edge_high;      // INTE3.P24_EDGE_HIGH [3:3] rw
    wire       inte3_p25_level_low;      // INTE3.P25_LEVEL_LOW [4:4] rw
    wire       inte3_p25_level_high;     // INTE3.P25_LEVEL_HIGH [5:5] rw
    wire       inte3_p25_edge_low;       // INTE3.P25_EDGE_LOW [6:6] rw
    wire       inte3_p25_edge_high;      // INTE3.P25_EDGE_HIGH [7:7] rw
    wire       inte3_p26_level_low;      // INTE3.P26_LEVEL_LOW [8:8] rw
    wire       inte3_p26_level_high;     // INTE3.P26_LEVEL_HIGH [9:9] rw
    wire       inte3_p26_edge_low;       // INTE3.P26_EDGE_LOW [10:10] rw
    wire       inte3_p26_edge_high;      // INTE3.P26_EDGE_HIGH [11:11] rw
    wire       inte3_p27_level_low;      // INTE3.P27_LEVEL_LOW [12:12] rw
    wire       inte3_p27_level_high;     // INTE3.P27_LEVEL_HIGH [13:13] rw
    wire       inte3_p27_edge_low;       // INTE3.P27_EDGE_LOW [14:14] rw
    wire       inte3_p27_edge_high;      // INTE3.P27_EDGE_HIGH [15:15] rw
    wire       inte3_p28_level_low;      // INTE3.P28_LEVEL_LOW [16:16] rw
    wire       inte3_p28_level_high;     // INTE3.P28_LEVEL_HIGH [17:17] rw
    wire       inte3_p28_edge_low;       // INTE3.P28_EDGE_LOW [18:18] rw
    wire       inte3_p28_edge_high;      // INTE3.P28_EDGE_HIGH [19:19] rw
    wire       inte3_p29_level_low;      // INTE3.P29_LEVEL_LOW [20:20] rw
    wire       inte3_p29_level_high;     // INTE3.P29_LEVEL_HIGH [21:21] rw
    wire       inte3_p29_edge_low;       // INTE3.P29_EDGE_LOW [22:22] rw
    wire       inte3_p29_edge_high;      // INTE3.P29_EDGE_HIGH [23:23] rw
    wire       inte3_p30_level_low;      // INTE3.P30_LEVEL_LOW [24:24] rw
    wire       inte3_p30_level_high;     // INTE3.P30_LEVEL_HIGH [25:25] rw
    wire       inte3_p30_edge_low;       // INTE3.P30_EDGE_LOW [26:26] rw
    wire       inte3_p30_edge_high;      // INTE3.P30_EDGE_HIGH [27:27] rw
    wire       inte3_p31_level_low;      // INTE3.P31_LEVEL_LOW [28:28] rw
    wire       inte3_p31_level_high;     // INTE3.P31_LEVEL_HIGH [29:29] rw
    wire       inte3_p31_edge_low;       // INTE3.P31_EDGE_LOW [30:30] rw
    wire       inte3_p31_edge_high;      // INTE3.P31_EDGE_HIGH [31:31] rw
    wire       inte4_p32_level_low;      // INTE4.P32_LEVEL_LOW [0:0] rw
    wire       inte4_p32_level_high;     // INTE4.P32_LEVEL_HIGH [1:1] rw
    wire       inte4_p32_edge_low;       // INTE4.P32_EDGE_LOW [2:2] rw
    wire       inte4_p32_edge_high;      // INTE4.P32_EDGE_HIGH [3:3] rw
    wire       inte4_p33_level_low;      // INTE4.P33_LEVEL_LOW [4:4] rw
    wire       inte4_p33_level_high;     // INTE4.P33_LEVEL_HIGH [5:5] rw
    wire       inte4_p33_edge_low;       // INTE4.P33_EDGE_LOW [6:6] rw
    wire       inte4_p33_edge_high;      // INTE4.P33_EDGE_HIGH [7:7] rw
    wire       inte4_p34_level_low;      // INTE4.P34_LEVEL_LOW [8:8] rw
    wire       inte4_p34_level_high;     // INTE4.P34_LEVEL_HIGH [9:9] rw
    wire       inte4_p34_edge_low;       // INTE4.P34_EDGE_LOW [10:10] rw
    wire       inte4_p34_edge_high;      // INTE4.P34_EDGE_HIGH [11:11] rw
    wire       inte4_p35_level_low;      // INTE4.P35_LEVEL_LOW [12:12] rw
    wire       inte4_p35_level_high;     // INTE4.P35_LEVEL_HIGH [13:13] rw
    wire       inte4_p35_edge_low;       // INTE4.P35_EDGE_LOW [14:14] rw
    wire       inte4_p35_edge_high;      // INTE4.P35_EDGE_HIGH [15:15] rw
    wire       inte5_p43_level_low;      // INTE5.P43_LEVEL_LOW [12:12] rw
    wire       inte5_p43_level_high;     // INTE5.P43_LEVEL_HIGH [13:13] rw
    wire       inte5_p43_edge_low;       // INTE5.P43_EDGE_LOW [14:14] rw
    wire       inte5_p43_edge_high;      // INTE5.P43_EDGE_HIGH [15:15] rw
    wire       ints0_p0_level_low;       // INTS0.P0_LEVEL_LOW [0:0] ro, drive it in your logic
    wire       ints0_p0_level_high;      // INTS0.P0_LEVEL_HIGH [1:1] ro, drive it in your logic
    wire       ints0_p0_edge_low;        // INTS0.P0_EDGE_LOW [2:2] ro, drive it in your logic
    wire       ints0_p0_edge_high;       // INTS0.P0_EDGE_HIGH [3:3] ro, drive it in your logic
    wire       ints0_p1_level_low;       // INTS0.P1_LEVEL_LOW [4:4] ro, drive it in your logic
    wire       ints0_p1_level_high;      // INTS0.P1_LEVEL_HIGH [5:5] ro, drive it in your logic
    wire       ints0_p1_edge_low;        // INTS0.P1_EDGE_LOW [6:6] ro, drive it in your logic
    wire       ints0_p1_edge_high;       // INTS0.P1_EDGE_HIGH [7:7] ro, drive it in your logic
    wire       ints0_p2_level_low;       // INTS0.P2_LEVEL_LOW [8:8] ro, drive it in your logic
    wire       ints0_p2_level_high;      // INTS0.P2_LEVEL_HIGH [9:9] ro, drive it in your logic
    wire       ints0_p2_edge_low;        // INTS0.P2_EDGE_LOW [10:10] ro, drive it in your logic
    wire       ints0_p2_edge_high;       // INTS0.P2_EDGE_HIGH [11:11] ro, drive it in your logic
    wire       ints0_p3_level_low;       // INTS0.P3_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       ints0_p3_level_high;      // INTS0.P3_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       ints0_p3_edge_low;        // INTS0.P3_EDGE_LOW [14:14] ro, drive it in your logic
    wire       ints0_p3_edge_high;       // INTS0.P3_EDGE_HIGH [15:15] ro, drive it in your logic
    wire       ints0_p4_level_low;       // INTS0.P4_LEVEL_LOW [16:16] ro, drive it in your logic
    wire       ints0_p4_level_high;      // INTS0.P4_LEVEL_HIGH [17:17] ro, drive it in your logic
    wire       ints0_p4_edge_low;        // INTS0.P4_EDGE_LOW [18:18] ro, drive it in your logic
    wire       ints0_p4_edge_high;       // INTS0.P4_EDGE_HIGH [19:19] ro, drive it in your logic
    wire       ints0_p5_level_low;       // INTS0.P5_LEVEL_LOW [20:20] ro, drive it in your logic
    wire       ints0_p5_level_high;      // INTS0.P5_LEVEL_HIGH [21:21] ro, drive it in your logic
    wire       ints0_p5_edge_low;        // INTS0.P5_EDGE_LOW [22:22] ro, drive it in your logic
    wire       ints0_p5_edge_high;       // INTS0.P5_EDGE_HIGH [23:23] ro, drive it in your logic
    wire       ints0_p6_level_low;       // INTS0.P6_LEVEL_LOW [24:24] ro, drive it in your logic
    wire       ints0_p6_level_high;      // INTS0.P6_LEVEL_HIGH [25:25] ro, drive it in your logic
    wire       ints0_p6_edge_low;        // INTS0.P6_EDGE_LOW [26:26] ro, drive it in your logic
    wire       ints0_p6_edge_high;       // INTS0.P6_EDGE_HIGH [27:27] ro, drive it in your logic
    wire       ints0_p7_level_low;       // INTS0.P7_LEVEL_LOW [28:28] ro, drive it in your logic
    wire       ints0_p7_level_high;      // INTS0.P7_LEVEL_HIGH [29:29] ro, drive it in your logic
    wire       ints0_p7_edge_low;        // INTS0.P7_EDGE_LOW [30:30] ro, drive it in your logic
    wire       ints0_p7_edge_high;       // INTS0.P7_EDGE_HIGH [31:31] ro, drive it in your logic
    wire       ints1_p8_level_low;       // INTS1.P8_LEVEL_LOW [0:0] ro, drive it in your logic
    wire       ints1_p8_level_high;      // INTS1.P8_LEVEL_HIGH [1:1] ro, drive it in your logic
    wire       ints1_p8_edge_low;        // INTS1.P8_EDGE_LOW [2:2] ro, drive it in your logic
    wire       ints1_p8_edge_high;       // INTS1.P8_EDGE_HIGH [3:3] ro, drive it in your logic
    wire       ints1_p9_level_low;       // INTS1.P9_LEVEL_LOW [4:4] ro, drive it in your logic
    wire       ints1_p9_level_high;      // INTS1.P9_LEVEL_HIGH [5:5] ro, drive it in your logic
    wire       ints1_p9_edge_low;        // INTS1.P9_EDGE_LOW [6:6] ro, drive it in your logic
    wire       ints1_p9_edge_high;       // INTS1.P9_EDGE_HIGH [7:7] ro, drive it in your logic
    wire       ints1_p10_level_low;      // INTS1.P10_LEVEL_LOW [8:8] ro, drive it in your logic
    wire       ints1_p10_level_high;     // INTS1.P10_LEVEL_HIGH [9:9] ro, drive it in your logic
    wire       ints1_p10_edge_low;       // INTS1.P10_EDGE_LOW [10:10] ro, drive it in your logic
    wire       ints1_p10_edge_high;      // INTS1.P10_EDGE_HIGH [11:11] ro, drive it in your logic
    wire       ints1_p11_level_low;      // INTS1.P11_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       ints1_p11_level_high;     // INTS1.P11_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       ints1_p11_edge_low;       // INTS1.P11_EDGE_LOW [14:14] ro, drive it in your logic
    wire       ints1_p11_edge_high;      // INTS1.P11_EDGE_HIGH [15:15] ro, drive it in your logic
    wire       ints1_p12_level_low;      // INTS1.P12_LEVEL_LOW [16:16] ro, drive it in your logic
    wire       ints1_p12_level_high;     // INTS1.P12_LEVEL_HIGH [17:17] ro, drive it in your logic
    wire       ints1_p12_edge_low;       // INTS1.P12_EDGE_LOW [18:18] ro, drive it in your logic
    wire       ints1_p12_edge_high;      // INTS1.P12_EDGE_HIGH [19:19] ro, drive it in your logic
    wire       ints1_p13_level_low;      // INTS1.P13_LEVEL_LOW [20:20] ro, drive it in your logic
    wire       ints1_p13_level_high;     // INTS1.P13_LEVEL_HIGH [21:21] ro, drive it in your logic
    wire       ints1_p13_edge_low;       // INTS1.P13_EDGE_LOW [22:22] ro, drive it in your logic
    wire       ints1_p13_edge_high;      // INTS1.P13_EDGE_HIGH [23:23] ro, drive it in your logic
    wire       ints1_p14_level_low;      // INTS1.P14_LEVEL_LOW [24:24] ro, drive it in your logic
    wire       ints1_p14_level_high;     // INTS1.P14_LEVEL_HIGH [25:25] ro, drive it in your logic
    wire       ints1_p14_edge_low;       // INTS1.P14_EDGE_LOW [26:26] ro, drive it in your logic
    wire       ints1_p14_edge_high;      // INTS1.P14_EDGE_HIGH [27:27] ro, drive it in your logic
    wire       ints2_p19_level_low;      // INTS2.P19_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       ints2_p19_level_high;     // INTS2.P19_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       ints2_p19_edge_low;       // INTS2.P19_EDGE_LOW [14:14] ro, drive it in your logic
    wire       ints2_p19_edge_high;      // INTS2.P19_EDGE_HIGH [15:15] ro, drive it in your logic
    wire       ints2_p20_level_low;      // INTS2.P20_LEVEL_LOW [16:16] ro, drive it in your logic
    wire       ints2_p20_level_high;     // INTS2.P20_LEVEL_HIGH [17:17] ro, drive it in your logic
    wire       ints2_p20_edge_low;       // INTS2.P20_EDGE_LOW [18:18] ro, drive it in your logic
    wire       ints2_p20_edge_high;      // INTS2.P20_EDGE_HIGH [19:19] ro, drive it in your logic
    wire       ints2_p21_level_low;      // INTS2.P21_LEVEL_LOW [20:20] ro, drive it in your logic
    wire       ints2_p21_level_high;     // INTS2.P21_LEVEL_HIGH [21:21] ro, drive it in your logic
    wire       ints2_p21_edge_low;       // INTS2.P21_EDGE_LOW [22:22] ro, drive it in your logic
    wire       ints2_p21_edge_high;      // INTS2.P21_EDGE_HIGH [23:23] ro, drive it in your logic
    wire       ints2_p22_level_low;      // INTS2.P22_LEVEL_LOW [24:24] ro, drive it in your logic
    wire       ints2_p22_level_high;     // INTS2.P22_LEVEL_HIGH [25:25] ro, drive it in your logic
    wire       ints2_p22_edge_low;       // INTS2.P22_EDGE_LOW [26:26] ro, drive it in your logic
    wire       ints2_p22_edge_high;      // INTS2.P22_EDGE_HIGH [27:27] ro, drive it in your logic
    wire       ints2_p23_level_low;      // INTS2.P23_LEVEL_LOW [28:28] ro, drive it in your logic
    wire       ints2_p23_level_high;     // INTS2.P23_LEVEL_HIGH [29:29] ro, drive it in your logic
    wire       ints2_p23_edge_low;       // INTS2.P23_EDGE_LOW [30:30] ro, drive it in your logic
    wire       ints2_p23_edge_high;      // INTS2.P23_EDGE_HIGH [31:31] ro, drive it in your logic
    wire       ints3_p24_level_low;      // INTS3.P24_LEVEL_LOW [0:0] ro, drive it in your logic
    wire       ints3_p24_level_high;     // INTS3.P24_LEVEL_HIGH [1:1] ro, drive it in your logic
    wire       ints3_p24_edge_low;       // INTS3.P24_EDGE_LOW [2:2] ro, drive it in your logic
    wire       ints3_p24_edge_high;      // INTS3.P24_EDGE_HIGH [3:3] ro, drive it in your logic
    wire       ints3_p25_level_low;      // INTS3.P25_LEVEL_LOW [4:4] ro, drive it in your logic
    wire       ints3_p25_level_high;     // INTS3.P25_LEVEL_HIGH [5:5] ro, drive it in your logic
    wire       ints3_p25_edge_low;       // INTS3.P25_EDGE_LOW [6:6] ro, drive it in your logic
    wire       ints3_p25_edge_high;      // INTS3.P25_EDGE_HIGH [7:7] ro, drive it in your logic
    wire       ints3_p26_level_low;      // INTS3.P26_LEVEL_LOW [8:8] ro, drive it in your logic
    wire       ints3_p26_level_high;     // INTS3.P26_LEVEL_HIGH [9:9] ro, drive it in your logic
    wire       ints3_p26_edge_low;       // INTS3.P26_EDGE_LOW [10:10] ro, drive it in your logic
    wire       ints3_p26_edge_high;      // INTS3.P26_EDGE_HIGH [11:11] ro, drive it in your logic
    wire       ints3_p27_level_low;      // INTS3.P27_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       ints3_p27_level_high;     // INTS3.P27_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       ints3_p27_edge_low;       // INTS3.P27_EDGE_LOW [14:14] ro, drive it in your logic
    wire       ints3_p27_edge_high;      // INTS3.P27_EDGE_HIGH [15:15] ro, drive it in your logic
    wire       ints3_p28_level_low;      // INTS3.P28_LEVEL_LOW [16:16] ro, drive it in your logic
    wire       ints3_p28_level_high;     // INTS3.P28_LEVEL_HIGH [17:17] ro, drive it in your logic
    wire       ints3_p28_edge_low;       // INTS3.P28_EDGE_LOW [18:18] ro, drive it in your logic
    wire       ints3_p28_edge_high;      // INTS3.P28_EDGE_HIGH [19:19] ro, drive it in your logic
    wire       ints3_p29_level_low;      // INTS3.P29_LEVEL_LOW [20:20] ro, drive it in your logic
    wire       ints3_p29_level_high;     // INTS3.P29_LEVEL_HIGH [21:21] ro, drive it in your logic
    wire       ints3_p29_edge_low;       // INTS3.P29_EDGE_LOW [22:22] ro, drive it in your logic
    wire       ints3_p29_edge_high;      // INTS3.P29_EDGE_HIGH [23:23] ro, drive it in your logic
    wire       ints3_p30_level_low;      // INTS3.P30_LEVEL_LOW [24:24] ro, drive it in your logic
    wire       ints3_p30_level_high;     // INTS3.P30_LEVEL_HIGH [25:25] ro, drive it in your logic
    wire       ints3_p30_edge_low;       // INTS3.P30_EDGE_LOW [26:26] ro, drive it in your logic
    wire       ints3_p30_edge_high;      // INTS3.P30_EDGE_HIGH [27:27] ro, drive it in your logic
    wire       ints3_p31_level_low;      // INTS3.P31_LEVEL_LOW [28:28] ro, drive it in your logic
    wire       ints3_p31_level_high;     // INTS3.P31_LEVEL_HIGH [29:29] ro, drive it in your logic
    wire       ints3_p31_edge_low;       // INTS3.P31_EDGE_LOW [30:30] ro, drive it in your logic
    wire       ints3_p31_edge_high;      // INTS3.P31_EDGE_HIGH [31:31] ro, drive it in your logic
    wire       ints4_p32_level_low;      // INTS4.P32_LEVEL_LOW [0:0] ro, drive it in your logic
    wire       ints4_p32_level_high;     // INTS4.P32_LEVEL_HIGH [1:1] ro, drive it in your logic
    wire       ints4_p32_edge_low;       // INTS4.P32_EDGE_LOW [2:2] ro, drive it in your logic
    wire       ints4_p32_edge_high;      // INTS4.P32_EDGE_HIGH [3:3] ro, drive it in your logic
    wire       ints4_p33_level_low;      // INTS4.P33_LEVEL_LOW [4:4] ro, drive it in your logic
    wire       ints4_p33_level_high;     // INTS4.P33_LEVEL_HIGH [5:5] ro, drive it in your logic
    wire       ints4_p33_edge_low;       // INTS4.P33_EDGE_LOW [6:6] ro, drive it in your logic
    wire       ints4_p33_edge_high;      // INTS4.P33_EDGE_HIGH [7:7] ro, drive it in your logic
    wire       ints4_p34_level_low;      // INTS4.P34_LEVEL_LOW [8:8] ro, drive it in your logic
    wire       ints4_p34_level_high;     // INTS4.P34_LEVEL_HIGH [9:9] ro, drive it in your logic
    wire       ints4_p34_edge_low;       // INTS4.P34_EDGE_LOW [10:10] ro, drive it in your logic
    wire       ints4_p34_edge_high;      // INTS4.P34_EDGE_HIGH [11:11] ro, drive it in your logic
    wire       ints4_p35_level_low;      // INTS4.P35_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       ints4_p35_level_high;     // INTS4.P35_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       ints4_p35_edge_low;       // INTS4.P35_EDGE_LOW [14:14] ro, drive it in your logic
    wire       ints4_p35_edge_high;      // INTS4.P35_EDGE_HIGH [15:15] ro, drive it in your logic
    wire       ints5_p43_level_low;      // INTS5.P43_LEVEL_LOW [12:12] ro, drive it in your logic
    wire       ints5_p43_level_high;     // INTS5.P43_LEVEL_HIGH [13:13] ro, drive it in your logic
    wire       ints5_p43_edge_low;       // INTS5.P43_EDGE_LOW [14:14] ro, drive it in your logic
    wire       ints5_p43_edge_high;      // INTS5.P43_EDGE_HIGH [15:15] ro, drive it in your logic

    // Field flops
    reg  [2:0] reg_ctrl0_funcsel;
    reg  [1:0] reg_ctrl0_bias;
    reg  [1:0] reg_ctrl0_drive;
    reg        reg_ctrl0_ie;
    reg        reg_ctrl0_slow;
    reg        reg_ctrl0_ttl;
    reg  [1:0] reg_ctrl0_inover;
    reg  [1:0] reg_ctrl0_outover;
    reg  [1:0] reg_ctrl0_oeover;
    reg  [2:0] reg_ctrl1_funcsel;
    reg  [1:0] reg_ctrl1_bias;
    reg  [1:0] reg_ctrl1_drive;
    reg        reg_ctrl1_ie;
    reg        reg_ctrl1_slow;
    reg        reg_ctrl1_ttl;
    reg  [1:0] reg_ctrl1_inover;
    reg  [1:0] reg_ctrl1_outover;
    reg  [1:0] reg_ctrl1_oeover;
    reg  [2:0] reg_ctrl2_funcsel;
    reg  [1:0] reg_ctrl2_bias;
    reg  [1:0] reg_ctrl2_drive;
    reg        reg_ctrl2_ie;
    reg        reg_ctrl2_slow;
    reg        reg_ctrl2_ttl;
    reg  [1:0] reg_ctrl2_inover;
    reg  [1:0] reg_ctrl2_outover;
    reg  [1:0] reg_ctrl2_oeover;
    reg  [2:0] reg_ctrl3_funcsel;
    reg  [1:0] reg_ctrl3_bias;
    reg  [1:0] reg_ctrl3_drive;
    reg        reg_ctrl3_ie;
    reg        reg_ctrl3_slow;
    reg        reg_ctrl3_ttl;
    reg  [1:0] reg_ctrl3_inover;
    reg  [1:0] reg_ctrl3_outover;
    reg  [1:0] reg_ctrl3_oeover;
    reg  [2:0] reg_ctrl4_funcsel;
    reg  [1:0] reg_ctrl4_bias;
    reg  [1:0] reg_ctrl4_drive;
    reg        reg_ctrl4_ie;
    reg        reg_ctrl4_slow;
    reg        reg_ctrl4_ttl;
    reg  [1:0] reg_ctrl4_inover;
    reg  [1:0] reg_ctrl4_outover;
    reg  [1:0] reg_ctrl4_oeover;
    reg  [2:0] reg_ctrl5_funcsel;
    reg  [1:0] reg_ctrl5_bias;
    reg  [1:0] reg_ctrl5_drive;
    reg        reg_ctrl5_ie;
    reg        reg_ctrl5_slow;
    reg        reg_ctrl5_ttl;
    reg  [1:0] reg_ctrl5_inover;
    reg  [1:0] reg_ctrl5_outover;
    reg  [1:0] reg_ctrl5_oeover;
    reg  [2:0] reg_ctrl6_funcsel;
    reg  [1:0] reg_ctrl6_bias;
    reg  [1:0] reg_ctrl6_drive;
    reg        reg_ctrl6_ie;
    reg        reg_ctrl6_slow;
    reg        reg_ctrl6_ttl;
    reg  [1:0] reg_ctrl6_inover;
    reg  [1:0] reg_ctrl6_outover;
    reg  [1:0] reg_ctrl6_oeover;
    reg  [2:0] reg_ctrl7_funcsel;
    reg  [1:0] reg_ctrl7_bias;
    reg  [1:0] reg_ctrl7_drive;
    reg        reg_ctrl7_ie;
    reg        reg_ctrl7_slow;
    reg        reg_ctrl7_ttl;
    reg        reg_ctrl7_sync_bypass;
    reg  [1:0] reg_ctrl7_inover;
    reg  [1:0] reg_ctrl7_outover;
    reg  [1:0] reg_ctrl7_oeover;
    reg  [2:0] reg_ctrl8_funcsel;
    reg  [1:0] reg_ctrl8_bias;
    reg  [1:0] reg_ctrl8_drive;
    reg        reg_ctrl8_ie;
    reg        reg_ctrl8_slow;
    reg        reg_ctrl8_ttl;
    reg        reg_ctrl8_sync_bypass;
    reg  [1:0] reg_ctrl8_inover;
    reg  [1:0] reg_ctrl8_outover;
    reg  [1:0] reg_ctrl8_oeover;
    reg  [2:0] reg_ctrl9_funcsel;
    reg  [1:0] reg_ctrl9_bias;
    reg  [1:0] reg_ctrl9_drive;
    reg        reg_ctrl9_ie;
    reg        reg_ctrl9_slow;
    reg        reg_ctrl9_ttl;
    reg        reg_ctrl9_sync_bypass;
    reg  [1:0] reg_ctrl9_inover;
    reg  [1:0] reg_ctrl9_outover;
    reg  [1:0] reg_ctrl9_oeover;
    reg  [2:0] reg_ctrl10_funcsel;
    reg  [1:0] reg_ctrl10_bias;
    reg  [1:0] reg_ctrl10_drive;
    reg        reg_ctrl10_ie;
    reg        reg_ctrl10_slow;
    reg        reg_ctrl10_ttl;
    reg        reg_ctrl10_sync_bypass;
    reg  [1:0] reg_ctrl10_inover;
    reg  [1:0] reg_ctrl10_outover;
    reg  [1:0] reg_ctrl10_oeover;
    reg  [2:0] reg_ctrl11_funcsel;
    reg  [1:0] reg_ctrl11_bias;
    reg  [1:0] reg_ctrl11_drive;
    reg        reg_ctrl11_ie;
    reg        reg_ctrl11_slow;
    reg        reg_ctrl11_ttl;
    reg        reg_ctrl11_sync_bypass;
    reg  [1:0] reg_ctrl11_inover;
    reg  [1:0] reg_ctrl11_outover;
    reg  [1:0] reg_ctrl11_oeover;
    reg  [2:0] reg_ctrl12_funcsel;
    reg  [1:0] reg_ctrl12_bias;
    reg  [1:0] reg_ctrl12_drive;
    reg        reg_ctrl12_ie;
    reg        reg_ctrl12_slow;
    reg        reg_ctrl12_ttl;
    reg        reg_ctrl12_sync_bypass;
    reg  [1:0] reg_ctrl12_inover;
    reg  [1:0] reg_ctrl12_outover;
    reg  [1:0] reg_ctrl12_oeover;
    reg  [2:0] reg_ctrl13_funcsel;
    reg  [1:0] reg_ctrl13_bias;
    reg  [1:0] reg_ctrl13_drive;
    reg        reg_ctrl13_ie;
    reg        reg_ctrl13_slow;
    reg        reg_ctrl13_ttl;
    reg        reg_ctrl13_sync_bypass;
    reg  [1:0] reg_ctrl13_inover;
    reg  [1:0] reg_ctrl13_outover;
    reg  [1:0] reg_ctrl13_oeover;
    reg  [2:0] reg_ctrl14_funcsel;
    reg  [1:0] reg_ctrl14_bias;
    reg  [1:0] reg_ctrl14_drive;
    reg        reg_ctrl14_ie;
    reg        reg_ctrl14_slow;
    reg        reg_ctrl14_ttl;
    reg        reg_ctrl14_sync_bypass;
    reg  [1:0] reg_ctrl14_inover;
    reg  [1:0] reg_ctrl14_outover;
    reg  [1:0] reg_ctrl14_oeover;
    reg  [2:0] reg_ctrl19_funcsel;
    reg  [1:0] reg_ctrl19_bias;
    reg  [1:0] reg_ctrl19_drive;
    reg        reg_ctrl19_ie;
    reg        reg_ctrl19_slow;
    reg        reg_ctrl19_ttl;
    reg  [1:0] reg_ctrl19_inover;
    reg  [1:0] reg_ctrl19_outover;
    reg  [1:0] reg_ctrl19_oeover;
    reg  [2:0] reg_ctrl20_funcsel;
    reg  [1:0] reg_ctrl20_bias;
    reg  [1:0] reg_ctrl20_drive;
    reg        reg_ctrl20_ie;
    reg        reg_ctrl20_slow;
    reg        reg_ctrl20_ttl;
    reg  [1:0] reg_ctrl20_inover;
    reg  [1:0] reg_ctrl20_outover;
    reg  [1:0] reg_ctrl20_oeover;
    reg  [2:0] reg_ctrl21_funcsel;
    reg  [1:0] reg_ctrl21_bias;
    reg  [1:0] reg_ctrl21_drive;
    reg        reg_ctrl21_ie;
    reg        reg_ctrl21_slow;
    reg        reg_ctrl21_ttl;
    reg  [1:0] reg_ctrl21_inover;
    reg  [1:0] reg_ctrl21_outover;
    reg  [1:0] reg_ctrl21_oeover;
    reg  [2:0] reg_ctrl22_funcsel;
    reg  [1:0] reg_ctrl22_bias;
    reg  [1:0] reg_ctrl22_drive;
    reg        reg_ctrl22_ie;
    reg        reg_ctrl22_slow;
    reg        reg_ctrl22_ttl;
    reg  [1:0] reg_ctrl22_inover;
    reg  [1:0] reg_ctrl22_outover;
    reg  [1:0] reg_ctrl22_oeover;
    reg  [2:0] reg_ctrl23_funcsel;
    reg  [1:0] reg_ctrl23_bias;
    reg  [1:0] reg_ctrl23_drive;
    reg        reg_ctrl23_ie;
    reg        reg_ctrl23_slow;
    reg        reg_ctrl23_ttl;
    reg  [1:0] reg_ctrl23_inover;
    reg  [1:0] reg_ctrl23_outover;
    reg  [1:0] reg_ctrl23_oeover;
    reg  [2:0] reg_ctrl24_funcsel;
    reg  [1:0] reg_ctrl24_bias;
    reg  [1:0] reg_ctrl24_drive;
    reg        reg_ctrl24_ie;
    reg        reg_ctrl24_slow;
    reg        reg_ctrl24_ttl;
    reg  [1:0] reg_ctrl24_inover;
    reg  [1:0] reg_ctrl24_outover;
    reg  [1:0] reg_ctrl24_oeover;
    reg  [2:0] reg_ctrl25_funcsel;
    reg  [1:0] reg_ctrl25_bias;
    reg  [1:0] reg_ctrl25_drive;
    reg        reg_ctrl25_ie;
    reg        reg_ctrl25_slow;
    reg        reg_ctrl25_ttl;
    reg  [1:0] reg_ctrl25_inover;
    reg  [1:0] reg_ctrl25_outover;
    reg  [1:0] reg_ctrl25_oeover;
    reg  [2:0] reg_ctrl26_funcsel;
    reg  [1:0] reg_ctrl26_bias;
    reg  [1:0] reg_ctrl26_drive;
    reg        reg_ctrl26_ie;
    reg        reg_ctrl26_slow;
    reg        reg_ctrl26_ttl;
    reg  [1:0] reg_ctrl26_inover;
    reg  [1:0] reg_ctrl26_outover;
    reg  [1:0] reg_ctrl26_oeover;
    reg  [2:0] reg_ctrl27_funcsel;
    reg  [1:0] reg_ctrl27_bias;
    reg  [1:0] reg_ctrl27_drive;
    reg        reg_ctrl27_ie;
    reg        reg_ctrl27_slow;
    reg        reg_ctrl27_ttl;
    reg  [1:0] reg_ctrl27_inover;
    reg  [1:0] reg_ctrl27_outover;
    reg  [1:0] reg_ctrl27_oeover;
    reg  [2:0] reg_ctrl28_funcsel;
    reg  [1:0] reg_ctrl28_bias;
    reg  [1:0] reg_ctrl28_drive;
    reg        reg_ctrl28_ie;
    reg        reg_ctrl28_slow;
    reg        reg_ctrl28_ttl;
    reg  [1:0] reg_ctrl28_inover;
    reg  [1:0] reg_ctrl28_outover;
    reg  [1:0] reg_ctrl28_oeover;
    reg  [2:0] reg_ctrl29_funcsel;
    reg  [1:0] reg_ctrl29_bias;
    reg  [1:0] reg_ctrl29_drive;
    reg        reg_ctrl29_ie;
    reg        reg_ctrl29_slow;
    reg        reg_ctrl29_ttl;
    reg  [1:0] reg_ctrl29_inover;
    reg  [1:0] reg_ctrl29_outover;
    reg  [1:0] reg_ctrl29_oeover;
    reg  [2:0] reg_ctrl30_funcsel;
    reg  [1:0] reg_ctrl30_bias;
    reg  [1:0] reg_ctrl30_drive;
    reg        reg_ctrl30_ie;
    reg        reg_ctrl30_slow;
    reg        reg_ctrl30_ttl;
    reg  [1:0] reg_ctrl30_inover;
    reg  [1:0] reg_ctrl30_outover;
    reg  [1:0] reg_ctrl30_oeover;
    reg  [2:0] reg_ctrl31_funcsel;
    reg  [1:0] reg_ctrl31_bias;
    reg  [1:0] reg_ctrl31_drive;
    reg        reg_ctrl31_ie;
    reg        reg_ctrl31_slow;
    reg        reg_ctrl31_ttl;
    reg  [1:0] reg_ctrl31_inover;
    reg  [1:0] reg_ctrl31_outover;
    reg  [1:0] reg_ctrl31_oeover;
    reg  [2:0] reg_ctrl32_funcsel;
    reg  [1:0] reg_ctrl32_bias;
    reg  [1:0] reg_ctrl32_drive;
    reg        reg_ctrl32_ie;
    reg        reg_ctrl32_slow;
    reg        reg_ctrl32_ttl;
    reg  [1:0] reg_ctrl32_inover;
    reg  [1:0] reg_ctrl32_outover;
    reg  [1:0] reg_ctrl32_oeover;
    reg  [2:0] reg_ctrl33_funcsel;
    reg  [1:0] reg_ctrl33_bias;
    reg  [1:0] reg_ctrl33_drive;
    reg        reg_ctrl33_ie;
    reg        reg_ctrl33_slow;
    reg        reg_ctrl33_ttl;
    reg  [1:0] reg_ctrl33_inover;
    reg  [1:0] reg_ctrl33_outover;
    reg  [1:0] reg_ctrl33_oeover;
    reg  [2:0] reg_ctrl34_funcsel;
    reg  [1:0] reg_ctrl34_bias;
    reg  [1:0] reg_ctrl34_drive;
    reg        reg_ctrl34_ie;
    reg        reg_ctrl34_slow;
    reg        reg_ctrl34_ttl;
    reg  [1:0] reg_ctrl34_inover;
    reg  [1:0] reg_ctrl34_outover;
    reg  [1:0] reg_ctrl34_oeover;
    reg  [2:0] reg_ctrl35_funcsel;
    reg  [1:0] reg_ctrl35_bias;
    reg  [1:0] reg_ctrl35_drive;
    reg        reg_ctrl35_ie;
    reg        reg_ctrl35_slow;
    reg        reg_ctrl35_ttl;
    reg  [1:0] reg_ctrl35_inover;
    reg  [1:0] reg_ctrl35_outover;
    reg  [1:0] reg_ctrl35_oeover;
    reg  [2:0] reg_ctrl43_funcsel;
    reg  [1:0] reg_ctrl43_bias;
    reg  [1:0] reg_ctrl43_drive;
    reg        reg_ctrl43_ie;
    reg        reg_ctrl43_slow;
    reg        reg_ctrl43_ttl;
    reg  [1:0] reg_ctrl43_inover;
    reg  [1:0] reg_ctrl43_outover;
    reg  [1:0] reg_ctrl43_oeover;
    reg        reg_out0_p0;
    reg        reg_out0_p1;
    reg        reg_out0_p2;
    reg        reg_out0_p3;
    reg        reg_out0_p4;
    reg        reg_out0_p5;
    reg        reg_out0_p6;
    reg        reg_out0_p7;
    reg        reg_out0_p8;
    reg        reg_out0_p9;
    reg        reg_out0_p10;
    reg        reg_out0_p11;
    reg        reg_out0_p12;
    reg        reg_out0_p13;
    reg        reg_out0_p14;
    reg        reg_out0_p19;
    reg        reg_out0_p20;
    reg        reg_out0_p21;
    reg        reg_out0_p22;
    reg        reg_out0_p23;
    reg        reg_out0_p24;
    reg        reg_out0_p25;
    reg        reg_out0_p26;
    reg        reg_out0_p27;
    reg        reg_out0_p28;
    reg        reg_out0_p29;
    reg        reg_out0_p30;
    reg        reg_out0_p31;
    reg        reg_out1_p32;
    reg        reg_out1_p33;
    reg        reg_out1_p34;
    reg        reg_out1_p35;
    reg        reg_out1_p43;
    reg        reg_oe0_p0;
    reg        reg_oe0_p1;
    reg        reg_oe0_p2;
    reg        reg_oe0_p3;
    reg        reg_oe0_p4;
    reg        reg_oe0_p5;
    reg        reg_oe0_p6;
    reg        reg_oe0_p7;
    reg        reg_oe0_p8;
    reg        reg_oe0_p9;
    reg        reg_oe0_p10;
    reg        reg_oe0_p11;
    reg        reg_oe0_p12;
    reg        reg_oe0_p13;
    reg        reg_oe0_p14;
    reg        reg_oe0_p19;
    reg        reg_oe0_p20;
    reg        reg_oe0_p21;
    reg        reg_oe0_p22;
    reg        reg_oe0_p23;
    reg        reg_oe0_p24;
    reg        reg_oe0_p25;
    reg        reg_oe0_p26;
    reg        reg_oe0_p27;
    reg        reg_oe0_p28;
    reg        reg_oe0_p29;
    reg        reg_oe0_p30;
    reg        reg_oe0_p31;
    reg        reg_oe1_p32;
    reg        reg_oe1_p33;
    reg        reg_oe1_p34;
    reg        reg_oe1_p35;
    reg        reg_oe1_p43;
    reg  [1:0] reg_insel_uart0_rx_insel;
    reg  [1:0] reg_insel_uart0_cts_insel;
    reg        reg_insel_spi0_miso_insel;
    reg        reg_insel_psml0_trip0_insel;
    reg        reg_insel_psml1_trip0_insel;
    reg        reg_insel_psml1_trip1_insel;
    reg        reg_intr0_p0_edge_low;
    reg        reg_intr0_p0_edge_high;
    reg        reg_intr0_p1_edge_low;
    reg        reg_intr0_p1_edge_high;
    reg        reg_intr0_p2_edge_low;
    reg        reg_intr0_p2_edge_high;
    reg        reg_intr0_p3_edge_low;
    reg        reg_intr0_p3_edge_high;
    reg        reg_intr0_p4_edge_low;
    reg        reg_intr0_p4_edge_high;
    reg        reg_intr0_p5_edge_low;
    reg        reg_intr0_p5_edge_high;
    reg        reg_intr0_p6_edge_low;
    reg        reg_intr0_p6_edge_high;
    reg        reg_intr0_p7_edge_low;
    reg        reg_intr0_p7_edge_high;
    reg        reg_intr1_p8_edge_low;
    reg        reg_intr1_p8_edge_high;
    reg        reg_intr1_p9_edge_low;
    reg        reg_intr1_p9_edge_high;
    reg        reg_intr1_p10_edge_low;
    reg        reg_intr1_p10_edge_high;
    reg        reg_intr1_p11_edge_low;
    reg        reg_intr1_p11_edge_high;
    reg        reg_intr1_p12_edge_low;
    reg        reg_intr1_p12_edge_high;
    reg        reg_intr1_p13_edge_low;
    reg        reg_intr1_p13_edge_high;
    reg        reg_intr1_p14_edge_low;
    reg        reg_intr1_p14_edge_high;
    reg        reg_intr2_p19_edge_low;
    reg        reg_intr2_p19_edge_high;
    reg        reg_intr2_p20_edge_low;
    reg        reg_intr2_p20_edge_high;
    reg        reg_intr2_p21_edge_low;
    reg        reg_intr2_p21_edge_high;
    reg        reg_intr2_p22_edge_low;
    reg        reg_intr2_p22_edge_high;
    reg        reg_intr2_p23_edge_low;
    reg        reg_intr2_p23_edge_high;
    reg        reg_intr3_p24_edge_low;
    reg        reg_intr3_p24_edge_high;
    reg        reg_intr3_p25_edge_low;
    reg        reg_intr3_p25_edge_high;
    reg        reg_intr3_p26_edge_low;
    reg        reg_intr3_p26_edge_high;
    reg        reg_intr3_p27_edge_low;
    reg        reg_intr3_p27_edge_high;
    reg        reg_intr3_p28_edge_low;
    reg        reg_intr3_p28_edge_high;
    reg        reg_intr3_p29_edge_low;
    reg        reg_intr3_p29_edge_high;
    reg        reg_intr3_p30_edge_low;
    reg        reg_intr3_p30_edge_high;
    reg        reg_intr3_p31_edge_low;
    reg        reg_intr3_p31_edge_high;
    reg        reg_intr4_p32_edge_low;
    reg        reg_intr4_p32_edge_high;
    reg        reg_intr4_p33_edge_low;
    reg        reg_intr4_p33_edge_high;
    reg        reg_intr4_p34_edge_low;
    reg        reg_intr4_p34_edge_high;
    reg        reg_intr4_p35_edge_low;
    reg        reg_intr4_p35_edge_high;
    reg        reg_intr5_p43_edge_low;
    reg        reg_intr5_p43_edge_high;
    reg        reg_inte0_p0_level_low;
    reg        reg_inte0_p0_level_high;
    reg        reg_inte0_p0_edge_low;
    reg        reg_inte0_p0_edge_high;
    reg        reg_inte0_p1_level_low;
    reg        reg_inte0_p1_level_high;
    reg        reg_inte0_p1_edge_low;
    reg        reg_inte0_p1_edge_high;
    reg        reg_inte0_p2_level_low;
    reg        reg_inte0_p2_level_high;
    reg        reg_inte0_p2_edge_low;
    reg        reg_inte0_p2_edge_high;
    reg        reg_inte0_p3_level_low;
    reg        reg_inte0_p3_level_high;
    reg        reg_inte0_p3_edge_low;
    reg        reg_inte0_p3_edge_high;
    reg        reg_inte0_p4_level_low;
    reg        reg_inte0_p4_level_high;
    reg        reg_inte0_p4_edge_low;
    reg        reg_inte0_p4_edge_high;
    reg        reg_inte0_p5_level_low;
    reg        reg_inte0_p5_level_high;
    reg        reg_inte0_p5_edge_low;
    reg        reg_inte0_p5_edge_high;
    reg        reg_inte0_p6_level_low;
    reg        reg_inte0_p6_level_high;
    reg        reg_inte0_p6_edge_low;
    reg        reg_inte0_p6_edge_high;
    reg        reg_inte0_p7_level_low;
    reg        reg_inte0_p7_level_high;
    reg        reg_inte0_p7_edge_low;
    reg        reg_inte0_p7_edge_high;
    reg        reg_inte1_p8_level_low;
    reg        reg_inte1_p8_level_high;
    reg        reg_inte1_p8_edge_low;
    reg        reg_inte1_p8_edge_high;
    reg        reg_inte1_p9_level_low;
    reg        reg_inte1_p9_level_high;
    reg        reg_inte1_p9_edge_low;
    reg        reg_inte1_p9_edge_high;
    reg        reg_inte1_p10_level_low;
    reg        reg_inte1_p10_level_high;
    reg        reg_inte1_p10_edge_low;
    reg        reg_inte1_p10_edge_high;
    reg        reg_inte1_p11_level_low;
    reg        reg_inte1_p11_level_high;
    reg        reg_inte1_p11_edge_low;
    reg        reg_inte1_p11_edge_high;
    reg        reg_inte1_p12_level_low;
    reg        reg_inte1_p12_level_high;
    reg        reg_inte1_p12_edge_low;
    reg        reg_inte1_p12_edge_high;
    reg        reg_inte1_p13_level_low;
    reg        reg_inte1_p13_level_high;
    reg        reg_inte1_p13_edge_low;
    reg        reg_inte1_p13_edge_high;
    reg        reg_inte1_p14_level_low;
    reg        reg_inte1_p14_level_high;
    reg        reg_inte1_p14_edge_low;
    reg        reg_inte1_p14_edge_high;
    reg        reg_inte2_p19_level_low;
    reg        reg_inte2_p19_level_high;
    reg        reg_inte2_p19_edge_low;
    reg        reg_inte2_p19_edge_high;
    reg        reg_inte2_p20_level_low;
    reg        reg_inte2_p20_level_high;
    reg        reg_inte2_p20_edge_low;
    reg        reg_inte2_p20_edge_high;
    reg        reg_inte2_p21_level_low;
    reg        reg_inte2_p21_level_high;
    reg        reg_inte2_p21_edge_low;
    reg        reg_inte2_p21_edge_high;
    reg        reg_inte2_p22_level_low;
    reg        reg_inte2_p22_level_high;
    reg        reg_inte2_p22_edge_low;
    reg        reg_inte2_p22_edge_high;
    reg        reg_inte2_p23_level_low;
    reg        reg_inte2_p23_level_high;
    reg        reg_inte2_p23_edge_low;
    reg        reg_inte2_p23_edge_high;
    reg        reg_inte3_p24_level_low;
    reg        reg_inte3_p24_level_high;
    reg        reg_inte3_p24_edge_low;
    reg        reg_inte3_p24_edge_high;
    reg        reg_inte3_p25_level_low;
    reg        reg_inte3_p25_level_high;
    reg        reg_inte3_p25_edge_low;
    reg        reg_inte3_p25_edge_high;
    reg        reg_inte3_p26_level_low;
    reg        reg_inte3_p26_level_high;
    reg        reg_inte3_p26_edge_low;
    reg        reg_inte3_p26_edge_high;
    reg        reg_inte3_p27_level_low;
    reg        reg_inte3_p27_level_high;
    reg        reg_inte3_p27_edge_low;
    reg        reg_inte3_p27_edge_high;
    reg        reg_inte3_p28_level_low;
    reg        reg_inte3_p28_level_high;
    reg        reg_inte3_p28_edge_low;
    reg        reg_inte3_p28_edge_high;
    reg        reg_inte3_p29_level_low;
    reg        reg_inte3_p29_level_high;
    reg        reg_inte3_p29_edge_low;
    reg        reg_inte3_p29_edge_high;
    reg        reg_inte3_p30_level_low;
    reg        reg_inte3_p30_level_high;
    reg        reg_inte3_p30_edge_low;
    reg        reg_inte3_p30_edge_high;
    reg        reg_inte3_p31_level_low;
    reg        reg_inte3_p31_level_high;
    reg        reg_inte3_p31_edge_low;
    reg        reg_inte3_p31_edge_high;
    reg        reg_inte4_p32_level_low;
    reg        reg_inte4_p32_level_high;
    reg        reg_inte4_p32_edge_low;
    reg        reg_inte4_p32_edge_high;
    reg        reg_inte4_p33_level_low;
    reg        reg_inte4_p33_level_high;
    reg        reg_inte4_p33_edge_low;
    reg        reg_inte4_p33_edge_high;
    reg        reg_inte4_p34_level_low;
    reg        reg_inte4_p34_level_high;
    reg        reg_inte4_p34_edge_low;
    reg        reg_inte4_p34_edge_high;
    reg        reg_inte4_p35_level_low;
    reg        reg_inte4_p35_level_high;
    reg        reg_inte4_p35_edge_low;
    reg        reg_inte4_p35_edge_high;
    reg        reg_inte5_p43_level_low;
    reg        reg_inte5_p43_level_high;
    reg        reg_inte5_p43_edge_low;
    reg        reg_inte5_p43_edge_high;

    wire [PINS-1:0] pad_in_ov;       // pad_in after INOVER
    wire [PINS-1:0] pad_in_sync_ov;  // pad_in_sync after INOVER: what IN reads
    reg  [PINS-1:0] pad_in_meta;     // pad_in, first flop
    reg  [PINS-1:0] pad_in_sync;     // pad_in, second flop
    reg             pad_prev_ok;     // pad_in_prev holds a real sample (sync_ready one clock earlier)
    reg  [PINS-1:0] pad_in_prev;     // the pad after INOVER one clock earlier, for the edge detectors
    wire            pad_out_pre_0;   // pad_out[0] before OUTOVER
    wire            pad_oe_pre_0;    // pad_oe[0] before OEOVER
    wire            pad_out_pre_1;   // pad_out[1] before OUTOVER
    wire            pad_oe_pre_1;    // pad_oe[1] before OEOVER
    wire            pad_out_pre_2;   // pad_out[2] before OUTOVER
    wire            pad_oe_pre_2;    // pad_oe[2] before OEOVER
    wire            pad_out_pre_3;   // pad_out[3] before OUTOVER
    wire            pad_oe_pre_3;    // pad_oe[3] before OEOVER
    wire            pad_out_pre_4;   // pad_out[4] before OUTOVER
    wire            pad_oe_pre_4;    // pad_oe[4] before OEOVER
    wire            pad_out_pre_5;   // pad_out[5] before OUTOVER
    wire            pad_oe_pre_5;    // pad_oe[5] before OEOVER
    wire            pad_out_pre_6;   // pad_out[6] before OUTOVER
    wire            pad_oe_pre_6;    // pad_oe[6] before OEOVER
    wire            pad_out_pre_7;   // pad_out[7] before OUTOVER
    wire            pad_oe_pre_7;    // pad_oe[7] before OEOVER
    wire            pad_out_pre_8;   // pad_out[8] before OUTOVER
    wire            pad_oe_pre_8;    // pad_oe[8] before OEOVER
    wire            pad_out_pre_9;   // pad_out[9] before OUTOVER
    wire            pad_oe_pre_9;    // pad_oe[9] before OEOVER
    wire            pad_out_pre_10;  // pad_out[10] before OUTOVER
    wire            pad_oe_pre_10;   // pad_oe[10] before OEOVER
    wire            pad_out_pre_11;  // pad_out[11] before OUTOVER
    wire            pad_oe_pre_11;   // pad_oe[11] before OEOVER
    wire            pad_out_pre_12;  // pad_out[12] before OUTOVER
    wire            pad_oe_pre_12;   // pad_oe[12] before OEOVER
    wire            pad_out_pre_13;  // pad_out[13] before OUTOVER
    wire            pad_oe_pre_13;   // pad_oe[13] before OEOVER
    wire            pad_out_pre_14;  // pad_out[14] before OUTOVER
    wire            pad_oe_pre_14;   // pad_oe[14] before OEOVER
    wire            pad_out_pre_19;  // pad_out[19] before OUTOVER
    wire            pad_oe_pre_19;   // pad_oe[19] before OEOVER
    wire            pad_out_pre_20;  // pad_out[20] before OUTOVER
    wire            pad_oe_pre_20;   // pad_oe[20] before OEOVER
    wire            pad_out_pre_21;  // pad_out[21] before OUTOVER
    wire            pad_oe_pre_21;   // pad_oe[21] before OEOVER
    wire            pad_out_pre_22;  // pad_out[22] before OUTOVER
    wire            pad_oe_pre_22;   // pad_oe[22] before OEOVER
    wire            pad_out_pre_23;  // pad_out[23] before OUTOVER
    wire            pad_oe_pre_23;   // pad_oe[23] before OEOVER
    wire            pad_out_pre_24;  // pad_out[24] before OUTOVER
    wire            pad_oe_pre_24;   // pad_oe[24] before OEOVER
    wire            pad_out_pre_25;  // pad_out[25] before OUTOVER
    wire            pad_oe_pre_25;   // pad_oe[25] before OEOVER
    wire            pad_out_pre_26;  // pad_out[26] before OUTOVER
    wire            pad_oe_pre_26;   // pad_oe[26] before OEOVER
    wire            pad_out_pre_27;  // pad_out[27] before OUTOVER
    wire            pad_oe_pre_27;   // pad_oe[27] before OEOVER
    wire            pad_out_pre_28;  // pad_out[28] before OUTOVER
    wire            pad_oe_pre_28;   // pad_oe[28] before OEOVER
    wire            pad_out_pre_29;  // pad_out[29] before OUTOVER
    wire            pad_oe_pre_29;   // pad_oe[29] before OEOVER
    wire            pad_out_pre_30;  // pad_out[30] before OUTOVER
    wire            pad_oe_pre_30;   // pad_oe[30] before OEOVER
    wire            pad_out_pre_31;  // pad_out[31] before OUTOVER
    wire            pad_oe_pre_31;   // pad_oe[31] before OEOVER
    wire            pad_out_pre_32;  // pad_out[32] before OUTOVER
    wire            pad_oe_pre_32;   // pad_oe[32] before OEOVER
    wire            pad_out_pre_33;  // pad_out[33] before OUTOVER
    wire            pad_oe_pre_33;   // pad_oe[33] before OEOVER
    wire            pad_out_pre_34;  // pad_out[34] before OUTOVER
    wire            pad_oe_pre_34;   // pad_oe[34] before OEOVER
    wire            pad_out_pre_35;  // pad_out[35] before OUTOVER
    wire            pad_oe_pre_35;   // pad_oe[35] before OEOVER
    wire            pad_out_pre_43;  // pad_out[43] before OUTOVER
    wire            pad_oe_pre_43;   // pad_oe[43] before OEOVER
    reg  [1:0]      sync_cnt;        // clocks since the reset, stops at 2
    wire            sync_ready;      // pad_in_sync holds two real samples

    // Function slots
    localparam int FN_UART0_TX = 0;  // uart0.tx, bit of fn_out/fn_oe
    localparam int FN_UART0_RX = 0;  // uart0.rx, bit of fn_in
    localparam int FN_UART0_CTS = 1;  // uart0.cts, bit of fn_in
    localparam int FN_UART0_RTS = 1;  // uart0.rts, bit of fn_out/fn_oe
    localparam int FN_SPI0_SCLK = 2;  // spi0.sclk, bit of fn_out/fn_oe
    localparam int FN_SPI0_MOSI = 3;  // spi0.mosi, bit of fn_out/fn_oe
    localparam int FN_SPI0_MISO = 2;  // spi0.miso, bit of fn_in
    localparam int FN_SPI0_CS_N = 4;  // spi0.cs_n, bit of fn_out/fn_oe
    localparam int FN_RCC0_CLKOUT = 5;  // rcc0.clkout, bit of fn_out/fn_oe
    localparam int FN_PSME0_GPIO_OUT_BASE = 6;  // psme0.gpio, first bit of fn_out/fn_oe
    localparam int FN_PSME0_GPIO_OUT_W = 8;  // psme0.gpio, number of bits
    localparam int FN_PSME0_GPIO_IN_BASE = 3;  // psme0.gpio, first bit of fn_in
    localparam int FN_PSME0_GPIO_IN_W = 8;  // psme0.gpio, number of bits
    localparam int FN_PSML0_CH_BASE = 14;  // psml0.ch, first bit of fn_out/fn_oe
    localparam int FN_PSML0_CH_W = 8;  // psml0.ch, number of bits
    localparam int FN_PSML0_TRIP0 = 11;  // psml0.trip0, bit of fn_in
    localparam int FN_PSML0_TRIP1 = 12;  // psml0.trip1, bit of fn_in
    localparam int FN_PSML1_CH_BASE = 22;  // psml1.ch, first bit of fn_out/fn_oe
    localparam int FN_PSML1_CH_W = 8;  // psml1.ch, number of bits
    localparam int FN_PSML1_TRIP0 = 13;  // psml1.trip0, bit of fn_in
    localparam int FN_PSML1_TRIP1 = 14;  // psml1.trip1, bit of fn_in
    localparam int FN_FIXED_DTM0_TMS = 15;  // dtm0.tms, bit of fn_in
    localparam int FN_FIXED_DTM0_TDI = 16;  // dtm0.tdi, bit of fn_in
    localparam int FN_FIXED_DTM0_TDO = 30;  // dtm0.tdo, bit of fn_out/fn_oe
    localparam int FN_FIXED_XIP_FLASH_IO2_OUT = 31;  // xip.flash_io2_out, bit of fn_out/fn_oe
    localparam int FN_FIXED_XIP_FLASH_IO2_IN = 17;  // xip.flash_io2_in, bit of fn_in
    localparam int FN_FIXED_XIP_FLASH_IO3_OUT = 32;  // xip.flash_io3_out, bit of fn_out/fn_oe
    localparam int FN_FIXED_XIP_FLASH_IO3_IN = 18;  // xip.flash_io3_in, bit of fn_in
    localparam int FN_FIXED_XIP_FLASH_CS_N = 33;  // xip.flash_cs_n, bit of fn_out/fn_oe
    localparam int FN_FIXED_XIP_FLASH_SCK = 34;  // xip.flash_sck, bit of fn_out/fn_oe
    localparam int FN_FIXED_XIP_FLASH_IO0_OUT = 35;  // xip.flash_io0_out, bit of fn_out/fn_oe
    localparam int FN_FIXED_XIP_FLASH_IO0_IN = 19;  // xip.flash_io0_in, bit of fn_in
    localparam int FN_FIXED_XIP_FLASH_IO1_OUT = 36;  // xip.flash_io1_out, bit of fn_out/fn_oe
    localparam int FN_FIXED_XIP_FLASH_IO1_IN = 20;  // xip.flash_io1_in, bit of fn_in

    // A wire per function slot
    wire uart0_tx = fn_out[FN_UART0_TX];
    wire uart0_rx;
    wire uart0_cts;
    wire uart0_rts = fn_out[FN_UART0_RTS];
    wire spi0_sclk = fn_out[FN_SPI0_SCLK];
    wire spi0_mosi = fn_out[FN_SPI0_MOSI];
    wire spi0_miso;
    wire spi0_cs_n = fn_out[FN_SPI0_CS_N];
    wire rcc0_clkout = fn_out[FN_RCC0_CLKOUT];
    wire [FN_PSME0_GPIO_OUT_W-1:0] psme0_gpio_out = fn_out[FN_PSME0_GPIO_OUT_BASE +: FN_PSME0_GPIO_OUT_W];
    wire [FN_PSME0_GPIO_OUT_W-1:0] psme0_gpio_oe = fn_oe[FN_PSME0_GPIO_OUT_BASE +: FN_PSME0_GPIO_OUT_W];
    wire [FN_PSME0_GPIO_IN_W-1:0] psme0_gpio_in;
    wire [FN_PSML0_CH_W-1:0] psml0_ch = fn_out[FN_PSML0_CH_BASE +: FN_PSML0_CH_W];
    wire [FN_PSML0_CH_W-1:0] psml0_ch_oe = fn_oe[FN_PSML0_CH_BASE +: FN_PSML0_CH_W];
    wire psml0_trip0;
    wire psml0_trip1;
    wire [FN_PSML1_CH_W-1:0] psml1_ch = fn_out[FN_PSML1_CH_BASE +: FN_PSML1_CH_W];
    wire [FN_PSML1_CH_W-1:0] psml1_ch_oe = fn_oe[FN_PSML1_CH_BASE +: FN_PSML1_CH_W];
    wire psml1_trip0;
    wire psml1_trip1;
    wire dtm0_tms;
    wire dtm0_tdi;
    wire dtm0_tdo = fn_out[FN_FIXED_DTM0_TDO];
    wire xip_flash_io2_out = fn_out[FN_FIXED_XIP_FLASH_IO2_OUT];
    wire xip_flash_io2_oe = fn_oe[FN_FIXED_XIP_FLASH_IO2_OUT];
    wire xip_flash_io2_in;
    wire xip_flash_io3_out = fn_out[FN_FIXED_XIP_FLASH_IO3_OUT];
    wire xip_flash_io3_oe = fn_oe[FN_FIXED_XIP_FLASH_IO3_OUT];
    wire xip_flash_io3_in;
    wire xip_flash_cs_n = fn_out[FN_FIXED_XIP_FLASH_CS_N];
    wire xip_flash_sck = fn_out[FN_FIXED_XIP_FLASH_SCK];
    wire xip_flash_io0_out = fn_out[FN_FIXED_XIP_FLASH_IO0_OUT];
    wire xip_flash_io0_oe = fn_oe[FN_FIXED_XIP_FLASH_IO0_OUT];
    wire xip_flash_io0_in;
    wire xip_flash_io1_out = fn_out[FN_FIXED_XIP_FLASH_IO1_OUT];
    wire xip_flash_io1_oe = fn_oe[FN_FIXED_XIP_FLASH_IO1_OUT];
    wire xip_flash_io1_in;

    // APB strobes, address and write data; the answer on the bus
    assign bus_wr    = psel & penable &  pwrite & ~bus_refused;
    assign bus_rd    = psel & penable & ~pwrite;
    assign bus_addr  = {paddr[11:2], 2'b0};
    assign bus_wdata = (pstrb == 4'hF) ? pwdata :
          (pstrb[1:0] == 2'b11 || pstrb[3:2] == 2'b11) ? {2{pstrb[0] ? pwdata[15:0] : pwdata[31:16]}} :
          {4{pstrb[0] ? pwdata[7:0] : pstrb[1] ? pwdata[15:8] : pstrb[2] ? pwdata[23:16] : pwdata[31:24]}};
    // refuse, then stall, then land: a write that answers ERROR changes nothing in its register (no field, no strobe), and a refused write never waits
    assign bus_refused = bus_miss
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h000)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h000)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h004)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h004)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h008)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h008)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h00C)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h00C)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h010)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h010)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h014)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h014)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h018)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h018)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h01C)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h01C)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h020)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h020)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h024)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h024)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h028)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h028)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h02C)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h02C)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h030)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h030)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h034)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h034)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h038)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h038)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h04C)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h04C)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h050)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h050)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h054)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h054)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h058)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h058)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h05C)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h05C)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h060)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h060)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h064)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h064)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h068)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h068)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h06C)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h06C)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h070)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h070)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h074)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h074)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h078)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h078)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h07C)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h07C)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h080)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h080)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h084)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h084)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h088)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h088)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h08C)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h08C)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h0AC)) && (bus_wdata[9:8] != 2'h0 && bus_wdata[9:8] != 2'h1 && bus_wdata[9:8] != 2'h2))
          | ((psel & penable &  pwrite) && ((bus_addr == 12'h0AC)) && (bus_wdata[11:10] != 2'h0 && bus_wdata[11:10] != 2'h1 && bus_wdata[11:10] != 2'h2));
    assign prdata  = bus_rdata;
    // an offset no register is at: the stage answers ERROR
    assign bus_miss = (bus_rd | (psel & penable &  pwrite))
          && !(bus_addr == 12'h000
               || bus_addr == 12'h004
               || bus_addr == 12'h008
               || bus_addr == 12'h00C
               || bus_addr == 12'h010
               || bus_addr == 12'h014
               || bus_addr == 12'h018
               || bus_addr == 12'h01C
               || bus_addr == 12'h020
               || bus_addr == 12'h024
               || bus_addr == 12'h028
               || bus_addr == 12'h02C
               || bus_addr == 12'h030
               || bus_addr == 12'h034
               || bus_addr == 12'h038
               || bus_addr == 12'h03C
               || bus_addr == 12'h040
               || bus_addr == 12'h044
               || bus_addr == 12'h048
               || bus_addr == 12'h04C
               || bus_addr == 12'h050
               || bus_addr == 12'h054
               || bus_addr == 12'h058
               || bus_addr == 12'h05C
               || bus_addr == 12'h060
               || bus_addr == 12'h064
               || bus_addr == 12'h068
               || bus_addr == 12'h06C
               || bus_addr == 12'h070
               || bus_addr == 12'h074
               || bus_addr == 12'h078
               || bus_addr == 12'h07C
               || bus_addr == 12'h080
               || bus_addr == 12'h084
               || bus_addr == 12'h088
               || bus_addr == 12'h08C
               || bus_addr == 12'h090
               || bus_addr == 12'h094
               || bus_addr == 12'h098
               || bus_addr == 12'h09C
               || bus_addr == 12'h0A0
               || bus_addr == 12'h0A4
               || bus_addr == 12'h0A8
               || bus_addr == 12'h0AC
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
               || bus_addr == 12'h13C
               || bus_addr == 12'h140
               || bus_addr == 12'h144
               || bus_addr == 12'h148
               || bus_addr == 12'h14C
               || bus_addr == 12'h150
               || bus_addr == 12'h154
               || bus_addr == 12'h158
               || bus_addr == 12'h15C
               || bus_addr == 12'h200
               || bus_addr == 12'h204
               || bus_addr == 12'h208
               || bus_addr == 12'h20C
               || bus_addr == 12'h210
               || bus_addr == 12'h214
               || bus_addr == 12'h218
               || bus_addr == 12'h21C
               || bus_addr == 12'h220
               || bus_addr == 12'h224
               || bus_addr == 12'h228
               || bus_addr == 12'h22C
               || bus_addr == 12'h230
               || bus_addr == 12'h234
               || bus_addr == 12'h238
               || bus_addr == 12'h23C
               || bus_addr == 12'h240
               || bus_addr == 12'h244);
    assign pready  = 1'b1;   // no wait states
    assign pslverr = bus_refused;   // ERROR: a refused write (bus_refused: an offset no register is at, a narrow write, an alias verb with a 1 for a field with no flop, a gate then: error or an error line of the register), which changes nothing

    // Which register is being written or read
    // write enable per register
    assign wen_ctrl0 = bus_wr && (bus_addr == 12'h000);
    assign wen_ctrl1 = bus_wr && (bus_addr == 12'h004);
    assign wen_ctrl2 = bus_wr && (bus_addr == 12'h008);
    assign wen_ctrl3 = bus_wr && (bus_addr == 12'h00C);
    assign wen_ctrl4 = bus_wr && (bus_addr == 12'h010);
    assign wen_ctrl5 = bus_wr && (bus_addr == 12'h014);
    assign wen_ctrl6 = bus_wr && (bus_addr == 12'h018);
    assign wen_ctrl7 = bus_wr && (bus_addr == 12'h01C);
    assign wen_ctrl8 = bus_wr && (bus_addr == 12'h020);
    assign wen_ctrl9 = bus_wr && (bus_addr == 12'h024);
    assign wen_ctrl10 = bus_wr && (bus_addr == 12'h028);
    assign wen_ctrl11 = bus_wr && (bus_addr == 12'h02C);
    assign wen_ctrl12 = bus_wr && (bus_addr == 12'h030);
    assign wen_ctrl13 = bus_wr && (bus_addr == 12'h034);
    assign wen_ctrl14 = bus_wr && (bus_addr == 12'h038);
    assign wen_ctrl19 = bus_wr && (bus_addr == 12'h04C);
    assign wen_ctrl20 = bus_wr && (bus_addr == 12'h050);
    assign wen_ctrl21 = bus_wr && (bus_addr == 12'h054);
    assign wen_ctrl22 = bus_wr && (bus_addr == 12'h058);
    assign wen_ctrl23 = bus_wr && (bus_addr == 12'h05C);
    assign wen_ctrl24 = bus_wr && (bus_addr == 12'h060);
    assign wen_ctrl25 = bus_wr && (bus_addr == 12'h064);
    assign wen_ctrl26 = bus_wr && (bus_addr == 12'h068);
    assign wen_ctrl27 = bus_wr && (bus_addr == 12'h06C);
    assign wen_ctrl28 = bus_wr && (bus_addr == 12'h070);
    assign wen_ctrl29 = bus_wr && (bus_addr == 12'h074);
    assign wen_ctrl30 = bus_wr && (bus_addr == 12'h078);
    assign wen_ctrl31 = bus_wr && (bus_addr == 12'h07C);
    assign wen_ctrl32 = bus_wr && (bus_addr == 12'h080);
    assign wen_ctrl33 = bus_wr && (bus_addr == 12'h084);
    assign wen_ctrl34 = bus_wr && (bus_addr == 12'h088);
    assign wen_ctrl35 = bus_wr && (bus_addr == 12'h08C);
    assign wen_ctrl43 = bus_wr && (bus_addr == 12'h0AC);
    assign wen_out0 = bus_wr && (bus_addr == 12'h100);
    assign wen_out1 = bus_wr && (bus_addr == 12'h104);
    assign wen_oe0 = bus_wr && (bus_addr == 12'h120);
    assign wen_oe1 = bus_wr && (bus_addr == 12'h124);
    assign wen_insel_uart0_rx = bus_wr && (bus_addr == 12'h148);
    assign wen_insel_uart0_cts = bus_wr && (bus_addr == 12'h14C);
    assign wen_insel_spi0_miso = bus_wr && (bus_addr == 12'h150);
    assign wen_insel_psml0_trip0 = bus_wr && (bus_addr == 12'h154);
    assign wen_insel_psml1_trip0 = bus_wr && (bus_addr == 12'h158);
    assign wen_insel_psml1_trip1 = bus_wr && (bus_addr == 12'h15C);
    assign wen_intr0 = bus_wr && (bus_addr == 12'h200);
    assign wen_intr1 = bus_wr && (bus_addr == 12'h204);
    assign wen_intr2 = bus_wr && (bus_addr == 12'h208);
    assign wen_intr3 = bus_wr && (bus_addr == 12'h20C);
    assign wen_intr4 = bus_wr && (bus_addr == 12'h210);
    assign wen_intr5 = bus_wr && (bus_addr == 12'h214);
    assign wen_inte0 = bus_wr && (bus_addr == 12'h218);
    assign wen_inte1 = bus_wr && (bus_addr == 12'h21C);
    assign wen_inte2 = bus_wr && (bus_addr == 12'h220);
    assign wen_inte3 = bus_wr && (bus_addr == 12'h224);
    assign wen_inte4 = bus_wr && (bus_addr == 12'h228);
    assign wen_inte5 = bus_wr && (bus_addr == 12'h22C);

    // write enable per set/clear/toggle alias
    assign wen_out0_set = bus_wr && (bus_addr == 12'h108);
    assign wen_out1_set = bus_wr && (bus_addr == 12'h10C);
    assign wen_out0_clr = bus_wr && (bus_addr == 12'h110);
    assign wen_out1_clr = bus_wr && (bus_addr == 12'h114);
    assign wen_out0_xor = bus_wr && (bus_addr == 12'h118);
    assign wen_out1_xor = bus_wr && (bus_addr == 12'h11C);
    assign wen_oe0_set = bus_wr && (bus_addr == 12'h128);
    assign wen_oe1_set = bus_wr && (bus_addr == 12'h12C);
    assign wen_oe0_clr = bus_wr && (bus_addr == 12'h130);
    assign wen_oe1_clr = bus_wr && (bus_addr == 12'h134);
    assign wen_oe0_xor = bus_wr && (bus_addr == 12'h138);
    assign wen_oe1_xor = bus_wr && (bus_addr == 12'h13C);

    // Field flops: reset, hardware, bus writes
    // rw and wo fields, and the ro fields only hardware writes: reset, hardware tiers, writes from the bus, alias effects
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_ctrl0_funcsel <= 3'h0;
            reg_ctrl0_bias <= 2'h2;
            reg_ctrl0_drive <= 2'h0;
            reg_ctrl0_ie <= 1'b1;
            reg_ctrl0_slow <= 1'b1;
            reg_ctrl0_ttl <= 1'b0;
            reg_ctrl0_inover <= 2'h0;
            reg_ctrl0_outover <= 2'h0;
            reg_ctrl0_oeover <= 2'h0;
            reg_ctrl1_funcsel <= 3'h0;
            reg_ctrl1_bias <= 2'h2;
            reg_ctrl1_drive <= 2'h0;
            reg_ctrl1_ie <= 1'b1;
            reg_ctrl1_slow <= 1'b1;
            reg_ctrl1_ttl <= 1'b0;
            reg_ctrl1_inover <= 2'h0;
            reg_ctrl1_outover <= 2'h0;
            reg_ctrl1_oeover <= 2'h0;
            reg_ctrl2_funcsel <= 3'h0;
            reg_ctrl2_bias <= 2'h2;
            reg_ctrl2_drive <= 2'h0;
            reg_ctrl2_ie <= 1'b1;
            reg_ctrl2_slow <= 1'b1;
            reg_ctrl2_ttl <= 1'b0;
            reg_ctrl2_inover <= 2'h0;
            reg_ctrl2_outover <= 2'h0;
            reg_ctrl2_oeover <= 2'h0;
            reg_ctrl3_funcsel <= 3'h0;
            reg_ctrl3_bias <= 2'h2;
            reg_ctrl3_drive <= 2'h0;
            reg_ctrl3_ie <= 1'b1;
            reg_ctrl3_slow <= 1'b1;
            reg_ctrl3_ttl <= 1'b0;
            reg_ctrl3_inover <= 2'h0;
            reg_ctrl3_outover <= 2'h0;
            reg_ctrl3_oeover <= 2'h0;
            reg_ctrl4_funcsel <= 3'h0;
            reg_ctrl4_bias <= 2'h2;
            reg_ctrl4_drive <= 2'h0;
            reg_ctrl4_ie <= 1'b1;
            reg_ctrl4_slow <= 1'b1;
            reg_ctrl4_ttl <= 1'b0;
            reg_ctrl4_inover <= 2'h0;
            reg_ctrl4_outover <= 2'h0;
            reg_ctrl4_oeover <= 2'h0;
            reg_ctrl5_funcsel <= 3'h0;
            reg_ctrl5_bias <= 2'h1;
            reg_ctrl5_drive <= 2'h0;
            reg_ctrl5_ie <= 1'b1;
            reg_ctrl5_slow <= 1'b1;
            reg_ctrl5_ttl <= 1'b0;
            reg_ctrl5_inover <= 2'h0;
            reg_ctrl5_outover <= 2'h0;
            reg_ctrl5_oeover <= 2'h0;
            reg_ctrl6_funcsel <= 3'h0;
            reg_ctrl6_bias <= 2'h2;
            reg_ctrl6_drive <= 2'h0;
            reg_ctrl6_ie <= 1'b1;
            reg_ctrl6_slow <= 1'b1;
            reg_ctrl6_ttl <= 1'b0;
            reg_ctrl6_inover <= 2'h0;
            reg_ctrl6_outover <= 2'h0;
            reg_ctrl6_oeover <= 2'h0;
            reg_ctrl7_funcsel <= 3'h0;
            reg_ctrl7_bias <= 2'h2;
            reg_ctrl7_drive <= 2'h0;
            reg_ctrl7_ie <= 1'b1;
            reg_ctrl7_slow <= 1'b1;
            reg_ctrl7_ttl <= 1'b0;
            reg_ctrl7_sync_bypass <= 1'b0;
            reg_ctrl7_inover <= 2'h0;
            reg_ctrl7_outover <= 2'h0;
            reg_ctrl7_oeover <= 2'h0;
            reg_ctrl8_funcsel <= 3'h0;
            reg_ctrl8_bias <= 2'h2;
            reg_ctrl8_drive <= 2'h0;
            reg_ctrl8_ie <= 1'b1;
            reg_ctrl8_slow <= 1'b1;
            reg_ctrl8_ttl <= 1'b0;
            reg_ctrl8_sync_bypass <= 1'b0;
            reg_ctrl8_inover <= 2'h0;
            reg_ctrl8_outover <= 2'h0;
            reg_ctrl8_oeover <= 2'h0;
            reg_ctrl9_funcsel <= 3'h0;
            reg_ctrl9_bias <= 2'h2;
            reg_ctrl9_drive <= 2'h0;
            reg_ctrl9_ie <= 1'b1;
            reg_ctrl9_slow <= 1'b1;
            reg_ctrl9_ttl <= 1'b0;
            reg_ctrl9_sync_bypass <= 1'b0;
            reg_ctrl9_inover <= 2'h0;
            reg_ctrl9_outover <= 2'h0;
            reg_ctrl9_oeover <= 2'h0;
            reg_ctrl10_funcsel <= 3'h0;
            reg_ctrl10_bias <= 2'h2;
            reg_ctrl10_drive <= 2'h0;
            reg_ctrl10_ie <= 1'b1;
            reg_ctrl10_slow <= 1'b1;
            reg_ctrl10_ttl <= 1'b0;
            reg_ctrl10_sync_bypass <= 1'b0;
            reg_ctrl10_inover <= 2'h0;
            reg_ctrl10_outover <= 2'h0;
            reg_ctrl10_oeover <= 2'h0;
            reg_ctrl11_funcsel <= 3'h0;
            reg_ctrl11_bias <= 2'h2;
            reg_ctrl11_drive <= 2'h0;
            reg_ctrl11_ie <= 1'b1;
            reg_ctrl11_slow <= 1'b1;
            reg_ctrl11_ttl <= 1'b0;
            reg_ctrl11_sync_bypass <= 1'b0;
            reg_ctrl11_inover <= 2'h0;
            reg_ctrl11_outover <= 2'h0;
            reg_ctrl11_oeover <= 2'h0;
            reg_ctrl12_funcsel <= 3'h0;
            reg_ctrl12_bias <= 2'h2;
            reg_ctrl12_drive <= 2'h0;
            reg_ctrl12_ie <= 1'b1;
            reg_ctrl12_slow <= 1'b1;
            reg_ctrl12_ttl <= 1'b0;
            reg_ctrl12_sync_bypass <= 1'b0;
            reg_ctrl12_inover <= 2'h0;
            reg_ctrl12_outover <= 2'h0;
            reg_ctrl12_oeover <= 2'h0;
            reg_ctrl13_funcsel <= 3'h0;
            reg_ctrl13_bias <= 2'h2;
            reg_ctrl13_drive <= 2'h0;
            reg_ctrl13_ie <= 1'b1;
            reg_ctrl13_slow <= 1'b1;
            reg_ctrl13_ttl <= 1'b0;
            reg_ctrl13_sync_bypass <= 1'b0;
            reg_ctrl13_inover <= 2'h0;
            reg_ctrl13_outover <= 2'h0;
            reg_ctrl13_oeover <= 2'h0;
            reg_ctrl14_funcsel <= 3'h0;
            reg_ctrl14_bias <= 2'h2;
            reg_ctrl14_drive <= 2'h0;
            reg_ctrl14_ie <= 1'b1;
            reg_ctrl14_slow <= 1'b1;
            reg_ctrl14_ttl <= 1'b0;
            reg_ctrl14_sync_bypass <= 1'b0;
            reg_ctrl14_inover <= 2'h0;
            reg_ctrl14_outover <= 2'h0;
            reg_ctrl14_oeover <= 2'h0;
            reg_ctrl19_funcsel <= 3'h0;
            reg_ctrl19_bias <= 2'h2;
            reg_ctrl19_drive <= 2'h0;
            reg_ctrl19_ie <= 1'b1;
            reg_ctrl19_slow <= 1'b1;
            reg_ctrl19_ttl <= 1'b0;
            reg_ctrl19_inover <= 2'h0;
            reg_ctrl19_outover <= 2'h0;
            reg_ctrl19_oeover <= 2'h0;
            reg_ctrl20_funcsel <= 3'h0;
            reg_ctrl20_bias <= 2'h2;
            reg_ctrl20_drive <= 2'h0;
            reg_ctrl20_ie <= 1'b1;
            reg_ctrl20_slow <= 1'b1;
            reg_ctrl20_ttl <= 1'b0;
            reg_ctrl20_inover <= 2'h0;
            reg_ctrl20_outover <= 2'h0;
            reg_ctrl20_oeover <= 2'h0;
            reg_ctrl21_funcsel <= 3'h0;
            reg_ctrl21_bias <= 2'h2;
            reg_ctrl21_drive <= 2'h0;
            reg_ctrl21_ie <= 1'b1;
            reg_ctrl21_slow <= 1'b1;
            reg_ctrl21_ttl <= 1'b0;
            reg_ctrl21_inover <= 2'h0;
            reg_ctrl21_outover <= 2'h0;
            reg_ctrl21_oeover <= 2'h0;
            reg_ctrl22_funcsel <= 3'h0;
            reg_ctrl22_bias <= 2'h2;
            reg_ctrl22_drive <= 2'h0;
            reg_ctrl22_ie <= 1'b1;
            reg_ctrl22_slow <= 1'b1;
            reg_ctrl22_ttl <= 1'b0;
            reg_ctrl22_inover <= 2'h0;
            reg_ctrl22_outover <= 2'h0;
            reg_ctrl22_oeover <= 2'h0;
            reg_ctrl23_funcsel <= 3'h0;
            reg_ctrl23_bias <= 2'h2;
            reg_ctrl23_drive <= 2'h0;
            reg_ctrl23_ie <= 1'b1;
            reg_ctrl23_slow <= 1'b1;
            reg_ctrl23_ttl <= 1'b0;
            reg_ctrl23_inover <= 2'h0;
            reg_ctrl23_outover <= 2'h0;
            reg_ctrl23_oeover <= 2'h0;
            reg_ctrl24_funcsel <= 3'h0;
            reg_ctrl24_bias <= 2'h2;
            reg_ctrl24_drive <= 2'h0;
            reg_ctrl24_ie <= 1'b1;
            reg_ctrl24_slow <= 1'b1;
            reg_ctrl24_ttl <= 1'b0;
            reg_ctrl24_inover <= 2'h0;
            reg_ctrl24_outover <= 2'h0;
            reg_ctrl24_oeover <= 2'h0;
            reg_ctrl25_funcsel <= 3'h0;
            reg_ctrl25_bias <= 2'h2;
            reg_ctrl25_drive <= 2'h0;
            reg_ctrl25_ie <= 1'b1;
            reg_ctrl25_slow <= 1'b1;
            reg_ctrl25_ttl <= 1'b0;
            reg_ctrl25_inover <= 2'h0;
            reg_ctrl25_outover <= 2'h0;
            reg_ctrl25_oeover <= 2'h0;
            reg_ctrl26_funcsel <= 3'h0;
            reg_ctrl26_bias <= 2'h1;
            reg_ctrl26_drive <= 2'h0;
            reg_ctrl26_ie <= 1'b1;
            reg_ctrl26_slow <= 1'b1;
            reg_ctrl26_ttl <= 1'b0;
            reg_ctrl26_inover <= 2'h0;
            reg_ctrl26_outover <= 2'h0;
            reg_ctrl26_oeover <= 2'h0;
            reg_ctrl27_funcsel <= 3'h0;
            reg_ctrl27_bias <= 2'h2;
            reg_ctrl27_drive <= 2'h0;
            reg_ctrl27_ie <= 1'b1;
            reg_ctrl27_slow <= 1'b1;
            reg_ctrl27_ttl <= 1'b0;
            reg_ctrl27_inover <= 2'h0;
            reg_ctrl27_outover <= 2'h0;
            reg_ctrl27_oeover <= 2'h0;
            reg_ctrl28_funcsel <= 3'h0;
            reg_ctrl28_bias <= 2'h2;
            reg_ctrl28_drive <= 2'h0;
            reg_ctrl28_ie <= 1'b1;
            reg_ctrl28_slow <= 1'b1;
            reg_ctrl28_ttl <= 1'b0;
            reg_ctrl28_inover <= 2'h0;
            reg_ctrl28_outover <= 2'h0;
            reg_ctrl28_oeover <= 2'h0;
            reg_ctrl29_funcsel <= 3'h0;
            reg_ctrl29_bias <= 2'h2;
            reg_ctrl29_drive <= 2'h0;
            reg_ctrl29_ie <= 1'b1;
            reg_ctrl29_slow <= 1'b1;
            reg_ctrl29_ttl <= 1'b0;
            reg_ctrl29_inover <= 2'h0;
            reg_ctrl29_outover <= 2'h0;
            reg_ctrl29_oeover <= 2'h0;
            reg_ctrl30_funcsel <= 3'h0;
            reg_ctrl30_bias <= 2'h1;
            reg_ctrl30_drive <= 2'h0;
            reg_ctrl30_ie <= 1'b1;
            reg_ctrl30_slow <= 1'b1;
            reg_ctrl30_ttl <= 1'b0;
            reg_ctrl30_inover <= 2'h0;
            reg_ctrl30_outover <= 2'h0;
            reg_ctrl30_oeover <= 2'h0;
            reg_ctrl31_funcsel <= 3'h0;
            reg_ctrl31_bias <= 2'h1;
            reg_ctrl31_drive <= 2'h0;
            reg_ctrl31_ie <= 1'b1;
            reg_ctrl31_slow <= 1'b1;
            reg_ctrl31_ttl <= 1'b0;
            reg_ctrl31_inover <= 2'h0;
            reg_ctrl31_outover <= 2'h0;
            reg_ctrl31_oeover <= 2'h0;
            reg_ctrl32_funcsel <= 3'h0;
            reg_ctrl32_bias <= 2'h2;
            reg_ctrl32_drive <= 2'h0;
            reg_ctrl32_ie <= 1'b1;
            reg_ctrl32_slow <= 1'b1;
            reg_ctrl32_ttl <= 1'b0;
            reg_ctrl32_inover <= 2'h0;
            reg_ctrl32_outover <= 2'h0;
            reg_ctrl32_oeover <= 2'h0;
            reg_ctrl33_funcsel <= 3'h0;
            reg_ctrl33_bias <= 2'h2;
            reg_ctrl33_drive <= 2'h0;
            reg_ctrl33_ie <= 1'b1;
            reg_ctrl33_slow <= 1'b1;
            reg_ctrl33_ttl <= 1'b0;
            reg_ctrl33_inover <= 2'h0;
            reg_ctrl33_outover <= 2'h0;
            reg_ctrl33_oeover <= 2'h0;
            reg_ctrl34_funcsel <= 3'h0;
            reg_ctrl34_bias <= 2'h2;
            reg_ctrl34_drive <= 2'h0;
            reg_ctrl34_ie <= 1'b1;
            reg_ctrl34_slow <= 1'b1;
            reg_ctrl34_ttl <= 1'b0;
            reg_ctrl34_inover <= 2'h0;
            reg_ctrl34_outover <= 2'h0;
            reg_ctrl34_oeover <= 2'h0;
            reg_ctrl35_funcsel <= 3'h0;
            reg_ctrl35_bias <= 2'h2;
            reg_ctrl35_drive <= 2'h0;
            reg_ctrl35_ie <= 1'b1;
            reg_ctrl35_slow <= 1'b1;
            reg_ctrl35_ttl <= 1'b0;
            reg_ctrl35_inover <= 2'h0;
            reg_ctrl35_outover <= 2'h0;
            reg_ctrl35_oeover <= 2'h0;
            reg_ctrl43_funcsel <= 3'h0;
            reg_ctrl43_bias <= 2'h1;
            reg_ctrl43_drive <= 2'h0;
            reg_ctrl43_ie <= 1'b1;
            reg_ctrl43_slow <= 1'b1;
            reg_ctrl43_ttl <= 1'b0;
            reg_ctrl43_inover <= 2'h0;
            reg_ctrl43_outover <= 2'h0;
            reg_ctrl43_oeover <= 2'h0;
            reg_out0_p0 <= 1'b0;
            reg_out0_p1 <= 1'b0;
            reg_out0_p2 <= 1'b0;
            reg_out0_p3 <= 1'b0;
            reg_out0_p4 <= 1'b0;
            reg_out0_p5 <= 1'b0;
            reg_out0_p6 <= 1'b0;
            reg_out0_p7 <= 1'b0;
            reg_out0_p8 <= 1'b0;
            reg_out0_p9 <= 1'b0;
            reg_out0_p10 <= 1'b0;
            reg_out0_p11 <= 1'b0;
            reg_out0_p12 <= 1'b0;
            reg_out0_p13 <= 1'b0;
            reg_out0_p14 <= 1'b0;
            reg_out0_p19 <= 1'b0;
            reg_out0_p20 <= 1'b0;
            reg_out0_p21 <= 1'b0;
            reg_out0_p22 <= 1'b0;
            reg_out0_p23 <= 1'b0;
            reg_out0_p24 <= 1'b0;
            reg_out0_p25 <= 1'b0;
            reg_out0_p26 <= 1'b0;
            reg_out0_p27 <= 1'b0;
            reg_out0_p28 <= 1'b0;
            reg_out0_p29 <= 1'b0;
            reg_out0_p30 <= 1'b0;
            reg_out0_p31 <= 1'b0;
            reg_out1_p32 <= 1'b0;
            reg_out1_p33 <= 1'b0;
            reg_out1_p34 <= 1'b0;
            reg_out1_p35 <= 1'b0;
            reg_out1_p43 <= 1'b0;
            reg_oe0_p0 <= 1'b0;
            reg_oe0_p1 <= 1'b0;
            reg_oe0_p2 <= 1'b0;
            reg_oe0_p3 <= 1'b0;
            reg_oe0_p4 <= 1'b0;
            reg_oe0_p5 <= 1'b0;
            reg_oe0_p6 <= 1'b0;
            reg_oe0_p7 <= 1'b0;
            reg_oe0_p8 <= 1'b0;
            reg_oe0_p9 <= 1'b0;
            reg_oe0_p10 <= 1'b0;
            reg_oe0_p11 <= 1'b0;
            reg_oe0_p12 <= 1'b0;
            reg_oe0_p13 <= 1'b0;
            reg_oe0_p14 <= 1'b0;
            reg_oe0_p19 <= 1'b0;
            reg_oe0_p20 <= 1'b0;
            reg_oe0_p21 <= 1'b0;
            reg_oe0_p22 <= 1'b0;
            reg_oe0_p23 <= 1'b0;
            reg_oe0_p24 <= 1'b0;
            reg_oe0_p25 <= 1'b0;
            reg_oe0_p26 <= 1'b0;
            reg_oe0_p27 <= 1'b0;
            reg_oe0_p28 <= 1'b0;
            reg_oe0_p29 <= 1'b0;
            reg_oe0_p30 <= 1'b0;
            reg_oe0_p31 <= 1'b0;
            reg_oe1_p32 <= 1'b0;
            reg_oe1_p33 <= 1'b0;
            reg_oe1_p34 <= 1'b0;
            reg_oe1_p35 <= 1'b0;
            reg_oe1_p43 <= 1'b0;
            reg_insel_uart0_rx_insel <= 2'h1;
            reg_insel_uart0_cts_insel <= 2'h1;
            reg_insel_spi0_miso_insel <= 1'b0;
            reg_insel_psml0_trip0_insel <= 1'b0;
            reg_insel_psml1_trip0_insel <= 1'b0;
            reg_insel_psml1_trip1_insel <= 1'b0;
            reg_inte0_p0_level_low <= 1'b0;
            reg_inte0_p0_level_high <= 1'b0;
            reg_inte0_p0_edge_low <= 1'b0;
            reg_inte0_p0_edge_high <= 1'b0;
            reg_inte0_p1_level_low <= 1'b0;
            reg_inte0_p1_level_high <= 1'b0;
            reg_inte0_p1_edge_low <= 1'b0;
            reg_inte0_p1_edge_high <= 1'b0;
            reg_inte0_p2_level_low <= 1'b0;
            reg_inte0_p2_level_high <= 1'b0;
            reg_inte0_p2_edge_low <= 1'b0;
            reg_inte0_p2_edge_high <= 1'b0;
            reg_inte0_p3_level_low <= 1'b0;
            reg_inte0_p3_level_high <= 1'b0;
            reg_inte0_p3_edge_low <= 1'b0;
            reg_inte0_p3_edge_high <= 1'b0;
            reg_inte0_p4_level_low <= 1'b0;
            reg_inte0_p4_level_high <= 1'b0;
            reg_inte0_p4_edge_low <= 1'b0;
            reg_inte0_p4_edge_high <= 1'b0;
            reg_inte0_p5_level_low <= 1'b0;
            reg_inte0_p5_level_high <= 1'b0;
            reg_inte0_p5_edge_low <= 1'b0;
            reg_inte0_p5_edge_high <= 1'b0;
            reg_inte0_p6_level_low <= 1'b0;
            reg_inte0_p6_level_high <= 1'b0;
            reg_inte0_p6_edge_low <= 1'b0;
            reg_inte0_p6_edge_high <= 1'b0;
            reg_inte0_p7_level_low <= 1'b0;
            reg_inte0_p7_level_high <= 1'b0;
            reg_inte0_p7_edge_low <= 1'b0;
            reg_inte0_p7_edge_high <= 1'b0;
            reg_inte1_p8_level_low <= 1'b0;
            reg_inte1_p8_level_high <= 1'b0;
            reg_inte1_p8_edge_low <= 1'b0;
            reg_inte1_p8_edge_high <= 1'b0;
            reg_inte1_p9_level_low <= 1'b0;
            reg_inte1_p9_level_high <= 1'b0;
            reg_inte1_p9_edge_low <= 1'b0;
            reg_inte1_p9_edge_high <= 1'b0;
            reg_inte1_p10_level_low <= 1'b0;
            reg_inte1_p10_level_high <= 1'b0;
            reg_inte1_p10_edge_low <= 1'b0;
            reg_inte1_p10_edge_high <= 1'b0;
            reg_inte1_p11_level_low <= 1'b0;
            reg_inte1_p11_level_high <= 1'b0;
            reg_inte1_p11_edge_low <= 1'b0;
            reg_inte1_p11_edge_high <= 1'b0;
            reg_inte1_p12_level_low <= 1'b0;
            reg_inte1_p12_level_high <= 1'b0;
            reg_inte1_p12_edge_low <= 1'b0;
            reg_inte1_p12_edge_high <= 1'b0;
            reg_inte1_p13_level_low <= 1'b0;
            reg_inte1_p13_level_high <= 1'b0;
            reg_inte1_p13_edge_low <= 1'b0;
            reg_inte1_p13_edge_high <= 1'b0;
            reg_inte1_p14_level_low <= 1'b0;
            reg_inte1_p14_level_high <= 1'b0;
            reg_inte1_p14_edge_low <= 1'b0;
            reg_inte1_p14_edge_high <= 1'b0;
            reg_inte2_p19_level_low <= 1'b0;
            reg_inte2_p19_level_high <= 1'b0;
            reg_inte2_p19_edge_low <= 1'b0;
            reg_inte2_p19_edge_high <= 1'b0;
            reg_inte2_p20_level_low <= 1'b0;
            reg_inte2_p20_level_high <= 1'b0;
            reg_inte2_p20_edge_low <= 1'b0;
            reg_inte2_p20_edge_high <= 1'b0;
            reg_inte2_p21_level_low <= 1'b0;
            reg_inte2_p21_level_high <= 1'b0;
            reg_inte2_p21_edge_low <= 1'b0;
            reg_inte2_p21_edge_high <= 1'b0;
            reg_inte2_p22_level_low <= 1'b0;
            reg_inte2_p22_level_high <= 1'b0;
            reg_inte2_p22_edge_low <= 1'b0;
            reg_inte2_p22_edge_high <= 1'b0;
            reg_inte2_p23_level_low <= 1'b0;
            reg_inte2_p23_level_high <= 1'b0;
            reg_inte2_p23_edge_low <= 1'b0;
            reg_inte2_p23_edge_high <= 1'b0;
            reg_inte3_p24_level_low <= 1'b0;
            reg_inte3_p24_level_high <= 1'b0;
            reg_inte3_p24_edge_low <= 1'b0;
            reg_inte3_p24_edge_high <= 1'b0;
            reg_inte3_p25_level_low <= 1'b0;
            reg_inte3_p25_level_high <= 1'b0;
            reg_inte3_p25_edge_low <= 1'b0;
            reg_inte3_p25_edge_high <= 1'b0;
            reg_inte3_p26_level_low <= 1'b0;
            reg_inte3_p26_level_high <= 1'b0;
            reg_inte3_p26_edge_low <= 1'b0;
            reg_inte3_p26_edge_high <= 1'b0;
            reg_inte3_p27_level_low <= 1'b0;
            reg_inte3_p27_level_high <= 1'b0;
            reg_inte3_p27_edge_low <= 1'b0;
            reg_inte3_p27_edge_high <= 1'b0;
            reg_inte3_p28_level_low <= 1'b0;
            reg_inte3_p28_level_high <= 1'b0;
            reg_inte3_p28_edge_low <= 1'b0;
            reg_inte3_p28_edge_high <= 1'b0;
            reg_inte3_p29_level_low <= 1'b0;
            reg_inte3_p29_level_high <= 1'b0;
            reg_inte3_p29_edge_low <= 1'b0;
            reg_inte3_p29_edge_high <= 1'b0;
            reg_inte3_p30_level_low <= 1'b0;
            reg_inte3_p30_level_high <= 1'b0;
            reg_inte3_p30_edge_low <= 1'b0;
            reg_inte3_p30_edge_high <= 1'b0;
            reg_inte3_p31_level_low <= 1'b0;
            reg_inte3_p31_level_high <= 1'b0;
            reg_inte3_p31_edge_low <= 1'b0;
            reg_inte3_p31_edge_high <= 1'b0;
            reg_inte4_p32_level_low <= 1'b0;
            reg_inte4_p32_level_high <= 1'b0;
            reg_inte4_p32_edge_low <= 1'b0;
            reg_inte4_p32_edge_high <= 1'b0;
            reg_inte4_p33_level_low <= 1'b0;
            reg_inte4_p33_level_high <= 1'b0;
            reg_inte4_p33_edge_low <= 1'b0;
            reg_inte4_p33_edge_high <= 1'b0;
            reg_inte4_p34_level_low <= 1'b0;
            reg_inte4_p34_level_high <= 1'b0;
            reg_inte4_p34_edge_low <= 1'b0;
            reg_inte4_p34_edge_high <= 1'b0;
            reg_inte4_p35_level_low <= 1'b0;
            reg_inte4_p35_level_high <= 1'b0;
            reg_inte4_p35_edge_low <= 1'b0;
            reg_inte4_p35_edge_high <= 1'b0;
            reg_inte5_p43_level_low <= 1'b0;
            reg_inte5_p43_level_high <= 1'b0;
            reg_inte5_p43_edge_low <= 1'b0;
            reg_inte5_p43_edge_high <= 1'b0;
        end else begin
            if (wen_ctrl0) reg_ctrl0_funcsel <= bus_wdata[2:0];
            if (wen_ctrl0) reg_ctrl0_bias <= bus_wdata[9:8];
            if (wen_ctrl0) reg_ctrl0_drive <= bus_wdata[11:10];
            if (wen_ctrl0) reg_ctrl0_ie <= bus_wdata[12:12];
            if (wen_ctrl0) reg_ctrl0_slow <= bus_wdata[13:13];
            if (wen_ctrl0) reg_ctrl0_ttl <= bus_wdata[14:14];
            if (wen_ctrl0) reg_ctrl0_inover <= bus_wdata[17:16];
            if (wen_ctrl0) reg_ctrl0_outover <= bus_wdata[19:18];
            if (wen_ctrl0) reg_ctrl0_oeover <= bus_wdata[21:20];
            if (wen_ctrl1) reg_ctrl1_funcsel <= bus_wdata[2:0];
            if (wen_ctrl1) reg_ctrl1_bias <= bus_wdata[9:8];
            if (wen_ctrl1) reg_ctrl1_drive <= bus_wdata[11:10];
            if (wen_ctrl1) reg_ctrl1_ie <= bus_wdata[12:12];
            if (wen_ctrl1) reg_ctrl1_slow <= bus_wdata[13:13];
            if (wen_ctrl1) reg_ctrl1_ttl <= bus_wdata[14:14];
            if (wen_ctrl1) reg_ctrl1_inover <= bus_wdata[17:16];
            if (wen_ctrl1) reg_ctrl1_outover <= bus_wdata[19:18];
            if (wen_ctrl1) reg_ctrl1_oeover <= bus_wdata[21:20];
            if (wen_ctrl2) reg_ctrl2_funcsel <= bus_wdata[2:0];
            if (wen_ctrl2) reg_ctrl2_bias <= bus_wdata[9:8];
            if (wen_ctrl2) reg_ctrl2_drive <= bus_wdata[11:10];
            if (wen_ctrl2) reg_ctrl2_ie <= bus_wdata[12:12];
            if (wen_ctrl2) reg_ctrl2_slow <= bus_wdata[13:13];
            if (wen_ctrl2) reg_ctrl2_ttl <= bus_wdata[14:14];
            if (wen_ctrl2) reg_ctrl2_inover <= bus_wdata[17:16];
            if (wen_ctrl2) reg_ctrl2_outover <= bus_wdata[19:18];
            if (wen_ctrl2) reg_ctrl2_oeover <= bus_wdata[21:20];
            if (wen_ctrl3) reg_ctrl3_funcsel <= bus_wdata[2:0];
            if (wen_ctrl3) reg_ctrl3_bias <= bus_wdata[9:8];
            if (wen_ctrl3) reg_ctrl3_drive <= bus_wdata[11:10];
            if (wen_ctrl3) reg_ctrl3_ie <= bus_wdata[12:12];
            if (wen_ctrl3) reg_ctrl3_slow <= bus_wdata[13:13];
            if (wen_ctrl3) reg_ctrl3_ttl <= bus_wdata[14:14];
            if (wen_ctrl3) reg_ctrl3_inover <= bus_wdata[17:16];
            if (wen_ctrl3) reg_ctrl3_outover <= bus_wdata[19:18];
            if (wen_ctrl3) reg_ctrl3_oeover <= bus_wdata[21:20];
            if (wen_ctrl4) reg_ctrl4_funcsel <= bus_wdata[2:0];
            if (wen_ctrl4) reg_ctrl4_bias <= bus_wdata[9:8];
            if (wen_ctrl4) reg_ctrl4_drive <= bus_wdata[11:10];
            if (wen_ctrl4) reg_ctrl4_ie <= bus_wdata[12:12];
            if (wen_ctrl4) reg_ctrl4_slow <= bus_wdata[13:13];
            if (wen_ctrl4) reg_ctrl4_ttl <= bus_wdata[14:14];
            if (wen_ctrl4) reg_ctrl4_inover <= bus_wdata[17:16];
            if (wen_ctrl4) reg_ctrl4_outover <= bus_wdata[19:18];
            if (wen_ctrl4) reg_ctrl4_oeover <= bus_wdata[21:20];
            if (wen_ctrl5) reg_ctrl5_funcsel <= bus_wdata[2:0];
            if (wen_ctrl5) reg_ctrl5_bias <= bus_wdata[9:8];
            if (wen_ctrl5) reg_ctrl5_drive <= bus_wdata[11:10];
            if (wen_ctrl5) reg_ctrl5_ie <= bus_wdata[12:12];
            if (wen_ctrl5) reg_ctrl5_slow <= bus_wdata[13:13];
            if (wen_ctrl5) reg_ctrl5_ttl <= bus_wdata[14:14];
            if (wen_ctrl5) reg_ctrl5_inover <= bus_wdata[17:16];
            if (wen_ctrl5) reg_ctrl5_outover <= bus_wdata[19:18];
            if (wen_ctrl5) reg_ctrl5_oeover <= bus_wdata[21:20];
            if (wen_ctrl6) reg_ctrl6_funcsel <= bus_wdata[2:0];
            if (wen_ctrl6) reg_ctrl6_bias <= bus_wdata[9:8];
            if (wen_ctrl6) reg_ctrl6_drive <= bus_wdata[11:10];
            if (wen_ctrl6) reg_ctrl6_ie <= bus_wdata[12:12];
            if (wen_ctrl6) reg_ctrl6_slow <= bus_wdata[13:13];
            if (wen_ctrl6) reg_ctrl6_ttl <= bus_wdata[14:14];
            if (wen_ctrl6) reg_ctrl6_inover <= bus_wdata[17:16];
            if (wen_ctrl6) reg_ctrl6_outover <= bus_wdata[19:18];
            if (wen_ctrl6) reg_ctrl6_oeover <= bus_wdata[21:20];
            if (wen_ctrl7) reg_ctrl7_funcsel <= bus_wdata[2:0];
            if (wen_ctrl7) reg_ctrl7_bias <= bus_wdata[9:8];
            if (wen_ctrl7) reg_ctrl7_drive <= bus_wdata[11:10];
            if (wen_ctrl7) reg_ctrl7_ie <= bus_wdata[12:12];
            if (wen_ctrl7) reg_ctrl7_slow <= bus_wdata[13:13];
            if (wen_ctrl7) reg_ctrl7_ttl <= bus_wdata[14:14];
            if (wen_ctrl7) reg_ctrl7_sync_bypass <= bus_wdata[15:15];
            if (wen_ctrl7) reg_ctrl7_inover <= bus_wdata[17:16];
            if (wen_ctrl7) reg_ctrl7_outover <= bus_wdata[19:18];
            if (wen_ctrl7) reg_ctrl7_oeover <= bus_wdata[21:20];
            if (wen_ctrl8) reg_ctrl8_funcsel <= bus_wdata[2:0];
            if (wen_ctrl8) reg_ctrl8_bias <= bus_wdata[9:8];
            if (wen_ctrl8) reg_ctrl8_drive <= bus_wdata[11:10];
            if (wen_ctrl8) reg_ctrl8_ie <= bus_wdata[12:12];
            if (wen_ctrl8) reg_ctrl8_slow <= bus_wdata[13:13];
            if (wen_ctrl8) reg_ctrl8_ttl <= bus_wdata[14:14];
            if (wen_ctrl8) reg_ctrl8_sync_bypass <= bus_wdata[15:15];
            if (wen_ctrl8) reg_ctrl8_inover <= bus_wdata[17:16];
            if (wen_ctrl8) reg_ctrl8_outover <= bus_wdata[19:18];
            if (wen_ctrl8) reg_ctrl8_oeover <= bus_wdata[21:20];
            if (wen_ctrl9) reg_ctrl9_funcsel <= bus_wdata[2:0];
            if (wen_ctrl9) reg_ctrl9_bias <= bus_wdata[9:8];
            if (wen_ctrl9) reg_ctrl9_drive <= bus_wdata[11:10];
            if (wen_ctrl9) reg_ctrl9_ie <= bus_wdata[12:12];
            if (wen_ctrl9) reg_ctrl9_slow <= bus_wdata[13:13];
            if (wen_ctrl9) reg_ctrl9_ttl <= bus_wdata[14:14];
            if (wen_ctrl9) reg_ctrl9_sync_bypass <= bus_wdata[15:15];
            if (wen_ctrl9) reg_ctrl9_inover <= bus_wdata[17:16];
            if (wen_ctrl9) reg_ctrl9_outover <= bus_wdata[19:18];
            if (wen_ctrl9) reg_ctrl9_oeover <= bus_wdata[21:20];
            if (wen_ctrl10) reg_ctrl10_funcsel <= bus_wdata[2:0];
            if (wen_ctrl10) reg_ctrl10_bias <= bus_wdata[9:8];
            if (wen_ctrl10) reg_ctrl10_drive <= bus_wdata[11:10];
            if (wen_ctrl10) reg_ctrl10_ie <= bus_wdata[12:12];
            if (wen_ctrl10) reg_ctrl10_slow <= bus_wdata[13:13];
            if (wen_ctrl10) reg_ctrl10_ttl <= bus_wdata[14:14];
            if (wen_ctrl10) reg_ctrl10_sync_bypass <= bus_wdata[15:15];
            if (wen_ctrl10) reg_ctrl10_inover <= bus_wdata[17:16];
            if (wen_ctrl10) reg_ctrl10_outover <= bus_wdata[19:18];
            if (wen_ctrl10) reg_ctrl10_oeover <= bus_wdata[21:20];
            if (wen_ctrl11) reg_ctrl11_funcsel <= bus_wdata[2:0];
            if (wen_ctrl11) reg_ctrl11_bias <= bus_wdata[9:8];
            if (wen_ctrl11) reg_ctrl11_drive <= bus_wdata[11:10];
            if (wen_ctrl11) reg_ctrl11_ie <= bus_wdata[12:12];
            if (wen_ctrl11) reg_ctrl11_slow <= bus_wdata[13:13];
            if (wen_ctrl11) reg_ctrl11_ttl <= bus_wdata[14:14];
            if (wen_ctrl11) reg_ctrl11_sync_bypass <= bus_wdata[15:15];
            if (wen_ctrl11) reg_ctrl11_inover <= bus_wdata[17:16];
            if (wen_ctrl11) reg_ctrl11_outover <= bus_wdata[19:18];
            if (wen_ctrl11) reg_ctrl11_oeover <= bus_wdata[21:20];
            if (wen_ctrl12) reg_ctrl12_funcsel <= bus_wdata[2:0];
            if (wen_ctrl12) reg_ctrl12_bias <= bus_wdata[9:8];
            if (wen_ctrl12) reg_ctrl12_drive <= bus_wdata[11:10];
            if (wen_ctrl12) reg_ctrl12_ie <= bus_wdata[12:12];
            if (wen_ctrl12) reg_ctrl12_slow <= bus_wdata[13:13];
            if (wen_ctrl12) reg_ctrl12_ttl <= bus_wdata[14:14];
            if (wen_ctrl12) reg_ctrl12_sync_bypass <= bus_wdata[15:15];
            if (wen_ctrl12) reg_ctrl12_inover <= bus_wdata[17:16];
            if (wen_ctrl12) reg_ctrl12_outover <= bus_wdata[19:18];
            if (wen_ctrl12) reg_ctrl12_oeover <= bus_wdata[21:20];
            if (wen_ctrl13) reg_ctrl13_funcsel <= bus_wdata[2:0];
            if (wen_ctrl13) reg_ctrl13_bias <= bus_wdata[9:8];
            if (wen_ctrl13) reg_ctrl13_drive <= bus_wdata[11:10];
            if (wen_ctrl13) reg_ctrl13_ie <= bus_wdata[12:12];
            if (wen_ctrl13) reg_ctrl13_slow <= bus_wdata[13:13];
            if (wen_ctrl13) reg_ctrl13_ttl <= bus_wdata[14:14];
            if (wen_ctrl13) reg_ctrl13_sync_bypass <= bus_wdata[15:15];
            if (wen_ctrl13) reg_ctrl13_inover <= bus_wdata[17:16];
            if (wen_ctrl13) reg_ctrl13_outover <= bus_wdata[19:18];
            if (wen_ctrl13) reg_ctrl13_oeover <= bus_wdata[21:20];
            if (wen_ctrl14) reg_ctrl14_funcsel <= bus_wdata[2:0];
            if (wen_ctrl14) reg_ctrl14_bias <= bus_wdata[9:8];
            if (wen_ctrl14) reg_ctrl14_drive <= bus_wdata[11:10];
            if (wen_ctrl14) reg_ctrl14_ie <= bus_wdata[12:12];
            if (wen_ctrl14) reg_ctrl14_slow <= bus_wdata[13:13];
            if (wen_ctrl14) reg_ctrl14_ttl <= bus_wdata[14:14];
            if (wen_ctrl14) reg_ctrl14_sync_bypass <= bus_wdata[15:15];
            if (wen_ctrl14) reg_ctrl14_inover <= bus_wdata[17:16];
            if (wen_ctrl14) reg_ctrl14_outover <= bus_wdata[19:18];
            if (wen_ctrl14) reg_ctrl14_oeover <= bus_wdata[21:20];
            if (wen_ctrl19) reg_ctrl19_funcsel <= bus_wdata[2:0];
            if (wen_ctrl19) reg_ctrl19_bias <= bus_wdata[9:8];
            if (wen_ctrl19) reg_ctrl19_drive <= bus_wdata[11:10];
            if (wen_ctrl19) reg_ctrl19_ie <= bus_wdata[12:12];
            if (wen_ctrl19) reg_ctrl19_slow <= bus_wdata[13:13];
            if (wen_ctrl19) reg_ctrl19_ttl <= bus_wdata[14:14];
            if (wen_ctrl19) reg_ctrl19_inover <= bus_wdata[17:16];
            if (wen_ctrl19) reg_ctrl19_outover <= bus_wdata[19:18];
            if (wen_ctrl19) reg_ctrl19_oeover <= bus_wdata[21:20];
            if (wen_ctrl20) reg_ctrl20_funcsel <= bus_wdata[2:0];
            if (wen_ctrl20) reg_ctrl20_bias <= bus_wdata[9:8];
            if (wen_ctrl20) reg_ctrl20_drive <= bus_wdata[11:10];
            if (wen_ctrl20) reg_ctrl20_ie <= bus_wdata[12:12];
            if (wen_ctrl20) reg_ctrl20_slow <= bus_wdata[13:13];
            if (wen_ctrl20) reg_ctrl20_ttl <= bus_wdata[14:14];
            if (wen_ctrl20) reg_ctrl20_inover <= bus_wdata[17:16];
            if (wen_ctrl20) reg_ctrl20_outover <= bus_wdata[19:18];
            if (wen_ctrl20) reg_ctrl20_oeover <= bus_wdata[21:20];
            if (wen_ctrl21) reg_ctrl21_funcsel <= bus_wdata[2:0];
            if (wen_ctrl21) reg_ctrl21_bias <= bus_wdata[9:8];
            if (wen_ctrl21) reg_ctrl21_drive <= bus_wdata[11:10];
            if (wen_ctrl21) reg_ctrl21_ie <= bus_wdata[12:12];
            if (wen_ctrl21) reg_ctrl21_slow <= bus_wdata[13:13];
            if (wen_ctrl21) reg_ctrl21_ttl <= bus_wdata[14:14];
            if (wen_ctrl21) reg_ctrl21_inover <= bus_wdata[17:16];
            if (wen_ctrl21) reg_ctrl21_outover <= bus_wdata[19:18];
            if (wen_ctrl21) reg_ctrl21_oeover <= bus_wdata[21:20];
            if (wen_ctrl22) reg_ctrl22_funcsel <= bus_wdata[2:0];
            if (wen_ctrl22) reg_ctrl22_bias <= bus_wdata[9:8];
            if (wen_ctrl22) reg_ctrl22_drive <= bus_wdata[11:10];
            if (wen_ctrl22) reg_ctrl22_ie <= bus_wdata[12:12];
            if (wen_ctrl22) reg_ctrl22_slow <= bus_wdata[13:13];
            if (wen_ctrl22) reg_ctrl22_ttl <= bus_wdata[14:14];
            if (wen_ctrl22) reg_ctrl22_inover <= bus_wdata[17:16];
            if (wen_ctrl22) reg_ctrl22_outover <= bus_wdata[19:18];
            if (wen_ctrl22) reg_ctrl22_oeover <= bus_wdata[21:20];
            if (wen_ctrl23) reg_ctrl23_funcsel <= bus_wdata[2:0];
            if (wen_ctrl23) reg_ctrl23_bias <= bus_wdata[9:8];
            if (wen_ctrl23) reg_ctrl23_drive <= bus_wdata[11:10];
            if (wen_ctrl23) reg_ctrl23_ie <= bus_wdata[12:12];
            if (wen_ctrl23) reg_ctrl23_slow <= bus_wdata[13:13];
            if (wen_ctrl23) reg_ctrl23_ttl <= bus_wdata[14:14];
            if (wen_ctrl23) reg_ctrl23_inover <= bus_wdata[17:16];
            if (wen_ctrl23) reg_ctrl23_outover <= bus_wdata[19:18];
            if (wen_ctrl23) reg_ctrl23_oeover <= bus_wdata[21:20];
            if (wen_ctrl24) reg_ctrl24_funcsel <= bus_wdata[2:0];
            if (wen_ctrl24) reg_ctrl24_bias <= bus_wdata[9:8];
            if (wen_ctrl24) reg_ctrl24_drive <= bus_wdata[11:10];
            if (wen_ctrl24) reg_ctrl24_ie <= bus_wdata[12:12];
            if (wen_ctrl24) reg_ctrl24_slow <= bus_wdata[13:13];
            if (wen_ctrl24) reg_ctrl24_ttl <= bus_wdata[14:14];
            if (wen_ctrl24) reg_ctrl24_inover <= bus_wdata[17:16];
            if (wen_ctrl24) reg_ctrl24_outover <= bus_wdata[19:18];
            if (wen_ctrl24) reg_ctrl24_oeover <= bus_wdata[21:20];
            if (wen_ctrl25) reg_ctrl25_funcsel <= bus_wdata[2:0];
            if (wen_ctrl25) reg_ctrl25_bias <= bus_wdata[9:8];
            if (wen_ctrl25) reg_ctrl25_drive <= bus_wdata[11:10];
            if (wen_ctrl25) reg_ctrl25_ie <= bus_wdata[12:12];
            if (wen_ctrl25) reg_ctrl25_slow <= bus_wdata[13:13];
            if (wen_ctrl25) reg_ctrl25_ttl <= bus_wdata[14:14];
            if (wen_ctrl25) reg_ctrl25_inover <= bus_wdata[17:16];
            if (wen_ctrl25) reg_ctrl25_outover <= bus_wdata[19:18];
            if (wen_ctrl25) reg_ctrl25_oeover <= bus_wdata[21:20];
            if (wen_ctrl26) reg_ctrl26_funcsel <= bus_wdata[2:0];
            if (wen_ctrl26) reg_ctrl26_bias <= bus_wdata[9:8];
            if (wen_ctrl26) reg_ctrl26_drive <= bus_wdata[11:10];
            if (wen_ctrl26) reg_ctrl26_ie <= bus_wdata[12:12];
            if (wen_ctrl26) reg_ctrl26_slow <= bus_wdata[13:13];
            if (wen_ctrl26) reg_ctrl26_ttl <= bus_wdata[14:14];
            if (wen_ctrl26) reg_ctrl26_inover <= bus_wdata[17:16];
            if (wen_ctrl26) reg_ctrl26_outover <= bus_wdata[19:18];
            if (wen_ctrl26) reg_ctrl26_oeover <= bus_wdata[21:20];
            if (wen_ctrl27) reg_ctrl27_funcsel <= bus_wdata[2:0];
            if (wen_ctrl27) reg_ctrl27_bias <= bus_wdata[9:8];
            if (wen_ctrl27) reg_ctrl27_drive <= bus_wdata[11:10];
            if (wen_ctrl27) reg_ctrl27_ie <= bus_wdata[12:12];
            if (wen_ctrl27) reg_ctrl27_slow <= bus_wdata[13:13];
            if (wen_ctrl27) reg_ctrl27_ttl <= bus_wdata[14:14];
            if (wen_ctrl27) reg_ctrl27_inover <= bus_wdata[17:16];
            if (wen_ctrl27) reg_ctrl27_outover <= bus_wdata[19:18];
            if (wen_ctrl27) reg_ctrl27_oeover <= bus_wdata[21:20];
            if (wen_ctrl28) reg_ctrl28_funcsel <= bus_wdata[2:0];
            if (wen_ctrl28) reg_ctrl28_bias <= bus_wdata[9:8];
            if (wen_ctrl28) reg_ctrl28_drive <= bus_wdata[11:10];
            if (wen_ctrl28) reg_ctrl28_ie <= bus_wdata[12:12];
            if (wen_ctrl28) reg_ctrl28_slow <= bus_wdata[13:13];
            if (wen_ctrl28) reg_ctrl28_ttl <= bus_wdata[14:14];
            if (wen_ctrl28) reg_ctrl28_inover <= bus_wdata[17:16];
            if (wen_ctrl28) reg_ctrl28_outover <= bus_wdata[19:18];
            if (wen_ctrl28) reg_ctrl28_oeover <= bus_wdata[21:20];
            if (wen_ctrl29) reg_ctrl29_funcsel <= bus_wdata[2:0];
            if (wen_ctrl29) reg_ctrl29_bias <= bus_wdata[9:8];
            if (wen_ctrl29) reg_ctrl29_drive <= bus_wdata[11:10];
            if (wen_ctrl29) reg_ctrl29_ie <= bus_wdata[12:12];
            if (wen_ctrl29) reg_ctrl29_slow <= bus_wdata[13:13];
            if (wen_ctrl29) reg_ctrl29_ttl <= bus_wdata[14:14];
            if (wen_ctrl29) reg_ctrl29_inover <= bus_wdata[17:16];
            if (wen_ctrl29) reg_ctrl29_outover <= bus_wdata[19:18];
            if (wen_ctrl29) reg_ctrl29_oeover <= bus_wdata[21:20];
            if (wen_ctrl30) reg_ctrl30_funcsel <= bus_wdata[2:0];
            if (wen_ctrl30) reg_ctrl30_bias <= bus_wdata[9:8];
            if (wen_ctrl30) reg_ctrl30_drive <= bus_wdata[11:10];
            if (wen_ctrl30) reg_ctrl30_ie <= bus_wdata[12:12];
            if (wen_ctrl30) reg_ctrl30_slow <= bus_wdata[13:13];
            if (wen_ctrl30) reg_ctrl30_ttl <= bus_wdata[14:14];
            if (wen_ctrl30) reg_ctrl30_inover <= bus_wdata[17:16];
            if (wen_ctrl30) reg_ctrl30_outover <= bus_wdata[19:18];
            if (wen_ctrl30) reg_ctrl30_oeover <= bus_wdata[21:20];
            if (wen_ctrl31) reg_ctrl31_funcsel <= bus_wdata[2:0];
            if (wen_ctrl31) reg_ctrl31_bias <= bus_wdata[9:8];
            if (wen_ctrl31) reg_ctrl31_drive <= bus_wdata[11:10];
            if (wen_ctrl31) reg_ctrl31_ie <= bus_wdata[12:12];
            if (wen_ctrl31) reg_ctrl31_slow <= bus_wdata[13:13];
            if (wen_ctrl31) reg_ctrl31_ttl <= bus_wdata[14:14];
            if (wen_ctrl31) reg_ctrl31_inover <= bus_wdata[17:16];
            if (wen_ctrl31) reg_ctrl31_outover <= bus_wdata[19:18];
            if (wen_ctrl31) reg_ctrl31_oeover <= bus_wdata[21:20];
            if (wen_ctrl32) reg_ctrl32_funcsel <= bus_wdata[2:0];
            if (wen_ctrl32) reg_ctrl32_bias <= bus_wdata[9:8];
            if (wen_ctrl32) reg_ctrl32_drive <= bus_wdata[11:10];
            if (wen_ctrl32) reg_ctrl32_ie <= bus_wdata[12:12];
            if (wen_ctrl32) reg_ctrl32_slow <= bus_wdata[13:13];
            if (wen_ctrl32) reg_ctrl32_ttl <= bus_wdata[14:14];
            if (wen_ctrl32) reg_ctrl32_inover <= bus_wdata[17:16];
            if (wen_ctrl32) reg_ctrl32_outover <= bus_wdata[19:18];
            if (wen_ctrl32) reg_ctrl32_oeover <= bus_wdata[21:20];
            if (wen_ctrl33) reg_ctrl33_funcsel <= bus_wdata[2:0];
            if (wen_ctrl33) reg_ctrl33_bias <= bus_wdata[9:8];
            if (wen_ctrl33) reg_ctrl33_drive <= bus_wdata[11:10];
            if (wen_ctrl33) reg_ctrl33_ie <= bus_wdata[12:12];
            if (wen_ctrl33) reg_ctrl33_slow <= bus_wdata[13:13];
            if (wen_ctrl33) reg_ctrl33_ttl <= bus_wdata[14:14];
            if (wen_ctrl33) reg_ctrl33_inover <= bus_wdata[17:16];
            if (wen_ctrl33) reg_ctrl33_outover <= bus_wdata[19:18];
            if (wen_ctrl33) reg_ctrl33_oeover <= bus_wdata[21:20];
            if (wen_ctrl34) reg_ctrl34_funcsel <= bus_wdata[2:0];
            if (wen_ctrl34) reg_ctrl34_bias <= bus_wdata[9:8];
            if (wen_ctrl34) reg_ctrl34_drive <= bus_wdata[11:10];
            if (wen_ctrl34) reg_ctrl34_ie <= bus_wdata[12:12];
            if (wen_ctrl34) reg_ctrl34_slow <= bus_wdata[13:13];
            if (wen_ctrl34) reg_ctrl34_ttl <= bus_wdata[14:14];
            if (wen_ctrl34) reg_ctrl34_inover <= bus_wdata[17:16];
            if (wen_ctrl34) reg_ctrl34_outover <= bus_wdata[19:18];
            if (wen_ctrl34) reg_ctrl34_oeover <= bus_wdata[21:20];
            if (wen_ctrl35) reg_ctrl35_funcsel <= bus_wdata[2:0];
            if (wen_ctrl35) reg_ctrl35_bias <= bus_wdata[9:8];
            if (wen_ctrl35) reg_ctrl35_drive <= bus_wdata[11:10];
            if (wen_ctrl35) reg_ctrl35_ie <= bus_wdata[12:12];
            if (wen_ctrl35) reg_ctrl35_slow <= bus_wdata[13:13];
            if (wen_ctrl35) reg_ctrl35_ttl <= bus_wdata[14:14];
            if (wen_ctrl35) reg_ctrl35_inover <= bus_wdata[17:16];
            if (wen_ctrl35) reg_ctrl35_outover <= bus_wdata[19:18];
            if (wen_ctrl35) reg_ctrl35_oeover <= bus_wdata[21:20];
            if (wen_ctrl43) reg_ctrl43_funcsel <= bus_wdata[2:0];
            if (wen_ctrl43) reg_ctrl43_bias <= bus_wdata[9:8];
            if (wen_ctrl43) reg_ctrl43_drive <= bus_wdata[11:10];
            if (wen_ctrl43) reg_ctrl43_ie <= bus_wdata[12:12];
            if (wen_ctrl43) reg_ctrl43_slow <= bus_wdata[13:13];
            if (wen_ctrl43) reg_ctrl43_ttl <= bus_wdata[14:14];
            if (wen_ctrl43) reg_ctrl43_inover <= bus_wdata[17:16];
            if (wen_ctrl43) reg_ctrl43_outover <= bus_wdata[19:18];
            if (wen_ctrl43) reg_ctrl43_oeover <= bus_wdata[21:20];
            if (wen_out0) reg_out0_p0 <= bus_wdata[0:0];
            if (wen_out0) reg_out0_p1 <= bus_wdata[1:1];
            if (wen_out0) reg_out0_p2 <= bus_wdata[2:2];
            if (wen_out0) reg_out0_p3 <= bus_wdata[3:3];
            if (wen_out0) reg_out0_p4 <= bus_wdata[4:4];
            if (wen_out0) reg_out0_p5 <= bus_wdata[5:5];
            if (wen_out0) reg_out0_p6 <= bus_wdata[6:6];
            if (wen_out0) reg_out0_p7 <= bus_wdata[7:7];
            if (wen_out0) reg_out0_p8 <= bus_wdata[8:8];
            if (wen_out0) reg_out0_p9 <= bus_wdata[9:9];
            if (wen_out0) reg_out0_p10 <= bus_wdata[10:10];
            if (wen_out0) reg_out0_p11 <= bus_wdata[11:11];
            if (wen_out0) reg_out0_p12 <= bus_wdata[12:12];
            if (wen_out0) reg_out0_p13 <= bus_wdata[13:13];
            if (wen_out0) reg_out0_p14 <= bus_wdata[14:14];
            if (wen_out0) reg_out0_p19 <= bus_wdata[19:19];
            if (wen_out0) reg_out0_p20 <= bus_wdata[20:20];
            if (wen_out0) reg_out0_p21 <= bus_wdata[21:21];
            if (wen_out0) reg_out0_p22 <= bus_wdata[22:22];
            if (wen_out0) reg_out0_p23 <= bus_wdata[23:23];
            if (wen_out0) reg_out0_p24 <= bus_wdata[24:24];
            if (wen_out0) reg_out0_p25 <= bus_wdata[25:25];
            if (wen_out0) reg_out0_p26 <= bus_wdata[26:26];
            if (wen_out0) reg_out0_p27 <= bus_wdata[27:27];
            if (wen_out0) reg_out0_p28 <= bus_wdata[28:28];
            if (wen_out0) reg_out0_p29 <= bus_wdata[29:29];
            if (wen_out0) reg_out0_p30 <= bus_wdata[30:30];
            if (wen_out0) reg_out0_p31 <= bus_wdata[31:31];
            if (wen_out1) reg_out1_p32 <= bus_wdata[0:0];
            if (wen_out1) reg_out1_p33 <= bus_wdata[1:1];
            if (wen_out1) reg_out1_p34 <= bus_wdata[2:2];
            if (wen_out1) reg_out1_p35 <= bus_wdata[3:3];
            if (wen_out1) reg_out1_p43 <= bus_wdata[11:11];
            if (wen_oe0) reg_oe0_p0 <= bus_wdata[0:0];
            if (wen_oe0) reg_oe0_p1 <= bus_wdata[1:1];
            if (wen_oe0) reg_oe0_p2 <= bus_wdata[2:2];
            if (wen_oe0) reg_oe0_p3 <= bus_wdata[3:3];
            if (wen_oe0) reg_oe0_p4 <= bus_wdata[4:4];
            if (wen_oe0) reg_oe0_p5 <= bus_wdata[5:5];
            if (wen_oe0) reg_oe0_p6 <= bus_wdata[6:6];
            if (wen_oe0) reg_oe0_p7 <= bus_wdata[7:7];
            if (wen_oe0) reg_oe0_p8 <= bus_wdata[8:8];
            if (wen_oe0) reg_oe0_p9 <= bus_wdata[9:9];
            if (wen_oe0) reg_oe0_p10 <= bus_wdata[10:10];
            if (wen_oe0) reg_oe0_p11 <= bus_wdata[11:11];
            if (wen_oe0) reg_oe0_p12 <= bus_wdata[12:12];
            if (wen_oe0) reg_oe0_p13 <= bus_wdata[13:13];
            if (wen_oe0) reg_oe0_p14 <= bus_wdata[14:14];
            if (wen_oe0) reg_oe0_p19 <= bus_wdata[19:19];
            if (wen_oe0) reg_oe0_p20 <= bus_wdata[20:20];
            if (wen_oe0) reg_oe0_p21 <= bus_wdata[21:21];
            if (wen_oe0) reg_oe0_p22 <= bus_wdata[22:22];
            if (wen_oe0) reg_oe0_p23 <= bus_wdata[23:23];
            if (wen_oe0) reg_oe0_p24 <= bus_wdata[24:24];
            if (wen_oe0) reg_oe0_p25 <= bus_wdata[25:25];
            if (wen_oe0) reg_oe0_p26 <= bus_wdata[26:26];
            if (wen_oe0) reg_oe0_p27 <= bus_wdata[27:27];
            if (wen_oe0) reg_oe0_p28 <= bus_wdata[28:28];
            if (wen_oe0) reg_oe0_p29 <= bus_wdata[29:29];
            if (wen_oe0) reg_oe0_p30 <= bus_wdata[30:30];
            if (wen_oe0) reg_oe0_p31 <= bus_wdata[31:31];
            if (wen_oe1) reg_oe1_p32 <= bus_wdata[0:0];
            if (wen_oe1) reg_oe1_p33 <= bus_wdata[1:1];
            if (wen_oe1) reg_oe1_p34 <= bus_wdata[2:2];
            if (wen_oe1) reg_oe1_p35 <= bus_wdata[3:3];
            if (wen_oe1) reg_oe1_p43 <= bus_wdata[11:11];
            if (wen_insel_uart0_rx) reg_insel_uart0_rx_insel <= bus_wdata[1:0];
            if (wen_insel_uart0_cts) reg_insel_uart0_cts_insel <= bus_wdata[1:0];
            if (wen_insel_spi0_miso) reg_insel_spi0_miso_insel <= bus_wdata[0:0];
            if (wen_insel_psml0_trip0) reg_insel_psml0_trip0_insel <= bus_wdata[0:0];
            if (wen_insel_psml1_trip0) reg_insel_psml1_trip0_insel <= bus_wdata[0:0];
            if (wen_insel_psml1_trip1) reg_insel_psml1_trip1_insel <= bus_wdata[0:0];
            if (wen_inte0) reg_inte0_p0_level_low <= bus_wdata[0:0];
            if (wen_inte0) reg_inte0_p0_level_high <= bus_wdata[1:1];
            if (wen_inte0) reg_inte0_p0_edge_low <= bus_wdata[2:2];
            if (wen_inte0) reg_inte0_p0_edge_high <= bus_wdata[3:3];
            if (wen_inte0) reg_inte0_p1_level_low <= bus_wdata[4:4];
            if (wen_inte0) reg_inte0_p1_level_high <= bus_wdata[5:5];
            if (wen_inte0) reg_inte0_p1_edge_low <= bus_wdata[6:6];
            if (wen_inte0) reg_inte0_p1_edge_high <= bus_wdata[7:7];
            if (wen_inte0) reg_inte0_p2_level_low <= bus_wdata[8:8];
            if (wen_inte0) reg_inte0_p2_level_high <= bus_wdata[9:9];
            if (wen_inte0) reg_inte0_p2_edge_low <= bus_wdata[10:10];
            if (wen_inte0) reg_inte0_p2_edge_high <= bus_wdata[11:11];
            if (wen_inte0) reg_inte0_p3_level_low <= bus_wdata[12:12];
            if (wen_inte0) reg_inte0_p3_level_high <= bus_wdata[13:13];
            if (wen_inte0) reg_inte0_p3_edge_low <= bus_wdata[14:14];
            if (wen_inte0) reg_inte0_p3_edge_high <= bus_wdata[15:15];
            if (wen_inte0) reg_inte0_p4_level_low <= bus_wdata[16:16];
            if (wen_inte0) reg_inte0_p4_level_high <= bus_wdata[17:17];
            if (wen_inte0) reg_inte0_p4_edge_low <= bus_wdata[18:18];
            if (wen_inte0) reg_inte0_p4_edge_high <= bus_wdata[19:19];
            if (wen_inte0) reg_inte0_p5_level_low <= bus_wdata[20:20];
            if (wen_inte0) reg_inte0_p5_level_high <= bus_wdata[21:21];
            if (wen_inte0) reg_inte0_p5_edge_low <= bus_wdata[22:22];
            if (wen_inte0) reg_inte0_p5_edge_high <= bus_wdata[23:23];
            if (wen_inte0) reg_inte0_p6_level_low <= bus_wdata[24:24];
            if (wen_inte0) reg_inte0_p6_level_high <= bus_wdata[25:25];
            if (wen_inte0) reg_inte0_p6_edge_low <= bus_wdata[26:26];
            if (wen_inte0) reg_inte0_p6_edge_high <= bus_wdata[27:27];
            if (wen_inte0) reg_inte0_p7_level_low <= bus_wdata[28:28];
            if (wen_inte0) reg_inte0_p7_level_high <= bus_wdata[29:29];
            if (wen_inte0) reg_inte0_p7_edge_low <= bus_wdata[30:30];
            if (wen_inte0) reg_inte0_p7_edge_high <= bus_wdata[31:31];
            if (wen_inte1) reg_inte1_p8_level_low <= bus_wdata[0:0];
            if (wen_inte1) reg_inte1_p8_level_high <= bus_wdata[1:1];
            if (wen_inte1) reg_inte1_p8_edge_low <= bus_wdata[2:2];
            if (wen_inte1) reg_inte1_p8_edge_high <= bus_wdata[3:3];
            if (wen_inte1) reg_inte1_p9_level_low <= bus_wdata[4:4];
            if (wen_inte1) reg_inte1_p9_level_high <= bus_wdata[5:5];
            if (wen_inte1) reg_inte1_p9_edge_low <= bus_wdata[6:6];
            if (wen_inte1) reg_inte1_p9_edge_high <= bus_wdata[7:7];
            if (wen_inte1) reg_inte1_p10_level_low <= bus_wdata[8:8];
            if (wen_inte1) reg_inte1_p10_level_high <= bus_wdata[9:9];
            if (wen_inte1) reg_inte1_p10_edge_low <= bus_wdata[10:10];
            if (wen_inte1) reg_inte1_p10_edge_high <= bus_wdata[11:11];
            if (wen_inte1) reg_inte1_p11_level_low <= bus_wdata[12:12];
            if (wen_inte1) reg_inte1_p11_level_high <= bus_wdata[13:13];
            if (wen_inte1) reg_inte1_p11_edge_low <= bus_wdata[14:14];
            if (wen_inte1) reg_inte1_p11_edge_high <= bus_wdata[15:15];
            if (wen_inte1) reg_inte1_p12_level_low <= bus_wdata[16:16];
            if (wen_inte1) reg_inte1_p12_level_high <= bus_wdata[17:17];
            if (wen_inte1) reg_inte1_p12_edge_low <= bus_wdata[18:18];
            if (wen_inte1) reg_inte1_p12_edge_high <= bus_wdata[19:19];
            if (wen_inte1) reg_inte1_p13_level_low <= bus_wdata[20:20];
            if (wen_inte1) reg_inte1_p13_level_high <= bus_wdata[21:21];
            if (wen_inte1) reg_inte1_p13_edge_low <= bus_wdata[22:22];
            if (wen_inte1) reg_inte1_p13_edge_high <= bus_wdata[23:23];
            if (wen_inte1) reg_inte1_p14_level_low <= bus_wdata[24:24];
            if (wen_inte1) reg_inte1_p14_level_high <= bus_wdata[25:25];
            if (wen_inte1) reg_inte1_p14_edge_low <= bus_wdata[26:26];
            if (wen_inte1) reg_inte1_p14_edge_high <= bus_wdata[27:27];
            if (wen_inte2) reg_inte2_p19_level_low <= bus_wdata[12:12];
            if (wen_inte2) reg_inte2_p19_level_high <= bus_wdata[13:13];
            if (wen_inte2) reg_inte2_p19_edge_low <= bus_wdata[14:14];
            if (wen_inte2) reg_inte2_p19_edge_high <= bus_wdata[15:15];
            if (wen_inte2) reg_inte2_p20_level_low <= bus_wdata[16:16];
            if (wen_inte2) reg_inte2_p20_level_high <= bus_wdata[17:17];
            if (wen_inte2) reg_inte2_p20_edge_low <= bus_wdata[18:18];
            if (wen_inte2) reg_inte2_p20_edge_high <= bus_wdata[19:19];
            if (wen_inte2) reg_inte2_p21_level_low <= bus_wdata[20:20];
            if (wen_inte2) reg_inte2_p21_level_high <= bus_wdata[21:21];
            if (wen_inte2) reg_inte2_p21_edge_low <= bus_wdata[22:22];
            if (wen_inte2) reg_inte2_p21_edge_high <= bus_wdata[23:23];
            if (wen_inte2) reg_inte2_p22_level_low <= bus_wdata[24:24];
            if (wen_inte2) reg_inte2_p22_level_high <= bus_wdata[25:25];
            if (wen_inte2) reg_inte2_p22_edge_low <= bus_wdata[26:26];
            if (wen_inte2) reg_inte2_p22_edge_high <= bus_wdata[27:27];
            if (wen_inte2) reg_inte2_p23_level_low <= bus_wdata[28:28];
            if (wen_inte2) reg_inte2_p23_level_high <= bus_wdata[29:29];
            if (wen_inte2) reg_inte2_p23_edge_low <= bus_wdata[30:30];
            if (wen_inte2) reg_inte2_p23_edge_high <= bus_wdata[31:31];
            if (wen_inte3) reg_inte3_p24_level_low <= bus_wdata[0:0];
            if (wen_inte3) reg_inte3_p24_level_high <= bus_wdata[1:1];
            if (wen_inte3) reg_inte3_p24_edge_low <= bus_wdata[2:2];
            if (wen_inte3) reg_inte3_p24_edge_high <= bus_wdata[3:3];
            if (wen_inte3) reg_inte3_p25_level_low <= bus_wdata[4:4];
            if (wen_inte3) reg_inte3_p25_level_high <= bus_wdata[5:5];
            if (wen_inte3) reg_inte3_p25_edge_low <= bus_wdata[6:6];
            if (wen_inte3) reg_inte3_p25_edge_high <= bus_wdata[7:7];
            if (wen_inte3) reg_inte3_p26_level_low <= bus_wdata[8:8];
            if (wen_inte3) reg_inte3_p26_level_high <= bus_wdata[9:9];
            if (wen_inte3) reg_inte3_p26_edge_low <= bus_wdata[10:10];
            if (wen_inte3) reg_inte3_p26_edge_high <= bus_wdata[11:11];
            if (wen_inte3) reg_inte3_p27_level_low <= bus_wdata[12:12];
            if (wen_inte3) reg_inte3_p27_level_high <= bus_wdata[13:13];
            if (wen_inte3) reg_inte3_p27_edge_low <= bus_wdata[14:14];
            if (wen_inte3) reg_inte3_p27_edge_high <= bus_wdata[15:15];
            if (wen_inte3) reg_inte3_p28_level_low <= bus_wdata[16:16];
            if (wen_inte3) reg_inte3_p28_level_high <= bus_wdata[17:17];
            if (wen_inte3) reg_inte3_p28_edge_low <= bus_wdata[18:18];
            if (wen_inte3) reg_inte3_p28_edge_high <= bus_wdata[19:19];
            if (wen_inte3) reg_inte3_p29_level_low <= bus_wdata[20:20];
            if (wen_inte3) reg_inte3_p29_level_high <= bus_wdata[21:21];
            if (wen_inte3) reg_inte3_p29_edge_low <= bus_wdata[22:22];
            if (wen_inte3) reg_inte3_p29_edge_high <= bus_wdata[23:23];
            if (wen_inte3) reg_inte3_p30_level_low <= bus_wdata[24:24];
            if (wen_inte3) reg_inte3_p30_level_high <= bus_wdata[25:25];
            if (wen_inte3) reg_inte3_p30_edge_low <= bus_wdata[26:26];
            if (wen_inte3) reg_inte3_p30_edge_high <= bus_wdata[27:27];
            if (wen_inte3) reg_inte3_p31_level_low <= bus_wdata[28:28];
            if (wen_inte3) reg_inte3_p31_level_high <= bus_wdata[29:29];
            if (wen_inte3) reg_inte3_p31_edge_low <= bus_wdata[30:30];
            if (wen_inte3) reg_inte3_p31_edge_high <= bus_wdata[31:31];
            if (wen_inte4) reg_inte4_p32_level_low <= bus_wdata[0:0];
            if (wen_inte4) reg_inte4_p32_level_high <= bus_wdata[1:1];
            if (wen_inte4) reg_inte4_p32_edge_low <= bus_wdata[2:2];
            if (wen_inte4) reg_inte4_p32_edge_high <= bus_wdata[3:3];
            if (wen_inte4) reg_inte4_p33_level_low <= bus_wdata[4:4];
            if (wen_inte4) reg_inte4_p33_level_high <= bus_wdata[5:5];
            if (wen_inte4) reg_inte4_p33_edge_low <= bus_wdata[6:6];
            if (wen_inte4) reg_inte4_p33_edge_high <= bus_wdata[7:7];
            if (wen_inte4) reg_inte4_p34_level_low <= bus_wdata[8:8];
            if (wen_inte4) reg_inte4_p34_level_high <= bus_wdata[9:9];
            if (wen_inte4) reg_inte4_p34_edge_low <= bus_wdata[10:10];
            if (wen_inte4) reg_inte4_p34_edge_high <= bus_wdata[11:11];
            if (wen_inte4) reg_inte4_p35_level_low <= bus_wdata[12:12];
            if (wen_inte4) reg_inte4_p35_level_high <= bus_wdata[13:13];
            if (wen_inte4) reg_inte4_p35_edge_low <= bus_wdata[14:14];
            if (wen_inte4) reg_inte4_p35_edge_high <= bus_wdata[15:15];
            if (wen_inte5) reg_inte5_p43_level_low <= bus_wdata[12:12];
            if (wen_inte5) reg_inte5_p43_level_high <= bus_wdata[13:13];
            if (wen_inte5) reg_inte5_p43_edge_low <= bus_wdata[14:14];
            if (wen_inte5) reg_inte5_p43_edge_high <= bus_wdata[15:15];
            if (wen_out0_set) reg_out0_p0 <= reg_out0_p0 | bus_wdata[0:0];
            if (wen_out0_set) reg_out0_p1 <= reg_out0_p1 | bus_wdata[1:1];
            if (wen_out0_set) reg_out0_p2 <= reg_out0_p2 | bus_wdata[2:2];
            if (wen_out0_set) reg_out0_p3 <= reg_out0_p3 | bus_wdata[3:3];
            if (wen_out0_set) reg_out0_p4 <= reg_out0_p4 | bus_wdata[4:4];
            if (wen_out0_set) reg_out0_p5 <= reg_out0_p5 | bus_wdata[5:5];
            if (wen_out0_set) reg_out0_p6 <= reg_out0_p6 | bus_wdata[6:6];
            if (wen_out0_set) reg_out0_p7 <= reg_out0_p7 | bus_wdata[7:7];
            if (wen_out0_set) reg_out0_p8 <= reg_out0_p8 | bus_wdata[8:8];
            if (wen_out0_set) reg_out0_p9 <= reg_out0_p9 | bus_wdata[9:9];
            if (wen_out0_set) reg_out0_p10 <= reg_out0_p10 | bus_wdata[10:10];
            if (wen_out0_set) reg_out0_p11 <= reg_out0_p11 | bus_wdata[11:11];
            if (wen_out0_set) reg_out0_p12 <= reg_out0_p12 | bus_wdata[12:12];
            if (wen_out0_set) reg_out0_p13 <= reg_out0_p13 | bus_wdata[13:13];
            if (wen_out0_set) reg_out0_p14 <= reg_out0_p14 | bus_wdata[14:14];
            if (wen_out0_set) reg_out0_p19 <= reg_out0_p19 | bus_wdata[19:19];
            if (wen_out0_set) reg_out0_p20 <= reg_out0_p20 | bus_wdata[20:20];
            if (wen_out0_set) reg_out0_p21 <= reg_out0_p21 | bus_wdata[21:21];
            if (wen_out0_set) reg_out0_p22 <= reg_out0_p22 | bus_wdata[22:22];
            if (wen_out0_set) reg_out0_p23 <= reg_out0_p23 | bus_wdata[23:23];
            if (wen_out0_set) reg_out0_p24 <= reg_out0_p24 | bus_wdata[24:24];
            if (wen_out0_set) reg_out0_p25 <= reg_out0_p25 | bus_wdata[25:25];
            if (wen_out0_set) reg_out0_p26 <= reg_out0_p26 | bus_wdata[26:26];
            if (wen_out0_set) reg_out0_p27 <= reg_out0_p27 | bus_wdata[27:27];
            if (wen_out0_set) reg_out0_p28 <= reg_out0_p28 | bus_wdata[28:28];
            if (wen_out0_set) reg_out0_p29 <= reg_out0_p29 | bus_wdata[29:29];
            if (wen_out0_set) reg_out0_p30 <= reg_out0_p30 | bus_wdata[30:30];
            if (wen_out0_set) reg_out0_p31 <= reg_out0_p31 | bus_wdata[31:31];
            if (wen_out1_set) reg_out1_p32 <= reg_out1_p32 | bus_wdata[0:0];
            if (wen_out1_set) reg_out1_p33 <= reg_out1_p33 | bus_wdata[1:1];
            if (wen_out1_set) reg_out1_p34 <= reg_out1_p34 | bus_wdata[2:2];
            if (wen_out1_set) reg_out1_p35 <= reg_out1_p35 | bus_wdata[3:3];
            if (wen_out1_set) reg_out1_p43 <= reg_out1_p43 | bus_wdata[11:11];
            if (wen_out0_clr) reg_out0_p0 <= reg_out0_p0 & ~bus_wdata[0:0];
            if (wen_out0_clr) reg_out0_p1 <= reg_out0_p1 & ~bus_wdata[1:1];
            if (wen_out0_clr) reg_out0_p2 <= reg_out0_p2 & ~bus_wdata[2:2];
            if (wen_out0_clr) reg_out0_p3 <= reg_out0_p3 & ~bus_wdata[3:3];
            if (wen_out0_clr) reg_out0_p4 <= reg_out0_p4 & ~bus_wdata[4:4];
            if (wen_out0_clr) reg_out0_p5 <= reg_out0_p5 & ~bus_wdata[5:5];
            if (wen_out0_clr) reg_out0_p6 <= reg_out0_p6 & ~bus_wdata[6:6];
            if (wen_out0_clr) reg_out0_p7 <= reg_out0_p7 & ~bus_wdata[7:7];
            if (wen_out0_clr) reg_out0_p8 <= reg_out0_p8 & ~bus_wdata[8:8];
            if (wen_out0_clr) reg_out0_p9 <= reg_out0_p9 & ~bus_wdata[9:9];
            if (wen_out0_clr) reg_out0_p10 <= reg_out0_p10 & ~bus_wdata[10:10];
            if (wen_out0_clr) reg_out0_p11 <= reg_out0_p11 & ~bus_wdata[11:11];
            if (wen_out0_clr) reg_out0_p12 <= reg_out0_p12 & ~bus_wdata[12:12];
            if (wen_out0_clr) reg_out0_p13 <= reg_out0_p13 & ~bus_wdata[13:13];
            if (wen_out0_clr) reg_out0_p14 <= reg_out0_p14 & ~bus_wdata[14:14];
            if (wen_out0_clr) reg_out0_p19 <= reg_out0_p19 & ~bus_wdata[19:19];
            if (wen_out0_clr) reg_out0_p20 <= reg_out0_p20 & ~bus_wdata[20:20];
            if (wen_out0_clr) reg_out0_p21 <= reg_out0_p21 & ~bus_wdata[21:21];
            if (wen_out0_clr) reg_out0_p22 <= reg_out0_p22 & ~bus_wdata[22:22];
            if (wen_out0_clr) reg_out0_p23 <= reg_out0_p23 & ~bus_wdata[23:23];
            if (wen_out0_clr) reg_out0_p24 <= reg_out0_p24 & ~bus_wdata[24:24];
            if (wen_out0_clr) reg_out0_p25 <= reg_out0_p25 & ~bus_wdata[25:25];
            if (wen_out0_clr) reg_out0_p26 <= reg_out0_p26 & ~bus_wdata[26:26];
            if (wen_out0_clr) reg_out0_p27 <= reg_out0_p27 & ~bus_wdata[27:27];
            if (wen_out0_clr) reg_out0_p28 <= reg_out0_p28 & ~bus_wdata[28:28];
            if (wen_out0_clr) reg_out0_p29 <= reg_out0_p29 & ~bus_wdata[29:29];
            if (wen_out0_clr) reg_out0_p30 <= reg_out0_p30 & ~bus_wdata[30:30];
            if (wen_out0_clr) reg_out0_p31 <= reg_out0_p31 & ~bus_wdata[31:31];
            if (wen_out1_clr) reg_out1_p32 <= reg_out1_p32 & ~bus_wdata[0:0];
            if (wen_out1_clr) reg_out1_p33 <= reg_out1_p33 & ~bus_wdata[1:1];
            if (wen_out1_clr) reg_out1_p34 <= reg_out1_p34 & ~bus_wdata[2:2];
            if (wen_out1_clr) reg_out1_p35 <= reg_out1_p35 & ~bus_wdata[3:3];
            if (wen_out1_clr) reg_out1_p43 <= reg_out1_p43 & ~bus_wdata[11:11];
            if (wen_out0_xor) reg_out0_p0 <= reg_out0_p0 ^ bus_wdata[0:0];
            if (wen_out0_xor) reg_out0_p1 <= reg_out0_p1 ^ bus_wdata[1:1];
            if (wen_out0_xor) reg_out0_p2 <= reg_out0_p2 ^ bus_wdata[2:2];
            if (wen_out0_xor) reg_out0_p3 <= reg_out0_p3 ^ bus_wdata[3:3];
            if (wen_out0_xor) reg_out0_p4 <= reg_out0_p4 ^ bus_wdata[4:4];
            if (wen_out0_xor) reg_out0_p5 <= reg_out0_p5 ^ bus_wdata[5:5];
            if (wen_out0_xor) reg_out0_p6 <= reg_out0_p6 ^ bus_wdata[6:6];
            if (wen_out0_xor) reg_out0_p7 <= reg_out0_p7 ^ bus_wdata[7:7];
            if (wen_out0_xor) reg_out0_p8 <= reg_out0_p8 ^ bus_wdata[8:8];
            if (wen_out0_xor) reg_out0_p9 <= reg_out0_p9 ^ bus_wdata[9:9];
            if (wen_out0_xor) reg_out0_p10 <= reg_out0_p10 ^ bus_wdata[10:10];
            if (wen_out0_xor) reg_out0_p11 <= reg_out0_p11 ^ bus_wdata[11:11];
            if (wen_out0_xor) reg_out0_p12 <= reg_out0_p12 ^ bus_wdata[12:12];
            if (wen_out0_xor) reg_out0_p13 <= reg_out0_p13 ^ bus_wdata[13:13];
            if (wen_out0_xor) reg_out0_p14 <= reg_out0_p14 ^ bus_wdata[14:14];
            if (wen_out0_xor) reg_out0_p19 <= reg_out0_p19 ^ bus_wdata[19:19];
            if (wen_out0_xor) reg_out0_p20 <= reg_out0_p20 ^ bus_wdata[20:20];
            if (wen_out0_xor) reg_out0_p21 <= reg_out0_p21 ^ bus_wdata[21:21];
            if (wen_out0_xor) reg_out0_p22 <= reg_out0_p22 ^ bus_wdata[22:22];
            if (wen_out0_xor) reg_out0_p23 <= reg_out0_p23 ^ bus_wdata[23:23];
            if (wen_out0_xor) reg_out0_p24 <= reg_out0_p24 ^ bus_wdata[24:24];
            if (wen_out0_xor) reg_out0_p25 <= reg_out0_p25 ^ bus_wdata[25:25];
            if (wen_out0_xor) reg_out0_p26 <= reg_out0_p26 ^ bus_wdata[26:26];
            if (wen_out0_xor) reg_out0_p27 <= reg_out0_p27 ^ bus_wdata[27:27];
            if (wen_out0_xor) reg_out0_p28 <= reg_out0_p28 ^ bus_wdata[28:28];
            if (wen_out0_xor) reg_out0_p29 <= reg_out0_p29 ^ bus_wdata[29:29];
            if (wen_out0_xor) reg_out0_p30 <= reg_out0_p30 ^ bus_wdata[30:30];
            if (wen_out0_xor) reg_out0_p31 <= reg_out0_p31 ^ bus_wdata[31:31];
            if (wen_out1_xor) reg_out1_p32 <= reg_out1_p32 ^ bus_wdata[0:0];
            if (wen_out1_xor) reg_out1_p33 <= reg_out1_p33 ^ bus_wdata[1:1];
            if (wen_out1_xor) reg_out1_p34 <= reg_out1_p34 ^ bus_wdata[2:2];
            if (wen_out1_xor) reg_out1_p35 <= reg_out1_p35 ^ bus_wdata[3:3];
            if (wen_out1_xor) reg_out1_p43 <= reg_out1_p43 ^ bus_wdata[11:11];
            if (wen_oe0_set) reg_oe0_p0 <= reg_oe0_p0 | bus_wdata[0:0];
            if (wen_oe0_set) reg_oe0_p1 <= reg_oe0_p1 | bus_wdata[1:1];
            if (wen_oe0_set) reg_oe0_p2 <= reg_oe0_p2 | bus_wdata[2:2];
            if (wen_oe0_set) reg_oe0_p3 <= reg_oe0_p3 | bus_wdata[3:3];
            if (wen_oe0_set) reg_oe0_p4 <= reg_oe0_p4 | bus_wdata[4:4];
            if (wen_oe0_set) reg_oe0_p5 <= reg_oe0_p5 | bus_wdata[5:5];
            if (wen_oe0_set) reg_oe0_p6 <= reg_oe0_p6 | bus_wdata[6:6];
            if (wen_oe0_set) reg_oe0_p7 <= reg_oe0_p7 | bus_wdata[7:7];
            if (wen_oe0_set) reg_oe0_p8 <= reg_oe0_p8 | bus_wdata[8:8];
            if (wen_oe0_set) reg_oe0_p9 <= reg_oe0_p9 | bus_wdata[9:9];
            if (wen_oe0_set) reg_oe0_p10 <= reg_oe0_p10 | bus_wdata[10:10];
            if (wen_oe0_set) reg_oe0_p11 <= reg_oe0_p11 | bus_wdata[11:11];
            if (wen_oe0_set) reg_oe0_p12 <= reg_oe0_p12 | bus_wdata[12:12];
            if (wen_oe0_set) reg_oe0_p13 <= reg_oe0_p13 | bus_wdata[13:13];
            if (wen_oe0_set) reg_oe0_p14 <= reg_oe0_p14 | bus_wdata[14:14];
            if (wen_oe0_set) reg_oe0_p19 <= reg_oe0_p19 | bus_wdata[19:19];
            if (wen_oe0_set) reg_oe0_p20 <= reg_oe0_p20 | bus_wdata[20:20];
            if (wen_oe0_set) reg_oe0_p21 <= reg_oe0_p21 | bus_wdata[21:21];
            if (wen_oe0_set) reg_oe0_p22 <= reg_oe0_p22 | bus_wdata[22:22];
            if (wen_oe0_set) reg_oe0_p23 <= reg_oe0_p23 | bus_wdata[23:23];
            if (wen_oe0_set) reg_oe0_p24 <= reg_oe0_p24 | bus_wdata[24:24];
            if (wen_oe0_set) reg_oe0_p25 <= reg_oe0_p25 | bus_wdata[25:25];
            if (wen_oe0_set) reg_oe0_p26 <= reg_oe0_p26 | bus_wdata[26:26];
            if (wen_oe0_set) reg_oe0_p27 <= reg_oe0_p27 | bus_wdata[27:27];
            if (wen_oe0_set) reg_oe0_p28 <= reg_oe0_p28 | bus_wdata[28:28];
            if (wen_oe0_set) reg_oe0_p29 <= reg_oe0_p29 | bus_wdata[29:29];
            if (wen_oe0_set) reg_oe0_p30 <= reg_oe0_p30 | bus_wdata[30:30];
            if (wen_oe0_set) reg_oe0_p31 <= reg_oe0_p31 | bus_wdata[31:31];
            if (wen_oe1_set) reg_oe1_p32 <= reg_oe1_p32 | bus_wdata[0:0];
            if (wen_oe1_set) reg_oe1_p33 <= reg_oe1_p33 | bus_wdata[1:1];
            if (wen_oe1_set) reg_oe1_p34 <= reg_oe1_p34 | bus_wdata[2:2];
            if (wen_oe1_set) reg_oe1_p35 <= reg_oe1_p35 | bus_wdata[3:3];
            if (wen_oe1_set) reg_oe1_p43 <= reg_oe1_p43 | bus_wdata[11:11];
            if (wen_oe0_clr) reg_oe0_p0 <= reg_oe0_p0 & ~bus_wdata[0:0];
            if (wen_oe0_clr) reg_oe0_p1 <= reg_oe0_p1 & ~bus_wdata[1:1];
            if (wen_oe0_clr) reg_oe0_p2 <= reg_oe0_p2 & ~bus_wdata[2:2];
            if (wen_oe0_clr) reg_oe0_p3 <= reg_oe0_p3 & ~bus_wdata[3:3];
            if (wen_oe0_clr) reg_oe0_p4 <= reg_oe0_p4 & ~bus_wdata[4:4];
            if (wen_oe0_clr) reg_oe0_p5 <= reg_oe0_p5 & ~bus_wdata[5:5];
            if (wen_oe0_clr) reg_oe0_p6 <= reg_oe0_p6 & ~bus_wdata[6:6];
            if (wen_oe0_clr) reg_oe0_p7 <= reg_oe0_p7 & ~bus_wdata[7:7];
            if (wen_oe0_clr) reg_oe0_p8 <= reg_oe0_p8 & ~bus_wdata[8:8];
            if (wen_oe0_clr) reg_oe0_p9 <= reg_oe0_p9 & ~bus_wdata[9:9];
            if (wen_oe0_clr) reg_oe0_p10 <= reg_oe0_p10 & ~bus_wdata[10:10];
            if (wen_oe0_clr) reg_oe0_p11 <= reg_oe0_p11 & ~bus_wdata[11:11];
            if (wen_oe0_clr) reg_oe0_p12 <= reg_oe0_p12 & ~bus_wdata[12:12];
            if (wen_oe0_clr) reg_oe0_p13 <= reg_oe0_p13 & ~bus_wdata[13:13];
            if (wen_oe0_clr) reg_oe0_p14 <= reg_oe0_p14 & ~bus_wdata[14:14];
            if (wen_oe0_clr) reg_oe0_p19 <= reg_oe0_p19 & ~bus_wdata[19:19];
            if (wen_oe0_clr) reg_oe0_p20 <= reg_oe0_p20 & ~bus_wdata[20:20];
            if (wen_oe0_clr) reg_oe0_p21 <= reg_oe0_p21 & ~bus_wdata[21:21];
            if (wen_oe0_clr) reg_oe0_p22 <= reg_oe0_p22 & ~bus_wdata[22:22];
            if (wen_oe0_clr) reg_oe0_p23 <= reg_oe0_p23 & ~bus_wdata[23:23];
            if (wen_oe0_clr) reg_oe0_p24 <= reg_oe0_p24 & ~bus_wdata[24:24];
            if (wen_oe0_clr) reg_oe0_p25 <= reg_oe0_p25 & ~bus_wdata[25:25];
            if (wen_oe0_clr) reg_oe0_p26 <= reg_oe0_p26 & ~bus_wdata[26:26];
            if (wen_oe0_clr) reg_oe0_p27 <= reg_oe0_p27 & ~bus_wdata[27:27];
            if (wen_oe0_clr) reg_oe0_p28 <= reg_oe0_p28 & ~bus_wdata[28:28];
            if (wen_oe0_clr) reg_oe0_p29 <= reg_oe0_p29 & ~bus_wdata[29:29];
            if (wen_oe0_clr) reg_oe0_p30 <= reg_oe0_p30 & ~bus_wdata[30:30];
            if (wen_oe0_clr) reg_oe0_p31 <= reg_oe0_p31 & ~bus_wdata[31:31];
            if (wen_oe1_clr) reg_oe1_p32 <= reg_oe1_p32 & ~bus_wdata[0:0];
            if (wen_oe1_clr) reg_oe1_p33 <= reg_oe1_p33 & ~bus_wdata[1:1];
            if (wen_oe1_clr) reg_oe1_p34 <= reg_oe1_p34 & ~bus_wdata[2:2];
            if (wen_oe1_clr) reg_oe1_p35 <= reg_oe1_p35 & ~bus_wdata[3:3];
            if (wen_oe1_clr) reg_oe1_p43 <= reg_oe1_p43 & ~bus_wdata[11:11];
            if (wen_oe0_xor) reg_oe0_p0 <= reg_oe0_p0 ^ bus_wdata[0:0];
            if (wen_oe0_xor) reg_oe0_p1 <= reg_oe0_p1 ^ bus_wdata[1:1];
            if (wen_oe0_xor) reg_oe0_p2 <= reg_oe0_p2 ^ bus_wdata[2:2];
            if (wen_oe0_xor) reg_oe0_p3 <= reg_oe0_p3 ^ bus_wdata[3:3];
            if (wen_oe0_xor) reg_oe0_p4 <= reg_oe0_p4 ^ bus_wdata[4:4];
            if (wen_oe0_xor) reg_oe0_p5 <= reg_oe0_p5 ^ bus_wdata[5:5];
            if (wen_oe0_xor) reg_oe0_p6 <= reg_oe0_p6 ^ bus_wdata[6:6];
            if (wen_oe0_xor) reg_oe0_p7 <= reg_oe0_p7 ^ bus_wdata[7:7];
            if (wen_oe0_xor) reg_oe0_p8 <= reg_oe0_p8 ^ bus_wdata[8:8];
            if (wen_oe0_xor) reg_oe0_p9 <= reg_oe0_p9 ^ bus_wdata[9:9];
            if (wen_oe0_xor) reg_oe0_p10 <= reg_oe0_p10 ^ bus_wdata[10:10];
            if (wen_oe0_xor) reg_oe0_p11 <= reg_oe0_p11 ^ bus_wdata[11:11];
            if (wen_oe0_xor) reg_oe0_p12 <= reg_oe0_p12 ^ bus_wdata[12:12];
            if (wen_oe0_xor) reg_oe0_p13 <= reg_oe0_p13 ^ bus_wdata[13:13];
            if (wen_oe0_xor) reg_oe0_p14 <= reg_oe0_p14 ^ bus_wdata[14:14];
            if (wen_oe0_xor) reg_oe0_p19 <= reg_oe0_p19 ^ bus_wdata[19:19];
            if (wen_oe0_xor) reg_oe0_p20 <= reg_oe0_p20 ^ bus_wdata[20:20];
            if (wen_oe0_xor) reg_oe0_p21 <= reg_oe0_p21 ^ bus_wdata[21:21];
            if (wen_oe0_xor) reg_oe0_p22 <= reg_oe0_p22 ^ bus_wdata[22:22];
            if (wen_oe0_xor) reg_oe0_p23 <= reg_oe0_p23 ^ bus_wdata[23:23];
            if (wen_oe0_xor) reg_oe0_p24 <= reg_oe0_p24 ^ bus_wdata[24:24];
            if (wen_oe0_xor) reg_oe0_p25 <= reg_oe0_p25 ^ bus_wdata[25:25];
            if (wen_oe0_xor) reg_oe0_p26 <= reg_oe0_p26 ^ bus_wdata[26:26];
            if (wen_oe0_xor) reg_oe0_p27 <= reg_oe0_p27 ^ bus_wdata[27:27];
            if (wen_oe0_xor) reg_oe0_p28 <= reg_oe0_p28 ^ bus_wdata[28:28];
            if (wen_oe0_xor) reg_oe0_p29 <= reg_oe0_p29 ^ bus_wdata[29:29];
            if (wen_oe0_xor) reg_oe0_p30 <= reg_oe0_p30 ^ bus_wdata[30:30];
            if (wen_oe0_xor) reg_oe0_p31 <= reg_oe0_p31 ^ bus_wdata[31:31];
            if (wen_oe1_xor) reg_oe1_p32 <= reg_oe1_p32 ^ bus_wdata[0:0];
            if (wen_oe1_xor) reg_oe1_p33 <= reg_oe1_p33 ^ bus_wdata[1:1];
            if (wen_oe1_xor) reg_oe1_p34 <= reg_oe1_p34 ^ bus_wdata[2:2];
            if (wen_oe1_xor) reg_oe1_p35 <= reg_oe1_p35 ^ bus_wdata[3:3];
            if (wen_oe1_xor) reg_oe1_p43 <= reg_oe1_p43 ^ bus_wdata[11:11];
        end
    end

    // w1c fields: set by hardware, cleared by writing 1
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_intr0_p0_edge_low <= 1'b0;
            reg_intr0_p0_edge_high <= 1'b0;
            reg_intr0_p1_edge_low <= 1'b0;
            reg_intr0_p1_edge_high <= 1'b0;
            reg_intr0_p2_edge_low <= 1'b0;
            reg_intr0_p2_edge_high <= 1'b0;
            reg_intr0_p3_edge_low <= 1'b0;
            reg_intr0_p3_edge_high <= 1'b0;
            reg_intr0_p4_edge_low <= 1'b0;
            reg_intr0_p4_edge_high <= 1'b0;
            reg_intr0_p5_edge_low <= 1'b0;
            reg_intr0_p5_edge_high <= 1'b0;
            reg_intr0_p6_edge_low <= 1'b0;
            reg_intr0_p6_edge_high <= 1'b0;
            reg_intr0_p7_edge_low <= 1'b0;
            reg_intr0_p7_edge_high <= 1'b0;
            reg_intr1_p8_edge_low <= 1'b0;
            reg_intr1_p8_edge_high <= 1'b0;
            reg_intr1_p9_edge_low <= 1'b0;
            reg_intr1_p9_edge_high <= 1'b0;
            reg_intr1_p10_edge_low <= 1'b0;
            reg_intr1_p10_edge_high <= 1'b0;
            reg_intr1_p11_edge_low <= 1'b0;
            reg_intr1_p11_edge_high <= 1'b0;
            reg_intr1_p12_edge_low <= 1'b0;
            reg_intr1_p12_edge_high <= 1'b0;
            reg_intr1_p13_edge_low <= 1'b0;
            reg_intr1_p13_edge_high <= 1'b0;
            reg_intr1_p14_edge_low <= 1'b0;
            reg_intr1_p14_edge_high <= 1'b0;
            reg_intr2_p19_edge_low <= 1'b0;
            reg_intr2_p19_edge_high <= 1'b0;
            reg_intr2_p20_edge_low <= 1'b0;
            reg_intr2_p20_edge_high <= 1'b0;
            reg_intr2_p21_edge_low <= 1'b0;
            reg_intr2_p21_edge_high <= 1'b0;
            reg_intr2_p22_edge_low <= 1'b0;
            reg_intr2_p22_edge_high <= 1'b0;
            reg_intr2_p23_edge_low <= 1'b0;
            reg_intr2_p23_edge_high <= 1'b0;
            reg_intr3_p24_edge_low <= 1'b0;
            reg_intr3_p24_edge_high <= 1'b0;
            reg_intr3_p25_edge_low <= 1'b0;
            reg_intr3_p25_edge_high <= 1'b0;
            reg_intr3_p26_edge_low <= 1'b0;
            reg_intr3_p26_edge_high <= 1'b0;
            reg_intr3_p27_edge_low <= 1'b0;
            reg_intr3_p27_edge_high <= 1'b0;
            reg_intr3_p28_edge_low <= 1'b0;
            reg_intr3_p28_edge_high <= 1'b0;
            reg_intr3_p29_edge_low <= 1'b0;
            reg_intr3_p29_edge_high <= 1'b0;
            reg_intr3_p30_edge_low <= 1'b0;
            reg_intr3_p30_edge_high <= 1'b0;
            reg_intr3_p31_edge_low <= 1'b0;
            reg_intr3_p31_edge_high <= 1'b0;
            reg_intr4_p32_edge_low <= 1'b0;
            reg_intr4_p32_edge_high <= 1'b0;
            reg_intr4_p33_edge_low <= 1'b0;
            reg_intr4_p33_edge_high <= 1'b0;
            reg_intr4_p34_edge_low <= 1'b0;
            reg_intr4_p34_edge_high <= 1'b0;
            reg_intr4_p35_edge_low <= 1'b0;
            reg_intr4_p35_edge_high <= 1'b0;
            reg_intr5_p43_edge_low <= 1'b0;
            reg_intr5_p43_edge_high <= 1'b0;
        end else begin
            reg_intr0_p0_edge_low <= (reg_intr0_p0_edge_low & ~(wen_intr0 ? bus_wdata[2:2] : 1'h0)) | intr0_p0_edge_low_set;
            reg_intr0_p0_edge_high <= (reg_intr0_p0_edge_high & ~(wen_intr0 ? bus_wdata[3:3] : 1'h0)) | intr0_p0_edge_high_set;
            reg_intr0_p1_edge_low <= (reg_intr0_p1_edge_low & ~(wen_intr0 ? bus_wdata[6:6] : 1'h0)) | intr0_p1_edge_low_set;
            reg_intr0_p1_edge_high <= (reg_intr0_p1_edge_high & ~(wen_intr0 ? bus_wdata[7:7] : 1'h0)) | intr0_p1_edge_high_set;
            reg_intr0_p2_edge_low <= (reg_intr0_p2_edge_low & ~(wen_intr0 ? bus_wdata[10:10] : 1'h0)) | intr0_p2_edge_low_set;
            reg_intr0_p2_edge_high <= (reg_intr0_p2_edge_high & ~(wen_intr0 ? bus_wdata[11:11] : 1'h0)) | intr0_p2_edge_high_set;
            reg_intr0_p3_edge_low <= (reg_intr0_p3_edge_low & ~(wen_intr0 ? bus_wdata[14:14] : 1'h0)) | intr0_p3_edge_low_set;
            reg_intr0_p3_edge_high <= (reg_intr0_p3_edge_high & ~(wen_intr0 ? bus_wdata[15:15] : 1'h0)) | intr0_p3_edge_high_set;
            reg_intr0_p4_edge_low <= (reg_intr0_p4_edge_low & ~(wen_intr0 ? bus_wdata[18:18] : 1'h0)) | intr0_p4_edge_low_set;
            reg_intr0_p4_edge_high <= (reg_intr0_p4_edge_high & ~(wen_intr0 ? bus_wdata[19:19] : 1'h0)) | intr0_p4_edge_high_set;
            reg_intr0_p5_edge_low <= (reg_intr0_p5_edge_low & ~(wen_intr0 ? bus_wdata[22:22] : 1'h0)) | intr0_p5_edge_low_set;
            reg_intr0_p5_edge_high <= (reg_intr0_p5_edge_high & ~(wen_intr0 ? bus_wdata[23:23] : 1'h0)) | intr0_p5_edge_high_set;
            reg_intr0_p6_edge_low <= (reg_intr0_p6_edge_low & ~(wen_intr0 ? bus_wdata[26:26] : 1'h0)) | intr0_p6_edge_low_set;
            reg_intr0_p6_edge_high <= (reg_intr0_p6_edge_high & ~(wen_intr0 ? bus_wdata[27:27] : 1'h0)) | intr0_p6_edge_high_set;
            reg_intr0_p7_edge_low <= (reg_intr0_p7_edge_low & ~(wen_intr0 ? bus_wdata[30:30] : 1'h0)) | intr0_p7_edge_low_set;
            reg_intr0_p7_edge_high <= (reg_intr0_p7_edge_high & ~(wen_intr0 ? bus_wdata[31:31] : 1'h0)) | intr0_p7_edge_high_set;
            reg_intr1_p8_edge_low <= (reg_intr1_p8_edge_low & ~(wen_intr1 ? bus_wdata[2:2] : 1'h0)) | intr1_p8_edge_low_set;
            reg_intr1_p8_edge_high <= (reg_intr1_p8_edge_high & ~(wen_intr1 ? bus_wdata[3:3] : 1'h0)) | intr1_p8_edge_high_set;
            reg_intr1_p9_edge_low <= (reg_intr1_p9_edge_low & ~(wen_intr1 ? bus_wdata[6:6] : 1'h0)) | intr1_p9_edge_low_set;
            reg_intr1_p9_edge_high <= (reg_intr1_p9_edge_high & ~(wen_intr1 ? bus_wdata[7:7] : 1'h0)) | intr1_p9_edge_high_set;
            reg_intr1_p10_edge_low <= (reg_intr1_p10_edge_low & ~(wen_intr1 ? bus_wdata[10:10] : 1'h0)) | intr1_p10_edge_low_set;
            reg_intr1_p10_edge_high <= (reg_intr1_p10_edge_high & ~(wen_intr1 ? bus_wdata[11:11] : 1'h0)) | intr1_p10_edge_high_set;
            reg_intr1_p11_edge_low <= (reg_intr1_p11_edge_low & ~(wen_intr1 ? bus_wdata[14:14] : 1'h0)) | intr1_p11_edge_low_set;
            reg_intr1_p11_edge_high <= (reg_intr1_p11_edge_high & ~(wen_intr1 ? bus_wdata[15:15] : 1'h0)) | intr1_p11_edge_high_set;
            reg_intr1_p12_edge_low <= (reg_intr1_p12_edge_low & ~(wen_intr1 ? bus_wdata[18:18] : 1'h0)) | intr1_p12_edge_low_set;
            reg_intr1_p12_edge_high <= (reg_intr1_p12_edge_high & ~(wen_intr1 ? bus_wdata[19:19] : 1'h0)) | intr1_p12_edge_high_set;
            reg_intr1_p13_edge_low <= (reg_intr1_p13_edge_low & ~(wen_intr1 ? bus_wdata[22:22] : 1'h0)) | intr1_p13_edge_low_set;
            reg_intr1_p13_edge_high <= (reg_intr1_p13_edge_high & ~(wen_intr1 ? bus_wdata[23:23] : 1'h0)) | intr1_p13_edge_high_set;
            reg_intr1_p14_edge_low <= (reg_intr1_p14_edge_low & ~(wen_intr1 ? bus_wdata[26:26] : 1'h0)) | intr1_p14_edge_low_set;
            reg_intr1_p14_edge_high <= (reg_intr1_p14_edge_high & ~(wen_intr1 ? bus_wdata[27:27] : 1'h0)) | intr1_p14_edge_high_set;
            reg_intr2_p19_edge_low <= (reg_intr2_p19_edge_low & ~(wen_intr2 ? bus_wdata[14:14] : 1'h0)) | intr2_p19_edge_low_set;
            reg_intr2_p19_edge_high <= (reg_intr2_p19_edge_high & ~(wen_intr2 ? bus_wdata[15:15] : 1'h0)) | intr2_p19_edge_high_set;
            reg_intr2_p20_edge_low <= (reg_intr2_p20_edge_low & ~(wen_intr2 ? bus_wdata[18:18] : 1'h0)) | intr2_p20_edge_low_set;
            reg_intr2_p20_edge_high <= (reg_intr2_p20_edge_high & ~(wen_intr2 ? bus_wdata[19:19] : 1'h0)) | intr2_p20_edge_high_set;
            reg_intr2_p21_edge_low <= (reg_intr2_p21_edge_low & ~(wen_intr2 ? bus_wdata[22:22] : 1'h0)) | intr2_p21_edge_low_set;
            reg_intr2_p21_edge_high <= (reg_intr2_p21_edge_high & ~(wen_intr2 ? bus_wdata[23:23] : 1'h0)) | intr2_p21_edge_high_set;
            reg_intr2_p22_edge_low <= (reg_intr2_p22_edge_low & ~(wen_intr2 ? bus_wdata[26:26] : 1'h0)) | intr2_p22_edge_low_set;
            reg_intr2_p22_edge_high <= (reg_intr2_p22_edge_high & ~(wen_intr2 ? bus_wdata[27:27] : 1'h0)) | intr2_p22_edge_high_set;
            reg_intr2_p23_edge_low <= (reg_intr2_p23_edge_low & ~(wen_intr2 ? bus_wdata[30:30] : 1'h0)) | intr2_p23_edge_low_set;
            reg_intr2_p23_edge_high <= (reg_intr2_p23_edge_high & ~(wen_intr2 ? bus_wdata[31:31] : 1'h0)) | intr2_p23_edge_high_set;
            reg_intr3_p24_edge_low <= (reg_intr3_p24_edge_low & ~(wen_intr3 ? bus_wdata[2:2] : 1'h0)) | intr3_p24_edge_low_set;
            reg_intr3_p24_edge_high <= (reg_intr3_p24_edge_high & ~(wen_intr3 ? bus_wdata[3:3] : 1'h0)) | intr3_p24_edge_high_set;
            reg_intr3_p25_edge_low <= (reg_intr3_p25_edge_low & ~(wen_intr3 ? bus_wdata[6:6] : 1'h0)) | intr3_p25_edge_low_set;
            reg_intr3_p25_edge_high <= (reg_intr3_p25_edge_high & ~(wen_intr3 ? bus_wdata[7:7] : 1'h0)) | intr3_p25_edge_high_set;
            reg_intr3_p26_edge_low <= (reg_intr3_p26_edge_low & ~(wen_intr3 ? bus_wdata[10:10] : 1'h0)) | intr3_p26_edge_low_set;
            reg_intr3_p26_edge_high <= (reg_intr3_p26_edge_high & ~(wen_intr3 ? bus_wdata[11:11] : 1'h0)) | intr3_p26_edge_high_set;
            reg_intr3_p27_edge_low <= (reg_intr3_p27_edge_low & ~(wen_intr3 ? bus_wdata[14:14] : 1'h0)) | intr3_p27_edge_low_set;
            reg_intr3_p27_edge_high <= (reg_intr3_p27_edge_high & ~(wen_intr3 ? bus_wdata[15:15] : 1'h0)) | intr3_p27_edge_high_set;
            reg_intr3_p28_edge_low <= (reg_intr3_p28_edge_low & ~(wen_intr3 ? bus_wdata[18:18] : 1'h0)) | intr3_p28_edge_low_set;
            reg_intr3_p28_edge_high <= (reg_intr3_p28_edge_high & ~(wen_intr3 ? bus_wdata[19:19] : 1'h0)) | intr3_p28_edge_high_set;
            reg_intr3_p29_edge_low <= (reg_intr3_p29_edge_low & ~(wen_intr3 ? bus_wdata[22:22] : 1'h0)) | intr3_p29_edge_low_set;
            reg_intr3_p29_edge_high <= (reg_intr3_p29_edge_high & ~(wen_intr3 ? bus_wdata[23:23] : 1'h0)) | intr3_p29_edge_high_set;
            reg_intr3_p30_edge_low <= (reg_intr3_p30_edge_low & ~(wen_intr3 ? bus_wdata[26:26] : 1'h0)) | intr3_p30_edge_low_set;
            reg_intr3_p30_edge_high <= (reg_intr3_p30_edge_high & ~(wen_intr3 ? bus_wdata[27:27] : 1'h0)) | intr3_p30_edge_high_set;
            reg_intr3_p31_edge_low <= (reg_intr3_p31_edge_low & ~(wen_intr3 ? bus_wdata[30:30] : 1'h0)) | intr3_p31_edge_low_set;
            reg_intr3_p31_edge_high <= (reg_intr3_p31_edge_high & ~(wen_intr3 ? bus_wdata[31:31] : 1'h0)) | intr3_p31_edge_high_set;
            reg_intr4_p32_edge_low <= (reg_intr4_p32_edge_low & ~(wen_intr4 ? bus_wdata[2:2] : 1'h0)) | intr4_p32_edge_low_set;
            reg_intr4_p32_edge_high <= (reg_intr4_p32_edge_high & ~(wen_intr4 ? bus_wdata[3:3] : 1'h0)) | intr4_p32_edge_high_set;
            reg_intr4_p33_edge_low <= (reg_intr4_p33_edge_low & ~(wen_intr4 ? bus_wdata[6:6] : 1'h0)) | intr4_p33_edge_low_set;
            reg_intr4_p33_edge_high <= (reg_intr4_p33_edge_high & ~(wen_intr4 ? bus_wdata[7:7] : 1'h0)) | intr4_p33_edge_high_set;
            reg_intr4_p34_edge_low <= (reg_intr4_p34_edge_low & ~(wen_intr4 ? bus_wdata[10:10] : 1'h0)) | intr4_p34_edge_low_set;
            reg_intr4_p34_edge_high <= (reg_intr4_p34_edge_high & ~(wen_intr4 ? bus_wdata[11:11] : 1'h0)) | intr4_p34_edge_high_set;
            reg_intr4_p35_edge_low <= (reg_intr4_p35_edge_low & ~(wen_intr4 ? bus_wdata[14:14] : 1'h0)) | intr4_p35_edge_low_set;
            reg_intr4_p35_edge_high <= (reg_intr4_p35_edge_high & ~(wen_intr4 ? bus_wdata[15:15] : 1'h0)) | intr4_p35_edge_high_set;
            reg_intr5_p43_edge_low <= (reg_intr5_p43_edge_low & ~(wen_intr5 ? bus_wdata[14:14] : 1'h0)) | intr5_p43_edge_low_set;
            reg_intr5_p43_edge_high <= (reg_intr5_p43_edge_high & ~(wen_intr5 ? bus_wdata[15:15] : 1'h0)) | intr5_p43_edge_high_set;
        end
    end

    // Fields connected to their flops, the write data and the module ports
    assign ctrl0_funcsel = reg_ctrl0_funcsel;
    assign ctrl0_bias = reg_ctrl0_bias;
    assign ctrl0_drive = reg_ctrl0_drive;
    assign ctrl0_ie = reg_ctrl0_ie;
    assign ctrl0_slow = reg_ctrl0_slow;
    assign ctrl0_ttl = reg_ctrl0_ttl;
    assign ctrl0_inover = reg_ctrl0_inover;
    assign ctrl0_outover = reg_ctrl0_outover;
    assign ctrl0_oeover = reg_ctrl0_oeover;
    assign ctrl1_funcsel = reg_ctrl1_funcsel;
    assign ctrl1_bias = reg_ctrl1_bias;
    assign ctrl1_drive = reg_ctrl1_drive;
    assign ctrl1_ie = reg_ctrl1_ie;
    assign ctrl1_slow = reg_ctrl1_slow;
    assign ctrl1_ttl = reg_ctrl1_ttl;
    assign ctrl1_inover = reg_ctrl1_inover;
    assign ctrl1_outover = reg_ctrl1_outover;
    assign ctrl1_oeover = reg_ctrl1_oeover;
    assign ctrl2_funcsel = reg_ctrl2_funcsel;
    assign ctrl2_bias = reg_ctrl2_bias;
    assign ctrl2_drive = reg_ctrl2_drive;
    assign ctrl2_ie = reg_ctrl2_ie;
    assign ctrl2_slow = reg_ctrl2_slow;
    assign ctrl2_ttl = reg_ctrl2_ttl;
    assign ctrl2_inover = reg_ctrl2_inover;
    assign ctrl2_outover = reg_ctrl2_outover;
    assign ctrl2_oeover = reg_ctrl2_oeover;
    assign ctrl3_funcsel = reg_ctrl3_funcsel;
    assign ctrl3_bias = reg_ctrl3_bias;
    assign ctrl3_drive = reg_ctrl3_drive;
    assign ctrl3_ie = reg_ctrl3_ie;
    assign ctrl3_slow = reg_ctrl3_slow;
    assign ctrl3_ttl = reg_ctrl3_ttl;
    assign ctrl3_inover = reg_ctrl3_inover;
    assign ctrl3_outover = reg_ctrl3_outover;
    assign ctrl3_oeover = reg_ctrl3_oeover;
    assign ctrl4_funcsel = reg_ctrl4_funcsel;
    assign ctrl4_bias = reg_ctrl4_bias;
    assign ctrl4_drive = reg_ctrl4_drive;
    assign ctrl4_ie = reg_ctrl4_ie;
    assign ctrl4_slow = reg_ctrl4_slow;
    assign ctrl4_ttl = reg_ctrl4_ttl;
    assign ctrl4_inover = reg_ctrl4_inover;
    assign ctrl4_outover = reg_ctrl4_outover;
    assign ctrl4_oeover = reg_ctrl4_oeover;
    assign ctrl5_funcsel = reg_ctrl5_funcsel;
    assign ctrl5_bias = reg_ctrl5_bias;
    assign ctrl5_drive = reg_ctrl5_drive;
    assign ctrl5_ie = reg_ctrl5_ie;
    assign ctrl5_slow = reg_ctrl5_slow;
    assign ctrl5_ttl = reg_ctrl5_ttl;
    assign ctrl5_inover = reg_ctrl5_inover;
    assign ctrl5_outover = reg_ctrl5_outover;
    assign ctrl5_oeover = reg_ctrl5_oeover;
    assign ctrl6_funcsel = reg_ctrl6_funcsel;
    assign ctrl6_bias = reg_ctrl6_bias;
    assign ctrl6_drive = reg_ctrl6_drive;
    assign ctrl6_ie = reg_ctrl6_ie;
    assign ctrl6_slow = reg_ctrl6_slow;
    assign ctrl6_ttl = reg_ctrl6_ttl;
    assign ctrl6_inover = reg_ctrl6_inover;
    assign ctrl6_outover = reg_ctrl6_outover;
    assign ctrl6_oeover = reg_ctrl6_oeover;
    assign ctrl7_funcsel = reg_ctrl7_funcsel;
    assign ctrl7_bias = reg_ctrl7_bias;
    assign ctrl7_drive = reg_ctrl7_drive;
    assign ctrl7_ie = reg_ctrl7_ie;
    assign ctrl7_slow = reg_ctrl7_slow;
    assign ctrl7_ttl = reg_ctrl7_ttl;
    assign ctrl7_sync_bypass = reg_ctrl7_sync_bypass;
    assign ctrl7_inover = reg_ctrl7_inover;
    assign ctrl7_outover = reg_ctrl7_outover;
    assign ctrl7_oeover = reg_ctrl7_oeover;
    assign ctrl8_funcsel = reg_ctrl8_funcsel;
    assign ctrl8_bias = reg_ctrl8_bias;
    assign ctrl8_drive = reg_ctrl8_drive;
    assign ctrl8_ie = reg_ctrl8_ie;
    assign ctrl8_slow = reg_ctrl8_slow;
    assign ctrl8_ttl = reg_ctrl8_ttl;
    assign ctrl8_sync_bypass = reg_ctrl8_sync_bypass;
    assign ctrl8_inover = reg_ctrl8_inover;
    assign ctrl8_outover = reg_ctrl8_outover;
    assign ctrl8_oeover = reg_ctrl8_oeover;
    assign ctrl9_funcsel = reg_ctrl9_funcsel;
    assign ctrl9_bias = reg_ctrl9_bias;
    assign ctrl9_drive = reg_ctrl9_drive;
    assign ctrl9_ie = reg_ctrl9_ie;
    assign ctrl9_slow = reg_ctrl9_slow;
    assign ctrl9_ttl = reg_ctrl9_ttl;
    assign ctrl9_sync_bypass = reg_ctrl9_sync_bypass;
    assign ctrl9_inover = reg_ctrl9_inover;
    assign ctrl9_outover = reg_ctrl9_outover;
    assign ctrl9_oeover = reg_ctrl9_oeover;
    assign ctrl10_funcsel = reg_ctrl10_funcsel;
    assign ctrl10_bias = reg_ctrl10_bias;
    assign ctrl10_drive = reg_ctrl10_drive;
    assign ctrl10_ie = reg_ctrl10_ie;
    assign ctrl10_slow = reg_ctrl10_slow;
    assign ctrl10_ttl = reg_ctrl10_ttl;
    assign ctrl10_sync_bypass = reg_ctrl10_sync_bypass;
    assign ctrl10_inover = reg_ctrl10_inover;
    assign ctrl10_outover = reg_ctrl10_outover;
    assign ctrl10_oeover = reg_ctrl10_oeover;
    assign ctrl11_funcsel = reg_ctrl11_funcsel;
    assign ctrl11_bias = reg_ctrl11_bias;
    assign ctrl11_drive = reg_ctrl11_drive;
    assign ctrl11_ie = reg_ctrl11_ie;
    assign ctrl11_slow = reg_ctrl11_slow;
    assign ctrl11_ttl = reg_ctrl11_ttl;
    assign ctrl11_sync_bypass = reg_ctrl11_sync_bypass;
    assign ctrl11_inover = reg_ctrl11_inover;
    assign ctrl11_outover = reg_ctrl11_outover;
    assign ctrl11_oeover = reg_ctrl11_oeover;
    assign ctrl12_funcsel = reg_ctrl12_funcsel;
    assign ctrl12_bias = reg_ctrl12_bias;
    assign ctrl12_drive = reg_ctrl12_drive;
    assign ctrl12_ie = reg_ctrl12_ie;
    assign ctrl12_slow = reg_ctrl12_slow;
    assign ctrl12_ttl = reg_ctrl12_ttl;
    assign ctrl12_sync_bypass = reg_ctrl12_sync_bypass;
    assign ctrl12_inover = reg_ctrl12_inover;
    assign ctrl12_outover = reg_ctrl12_outover;
    assign ctrl12_oeover = reg_ctrl12_oeover;
    assign ctrl13_funcsel = reg_ctrl13_funcsel;
    assign ctrl13_bias = reg_ctrl13_bias;
    assign ctrl13_drive = reg_ctrl13_drive;
    assign ctrl13_ie = reg_ctrl13_ie;
    assign ctrl13_slow = reg_ctrl13_slow;
    assign ctrl13_ttl = reg_ctrl13_ttl;
    assign ctrl13_sync_bypass = reg_ctrl13_sync_bypass;
    assign ctrl13_inover = reg_ctrl13_inover;
    assign ctrl13_outover = reg_ctrl13_outover;
    assign ctrl13_oeover = reg_ctrl13_oeover;
    assign ctrl14_funcsel = reg_ctrl14_funcsel;
    assign ctrl14_bias = reg_ctrl14_bias;
    assign ctrl14_drive = reg_ctrl14_drive;
    assign ctrl14_ie = reg_ctrl14_ie;
    assign ctrl14_slow = reg_ctrl14_slow;
    assign ctrl14_ttl = reg_ctrl14_ttl;
    assign ctrl14_sync_bypass = reg_ctrl14_sync_bypass;
    assign ctrl14_inover = reg_ctrl14_inover;
    assign ctrl14_outover = reg_ctrl14_outover;
    assign ctrl14_oeover = reg_ctrl14_oeover;
    assign ctrl19_funcsel = reg_ctrl19_funcsel;
    assign ctrl19_bias = reg_ctrl19_bias;
    assign ctrl19_drive = reg_ctrl19_drive;
    assign ctrl19_ie = reg_ctrl19_ie;
    assign ctrl19_slow = reg_ctrl19_slow;
    assign ctrl19_ttl = reg_ctrl19_ttl;
    assign ctrl19_inover = reg_ctrl19_inover;
    assign ctrl19_outover = reg_ctrl19_outover;
    assign ctrl19_oeover = reg_ctrl19_oeover;
    assign ctrl20_funcsel = reg_ctrl20_funcsel;
    assign ctrl20_bias = reg_ctrl20_bias;
    assign ctrl20_drive = reg_ctrl20_drive;
    assign ctrl20_ie = reg_ctrl20_ie;
    assign ctrl20_slow = reg_ctrl20_slow;
    assign ctrl20_ttl = reg_ctrl20_ttl;
    assign ctrl20_inover = reg_ctrl20_inover;
    assign ctrl20_outover = reg_ctrl20_outover;
    assign ctrl20_oeover = reg_ctrl20_oeover;
    assign ctrl21_funcsel = reg_ctrl21_funcsel;
    assign ctrl21_bias = reg_ctrl21_bias;
    assign ctrl21_drive = reg_ctrl21_drive;
    assign ctrl21_ie = reg_ctrl21_ie;
    assign ctrl21_slow = reg_ctrl21_slow;
    assign ctrl21_ttl = reg_ctrl21_ttl;
    assign ctrl21_inover = reg_ctrl21_inover;
    assign ctrl21_outover = reg_ctrl21_outover;
    assign ctrl21_oeover = reg_ctrl21_oeover;
    assign ctrl22_funcsel = reg_ctrl22_funcsel;
    assign ctrl22_bias = reg_ctrl22_bias;
    assign ctrl22_drive = reg_ctrl22_drive;
    assign ctrl22_ie = reg_ctrl22_ie;
    assign ctrl22_slow = reg_ctrl22_slow;
    assign ctrl22_ttl = reg_ctrl22_ttl;
    assign ctrl22_inover = reg_ctrl22_inover;
    assign ctrl22_outover = reg_ctrl22_outover;
    assign ctrl22_oeover = reg_ctrl22_oeover;
    assign ctrl23_funcsel = reg_ctrl23_funcsel;
    assign ctrl23_bias = reg_ctrl23_bias;
    assign ctrl23_drive = reg_ctrl23_drive;
    assign ctrl23_ie = reg_ctrl23_ie;
    assign ctrl23_slow = reg_ctrl23_slow;
    assign ctrl23_ttl = reg_ctrl23_ttl;
    assign ctrl23_inover = reg_ctrl23_inover;
    assign ctrl23_outover = reg_ctrl23_outover;
    assign ctrl23_oeover = reg_ctrl23_oeover;
    assign ctrl24_funcsel = reg_ctrl24_funcsel;
    assign ctrl24_bias = reg_ctrl24_bias;
    assign ctrl24_drive = reg_ctrl24_drive;
    assign ctrl24_ie = reg_ctrl24_ie;
    assign ctrl24_slow = reg_ctrl24_slow;
    assign ctrl24_ttl = reg_ctrl24_ttl;
    assign ctrl24_inover = reg_ctrl24_inover;
    assign ctrl24_outover = reg_ctrl24_outover;
    assign ctrl24_oeover = reg_ctrl24_oeover;
    assign ctrl25_funcsel = reg_ctrl25_funcsel;
    assign ctrl25_bias = reg_ctrl25_bias;
    assign ctrl25_drive = reg_ctrl25_drive;
    assign ctrl25_ie = reg_ctrl25_ie;
    assign ctrl25_slow = reg_ctrl25_slow;
    assign ctrl25_ttl = reg_ctrl25_ttl;
    assign ctrl25_inover = reg_ctrl25_inover;
    assign ctrl25_outover = reg_ctrl25_outover;
    assign ctrl25_oeover = reg_ctrl25_oeover;
    assign ctrl26_funcsel = reg_ctrl26_funcsel;
    assign ctrl26_bias = reg_ctrl26_bias;
    assign ctrl26_drive = reg_ctrl26_drive;
    assign ctrl26_ie = reg_ctrl26_ie;
    assign ctrl26_slow = reg_ctrl26_slow;
    assign ctrl26_ttl = reg_ctrl26_ttl;
    assign ctrl26_inover = reg_ctrl26_inover;
    assign ctrl26_outover = reg_ctrl26_outover;
    assign ctrl26_oeover = reg_ctrl26_oeover;
    assign ctrl27_funcsel = reg_ctrl27_funcsel;
    assign ctrl27_bias = reg_ctrl27_bias;
    assign ctrl27_drive = reg_ctrl27_drive;
    assign ctrl27_ie = reg_ctrl27_ie;
    assign ctrl27_slow = reg_ctrl27_slow;
    assign ctrl27_ttl = reg_ctrl27_ttl;
    assign ctrl27_inover = reg_ctrl27_inover;
    assign ctrl27_outover = reg_ctrl27_outover;
    assign ctrl27_oeover = reg_ctrl27_oeover;
    assign ctrl28_funcsel = reg_ctrl28_funcsel;
    assign ctrl28_bias = reg_ctrl28_bias;
    assign ctrl28_drive = reg_ctrl28_drive;
    assign ctrl28_ie = reg_ctrl28_ie;
    assign ctrl28_slow = reg_ctrl28_slow;
    assign ctrl28_ttl = reg_ctrl28_ttl;
    assign ctrl28_inover = reg_ctrl28_inover;
    assign ctrl28_outover = reg_ctrl28_outover;
    assign ctrl28_oeover = reg_ctrl28_oeover;
    assign ctrl29_funcsel = reg_ctrl29_funcsel;
    assign ctrl29_bias = reg_ctrl29_bias;
    assign ctrl29_drive = reg_ctrl29_drive;
    assign ctrl29_ie = reg_ctrl29_ie;
    assign ctrl29_slow = reg_ctrl29_slow;
    assign ctrl29_ttl = reg_ctrl29_ttl;
    assign ctrl29_inover = reg_ctrl29_inover;
    assign ctrl29_outover = reg_ctrl29_outover;
    assign ctrl29_oeover = reg_ctrl29_oeover;
    assign ctrl30_funcsel = reg_ctrl30_funcsel;
    assign ctrl30_bias = reg_ctrl30_bias;
    assign ctrl30_drive = reg_ctrl30_drive;
    assign ctrl30_ie = reg_ctrl30_ie;
    assign ctrl30_slow = reg_ctrl30_slow;
    assign ctrl30_ttl = reg_ctrl30_ttl;
    assign ctrl30_inover = reg_ctrl30_inover;
    assign ctrl30_outover = reg_ctrl30_outover;
    assign ctrl30_oeover = reg_ctrl30_oeover;
    assign ctrl31_funcsel = reg_ctrl31_funcsel;
    assign ctrl31_bias = reg_ctrl31_bias;
    assign ctrl31_drive = reg_ctrl31_drive;
    assign ctrl31_ie = reg_ctrl31_ie;
    assign ctrl31_slow = reg_ctrl31_slow;
    assign ctrl31_ttl = reg_ctrl31_ttl;
    assign ctrl31_inover = reg_ctrl31_inover;
    assign ctrl31_outover = reg_ctrl31_outover;
    assign ctrl31_oeover = reg_ctrl31_oeover;
    assign ctrl32_funcsel = reg_ctrl32_funcsel;
    assign ctrl32_bias = reg_ctrl32_bias;
    assign ctrl32_drive = reg_ctrl32_drive;
    assign ctrl32_ie = reg_ctrl32_ie;
    assign ctrl32_slow = reg_ctrl32_slow;
    assign ctrl32_ttl = reg_ctrl32_ttl;
    assign ctrl32_inover = reg_ctrl32_inover;
    assign ctrl32_outover = reg_ctrl32_outover;
    assign ctrl32_oeover = reg_ctrl32_oeover;
    assign ctrl33_funcsel = reg_ctrl33_funcsel;
    assign ctrl33_bias = reg_ctrl33_bias;
    assign ctrl33_drive = reg_ctrl33_drive;
    assign ctrl33_ie = reg_ctrl33_ie;
    assign ctrl33_slow = reg_ctrl33_slow;
    assign ctrl33_ttl = reg_ctrl33_ttl;
    assign ctrl33_inover = reg_ctrl33_inover;
    assign ctrl33_outover = reg_ctrl33_outover;
    assign ctrl33_oeover = reg_ctrl33_oeover;
    assign ctrl34_funcsel = reg_ctrl34_funcsel;
    assign ctrl34_bias = reg_ctrl34_bias;
    assign ctrl34_drive = reg_ctrl34_drive;
    assign ctrl34_ie = reg_ctrl34_ie;
    assign ctrl34_slow = reg_ctrl34_slow;
    assign ctrl34_ttl = reg_ctrl34_ttl;
    assign ctrl34_inover = reg_ctrl34_inover;
    assign ctrl34_outover = reg_ctrl34_outover;
    assign ctrl34_oeover = reg_ctrl34_oeover;
    assign ctrl35_funcsel = reg_ctrl35_funcsel;
    assign ctrl35_bias = reg_ctrl35_bias;
    assign ctrl35_drive = reg_ctrl35_drive;
    assign ctrl35_ie = reg_ctrl35_ie;
    assign ctrl35_slow = reg_ctrl35_slow;
    assign ctrl35_ttl = reg_ctrl35_ttl;
    assign ctrl35_inover = reg_ctrl35_inover;
    assign ctrl35_outover = reg_ctrl35_outover;
    assign ctrl35_oeover = reg_ctrl35_oeover;
    assign ctrl43_funcsel = reg_ctrl43_funcsel;
    assign ctrl43_bias = reg_ctrl43_bias;
    assign ctrl43_drive = reg_ctrl43_drive;
    assign ctrl43_ie = reg_ctrl43_ie;
    assign ctrl43_slow = reg_ctrl43_slow;
    assign ctrl43_ttl = reg_ctrl43_ttl;
    assign ctrl43_inover = reg_ctrl43_inover;
    assign ctrl43_outover = reg_ctrl43_outover;
    assign ctrl43_oeover = reg_ctrl43_oeover;
    assign out0_p0 = reg_out0_p0;
    assign out0_p1 = reg_out0_p1;
    assign out0_p2 = reg_out0_p2;
    assign out0_p3 = reg_out0_p3;
    assign out0_p4 = reg_out0_p4;
    assign out0_p5 = reg_out0_p5;
    assign out0_p6 = reg_out0_p6;
    assign out0_p7 = reg_out0_p7;
    assign out0_p8 = reg_out0_p8;
    assign out0_p9 = reg_out0_p9;
    assign out0_p10 = reg_out0_p10;
    assign out0_p11 = reg_out0_p11;
    assign out0_p12 = reg_out0_p12;
    assign out0_p13 = reg_out0_p13;
    assign out0_p14 = reg_out0_p14;
    assign out0_p19 = reg_out0_p19;
    assign out0_p20 = reg_out0_p20;
    assign out0_p21 = reg_out0_p21;
    assign out0_p22 = reg_out0_p22;
    assign out0_p23 = reg_out0_p23;
    assign out0_p24 = reg_out0_p24;
    assign out0_p25 = reg_out0_p25;
    assign out0_p26 = reg_out0_p26;
    assign out0_p27 = reg_out0_p27;
    assign out0_p28 = reg_out0_p28;
    assign out0_p29 = reg_out0_p29;
    assign out0_p30 = reg_out0_p30;
    assign out0_p31 = reg_out0_p31;
    assign out1_p32 = reg_out1_p32;
    assign out1_p33 = reg_out1_p33;
    assign out1_p34 = reg_out1_p34;
    assign out1_p35 = reg_out1_p35;
    assign out1_p43 = reg_out1_p43;
    assign oe0_p0 = reg_oe0_p0;
    assign oe0_p1 = reg_oe0_p1;
    assign oe0_p2 = reg_oe0_p2;
    assign oe0_p3 = reg_oe0_p3;
    assign oe0_p4 = reg_oe0_p4;
    assign oe0_p5 = reg_oe0_p5;
    assign oe0_p6 = reg_oe0_p6;
    assign oe0_p7 = reg_oe0_p7;
    assign oe0_p8 = reg_oe0_p8;
    assign oe0_p9 = reg_oe0_p9;
    assign oe0_p10 = reg_oe0_p10;
    assign oe0_p11 = reg_oe0_p11;
    assign oe0_p12 = reg_oe0_p12;
    assign oe0_p13 = reg_oe0_p13;
    assign oe0_p14 = reg_oe0_p14;
    assign oe0_p19 = reg_oe0_p19;
    assign oe0_p20 = reg_oe0_p20;
    assign oe0_p21 = reg_oe0_p21;
    assign oe0_p22 = reg_oe0_p22;
    assign oe0_p23 = reg_oe0_p23;
    assign oe0_p24 = reg_oe0_p24;
    assign oe0_p25 = reg_oe0_p25;
    assign oe0_p26 = reg_oe0_p26;
    assign oe0_p27 = reg_oe0_p27;
    assign oe0_p28 = reg_oe0_p28;
    assign oe0_p29 = reg_oe0_p29;
    assign oe0_p30 = reg_oe0_p30;
    assign oe0_p31 = reg_oe0_p31;
    assign oe1_p32 = reg_oe1_p32;
    assign oe1_p33 = reg_oe1_p33;
    assign oe1_p34 = reg_oe1_p34;
    assign oe1_p35 = reg_oe1_p35;
    assign oe1_p43 = reg_oe1_p43;
    assign insel_uart0_rx_insel = reg_insel_uart0_rx_insel;
    assign insel_uart0_cts_insel = reg_insel_uart0_cts_insel;
    assign insel_spi0_miso_insel = reg_insel_spi0_miso_insel;
    assign insel_psml0_trip0_insel = reg_insel_psml0_trip0_insel;
    assign insel_psml1_trip0_insel = reg_insel_psml1_trip0_insel;
    assign insel_psml1_trip1_insel = reg_insel_psml1_trip1_insel;
    assign intr0_p0_edge_low = reg_intr0_p0_edge_low;
    assign intr0_p0_edge_high = reg_intr0_p0_edge_high;
    assign intr0_p1_edge_low = reg_intr0_p1_edge_low;
    assign intr0_p1_edge_high = reg_intr0_p1_edge_high;
    assign intr0_p2_edge_low = reg_intr0_p2_edge_low;
    assign intr0_p2_edge_high = reg_intr0_p2_edge_high;
    assign intr0_p3_edge_low = reg_intr0_p3_edge_low;
    assign intr0_p3_edge_high = reg_intr0_p3_edge_high;
    assign intr0_p4_edge_low = reg_intr0_p4_edge_low;
    assign intr0_p4_edge_high = reg_intr0_p4_edge_high;
    assign intr0_p5_edge_low = reg_intr0_p5_edge_low;
    assign intr0_p5_edge_high = reg_intr0_p5_edge_high;
    assign intr0_p6_edge_low = reg_intr0_p6_edge_low;
    assign intr0_p6_edge_high = reg_intr0_p6_edge_high;
    assign intr0_p7_edge_low = reg_intr0_p7_edge_low;
    assign intr0_p7_edge_high = reg_intr0_p7_edge_high;
    assign intr1_p8_edge_low = reg_intr1_p8_edge_low;
    assign intr1_p8_edge_high = reg_intr1_p8_edge_high;
    assign intr1_p9_edge_low = reg_intr1_p9_edge_low;
    assign intr1_p9_edge_high = reg_intr1_p9_edge_high;
    assign intr1_p10_edge_low = reg_intr1_p10_edge_low;
    assign intr1_p10_edge_high = reg_intr1_p10_edge_high;
    assign intr1_p11_edge_low = reg_intr1_p11_edge_low;
    assign intr1_p11_edge_high = reg_intr1_p11_edge_high;
    assign intr1_p12_edge_low = reg_intr1_p12_edge_low;
    assign intr1_p12_edge_high = reg_intr1_p12_edge_high;
    assign intr1_p13_edge_low = reg_intr1_p13_edge_low;
    assign intr1_p13_edge_high = reg_intr1_p13_edge_high;
    assign intr1_p14_edge_low = reg_intr1_p14_edge_low;
    assign intr1_p14_edge_high = reg_intr1_p14_edge_high;
    assign intr2_p19_edge_low = reg_intr2_p19_edge_low;
    assign intr2_p19_edge_high = reg_intr2_p19_edge_high;
    assign intr2_p20_edge_low = reg_intr2_p20_edge_low;
    assign intr2_p20_edge_high = reg_intr2_p20_edge_high;
    assign intr2_p21_edge_low = reg_intr2_p21_edge_low;
    assign intr2_p21_edge_high = reg_intr2_p21_edge_high;
    assign intr2_p22_edge_low = reg_intr2_p22_edge_low;
    assign intr2_p22_edge_high = reg_intr2_p22_edge_high;
    assign intr2_p23_edge_low = reg_intr2_p23_edge_low;
    assign intr2_p23_edge_high = reg_intr2_p23_edge_high;
    assign intr3_p24_edge_low = reg_intr3_p24_edge_low;
    assign intr3_p24_edge_high = reg_intr3_p24_edge_high;
    assign intr3_p25_edge_low = reg_intr3_p25_edge_low;
    assign intr3_p25_edge_high = reg_intr3_p25_edge_high;
    assign intr3_p26_edge_low = reg_intr3_p26_edge_low;
    assign intr3_p26_edge_high = reg_intr3_p26_edge_high;
    assign intr3_p27_edge_low = reg_intr3_p27_edge_low;
    assign intr3_p27_edge_high = reg_intr3_p27_edge_high;
    assign intr3_p28_edge_low = reg_intr3_p28_edge_low;
    assign intr3_p28_edge_high = reg_intr3_p28_edge_high;
    assign intr3_p29_edge_low = reg_intr3_p29_edge_low;
    assign intr3_p29_edge_high = reg_intr3_p29_edge_high;
    assign intr3_p30_edge_low = reg_intr3_p30_edge_low;
    assign intr3_p30_edge_high = reg_intr3_p30_edge_high;
    assign intr3_p31_edge_low = reg_intr3_p31_edge_low;
    assign intr3_p31_edge_high = reg_intr3_p31_edge_high;
    assign intr4_p32_edge_low = reg_intr4_p32_edge_low;
    assign intr4_p32_edge_high = reg_intr4_p32_edge_high;
    assign intr4_p33_edge_low = reg_intr4_p33_edge_low;
    assign intr4_p33_edge_high = reg_intr4_p33_edge_high;
    assign intr4_p34_edge_low = reg_intr4_p34_edge_low;
    assign intr4_p34_edge_high = reg_intr4_p34_edge_high;
    assign intr4_p35_edge_low = reg_intr4_p35_edge_low;
    assign intr4_p35_edge_high = reg_intr4_p35_edge_high;
    assign intr5_p43_edge_low = reg_intr5_p43_edge_low;
    assign intr5_p43_edge_high = reg_intr5_p43_edge_high;
    assign inte0_p0_level_low = reg_inte0_p0_level_low;
    assign inte0_p0_level_high = reg_inte0_p0_level_high;
    assign inte0_p0_edge_low = reg_inte0_p0_edge_low;
    assign inte0_p0_edge_high = reg_inte0_p0_edge_high;
    assign inte0_p1_level_low = reg_inte0_p1_level_low;
    assign inte0_p1_level_high = reg_inte0_p1_level_high;
    assign inte0_p1_edge_low = reg_inte0_p1_edge_low;
    assign inte0_p1_edge_high = reg_inte0_p1_edge_high;
    assign inte0_p2_level_low = reg_inte0_p2_level_low;
    assign inte0_p2_level_high = reg_inte0_p2_level_high;
    assign inte0_p2_edge_low = reg_inte0_p2_edge_low;
    assign inte0_p2_edge_high = reg_inte0_p2_edge_high;
    assign inte0_p3_level_low = reg_inte0_p3_level_low;
    assign inte0_p3_level_high = reg_inte0_p3_level_high;
    assign inte0_p3_edge_low = reg_inte0_p3_edge_low;
    assign inte0_p3_edge_high = reg_inte0_p3_edge_high;
    assign inte0_p4_level_low = reg_inte0_p4_level_low;
    assign inte0_p4_level_high = reg_inte0_p4_level_high;
    assign inte0_p4_edge_low = reg_inte0_p4_edge_low;
    assign inte0_p4_edge_high = reg_inte0_p4_edge_high;
    assign inte0_p5_level_low = reg_inte0_p5_level_low;
    assign inte0_p5_level_high = reg_inte0_p5_level_high;
    assign inte0_p5_edge_low = reg_inte0_p5_edge_low;
    assign inte0_p5_edge_high = reg_inte0_p5_edge_high;
    assign inte0_p6_level_low = reg_inte0_p6_level_low;
    assign inte0_p6_level_high = reg_inte0_p6_level_high;
    assign inte0_p6_edge_low = reg_inte0_p6_edge_low;
    assign inte0_p6_edge_high = reg_inte0_p6_edge_high;
    assign inte0_p7_level_low = reg_inte0_p7_level_low;
    assign inte0_p7_level_high = reg_inte0_p7_level_high;
    assign inte0_p7_edge_low = reg_inte0_p7_edge_low;
    assign inte0_p7_edge_high = reg_inte0_p7_edge_high;
    assign inte1_p8_level_low = reg_inte1_p8_level_low;
    assign inte1_p8_level_high = reg_inte1_p8_level_high;
    assign inte1_p8_edge_low = reg_inte1_p8_edge_low;
    assign inte1_p8_edge_high = reg_inte1_p8_edge_high;
    assign inte1_p9_level_low = reg_inte1_p9_level_low;
    assign inte1_p9_level_high = reg_inte1_p9_level_high;
    assign inte1_p9_edge_low = reg_inte1_p9_edge_low;
    assign inte1_p9_edge_high = reg_inte1_p9_edge_high;
    assign inte1_p10_level_low = reg_inte1_p10_level_low;
    assign inte1_p10_level_high = reg_inte1_p10_level_high;
    assign inte1_p10_edge_low = reg_inte1_p10_edge_low;
    assign inte1_p10_edge_high = reg_inte1_p10_edge_high;
    assign inte1_p11_level_low = reg_inte1_p11_level_low;
    assign inte1_p11_level_high = reg_inte1_p11_level_high;
    assign inte1_p11_edge_low = reg_inte1_p11_edge_low;
    assign inte1_p11_edge_high = reg_inte1_p11_edge_high;
    assign inte1_p12_level_low = reg_inte1_p12_level_low;
    assign inte1_p12_level_high = reg_inte1_p12_level_high;
    assign inte1_p12_edge_low = reg_inte1_p12_edge_low;
    assign inte1_p12_edge_high = reg_inte1_p12_edge_high;
    assign inte1_p13_level_low = reg_inte1_p13_level_low;
    assign inte1_p13_level_high = reg_inte1_p13_level_high;
    assign inte1_p13_edge_low = reg_inte1_p13_edge_low;
    assign inte1_p13_edge_high = reg_inte1_p13_edge_high;
    assign inte1_p14_level_low = reg_inte1_p14_level_low;
    assign inte1_p14_level_high = reg_inte1_p14_level_high;
    assign inte1_p14_edge_low = reg_inte1_p14_edge_low;
    assign inte1_p14_edge_high = reg_inte1_p14_edge_high;
    assign inte2_p19_level_low = reg_inte2_p19_level_low;
    assign inte2_p19_level_high = reg_inte2_p19_level_high;
    assign inte2_p19_edge_low = reg_inte2_p19_edge_low;
    assign inte2_p19_edge_high = reg_inte2_p19_edge_high;
    assign inte2_p20_level_low = reg_inte2_p20_level_low;
    assign inte2_p20_level_high = reg_inte2_p20_level_high;
    assign inte2_p20_edge_low = reg_inte2_p20_edge_low;
    assign inte2_p20_edge_high = reg_inte2_p20_edge_high;
    assign inte2_p21_level_low = reg_inte2_p21_level_low;
    assign inte2_p21_level_high = reg_inte2_p21_level_high;
    assign inte2_p21_edge_low = reg_inte2_p21_edge_low;
    assign inte2_p21_edge_high = reg_inte2_p21_edge_high;
    assign inte2_p22_level_low = reg_inte2_p22_level_low;
    assign inte2_p22_level_high = reg_inte2_p22_level_high;
    assign inte2_p22_edge_low = reg_inte2_p22_edge_low;
    assign inte2_p22_edge_high = reg_inte2_p22_edge_high;
    assign inte2_p23_level_low = reg_inte2_p23_level_low;
    assign inte2_p23_level_high = reg_inte2_p23_level_high;
    assign inte2_p23_edge_low = reg_inte2_p23_edge_low;
    assign inte2_p23_edge_high = reg_inte2_p23_edge_high;
    assign inte3_p24_level_low = reg_inte3_p24_level_low;
    assign inte3_p24_level_high = reg_inte3_p24_level_high;
    assign inte3_p24_edge_low = reg_inte3_p24_edge_low;
    assign inte3_p24_edge_high = reg_inte3_p24_edge_high;
    assign inte3_p25_level_low = reg_inte3_p25_level_low;
    assign inte3_p25_level_high = reg_inte3_p25_level_high;
    assign inte3_p25_edge_low = reg_inte3_p25_edge_low;
    assign inte3_p25_edge_high = reg_inte3_p25_edge_high;
    assign inte3_p26_level_low = reg_inte3_p26_level_low;
    assign inte3_p26_level_high = reg_inte3_p26_level_high;
    assign inte3_p26_edge_low = reg_inte3_p26_edge_low;
    assign inte3_p26_edge_high = reg_inte3_p26_edge_high;
    assign inte3_p27_level_low = reg_inte3_p27_level_low;
    assign inte3_p27_level_high = reg_inte3_p27_level_high;
    assign inte3_p27_edge_low = reg_inte3_p27_edge_low;
    assign inte3_p27_edge_high = reg_inte3_p27_edge_high;
    assign inte3_p28_level_low = reg_inte3_p28_level_low;
    assign inte3_p28_level_high = reg_inte3_p28_level_high;
    assign inte3_p28_edge_low = reg_inte3_p28_edge_low;
    assign inte3_p28_edge_high = reg_inte3_p28_edge_high;
    assign inte3_p29_level_low = reg_inte3_p29_level_low;
    assign inte3_p29_level_high = reg_inte3_p29_level_high;
    assign inte3_p29_edge_low = reg_inte3_p29_edge_low;
    assign inte3_p29_edge_high = reg_inte3_p29_edge_high;
    assign inte3_p30_level_low = reg_inte3_p30_level_low;
    assign inte3_p30_level_high = reg_inte3_p30_level_high;
    assign inte3_p30_edge_low = reg_inte3_p30_edge_low;
    assign inte3_p30_edge_high = reg_inte3_p30_edge_high;
    assign inte3_p31_level_low = reg_inte3_p31_level_low;
    assign inte3_p31_level_high = reg_inte3_p31_level_high;
    assign inte3_p31_edge_low = reg_inte3_p31_edge_low;
    assign inte3_p31_edge_high = reg_inte3_p31_edge_high;
    assign inte4_p32_level_low = reg_inte4_p32_level_low;
    assign inte4_p32_level_high = reg_inte4_p32_level_high;
    assign inte4_p32_edge_low = reg_inte4_p32_edge_low;
    assign inte4_p32_edge_high = reg_inte4_p32_edge_high;
    assign inte4_p33_level_low = reg_inte4_p33_level_low;
    assign inte4_p33_level_high = reg_inte4_p33_level_high;
    assign inte4_p33_edge_low = reg_inte4_p33_edge_low;
    assign inte4_p33_edge_high = reg_inte4_p33_edge_high;
    assign inte4_p34_level_low = reg_inte4_p34_level_low;
    assign inte4_p34_level_high = reg_inte4_p34_level_high;
    assign inte4_p34_edge_low = reg_inte4_p34_edge_low;
    assign inte4_p34_edge_high = reg_inte4_p34_edge_high;
    assign inte4_p35_level_low = reg_inte4_p35_level_low;
    assign inte4_p35_level_high = reg_inte4_p35_level_high;
    assign inte4_p35_edge_low = reg_inte4_p35_edge_low;
    assign inte4_p35_edge_high = reg_inte4_p35_edge_high;
    assign inte5_p43_level_low = reg_inte5_p43_level_low;
    assign inte5_p43_level_high = reg_inte5_p43_level_high;
    assign inte5_p43_edge_low = reg_inte5_p43_edge_low;
    assign inte5_p43_edge_high = reg_inte5_p43_edge_high;

    // Read mux: bus_rdata by register address
    always_comb begin
        bus_rdata = 32'h0;
        if (bus_rd) begin
            case (bus_addr)
                12'h000: begin
                    bus_rdata[2:0] = ctrl0_funcsel;
                    bus_rdata[9:8] = ctrl0_bias;
                    bus_rdata[11:10] = ctrl0_drive;
                    bus_rdata[12:12] = ctrl0_ie;
                    bus_rdata[13:13] = ctrl0_slow;
                    bus_rdata[14:14] = ctrl0_ttl;
                    bus_rdata[17:16] = ctrl0_inover;
                    bus_rdata[19:18] = ctrl0_outover;
                    bus_rdata[21:20] = ctrl0_oeover;
                end
                12'h004: begin
                    bus_rdata[2:0] = ctrl1_funcsel;
                    bus_rdata[9:8] = ctrl1_bias;
                    bus_rdata[11:10] = ctrl1_drive;
                    bus_rdata[12:12] = ctrl1_ie;
                    bus_rdata[13:13] = ctrl1_slow;
                    bus_rdata[14:14] = ctrl1_ttl;
                    bus_rdata[17:16] = ctrl1_inover;
                    bus_rdata[19:18] = ctrl1_outover;
                    bus_rdata[21:20] = ctrl1_oeover;
                end
                12'h008: begin
                    bus_rdata[2:0] = ctrl2_funcsel;
                    bus_rdata[9:8] = ctrl2_bias;
                    bus_rdata[11:10] = ctrl2_drive;
                    bus_rdata[12:12] = ctrl2_ie;
                    bus_rdata[13:13] = ctrl2_slow;
                    bus_rdata[14:14] = ctrl2_ttl;
                    bus_rdata[17:16] = ctrl2_inover;
                    bus_rdata[19:18] = ctrl2_outover;
                    bus_rdata[21:20] = ctrl2_oeover;
                end
                12'h00C: begin
                    bus_rdata[2:0] = ctrl3_funcsel;
                    bus_rdata[9:8] = ctrl3_bias;
                    bus_rdata[11:10] = ctrl3_drive;
                    bus_rdata[12:12] = ctrl3_ie;
                    bus_rdata[13:13] = ctrl3_slow;
                    bus_rdata[14:14] = ctrl3_ttl;
                    bus_rdata[17:16] = ctrl3_inover;
                    bus_rdata[19:18] = ctrl3_outover;
                    bus_rdata[21:20] = ctrl3_oeover;
                end
                12'h010: begin
                    bus_rdata[2:0] = ctrl4_funcsel;
                    bus_rdata[9:8] = ctrl4_bias;
                    bus_rdata[11:10] = ctrl4_drive;
                    bus_rdata[12:12] = ctrl4_ie;
                    bus_rdata[13:13] = ctrl4_slow;
                    bus_rdata[14:14] = ctrl4_ttl;
                    bus_rdata[17:16] = ctrl4_inover;
                    bus_rdata[19:18] = ctrl4_outover;
                    bus_rdata[21:20] = ctrl4_oeover;
                end
                12'h014: begin
                    bus_rdata[2:0] = ctrl5_funcsel;
                    bus_rdata[9:8] = ctrl5_bias;
                    bus_rdata[11:10] = ctrl5_drive;
                    bus_rdata[12:12] = ctrl5_ie;
                    bus_rdata[13:13] = ctrl5_slow;
                    bus_rdata[14:14] = ctrl5_ttl;
                    bus_rdata[17:16] = ctrl5_inover;
                    bus_rdata[19:18] = ctrl5_outover;
                    bus_rdata[21:20] = ctrl5_oeover;
                end
                12'h018: begin
                    bus_rdata[2:0] = ctrl6_funcsel;
                    bus_rdata[9:8] = ctrl6_bias;
                    bus_rdata[11:10] = ctrl6_drive;
                    bus_rdata[12:12] = ctrl6_ie;
                    bus_rdata[13:13] = ctrl6_slow;
                    bus_rdata[14:14] = ctrl6_ttl;
                    bus_rdata[17:16] = ctrl6_inover;
                    bus_rdata[19:18] = ctrl6_outover;
                    bus_rdata[21:20] = ctrl6_oeover;
                end
                12'h01C: begin
                    bus_rdata[2:0] = ctrl7_funcsel;
                    bus_rdata[9:8] = ctrl7_bias;
                    bus_rdata[11:10] = ctrl7_drive;
                    bus_rdata[12:12] = ctrl7_ie;
                    bus_rdata[13:13] = ctrl7_slow;
                    bus_rdata[14:14] = ctrl7_ttl;
                    bus_rdata[15:15] = ctrl7_sync_bypass;
                    bus_rdata[17:16] = ctrl7_inover;
                    bus_rdata[19:18] = ctrl7_outover;
                    bus_rdata[21:20] = ctrl7_oeover;
                end
                12'h020: begin
                    bus_rdata[2:0] = ctrl8_funcsel;
                    bus_rdata[9:8] = ctrl8_bias;
                    bus_rdata[11:10] = ctrl8_drive;
                    bus_rdata[12:12] = ctrl8_ie;
                    bus_rdata[13:13] = ctrl8_slow;
                    bus_rdata[14:14] = ctrl8_ttl;
                    bus_rdata[15:15] = ctrl8_sync_bypass;
                    bus_rdata[17:16] = ctrl8_inover;
                    bus_rdata[19:18] = ctrl8_outover;
                    bus_rdata[21:20] = ctrl8_oeover;
                end
                12'h024: begin
                    bus_rdata[2:0] = ctrl9_funcsel;
                    bus_rdata[9:8] = ctrl9_bias;
                    bus_rdata[11:10] = ctrl9_drive;
                    bus_rdata[12:12] = ctrl9_ie;
                    bus_rdata[13:13] = ctrl9_slow;
                    bus_rdata[14:14] = ctrl9_ttl;
                    bus_rdata[15:15] = ctrl9_sync_bypass;
                    bus_rdata[17:16] = ctrl9_inover;
                    bus_rdata[19:18] = ctrl9_outover;
                    bus_rdata[21:20] = ctrl9_oeover;
                end
                12'h028: begin
                    bus_rdata[2:0] = ctrl10_funcsel;
                    bus_rdata[9:8] = ctrl10_bias;
                    bus_rdata[11:10] = ctrl10_drive;
                    bus_rdata[12:12] = ctrl10_ie;
                    bus_rdata[13:13] = ctrl10_slow;
                    bus_rdata[14:14] = ctrl10_ttl;
                    bus_rdata[15:15] = ctrl10_sync_bypass;
                    bus_rdata[17:16] = ctrl10_inover;
                    bus_rdata[19:18] = ctrl10_outover;
                    bus_rdata[21:20] = ctrl10_oeover;
                end
                12'h02C: begin
                    bus_rdata[2:0] = ctrl11_funcsel;
                    bus_rdata[9:8] = ctrl11_bias;
                    bus_rdata[11:10] = ctrl11_drive;
                    bus_rdata[12:12] = ctrl11_ie;
                    bus_rdata[13:13] = ctrl11_slow;
                    bus_rdata[14:14] = ctrl11_ttl;
                    bus_rdata[15:15] = ctrl11_sync_bypass;
                    bus_rdata[17:16] = ctrl11_inover;
                    bus_rdata[19:18] = ctrl11_outover;
                    bus_rdata[21:20] = ctrl11_oeover;
                end
                12'h030: begin
                    bus_rdata[2:0] = ctrl12_funcsel;
                    bus_rdata[9:8] = ctrl12_bias;
                    bus_rdata[11:10] = ctrl12_drive;
                    bus_rdata[12:12] = ctrl12_ie;
                    bus_rdata[13:13] = ctrl12_slow;
                    bus_rdata[14:14] = ctrl12_ttl;
                    bus_rdata[15:15] = ctrl12_sync_bypass;
                    bus_rdata[17:16] = ctrl12_inover;
                    bus_rdata[19:18] = ctrl12_outover;
                    bus_rdata[21:20] = ctrl12_oeover;
                end
                12'h034: begin
                    bus_rdata[2:0] = ctrl13_funcsel;
                    bus_rdata[9:8] = ctrl13_bias;
                    bus_rdata[11:10] = ctrl13_drive;
                    bus_rdata[12:12] = ctrl13_ie;
                    bus_rdata[13:13] = ctrl13_slow;
                    bus_rdata[14:14] = ctrl13_ttl;
                    bus_rdata[15:15] = ctrl13_sync_bypass;
                    bus_rdata[17:16] = ctrl13_inover;
                    bus_rdata[19:18] = ctrl13_outover;
                    bus_rdata[21:20] = ctrl13_oeover;
                end
                12'h038: begin
                    bus_rdata[2:0] = ctrl14_funcsel;
                    bus_rdata[9:8] = ctrl14_bias;
                    bus_rdata[11:10] = ctrl14_drive;
                    bus_rdata[12:12] = ctrl14_ie;
                    bus_rdata[13:13] = ctrl14_slow;
                    bus_rdata[14:14] = ctrl14_ttl;
                    bus_rdata[15:15] = ctrl14_sync_bypass;
                    bus_rdata[17:16] = ctrl14_inover;
                    bus_rdata[19:18] = ctrl14_outover;
                    bus_rdata[21:20] = ctrl14_oeover;
                end
                12'h03C: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL15.FUNCSEL const
                    bus_rdata[9:8] = 2'h2;   // CTRL15.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL15.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL15.IE const
                    bus_rdata[13:13] = 1'b1;   // CTRL15.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL15.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL15.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL15.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL15.OEOVER const
                end
                12'h040: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL16.FUNCSEL const
                    bus_rdata[9:8] = 2'h2;   // CTRL16.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL16.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL16.IE const
                    bus_rdata[13:13] = 1'b0;   // CTRL16.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL16.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL16.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL16.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL16.OEOVER const
                end
                12'h044: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL17.FUNCSEL const
                    bus_rdata[9:8] = 2'h2;   // CTRL17.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL17.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL17.IE const
                    bus_rdata[13:13] = 1'b0;   // CTRL17.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL17.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL17.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL17.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL17.OEOVER const
                end
                12'h048: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL18.FUNCSEL const
                    bus_rdata[9:8] = 2'h2;   // CTRL18.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL18.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL18.IE const
                    bus_rdata[13:13] = 1'b0;   // CTRL18.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL18.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL18.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL18.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL18.OEOVER const
                end
                12'h04C: begin
                    bus_rdata[2:0] = ctrl19_funcsel;
                    bus_rdata[9:8] = ctrl19_bias;
                    bus_rdata[11:10] = ctrl19_drive;
                    bus_rdata[12:12] = ctrl19_ie;
                    bus_rdata[13:13] = ctrl19_slow;
                    bus_rdata[14:14] = ctrl19_ttl;
                    bus_rdata[17:16] = ctrl19_inover;
                    bus_rdata[19:18] = ctrl19_outover;
                    bus_rdata[21:20] = ctrl19_oeover;
                end
                12'h050: begin
                    bus_rdata[2:0] = ctrl20_funcsel;
                    bus_rdata[9:8] = ctrl20_bias;
                    bus_rdata[11:10] = ctrl20_drive;
                    bus_rdata[12:12] = ctrl20_ie;
                    bus_rdata[13:13] = ctrl20_slow;
                    bus_rdata[14:14] = ctrl20_ttl;
                    bus_rdata[17:16] = ctrl20_inover;
                    bus_rdata[19:18] = ctrl20_outover;
                    bus_rdata[21:20] = ctrl20_oeover;
                end
                12'h054: begin
                    bus_rdata[2:0] = ctrl21_funcsel;
                    bus_rdata[9:8] = ctrl21_bias;
                    bus_rdata[11:10] = ctrl21_drive;
                    bus_rdata[12:12] = ctrl21_ie;
                    bus_rdata[13:13] = ctrl21_slow;
                    bus_rdata[14:14] = ctrl21_ttl;
                    bus_rdata[17:16] = ctrl21_inover;
                    bus_rdata[19:18] = ctrl21_outover;
                    bus_rdata[21:20] = ctrl21_oeover;
                end
                12'h058: begin
                    bus_rdata[2:0] = ctrl22_funcsel;
                    bus_rdata[9:8] = ctrl22_bias;
                    bus_rdata[11:10] = ctrl22_drive;
                    bus_rdata[12:12] = ctrl22_ie;
                    bus_rdata[13:13] = ctrl22_slow;
                    bus_rdata[14:14] = ctrl22_ttl;
                    bus_rdata[17:16] = ctrl22_inover;
                    bus_rdata[19:18] = ctrl22_outover;
                    bus_rdata[21:20] = ctrl22_oeover;
                end
                12'h05C: begin
                    bus_rdata[2:0] = ctrl23_funcsel;
                    bus_rdata[9:8] = ctrl23_bias;
                    bus_rdata[11:10] = ctrl23_drive;
                    bus_rdata[12:12] = ctrl23_ie;
                    bus_rdata[13:13] = ctrl23_slow;
                    bus_rdata[14:14] = ctrl23_ttl;
                    bus_rdata[17:16] = ctrl23_inover;
                    bus_rdata[19:18] = ctrl23_outover;
                    bus_rdata[21:20] = ctrl23_oeover;
                end
                12'h060: begin
                    bus_rdata[2:0] = ctrl24_funcsel;
                    bus_rdata[9:8] = ctrl24_bias;
                    bus_rdata[11:10] = ctrl24_drive;
                    bus_rdata[12:12] = ctrl24_ie;
                    bus_rdata[13:13] = ctrl24_slow;
                    bus_rdata[14:14] = ctrl24_ttl;
                    bus_rdata[17:16] = ctrl24_inover;
                    bus_rdata[19:18] = ctrl24_outover;
                    bus_rdata[21:20] = ctrl24_oeover;
                end
                12'h064: begin
                    bus_rdata[2:0] = ctrl25_funcsel;
                    bus_rdata[9:8] = ctrl25_bias;
                    bus_rdata[11:10] = ctrl25_drive;
                    bus_rdata[12:12] = ctrl25_ie;
                    bus_rdata[13:13] = ctrl25_slow;
                    bus_rdata[14:14] = ctrl25_ttl;
                    bus_rdata[17:16] = ctrl25_inover;
                    bus_rdata[19:18] = ctrl25_outover;
                    bus_rdata[21:20] = ctrl25_oeover;
                end
                12'h068: begin
                    bus_rdata[2:0] = ctrl26_funcsel;
                    bus_rdata[9:8] = ctrl26_bias;
                    bus_rdata[11:10] = ctrl26_drive;
                    bus_rdata[12:12] = ctrl26_ie;
                    bus_rdata[13:13] = ctrl26_slow;
                    bus_rdata[14:14] = ctrl26_ttl;
                    bus_rdata[17:16] = ctrl26_inover;
                    bus_rdata[19:18] = ctrl26_outover;
                    bus_rdata[21:20] = ctrl26_oeover;
                end
                12'h06C: begin
                    bus_rdata[2:0] = ctrl27_funcsel;
                    bus_rdata[9:8] = ctrl27_bias;
                    bus_rdata[11:10] = ctrl27_drive;
                    bus_rdata[12:12] = ctrl27_ie;
                    bus_rdata[13:13] = ctrl27_slow;
                    bus_rdata[14:14] = ctrl27_ttl;
                    bus_rdata[17:16] = ctrl27_inover;
                    bus_rdata[19:18] = ctrl27_outover;
                    bus_rdata[21:20] = ctrl27_oeover;
                end
                12'h070: begin
                    bus_rdata[2:0] = ctrl28_funcsel;
                    bus_rdata[9:8] = ctrl28_bias;
                    bus_rdata[11:10] = ctrl28_drive;
                    bus_rdata[12:12] = ctrl28_ie;
                    bus_rdata[13:13] = ctrl28_slow;
                    bus_rdata[14:14] = ctrl28_ttl;
                    bus_rdata[17:16] = ctrl28_inover;
                    bus_rdata[19:18] = ctrl28_outover;
                    bus_rdata[21:20] = ctrl28_oeover;
                end
                12'h074: begin
                    bus_rdata[2:0] = ctrl29_funcsel;
                    bus_rdata[9:8] = ctrl29_bias;
                    bus_rdata[11:10] = ctrl29_drive;
                    bus_rdata[12:12] = ctrl29_ie;
                    bus_rdata[13:13] = ctrl29_slow;
                    bus_rdata[14:14] = ctrl29_ttl;
                    bus_rdata[17:16] = ctrl29_inover;
                    bus_rdata[19:18] = ctrl29_outover;
                    bus_rdata[21:20] = ctrl29_oeover;
                end
                12'h078: begin
                    bus_rdata[2:0] = ctrl30_funcsel;
                    bus_rdata[9:8] = ctrl30_bias;
                    bus_rdata[11:10] = ctrl30_drive;
                    bus_rdata[12:12] = ctrl30_ie;
                    bus_rdata[13:13] = ctrl30_slow;
                    bus_rdata[14:14] = ctrl30_ttl;
                    bus_rdata[17:16] = ctrl30_inover;
                    bus_rdata[19:18] = ctrl30_outover;
                    bus_rdata[21:20] = ctrl30_oeover;
                end
                12'h07C: begin
                    bus_rdata[2:0] = ctrl31_funcsel;
                    bus_rdata[9:8] = ctrl31_bias;
                    bus_rdata[11:10] = ctrl31_drive;
                    bus_rdata[12:12] = ctrl31_ie;
                    bus_rdata[13:13] = ctrl31_slow;
                    bus_rdata[14:14] = ctrl31_ttl;
                    bus_rdata[17:16] = ctrl31_inover;
                    bus_rdata[19:18] = ctrl31_outover;
                    bus_rdata[21:20] = ctrl31_oeover;
                end
                12'h080: begin
                    bus_rdata[2:0] = ctrl32_funcsel;
                    bus_rdata[9:8] = ctrl32_bias;
                    bus_rdata[11:10] = ctrl32_drive;
                    bus_rdata[12:12] = ctrl32_ie;
                    bus_rdata[13:13] = ctrl32_slow;
                    bus_rdata[14:14] = ctrl32_ttl;
                    bus_rdata[17:16] = ctrl32_inover;
                    bus_rdata[19:18] = ctrl32_outover;
                    bus_rdata[21:20] = ctrl32_oeover;
                end
                12'h084: begin
                    bus_rdata[2:0] = ctrl33_funcsel;
                    bus_rdata[9:8] = ctrl33_bias;
                    bus_rdata[11:10] = ctrl33_drive;
                    bus_rdata[12:12] = ctrl33_ie;
                    bus_rdata[13:13] = ctrl33_slow;
                    bus_rdata[14:14] = ctrl33_ttl;
                    bus_rdata[17:16] = ctrl33_inover;
                    bus_rdata[19:18] = ctrl33_outover;
                    bus_rdata[21:20] = ctrl33_oeover;
                end
                12'h088: begin
                    bus_rdata[2:0] = ctrl34_funcsel;
                    bus_rdata[9:8] = ctrl34_bias;
                    bus_rdata[11:10] = ctrl34_drive;
                    bus_rdata[12:12] = ctrl34_ie;
                    bus_rdata[13:13] = ctrl34_slow;
                    bus_rdata[14:14] = ctrl34_ttl;
                    bus_rdata[17:16] = ctrl34_inover;
                    bus_rdata[19:18] = ctrl34_outover;
                    bus_rdata[21:20] = ctrl34_oeover;
                end
                12'h08C: begin
                    bus_rdata[2:0] = ctrl35_funcsel;
                    bus_rdata[9:8] = ctrl35_bias;
                    bus_rdata[11:10] = ctrl35_drive;
                    bus_rdata[12:12] = ctrl35_ie;
                    bus_rdata[13:13] = ctrl35_slow;
                    bus_rdata[14:14] = ctrl35_ttl;
                    bus_rdata[17:16] = ctrl35_inover;
                    bus_rdata[19:18] = ctrl35_outover;
                    bus_rdata[21:20] = ctrl35_oeover;
                end
                12'h090: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL36.FUNCSEL const
                    bus_rdata[9:8] = 2'h1;   // CTRL36.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL36.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL36.IE const
                    bus_rdata[13:13] = 1'b0;   // CTRL36.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL36.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL36.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL36.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL36.OEOVER const
                end
                12'h094: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL37.FUNCSEL const
                    bus_rdata[9:8] = 2'h1;   // CTRL37.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL37.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL37.IE const
                    bus_rdata[13:13] = 1'b0;   // CTRL37.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL37.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL37.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL37.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL37.OEOVER const
                end
                12'h098: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL38.FUNCSEL const
                    bus_rdata[9:8] = 2'h2;   // CTRL38.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL38.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL38.IE const
                    bus_rdata[13:13] = 1'b1;   // CTRL38.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL38.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL38.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL38.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL38.OEOVER const
                end
                12'h09C: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL39.FUNCSEL const
                    bus_rdata[9:8] = 2'h2;   // CTRL39.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL39.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL39.IE const
                    bus_rdata[13:13] = 1'b0;   // CTRL39.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL39.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL39.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL39.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL39.OEOVER const
                end
                12'h0A0: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL40.FUNCSEL const
                    bus_rdata[9:8] = 2'h2;   // CTRL40.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL40.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL40.IE const
                    bus_rdata[13:13] = 1'b0;   // CTRL40.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL40.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL40.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL40.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL40.OEOVER const
                end
                12'h0A4: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL41.FUNCSEL const
                    bus_rdata[9:8] = 2'h2;   // CTRL41.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL41.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL41.IE const
                    bus_rdata[13:13] = 1'b0;   // CTRL41.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL41.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL41.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL41.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL41.OEOVER const
                end
                12'h0A8: begin
                    bus_rdata[2:0] = 3'h0;   // CTRL42.FUNCSEL const
                    bus_rdata[9:8] = 2'h2;   // CTRL42.BIAS const
                    bus_rdata[11:10] = 2'h0;   // CTRL42.DRIVE const
                    bus_rdata[12:12] = 1'b1;   // CTRL42.IE const
                    bus_rdata[13:13] = 1'b0;   // CTRL42.SLOW const
                    bus_rdata[14:14] = 1'b0;   // CTRL42.TTL const
                    bus_rdata[17:16] = 2'h0;   // CTRL42.INOVER const
                    bus_rdata[19:18] = 2'h0;   // CTRL42.OUTOVER const
                    bus_rdata[21:20] = 2'h0;   // CTRL42.OEOVER const
                end
                12'h0AC: begin
                    bus_rdata[2:0] = ctrl43_funcsel;
                    bus_rdata[9:8] = ctrl43_bias;
                    bus_rdata[11:10] = ctrl43_drive;
                    bus_rdata[12:12] = ctrl43_ie;
                    bus_rdata[13:13] = ctrl43_slow;
                    bus_rdata[14:14] = ctrl43_ttl;
                    bus_rdata[17:16] = ctrl43_inover;
                    bus_rdata[19:18] = ctrl43_outover;
                    bus_rdata[21:20] = ctrl43_oeover;
                end
                12'h100: begin
                    bus_rdata[0:0] = out0_p0;
                    bus_rdata[1:1] = out0_p1;
                    bus_rdata[2:2] = out0_p2;
                    bus_rdata[3:3] = out0_p3;
                    bus_rdata[4:4] = out0_p4;
                    bus_rdata[5:5] = out0_p5;
                    bus_rdata[6:6] = out0_p6;
                    bus_rdata[7:7] = out0_p7;
                    bus_rdata[8:8] = out0_p8;
                    bus_rdata[9:9] = out0_p9;
                    bus_rdata[10:10] = out0_p10;
                    bus_rdata[11:11] = out0_p11;
                    bus_rdata[12:12] = out0_p12;
                    bus_rdata[13:13] = out0_p13;
                    bus_rdata[14:14] = out0_p14;
                    bus_rdata[15:15] = 1'b0;   // OUT0.P15 const
                    bus_rdata[16:16] = 1'b0;   // OUT0.P16 const
                    bus_rdata[17:17] = 1'b0;   // OUT0.P17 const
                    bus_rdata[18:18] = 1'b0;   // OUT0.P18 const
                    bus_rdata[19:19] = out0_p19;
                    bus_rdata[20:20] = out0_p20;
                    bus_rdata[21:21] = out0_p21;
                    bus_rdata[22:22] = out0_p22;
                    bus_rdata[23:23] = out0_p23;
                    bus_rdata[24:24] = out0_p24;
                    bus_rdata[25:25] = out0_p25;
                    bus_rdata[26:26] = out0_p26;
                    bus_rdata[27:27] = out0_p27;
                    bus_rdata[28:28] = out0_p28;
                    bus_rdata[29:29] = out0_p29;
                    bus_rdata[30:30] = out0_p30;
                    bus_rdata[31:31] = out0_p31;
                end
                12'h104: begin
                    bus_rdata[0:0] = out1_p32;
                    bus_rdata[1:1] = out1_p33;
                    bus_rdata[2:2] = out1_p34;
                    bus_rdata[3:3] = out1_p35;
                    bus_rdata[4:4] = 1'b0;   // OUT1.P36 const
                    bus_rdata[5:5] = 1'b0;   // OUT1.P37 const
                    bus_rdata[6:6] = 1'b0;   // OUT1.P38 const
                    bus_rdata[7:7] = 1'b0;   // OUT1.P39 const
                    bus_rdata[8:8] = 1'b0;   // OUT1.P40 const
                    bus_rdata[9:9] = 1'b0;   // OUT1.P41 const
                    bus_rdata[10:10] = 1'b0;   // OUT1.P42 const
                    bus_rdata[11:11] = out1_p43;
                end
                12'h108: begin
                    bus_rdata[0:0] = out0_p0;
                    bus_rdata[1:1] = out0_p1;
                    bus_rdata[2:2] = out0_p2;
                    bus_rdata[3:3] = out0_p3;
                    bus_rdata[4:4] = out0_p4;
                    bus_rdata[5:5] = out0_p5;
                    bus_rdata[6:6] = out0_p6;
                    bus_rdata[7:7] = out0_p7;
                    bus_rdata[8:8] = out0_p8;
                    bus_rdata[9:9] = out0_p9;
                    bus_rdata[10:10] = out0_p10;
                    bus_rdata[11:11] = out0_p11;
                    bus_rdata[12:12] = out0_p12;
                    bus_rdata[13:13] = out0_p13;
                    bus_rdata[14:14] = out0_p14;
                    bus_rdata[15:15] = 1'b0;   // OUT0.P15 const
                    bus_rdata[16:16] = 1'b0;   // OUT0.P16 const
                    bus_rdata[17:17] = 1'b0;   // OUT0.P17 const
                    bus_rdata[18:18] = 1'b0;   // OUT0.P18 const
                    bus_rdata[19:19] = out0_p19;
                    bus_rdata[20:20] = out0_p20;
                    bus_rdata[21:21] = out0_p21;
                    bus_rdata[22:22] = out0_p22;
                    bus_rdata[23:23] = out0_p23;
                    bus_rdata[24:24] = out0_p24;
                    bus_rdata[25:25] = out0_p25;
                    bus_rdata[26:26] = out0_p26;
                    bus_rdata[27:27] = out0_p27;
                    bus_rdata[28:28] = out0_p28;
                    bus_rdata[29:29] = out0_p29;
                    bus_rdata[30:30] = out0_p30;
                    bus_rdata[31:31] = out0_p31;
                end
                12'h10C: begin
                    bus_rdata[0:0] = out1_p32;
                    bus_rdata[1:1] = out1_p33;
                    bus_rdata[2:2] = out1_p34;
                    bus_rdata[3:3] = out1_p35;
                    bus_rdata[4:4] = 1'b0;   // OUT1.P36 const
                    bus_rdata[5:5] = 1'b0;   // OUT1.P37 const
                    bus_rdata[6:6] = 1'b0;   // OUT1.P38 const
                    bus_rdata[7:7] = 1'b0;   // OUT1.P39 const
                    bus_rdata[8:8] = 1'b0;   // OUT1.P40 const
                    bus_rdata[9:9] = 1'b0;   // OUT1.P41 const
                    bus_rdata[10:10] = 1'b0;   // OUT1.P42 const
                    bus_rdata[11:11] = out1_p43;
                end
                12'h110: begin
                    bus_rdata[0:0] = out0_p0;
                    bus_rdata[1:1] = out0_p1;
                    bus_rdata[2:2] = out0_p2;
                    bus_rdata[3:3] = out0_p3;
                    bus_rdata[4:4] = out0_p4;
                    bus_rdata[5:5] = out0_p5;
                    bus_rdata[6:6] = out0_p6;
                    bus_rdata[7:7] = out0_p7;
                    bus_rdata[8:8] = out0_p8;
                    bus_rdata[9:9] = out0_p9;
                    bus_rdata[10:10] = out0_p10;
                    bus_rdata[11:11] = out0_p11;
                    bus_rdata[12:12] = out0_p12;
                    bus_rdata[13:13] = out0_p13;
                    bus_rdata[14:14] = out0_p14;
                    bus_rdata[15:15] = 1'b0;   // OUT0.P15 const
                    bus_rdata[16:16] = 1'b0;   // OUT0.P16 const
                    bus_rdata[17:17] = 1'b0;   // OUT0.P17 const
                    bus_rdata[18:18] = 1'b0;   // OUT0.P18 const
                    bus_rdata[19:19] = out0_p19;
                    bus_rdata[20:20] = out0_p20;
                    bus_rdata[21:21] = out0_p21;
                    bus_rdata[22:22] = out0_p22;
                    bus_rdata[23:23] = out0_p23;
                    bus_rdata[24:24] = out0_p24;
                    bus_rdata[25:25] = out0_p25;
                    bus_rdata[26:26] = out0_p26;
                    bus_rdata[27:27] = out0_p27;
                    bus_rdata[28:28] = out0_p28;
                    bus_rdata[29:29] = out0_p29;
                    bus_rdata[30:30] = out0_p30;
                    bus_rdata[31:31] = out0_p31;
                end
                12'h114: begin
                    bus_rdata[0:0] = out1_p32;
                    bus_rdata[1:1] = out1_p33;
                    bus_rdata[2:2] = out1_p34;
                    bus_rdata[3:3] = out1_p35;
                    bus_rdata[4:4] = 1'b0;   // OUT1.P36 const
                    bus_rdata[5:5] = 1'b0;   // OUT1.P37 const
                    bus_rdata[6:6] = 1'b0;   // OUT1.P38 const
                    bus_rdata[7:7] = 1'b0;   // OUT1.P39 const
                    bus_rdata[8:8] = 1'b0;   // OUT1.P40 const
                    bus_rdata[9:9] = 1'b0;   // OUT1.P41 const
                    bus_rdata[10:10] = 1'b0;   // OUT1.P42 const
                    bus_rdata[11:11] = out1_p43;
                end
                12'h118: begin
                    bus_rdata[0:0] = out0_p0;
                    bus_rdata[1:1] = out0_p1;
                    bus_rdata[2:2] = out0_p2;
                    bus_rdata[3:3] = out0_p3;
                    bus_rdata[4:4] = out0_p4;
                    bus_rdata[5:5] = out0_p5;
                    bus_rdata[6:6] = out0_p6;
                    bus_rdata[7:7] = out0_p7;
                    bus_rdata[8:8] = out0_p8;
                    bus_rdata[9:9] = out0_p9;
                    bus_rdata[10:10] = out0_p10;
                    bus_rdata[11:11] = out0_p11;
                    bus_rdata[12:12] = out0_p12;
                    bus_rdata[13:13] = out0_p13;
                    bus_rdata[14:14] = out0_p14;
                    bus_rdata[15:15] = 1'b0;   // OUT0.P15 const
                    bus_rdata[16:16] = 1'b0;   // OUT0.P16 const
                    bus_rdata[17:17] = 1'b0;   // OUT0.P17 const
                    bus_rdata[18:18] = 1'b0;   // OUT0.P18 const
                    bus_rdata[19:19] = out0_p19;
                    bus_rdata[20:20] = out0_p20;
                    bus_rdata[21:21] = out0_p21;
                    bus_rdata[22:22] = out0_p22;
                    bus_rdata[23:23] = out0_p23;
                    bus_rdata[24:24] = out0_p24;
                    bus_rdata[25:25] = out0_p25;
                    bus_rdata[26:26] = out0_p26;
                    bus_rdata[27:27] = out0_p27;
                    bus_rdata[28:28] = out0_p28;
                    bus_rdata[29:29] = out0_p29;
                    bus_rdata[30:30] = out0_p30;
                    bus_rdata[31:31] = out0_p31;
                end
                12'h11C: begin
                    bus_rdata[0:0] = out1_p32;
                    bus_rdata[1:1] = out1_p33;
                    bus_rdata[2:2] = out1_p34;
                    bus_rdata[3:3] = out1_p35;
                    bus_rdata[4:4] = 1'b0;   // OUT1.P36 const
                    bus_rdata[5:5] = 1'b0;   // OUT1.P37 const
                    bus_rdata[6:6] = 1'b0;   // OUT1.P38 const
                    bus_rdata[7:7] = 1'b0;   // OUT1.P39 const
                    bus_rdata[8:8] = 1'b0;   // OUT1.P40 const
                    bus_rdata[9:9] = 1'b0;   // OUT1.P41 const
                    bus_rdata[10:10] = 1'b0;   // OUT1.P42 const
                    bus_rdata[11:11] = out1_p43;
                end
                12'h120: begin
                    bus_rdata[0:0] = oe0_p0;
                    bus_rdata[1:1] = oe0_p1;
                    bus_rdata[2:2] = oe0_p2;
                    bus_rdata[3:3] = oe0_p3;
                    bus_rdata[4:4] = oe0_p4;
                    bus_rdata[5:5] = oe0_p5;
                    bus_rdata[6:6] = oe0_p6;
                    bus_rdata[7:7] = oe0_p7;
                    bus_rdata[8:8] = oe0_p8;
                    bus_rdata[9:9] = oe0_p9;
                    bus_rdata[10:10] = oe0_p10;
                    bus_rdata[11:11] = oe0_p11;
                    bus_rdata[12:12] = oe0_p12;
                    bus_rdata[13:13] = oe0_p13;
                    bus_rdata[14:14] = oe0_p14;
                    bus_rdata[15:15] = 1'b0;   // OE0.P15 const
                    bus_rdata[16:16] = 1'b0;   // OE0.P16 const
                    bus_rdata[17:17] = 1'b0;   // OE0.P17 const
                    bus_rdata[18:18] = 1'b0;   // OE0.P18 const
                    bus_rdata[19:19] = oe0_p19;
                    bus_rdata[20:20] = oe0_p20;
                    bus_rdata[21:21] = oe0_p21;
                    bus_rdata[22:22] = oe0_p22;
                    bus_rdata[23:23] = oe0_p23;
                    bus_rdata[24:24] = oe0_p24;
                    bus_rdata[25:25] = oe0_p25;
                    bus_rdata[26:26] = oe0_p26;
                    bus_rdata[27:27] = oe0_p27;
                    bus_rdata[28:28] = oe0_p28;
                    bus_rdata[29:29] = oe0_p29;
                    bus_rdata[30:30] = oe0_p30;
                    bus_rdata[31:31] = oe0_p31;
                end
                12'h124: begin
                    bus_rdata[0:0] = oe1_p32;
                    bus_rdata[1:1] = oe1_p33;
                    bus_rdata[2:2] = oe1_p34;
                    bus_rdata[3:3] = oe1_p35;
                    bus_rdata[4:4] = 1'b0;   // OE1.P36 const
                    bus_rdata[5:5] = 1'b0;   // OE1.P37 const
                    bus_rdata[6:6] = 1'b0;   // OE1.P38 const
                    bus_rdata[7:7] = 1'b0;   // OE1.P39 const
                    bus_rdata[8:8] = 1'b0;   // OE1.P40 const
                    bus_rdata[9:9] = 1'b0;   // OE1.P41 const
                    bus_rdata[10:10] = 1'b0;   // OE1.P42 const
                    bus_rdata[11:11] = oe1_p43;
                end
                12'h128: begin
                    bus_rdata[0:0] = oe0_p0;
                    bus_rdata[1:1] = oe0_p1;
                    bus_rdata[2:2] = oe0_p2;
                    bus_rdata[3:3] = oe0_p3;
                    bus_rdata[4:4] = oe0_p4;
                    bus_rdata[5:5] = oe0_p5;
                    bus_rdata[6:6] = oe0_p6;
                    bus_rdata[7:7] = oe0_p7;
                    bus_rdata[8:8] = oe0_p8;
                    bus_rdata[9:9] = oe0_p9;
                    bus_rdata[10:10] = oe0_p10;
                    bus_rdata[11:11] = oe0_p11;
                    bus_rdata[12:12] = oe0_p12;
                    bus_rdata[13:13] = oe0_p13;
                    bus_rdata[14:14] = oe0_p14;
                    bus_rdata[15:15] = 1'b0;   // OE0.P15 const
                    bus_rdata[16:16] = 1'b0;   // OE0.P16 const
                    bus_rdata[17:17] = 1'b0;   // OE0.P17 const
                    bus_rdata[18:18] = 1'b0;   // OE0.P18 const
                    bus_rdata[19:19] = oe0_p19;
                    bus_rdata[20:20] = oe0_p20;
                    bus_rdata[21:21] = oe0_p21;
                    bus_rdata[22:22] = oe0_p22;
                    bus_rdata[23:23] = oe0_p23;
                    bus_rdata[24:24] = oe0_p24;
                    bus_rdata[25:25] = oe0_p25;
                    bus_rdata[26:26] = oe0_p26;
                    bus_rdata[27:27] = oe0_p27;
                    bus_rdata[28:28] = oe0_p28;
                    bus_rdata[29:29] = oe0_p29;
                    bus_rdata[30:30] = oe0_p30;
                    bus_rdata[31:31] = oe0_p31;
                end
                12'h12C: begin
                    bus_rdata[0:0] = oe1_p32;
                    bus_rdata[1:1] = oe1_p33;
                    bus_rdata[2:2] = oe1_p34;
                    bus_rdata[3:3] = oe1_p35;
                    bus_rdata[4:4] = 1'b0;   // OE1.P36 const
                    bus_rdata[5:5] = 1'b0;   // OE1.P37 const
                    bus_rdata[6:6] = 1'b0;   // OE1.P38 const
                    bus_rdata[7:7] = 1'b0;   // OE1.P39 const
                    bus_rdata[8:8] = 1'b0;   // OE1.P40 const
                    bus_rdata[9:9] = 1'b0;   // OE1.P41 const
                    bus_rdata[10:10] = 1'b0;   // OE1.P42 const
                    bus_rdata[11:11] = oe1_p43;
                end
                12'h130: begin
                    bus_rdata[0:0] = oe0_p0;
                    bus_rdata[1:1] = oe0_p1;
                    bus_rdata[2:2] = oe0_p2;
                    bus_rdata[3:3] = oe0_p3;
                    bus_rdata[4:4] = oe0_p4;
                    bus_rdata[5:5] = oe0_p5;
                    bus_rdata[6:6] = oe0_p6;
                    bus_rdata[7:7] = oe0_p7;
                    bus_rdata[8:8] = oe0_p8;
                    bus_rdata[9:9] = oe0_p9;
                    bus_rdata[10:10] = oe0_p10;
                    bus_rdata[11:11] = oe0_p11;
                    bus_rdata[12:12] = oe0_p12;
                    bus_rdata[13:13] = oe0_p13;
                    bus_rdata[14:14] = oe0_p14;
                    bus_rdata[15:15] = 1'b0;   // OE0.P15 const
                    bus_rdata[16:16] = 1'b0;   // OE0.P16 const
                    bus_rdata[17:17] = 1'b0;   // OE0.P17 const
                    bus_rdata[18:18] = 1'b0;   // OE0.P18 const
                    bus_rdata[19:19] = oe0_p19;
                    bus_rdata[20:20] = oe0_p20;
                    bus_rdata[21:21] = oe0_p21;
                    bus_rdata[22:22] = oe0_p22;
                    bus_rdata[23:23] = oe0_p23;
                    bus_rdata[24:24] = oe0_p24;
                    bus_rdata[25:25] = oe0_p25;
                    bus_rdata[26:26] = oe0_p26;
                    bus_rdata[27:27] = oe0_p27;
                    bus_rdata[28:28] = oe0_p28;
                    bus_rdata[29:29] = oe0_p29;
                    bus_rdata[30:30] = oe0_p30;
                    bus_rdata[31:31] = oe0_p31;
                end
                12'h134: begin
                    bus_rdata[0:0] = oe1_p32;
                    bus_rdata[1:1] = oe1_p33;
                    bus_rdata[2:2] = oe1_p34;
                    bus_rdata[3:3] = oe1_p35;
                    bus_rdata[4:4] = 1'b0;   // OE1.P36 const
                    bus_rdata[5:5] = 1'b0;   // OE1.P37 const
                    bus_rdata[6:6] = 1'b0;   // OE1.P38 const
                    bus_rdata[7:7] = 1'b0;   // OE1.P39 const
                    bus_rdata[8:8] = 1'b0;   // OE1.P40 const
                    bus_rdata[9:9] = 1'b0;   // OE1.P41 const
                    bus_rdata[10:10] = 1'b0;   // OE1.P42 const
                    bus_rdata[11:11] = oe1_p43;
                end
                12'h138: begin
                    bus_rdata[0:0] = oe0_p0;
                    bus_rdata[1:1] = oe0_p1;
                    bus_rdata[2:2] = oe0_p2;
                    bus_rdata[3:3] = oe0_p3;
                    bus_rdata[4:4] = oe0_p4;
                    bus_rdata[5:5] = oe0_p5;
                    bus_rdata[6:6] = oe0_p6;
                    bus_rdata[7:7] = oe0_p7;
                    bus_rdata[8:8] = oe0_p8;
                    bus_rdata[9:9] = oe0_p9;
                    bus_rdata[10:10] = oe0_p10;
                    bus_rdata[11:11] = oe0_p11;
                    bus_rdata[12:12] = oe0_p12;
                    bus_rdata[13:13] = oe0_p13;
                    bus_rdata[14:14] = oe0_p14;
                    bus_rdata[15:15] = 1'b0;   // OE0.P15 const
                    bus_rdata[16:16] = 1'b0;   // OE0.P16 const
                    bus_rdata[17:17] = 1'b0;   // OE0.P17 const
                    bus_rdata[18:18] = 1'b0;   // OE0.P18 const
                    bus_rdata[19:19] = oe0_p19;
                    bus_rdata[20:20] = oe0_p20;
                    bus_rdata[21:21] = oe0_p21;
                    bus_rdata[22:22] = oe0_p22;
                    bus_rdata[23:23] = oe0_p23;
                    bus_rdata[24:24] = oe0_p24;
                    bus_rdata[25:25] = oe0_p25;
                    bus_rdata[26:26] = oe0_p26;
                    bus_rdata[27:27] = oe0_p27;
                    bus_rdata[28:28] = oe0_p28;
                    bus_rdata[29:29] = oe0_p29;
                    bus_rdata[30:30] = oe0_p30;
                    bus_rdata[31:31] = oe0_p31;
                end
                12'h13C: begin
                    bus_rdata[0:0] = oe1_p32;
                    bus_rdata[1:1] = oe1_p33;
                    bus_rdata[2:2] = oe1_p34;
                    bus_rdata[3:3] = oe1_p35;
                    bus_rdata[4:4] = 1'b0;   // OE1.P36 const
                    bus_rdata[5:5] = 1'b0;   // OE1.P37 const
                    bus_rdata[6:6] = 1'b0;   // OE1.P38 const
                    bus_rdata[7:7] = 1'b0;   // OE1.P39 const
                    bus_rdata[8:8] = 1'b0;   // OE1.P40 const
                    bus_rdata[9:9] = 1'b0;   // OE1.P41 const
                    bus_rdata[10:10] = 1'b0;   // OE1.P42 const
                    bus_rdata[11:11] = oe1_p43;
                end
                12'h140: begin
                    bus_rdata[0:0] = in0_p0;
                    bus_rdata[1:1] = in0_p1;
                    bus_rdata[2:2] = in0_p2;
                    bus_rdata[3:3] = in0_p3;
                    bus_rdata[4:4] = in0_p4;
                    bus_rdata[5:5] = in0_p5;
                    bus_rdata[6:6] = in0_p6;
                    bus_rdata[7:7] = in0_p7;
                    bus_rdata[8:8] = in0_p8;
                    bus_rdata[9:9] = in0_p9;
                    bus_rdata[10:10] = in0_p10;
                    bus_rdata[11:11] = in0_p11;
                    bus_rdata[12:12] = in0_p12;
                    bus_rdata[13:13] = in0_p13;
                    bus_rdata[14:14] = in0_p14;
                    bus_rdata[15:15] = 1'b0;   // IN0.P15 const
                    bus_rdata[16:16] = in0_p16;
                    bus_rdata[17:17] = in0_p17;
                    bus_rdata[18:18] = in0_p18;
                    bus_rdata[19:19] = in0_p19;
                    bus_rdata[20:20] = in0_p20;
                    bus_rdata[21:21] = in0_p21;
                    bus_rdata[22:22] = in0_p22;
                    bus_rdata[23:23] = in0_p23;
                    bus_rdata[24:24] = in0_p24;
                    bus_rdata[25:25] = in0_p25;
                    bus_rdata[26:26] = in0_p26;
                    bus_rdata[27:27] = in0_p27;
                    bus_rdata[28:28] = in0_p28;
                    bus_rdata[29:29] = in0_p29;
                    bus_rdata[30:30] = in0_p30;
                    bus_rdata[31:31] = in0_p31;
                end
                12'h144: begin
                    bus_rdata[0:0] = in1_p32;
                    bus_rdata[1:1] = in1_p33;
                    bus_rdata[2:2] = in1_p34;
                    bus_rdata[3:3] = in1_p35;
                    bus_rdata[4:4] = in1_p36;
                    bus_rdata[5:5] = in1_p37;
                    bus_rdata[6:6] = 1'b0;   // IN1.P38 const
                    bus_rdata[7:7] = in1_p39;
                    bus_rdata[8:8] = in1_p40;
                    bus_rdata[9:9] = in1_p41;
                    bus_rdata[10:10] = in1_p42;
                    bus_rdata[11:11] = in1_p43;
                end
                12'h148: begin
                    bus_rdata[1:0] = insel_uart0_rx_insel;
                end
                12'h14C: begin
                    bus_rdata[1:0] = insel_uart0_cts_insel;
                end
                12'h150: begin
                    bus_rdata[0:0] = insel_spi0_miso_insel;
                end
                12'h154: begin
                    bus_rdata[0:0] = insel_psml0_trip0_insel;
                end
                12'h158: begin
                    bus_rdata[0:0] = insel_psml1_trip0_insel;
                end
                12'h15C: begin
                    bus_rdata[0:0] = insel_psml1_trip1_insel;
                end
                12'h200: begin
                    bus_rdata[0:0] = intr0_p0_level_low;
                    bus_rdata[1:1] = intr0_p0_level_high;
                    bus_rdata[2:2] = intr0_p0_edge_low;
                    bus_rdata[3:3] = intr0_p0_edge_high;
                    bus_rdata[4:4] = intr0_p1_level_low;
                    bus_rdata[5:5] = intr0_p1_level_high;
                    bus_rdata[6:6] = intr0_p1_edge_low;
                    bus_rdata[7:7] = intr0_p1_edge_high;
                    bus_rdata[8:8] = intr0_p2_level_low;
                    bus_rdata[9:9] = intr0_p2_level_high;
                    bus_rdata[10:10] = intr0_p2_edge_low;
                    bus_rdata[11:11] = intr0_p2_edge_high;
                    bus_rdata[12:12] = intr0_p3_level_low;
                    bus_rdata[13:13] = intr0_p3_level_high;
                    bus_rdata[14:14] = intr0_p3_edge_low;
                    bus_rdata[15:15] = intr0_p3_edge_high;
                    bus_rdata[16:16] = intr0_p4_level_low;
                    bus_rdata[17:17] = intr0_p4_level_high;
                    bus_rdata[18:18] = intr0_p4_edge_low;
                    bus_rdata[19:19] = intr0_p4_edge_high;
                    bus_rdata[20:20] = intr0_p5_level_low;
                    bus_rdata[21:21] = intr0_p5_level_high;
                    bus_rdata[22:22] = intr0_p5_edge_low;
                    bus_rdata[23:23] = intr0_p5_edge_high;
                    bus_rdata[24:24] = intr0_p6_level_low;
                    bus_rdata[25:25] = intr0_p6_level_high;
                    bus_rdata[26:26] = intr0_p6_edge_low;
                    bus_rdata[27:27] = intr0_p6_edge_high;
                    bus_rdata[28:28] = intr0_p7_level_low;
                    bus_rdata[29:29] = intr0_p7_level_high;
                    bus_rdata[30:30] = intr0_p7_edge_low;
                    bus_rdata[31:31] = intr0_p7_edge_high;
                end
                12'h204: begin
                    bus_rdata[0:0] = intr1_p8_level_low;
                    bus_rdata[1:1] = intr1_p8_level_high;
                    bus_rdata[2:2] = intr1_p8_edge_low;
                    bus_rdata[3:3] = intr1_p8_edge_high;
                    bus_rdata[4:4] = intr1_p9_level_low;
                    bus_rdata[5:5] = intr1_p9_level_high;
                    bus_rdata[6:6] = intr1_p9_edge_low;
                    bus_rdata[7:7] = intr1_p9_edge_high;
                    bus_rdata[8:8] = intr1_p10_level_low;
                    bus_rdata[9:9] = intr1_p10_level_high;
                    bus_rdata[10:10] = intr1_p10_edge_low;
                    bus_rdata[11:11] = intr1_p10_edge_high;
                    bus_rdata[12:12] = intr1_p11_level_low;
                    bus_rdata[13:13] = intr1_p11_level_high;
                    bus_rdata[14:14] = intr1_p11_edge_low;
                    bus_rdata[15:15] = intr1_p11_edge_high;
                    bus_rdata[16:16] = intr1_p12_level_low;
                    bus_rdata[17:17] = intr1_p12_level_high;
                    bus_rdata[18:18] = intr1_p12_edge_low;
                    bus_rdata[19:19] = intr1_p12_edge_high;
                    bus_rdata[20:20] = intr1_p13_level_low;
                    bus_rdata[21:21] = intr1_p13_level_high;
                    bus_rdata[22:22] = intr1_p13_edge_low;
                    bus_rdata[23:23] = intr1_p13_edge_high;
                    bus_rdata[24:24] = intr1_p14_level_low;
                    bus_rdata[25:25] = intr1_p14_level_high;
                    bus_rdata[26:26] = intr1_p14_edge_low;
                    bus_rdata[27:27] = intr1_p14_edge_high;
                    bus_rdata[28:28] = 1'b0;   // INTR1.P15_LEVEL_LOW const
                    bus_rdata[29:29] = 1'b0;   // INTR1.P15_LEVEL_HIGH const
                    bus_rdata[30:30] = 1'b0;   // INTR1.P15_EDGE_LOW const
                    bus_rdata[31:31] = 1'b0;   // INTR1.P15_EDGE_HIGH const
                end
                12'h208: begin
                    bus_rdata[0:0] = 1'b0;   // INTR2.P16_LEVEL_LOW const
                    bus_rdata[1:1] = 1'b0;   // INTR2.P16_LEVEL_HIGH const
                    bus_rdata[2:2] = 1'b0;   // INTR2.P16_EDGE_LOW const
                    bus_rdata[3:3] = 1'b0;   // INTR2.P16_EDGE_HIGH const
                    bus_rdata[4:4] = 1'b0;   // INTR2.P17_LEVEL_LOW const
                    bus_rdata[5:5] = 1'b0;   // INTR2.P17_LEVEL_HIGH const
                    bus_rdata[6:6] = 1'b0;   // INTR2.P17_EDGE_LOW const
                    bus_rdata[7:7] = 1'b0;   // INTR2.P17_EDGE_HIGH const
                    bus_rdata[8:8] = 1'b0;   // INTR2.P18_LEVEL_LOW const
                    bus_rdata[9:9] = 1'b0;   // INTR2.P18_LEVEL_HIGH const
                    bus_rdata[10:10] = 1'b0;   // INTR2.P18_EDGE_LOW const
                    bus_rdata[11:11] = 1'b0;   // INTR2.P18_EDGE_HIGH const
                    bus_rdata[12:12] = intr2_p19_level_low;
                    bus_rdata[13:13] = intr2_p19_level_high;
                    bus_rdata[14:14] = intr2_p19_edge_low;
                    bus_rdata[15:15] = intr2_p19_edge_high;
                    bus_rdata[16:16] = intr2_p20_level_low;
                    bus_rdata[17:17] = intr2_p20_level_high;
                    bus_rdata[18:18] = intr2_p20_edge_low;
                    bus_rdata[19:19] = intr2_p20_edge_high;
                    bus_rdata[20:20] = intr2_p21_level_low;
                    bus_rdata[21:21] = intr2_p21_level_high;
                    bus_rdata[22:22] = intr2_p21_edge_low;
                    bus_rdata[23:23] = intr2_p21_edge_high;
                    bus_rdata[24:24] = intr2_p22_level_low;
                    bus_rdata[25:25] = intr2_p22_level_high;
                    bus_rdata[26:26] = intr2_p22_edge_low;
                    bus_rdata[27:27] = intr2_p22_edge_high;
                    bus_rdata[28:28] = intr2_p23_level_low;
                    bus_rdata[29:29] = intr2_p23_level_high;
                    bus_rdata[30:30] = intr2_p23_edge_low;
                    bus_rdata[31:31] = intr2_p23_edge_high;
                end
                12'h20C: begin
                    bus_rdata[0:0] = intr3_p24_level_low;
                    bus_rdata[1:1] = intr3_p24_level_high;
                    bus_rdata[2:2] = intr3_p24_edge_low;
                    bus_rdata[3:3] = intr3_p24_edge_high;
                    bus_rdata[4:4] = intr3_p25_level_low;
                    bus_rdata[5:5] = intr3_p25_level_high;
                    bus_rdata[6:6] = intr3_p25_edge_low;
                    bus_rdata[7:7] = intr3_p25_edge_high;
                    bus_rdata[8:8] = intr3_p26_level_low;
                    bus_rdata[9:9] = intr3_p26_level_high;
                    bus_rdata[10:10] = intr3_p26_edge_low;
                    bus_rdata[11:11] = intr3_p26_edge_high;
                    bus_rdata[12:12] = intr3_p27_level_low;
                    bus_rdata[13:13] = intr3_p27_level_high;
                    bus_rdata[14:14] = intr3_p27_edge_low;
                    bus_rdata[15:15] = intr3_p27_edge_high;
                    bus_rdata[16:16] = intr3_p28_level_low;
                    bus_rdata[17:17] = intr3_p28_level_high;
                    bus_rdata[18:18] = intr3_p28_edge_low;
                    bus_rdata[19:19] = intr3_p28_edge_high;
                    bus_rdata[20:20] = intr3_p29_level_low;
                    bus_rdata[21:21] = intr3_p29_level_high;
                    bus_rdata[22:22] = intr3_p29_edge_low;
                    bus_rdata[23:23] = intr3_p29_edge_high;
                    bus_rdata[24:24] = intr3_p30_level_low;
                    bus_rdata[25:25] = intr3_p30_level_high;
                    bus_rdata[26:26] = intr3_p30_edge_low;
                    bus_rdata[27:27] = intr3_p30_edge_high;
                    bus_rdata[28:28] = intr3_p31_level_low;
                    bus_rdata[29:29] = intr3_p31_level_high;
                    bus_rdata[30:30] = intr3_p31_edge_low;
                    bus_rdata[31:31] = intr3_p31_edge_high;
                end
                12'h210: begin
                    bus_rdata[0:0] = intr4_p32_level_low;
                    bus_rdata[1:1] = intr4_p32_level_high;
                    bus_rdata[2:2] = intr4_p32_edge_low;
                    bus_rdata[3:3] = intr4_p32_edge_high;
                    bus_rdata[4:4] = intr4_p33_level_low;
                    bus_rdata[5:5] = intr4_p33_level_high;
                    bus_rdata[6:6] = intr4_p33_edge_low;
                    bus_rdata[7:7] = intr4_p33_edge_high;
                    bus_rdata[8:8] = intr4_p34_level_low;
                    bus_rdata[9:9] = intr4_p34_level_high;
                    bus_rdata[10:10] = intr4_p34_edge_low;
                    bus_rdata[11:11] = intr4_p34_edge_high;
                    bus_rdata[12:12] = intr4_p35_level_low;
                    bus_rdata[13:13] = intr4_p35_level_high;
                    bus_rdata[14:14] = intr4_p35_edge_low;
                    bus_rdata[15:15] = intr4_p35_edge_high;
                    bus_rdata[16:16] = 1'b0;   // INTR4.P36_LEVEL_LOW const
                    bus_rdata[17:17] = 1'b0;   // INTR4.P36_LEVEL_HIGH const
                    bus_rdata[18:18] = 1'b0;   // INTR4.P36_EDGE_LOW const
                    bus_rdata[19:19] = 1'b0;   // INTR4.P36_EDGE_HIGH const
                    bus_rdata[20:20] = 1'b0;   // INTR4.P37_LEVEL_LOW const
                    bus_rdata[21:21] = 1'b0;   // INTR4.P37_LEVEL_HIGH const
                    bus_rdata[22:22] = 1'b0;   // INTR4.P37_EDGE_LOW const
                    bus_rdata[23:23] = 1'b0;   // INTR4.P37_EDGE_HIGH const
                    bus_rdata[24:24] = 1'b0;   // INTR4.P38_LEVEL_LOW const
                    bus_rdata[25:25] = 1'b0;   // INTR4.P38_LEVEL_HIGH const
                    bus_rdata[26:26] = 1'b0;   // INTR4.P38_EDGE_LOW const
                    bus_rdata[27:27] = 1'b0;   // INTR4.P38_EDGE_HIGH const
                    bus_rdata[28:28] = 1'b0;   // INTR4.P39_LEVEL_LOW const
                    bus_rdata[29:29] = 1'b0;   // INTR4.P39_LEVEL_HIGH const
                    bus_rdata[30:30] = 1'b0;   // INTR4.P39_EDGE_LOW const
                    bus_rdata[31:31] = 1'b0;   // INTR4.P39_EDGE_HIGH const
                end
                12'h214: begin
                    bus_rdata[0:0] = 1'b0;   // INTR5.P40_LEVEL_LOW const
                    bus_rdata[1:1] = 1'b0;   // INTR5.P40_LEVEL_HIGH const
                    bus_rdata[2:2] = 1'b0;   // INTR5.P40_EDGE_LOW const
                    bus_rdata[3:3] = 1'b0;   // INTR5.P40_EDGE_HIGH const
                    bus_rdata[4:4] = 1'b0;   // INTR5.P41_LEVEL_LOW const
                    bus_rdata[5:5] = 1'b0;   // INTR5.P41_LEVEL_HIGH const
                    bus_rdata[6:6] = 1'b0;   // INTR5.P41_EDGE_LOW const
                    bus_rdata[7:7] = 1'b0;   // INTR5.P41_EDGE_HIGH const
                    bus_rdata[8:8] = 1'b0;   // INTR5.P42_LEVEL_LOW const
                    bus_rdata[9:9] = 1'b0;   // INTR5.P42_LEVEL_HIGH const
                    bus_rdata[10:10] = 1'b0;   // INTR5.P42_EDGE_LOW const
                    bus_rdata[11:11] = 1'b0;   // INTR5.P42_EDGE_HIGH const
                    bus_rdata[12:12] = intr5_p43_level_low;
                    bus_rdata[13:13] = intr5_p43_level_high;
                    bus_rdata[14:14] = intr5_p43_edge_low;
                    bus_rdata[15:15] = intr5_p43_edge_high;
                end
                12'h218: begin
                    bus_rdata[0:0] = inte0_p0_level_low;
                    bus_rdata[1:1] = inte0_p0_level_high;
                    bus_rdata[2:2] = inte0_p0_edge_low;
                    bus_rdata[3:3] = inte0_p0_edge_high;
                    bus_rdata[4:4] = inte0_p1_level_low;
                    bus_rdata[5:5] = inte0_p1_level_high;
                    bus_rdata[6:6] = inte0_p1_edge_low;
                    bus_rdata[7:7] = inte0_p1_edge_high;
                    bus_rdata[8:8] = inte0_p2_level_low;
                    bus_rdata[9:9] = inte0_p2_level_high;
                    bus_rdata[10:10] = inte0_p2_edge_low;
                    bus_rdata[11:11] = inte0_p2_edge_high;
                    bus_rdata[12:12] = inte0_p3_level_low;
                    bus_rdata[13:13] = inte0_p3_level_high;
                    bus_rdata[14:14] = inte0_p3_edge_low;
                    bus_rdata[15:15] = inte0_p3_edge_high;
                    bus_rdata[16:16] = inte0_p4_level_low;
                    bus_rdata[17:17] = inte0_p4_level_high;
                    bus_rdata[18:18] = inte0_p4_edge_low;
                    bus_rdata[19:19] = inte0_p4_edge_high;
                    bus_rdata[20:20] = inte0_p5_level_low;
                    bus_rdata[21:21] = inte0_p5_level_high;
                    bus_rdata[22:22] = inte0_p5_edge_low;
                    bus_rdata[23:23] = inte0_p5_edge_high;
                    bus_rdata[24:24] = inte0_p6_level_low;
                    bus_rdata[25:25] = inte0_p6_level_high;
                    bus_rdata[26:26] = inte0_p6_edge_low;
                    bus_rdata[27:27] = inte0_p6_edge_high;
                    bus_rdata[28:28] = inte0_p7_level_low;
                    bus_rdata[29:29] = inte0_p7_level_high;
                    bus_rdata[30:30] = inte0_p7_edge_low;
                    bus_rdata[31:31] = inte0_p7_edge_high;
                end
                12'h21C: begin
                    bus_rdata[0:0] = inte1_p8_level_low;
                    bus_rdata[1:1] = inte1_p8_level_high;
                    bus_rdata[2:2] = inte1_p8_edge_low;
                    bus_rdata[3:3] = inte1_p8_edge_high;
                    bus_rdata[4:4] = inte1_p9_level_low;
                    bus_rdata[5:5] = inte1_p9_level_high;
                    bus_rdata[6:6] = inte1_p9_edge_low;
                    bus_rdata[7:7] = inte1_p9_edge_high;
                    bus_rdata[8:8] = inte1_p10_level_low;
                    bus_rdata[9:9] = inte1_p10_level_high;
                    bus_rdata[10:10] = inte1_p10_edge_low;
                    bus_rdata[11:11] = inte1_p10_edge_high;
                    bus_rdata[12:12] = inte1_p11_level_low;
                    bus_rdata[13:13] = inte1_p11_level_high;
                    bus_rdata[14:14] = inte1_p11_edge_low;
                    bus_rdata[15:15] = inte1_p11_edge_high;
                    bus_rdata[16:16] = inte1_p12_level_low;
                    bus_rdata[17:17] = inte1_p12_level_high;
                    bus_rdata[18:18] = inte1_p12_edge_low;
                    bus_rdata[19:19] = inte1_p12_edge_high;
                    bus_rdata[20:20] = inte1_p13_level_low;
                    bus_rdata[21:21] = inte1_p13_level_high;
                    bus_rdata[22:22] = inte1_p13_edge_low;
                    bus_rdata[23:23] = inte1_p13_edge_high;
                    bus_rdata[24:24] = inte1_p14_level_low;
                    bus_rdata[25:25] = inte1_p14_level_high;
                    bus_rdata[26:26] = inte1_p14_edge_low;
                    bus_rdata[27:27] = inte1_p14_edge_high;
                    bus_rdata[28:28] = 1'b0;   // INTE1.P15_LEVEL_LOW const
                    bus_rdata[29:29] = 1'b0;   // INTE1.P15_LEVEL_HIGH const
                    bus_rdata[30:30] = 1'b0;   // INTE1.P15_EDGE_LOW const
                    bus_rdata[31:31] = 1'b0;   // INTE1.P15_EDGE_HIGH const
                end
                12'h220: begin
                    bus_rdata[0:0] = 1'b0;   // INTE2.P16_LEVEL_LOW const
                    bus_rdata[1:1] = 1'b0;   // INTE2.P16_LEVEL_HIGH const
                    bus_rdata[2:2] = 1'b0;   // INTE2.P16_EDGE_LOW const
                    bus_rdata[3:3] = 1'b0;   // INTE2.P16_EDGE_HIGH const
                    bus_rdata[4:4] = 1'b0;   // INTE2.P17_LEVEL_LOW const
                    bus_rdata[5:5] = 1'b0;   // INTE2.P17_LEVEL_HIGH const
                    bus_rdata[6:6] = 1'b0;   // INTE2.P17_EDGE_LOW const
                    bus_rdata[7:7] = 1'b0;   // INTE2.P17_EDGE_HIGH const
                    bus_rdata[8:8] = 1'b0;   // INTE2.P18_LEVEL_LOW const
                    bus_rdata[9:9] = 1'b0;   // INTE2.P18_LEVEL_HIGH const
                    bus_rdata[10:10] = 1'b0;   // INTE2.P18_EDGE_LOW const
                    bus_rdata[11:11] = 1'b0;   // INTE2.P18_EDGE_HIGH const
                    bus_rdata[12:12] = inte2_p19_level_low;
                    bus_rdata[13:13] = inte2_p19_level_high;
                    bus_rdata[14:14] = inte2_p19_edge_low;
                    bus_rdata[15:15] = inte2_p19_edge_high;
                    bus_rdata[16:16] = inte2_p20_level_low;
                    bus_rdata[17:17] = inte2_p20_level_high;
                    bus_rdata[18:18] = inte2_p20_edge_low;
                    bus_rdata[19:19] = inte2_p20_edge_high;
                    bus_rdata[20:20] = inte2_p21_level_low;
                    bus_rdata[21:21] = inte2_p21_level_high;
                    bus_rdata[22:22] = inte2_p21_edge_low;
                    bus_rdata[23:23] = inte2_p21_edge_high;
                    bus_rdata[24:24] = inte2_p22_level_low;
                    bus_rdata[25:25] = inte2_p22_level_high;
                    bus_rdata[26:26] = inte2_p22_edge_low;
                    bus_rdata[27:27] = inte2_p22_edge_high;
                    bus_rdata[28:28] = inte2_p23_level_low;
                    bus_rdata[29:29] = inte2_p23_level_high;
                    bus_rdata[30:30] = inte2_p23_edge_low;
                    bus_rdata[31:31] = inte2_p23_edge_high;
                end
                12'h224: begin
                    bus_rdata[0:0] = inte3_p24_level_low;
                    bus_rdata[1:1] = inte3_p24_level_high;
                    bus_rdata[2:2] = inte3_p24_edge_low;
                    bus_rdata[3:3] = inte3_p24_edge_high;
                    bus_rdata[4:4] = inte3_p25_level_low;
                    bus_rdata[5:5] = inte3_p25_level_high;
                    bus_rdata[6:6] = inte3_p25_edge_low;
                    bus_rdata[7:7] = inte3_p25_edge_high;
                    bus_rdata[8:8] = inte3_p26_level_low;
                    bus_rdata[9:9] = inte3_p26_level_high;
                    bus_rdata[10:10] = inte3_p26_edge_low;
                    bus_rdata[11:11] = inte3_p26_edge_high;
                    bus_rdata[12:12] = inte3_p27_level_low;
                    bus_rdata[13:13] = inte3_p27_level_high;
                    bus_rdata[14:14] = inte3_p27_edge_low;
                    bus_rdata[15:15] = inte3_p27_edge_high;
                    bus_rdata[16:16] = inte3_p28_level_low;
                    bus_rdata[17:17] = inte3_p28_level_high;
                    bus_rdata[18:18] = inte3_p28_edge_low;
                    bus_rdata[19:19] = inte3_p28_edge_high;
                    bus_rdata[20:20] = inte3_p29_level_low;
                    bus_rdata[21:21] = inte3_p29_level_high;
                    bus_rdata[22:22] = inte3_p29_edge_low;
                    bus_rdata[23:23] = inte3_p29_edge_high;
                    bus_rdata[24:24] = inte3_p30_level_low;
                    bus_rdata[25:25] = inte3_p30_level_high;
                    bus_rdata[26:26] = inte3_p30_edge_low;
                    bus_rdata[27:27] = inte3_p30_edge_high;
                    bus_rdata[28:28] = inte3_p31_level_low;
                    bus_rdata[29:29] = inte3_p31_level_high;
                    bus_rdata[30:30] = inte3_p31_edge_low;
                    bus_rdata[31:31] = inte3_p31_edge_high;
                end
                12'h228: begin
                    bus_rdata[0:0] = inte4_p32_level_low;
                    bus_rdata[1:1] = inte4_p32_level_high;
                    bus_rdata[2:2] = inte4_p32_edge_low;
                    bus_rdata[3:3] = inte4_p32_edge_high;
                    bus_rdata[4:4] = inte4_p33_level_low;
                    bus_rdata[5:5] = inte4_p33_level_high;
                    bus_rdata[6:6] = inte4_p33_edge_low;
                    bus_rdata[7:7] = inte4_p33_edge_high;
                    bus_rdata[8:8] = inte4_p34_level_low;
                    bus_rdata[9:9] = inte4_p34_level_high;
                    bus_rdata[10:10] = inte4_p34_edge_low;
                    bus_rdata[11:11] = inte4_p34_edge_high;
                    bus_rdata[12:12] = inte4_p35_level_low;
                    bus_rdata[13:13] = inte4_p35_level_high;
                    bus_rdata[14:14] = inte4_p35_edge_low;
                    bus_rdata[15:15] = inte4_p35_edge_high;
                    bus_rdata[16:16] = 1'b0;   // INTE4.P36_LEVEL_LOW const
                    bus_rdata[17:17] = 1'b0;   // INTE4.P36_LEVEL_HIGH const
                    bus_rdata[18:18] = 1'b0;   // INTE4.P36_EDGE_LOW const
                    bus_rdata[19:19] = 1'b0;   // INTE4.P36_EDGE_HIGH const
                    bus_rdata[20:20] = 1'b0;   // INTE4.P37_LEVEL_LOW const
                    bus_rdata[21:21] = 1'b0;   // INTE4.P37_LEVEL_HIGH const
                    bus_rdata[22:22] = 1'b0;   // INTE4.P37_EDGE_LOW const
                    bus_rdata[23:23] = 1'b0;   // INTE4.P37_EDGE_HIGH const
                    bus_rdata[24:24] = 1'b0;   // INTE4.P38_LEVEL_LOW const
                    bus_rdata[25:25] = 1'b0;   // INTE4.P38_LEVEL_HIGH const
                    bus_rdata[26:26] = 1'b0;   // INTE4.P38_EDGE_LOW const
                    bus_rdata[27:27] = 1'b0;   // INTE4.P38_EDGE_HIGH const
                    bus_rdata[28:28] = 1'b0;   // INTE4.P39_LEVEL_LOW const
                    bus_rdata[29:29] = 1'b0;   // INTE4.P39_LEVEL_HIGH const
                    bus_rdata[30:30] = 1'b0;   // INTE4.P39_EDGE_LOW const
                    bus_rdata[31:31] = 1'b0;   // INTE4.P39_EDGE_HIGH const
                end
                12'h22C: begin
                    bus_rdata[0:0] = 1'b0;   // INTE5.P40_LEVEL_LOW const
                    bus_rdata[1:1] = 1'b0;   // INTE5.P40_LEVEL_HIGH const
                    bus_rdata[2:2] = 1'b0;   // INTE5.P40_EDGE_LOW const
                    bus_rdata[3:3] = 1'b0;   // INTE5.P40_EDGE_HIGH const
                    bus_rdata[4:4] = 1'b0;   // INTE5.P41_LEVEL_LOW const
                    bus_rdata[5:5] = 1'b0;   // INTE5.P41_LEVEL_HIGH const
                    bus_rdata[6:6] = 1'b0;   // INTE5.P41_EDGE_LOW const
                    bus_rdata[7:7] = 1'b0;   // INTE5.P41_EDGE_HIGH const
                    bus_rdata[8:8] = 1'b0;   // INTE5.P42_LEVEL_LOW const
                    bus_rdata[9:9] = 1'b0;   // INTE5.P42_LEVEL_HIGH const
                    bus_rdata[10:10] = 1'b0;   // INTE5.P42_EDGE_LOW const
                    bus_rdata[11:11] = 1'b0;   // INTE5.P42_EDGE_HIGH const
                    bus_rdata[12:12] = inte5_p43_level_low;
                    bus_rdata[13:13] = inte5_p43_level_high;
                    bus_rdata[14:14] = inte5_p43_edge_low;
                    bus_rdata[15:15] = inte5_p43_edge_high;
                end
                12'h230: begin
                    bus_rdata[0:0] = ints0_p0_level_low;
                    bus_rdata[1:1] = ints0_p0_level_high;
                    bus_rdata[2:2] = ints0_p0_edge_low;
                    bus_rdata[3:3] = ints0_p0_edge_high;
                    bus_rdata[4:4] = ints0_p1_level_low;
                    bus_rdata[5:5] = ints0_p1_level_high;
                    bus_rdata[6:6] = ints0_p1_edge_low;
                    bus_rdata[7:7] = ints0_p1_edge_high;
                    bus_rdata[8:8] = ints0_p2_level_low;
                    bus_rdata[9:9] = ints0_p2_level_high;
                    bus_rdata[10:10] = ints0_p2_edge_low;
                    bus_rdata[11:11] = ints0_p2_edge_high;
                    bus_rdata[12:12] = ints0_p3_level_low;
                    bus_rdata[13:13] = ints0_p3_level_high;
                    bus_rdata[14:14] = ints0_p3_edge_low;
                    bus_rdata[15:15] = ints0_p3_edge_high;
                    bus_rdata[16:16] = ints0_p4_level_low;
                    bus_rdata[17:17] = ints0_p4_level_high;
                    bus_rdata[18:18] = ints0_p4_edge_low;
                    bus_rdata[19:19] = ints0_p4_edge_high;
                    bus_rdata[20:20] = ints0_p5_level_low;
                    bus_rdata[21:21] = ints0_p5_level_high;
                    bus_rdata[22:22] = ints0_p5_edge_low;
                    bus_rdata[23:23] = ints0_p5_edge_high;
                    bus_rdata[24:24] = ints0_p6_level_low;
                    bus_rdata[25:25] = ints0_p6_level_high;
                    bus_rdata[26:26] = ints0_p6_edge_low;
                    bus_rdata[27:27] = ints0_p6_edge_high;
                    bus_rdata[28:28] = ints0_p7_level_low;
                    bus_rdata[29:29] = ints0_p7_level_high;
                    bus_rdata[30:30] = ints0_p7_edge_low;
                    bus_rdata[31:31] = ints0_p7_edge_high;
                end
                12'h234: begin
                    bus_rdata[0:0] = ints1_p8_level_low;
                    bus_rdata[1:1] = ints1_p8_level_high;
                    bus_rdata[2:2] = ints1_p8_edge_low;
                    bus_rdata[3:3] = ints1_p8_edge_high;
                    bus_rdata[4:4] = ints1_p9_level_low;
                    bus_rdata[5:5] = ints1_p9_level_high;
                    bus_rdata[6:6] = ints1_p9_edge_low;
                    bus_rdata[7:7] = ints1_p9_edge_high;
                    bus_rdata[8:8] = ints1_p10_level_low;
                    bus_rdata[9:9] = ints1_p10_level_high;
                    bus_rdata[10:10] = ints1_p10_edge_low;
                    bus_rdata[11:11] = ints1_p10_edge_high;
                    bus_rdata[12:12] = ints1_p11_level_low;
                    bus_rdata[13:13] = ints1_p11_level_high;
                    bus_rdata[14:14] = ints1_p11_edge_low;
                    bus_rdata[15:15] = ints1_p11_edge_high;
                    bus_rdata[16:16] = ints1_p12_level_low;
                    bus_rdata[17:17] = ints1_p12_level_high;
                    bus_rdata[18:18] = ints1_p12_edge_low;
                    bus_rdata[19:19] = ints1_p12_edge_high;
                    bus_rdata[20:20] = ints1_p13_level_low;
                    bus_rdata[21:21] = ints1_p13_level_high;
                    bus_rdata[22:22] = ints1_p13_edge_low;
                    bus_rdata[23:23] = ints1_p13_edge_high;
                    bus_rdata[24:24] = ints1_p14_level_low;
                    bus_rdata[25:25] = ints1_p14_level_high;
                    bus_rdata[26:26] = ints1_p14_edge_low;
                    bus_rdata[27:27] = ints1_p14_edge_high;
                    bus_rdata[28:28] = 1'b0;   // INTS1.P15_LEVEL_LOW const
                    bus_rdata[29:29] = 1'b0;   // INTS1.P15_LEVEL_HIGH const
                    bus_rdata[30:30] = 1'b0;   // INTS1.P15_EDGE_LOW const
                    bus_rdata[31:31] = 1'b0;   // INTS1.P15_EDGE_HIGH const
                end
                12'h238: begin
                    bus_rdata[0:0] = 1'b0;   // INTS2.P16_LEVEL_LOW const
                    bus_rdata[1:1] = 1'b0;   // INTS2.P16_LEVEL_HIGH const
                    bus_rdata[2:2] = 1'b0;   // INTS2.P16_EDGE_LOW const
                    bus_rdata[3:3] = 1'b0;   // INTS2.P16_EDGE_HIGH const
                    bus_rdata[4:4] = 1'b0;   // INTS2.P17_LEVEL_LOW const
                    bus_rdata[5:5] = 1'b0;   // INTS2.P17_LEVEL_HIGH const
                    bus_rdata[6:6] = 1'b0;   // INTS2.P17_EDGE_LOW const
                    bus_rdata[7:7] = 1'b0;   // INTS2.P17_EDGE_HIGH const
                    bus_rdata[8:8] = 1'b0;   // INTS2.P18_LEVEL_LOW const
                    bus_rdata[9:9] = 1'b0;   // INTS2.P18_LEVEL_HIGH const
                    bus_rdata[10:10] = 1'b0;   // INTS2.P18_EDGE_LOW const
                    bus_rdata[11:11] = 1'b0;   // INTS2.P18_EDGE_HIGH const
                    bus_rdata[12:12] = ints2_p19_level_low;
                    bus_rdata[13:13] = ints2_p19_level_high;
                    bus_rdata[14:14] = ints2_p19_edge_low;
                    bus_rdata[15:15] = ints2_p19_edge_high;
                    bus_rdata[16:16] = ints2_p20_level_low;
                    bus_rdata[17:17] = ints2_p20_level_high;
                    bus_rdata[18:18] = ints2_p20_edge_low;
                    bus_rdata[19:19] = ints2_p20_edge_high;
                    bus_rdata[20:20] = ints2_p21_level_low;
                    bus_rdata[21:21] = ints2_p21_level_high;
                    bus_rdata[22:22] = ints2_p21_edge_low;
                    bus_rdata[23:23] = ints2_p21_edge_high;
                    bus_rdata[24:24] = ints2_p22_level_low;
                    bus_rdata[25:25] = ints2_p22_level_high;
                    bus_rdata[26:26] = ints2_p22_edge_low;
                    bus_rdata[27:27] = ints2_p22_edge_high;
                    bus_rdata[28:28] = ints2_p23_level_low;
                    bus_rdata[29:29] = ints2_p23_level_high;
                    bus_rdata[30:30] = ints2_p23_edge_low;
                    bus_rdata[31:31] = ints2_p23_edge_high;
                end
                12'h23C: begin
                    bus_rdata[0:0] = ints3_p24_level_low;
                    bus_rdata[1:1] = ints3_p24_level_high;
                    bus_rdata[2:2] = ints3_p24_edge_low;
                    bus_rdata[3:3] = ints3_p24_edge_high;
                    bus_rdata[4:4] = ints3_p25_level_low;
                    bus_rdata[5:5] = ints3_p25_level_high;
                    bus_rdata[6:6] = ints3_p25_edge_low;
                    bus_rdata[7:7] = ints3_p25_edge_high;
                    bus_rdata[8:8] = ints3_p26_level_low;
                    bus_rdata[9:9] = ints3_p26_level_high;
                    bus_rdata[10:10] = ints3_p26_edge_low;
                    bus_rdata[11:11] = ints3_p26_edge_high;
                    bus_rdata[12:12] = ints3_p27_level_low;
                    bus_rdata[13:13] = ints3_p27_level_high;
                    bus_rdata[14:14] = ints3_p27_edge_low;
                    bus_rdata[15:15] = ints3_p27_edge_high;
                    bus_rdata[16:16] = ints3_p28_level_low;
                    bus_rdata[17:17] = ints3_p28_level_high;
                    bus_rdata[18:18] = ints3_p28_edge_low;
                    bus_rdata[19:19] = ints3_p28_edge_high;
                    bus_rdata[20:20] = ints3_p29_level_low;
                    bus_rdata[21:21] = ints3_p29_level_high;
                    bus_rdata[22:22] = ints3_p29_edge_low;
                    bus_rdata[23:23] = ints3_p29_edge_high;
                    bus_rdata[24:24] = ints3_p30_level_low;
                    bus_rdata[25:25] = ints3_p30_level_high;
                    bus_rdata[26:26] = ints3_p30_edge_low;
                    bus_rdata[27:27] = ints3_p30_edge_high;
                    bus_rdata[28:28] = ints3_p31_level_low;
                    bus_rdata[29:29] = ints3_p31_level_high;
                    bus_rdata[30:30] = ints3_p31_edge_low;
                    bus_rdata[31:31] = ints3_p31_edge_high;
                end
                12'h240: begin
                    bus_rdata[0:0] = ints4_p32_level_low;
                    bus_rdata[1:1] = ints4_p32_level_high;
                    bus_rdata[2:2] = ints4_p32_edge_low;
                    bus_rdata[3:3] = ints4_p32_edge_high;
                    bus_rdata[4:4] = ints4_p33_level_low;
                    bus_rdata[5:5] = ints4_p33_level_high;
                    bus_rdata[6:6] = ints4_p33_edge_low;
                    bus_rdata[7:7] = ints4_p33_edge_high;
                    bus_rdata[8:8] = ints4_p34_level_low;
                    bus_rdata[9:9] = ints4_p34_level_high;
                    bus_rdata[10:10] = ints4_p34_edge_low;
                    bus_rdata[11:11] = ints4_p34_edge_high;
                    bus_rdata[12:12] = ints4_p35_level_low;
                    bus_rdata[13:13] = ints4_p35_level_high;
                    bus_rdata[14:14] = ints4_p35_edge_low;
                    bus_rdata[15:15] = ints4_p35_edge_high;
                    bus_rdata[16:16] = 1'b0;   // INTS4.P36_LEVEL_LOW const
                    bus_rdata[17:17] = 1'b0;   // INTS4.P36_LEVEL_HIGH const
                    bus_rdata[18:18] = 1'b0;   // INTS4.P36_EDGE_LOW const
                    bus_rdata[19:19] = 1'b0;   // INTS4.P36_EDGE_HIGH const
                    bus_rdata[20:20] = 1'b0;   // INTS4.P37_LEVEL_LOW const
                    bus_rdata[21:21] = 1'b0;   // INTS4.P37_LEVEL_HIGH const
                    bus_rdata[22:22] = 1'b0;   // INTS4.P37_EDGE_LOW const
                    bus_rdata[23:23] = 1'b0;   // INTS4.P37_EDGE_HIGH const
                    bus_rdata[24:24] = 1'b0;   // INTS4.P38_LEVEL_LOW const
                    bus_rdata[25:25] = 1'b0;   // INTS4.P38_LEVEL_HIGH const
                    bus_rdata[26:26] = 1'b0;   // INTS4.P38_EDGE_LOW const
                    bus_rdata[27:27] = 1'b0;   // INTS4.P38_EDGE_HIGH const
                    bus_rdata[28:28] = 1'b0;   // INTS4.P39_LEVEL_LOW const
                    bus_rdata[29:29] = 1'b0;   // INTS4.P39_LEVEL_HIGH const
                    bus_rdata[30:30] = 1'b0;   // INTS4.P39_EDGE_LOW const
                    bus_rdata[31:31] = 1'b0;   // INTS4.P39_EDGE_HIGH const
                end
                12'h244: begin
                    bus_rdata[0:0] = 1'b0;   // INTS5.P40_LEVEL_LOW const
                    bus_rdata[1:1] = 1'b0;   // INTS5.P40_LEVEL_HIGH const
                    bus_rdata[2:2] = 1'b0;   // INTS5.P40_EDGE_LOW const
                    bus_rdata[3:3] = 1'b0;   // INTS5.P40_EDGE_HIGH const
                    bus_rdata[4:4] = 1'b0;   // INTS5.P41_LEVEL_LOW const
                    bus_rdata[5:5] = 1'b0;   // INTS5.P41_LEVEL_HIGH const
                    bus_rdata[6:6] = 1'b0;   // INTS5.P41_EDGE_LOW const
                    bus_rdata[7:7] = 1'b0;   // INTS5.P41_EDGE_HIGH const
                    bus_rdata[8:8] = 1'b0;   // INTS5.P42_LEVEL_LOW const
                    bus_rdata[9:9] = 1'b0;   // INTS5.P42_LEVEL_HIGH const
                    bus_rdata[10:10] = 1'b0;   // INTS5.P42_EDGE_LOW const
                    bus_rdata[11:11] = 1'b0;   // INTS5.P42_EDGE_HIGH const
                    bus_rdata[12:12] = ints5_p43_level_low;
                    bus_rdata[13:13] = ints5_p43_level_high;
                    bus_rdata[14:14] = ints5_p43_edge_low;
                    bus_rdata[15:15] = ints5_p43_edge_high;
                end
                default: ;
            endcase
        end
    end

    // Bus signals nothing in this zone reads, read here on purpose
    wire _unused = &{1'b0, paddr[31:12], paddr[1:0]};

    // pad_in seen on clk through two flops
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pad_in_meta <= {PINS{1'b0}};
            pad_in_sync <= {PINS{1'b0}};
        end else begin
            pad_in_meta <= pad_in;
            pad_in_sync <= pad_in_meta;
        end
    end

    // sync_ready: the chain holds two real samples
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) sync_cnt <= 2'd0;
        else if (!sync_cnt[1]) sync_cnt <= sync_cnt + 2'd1;
    end
    assign sync_ready = sync_cnt[1];

    // INOVER: the pad as every reader sees it
    assign pad_in_ov[0] = (ctrl0_inover[1] ? ctrl0_inover[0] : (pad_in[0] ^ ctrl0_inover[0]));
    assign pad_in_sync_ov[0] = (ctrl0_inover[1] ? ctrl0_inover[0] : (pad_in_sync[0] ^ ctrl0_inover[0]));
    assign pad_in_ov[1] = (ctrl1_inover[1] ? ctrl1_inover[0] : (pad_in[1] ^ ctrl1_inover[0]));
    assign pad_in_sync_ov[1] = (ctrl1_inover[1] ? ctrl1_inover[0] : (pad_in_sync[1] ^ ctrl1_inover[0]));
    assign pad_in_ov[2] = (ctrl2_inover[1] ? ctrl2_inover[0] : (pad_in[2] ^ ctrl2_inover[0]));
    assign pad_in_sync_ov[2] = (ctrl2_inover[1] ? ctrl2_inover[0] : (pad_in_sync[2] ^ ctrl2_inover[0]));
    assign pad_in_ov[3] = (ctrl3_inover[1] ? ctrl3_inover[0] : (pad_in[3] ^ ctrl3_inover[0]));
    assign pad_in_sync_ov[3] = (ctrl3_inover[1] ? ctrl3_inover[0] : (pad_in_sync[3] ^ ctrl3_inover[0]));
    assign pad_in_ov[4] = (ctrl4_inover[1] ? ctrl4_inover[0] : (pad_in[4] ^ ctrl4_inover[0]));
    assign pad_in_sync_ov[4] = (ctrl4_inover[1] ? ctrl4_inover[0] : (pad_in_sync[4] ^ ctrl4_inover[0]));
    assign pad_in_ov[5] = (ctrl5_inover[1] ? ctrl5_inover[0] : (pad_in[5] ^ ctrl5_inover[0]));
    assign pad_in_sync_ov[5] = (ctrl5_inover[1] ? ctrl5_inover[0] : (pad_in_sync[5] ^ ctrl5_inover[0]));
    assign pad_in_ov[6] = (ctrl6_inover[1] ? ctrl6_inover[0] : (pad_in[6] ^ ctrl6_inover[0]));
    assign pad_in_sync_ov[6] = (ctrl6_inover[1] ? ctrl6_inover[0] : (pad_in_sync[6] ^ ctrl6_inover[0]));
    assign pad_in_ov[7] = (ctrl7_inover[1] ? ctrl7_inover[0] : (pad_in[7] ^ ctrl7_inover[0]));
    assign pad_in_sync_ov[7] = (ctrl7_inover[1] ? ctrl7_inover[0] : (pad_in_sync[7] ^ ctrl7_inover[0]));
    assign pad_in_ov[8] = (ctrl8_inover[1] ? ctrl8_inover[0] : (pad_in[8] ^ ctrl8_inover[0]));
    assign pad_in_sync_ov[8] = (ctrl8_inover[1] ? ctrl8_inover[0] : (pad_in_sync[8] ^ ctrl8_inover[0]));
    assign pad_in_ov[9] = (ctrl9_inover[1] ? ctrl9_inover[0] : (pad_in[9] ^ ctrl9_inover[0]));
    assign pad_in_sync_ov[9] = (ctrl9_inover[1] ? ctrl9_inover[0] : (pad_in_sync[9] ^ ctrl9_inover[0]));
    assign pad_in_ov[10] = (ctrl10_inover[1] ? ctrl10_inover[0] : (pad_in[10] ^ ctrl10_inover[0]));
    assign pad_in_sync_ov[10] = (ctrl10_inover[1] ? ctrl10_inover[0] : (pad_in_sync[10] ^ ctrl10_inover[0]));
    assign pad_in_ov[11] = (ctrl11_inover[1] ? ctrl11_inover[0] : (pad_in[11] ^ ctrl11_inover[0]));
    assign pad_in_sync_ov[11] = (ctrl11_inover[1] ? ctrl11_inover[0] : (pad_in_sync[11] ^ ctrl11_inover[0]));
    assign pad_in_ov[12] = (ctrl12_inover[1] ? ctrl12_inover[0] : (pad_in[12] ^ ctrl12_inover[0]));
    assign pad_in_sync_ov[12] = (ctrl12_inover[1] ? ctrl12_inover[0] : (pad_in_sync[12] ^ ctrl12_inover[0]));
    assign pad_in_ov[13] = (ctrl13_inover[1] ? ctrl13_inover[0] : (pad_in[13] ^ ctrl13_inover[0]));
    assign pad_in_sync_ov[13] = (ctrl13_inover[1] ? ctrl13_inover[0] : (pad_in_sync[13] ^ ctrl13_inover[0]));
    assign pad_in_ov[14] = (ctrl14_inover[1] ? ctrl14_inover[0] : (pad_in[14] ^ ctrl14_inover[0]));
    assign pad_in_sync_ov[14] = (ctrl14_inover[1] ? ctrl14_inover[0] : (pad_in_sync[14] ^ ctrl14_inover[0]));
    assign pad_in_ov[15] = pad_in[15];
    assign pad_in_sync_ov[15] = pad_in_sync[15];
    assign pad_in_ov[16] = pad_in[16];
    assign pad_in_sync_ov[16] = pad_in_sync[16];
    assign pad_in_ov[17] = pad_in[17];
    assign pad_in_sync_ov[17] = pad_in_sync[17];
    assign pad_in_ov[18] = pad_in[18];
    assign pad_in_sync_ov[18] = pad_in_sync[18];
    assign pad_in_ov[19] = (ctrl19_inover[1] ? ctrl19_inover[0] : (pad_in[19] ^ ctrl19_inover[0]));
    assign pad_in_sync_ov[19] = (ctrl19_inover[1] ? ctrl19_inover[0] : (pad_in_sync[19] ^ ctrl19_inover[0]));
    assign pad_in_ov[20] = (ctrl20_inover[1] ? ctrl20_inover[0] : (pad_in[20] ^ ctrl20_inover[0]));
    assign pad_in_sync_ov[20] = (ctrl20_inover[1] ? ctrl20_inover[0] : (pad_in_sync[20] ^ ctrl20_inover[0]));
    assign pad_in_ov[21] = (ctrl21_inover[1] ? ctrl21_inover[0] : (pad_in[21] ^ ctrl21_inover[0]));
    assign pad_in_sync_ov[21] = (ctrl21_inover[1] ? ctrl21_inover[0] : (pad_in_sync[21] ^ ctrl21_inover[0]));
    assign pad_in_ov[22] = (ctrl22_inover[1] ? ctrl22_inover[0] : (pad_in[22] ^ ctrl22_inover[0]));
    assign pad_in_sync_ov[22] = (ctrl22_inover[1] ? ctrl22_inover[0] : (pad_in_sync[22] ^ ctrl22_inover[0]));
    assign pad_in_ov[23] = (ctrl23_inover[1] ? ctrl23_inover[0] : (pad_in[23] ^ ctrl23_inover[0]));
    assign pad_in_sync_ov[23] = (ctrl23_inover[1] ? ctrl23_inover[0] : (pad_in_sync[23] ^ ctrl23_inover[0]));
    assign pad_in_ov[24] = (ctrl24_inover[1] ? ctrl24_inover[0] : (pad_in[24] ^ ctrl24_inover[0]));
    assign pad_in_sync_ov[24] = (ctrl24_inover[1] ? ctrl24_inover[0] : (pad_in_sync[24] ^ ctrl24_inover[0]));
    assign pad_in_ov[25] = (ctrl25_inover[1] ? ctrl25_inover[0] : (pad_in[25] ^ ctrl25_inover[0]));
    assign pad_in_sync_ov[25] = (ctrl25_inover[1] ? ctrl25_inover[0] : (pad_in_sync[25] ^ ctrl25_inover[0]));
    assign pad_in_ov[26] = (ctrl26_inover[1] ? ctrl26_inover[0] : (pad_in[26] ^ ctrl26_inover[0]));
    assign pad_in_sync_ov[26] = (ctrl26_inover[1] ? ctrl26_inover[0] : (pad_in_sync[26] ^ ctrl26_inover[0]));
    assign pad_in_ov[27] = (ctrl27_inover[1] ? ctrl27_inover[0] : (pad_in[27] ^ ctrl27_inover[0]));
    assign pad_in_sync_ov[27] = (ctrl27_inover[1] ? ctrl27_inover[0] : (pad_in_sync[27] ^ ctrl27_inover[0]));
    assign pad_in_ov[28] = (ctrl28_inover[1] ? ctrl28_inover[0] : (pad_in[28] ^ ctrl28_inover[0]));
    assign pad_in_sync_ov[28] = (ctrl28_inover[1] ? ctrl28_inover[0] : (pad_in_sync[28] ^ ctrl28_inover[0]));
    assign pad_in_ov[29] = (ctrl29_inover[1] ? ctrl29_inover[0] : (pad_in[29] ^ ctrl29_inover[0]));
    assign pad_in_sync_ov[29] = (ctrl29_inover[1] ? ctrl29_inover[0] : (pad_in_sync[29] ^ ctrl29_inover[0]));
    assign pad_in_ov[30] = (ctrl30_inover[1] ? ctrl30_inover[0] : (pad_in[30] ^ ctrl30_inover[0]));
    assign pad_in_sync_ov[30] = (ctrl30_inover[1] ? ctrl30_inover[0] : (pad_in_sync[30] ^ ctrl30_inover[0]));
    assign pad_in_ov[31] = (ctrl31_inover[1] ? ctrl31_inover[0] : (pad_in[31] ^ ctrl31_inover[0]));
    assign pad_in_sync_ov[31] = (ctrl31_inover[1] ? ctrl31_inover[0] : (pad_in_sync[31] ^ ctrl31_inover[0]));
    assign pad_in_ov[32] = (ctrl32_inover[1] ? ctrl32_inover[0] : (pad_in[32] ^ ctrl32_inover[0]));
    assign pad_in_sync_ov[32] = (ctrl32_inover[1] ? ctrl32_inover[0] : (pad_in_sync[32] ^ ctrl32_inover[0]));
    assign pad_in_ov[33] = (ctrl33_inover[1] ? ctrl33_inover[0] : (pad_in[33] ^ ctrl33_inover[0]));
    assign pad_in_sync_ov[33] = (ctrl33_inover[1] ? ctrl33_inover[0] : (pad_in_sync[33] ^ ctrl33_inover[0]));
    assign pad_in_ov[34] = (ctrl34_inover[1] ? ctrl34_inover[0] : (pad_in[34] ^ ctrl34_inover[0]));
    assign pad_in_sync_ov[34] = (ctrl34_inover[1] ? ctrl34_inover[0] : (pad_in_sync[34] ^ ctrl34_inover[0]));
    assign pad_in_ov[35] = (ctrl35_inover[1] ? ctrl35_inover[0] : (pad_in[35] ^ ctrl35_inover[0]));
    assign pad_in_sync_ov[35] = (ctrl35_inover[1] ? ctrl35_inover[0] : (pad_in_sync[35] ^ ctrl35_inover[0]));
    assign pad_in_ov[36] = pad_in[36];
    assign pad_in_sync_ov[36] = pad_in_sync[36];
    assign pad_in_ov[37] = pad_in[37];
    assign pad_in_sync_ov[37] = pad_in_sync[37];
    assign pad_in_ov[38] = pad_in[38];
    assign pad_in_sync_ov[38] = pad_in_sync[38];
    assign pad_in_ov[39] = pad_in[39];
    assign pad_in_sync_ov[39] = pad_in_sync[39];
    assign pad_in_ov[40] = pad_in[40];
    assign pad_in_sync_ov[40] = pad_in_sync[40];
    assign pad_in_ov[41] = pad_in[41];
    assign pad_in_sync_ov[41] = pad_in_sync[41];
    assign pad_in_ov[42] = pad_in[42];
    assign pad_in_sync_ov[42] = pad_in_sync[42];
    assign pad_in_ov[43] = (ctrl43_inover[1] ? ctrl43_inover[0] : (pad_in[43] ^ ctrl43_inover[0]));
    assign pad_in_sync_ov[43] = (ctrl43_inover[1] ? ctrl43_inover[0] : (pad_in_sync[43] ^ ctrl43_inover[0]));

    // IN: the synchronized level of each pad
    assign in0_p0 = pad_in_sync_ov[0];
    assign in0_p1 = pad_in_sync_ov[1];
    assign in0_p2 = pad_in_sync_ov[2];
    assign in0_p3 = pad_in_sync_ov[3];
    assign in0_p4 = pad_in_sync_ov[4];
    assign in0_p5 = pad_in_sync_ov[5];
    assign in0_p6 = pad_in_sync_ov[6];
    assign in0_p7 = pad_in_sync_ov[7];
    assign in0_p8 = pad_in_sync_ov[8];
    assign in0_p9 = pad_in_sync_ov[9];
    assign in0_p10 = pad_in_sync_ov[10];
    assign in0_p11 = pad_in_sync_ov[11];
    assign in0_p12 = pad_in_sync_ov[12];
    assign in0_p13 = pad_in_sync_ov[13];
    assign in0_p14 = pad_in_sync_ov[14];
    assign in0_p16 = pad_in_sync_ov[16];
    assign in0_p17 = pad_in_sync_ov[17];
    assign in0_p18 = pad_in_sync_ov[18];
    assign in0_p19 = pad_in_sync_ov[19];
    assign in0_p20 = pad_in_sync_ov[20];
    assign in0_p21 = pad_in_sync_ov[21];
    assign in0_p22 = pad_in_sync_ov[22];
    assign in0_p23 = pad_in_sync_ov[23];
    assign in0_p24 = pad_in_sync_ov[24];
    assign in0_p25 = pad_in_sync_ov[25];
    assign in0_p26 = pad_in_sync_ov[26];
    assign in0_p27 = pad_in_sync_ov[27];
    assign in0_p28 = pad_in_sync_ov[28];
    assign in0_p29 = pad_in_sync_ov[29];
    assign in0_p30 = pad_in_sync_ov[30];
    assign in0_p31 = pad_in_sync_ov[31];
    assign in1_p32 = pad_in_sync_ov[32];
    assign in1_p33 = pad_in_sync_ov[33];
    assign in1_p34 = pad_in_sync_ov[34];
    assign in1_p35 = pad_in_sync_ov[35];
    assign in1_p36 = pad_in_sync_ov[36];
    assign in1_p37 = pad_in_sync_ov[37];
    assign in1_p39 = pad_in_sync_ov[39];
    assign in1_p40 = pad_in_sync_ov[40];
    assign in1_p41 = pad_in_sync_ov[41];
    assign in1_p42 = pad_in_sync_ov[42];
    assign in1_p43 = pad_in_sync_ov[43];

    // Pad interrupts: detectors, masked status and pad_irq
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pad_in_prev <= {PINS{1'b0}};
            pad_prev_ok <= 1'b0;
        end else begin
            pad_in_prev <= pad_in_sync_ov;
            pad_prev_ok <= sync_ready;
        end
    end
    wire pad_edge_ok = sync_ready && pad_prev_ok;  // the chain and the previous sample are real: no edge from the reset state

    // pin 0
    assign intr0_p0_level_low = ~pad_in_sync_ov[0];
    assign intr0_p0_level_high = pad_in_sync_ov[0];
    assign intr0_p0_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[0] & pad_in_prev[0];
    assign intr0_p0_edge_high_set = pad_edge_ok & pad_in_sync_ov[0] & ~pad_in_prev[0];
    assign ints0_p0_level_low = intr0_p0_level_low & inte0_p0_level_low;
    assign ints0_p0_level_high = intr0_p0_level_high & inte0_p0_level_high;
    assign ints0_p0_edge_low = intr0_p0_edge_low & inte0_p0_edge_low;
    assign ints0_p0_edge_high = intr0_p0_edge_high & inte0_p0_edge_high;
    assign pad_irq[0] = ints0_p0_level_low | ints0_p0_level_high | ints0_p0_edge_low | ints0_p0_edge_high;

    // pin 1
    assign intr0_p1_level_low = ~pad_in_sync_ov[1];
    assign intr0_p1_level_high = pad_in_sync_ov[1];
    assign intr0_p1_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[1] & pad_in_prev[1];
    assign intr0_p1_edge_high_set = pad_edge_ok & pad_in_sync_ov[1] & ~pad_in_prev[1];
    assign ints0_p1_level_low = intr0_p1_level_low & inte0_p1_level_low;
    assign ints0_p1_level_high = intr0_p1_level_high & inte0_p1_level_high;
    assign ints0_p1_edge_low = intr0_p1_edge_low & inte0_p1_edge_low;
    assign ints0_p1_edge_high = intr0_p1_edge_high & inte0_p1_edge_high;
    assign pad_irq[1] = ints0_p1_level_low | ints0_p1_level_high | ints0_p1_edge_low | ints0_p1_edge_high;

    // pin 2
    assign intr0_p2_level_low = ~pad_in_sync_ov[2];
    assign intr0_p2_level_high = pad_in_sync_ov[2];
    assign intr0_p2_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[2] & pad_in_prev[2];
    assign intr0_p2_edge_high_set = pad_edge_ok & pad_in_sync_ov[2] & ~pad_in_prev[2];
    assign ints0_p2_level_low = intr0_p2_level_low & inte0_p2_level_low;
    assign ints0_p2_level_high = intr0_p2_level_high & inte0_p2_level_high;
    assign ints0_p2_edge_low = intr0_p2_edge_low & inte0_p2_edge_low;
    assign ints0_p2_edge_high = intr0_p2_edge_high & inte0_p2_edge_high;
    assign pad_irq[2] = ints0_p2_level_low | ints0_p2_level_high | ints0_p2_edge_low | ints0_p2_edge_high;

    // pin 3
    assign intr0_p3_level_low = ~pad_in_sync_ov[3];
    assign intr0_p3_level_high = pad_in_sync_ov[3];
    assign intr0_p3_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[3] & pad_in_prev[3];
    assign intr0_p3_edge_high_set = pad_edge_ok & pad_in_sync_ov[3] & ~pad_in_prev[3];
    assign ints0_p3_level_low = intr0_p3_level_low & inte0_p3_level_low;
    assign ints0_p3_level_high = intr0_p3_level_high & inte0_p3_level_high;
    assign ints0_p3_edge_low = intr0_p3_edge_low & inte0_p3_edge_low;
    assign ints0_p3_edge_high = intr0_p3_edge_high & inte0_p3_edge_high;
    assign pad_irq[3] = ints0_p3_level_low | ints0_p3_level_high | ints0_p3_edge_low | ints0_p3_edge_high;

    // pin 4
    assign intr0_p4_level_low = ~pad_in_sync_ov[4];
    assign intr0_p4_level_high = pad_in_sync_ov[4];
    assign intr0_p4_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[4] & pad_in_prev[4];
    assign intr0_p4_edge_high_set = pad_edge_ok & pad_in_sync_ov[4] & ~pad_in_prev[4];
    assign ints0_p4_level_low = intr0_p4_level_low & inte0_p4_level_low;
    assign ints0_p4_level_high = intr0_p4_level_high & inte0_p4_level_high;
    assign ints0_p4_edge_low = intr0_p4_edge_low & inte0_p4_edge_low;
    assign ints0_p4_edge_high = intr0_p4_edge_high & inte0_p4_edge_high;
    assign pad_irq[4] = ints0_p4_level_low | ints0_p4_level_high | ints0_p4_edge_low | ints0_p4_edge_high;

    // pin 5
    assign intr0_p5_level_low = ~pad_in_sync_ov[5];
    assign intr0_p5_level_high = pad_in_sync_ov[5];
    assign intr0_p5_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[5] & pad_in_prev[5];
    assign intr0_p5_edge_high_set = pad_edge_ok & pad_in_sync_ov[5] & ~pad_in_prev[5];
    assign ints0_p5_level_low = intr0_p5_level_low & inte0_p5_level_low;
    assign ints0_p5_level_high = intr0_p5_level_high & inte0_p5_level_high;
    assign ints0_p5_edge_low = intr0_p5_edge_low & inte0_p5_edge_low;
    assign ints0_p5_edge_high = intr0_p5_edge_high & inte0_p5_edge_high;
    assign pad_irq[5] = ints0_p5_level_low | ints0_p5_level_high | ints0_p5_edge_low | ints0_p5_edge_high;

    // pin 6
    assign intr0_p6_level_low = ~pad_in_sync_ov[6];
    assign intr0_p6_level_high = pad_in_sync_ov[6];
    assign intr0_p6_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[6] & pad_in_prev[6];
    assign intr0_p6_edge_high_set = pad_edge_ok & pad_in_sync_ov[6] & ~pad_in_prev[6];
    assign ints0_p6_level_low = intr0_p6_level_low & inte0_p6_level_low;
    assign ints0_p6_level_high = intr0_p6_level_high & inte0_p6_level_high;
    assign ints0_p6_edge_low = intr0_p6_edge_low & inte0_p6_edge_low;
    assign ints0_p6_edge_high = intr0_p6_edge_high & inte0_p6_edge_high;
    assign pad_irq[6] = ints0_p6_level_low | ints0_p6_level_high | ints0_p6_edge_low | ints0_p6_edge_high;

    // pin 7
    assign intr0_p7_level_low = ~pad_in_sync_ov[7];
    assign intr0_p7_level_high = pad_in_sync_ov[7];
    assign intr0_p7_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[7] & pad_in_prev[7];
    assign intr0_p7_edge_high_set = pad_edge_ok & pad_in_sync_ov[7] & ~pad_in_prev[7];
    assign ints0_p7_level_low = intr0_p7_level_low & inte0_p7_level_low;
    assign ints0_p7_level_high = intr0_p7_level_high & inte0_p7_level_high;
    assign ints0_p7_edge_low = intr0_p7_edge_low & inte0_p7_edge_low;
    assign ints0_p7_edge_high = intr0_p7_edge_high & inte0_p7_edge_high;
    assign pad_irq[7] = ints0_p7_level_low | ints0_p7_level_high | ints0_p7_edge_low | ints0_p7_edge_high;

    // pin 8
    assign intr1_p8_level_low = ~pad_in_sync_ov[8];
    assign intr1_p8_level_high = pad_in_sync_ov[8];
    assign intr1_p8_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[8] & pad_in_prev[8];
    assign intr1_p8_edge_high_set = pad_edge_ok & pad_in_sync_ov[8] & ~pad_in_prev[8];
    assign ints1_p8_level_low = intr1_p8_level_low & inte1_p8_level_low;
    assign ints1_p8_level_high = intr1_p8_level_high & inte1_p8_level_high;
    assign ints1_p8_edge_low = intr1_p8_edge_low & inte1_p8_edge_low;
    assign ints1_p8_edge_high = intr1_p8_edge_high & inte1_p8_edge_high;
    assign pad_irq[8] = ints1_p8_level_low | ints1_p8_level_high | ints1_p8_edge_low | ints1_p8_edge_high;

    // pin 9
    assign intr1_p9_level_low = ~pad_in_sync_ov[9];
    assign intr1_p9_level_high = pad_in_sync_ov[9];
    assign intr1_p9_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[9] & pad_in_prev[9];
    assign intr1_p9_edge_high_set = pad_edge_ok & pad_in_sync_ov[9] & ~pad_in_prev[9];
    assign ints1_p9_level_low = intr1_p9_level_low & inte1_p9_level_low;
    assign ints1_p9_level_high = intr1_p9_level_high & inte1_p9_level_high;
    assign ints1_p9_edge_low = intr1_p9_edge_low & inte1_p9_edge_low;
    assign ints1_p9_edge_high = intr1_p9_edge_high & inte1_p9_edge_high;
    assign pad_irq[9] = ints1_p9_level_low | ints1_p9_level_high | ints1_p9_edge_low | ints1_p9_edge_high;

    // pin 10
    assign intr1_p10_level_low = ~pad_in_sync_ov[10];
    assign intr1_p10_level_high = pad_in_sync_ov[10];
    assign intr1_p10_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[10] & pad_in_prev[10];
    assign intr1_p10_edge_high_set = pad_edge_ok & pad_in_sync_ov[10] & ~pad_in_prev[10];
    assign ints1_p10_level_low = intr1_p10_level_low & inte1_p10_level_low;
    assign ints1_p10_level_high = intr1_p10_level_high & inte1_p10_level_high;
    assign ints1_p10_edge_low = intr1_p10_edge_low & inte1_p10_edge_low;
    assign ints1_p10_edge_high = intr1_p10_edge_high & inte1_p10_edge_high;
    assign pad_irq[10] = ints1_p10_level_low | ints1_p10_level_high | ints1_p10_edge_low | ints1_p10_edge_high;

    // pin 11
    assign intr1_p11_level_low = ~pad_in_sync_ov[11];
    assign intr1_p11_level_high = pad_in_sync_ov[11];
    assign intr1_p11_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[11] & pad_in_prev[11];
    assign intr1_p11_edge_high_set = pad_edge_ok & pad_in_sync_ov[11] & ~pad_in_prev[11];
    assign ints1_p11_level_low = intr1_p11_level_low & inte1_p11_level_low;
    assign ints1_p11_level_high = intr1_p11_level_high & inte1_p11_level_high;
    assign ints1_p11_edge_low = intr1_p11_edge_low & inte1_p11_edge_low;
    assign ints1_p11_edge_high = intr1_p11_edge_high & inte1_p11_edge_high;
    assign pad_irq[11] = ints1_p11_level_low | ints1_p11_level_high | ints1_p11_edge_low | ints1_p11_edge_high;

    // pin 12
    assign intr1_p12_level_low = ~pad_in_sync_ov[12];
    assign intr1_p12_level_high = pad_in_sync_ov[12];
    assign intr1_p12_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[12] & pad_in_prev[12];
    assign intr1_p12_edge_high_set = pad_edge_ok & pad_in_sync_ov[12] & ~pad_in_prev[12];
    assign ints1_p12_level_low = intr1_p12_level_low & inte1_p12_level_low;
    assign ints1_p12_level_high = intr1_p12_level_high & inte1_p12_level_high;
    assign ints1_p12_edge_low = intr1_p12_edge_low & inte1_p12_edge_low;
    assign ints1_p12_edge_high = intr1_p12_edge_high & inte1_p12_edge_high;
    assign pad_irq[12] = ints1_p12_level_low | ints1_p12_level_high | ints1_p12_edge_low | ints1_p12_edge_high;

    // pin 13
    assign intr1_p13_level_low = ~pad_in_sync_ov[13];
    assign intr1_p13_level_high = pad_in_sync_ov[13];
    assign intr1_p13_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[13] & pad_in_prev[13];
    assign intr1_p13_edge_high_set = pad_edge_ok & pad_in_sync_ov[13] & ~pad_in_prev[13];
    assign ints1_p13_level_low = intr1_p13_level_low & inte1_p13_level_low;
    assign ints1_p13_level_high = intr1_p13_level_high & inte1_p13_level_high;
    assign ints1_p13_edge_low = intr1_p13_edge_low & inte1_p13_edge_low;
    assign ints1_p13_edge_high = intr1_p13_edge_high & inte1_p13_edge_high;
    assign pad_irq[13] = ints1_p13_level_low | ints1_p13_level_high | ints1_p13_edge_low | ints1_p13_edge_high;

    // pin 14
    assign intr1_p14_level_low = ~pad_in_sync_ov[14];
    assign intr1_p14_level_high = pad_in_sync_ov[14];
    assign intr1_p14_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[14] & pad_in_prev[14];
    assign intr1_p14_edge_high_set = pad_edge_ok & pad_in_sync_ov[14] & ~pad_in_prev[14];
    assign ints1_p14_level_low = intr1_p14_level_low & inte1_p14_level_low;
    assign ints1_p14_level_high = intr1_p14_level_high & inte1_p14_level_high;
    assign ints1_p14_edge_low = intr1_p14_edge_low & inte1_p14_edge_low;
    assign ints1_p14_edge_high = intr1_p14_edge_high & inte1_p14_edge_high;
    assign pad_irq[14] = ints1_p14_level_low | ints1_p14_level_high | ints1_p14_edge_low | ints1_p14_edge_high;
    assign pad_irq[15] = 1'b0;  // pin 15 has no detector
    assign pad_irq[16] = 1'b0;  // pin 16 has no detector
    assign pad_irq[17] = 1'b0;  // pin 17 has no detector
    assign pad_irq[18] = 1'b0;  // pin 18 has no detector

    // pin 19
    assign intr2_p19_level_low = ~pad_in_sync_ov[19];
    assign intr2_p19_level_high = pad_in_sync_ov[19];
    assign intr2_p19_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[19] & pad_in_prev[19];
    assign intr2_p19_edge_high_set = pad_edge_ok & pad_in_sync_ov[19] & ~pad_in_prev[19];
    assign ints2_p19_level_low = intr2_p19_level_low & inte2_p19_level_low;
    assign ints2_p19_level_high = intr2_p19_level_high & inte2_p19_level_high;
    assign ints2_p19_edge_low = intr2_p19_edge_low & inte2_p19_edge_low;
    assign ints2_p19_edge_high = intr2_p19_edge_high & inte2_p19_edge_high;
    assign pad_irq[19] = ints2_p19_level_low | ints2_p19_level_high | ints2_p19_edge_low | ints2_p19_edge_high;

    // pin 20
    assign intr2_p20_level_low = ~pad_in_sync_ov[20];
    assign intr2_p20_level_high = pad_in_sync_ov[20];
    assign intr2_p20_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[20] & pad_in_prev[20];
    assign intr2_p20_edge_high_set = pad_edge_ok & pad_in_sync_ov[20] & ~pad_in_prev[20];
    assign ints2_p20_level_low = intr2_p20_level_low & inte2_p20_level_low;
    assign ints2_p20_level_high = intr2_p20_level_high & inte2_p20_level_high;
    assign ints2_p20_edge_low = intr2_p20_edge_low & inte2_p20_edge_low;
    assign ints2_p20_edge_high = intr2_p20_edge_high & inte2_p20_edge_high;
    assign pad_irq[20] = ints2_p20_level_low | ints2_p20_level_high | ints2_p20_edge_low | ints2_p20_edge_high;

    // pin 21
    assign intr2_p21_level_low = ~pad_in_sync_ov[21];
    assign intr2_p21_level_high = pad_in_sync_ov[21];
    assign intr2_p21_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[21] & pad_in_prev[21];
    assign intr2_p21_edge_high_set = pad_edge_ok & pad_in_sync_ov[21] & ~pad_in_prev[21];
    assign ints2_p21_level_low = intr2_p21_level_low & inte2_p21_level_low;
    assign ints2_p21_level_high = intr2_p21_level_high & inte2_p21_level_high;
    assign ints2_p21_edge_low = intr2_p21_edge_low & inte2_p21_edge_low;
    assign ints2_p21_edge_high = intr2_p21_edge_high & inte2_p21_edge_high;
    assign pad_irq[21] = ints2_p21_level_low | ints2_p21_level_high | ints2_p21_edge_low | ints2_p21_edge_high;

    // pin 22
    assign intr2_p22_level_low = ~pad_in_sync_ov[22];
    assign intr2_p22_level_high = pad_in_sync_ov[22];
    assign intr2_p22_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[22] & pad_in_prev[22];
    assign intr2_p22_edge_high_set = pad_edge_ok & pad_in_sync_ov[22] & ~pad_in_prev[22];
    assign ints2_p22_level_low = intr2_p22_level_low & inte2_p22_level_low;
    assign ints2_p22_level_high = intr2_p22_level_high & inte2_p22_level_high;
    assign ints2_p22_edge_low = intr2_p22_edge_low & inte2_p22_edge_low;
    assign ints2_p22_edge_high = intr2_p22_edge_high & inte2_p22_edge_high;
    assign pad_irq[22] = ints2_p22_level_low | ints2_p22_level_high | ints2_p22_edge_low | ints2_p22_edge_high;

    // pin 23
    assign intr2_p23_level_low = ~pad_in_sync_ov[23];
    assign intr2_p23_level_high = pad_in_sync_ov[23];
    assign intr2_p23_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[23] & pad_in_prev[23];
    assign intr2_p23_edge_high_set = pad_edge_ok & pad_in_sync_ov[23] & ~pad_in_prev[23];
    assign ints2_p23_level_low = intr2_p23_level_low & inte2_p23_level_low;
    assign ints2_p23_level_high = intr2_p23_level_high & inte2_p23_level_high;
    assign ints2_p23_edge_low = intr2_p23_edge_low & inte2_p23_edge_low;
    assign ints2_p23_edge_high = intr2_p23_edge_high & inte2_p23_edge_high;
    assign pad_irq[23] = ints2_p23_level_low | ints2_p23_level_high | ints2_p23_edge_low | ints2_p23_edge_high;

    // pin 24
    assign intr3_p24_level_low = ~pad_in_sync_ov[24];
    assign intr3_p24_level_high = pad_in_sync_ov[24];
    assign intr3_p24_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[24] & pad_in_prev[24];
    assign intr3_p24_edge_high_set = pad_edge_ok & pad_in_sync_ov[24] & ~pad_in_prev[24];
    assign ints3_p24_level_low = intr3_p24_level_low & inte3_p24_level_low;
    assign ints3_p24_level_high = intr3_p24_level_high & inte3_p24_level_high;
    assign ints3_p24_edge_low = intr3_p24_edge_low & inte3_p24_edge_low;
    assign ints3_p24_edge_high = intr3_p24_edge_high & inte3_p24_edge_high;
    assign pad_irq[24] = ints3_p24_level_low | ints3_p24_level_high | ints3_p24_edge_low | ints3_p24_edge_high;

    // pin 25
    assign intr3_p25_level_low = ~pad_in_sync_ov[25];
    assign intr3_p25_level_high = pad_in_sync_ov[25];
    assign intr3_p25_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[25] & pad_in_prev[25];
    assign intr3_p25_edge_high_set = pad_edge_ok & pad_in_sync_ov[25] & ~pad_in_prev[25];
    assign ints3_p25_level_low = intr3_p25_level_low & inte3_p25_level_low;
    assign ints3_p25_level_high = intr3_p25_level_high & inte3_p25_level_high;
    assign ints3_p25_edge_low = intr3_p25_edge_low & inte3_p25_edge_low;
    assign ints3_p25_edge_high = intr3_p25_edge_high & inte3_p25_edge_high;
    assign pad_irq[25] = ints3_p25_level_low | ints3_p25_level_high | ints3_p25_edge_low | ints3_p25_edge_high;

    // pin 26
    assign intr3_p26_level_low = ~pad_in_sync_ov[26];
    assign intr3_p26_level_high = pad_in_sync_ov[26];
    assign intr3_p26_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[26] & pad_in_prev[26];
    assign intr3_p26_edge_high_set = pad_edge_ok & pad_in_sync_ov[26] & ~pad_in_prev[26];
    assign ints3_p26_level_low = intr3_p26_level_low & inte3_p26_level_low;
    assign ints3_p26_level_high = intr3_p26_level_high & inte3_p26_level_high;
    assign ints3_p26_edge_low = intr3_p26_edge_low & inte3_p26_edge_low;
    assign ints3_p26_edge_high = intr3_p26_edge_high & inte3_p26_edge_high;
    assign pad_irq[26] = ints3_p26_level_low | ints3_p26_level_high | ints3_p26_edge_low | ints3_p26_edge_high;

    // pin 27
    assign intr3_p27_level_low = ~pad_in_sync_ov[27];
    assign intr3_p27_level_high = pad_in_sync_ov[27];
    assign intr3_p27_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[27] & pad_in_prev[27];
    assign intr3_p27_edge_high_set = pad_edge_ok & pad_in_sync_ov[27] & ~pad_in_prev[27];
    assign ints3_p27_level_low = intr3_p27_level_low & inte3_p27_level_low;
    assign ints3_p27_level_high = intr3_p27_level_high & inte3_p27_level_high;
    assign ints3_p27_edge_low = intr3_p27_edge_low & inte3_p27_edge_low;
    assign ints3_p27_edge_high = intr3_p27_edge_high & inte3_p27_edge_high;
    assign pad_irq[27] = ints3_p27_level_low | ints3_p27_level_high | ints3_p27_edge_low | ints3_p27_edge_high;

    // pin 28
    assign intr3_p28_level_low = ~pad_in_sync_ov[28];
    assign intr3_p28_level_high = pad_in_sync_ov[28];
    assign intr3_p28_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[28] & pad_in_prev[28];
    assign intr3_p28_edge_high_set = pad_edge_ok & pad_in_sync_ov[28] & ~pad_in_prev[28];
    assign ints3_p28_level_low = intr3_p28_level_low & inte3_p28_level_low;
    assign ints3_p28_level_high = intr3_p28_level_high & inte3_p28_level_high;
    assign ints3_p28_edge_low = intr3_p28_edge_low & inte3_p28_edge_low;
    assign ints3_p28_edge_high = intr3_p28_edge_high & inte3_p28_edge_high;
    assign pad_irq[28] = ints3_p28_level_low | ints3_p28_level_high | ints3_p28_edge_low | ints3_p28_edge_high;

    // pin 29
    assign intr3_p29_level_low = ~pad_in_sync_ov[29];
    assign intr3_p29_level_high = pad_in_sync_ov[29];
    assign intr3_p29_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[29] & pad_in_prev[29];
    assign intr3_p29_edge_high_set = pad_edge_ok & pad_in_sync_ov[29] & ~pad_in_prev[29];
    assign ints3_p29_level_low = intr3_p29_level_low & inte3_p29_level_low;
    assign ints3_p29_level_high = intr3_p29_level_high & inte3_p29_level_high;
    assign ints3_p29_edge_low = intr3_p29_edge_low & inte3_p29_edge_low;
    assign ints3_p29_edge_high = intr3_p29_edge_high & inte3_p29_edge_high;
    assign pad_irq[29] = ints3_p29_level_low | ints3_p29_level_high | ints3_p29_edge_low | ints3_p29_edge_high;

    // pin 30
    assign intr3_p30_level_low = ~pad_in_sync_ov[30];
    assign intr3_p30_level_high = pad_in_sync_ov[30];
    assign intr3_p30_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[30] & pad_in_prev[30];
    assign intr3_p30_edge_high_set = pad_edge_ok & pad_in_sync_ov[30] & ~pad_in_prev[30];
    assign ints3_p30_level_low = intr3_p30_level_low & inte3_p30_level_low;
    assign ints3_p30_level_high = intr3_p30_level_high & inte3_p30_level_high;
    assign ints3_p30_edge_low = intr3_p30_edge_low & inte3_p30_edge_low;
    assign ints3_p30_edge_high = intr3_p30_edge_high & inte3_p30_edge_high;
    assign pad_irq[30] = ints3_p30_level_low | ints3_p30_level_high | ints3_p30_edge_low | ints3_p30_edge_high;

    // pin 31
    assign intr3_p31_level_low = ~pad_in_sync_ov[31];
    assign intr3_p31_level_high = pad_in_sync_ov[31];
    assign intr3_p31_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[31] & pad_in_prev[31];
    assign intr3_p31_edge_high_set = pad_edge_ok & pad_in_sync_ov[31] & ~pad_in_prev[31];
    assign ints3_p31_level_low = intr3_p31_level_low & inte3_p31_level_low;
    assign ints3_p31_level_high = intr3_p31_level_high & inte3_p31_level_high;
    assign ints3_p31_edge_low = intr3_p31_edge_low & inte3_p31_edge_low;
    assign ints3_p31_edge_high = intr3_p31_edge_high & inte3_p31_edge_high;
    assign pad_irq[31] = ints3_p31_level_low | ints3_p31_level_high | ints3_p31_edge_low | ints3_p31_edge_high;

    // pin 32
    assign intr4_p32_level_low = ~pad_in_sync_ov[32];
    assign intr4_p32_level_high = pad_in_sync_ov[32];
    assign intr4_p32_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[32] & pad_in_prev[32];
    assign intr4_p32_edge_high_set = pad_edge_ok & pad_in_sync_ov[32] & ~pad_in_prev[32];
    assign ints4_p32_level_low = intr4_p32_level_low & inte4_p32_level_low;
    assign ints4_p32_level_high = intr4_p32_level_high & inte4_p32_level_high;
    assign ints4_p32_edge_low = intr4_p32_edge_low & inte4_p32_edge_low;
    assign ints4_p32_edge_high = intr4_p32_edge_high & inte4_p32_edge_high;
    assign pad_irq[32] = ints4_p32_level_low | ints4_p32_level_high | ints4_p32_edge_low | ints4_p32_edge_high;

    // pin 33
    assign intr4_p33_level_low = ~pad_in_sync_ov[33];
    assign intr4_p33_level_high = pad_in_sync_ov[33];
    assign intr4_p33_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[33] & pad_in_prev[33];
    assign intr4_p33_edge_high_set = pad_edge_ok & pad_in_sync_ov[33] & ~pad_in_prev[33];
    assign ints4_p33_level_low = intr4_p33_level_low & inte4_p33_level_low;
    assign ints4_p33_level_high = intr4_p33_level_high & inte4_p33_level_high;
    assign ints4_p33_edge_low = intr4_p33_edge_low & inte4_p33_edge_low;
    assign ints4_p33_edge_high = intr4_p33_edge_high & inte4_p33_edge_high;
    assign pad_irq[33] = ints4_p33_level_low | ints4_p33_level_high | ints4_p33_edge_low | ints4_p33_edge_high;

    // pin 34
    assign intr4_p34_level_low = ~pad_in_sync_ov[34];
    assign intr4_p34_level_high = pad_in_sync_ov[34];
    assign intr4_p34_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[34] & pad_in_prev[34];
    assign intr4_p34_edge_high_set = pad_edge_ok & pad_in_sync_ov[34] & ~pad_in_prev[34];
    assign ints4_p34_level_low = intr4_p34_level_low & inte4_p34_level_low;
    assign ints4_p34_level_high = intr4_p34_level_high & inte4_p34_level_high;
    assign ints4_p34_edge_low = intr4_p34_edge_low & inte4_p34_edge_low;
    assign ints4_p34_edge_high = intr4_p34_edge_high & inte4_p34_edge_high;
    assign pad_irq[34] = ints4_p34_level_low | ints4_p34_level_high | ints4_p34_edge_low | ints4_p34_edge_high;

    // pin 35
    assign intr4_p35_level_low = ~pad_in_sync_ov[35];
    assign intr4_p35_level_high = pad_in_sync_ov[35];
    assign intr4_p35_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[35] & pad_in_prev[35];
    assign intr4_p35_edge_high_set = pad_edge_ok & pad_in_sync_ov[35] & ~pad_in_prev[35];
    assign ints4_p35_level_low = intr4_p35_level_low & inte4_p35_level_low;
    assign ints4_p35_level_high = intr4_p35_level_high & inte4_p35_level_high;
    assign ints4_p35_edge_low = intr4_p35_edge_low & inte4_p35_edge_low;
    assign ints4_p35_edge_high = intr4_p35_edge_high & inte4_p35_edge_high;
    assign pad_irq[35] = ints4_p35_level_low | ints4_p35_level_high | ints4_p35_edge_low | ints4_p35_edge_high;
    assign pad_irq[36] = 1'b0;  // pin 36 has no detector
    assign pad_irq[37] = 1'b0;  // pin 37 has no detector
    assign pad_irq[38] = 1'b0;  // pin 38 has no detector
    assign pad_irq[39] = 1'b0;  // pin 39 has no detector
    assign pad_irq[40] = 1'b0;  // pin 40 has no detector
    assign pad_irq[41] = 1'b0;  // pin 41 has no detector
    assign pad_irq[42] = 1'b0;  // pin 42 has no detector

    // pin 43
    assign intr5_p43_level_low = ~pad_in_sync_ov[43];
    assign intr5_p43_level_high = pad_in_sync_ov[43];
    assign intr5_p43_edge_low_set = pad_edge_ok & ~pad_in_sync_ov[43] & pad_in_prev[43];
    assign intr5_p43_edge_high_set = pad_edge_ok & pad_in_sync_ov[43] & ~pad_in_prev[43];
    assign ints5_p43_level_low = intr5_p43_level_low & inte5_p43_level_low;
    assign ints5_p43_level_high = intr5_p43_level_high & inte5_p43_level_high;
    assign ints5_p43_edge_low = intr5_p43_edge_low & inte5_p43_edge_low;
    assign ints5_p43_edge_high = intr5_p43_edge_high & inte5_p43_edge_high;
    assign pad_irq[43] = ints5_p43_level_low | ints5_p43_level_high | ints5_p43_edge_low | ints5_p43_edge_high;

    // pad_sync: the synchronised pad as a selector source
    assign pad_sync = pad_in_sync_ov;

    // Pad flags decoded from CTRL
    // pin 0
    assign pad_pull_up[0] = (ctrl0_bias == 2'd1);
    assign pad_pull_down[0] = (ctrl0_bias == 2'd2);
    assign pad_open_drain[0] = (ctrl0_drive == 2'd1);
    assign pad_open_source[0] = (ctrl0_drive == 2'd2);
    assign pad_ie[0] = ctrl0_ie;
    assign pad_slow[0] = ctrl0_slow;
    assign pad_ttl[0] = ctrl0_ttl;

    // pin 1
    assign pad_pull_up[1] = (ctrl1_bias == 2'd1);
    assign pad_pull_down[1] = (ctrl1_bias == 2'd2);
    assign pad_open_drain[1] = (ctrl1_drive == 2'd1);
    assign pad_open_source[1] = (ctrl1_drive == 2'd2);
    assign pad_ie[1] = ctrl1_ie;
    assign pad_slow[1] = ctrl1_slow;
    assign pad_ttl[1] = ctrl1_ttl;

    // pin 2
    assign pad_pull_up[2] = (ctrl2_bias == 2'd1);
    assign pad_pull_down[2] = (ctrl2_bias == 2'd2);
    assign pad_open_drain[2] = (ctrl2_drive == 2'd1);
    assign pad_open_source[2] = (ctrl2_drive == 2'd2);
    assign pad_ie[2] = ctrl2_ie;
    assign pad_slow[2] = ctrl2_slow;
    assign pad_ttl[2] = ctrl2_ttl;

    // pin 3
    assign pad_pull_up[3] = (ctrl3_bias == 2'd1);
    assign pad_pull_down[3] = (ctrl3_bias == 2'd2);
    assign pad_open_drain[3] = (ctrl3_drive == 2'd1);
    assign pad_open_source[3] = (ctrl3_drive == 2'd2);
    assign pad_ie[3] = ctrl3_ie;
    assign pad_slow[3] = ctrl3_slow;
    assign pad_ttl[3] = ctrl3_ttl;

    // pin 4
    assign pad_pull_up[4] = (ctrl4_bias == 2'd1);
    assign pad_pull_down[4] = (ctrl4_bias == 2'd2);
    assign pad_open_drain[4] = (ctrl4_drive == 2'd1);
    assign pad_open_source[4] = (ctrl4_drive == 2'd2);
    assign pad_ie[4] = ctrl4_ie;
    assign pad_slow[4] = ctrl4_slow;
    assign pad_ttl[4] = ctrl4_ttl;

    // pin 5
    assign pad_pull_up[5] = (ctrl5_bias == 2'd1);
    assign pad_pull_down[5] = (ctrl5_bias == 2'd2);
    assign pad_open_drain[5] = (ctrl5_drive == 2'd1);
    assign pad_open_source[5] = (ctrl5_drive == 2'd2);
    assign pad_ie[5] = ctrl5_ie;
    assign pad_slow[5] = ctrl5_slow;
    assign pad_ttl[5] = ctrl5_ttl;

    // pin 6
    assign pad_pull_up[6] = (ctrl6_bias == 2'd1);
    assign pad_pull_down[6] = (ctrl6_bias == 2'd2);
    assign pad_open_drain[6] = (ctrl6_drive == 2'd1);
    assign pad_open_source[6] = (ctrl6_drive == 2'd2);
    assign pad_ie[6] = ctrl6_ie;
    assign pad_slow[6] = ctrl6_slow;
    assign pad_ttl[6] = ctrl6_ttl;

    // pin 7
    assign pad_pull_up[7] = (ctrl7_bias == 2'd1);
    assign pad_pull_down[7] = (ctrl7_bias == 2'd2);
    assign pad_open_drain[7] = (ctrl7_drive == 2'd1);
    assign pad_open_source[7] = (ctrl7_drive == 2'd2);
    assign pad_ie[7] = ctrl7_ie;
    assign pad_slow[7] = ctrl7_slow;
    assign pad_ttl[7] = ctrl7_ttl;

    // pin 8
    assign pad_pull_up[8] = (ctrl8_bias == 2'd1);
    assign pad_pull_down[8] = (ctrl8_bias == 2'd2);
    assign pad_open_drain[8] = (ctrl8_drive == 2'd1);
    assign pad_open_source[8] = (ctrl8_drive == 2'd2);
    assign pad_ie[8] = ctrl8_ie;
    assign pad_slow[8] = ctrl8_slow;
    assign pad_ttl[8] = ctrl8_ttl;

    // pin 9
    assign pad_pull_up[9] = (ctrl9_bias == 2'd1);
    assign pad_pull_down[9] = (ctrl9_bias == 2'd2);
    assign pad_open_drain[9] = (ctrl9_drive == 2'd1);
    assign pad_open_source[9] = (ctrl9_drive == 2'd2);
    assign pad_ie[9] = ctrl9_ie;
    assign pad_slow[9] = ctrl9_slow;
    assign pad_ttl[9] = ctrl9_ttl;

    // pin 10
    assign pad_pull_up[10] = (ctrl10_bias == 2'd1);
    assign pad_pull_down[10] = (ctrl10_bias == 2'd2);
    assign pad_open_drain[10] = (ctrl10_drive == 2'd1);
    assign pad_open_source[10] = (ctrl10_drive == 2'd2);
    assign pad_ie[10] = ctrl10_ie;
    assign pad_slow[10] = ctrl10_slow;
    assign pad_ttl[10] = ctrl10_ttl;

    // pin 11
    assign pad_pull_up[11] = (ctrl11_bias == 2'd1);
    assign pad_pull_down[11] = (ctrl11_bias == 2'd2);
    assign pad_open_drain[11] = (ctrl11_drive == 2'd1);
    assign pad_open_source[11] = (ctrl11_drive == 2'd2);
    assign pad_ie[11] = ctrl11_ie;
    assign pad_slow[11] = ctrl11_slow;
    assign pad_ttl[11] = ctrl11_ttl;

    // pin 12
    assign pad_pull_up[12] = (ctrl12_bias == 2'd1);
    assign pad_pull_down[12] = (ctrl12_bias == 2'd2);
    assign pad_open_drain[12] = (ctrl12_drive == 2'd1);
    assign pad_open_source[12] = (ctrl12_drive == 2'd2);
    assign pad_ie[12] = ctrl12_ie;
    assign pad_slow[12] = ctrl12_slow;
    assign pad_ttl[12] = ctrl12_ttl;

    // pin 13
    assign pad_pull_up[13] = (ctrl13_bias == 2'd1);
    assign pad_pull_down[13] = (ctrl13_bias == 2'd2);
    assign pad_open_drain[13] = (ctrl13_drive == 2'd1);
    assign pad_open_source[13] = (ctrl13_drive == 2'd2);
    assign pad_ie[13] = ctrl13_ie;
    assign pad_slow[13] = ctrl13_slow;
    assign pad_ttl[13] = ctrl13_ttl;

    // pin 14
    assign pad_pull_up[14] = (ctrl14_bias == 2'd1);
    assign pad_pull_down[14] = (ctrl14_bias == 2'd2);
    assign pad_open_drain[14] = (ctrl14_drive == 2'd1);
    assign pad_open_source[14] = (ctrl14_drive == 2'd2);
    assign pad_ie[14] = ctrl14_ie;
    assign pad_slow[14] = ctrl14_slow;
    assign pad_ttl[14] = ctrl14_ttl;

    // pin 15
    assign pad_pull_up[15] = 1'b0;
    assign pad_pull_down[15] = 1'b1;
    assign pad_open_drain[15] = 1'b0;
    assign pad_open_source[15] = 1'b0;
    assign pad_ie[15] = 1'b1;
    assign pad_slow[15] = 1'b1;
    assign pad_ttl[15] = 1'b0;

    // pin 16
    assign pad_pull_up[16] = 1'b0;
    assign pad_pull_down[16] = 1'b1;
    assign pad_open_drain[16] = 1'b0;
    assign pad_open_source[16] = 1'b0;
    assign pad_ie[16] = 1'b1;
    assign pad_slow[16] = 1'b0;
    assign pad_ttl[16] = 1'b0;

    // pin 17
    assign pad_pull_up[17] = 1'b0;
    assign pad_pull_down[17] = 1'b1;
    assign pad_open_drain[17] = 1'b0;
    assign pad_open_source[17] = 1'b0;
    assign pad_ie[17] = 1'b1;
    assign pad_slow[17] = 1'b0;
    assign pad_ttl[17] = 1'b0;

    // pin 18
    assign pad_pull_up[18] = 1'b0;
    assign pad_pull_down[18] = 1'b1;
    assign pad_open_drain[18] = 1'b0;
    assign pad_open_source[18] = 1'b0;
    assign pad_ie[18] = 1'b1;
    assign pad_slow[18] = 1'b0;
    assign pad_ttl[18] = 1'b0;

    // pin 19
    assign pad_pull_up[19] = (ctrl19_bias == 2'd1);
    assign pad_pull_down[19] = (ctrl19_bias == 2'd2);
    assign pad_open_drain[19] = (ctrl19_drive == 2'd1);
    assign pad_open_source[19] = (ctrl19_drive == 2'd2);
    assign pad_ie[19] = ctrl19_ie;
    assign pad_slow[19] = ctrl19_slow;
    assign pad_ttl[19] = ctrl19_ttl;

    // pin 20
    assign pad_pull_up[20] = (ctrl20_bias == 2'd1);
    assign pad_pull_down[20] = (ctrl20_bias == 2'd2);
    assign pad_open_drain[20] = (ctrl20_drive == 2'd1);
    assign pad_open_source[20] = (ctrl20_drive == 2'd2);
    assign pad_ie[20] = ctrl20_ie;
    assign pad_slow[20] = ctrl20_slow;
    assign pad_ttl[20] = ctrl20_ttl;

    // pin 21
    assign pad_pull_up[21] = (ctrl21_bias == 2'd1);
    assign pad_pull_down[21] = (ctrl21_bias == 2'd2);
    assign pad_open_drain[21] = (ctrl21_drive == 2'd1);
    assign pad_open_source[21] = (ctrl21_drive == 2'd2);
    assign pad_ie[21] = ctrl21_ie;
    assign pad_slow[21] = ctrl21_slow;
    assign pad_ttl[21] = ctrl21_ttl;

    // pin 22
    assign pad_pull_up[22] = (ctrl22_bias == 2'd1);
    assign pad_pull_down[22] = (ctrl22_bias == 2'd2);
    assign pad_open_drain[22] = (ctrl22_drive == 2'd1);
    assign pad_open_source[22] = (ctrl22_drive == 2'd2);
    assign pad_ie[22] = ctrl22_ie;
    assign pad_slow[22] = ctrl22_slow;
    assign pad_ttl[22] = ctrl22_ttl;

    // pin 23
    assign pad_pull_up[23] = (ctrl23_bias == 2'd1);
    assign pad_pull_down[23] = (ctrl23_bias == 2'd2);
    assign pad_open_drain[23] = (ctrl23_drive == 2'd1);
    assign pad_open_source[23] = (ctrl23_drive == 2'd2);
    assign pad_ie[23] = ctrl23_ie;
    assign pad_slow[23] = ctrl23_slow;
    assign pad_ttl[23] = ctrl23_ttl;

    // pin 24
    assign pad_pull_up[24] = (ctrl24_bias == 2'd1);
    assign pad_pull_down[24] = (ctrl24_bias == 2'd2);
    assign pad_open_drain[24] = (ctrl24_drive == 2'd1);
    assign pad_open_source[24] = (ctrl24_drive == 2'd2);
    assign pad_ie[24] = ctrl24_ie;
    assign pad_slow[24] = ctrl24_slow;
    assign pad_ttl[24] = ctrl24_ttl;

    // pin 25
    assign pad_pull_up[25] = (ctrl25_bias == 2'd1);
    assign pad_pull_down[25] = (ctrl25_bias == 2'd2);
    assign pad_open_drain[25] = (ctrl25_drive == 2'd1);
    assign pad_open_source[25] = (ctrl25_drive == 2'd2);
    assign pad_ie[25] = ctrl25_ie;
    assign pad_slow[25] = ctrl25_slow;
    assign pad_ttl[25] = ctrl25_ttl;

    // pin 26
    assign pad_pull_up[26] = (ctrl26_bias == 2'd1);
    assign pad_pull_down[26] = (ctrl26_bias == 2'd2);
    assign pad_open_drain[26] = (ctrl26_drive == 2'd1);
    assign pad_open_source[26] = (ctrl26_drive == 2'd2);
    assign pad_ie[26] = ctrl26_ie;
    assign pad_slow[26] = ctrl26_slow;
    assign pad_ttl[26] = ctrl26_ttl;

    // pin 27
    assign pad_pull_up[27] = (ctrl27_bias == 2'd1);
    assign pad_pull_down[27] = (ctrl27_bias == 2'd2);
    assign pad_open_drain[27] = (ctrl27_drive == 2'd1);
    assign pad_open_source[27] = (ctrl27_drive == 2'd2);
    assign pad_ie[27] = ctrl27_ie;
    assign pad_slow[27] = ctrl27_slow;
    assign pad_ttl[27] = ctrl27_ttl;

    // pin 28
    assign pad_pull_up[28] = (ctrl28_bias == 2'd1);
    assign pad_pull_down[28] = (ctrl28_bias == 2'd2);
    assign pad_open_drain[28] = (ctrl28_drive == 2'd1);
    assign pad_open_source[28] = (ctrl28_drive == 2'd2);
    assign pad_ie[28] = ctrl28_ie;
    assign pad_slow[28] = ctrl28_slow;
    assign pad_ttl[28] = ctrl28_ttl;

    // pin 29
    assign pad_pull_up[29] = (ctrl29_bias == 2'd1);
    assign pad_pull_down[29] = (ctrl29_bias == 2'd2);
    assign pad_open_drain[29] = (ctrl29_drive == 2'd1);
    assign pad_open_source[29] = (ctrl29_drive == 2'd2);
    assign pad_ie[29] = ctrl29_ie;
    assign pad_slow[29] = ctrl29_slow;
    assign pad_ttl[29] = ctrl29_ttl;

    // pin 30
    assign pad_pull_up[30] = (ctrl30_bias == 2'd1);
    assign pad_pull_down[30] = (ctrl30_bias == 2'd2);
    assign pad_open_drain[30] = (ctrl30_drive == 2'd1);
    assign pad_open_source[30] = (ctrl30_drive == 2'd2);
    assign pad_ie[30] = ctrl30_ie;
    assign pad_slow[30] = ctrl30_slow;
    assign pad_ttl[30] = ctrl30_ttl;

    // pin 31
    assign pad_pull_up[31] = (ctrl31_bias == 2'd1);
    assign pad_pull_down[31] = (ctrl31_bias == 2'd2);
    assign pad_open_drain[31] = (ctrl31_drive == 2'd1);
    assign pad_open_source[31] = (ctrl31_drive == 2'd2);
    assign pad_ie[31] = ctrl31_ie;
    assign pad_slow[31] = ctrl31_slow;
    assign pad_ttl[31] = ctrl31_ttl;

    // pin 32
    assign pad_pull_up[32] = (ctrl32_bias == 2'd1);
    assign pad_pull_down[32] = (ctrl32_bias == 2'd2);
    assign pad_open_drain[32] = (ctrl32_drive == 2'd1);
    assign pad_open_source[32] = (ctrl32_drive == 2'd2);
    assign pad_ie[32] = ctrl32_ie;
    assign pad_slow[32] = ctrl32_slow;
    assign pad_ttl[32] = ctrl32_ttl;

    // pin 33
    assign pad_pull_up[33] = (ctrl33_bias == 2'd1);
    assign pad_pull_down[33] = (ctrl33_bias == 2'd2);
    assign pad_open_drain[33] = (ctrl33_drive == 2'd1);
    assign pad_open_source[33] = (ctrl33_drive == 2'd2);
    assign pad_ie[33] = ctrl33_ie;
    assign pad_slow[33] = ctrl33_slow;
    assign pad_ttl[33] = ctrl33_ttl;

    // pin 34
    assign pad_pull_up[34] = (ctrl34_bias == 2'd1);
    assign pad_pull_down[34] = (ctrl34_bias == 2'd2);
    assign pad_open_drain[34] = (ctrl34_drive == 2'd1);
    assign pad_open_source[34] = (ctrl34_drive == 2'd2);
    assign pad_ie[34] = ctrl34_ie;
    assign pad_slow[34] = ctrl34_slow;
    assign pad_ttl[34] = ctrl34_ttl;

    // pin 35
    assign pad_pull_up[35] = (ctrl35_bias == 2'd1);
    assign pad_pull_down[35] = (ctrl35_bias == 2'd2);
    assign pad_open_drain[35] = (ctrl35_drive == 2'd1);
    assign pad_open_source[35] = (ctrl35_drive == 2'd2);
    assign pad_ie[35] = ctrl35_ie;
    assign pad_slow[35] = ctrl35_slow;
    assign pad_ttl[35] = ctrl35_ttl;

    // pin 36
    assign pad_pull_up[36] = 1'b1;
    assign pad_pull_down[36] = 1'b0;
    assign pad_open_drain[36] = 1'b0;
    assign pad_open_source[36] = 1'b0;
    assign pad_ie[36] = 1'b1;
    assign pad_slow[36] = 1'b0;
    assign pad_ttl[36] = 1'b0;

    // pin 37
    assign pad_pull_up[37] = 1'b1;
    assign pad_pull_down[37] = 1'b0;
    assign pad_open_drain[37] = 1'b0;
    assign pad_open_source[37] = 1'b0;
    assign pad_ie[37] = 1'b1;
    assign pad_slow[37] = 1'b0;
    assign pad_ttl[37] = 1'b0;

    // pin 38
    assign pad_pull_up[38] = 1'b0;
    assign pad_pull_down[38] = 1'b1;
    assign pad_open_drain[38] = 1'b0;
    assign pad_open_source[38] = 1'b0;
    assign pad_ie[38] = 1'b1;
    assign pad_slow[38] = 1'b1;
    assign pad_ttl[38] = 1'b0;

    // pin 39
    assign pad_pull_up[39] = 1'b0;
    assign pad_pull_down[39] = 1'b1;
    assign pad_open_drain[39] = 1'b0;
    assign pad_open_source[39] = 1'b0;
    assign pad_ie[39] = 1'b1;
    assign pad_slow[39] = 1'b0;
    assign pad_ttl[39] = 1'b0;

    // pin 40
    assign pad_pull_up[40] = 1'b0;
    assign pad_pull_down[40] = 1'b1;
    assign pad_open_drain[40] = 1'b0;
    assign pad_open_source[40] = 1'b0;
    assign pad_ie[40] = 1'b1;
    assign pad_slow[40] = 1'b0;
    assign pad_ttl[40] = 1'b0;

    // pin 41
    assign pad_pull_up[41] = 1'b0;
    assign pad_pull_down[41] = 1'b1;
    assign pad_open_drain[41] = 1'b0;
    assign pad_open_source[41] = 1'b0;
    assign pad_ie[41] = 1'b1;
    assign pad_slow[41] = 1'b0;
    assign pad_ttl[41] = 1'b0;

    // pin 42
    assign pad_pull_up[42] = 1'b0;
    assign pad_pull_down[42] = 1'b1;
    assign pad_open_drain[42] = 1'b0;
    assign pad_open_source[42] = 1'b0;
    assign pad_ie[42] = 1'b1;
    assign pad_slow[42] = 1'b0;
    assign pad_ttl[42] = 1'b0;

    // pin 43
    assign pad_pull_up[43] = (ctrl43_bias == 2'd1);
    assign pad_pull_down[43] = (ctrl43_bias == 2'd2);
    assign pad_open_drain[43] = (ctrl43_drive == 2'd1);
    assign pad_open_source[43] = (ctrl43_drive == 2'd2);
    assign pad_ie[43] = ctrl43_ie;
    assign pad_slow[43] = ctrl43_slow;
    assign pad_ttl[43] = ctrl43_ttl;

    // pad_out and pad_oe by FUNCSEL
    assign pad_out_pre_0 = (ctrl0_funcsel == 3'd0) ? out0_p0 :
                           1'b0;
    assign pad_out[0] = (ctrl0_outover[1] ? ctrl0_outover[0] : (pad_out_pre_0 ^ ctrl0_outover[0]));
    assign pad_oe_pre_0 = (ctrl0_funcsel == 3'd0) ? oe0_p0 :
                          1'b0;
    assign pad_oe[0] = (ctrl0_oeover[1] ? ctrl0_oeover[0] : (pad_oe_pre_0 ^ ctrl0_oeover[0]));
    assign pad_out_pre_1 = (ctrl1_funcsel == 3'd0) ? out0_p1 :
                           (ctrl1_funcsel == 3'd5) ? psml0_ch[4] :
                           1'b0;
    assign pad_out[1] = (ctrl1_outover[1] ? ctrl1_outover[0] : (pad_out_pre_1 ^ ctrl1_outover[0]));
    assign pad_oe_pre_1 = (ctrl1_funcsel == 3'd0) ? oe0_p1 :
                          (ctrl1_funcsel == 3'd5) ? psml0_ch_oe[4] :
                          1'b0;
    assign pad_oe[1] = (ctrl1_oeover[1] ? ctrl1_oeover[0] : (pad_oe_pre_1 ^ ctrl1_oeover[0]));
    assign pad_out_pre_2 = (ctrl2_funcsel == 3'd0) ? out0_p2 :
                           (ctrl2_funcsel == 3'd5) ? psml0_ch[5] :
                           1'b0;
    assign pad_out[2] = (ctrl2_outover[1] ? ctrl2_outover[0] : (pad_out_pre_2 ^ ctrl2_outover[0]));
    assign pad_oe_pre_2 = (ctrl2_funcsel == 3'd0) ? oe0_p2 :
                          (ctrl2_funcsel == 3'd5) ? psml0_ch_oe[5] :
                          1'b0;
    assign pad_oe[2] = (ctrl2_oeover[1] ? ctrl2_oeover[0] : (pad_oe_pre_2 ^ ctrl2_oeover[0]));
    assign pad_out_pre_3 = (ctrl3_funcsel == 3'd0) ? out0_p3 :
                           (ctrl3_funcsel == 3'd5) ? psml0_ch[6] :
                           1'b0;
    assign pad_out[3] = (ctrl3_outover[1] ? ctrl3_outover[0] : (pad_out_pre_3 ^ ctrl3_outover[0]));
    assign pad_oe_pre_3 = (ctrl3_funcsel == 3'd0) ? oe0_p3 :
                          (ctrl3_funcsel == 3'd5) ? psml0_ch_oe[6] :
                          1'b0;
    assign pad_oe[3] = (ctrl3_oeover[1] ? ctrl3_oeover[0] : (pad_oe_pre_3 ^ ctrl3_oeover[0]));
    assign pad_out_pre_4 = (ctrl4_funcsel == 3'd0) ? out0_p4 :
                           (ctrl4_funcsel == 3'd5) ? psml0_ch[7] :
                           1'b0;
    assign pad_out[4] = (ctrl4_outover[1] ? ctrl4_outover[0] : (pad_out_pre_4 ^ ctrl4_outover[0]));
    assign pad_oe_pre_4 = (ctrl4_funcsel == 3'd0) ? oe0_p4 :
                          (ctrl4_funcsel == 3'd5) ? psml0_ch_oe[7] :
                          1'b0;
    assign pad_oe[4] = (ctrl4_oeover[1] ? ctrl4_oeover[0] : (pad_oe_pre_4 ^ ctrl4_oeover[0]));
    assign pad_out_pre_5 = (ctrl5_funcsel == 3'd0) ? out0_p5 :
                           1'b0;
    assign pad_out[5] = (ctrl5_outover[1] ? ctrl5_outover[0] : (pad_out_pre_5 ^ ctrl5_outover[0]));
    assign pad_oe_pre_5 = (ctrl5_funcsel == 3'd0) ? oe0_p5 :
                          1'b0;
    assign pad_oe[5] = (ctrl5_oeover[1] ? ctrl5_oeover[0] : (pad_oe_pre_5 ^ ctrl5_oeover[0]));
    assign pad_out_pre_6 = (ctrl6_funcsel == 3'd0) ? out0_p6 :
                           (ctrl6_funcsel == 3'd1) ? uart0_tx :
                           1'b0;
    assign pad_out[6] = (ctrl6_outover[1] ? ctrl6_outover[0] : (pad_out_pre_6 ^ ctrl6_outover[0]));
    assign pad_oe_pre_6 = (ctrl6_funcsel == 3'd0) ? oe0_p6 :
                          (ctrl6_funcsel == 3'd1) ? 1'b1 :
                          1'b0;
    assign pad_oe[6] = (ctrl6_oeover[1] ? ctrl6_oeover[0] : (pad_oe_pre_6 ^ ctrl6_oeover[0]));
    assign pad_out_pre_7 = (ctrl7_funcsel == 3'd0) ? out0_p7 :
                           (ctrl7_funcsel == 3'd4) ? psme0_gpio_out[0] :
                           1'b0;
    assign pad_out[7] = (ctrl7_outover[1] ? ctrl7_outover[0] : (pad_out_pre_7 ^ ctrl7_outover[0]));
    assign pad_oe_pre_7 = (ctrl7_funcsel == 3'd0) ? oe0_p7 :
                          (ctrl7_funcsel == 3'd4) ? psme0_gpio_oe[0] :
                          1'b0;
    assign pad_oe[7] = (ctrl7_oeover[1] ? ctrl7_oeover[0] : (pad_oe_pre_7 ^ ctrl7_oeover[0]));
    assign pad_out_pre_8 = (ctrl8_funcsel == 3'd0) ? out0_p8 :
                           (ctrl8_funcsel == 3'd1) ? uart0_rts :
                           (ctrl8_funcsel == 3'd4) ? psme0_gpio_out[1] :
                           1'b0;
    assign pad_out[8] = (ctrl8_outover[1] ? ctrl8_outover[0] : (pad_out_pre_8 ^ ctrl8_outover[0]));
    assign pad_oe_pre_8 = (ctrl8_funcsel == 3'd0) ? oe0_p8 :
                          (ctrl8_funcsel == 3'd1) ? 1'b1 :
                          (ctrl8_funcsel == 3'd4) ? psme0_gpio_oe[1] :
                          1'b0;
    assign pad_oe[8] = (ctrl8_oeover[1] ? ctrl8_oeover[0] : (pad_oe_pre_8 ^ ctrl8_oeover[0]));
    assign pad_out_pre_9 = (ctrl9_funcsel == 3'd0) ? out0_p9 :
                           (ctrl9_funcsel == 3'd4) ? psme0_gpio_out[2] :
                           1'b0;
    assign pad_out[9] = (ctrl9_outover[1] ? ctrl9_outover[0] : (pad_out_pre_9 ^ ctrl9_outover[0]));
    assign pad_oe_pre_9 = (ctrl9_funcsel == 3'd0) ? oe0_p9 :
                          (ctrl9_funcsel == 3'd4) ? psme0_gpio_oe[2] :
                          1'b0;
    assign pad_oe[9] = (ctrl9_oeover[1] ? ctrl9_oeover[0] : (pad_oe_pre_9 ^ ctrl9_oeover[0]));
    assign pad_out_pre_10 = (ctrl10_funcsel == 3'd0) ? out0_p10 :
                            (ctrl10_funcsel == 3'd4) ? psme0_gpio_out[3] :
                            1'b0;
    assign pad_out[10] = (ctrl10_outover[1] ? ctrl10_outover[0] : (pad_out_pre_10 ^ ctrl10_outover[0]));
    assign pad_oe_pre_10 = (ctrl10_funcsel == 3'd0) ? oe0_p10 :
                           (ctrl10_funcsel == 3'd4) ? psme0_gpio_oe[3] :
                           1'b0;
    assign pad_oe[10] = (ctrl10_oeover[1] ? ctrl10_oeover[0] : (pad_oe_pre_10 ^ ctrl10_oeover[0]));
    assign pad_out_pre_11 = (ctrl11_funcsel == 3'd0) ? out0_p11 :
                            (ctrl11_funcsel == 3'd4) ? psme0_gpio_out[4] :
                            1'b0;
    assign pad_out[11] = (ctrl11_outover[1] ? ctrl11_outover[0] : (pad_out_pre_11 ^ ctrl11_outover[0]));
    assign pad_oe_pre_11 = (ctrl11_funcsel == 3'd0) ? oe0_p11 :
                           (ctrl11_funcsel == 3'd4) ? psme0_gpio_oe[4] :
                           1'b0;
    assign pad_oe[11] = (ctrl11_oeover[1] ? ctrl11_oeover[0] : (pad_oe_pre_11 ^ ctrl11_oeover[0]));
    assign pad_out_pre_12 = (ctrl12_funcsel == 3'd0) ? out0_p12 :
                            (ctrl12_funcsel == 3'd4) ? psme0_gpio_out[5] :
                            1'b0;
    assign pad_out[12] = (ctrl12_outover[1] ? ctrl12_outover[0] : (pad_out_pre_12 ^ ctrl12_outover[0]));
    assign pad_oe_pre_12 = (ctrl12_funcsel == 3'd0) ? oe0_p12 :
                           (ctrl12_funcsel == 3'd4) ? psme0_gpio_oe[5] :
                           1'b0;
    assign pad_oe[12] = (ctrl12_oeover[1] ? ctrl12_oeover[0] : (pad_oe_pre_12 ^ ctrl12_oeover[0]));
    assign pad_out_pre_13 = (ctrl13_funcsel == 3'd0) ? out0_p13 :
                            (ctrl13_funcsel == 3'd4) ? psme0_gpio_out[6] :
                            1'b0;
    assign pad_out[13] = (ctrl13_outover[1] ? ctrl13_outover[0] : (pad_out_pre_13 ^ ctrl13_outover[0]));
    assign pad_oe_pre_13 = (ctrl13_funcsel == 3'd0) ? oe0_p13 :
                           (ctrl13_funcsel == 3'd4) ? psme0_gpio_oe[6] :
                           1'b0;
    assign pad_oe[13] = (ctrl13_oeover[1] ? ctrl13_oeover[0] : (pad_oe_pre_13 ^ ctrl13_oeover[0]));
    assign pad_out_pre_14 = (ctrl14_funcsel == 3'd0) ? out0_p14 :
                            (ctrl14_funcsel == 3'd4) ? psme0_gpio_out[7] :
                            1'b0;
    assign pad_out[14] = (ctrl14_outover[1] ? ctrl14_outover[0] : (pad_out_pre_14 ^ ctrl14_outover[0]));
    assign pad_oe_pre_14 = (ctrl14_funcsel == 3'd0) ? oe0_p14 :
                           (ctrl14_funcsel == 3'd4) ? psme0_gpio_oe[7] :
                           1'b0;
    assign pad_oe[14] = (ctrl14_oeover[1] ? ctrl14_oeover[0] : (pad_oe_pre_14 ^ ctrl14_oeover[0]));
    assign pad_out[15] = 1'b0;
    assign pad_oe[15] = 1'b0;
    assign pad_out[16] = 1'b0;
    assign pad_oe[16] = 1'b0;
    assign pad_out[17] = 1'b0;
    assign pad_oe[17] = 1'b0;
    assign pad_out[18] = dtm0_tdo;
    assign pad_oe[18] = 1'b1;
    assign pad_out_pre_19 = (ctrl19_funcsel == 3'd0) ? out0_p19 :
                            (ctrl19_funcsel == 3'd5) ? psml0_ch[0] :
                            1'b0;
    assign pad_out[19] = (ctrl19_outover[1] ? ctrl19_outover[0] : (pad_out_pre_19 ^ ctrl19_outover[0]));
    assign pad_oe_pre_19 = (ctrl19_funcsel == 3'd0) ? oe0_p19 :
                           (ctrl19_funcsel == 3'd5) ? psml0_ch_oe[0] :
                           1'b0;
    assign pad_oe[19] = (ctrl19_oeover[1] ? ctrl19_oeover[0] : (pad_oe_pre_19 ^ ctrl19_oeover[0]));
    assign pad_out_pre_20 = (ctrl20_funcsel == 3'd0) ? out0_p20 :
                            (ctrl20_funcsel == 3'd5) ? psml0_ch[1] :
                            1'b0;
    assign pad_out[20] = (ctrl20_outover[1] ? ctrl20_outover[0] : (pad_out_pre_20 ^ ctrl20_outover[0]));
    assign pad_oe_pre_20 = (ctrl20_funcsel == 3'd0) ? oe0_p20 :
                           (ctrl20_funcsel == 3'd5) ? psml0_ch_oe[1] :
                           1'b0;
    assign pad_oe[20] = (ctrl20_oeover[1] ? ctrl20_oeover[0] : (pad_oe_pre_20 ^ ctrl20_oeover[0]));
    assign pad_out_pre_21 = (ctrl21_funcsel == 3'd0) ? out0_p21 :
                            (ctrl21_funcsel == 3'd5) ? psml0_ch[2] :
                            1'b0;
    assign pad_out[21] = (ctrl21_outover[1] ? ctrl21_outover[0] : (pad_out_pre_21 ^ ctrl21_outover[0]));
    assign pad_oe_pre_21 = (ctrl21_funcsel == 3'd0) ? oe0_p21 :
                           (ctrl21_funcsel == 3'd5) ? psml0_ch_oe[2] :
                           1'b0;
    assign pad_oe[21] = (ctrl21_oeover[1] ? ctrl21_oeover[0] : (pad_oe_pre_21 ^ ctrl21_oeover[0]));
    assign pad_out_pre_22 = (ctrl22_funcsel == 3'd0) ? out0_p22 :
                            (ctrl22_funcsel == 3'd5) ? psml0_ch[3] :
                            1'b0;
    assign pad_out[22] = (ctrl22_outover[1] ? ctrl22_outover[0] : (pad_out_pre_22 ^ ctrl22_outover[0]));
    assign pad_oe_pre_22 = (ctrl22_funcsel == 3'd0) ? oe0_p22 :
                           (ctrl22_funcsel == 3'd5) ? psml0_ch_oe[3] :
                           1'b0;
    assign pad_oe[22] = (ctrl22_oeover[1] ? ctrl22_oeover[0] : (pad_oe_pre_22 ^ ctrl22_oeover[0]));
    assign pad_out_pre_23 = (ctrl23_funcsel == 3'd0) ? out0_p23 :
                            1'b0;
    assign pad_out[23] = (ctrl23_outover[1] ? ctrl23_outover[0] : (pad_out_pre_23 ^ ctrl23_outover[0]));
    assign pad_oe_pre_23 = (ctrl23_funcsel == 3'd0) ? oe0_p23 :
                           1'b0;
    assign pad_oe[23] = (ctrl23_oeover[1] ? ctrl23_oeover[0] : (pad_oe_pre_23 ^ ctrl23_oeover[0]));
    assign pad_out_pre_24 = (ctrl24_funcsel == 3'd0) ? out0_p24 :
                            1'b0;
    assign pad_out[24] = (ctrl24_outover[1] ? ctrl24_outover[0] : (pad_out_pre_24 ^ ctrl24_outover[0]));
    assign pad_oe_pre_24 = (ctrl24_funcsel == 3'd0) ? oe0_p24 :
                           1'b0;
    assign pad_oe[24] = (ctrl24_oeover[1] ? ctrl24_oeover[0] : (pad_oe_pre_24 ^ ctrl24_oeover[0]));
    assign pad_out_pre_25 = (ctrl25_funcsel == 3'd0) ? out0_p25 :
                            (ctrl25_funcsel == 3'd1) ? uart0_tx :
                            1'b0;
    assign pad_out[25] = (ctrl25_outover[1] ? ctrl25_outover[0] : (pad_out_pre_25 ^ ctrl25_outover[0]));
    assign pad_oe_pre_25 = (ctrl25_funcsel == 3'd0) ? oe0_p25 :
                           (ctrl25_funcsel == 3'd1) ? 1'b1 :
                           1'b0;
    assign pad_oe[25] = (ctrl25_oeover[1] ? ctrl25_oeover[0] : (pad_oe_pre_25 ^ ctrl25_oeover[0]));
    assign pad_out_pre_26 = (ctrl26_funcsel == 3'd0) ? out0_p26 :
                            1'b0;
    assign pad_out[26] = (ctrl26_outover[1] ? ctrl26_outover[0] : (pad_out_pre_26 ^ ctrl26_outover[0]));
    assign pad_oe_pre_26 = (ctrl26_funcsel == 3'd0) ? oe0_p26 :
                           1'b0;
    assign pad_oe[26] = (ctrl26_oeover[1] ? ctrl26_oeover[0] : (pad_oe_pre_26 ^ ctrl26_oeover[0]));
    assign pad_out_pre_27 = (ctrl27_funcsel == 3'd0) ? out0_p27 :
                            (ctrl27_funcsel == 3'd2) ? spi0_sclk :
                            (ctrl27_funcsel == 3'd6) ? psml1_ch[0] :
                            1'b0;
    assign pad_out[27] = (ctrl27_outover[1] ? ctrl27_outover[0] : (pad_out_pre_27 ^ ctrl27_outover[0]));
    assign pad_oe_pre_27 = (ctrl27_funcsel == 3'd0) ? oe0_p27 :
                           (ctrl27_funcsel == 3'd2) ? 1'b1 :
                           (ctrl27_funcsel == 3'd6) ? psml1_ch_oe[0] :
                           1'b0;
    assign pad_oe[27] = (ctrl27_oeover[1] ? ctrl27_oeover[0] : (pad_oe_pre_27 ^ ctrl27_oeover[0]));
    assign pad_out_pre_28 = (ctrl28_funcsel == 3'd0) ? out0_p28 :
                            (ctrl28_funcsel == 3'd1) ? uart0_rts :
                            (ctrl28_funcsel == 3'd2) ? spi0_mosi :
                            (ctrl28_funcsel == 3'd6) ? psml1_ch[1] :
                            1'b0;
    assign pad_out[28] = (ctrl28_outover[1] ? ctrl28_outover[0] : (pad_out_pre_28 ^ ctrl28_outover[0]));
    assign pad_oe_pre_28 = (ctrl28_funcsel == 3'd0) ? oe0_p28 :
                           (ctrl28_funcsel == 3'd1) ? 1'b1 :
                           (ctrl28_funcsel == 3'd2) ? 1'b1 :
                           (ctrl28_funcsel == 3'd6) ? psml1_ch_oe[1] :
                           1'b0;
    assign pad_oe[28] = (ctrl28_oeover[1] ? ctrl28_oeover[0] : (pad_oe_pre_28 ^ ctrl28_oeover[0]));
    assign pad_out_pre_29 = (ctrl29_funcsel == 3'd0) ? out0_p29 :
                            (ctrl29_funcsel == 3'd6) ? psml1_ch[2] :
                            1'b0;
    assign pad_out[29] = (ctrl29_outover[1] ? ctrl29_outover[0] : (pad_out_pre_29 ^ ctrl29_outover[0]));
    assign pad_oe_pre_29 = (ctrl29_funcsel == 3'd0) ? oe0_p29 :
                           (ctrl29_funcsel == 3'd6) ? psml1_ch_oe[2] :
                           1'b0;
    assign pad_oe[29] = (ctrl29_oeover[1] ? ctrl29_oeover[0] : (pad_oe_pre_29 ^ ctrl29_oeover[0]));
    assign pad_out_pre_30 = (ctrl30_funcsel == 3'd0) ? out0_p30 :
                            (ctrl30_funcsel == 3'd2) ? spi0_cs_n :
                            (ctrl30_funcsel == 3'd6) ? psml1_ch[3] :
                            1'b0;
    assign pad_out[30] = (ctrl30_outover[1] ? ctrl30_outover[0] : (pad_out_pre_30 ^ ctrl30_outover[0]));
    assign pad_oe_pre_30 = (ctrl30_funcsel == 3'd0) ? oe0_p30 :
                           (ctrl30_funcsel == 3'd2) ? 1'b1 :
                           (ctrl30_funcsel == 3'd6) ? psml1_ch_oe[3] :
                           1'b0;
    assign pad_oe[30] = (ctrl30_oeover[1] ? ctrl30_oeover[0] : (pad_oe_pre_30 ^ ctrl30_oeover[0]));
    assign pad_out_pre_31 = (ctrl31_funcsel == 3'd0) ? out0_p31 :
                            (ctrl31_funcsel == 3'd6) ? psml1_ch[4] :
                            1'b0;
    assign pad_out[31] = (ctrl31_outover[1] ? ctrl31_outover[0] : (pad_out_pre_31 ^ ctrl31_outover[0]));
    assign pad_oe_pre_31 = (ctrl31_funcsel == 3'd0) ? oe0_p31 :
                           (ctrl31_funcsel == 3'd6) ? psml1_ch_oe[4] :
                           1'b0;
    assign pad_oe[31] = (ctrl31_oeover[1] ? ctrl31_oeover[0] : (pad_oe_pre_31 ^ ctrl31_oeover[0]));
    assign pad_out_pre_32 = (ctrl32_funcsel == 3'd0) ? out1_p32 :
                            (ctrl32_funcsel == 3'd6) ? psml1_ch[5] :
                            1'b0;
    assign pad_out[32] = (ctrl32_outover[1] ? ctrl32_outover[0] : (pad_out_pre_32 ^ ctrl32_outover[0]));
    assign pad_oe_pre_32 = (ctrl32_funcsel == 3'd0) ? oe1_p32 :
                           (ctrl32_funcsel == 3'd6) ? psml1_ch_oe[5] :
                           1'b0;
    assign pad_oe[32] = (ctrl32_oeover[1] ? ctrl32_oeover[0] : (pad_oe_pre_32 ^ ctrl32_oeover[0]));
    assign pad_out_pre_33 = (ctrl33_funcsel == 3'd0) ? out1_p33 :
                            (ctrl33_funcsel == 3'd6) ? psml1_ch[6] :
                            1'b0;
    assign pad_out[33] = (ctrl33_outover[1] ? ctrl33_outover[0] : (pad_out_pre_33 ^ ctrl33_outover[0]));
    assign pad_oe_pre_33 = (ctrl33_funcsel == 3'd0) ? oe1_p33 :
                           (ctrl33_funcsel == 3'd6) ? psml1_ch_oe[6] :
                           1'b0;
    assign pad_oe[33] = (ctrl33_oeover[1] ? ctrl33_oeover[0] : (pad_oe_pre_33 ^ ctrl33_oeover[0]));
    assign pad_out_pre_34 = (ctrl34_funcsel == 3'd0) ? out1_p34 :
                            (ctrl34_funcsel == 3'd6) ? psml1_ch[7] :
                            1'b0;
    assign pad_out[34] = (ctrl34_outover[1] ? ctrl34_outover[0] : (pad_out_pre_34 ^ ctrl34_outover[0]));
    assign pad_oe_pre_34 = (ctrl34_funcsel == 3'd0) ? oe1_p34 :
                           (ctrl34_funcsel == 3'd6) ? psml1_ch_oe[7] :
                           1'b0;
    assign pad_oe[34] = (ctrl34_oeover[1] ? ctrl34_oeover[0] : (pad_oe_pre_34 ^ ctrl34_oeover[0]));
    assign pad_out_pre_35 = (ctrl35_funcsel == 3'd0) ? out1_p35 :
                            (ctrl35_funcsel == 3'd3) ? rcc0_clkout :
                            1'b0;
    assign pad_out[35] = (ctrl35_outover[1] ? ctrl35_outover[0] : (pad_out_pre_35 ^ ctrl35_outover[0]));
    assign pad_oe_pre_35 = (ctrl35_funcsel == 3'd0) ? oe1_p35 :
                           (ctrl35_funcsel == 3'd3) ? 1'b1 :
                           1'b0;
    assign pad_oe[35] = (ctrl35_oeover[1] ? ctrl35_oeover[0] : (pad_oe_pre_35 ^ ctrl35_oeover[0]));
    assign pad_out[36] = xip_flash_io2_out;
    assign pad_oe[36] = xip_flash_io2_oe;
    assign pad_out[37] = xip_flash_io3_out;
    assign pad_oe[37] = xip_flash_io3_oe;
    assign pad_out[38] = 1'b0;
    assign pad_oe[38] = 1'b0;
    assign pad_out[39] = xip_flash_cs_n;
    assign pad_oe[39] = 1'b1;
    assign pad_out[40] = xip_flash_sck;
    assign pad_oe[40] = 1'b1;
    assign pad_out[41] = xip_flash_io0_out;
    assign pad_oe[41] = xip_flash_io0_oe;
    assign pad_out[42] = xip_flash_io1_out;
    assign pad_oe[42] = xip_flash_io1_oe;
    assign pad_out_pre_43 = (ctrl43_funcsel == 3'd0) ? out1_p43 :
                            1'b0;
    assign pad_out[43] = (ctrl43_outover[1] ? ctrl43_outover[0] : (pad_out_pre_43 ^ ctrl43_outover[0]));
    assign pad_oe_pre_43 = (ctrl43_funcsel == 3'd0) ? oe1_p43 :
                           1'b0;
    assign pad_oe[43] = (ctrl43_oeover[1] ? ctrl43_oeover[0] : (pad_oe_pre_43 ^ ctrl43_oeover[0]));

    // fn_in: the pin INSEL selects (input-only) or the lowest pin FUNCSEL selects (bidirectional), else idle
    assign uart0_rx = (insel_uart0_rx_insel == 2'd1) ? (sync_ready ? pad_in_sync_ov[5] : 1'b1) :
                      (insel_uart0_rx_insel == 2'd2) ? (sync_ready ? pad_in_sync_ov[26] : 1'b1) :
                      1'b1;
    assign fn_in[FN_UART0_RX] = uart0_rx;
    assign uart0_cts = (insel_uart0_cts_insel == 2'd1) ? (sync_ready ? pad_in_sync_ov[7] : 1'b0) :
                       (insel_uart0_cts_insel == 2'd2) ? (sync_ready ? pad_in_sync_ov[27] : 1'b0) :
                       1'b0;
    assign fn_in[FN_UART0_CTS] = uart0_cts;
    assign spi0_miso = (insel_spi0_miso_insel == 1'd1) ? pad_in_ov[29] :
                       1'b0;
    assign fn_in[FN_SPI0_MISO] = spi0_miso;
    assign psme0_gpio_in[0] = (ctrl7_funcsel == 3'd4) ? (ctrl7_sync_bypass ? pad_in_ov[7] : (sync_ready ? pad_in_sync_ov[7] : 1'b0)) :
                              1'b0;
    assign psme0_gpio_in[1] = (ctrl8_funcsel == 3'd4) ? (ctrl8_sync_bypass ? pad_in_ov[8] : (sync_ready ? pad_in_sync_ov[8] : 1'b0)) :
                              1'b0;
    assign psme0_gpio_in[2] = (ctrl9_funcsel == 3'd4) ? (ctrl9_sync_bypass ? pad_in_ov[9] : (sync_ready ? pad_in_sync_ov[9] : 1'b0)) :
                              1'b0;
    assign psme0_gpio_in[3] = (ctrl10_funcsel == 3'd4) ? (ctrl10_sync_bypass ? pad_in_ov[10] : (sync_ready ? pad_in_sync_ov[10] : 1'b0)) :
                              1'b0;
    assign psme0_gpio_in[4] = (ctrl11_funcsel == 3'd4) ? (ctrl11_sync_bypass ? pad_in_ov[11] : (sync_ready ? pad_in_sync_ov[11] : 1'b0)) :
                              1'b0;
    assign psme0_gpio_in[5] = (ctrl12_funcsel == 3'd4) ? (ctrl12_sync_bypass ? pad_in_ov[12] : (sync_ready ? pad_in_sync_ov[12] : 1'b0)) :
                              1'b0;
    assign psme0_gpio_in[6] = (ctrl13_funcsel == 3'd4) ? (ctrl13_sync_bypass ? pad_in_ov[13] : (sync_ready ? pad_in_sync_ov[13] : 1'b0)) :
                              1'b0;
    assign psme0_gpio_in[7] = (ctrl14_funcsel == 3'd4) ? (ctrl14_sync_bypass ? pad_in_ov[14] : (sync_ready ? pad_in_sync_ov[14] : 1'b0)) :
                              1'b0;
    assign fn_in[FN_PSME0_GPIO_IN_BASE +: FN_PSME0_GPIO_IN_W] = psme0_gpio_in;
    assign psml0_trip0 = (insel_psml0_trip0_insel == 1'd1) ? pad_in_ov[0] :
                         1'b0;
    assign fn_in[FN_PSML0_TRIP0] = psml0_trip0;
    assign psml0_trip1 = 1'b0;
    assign fn_in[FN_PSML0_TRIP1] = psml0_trip1;
    assign psml1_trip0 = (insel_psml1_trip0_insel == 1'd1) ? pad_in_ov[35] :
                         1'b0;
    assign fn_in[FN_PSML1_TRIP0] = psml1_trip0;
    assign psml1_trip1 = (insel_psml1_trip1_insel == 1'd1) ? pad_in_ov[14] :
                         1'b0;
    assign fn_in[FN_PSML1_TRIP1] = psml1_trip1;
    assign dtm0_tms = pad_in[16];
    assign fn_in[FN_FIXED_DTM0_TMS] = dtm0_tms;
    assign dtm0_tdi = pad_in[17];
    assign fn_in[FN_FIXED_DTM0_TDI] = dtm0_tdi;
    assign xip_flash_io2_in = pad_in[36];
    assign fn_in[FN_FIXED_XIP_FLASH_IO2_IN] = xip_flash_io2_in;
    assign xip_flash_io3_in = pad_in[37];
    assign fn_in[FN_FIXED_XIP_FLASH_IO3_IN] = xip_flash_io3_in;
    assign xip_flash_io0_in = pad_in[41];
    assign fn_in[FN_FIXED_XIP_FLASH_IO0_IN] = xip_flash_io0_in;
    assign xip_flash_io1_in = pad_in[42];
    assign fn_in[FN_FIXED_XIP_FLASH_IO1_IN] = xip_flash_io1_in;

    // hw-proj: GENERATE END

endmodule
