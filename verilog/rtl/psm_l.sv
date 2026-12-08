// PSM-L32: four instruction engines, four schedulers, and 32 mixed-mode
// output lanes. The bus register map is generated from doc/psm_l.yaml.
//
// Clocking: single domain clk, active-low async reset rst_n, EXCEPT the
// asynchronous trip path trip0_in / trip1_in -> ch_out / ch_oe (psm_l_trip.force_async ->
// psm_l_chan), which is combinational and needs its own timing constraint.

`default_nettype none

// hw-proj: GENERATE HEADER BEGIN
module psm_l #(
    parameter REFUSAL_REGISTERED = 0  // 1: a write to a register whose refusal reads the write data waits one cycle and is answered from flops (the slave's refusal: registered)
) (
    // Port list: hw-proj rewrites it on every run from the YAML (edit the spec, not this list)
    // AHB-Lite slave (no hsel — crossbar handles selection via htrans) bus interface
    input  wire clk,
    input  wire rst_n,
    input  wire [31:0] haddr,
    input  wire hwrite,
    input  wire [1:0] htrans,
    input  wire [2:0] hsize,
    input  wire [31:0] hwdata,
    output wire [31:0] hrdata,
    output wire hready,
    output wire hresp,

    // Channels
    output wire [31:0] ch_out,  // channel 0-31 levels (registered; overridden by the safe state while the asynchronous trip path is active)
    output wire [31:0] ch_oe,  // channel 0-31 output enables (0 for one clock after reset, then the safe state: the block leaves reset inhibited)

    // Capture inputs
    input  wire [31:0] capture_pins,  // Eight synchronized PADX input lanes per SM, packed at bit 8*SM+lane

    // Trip inputs
    input  wire trip0_in,  // trip input 0 (latch 0), the synchronized source selected by PADX
    input  wire trip1_in,  // trip input 1 (latch 1), the synchronized source selected by PADX

    // ML trip
    input  wire ml_trip,  // mlacc0.trip_req: a one-clock pulse at the end of a run that meets mlacc0's TRIP_CFG; with INHIBIT_CFG.ML_EN it sets both latches (cause ML, owner 2026-12-03)

    // DMA requests
    output wire [7:0] dreq,  // bit 2n: SM n's TX FIFO has room; bit 2n+1: SM n's RX FIFO holds a word (n 0-3)

    // Interrupts
    output wire irq0,  // IRQ0 line: IRQ0_INTS != 0
    output wire irq1,  // IRQ1 line: IRQ1_INTS != 0

    // Events
    output wire [15:0] emit,  // EMIT 0-3 of SM n in bits 4n+3:4n (SM0 3:0 .. SM3 15:12): one-clock pulses from flops, the clock after the emit
    output wire [1:0] tripped,  // bit k: one-clock pulse when trip latch k sets (0 -> 1), from a flop
    output wire tripped_any,  // tripped[0] | tripped[1] (either latch set): line of the local event bus psmev
    output wire [3:0] adc_trig,  // bit n: one-clock pulse when SM n's period counter takes the value ADC_PHASE (n 0-3)
    input  wire [8:0] evch,  // the local event bus psmev, bit N = line N (bit 0 never set): EV_SEL 1-8 picks line 1-8
    input  wire [8:0] evch_level,  // bit N = 1: line N of evch is a level; bit 0 unused. Base: all pulse lines (tied 0)

    // Debug and clock
    input  wire [1:0] dbg_halt,  // bit n: hart n is halted in debug; DBG_HALT.DBG_INHIBIT picks which ones inhibit the outputs (default both)
    input  wire clk_lost,  // rcc's lost verdict of the pin clock: a level asynchronous to clk (BUG-0267); with INHIBIT_CFG.CLK_LOST_EN it forces every channel at once, sets both latches once clk runs, and refuses a rearm while high

    // Shared registers
    output wire [3:0] mb_wr_req,  // bit n: SM n executes mov mbox[k], r this clock
    output wire [11:0] mb_wr_idx,  // SM n's word index k in bits 3n+2:3n
    output wire [127:0] mb_wr_data,  // SM n's word in bits 32n+31:32n
    input  wire [3:0] mb_wr_err,  // bit n: the write of SM n is refused (not the owner): illegal, the SM stops
    output wire [11:0] mb_rd_idx,  // SM n's read index (combinational read)
    input  wire [127:0] mb_rd_data  // the current value of SM n's word
);
// hw-proj: GENERATE HEADER END

// hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    // Bus stage
    reg         bus_sel_r;      // a transfer was selected in the address phase
    reg         bus_write_r;    // that transfer is a write
    reg  [9:0]  bus_addr_r;     // its address without the byte lane
    wire        bus_wr;         // write strobe, valid with bus_wdata
    wire        bus_rd;         // read strobe
    wire [11:0] bus_addr;       // register address of the data phase (the byte lane is 0)
    wire [31:0] bus_wdata;      // write data
    reg  [31:0] bus_rdata;      // read data, driven by the read mux
    reg  [2:0]  bus_size_r;     // its size
    reg  [1:0]  bus_lane_r;     // its byte lane (the low address bits)
    wire        bus_miss;       // a transfer at an offset no register is at: answered ERROR
    wire        bus_refused;    // a write the zone refuses whole (ERROR; no strobe, no field changes, no stall): a verb, a narrow write, a gate then: error, an error line
    wire        bus_try;        // a write in the cycle it lands or is refused, the refusal not taken out (try_<reg> are made from it; only a stage with a register with an error: line declares it)
    reg         bus_err2_r;     // the second cycle of an ERROR answer (hresp and hready both high)
    wire        bus_gated;      // the address is that of a register whose refusal reads the write data
    wire        bus_wr_cap;     // REFUSAL_REGISTERED: the capture cycle of a write to such a register: not ready, the data and its refusal are taken
    wire        bus_wr_ans;     // REFUSAL_REGISTERED: the answer cycle of that write, from the flops
    reg         bus_wr_wait_r;  // REFUSAL_REGISTERED: the capture cycle is over, the next answers
    wire        bus_refused_d;  // REFUSAL_REGISTERED: the refusal of the write being captured, from the data on the bus
    reg         bus_refused_r;  // REFUSAL_REGISTERED: that refusal, kept for the answer cycle (the decision of the capture stands)
    reg  [31:0] bus_wdata_r;    // REFUSAL_REGISTERED: the write data captured in the capture cycle
    wire [31:0] bus_cap_wdata;  // REFUSAL_REGISTERED: the live write data as the refusal reads it (lanes of a narrow write applied)

    // Strobes: which register the bus writes or reads
    wire wen_ctrl;              // write enable of CTRL
    wire wen_fdebug;            // write enable of FDEBUG
    wire wen_txf0;              // write enable of TXF0
    wire wen_txf1;              // write enable of TXF1
    wire wen_txf2;              // write enable of TXF2
    wire wen_txf3;              // write enable of TXF3
    wire wen_irq;               // write enable of IRQ
    wire wen_irq_force;         // write enable of IRQ_FORCE
    wire wen_dbg_halt;          // write enable of DBG_HALT
    wire wen_inhibit_sw;        // write enable of INHIBIT_SW
    wire wen_inhibit_cfg;       // write enable of INHIBIT_CFG
    wire wen_trip0_cfg;         // write enable of TRIP0_CFG
    wire wen_trip1_cfg;         // write enable of TRIP1_CFG
    wire wen_trip_status;       // write enable of TRIP_STATUS
    wire wen_trip_rearm;        // write enable of TRIP_REARM
    wire wen_trip0_mask;        // write enable of TRIP0_MASK
    wire wen_trip1_mask;        // write enable of TRIP1_MASK
    wire wen_pair;              // write enable of PAIR
    wire wen_deadtime0;         // write enable of DEADTIME0
    wire wen_deadtime1;         // write enable of DEADTIME1
    wire wen_deadtime2;         // write enable of DEADTIME2
    wire wen_deadtime3;         // write enable of DEADTIME3
    wire wen_sm0_io_cfg;        // write enable of SM0_IO_CFG
    wire wen_sm1_io_cfg;        // write enable of SM1_IO_CFG
    wire wen_sm2_io_cfg;        // write enable of SM2_IO_CFG
    wire wen_sm3_io_cfg;        // write enable of SM3_IO_CFG
    wire wen_ch0_cfg;           // write enable of CH0_CFG
    wire wen_ch1_cfg;           // write enable of CH1_CFG
    wire wen_ch2_cfg;           // write enable of CH2_CFG
    wire wen_ch3_cfg;           // write enable of CH3_CFG
    wire wen_ch4_cfg;           // write enable of CH4_CFG
    wire wen_ch5_cfg;           // write enable of CH5_CFG
    wire wen_ch6_cfg;           // write enable of CH6_CFG
    wire wen_ch7_cfg;           // write enable of CH7_CFG
    wire wen_ch8_cfg;           // write enable of CH8_CFG
    wire wen_ch9_cfg;           // write enable of CH9_CFG
    wire wen_ch10_cfg;          // write enable of CH10_CFG
    wire wen_ch11_cfg;          // write enable of CH11_CFG
    wire wen_ch12_cfg;          // write enable of CH12_CFG
    wire wen_ch13_cfg;          // write enable of CH13_CFG
    wire wen_ch14_cfg;          // write enable of CH14_CFG
    wire wen_ch15_cfg;          // write enable of CH15_CFG
    wire wen_ch16_cfg;          // write enable of CH16_CFG
    wire wen_ch17_cfg;          // write enable of CH17_CFG
    wire wen_ch18_cfg;          // write enable of CH18_CFG
    wire wen_ch19_cfg;          // write enable of CH19_CFG
    wire wen_ch20_cfg;          // write enable of CH20_CFG
    wire wen_ch21_cfg;          // write enable of CH21_CFG
    wire wen_ch22_cfg;          // write enable of CH22_CFG
    wire wen_ch23_cfg;          // write enable of CH23_CFG
    wire wen_ch24_cfg;          // write enable of CH24_CFG
    wire wen_ch25_cfg;          // write enable of CH25_CFG
    wire wen_ch26_cfg;          // write enable of CH26_CFG
    wire wen_ch27_cfg;          // write enable of CH27_CFG
    wire wen_ch28_cfg;          // write enable of CH28_CFG
    wire wen_ch29_cfg;          // write enable of CH29_CFG
    wire wen_ch30_cfg;          // write enable of CH30_CFG
    wire wen_ch31_cfg;          // write enable of CH31_CFG
    wire wen_instr_a0;          // write enable of INSTR_A0
    wire wen_instr_a1;          // write enable of INSTR_A1
    wire wen_instr_a2;          // write enable of INSTR_A2
    wire wen_instr_a3;          // write enable of INSTR_A3
    wire wen_instr_a4;          // write enable of INSTR_A4
    wire wen_instr_a5;          // write enable of INSTR_A5
    wire wen_instr_a6;          // write enable of INSTR_A6
    wire wen_instr_a7;          // write enable of INSTR_A7
    wire wen_instr_a8;          // write enable of INSTR_A8
    wire wen_instr_a9;          // write enable of INSTR_A9
    wire wen_instr_a10;         // write enable of INSTR_A10
    wire wen_instr_a11;         // write enable of INSTR_A11
    wire wen_instr_a12;         // write enable of INSTR_A12
    wire wen_instr_a13;         // write enable of INSTR_A13
    wire wen_instr_a14;         // write enable of INSTR_A14
    wire wen_instr_a15;         // write enable of INSTR_A15
    wire wen_instr_a16;         // write enable of INSTR_A16
    wire wen_instr_a17;         // write enable of INSTR_A17
    wire wen_instr_a18;         // write enable of INSTR_A18
    wire wen_instr_a19;         // write enable of INSTR_A19
    wire wen_instr_a20;         // write enable of INSTR_A20
    wire wen_instr_a21;         // write enable of INSTR_A21
    wire wen_instr_a22;         // write enable of INSTR_A22
    wire wen_instr_a23;         // write enable of INSTR_A23
    wire wen_instr_a24;         // write enable of INSTR_A24
    wire wen_instr_a25;         // write enable of INSTR_A25
    wire wen_instr_a26;         // write enable of INSTR_A26
    wire wen_instr_a27;         // write enable of INSTR_A27
    wire wen_instr_a28;         // write enable of INSTR_A28
    wire wen_instr_a29;         // write enable of INSTR_A29
    wire wen_instr_a30;         // write enable of INSTR_A30
    wire wen_instr_a31;         // write enable of INSTR_A31
    wire wen_instr_a32;         // write enable of INSTR_A32
    wire wen_instr_a33;         // write enable of INSTR_A33
    wire wen_instr_a34;         // write enable of INSTR_A34
    wire wen_instr_a35;         // write enable of INSTR_A35
    wire wen_instr_a36;         // write enable of INSTR_A36
    wire wen_instr_a37;         // write enable of INSTR_A37
    wire wen_instr_a38;         // write enable of INSTR_A38
    wire wen_instr_a39;         // write enable of INSTR_A39
    wire wen_instr_a40;         // write enable of INSTR_A40
    wire wen_instr_a41;         // write enable of INSTR_A41
    wire wen_instr_a42;         // write enable of INSTR_A42
    wire wen_instr_a43;         // write enable of INSTR_A43
    wire wen_instr_a44;         // write enable of INSTR_A44
    wire wen_instr_a45;         // write enable of INSTR_A45
    wire wen_instr_a46;         // write enable of INSTR_A46
    wire wen_instr_a47;         // write enable of INSTR_A47
    wire wen_instr_a48;         // write enable of INSTR_A48
    wire wen_instr_a49;         // write enable of INSTR_A49
    wire wen_instr_a50;         // write enable of INSTR_A50
    wire wen_instr_a51;         // write enable of INSTR_A51
    wire wen_instr_a52;         // write enable of INSTR_A52
    wire wen_instr_a53;         // write enable of INSTR_A53
    wire wen_instr_a54;         // write enable of INSTR_A54
    wire wen_instr_a55;         // write enable of INSTR_A55
    wire wen_instr_a56;         // write enable of INSTR_A56
    wire wen_instr_a57;         // write enable of INSTR_A57
    wire wen_instr_a58;         // write enable of INSTR_A58
    wire wen_instr_a59;         // write enable of INSTR_A59
    wire wen_instr_a60;         // write enable of INSTR_A60
    wire wen_instr_a61;         // write enable of INSTR_A61
    wire wen_instr_a62;         // write enable of INSTR_A62
    wire wen_instr_a63;         // write enable of INSTR_A63
    wire wen_instr_a64;         // write enable of INSTR_A64
    wire wen_instr_a65;         // write enable of INSTR_A65
    wire wen_instr_a66;         // write enable of INSTR_A66
    wire wen_instr_a67;         // write enable of INSTR_A67
    wire wen_instr_a68;         // write enable of INSTR_A68
    wire wen_instr_a69;         // write enable of INSTR_A69
    wire wen_instr_a70;         // write enable of INSTR_A70
    wire wen_instr_a71;         // write enable of INSTR_A71
    wire wen_instr_a72;         // write enable of INSTR_A72
    wire wen_instr_a73;         // write enable of INSTR_A73
    wire wen_instr_a74;         // write enable of INSTR_A74
    wire wen_instr_a75;         // write enable of INSTR_A75
    wire wen_instr_a76;         // write enable of INSTR_A76
    wire wen_instr_a77;         // write enable of INSTR_A77
    wire wen_instr_a78;         // write enable of INSTR_A78
    wire wen_instr_a79;         // write enable of INSTR_A79
    wire wen_instr_a80;         // write enable of INSTR_A80
    wire wen_instr_a81;         // write enable of INSTR_A81
    wire wen_instr_a82;         // write enable of INSTR_A82
    wire wen_instr_a83;         // write enable of INSTR_A83
    wire wen_instr_a84;         // write enable of INSTR_A84
    wire wen_instr_a85;         // write enable of INSTR_A85
    wire wen_instr_a86;         // write enable of INSTR_A86
    wire wen_instr_a87;         // write enable of INSTR_A87
    wire wen_instr_a88;         // write enable of INSTR_A88
    wire wen_instr_a89;         // write enable of INSTR_A89
    wire wen_instr_a90;         // write enable of INSTR_A90
    wire wen_instr_a91;         // write enable of INSTR_A91
    wire wen_instr_a92;         // write enable of INSTR_A92
    wire wen_instr_a93;         // write enable of INSTR_A93
    wire wen_instr_a94;         // write enable of INSTR_A94
    wire wen_instr_a95;         // write enable of INSTR_A95
    wire wen_instr_a96;         // write enable of INSTR_A96
    wire wen_instr_a97;         // write enable of INSTR_A97
    wire wen_instr_a98;         // write enable of INSTR_A98
    wire wen_instr_a99;         // write enable of INSTR_A99
    wire wen_instr_a100;        // write enable of INSTR_A100
    wire wen_instr_a101;        // write enable of INSTR_A101
    wire wen_instr_a102;        // write enable of INSTR_A102
    wire wen_instr_a103;        // write enable of INSTR_A103
    wire wen_instr_a104;        // write enable of INSTR_A104
    wire wen_instr_a105;        // write enable of INSTR_A105
    wire wen_instr_a106;        // write enable of INSTR_A106
    wire wen_instr_a107;        // write enable of INSTR_A107
    wire wen_instr_a108;        // write enable of INSTR_A108
    wire wen_instr_a109;        // write enable of INSTR_A109
    wire wen_instr_a110;        // write enable of INSTR_A110
    wire wen_instr_a111;        // write enable of INSTR_A111
    wire wen_instr_a112;        // write enable of INSTR_A112
    wire wen_instr_a113;        // write enable of INSTR_A113
    wire wen_instr_a114;        // write enable of INSTR_A114
    wire wen_instr_a115;        // write enable of INSTR_A115
    wire wen_instr_a116;        // write enable of INSTR_A116
    wire wen_instr_a117;        // write enable of INSTR_A117
    wire wen_instr_a118;        // write enable of INSTR_A118
    wire wen_instr_a119;        // write enable of INSTR_A119
    wire wen_instr_a120;        // write enable of INSTR_A120
    wire wen_instr_a121;        // write enable of INSTR_A121
    wire wen_instr_a122;        // write enable of INSTR_A122
    wire wen_instr_a123;        // write enable of INSTR_A123
    wire wen_instr_a124;        // write enable of INSTR_A124
    wire wen_instr_a125;        // write enable of INSTR_A125
    wire wen_instr_a126;        // write enable of INSTR_A126
    wire wen_instr_a127;        // write enable of INSTR_A127
    wire wen_instr_b0;          // write enable of INSTR_B0
    wire wen_instr_b1;          // write enable of INSTR_B1
    wire wen_instr_b2;          // write enable of INSTR_B2
    wire wen_instr_b3;          // write enable of INSTR_B3
    wire wen_instr_b4;          // write enable of INSTR_B4
    wire wen_instr_b5;          // write enable of INSTR_B5
    wire wen_instr_b6;          // write enable of INSTR_B6
    wire wen_instr_b7;          // write enable of INSTR_B7
    wire wen_instr_b8;          // write enable of INSTR_B8
    wire wen_instr_b9;          // write enable of INSTR_B9
    wire wen_instr_b10;         // write enable of INSTR_B10
    wire wen_instr_b11;         // write enable of INSTR_B11
    wire wen_instr_b12;         // write enable of INSTR_B12
    wire wen_instr_b13;         // write enable of INSTR_B13
    wire wen_instr_b14;         // write enable of INSTR_B14
    wire wen_instr_b15;         // write enable of INSTR_B15
    wire wen_instr_b16;         // write enable of INSTR_B16
    wire wen_instr_b17;         // write enable of INSTR_B17
    wire wen_instr_b18;         // write enable of INSTR_B18
    wire wen_instr_b19;         // write enable of INSTR_B19
    wire wen_instr_b20;         // write enable of INSTR_B20
    wire wen_instr_b21;         // write enable of INSTR_B21
    wire wen_instr_b22;         // write enable of INSTR_B22
    wire wen_instr_b23;         // write enable of INSTR_B23
    wire wen_instr_b24;         // write enable of INSTR_B24
    wire wen_instr_b25;         // write enable of INSTR_B25
    wire wen_instr_b26;         // write enable of INSTR_B26
    wire wen_instr_b27;         // write enable of INSTR_B27
    wire wen_instr_b28;         // write enable of INSTR_B28
    wire wen_instr_b29;         // write enable of INSTR_B29
    wire wen_instr_b30;         // write enable of INSTR_B30
    wire wen_instr_b31;         // write enable of INSTR_B31
    wire wen_instr_b32;         // write enable of INSTR_B32
    wire wen_instr_b33;         // write enable of INSTR_B33
    wire wen_instr_b34;         // write enable of INSTR_B34
    wire wen_instr_b35;         // write enable of INSTR_B35
    wire wen_instr_b36;         // write enable of INSTR_B36
    wire wen_instr_b37;         // write enable of INSTR_B37
    wire wen_instr_b38;         // write enable of INSTR_B38
    wire wen_instr_b39;         // write enable of INSTR_B39
    wire wen_instr_b40;         // write enable of INSTR_B40
    wire wen_instr_b41;         // write enable of INSTR_B41
    wire wen_instr_b42;         // write enable of INSTR_B42
    wire wen_instr_b43;         // write enable of INSTR_B43
    wire wen_instr_b44;         // write enable of INSTR_B44
    wire wen_instr_b45;         // write enable of INSTR_B45
    wire wen_instr_b46;         // write enable of INSTR_B46
    wire wen_instr_b47;         // write enable of INSTR_B47
    wire wen_instr_b48;         // write enable of INSTR_B48
    wire wen_instr_b49;         // write enable of INSTR_B49
    wire wen_instr_b50;         // write enable of INSTR_B50
    wire wen_instr_b51;         // write enable of INSTR_B51
    wire wen_instr_b52;         // write enable of INSTR_B52
    wire wen_instr_b53;         // write enable of INSTR_B53
    wire wen_instr_b54;         // write enable of INSTR_B54
    wire wen_instr_b55;         // write enable of INSTR_B55
    wire wen_instr_b56;         // write enable of INSTR_B56
    wire wen_instr_b57;         // write enable of INSTR_B57
    wire wen_instr_b58;         // write enable of INSTR_B58
    wire wen_instr_b59;         // write enable of INSTR_B59
    wire wen_instr_b60;         // write enable of INSTR_B60
    wire wen_instr_b61;         // write enable of INSTR_B61
    wire wen_instr_b62;         // write enable of INSTR_B62
    wire wen_instr_b63;         // write enable of INSTR_B63
    wire wen_instr_b64;         // write enable of INSTR_B64
    wire wen_instr_b65;         // write enable of INSTR_B65
    wire wen_instr_b66;         // write enable of INSTR_B66
    wire wen_instr_b67;         // write enable of INSTR_B67
    wire wen_instr_b68;         // write enable of INSTR_B68
    wire wen_instr_b69;         // write enable of INSTR_B69
    wire wen_instr_b70;         // write enable of INSTR_B70
    wire wen_instr_b71;         // write enable of INSTR_B71
    wire wen_instr_b72;         // write enable of INSTR_B72
    wire wen_instr_b73;         // write enable of INSTR_B73
    wire wen_instr_b74;         // write enable of INSTR_B74
    wire wen_instr_b75;         // write enable of INSTR_B75
    wire wen_instr_b76;         // write enable of INSTR_B76
    wire wen_instr_b77;         // write enable of INSTR_B77
    wire wen_instr_b78;         // write enable of INSTR_B78
    wire wen_instr_b79;         // write enable of INSTR_B79
    wire wen_instr_b80;         // write enable of INSTR_B80
    wire wen_instr_b81;         // write enable of INSTR_B81
    wire wen_instr_b82;         // write enable of INSTR_B82
    wire wen_instr_b83;         // write enable of INSTR_B83
    wire wen_instr_b84;         // write enable of INSTR_B84
    wire wen_instr_b85;         // write enable of INSTR_B85
    wire wen_instr_b86;         // write enable of INSTR_B86
    wire wen_instr_b87;         // write enable of INSTR_B87
    wire wen_instr_b88;         // write enable of INSTR_B88
    wire wen_instr_b89;         // write enable of INSTR_B89
    wire wen_instr_b90;         // write enable of INSTR_B90
    wire wen_instr_b91;         // write enable of INSTR_B91
    wire wen_instr_b92;         // write enable of INSTR_B92
    wire wen_instr_b93;         // write enable of INSTR_B93
    wire wen_instr_b94;         // write enable of INSTR_B94
    wire wen_instr_b95;         // write enable of INSTR_B95
    wire wen_instr_b96;         // write enable of INSTR_B96
    wire wen_instr_b97;         // write enable of INSTR_B97
    wire wen_instr_b98;         // write enable of INSTR_B98
    wire wen_instr_b99;         // write enable of INSTR_B99
    wire wen_instr_b100;        // write enable of INSTR_B100
    wire wen_instr_b101;        // write enable of INSTR_B101
    wire wen_instr_b102;        // write enable of INSTR_B102
    wire wen_instr_b103;        // write enable of INSTR_B103
    wire wen_instr_b104;        // write enable of INSTR_B104
    wire wen_instr_b105;        // write enable of INSTR_B105
    wire wen_instr_b106;        // write enable of INSTR_B106
    wire wen_instr_b107;        // write enable of INSTR_B107
    wire wen_instr_b108;        // write enable of INSTR_B108
    wire wen_instr_b109;        // write enable of INSTR_B109
    wire wen_instr_b110;        // write enable of INSTR_B110
    wire wen_instr_b111;        // write enable of INSTR_B111
    wire wen_instr_b112;        // write enable of INSTR_B112
    wire wen_instr_b113;        // write enable of INSTR_B113
    wire wen_instr_b114;        // write enable of INSTR_B114
    wire wen_instr_b115;        // write enable of INSTR_B115
    wire wen_instr_b116;        // write enable of INSTR_B116
    wire wen_instr_b117;        // write enable of INSTR_B117
    wire wen_instr_b118;        // write enable of INSTR_B118
    wire wen_instr_b119;        // write enable of INSTR_B119
    wire wen_instr_b120;        // write enable of INSTR_B120
    wire wen_instr_b121;        // write enable of INSTR_B121
    wire wen_instr_b122;        // write enable of INSTR_B122
    wire wen_instr_b123;        // write enable of INSTR_B123
    wire wen_instr_b124;        // write enable of INSTR_B124
    wire wen_instr_b125;        // write enable of INSTR_B125
    wire wen_instr_b126;        // write enable of INSTR_B126
    wire wen_instr_b127;        // write enable of INSTR_B127
    wire wen_irq0_inte;         // write enable of IRQ0_INTE
    wire wen_irq1_inte;         // write enable of IRQ1_INTE
    wire wen_irq0_inte2;        // write enable of IRQ0_INTE2
    wire wen_irq1_inte2;        // write enable of IRQ1_INTE2
    wire wen_irq0_intf;         // write enable of IRQ0_INTF
    wire wen_irq1_intf;         // write enable of IRQ1_INTF
    wire wen_irq0_intf2;        // write enable of IRQ0_INTF2
    wire wen_irq1_intf2;        // write enable of IRQ1_INTF2
    wire wen_sm0_prescale;      // write enable of SM0_PRESCALE
    wire wen_sm1_prescale;      // write enable of SM1_PRESCALE
    wire wen_sm2_prescale;      // write enable of SM2_PRESCALE
    wire wen_sm3_prescale;      // write enable of SM3_PRESCALE
    wire wen_sm0_ev_en;         // write enable of SM0_EV_EN
    wire wen_sm1_ev_en;         // write enable of SM1_EV_EN
    wire wen_sm2_ev_en;         // write enable of SM2_EV_EN
    wire wen_sm3_ev_en;         // write enable of SM3_EV_EN
    wire wen_sm0_ev_sel;        // write enable of SM0_EV_SEL
    wire wen_sm1_ev_sel;        // write enable of SM1_EV_SEL
    wire wen_sm2_ev_sel;        // write enable of SM2_EV_SEL
    wire wen_sm3_ev_sel;        // write enable of SM3_EV_SEL
    wire wen_sm0_ev_status;     // write enable of SM0_EV_STATUS
    wire wen_sm1_ev_status;     // write enable of SM1_EV_STATUS
    wire wen_sm2_ev_status;     // write enable of SM2_EV_STATUS
    wire wen_sm3_ev_status;     // write enable of SM3_EV_STATUS
    wire wen_sm0_sched_status;  // write enable of SM0_SCHED_STATUS
    wire wen_sm1_sched_status;  // write enable of SM1_SCHED_STATUS
    wire wen_sm2_sched_status;  // write enable of SM2_SCHED_STATUS
    wire wen_sm3_sched_status;  // write enable of SM3_SCHED_STATUS
    wire wen_sm0_capture_sel;   // write enable of SM0_CAPTURE_SEL
    wire wen_sm1_capture_sel;   // write enable of SM1_CAPTURE_SEL
    wire wen_sm2_capture_sel;   // write enable of SM2_CAPTURE_SEL
    wire wen_sm3_capture_sel;   // write enable of SM3_CAPTURE_SEL
    wire wen_sm0_capture_cmd;   // write enable of SM0_CAPTURE_CMD
    wire wen_sm1_capture_cmd;   // write enable of SM1_CAPTURE_CMD
    wire wen_sm2_capture_cmd;   // write enable of SM2_CAPTURE_CMD
    wire wen_sm3_capture_cmd;   // write enable of SM3_CAPTURE_CMD
    wire try_txf0;              // write attempt of TXF0: high for a write the zone refuses too (wen_txf0 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_txf1;              // write attempt of TXF1: high for a write the zone refuses too (wen_txf1 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_txf2;              // write attempt of TXF2: high for a write the zone refuses too (wen_txf2 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_txf3;              // write attempt of TXF3: high for a write the zone refuses too (wen_txf3 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_trip_rearm;        // write attempt of TRIP_REARM: high for a write the zone refuses too (wen_trip_rearm is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a0;          // write attempt of INSTR_A0: high for a write the zone refuses too (wen_instr_a0 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a1;          // write attempt of INSTR_A1: high for a write the zone refuses too (wen_instr_a1 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a2;          // write attempt of INSTR_A2: high for a write the zone refuses too (wen_instr_a2 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a3;          // write attempt of INSTR_A3: high for a write the zone refuses too (wen_instr_a3 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a4;          // write attempt of INSTR_A4: high for a write the zone refuses too (wen_instr_a4 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a5;          // write attempt of INSTR_A5: high for a write the zone refuses too (wen_instr_a5 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a6;          // write attempt of INSTR_A6: high for a write the zone refuses too (wen_instr_a6 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a7;          // write attempt of INSTR_A7: high for a write the zone refuses too (wen_instr_a7 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a8;          // write attempt of INSTR_A8: high for a write the zone refuses too (wen_instr_a8 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a9;          // write attempt of INSTR_A9: high for a write the zone refuses too (wen_instr_a9 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a10;         // write attempt of INSTR_A10: high for a write the zone refuses too (wen_instr_a10 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a11;         // write attempt of INSTR_A11: high for a write the zone refuses too (wen_instr_a11 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a12;         // write attempt of INSTR_A12: high for a write the zone refuses too (wen_instr_a12 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a13;         // write attempt of INSTR_A13: high for a write the zone refuses too (wen_instr_a13 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a14;         // write attempt of INSTR_A14: high for a write the zone refuses too (wen_instr_a14 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a15;         // write attempt of INSTR_A15: high for a write the zone refuses too (wen_instr_a15 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a16;         // write attempt of INSTR_A16: high for a write the zone refuses too (wen_instr_a16 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a17;         // write attempt of INSTR_A17: high for a write the zone refuses too (wen_instr_a17 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a18;         // write attempt of INSTR_A18: high for a write the zone refuses too (wen_instr_a18 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a19;         // write attempt of INSTR_A19: high for a write the zone refuses too (wen_instr_a19 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a20;         // write attempt of INSTR_A20: high for a write the zone refuses too (wen_instr_a20 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a21;         // write attempt of INSTR_A21: high for a write the zone refuses too (wen_instr_a21 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a22;         // write attempt of INSTR_A22: high for a write the zone refuses too (wen_instr_a22 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a23;         // write attempt of INSTR_A23: high for a write the zone refuses too (wen_instr_a23 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a24;         // write attempt of INSTR_A24: high for a write the zone refuses too (wen_instr_a24 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a25;         // write attempt of INSTR_A25: high for a write the zone refuses too (wen_instr_a25 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a26;         // write attempt of INSTR_A26: high for a write the zone refuses too (wen_instr_a26 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a27;         // write attempt of INSTR_A27: high for a write the zone refuses too (wen_instr_a27 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a28;         // write attempt of INSTR_A28: high for a write the zone refuses too (wen_instr_a28 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a29;         // write attempt of INSTR_A29: high for a write the zone refuses too (wen_instr_a29 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a30;         // write attempt of INSTR_A30: high for a write the zone refuses too (wen_instr_a30 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a31;         // write attempt of INSTR_A31: high for a write the zone refuses too (wen_instr_a31 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a32;         // write attempt of INSTR_A32: high for a write the zone refuses too (wen_instr_a32 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a33;         // write attempt of INSTR_A33: high for a write the zone refuses too (wen_instr_a33 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a34;         // write attempt of INSTR_A34: high for a write the zone refuses too (wen_instr_a34 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a35;         // write attempt of INSTR_A35: high for a write the zone refuses too (wen_instr_a35 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a36;         // write attempt of INSTR_A36: high for a write the zone refuses too (wen_instr_a36 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a37;         // write attempt of INSTR_A37: high for a write the zone refuses too (wen_instr_a37 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a38;         // write attempt of INSTR_A38: high for a write the zone refuses too (wen_instr_a38 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a39;         // write attempt of INSTR_A39: high for a write the zone refuses too (wen_instr_a39 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a40;         // write attempt of INSTR_A40: high for a write the zone refuses too (wen_instr_a40 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a41;         // write attempt of INSTR_A41: high for a write the zone refuses too (wen_instr_a41 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a42;         // write attempt of INSTR_A42: high for a write the zone refuses too (wen_instr_a42 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a43;         // write attempt of INSTR_A43: high for a write the zone refuses too (wen_instr_a43 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a44;         // write attempt of INSTR_A44: high for a write the zone refuses too (wen_instr_a44 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a45;         // write attempt of INSTR_A45: high for a write the zone refuses too (wen_instr_a45 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a46;         // write attempt of INSTR_A46: high for a write the zone refuses too (wen_instr_a46 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a47;         // write attempt of INSTR_A47: high for a write the zone refuses too (wen_instr_a47 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a48;         // write attempt of INSTR_A48: high for a write the zone refuses too (wen_instr_a48 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a49;         // write attempt of INSTR_A49: high for a write the zone refuses too (wen_instr_a49 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a50;         // write attempt of INSTR_A50: high for a write the zone refuses too (wen_instr_a50 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a51;         // write attempt of INSTR_A51: high for a write the zone refuses too (wen_instr_a51 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a52;         // write attempt of INSTR_A52: high for a write the zone refuses too (wen_instr_a52 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a53;         // write attempt of INSTR_A53: high for a write the zone refuses too (wen_instr_a53 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a54;         // write attempt of INSTR_A54: high for a write the zone refuses too (wen_instr_a54 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a55;         // write attempt of INSTR_A55: high for a write the zone refuses too (wen_instr_a55 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a56;         // write attempt of INSTR_A56: high for a write the zone refuses too (wen_instr_a56 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a57;         // write attempt of INSTR_A57: high for a write the zone refuses too (wen_instr_a57 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a58;         // write attempt of INSTR_A58: high for a write the zone refuses too (wen_instr_a58 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a59;         // write attempt of INSTR_A59: high for a write the zone refuses too (wen_instr_a59 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a60;         // write attempt of INSTR_A60: high for a write the zone refuses too (wen_instr_a60 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a61;         // write attempt of INSTR_A61: high for a write the zone refuses too (wen_instr_a61 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a62;         // write attempt of INSTR_A62: high for a write the zone refuses too (wen_instr_a62 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a63;         // write attempt of INSTR_A63: high for a write the zone refuses too (wen_instr_a63 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a64;         // write attempt of INSTR_A64: high for a write the zone refuses too (wen_instr_a64 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a65;         // write attempt of INSTR_A65: high for a write the zone refuses too (wen_instr_a65 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a66;         // write attempt of INSTR_A66: high for a write the zone refuses too (wen_instr_a66 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a67;         // write attempt of INSTR_A67: high for a write the zone refuses too (wen_instr_a67 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a68;         // write attempt of INSTR_A68: high for a write the zone refuses too (wen_instr_a68 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a69;         // write attempt of INSTR_A69: high for a write the zone refuses too (wen_instr_a69 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a70;         // write attempt of INSTR_A70: high for a write the zone refuses too (wen_instr_a70 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a71;         // write attempt of INSTR_A71: high for a write the zone refuses too (wen_instr_a71 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a72;         // write attempt of INSTR_A72: high for a write the zone refuses too (wen_instr_a72 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a73;         // write attempt of INSTR_A73: high for a write the zone refuses too (wen_instr_a73 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a74;         // write attempt of INSTR_A74: high for a write the zone refuses too (wen_instr_a74 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a75;         // write attempt of INSTR_A75: high for a write the zone refuses too (wen_instr_a75 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a76;         // write attempt of INSTR_A76: high for a write the zone refuses too (wen_instr_a76 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a77;         // write attempt of INSTR_A77: high for a write the zone refuses too (wen_instr_a77 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a78;         // write attempt of INSTR_A78: high for a write the zone refuses too (wen_instr_a78 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a79;         // write attempt of INSTR_A79: high for a write the zone refuses too (wen_instr_a79 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a80;         // write attempt of INSTR_A80: high for a write the zone refuses too (wen_instr_a80 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a81;         // write attempt of INSTR_A81: high for a write the zone refuses too (wen_instr_a81 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a82;         // write attempt of INSTR_A82: high for a write the zone refuses too (wen_instr_a82 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a83;         // write attempt of INSTR_A83: high for a write the zone refuses too (wen_instr_a83 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a84;         // write attempt of INSTR_A84: high for a write the zone refuses too (wen_instr_a84 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a85;         // write attempt of INSTR_A85: high for a write the zone refuses too (wen_instr_a85 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a86;         // write attempt of INSTR_A86: high for a write the zone refuses too (wen_instr_a86 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a87;         // write attempt of INSTR_A87: high for a write the zone refuses too (wen_instr_a87 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a88;         // write attempt of INSTR_A88: high for a write the zone refuses too (wen_instr_a88 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a89;         // write attempt of INSTR_A89: high for a write the zone refuses too (wen_instr_a89 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a90;         // write attempt of INSTR_A90: high for a write the zone refuses too (wen_instr_a90 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a91;         // write attempt of INSTR_A91: high for a write the zone refuses too (wen_instr_a91 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a92;         // write attempt of INSTR_A92: high for a write the zone refuses too (wen_instr_a92 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a93;         // write attempt of INSTR_A93: high for a write the zone refuses too (wen_instr_a93 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a94;         // write attempt of INSTR_A94: high for a write the zone refuses too (wen_instr_a94 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a95;         // write attempt of INSTR_A95: high for a write the zone refuses too (wen_instr_a95 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a96;         // write attempt of INSTR_A96: high for a write the zone refuses too (wen_instr_a96 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a97;         // write attempt of INSTR_A97: high for a write the zone refuses too (wen_instr_a97 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a98;         // write attempt of INSTR_A98: high for a write the zone refuses too (wen_instr_a98 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a99;         // write attempt of INSTR_A99: high for a write the zone refuses too (wen_instr_a99 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a100;        // write attempt of INSTR_A100: high for a write the zone refuses too (wen_instr_a100 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a101;        // write attempt of INSTR_A101: high for a write the zone refuses too (wen_instr_a101 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a102;        // write attempt of INSTR_A102: high for a write the zone refuses too (wen_instr_a102 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a103;        // write attempt of INSTR_A103: high for a write the zone refuses too (wen_instr_a103 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a104;        // write attempt of INSTR_A104: high for a write the zone refuses too (wen_instr_a104 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a105;        // write attempt of INSTR_A105: high for a write the zone refuses too (wen_instr_a105 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a106;        // write attempt of INSTR_A106: high for a write the zone refuses too (wen_instr_a106 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a107;        // write attempt of INSTR_A107: high for a write the zone refuses too (wen_instr_a107 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a108;        // write attempt of INSTR_A108: high for a write the zone refuses too (wen_instr_a108 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a109;        // write attempt of INSTR_A109: high for a write the zone refuses too (wen_instr_a109 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a110;        // write attempt of INSTR_A110: high for a write the zone refuses too (wen_instr_a110 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a111;        // write attempt of INSTR_A111: high for a write the zone refuses too (wen_instr_a111 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a112;        // write attempt of INSTR_A112: high for a write the zone refuses too (wen_instr_a112 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a113;        // write attempt of INSTR_A113: high for a write the zone refuses too (wen_instr_a113 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a114;        // write attempt of INSTR_A114: high for a write the zone refuses too (wen_instr_a114 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a115;        // write attempt of INSTR_A115: high for a write the zone refuses too (wen_instr_a115 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a116;        // write attempt of INSTR_A116: high for a write the zone refuses too (wen_instr_a116 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a117;        // write attempt of INSTR_A117: high for a write the zone refuses too (wen_instr_a117 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a118;        // write attempt of INSTR_A118: high for a write the zone refuses too (wen_instr_a118 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a119;        // write attempt of INSTR_A119: high for a write the zone refuses too (wen_instr_a119 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a120;        // write attempt of INSTR_A120: high for a write the zone refuses too (wen_instr_a120 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a121;        // write attempt of INSTR_A121: high for a write the zone refuses too (wen_instr_a121 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a122;        // write attempt of INSTR_A122: high for a write the zone refuses too (wen_instr_a122 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a123;        // write attempt of INSTR_A123: high for a write the zone refuses too (wen_instr_a123 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a124;        // write attempt of INSTR_A124: high for a write the zone refuses too (wen_instr_a124 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a125;        // write attempt of INSTR_A125: high for a write the zone refuses too (wen_instr_a125 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a126;        // write attempt of INSTR_A126: high for a write the zone refuses too (wen_instr_a126 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_a127;        // write attempt of INSTR_A127: high for a write the zone refuses too (wen_instr_a127 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b0;          // write attempt of INSTR_B0: high for a write the zone refuses too (wen_instr_b0 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b1;          // write attempt of INSTR_B1: high for a write the zone refuses too (wen_instr_b1 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b2;          // write attempt of INSTR_B2: high for a write the zone refuses too (wen_instr_b2 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b3;          // write attempt of INSTR_B3: high for a write the zone refuses too (wen_instr_b3 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b4;          // write attempt of INSTR_B4: high for a write the zone refuses too (wen_instr_b4 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b5;          // write attempt of INSTR_B5: high for a write the zone refuses too (wen_instr_b5 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b6;          // write attempt of INSTR_B6: high for a write the zone refuses too (wen_instr_b6 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b7;          // write attempt of INSTR_B7: high for a write the zone refuses too (wen_instr_b7 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b8;          // write attempt of INSTR_B8: high for a write the zone refuses too (wen_instr_b8 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b9;          // write attempt of INSTR_B9: high for a write the zone refuses too (wen_instr_b9 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b10;         // write attempt of INSTR_B10: high for a write the zone refuses too (wen_instr_b10 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b11;         // write attempt of INSTR_B11: high for a write the zone refuses too (wen_instr_b11 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b12;         // write attempt of INSTR_B12: high for a write the zone refuses too (wen_instr_b12 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b13;         // write attempt of INSTR_B13: high for a write the zone refuses too (wen_instr_b13 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b14;         // write attempt of INSTR_B14: high for a write the zone refuses too (wen_instr_b14 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b15;         // write attempt of INSTR_B15: high for a write the zone refuses too (wen_instr_b15 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b16;         // write attempt of INSTR_B16: high for a write the zone refuses too (wen_instr_b16 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b17;         // write attempt of INSTR_B17: high for a write the zone refuses too (wen_instr_b17 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b18;         // write attempt of INSTR_B18: high for a write the zone refuses too (wen_instr_b18 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b19;         // write attempt of INSTR_B19: high for a write the zone refuses too (wen_instr_b19 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b20;         // write attempt of INSTR_B20: high for a write the zone refuses too (wen_instr_b20 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b21;         // write attempt of INSTR_B21: high for a write the zone refuses too (wen_instr_b21 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b22;         // write attempt of INSTR_B22: high for a write the zone refuses too (wen_instr_b22 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b23;         // write attempt of INSTR_B23: high for a write the zone refuses too (wen_instr_b23 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b24;         // write attempt of INSTR_B24: high for a write the zone refuses too (wen_instr_b24 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b25;         // write attempt of INSTR_B25: high for a write the zone refuses too (wen_instr_b25 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b26;         // write attempt of INSTR_B26: high for a write the zone refuses too (wen_instr_b26 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b27;         // write attempt of INSTR_B27: high for a write the zone refuses too (wen_instr_b27 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b28;         // write attempt of INSTR_B28: high for a write the zone refuses too (wen_instr_b28 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b29;         // write attempt of INSTR_B29: high for a write the zone refuses too (wen_instr_b29 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b30;         // write attempt of INSTR_B30: high for a write the zone refuses too (wen_instr_b30 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b31;         // write attempt of INSTR_B31: high for a write the zone refuses too (wen_instr_b31 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b32;         // write attempt of INSTR_B32: high for a write the zone refuses too (wen_instr_b32 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b33;         // write attempt of INSTR_B33: high for a write the zone refuses too (wen_instr_b33 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b34;         // write attempt of INSTR_B34: high for a write the zone refuses too (wen_instr_b34 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b35;         // write attempt of INSTR_B35: high for a write the zone refuses too (wen_instr_b35 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b36;         // write attempt of INSTR_B36: high for a write the zone refuses too (wen_instr_b36 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b37;         // write attempt of INSTR_B37: high for a write the zone refuses too (wen_instr_b37 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b38;         // write attempt of INSTR_B38: high for a write the zone refuses too (wen_instr_b38 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b39;         // write attempt of INSTR_B39: high for a write the zone refuses too (wen_instr_b39 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b40;         // write attempt of INSTR_B40: high for a write the zone refuses too (wen_instr_b40 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b41;         // write attempt of INSTR_B41: high for a write the zone refuses too (wen_instr_b41 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b42;         // write attempt of INSTR_B42: high for a write the zone refuses too (wen_instr_b42 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b43;         // write attempt of INSTR_B43: high for a write the zone refuses too (wen_instr_b43 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b44;         // write attempt of INSTR_B44: high for a write the zone refuses too (wen_instr_b44 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b45;         // write attempt of INSTR_B45: high for a write the zone refuses too (wen_instr_b45 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b46;         // write attempt of INSTR_B46: high for a write the zone refuses too (wen_instr_b46 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b47;         // write attempt of INSTR_B47: high for a write the zone refuses too (wen_instr_b47 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b48;         // write attempt of INSTR_B48: high for a write the zone refuses too (wen_instr_b48 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b49;         // write attempt of INSTR_B49: high for a write the zone refuses too (wen_instr_b49 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b50;         // write attempt of INSTR_B50: high for a write the zone refuses too (wen_instr_b50 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b51;         // write attempt of INSTR_B51: high for a write the zone refuses too (wen_instr_b51 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b52;         // write attempt of INSTR_B52: high for a write the zone refuses too (wen_instr_b52 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b53;         // write attempt of INSTR_B53: high for a write the zone refuses too (wen_instr_b53 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b54;         // write attempt of INSTR_B54: high for a write the zone refuses too (wen_instr_b54 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b55;         // write attempt of INSTR_B55: high for a write the zone refuses too (wen_instr_b55 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b56;         // write attempt of INSTR_B56: high for a write the zone refuses too (wen_instr_b56 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b57;         // write attempt of INSTR_B57: high for a write the zone refuses too (wen_instr_b57 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b58;         // write attempt of INSTR_B58: high for a write the zone refuses too (wen_instr_b58 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b59;         // write attempt of INSTR_B59: high for a write the zone refuses too (wen_instr_b59 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b60;         // write attempt of INSTR_B60: high for a write the zone refuses too (wen_instr_b60 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b61;         // write attempt of INSTR_B61: high for a write the zone refuses too (wen_instr_b61 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b62;         // write attempt of INSTR_B62: high for a write the zone refuses too (wen_instr_b62 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b63;         // write attempt of INSTR_B63: high for a write the zone refuses too (wen_instr_b63 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b64;         // write attempt of INSTR_B64: high for a write the zone refuses too (wen_instr_b64 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b65;         // write attempt of INSTR_B65: high for a write the zone refuses too (wen_instr_b65 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b66;         // write attempt of INSTR_B66: high for a write the zone refuses too (wen_instr_b66 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b67;         // write attempt of INSTR_B67: high for a write the zone refuses too (wen_instr_b67 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b68;         // write attempt of INSTR_B68: high for a write the zone refuses too (wen_instr_b68 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b69;         // write attempt of INSTR_B69: high for a write the zone refuses too (wen_instr_b69 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b70;         // write attempt of INSTR_B70: high for a write the zone refuses too (wen_instr_b70 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b71;         // write attempt of INSTR_B71: high for a write the zone refuses too (wen_instr_b71 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b72;         // write attempt of INSTR_B72: high for a write the zone refuses too (wen_instr_b72 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b73;         // write attempt of INSTR_B73: high for a write the zone refuses too (wen_instr_b73 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b74;         // write attempt of INSTR_B74: high for a write the zone refuses too (wen_instr_b74 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b75;         // write attempt of INSTR_B75: high for a write the zone refuses too (wen_instr_b75 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b76;         // write attempt of INSTR_B76: high for a write the zone refuses too (wen_instr_b76 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b77;         // write attempt of INSTR_B77: high for a write the zone refuses too (wen_instr_b77 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b78;         // write attempt of INSTR_B78: high for a write the zone refuses too (wen_instr_b78 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b79;         // write attempt of INSTR_B79: high for a write the zone refuses too (wen_instr_b79 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b80;         // write attempt of INSTR_B80: high for a write the zone refuses too (wen_instr_b80 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b81;         // write attempt of INSTR_B81: high for a write the zone refuses too (wen_instr_b81 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b82;         // write attempt of INSTR_B82: high for a write the zone refuses too (wen_instr_b82 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b83;         // write attempt of INSTR_B83: high for a write the zone refuses too (wen_instr_b83 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b84;         // write attempt of INSTR_B84: high for a write the zone refuses too (wen_instr_b84 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b85;         // write attempt of INSTR_B85: high for a write the zone refuses too (wen_instr_b85 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b86;         // write attempt of INSTR_B86: high for a write the zone refuses too (wen_instr_b86 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b87;         // write attempt of INSTR_B87: high for a write the zone refuses too (wen_instr_b87 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b88;         // write attempt of INSTR_B88: high for a write the zone refuses too (wen_instr_b88 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b89;         // write attempt of INSTR_B89: high for a write the zone refuses too (wen_instr_b89 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b90;         // write attempt of INSTR_B90: high for a write the zone refuses too (wen_instr_b90 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b91;         // write attempt of INSTR_B91: high for a write the zone refuses too (wen_instr_b91 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b92;         // write attempt of INSTR_B92: high for a write the zone refuses too (wen_instr_b92 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b93;         // write attempt of INSTR_B93: high for a write the zone refuses too (wen_instr_b93 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b94;         // write attempt of INSTR_B94: high for a write the zone refuses too (wen_instr_b94 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b95;         // write attempt of INSTR_B95: high for a write the zone refuses too (wen_instr_b95 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b96;         // write attempt of INSTR_B96: high for a write the zone refuses too (wen_instr_b96 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b97;         // write attempt of INSTR_B97: high for a write the zone refuses too (wen_instr_b97 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b98;         // write attempt of INSTR_B98: high for a write the zone refuses too (wen_instr_b98 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b99;         // write attempt of INSTR_B99: high for a write the zone refuses too (wen_instr_b99 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b100;        // write attempt of INSTR_B100: high for a write the zone refuses too (wen_instr_b100 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b101;        // write attempt of INSTR_B101: high for a write the zone refuses too (wen_instr_b101 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b102;        // write attempt of INSTR_B102: high for a write the zone refuses too (wen_instr_b102 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b103;        // write attempt of INSTR_B103: high for a write the zone refuses too (wen_instr_b103 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b104;        // write attempt of INSTR_B104: high for a write the zone refuses too (wen_instr_b104 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b105;        // write attempt of INSTR_B105: high for a write the zone refuses too (wen_instr_b105 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b106;        // write attempt of INSTR_B106: high for a write the zone refuses too (wen_instr_b106 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b107;        // write attempt of INSTR_B107: high for a write the zone refuses too (wen_instr_b107 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b108;        // write attempt of INSTR_B108: high for a write the zone refuses too (wen_instr_b108 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b109;        // write attempt of INSTR_B109: high for a write the zone refuses too (wen_instr_b109 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b110;        // write attempt of INSTR_B110: high for a write the zone refuses too (wen_instr_b110 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b111;        // write attempt of INSTR_B111: high for a write the zone refuses too (wen_instr_b111 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b112;        // write attempt of INSTR_B112: high for a write the zone refuses too (wen_instr_b112 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b113;        // write attempt of INSTR_B113: high for a write the zone refuses too (wen_instr_b113 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b114;        // write attempt of INSTR_B114: high for a write the zone refuses too (wen_instr_b114 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b115;        // write attempt of INSTR_B115: high for a write the zone refuses too (wen_instr_b115 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b116;        // write attempt of INSTR_B116: high for a write the zone refuses too (wen_instr_b116 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b117;        // write attempt of INSTR_B117: high for a write the zone refuses too (wen_instr_b117 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b118;        // write attempt of INSTR_B118: high for a write the zone refuses too (wen_instr_b118 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b119;        // write attempt of INSTR_B119: high for a write the zone refuses too (wen_instr_b119 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b120;        // write attempt of INSTR_B120: high for a write the zone refuses too (wen_instr_b120 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b121;        // write attempt of INSTR_B121: high for a write the zone refuses too (wen_instr_b121 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b122;        // write attempt of INSTR_B122: high for a write the zone refuses too (wen_instr_b122 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b123;        // write attempt of INSTR_B123: high for a write the zone refuses too (wen_instr_b123 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b124;        // write attempt of INSTR_B124: high for a write the zone refuses too (wen_instr_b124 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b125;        // write attempt of INSTR_B125: high for a write the zone refuses too (wen_instr_b125 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b126;        // write attempt of INSTR_B126: high for a write the zone refuses too (wen_instr_b126 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_instr_b127;        // write attempt of INSTR_B127: high for a write the zone refuses too (wen_instr_b127 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire ren_fdebug;            // read enable of FDEBUG
    wire ren_rxf0;              // read enable of RXF0
    wire ren_rxf1;              // read enable of RXF1
    wire ren_rxf2;              // read enable of RXF2
    wire ren_rxf3;              // read enable of RXF3
    wire ren_sm0_ev_status;     // read enable of SM0_EV_STATUS
    wire ren_sm1_ev_status;     // read enable of SM1_EV_STATUS
    wire ren_sm2_ev_status;     // read enable of SM2_EV_STATUS
    wire ren_sm3_ev_status;     // read enable of SM3_EV_STATUS
    wire ren_sm0_sched_status;  // read enable of SM0_SCHED_STATUS
    wire ren_sm1_sched_status;  // read enable of SM1_SCHED_STATUS
    wire ren_sm2_sched_status;  // read enable of SM2_SCHED_STATUS
    wire ren_sm3_sched_status;  // read enable of SM3_SCHED_STATUS

    // Register field wires: read them in your logic, drive the ones marked
    wire         ctrl_sm0_enable;                      // CTRL.SM0_ENABLE [0:0] rw
    wire         ctrl_sm0_enable_stop;                 // CTRL.SM0_ENABLE [0:0] rw source stop: clear, drive it in your logic
    wire         ctrl_sm1_enable;                      // CTRL.SM1_ENABLE [1:1] rw
    wire         ctrl_sm1_enable_stop;                 // CTRL.SM1_ENABLE [1:1] rw source stop: clear, drive it in your logic
    wire         ctrl_sm2_enable;                      // CTRL.SM2_ENABLE [2:2] rw
    wire         ctrl_sm2_enable_stop;                 // CTRL.SM2_ENABLE [2:2] rw source stop: clear, drive it in your logic
    wire         ctrl_sm3_enable;                      // CTRL.SM3_ENABLE [3:3] rw
    wire         ctrl_sm3_enable_stop;                 // CTRL.SM3_ENABLE [3:3] rw source stop: clear, drive it in your logic
    wire [3:0]   ctrl_sm_restart;                      // CTRL.SM_RESTART [7:4] wf, strobe wen_ctrl
    wire [3:0]   ctrl_clkdiv_restart;                  // CTRL.CLKDIV_RESTART [11:8] wf, strobe wen_ctrl
    wire         ctrl_arm;                             // CTRL.ARM [12:12] wf, strobe wen_ctrl
    wire [3:0]   ctrl_fifo_clear;                      // CTRL.FIFO_CLEAR [19:16] wf, strobe wen_ctrl
    wire [3:0]   fstat_rxfull;                         // FSTAT.RXFULL [3:0] ro, drive it in your logic
    wire [3:0]   fstat_rxempty;                        // FSTAT.RXEMPTY [11:8] ro, drive it in your logic
    wire [3:0]   fstat_txfull;                         // FSTAT.TXFULL [19:16] ro, drive it in your logic
    wire [3:0]   fstat_txempty;                        // FSTAT.TXEMPTY [27:24] ro, drive it in your logic
    wire [3:0]   fdebug_merged;                        // FDEBUG.MERGED [7:4] ext, strobe wen_fdebug
    wire [3:0]   fdebug_merged_rdata;                  // FDEBUG.MERGED [7:4] ext read data, drive it; read strobe ren_fdebug
    wire [3:0]   fdebug_rxunder_set;                   // FDEBUG.RXUNDER [11:8] w1c source set: set, drive it in your logic
    wire [3:0]   fdebug_rxunder;                       // FDEBUG.RXUNDER [11:8] w1c status
    wire [3:0]   fdebug_txover_set;                    // FDEBUG.TXOVER [19:16] w1c source set: set, drive it in your logic
    wire [3:0]   fdebug_txover;                        // FDEBUG.TXOVER [19:16] w1c status
    wire [3:0]   fdebug_halted_set;                    // FDEBUG.HALTED [23:20] w1c source set: set, drive it in your logic
    wire [3:0]   fdebug_halted;                        // FDEBUG.HALTED [23:20] w1c status
    wire [3:0]   fdebug_illegal_set;                   // FDEBUG.ILLEGAL [31:28] w1c source set: set, drive it in your logic
    wire [3:0]   fdebug_illegal;                       // FDEBUG.ILLEGAL [31:28] w1c status
    wire [3:0]   flevel_tx0;                           // FLEVEL.TX0 [3:0] ro, drive it in your logic
    wire [3:0]   flevel_rx0;                           // FLEVEL.RX0 [7:4] ro, drive it in your logic
    wire [3:0]   flevel_tx1;                           // FLEVEL.TX1 [11:8] ro, drive it in your logic
    wire [3:0]   flevel_rx1;                           // FLEVEL.RX1 [15:12] ro, drive it in your logic
    wire [3:0]   flevel_tx2;                           // FLEVEL.TX2 [19:16] ro, drive it in your logic
    wire [3:0]   flevel_rx2;                           // FLEVEL.RX2 [23:20] ro, drive it in your logic
    wire [3:0]   flevel_tx3;                           // FLEVEL.TX3 [27:24] ro, drive it in your logic
    wire [3:0]   flevel_rx3;                           // FLEVEL.RX3 [31:28] ro, drive it in your logic
    wire [31:0]  txf0_value;                           // TXF0.VALUE [31:0] wf, strobe wen_txf0
    wire [31:0]  txf1_value;                           // TXF1.VALUE [31:0] wf, strobe wen_txf1
    wire [31:0]  txf2_value;                           // TXF2.VALUE [31:0] wf, strobe wen_txf2
    wire [31:0]  txf3_value;                           // TXF3.VALUE [31:0] wf, strobe wen_txf3
    wire [31:0]  rxf0_value;                           // RXF0.VALUE [31:0] rf, drive it; pop on ren_rxf0
    wire [31:0]  rxf1_value;                           // RXF1.VALUE [31:0] rf, drive it; pop on ren_rxf1
    wire [31:0]  rxf2_value;                           // RXF2.VALUE [31:0] rf, drive it; pop on ren_rxf2
    wire [31:0]  rxf3_value;                           // RXF3.VALUE [31:0] rf, drive it; pop on ren_rxf3
    wire [7:0]   irq_flags_sm0_clr;                    // IRQ.FLAGS [7:0] w1c source sm0_clr: clear, drive it in your logic
    wire [7:0]   irq_flags_sm1_clr;                    // IRQ.FLAGS [7:0] w1c source sm1_clr: clear, drive it in your logic
    wire [7:0]   irq_flags_sm2_clr;                    // IRQ.FLAGS [7:0] w1c source sm2_clr: clear, drive it in your logic
    wire [7:0]   irq_flags_sm3_clr;                    // IRQ.FLAGS [7:0] w1c source sm3_clr: clear, drive it in your logic
    wire [7:0]   irq_flags_frc;                        // IRQ.FLAGS [7:0] w1c source frc: set, drive it in your logic
    wire [7:0]   irq_flags_sm0_set;                    // IRQ.FLAGS [7:0] w1c source sm0_set: set, drive it in your logic
    wire [7:0]   irq_flags_sm1_set;                    // IRQ.FLAGS [7:0] w1c source sm1_set: set, drive it in your logic
    wire [7:0]   irq_flags_sm2_set;                    // IRQ.FLAGS [7:0] w1c source sm2_set: set, drive it in your logic
    wire [7:0]   irq_flags_sm3_set;                    // IRQ.FLAGS [7:0] w1c source sm3_set: set, drive it in your logic
    wire [7:0]   irq_flags;                            // IRQ.FLAGS [7:0] w1c status
    wire [7:0]   irq_force_flags;                      // IRQ_FORCE.FLAGS [7:0] wf, strobe wen_irq_force
    wire [3:0]   intr_rxnempty;                        // INTR.RXNEMPTY [3:0] ro, drive it in your logic
    wire [3:0]   intr_txnfull;                         // INTR.TXNFULL [7:4] ro, drive it in your logic
    wire [7:0]   intr_flag;                            // INTR.FLAG [15:8] ro, drive it in your logic
    wire [3:0]   intr_illegal;                         // INTR.ILLEGAL [19:16] ro, drive it in your logic
    wire [3:0]   intr_halted;                          // INTR.HALTED [23:20] ro, drive it in your logic
    wire [3:0]   intr_merged;                          // INTR.MERGED [27:24] ro, drive it in your logic
    wire [3:0]   intr_overrun;                         // INTR.OVERRUN [31:28] ro, drive it in your logic
    wire [1:0]   intr2_tripped;                        // INTR2.TRIPPED [1:0] ro, drive it in your logic
    wire [3:0]   intr2_missed_update;                  // INTR2.MISSED_UPDATE [7:4] ro, drive it in your logic
    wire [1:0]   dbg_halt_dbg_inhibit;                 // DBG_HALT.DBG_INHIBIT [1:0] rw
    wire [1:0]   dbg_halt_halted;                      // DBG_HALT.HALTED [9:8] ro, drive it in your logic
    wire [31:0]  timestamp_value;                      // TIMESTAMP.VALUE [31:0] ro, drive it in your logic
    wire         inhibit_sw_inhibit;                   // INHIBIT_SW.INHIBIT [0:0] rw
    wire         inhibit_cfg_illegal_en;               // INHIBIT_CFG.ILLEGAL_EN [1:1] rw
    wire         inhibit_cfg_clk_lost_en;              // INHIBIT_CFG.CLK_LOST_EN [2:2] rw
    wire         inhibit_cfg_ml_en;                    // INHIBIT_CFG.ML_EN [3:3] rw
    wire [3:0]   inhibit_cfg_missed_en;                // INHIBIT_CFG.MISSED_EN [7:4] rw
    wire [7:0]   inhibit_cfg_missed_k;                 // INHIBIT_CFG.MISSED_K [15:8] rw
    wire         trip0_cfg_en;                         // TRIP0_CFG.EN [0:0] rw
    wire         trip0_cfg_pol;                        // TRIP0_CFG.POL [1:1] rw
    wire         trip0_cfg_async_en;                   // TRIP0_CFG.ASYNC_EN [2:2] rw
    wire [7:0]   trip0_cfg_filter_n;                   // TRIP0_CFG.FILTER_N [15:8] rw
    wire         trip1_cfg_en;                         // TRIP1_CFG.EN [0:0] rw
    wire         trip1_cfg_pol;                        // TRIP1_CFG.POL [1:1] rw
    wire         trip1_cfg_async_en;                   // TRIP1_CFG.ASYNC_EN [2:2] rw
    wire [7:0]   trip1_cfg_filter_n;                   // TRIP1_CFG.FILTER_N [15:8] rw
    wire [1:0]   trip_status_latch;                    // TRIP_STATUS.LATCH [1:0] ro, drive it in your logic
    wire [1:0]   trip_status_trip_level;               // TRIP_STATUS.TRIP_LEVEL [3:2] ro, drive it in your logic
    wire [1:0]   trip_status_src_active;               // TRIP_STATUS.SRC_ACTIVE [5:4] ro, drive it in your logic
    wire         trip_status_armed;                    // TRIP_STATUS.ARMED [8:8] ro, drive it in your logic
    wire         trip_status_rearm_refused_set;        // TRIP_STATUS.REARM_REFUSED [16:16] w1c source set: set, drive it in your logic
    wire         trip_status_rearm_refused;            // TRIP_STATUS.REARM_REFUSED [16:16] w1c status
    wire [1:0]   trip_rearm_rearm;                     // TRIP_REARM.REARM [1:0] wf, strobe wen_trip_rearm
    wire [7:0]   trip_cause_cause0;                    // TRIP_CAUSE.CAUSE0 [7:0] ro, drive it in your logic
    wire [7:0]   trip_cause_cause1;                    // TRIP_CAUSE.CAUSE1 [15:8] ro, drive it in your logic
    wire [31:0]  trip0_mask_mask;                      // TRIP0_MASK.MASK [31:0] rw
    wire [31:0]  trip1_mask_mask;                      // TRIP1_MASK.MASK [31:0] rw
    wire [15:0]  pair_pair;                            // PAIR.PAIR [15:0] rw
    wire [7:0]   deadtime0_dt0;                        // DEADTIME0.DT0 [7:0] rw
    wire [7:0]   deadtime0_dt1;                        // DEADTIME0.DT1 [15:8] rw
    wire [7:0]   deadtime0_dt2;                        // DEADTIME0.DT2 [23:16] rw
    wire [7:0]   deadtime0_dt3;                        // DEADTIME0.DT3 [31:24] rw
    wire [7:0]   deadtime1_dt4;                        // DEADTIME1.DT4 [7:0] rw
    wire [7:0]   deadtime1_dt5;                        // DEADTIME1.DT5 [15:8] rw
    wire [7:0]   deadtime1_dt6;                        // DEADTIME1.DT6 [23:16] rw
    wire [7:0]   deadtime1_dt7;                        // DEADTIME1.DT7 [31:24] rw
    wire [7:0]   deadtime2_dt8;                        // DEADTIME2.DT8 [7:0] rw
    wire [7:0]   deadtime2_dt9;                        // DEADTIME2.DT9 [15:8] rw
    wire [7:0]   deadtime2_dt10;                       // DEADTIME2.DT10 [23:16] rw
    wire [7:0]   deadtime2_dt11;                       // DEADTIME2.DT11 [31:24] rw
    wire [31:0]  ch_level_level;                       // CH_LEVEL.LEVEL [31:0] ro, drive it in your logic
    wire [31:0]  ch_oe_oe;                             // CH_OE.OE [31:0] ro, drive it in your logic
    wire [31:0]  ch_forced_forced;                     // CH_FORCED.FORCED [31:0] ro, drive it in your logic
    wire [7:0]   deadtime3_dt12;                       // DEADTIME3.DT12 [7:0] rw
    wire [7:0]   deadtime3_dt13;                       // DEADTIME3.DT13 [15:8] rw
    wire [7:0]   deadtime3_dt14;                       // DEADTIME3.DT14 [23:16] rw
    wire [7:0]   deadtime3_dt15;                       // DEADTIME3.DT15 [31:24] rw
    wire [2:0]   sm0_io_cfg_side_base;                 // SM0_IO_CFG.SIDE_BASE [2:0] rw
    wire [2:0]   sm0_io_cfg_side_count;                // SM0_IO_CFG.SIDE_COUNT [6:4] rw
    wire         sm0_io_cfg_in_right;                  // SM0_IO_CFG.IN_RIGHT [8:8] rw
    wire         sm0_io_cfg_out_right;                 // SM0_IO_CFG.OUT_RIGHT [9:9] rw
    wire [2:0]   sm0_io_cfg_out_base;                  // SM0_IO_CFG.OUT_BASE [12:10] rw
    wire [2:0]   sm0_io_cfg_in_base;                   // SM0_IO_CFG.IN_BASE [15:13] rw
    wire [2:0]   sm1_io_cfg_side_base;                 // SM1_IO_CFG.SIDE_BASE [2:0] rw
    wire [2:0]   sm1_io_cfg_side_count;                // SM1_IO_CFG.SIDE_COUNT [6:4] rw
    wire         sm1_io_cfg_in_right;                  // SM1_IO_CFG.IN_RIGHT [8:8] rw
    wire         sm1_io_cfg_out_right;                 // SM1_IO_CFG.OUT_RIGHT [9:9] rw
    wire [2:0]   sm1_io_cfg_out_base;                  // SM1_IO_CFG.OUT_BASE [12:10] rw
    wire [2:0]   sm1_io_cfg_in_base;                   // SM1_IO_CFG.IN_BASE [15:13] rw
    wire [2:0]   sm2_io_cfg_side_base;                 // SM2_IO_CFG.SIDE_BASE [2:0] rw
    wire [2:0]   sm2_io_cfg_side_count;                // SM2_IO_CFG.SIDE_COUNT [6:4] rw
    wire         sm2_io_cfg_in_right;                  // SM2_IO_CFG.IN_RIGHT [8:8] rw
    wire         sm2_io_cfg_out_right;                 // SM2_IO_CFG.OUT_RIGHT [9:9] rw
    wire [2:0]   sm2_io_cfg_out_base;                  // SM2_IO_CFG.OUT_BASE [12:10] rw
    wire [2:0]   sm2_io_cfg_in_base;                   // SM2_IO_CFG.IN_BASE [15:13] rw
    wire [2:0]   sm3_io_cfg_side_base;                 // SM3_IO_CFG.SIDE_BASE [2:0] rw
    wire [2:0]   sm3_io_cfg_side_count;                // SM3_IO_CFG.SIDE_COUNT [6:4] rw
    wire         sm3_io_cfg_in_right;                  // SM3_IO_CFG.IN_RIGHT [8:8] rw
    wire         sm3_io_cfg_out_right;                 // SM3_IO_CFG.OUT_RIGHT [9:9] rw
    wire [2:0]   sm3_io_cfg_out_base;                  // SM3_IO_CFG.OUT_BASE [12:10] rw
    wire [2:0]   sm3_io_cfg_in_base;                   // SM3_IO_CFG.IN_BASE [15:13] rw
    wire         ch0_cfg_direct;                       // CH0_CFG.DIRECT [0:0] rw
    wire [1:0]   ch0_cfg_safe;                         // CH0_CFG.SAFE [7:6] rw
    wire         ch1_cfg_direct;                       // CH1_CFG.DIRECT [0:0] rw
    wire [1:0]   ch1_cfg_safe;                         // CH1_CFG.SAFE [7:6] rw
    wire         ch2_cfg_direct;                       // CH2_CFG.DIRECT [0:0] rw
    wire [1:0]   ch2_cfg_safe;                         // CH2_CFG.SAFE [7:6] rw
    wire         ch3_cfg_direct;                       // CH3_CFG.DIRECT [0:0] rw
    wire [1:0]   ch3_cfg_safe;                         // CH3_CFG.SAFE [7:6] rw
    wire         ch4_cfg_direct;                       // CH4_CFG.DIRECT [0:0] rw
    wire [1:0]   ch4_cfg_safe;                         // CH4_CFG.SAFE [7:6] rw
    wire         ch5_cfg_direct;                       // CH5_CFG.DIRECT [0:0] rw
    wire [1:0]   ch5_cfg_safe;                         // CH5_CFG.SAFE [7:6] rw
    wire         ch6_cfg_direct;                       // CH6_CFG.DIRECT [0:0] rw
    wire [1:0]   ch6_cfg_safe;                         // CH6_CFG.SAFE [7:6] rw
    wire         ch7_cfg_direct;                       // CH7_CFG.DIRECT [0:0] rw
    wire [1:0]   ch7_cfg_safe;                         // CH7_CFG.SAFE [7:6] rw
    wire         ch8_cfg_direct;                       // CH8_CFG.DIRECT [0:0] rw
    wire [1:0]   ch8_cfg_safe;                         // CH8_CFG.SAFE [7:6] rw
    wire         ch9_cfg_direct;                       // CH9_CFG.DIRECT [0:0] rw
    wire [1:0]   ch9_cfg_safe;                         // CH9_CFG.SAFE [7:6] rw
    wire         ch10_cfg_direct;                      // CH10_CFG.DIRECT [0:0] rw
    wire [1:0]   ch10_cfg_safe;                        // CH10_CFG.SAFE [7:6] rw
    wire         ch11_cfg_direct;                      // CH11_CFG.DIRECT [0:0] rw
    wire [1:0]   ch11_cfg_safe;                        // CH11_CFG.SAFE [7:6] rw
    wire         ch12_cfg_direct;                      // CH12_CFG.DIRECT [0:0] rw
    wire [1:0]   ch12_cfg_safe;                        // CH12_CFG.SAFE [7:6] rw
    wire         ch13_cfg_direct;                      // CH13_CFG.DIRECT [0:0] rw
    wire [1:0]   ch13_cfg_safe;                        // CH13_CFG.SAFE [7:6] rw
    wire         ch14_cfg_direct;                      // CH14_CFG.DIRECT [0:0] rw
    wire [1:0]   ch14_cfg_safe;                        // CH14_CFG.SAFE [7:6] rw
    wire         ch15_cfg_direct;                      // CH15_CFG.DIRECT [0:0] rw
    wire [1:0]   ch15_cfg_safe;                        // CH15_CFG.SAFE [7:6] rw
    wire         ch16_cfg_direct;                      // CH16_CFG.DIRECT [0:0] rw
    wire [1:0]   ch16_cfg_safe;                        // CH16_CFG.SAFE [7:6] rw
    wire         ch17_cfg_direct;                      // CH17_CFG.DIRECT [0:0] rw
    wire [1:0]   ch17_cfg_safe;                        // CH17_CFG.SAFE [7:6] rw
    wire         ch18_cfg_direct;                      // CH18_CFG.DIRECT [0:0] rw
    wire [1:0]   ch18_cfg_safe;                        // CH18_CFG.SAFE [7:6] rw
    wire         ch19_cfg_direct;                      // CH19_CFG.DIRECT [0:0] rw
    wire [1:0]   ch19_cfg_safe;                        // CH19_CFG.SAFE [7:6] rw
    wire         ch20_cfg_direct;                      // CH20_CFG.DIRECT [0:0] rw
    wire [1:0]   ch20_cfg_safe;                        // CH20_CFG.SAFE [7:6] rw
    wire         ch21_cfg_direct;                      // CH21_CFG.DIRECT [0:0] rw
    wire [1:0]   ch21_cfg_safe;                        // CH21_CFG.SAFE [7:6] rw
    wire         ch22_cfg_direct;                      // CH22_CFG.DIRECT [0:0] rw
    wire [1:0]   ch22_cfg_safe;                        // CH22_CFG.SAFE [7:6] rw
    wire         ch23_cfg_direct;                      // CH23_CFG.DIRECT [0:0] rw
    wire [1:0]   ch23_cfg_safe;                        // CH23_CFG.SAFE [7:6] rw
    wire         ch24_cfg_direct;                      // CH24_CFG.DIRECT [0:0] rw
    wire [1:0]   ch24_cfg_safe;                        // CH24_CFG.SAFE [7:6] rw
    wire         ch25_cfg_direct;                      // CH25_CFG.DIRECT [0:0] rw
    wire [1:0]   ch25_cfg_safe;                        // CH25_CFG.SAFE [7:6] rw
    wire         ch26_cfg_direct;                      // CH26_CFG.DIRECT [0:0] rw
    wire [1:0]   ch26_cfg_safe;                        // CH26_CFG.SAFE [7:6] rw
    wire         ch27_cfg_direct;                      // CH27_CFG.DIRECT [0:0] rw
    wire [1:0]   ch27_cfg_safe;                        // CH27_CFG.SAFE [7:6] rw
    wire         ch28_cfg_direct;                      // CH28_CFG.DIRECT [0:0] rw
    wire [1:0]   ch28_cfg_safe;                        // CH28_CFG.SAFE [7:6] rw
    wire         ch29_cfg_direct;                      // CH29_CFG.DIRECT [0:0] rw
    wire [1:0]   ch29_cfg_safe;                        // CH29_CFG.SAFE [7:6] rw
    wire         ch30_cfg_direct;                      // CH30_CFG.DIRECT [0:0] rw
    wire [1:0]   ch30_cfg_safe;                        // CH30_CFG.SAFE [7:6] rw
    wire         ch31_cfg_direct;                      // CH31_CFG.DIRECT [0:0] rw
    wire [1:0]   ch31_cfg_safe;                        // CH31_CFG.SAFE [7:6] rw
    wire [31:0]  instr_a0_instr;                       // INSTR_A0.INSTR [31:0] wf, strobe wen_instr_a0
    wire [31:0]  instr_a1_instr;                       // INSTR_A1.INSTR [31:0] wf, strobe wen_instr_a1
    wire [31:0]  instr_a2_instr;                       // INSTR_A2.INSTR [31:0] wf, strobe wen_instr_a2
    wire [31:0]  instr_a3_instr;                       // INSTR_A3.INSTR [31:0] wf, strobe wen_instr_a3
    wire [31:0]  instr_a4_instr;                       // INSTR_A4.INSTR [31:0] wf, strobe wen_instr_a4
    wire [31:0]  instr_a5_instr;                       // INSTR_A5.INSTR [31:0] wf, strobe wen_instr_a5
    wire [31:0]  instr_a6_instr;                       // INSTR_A6.INSTR [31:0] wf, strobe wen_instr_a6
    wire [31:0]  instr_a7_instr;                       // INSTR_A7.INSTR [31:0] wf, strobe wen_instr_a7
    wire [31:0]  instr_a8_instr;                       // INSTR_A8.INSTR [31:0] wf, strobe wen_instr_a8
    wire [31:0]  instr_a9_instr;                       // INSTR_A9.INSTR [31:0] wf, strobe wen_instr_a9
    wire [31:0]  instr_a10_instr;                      // INSTR_A10.INSTR [31:0] wf, strobe wen_instr_a10
    wire [31:0]  instr_a11_instr;                      // INSTR_A11.INSTR [31:0] wf, strobe wen_instr_a11
    wire [31:0]  instr_a12_instr;                      // INSTR_A12.INSTR [31:0] wf, strobe wen_instr_a12
    wire [31:0]  instr_a13_instr;                      // INSTR_A13.INSTR [31:0] wf, strobe wen_instr_a13
    wire [31:0]  instr_a14_instr;                      // INSTR_A14.INSTR [31:0] wf, strobe wen_instr_a14
    wire [31:0]  instr_a15_instr;                      // INSTR_A15.INSTR [31:0] wf, strobe wen_instr_a15
    wire [31:0]  instr_a16_instr;                      // INSTR_A16.INSTR [31:0] wf, strobe wen_instr_a16
    wire [31:0]  instr_a17_instr;                      // INSTR_A17.INSTR [31:0] wf, strobe wen_instr_a17
    wire [31:0]  instr_a18_instr;                      // INSTR_A18.INSTR [31:0] wf, strobe wen_instr_a18
    wire [31:0]  instr_a19_instr;                      // INSTR_A19.INSTR [31:0] wf, strobe wen_instr_a19
    wire [31:0]  instr_a20_instr;                      // INSTR_A20.INSTR [31:0] wf, strobe wen_instr_a20
    wire [31:0]  instr_a21_instr;                      // INSTR_A21.INSTR [31:0] wf, strobe wen_instr_a21
    wire [31:0]  instr_a22_instr;                      // INSTR_A22.INSTR [31:0] wf, strobe wen_instr_a22
    wire [31:0]  instr_a23_instr;                      // INSTR_A23.INSTR [31:0] wf, strobe wen_instr_a23
    wire [31:0]  instr_a24_instr;                      // INSTR_A24.INSTR [31:0] wf, strobe wen_instr_a24
    wire [31:0]  instr_a25_instr;                      // INSTR_A25.INSTR [31:0] wf, strobe wen_instr_a25
    wire [31:0]  instr_a26_instr;                      // INSTR_A26.INSTR [31:0] wf, strobe wen_instr_a26
    wire [31:0]  instr_a27_instr;                      // INSTR_A27.INSTR [31:0] wf, strobe wen_instr_a27
    wire [31:0]  instr_a28_instr;                      // INSTR_A28.INSTR [31:0] wf, strobe wen_instr_a28
    wire [31:0]  instr_a29_instr;                      // INSTR_A29.INSTR [31:0] wf, strobe wen_instr_a29
    wire [31:0]  instr_a30_instr;                      // INSTR_A30.INSTR [31:0] wf, strobe wen_instr_a30
    wire [31:0]  instr_a31_instr;                      // INSTR_A31.INSTR [31:0] wf, strobe wen_instr_a31
    wire [31:0]  instr_a32_instr;                      // INSTR_A32.INSTR [31:0] wf, strobe wen_instr_a32
    wire [31:0]  instr_a33_instr;                      // INSTR_A33.INSTR [31:0] wf, strobe wen_instr_a33
    wire [31:0]  instr_a34_instr;                      // INSTR_A34.INSTR [31:0] wf, strobe wen_instr_a34
    wire [31:0]  instr_a35_instr;                      // INSTR_A35.INSTR [31:0] wf, strobe wen_instr_a35
    wire [31:0]  instr_a36_instr;                      // INSTR_A36.INSTR [31:0] wf, strobe wen_instr_a36
    wire [31:0]  instr_a37_instr;                      // INSTR_A37.INSTR [31:0] wf, strobe wen_instr_a37
    wire [31:0]  instr_a38_instr;                      // INSTR_A38.INSTR [31:0] wf, strobe wen_instr_a38
    wire [31:0]  instr_a39_instr;                      // INSTR_A39.INSTR [31:0] wf, strobe wen_instr_a39
    wire [31:0]  instr_a40_instr;                      // INSTR_A40.INSTR [31:0] wf, strobe wen_instr_a40
    wire [31:0]  instr_a41_instr;                      // INSTR_A41.INSTR [31:0] wf, strobe wen_instr_a41
    wire [31:0]  instr_a42_instr;                      // INSTR_A42.INSTR [31:0] wf, strobe wen_instr_a42
    wire [31:0]  instr_a43_instr;                      // INSTR_A43.INSTR [31:0] wf, strobe wen_instr_a43
    wire [31:0]  instr_a44_instr;                      // INSTR_A44.INSTR [31:0] wf, strobe wen_instr_a44
    wire [31:0]  instr_a45_instr;                      // INSTR_A45.INSTR [31:0] wf, strobe wen_instr_a45
    wire [31:0]  instr_a46_instr;                      // INSTR_A46.INSTR [31:0] wf, strobe wen_instr_a46
    wire [31:0]  instr_a47_instr;                      // INSTR_A47.INSTR [31:0] wf, strobe wen_instr_a47
    wire [31:0]  instr_a48_instr;                      // INSTR_A48.INSTR [31:0] wf, strobe wen_instr_a48
    wire [31:0]  instr_a49_instr;                      // INSTR_A49.INSTR [31:0] wf, strobe wen_instr_a49
    wire [31:0]  instr_a50_instr;                      // INSTR_A50.INSTR [31:0] wf, strobe wen_instr_a50
    wire [31:0]  instr_a51_instr;                      // INSTR_A51.INSTR [31:0] wf, strobe wen_instr_a51
    wire [31:0]  instr_a52_instr;                      // INSTR_A52.INSTR [31:0] wf, strobe wen_instr_a52
    wire [31:0]  instr_a53_instr;                      // INSTR_A53.INSTR [31:0] wf, strobe wen_instr_a53
    wire [31:0]  instr_a54_instr;                      // INSTR_A54.INSTR [31:0] wf, strobe wen_instr_a54
    wire [31:0]  instr_a55_instr;                      // INSTR_A55.INSTR [31:0] wf, strobe wen_instr_a55
    wire [31:0]  instr_a56_instr;                      // INSTR_A56.INSTR [31:0] wf, strobe wen_instr_a56
    wire [31:0]  instr_a57_instr;                      // INSTR_A57.INSTR [31:0] wf, strobe wen_instr_a57
    wire [31:0]  instr_a58_instr;                      // INSTR_A58.INSTR [31:0] wf, strobe wen_instr_a58
    wire [31:0]  instr_a59_instr;                      // INSTR_A59.INSTR [31:0] wf, strobe wen_instr_a59
    wire [31:0]  instr_a60_instr;                      // INSTR_A60.INSTR [31:0] wf, strobe wen_instr_a60
    wire [31:0]  instr_a61_instr;                      // INSTR_A61.INSTR [31:0] wf, strobe wen_instr_a61
    wire [31:0]  instr_a62_instr;                      // INSTR_A62.INSTR [31:0] wf, strobe wen_instr_a62
    wire [31:0]  instr_a63_instr;                      // INSTR_A63.INSTR [31:0] wf, strobe wen_instr_a63
    wire [31:0]  instr_a64_instr;                      // INSTR_A64.INSTR [31:0] wf, strobe wen_instr_a64
    wire [31:0]  instr_a65_instr;                      // INSTR_A65.INSTR [31:0] wf, strobe wen_instr_a65
    wire [31:0]  instr_a66_instr;                      // INSTR_A66.INSTR [31:0] wf, strobe wen_instr_a66
    wire [31:0]  instr_a67_instr;                      // INSTR_A67.INSTR [31:0] wf, strobe wen_instr_a67
    wire [31:0]  instr_a68_instr;                      // INSTR_A68.INSTR [31:0] wf, strobe wen_instr_a68
    wire [31:0]  instr_a69_instr;                      // INSTR_A69.INSTR [31:0] wf, strobe wen_instr_a69
    wire [31:0]  instr_a70_instr;                      // INSTR_A70.INSTR [31:0] wf, strobe wen_instr_a70
    wire [31:0]  instr_a71_instr;                      // INSTR_A71.INSTR [31:0] wf, strobe wen_instr_a71
    wire [31:0]  instr_a72_instr;                      // INSTR_A72.INSTR [31:0] wf, strobe wen_instr_a72
    wire [31:0]  instr_a73_instr;                      // INSTR_A73.INSTR [31:0] wf, strobe wen_instr_a73
    wire [31:0]  instr_a74_instr;                      // INSTR_A74.INSTR [31:0] wf, strobe wen_instr_a74
    wire [31:0]  instr_a75_instr;                      // INSTR_A75.INSTR [31:0] wf, strobe wen_instr_a75
    wire [31:0]  instr_a76_instr;                      // INSTR_A76.INSTR [31:0] wf, strobe wen_instr_a76
    wire [31:0]  instr_a77_instr;                      // INSTR_A77.INSTR [31:0] wf, strobe wen_instr_a77
    wire [31:0]  instr_a78_instr;                      // INSTR_A78.INSTR [31:0] wf, strobe wen_instr_a78
    wire [31:0]  instr_a79_instr;                      // INSTR_A79.INSTR [31:0] wf, strobe wen_instr_a79
    wire [31:0]  instr_a80_instr;                      // INSTR_A80.INSTR [31:0] wf, strobe wen_instr_a80
    wire [31:0]  instr_a81_instr;                      // INSTR_A81.INSTR [31:0] wf, strobe wen_instr_a81
    wire [31:0]  instr_a82_instr;                      // INSTR_A82.INSTR [31:0] wf, strobe wen_instr_a82
    wire [31:0]  instr_a83_instr;                      // INSTR_A83.INSTR [31:0] wf, strobe wen_instr_a83
    wire [31:0]  instr_a84_instr;                      // INSTR_A84.INSTR [31:0] wf, strobe wen_instr_a84
    wire [31:0]  instr_a85_instr;                      // INSTR_A85.INSTR [31:0] wf, strobe wen_instr_a85
    wire [31:0]  instr_a86_instr;                      // INSTR_A86.INSTR [31:0] wf, strobe wen_instr_a86
    wire [31:0]  instr_a87_instr;                      // INSTR_A87.INSTR [31:0] wf, strobe wen_instr_a87
    wire [31:0]  instr_a88_instr;                      // INSTR_A88.INSTR [31:0] wf, strobe wen_instr_a88
    wire [31:0]  instr_a89_instr;                      // INSTR_A89.INSTR [31:0] wf, strobe wen_instr_a89
    wire [31:0]  instr_a90_instr;                      // INSTR_A90.INSTR [31:0] wf, strobe wen_instr_a90
    wire [31:0]  instr_a91_instr;                      // INSTR_A91.INSTR [31:0] wf, strobe wen_instr_a91
    wire [31:0]  instr_a92_instr;                      // INSTR_A92.INSTR [31:0] wf, strobe wen_instr_a92
    wire [31:0]  instr_a93_instr;                      // INSTR_A93.INSTR [31:0] wf, strobe wen_instr_a93
    wire [31:0]  instr_a94_instr;                      // INSTR_A94.INSTR [31:0] wf, strobe wen_instr_a94
    wire [31:0]  instr_a95_instr;                      // INSTR_A95.INSTR [31:0] wf, strobe wen_instr_a95
    wire [31:0]  instr_a96_instr;                      // INSTR_A96.INSTR [31:0] wf, strobe wen_instr_a96
    wire [31:0]  instr_a97_instr;                      // INSTR_A97.INSTR [31:0] wf, strobe wen_instr_a97
    wire [31:0]  instr_a98_instr;                      // INSTR_A98.INSTR [31:0] wf, strobe wen_instr_a98
    wire [31:0]  instr_a99_instr;                      // INSTR_A99.INSTR [31:0] wf, strobe wen_instr_a99
    wire [31:0]  instr_a100_instr;                     // INSTR_A100.INSTR [31:0] wf, strobe wen_instr_a100
    wire [31:0]  instr_a101_instr;                     // INSTR_A101.INSTR [31:0] wf, strobe wen_instr_a101
    wire [31:0]  instr_a102_instr;                     // INSTR_A102.INSTR [31:0] wf, strobe wen_instr_a102
    wire [31:0]  instr_a103_instr;                     // INSTR_A103.INSTR [31:0] wf, strobe wen_instr_a103
    wire [31:0]  instr_a104_instr;                     // INSTR_A104.INSTR [31:0] wf, strobe wen_instr_a104
    wire [31:0]  instr_a105_instr;                     // INSTR_A105.INSTR [31:0] wf, strobe wen_instr_a105
    wire [31:0]  instr_a106_instr;                     // INSTR_A106.INSTR [31:0] wf, strobe wen_instr_a106
    wire [31:0]  instr_a107_instr;                     // INSTR_A107.INSTR [31:0] wf, strobe wen_instr_a107
    wire [31:0]  instr_a108_instr;                     // INSTR_A108.INSTR [31:0] wf, strobe wen_instr_a108
    wire [31:0]  instr_a109_instr;                     // INSTR_A109.INSTR [31:0] wf, strobe wen_instr_a109
    wire [31:0]  instr_a110_instr;                     // INSTR_A110.INSTR [31:0] wf, strobe wen_instr_a110
    wire [31:0]  instr_a111_instr;                     // INSTR_A111.INSTR [31:0] wf, strobe wen_instr_a111
    wire [31:0]  instr_a112_instr;                     // INSTR_A112.INSTR [31:0] wf, strobe wen_instr_a112
    wire [31:0]  instr_a113_instr;                     // INSTR_A113.INSTR [31:0] wf, strobe wen_instr_a113
    wire [31:0]  instr_a114_instr;                     // INSTR_A114.INSTR [31:0] wf, strobe wen_instr_a114
    wire [31:0]  instr_a115_instr;                     // INSTR_A115.INSTR [31:0] wf, strobe wen_instr_a115
    wire [31:0]  instr_a116_instr;                     // INSTR_A116.INSTR [31:0] wf, strobe wen_instr_a116
    wire [31:0]  instr_a117_instr;                     // INSTR_A117.INSTR [31:0] wf, strobe wen_instr_a117
    wire [31:0]  instr_a118_instr;                     // INSTR_A118.INSTR [31:0] wf, strobe wen_instr_a118
    wire [31:0]  instr_a119_instr;                     // INSTR_A119.INSTR [31:0] wf, strobe wen_instr_a119
    wire [31:0]  instr_a120_instr;                     // INSTR_A120.INSTR [31:0] wf, strobe wen_instr_a120
    wire [31:0]  instr_a121_instr;                     // INSTR_A121.INSTR [31:0] wf, strobe wen_instr_a121
    wire [31:0]  instr_a122_instr;                     // INSTR_A122.INSTR [31:0] wf, strobe wen_instr_a122
    wire [31:0]  instr_a123_instr;                     // INSTR_A123.INSTR [31:0] wf, strobe wen_instr_a123
    wire [31:0]  instr_a124_instr;                     // INSTR_A124.INSTR [31:0] wf, strobe wen_instr_a124
    wire [31:0]  instr_a125_instr;                     // INSTR_A125.INSTR [31:0] wf, strobe wen_instr_a125
    wire [31:0]  instr_a126_instr;                     // INSTR_A126.INSTR [31:0] wf, strobe wen_instr_a126
    wire [31:0]  instr_a127_instr;                     // INSTR_A127.INSTR [31:0] wf, strobe wen_instr_a127
    wire [31:0]  instr_b0_instr;                       // INSTR_B0.INSTR [31:0] wf, strobe wen_instr_b0
    wire [31:0]  instr_b1_instr;                       // INSTR_B1.INSTR [31:0] wf, strobe wen_instr_b1
    wire [31:0]  instr_b2_instr;                       // INSTR_B2.INSTR [31:0] wf, strobe wen_instr_b2
    wire [31:0]  instr_b3_instr;                       // INSTR_B3.INSTR [31:0] wf, strobe wen_instr_b3
    wire [31:0]  instr_b4_instr;                       // INSTR_B4.INSTR [31:0] wf, strobe wen_instr_b4
    wire [31:0]  instr_b5_instr;                       // INSTR_B5.INSTR [31:0] wf, strobe wen_instr_b5
    wire [31:0]  instr_b6_instr;                       // INSTR_B6.INSTR [31:0] wf, strobe wen_instr_b6
    wire [31:0]  instr_b7_instr;                       // INSTR_B7.INSTR [31:0] wf, strobe wen_instr_b7
    wire [31:0]  instr_b8_instr;                       // INSTR_B8.INSTR [31:0] wf, strobe wen_instr_b8
    wire [31:0]  instr_b9_instr;                       // INSTR_B9.INSTR [31:0] wf, strobe wen_instr_b9
    wire [31:0]  instr_b10_instr;                      // INSTR_B10.INSTR [31:0] wf, strobe wen_instr_b10
    wire [31:0]  instr_b11_instr;                      // INSTR_B11.INSTR [31:0] wf, strobe wen_instr_b11
    wire [31:0]  instr_b12_instr;                      // INSTR_B12.INSTR [31:0] wf, strobe wen_instr_b12
    wire [31:0]  instr_b13_instr;                      // INSTR_B13.INSTR [31:0] wf, strobe wen_instr_b13
    wire [31:0]  instr_b14_instr;                      // INSTR_B14.INSTR [31:0] wf, strobe wen_instr_b14
    wire [31:0]  instr_b15_instr;                      // INSTR_B15.INSTR [31:0] wf, strobe wen_instr_b15
    wire [31:0]  instr_b16_instr;                      // INSTR_B16.INSTR [31:0] wf, strobe wen_instr_b16
    wire [31:0]  instr_b17_instr;                      // INSTR_B17.INSTR [31:0] wf, strobe wen_instr_b17
    wire [31:0]  instr_b18_instr;                      // INSTR_B18.INSTR [31:0] wf, strobe wen_instr_b18
    wire [31:0]  instr_b19_instr;                      // INSTR_B19.INSTR [31:0] wf, strobe wen_instr_b19
    wire [31:0]  instr_b20_instr;                      // INSTR_B20.INSTR [31:0] wf, strobe wen_instr_b20
    wire [31:0]  instr_b21_instr;                      // INSTR_B21.INSTR [31:0] wf, strobe wen_instr_b21
    wire [31:0]  instr_b22_instr;                      // INSTR_B22.INSTR [31:0] wf, strobe wen_instr_b22
    wire [31:0]  instr_b23_instr;                      // INSTR_B23.INSTR [31:0] wf, strobe wen_instr_b23
    wire [31:0]  instr_b24_instr;                      // INSTR_B24.INSTR [31:0] wf, strobe wen_instr_b24
    wire [31:0]  instr_b25_instr;                      // INSTR_B25.INSTR [31:0] wf, strobe wen_instr_b25
    wire [31:0]  instr_b26_instr;                      // INSTR_B26.INSTR [31:0] wf, strobe wen_instr_b26
    wire [31:0]  instr_b27_instr;                      // INSTR_B27.INSTR [31:0] wf, strobe wen_instr_b27
    wire [31:0]  instr_b28_instr;                      // INSTR_B28.INSTR [31:0] wf, strobe wen_instr_b28
    wire [31:0]  instr_b29_instr;                      // INSTR_B29.INSTR [31:0] wf, strobe wen_instr_b29
    wire [31:0]  instr_b30_instr;                      // INSTR_B30.INSTR [31:0] wf, strobe wen_instr_b30
    wire [31:0]  instr_b31_instr;                      // INSTR_B31.INSTR [31:0] wf, strobe wen_instr_b31
    wire [31:0]  instr_b32_instr;                      // INSTR_B32.INSTR [31:0] wf, strobe wen_instr_b32
    wire [31:0]  instr_b33_instr;                      // INSTR_B33.INSTR [31:0] wf, strobe wen_instr_b33
    wire [31:0]  instr_b34_instr;                      // INSTR_B34.INSTR [31:0] wf, strobe wen_instr_b34
    wire [31:0]  instr_b35_instr;                      // INSTR_B35.INSTR [31:0] wf, strobe wen_instr_b35
    wire [31:0]  instr_b36_instr;                      // INSTR_B36.INSTR [31:0] wf, strobe wen_instr_b36
    wire [31:0]  instr_b37_instr;                      // INSTR_B37.INSTR [31:0] wf, strobe wen_instr_b37
    wire [31:0]  instr_b38_instr;                      // INSTR_B38.INSTR [31:0] wf, strobe wen_instr_b38
    wire [31:0]  instr_b39_instr;                      // INSTR_B39.INSTR [31:0] wf, strobe wen_instr_b39
    wire [31:0]  instr_b40_instr;                      // INSTR_B40.INSTR [31:0] wf, strobe wen_instr_b40
    wire [31:0]  instr_b41_instr;                      // INSTR_B41.INSTR [31:0] wf, strobe wen_instr_b41
    wire [31:0]  instr_b42_instr;                      // INSTR_B42.INSTR [31:0] wf, strobe wen_instr_b42
    wire [31:0]  instr_b43_instr;                      // INSTR_B43.INSTR [31:0] wf, strobe wen_instr_b43
    wire [31:0]  instr_b44_instr;                      // INSTR_B44.INSTR [31:0] wf, strobe wen_instr_b44
    wire [31:0]  instr_b45_instr;                      // INSTR_B45.INSTR [31:0] wf, strobe wen_instr_b45
    wire [31:0]  instr_b46_instr;                      // INSTR_B46.INSTR [31:0] wf, strobe wen_instr_b46
    wire [31:0]  instr_b47_instr;                      // INSTR_B47.INSTR [31:0] wf, strobe wen_instr_b47
    wire [31:0]  instr_b48_instr;                      // INSTR_B48.INSTR [31:0] wf, strobe wen_instr_b48
    wire [31:0]  instr_b49_instr;                      // INSTR_B49.INSTR [31:0] wf, strobe wen_instr_b49
    wire [31:0]  instr_b50_instr;                      // INSTR_B50.INSTR [31:0] wf, strobe wen_instr_b50
    wire [31:0]  instr_b51_instr;                      // INSTR_B51.INSTR [31:0] wf, strobe wen_instr_b51
    wire [31:0]  instr_b52_instr;                      // INSTR_B52.INSTR [31:0] wf, strobe wen_instr_b52
    wire [31:0]  instr_b53_instr;                      // INSTR_B53.INSTR [31:0] wf, strobe wen_instr_b53
    wire [31:0]  instr_b54_instr;                      // INSTR_B54.INSTR [31:0] wf, strobe wen_instr_b54
    wire [31:0]  instr_b55_instr;                      // INSTR_B55.INSTR [31:0] wf, strobe wen_instr_b55
    wire [31:0]  instr_b56_instr;                      // INSTR_B56.INSTR [31:0] wf, strobe wen_instr_b56
    wire [31:0]  instr_b57_instr;                      // INSTR_B57.INSTR [31:0] wf, strobe wen_instr_b57
    wire [31:0]  instr_b58_instr;                      // INSTR_B58.INSTR [31:0] wf, strobe wen_instr_b58
    wire [31:0]  instr_b59_instr;                      // INSTR_B59.INSTR [31:0] wf, strobe wen_instr_b59
    wire [31:0]  instr_b60_instr;                      // INSTR_B60.INSTR [31:0] wf, strobe wen_instr_b60
    wire [31:0]  instr_b61_instr;                      // INSTR_B61.INSTR [31:0] wf, strobe wen_instr_b61
    wire [31:0]  instr_b62_instr;                      // INSTR_B62.INSTR [31:0] wf, strobe wen_instr_b62
    wire [31:0]  instr_b63_instr;                      // INSTR_B63.INSTR [31:0] wf, strobe wen_instr_b63
    wire [31:0]  instr_b64_instr;                      // INSTR_B64.INSTR [31:0] wf, strobe wen_instr_b64
    wire [31:0]  instr_b65_instr;                      // INSTR_B65.INSTR [31:0] wf, strobe wen_instr_b65
    wire [31:0]  instr_b66_instr;                      // INSTR_B66.INSTR [31:0] wf, strobe wen_instr_b66
    wire [31:0]  instr_b67_instr;                      // INSTR_B67.INSTR [31:0] wf, strobe wen_instr_b67
    wire [31:0]  instr_b68_instr;                      // INSTR_B68.INSTR [31:0] wf, strobe wen_instr_b68
    wire [31:0]  instr_b69_instr;                      // INSTR_B69.INSTR [31:0] wf, strobe wen_instr_b69
    wire [31:0]  instr_b70_instr;                      // INSTR_B70.INSTR [31:0] wf, strobe wen_instr_b70
    wire [31:0]  instr_b71_instr;                      // INSTR_B71.INSTR [31:0] wf, strobe wen_instr_b71
    wire [31:0]  instr_b72_instr;                      // INSTR_B72.INSTR [31:0] wf, strobe wen_instr_b72
    wire [31:0]  instr_b73_instr;                      // INSTR_B73.INSTR [31:0] wf, strobe wen_instr_b73
    wire [31:0]  instr_b74_instr;                      // INSTR_B74.INSTR [31:0] wf, strobe wen_instr_b74
    wire [31:0]  instr_b75_instr;                      // INSTR_B75.INSTR [31:0] wf, strobe wen_instr_b75
    wire [31:0]  instr_b76_instr;                      // INSTR_B76.INSTR [31:0] wf, strobe wen_instr_b76
    wire [31:0]  instr_b77_instr;                      // INSTR_B77.INSTR [31:0] wf, strobe wen_instr_b77
    wire [31:0]  instr_b78_instr;                      // INSTR_B78.INSTR [31:0] wf, strobe wen_instr_b78
    wire [31:0]  instr_b79_instr;                      // INSTR_B79.INSTR [31:0] wf, strobe wen_instr_b79
    wire [31:0]  instr_b80_instr;                      // INSTR_B80.INSTR [31:0] wf, strobe wen_instr_b80
    wire [31:0]  instr_b81_instr;                      // INSTR_B81.INSTR [31:0] wf, strobe wen_instr_b81
    wire [31:0]  instr_b82_instr;                      // INSTR_B82.INSTR [31:0] wf, strobe wen_instr_b82
    wire [31:0]  instr_b83_instr;                      // INSTR_B83.INSTR [31:0] wf, strobe wen_instr_b83
    wire [31:0]  instr_b84_instr;                      // INSTR_B84.INSTR [31:0] wf, strobe wen_instr_b84
    wire [31:0]  instr_b85_instr;                      // INSTR_B85.INSTR [31:0] wf, strobe wen_instr_b85
    wire [31:0]  instr_b86_instr;                      // INSTR_B86.INSTR [31:0] wf, strobe wen_instr_b86
    wire [31:0]  instr_b87_instr;                      // INSTR_B87.INSTR [31:0] wf, strobe wen_instr_b87
    wire [31:0]  instr_b88_instr;                      // INSTR_B88.INSTR [31:0] wf, strobe wen_instr_b88
    wire [31:0]  instr_b89_instr;                      // INSTR_B89.INSTR [31:0] wf, strobe wen_instr_b89
    wire [31:0]  instr_b90_instr;                      // INSTR_B90.INSTR [31:0] wf, strobe wen_instr_b90
    wire [31:0]  instr_b91_instr;                      // INSTR_B91.INSTR [31:0] wf, strobe wen_instr_b91
    wire [31:0]  instr_b92_instr;                      // INSTR_B92.INSTR [31:0] wf, strobe wen_instr_b92
    wire [31:0]  instr_b93_instr;                      // INSTR_B93.INSTR [31:0] wf, strobe wen_instr_b93
    wire [31:0]  instr_b94_instr;                      // INSTR_B94.INSTR [31:0] wf, strobe wen_instr_b94
    wire [31:0]  instr_b95_instr;                      // INSTR_B95.INSTR [31:0] wf, strobe wen_instr_b95
    wire [31:0]  instr_b96_instr;                      // INSTR_B96.INSTR [31:0] wf, strobe wen_instr_b96
    wire [31:0]  instr_b97_instr;                      // INSTR_B97.INSTR [31:0] wf, strobe wen_instr_b97
    wire [31:0]  instr_b98_instr;                      // INSTR_B98.INSTR [31:0] wf, strobe wen_instr_b98
    wire [31:0]  instr_b99_instr;                      // INSTR_B99.INSTR [31:0] wf, strobe wen_instr_b99
    wire [31:0]  instr_b100_instr;                     // INSTR_B100.INSTR [31:0] wf, strobe wen_instr_b100
    wire [31:0]  instr_b101_instr;                     // INSTR_B101.INSTR [31:0] wf, strobe wen_instr_b101
    wire [31:0]  instr_b102_instr;                     // INSTR_B102.INSTR [31:0] wf, strobe wen_instr_b102
    wire [31:0]  instr_b103_instr;                     // INSTR_B103.INSTR [31:0] wf, strobe wen_instr_b103
    wire [31:0]  instr_b104_instr;                     // INSTR_B104.INSTR [31:0] wf, strobe wen_instr_b104
    wire [31:0]  instr_b105_instr;                     // INSTR_B105.INSTR [31:0] wf, strobe wen_instr_b105
    wire [31:0]  instr_b106_instr;                     // INSTR_B106.INSTR [31:0] wf, strobe wen_instr_b106
    wire [31:0]  instr_b107_instr;                     // INSTR_B107.INSTR [31:0] wf, strobe wen_instr_b107
    wire [31:0]  instr_b108_instr;                     // INSTR_B108.INSTR [31:0] wf, strobe wen_instr_b108
    wire [31:0]  instr_b109_instr;                     // INSTR_B109.INSTR [31:0] wf, strobe wen_instr_b109
    wire [31:0]  instr_b110_instr;                     // INSTR_B110.INSTR [31:0] wf, strobe wen_instr_b110
    wire [31:0]  instr_b111_instr;                     // INSTR_B111.INSTR [31:0] wf, strobe wen_instr_b111
    wire [31:0]  instr_b112_instr;                     // INSTR_B112.INSTR [31:0] wf, strobe wen_instr_b112
    wire [31:0]  instr_b113_instr;                     // INSTR_B113.INSTR [31:0] wf, strobe wen_instr_b113
    wire [31:0]  instr_b114_instr;                     // INSTR_B114.INSTR [31:0] wf, strobe wen_instr_b114
    wire [31:0]  instr_b115_instr;                     // INSTR_B115.INSTR [31:0] wf, strobe wen_instr_b115
    wire [31:0]  instr_b116_instr;                     // INSTR_B116.INSTR [31:0] wf, strobe wen_instr_b116
    wire [31:0]  instr_b117_instr;                     // INSTR_B117.INSTR [31:0] wf, strobe wen_instr_b117
    wire [31:0]  instr_b118_instr;                     // INSTR_B118.INSTR [31:0] wf, strobe wen_instr_b118
    wire [31:0]  instr_b119_instr;                     // INSTR_B119.INSTR [31:0] wf, strobe wen_instr_b119
    wire [31:0]  instr_b120_instr;                     // INSTR_B120.INSTR [31:0] wf, strobe wen_instr_b120
    wire [31:0]  instr_b121_instr;                     // INSTR_B121.INSTR [31:0] wf, strobe wen_instr_b121
    wire [31:0]  instr_b122_instr;                     // INSTR_B122.INSTR [31:0] wf, strobe wen_instr_b122
    wire [31:0]  instr_b123_instr;                     // INSTR_B123.INSTR [31:0] wf, strobe wen_instr_b123
    wire [31:0]  instr_b124_instr;                     // INSTR_B124.INSTR [31:0] wf, strobe wen_instr_b124
    wire [31:0]  instr_b125_instr;                     // INSTR_B125.INSTR [31:0] wf, strobe wen_instr_b125
    wire [31:0]  instr_b126_instr;                     // INSTR_B126.INSTR [31:0] wf, strobe wen_instr_b126
    wire [31:0]  instr_b127_instr;                     // INSTR_B127.INSTR [31:0] wf, strobe wen_instr_b127
    wire [7:0]   irq_inte_rxnempty;                    // IRQ%s_INTE.RXNEMPTY [3:0] rw (dim=2 array)
    wire [7:0]   irq_inte_txnfull;                     // IRQ%s_INTE.TXNFULL [7:4] rw (dim=2 array)
    wire [15:0]  irq_inte_flag;                        // IRQ%s_INTE.FLAG [15:8] rw (dim=2 array)
    wire [7:0]   irq_inte_illegal;                     // IRQ%s_INTE.ILLEGAL [19:16] rw (dim=2 array)
    wire [7:0]   irq_inte_halted;                      // IRQ%s_INTE.HALTED [23:20] rw (dim=2 array)
    wire [7:0]   irq_inte_merged;                      // IRQ%s_INTE.MERGED [27:24] rw (dim=2 array)
    wire [7:0]   irq_inte_overrun;                     // IRQ%s_INTE.OVERRUN [31:28] rw (dim=2 array)
    wire [3:0]   irq_inte2_tripped;                    // IRQ%s_INTE2.TRIPPED [1:0] rw (dim=2 array)
    wire [7:0]   irq_inte2_missed_update;              // IRQ%s_INTE2.MISSED_UPDATE [7:4] rw (dim=2 array)
    wire [7:0]   irq_intf_rxnempty;                    // IRQ%s_INTF.RXNEMPTY [3:0] rw (dim=2 array)
    wire [7:0]   irq_intf_txnfull;                     // IRQ%s_INTF.TXNFULL [7:4] rw (dim=2 array)
    wire [15:0]  irq_intf_flag;                        // IRQ%s_INTF.FLAG [15:8] rw (dim=2 array)
    wire [7:0]   irq_intf_illegal;                     // IRQ%s_INTF.ILLEGAL [19:16] rw (dim=2 array)
    wire [7:0]   irq_intf_halted;                      // IRQ%s_INTF.HALTED [23:20] rw (dim=2 array)
    wire [7:0]   irq_intf_merged;                      // IRQ%s_INTF.MERGED [27:24] rw (dim=2 array)
    wire [7:0]   irq_intf_overrun;                     // IRQ%s_INTF.OVERRUN [31:28] rw (dim=2 array)
    wire [3:0]   irq_intf2_tripped;                    // IRQ%s_INTF2.TRIPPED [1:0] rw (dim=2 array)
    wire [7:0]   irq_intf2_missed_update;              // IRQ%s_INTF2.MISSED_UPDATE [7:4] rw (dim=2 array)
    wire [7:0]   irq_ints_rxnempty;                    // IRQ%s_INTS.RXNEMPTY [3:0] ro (dim=2 array), drive it in your logic
    wire [7:0]   irq_ints_txnfull;                     // IRQ%s_INTS.TXNFULL [7:4] ro (dim=2 array), drive it in your logic
    wire [15:0]  irq_ints_flag;                        // IRQ%s_INTS.FLAG [15:8] ro (dim=2 array), drive it in your logic
    wire [7:0]   irq_ints_illegal;                     // IRQ%s_INTS.ILLEGAL [19:16] ro (dim=2 array), drive it in your logic
    wire [7:0]   irq_ints_halted;                      // IRQ%s_INTS.HALTED [23:20] ro (dim=2 array), drive it in your logic
    wire [7:0]   irq_ints_merged;                      // IRQ%s_INTS.MERGED [27:24] ro (dim=2 array), drive it in your logic
    wire [7:0]   irq_ints_overrun;                     // IRQ%s_INTS.OVERRUN [31:28] ro (dim=2 array), drive it in your logic
    wire [3:0]   irq_ints2_tripped;                    // IRQ%s_INTS2.TRIPPED [1:0] ro (dim=2 array), drive it in your logic
    wire [7:0]   irq_ints2_missed_update;              // IRQ%s_INTS2.MISSED_UPDATE [7:4] ro (dim=2 array), drive it in your logic
    wire [31:0]  sm_prescale_div;                      // SM%s_PRESCALE.DIV [7:0] rw (dim=4 array)
    wire [27:0]  sm_addr_pc;                           // SM%s_ADDR.PC [6:0] ro (dim=4 array), drive it in your logic
    wire [127:0] sm_instr_value;                       // SM%s_INSTR.VALUE [31:0] ro (dim=4 array), drive it in your logic
    wire [31:0]  sm_ev_en_en;                          // SM%s_EV_EN.EN [7:0] rw (dim=4 array)
    wire [15:0]  sm_ev_sel_sel0;                       // SM%s_EV_SEL.SEL0 [3:0] rw (dim=4 array)
    wire [15:0]  sm_ev_sel_sel1;                       // SM%s_EV_SEL.SEL1 [7:4] rw (dim=4 array)
    wire [15:0]  sm_ev_sel_sel2;                       // SM%s_EV_SEL.SEL2 [11:8] rw (dim=4 array)
    wire [15:0]  sm_ev_sel_sel3;                       // SM%s_EV_SEL.SEL3 [15:12] rw (dim=4 array)
    wire [15:0]  sm_ev_sel_sel4;                       // SM%s_EV_SEL.SEL4 [19:16] rw (dim=4 array)
    wire [15:0]  sm_ev_sel_sel5;                       // SM%s_EV_SEL.SEL5 [23:20] rw (dim=4 array)
    wire [15:0]  sm_ev_sel_sel6;                       // SM%s_EV_SEL.SEL6 [27:24] rw (dim=4 array)
    wire [15:0]  sm_ev_sel_sel7;                       // SM%s_EV_SEL.SEL7 [31:28] rw (dim=4 array)
    wire [31:0]  sm_ev_status_pending;                 // SM%s_EV_STATUS.PENDING [7:0] ro (dim=4 array), drive it in your logic
    wire [31:0]  sm_ev_status_merged;                  // SM%s_EV_STATUS.MERGED [15:8] ext (dim=4 array), strobe wen_sm0_ev_status .. wen_sm3_ev_status
    wire [31:0]  sm_ev_status_merged_rdata;            // SM%s_EV_STATUS.MERGED [15:8] ext (dim=4 array) read data, drive it; read strobe ren_sm0_ev_status .. ren_sm3_ev_status
    wire [31:0]  sm_last_match_match;                  // SM%s_LAST_MATCH.MATCH [7:0] ro (dim=4 array), drive it in your logic
    wire [3:0]   sm_last_match_timeout;                // SM%s_LAST_MATCH.TIMEOUT [8:8] ro (dim=4 array), drive it in your logic
    wire [11:0]  sm_dbg_state_stall;                   // SM%s_DBG_STATE.STALL [18:16] ro (dim=4 array), drive it in your logic
    wire [127:0] sm_dbg_x_value;                       // SM%s_DBG_X.VALUE [31:0] ro (dim=4 array), drive it in your logic
    wire [127:0] sm_dbg_y_value;                       // SM%s_DBG_Y.VALUE [31:0] ro (dim=4 array), drive it in your logic
    wire [127:0] sm_dbg_r2_value;                      // SM%s_DBG_R2.VALUE [31:0] ro (dim=4 array), drive it in your logic
    wire [127:0] sm_dbg_r3_value;                      // SM%s_DBG_R3.VALUE [31:0] ro (dim=4 array), drive it in your logic
    wire [3:0]   sm_sched_status_commit_pending;       // SM%s_SCHED_STATUS.COMMIT_PENDING [0:0] ro (dim=4 array), drive it in your logic
    wire [3:0]   sm_sched_status_overrun;              // SM%s_SCHED_STATUS.OVERRUN [1:1] ext (dim=4 array), strobe wen_sm0_sched_status .. wen_sm3_sched_status
    wire [3:0]   sm_sched_status_overrun_rdata;        // SM%s_SCHED_STATUS.OVERRUN [1:1] ext (dim=4 array) read data, drive it; read strobe ren_sm0_sched_status .. ren_sm3_sched_status
    wire [3:0]   sm_sched_status_missed_update;        // SM%s_SCHED_STATUS.MISSED_UPDATE [2:2] ext (dim=4 array), strobe wen_sm0_sched_status .. wen_sm3_sched_status
    wire [3:0]   sm_sched_status_missed_update_rdata;  // SM%s_SCHED_STATUS.MISSED_UPDATE [2:2] ext (dim=4 array) read data, drive it; read strobe ren_sm0_sched_status .. ren_sm3_sched_status
    wire [3:0]   sm_sched_status_running;              // SM%s_SCHED_STATUS.RUNNING [3:3] ro (dim=4 array), drive it in your logic
    wire [31:0]  sm_sched_status_missed;               // SM%s_SCHED_STATUS.MISSED [15:8] ro (dim=4 array), drive it in your logic
    wire [63:0]  sm_counter_value;                     // SM%s_COUNTER.VALUE [15:0] ro (dim=4 array), drive it in your logic
    wire [63:0]  sm_period_value;                      // SM%s_PERIOD.VALUE [15:0] ro (dim=4 array), drive it in your logic
    wire [63:0]  sm_adc_phase_value;                   // SM%s_ADC_PHASE.VALUE [15:0] ro (dim=4 array), drive it in your logic
    wire [63:0]  sm_tcnt_value;                        // SM%s_TCNT.VALUE [15:0] ro (dim=4 array), drive it in your logic
    wire [19:0]  sm_capture_sel_source;                // SM%s_CAPTURE_SEL.SOURCE [4:0] rw (dim=4 array)
    wire [7:0]   sm_capture_cmd_command;               // SM%s_CAPTURE_CMD.COMMAND [1:0] wf (dim=4 array), strobe wen_sm0_capture_cmd .. wen_sm3_capture_cmd
    wire [31:0]  sm_capture_data_pins;                 // SM%s_CAPTURE_DATA.PINS [7:0] ro (dim=4 array), drive it in your logic
    wire [63:0]  sm_capture_data_phase;                // SM%s_CAPTURE_DATA.PHASE [23:8] ro (dim=4 array), drive it in your logic
    wire [3:0]   sm_capture_data_armed;                // SM%s_CAPTURE_DATA.ARMED [29:29] ro (dim=4 array), drive it in your logic
    wire [3:0]   sm_capture_data_overrun;              // SM%s_CAPTURE_DATA.OVERRUN [30:30] ro (dim=4 array), drive it in your logic
    wire [3:0]   sm_capture_data_valid;                // SM%s_CAPTURE_DATA.VALID [31:31] ro (dim=4 array), drive it in your logic
    wire [127:0] sm_dbg_x_hi_value;                    // SM%s_DBG_X_HI.VALUE [31:0] ro (dim=4 array), drive it in your logic
    wire [127:0] sm_dbg_y_hi_value;                    // SM%s_DBG_Y_HI.VALUE [31:0] ro (dim=4 array), drive it in your logic
    wire [127:0] sm_dbg_r2_hi_value;                   // SM%s_DBG_R2_HI.VALUE [31:0] ro (dim=4 array), drive it in your logic
    wire [127:0] sm_dbg_r3_hi_value;                   // SM%s_DBG_R3_HI.VALUE [31:0] ro (dim=4 array), drive it in your logic
    wire [511:0] ch_status_cmp;                        // CH%s_STATUS.CMP [15:0] ro (dim=32 array), drive it in your logic
    wire [63:0]  ch_status_mode;                       // CH%s_STATUS.MODE [17:16] ro (dim=32 array), drive it in your logic
    wire         txf0_full;                            // error line of wen_txf0, drive it in your logic: a write to it while the line is high is answered with ERROR and has no write strobe; drive it from state, the address and the write data, never from a strobe of this zone
    wire         txf1_full;                            // error line of wen_txf1, drive it in your logic: a write to it while the line is high is answered with ERROR and has no write strobe; drive it from state, the address and the write data, never from a strobe of this zone
    wire         txf2_full;                            // error line of wen_txf2, drive it in your logic: a write to it while the line is high is answered with ERROR and has no write strobe; drive it from state, the address and the write data, never from a strobe of this zone
    wire         txf3_full;                            // error line of wen_txf3, drive it in your logic: a write to it while the line is high is answered with ERROR and has no write strobe; drive it from state, the address and the write data, never from a strobe of this zone
    wire         rearm_refused;                        // error line of wen_trip_rearm, drive it in your logic: a write to it while the line is high is answered with ERROR and has no write strobe; drive it from state, the address and the write data, never from a strobe of this zone
    wire         store_a_refused;                      // error line of wen_instr_a0, wen_instr_a1, wen_instr_a2, wen_instr_a3, wen_instr_a4, wen_instr_a5, wen_instr_a6, wen_instr_a7, wen_instr_a8, wen_instr_a9, wen_instr_a10, wen_instr_a11, wen_instr_a12, wen_instr_a13, wen_instr_a14, wen_instr_a15, wen_instr_a16, wen_instr_a17, wen_instr_a18, wen_instr_a19, wen_instr_a20, wen_instr_a21, wen_instr_a22, wen_instr_a23, wen_instr_a24, wen_instr_a25, wen_instr_a26, wen_instr_a27, wen_instr_a28, wen_instr_a29, wen_instr_a30, wen_instr_a31, wen_instr_a32, wen_instr_a33, wen_instr_a34, wen_instr_a35, wen_instr_a36, wen_instr_a37, wen_instr_a38, wen_instr_a39, wen_instr_a40, wen_instr_a41, wen_instr_a42, wen_instr_a43, wen_instr_a44, wen_instr_a45, wen_instr_a46, wen_instr_a47, wen_instr_a48, wen_instr_a49, wen_instr_a50, wen_instr_a51, wen_instr_a52, wen_instr_a53, wen_instr_a54, wen_instr_a55, wen_instr_a56, wen_instr_a57, wen_instr_a58, wen_instr_a59, wen_instr_a60, wen_instr_a61, wen_instr_a62, wen_instr_a63, wen_instr_a64, wen_instr_a65, wen_instr_a66, wen_instr_a67, wen_instr_a68, wen_instr_a69, wen_instr_a70, wen_instr_a71, wen_instr_a72, wen_instr_a73, wen_instr_a74, wen_instr_a75, wen_instr_a76, wen_instr_a77, wen_instr_a78, wen_instr_a79, wen_instr_a80, wen_instr_a81, wen_instr_a82, wen_instr_a83, wen_instr_a84, wen_instr_a85, wen_instr_a86, wen_instr_a87, wen_instr_a88, wen_instr_a89, wen_instr_a90, wen_instr_a91, wen_instr_a92, wen_instr_a93, wen_instr_a94, wen_instr_a95, wen_instr_a96, wen_instr_a97, wen_instr_a98, wen_instr_a99, wen_instr_a100, wen_instr_a101, wen_instr_a102, wen_instr_a103, wen_instr_a104, wen_instr_a105, wen_instr_a106, wen_instr_a107, wen_instr_a108, wen_instr_a109, wen_instr_a110, wen_instr_a111, wen_instr_a112, wen_instr_a113, wen_instr_a114, wen_instr_a115, wen_instr_a116, wen_instr_a117, wen_instr_a118, wen_instr_a119, wen_instr_a120, wen_instr_a121, wen_instr_a122, wen_instr_a123, wen_instr_a124, wen_instr_a125, wen_instr_a126 and wen_instr_a127, drive it in your logic: a write to it while the line is high is answered with ERROR and has no write strobe; drive it from state, the address and the write data, never from a strobe of this zone
    wire         store_b_refused;                      // error line of wen_instr_b0, wen_instr_b1, wen_instr_b2, wen_instr_b3, wen_instr_b4, wen_instr_b5, wen_instr_b6, wen_instr_b7, wen_instr_b8, wen_instr_b9, wen_instr_b10, wen_instr_b11, wen_instr_b12, wen_instr_b13, wen_instr_b14, wen_instr_b15, wen_instr_b16, wen_instr_b17, wen_instr_b18, wen_instr_b19, wen_instr_b20, wen_instr_b21, wen_instr_b22, wen_instr_b23, wen_instr_b24, wen_instr_b25, wen_instr_b26, wen_instr_b27, wen_instr_b28, wen_instr_b29, wen_instr_b30, wen_instr_b31, wen_instr_b32, wen_instr_b33, wen_instr_b34, wen_instr_b35, wen_instr_b36, wen_instr_b37, wen_instr_b38, wen_instr_b39, wen_instr_b40, wen_instr_b41, wen_instr_b42, wen_instr_b43, wen_instr_b44, wen_instr_b45, wen_instr_b46, wen_instr_b47, wen_instr_b48, wen_instr_b49, wen_instr_b50, wen_instr_b51, wen_instr_b52, wen_instr_b53, wen_instr_b54, wen_instr_b55, wen_instr_b56, wen_instr_b57, wen_instr_b58, wen_instr_b59, wen_instr_b60, wen_instr_b61, wen_instr_b62, wen_instr_b63, wen_instr_b64, wen_instr_b65, wen_instr_b66, wen_instr_b67, wen_instr_b68, wen_instr_b69, wen_instr_b70, wen_instr_b71, wen_instr_b72, wen_instr_b73, wen_instr_b74, wen_instr_b75, wen_instr_b76, wen_instr_b77, wen_instr_b78, wen_instr_b79, wen_instr_b80, wen_instr_b81, wen_instr_b82, wen_instr_b83, wen_instr_b84, wen_instr_b85, wen_instr_b86, wen_instr_b87, wen_instr_b88, wen_instr_b89, wen_instr_b90, wen_instr_b91, wen_instr_b92, wen_instr_b93, wen_instr_b94, wen_instr_b95, wen_instr_b96, wen_instr_b97, wen_instr_b98, wen_instr_b99, wen_instr_b100, wen_instr_b101, wen_instr_b102, wen_instr_b103, wen_instr_b104, wen_instr_b105, wen_instr_b106, wen_instr_b107, wen_instr_b108, wen_instr_b109, wen_instr_b110, wen_instr_b111, wen_instr_b112, wen_instr_b113, wen_instr_b114, wen_instr_b115, wen_instr_b116, wen_instr_b117, wen_instr_b118, wen_instr_b119, wen_instr_b120, wen_instr_b121, wen_instr_b122, wen_instr_b123, wen_instr_b124, wen_instr_b125, wen_instr_b126 and wen_instr_b127, drive it in your logic: a write to it while the line is high is answered with ERROR and has no write strobe; drive it from state, the address and the write data, never from a strobe of this zone

    // Field flops
    reg         reg_ctrl_sm0_enable;
    reg         reg_ctrl_sm1_enable;
    reg         reg_ctrl_sm2_enable;
    reg         reg_ctrl_sm3_enable;
    reg  [3:0]  reg_fdebug_rxunder;
    reg  [3:0]  reg_fdebug_txover;
    reg  [3:0]  reg_fdebug_halted;
    reg  [3:0]  reg_fdebug_illegal;
    reg  [7:0]  reg_irq_flags;
    reg  [1:0]  reg_dbg_halt_dbg_inhibit;
    reg         reg_inhibit_sw_inhibit;
    reg         reg_inhibit_cfg_illegal_en;
    reg         reg_inhibit_cfg_clk_lost_en;
    reg         reg_inhibit_cfg_ml_en;
    reg  [3:0]  reg_inhibit_cfg_missed_en;
    reg  [7:0]  reg_inhibit_cfg_missed_k;
    reg         reg_trip0_cfg_en;
    reg         reg_trip0_cfg_pol;
    reg         reg_trip0_cfg_async_en;
    reg  [7:0]  reg_trip0_cfg_filter_n;
    reg         reg_trip1_cfg_en;
    reg         reg_trip1_cfg_pol;
    reg         reg_trip1_cfg_async_en;
    reg  [7:0]  reg_trip1_cfg_filter_n;
    reg         reg_trip_status_rearm_refused;
    reg  [31:0] reg_trip0_mask_mask;
    reg  [31:0] reg_trip1_mask_mask;
    reg  [15:0] reg_pair_pair;
    reg  [7:0]  reg_deadtime0_dt0;
    reg  [7:0]  reg_deadtime0_dt1;
    reg  [7:0]  reg_deadtime0_dt2;
    reg  [7:0]  reg_deadtime0_dt3;
    reg  [7:0]  reg_deadtime1_dt4;
    reg  [7:0]  reg_deadtime1_dt5;
    reg  [7:0]  reg_deadtime1_dt6;
    reg  [7:0]  reg_deadtime1_dt7;
    reg  [7:0]  reg_deadtime2_dt8;
    reg  [7:0]  reg_deadtime2_dt9;
    reg  [7:0]  reg_deadtime2_dt10;
    reg  [7:0]  reg_deadtime2_dt11;
    reg  [7:0]  reg_deadtime3_dt12;
    reg  [7:0]  reg_deadtime3_dt13;
    reg  [7:0]  reg_deadtime3_dt14;
    reg  [7:0]  reg_deadtime3_dt15;
    reg  [2:0]  reg_sm0_io_cfg_side_base;
    reg  [2:0]  reg_sm0_io_cfg_side_count;
    reg         reg_sm0_io_cfg_in_right;
    reg         reg_sm0_io_cfg_out_right;
    reg  [2:0]  reg_sm0_io_cfg_out_base;
    reg  [2:0]  reg_sm0_io_cfg_in_base;
    reg  [2:0]  reg_sm1_io_cfg_side_base;
    reg  [2:0]  reg_sm1_io_cfg_side_count;
    reg         reg_sm1_io_cfg_in_right;
    reg         reg_sm1_io_cfg_out_right;
    reg  [2:0]  reg_sm1_io_cfg_out_base;
    reg  [2:0]  reg_sm1_io_cfg_in_base;
    reg  [2:0]  reg_sm2_io_cfg_side_base;
    reg  [2:0]  reg_sm2_io_cfg_side_count;
    reg         reg_sm2_io_cfg_in_right;
    reg         reg_sm2_io_cfg_out_right;
    reg  [2:0]  reg_sm2_io_cfg_out_base;
    reg  [2:0]  reg_sm2_io_cfg_in_base;
    reg  [2:0]  reg_sm3_io_cfg_side_base;
    reg  [2:0]  reg_sm3_io_cfg_side_count;
    reg         reg_sm3_io_cfg_in_right;
    reg         reg_sm3_io_cfg_out_right;
    reg  [2:0]  reg_sm3_io_cfg_out_base;
    reg  [2:0]  reg_sm3_io_cfg_in_base;
    reg         reg_ch0_cfg_direct;
    reg  [1:0]  reg_ch0_cfg_safe;
    reg         reg_ch1_cfg_direct;
    reg  [1:0]  reg_ch1_cfg_safe;
    reg         reg_ch2_cfg_direct;
    reg  [1:0]  reg_ch2_cfg_safe;
    reg         reg_ch3_cfg_direct;
    reg  [1:0]  reg_ch3_cfg_safe;
    reg         reg_ch4_cfg_direct;
    reg  [1:0]  reg_ch4_cfg_safe;
    reg         reg_ch5_cfg_direct;
    reg  [1:0]  reg_ch5_cfg_safe;
    reg         reg_ch6_cfg_direct;
    reg  [1:0]  reg_ch6_cfg_safe;
    reg         reg_ch7_cfg_direct;
    reg  [1:0]  reg_ch7_cfg_safe;
    reg         reg_ch8_cfg_direct;
    reg  [1:0]  reg_ch8_cfg_safe;
    reg         reg_ch9_cfg_direct;
    reg  [1:0]  reg_ch9_cfg_safe;
    reg         reg_ch10_cfg_direct;
    reg  [1:0]  reg_ch10_cfg_safe;
    reg         reg_ch11_cfg_direct;
    reg  [1:0]  reg_ch11_cfg_safe;
    reg         reg_ch12_cfg_direct;
    reg  [1:0]  reg_ch12_cfg_safe;
    reg         reg_ch13_cfg_direct;
    reg  [1:0]  reg_ch13_cfg_safe;
    reg         reg_ch14_cfg_direct;
    reg  [1:0]  reg_ch14_cfg_safe;
    reg         reg_ch15_cfg_direct;
    reg  [1:0]  reg_ch15_cfg_safe;
    reg         reg_ch16_cfg_direct;
    reg  [1:0]  reg_ch16_cfg_safe;
    reg         reg_ch17_cfg_direct;
    reg  [1:0]  reg_ch17_cfg_safe;
    reg         reg_ch18_cfg_direct;
    reg  [1:0]  reg_ch18_cfg_safe;
    reg         reg_ch19_cfg_direct;
    reg  [1:0]  reg_ch19_cfg_safe;
    reg         reg_ch20_cfg_direct;
    reg  [1:0]  reg_ch20_cfg_safe;
    reg         reg_ch21_cfg_direct;
    reg  [1:0]  reg_ch21_cfg_safe;
    reg         reg_ch22_cfg_direct;
    reg  [1:0]  reg_ch22_cfg_safe;
    reg         reg_ch23_cfg_direct;
    reg  [1:0]  reg_ch23_cfg_safe;
    reg         reg_ch24_cfg_direct;
    reg  [1:0]  reg_ch24_cfg_safe;
    reg         reg_ch25_cfg_direct;
    reg  [1:0]  reg_ch25_cfg_safe;
    reg         reg_ch26_cfg_direct;
    reg  [1:0]  reg_ch26_cfg_safe;
    reg         reg_ch27_cfg_direct;
    reg  [1:0]  reg_ch27_cfg_safe;
    reg         reg_ch28_cfg_direct;
    reg  [1:0]  reg_ch28_cfg_safe;
    reg         reg_ch29_cfg_direct;
    reg  [1:0]  reg_ch29_cfg_safe;
    reg         reg_ch30_cfg_direct;
    reg  [1:0]  reg_ch30_cfg_safe;
    reg         reg_ch31_cfg_direct;
    reg  [1:0]  reg_ch31_cfg_safe;
    reg  [3:0]  reg_irq0_inte_rxnempty;
    reg  [3:0]  reg_irq0_inte_txnfull;
    reg  [7:0]  reg_irq0_inte_flag;
    reg  [3:0]  reg_irq0_inte_illegal;
    reg  [3:0]  reg_irq0_inte_halted;
    reg  [3:0]  reg_irq0_inte_merged;
    reg  [3:0]  reg_irq0_inte_overrun;
    reg  [3:0]  reg_irq1_inte_rxnempty;
    reg  [3:0]  reg_irq1_inte_txnfull;
    reg  [7:0]  reg_irq1_inte_flag;
    reg  [3:0]  reg_irq1_inte_illegal;
    reg  [3:0]  reg_irq1_inte_halted;
    reg  [3:0]  reg_irq1_inte_merged;
    reg  [3:0]  reg_irq1_inte_overrun;
    reg  [1:0]  reg_irq0_inte2_tripped;
    reg  [3:0]  reg_irq0_inte2_missed_update;
    reg  [1:0]  reg_irq1_inte2_tripped;
    reg  [3:0]  reg_irq1_inte2_missed_update;
    reg  [3:0]  reg_irq0_intf_rxnempty;
    reg  [3:0]  reg_irq0_intf_txnfull;
    reg  [7:0]  reg_irq0_intf_flag;
    reg  [3:0]  reg_irq0_intf_illegal;
    reg  [3:0]  reg_irq0_intf_halted;
    reg  [3:0]  reg_irq0_intf_merged;
    reg  [3:0]  reg_irq0_intf_overrun;
    reg  [3:0]  reg_irq1_intf_rxnempty;
    reg  [3:0]  reg_irq1_intf_txnfull;
    reg  [7:0]  reg_irq1_intf_flag;
    reg  [3:0]  reg_irq1_intf_illegal;
    reg  [3:0]  reg_irq1_intf_halted;
    reg  [3:0]  reg_irq1_intf_merged;
    reg  [3:0]  reg_irq1_intf_overrun;
    reg  [1:0]  reg_irq0_intf2_tripped;
    reg  [3:0]  reg_irq0_intf2_missed_update;
    reg  [1:0]  reg_irq1_intf2_tripped;
    reg  [3:0]  reg_irq1_intf2_missed_update;
    reg  [7:0]  reg_sm0_prescale_div;
    reg  [7:0]  reg_sm1_prescale_div;
    reg  [7:0]  reg_sm2_prescale_div;
    reg  [7:0]  reg_sm3_prescale_div;
    reg  [7:0]  reg_sm0_ev_en_en;
    reg  [7:0]  reg_sm1_ev_en_en;
    reg  [7:0]  reg_sm2_ev_en_en;
    reg  [7:0]  reg_sm3_ev_en_en;
    reg  [3:0]  reg_sm0_ev_sel_sel0;
    reg  [3:0]  reg_sm0_ev_sel_sel1;
    reg  [3:0]  reg_sm0_ev_sel_sel2;
    reg  [3:0]  reg_sm0_ev_sel_sel3;
    reg  [3:0]  reg_sm0_ev_sel_sel4;
    reg  [3:0]  reg_sm0_ev_sel_sel5;
    reg  [3:0]  reg_sm0_ev_sel_sel6;
    reg  [3:0]  reg_sm0_ev_sel_sel7;
    reg  [3:0]  reg_sm1_ev_sel_sel0;
    reg  [3:0]  reg_sm1_ev_sel_sel1;
    reg  [3:0]  reg_sm1_ev_sel_sel2;
    reg  [3:0]  reg_sm1_ev_sel_sel3;
    reg  [3:0]  reg_sm1_ev_sel_sel4;
    reg  [3:0]  reg_sm1_ev_sel_sel5;
    reg  [3:0]  reg_sm1_ev_sel_sel6;
    reg  [3:0]  reg_sm1_ev_sel_sel7;
    reg  [3:0]  reg_sm2_ev_sel_sel0;
    reg  [3:0]  reg_sm2_ev_sel_sel1;
    reg  [3:0]  reg_sm2_ev_sel_sel2;
    reg  [3:0]  reg_sm2_ev_sel_sel3;
    reg  [3:0]  reg_sm2_ev_sel_sel4;
    reg  [3:0]  reg_sm2_ev_sel_sel5;
    reg  [3:0]  reg_sm2_ev_sel_sel6;
    reg  [3:0]  reg_sm2_ev_sel_sel7;
    reg  [3:0]  reg_sm3_ev_sel_sel0;
    reg  [3:0]  reg_sm3_ev_sel_sel1;
    reg  [3:0]  reg_sm3_ev_sel_sel2;
    reg  [3:0]  reg_sm3_ev_sel_sel3;
    reg  [3:0]  reg_sm3_ev_sel_sel4;
    reg  [3:0]  reg_sm3_ev_sel_sel5;
    reg  [3:0]  reg_sm3_ev_sel_sel6;
    reg  [3:0]  reg_sm3_ev_sel_sel7;
    reg  [4:0]  reg_sm0_capture_sel_source;
    reg  [4:0]  reg_sm1_capture_sel_source;
    reg  [4:0]  reg_sm2_capture_sel_source;
    reg  [4:0]  reg_sm3_capture_sel_source;

    // Address phase captured for the data phase
    // registered refusal (adr/bus-hready/): with REFUSAL_REGISTERED = 1 a write to a register whose refusal reads the write data waits one cycle to capture it
    localparam bus_refusal_registered = (REFUSAL_REGISTERED != 0);
    assign bus_gated = bus_refusal_registered && (bus_addr == 12'h090);
    assign bus_wr_cap = bus_sel_r & bus_write_r & bus_gated & ~bus_wr_wait_r;
    assign bus_wr_ans = bus_sel_r & bus_write_r & bus_gated &  bus_wr_wait_r;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            bus_sel_r     <= 1'b0;
            bus_write_r   <= 1'b0;
            bus_addr_r    <= 10'h0;
            bus_size_r    <= 3'h0;
            bus_lane_r    <= 2'h0;
            bus_err2_r    <= 1'b0;
            bus_wr_wait_r <= 1'b0;
            bus_refused_r <= 1'b0;
            bus_wdata_r   <= 32'h0;
        end else begin
            bus_err2_r <= bus_refused;   // the second cycle of an ERROR follows the first
            bus_sel_r <= htrans[1] && hready || bus_wr_cap;
            bus_wr_wait_r <= bus_wr_cap;
            if (bus_wr_cap) begin
                bus_wdata_r <= hwdata;
                bus_refused_r <= bus_refused_d;
            end
            if (htrans[1] && hready) begin
                bus_write_r <= hwrite;
                bus_addr_r  <= haddr[11:2];
                bus_size_r  <= hsize;
                bus_lane_r  <= haddr[1:0];
            end
        end
    end

    // Data-phase strobes, address and write data; the answer on the bus
    assign bus_wr    = bus_sel_r &  bus_write_r & ~bus_wr_cap & ~bus_refused;
    assign bus_try   = bus_sel_r &  bus_write_r & ~bus_wr_ans;   // the write attempt: bus_wr without the refusal (a refused write has no bus_wr)
    assign bus_rd    = bus_sel_r & ~bus_write_r;
    assign bus_addr  = {bus_addr_r, 2'b0};
    assign bus_cap_wdata = (|bus_size_r[2:1]) ? hwdata :
          bus_size_r[0] ? {2{hwdata[{bus_lane_r[1], 4'd0} +: 16]}} :
          {4{hwdata[{bus_lane_r, 3'd0} +: 8]}};
    assign bus_wdata = bus_wr_ans ? ((|bus_size_r[2:1]) ? bus_wdata_r :
          bus_size_r[0] ? {2{bus_wdata_r[{bus_lane_r[1], 4'd0} +: 16]}} :
          {4{bus_wdata_r[{bus_lane_r, 3'd0} +: 8]}}) : bus_cap_wdata;
    // refuse, then stall, then land: a write that answers ERROR changes nothing in its register (no field, no strobe), and a refused write never waits
    // REFUSAL_REGISTERED = 1: a write at a gated address is refused or let through by the decision of its capture cycle (bus_refused_d, kept in bus_refused_r), whatever the inputs do between the capture and the landing
    assign bus_refused_d = ((bus_wr_cap) && ((bus_addr == 12'h090)) && rearm_refused);
    assign bus_refused = bus_refusal_registered ? (bus_miss
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h010)) && txf0_full)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h014)) && txf1_full)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h018)) && txf2_full)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h01C)) && txf3_full)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h400)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h404)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h408)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h40C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h410)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h414)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h418)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h41C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h420)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h424)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h428)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h42C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h430)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h434)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h438)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h43C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h440)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h444)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h448)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h44C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h450)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h454)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h458)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h45C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h460)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h464)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h468)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h46C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h470)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h474)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h478)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h47C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h480)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h484)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h488)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h48C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h490)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h494)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h498)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h49C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4A0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4A4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4A8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4AC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4B0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4B4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4B8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4BC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4C0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4C4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4C8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4CC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4D0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4D4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4D8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4DC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4E0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4E4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4E8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4EC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4F0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4F4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4F8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h4FC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h500)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h504)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h508)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h50C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h510)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h514)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h518)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h51C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h520)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h524)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h528)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h52C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h530)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h534)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h538)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h53C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h540)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h544)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h548)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h54C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h550)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h554)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h558)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h55C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h560)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h564)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h568)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h56C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h570)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h574)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h578)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h57C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h580)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h584)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h588)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h58C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h590)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h594)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h598)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h59C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5A0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5A4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5A8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5AC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5B0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5B4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5B8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5BC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5C0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5C4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5C8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5CC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5D0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5D4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5D8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5DC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5E0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5E4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5E8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5EC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5F0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5F4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5F8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h5FC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h600)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h604)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h608)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h60C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h610)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h614)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h618)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h61C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h620)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h624)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h628)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h62C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h630)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h634)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h638)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h63C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h640)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h644)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h648)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h64C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h650)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h654)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h658)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h65C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h660)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h664)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h668)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h66C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h670)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h674)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h678)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h67C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h680)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h684)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h688)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h68C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h690)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h694)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h698)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h69C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6A0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6A4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6A8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6AC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6B0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6B4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6B8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6BC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6C0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6C4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6C8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6CC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6D0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6D4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6D8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6DC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6E0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6E4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6E8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6EC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6F0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6F4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6F8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h6FC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h700)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h704)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h708)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h70C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h710)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h714)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h718)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h71C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h720)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h724)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h728)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h72C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h730)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h734)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h738)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h73C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h740)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h744)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h748)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h74C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h750)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h754)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h758)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h75C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h760)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h764)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h768)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h76C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h770)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h774)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h778)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h77C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h780)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h784)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h788)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h78C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h790)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h794)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h798)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h79C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7A0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7A4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7A8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7AC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7B0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7B4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7B8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7BC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7C0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7C4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7C8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7CC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7D0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7D4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7D8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7DC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7E0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7E4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7E8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7EC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7F0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7F4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7F8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h7FC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h080)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h084)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h088)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h098)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h09C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h0A0)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h0A4)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h0A8)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h0AC)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h0BC)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h160)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h1E0)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h260)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h2E0)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h300)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h304)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h308)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h30C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h310)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h314)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h318)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h31C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h320)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h324)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h328)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h32C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h330)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h334)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h338)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h33C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h340)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h344)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h348)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h34C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h350)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h354)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h358)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h35C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h360)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h364)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h368)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h36C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h370)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h374)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h378)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r & ~bus_gated) && ((bus_addr == 12'h37C)) && trip_status_armed)
          | (bus_wr_ans & bus_refused_r))
          : (bus_miss
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h010)) && txf0_full)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h014)) && txf1_full)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h018)) && txf2_full)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h01C)) && txf3_full)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h090)) && rearm_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h400)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h404)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h408)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h40C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h410)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h414)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h418)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h41C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h420)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h424)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h428)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h42C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h430)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h434)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h438)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h43C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h440)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h444)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h448)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h44C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h450)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h454)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h458)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h45C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h460)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h464)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h468)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h46C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h470)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h474)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h478)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h47C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h480)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h484)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h488)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h48C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h490)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h494)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h498)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h49C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4A0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4A4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4A8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4AC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4B0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4B4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4B8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4BC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4C0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4C4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4C8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4CC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4D0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4D4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4D8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4DC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4E0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4E4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4E8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4EC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4F0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4F4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4F8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h4FC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h500)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h504)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h508)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h50C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h510)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h514)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h518)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h51C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h520)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h524)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h528)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h52C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h530)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h534)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h538)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h53C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h540)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h544)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h548)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h54C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h550)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h554)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h558)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h55C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h560)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h564)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h568)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h56C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h570)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h574)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h578)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h57C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h580)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h584)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h588)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h58C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h590)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h594)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h598)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h59C)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5A0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5A4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5A8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5AC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5B0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5B4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5B8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5BC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5C0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5C4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5C8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5CC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5D0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5D4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5D8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5DC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5E0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5E4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5E8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5EC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5F0)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5F4)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5F8)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h5FC)) && store_a_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h600)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h604)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h608)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h60C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h610)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h614)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h618)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h61C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h620)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h624)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h628)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h62C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h630)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h634)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h638)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h63C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h640)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h644)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h648)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h64C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h650)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h654)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h658)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h65C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h660)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h664)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h668)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h66C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h670)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h674)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h678)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h67C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h680)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h684)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h688)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h68C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h690)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h694)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h698)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h69C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6A0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6A4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6A8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6AC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6B0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6B4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6B8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6BC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6C0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6C4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6C8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6CC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6D0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6D4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6D8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6DC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6E0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6E4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6E8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6EC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6F0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6F4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6F8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h6FC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h700)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h704)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h708)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h70C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h710)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h714)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h718)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h71C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h720)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h724)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h728)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h72C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h730)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h734)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h738)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h73C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h740)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h744)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h748)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h74C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h750)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h754)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h758)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h75C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h760)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h764)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h768)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h76C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h770)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h774)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h778)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h77C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h780)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h784)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h788)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h78C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h790)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h794)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h798)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h79C)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7A0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7A4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7A8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7AC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7B0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7B4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7B8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7BC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7C0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7C4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7C8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7CC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7D0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7D4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7D8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7DC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7E0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7E4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7E8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7EC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7F0)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7F4)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7F8)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h7FC)) && store_b_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h080)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h084)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h088)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h098)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h09C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h0A0)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h0A4)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h0A8)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h0AC)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h0BC)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h160)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h1E0)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h260)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h2E0)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h300)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h304)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h308)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h30C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h310)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h314)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h318)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h31C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h320)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h324)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h328)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h32C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h330)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h334)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h338)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h33C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h340)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h344)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h348)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h34C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h350)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h354)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h358)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h35C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h360)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h364)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h368)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h36C)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h370)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h374)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h378)) && trip_status_armed)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h37C)) && trip_status_armed));
    assign hrdata = bus_rdata;
    // an offset no register is at: the stage answers ERROR
    assign bus_miss = (bus_rd | (bus_sel_r & bus_write_r))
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
               || bus_addr == 12'h0B0
               || bus_addr == 12'h0B4
               || bus_addr == 12'h0B8
               || bus_addr == 12'h0BC
               || bus_addr == 12'h160
               || bus_addr == 12'h1E0
               || bus_addr == 12'h260
               || bus_addr == 12'h2E0
               || bus_addr == 12'h300
               || bus_addr == 12'h304
               || bus_addr == 12'h308
               || bus_addr == 12'h30C
               || bus_addr == 12'h310
               || bus_addr == 12'h314
               || bus_addr == 12'h318
               || bus_addr == 12'h31C
               || bus_addr == 12'h320
               || bus_addr == 12'h324
               || bus_addr == 12'h328
               || bus_addr == 12'h32C
               || bus_addr == 12'h330
               || bus_addr == 12'h334
               || bus_addr == 12'h338
               || bus_addr == 12'h33C
               || bus_addr == 12'h340
               || bus_addr == 12'h344
               || bus_addr == 12'h348
               || bus_addr == 12'h34C
               || bus_addr == 12'h350
               || bus_addr == 12'h354
               || bus_addr == 12'h358
               || bus_addr == 12'h35C
               || bus_addr == 12'h360
               || bus_addr == 12'h364
               || bus_addr == 12'h368
               || bus_addr == 12'h36C
               || bus_addr == 12'h370
               || bus_addr == 12'h374
               || bus_addr == 12'h378
               || bus_addr == 12'h37C
               || bus_addr == 12'h400
               || bus_addr == 12'h404
               || bus_addr == 12'h408
               || bus_addr == 12'h40C
               || bus_addr == 12'h410
               || bus_addr == 12'h414
               || bus_addr == 12'h418
               || bus_addr == 12'h41C
               || bus_addr == 12'h420
               || bus_addr == 12'h424
               || bus_addr == 12'h428
               || bus_addr == 12'h42C
               || bus_addr == 12'h430
               || bus_addr == 12'h434
               || bus_addr == 12'h438
               || bus_addr == 12'h43C
               || bus_addr == 12'h440
               || bus_addr == 12'h444
               || bus_addr == 12'h448
               || bus_addr == 12'h44C
               || bus_addr == 12'h450
               || bus_addr == 12'h454
               || bus_addr == 12'h458
               || bus_addr == 12'h45C
               || bus_addr == 12'h460
               || bus_addr == 12'h464
               || bus_addr == 12'h468
               || bus_addr == 12'h46C
               || bus_addr == 12'h470
               || bus_addr == 12'h474
               || bus_addr == 12'h478
               || bus_addr == 12'h47C
               || bus_addr == 12'h480
               || bus_addr == 12'h484
               || bus_addr == 12'h488
               || bus_addr == 12'h48C
               || bus_addr == 12'h490
               || bus_addr == 12'h494
               || bus_addr == 12'h498
               || bus_addr == 12'h49C
               || bus_addr == 12'h4A0
               || bus_addr == 12'h4A4
               || bus_addr == 12'h4A8
               || bus_addr == 12'h4AC
               || bus_addr == 12'h4B0
               || bus_addr == 12'h4B4
               || bus_addr == 12'h4B8
               || bus_addr == 12'h4BC
               || bus_addr == 12'h4C0
               || bus_addr == 12'h4C4
               || bus_addr == 12'h4C8
               || bus_addr == 12'h4CC
               || bus_addr == 12'h4D0
               || bus_addr == 12'h4D4
               || bus_addr == 12'h4D8
               || bus_addr == 12'h4DC
               || bus_addr == 12'h4E0
               || bus_addr == 12'h4E4
               || bus_addr == 12'h4E8
               || bus_addr == 12'h4EC
               || bus_addr == 12'h4F0
               || bus_addr == 12'h4F4
               || bus_addr == 12'h4F8
               || bus_addr == 12'h4FC
               || bus_addr == 12'h500
               || bus_addr == 12'h504
               || bus_addr == 12'h508
               || bus_addr == 12'h50C
               || bus_addr == 12'h510
               || bus_addr == 12'h514
               || bus_addr == 12'h518
               || bus_addr == 12'h51C
               || bus_addr == 12'h520
               || bus_addr == 12'h524
               || bus_addr == 12'h528
               || bus_addr == 12'h52C
               || bus_addr == 12'h530
               || bus_addr == 12'h534
               || bus_addr == 12'h538
               || bus_addr == 12'h53C
               || bus_addr == 12'h540
               || bus_addr == 12'h544
               || bus_addr == 12'h548
               || bus_addr == 12'h54C
               || bus_addr == 12'h550
               || bus_addr == 12'h554
               || bus_addr == 12'h558
               || bus_addr == 12'h55C
               || bus_addr == 12'h560
               || bus_addr == 12'h564
               || bus_addr == 12'h568
               || bus_addr == 12'h56C
               || bus_addr == 12'h570
               || bus_addr == 12'h574
               || bus_addr == 12'h578
               || bus_addr == 12'h57C
               || bus_addr == 12'h580
               || bus_addr == 12'h584
               || bus_addr == 12'h588
               || bus_addr == 12'h58C
               || bus_addr == 12'h590
               || bus_addr == 12'h594
               || bus_addr == 12'h598
               || bus_addr == 12'h59C
               || bus_addr == 12'h5A0
               || bus_addr == 12'h5A4
               || bus_addr == 12'h5A8
               || bus_addr == 12'h5AC
               || bus_addr == 12'h5B0
               || bus_addr == 12'h5B4
               || bus_addr == 12'h5B8
               || bus_addr == 12'h5BC
               || bus_addr == 12'h5C0
               || bus_addr == 12'h5C4
               || bus_addr == 12'h5C8
               || bus_addr == 12'h5CC
               || bus_addr == 12'h5D0
               || bus_addr == 12'h5D4
               || bus_addr == 12'h5D8
               || bus_addr == 12'h5DC
               || bus_addr == 12'h5E0
               || bus_addr == 12'h5E4
               || bus_addr == 12'h5E8
               || bus_addr == 12'h5EC
               || bus_addr == 12'h5F0
               || bus_addr == 12'h5F4
               || bus_addr == 12'h5F8
               || bus_addr == 12'h5FC
               || bus_addr == 12'h600
               || bus_addr == 12'h604
               || bus_addr == 12'h608
               || bus_addr == 12'h60C
               || bus_addr == 12'h610
               || bus_addr == 12'h614
               || bus_addr == 12'h618
               || bus_addr == 12'h61C
               || bus_addr == 12'h620
               || bus_addr == 12'h624
               || bus_addr == 12'h628
               || bus_addr == 12'h62C
               || bus_addr == 12'h630
               || bus_addr == 12'h634
               || bus_addr == 12'h638
               || bus_addr == 12'h63C
               || bus_addr == 12'h640
               || bus_addr == 12'h644
               || bus_addr == 12'h648
               || bus_addr == 12'h64C
               || bus_addr == 12'h650
               || bus_addr == 12'h654
               || bus_addr == 12'h658
               || bus_addr == 12'h65C
               || bus_addr == 12'h660
               || bus_addr == 12'h664
               || bus_addr == 12'h668
               || bus_addr == 12'h66C
               || bus_addr == 12'h670
               || bus_addr == 12'h674
               || bus_addr == 12'h678
               || bus_addr == 12'h67C
               || bus_addr == 12'h680
               || bus_addr == 12'h684
               || bus_addr == 12'h688
               || bus_addr == 12'h68C
               || bus_addr == 12'h690
               || bus_addr == 12'h694
               || bus_addr == 12'h698
               || bus_addr == 12'h69C
               || bus_addr == 12'h6A0
               || bus_addr == 12'h6A4
               || bus_addr == 12'h6A8
               || bus_addr == 12'h6AC
               || bus_addr == 12'h6B0
               || bus_addr == 12'h6B4
               || bus_addr == 12'h6B8
               || bus_addr == 12'h6BC
               || bus_addr == 12'h6C0
               || bus_addr == 12'h6C4
               || bus_addr == 12'h6C8
               || bus_addr == 12'h6CC
               || bus_addr == 12'h6D0
               || bus_addr == 12'h6D4
               || bus_addr == 12'h6D8
               || bus_addr == 12'h6DC
               || bus_addr == 12'h6E0
               || bus_addr == 12'h6E4
               || bus_addr == 12'h6E8
               || bus_addr == 12'h6EC
               || bus_addr == 12'h6F0
               || bus_addr == 12'h6F4
               || bus_addr == 12'h6F8
               || bus_addr == 12'h6FC
               || bus_addr == 12'h700
               || bus_addr == 12'h704
               || bus_addr == 12'h708
               || bus_addr == 12'h70C
               || bus_addr == 12'h710
               || bus_addr == 12'h714
               || bus_addr == 12'h718
               || bus_addr == 12'h71C
               || bus_addr == 12'h720
               || bus_addr == 12'h724
               || bus_addr == 12'h728
               || bus_addr == 12'h72C
               || bus_addr == 12'h730
               || bus_addr == 12'h734
               || bus_addr == 12'h738
               || bus_addr == 12'h73C
               || bus_addr == 12'h740
               || bus_addr == 12'h744
               || bus_addr == 12'h748
               || bus_addr == 12'h74C
               || bus_addr == 12'h750
               || bus_addr == 12'h754
               || bus_addr == 12'h758
               || bus_addr == 12'h75C
               || bus_addr == 12'h760
               || bus_addr == 12'h764
               || bus_addr == 12'h768
               || bus_addr == 12'h76C
               || bus_addr == 12'h770
               || bus_addr == 12'h774
               || bus_addr == 12'h778
               || bus_addr == 12'h77C
               || bus_addr == 12'h780
               || bus_addr == 12'h784
               || bus_addr == 12'h788
               || bus_addr == 12'h78C
               || bus_addr == 12'h790
               || bus_addr == 12'h794
               || bus_addr == 12'h798
               || bus_addr == 12'h79C
               || bus_addr == 12'h7A0
               || bus_addr == 12'h7A4
               || bus_addr == 12'h7A8
               || bus_addr == 12'h7AC
               || bus_addr == 12'h7B0
               || bus_addr == 12'h7B4
               || bus_addr == 12'h7B8
               || bus_addr == 12'h7BC
               || bus_addr == 12'h7C0
               || bus_addr == 12'h7C4
               || bus_addr == 12'h7C8
               || bus_addr == 12'h7CC
               || bus_addr == 12'h7D0
               || bus_addr == 12'h7D4
               || bus_addr == 12'h7D8
               || bus_addr == 12'h7DC
               || bus_addr == 12'h7E0
               || bus_addr == 12'h7E4
               || bus_addr == 12'h7E8
               || bus_addr == 12'h7EC
               || bus_addr == 12'h7F0
               || bus_addr == 12'h7F4
               || bus_addr == 12'h7F8
               || bus_addr == 12'h7FC
               || bus_addr == 12'h040
               || bus_addr == 12'h058
               || bus_addr == 12'h044
               || bus_addr == 12'h05C
               || bus_addr == 12'h048
               || bus_addr == 12'h060
               || bus_addr == 12'h04C
               || bus_addr == 12'h064
               || bus_addr == 12'h050
               || bus_addr == 12'h068
               || bus_addr == 12'h054
               || bus_addr == 12'h06C
               || bus_addr == 12'h100
               || bus_addr == 12'h180
               || bus_addr == 12'h200
               || bus_addr == 12'h280
               || bus_addr == 12'h104
               || bus_addr == 12'h184
               || bus_addr == 12'h204
               || bus_addr == 12'h284
               || bus_addr == 12'h108
               || bus_addr == 12'h188
               || bus_addr == 12'h208
               || bus_addr == 12'h288
               || bus_addr == 12'h10C
               || bus_addr == 12'h18C
               || bus_addr == 12'h20C
               || bus_addr == 12'h28C
               || bus_addr == 12'h110
               || bus_addr == 12'h190
               || bus_addr == 12'h210
               || bus_addr == 12'h290
               || bus_addr == 12'h114
               || bus_addr == 12'h194
               || bus_addr == 12'h214
               || bus_addr == 12'h294
               || bus_addr == 12'h118
               || bus_addr == 12'h198
               || bus_addr == 12'h218
               || bus_addr == 12'h298
               || bus_addr == 12'h11C
               || bus_addr == 12'h19C
               || bus_addr == 12'h21C
               || bus_addr == 12'h29C
               || bus_addr == 12'h120
               || bus_addr == 12'h1A0
               || bus_addr == 12'h220
               || bus_addr == 12'h2A0
               || bus_addr == 12'h124
               || bus_addr == 12'h1A4
               || bus_addr == 12'h224
               || bus_addr == 12'h2A4
               || bus_addr == 12'h128
               || bus_addr == 12'h1A8
               || bus_addr == 12'h228
               || bus_addr == 12'h2A8
               || bus_addr == 12'h12C
               || bus_addr == 12'h1AC
               || bus_addr == 12'h22C
               || bus_addr == 12'h2AC
               || bus_addr == 12'h140
               || bus_addr == 12'h1C0
               || bus_addr == 12'h240
               || bus_addr == 12'h2C0
               || bus_addr == 12'h144
               || bus_addr == 12'h1C4
               || bus_addr == 12'h244
               || bus_addr == 12'h2C4
               || bus_addr == 12'h148
               || bus_addr == 12'h1C8
               || bus_addr == 12'h248
               || bus_addr == 12'h2C8
               || bus_addr == 12'h14C
               || bus_addr == 12'h1CC
               || bus_addr == 12'h24C
               || bus_addr == 12'h2CC
               || bus_addr == 12'h150
               || bus_addr == 12'h1D0
               || bus_addr == 12'h250
               || bus_addr == 12'h2D0
               || bus_addr == 12'h154
               || bus_addr == 12'h1D4
               || bus_addr == 12'h254
               || bus_addr == 12'h2D4
               || bus_addr == 12'h158
               || bus_addr == 12'h1D8
               || bus_addr == 12'h258
               || bus_addr == 12'h2D8
               || bus_addr == 12'h15C
               || bus_addr == 12'h1DC
               || bus_addr == 12'h25C
               || bus_addr == 12'h2DC
               || bus_addr == 12'h164
               || bus_addr == 12'h1E4
               || bus_addr == 12'h264
               || bus_addr == 12'h2E4
               || bus_addr == 12'h168
               || bus_addr == 12'h1E8
               || bus_addr == 12'h268
               || bus_addr == 12'h2E8
               || bus_addr == 12'h16C
               || bus_addr == 12'h1EC
               || bus_addr == 12'h26C
               || bus_addr == 12'h2EC
               || bus_addr == 12'h170
               || bus_addr == 12'h1F0
               || bus_addr == 12'h270
               || bus_addr == 12'h2F0
               || bus_addr == 12'h380
               || bus_addr == 12'h384
               || bus_addr == 12'h388
               || bus_addr == 12'h38C
               || bus_addr == 12'h390
               || bus_addr == 12'h394
               || bus_addr == 12'h398
               || bus_addr == 12'h39C
               || bus_addr == 12'h3A0
               || bus_addr == 12'h3A4
               || bus_addr == 12'h3A8
               || bus_addr == 12'h3AC
               || bus_addr == 12'h3B0
               || bus_addr == 12'h3B4
               || bus_addr == 12'h3B8
               || bus_addr == 12'h3BC
               || bus_addr == 12'h3C0
               || bus_addr == 12'h3C4
               || bus_addr == 12'h3C8
               || bus_addr == 12'h3CC
               || bus_addr == 12'h3D0
               || bus_addr == 12'h3D4
               || bus_addr == 12'h3D8
               || bus_addr == 12'h3DC
               || bus_addr == 12'h3E0
               || bus_addr == 12'h3E4
               || bus_addr == 12'h3E8
               || bus_addr == 12'h3EC
               || bus_addr == 12'h3F0
               || bus_addr == 12'h3F4
               || bus_addr == 12'h3F8
               || bus_addr == 12'h3FC);
    assign hready = ~(bus_refused | bus_wr_cap);   // the first cycle of an ERROR is not ready, otherwise no wait states; and the capture cycle of a write to a register whose refusal reads the write data
    assign hresp  = bus_refused | bus_err2_r;   // the two-cycle AHB answer: hresp high in both (first not ready, second ready); ERROR: a refused write (bus_refused: an offset no register is at, a narrow write, an alias verb with a 1 for a field with no flop, a gate then: error or an error line of the register), which changes nothing

    // Which register is being written or read
    // write enable per register
    assign wen_ctrl = bus_wr && (bus_addr == 12'h000);
    assign wen_fdebug = bus_wr && (bus_addr == 12'h008);
    assign wen_txf0 = bus_wr && (bus_addr == 12'h010);
    assign wen_txf1 = bus_wr && (bus_addr == 12'h014);
    assign wen_txf2 = bus_wr && (bus_addr == 12'h018);
    assign wen_txf3 = bus_wr && (bus_addr == 12'h01C);
    assign wen_irq = bus_wr && (bus_addr == 12'h030);
    assign wen_irq_force = bus_wr && (bus_addr == 12'h034);
    assign wen_dbg_halt = bus_wr && (bus_addr == 12'h070);
    assign wen_inhibit_sw = bus_wr && (bus_addr == 12'h07C);
    assign wen_inhibit_cfg = bus_wr && (bus_addr == 12'h080);
    assign wen_trip0_cfg = bus_wr && (bus_addr == 12'h084);
    assign wen_trip1_cfg = bus_wr && (bus_addr == 12'h088);
    assign wen_trip_status = bus_wr && (bus_addr == 12'h08C);
    assign wen_trip_rearm = bus_wr && (bus_addr == 12'h090);
    assign wen_trip0_mask = bus_wr && (bus_addr == 12'h098);
    assign wen_trip1_mask = bus_wr && (bus_addr == 12'h09C);
    assign wen_pair = bus_wr && (bus_addr == 12'h0A0);
    assign wen_deadtime0 = bus_wr && (bus_addr == 12'h0A4);
    assign wen_deadtime1 = bus_wr && (bus_addr == 12'h0A8);
    assign wen_deadtime2 = bus_wr && (bus_addr == 12'h0AC);
    assign wen_deadtime3 = bus_wr && (bus_addr == 12'h0BC);
    assign wen_sm0_io_cfg = bus_wr && (bus_addr == 12'h160);
    assign wen_sm1_io_cfg = bus_wr && (bus_addr == 12'h1E0);
    assign wen_sm2_io_cfg = bus_wr && (bus_addr == 12'h260);
    assign wen_sm3_io_cfg = bus_wr && (bus_addr == 12'h2E0);
    assign wen_ch0_cfg = bus_wr && (bus_addr == 12'h300);
    assign wen_ch1_cfg = bus_wr && (bus_addr == 12'h304);
    assign wen_ch2_cfg = bus_wr && (bus_addr == 12'h308);
    assign wen_ch3_cfg = bus_wr && (bus_addr == 12'h30C);
    assign wen_ch4_cfg = bus_wr && (bus_addr == 12'h310);
    assign wen_ch5_cfg = bus_wr && (bus_addr == 12'h314);
    assign wen_ch6_cfg = bus_wr && (bus_addr == 12'h318);
    assign wen_ch7_cfg = bus_wr && (bus_addr == 12'h31C);
    assign wen_ch8_cfg = bus_wr && (bus_addr == 12'h320);
    assign wen_ch9_cfg = bus_wr && (bus_addr == 12'h324);
    assign wen_ch10_cfg = bus_wr && (bus_addr == 12'h328);
    assign wen_ch11_cfg = bus_wr && (bus_addr == 12'h32C);
    assign wen_ch12_cfg = bus_wr && (bus_addr == 12'h330);
    assign wen_ch13_cfg = bus_wr && (bus_addr == 12'h334);
    assign wen_ch14_cfg = bus_wr && (bus_addr == 12'h338);
    assign wen_ch15_cfg = bus_wr && (bus_addr == 12'h33C);
    assign wen_ch16_cfg = bus_wr && (bus_addr == 12'h340);
    assign wen_ch17_cfg = bus_wr && (bus_addr == 12'h344);
    assign wen_ch18_cfg = bus_wr && (bus_addr == 12'h348);
    assign wen_ch19_cfg = bus_wr && (bus_addr == 12'h34C);
    assign wen_ch20_cfg = bus_wr && (bus_addr == 12'h350);
    assign wen_ch21_cfg = bus_wr && (bus_addr == 12'h354);
    assign wen_ch22_cfg = bus_wr && (bus_addr == 12'h358);
    assign wen_ch23_cfg = bus_wr && (bus_addr == 12'h35C);
    assign wen_ch24_cfg = bus_wr && (bus_addr == 12'h360);
    assign wen_ch25_cfg = bus_wr && (bus_addr == 12'h364);
    assign wen_ch26_cfg = bus_wr && (bus_addr == 12'h368);
    assign wen_ch27_cfg = bus_wr && (bus_addr == 12'h36C);
    assign wen_ch28_cfg = bus_wr && (bus_addr == 12'h370);
    assign wen_ch29_cfg = bus_wr && (bus_addr == 12'h374);
    assign wen_ch30_cfg = bus_wr && (bus_addr == 12'h378);
    assign wen_ch31_cfg = bus_wr && (bus_addr == 12'h37C);
    assign wen_instr_a0 = bus_wr && (bus_addr == 12'h400);
    assign wen_instr_a1 = bus_wr && (bus_addr == 12'h404);
    assign wen_instr_a2 = bus_wr && (bus_addr == 12'h408);
    assign wen_instr_a3 = bus_wr && (bus_addr == 12'h40C);
    assign wen_instr_a4 = bus_wr && (bus_addr == 12'h410);
    assign wen_instr_a5 = bus_wr && (bus_addr == 12'h414);
    assign wen_instr_a6 = bus_wr && (bus_addr == 12'h418);
    assign wen_instr_a7 = bus_wr && (bus_addr == 12'h41C);
    assign wen_instr_a8 = bus_wr && (bus_addr == 12'h420);
    assign wen_instr_a9 = bus_wr && (bus_addr == 12'h424);
    assign wen_instr_a10 = bus_wr && (bus_addr == 12'h428);
    assign wen_instr_a11 = bus_wr && (bus_addr == 12'h42C);
    assign wen_instr_a12 = bus_wr && (bus_addr == 12'h430);
    assign wen_instr_a13 = bus_wr && (bus_addr == 12'h434);
    assign wen_instr_a14 = bus_wr && (bus_addr == 12'h438);
    assign wen_instr_a15 = bus_wr && (bus_addr == 12'h43C);
    assign wen_instr_a16 = bus_wr && (bus_addr == 12'h440);
    assign wen_instr_a17 = bus_wr && (bus_addr == 12'h444);
    assign wen_instr_a18 = bus_wr && (bus_addr == 12'h448);
    assign wen_instr_a19 = bus_wr && (bus_addr == 12'h44C);
    assign wen_instr_a20 = bus_wr && (bus_addr == 12'h450);
    assign wen_instr_a21 = bus_wr && (bus_addr == 12'h454);
    assign wen_instr_a22 = bus_wr && (bus_addr == 12'h458);
    assign wen_instr_a23 = bus_wr && (bus_addr == 12'h45C);
    assign wen_instr_a24 = bus_wr && (bus_addr == 12'h460);
    assign wen_instr_a25 = bus_wr && (bus_addr == 12'h464);
    assign wen_instr_a26 = bus_wr && (bus_addr == 12'h468);
    assign wen_instr_a27 = bus_wr && (bus_addr == 12'h46C);
    assign wen_instr_a28 = bus_wr && (bus_addr == 12'h470);
    assign wen_instr_a29 = bus_wr && (bus_addr == 12'h474);
    assign wen_instr_a30 = bus_wr && (bus_addr == 12'h478);
    assign wen_instr_a31 = bus_wr && (bus_addr == 12'h47C);
    assign wen_instr_a32 = bus_wr && (bus_addr == 12'h480);
    assign wen_instr_a33 = bus_wr && (bus_addr == 12'h484);
    assign wen_instr_a34 = bus_wr && (bus_addr == 12'h488);
    assign wen_instr_a35 = bus_wr && (bus_addr == 12'h48C);
    assign wen_instr_a36 = bus_wr && (bus_addr == 12'h490);
    assign wen_instr_a37 = bus_wr && (bus_addr == 12'h494);
    assign wen_instr_a38 = bus_wr && (bus_addr == 12'h498);
    assign wen_instr_a39 = bus_wr && (bus_addr == 12'h49C);
    assign wen_instr_a40 = bus_wr && (bus_addr == 12'h4A0);
    assign wen_instr_a41 = bus_wr && (bus_addr == 12'h4A4);
    assign wen_instr_a42 = bus_wr && (bus_addr == 12'h4A8);
    assign wen_instr_a43 = bus_wr && (bus_addr == 12'h4AC);
    assign wen_instr_a44 = bus_wr && (bus_addr == 12'h4B0);
    assign wen_instr_a45 = bus_wr && (bus_addr == 12'h4B4);
    assign wen_instr_a46 = bus_wr && (bus_addr == 12'h4B8);
    assign wen_instr_a47 = bus_wr && (bus_addr == 12'h4BC);
    assign wen_instr_a48 = bus_wr && (bus_addr == 12'h4C0);
    assign wen_instr_a49 = bus_wr && (bus_addr == 12'h4C4);
    assign wen_instr_a50 = bus_wr && (bus_addr == 12'h4C8);
    assign wen_instr_a51 = bus_wr && (bus_addr == 12'h4CC);
    assign wen_instr_a52 = bus_wr && (bus_addr == 12'h4D0);
    assign wen_instr_a53 = bus_wr && (bus_addr == 12'h4D4);
    assign wen_instr_a54 = bus_wr && (bus_addr == 12'h4D8);
    assign wen_instr_a55 = bus_wr && (bus_addr == 12'h4DC);
    assign wen_instr_a56 = bus_wr && (bus_addr == 12'h4E0);
    assign wen_instr_a57 = bus_wr && (bus_addr == 12'h4E4);
    assign wen_instr_a58 = bus_wr && (bus_addr == 12'h4E8);
    assign wen_instr_a59 = bus_wr && (bus_addr == 12'h4EC);
    assign wen_instr_a60 = bus_wr && (bus_addr == 12'h4F0);
    assign wen_instr_a61 = bus_wr && (bus_addr == 12'h4F4);
    assign wen_instr_a62 = bus_wr && (bus_addr == 12'h4F8);
    assign wen_instr_a63 = bus_wr && (bus_addr == 12'h4FC);
    assign wen_instr_a64 = bus_wr && (bus_addr == 12'h500);
    assign wen_instr_a65 = bus_wr && (bus_addr == 12'h504);
    assign wen_instr_a66 = bus_wr && (bus_addr == 12'h508);
    assign wen_instr_a67 = bus_wr && (bus_addr == 12'h50C);
    assign wen_instr_a68 = bus_wr && (bus_addr == 12'h510);
    assign wen_instr_a69 = bus_wr && (bus_addr == 12'h514);
    assign wen_instr_a70 = bus_wr && (bus_addr == 12'h518);
    assign wen_instr_a71 = bus_wr && (bus_addr == 12'h51C);
    assign wen_instr_a72 = bus_wr && (bus_addr == 12'h520);
    assign wen_instr_a73 = bus_wr && (bus_addr == 12'h524);
    assign wen_instr_a74 = bus_wr && (bus_addr == 12'h528);
    assign wen_instr_a75 = bus_wr && (bus_addr == 12'h52C);
    assign wen_instr_a76 = bus_wr && (bus_addr == 12'h530);
    assign wen_instr_a77 = bus_wr && (bus_addr == 12'h534);
    assign wen_instr_a78 = bus_wr && (bus_addr == 12'h538);
    assign wen_instr_a79 = bus_wr && (bus_addr == 12'h53C);
    assign wen_instr_a80 = bus_wr && (bus_addr == 12'h540);
    assign wen_instr_a81 = bus_wr && (bus_addr == 12'h544);
    assign wen_instr_a82 = bus_wr && (bus_addr == 12'h548);
    assign wen_instr_a83 = bus_wr && (bus_addr == 12'h54C);
    assign wen_instr_a84 = bus_wr && (bus_addr == 12'h550);
    assign wen_instr_a85 = bus_wr && (bus_addr == 12'h554);
    assign wen_instr_a86 = bus_wr && (bus_addr == 12'h558);
    assign wen_instr_a87 = bus_wr && (bus_addr == 12'h55C);
    assign wen_instr_a88 = bus_wr && (bus_addr == 12'h560);
    assign wen_instr_a89 = bus_wr && (bus_addr == 12'h564);
    assign wen_instr_a90 = bus_wr && (bus_addr == 12'h568);
    assign wen_instr_a91 = bus_wr && (bus_addr == 12'h56C);
    assign wen_instr_a92 = bus_wr && (bus_addr == 12'h570);
    assign wen_instr_a93 = bus_wr && (bus_addr == 12'h574);
    assign wen_instr_a94 = bus_wr && (bus_addr == 12'h578);
    assign wen_instr_a95 = bus_wr && (bus_addr == 12'h57C);
    assign wen_instr_a96 = bus_wr && (bus_addr == 12'h580);
    assign wen_instr_a97 = bus_wr && (bus_addr == 12'h584);
    assign wen_instr_a98 = bus_wr && (bus_addr == 12'h588);
    assign wen_instr_a99 = bus_wr && (bus_addr == 12'h58C);
    assign wen_instr_a100 = bus_wr && (bus_addr == 12'h590);
    assign wen_instr_a101 = bus_wr && (bus_addr == 12'h594);
    assign wen_instr_a102 = bus_wr && (bus_addr == 12'h598);
    assign wen_instr_a103 = bus_wr && (bus_addr == 12'h59C);
    assign wen_instr_a104 = bus_wr && (bus_addr == 12'h5A0);
    assign wen_instr_a105 = bus_wr && (bus_addr == 12'h5A4);
    assign wen_instr_a106 = bus_wr && (bus_addr == 12'h5A8);
    assign wen_instr_a107 = bus_wr && (bus_addr == 12'h5AC);
    assign wen_instr_a108 = bus_wr && (bus_addr == 12'h5B0);
    assign wen_instr_a109 = bus_wr && (bus_addr == 12'h5B4);
    assign wen_instr_a110 = bus_wr && (bus_addr == 12'h5B8);
    assign wen_instr_a111 = bus_wr && (bus_addr == 12'h5BC);
    assign wen_instr_a112 = bus_wr && (bus_addr == 12'h5C0);
    assign wen_instr_a113 = bus_wr && (bus_addr == 12'h5C4);
    assign wen_instr_a114 = bus_wr && (bus_addr == 12'h5C8);
    assign wen_instr_a115 = bus_wr && (bus_addr == 12'h5CC);
    assign wen_instr_a116 = bus_wr && (bus_addr == 12'h5D0);
    assign wen_instr_a117 = bus_wr && (bus_addr == 12'h5D4);
    assign wen_instr_a118 = bus_wr && (bus_addr == 12'h5D8);
    assign wen_instr_a119 = bus_wr && (bus_addr == 12'h5DC);
    assign wen_instr_a120 = bus_wr && (bus_addr == 12'h5E0);
    assign wen_instr_a121 = bus_wr && (bus_addr == 12'h5E4);
    assign wen_instr_a122 = bus_wr && (bus_addr == 12'h5E8);
    assign wen_instr_a123 = bus_wr && (bus_addr == 12'h5EC);
    assign wen_instr_a124 = bus_wr && (bus_addr == 12'h5F0);
    assign wen_instr_a125 = bus_wr && (bus_addr == 12'h5F4);
    assign wen_instr_a126 = bus_wr && (bus_addr == 12'h5F8);
    assign wen_instr_a127 = bus_wr && (bus_addr == 12'h5FC);
    assign wen_instr_b0 = bus_wr && (bus_addr == 12'h600);
    assign wen_instr_b1 = bus_wr && (bus_addr == 12'h604);
    assign wen_instr_b2 = bus_wr && (bus_addr == 12'h608);
    assign wen_instr_b3 = bus_wr && (bus_addr == 12'h60C);
    assign wen_instr_b4 = bus_wr && (bus_addr == 12'h610);
    assign wen_instr_b5 = bus_wr && (bus_addr == 12'h614);
    assign wen_instr_b6 = bus_wr && (bus_addr == 12'h618);
    assign wen_instr_b7 = bus_wr && (bus_addr == 12'h61C);
    assign wen_instr_b8 = bus_wr && (bus_addr == 12'h620);
    assign wen_instr_b9 = bus_wr && (bus_addr == 12'h624);
    assign wen_instr_b10 = bus_wr && (bus_addr == 12'h628);
    assign wen_instr_b11 = bus_wr && (bus_addr == 12'h62C);
    assign wen_instr_b12 = bus_wr && (bus_addr == 12'h630);
    assign wen_instr_b13 = bus_wr && (bus_addr == 12'h634);
    assign wen_instr_b14 = bus_wr && (bus_addr == 12'h638);
    assign wen_instr_b15 = bus_wr && (bus_addr == 12'h63C);
    assign wen_instr_b16 = bus_wr && (bus_addr == 12'h640);
    assign wen_instr_b17 = bus_wr && (bus_addr == 12'h644);
    assign wen_instr_b18 = bus_wr && (bus_addr == 12'h648);
    assign wen_instr_b19 = bus_wr && (bus_addr == 12'h64C);
    assign wen_instr_b20 = bus_wr && (bus_addr == 12'h650);
    assign wen_instr_b21 = bus_wr && (bus_addr == 12'h654);
    assign wen_instr_b22 = bus_wr && (bus_addr == 12'h658);
    assign wen_instr_b23 = bus_wr && (bus_addr == 12'h65C);
    assign wen_instr_b24 = bus_wr && (bus_addr == 12'h660);
    assign wen_instr_b25 = bus_wr && (bus_addr == 12'h664);
    assign wen_instr_b26 = bus_wr && (bus_addr == 12'h668);
    assign wen_instr_b27 = bus_wr && (bus_addr == 12'h66C);
    assign wen_instr_b28 = bus_wr && (bus_addr == 12'h670);
    assign wen_instr_b29 = bus_wr && (bus_addr == 12'h674);
    assign wen_instr_b30 = bus_wr && (bus_addr == 12'h678);
    assign wen_instr_b31 = bus_wr && (bus_addr == 12'h67C);
    assign wen_instr_b32 = bus_wr && (bus_addr == 12'h680);
    assign wen_instr_b33 = bus_wr && (bus_addr == 12'h684);
    assign wen_instr_b34 = bus_wr && (bus_addr == 12'h688);
    assign wen_instr_b35 = bus_wr && (bus_addr == 12'h68C);
    assign wen_instr_b36 = bus_wr && (bus_addr == 12'h690);
    assign wen_instr_b37 = bus_wr && (bus_addr == 12'h694);
    assign wen_instr_b38 = bus_wr && (bus_addr == 12'h698);
    assign wen_instr_b39 = bus_wr && (bus_addr == 12'h69C);
    assign wen_instr_b40 = bus_wr && (bus_addr == 12'h6A0);
    assign wen_instr_b41 = bus_wr && (bus_addr == 12'h6A4);
    assign wen_instr_b42 = bus_wr && (bus_addr == 12'h6A8);
    assign wen_instr_b43 = bus_wr && (bus_addr == 12'h6AC);
    assign wen_instr_b44 = bus_wr && (bus_addr == 12'h6B0);
    assign wen_instr_b45 = bus_wr && (bus_addr == 12'h6B4);
    assign wen_instr_b46 = bus_wr && (bus_addr == 12'h6B8);
    assign wen_instr_b47 = bus_wr && (bus_addr == 12'h6BC);
    assign wen_instr_b48 = bus_wr && (bus_addr == 12'h6C0);
    assign wen_instr_b49 = bus_wr && (bus_addr == 12'h6C4);
    assign wen_instr_b50 = bus_wr && (bus_addr == 12'h6C8);
    assign wen_instr_b51 = bus_wr && (bus_addr == 12'h6CC);
    assign wen_instr_b52 = bus_wr && (bus_addr == 12'h6D0);
    assign wen_instr_b53 = bus_wr && (bus_addr == 12'h6D4);
    assign wen_instr_b54 = bus_wr && (bus_addr == 12'h6D8);
    assign wen_instr_b55 = bus_wr && (bus_addr == 12'h6DC);
    assign wen_instr_b56 = bus_wr && (bus_addr == 12'h6E0);
    assign wen_instr_b57 = bus_wr && (bus_addr == 12'h6E4);
    assign wen_instr_b58 = bus_wr && (bus_addr == 12'h6E8);
    assign wen_instr_b59 = bus_wr && (bus_addr == 12'h6EC);
    assign wen_instr_b60 = bus_wr && (bus_addr == 12'h6F0);
    assign wen_instr_b61 = bus_wr && (bus_addr == 12'h6F4);
    assign wen_instr_b62 = bus_wr && (bus_addr == 12'h6F8);
    assign wen_instr_b63 = bus_wr && (bus_addr == 12'h6FC);
    assign wen_instr_b64 = bus_wr && (bus_addr == 12'h700);
    assign wen_instr_b65 = bus_wr && (bus_addr == 12'h704);
    assign wen_instr_b66 = bus_wr && (bus_addr == 12'h708);
    assign wen_instr_b67 = bus_wr && (bus_addr == 12'h70C);
    assign wen_instr_b68 = bus_wr && (bus_addr == 12'h710);
    assign wen_instr_b69 = bus_wr && (bus_addr == 12'h714);
    assign wen_instr_b70 = bus_wr && (bus_addr == 12'h718);
    assign wen_instr_b71 = bus_wr && (bus_addr == 12'h71C);
    assign wen_instr_b72 = bus_wr && (bus_addr == 12'h720);
    assign wen_instr_b73 = bus_wr && (bus_addr == 12'h724);
    assign wen_instr_b74 = bus_wr && (bus_addr == 12'h728);
    assign wen_instr_b75 = bus_wr && (bus_addr == 12'h72C);
    assign wen_instr_b76 = bus_wr && (bus_addr == 12'h730);
    assign wen_instr_b77 = bus_wr && (bus_addr == 12'h734);
    assign wen_instr_b78 = bus_wr && (bus_addr == 12'h738);
    assign wen_instr_b79 = bus_wr && (bus_addr == 12'h73C);
    assign wen_instr_b80 = bus_wr && (bus_addr == 12'h740);
    assign wen_instr_b81 = bus_wr && (bus_addr == 12'h744);
    assign wen_instr_b82 = bus_wr && (bus_addr == 12'h748);
    assign wen_instr_b83 = bus_wr && (bus_addr == 12'h74C);
    assign wen_instr_b84 = bus_wr && (bus_addr == 12'h750);
    assign wen_instr_b85 = bus_wr && (bus_addr == 12'h754);
    assign wen_instr_b86 = bus_wr && (bus_addr == 12'h758);
    assign wen_instr_b87 = bus_wr && (bus_addr == 12'h75C);
    assign wen_instr_b88 = bus_wr && (bus_addr == 12'h760);
    assign wen_instr_b89 = bus_wr && (bus_addr == 12'h764);
    assign wen_instr_b90 = bus_wr && (bus_addr == 12'h768);
    assign wen_instr_b91 = bus_wr && (bus_addr == 12'h76C);
    assign wen_instr_b92 = bus_wr && (bus_addr == 12'h770);
    assign wen_instr_b93 = bus_wr && (bus_addr == 12'h774);
    assign wen_instr_b94 = bus_wr && (bus_addr == 12'h778);
    assign wen_instr_b95 = bus_wr && (bus_addr == 12'h77C);
    assign wen_instr_b96 = bus_wr && (bus_addr == 12'h780);
    assign wen_instr_b97 = bus_wr && (bus_addr == 12'h784);
    assign wen_instr_b98 = bus_wr && (bus_addr == 12'h788);
    assign wen_instr_b99 = bus_wr && (bus_addr == 12'h78C);
    assign wen_instr_b100 = bus_wr && (bus_addr == 12'h790);
    assign wen_instr_b101 = bus_wr && (bus_addr == 12'h794);
    assign wen_instr_b102 = bus_wr && (bus_addr == 12'h798);
    assign wen_instr_b103 = bus_wr && (bus_addr == 12'h79C);
    assign wen_instr_b104 = bus_wr && (bus_addr == 12'h7A0);
    assign wen_instr_b105 = bus_wr && (bus_addr == 12'h7A4);
    assign wen_instr_b106 = bus_wr && (bus_addr == 12'h7A8);
    assign wen_instr_b107 = bus_wr && (bus_addr == 12'h7AC);
    assign wen_instr_b108 = bus_wr && (bus_addr == 12'h7B0);
    assign wen_instr_b109 = bus_wr && (bus_addr == 12'h7B4);
    assign wen_instr_b110 = bus_wr && (bus_addr == 12'h7B8);
    assign wen_instr_b111 = bus_wr && (bus_addr == 12'h7BC);
    assign wen_instr_b112 = bus_wr && (bus_addr == 12'h7C0);
    assign wen_instr_b113 = bus_wr && (bus_addr == 12'h7C4);
    assign wen_instr_b114 = bus_wr && (bus_addr == 12'h7C8);
    assign wen_instr_b115 = bus_wr && (bus_addr == 12'h7CC);
    assign wen_instr_b116 = bus_wr && (bus_addr == 12'h7D0);
    assign wen_instr_b117 = bus_wr && (bus_addr == 12'h7D4);
    assign wen_instr_b118 = bus_wr && (bus_addr == 12'h7D8);
    assign wen_instr_b119 = bus_wr && (bus_addr == 12'h7DC);
    assign wen_instr_b120 = bus_wr && (bus_addr == 12'h7E0);
    assign wen_instr_b121 = bus_wr && (bus_addr == 12'h7E4);
    assign wen_instr_b122 = bus_wr && (bus_addr == 12'h7E8);
    assign wen_instr_b123 = bus_wr && (bus_addr == 12'h7EC);
    assign wen_instr_b124 = bus_wr && (bus_addr == 12'h7F0);
    assign wen_instr_b125 = bus_wr && (bus_addr == 12'h7F4);
    assign wen_instr_b126 = bus_wr && (bus_addr == 12'h7F8);
    assign wen_instr_b127 = bus_wr && (bus_addr == 12'h7FC);
    assign wen_irq0_inte = bus_wr && (bus_addr == 12'h040);
    assign wen_irq1_inte = bus_wr && (bus_addr == 12'h058);
    assign wen_irq0_inte2 = bus_wr && (bus_addr == 12'h044);
    assign wen_irq1_inte2 = bus_wr && (bus_addr == 12'h05C);
    assign wen_irq0_intf = bus_wr && (bus_addr == 12'h048);
    assign wen_irq1_intf = bus_wr && (bus_addr == 12'h060);
    assign wen_irq0_intf2 = bus_wr && (bus_addr == 12'h04C);
    assign wen_irq1_intf2 = bus_wr && (bus_addr == 12'h064);
    assign wen_sm0_prescale = bus_wr && (bus_addr == 12'h100);
    assign wen_sm1_prescale = bus_wr && (bus_addr == 12'h180);
    assign wen_sm2_prescale = bus_wr && (bus_addr == 12'h200);
    assign wen_sm3_prescale = bus_wr && (bus_addr == 12'h280);
    assign wen_sm0_ev_en = bus_wr && (bus_addr == 12'h10C);
    assign wen_sm1_ev_en = bus_wr && (bus_addr == 12'h18C);
    assign wen_sm2_ev_en = bus_wr && (bus_addr == 12'h20C);
    assign wen_sm3_ev_en = bus_wr && (bus_addr == 12'h28C);
    assign wen_sm0_ev_sel = bus_wr && (bus_addr == 12'h110);
    assign wen_sm1_ev_sel = bus_wr && (bus_addr == 12'h190);
    assign wen_sm2_ev_sel = bus_wr && (bus_addr == 12'h210);
    assign wen_sm3_ev_sel = bus_wr && (bus_addr == 12'h290);
    assign wen_sm0_ev_status = bus_wr && (bus_addr == 12'h114);
    assign wen_sm1_ev_status = bus_wr && (bus_addr == 12'h194);
    assign wen_sm2_ev_status = bus_wr && (bus_addr == 12'h214);
    assign wen_sm3_ev_status = bus_wr && (bus_addr == 12'h294);
    assign wen_sm0_sched_status = bus_wr && (bus_addr == 12'h140);
    assign wen_sm1_sched_status = bus_wr && (bus_addr == 12'h1C0);
    assign wen_sm2_sched_status = bus_wr && (bus_addr == 12'h240);
    assign wen_sm3_sched_status = bus_wr && (bus_addr == 12'h2C0);
    assign wen_sm0_capture_sel = bus_wr && (bus_addr == 12'h154);
    assign wen_sm1_capture_sel = bus_wr && (bus_addr == 12'h1D4);
    assign wen_sm2_capture_sel = bus_wr && (bus_addr == 12'h254);
    assign wen_sm3_capture_sel = bus_wr && (bus_addr == 12'h2D4);
    assign wen_sm0_capture_cmd = bus_wr && (bus_addr == 12'h158);
    assign wen_sm1_capture_cmd = bus_wr && (bus_addr == 12'h1D8);
    assign wen_sm2_capture_cmd = bus_wr && (bus_addr == 12'h258);
    assign wen_sm3_capture_cmd = bus_wr && (bus_addr == 12'h2D8);

    // write attempt per register with an error: line (high for a refused write too, wen_<reg> is not; never drive an error line from it)
    assign try_txf0 = bus_try && (bus_addr == 12'h010);
    assign try_txf1 = bus_try && (bus_addr == 12'h014);
    assign try_txf2 = bus_try && (bus_addr == 12'h018);
    assign try_txf3 = bus_try && (bus_addr == 12'h01C);
    assign try_trip_rearm = bus_try && (bus_addr == 12'h090);
    assign try_instr_a0 = bus_try && (bus_addr == 12'h400);
    assign try_instr_a1 = bus_try && (bus_addr == 12'h404);
    assign try_instr_a2 = bus_try && (bus_addr == 12'h408);
    assign try_instr_a3 = bus_try && (bus_addr == 12'h40C);
    assign try_instr_a4 = bus_try && (bus_addr == 12'h410);
    assign try_instr_a5 = bus_try && (bus_addr == 12'h414);
    assign try_instr_a6 = bus_try && (bus_addr == 12'h418);
    assign try_instr_a7 = bus_try && (bus_addr == 12'h41C);
    assign try_instr_a8 = bus_try && (bus_addr == 12'h420);
    assign try_instr_a9 = bus_try && (bus_addr == 12'h424);
    assign try_instr_a10 = bus_try && (bus_addr == 12'h428);
    assign try_instr_a11 = bus_try && (bus_addr == 12'h42C);
    assign try_instr_a12 = bus_try && (bus_addr == 12'h430);
    assign try_instr_a13 = bus_try && (bus_addr == 12'h434);
    assign try_instr_a14 = bus_try && (bus_addr == 12'h438);
    assign try_instr_a15 = bus_try && (bus_addr == 12'h43C);
    assign try_instr_a16 = bus_try && (bus_addr == 12'h440);
    assign try_instr_a17 = bus_try && (bus_addr == 12'h444);
    assign try_instr_a18 = bus_try && (bus_addr == 12'h448);
    assign try_instr_a19 = bus_try && (bus_addr == 12'h44C);
    assign try_instr_a20 = bus_try && (bus_addr == 12'h450);
    assign try_instr_a21 = bus_try && (bus_addr == 12'h454);
    assign try_instr_a22 = bus_try && (bus_addr == 12'h458);
    assign try_instr_a23 = bus_try && (bus_addr == 12'h45C);
    assign try_instr_a24 = bus_try && (bus_addr == 12'h460);
    assign try_instr_a25 = bus_try && (bus_addr == 12'h464);
    assign try_instr_a26 = bus_try && (bus_addr == 12'h468);
    assign try_instr_a27 = bus_try && (bus_addr == 12'h46C);
    assign try_instr_a28 = bus_try && (bus_addr == 12'h470);
    assign try_instr_a29 = bus_try && (bus_addr == 12'h474);
    assign try_instr_a30 = bus_try && (bus_addr == 12'h478);
    assign try_instr_a31 = bus_try && (bus_addr == 12'h47C);
    assign try_instr_a32 = bus_try && (bus_addr == 12'h480);
    assign try_instr_a33 = bus_try && (bus_addr == 12'h484);
    assign try_instr_a34 = bus_try && (bus_addr == 12'h488);
    assign try_instr_a35 = bus_try && (bus_addr == 12'h48C);
    assign try_instr_a36 = bus_try && (bus_addr == 12'h490);
    assign try_instr_a37 = bus_try && (bus_addr == 12'h494);
    assign try_instr_a38 = bus_try && (bus_addr == 12'h498);
    assign try_instr_a39 = bus_try && (bus_addr == 12'h49C);
    assign try_instr_a40 = bus_try && (bus_addr == 12'h4A0);
    assign try_instr_a41 = bus_try && (bus_addr == 12'h4A4);
    assign try_instr_a42 = bus_try && (bus_addr == 12'h4A8);
    assign try_instr_a43 = bus_try && (bus_addr == 12'h4AC);
    assign try_instr_a44 = bus_try && (bus_addr == 12'h4B0);
    assign try_instr_a45 = bus_try && (bus_addr == 12'h4B4);
    assign try_instr_a46 = bus_try && (bus_addr == 12'h4B8);
    assign try_instr_a47 = bus_try && (bus_addr == 12'h4BC);
    assign try_instr_a48 = bus_try && (bus_addr == 12'h4C0);
    assign try_instr_a49 = bus_try && (bus_addr == 12'h4C4);
    assign try_instr_a50 = bus_try && (bus_addr == 12'h4C8);
    assign try_instr_a51 = bus_try && (bus_addr == 12'h4CC);
    assign try_instr_a52 = bus_try && (bus_addr == 12'h4D0);
    assign try_instr_a53 = bus_try && (bus_addr == 12'h4D4);
    assign try_instr_a54 = bus_try && (bus_addr == 12'h4D8);
    assign try_instr_a55 = bus_try && (bus_addr == 12'h4DC);
    assign try_instr_a56 = bus_try && (bus_addr == 12'h4E0);
    assign try_instr_a57 = bus_try && (bus_addr == 12'h4E4);
    assign try_instr_a58 = bus_try && (bus_addr == 12'h4E8);
    assign try_instr_a59 = bus_try && (bus_addr == 12'h4EC);
    assign try_instr_a60 = bus_try && (bus_addr == 12'h4F0);
    assign try_instr_a61 = bus_try && (bus_addr == 12'h4F4);
    assign try_instr_a62 = bus_try && (bus_addr == 12'h4F8);
    assign try_instr_a63 = bus_try && (bus_addr == 12'h4FC);
    assign try_instr_a64 = bus_try && (bus_addr == 12'h500);
    assign try_instr_a65 = bus_try && (bus_addr == 12'h504);
    assign try_instr_a66 = bus_try && (bus_addr == 12'h508);
    assign try_instr_a67 = bus_try && (bus_addr == 12'h50C);
    assign try_instr_a68 = bus_try && (bus_addr == 12'h510);
    assign try_instr_a69 = bus_try && (bus_addr == 12'h514);
    assign try_instr_a70 = bus_try && (bus_addr == 12'h518);
    assign try_instr_a71 = bus_try && (bus_addr == 12'h51C);
    assign try_instr_a72 = bus_try && (bus_addr == 12'h520);
    assign try_instr_a73 = bus_try && (bus_addr == 12'h524);
    assign try_instr_a74 = bus_try && (bus_addr == 12'h528);
    assign try_instr_a75 = bus_try && (bus_addr == 12'h52C);
    assign try_instr_a76 = bus_try && (bus_addr == 12'h530);
    assign try_instr_a77 = bus_try && (bus_addr == 12'h534);
    assign try_instr_a78 = bus_try && (bus_addr == 12'h538);
    assign try_instr_a79 = bus_try && (bus_addr == 12'h53C);
    assign try_instr_a80 = bus_try && (bus_addr == 12'h540);
    assign try_instr_a81 = bus_try && (bus_addr == 12'h544);
    assign try_instr_a82 = bus_try && (bus_addr == 12'h548);
    assign try_instr_a83 = bus_try && (bus_addr == 12'h54C);
    assign try_instr_a84 = bus_try && (bus_addr == 12'h550);
    assign try_instr_a85 = bus_try && (bus_addr == 12'h554);
    assign try_instr_a86 = bus_try && (bus_addr == 12'h558);
    assign try_instr_a87 = bus_try && (bus_addr == 12'h55C);
    assign try_instr_a88 = bus_try && (bus_addr == 12'h560);
    assign try_instr_a89 = bus_try && (bus_addr == 12'h564);
    assign try_instr_a90 = bus_try && (bus_addr == 12'h568);
    assign try_instr_a91 = bus_try && (bus_addr == 12'h56C);
    assign try_instr_a92 = bus_try && (bus_addr == 12'h570);
    assign try_instr_a93 = bus_try && (bus_addr == 12'h574);
    assign try_instr_a94 = bus_try && (bus_addr == 12'h578);
    assign try_instr_a95 = bus_try && (bus_addr == 12'h57C);
    assign try_instr_a96 = bus_try && (bus_addr == 12'h580);
    assign try_instr_a97 = bus_try && (bus_addr == 12'h584);
    assign try_instr_a98 = bus_try && (bus_addr == 12'h588);
    assign try_instr_a99 = bus_try && (bus_addr == 12'h58C);
    assign try_instr_a100 = bus_try && (bus_addr == 12'h590);
    assign try_instr_a101 = bus_try && (bus_addr == 12'h594);
    assign try_instr_a102 = bus_try && (bus_addr == 12'h598);
    assign try_instr_a103 = bus_try && (bus_addr == 12'h59C);
    assign try_instr_a104 = bus_try && (bus_addr == 12'h5A0);
    assign try_instr_a105 = bus_try && (bus_addr == 12'h5A4);
    assign try_instr_a106 = bus_try && (bus_addr == 12'h5A8);
    assign try_instr_a107 = bus_try && (bus_addr == 12'h5AC);
    assign try_instr_a108 = bus_try && (bus_addr == 12'h5B0);
    assign try_instr_a109 = bus_try && (bus_addr == 12'h5B4);
    assign try_instr_a110 = bus_try && (bus_addr == 12'h5B8);
    assign try_instr_a111 = bus_try && (bus_addr == 12'h5BC);
    assign try_instr_a112 = bus_try && (bus_addr == 12'h5C0);
    assign try_instr_a113 = bus_try && (bus_addr == 12'h5C4);
    assign try_instr_a114 = bus_try && (bus_addr == 12'h5C8);
    assign try_instr_a115 = bus_try && (bus_addr == 12'h5CC);
    assign try_instr_a116 = bus_try && (bus_addr == 12'h5D0);
    assign try_instr_a117 = bus_try && (bus_addr == 12'h5D4);
    assign try_instr_a118 = bus_try && (bus_addr == 12'h5D8);
    assign try_instr_a119 = bus_try && (bus_addr == 12'h5DC);
    assign try_instr_a120 = bus_try && (bus_addr == 12'h5E0);
    assign try_instr_a121 = bus_try && (bus_addr == 12'h5E4);
    assign try_instr_a122 = bus_try && (bus_addr == 12'h5E8);
    assign try_instr_a123 = bus_try && (bus_addr == 12'h5EC);
    assign try_instr_a124 = bus_try && (bus_addr == 12'h5F0);
    assign try_instr_a125 = bus_try && (bus_addr == 12'h5F4);
    assign try_instr_a126 = bus_try && (bus_addr == 12'h5F8);
    assign try_instr_a127 = bus_try && (bus_addr == 12'h5FC);
    assign try_instr_b0 = bus_try && (bus_addr == 12'h600);
    assign try_instr_b1 = bus_try && (bus_addr == 12'h604);
    assign try_instr_b2 = bus_try && (bus_addr == 12'h608);
    assign try_instr_b3 = bus_try && (bus_addr == 12'h60C);
    assign try_instr_b4 = bus_try && (bus_addr == 12'h610);
    assign try_instr_b5 = bus_try && (bus_addr == 12'h614);
    assign try_instr_b6 = bus_try && (bus_addr == 12'h618);
    assign try_instr_b7 = bus_try && (bus_addr == 12'h61C);
    assign try_instr_b8 = bus_try && (bus_addr == 12'h620);
    assign try_instr_b9 = bus_try && (bus_addr == 12'h624);
    assign try_instr_b10 = bus_try && (bus_addr == 12'h628);
    assign try_instr_b11 = bus_try && (bus_addr == 12'h62C);
    assign try_instr_b12 = bus_try && (bus_addr == 12'h630);
    assign try_instr_b13 = bus_try && (bus_addr == 12'h634);
    assign try_instr_b14 = bus_try && (bus_addr == 12'h638);
    assign try_instr_b15 = bus_try && (bus_addr == 12'h63C);
    assign try_instr_b16 = bus_try && (bus_addr == 12'h640);
    assign try_instr_b17 = bus_try && (bus_addr == 12'h644);
    assign try_instr_b18 = bus_try && (bus_addr == 12'h648);
    assign try_instr_b19 = bus_try && (bus_addr == 12'h64C);
    assign try_instr_b20 = bus_try && (bus_addr == 12'h650);
    assign try_instr_b21 = bus_try && (bus_addr == 12'h654);
    assign try_instr_b22 = bus_try && (bus_addr == 12'h658);
    assign try_instr_b23 = bus_try && (bus_addr == 12'h65C);
    assign try_instr_b24 = bus_try && (bus_addr == 12'h660);
    assign try_instr_b25 = bus_try && (bus_addr == 12'h664);
    assign try_instr_b26 = bus_try && (bus_addr == 12'h668);
    assign try_instr_b27 = bus_try && (bus_addr == 12'h66C);
    assign try_instr_b28 = bus_try && (bus_addr == 12'h670);
    assign try_instr_b29 = bus_try && (bus_addr == 12'h674);
    assign try_instr_b30 = bus_try && (bus_addr == 12'h678);
    assign try_instr_b31 = bus_try && (bus_addr == 12'h67C);
    assign try_instr_b32 = bus_try && (bus_addr == 12'h680);
    assign try_instr_b33 = bus_try && (bus_addr == 12'h684);
    assign try_instr_b34 = bus_try && (bus_addr == 12'h688);
    assign try_instr_b35 = bus_try && (bus_addr == 12'h68C);
    assign try_instr_b36 = bus_try && (bus_addr == 12'h690);
    assign try_instr_b37 = bus_try && (bus_addr == 12'h694);
    assign try_instr_b38 = bus_try && (bus_addr == 12'h698);
    assign try_instr_b39 = bus_try && (bus_addr == 12'h69C);
    assign try_instr_b40 = bus_try && (bus_addr == 12'h6A0);
    assign try_instr_b41 = bus_try && (bus_addr == 12'h6A4);
    assign try_instr_b42 = bus_try && (bus_addr == 12'h6A8);
    assign try_instr_b43 = bus_try && (bus_addr == 12'h6AC);
    assign try_instr_b44 = bus_try && (bus_addr == 12'h6B0);
    assign try_instr_b45 = bus_try && (bus_addr == 12'h6B4);
    assign try_instr_b46 = bus_try && (bus_addr == 12'h6B8);
    assign try_instr_b47 = bus_try && (bus_addr == 12'h6BC);
    assign try_instr_b48 = bus_try && (bus_addr == 12'h6C0);
    assign try_instr_b49 = bus_try && (bus_addr == 12'h6C4);
    assign try_instr_b50 = bus_try && (bus_addr == 12'h6C8);
    assign try_instr_b51 = bus_try && (bus_addr == 12'h6CC);
    assign try_instr_b52 = bus_try && (bus_addr == 12'h6D0);
    assign try_instr_b53 = bus_try && (bus_addr == 12'h6D4);
    assign try_instr_b54 = bus_try && (bus_addr == 12'h6D8);
    assign try_instr_b55 = bus_try && (bus_addr == 12'h6DC);
    assign try_instr_b56 = bus_try && (bus_addr == 12'h6E0);
    assign try_instr_b57 = bus_try && (bus_addr == 12'h6E4);
    assign try_instr_b58 = bus_try && (bus_addr == 12'h6E8);
    assign try_instr_b59 = bus_try && (bus_addr == 12'h6EC);
    assign try_instr_b60 = bus_try && (bus_addr == 12'h6F0);
    assign try_instr_b61 = bus_try && (bus_addr == 12'h6F4);
    assign try_instr_b62 = bus_try && (bus_addr == 12'h6F8);
    assign try_instr_b63 = bus_try && (bus_addr == 12'h6FC);
    assign try_instr_b64 = bus_try && (bus_addr == 12'h700);
    assign try_instr_b65 = bus_try && (bus_addr == 12'h704);
    assign try_instr_b66 = bus_try && (bus_addr == 12'h708);
    assign try_instr_b67 = bus_try && (bus_addr == 12'h70C);
    assign try_instr_b68 = bus_try && (bus_addr == 12'h710);
    assign try_instr_b69 = bus_try && (bus_addr == 12'h714);
    assign try_instr_b70 = bus_try && (bus_addr == 12'h718);
    assign try_instr_b71 = bus_try && (bus_addr == 12'h71C);
    assign try_instr_b72 = bus_try && (bus_addr == 12'h720);
    assign try_instr_b73 = bus_try && (bus_addr == 12'h724);
    assign try_instr_b74 = bus_try && (bus_addr == 12'h728);
    assign try_instr_b75 = bus_try && (bus_addr == 12'h72C);
    assign try_instr_b76 = bus_try && (bus_addr == 12'h730);
    assign try_instr_b77 = bus_try && (bus_addr == 12'h734);
    assign try_instr_b78 = bus_try && (bus_addr == 12'h738);
    assign try_instr_b79 = bus_try && (bus_addr == 12'h73C);
    assign try_instr_b80 = bus_try && (bus_addr == 12'h740);
    assign try_instr_b81 = bus_try && (bus_addr == 12'h744);
    assign try_instr_b82 = bus_try && (bus_addr == 12'h748);
    assign try_instr_b83 = bus_try && (bus_addr == 12'h74C);
    assign try_instr_b84 = bus_try && (bus_addr == 12'h750);
    assign try_instr_b85 = bus_try && (bus_addr == 12'h754);
    assign try_instr_b86 = bus_try && (bus_addr == 12'h758);
    assign try_instr_b87 = bus_try && (bus_addr == 12'h75C);
    assign try_instr_b88 = bus_try && (bus_addr == 12'h760);
    assign try_instr_b89 = bus_try && (bus_addr == 12'h764);
    assign try_instr_b90 = bus_try && (bus_addr == 12'h768);
    assign try_instr_b91 = bus_try && (bus_addr == 12'h76C);
    assign try_instr_b92 = bus_try && (bus_addr == 12'h770);
    assign try_instr_b93 = bus_try && (bus_addr == 12'h774);
    assign try_instr_b94 = bus_try && (bus_addr == 12'h778);
    assign try_instr_b95 = bus_try && (bus_addr == 12'h77C);
    assign try_instr_b96 = bus_try && (bus_addr == 12'h780);
    assign try_instr_b97 = bus_try && (bus_addr == 12'h784);
    assign try_instr_b98 = bus_try && (bus_addr == 12'h788);
    assign try_instr_b99 = bus_try && (bus_addr == 12'h78C);
    assign try_instr_b100 = bus_try && (bus_addr == 12'h790);
    assign try_instr_b101 = bus_try && (bus_addr == 12'h794);
    assign try_instr_b102 = bus_try && (bus_addr == 12'h798);
    assign try_instr_b103 = bus_try && (bus_addr == 12'h79C);
    assign try_instr_b104 = bus_try && (bus_addr == 12'h7A0);
    assign try_instr_b105 = bus_try && (bus_addr == 12'h7A4);
    assign try_instr_b106 = bus_try && (bus_addr == 12'h7A8);
    assign try_instr_b107 = bus_try && (bus_addr == 12'h7AC);
    assign try_instr_b108 = bus_try && (bus_addr == 12'h7B0);
    assign try_instr_b109 = bus_try && (bus_addr == 12'h7B4);
    assign try_instr_b110 = bus_try && (bus_addr == 12'h7B8);
    assign try_instr_b111 = bus_try && (bus_addr == 12'h7BC);
    assign try_instr_b112 = bus_try && (bus_addr == 12'h7C0);
    assign try_instr_b113 = bus_try && (bus_addr == 12'h7C4);
    assign try_instr_b114 = bus_try && (bus_addr == 12'h7C8);
    assign try_instr_b115 = bus_try && (bus_addr == 12'h7CC);
    assign try_instr_b116 = bus_try && (bus_addr == 12'h7D0);
    assign try_instr_b117 = bus_try && (bus_addr == 12'h7D4);
    assign try_instr_b118 = bus_try && (bus_addr == 12'h7D8);
    assign try_instr_b119 = bus_try && (bus_addr == 12'h7DC);
    assign try_instr_b120 = bus_try && (bus_addr == 12'h7E0);
    assign try_instr_b121 = bus_try && (bus_addr == 12'h7E4);
    assign try_instr_b122 = bus_try && (bus_addr == 12'h7E8);
    assign try_instr_b123 = bus_try && (bus_addr == 12'h7EC);
    assign try_instr_b124 = bus_try && (bus_addr == 12'h7F0);
    assign try_instr_b125 = bus_try && (bus_addr == 12'h7F4);
    assign try_instr_b126 = bus_try && (bus_addr == 12'h7F8);
    assign try_instr_b127 = bus_try && (bus_addr == 12'h7FC);

    // read enable per register with a read-from-FIFO field
    assign ren_fdebug = bus_rd && (bus_addr == 12'h008);
    assign ren_rxf0 = bus_rd && (bus_addr == 12'h020);
    assign ren_rxf1 = bus_rd && (bus_addr == 12'h024);
    assign ren_rxf2 = bus_rd && (bus_addr == 12'h028);
    assign ren_rxf3 = bus_rd && (bus_addr == 12'h02C);
    assign ren_sm0_ev_status = bus_rd && (bus_addr == 12'h114);
    assign ren_sm1_ev_status = bus_rd && (bus_addr == 12'h194);
    assign ren_sm2_ev_status = bus_rd && (bus_addr == 12'h214);
    assign ren_sm3_ev_status = bus_rd && (bus_addr == 12'h294);
    assign ren_sm0_sched_status = bus_rd && (bus_addr == 12'h140);
    assign ren_sm1_sched_status = bus_rd && (bus_addr == 12'h1C0);
    assign ren_sm2_sched_status = bus_rd && (bus_addr == 12'h240);
    assign ren_sm3_sched_status = bus_rd && (bus_addr == 12'h2C0);

    // Field flops: reset, hardware, bus writes
    // rw and wo fields, and the ro fields only hardware writes: reset, hardware tiers, writes from the bus, alias effects
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_ctrl_sm0_enable <= 1'b0;
            reg_ctrl_sm1_enable <= 1'b0;
            reg_ctrl_sm2_enable <= 1'b0;
            reg_ctrl_sm3_enable <= 1'b0;
            reg_dbg_halt_dbg_inhibit <= 2'h3;
            reg_inhibit_sw_inhibit <= 1'b0;
            reg_inhibit_cfg_illegal_en <= 1'b0;
            reg_inhibit_cfg_clk_lost_en <= 1'b1;
            reg_inhibit_cfg_ml_en <= 1'b0;
            reg_inhibit_cfg_missed_en <= 4'h0;
            reg_inhibit_cfg_missed_k <= 8'h00;
            reg_trip0_cfg_en <= 1'b0;
            reg_trip0_cfg_pol <= 1'b0;
            reg_trip0_cfg_async_en <= 1'b0;
            reg_trip0_cfg_filter_n <= 8'h00;
            reg_trip1_cfg_en <= 1'b0;
            reg_trip1_cfg_pol <= 1'b0;
            reg_trip1_cfg_async_en <= 1'b0;
            reg_trip1_cfg_filter_n <= 8'h00;
            reg_trip0_mask_mask <= 32'h00000000;
            reg_trip1_mask_mask <= 32'h00000000;
            reg_pair_pair <= 16'h0000;
            reg_deadtime0_dt0 <= 8'h00;
            reg_deadtime0_dt1 <= 8'h00;
            reg_deadtime0_dt2 <= 8'h00;
            reg_deadtime0_dt3 <= 8'h00;
            reg_deadtime1_dt4 <= 8'h00;
            reg_deadtime1_dt5 <= 8'h00;
            reg_deadtime1_dt6 <= 8'h00;
            reg_deadtime1_dt7 <= 8'h00;
            reg_deadtime2_dt8 <= 8'h00;
            reg_deadtime2_dt9 <= 8'h00;
            reg_deadtime2_dt10 <= 8'h00;
            reg_deadtime2_dt11 <= 8'h00;
            reg_deadtime3_dt12 <= 8'h00;
            reg_deadtime3_dt13 <= 8'h00;
            reg_deadtime3_dt14 <= 8'h00;
            reg_deadtime3_dt15 <= 8'h00;
            reg_sm0_io_cfg_side_base <= 3'h0;
            reg_sm0_io_cfg_side_count <= 3'h0;
            reg_sm0_io_cfg_in_right <= 1'b1;
            reg_sm0_io_cfg_out_right <= 1'b1;
            reg_sm0_io_cfg_out_base <= 3'h0;
            reg_sm0_io_cfg_in_base <= 3'h0;
            reg_sm1_io_cfg_side_base <= 3'h0;
            reg_sm1_io_cfg_side_count <= 3'h0;
            reg_sm1_io_cfg_in_right <= 1'b1;
            reg_sm1_io_cfg_out_right <= 1'b1;
            reg_sm1_io_cfg_out_base <= 3'h0;
            reg_sm1_io_cfg_in_base <= 3'h0;
            reg_sm2_io_cfg_side_base <= 3'h0;
            reg_sm2_io_cfg_side_count <= 3'h0;
            reg_sm2_io_cfg_in_right <= 1'b1;
            reg_sm2_io_cfg_out_right <= 1'b1;
            reg_sm2_io_cfg_out_base <= 3'h0;
            reg_sm2_io_cfg_in_base <= 3'h0;
            reg_sm3_io_cfg_side_base <= 3'h0;
            reg_sm3_io_cfg_side_count <= 3'h0;
            reg_sm3_io_cfg_in_right <= 1'b1;
            reg_sm3_io_cfg_out_right <= 1'b1;
            reg_sm3_io_cfg_out_base <= 3'h0;
            reg_sm3_io_cfg_in_base <= 3'h0;
            reg_ch0_cfg_direct <= 1'b0;
            reg_ch0_cfg_safe <= 2'h2;
            reg_ch1_cfg_direct <= 1'b0;
            reg_ch1_cfg_safe <= 2'h2;
            reg_ch2_cfg_direct <= 1'b0;
            reg_ch2_cfg_safe <= 2'h2;
            reg_ch3_cfg_direct <= 1'b0;
            reg_ch3_cfg_safe <= 2'h2;
            reg_ch4_cfg_direct <= 1'b0;
            reg_ch4_cfg_safe <= 2'h2;
            reg_ch5_cfg_direct <= 1'b0;
            reg_ch5_cfg_safe <= 2'h2;
            reg_ch6_cfg_direct <= 1'b0;
            reg_ch6_cfg_safe <= 2'h2;
            reg_ch7_cfg_direct <= 1'b0;
            reg_ch7_cfg_safe <= 2'h2;
            reg_ch8_cfg_direct <= 1'b0;
            reg_ch8_cfg_safe <= 2'h2;
            reg_ch9_cfg_direct <= 1'b0;
            reg_ch9_cfg_safe <= 2'h2;
            reg_ch10_cfg_direct <= 1'b0;
            reg_ch10_cfg_safe <= 2'h2;
            reg_ch11_cfg_direct <= 1'b0;
            reg_ch11_cfg_safe <= 2'h2;
            reg_ch12_cfg_direct <= 1'b0;
            reg_ch12_cfg_safe <= 2'h2;
            reg_ch13_cfg_direct <= 1'b0;
            reg_ch13_cfg_safe <= 2'h2;
            reg_ch14_cfg_direct <= 1'b0;
            reg_ch14_cfg_safe <= 2'h2;
            reg_ch15_cfg_direct <= 1'b0;
            reg_ch15_cfg_safe <= 2'h2;
            reg_ch16_cfg_direct <= 1'b0;
            reg_ch16_cfg_safe <= 2'h2;
            reg_ch17_cfg_direct <= 1'b0;
            reg_ch17_cfg_safe <= 2'h2;
            reg_ch18_cfg_direct <= 1'b0;
            reg_ch18_cfg_safe <= 2'h2;
            reg_ch19_cfg_direct <= 1'b0;
            reg_ch19_cfg_safe <= 2'h2;
            reg_ch20_cfg_direct <= 1'b0;
            reg_ch20_cfg_safe <= 2'h2;
            reg_ch21_cfg_direct <= 1'b0;
            reg_ch21_cfg_safe <= 2'h2;
            reg_ch22_cfg_direct <= 1'b0;
            reg_ch22_cfg_safe <= 2'h2;
            reg_ch23_cfg_direct <= 1'b0;
            reg_ch23_cfg_safe <= 2'h2;
            reg_ch24_cfg_direct <= 1'b0;
            reg_ch24_cfg_safe <= 2'h2;
            reg_ch25_cfg_direct <= 1'b0;
            reg_ch25_cfg_safe <= 2'h2;
            reg_ch26_cfg_direct <= 1'b0;
            reg_ch26_cfg_safe <= 2'h2;
            reg_ch27_cfg_direct <= 1'b0;
            reg_ch27_cfg_safe <= 2'h2;
            reg_ch28_cfg_direct <= 1'b0;
            reg_ch28_cfg_safe <= 2'h2;
            reg_ch29_cfg_direct <= 1'b0;
            reg_ch29_cfg_safe <= 2'h2;
            reg_ch30_cfg_direct <= 1'b0;
            reg_ch30_cfg_safe <= 2'h2;
            reg_ch31_cfg_direct <= 1'b0;
            reg_ch31_cfg_safe <= 2'h2;
            reg_irq0_inte_rxnempty <= 4'h0;
            reg_irq0_inte_txnfull <= 4'h0;
            reg_irq0_inte_flag <= 8'h00;
            reg_irq0_inte_illegal <= 4'h0;
            reg_irq0_inte_halted <= 4'h0;
            reg_irq0_inte_merged <= 4'h0;
            reg_irq0_inte_overrun <= 4'h0;
            reg_irq1_inte_rxnempty <= 4'h0;
            reg_irq1_inte_txnfull <= 4'h0;
            reg_irq1_inte_flag <= 8'h00;
            reg_irq1_inte_illegal <= 4'h0;
            reg_irq1_inte_halted <= 4'h0;
            reg_irq1_inte_merged <= 4'h0;
            reg_irq1_inte_overrun <= 4'h0;
            reg_irq0_inte2_tripped <= 2'h0;
            reg_irq0_inte2_missed_update <= 4'h0;
            reg_irq1_inte2_tripped <= 2'h0;
            reg_irq1_inte2_missed_update <= 4'h0;
            reg_irq0_intf_rxnempty <= 4'h0;
            reg_irq0_intf_txnfull <= 4'h0;
            reg_irq0_intf_flag <= 8'h00;
            reg_irq0_intf_illegal <= 4'h0;
            reg_irq0_intf_halted <= 4'h0;
            reg_irq0_intf_merged <= 4'h0;
            reg_irq0_intf_overrun <= 4'h0;
            reg_irq1_intf_rxnempty <= 4'h0;
            reg_irq1_intf_txnfull <= 4'h0;
            reg_irq1_intf_flag <= 8'h00;
            reg_irq1_intf_illegal <= 4'h0;
            reg_irq1_intf_halted <= 4'h0;
            reg_irq1_intf_merged <= 4'h0;
            reg_irq1_intf_overrun <= 4'h0;
            reg_irq0_intf2_tripped <= 2'h0;
            reg_irq0_intf2_missed_update <= 4'h0;
            reg_irq1_intf2_tripped <= 2'h0;
            reg_irq1_intf2_missed_update <= 4'h0;
            reg_sm0_prescale_div <= 8'h01;
            reg_sm1_prescale_div <= 8'h01;
            reg_sm2_prescale_div <= 8'h01;
            reg_sm3_prescale_div <= 8'h01;
            reg_sm0_ev_en_en <= 8'h00;
            reg_sm1_ev_en_en <= 8'h00;
            reg_sm2_ev_en_en <= 8'h00;
            reg_sm3_ev_en_en <= 8'h00;
            reg_sm0_ev_sel_sel0 <= 4'h0;
            reg_sm0_ev_sel_sel1 <= 4'h0;
            reg_sm0_ev_sel_sel2 <= 4'h0;
            reg_sm0_ev_sel_sel3 <= 4'h0;
            reg_sm0_ev_sel_sel4 <= 4'h0;
            reg_sm0_ev_sel_sel5 <= 4'h0;
            reg_sm0_ev_sel_sel6 <= 4'h0;
            reg_sm0_ev_sel_sel7 <= 4'h0;
            reg_sm1_ev_sel_sel0 <= 4'h0;
            reg_sm1_ev_sel_sel1 <= 4'h0;
            reg_sm1_ev_sel_sel2 <= 4'h0;
            reg_sm1_ev_sel_sel3 <= 4'h0;
            reg_sm1_ev_sel_sel4 <= 4'h0;
            reg_sm1_ev_sel_sel5 <= 4'h0;
            reg_sm1_ev_sel_sel6 <= 4'h0;
            reg_sm1_ev_sel_sel7 <= 4'h0;
            reg_sm2_ev_sel_sel0 <= 4'h0;
            reg_sm2_ev_sel_sel1 <= 4'h0;
            reg_sm2_ev_sel_sel2 <= 4'h0;
            reg_sm2_ev_sel_sel3 <= 4'h0;
            reg_sm2_ev_sel_sel4 <= 4'h0;
            reg_sm2_ev_sel_sel5 <= 4'h0;
            reg_sm2_ev_sel_sel6 <= 4'h0;
            reg_sm2_ev_sel_sel7 <= 4'h0;
            reg_sm3_ev_sel_sel0 <= 4'h0;
            reg_sm3_ev_sel_sel1 <= 4'h0;
            reg_sm3_ev_sel_sel2 <= 4'h0;
            reg_sm3_ev_sel_sel3 <= 4'h0;
            reg_sm3_ev_sel_sel4 <= 4'h0;
            reg_sm3_ev_sel_sel5 <= 4'h0;
            reg_sm3_ev_sel_sel6 <= 4'h0;
            reg_sm3_ev_sel_sel7 <= 4'h0;
            reg_sm0_capture_sel_source <= 5'h1F;
            reg_sm1_capture_sel_source <= 5'h1F;
            reg_sm2_capture_sel_source <= 5'h1F;
            reg_sm3_capture_sel_source <= 5'h1F;
        end else begin
            if (wen_ctrl) reg_ctrl_sm0_enable <= bus_wdata[0:0];
            if (wen_ctrl) reg_ctrl_sm1_enable <= bus_wdata[1:1];
            if (wen_ctrl) reg_ctrl_sm2_enable <= bus_wdata[2:2];
            if (wen_ctrl) reg_ctrl_sm3_enable <= bus_wdata[3:3];
            if (wen_dbg_halt) reg_dbg_halt_dbg_inhibit <= bus_wdata[1:0];
            if (wen_inhibit_sw) reg_inhibit_sw_inhibit <= bus_wdata[0:0];
            if (wen_inhibit_cfg) reg_inhibit_cfg_illegal_en <= bus_wdata[1:1];
            if (wen_inhibit_cfg) reg_inhibit_cfg_clk_lost_en <= bus_wdata[2:2];
            if (wen_inhibit_cfg) reg_inhibit_cfg_ml_en <= bus_wdata[3:3];
            if (wen_inhibit_cfg) reg_inhibit_cfg_missed_en <= bus_wdata[7:4];
            if (wen_inhibit_cfg) reg_inhibit_cfg_missed_k <= bus_wdata[15:8];
            if (wen_trip0_cfg) reg_trip0_cfg_en <= bus_wdata[0:0];
            if (wen_trip0_cfg) reg_trip0_cfg_pol <= bus_wdata[1:1];
            if (wen_trip0_cfg) reg_trip0_cfg_async_en <= bus_wdata[2:2];
            if (wen_trip0_cfg) reg_trip0_cfg_filter_n <= bus_wdata[15:8];
            if (wen_trip1_cfg) reg_trip1_cfg_en <= bus_wdata[0:0];
            if (wen_trip1_cfg) reg_trip1_cfg_pol <= bus_wdata[1:1];
            if (wen_trip1_cfg) reg_trip1_cfg_async_en <= bus_wdata[2:2];
            if (wen_trip1_cfg) reg_trip1_cfg_filter_n <= bus_wdata[15:8];
            if (wen_trip0_mask) reg_trip0_mask_mask <= bus_wdata[31:0];
            if (wen_trip1_mask) reg_trip1_mask_mask <= bus_wdata[31:0];
            if (wen_pair) reg_pair_pair <= bus_wdata[15:0];
            if (wen_deadtime0) reg_deadtime0_dt0 <= bus_wdata[7:0];
            if (wen_deadtime0) reg_deadtime0_dt1 <= bus_wdata[15:8];
            if (wen_deadtime0) reg_deadtime0_dt2 <= bus_wdata[23:16];
            if (wen_deadtime0) reg_deadtime0_dt3 <= bus_wdata[31:24];
            if (wen_deadtime1) reg_deadtime1_dt4 <= bus_wdata[7:0];
            if (wen_deadtime1) reg_deadtime1_dt5 <= bus_wdata[15:8];
            if (wen_deadtime1) reg_deadtime1_dt6 <= bus_wdata[23:16];
            if (wen_deadtime1) reg_deadtime1_dt7 <= bus_wdata[31:24];
            if (wen_deadtime2) reg_deadtime2_dt8 <= bus_wdata[7:0];
            if (wen_deadtime2) reg_deadtime2_dt9 <= bus_wdata[15:8];
            if (wen_deadtime2) reg_deadtime2_dt10 <= bus_wdata[23:16];
            if (wen_deadtime2) reg_deadtime2_dt11 <= bus_wdata[31:24];
            if (wen_deadtime3) reg_deadtime3_dt12 <= bus_wdata[7:0];
            if (wen_deadtime3) reg_deadtime3_dt13 <= bus_wdata[15:8];
            if (wen_deadtime3) reg_deadtime3_dt14 <= bus_wdata[23:16];
            if (wen_deadtime3) reg_deadtime3_dt15 <= bus_wdata[31:24];
            if (wen_sm0_io_cfg) reg_sm0_io_cfg_side_base <= bus_wdata[2:0];
            if (wen_sm0_io_cfg) reg_sm0_io_cfg_side_count <= bus_wdata[6:4];
            if (wen_sm0_io_cfg) reg_sm0_io_cfg_in_right <= bus_wdata[8:8];
            if (wen_sm0_io_cfg) reg_sm0_io_cfg_out_right <= bus_wdata[9:9];
            if (wen_sm0_io_cfg) reg_sm0_io_cfg_out_base <= bus_wdata[12:10];
            if (wen_sm0_io_cfg) reg_sm0_io_cfg_in_base <= bus_wdata[15:13];
            if (wen_sm1_io_cfg) reg_sm1_io_cfg_side_base <= bus_wdata[2:0];
            if (wen_sm1_io_cfg) reg_sm1_io_cfg_side_count <= bus_wdata[6:4];
            if (wen_sm1_io_cfg) reg_sm1_io_cfg_in_right <= bus_wdata[8:8];
            if (wen_sm1_io_cfg) reg_sm1_io_cfg_out_right <= bus_wdata[9:9];
            if (wen_sm1_io_cfg) reg_sm1_io_cfg_out_base <= bus_wdata[12:10];
            if (wen_sm1_io_cfg) reg_sm1_io_cfg_in_base <= bus_wdata[15:13];
            if (wen_sm2_io_cfg) reg_sm2_io_cfg_side_base <= bus_wdata[2:0];
            if (wen_sm2_io_cfg) reg_sm2_io_cfg_side_count <= bus_wdata[6:4];
            if (wen_sm2_io_cfg) reg_sm2_io_cfg_in_right <= bus_wdata[8:8];
            if (wen_sm2_io_cfg) reg_sm2_io_cfg_out_right <= bus_wdata[9:9];
            if (wen_sm2_io_cfg) reg_sm2_io_cfg_out_base <= bus_wdata[12:10];
            if (wen_sm2_io_cfg) reg_sm2_io_cfg_in_base <= bus_wdata[15:13];
            if (wen_sm3_io_cfg) reg_sm3_io_cfg_side_base <= bus_wdata[2:0];
            if (wen_sm3_io_cfg) reg_sm3_io_cfg_side_count <= bus_wdata[6:4];
            if (wen_sm3_io_cfg) reg_sm3_io_cfg_in_right <= bus_wdata[8:8];
            if (wen_sm3_io_cfg) reg_sm3_io_cfg_out_right <= bus_wdata[9:9];
            if (wen_sm3_io_cfg) reg_sm3_io_cfg_out_base <= bus_wdata[12:10];
            if (wen_sm3_io_cfg) reg_sm3_io_cfg_in_base <= bus_wdata[15:13];
            if (wen_ch0_cfg) reg_ch0_cfg_direct <= bus_wdata[0:0];
            if (wen_ch0_cfg) reg_ch0_cfg_safe <= bus_wdata[7:6];
            if (wen_ch1_cfg) reg_ch1_cfg_direct <= bus_wdata[0:0];
            if (wen_ch1_cfg) reg_ch1_cfg_safe <= bus_wdata[7:6];
            if (wen_ch2_cfg) reg_ch2_cfg_direct <= bus_wdata[0:0];
            if (wen_ch2_cfg) reg_ch2_cfg_safe <= bus_wdata[7:6];
            if (wen_ch3_cfg) reg_ch3_cfg_direct <= bus_wdata[0:0];
            if (wen_ch3_cfg) reg_ch3_cfg_safe <= bus_wdata[7:6];
            if (wen_ch4_cfg) reg_ch4_cfg_direct <= bus_wdata[0:0];
            if (wen_ch4_cfg) reg_ch4_cfg_safe <= bus_wdata[7:6];
            if (wen_ch5_cfg) reg_ch5_cfg_direct <= bus_wdata[0:0];
            if (wen_ch5_cfg) reg_ch5_cfg_safe <= bus_wdata[7:6];
            if (wen_ch6_cfg) reg_ch6_cfg_direct <= bus_wdata[0:0];
            if (wen_ch6_cfg) reg_ch6_cfg_safe <= bus_wdata[7:6];
            if (wen_ch7_cfg) reg_ch7_cfg_direct <= bus_wdata[0:0];
            if (wen_ch7_cfg) reg_ch7_cfg_safe <= bus_wdata[7:6];
            if (wen_ch8_cfg) reg_ch8_cfg_direct <= bus_wdata[0:0];
            if (wen_ch8_cfg) reg_ch8_cfg_safe <= bus_wdata[7:6];
            if (wen_ch9_cfg) reg_ch9_cfg_direct <= bus_wdata[0:0];
            if (wen_ch9_cfg) reg_ch9_cfg_safe <= bus_wdata[7:6];
            if (wen_ch10_cfg) reg_ch10_cfg_direct <= bus_wdata[0:0];
            if (wen_ch10_cfg) reg_ch10_cfg_safe <= bus_wdata[7:6];
            if (wen_ch11_cfg) reg_ch11_cfg_direct <= bus_wdata[0:0];
            if (wen_ch11_cfg) reg_ch11_cfg_safe <= bus_wdata[7:6];
            if (wen_ch12_cfg) reg_ch12_cfg_direct <= bus_wdata[0:0];
            if (wen_ch12_cfg) reg_ch12_cfg_safe <= bus_wdata[7:6];
            if (wen_ch13_cfg) reg_ch13_cfg_direct <= bus_wdata[0:0];
            if (wen_ch13_cfg) reg_ch13_cfg_safe <= bus_wdata[7:6];
            if (wen_ch14_cfg) reg_ch14_cfg_direct <= bus_wdata[0:0];
            if (wen_ch14_cfg) reg_ch14_cfg_safe <= bus_wdata[7:6];
            if (wen_ch15_cfg) reg_ch15_cfg_direct <= bus_wdata[0:0];
            if (wen_ch15_cfg) reg_ch15_cfg_safe <= bus_wdata[7:6];
            if (wen_ch16_cfg) reg_ch16_cfg_direct <= bus_wdata[0:0];
            if (wen_ch16_cfg) reg_ch16_cfg_safe <= bus_wdata[7:6];
            if (wen_ch17_cfg) reg_ch17_cfg_direct <= bus_wdata[0:0];
            if (wen_ch17_cfg) reg_ch17_cfg_safe <= bus_wdata[7:6];
            if (wen_ch18_cfg) reg_ch18_cfg_direct <= bus_wdata[0:0];
            if (wen_ch18_cfg) reg_ch18_cfg_safe <= bus_wdata[7:6];
            if (wen_ch19_cfg) reg_ch19_cfg_direct <= bus_wdata[0:0];
            if (wen_ch19_cfg) reg_ch19_cfg_safe <= bus_wdata[7:6];
            if (wen_ch20_cfg) reg_ch20_cfg_direct <= bus_wdata[0:0];
            if (wen_ch20_cfg) reg_ch20_cfg_safe <= bus_wdata[7:6];
            if (wen_ch21_cfg) reg_ch21_cfg_direct <= bus_wdata[0:0];
            if (wen_ch21_cfg) reg_ch21_cfg_safe <= bus_wdata[7:6];
            if (wen_ch22_cfg) reg_ch22_cfg_direct <= bus_wdata[0:0];
            if (wen_ch22_cfg) reg_ch22_cfg_safe <= bus_wdata[7:6];
            if (wen_ch23_cfg) reg_ch23_cfg_direct <= bus_wdata[0:0];
            if (wen_ch23_cfg) reg_ch23_cfg_safe <= bus_wdata[7:6];
            if (wen_ch24_cfg) reg_ch24_cfg_direct <= bus_wdata[0:0];
            if (wen_ch24_cfg) reg_ch24_cfg_safe <= bus_wdata[7:6];
            if (wen_ch25_cfg) reg_ch25_cfg_direct <= bus_wdata[0:0];
            if (wen_ch25_cfg) reg_ch25_cfg_safe <= bus_wdata[7:6];
            if (wen_ch26_cfg) reg_ch26_cfg_direct <= bus_wdata[0:0];
            if (wen_ch26_cfg) reg_ch26_cfg_safe <= bus_wdata[7:6];
            if (wen_ch27_cfg) reg_ch27_cfg_direct <= bus_wdata[0:0];
            if (wen_ch27_cfg) reg_ch27_cfg_safe <= bus_wdata[7:6];
            if (wen_ch28_cfg) reg_ch28_cfg_direct <= bus_wdata[0:0];
            if (wen_ch28_cfg) reg_ch28_cfg_safe <= bus_wdata[7:6];
            if (wen_ch29_cfg) reg_ch29_cfg_direct <= bus_wdata[0:0];
            if (wen_ch29_cfg) reg_ch29_cfg_safe <= bus_wdata[7:6];
            if (wen_ch30_cfg) reg_ch30_cfg_direct <= bus_wdata[0:0];
            if (wen_ch30_cfg) reg_ch30_cfg_safe <= bus_wdata[7:6];
            if (wen_ch31_cfg) reg_ch31_cfg_direct <= bus_wdata[0:0];
            if (wen_ch31_cfg) reg_ch31_cfg_safe <= bus_wdata[7:6];
            if (wen_irq0_inte) reg_irq0_inte_rxnempty <= bus_wdata[3:0];
            if (wen_irq0_inte) reg_irq0_inte_txnfull <= bus_wdata[7:4];
            if (wen_irq0_inte) reg_irq0_inte_flag <= bus_wdata[15:8];
            if (wen_irq0_inte) reg_irq0_inte_illegal <= bus_wdata[19:16];
            if (wen_irq0_inte) reg_irq0_inte_halted <= bus_wdata[23:20];
            if (wen_irq0_inte) reg_irq0_inte_merged <= bus_wdata[27:24];
            if (wen_irq0_inte) reg_irq0_inte_overrun <= bus_wdata[31:28];
            if (wen_irq1_inte) reg_irq1_inte_rxnempty <= bus_wdata[3:0];
            if (wen_irq1_inte) reg_irq1_inte_txnfull <= bus_wdata[7:4];
            if (wen_irq1_inte) reg_irq1_inte_flag <= bus_wdata[15:8];
            if (wen_irq1_inte) reg_irq1_inte_illegal <= bus_wdata[19:16];
            if (wen_irq1_inte) reg_irq1_inte_halted <= bus_wdata[23:20];
            if (wen_irq1_inte) reg_irq1_inte_merged <= bus_wdata[27:24];
            if (wen_irq1_inte) reg_irq1_inte_overrun <= bus_wdata[31:28];
            if (wen_irq0_inte2) reg_irq0_inte2_tripped <= bus_wdata[1:0];
            if (wen_irq0_inte2) reg_irq0_inte2_missed_update <= bus_wdata[7:4];
            if (wen_irq1_inte2) reg_irq1_inte2_tripped <= bus_wdata[1:0];
            if (wen_irq1_inte2) reg_irq1_inte2_missed_update <= bus_wdata[7:4];
            if (wen_irq0_intf) reg_irq0_intf_rxnempty <= bus_wdata[3:0];
            if (wen_irq0_intf) reg_irq0_intf_txnfull <= bus_wdata[7:4];
            if (wen_irq0_intf) reg_irq0_intf_flag <= bus_wdata[15:8];
            if (wen_irq0_intf) reg_irq0_intf_illegal <= bus_wdata[19:16];
            if (wen_irq0_intf) reg_irq0_intf_halted <= bus_wdata[23:20];
            if (wen_irq0_intf) reg_irq0_intf_merged <= bus_wdata[27:24];
            if (wen_irq0_intf) reg_irq0_intf_overrun <= bus_wdata[31:28];
            if (wen_irq1_intf) reg_irq1_intf_rxnempty <= bus_wdata[3:0];
            if (wen_irq1_intf) reg_irq1_intf_txnfull <= bus_wdata[7:4];
            if (wen_irq1_intf) reg_irq1_intf_flag <= bus_wdata[15:8];
            if (wen_irq1_intf) reg_irq1_intf_illegal <= bus_wdata[19:16];
            if (wen_irq1_intf) reg_irq1_intf_halted <= bus_wdata[23:20];
            if (wen_irq1_intf) reg_irq1_intf_merged <= bus_wdata[27:24];
            if (wen_irq1_intf) reg_irq1_intf_overrun <= bus_wdata[31:28];
            if (wen_irq0_intf2) reg_irq0_intf2_tripped <= bus_wdata[1:0];
            if (wen_irq0_intf2) reg_irq0_intf2_missed_update <= bus_wdata[7:4];
            if (wen_irq1_intf2) reg_irq1_intf2_tripped <= bus_wdata[1:0];
            if (wen_irq1_intf2) reg_irq1_intf2_missed_update <= bus_wdata[7:4];
            if (wen_sm0_prescale) reg_sm0_prescale_div <= bus_wdata[7:0];
            if (wen_sm1_prescale) reg_sm1_prescale_div <= bus_wdata[7:0];
            if (wen_sm2_prescale) reg_sm2_prescale_div <= bus_wdata[7:0];
            if (wen_sm3_prescale) reg_sm3_prescale_div <= bus_wdata[7:0];
            if (wen_sm0_ev_en) reg_sm0_ev_en_en <= bus_wdata[7:0];
            if (wen_sm1_ev_en) reg_sm1_ev_en_en <= bus_wdata[7:0];
            if (wen_sm2_ev_en) reg_sm2_ev_en_en <= bus_wdata[7:0];
            if (wen_sm3_ev_en) reg_sm3_ev_en_en <= bus_wdata[7:0];
            if (wen_sm0_ev_sel) reg_sm0_ev_sel_sel0 <= bus_wdata[3:0];
            if (wen_sm0_ev_sel) reg_sm0_ev_sel_sel1 <= bus_wdata[7:4];
            if (wen_sm0_ev_sel) reg_sm0_ev_sel_sel2 <= bus_wdata[11:8];
            if (wen_sm0_ev_sel) reg_sm0_ev_sel_sel3 <= bus_wdata[15:12];
            if (wen_sm0_ev_sel) reg_sm0_ev_sel_sel4 <= bus_wdata[19:16];
            if (wen_sm0_ev_sel) reg_sm0_ev_sel_sel5 <= bus_wdata[23:20];
            if (wen_sm0_ev_sel) reg_sm0_ev_sel_sel6 <= bus_wdata[27:24];
            if (wen_sm0_ev_sel) reg_sm0_ev_sel_sel7 <= bus_wdata[31:28];
            if (wen_sm1_ev_sel) reg_sm1_ev_sel_sel0 <= bus_wdata[3:0];
            if (wen_sm1_ev_sel) reg_sm1_ev_sel_sel1 <= bus_wdata[7:4];
            if (wen_sm1_ev_sel) reg_sm1_ev_sel_sel2 <= bus_wdata[11:8];
            if (wen_sm1_ev_sel) reg_sm1_ev_sel_sel3 <= bus_wdata[15:12];
            if (wen_sm1_ev_sel) reg_sm1_ev_sel_sel4 <= bus_wdata[19:16];
            if (wen_sm1_ev_sel) reg_sm1_ev_sel_sel5 <= bus_wdata[23:20];
            if (wen_sm1_ev_sel) reg_sm1_ev_sel_sel6 <= bus_wdata[27:24];
            if (wen_sm1_ev_sel) reg_sm1_ev_sel_sel7 <= bus_wdata[31:28];
            if (wen_sm2_ev_sel) reg_sm2_ev_sel_sel0 <= bus_wdata[3:0];
            if (wen_sm2_ev_sel) reg_sm2_ev_sel_sel1 <= bus_wdata[7:4];
            if (wen_sm2_ev_sel) reg_sm2_ev_sel_sel2 <= bus_wdata[11:8];
            if (wen_sm2_ev_sel) reg_sm2_ev_sel_sel3 <= bus_wdata[15:12];
            if (wen_sm2_ev_sel) reg_sm2_ev_sel_sel4 <= bus_wdata[19:16];
            if (wen_sm2_ev_sel) reg_sm2_ev_sel_sel5 <= bus_wdata[23:20];
            if (wen_sm2_ev_sel) reg_sm2_ev_sel_sel6 <= bus_wdata[27:24];
            if (wen_sm2_ev_sel) reg_sm2_ev_sel_sel7 <= bus_wdata[31:28];
            if (wen_sm3_ev_sel) reg_sm3_ev_sel_sel0 <= bus_wdata[3:0];
            if (wen_sm3_ev_sel) reg_sm3_ev_sel_sel1 <= bus_wdata[7:4];
            if (wen_sm3_ev_sel) reg_sm3_ev_sel_sel2 <= bus_wdata[11:8];
            if (wen_sm3_ev_sel) reg_sm3_ev_sel_sel3 <= bus_wdata[15:12];
            if (wen_sm3_ev_sel) reg_sm3_ev_sel_sel4 <= bus_wdata[19:16];
            if (wen_sm3_ev_sel) reg_sm3_ev_sel_sel5 <= bus_wdata[23:20];
            if (wen_sm3_ev_sel) reg_sm3_ev_sel_sel6 <= bus_wdata[27:24];
            if (wen_sm3_ev_sel) reg_sm3_ev_sel_sel7 <= bus_wdata[31:28];
            if (wen_sm0_capture_sel) reg_sm0_capture_sel_source <= bus_wdata[4:0];
            if (wen_sm1_capture_sel) reg_sm1_capture_sel_source <= bus_wdata[4:0];
            if (wen_sm2_capture_sel) reg_sm2_capture_sel_source <= bus_wdata[4:0];
            if (wen_sm3_capture_sel) reg_sm3_capture_sel_source <= bus_wdata[4:0];
            if (ctrl_sm0_enable_stop) reg_ctrl_sm0_enable <= 1'b0;
            if (ctrl_sm1_enable_stop) reg_ctrl_sm1_enable <= 1'b0;
            if (ctrl_sm2_enable_stop) reg_ctrl_sm2_enable <= 1'b0;
            if (ctrl_sm3_enable_stop) reg_ctrl_sm3_enable <= 1'b0;
        end
    end

    // w1c fields: set by hardware, cleared by writing 1
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_fdebug_rxunder <= 4'h0;
            reg_fdebug_txover <= 4'h0;
            reg_fdebug_halted <= 4'h0;
            reg_fdebug_illegal <= 4'h0;
            reg_irq_flags <= 8'h00;
            reg_trip_status_rearm_refused <= 1'b0;
        end else begin
            reg_fdebug_rxunder <= (reg_fdebug_rxunder & ~(wen_fdebug ? bus_wdata[11:8] : 4'h0)) | fdebug_rxunder_set;
            reg_fdebug_txover <= (reg_fdebug_txover & ~(wen_fdebug ? bus_wdata[19:16] : 4'h0)) | fdebug_txover_set;
            reg_fdebug_halted <= (reg_fdebug_halted & ~(wen_fdebug ? bus_wdata[23:20] : 4'h0)) | fdebug_halted_set;
            reg_fdebug_illegal <= (reg_fdebug_illegal & ~(wen_fdebug ? bus_wdata[31:28] : 4'h0)) | fdebug_illegal_set;
            reg_irq_flags <= (reg_irq_flags & ~(wen_irq ? bus_wdata[7:0] : 8'h0) & ~irq_flags_sm0_clr & ~irq_flags_sm1_clr & ~irq_flags_sm2_clr & ~irq_flags_sm3_clr) | irq_flags_frc | irq_flags_sm0_set | irq_flags_sm1_set | irq_flags_sm2_set | irq_flags_sm3_set;
            reg_trip_status_rearm_refused <= (reg_trip_status_rearm_refused & ~(wen_trip_status ? bus_wdata[16:16] : 1'h0)) | trip_status_rearm_refused_set;
        end
    end

    // Fields connected to their flops, the write data and the module ports
    assign ctrl_sm0_enable = reg_ctrl_sm0_enable;
    assign ctrl_sm1_enable = reg_ctrl_sm1_enable;
    assign ctrl_sm2_enable = reg_ctrl_sm2_enable;
    assign ctrl_sm3_enable = reg_ctrl_sm3_enable;
    assign fdebug_rxunder = reg_fdebug_rxunder;
    assign fdebug_txover = reg_fdebug_txover;
    assign fdebug_halted = reg_fdebug_halted;
    assign fdebug_illegal = reg_fdebug_illegal;
    assign irq_flags = reg_irq_flags;
    assign dbg_halt_dbg_inhibit = reg_dbg_halt_dbg_inhibit;
    assign inhibit_sw_inhibit = reg_inhibit_sw_inhibit;
    assign inhibit_cfg_illegal_en = reg_inhibit_cfg_illegal_en;
    assign inhibit_cfg_clk_lost_en = reg_inhibit_cfg_clk_lost_en;
    assign inhibit_cfg_ml_en = reg_inhibit_cfg_ml_en;
    assign inhibit_cfg_missed_en = reg_inhibit_cfg_missed_en;
    assign inhibit_cfg_missed_k = reg_inhibit_cfg_missed_k;
    assign trip0_cfg_en = reg_trip0_cfg_en;
    assign trip0_cfg_pol = reg_trip0_cfg_pol;
    assign trip0_cfg_async_en = reg_trip0_cfg_async_en;
    assign trip0_cfg_filter_n = reg_trip0_cfg_filter_n;
    assign trip1_cfg_en = reg_trip1_cfg_en;
    assign trip1_cfg_pol = reg_trip1_cfg_pol;
    assign trip1_cfg_async_en = reg_trip1_cfg_async_en;
    assign trip1_cfg_filter_n = reg_trip1_cfg_filter_n;
    assign trip_status_rearm_refused = reg_trip_status_rearm_refused;
    assign trip0_mask_mask = reg_trip0_mask_mask;
    assign trip1_mask_mask = reg_trip1_mask_mask;
    assign pair_pair = reg_pair_pair;
    assign deadtime0_dt0 = reg_deadtime0_dt0;
    assign deadtime0_dt1 = reg_deadtime0_dt1;
    assign deadtime0_dt2 = reg_deadtime0_dt2;
    assign deadtime0_dt3 = reg_deadtime0_dt3;
    assign deadtime1_dt4 = reg_deadtime1_dt4;
    assign deadtime1_dt5 = reg_deadtime1_dt5;
    assign deadtime1_dt6 = reg_deadtime1_dt6;
    assign deadtime1_dt7 = reg_deadtime1_dt7;
    assign deadtime2_dt8 = reg_deadtime2_dt8;
    assign deadtime2_dt9 = reg_deadtime2_dt9;
    assign deadtime2_dt10 = reg_deadtime2_dt10;
    assign deadtime2_dt11 = reg_deadtime2_dt11;
    assign deadtime3_dt12 = reg_deadtime3_dt12;
    assign deadtime3_dt13 = reg_deadtime3_dt13;
    assign deadtime3_dt14 = reg_deadtime3_dt14;
    assign deadtime3_dt15 = reg_deadtime3_dt15;
    assign sm0_io_cfg_side_base = reg_sm0_io_cfg_side_base;
    assign sm0_io_cfg_side_count = reg_sm0_io_cfg_side_count;
    assign sm0_io_cfg_in_right = reg_sm0_io_cfg_in_right;
    assign sm0_io_cfg_out_right = reg_sm0_io_cfg_out_right;
    assign sm0_io_cfg_out_base = reg_sm0_io_cfg_out_base;
    assign sm0_io_cfg_in_base = reg_sm0_io_cfg_in_base;
    assign sm1_io_cfg_side_base = reg_sm1_io_cfg_side_base;
    assign sm1_io_cfg_side_count = reg_sm1_io_cfg_side_count;
    assign sm1_io_cfg_in_right = reg_sm1_io_cfg_in_right;
    assign sm1_io_cfg_out_right = reg_sm1_io_cfg_out_right;
    assign sm1_io_cfg_out_base = reg_sm1_io_cfg_out_base;
    assign sm1_io_cfg_in_base = reg_sm1_io_cfg_in_base;
    assign sm2_io_cfg_side_base = reg_sm2_io_cfg_side_base;
    assign sm2_io_cfg_side_count = reg_sm2_io_cfg_side_count;
    assign sm2_io_cfg_in_right = reg_sm2_io_cfg_in_right;
    assign sm2_io_cfg_out_right = reg_sm2_io_cfg_out_right;
    assign sm2_io_cfg_out_base = reg_sm2_io_cfg_out_base;
    assign sm2_io_cfg_in_base = reg_sm2_io_cfg_in_base;
    assign sm3_io_cfg_side_base = reg_sm3_io_cfg_side_base;
    assign sm3_io_cfg_side_count = reg_sm3_io_cfg_side_count;
    assign sm3_io_cfg_in_right = reg_sm3_io_cfg_in_right;
    assign sm3_io_cfg_out_right = reg_sm3_io_cfg_out_right;
    assign sm3_io_cfg_out_base = reg_sm3_io_cfg_out_base;
    assign sm3_io_cfg_in_base = reg_sm3_io_cfg_in_base;
    assign ch0_cfg_direct = reg_ch0_cfg_direct;
    assign ch0_cfg_safe = reg_ch0_cfg_safe;
    assign ch1_cfg_direct = reg_ch1_cfg_direct;
    assign ch1_cfg_safe = reg_ch1_cfg_safe;
    assign ch2_cfg_direct = reg_ch2_cfg_direct;
    assign ch2_cfg_safe = reg_ch2_cfg_safe;
    assign ch3_cfg_direct = reg_ch3_cfg_direct;
    assign ch3_cfg_safe = reg_ch3_cfg_safe;
    assign ch4_cfg_direct = reg_ch4_cfg_direct;
    assign ch4_cfg_safe = reg_ch4_cfg_safe;
    assign ch5_cfg_direct = reg_ch5_cfg_direct;
    assign ch5_cfg_safe = reg_ch5_cfg_safe;
    assign ch6_cfg_direct = reg_ch6_cfg_direct;
    assign ch6_cfg_safe = reg_ch6_cfg_safe;
    assign ch7_cfg_direct = reg_ch7_cfg_direct;
    assign ch7_cfg_safe = reg_ch7_cfg_safe;
    assign ch8_cfg_direct = reg_ch8_cfg_direct;
    assign ch8_cfg_safe = reg_ch8_cfg_safe;
    assign ch9_cfg_direct = reg_ch9_cfg_direct;
    assign ch9_cfg_safe = reg_ch9_cfg_safe;
    assign ch10_cfg_direct = reg_ch10_cfg_direct;
    assign ch10_cfg_safe = reg_ch10_cfg_safe;
    assign ch11_cfg_direct = reg_ch11_cfg_direct;
    assign ch11_cfg_safe = reg_ch11_cfg_safe;
    assign ch12_cfg_direct = reg_ch12_cfg_direct;
    assign ch12_cfg_safe = reg_ch12_cfg_safe;
    assign ch13_cfg_direct = reg_ch13_cfg_direct;
    assign ch13_cfg_safe = reg_ch13_cfg_safe;
    assign ch14_cfg_direct = reg_ch14_cfg_direct;
    assign ch14_cfg_safe = reg_ch14_cfg_safe;
    assign ch15_cfg_direct = reg_ch15_cfg_direct;
    assign ch15_cfg_safe = reg_ch15_cfg_safe;
    assign ch16_cfg_direct = reg_ch16_cfg_direct;
    assign ch16_cfg_safe = reg_ch16_cfg_safe;
    assign ch17_cfg_direct = reg_ch17_cfg_direct;
    assign ch17_cfg_safe = reg_ch17_cfg_safe;
    assign ch18_cfg_direct = reg_ch18_cfg_direct;
    assign ch18_cfg_safe = reg_ch18_cfg_safe;
    assign ch19_cfg_direct = reg_ch19_cfg_direct;
    assign ch19_cfg_safe = reg_ch19_cfg_safe;
    assign ch20_cfg_direct = reg_ch20_cfg_direct;
    assign ch20_cfg_safe = reg_ch20_cfg_safe;
    assign ch21_cfg_direct = reg_ch21_cfg_direct;
    assign ch21_cfg_safe = reg_ch21_cfg_safe;
    assign ch22_cfg_direct = reg_ch22_cfg_direct;
    assign ch22_cfg_safe = reg_ch22_cfg_safe;
    assign ch23_cfg_direct = reg_ch23_cfg_direct;
    assign ch23_cfg_safe = reg_ch23_cfg_safe;
    assign ch24_cfg_direct = reg_ch24_cfg_direct;
    assign ch24_cfg_safe = reg_ch24_cfg_safe;
    assign ch25_cfg_direct = reg_ch25_cfg_direct;
    assign ch25_cfg_safe = reg_ch25_cfg_safe;
    assign ch26_cfg_direct = reg_ch26_cfg_direct;
    assign ch26_cfg_safe = reg_ch26_cfg_safe;
    assign ch27_cfg_direct = reg_ch27_cfg_direct;
    assign ch27_cfg_safe = reg_ch27_cfg_safe;
    assign ch28_cfg_direct = reg_ch28_cfg_direct;
    assign ch28_cfg_safe = reg_ch28_cfg_safe;
    assign ch29_cfg_direct = reg_ch29_cfg_direct;
    assign ch29_cfg_safe = reg_ch29_cfg_safe;
    assign ch30_cfg_direct = reg_ch30_cfg_direct;
    assign ch30_cfg_safe = reg_ch30_cfg_safe;
    assign ch31_cfg_direct = reg_ch31_cfg_direct;
    assign ch31_cfg_safe = reg_ch31_cfg_safe;
    assign irq_inte_rxnempty[0*4 +: 4] = reg_irq0_inte_rxnempty;
    assign irq_inte_txnfull[0*4 +: 4] = reg_irq0_inte_txnfull;
    assign irq_inte_flag[0*8 +: 8] = reg_irq0_inte_flag;
    assign irq_inte_illegal[0*4 +: 4] = reg_irq0_inte_illegal;
    assign irq_inte_halted[0*4 +: 4] = reg_irq0_inte_halted;
    assign irq_inte_merged[0*4 +: 4] = reg_irq0_inte_merged;
    assign irq_inte_overrun[0*4 +: 4] = reg_irq0_inte_overrun;
    assign irq_inte_rxnempty[1*4 +: 4] = reg_irq1_inte_rxnempty;
    assign irq_inte_txnfull[1*4 +: 4] = reg_irq1_inte_txnfull;
    assign irq_inte_flag[1*8 +: 8] = reg_irq1_inte_flag;
    assign irq_inte_illegal[1*4 +: 4] = reg_irq1_inte_illegal;
    assign irq_inte_halted[1*4 +: 4] = reg_irq1_inte_halted;
    assign irq_inte_merged[1*4 +: 4] = reg_irq1_inte_merged;
    assign irq_inte_overrun[1*4 +: 4] = reg_irq1_inte_overrun;
    assign irq_inte2_tripped[0*2 +: 2] = reg_irq0_inte2_tripped;
    assign irq_inte2_missed_update[0*4 +: 4] = reg_irq0_inte2_missed_update;
    assign irq_inte2_tripped[1*2 +: 2] = reg_irq1_inte2_tripped;
    assign irq_inte2_missed_update[1*4 +: 4] = reg_irq1_inte2_missed_update;
    assign irq_intf_rxnempty[0*4 +: 4] = reg_irq0_intf_rxnempty;
    assign irq_intf_txnfull[0*4 +: 4] = reg_irq0_intf_txnfull;
    assign irq_intf_flag[0*8 +: 8] = reg_irq0_intf_flag;
    assign irq_intf_illegal[0*4 +: 4] = reg_irq0_intf_illegal;
    assign irq_intf_halted[0*4 +: 4] = reg_irq0_intf_halted;
    assign irq_intf_merged[0*4 +: 4] = reg_irq0_intf_merged;
    assign irq_intf_overrun[0*4 +: 4] = reg_irq0_intf_overrun;
    assign irq_intf_rxnempty[1*4 +: 4] = reg_irq1_intf_rxnempty;
    assign irq_intf_txnfull[1*4 +: 4] = reg_irq1_intf_txnfull;
    assign irq_intf_flag[1*8 +: 8] = reg_irq1_intf_flag;
    assign irq_intf_illegal[1*4 +: 4] = reg_irq1_intf_illegal;
    assign irq_intf_halted[1*4 +: 4] = reg_irq1_intf_halted;
    assign irq_intf_merged[1*4 +: 4] = reg_irq1_intf_merged;
    assign irq_intf_overrun[1*4 +: 4] = reg_irq1_intf_overrun;
    assign irq_intf2_tripped[0*2 +: 2] = reg_irq0_intf2_tripped;
    assign irq_intf2_missed_update[0*4 +: 4] = reg_irq0_intf2_missed_update;
    assign irq_intf2_tripped[1*2 +: 2] = reg_irq1_intf2_tripped;
    assign irq_intf2_missed_update[1*4 +: 4] = reg_irq1_intf2_missed_update;
    assign sm_prescale_div[0*8 +: 8] = reg_sm0_prescale_div;
    assign sm_prescale_div[1*8 +: 8] = reg_sm1_prescale_div;
    assign sm_prescale_div[2*8 +: 8] = reg_sm2_prescale_div;
    assign sm_prescale_div[3*8 +: 8] = reg_sm3_prescale_div;
    assign sm_ev_en_en[0*8 +: 8] = reg_sm0_ev_en_en;
    assign sm_ev_en_en[1*8 +: 8] = reg_sm1_ev_en_en;
    assign sm_ev_en_en[2*8 +: 8] = reg_sm2_ev_en_en;
    assign sm_ev_en_en[3*8 +: 8] = reg_sm3_ev_en_en;
    assign sm_ev_sel_sel0[0*4 +: 4] = reg_sm0_ev_sel_sel0;
    assign sm_ev_sel_sel1[0*4 +: 4] = reg_sm0_ev_sel_sel1;
    assign sm_ev_sel_sel2[0*4 +: 4] = reg_sm0_ev_sel_sel2;
    assign sm_ev_sel_sel3[0*4 +: 4] = reg_sm0_ev_sel_sel3;
    assign sm_ev_sel_sel4[0*4 +: 4] = reg_sm0_ev_sel_sel4;
    assign sm_ev_sel_sel5[0*4 +: 4] = reg_sm0_ev_sel_sel5;
    assign sm_ev_sel_sel6[0*4 +: 4] = reg_sm0_ev_sel_sel6;
    assign sm_ev_sel_sel7[0*4 +: 4] = reg_sm0_ev_sel_sel7;
    assign sm_ev_sel_sel0[1*4 +: 4] = reg_sm1_ev_sel_sel0;
    assign sm_ev_sel_sel1[1*4 +: 4] = reg_sm1_ev_sel_sel1;
    assign sm_ev_sel_sel2[1*4 +: 4] = reg_sm1_ev_sel_sel2;
    assign sm_ev_sel_sel3[1*4 +: 4] = reg_sm1_ev_sel_sel3;
    assign sm_ev_sel_sel4[1*4 +: 4] = reg_sm1_ev_sel_sel4;
    assign sm_ev_sel_sel5[1*4 +: 4] = reg_sm1_ev_sel_sel5;
    assign sm_ev_sel_sel6[1*4 +: 4] = reg_sm1_ev_sel_sel6;
    assign sm_ev_sel_sel7[1*4 +: 4] = reg_sm1_ev_sel_sel7;
    assign sm_ev_sel_sel0[2*4 +: 4] = reg_sm2_ev_sel_sel0;
    assign sm_ev_sel_sel1[2*4 +: 4] = reg_sm2_ev_sel_sel1;
    assign sm_ev_sel_sel2[2*4 +: 4] = reg_sm2_ev_sel_sel2;
    assign sm_ev_sel_sel3[2*4 +: 4] = reg_sm2_ev_sel_sel3;
    assign sm_ev_sel_sel4[2*4 +: 4] = reg_sm2_ev_sel_sel4;
    assign sm_ev_sel_sel5[2*4 +: 4] = reg_sm2_ev_sel_sel5;
    assign sm_ev_sel_sel6[2*4 +: 4] = reg_sm2_ev_sel_sel6;
    assign sm_ev_sel_sel7[2*4 +: 4] = reg_sm2_ev_sel_sel7;
    assign sm_ev_sel_sel0[3*4 +: 4] = reg_sm3_ev_sel_sel0;
    assign sm_ev_sel_sel1[3*4 +: 4] = reg_sm3_ev_sel_sel1;
    assign sm_ev_sel_sel2[3*4 +: 4] = reg_sm3_ev_sel_sel2;
    assign sm_ev_sel_sel3[3*4 +: 4] = reg_sm3_ev_sel_sel3;
    assign sm_ev_sel_sel4[3*4 +: 4] = reg_sm3_ev_sel_sel4;
    assign sm_ev_sel_sel5[3*4 +: 4] = reg_sm3_ev_sel_sel5;
    assign sm_ev_sel_sel6[3*4 +: 4] = reg_sm3_ev_sel_sel6;
    assign sm_ev_sel_sel7[3*4 +: 4] = reg_sm3_ev_sel_sel7;
    assign sm_capture_sel_source[0*5 +: 5] = reg_sm0_capture_sel_source;
    assign sm_capture_sel_source[1*5 +: 5] = reg_sm1_capture_sel_source;
    assign sm_capture_sel_source[2*5 +: 5] = reg_sm2_capture_sel_source;
    assign sm_capture_sel_source[3*5 +: 5] = reg_sm3_capture_sel_source;

    assign ctrl_sm_restart = bus_wdata[7:4];
    assign ctrl_clkdiv_restart = bus_wdata[11:8];
    assign ctrl_arm = bus_wdata[12:12];
    assign ctrl_fifo_clear = bus_wdata[19:16];
    assign fdebug_merged = bus_wdata[7:4];
    assign txf0_value = bus_wdata[31:0];
    assign txf1_value = bus_wdata[31:0];
    assign txf2_value = bus_wdata[31:0];
    assign txf3_value = bus_wdata[31:0];
    assign irq_force_flags = bus_wdata[7:0];
    assign trip_rearm_rearm = bus_wdata[1:0];
    assign instr_a0_instr = bus_wdata[31:0];
    assign instr_a1_instr = bus_wdata[31:0];
    assign instr_a2_instr = bus_wdata[31:0];
    assign instr_a3_instr = bus_wdata[31:0];
    assign instr_a4_instr = bus_wdata[31:0];
    assign instr_a5_instr = bus_wdata[31:0];
    assign instr_a6_instr = bus_wdata[31:0];
    assign instr_a7_instr = bus_wdata[31:0];
    assign instr_a8_instr = bus_wdata[31:0];
    assign instr_a9_instr = bus_wdata[31:0];
    assign instr_a10_instr = bus_wdata[31:0];
    assign instr_a11_instr = bus_wdata[31:0];
    assign instr_a12_instr = bus_wdata[31:0];
    assign instr_a13_instr = bus_wdata[31:0];
    assign instr_a14_instr = bus_wdata[31:0];
    assign instr_a15_instr = bus_wdata[31:0];
    assign instr_a16_instr = bus_wdata[31:0];
    assign instr_a17_instr = bus_wdata[31:0];
    assign instr_a18_instr = bus_wdata[31:0];
    assign instr_a19_instr = bus_wdata[31:0];
    assign instr_a20_instr = bus_wdata[31:0];
    assign instr_a21_instr = bus_wdata[31:0];
    assign instr_a22_instr = bus_wdata[31:0];
    assign instr_a23_instr = bus_wdata[31:0];
    assign instr_a24_instr = bus_wdata[31:0];
    assign instr_a25_instr = bus_wdata[31:0];
    assign instr_a26_instr = bus_wdata[31:0];
    assign instr_a27_instr = bus_wdata[31:0];
    assign instr_a28_instr = bus_wdata[31:0];
    assign instr_a29_instr = bus_wdata[31:0];
    assign instr_a30_instr = bus_wdata[31:0];
    assign instr_a31_instr = bus_wdata[31:0];
    assign instr_a32_instr = bus_wdata[31:0];
    assign instr_a33_instr = bus_wdata[31:0];
    assign instr_a34_instr = bus_wdata[31:0];
    assign instr_a35_instr = bus_wdata[31:0];
    assign instr_a36_instr = bus_wdata[31:0];
    assign instr_a37_instr = bus_wdata[31:0];
    assign instr_a38_instr = bus_wdata[31:0];
    assign instr_a39_instr = bus_wdata[31:0];
    assign instr_a40_instr = bus_wdata[31:0];
    assign instr_a41_instr = bus_wdata[31:0];
    assign instr_a42_instr = bus_wdata[31:0];
    assign instr_a43_instr = bus_wdata[31:0];
    assign instr_a44_instr = bus_wdata[31:0];
    assign instr_a45_instr = bus_wdata[31:0];
    assign instr_a46_instr = bus_wdata[31:0];
    assign instr_a47_instr = bus_wdata[31:0];
    assign instr_a48_instr = bus_wdata[31:0];
    assign instr_a49_instr = bus_wdata[31:0];
    assign instr_a50_instr = bus_wdata[31:0];
    assign instr_a51_instr = bus_wdata[31:0];
    assign instr_a52_instr = bus_wdata[31:0];
    assign instr_a53_instr = bus_wdata[31:0];
    assign instr_a54_instr = bus_wdata[31:0];
    assign instr_a55_instr = bus_wdata[31:0];
    assign instr_a56_instr = bus_wdata[31:0];
    assign instr_a57_instr = bus_wdata[31:0];
    assign instr_a58_instr = bus_wdata[31:0];
    assign instr_a59_instr = bus_wdata[31:0];
    assign instr_a60_instr = bus_wdata[31:0];
    assign instr_a61_instr = bus_wdata[31:0];
    assign instr_a62_instr = bus_wdata[31:0];
    assign instr_a63_instr = bus_wdata[31:0];
    assign instr_a64_instr = bus_wdata[31:0];
    assign instr_a65_instr = bus_wdata[31:0];
    assign instr_a66_instr = bus_wdata[31:0];
    assign instr_a67_instr = bus_wdata[31:0];
    assign instr_a68_instr = bus_wdata[31:0];
    assign instr_a69_instr = bus_wdata[31:0];
    assign instr_a70_instr = bus_wdata[31:0];
    assign instr_a71_instr = bus_wdata[31:0];
    assign instr_a72_instr = bus_wdata[31:0];
    assign instr_a73_instr = bus_wdata[31:0];
    assign instr_a74_instr = bus_wdata[31:0];
    assign instr_a75_instr = bus_wdata[31:0];
    assign instr_a76_instr = bus_wdata[31:0];
    assign instr_a77_instr = bus_wdata[31:0];
    assign instr_a78_instr = bus_wdata[31:0];
    assign instr_a79_instr = bus_wdata[31:0];
    assign instr_a80_instr = bus_wdata[31:0];
    assign instr_a81_instr = bus_wdata[31:0];
    assign instr_a82_instr = bus_wdata[31:0];
    assign instr_a83_instr = bus_wdata[31:0];
    assign instr_a84_instr = bus_wdata[31:0];
    assign instr_a85_instr = bus_wdata[31:0];
    assign instr_a86_instr = bus_wdata[31:0];
    assign instr_a87_instr = bus_wdata[31:0];
    assign instr_a88_instr = bus_wdata[31:0];
    assign instr_a89_instr = bus_wdata[31:0];
    assign instr_a90_instr = bus_wdata[31:0];
    assign instr_a91_instr = bus_wdata[31:0];
    assign instr_a92_instr = bus_wdata[31:0];
    assign instr_a93_instr = bus_wdata[31:0];
    assign instr_a94_instr = bus_wdata[31:0];
    assign instr_a95_instr = bus_wdata[31:0];
    assign instr_a96_instr = bus_wdata[31:0];
    assign instr_a97_instr = bus_wdata[31:0];
    assign instr_a98_instr = bus_wdata[31:0];
    assign instr_a99_instr = bus_wdata[31:0];
    assign instr_a100_instr = bus_wdata[31:0];
    assign instr_a101_instr = bus_wdata[31:0];
    assign instr_a102_instr = bus_wdata[31:0];
    assign instr_a103_instr = bus_wdata[31:0];
    assign instr_a104_instr = bus_wdata[31:0];
    assign instr_a105_instr = bus_wdata[31:0];
    assign instr_a106_instr = bus_wdata[31:0];
    assign instr_a107_instr = bus_wdata[31:0];
    assign instr_a108_instr = bus_wdata[31:0];
    assign instr_a109_instr = bus_wdata[31:0];
    assign instr_a110_instr = bus_wdata[31:0];
    assign instr_a111_instr = bus_wdata[31:0];
    assign instr_a112_instr = bus_wdata[31:0];
    assign instr_a113_instr = bus_wdata[31:0];
    assign instr_a114_instr = bus_wdata[31:0];
    assign instr_a115_instr = bus_wdata[31:0];
    assign instr_a116_instr = bus_wdata[31:0];
    assign instr_a117_instr = bus_wdata[31:0];
    assign instr_a118_instr = bus_wdata[31:0];
    assign instr_a119_instr = bus_wdata[31:0];
    assign instr_a120_instr = bus_wdata[31:0];
    assign instr_a121_instr = bus_wdata[31:0];
    assign instr_a122_instr = bus_wdata[31:0];
    assign instr_a123_instr = bus_wdata[31:0];
    assign instr_a124_instr = bus_wdata[31:0];
    assign instr_a125_instr = bus_wdata[31:0];
    assign instr_a126_instr = bus_wdata[31:0];
    assign instr_a127_instr = bus_wdata[31:0];
    assign instr_b0_instr = bus_wdata[31:0];
    assign instr_b1_instr = bus_wdata[31:0];
    assign instr_b2_instr = bus_wdata[31:0];
    assign instr_b3_instr = bus_wdata[31:0];
    assign instr_b4_instr = bus_wdata[31:0];
    assign instr_b5_instr = bus_wdata[31:0];
    assign instr_b6_instr = bus_wdata[31:0];
    assign instr_b7_instr = bus_wdata[31:0];
    assign instr_b8_instr = bus_wdata[31:0];
    assign instr_b9_instr = bus_wdata[31:0];
    assign instr_b10_instr = bus_wdata[31:0];
    assign instr_b11_instr = bus_wdata[31:0];
    assign instr_b12_instr = bus_wdata[31:0];
    assign instr_b13_instr = bus_wdata[31:0];
    assign instr_b14_instr = bus_wdata[31:0];
    assign instr_b15_instr = bus_wdata[31:0];
    assign instr_b16_instr = bus_wdata[31:0];
    assign instr_b17_instr = bus_wdata[31:0];
    assign instr_b18_instr = bus_wdata[31:0];
    assign instr_b19_instr = bus_wdata[31:0];
    assign instr_b20_instr = bus_wdata[31:0];
    assign instr_b21_instr = bus_wdata[31:0];
    assign instr_b22_instr = bus_wdata[31:0];
    assign instr_b23_instr = bus_wdata[31:0];
    assign instr_b24_instr = bus_wdata[31:0];
    assign instr_b25_instr = bus_wdata[31:0];
    assign instr_b26_instr = bus_wdata[31:0];
    assign instr_b27_instr = bus_wdata[31:0];
    assign instr_b28_instr = bus_wdata[31:0];
    assign instr_b29_instr = bus_wdata[31:0];
    assign instr_b30_instr = bus_wdata[31:0];
    assign instr_b31_instr = bus_wdata[31:0];
    assign instr_b32_instr = bus_wdata[31:0];
    assign instr_b33_instr = bus_wdata[31:0];
    assign instr_b34_instr = bus_wdata[31:0];
    assign instr_b35_instr = bus_wdata[31:0];
    assign instr_b36_instr = bus_wdata[31:0];
    assign instr_b37_instr = bus_wdata[31:0];
    assign instr_b38_instr = bus_wdata[31:0];
    assign instr_b39_instr = bus_wdata[31:0];
    assign instr_b40_instr = bus_wdata[31:0];
    assign instr_b41_instr = bus_wdata[31:0];
    assign instr_b42_instr = bus_wdata[31:0];
    assign instr_b43_instr = bus_wdata[31:0];
    assign instr_b44_instr = bus_wdata[31:0];
    assign instr_b45_instr = bus_wdata[31:0];
    assign instr_b46_instr = bus_wdata[31:0];
    assign instr_b47_instr = bus_wdata[31:0];
    assign instr_b48_instr = bus_wdata[31:0];
    assign instr_b49_instr = bus_wdata[31:0];
    assign instr_b50_instr = bus_wdata[31:0];
    assign instr_b51_instr = bus_wdata[31:0];
    assign instr_b52_instr = bus_wdata[31:0];
    assign instr_b53_instr = bus_wdata[31:0];
    assign instr_b54_instr = bus_wdata[31:0];
    assign instr_b55_instr = bus_wdata[31:0];
    assign instr_b56_instr = bus_wdata[31:0];
    assign instr_b57_instr = bus_wdata[31:0];
    assign instr_b58_instr = bus_wdata[31:0];
    assign instr_b59_instr = bus_wdata[31:0];
    assign instr_b60_instr = bus_wdata[31:0];
    assign instr_b61_instr = bus_wdata[31:0];
    assign instr_b62_instr = bus_wdata[31:0];
    assign instr_b63_instr = bus_wdata[31:0];
    assign instr_b64_instr = bus_wdata[31:0];
    assign instr_b65_instr = bus_wdata[31:0];
    assign instr_b66_instr = bus_wdata[31:0];
    assign instr_b67_instr = bus_wdata[31:0];
    assign instr_b68_instr = bus_wdata[31:0];
    assign instr_b69_instr = bus_wdata[31:0];
    assign instr_b70_instr = bus_wdata[31:0];
    assign instr_b71_instr = bus_wdata[31:0];
    assign instr_b72_instr = bus_wdata[31:0];
    assign instr_b73_instr = bus_wdata[31:0];
    assign instr_b74_instr = bus_wdata[31:0];
    assign instr_b75_instr = bus_wdata[31:0];
    assign instr_b76_instr = bus_wdata[31:0];
    assign instr_b77_instr = bus_wdata[31:0];
    assign instr_b78_instr = bus_wdata[31:0];
    assign instr_b79_instr = bus_wdata[31:0];
    assign instr_b80_instr = bus_wdata[31:0];
    assign instr_b81_instr = bus_wdata[31:0];
    assign instr_b82_instr = bus_wdata[31:0];
    assign instr_b83_instr = bus_wdata[31:0];
    assign instr_b84_instr = bus_wdata[31:0];
    assign instr_b85_instr = bus_wdata[31:0];
    assign instr_b86_instr = bus_wdata[31:0];
    assign instr_b87_instr = bus_wdata[31:0];
    assign instr_b88_instr = bus_wdata[31:0];
    assign instr_b89_instr = bus_wdata[31:0];
    assign instr_b90_instr = bus_wdata[31:0];
    assign instr_b91_instr = bus_wdata[31:0];
    assign instr_b92_instr = bus_wdata[31:0];
    assign instr_b93_instr = bus_wdata[31:0];
    assign instr_b94_instr = bus_wdata[31:0];
    assign instr_b95_instr = bus_wdata[31:0];
    assign instr_b96_instr = bus_wdata[31:0];
    assign instr_b97_instr = bus_wdata[31:0];
    assign instr_b98_instr = bus_wdata[31:0];
    assign instr_b99_instr = bus_wdata[31:0];
    assign instr_b100_instr = bus_wdata[31:0];
    assign instr_b101_instr = bus_wdata[31:0];
    assign instr_b102_instr = bus_wdata[31:0];
    assign instr_b103_instr = bus_wdata[31:0];
    assign instr_b104_instr = bus_wdata[31:0];
    assign instr_b105_instr = bus_wdata[31:0];
    assign instr_b106_instr = bus_wdata[31:0];
    assign instr_b107_instr = bus_wdata[31:0];
    assign instr_b108_instr = bus_wdata[31:0];
    assign instr_b109_instr = bus_wdata[31:0];
    assign instr_b110_instr = bus_wdata[31:0];
    assign instr_b111_instr = bus_wdata[31:0];
    assign instr_b112_instr = bus_wdata[31:0];
    assign instr_b113_instr = bus_wdata[31:0];
    assign instr_b114_instr = bus_wdata[31:0];
    assign instr_b115_instr = bus_wdata[31:0];
    assign instr_b116_instr = bus_wdata[31:0];
    assign instr_b117_instr = bus_wdata[31:0];
    assign instr_b118_instr = bus_wdata[31:0];
    assign instr_b119_instr = bus_wdata[31:0];
    assign instr_b120_instr = bus_wdata[31:0];
    assign instr_b121_instr = bus_wdata[31:0];
    assign instr_b122_instr = bus_wdata[31:0];
    assign instr_b123_instr = bus_wdata[31:0];
    assign instr_b124_instr = bus_wdata[31:0];
    assign instr_b125_instr = bus_wdata[31:0];
    assign instr_b126_instr = bus_wdata[31:0];
    assign instr_b127_instr = bus_wdata[31:0];
    assign sm_ev_status_merged[0*8 +: 8] = bus_wdata[15:8];
    assign sm_ev_status_merged[1*8 +: 8] = bus_wdata[15:8];
    assign sm_ev_status_merged[2*8 +: 8] = bus_wdata[15:8];
    assign sm_ev_status_merged[3*8 +: 8] = bus_wdata[15:8];
    assign sm_sched_status_overrun[0*1 +: 1] = bus_wdata[1:1];
    assign sm_sched_status_missed_update[0*1 +: 1] = bus_wdata[2:2];
    assign sm_sched_status_overrun[1*1 +: 1] = bus_wdata[1:1];
    assign sm_sched_status_missed_update[1*1 +: 1] = bus_wdata[2:2];
    assign sm_sched_status_overrun[2*1 +: 1] = bus_wdata[1:1];
    assign sm_sched_status_missed_update[2*1 +: 1] = bus_wdata[2:2];
    assign sm_sched_status_overrun[3*1 +: 1] = bus_wdata[1:1];
    assign sm_sched_status_missed_update[3*1 +: 1] = bus_wdata[2:2];
    assign sm_capture_cmd_command[0*2 +: 2] = bus_wdata[1:0];
    assign sm_capture_cmd_command[1*2 +: 2] = bus_wdata[1:0];
    assign sm_capture_cmd_command[2*2 +: 2] = bus_wdata[1:0];
    assign sm_capture_cmd_command[3*2 +: 2] = bus_wdata[1:0];

    // Read mux: bus_rdata by register address
    always_comb begin
        bus_rdata = 32'h0;
        if (bus_rd) begin
            case (bus_addr)
                12'h000: begin
                    bus_rdata[0:0] = ctrl_sm0_enable;
                    bus_rdata[1:1] = ctrl_sm1_enable;
                    bus_rdata[2:2] = ctrl_sm2_enable;
                    bus_rdata[3:3] = ctrl_sm3_enable;
                end
                12'h004: begin
                    bus_rdata[3:0] = fstat_rxfull;
                    bus_rdata[11:8] = fstat_rxempty;
                    bus_rdata[19:16] = fstat_txfull;
                    bus_rdata[27:24] = fstat_txempty;
                end
                12'h008: begin
                    bus_rdata[7:4] = fdebug_merged_rdata;
                    bus_rdata[11:8] = fdebug_rxunder;
                    bus_rdata[19:16] = fdebug_txover;
                    bus_rdata[23:20] = fdebug_halted;
                    bus_rdata[31:28] = fdebug_illegal;
                end
                12'h00C: begin
                    bus_rdata[3:0] = flevel_tx0;
                    bus_rdata[7:4] = flevel_rx0;
                    bus_rdata[11:8] = flevel_tx1;
                    bus_rdata[15:12] = flevel_rx1;
                    bus_rdata[19:16] = flevel_tx2;
                    bus_rdata[23:20] = flevel_rx2;
                    bus_rdata[27:24] = flevel_tx3;
                    bus_rdata[31:28] = flevel_rx3;
                end
                12'h010: begin
                    // no readable fields
                end
                12'h014: begin
                    // no readable fields
                end
                12'h018: begin
                    // no readable fields
                end
                12'h01C: begin
                    // no readable fields
                end
                12'h020: begin
                    bus_rdata[31:0] = rxf0_value;
                end
                12'h024: begin
                    bus_rdata[31:0] = rxf1_value;
                end
                12'h028: begin
                    bus_rdata[31:0] = rxf2_value;
                end
                12'h02C: begin
                    bus_rdata[31:0] = rxf3_value;
                end
                12'h030: begin
                    bus_rdata[7:0] = irq_flags;
                end
                12'h034: begin
                    // no readable fields
                end
                12'h038: begin
                    bus_rdata[3:0] = intr_rxnempty;
                    bus_rdata[7:4] = intr_txnfull;
                    bus_rdata[15:8] = intr_flag;
                    bus_rdata[19:16] = intr_illegal;
                    bus_rdata[23:20] = intr_halted;
                    bus_rdata[27:24] = intr_merged;
                    bus_rdata[31:28] = intr_overrun;
                end
                12'h03C: begin
                    bus_rdata[1:0] = intr2_tripped;
                    bus_rdata[7:4] = intr2_missed_update;
                end
                12'h070: begin
                    bus_rdata[1:0] = dbg_halt_dbg_inhibit;
                    bus_rdata[9:8] = dbg_halt_halted;
                end
                12'h074: begin
                    bus_rdata[7:0] = 8'h20;   // IDENTITY.PIN_COUNT const
                    bus_rdata[15:8] = 8'h80;   // IDENTITY.STORE_DEPTH const
                    bus_rdata[19:16] = 4'h4;   // IDENTITY.SM_COUNT const
                    bus_rdata[23:20] = 4'h4;   // IDENTITY.FIFO_DEPTH const
                    bus_rdata[27:24] = 4'h2;   // IDENTITY.TYPE const
                    bus_rdata[31:28] = 4'h2;   // IDENTITY.VARIANCE const
                end
                12'h078: begin
                    bus_rdata[31:0] = timestamp_value;
                end
                12'h07C: begin
                    bus_rdata[0:0] = inhibit_sw_inhibit;
                end
                12'h080: begin
                    bus_rdata[1:1] = inhibit_cfg_illegal_en;
                    bus_rdata[2:2] = inhibit_cfg_clk_lost_en;
                    bus_rdata[3:3] = inhibit_cfg_ml_en;
                    bus_rdata[7:4] = inhibit_cfg_missed_en;
                    bus_rdata[15:8] = inhibit_cfg_missed_k;
                end
                12'h084: begin
                    bus_rdata[0:0] = trip0_cfg_en;
                    bus_rdata[1:1] = trip0_cfg_pol;
                    bus_rdata[2:2] = trip0_cfg_async_en;
                    bus_rdata[15:8] = trip0_cfg_filter_n;
                end
                12'h088: begin
                    bus_rdata[0:0] = trip1_cfg_en;
                    bus_rdata[1:1] = trip1_cfg_pol;
                    bus_rdata[2:2] = trip1_cfg_async_en;
                    bus_rdata[15:8] = trip1_cfg_filter_n;
                end
                12'h08C: begin
                    bus_rdata[1:0] = trip_status_latch;
                    bus_rdata[3:2] = trip_status_trip_level;
                    bus_rdata[5:4] = trip_status_src_active;
                    bus_rdata[8:8] = trip_status_armed;
                    bus_rdata[16:16] = trip_status_rearm_refused;
                end
                12'h090: begin
                    // no readable fields
                end
                12'h094: begin
                    bus_rdata[7:0] = trip_cause_cause0;
                    bus_rdata[15:8] = trip_cause_cause1;
                end
                12'h098: begin
                    bus_rdata[31:0] = trip0_mask_mask;
                end
                12'h09C: begin
                    bus_rdata[31:0] = trip1_mask_mask;
                end
                12'h0A0: begin
                    bus_rdata[15:0] = pair_pair;
                end
                12'h0A4: begin
                    bus_rdata[7:0] = deadtime0_dt0;
                    bus_rdata[15:8] = deadtime0_dt1;
                    bus_rdata[23:16] = deadtime0_dt2;
                    bus_rdata[31:24] = deadtime0_dt3;
                end
                12'h0A8: begin
                    bus_rdata[7:0] = deadtime1_dt4;
                    bus_rdata[15:8] = deadtime1_dt5;
                    bus_rdata[23:16] = deadtime1_dt6;
                    bus_rdata[31:24] = deadtime1_dt7;
                end
                12'h0AC: begin
                    bus_rdata[7:0] = deadtime2_dt8;
                    bus_rdata[15:8] = deadtime2_dt9;
                    bus_rdata[23:16] = deadtime2_dt10;
                    bus_rdata[31:24] = deadtime2_dt11;
                end
                12'h0B0: begin
                    bus_rdata[31:0] = ch_level_level;
                end
                12'h0B4: begin
                    bus_rdata[31:0] = ch_oe_oe;
                end
                12'h0B8: begin
                    bus_rdata[31:0] = ch_forced_forced;
                end
                12'h0BC: begin
                    bus_rdata[7:0] = deadtime3_dt12;
                    bus_rdata[15:8] = deadtime3_dt13;
                    bus_rdata[23:16] = deadtime3_dt14;
                    bus_rdata[31:24] = deadtime3_dt15;
                end
                12'h160: begin
                    bus_rdata[2:0] = sm0_io_cfg_side_base;
                    bus_rdata[6:4] = sm0_io_cfg_side_count;
                    bus_rdata[8:8] = sm0_io_cfg_in_right;
                    bus_rdata[9:9] = sm0_io_cfg_out_right;
                    bus_rdata[12:10] = sm0_io_cfg_out_base;
                    bus_rdata[15:13] = sm0_io_cfg_in_base;
                end
                12'h1E0: begin
                    bus_rdata[2:0] = sm1_io_cfg_side_base;
                    bus_rdata[6:4] = sm1_io_cfg_side_count;
                    bus_rdata[8:8] = sm1_io_cfg_in_right;
                    bus_rdata[9:9] = sm1_io_cfg_out_right;
                    bus_rdata[12:10] = sm1_io_cfg_out_base;
                    bus_rdata[15:13] = sm1_io_cfg_in_base;
                end
                12'h260: begin
                    bus_rdata[2:0] = sm2_io_cfg_side_base;
                    bus_rdata[6:4] = sm2_io_cfg_side_count;
                    bus_rdata[8:8] = sm2_io_cfg_in_right;
                    bus_rdata[9:9] = sm2_io_cfg_out_right;
                    bus_rdata[12:10] = sm2_io_cfg_out_base;
                    bus_rdata[15:13] = sm2_io_cfg_in_base;
                end
                12'h2E0: begin
                    bus_rdata[2:0] = sm3_io_cfg_side_base;
                    bus_rdata[6:4] = sm3_io_cfg_side_count;
                    bus_rdata[8:8] = sm3_io_cfg_in_right;
                    bus_rdata[9:9] = sm3_io_cfg_out_right;
                    bus_rdata[12:10] = sm3_io_cfg_out_base;
                    bus_rdata[15:13] = sm3_io_cfg_in_base;
                end
                12'h300: begin
                    bus_rdata[0:0] = ch0_cfg_direct;
                    bus_rdata[7:6] = ch0_cfg_safe;
                end
                12'h304: begin
                    bus_rdata[0:0] = ch1_cfg_direct;
                    bus_rdata[7:6] = ch1_cfg_safe;
                end
                12'h308: begin
                    bus_rdata[0:0] = ch2_cfg_direct;
                    bus_rdata[7:6] = ch2_cfg_safe;
                end
                12'h30C: begin
                    bus_rdata[0:0] = ch3_cfg_direct;
                    bus_rdata[7:6] = ch3_cfg_safe;
                end
                12'h310: begin
                    bus_rdata[0:0] = ch4_cfg_direct;
                    bus_rdata[7:6] = ch4_cfg_safe;
                end
                12'h314: begin
                    bus_rdata[0:0] = ch5_cfg_direct;
                    bus_rdata[7:6] = ch5_cfg_safe;
                end
                12'h318: begin
                    bus_rdata[0:0] = ch6_cfg_direct;
                    bus_rdata[7:6] = ch6_cfg_safe;
                end
                12'h31C: begin
                    bus_rdata[0:0] = ch7_cfg_direct;
                    bus_rdata[7:6] = ch7_cfg_safe;
                end
                12'h320: begin
                    bus_rdata[0:0] = ch8_cfg_direct;
                    bus_rdata[7:6] = ch8_cfg_safe;
                end
                12'h324: begin
                    bus_rdata[0:0] = ch9_cfg_direct;
                    bus_rdata[7:6] = ch9_cfg_safe;
                end
                12'h328: begin
                    bus_rdata[0:0] = ch10_cfg_direct;
                    bus_rdata[7:6] = ch10_cfg_safe;
                end
                12'h32C: begin
                    bus_rdata[0:0] = ch11_cfg_direct;
                    bus_rdata[7:6] = ch11_cfg_safe;
                end
                12'h330: begin
                    bus_rdata[0:0] = ch12_cfg_direct;
                    bus_rdata[7:6] = ch12_cfg_safe;
                end
                12'h334: begin
                    bus_rdata[0:0] = ch13_cfg_direct;
                    bus_rdata[7:6] = ch13_cfg_safe;
                end
                12'h338: begin
                    bus_rdata[0:0] = ch14_cfg_direct;
                    bus_rdata[7:6] = ch14_cfg_safe;
                end
                12'h33C: begin
                    bus_rdata[0:0] = ch15_cfg_direct;
                    bus_rdata[7:6] = ch15_cfg_safe;
                end
                12'h340: begin
                    bus_rdata[0:0] = ch16_cfg_direct;
                    bus_rdata[7:6] = ch16_cfg_safe;
                end
                12'h344: begin
                    bus_rdata[0:0] = ch17_cfg_direct;
                    bus_rdata[7:6] = ch17_cfg_safe;
                end
                12'h348: begin
                    bus_rdata[0:0] = ch18_cfg_direct;
                    bus_rdata[7:6] = ch18_cfg_safe;
                end
                12'h34C: begin
                    bus_rdata[0:0] = ch19_cfg_direct;
                    bus_rdata[7:6] = ch19_cfg_safe;
                end
                12'h350: begin
                    bus_rdata[0:0] = ch20_cfg_direct;
                    bus_rdata[7:6] = ch20_cfg_safe;
                end
                12'h354: begin
                    bus_rdata[0:0] = ch21_cfg_direct;
                    bus_rdata[7:6] = ch21_cfg_safe;
                end
                12'h358: begin
                    bus_rdata[0:0] = ch22_cfg_direct;
                    bus_rdata[7:6] = ch22_cfg_safe;
                end
                12'h35C: begin
                    bus_rdata[0:0] = ch23_cfg_direct;
                    bus_rdata[7:6] = ch23_cfg_safe;
                end
                12'h360: begin
                    bus_rdata[0:0] = ch24_cfg_direct;
                    bus_rdata[7:6] = ch24_cfg_safe;
                end
                12'h364: begin
                    bus_rdata[0:0] = ch25_cfg_direct;
                    bus_rdata[7:6] = ch25_cfg_safe;
                end
                12'h368: begin
                    bus_rdata[0:0] = ch26_cfg_direct;
                    bus_rdata[7:6] = ch26_cfg_safe;
                end
                12'h36C: begin
                    bus_rdata[0:0] = ch27_cfg_direct;
                    bus_rdata[7:6] = ch27_cfg_safe;
                end
                12'h370: begin
                    bus_rdata[0:0] = ch28_cfg_direct;
                    bus_rdata[7:6] = ch28_cfg_safe;
                end
                12'h374: begin
                    bus_rdata[0:0] = ch29_cfg_direct;
                    bus_rdata[7:6] = ch29_cfg_safe;
                end
                12'h378: begin
                    bus_rdata[0:0] = ch30_cfg_direct;
                    bus_rdata[7:6] = ch30_cfg_safe;
                end
                12'h37C: begin
                    bus_rdata[0:0] = ch31_cfg_direct;
                    bus_rdata[7:6] = ch31_cfg_safe;
                end
                12'h400: begin
                    // no readable fields
                end
                12'h404: begin
                    // no readable fields
                end
                12'h408: begin
                    // no readable fields
                end
                12'h40C: begin
                    // no readable fields
                end
                12'h410: begin
                    // no readable fields
                end
                12'h414: begin
                    // no readable fields
                end
                12'h418: begin
                    // no readable fields
                end
                12'h41C: begin
                    // no readable fields
                end
                12'h420: begin
                    // no readable fields
                end
                12'h424: begin
                    // no readable fields
                end
                12'h428: begin
                    // no readable fields
                end
                12'h42C: begin
                    // no readable fields
                end
                12'h430: begin
                    // no readable fields
                end
                12'h434: begin
                    // no readable fields
                end
                12'h438: begin
                    // no readable fields
                end
                12'h43C: begin
                    // no readable fields
                end
                12'h440: begin
                    // no readable fields
                end
                12'h444: begin
                    // no readable fields
                end
                12'h448: begin
                    // no readable fields
                end
                12'h44C: begin
                    // no readable fields
                end
                12'h450: begin
                    // no readable fields
                end
                12'h454: begin
                    // no readable fields
                end
                12'h458: begin
                    // no readable fields
                end
                12'h45C: begin
                    // no readable fields
                end
                12'h460: begin
                    // no readable fields
                end
                12'h464: begin
                    // no readable fields
                end
                12'h468: begin
                    // no readable fields
                end
                12'h46C: begin
                    // no readable fields
                end
                12'h470: begin
                    // no readable fields
                end
                12'h474: begin
                    // no readable fields
                end
                12'h478: begin
                    // no readable fields
                end
                12'h47C: begin
                    // no readable fields
                end
                12'h480: begin
                    // no readable fields
                end
                12'h484: begin
                    // no readable fields
                end
                12'h488: begin
                    // no readable fields
                end
                12'h48C: begin
                    // no readable fields
                end
                12'h490: begin
                    // no readable fields
                end
                12'h494: begin
                    // no readable fields
                end
                12'h498: begin
                    // no readable fields
                end
                12'h49C: begin
                    // no readable fields
                end
                12'h4A0: begin
                    // no readable fields
                end
                12'h4A4: begin
                    // no readable fields
                end
                12'h4A8: begin
                    // no readable fields
                end
                12'h4AC: begin
                    // no readable fields
                end
                12'h4B0: begin
                    // no readable fields
                end
                12'h4B4: begin
                    // no readable fields
                end
                12'h4B8: begin
                    // no readable fields
                end
                12'h4BC: begin
                    // no readable fields
                end
                12'h4C0: begin
                    // no readable fields
                end
                12'h4C4: begin
                    // no readable fields
                end
                12'h4C8: begin
                    // no readable fields
                end
                12'h4CC: begin
                    // no readable fields
                end
                12'h4D0: begin
                    // no readable fields
                end
                12'h4D4: begin
                    // no readable fields
                end
                12'h4D8: begin
                    // no readable fields
                end
                12'h4DC: begin
                    // no readable fields
                end
                12'h4E0: begin
                    // no readable fields
                end
                12'h4E4: begin
                    // no readable fields
                end
                12'h4E8: begin
                    // no readable fields
                end
                12'h4EC: begin
                    // no readable fields
                end
                12'h4F0: begin
                    // no readable fields
                end
                12'h4F4: begin
                    // no readable fields
                end
                12'h4F8: begin
                    // no readable fields
                end
                12'h4FC: begin
                    // no readable fields
                end
                12'h500: begin
                    // no readable fields
                end
                12'h504: begin
                    // no readable fields
                end
                12'h508: begin
                    // no readable fields
                end
                12'h50C: begin
                    // no readable fields
                end
                12'h510: begin
                    // no readable fields
                end
                12'h514: begin
                    // no readable fields
                end
                12'h518: begin
                    // no readable fields
                end
                12'h51C: begin
                    // no readable fields
                end
                12'h520: begin
                    // no readable fields
                end
                12'h524: begin
                    // no readable fields
                end
                12'h528: begin
                    // no readable fields
                end
                12'h52C: begin
                    // no readable fields
                end
                12'h530: begin
                    // no readable fields
                end
                12'h534: begin
                    // no readable fields
                end
                12'h538: begin
                    // no readable fields
                end
                12'h53C: begin
                    // no readable fields
                end
                12'h540: begin
                    // no readable fields
                end
                12'h544: begin
                    // no readable fields
                end
                12'h548: begin
                    // no readable fields
                end
                12'h54C: begin
                    // no readable fields
                end
                12'h550: begin
                    // no readable fields
                end
                12'h554: begin
                    // no readable fields
                end
                12'h558: begin
                    // no readable fields
                end
                12'h55C: begin
                    // no readable fields
                end
                12'h560: begin
                    // no readable fields
                end
                12'h564: begin
                    // no readable fields
                end
                12'h568: begin
                    // no readable fields
                end
                12'h56C: begin
                    // no readable fields
                end
                12'h570: begin
                    // no readable fields
                end
                12'h574: begin
                    // no readable fields
                end
                12'h578: begin
                    // no readable fields
                end
                12'h57C: begin
                    // no readable fields
                end
                12'h580: begin
                    // no readable fields
                end
                12'h584: begin
                    // no readable fields
                end
                12'h588: begin
                    // no readable fields
                end
                12'h58C: begin
                    // no readable fields
                end
                12'h590: begin
                    // no readable fields
                end
                12'h594: begin
                    // no readable fields
                end
                12'h598: begin
                    // no readable fields
                end
                12'h59C: begin
                    // no readable fields
                end
                12'h5A0: begin
                    // no readable fields
                end
                12'h5A4: begin
                    // no readable fields
                end
                12'h5A8: begin
                    // no readable fields
                end
                12'h5AC: begin
                    // no readable fields
                end
                12'h5B0: begin
                    // no readable fields
                end
                12'h5B4: begin
                    // no readable fields
                end
                12'h5B8: begin
                    // no readable fields
                end
                12'h5BC: begin
                    // no readable fields
                end
                12'h5C0: begin
                    // no readable fields
                end
                12'h5C4: begin
                    // no readable fields
                end
                12'h5C8: begin
                    // no readable fields
                end
                12'h5CC: begin
                    // no readable fields
                end
                12'h5D0: begin
                    // no readable fields
                end
                12'h5D4: begin
                    // no readable fields
                end
                12'h5D8: begin
                    // no readable fields
                end
                12'h5DC: begin
                    // no readable fields
                end
                12'h5E0: begin
                    // no readable fields
                end
                12'h5E4: begin
                    // no readable fields
                end
                12'h5E8: begin
                    // no readable fields
                end
                12'h5EC: begin
                    // no readable fields
                end
                12'h5F0: begin
                    // no readable fields
                end
                12'h5F4: begin
                    // no readable fields
                end
                12'h5F8: begin
                    // no readable fields
                end
                12'h5FC: begin
                    // no readable fields
                end
                12'h600: begin
                    // no readable fields
                end
                12'h604: begin
                    // no readable fields
                end
                12'h608: begin
                    // no readable fields
                end
                12'h60C: begin
                    // no readable fields
                end
                12'h610: begin
                    // no readable fields
                end
                12'h614: begin
                    // no readable fields
                end
                12'h618: begin
                    // no readable fields
                end
                12'h61C: begin
                    // no readable fields
                end
                12'h620: begin
                    // no readable fields
                end
                12'h624: begin
                    // no readable fields
                end
                12'h628: begin
                    // no readable fields
                end
                12'h62C: begin
                    // no readable fields
                end
                12'h630: begin
                    // no readable fields
                end
                12'h634: begin
                    // no readable fields
                end
                12'h638: begin
                    // no readable fields
                end
                12'h63C: begin
                    // no readable fields
                end
                12'h640: begin
                    // no readable fields
                end
                12'h644: begin
                    // no readable fields
                end
                12'h648: begin
                    // no readable fields
                end
                12'h64C: begin
                    // no readable fields
                end
                12'h650: begin
                    // no readable fields
                end
                12'h654: begin
                    // no readable fields
                end
                12'h658: begin
                    // no readable fields
                end
                12'h65C: begin
                    // no readable fields
                end
                12'h660: begin
                    // no readable fields
                end
                12'h664: begin
                    // no readable fields
                end
                12'h668: begin
                    // no readable fields
                end
                12'h66C: begin
                    // no readable fields
                end
                12'h670: begin
                    // no readable fields
                end
                12'h674: begin
                    // no readable fields
                end
                12'h678: begin
                    // no readable fields
                end
                12'h67C: begin
                    // no readable fields
                end
                12'h680: begin
                    // no readable fields
                end
                12'h684: begin
                    // no readable fields
                end
                12'h688: begin
                    // no readable fields
                end
                12'h68C: begin
                    // no readable fields
                end
                12'h690: begin
                    // no readable fields
                end
                12'h694: begin
                    // no readable fields
                end
                12'h698: begin
                    // no readable fields
                end
                12'h69C: begin
                    // no readable fields
                end
                12'h6A0: begin
                    // no readable fields
                end
                12'h6A4: begin
                    // no readable fields
                end
                12'h6A8: begin
                    // no readable fields
                end
                12'h6AC: begin
                    // no readable fields
                end
                12'h6B0: begin
                    // no readable fields
                end
                12'h6B4: begin
                    // no readable fields
                end
                12'h6B8: begin
                    // no readable fields
                end
                12'h6BC: begin
                    // no readable fields
                end
                12'h6C0: begin
                    // no readable fields
                end
                12'h6C4: begin
                    // no readable fields
                end
                12'h6C8: begin
                    // no readable fields
                end
                12'h6CC: begin
                    // no readable fields
                end
                12'h6D0: begin
                    // no readable fields
                end
                12'h6D4: begin
                    // no readable fields
                end
                12'h6D8: begin
                    // no readable fields
                end
                12'h6DC: begin
                    // no readable fields
                end
                12'h6E0: begin
                    // no readable fields
                end
                12'h6E4: begin
                    // no readable fields
                end
                12'h6E8: begin
                    // no readable fields
                end
                12'h6EC: begin
                    // no readable fields
                end
                12'h6F0: begin
                    // no readable fields
                end
                12'h6F4: begin
                    // no readable fields
                end
                12'h6F8: begin
                    // no readable fields
                end
                12'h6FC: begin
                    // no readable fields
                end
                12'h700: begin
                    // no readable fields
                end
                12'h704: begin
                    // no readable fields
                end
                12'h708: begin
                    // no readable fields
                end
                12'h70C: begin
                    // no readable fields
                end
                12'h710: begin
                    // no readable fields
                end
                12'h714: begin
                    // no readable fields
                end
                12'h718: begin
                    // no readable fields
                end
                12'h71C: begin
                    // no readable fields
                end
                12'h720: begin
                    // no readable fields
                end
                12'h724: begin
                    // no readable fields
                end
                12'h728: begin
                    // no readable fields
                end
                12'h72C: begin
                    // no readable fields
                end
                12'h730: begin
                    // no readable fields
                end
                12'h734: begin
                    // no readable fields
                end
                12'h738: begin
                    // no readable fields
                end
                12'h73C: begin
                    // no readable fields
                end
                12'h740: begin
                    // no readable fields
                end
                12'h744: begin
                    // no readable fields
                end
                12'h748: begin
                    // no readable fields
                end
                12'h74C: begin
                    // no readable fields
                end
                12'h750: begin
                    // no readable fields
                end
                12'h754: begin
                    // no readable fields
                end
                12'h758: begin
                    // no readable fields
                end
                12'h75C: begin
                    // no readable fields
                end
                12'h760: begin
                    // no readable fields
                end
                12'h764: begin
                    // no readable fields
                end
                12'h768: begin
                    // no readable fields
                end
                12'h76C: begin
                    // no readable fields
                end
                12'h770: begin
                    // no readable fields
                end
                12'h774: begin
                    // no readable fields
                end
                12'h778: begin
                    // no readable fields
                end
                12'h77C: begin
                    // no readable fields
                end
                12'h780: begin
                    // no readable fields
                end
                12'h784: begin
                    // no readable fields
                end
                12'h788: begin
                    // no readable fields
                end
                12'h78C: begin
                    // no readable fields
                end
                12'h790: begin
                    // no readable fields
                end
                12'h794: begin
                    // no readable fields
                end
                12'h798: begin
                    // no readable fields
                end
                12'h79C: begin
                    // no readable fields
                end
                12'h7A0: begin
                    // no readable fields
                end
                12'h7A4: begin
                    // no readable fields
                end
                12'h7A8: begin
                    // no readable fields
                end
                12'h7AC: begin
                    // no readable fields
                end
                12'h7B0: begin
                    // no readable fields
                end
                12'h7B4: begin
                    // no readable fields
                end
                12'h7B8: begin
                    // no readable fields
                end
                12'h7BC: begin
                    // no readable fields
                end
                12'h7C0: begin
                    // no readable fields
                end
                12'h7C4: begin
                    // no readable fields
                end
                12'h7C8: begin
                    // no readable fields
                end
                12'h7CC: begin
                    // no readable fields
                end
                12'h7D0: begin
                    // no readable fields
                end
                12'h7D4: begin
                    // no readable fields
                end
                12'h7D8: begin
                    // no readable fields
                end
                12'h7DC: begin
                    // no readable fields
                end
                12'h7E0: begin
                    // no readable fields
                end
                12'h7E4: begin
                    // no readable fields
                end
                12'h7E8: begin
                    // no readable fields
                end
                12'h7EC: begin
                    // no readable fields
                end
                12'h7F0: begin
                    // no readable fields
                end
                12'h7F4: begin
                    // no readable fields
                end
                12'h7F8: begin
                    // no readable fields
                end
                12'h7FC: begin
                    // no readable fields
                end
                12'h040: begin
                    bus_rdata[3:0] = irq_inte_rxnempty[3:0];
                    bus_rdata[7:4] = irq_inte_txnfull[3:0];
                    bus_rdata[15:8] = irq_inte_flag[7:0];
                    bus_rdata[19:16] = irq_inte_illegal[3:0];
                    bus_rdata[23:20] = irq_inte_halted[3:0];
                    bus_rdata[27:24] = irq_inte_merged[3:0];
                    bus_rdata[31:28] = irq_inte_overrun[3:0];
                end
                12'h058: begin
                    bus_rdata[3:0] = irq_inte_rxnempty[7:4];
                    bus_rdata[7:4] = irq_inte_txnfull[7:4];
                    bus_rdata[15:8] = irq_inte_flag[15:8];
                    bus_rdata[19:16] = irq_inte_illegal[7:4];
                    bus_rdata[23:20] = irq_inte_halted[7:4];
                    bus_rdata[27:24] = irq_inte_merged[7:4];
                    bus_rdata[31:28] = irq_inte_overrun[7:4];
                end
                12'h044: begin
                    bus_rdata[1:0] = irq_inte2_tripped[1:0];
                    bus_rdata[7:4] = irq_inte2_missed_update[3:0];
                end
                12'h05C: begin
                    bus_rdata[1:0] = irq_inte2_tripped[3:2];
                    bus_rdata[7:4] = irq_inte2_missed_update[7:4];
                end
                12'h048: begin
                    bus_rdata[3:0] = irq_intf_rxnempty[3:0];
                    bus_rdata[7:4] = irq_intf_txnfull[3:0];
                    bus_rdata[15:8] = irq_intf_flag[7:0];
                    bus_rdata[19:16] = irq_intf_illegal[3:0];
                    bus_rdata[23:20] = irq_intf_halted[3:0];
                    bus_rdata[27:24] = irq_intf_merged[3:0];
                    bus_rdata[31:28] = irq_intf_overrun[3:0];
                end
                12'h060: begin
                    bus_rdata[3:0] = irq_intf_rxnempty[7:4];
                    bus_rdata[7:4] = irq_intf_txnfull[7:4];
                    bus_rdata[15:8] = irq_intf_flag[15:8];
                    bus_rdata[19:16] = irq_intf_illegal[7:4];
                    bus_rdata[23:20] = irq_intf_halted[7:4];
                    bus_rdata[27:24] = irq_intf_merged[7:4];
                    bus_rdata[31:28] = irq_intf_overrun[7:4];
                end
                12'h04C: begin
                    bus_rdata[1:0] = irq_intf2_tripped[1:0];
                    bus_rdata[7:4] = irq_intf2_missed_update[3:0];
                end
                12'h064: begin
                    bus_rdata[1:0] = irq_intf2_tripped[3:2];
                    bus_rdata[7:4] = irq_intf2_missed_update[7:4];
                end
                12'h050: begin
                    bus_rdata[3:0] = irq_ints_rxnempty[3:0];
                    bus_rdata[7:4] = irq_ints_txnfull[3:0];
                    bus_rdata[15:8] = irq_ints_flag[7:0];
                    bus_rdata[19:16] = irq_ints_illegal[3:0];
                    bus_rdata[23:20] = irq_ints_halted[3:0];
                    bus_rdata[27:24] = irq_ints_merged[3:0];
                    bus_rdata[31:28] = irq_ints_overrun[3:0];
                end
                12'h068: begin
                    bus_rdata[3:0] = irq_ints_rxnempty[7:4];
                    bus_rdata[7:4] = irq_ints_txnfull[7:4];
                    bus_rdata[15:8] = irq_ints_flag[15:8];
                    bus_rdata[19:16] = irq_ints_illegal[7:4];
                    bus_rdata[23:20] = irq_ints_halted[7:4];
                    bus_rdata[27:24] = irq_ints_merged[7:4];
                    bus_rdata[31:28] = irq_ints_overrun[7:4];
                end
                12'h054: begin
                    bus_rdata[1:0] = irq_ints2_tripped[1:0];
                    bus_rdata[7:4] = irq_ints2_missed_update[3:0];
                end
                12'h06C: begin
                    bus_rdata[1:0] = irq_ints2_tripped[3:2];
                    bus_rdata[7:4] = irq_ints2_missed_update[7:4];
                end
                12'h100: begin
                    bus_rdata[7:0] = sm_prescale_div[7:0];
                end
                12'h180: begin
                    bus_rdata[7:0] = sm_prescale_div[15:8];
                end
                12'h200: begin
                    bus_rdata[7:0] = sm_prescale_div[23:16];
                end
                12'h280: begin
                    bus_rdata[7:0] = sm_prescale_div[31:24];
                end
                12'h104: begin
                    bus_rdata[6:0] = sm_addr_pc[6:0];
                end
                12'h184: begin
                    bus_rdata[6:0] = sm_addr_pc[13:7];
                end
                12'h204: begin
                    bus_rdata[6:0] = sm_addr_pc[20:14];
                end
                12'h284: begin
                    bus_rdata[6:0] = sm_addr_pc[27:21];
                end
                12'h108: begin
                    bus_rdata[31:0] = sm_instr_value[31:0];
                end
                12'h188: begin
                    bus_rdata[31:0] = sm_instr_value[63:32];
                end
                12'h208: begin
                    bus_rdata[31:0] = sm_instr_value[95:64];
                end
                12'h288: begin
                    bus_rdata[31:0] = sm_instr_value[127:96];
                end
                12'h10C: begin
                    bus_rdata[7:0] = sm_ev_en_en[7:0];
                end
                12'h18C: begin
                    bus_rdata[7:0] = sm_ev_en_en[15:8];
                end
                12'h20C: begin
                    bus_rdata[7:0] = sm_ev_en_en[23:16];
                end
                12'h28C: begin
                    bus_rdata[7:0] = sm_ev_en_en[31:24];
                end
                12'h110: begin
                    bus_rdata[3:0] = sm_ev_sel_sel0[3:0];
                    bus_rdata[7:4] = sm_ev_sel_sel1[3:0];
                    bus_rdata[11:8] = sm_ev_sel_sel2[3:0];
                    bus_rdata[15:12] = sm_ev_sel_sel3[3:0];
                    bus_rdata[19:16] = sm_ev_sel_sel4[3:0];
                    bus_rdata[23:20] = sm_ev_sel_sel5[3:0];
                    bus_rdata[27:24] = sm_ev_sel_sel6[3:0];
                    bus_rdata[31:28] = sm_ev_sel_sel7[3:0];
                end
                12'h190: begin
                    bus_rdata[3:0] = sm_ev_sel_sel0[7:4];
                    bus_rdata[7:4] = sm_ev_sel_sel1[7:4];
                    bus_rdata[11:8] = sm_ev_sel_sel2[7:4];
                    bus_rdata[15:12] = sm_ev_sel_sel3[7:4];
                    bus_rdata[19:16] = sm_ev_sel_sel4[7:4];
                    bus_rdata[23:20] = sm_ev_sel_sel5[7:4];
                    bus_rdata[27:24] = sm_ev_sel_sel6[7:4];
                    bus_rdata[31:28] = sm_ev_sel_sel7[7:4];
                end
                12'h210: begin
                    bus_rdata[3:0] = sm_ev_sel_sel0[11:8];
                    bus_rdata[7:4] = sm_ev_sel_sel1[11:8];
                    bus_rdata[11:8] = sm_ev_sel_sel2[11:8];
                    bus_rdata[15:12] = sm_ev_sel_sel3[11:8];
                    bus_rdata[19:16] = sm_ev_sel_sel4[11:8];
                    bus_rdata[23:20] = sm_ev_sel_sel5[11:8];
                    bus_rdata[27:24] = sm_ev_sel_sel6[11:8];
                    bus_rdata[31:28] = sm_ev_sel_sel7[11:8];
                end
                12'h290: begin
                    bus_rdata[3:0] = sm_ev_sel_sel0[15:12];
                    bus_rdata[7:4] = sm_ev_sel_sel1[15:12];
                    bus_rdata[11:8] = sm_ev_sel_sel2[15:12];
                    bus_rdata[15:12] = sm_ev_sel_sel3[15:12];
                    bus_rdata[19:16] = sm_ev_sel_sel4[15:12];
                    bus_rdata[23:20] = sm_ev_sel_sel5[15:12];
                    bus_rdata[27:24] = sm_ev_sel_sel6[15:12];
                    bus_rdata[31:28] = sm_ev_sel_sel7[15:12];
                end
                12'h114: begin
                    bus_rdata[7:0] = sm_ev_status_pending[7:0];
                    bus_rdata[15:8] = sm_ev_status_merged_rdata[7:0];
                end
                12'h194: begin
                    bus_rdata[7:0] = sm_ev_status_pending[15:8];
                    bus_rdata[15:8] = sm_ev_status_merged_rdata[15:8];
                end
                12'h214: begin
                    bus_rdata[7:0] = sm_ev_status_pending[23:16];
                    bus_rdata[15:8] = sm_ev_status_merged_rdata[23:16];
                end
                12'h294: begin
                    bus_rdata[7:0] = sm_ev_status_pending[31:24];
                    bus_rdata[15:8] = sm_ev_status_merged_rdata[31:24];
                end
                12'h118: begin
                    bus_rdata[7:0] = sm_last_match_match[7:0];
                    bus_rdata[8:8] = sm_last_match_timeout[0:0];
                end
                12'h198: begin
                    bus_rdata[7:0] = sm_last_match_match[15:8];
                    bus_rdata[8:8] = sm_last_match_timeout[1:1];
                end
                12'h218: begin
                    bus_rdata[7:0] = sm_last_match_match[23:16];
                    bus_rdata[8:8] = sm_last_match_timeout[2:2];
                end
                12'h298: begin
                    bus_rdata[7:0] = sm_last_match_match[31:24];
                    bus_rdata[8:8] = sm_last_match_timeout[3:3];
                end
                12'h11C: begin
                    bus_rdata[18:16] = sm_dbg_state_stall[2:0];
                end
                12'h19C: begin
                    bus_rdata[18:16] = sm_dbg_state_stall[5:3];
                end
                12'h21C: begin
                    bus_rdata[18:16] = sm_dbg_state_stall[8:6];
                end
                12'h29C: begin
                    bus_rdata[18:16] = sm_dbg_state_stall[11:9];
                end
                12'h120: begin
                    bus_rdata[31:0] = sm_dbg_x_value[31:0];
                end
                12'h1A0: begin
                    bus_rdata[31:0] = sm_dbg_x_value[63:32];
                end
                12'h220: begin
                    bus_rdata[31:0] = sm_dbg_x_value[95:64];
                end
                12'h2A0: begin
                    bus_rdata[31:0] = sm_dbg_x_value[127:96];
                end
                12'h124: begin
                    bus_rdata[31:0] = sm_dbg_y_value[31:0];
                end
                12'h1A4: begin
                    bus_rdata[31:0] = sm_dbg_y_value[63:32];
                end
                12'h224: begin
                    bus_rdata[31:0] = sm_dbg_y_value[95:64];
                end
                12'h2A4: begin
                    bus_rdata[31:0] = sm_dbg_y_value[127:96];
                end
                12'h128: begin
                    bus_rdata[31:0] = sm_dbg_r2_value[31:0];
                end
                12'h1A8: begin
                    bus_rdata[31:0] = sm_dbg_r2_value[63:32];
                end
                12'h228: begin
                    bus_rdata[31:0] = sm_dbg_r2_value[95:64];
                end
                12'h2A8: begin
                    bus_rdata[31:0] = sm_dbg_r2_value[127:96];
                end
                12'h12C: begin
                    bus_rdata[31:0] = sm_dbg_r3_value[31:0];
                end
                12'h1AC: begin
                    bus_rdata[31:0] = sm_dbg_r3_value[63:32];
                end
                12'h22C: begin
                    bus_rdata[31:0] = sm_dbg_r3_value[95:64];
                end
                12'h2AC: begin
                    bus_rdata[31:0] = sm_dbg_r3_value[127:96];
                end
                12'h140: begin
                    bus_rdata[0:0] = sm_sched_status_commit_pending[0:0];
                    bus_rdata[1:1] = sm_sched_status_overrun_rdata[0:0];
                    bus_rdata[2:2] = sm_sched_status_missed_update_rdata[0:0];
                    bus_rdata[3:3] = sm_sched_status_running[0:0];
                    bus_rdata[15:8] = sm_sched_status_missed[7:0];
                end
                12'h1C0: begin
                    bus_rdata[0:0] = sm_sched_status_commit_pending[1:1];
                    bus_rdata[1:1] = sm_sched_status_overrun_rdata[1:1];
                    bus_rdata[2:2] = sm_sched_status_missed_update_rdata[1:1];
                    bus_rdata[3:3] = sm_sched_status_running[1:1];
                    bus_rdata[15:8] = sm_sched_status_missed[15:8];
                end
                12'h240: begin
                    bus_rdata[0:0] = sm_sched_status_commit_pending[2:2];
                    bus_rdata[1:1] = sm_sched_status_overrun_rdata[2:2];
                    bus_rdata[2:2] = sm_sched_status_missed_update_rdata[2:2];
                    bus_rdata[3:3] = sm_sched_status_running[2:2];
                    bus_rdata[15:8] = sm_sched_status_missed[23:16];
                end
                12'h2C0: begin
                    bus_rdata[0:0] = sm_sched_status_commit_pending[3:3];
                    bus_rdata[1:1] = sm_sched_status_overrun_rdata[3:3];
                    bus_rdata[2:2] = sm_sched_status_missed_update_rdata[3:3];
                    bus_rdata[3:3] = sm_sched_status_running[3:3];
                    bus_rdata[15:8] = sm_sched_status_missed[31:24];
                end
                12'h144: begin
                    bus_rdata[15:0] = sm_counter_value[15:0];
                end
                12'h1C4: begin
                    bus_rdata[15:0] = sm_counter_value[31:16];
                end
                12'h244: begin
                    bus_rdata[15:0] = sm_counter_value[47:32];
                end
                12'h2C4: begin
                    bus_rdata[15:0] = sm_counter_value[63:48];
                end
                12'h148: begin
                    bus_rdata[15:0] = sm_period_value[15:0];
                end
                12'h1C8: begin
                    bus_rdata[15:0] = sm_period_value[31:16];
                end
                12'h248: begin
                    bus_rdata[15:0] = sm_period_value[47:32];
                end
                12'h2C8: begin
                    bus_rdata[15:0] = sm_period_value[63:48];
                end
                12'h14C: begin
                    bus_rdata[15:0] = sm_adc_phase_value[15:0];
                end
                12'h1CC: begin
                    bus_rdata[15:0] = sm_adc_phase_value[31:16];
                end
                12'h24C: begin
                    bus_rdata[15:0] = sm_adc_phase_value[47:32];
                end
                12'h2CC: begin
                    bus_rdata[15:0] = sm_adc_phase_value[63:48];
                end
                12'h150: begin
                    bus_rdata[15:0] = sm_tcnt_value[15:0];
                end
                12'h1D0: begin
                    bus_rdata[15:0] = sm_tcnt_value[31:16];
                end
                12'h250: begin
                    bus_rdata[15:0] = sm_tcnt_value[47:32];
                end
                12'h2D0: begin
                    bus_rdata[15:0] = sm_tcnt_value[63:48];
                end
                12'h154: begin
                    bus_rdata[4:0] = sm_capture_sel_source[4:0];
                end
                12'h1D4: begin
                    bus_rdata[4:0] = sm_capture_sel_source[9:5];
                end
                12'h254: begin
                    bus_rdata[4:0] = sm_capture_sel_source[14:10];
                end
                12'h2D4: begin
                    bus_rdata[4:0] = sm_capture_sel_source[19:15];
                end
                12'h158: begin
                    // no readable fields
                end
                12'h1D8: begin
                    // no readable fields
                end
                12'h258: begin
                    // no readable fields
                end
                12'h2D8: begin
                    // no readable fields
                end
                12'h15C: begin
                    bus_rdata[7:0] = sm_capture_data_pins[7:0];
                    bus_rdata[23:8] = sm_capture_data_phase[15:0];
                    bus_rdata[29:29] = sm_capture_data_armed[0:0];
                    bus_rdata[30:30] = sm_capture_data_overrun[0:0];
                    bus_rdata[31:31] = sm_capture_data_valid[0:0];
                end
                12'h1DC: begin
                    bus_rdata[7:0] = sm_capture_data_pins[15:8];
                    bus_rdata[23:8] = sm_capture_data_phase[31:16];
                    bus_rdata[29:29] = sm_capture_data_armed[1:1];
                    bus_rdata[30:30] = sm_capture_data_overrun[1:1];
                    bus_rdata[31:31] = sm_capture_data_valid[1:1];
                end
                12'h25C: begin
                    bus_rdata[7:0] = sm_capture_data_pins[23:16];
                    bus_rdata[23:8] = sm_capture_data_phase[47:32];
                    bus_rdata[29:29] = sm_capture_data_armed[2:2];
                    bus_rdata[30:30] = sm_capture_data_overrun[2:2];
                    bus_rdata[31:31] = sm_capture_data_valid[2:2];
                end
                12'h2DC: begin
                    bus_rdata[7:0] = sm_capture_data_pins[31:24];
                    bus_rdata[23:8] = sm_capture_data_phase[63:48];
                    bus_rdata[29:29] = sm_capture_data_armed[3:3];
                    bus_rdata[30:30] = sm_capture_data_overrun[3:3];
                    bus_rdata[31:31] = sm_capture_data_valid[3:3];
                end
                12'h164: begin
                    bus_rdata[31:0] = sm_dbg_x_hi_value[31:0];
                end
                12'h1E4: begin
                    bus_rdata[31:0] = sm_dbg_x_hi_value[63:32];
                end
                12'h264: begin
                    bus_rdata[31:0] = sm_dbg_x_hi_value[95:64];
                end
                12'h2E4: begin
                    bus_rdata[31:0] = sm_dbg_x_hi_value[127:96];
                end
                12'h168: begin
                    bus_rdata[31:0] = sm_dbg_y_hi_value[31:0];
                end
                12'h1E8: begin
                    bus_rdata[31:0] = sm_dbg_y_hi_value[63:32];
                end
                12'h268: begin
                    bus_rdata[31:0] = sm_dbg_y_hi_value[95:64];
                end
                12'h2E8: begin
                    bus_rdata[31:0] = sm_dbg_y_hi_value[127:96];
                end
                12'h16C: begin
                    bus_rdata[31:0] = sm_dbg_r2_hi_value[31:0];
                end
                12'h1EC: begin
                    bus_rdata[31:0] = sm_dbg_r2_hi_value[63:32];
                end
                12'h26C: begin
                    bus_rdata[31:0] = sm_dbg_r2_hi_value[95:64];
                end
                12'h2EC: begin
                    bus_rdata[31:0] = sm_dbg_r2_hi_value[127:96];
                end
                12'h170: begin
                    bus_rdata[31:0] = sm_dbg_r3_hi_value[31:0];
                end
                12'h1F0: begin
                    bus_rdata[31:0] = sm_dbg_r3_hi_value[63:32];
                end
                12'h270: begin
                    bus_rdata[31:0] = sm_dbg_r3_hi_value[95:64];
                end
                12'h2F0: begin
                    bus_rdata[31:0] = sm_dbg_r3_hi_value[127:96];
                end
                12'h380: begin
                    bus_rdata[15:0] = ch_status_cmp[15:0];
                    bus_rdata[17:16] = ch_status_mode[1:0];
                end
                12'h384: begin
                    bus_rdata[15:0] = ch_status_cmp[31:16];
                    bus_rdata[17:16] = ch_status_mode[3:2];
                end
                12'h388: begin
                    bus_rdata[15:0] = ch_status_cmp[47:32];
                    bus_rdata[17:16] = ch_status_mode[5:4];
                end
                12'h38C: begin
                    bus_rdata[15:0] = ch_status_cmp[63:48];
                    bus_rdata[17:16] = ch_status_mode[7:6];
                end
                12'h390: begin
                    bus_rdata[15:0] = ch_status_cmp[79:64];
                    bus_rdata[17:16] = ch_status_mode[9:8];
                end
                12'h394: begin
                    bus_rdata[15:0] = ch_status_cmp[95:80];
                    bus_rdata[17:16] = ch_status_mode[11:10];
                end
                12'h398: begin
                    bus_rdata[15:0] = ch_status_cmp[111:96];
                    bus_rdata[17:16] = ch_status_mode[13:12];
                end
                12'h39C: begin
                    bus_rdata[15:0] = ch_status_cmp[127:112];
                    bus_rdata[17:16] = ch_status_mode[15:14];
                end
                12'h3A0: begin
                    bus_rdata[15:0] = ch_status_cmp[143:128];
                    bus_rdata[17:16] = ch_status_mode[17:16];
                end
                12'h3A4: begin
                    bus_rdata[15:0] = ch_status_cmp[159:144];
                    bus_rdata[17:16] = ch_status_mode[19:18];
                end
                12'h3A8: begin
                    bus_rdata[15:0] = ch_status_cmp[175:160];
                    bus_rdata[17:16] = ch_status_mode[21:20];
                end
                12'h3AC: begin
                    bus_rdata[15:0] = ch_status_cmp[191:176];
                    bus_rdata[17:16] = ch_status_mode[23:22];
                end
                12'h3B0: begin
                    bus_rdata[15:0] = ch_status_cmp[207:192];
                    bus_rdata[17:16] = ch_status_mode[25:24];
                end
                12'h3B4: begin
                    bus_rdata[15:0] = ch_status_cmp[223:208];
                    bus_rdata[17:16] = ch_status_mode[27:26];
                end
                12'h3B8: begin
                    bus_rdata[15:0] = ch_status_cmp[239:224];
                    bus_rdata[17:16] = ch_status_mode[29:28];
                end
                12'h3BC: begin
                    bus_rdata[15:0] = ch_status_cmp[255:240];
                    bus_rdata[17:16] = ch_status_mode[31:30];
                end
                12'h3C0: begin
                    bus_rdata[15:0] = ch_status_cmp[271:256];
                    bus_rdata[17:16] = ch_status_mode[33:32];
                end
                12'h3C4: begin
                    bus_rdata[15:0] = ch_status_cmp[287:272];
                    bus_rdata[17:16] = ch_status_mode[35:34];
                end
                12'h3C8: begin
                    bus_rdata[15:0] = ch_status_cmp[303:288];
                    bus_rdata[17:16] = ch_status_mode[37:36];
                end
                12'h3CC: begin
                    bus_rdata[15:0] = ch_status_cmp[319:304];
                    bus_rdata[17:16] = ch_status_mode[39:38];
                end
                12'h3D0: begin
                    bus_rdata[15:0] = ch_status_cmp[335:320];
                    bus_rdata[17:16] = ch_status_mode[41:40];
                end
                12'h3D4: begin
                    bus_rdata[15:0] = ch_status_cmp[351:336];
                    bus_rdata[17:16] = ch_status_mode[43:42];
                end
                12'h3D8: begin
                    bus_rdata[15:0] = ch_status_cmp[367:352];
                    bus_rdata[17:16] = ch_status_mode[45:44];
                end
                12'h3DC: begin
                    bus_rdata[15:0] = ch_status_cmp[383:368];
                    bus_rdata[17:16] = ch_status_mode[47:46];
                end
                12'h3E0: begin
                    bus_rdata[15:0] = ch_status_cmp[399:384];
                    bus_rdata[17:16] = ch_status_mode[49:48];
                end
                12'h3E4: begin
                    bus_rdata[15:0] = ch_status_cmp[415:400];
                    bus_rdata[17:16] = ch_status_mode[51:50];
                end
                12'h3E8: begin
                    bus_rdata[15:0] = ch_status_cmp[431:416];
                    bus_rdata[17:16] = ch_status_mode[53:52];
                end
                12'h3EC: begin
                    bus_rdata[15:0] = ch_status_cmp[447:432];
                    bus_rdata[17:16] = ch_status_mode[55:54];
                end
                12'h3F0: begin
                    bus_rdata[15:0] = ch_status_cmp[463:448];
                    bus_rdata[17:16] = ch_status_mode[57:56];
                end
                12'h3F4: begin
                    bus_rdata[15:0] = ch_status_cmp[479:464];
                    bus_rdata[17:16] = ch_status_mode[59:58];
                end
                12'h3F8: begin
                    bus_rdata[15:0] = ch_status_cmp[495:480];
                    bus_rdata[17:16] = ch_status_mode[61:60];
                end
                12'h3FC: begin
                    bus_rdata[15:0] = ch_status_cmp[511:496];
                    bus_rdata[17:16] = ch_status_mode[63:62];
                end
                default: ;
            endcase
        end
    end

    // Bus signals nothing in this zone reads, read here on purpose
    wire _unused = &{1'b0, haddr[31:12], htrans[0], try_txf0, try_txf1, try_txf2, try_txf3, try_trip_rearm, try_instr_a0, try_instr_a1, try_instr_a2, try_instr_a3, try_instr_a4, try_instr_a5, try_instr_a6, try_instr_a7, try_instr_a8, try_instr_a9, try_instr_a10, try_instr_a11, try_instr_a12, try_instr_a13, try_instr_a14, try_instr_a15, try_instr_a16, try_instr_a17, try_instr_a18, try_instr_a19, try_instr_a20, try_instr_a21, try_instr_a22, try_instr_a23, try_instr_a24, try_instr_a25, try_instr_a26, try_instr_a27, try_instr_a28, try_instr_a29, try_instr_a30, try_instr_a31, try_instr_a32, try_instr_a33, try_instr_a34, try_instr_a35, try_instr_a36, try_instr_a37, try_instr_a38, try_instr_a39, try_instr_a40, try_instr_a41, try_instr_a42, try_instr_a43, try_instr_a44, try_instr_a45, try_instr_a46, try_instr_a47, try_instr_a48, try_instr_a49, try_instr_a50, try_instr_a51, try_instr_a52, try_instr_a53, try_instr_a54, try_instr_a55, try_instr_a56, try_instr_a57, try_instr_a58, try_instr_a59, try_instr_a60, try_instr_a61, try_instr_a62, try_instr_a63, try_instr_a64, try_instr_a65, try_instr_a66, try_instr_a67, try_instr_a68, try_instr_a69, try_instr_a70, try_instr_a71, try_instr_a72, try_instr_a73, try_instr_a74, try_instr_a75, try_instr_a76, try_instr_a77, try_instr_a78, try_instr_a79, try_instr_a80, try_instr_a81, try_instr_a82, try_instr_a83, try_instr_a84, try_instr_a85, try_instr_a86, try_instr_a87, try_instr_a88, try_instr_a89, try_instr_a90, try_instr_a91, try_instr_a92, try_instr_a93, try_instr_a94, try_instr_a95, try_instr_a96, try_instr_a97, try_instr_a98, try_instr_a99, try_instr_a100, try_instr_a101, try_instr_a102, try_instr_a103, try_instr_a104, try_instr_a105, try_instr_a106, try_instr_a107, try_instr_a108, try_instr_a109, try_instr_a110, try_instr_a111, try_instr_a112, try_instr_a113, try_instr_a114, try_instr_a115, try_instr_a116, try_instr_a117, try_instr_a118, try_instr_a119, try_instr_a120, try_instr_a121, try_instr_a122, try_instr_a123, try_instr_a124, try_instr_a125, try_instr_a126, try_instr_a127, try_instr_b0, try_instr_b1, try_instr_b2, try_instr_b3, try_instr_b4, try_instr_b5, try_instr_b6, try_instr_b7, try_instr_b8, try_instr_b9, try_instr_b10, try_instr_b11, try_instr_b12, try_instr_b13, try_instr_b14, try_instr_b15, try_instr_b16, try_instr_b17, try_instr_b18, try_instr_b19, try_instr_b20, try_instr_b21, try_instr_b22, try_instr_b23, try_instr_b24, try_instr_b25, try_instr_b26, try_instr_b27, try_instr_b28, try_instr_b29, try_instr_b30, try_instr_b31, try_instr_b32, try_instr_b33, try_instr_b34, try_instr_b35, try_instr_b36, try_instr_b37, try_instr_b38, try_instr_b39, try_instr_b40, try_instr_b41, try_instr_b42, try_instr_b43, try_instr_b44, try_instr_b45, try_instr_b46, try_instr_b47, try_instr_b48, try_instr_b49, try_instr_b50, try_instr_b51, try_instr_b52, try_instr_b53, try_instr_b54, try_instr_b55, try_instr_b56, try_instr_b57, try_instr_b58, try_instr_b59, try_instr_b60, try_instr_b61, try_instr_b62, try_instr_b63, try_instr_b64, try_instr_b65, try_instr_b66, try_instr_b67, try_instr_b68, try_instr_b69, try_instr_b70, try_instr_b71, try_instr_b72, try_instr_b73, try_instr_b74, try_instr_b75, try_instr_b76, try_instr_b77, try_instr_b78, try_instr_b79, try_instr_b80, try_instr_b81, try_instr_b82, try_instr_b83, try_instr_b84, try_instr_b85, try_instr_b86, try_instr_b87, try_instr_b88, try_instr_b89, try_instr_b90, try_instr_b91, try_instr_b92, try_instr_b93, try_instr_b94, try_instr_b95, try_instr_b96, try_instr_b97, try_instr_b98, try_instr_b99, try_instr_b100, try_instr_b101, try_instr_b102, try_instr_b103, try_instr_b104, try_instr_b105, try_instr_b106, try_instr_b107, try_instr_b108, try_instr_b109, try_instr_b110, try_instr_b111, try_instr_b112, try_instr_b113, try_instr_b114, try_instr_b115, try_instr_b116, try_instr_b117, try_instr_b118, try_instr_b119, try_instr_b120, try_instr_b121, try_instr_b122, try_instr_b123, try_instr_b124, try_instr_b125, try_instr_b126, try_instr_b127};

// hw-proj: GENERATE END

    // =================================================================================================================
    // Hand logic below: the engines, schedulers, channels and safety path around the generated zone above.
    // Four SMs with eight lanes each.
    // =================================================================================================================
    localparam int NSM = 4;
    localparam int NCH = 32;

    // Engine run bits: CTRL.SMn_ENABLE (order: [sw, {stop: clear}]): an illegal word, a refused shared-register write or halt clears its
    // SM's bit after a CPU write of the same clock (one rule with PSM-E). The scheduler and the prescaler of SM n run on
    // sched_run[n], the SMn_ENABLE value the CPU last WROTE: a stopped engine leaves its outputs on the scheduler.
    wire [NSM-1:0] sm_enable = {ctrl_sm3_enable, ctrl_sm2_enable, ctrl_sm1_enable, ctrl_sm0_enable};
    logic [NSM-1:0] sched_run;
    logic [31:0] timestamp;
    wire [1:0]  trip_in   = {trip1_in, trip0_in};

    // Safety configuration from the zone (locked while ARMED: gate high TRIP_STATUS.ARMED, then error)
    wire [1:0]  trip_en   = {trip1_cfg_en, trip0_cfg_en};
    wire [1:0]  trip_pol  = {trip1_cfg_pol, trip0_cfg_pol};
    wire [1:0]  async_en  = {trip1_cfg_async_en, trip0_cfg_async_en};
    wire [15:0] filter_n  = {trip1_cfg_filter_n, trip0_cfg_filter_n};
    wire [63:0] trip_mask = {trip1_mask_mask, trip0_mask_mask};
    wire [127:0] deadtime = {deadtime3_dt15, deadtime3_dt14, deadtime3_dt13, deadtime3_dt12,
                             deadtime2_dt11, deadtime2_dt10, deadtime2_dt9, deadtime2_dt8,
                             deadtime1_dt7,  deadtime1_dt6,  deadtime1_dt5, deadtime1_dt4,
                             deadtime0_dt3,  deadtime0_dt2,  deadtime0_dt1, deadtime0_dt0};

    // Per SM registers
    wire [31:0] ev_sel [NSM];
    for (genvar k = 0; k < NSM; k++) begin : g_evsel
        assign ev_sel[k] = {sm_ev_sel_sel7[4*k +: 4], sm_ev_sel_sel6[4*k +: 4], sm_ev_sel_sel5[4*k +: 4],
                            sm_ev_sel_sel4[4*k +: 4], sm_ev_sel_sel3[4*k +: 4], sm_ev_sel_sel2[4*k +: 4],
                            sm_ev_sel_sel1[4*k +: 4], sm_ev_sel_sel0[4*k +: 4]};
    end

    // Safety state
    wire [1:0]  latch;
    wire [15:0] cause;
    wire [1:0]  trip_filt;
    wire [1:0]  src_active;
    wire        trip_rearm_refused;
    wire [NCH-1:0] force_sync, force_async;
    wire        armed = ~latch[0] | ~latch[1];

    // Strobes
    wire [NSM-1:0] sm_restart  = wen_ctrl ? ctrl_sm_restart : '0;
    wire [NSM-1:0] div_restart = wen_ctrl ? ctrl_clkdiv_restart : '0;   // prescaler + period phase
    wire [NSM-1:0] fifo_clear  = wen_ctrl ? ctrl_fifo_clear : '0;
    // CTRL.ARM rearms both latches (a refusal there only sets REARM_REFUSED: CTRL holds a stored field, no ERROR);
    // TRIP_REARM names the latches and answers ERROR when refused (error line rearm_refused)
    wire [1:0] rearm_req  = (wen_ctrl & ctrl_arm) ? 2'b11
                          : (wen_trip_rearm ? trip_rearm_rearm : 2'b00);
    assign rearm_refused  = |(trip_rearm_rearm & src_active);

    // FIFO wires
    wire [NSM-1:0] tx_full, tx_empty, rx_full, rx_empty;
    wire [2:0]  tx_level [NSM];
    wire [2:0]  rx_level [NSM];
    wire [63:0] tx_head  [NSM];
    wire [63:0] rx_head  [NSM];
    wire [NSM-1:0] wen_txf = {wen_txf3, wen_txf2, wen_txf1, wen_txf0};
    wire [NSM-1:0] try_txf = {try_txf3, try_txf2, try_txf1, try_txf0};
    wire [NSM-1:0] ren_rxf = {ren_rxf3, ren_rxf2, ren_rxf1, ren_rxf0};
    wire [NSM-1:0] tx_push_bus = wen_txf & ~tx_full;
    wire [NSM-1:0] rx_pop_bus  = ren_rxf & ~rx_empty;
    assign txf0_full = tx_full[0];
    assign txf1_full = tx_full[1];
    assign txf2_full = tx_full[2];
    assign txf3_full = tx_full[3];

    // Store writes (INSTR_A0..127 for SM0/1, INSTR_B0..127 for SM2/3): refused with ERROR while an SM of the pair is
    // enabled (error lines store_a_refused / store_b_refused)
    wire [127:0] st_wen_a = {
        wen_instr_a127,
        wen_instr_a126,
        wen_instr_a125,
        wen_instr_a124,
        wen_instr_a123,
        wen_instr_a122,
        wen_instr_a121,
        wen_instr_a120,
        wen_instr_a119,
        wen_instr_a118,
        wen_instr_a117,
        wen_instr_a116,
        wen_instr_a115,
        wen_instr_a114,
        wen_instr_a113,
        wen_instr_a112,
        wen_instr_a111,
        wen_instr_a110,
        wen_instr_a109,
        wen_instr_a108,
        wen_instr_a107,
        wen_instr_a106,
        wen_instr_a105,
        wen_instr_a104,
        wen_instr_a103,
        wen_instr_a102,
        wen_instr_a101,
        wen_instr_a100,
        wen_instr_a99,
        wen_instr_a98,
        wen_instr_a97,
        wen_instr_a96,
        wen_instr_a95,
        wen_instr_a94,
        wen_instr_a93,
        wen_instr_a92,
        wen_instr_a91,
        wen_instr_a90,
        wen_instr_a89,
        wen_instr_a88,
        wen_instr_a87,
        wen_instr_a86,
        wen_instr_a85,
        wen_instr_a84,
        wen_instr_a83,
        wen_instr_a82,
        wen_instr_a81,
        wen_instr_a80,
        wen_instr_a79,
        wen_instr_a78,
        wen_instr_a77,
        wen_instr_a76,
        wen_instr_a75,
        wen_instr_a74,
        wen_instr_a73,
        wen_instr_a72,
        wen_instr_a71,
        wen_instr_a70,
        wen_instr_a69,
        wen_instr_a68,
        wen_instr_a67,
        wen_instr_a66,
        wen_instr_a65,
        wen_instr_a64,
        wen_instr_a63,
        wen_instr_a62,
        wen_instr_a61,
        wen_instr_a60,
        wen_instr_a59,
        wen_instr_a58,
        wen_instr_a57,
        wen_instr_a56,
        wen_instr_a55,
        wen_instr_a54,
        wen_instr_a53,
        wen_instr_a52,
        wen_instr_a51,
        wen_instr_a50,
        wen_instr_a49,
        wen_instr_a48,
        wen_instr_a47,
        wen_instr_a46,
        wen_instr_a45,
        wen_instr_a44,
        wen_instr_a43,
        wen_instr_a42,
        wen_instr_a41,
        wen_instr_a40,
        wen_instr_a39,
        wen_instr_a38,
        wen_instr_a37,
        wen_instr_a36,
        wen_instr_a35,
        wen_instr_a34,
        wen_instr_a33,
        wen_instr_a32,
        wen_instr_a31,
        wen_instr_a30,
        wen_instr_a29,
        wen_instr_a28,
        wen_instr_a27,
        wen_instr_a26,
        wen_instr_a25,
        wen_instr_a24,
        wen_instr_a23,
        wen_instr_a22,
        wen_instr_a21,
        wen_instr_a20,
        wen_instr_a19,
        wen_instr_a18,
        wen_instr_a17,
        wen_instr_a16,
        wen_instr_a15,
        wen_instr_a14,
        wen_instr_a13,
        wen_instr_a12,
        wen_instr_a11,
        wen_instr_a10,
        wen_instr_a9,
        wen_instr_a8,
        wen_instr_a7,
        wen_instr_a6,
        wen_instr_a5,
        wen_instr_a4,
        wen_instr_a3,
        wen_instr_a2,
        wen_instr_a1,
        wen_instr_a0};
    wire [127:0] st_wen_b = {
        wen_instr_b127,
        wen_instr_b126,
        wen_instr_b125,
        wen_instr_b124,
        wen_instr_b123,
        wen_instr_b122,
        wen_instr_b121,
        wen_instr_b120,
        wen_instr_b119,
        wen_instr_b118,
        wen_instr_b117,
        wen_instr_b116,
        wen_instr_b115,
        wen_instr_b114,
        wen_instr_b113,
        wen_instr_b112,
        wen_instr_b111,
        wen_instr_b110,
        wen_instr_b109,
        wen_instr_b108,
        wen_instr_b107,
        wen_instr_b106,
        wen_instr_b105,
        wen_instr_b104,
        wen_instr_b103,
        wen_instr_b102,
        wen_instr_b101,
        wen_instr_b100,
        wen_instr_b99,
        wen_instr_b98,
        wen_instr_b97,
        wen_instr_b96,
        wen_instr_b95,
        wen_instr_b94,
        wen_instr_b93,
        wen_instr_b92,
        wen_instr_b91,
        wen_instr_b90,
        wen_instr_b89,
        wen_instr_b88,
        wen_instr_b87,
        wen_instr_b86,
        wen_instr_b85,
        wen_instr_b84,
        wen_instr_b83,
        wen_instr_b82,
        wen_instr_b81,
        wen_instr_b80,
        wen_instr_b79,
        wen_instr_b78,
        wen_instr_b77,
        wen_instr_b76,
        wen_instr_b75,
        wen_instr_b74,
        wen_instr_b73,
        wen_instr_b72,
        wen_instr_b71,
        wen_instr_b70,
        wen_instr_b69,
        wen_instr_b68,
        wen_instr_b67,
        wen_instr_b66,
        wen_instr_b65,
        wen_instr_b64,
        wen_instr_b63,
        wen_instr_b62,
        wen_instr_b61,
        wen_instr_b60,
        wen_instr_b59,
        wen_instr_b58,
        wen_instr_b57,
        wen_instr_b56,
        wen_instr_b55,
        wen_instr_b54,
        wen_instr_b53,
        wen_instr_b52,
        wen_instr_b51,
        wen_instr_b50,
        wen_instr_b49,
        wen_instr_b48,
        wen_instr_b47,
        wen_instr_b46,
        wen_instr_b45,
        wen_instr_b44,
        wen_instr_b43,
        wen_instr_b42,
        wen_instr_b41,
        wen_instr_b40,
        wen_instr_b39,
        wen_instr_b38,
        wen_instr_b37,
        wen_instr_b36,
        wen_instr_b35,
        wen_instr_b34,
        wen_instr_b33,
        wen_instr_b32,
        wen_instr_b31,
        wen_instr_b30,
        wen_instr_b29,
        wen_instr_b28,
        wen_instr_b27,
        wen_instr_b26,
        wen_instr_b25,
        wen_instr_b24,
        wen_instr_b23,
        wen_instr_b22,
        wen_instr_b21,
        wen_instr_b20,
        wen_instr_b19,
        wen_instr_b18,
        wen_instr_b17,
        wen_instr_b16,
        wen_instr_b15,
        wen_instr_b14,
        wen_instr_b13,
        wen_instr_b12,
        wen_instr_b11,
        wen_instr_b10,
        wen_instr_b9,
        wen_instr_b8,
        wen_instr_b7,
        wen_instr_b6,
        wen_instr_b5,
        wen_instr_b4,
        wen_instr_b3,
        wen_instr_b2,
        wen_instr_b1,
        wen_instr_b0};
    logic [6:0] st_waddr_a, st_waddr_b;
    always_comb begin
        st_waddr_a = 7'd0;
        st_waddr_b = 7'd0;
        for (int k = 0; k < 128; k++) begin
            if (st_wen_a[k]) st_waddr_a = 7'(k);
            if (st_wen_b[k]) st_waddr_b = 7'(k);
        end
    end
    assign store_a_refused = |sm_enable[1:0];
    assign store_b_refused = |sm_enable[3:2];
    wire st_wr_ok_a = (|st_wen_a) & ~store_a_refused;
    wire st_wr_ok_b = (|st_wen_b) & ~store_b_refused;

    // SM side wires (declared here, driven by the instances)
    wire [NSM-1:0] illegal_stop, halt_stop, stalled, timeout_f;
    wire [31:0] cur_instr  [NSM];
    wire [2:0]  stall_code [NSM];
    wire [7:0]  last_match [NSM];
    wire [15:0] tcnt       [NSM];
    wire [255:0] regs      [NSM];
    wire [7:0]  ev_pending [NSM];
    wire [7:0]  ev_merged  [NSM];
    wire [NSM-1:0] irqf_set, irqf_clr;
    wire [2:0]  irqf_num   [NSM];
    wire [15:0] counter    [NSM];
    wire [15:0] period_a   [NSM];
    wire [15:0] adc_a      [NSM];
    wire [NSM-1:0] boundary, commit_applied, pending_v, overrun, missed_trip, missed_flag, sched_load, sched_take;
    wire [7:0]  missed_cnt [NSM];
    wire [NSM-1:0] tick;
    wire [NCH-1:0] lvl_q, oe_q;
    wire [16*NCH-1:0] cmp_a;
    wire [2*NCH-1:0]  mode_a;
    // The stage bus of every SM, packed for the channels
    wire [NSM-1:0]    stage_we;
    wire [4*NSM-1:0]  stage_slot;
    wire [64*NSM-1:0] stage_val;
    wire [16*NSM-1:0] counter_v;
    for (genvar k = 0; k < NSM; k++) begin : g_cnt
        assign counter_v[16*k +: 16] = counter[k];
    end

    wire [NCH-1:0] direct_level, direct_oe;
    wire [31:0] ch_cfg_direct;
    assign ch_cfg_direct[0 +: 1] = ch0_cfg_direct;
    assign ch_cfg_direct[1 +: 1] = ch1_cfg_direct;
    assign ch_cfg_direct[2 +: 1] = ch2_cfg_direct;
    assign ch_cfg_direct[3 +: 1] = ch3_cfg_direct;
    assign ch_cfg_direct[4 +: 1] = ch4_cfg_direct;
    assign ch_cfg_direct[5 +: 1] = ch5_cfg_direct;
    assign ch_cfg_direct[6 +: 1] = ch6_cfg_direct;
    assign ch_cfg_direct[7 +: 1] = ch7_cfg_direct;
    assign ch_cfg_direct[8 +: 1] = ch8_cfg_direct;
    assign ch_cfg_direct[9 +: 1] = ch9_cfg_direct;
    assign ch_cfg_direct[10 +: 1] = ch10_cfg_direct;
    assign ch_cfg_direct[11 +: 1] = ch11_cfg_direct;
    assign ch_cfg_direct[12 +: 1] = ch12_cfg_direct;
    assign ch_cfg_direct[13 +: 1] = ch13_cfg_direct;
    assign ch_cfg_direct[14 +: 1] = ch14_cfg_direct;
    assign ch_cfg_direct[15 +: 1] = ch15_cfg_direct;
    assign ch_cfg_direct[16 +: 1] = ch16_cfg_direct;
    assign ch_cfg_direct[17 +: 1] = ch17_cfg_direct;
    assign ch_cfg_direct[18 +: 1] = ch18_cfg_direct;
    assign ch_cfg_direct[19 +: 1] = ch19_cfg_direct;
    assign ch_cfg_direct[20 +: 1] = ch20_cfg_direct;
    assign ch_cfg_direct[21 +: 1] = ch21_cfg_direct;
    assign ch_cfg_direct[22 +: 1] = ch22_cfg_direct;
    assign ch_cfg_direct[23 +: 1] = ch23_cfg_direct;
    assign ch_cfg_direct[24 +: 1] = ch24_cfg_direct;
    assign ch_cfg_direct[25 +: 1] = ch25_cfg_direct;
    assign ch_cfg_direct[26 +: 1] = ch26_cfg_direct;
    assign ch_cfg_direct[27 +: 1] = ch27_cfg_direct;
    assign ch_cfg_direct[28 +: 1] = ch28_cfg_direct;
    assign ch_cfg_direct[29 +: 1] = ch29_cfg_direct;
    assign ch_cfg_direct[30 +: 1] = ch30_cfg_direct;
    assign ch_cfg_direct[31 +: 1] = ch31_cfg_direct;

    wire [63:0] ch_cfg_safe;
    assign ch_cfg_safe[0 +: 2] = ch0_cfg_safe;
    assign ch_cfg_safe[2 +: 2] = ch1_cfg_safe;
    assign ch_cfg_safe[4 +: 2] = ch2_cfg_safe;
    assign ch_cfg_safe[6 +: 2] = ch3_cfg_safe;
    assign ch_cfg_safe[8 +: 2] = ch4_cfg_safe;
    assign ch_cfg_safe[10 +: 2] = ch5_cfg_safe;
    assign ch_cfg_safe[12 +: 2] = ch6_cfg_safe;
    assign ch_cfg_safe[14 +: 2] = ch7_cfg_safe;
    assign ch_cfg_safe[16 +: 2] = ch8_cfg_safe;
    assign ch_cfg_safe[18 +: 2] = ch9_cfg_safe;
    assign ch_cfg_safe[20 +: 2] = ch10_cfg_safe;
    assign ch_cfg_safe[22 +: 2] = ch11_cfg_safe;
    assign ch_cfg_safe[24 +: 2] = ch12_cfg_safe;
    assign ch_cfg_safe[26 +: 2] = ch13_cfg_safe;
    assign ch_cfg_safe[28 +: 2] = ch14_cfg_safe;
    assign ch_cfg_safe[30 +: 2] = ch15_cfg_safe;
    assign ch_cfg_safe[32 +: 2] = ch16_cfg_safe;
    assign ch_cfg_safe[34 +: 2] = ch17_cfg_safe;
    assign ch_cfg_safe[36 +: 2] = ch18_cfg_safe;
    assign ch_cfg_safe[38 +: 2] = ch19_cfg_safe;
    assign ch_cfg_safe[40 +: 2] = ch20_cfg_safe;
    assign ch_cfg_safe[42 +: 2] = ch21_cfg_safe;
    assign ch_cfg_safe[44 +: 2] = ch22_cfg_safe;
    assign ch_cfg_safe[46 +: 2] = ch23_cfg_safe;
    assign ch_cfg_safe[48 +: 2] = ch24_cfg_safe;
    assign ch_cfg_safe[50 +: 2] = ch25_cfg_safe;
    assign ch_cfg_safe[52 +: 2] = ch26_cfg_safe;
    assign ch_cfg_safe[54 +: 2] = ch27_cfg_safe;
    assign ch_cfg_safe[56 +: 2] = ch28_cfg_safe;
    assign ch_cfg_safe[58 +: 2] = ch29_cfg_safe;
    assign ch_cfg_safe[60 +: 2] = ch30_cfg_safe;
    assign ch_cfg_safe[62 +: 2] = ch31_cfg_safe;

    wire [11:0] sm_io_cfg_side_base;
    assign sm_io_cfg_side_base[0 +: 3] = sm0_io_cfg_side_base;
    assign sm_io_cfg_side_base[3 +: 3] = sm1_io_cfg_side_base;
    assign sm_io_cfg_side_base[6 +: 3] = sm2_io_cfg_side_base;
    assign sm_io_cfg_side_base[9 +: 3] = sm3_io_cfg_side_base;

    wire [11:0] sm_io_cfg_side_count;
    assign sm_io_cfg_side_count[0 +: 3] = sm0_io_cfg_side_count;
    assign sm_io_cfg_side_count[3 +: 3] = sm1_io_cfg_side_count;
    assign sm_io_cfg_side_count[6 +: 3] = sm2_io_cfg_side_count;
    assign sm_io_cfg_side_count[9 +: 3] = sm3_io_cfg_side_count;

    wire [3:0] sm_io_cfg_in_right;
    assign sm_io_cfg_in_right[0 +: 1] = sm0_io_cfg_in_right;
    assign sm_io_cfg_in_right[1 +: 1] = sm1_io_cfg_in_right;
    assign sm_io_cfg_in_right[2 +: 1] = sm2_io_cfg_in_right;
    assign sm_io_cfg_in_right[3 +: 1] = sm3_io_cfg_in_right;

    wire [3:0] sm_io_cfg_out_right;
    assign sm_io_cfg_out_right[0 +: 1] = sm0_io_cfg_out_right;
    assign sm_io_cfg_out_right[1 +: 1] = sm1_io_cfg_out_right;
    assign sm_io_cfg_out_right[2 +: 1] = sm2_io_cfg_out_right;
    assign sm_io_cfg_out_right[3 +: 1] = sm3_io_cfg_out_right;

    wire [11:0] sm_io_cfg_out_base;
    assign sm_io_cfg_out_base[0 +: 3] = sm0_io_cfg_out_base;
    assign sm_io_cfg_out_base[3 +: 3] = sm1_io_cfg_out_base;
    assign sm_io_cfg_out_base[6 +: 3] = sm2_io_cfg_out_base;
    assign sm_io_cfg_out_base[9 +: 3] = sm3_io_cfg_out_base;

    wire [11:0] sm_io_cfg_in_base;
    assign sm_io_cfg_in_base[0 +: 3] = sm0_io_cfg_in_base;
    assign sm_io_cfg_in_base[3 +: 3] = sm1_io_cfg_in_base;
    assign sm_io_cfg_in_base[6 +: 3] = sm2_io_cfg_in_base;
    assign sm_io_cfg_in_base[9 +: 3] = sm3_io_cfg_in_base;


    // IRQ flags (zone, w1c order: [sw, sm0_clr .. sm3_clr, frc, sm0_set .. sm3_set], owner 2026-12-02): the bus W1C, then
    // the SMs' clears, then IRQ_FORCE and the SMs' sets (any set wins); one writer per source wire
    function automatic logic [7:0] onehot8(input logic [2:0] k);
        onehot8 = 8'h01 << k;
    endfunction
    assign irq_flags_frc     = wen_irq_force ? irq_force_flags : 8'h00;
    assign irq_flags_sm0_clr = irqf_clr[0] ? onehot8(irqf_num[0]) : 8'h00;
    assign irq_flags_sm0_set = irqf_set[0] ? onehot8(irqf_num[0]) : 8'h00;
    assign irq_flags_sm1_clr = irqf_clr[1] ? onehot8(irqf_num[1]) : 8'h00;
    assign irq_flags_sm1_set = irqf_set[1] ? onehot8(irqf_num[1]) : 8'h00;
    assign irq_flags_sm2_clr = irqf_clr[2] ? onehot8(irqf_num[2]) : 8'h00;
    assign irq_flags_sm2_set = irqf_set[2] ? onehot8(irqf_num[2]) : 8'h00;
    assign irq_flags_sm3_clr = irqf_clr[3] ? onehot8(irqf_num[3]) : 8'h00;
    assign irq_flags_sm3_set = irqf_set[3] ? onehot8(irqf_num[3]) : 8'h00;

    // CTRL.SMn_ENABLE (order: [sw, {stop: clear}], one field per SM, owner 2026-12-02): the clear is the last tier, so a
    // stop (illegal word, refused shared-register write or halt) clears its SM's bit after a write of the same clock
    wire [NSM-1:0] sm_stop = illegal_stop | halt_stop;
    assign ctrl_sm0_enable_stop = sm_stop[0];
    assign ctrl_sm1_enable_stop = sm_stop[1];
    assign ctrl_sm2_enable_stop = sm_stop[2];
    assign ctrl_sm3_enable_stop = sm_stop[3];

    // FDEBUG sticky bits (zone w1c, an event of the same clock wins); MERGED reads the event units
    assign fdebug_illegal_set = illegal_stop;
    assign fdebug_halted_set  = halt_stop;
    assign fdebug_merged_rdata = {|ev_merged[3], |ev_merged[2], |ev_merged[1], |ev_merged[0]};
    // TXOVER: a push to a full FIFO is refused by the zone (ERROR, no wen_txf): its write attempt try_txf (BUG-0269)
    assign fdebug_txover_set  = try_txf & tx_full;
    assign fdebug_rxunder_set = ren_rxf & rx_empty;
    // REARM_REFUSED (req-psml-34, both forms): CTRL.ARM refused in the trip block (trip_rearm_refused), or a TRIP_REARM
    // write refused by the zone (ERROR, no wen_trip_rearm): its write attempt try_trip_rearm with the line high (BUG-0236;
    // hw-proj adr/zone-strobe/: try_<reg> may feed a flop, never the error line itself)
    assign trip_status_rearm_refused_set = trip_rearm_refused | (try_trip_rearm & rearm_refused);

    // Timestamp (the pin-clock-lost event line is rcc0.lost_evt[0] now, hw-proj clock events)
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            timestamp      <= 32'h0;
            sched_run      <= '0;
        end else begin
            timestamp      <= timestamp + 32'd1;
            if (wen_ctrl)
                sched_run  <= bus_wdata[NSM-1:0];
        end
    end

    // ===================================================================
    // Program stores: A (SM0, SM1) and B (SM2, SM3), 128 x 32, two read ports each
    wire [6:0]  pc [NSM];
    wire [63:0] st_rd_data_a, st_rd_data_b;

    psm_store #(.W(32), .DEPTH(128), .AW(7), .RPORTS(2)) u_store_a (
        .clk     (clk),
        .rst_n   (rst_n),
        .wr_en   (st_wr_ok_a),
        .wr_addr (st_waddr_a),
        .wr_data (bus_wdata),
        .rd_addr ({pc[1], pc[0]}),
        .rd_data (st_rd_data_a)
    );
    psm_store #(.W(32), .DEPTH(128), .AW(7), .RPORTS(2)) u_store_b (
        .clk     (clk),
        .rst_n   (rst_n),
        .wr_en   (st_wr_ok_b),
        .wr_addr (st_waddr_b),
        .wr_data (bus_wdata),
        .rd_addr ({pc[3], pc[2]}),
        .rd_data (st_rd_data_b)
    );
    wire [31:0] st_word [NSM];
    assign st_word[0] = st_rd_data_a[31:0];
    assign st_word[1] = st_rd_data_a[63:32];
    assign st_word[2] = st_rd_data_b[31:0];
    assign st_word[3] = st_rd_data_b[63:32];

    // ===================================================================
    // Inhibit sources
    wire src_dbg     = |(dbg_halt & dbg_halt_dbg_inhibit);
    wire src_illegal = inhibit_cfg_illegal_en & (|fdebug_illegal);
    wire src_missed  = |missed_trip;                                  // combinational: the event clock (req-psml-33)
    wire src_sw_ev      = wen_inhibit_sw & bus_wdata[0];                 // the clock the INHIBIT_SW write of 1 completes
    wire src_illegal_ev = inhibit_cfg_illegal_en & (|illegal_stop);      // the clock the illegal word executes

    psm_l_trip u_trip (
        .clk           (clk),
        .rst_n         (rst_n),
        .trip_in       (trip_in),
        .trip_en       (trip_en),
        .trip_pol      (trip_pol),
        .async_en      (async_en),
        .filter_n      (filter_n),
        .trip_mask     (trip_mask),
        .src_sw        (inhibit_sw_inhibit),
        .src_dbg       (src_dbg),
        .src_illegal   (src_illegal),
        .src_missed    (src_missed),
        .src_sw_ev     (src_sw_ev),
        .src_illegal_ev(src_illegal_ev),
        .clk_lost      (clk_lost),
        .clk_lost_en   (inhibit_cfg_clk_lost_en),
        .src_ml        (ml_trip & inhibit_cfg_ml_en),
        .rearm         (rearm_req),
        .latch         (latch),
        .cause         (cause),
        .tripped       (tripped),
        .rearm_refused (trip_rearm_refused),
        .src_active    (src_active),
        .trip_filt     (trip_filt),
        .force_sync    (force_sync),
        .force_async   (force_async)
    );
    assign tripped_any = tripped[0] | tripped[1];

    // Period-wrap local lines 9-12, registered (owner fold 2026-12-01: +1 clock, so the event units see a flop)
    logic [NSM-1:0] boundary_q;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) boundary_q <= '0;
        else        boundary_q <= boundary;
    end

    // ===================================================================
    // Per SM: divider, FIFOs, event unit, scheduler, engine
    wire [31:0] status_w [NSM];
    wire [NSM-1:0] wen_ev_status    = {wen_sm3_ev_status, wen_sm2_ev_status, wen_sm1_ev_status, wen_sm0_ev_status};
    wire [NSM-1:0] wen_sched_status = {wen_sm3_sched_status, wen_sm2_sched_status, wen_sm1_sched_status, wen_sm0_sched_status};
    wire [NSM-1:0] wen_capture_cmd = {wen_sm3_capture_cmd, wen_sm2_capture_cmd, wen_sm1_capture_cmd, wen_sm0_capture_cmd};

    // Pulse event lines count every high cycle. Level lines trigger on a rising edge.
    logic [7:0] capture_event_prev;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            capture_event_prev <= '0;
        else
            capture_event_prev <= evch[8:1];
    end
    wire [7:0] capture_events = evch[8:1] & ~(evch_level[8:1] & capture_event_prev);

    genvar n;
    generate
        for (n = 0; n < NSM; n++) begin : g_sm
            // ------------------------------------------------ prescaler
            psm_div #(.INT_W(8), .FRAC_W(0)) u_div (
                .clk      (clk),
                .rst_n    (rst_n),
                .en       (sched_run[n]),
                .restart  (div_restart[n]),
                .div_int  (sm_prescale_div[8*n +: 8]),
                .div_frac (1'b0),
                .tick     (tick[n])
            );

            // ------------------------------------------------ FIFOs
            wire [1:0]  sm_tx_pop, sm_rx_push;
            wire [63:0] sm_rx_data;

            psm_l_wide_fifo u_txf (
                .clk(clk), .rst_n(rst_n), .clear(fifo_clear[n]),
                .push_words({1'b0, tx_push_bus[n]}), .push_data({32'b0, bus_wdata}),
                .pop_words(sm_tx_pop), .pop_data(tx_head[n]), .level(tx_level[n])
            );
            psm_l_wide_fifo u_rxf (
                .clk(clk), .rst_n(rst_n), .clear(fifo_clear[n]),
                .push_words(sm_rx_push), .push_data(sm_rx_data),
                .pop_words({1'b0, rx_pop_bus[n]}), .pop_data(rx_head[n]), .level(rx_level[n])
            );

            assign tx_empty[n] = (tx_level[n] == 0);
            assign tx_full[n] = (tx_level[n] == 4);
            assign rx_empty[n] = (rx_level[n] == 0);
            assign rx_full[n] = (rx_level[n] == 4);

            // ------------------------------------------------ events
            // Local lines, fixed slot selects (pulse lines, one clock each, all from flops):
            // 9 own period wrap, 10 / 11 / 12 the period wrap of SM n+1 / n+2 / n+3 (mod 4) (all registered, +1 clock
            // after the wrap), 13 own commit applied, 14 trip latch 0 set, 15 trip latch 1 set.
            wire [7:1]  loc_line = { tripped[1], tripped[0], commit_applied[n],
                                     boundary_q[(n + 3) % NSM], boundary_q[(n + 2) % NSM], boundary_q[(n + 1) % NSM],
                                     boundary_q[n] };

            wire       sm_consume;
            wire [7:0] sm_consume_mask;
            wire [7:0] merged_clr = (wen_fdebug && fdebug_merged[n]) ? 8'hFF :
                                    (wen_ev_status[n] ? sm_ev_status_merged[8*n +: 8] : 8'h00);

            psm_event_unit #(.NCH(8), .SLOTS(8), .SELW(4)) u_ev (
                .clk          (clk),
                .rst_n        (rst_n),
                .evch         (evch[8:1]),
                .evch_level   (evch_level[8:1]),
                .local_ev     (loc_line),
                .local_level  (7'd0),
                .slot_en      (sm_ev_en_en[8*n +: 8]),
                .slot_sel     (ev_sel[n]),
                .pending      (ev_pending[n]),
                .consume      (sm_consume),
                .consume_mask (sm_consume_mask),
                .merged       (ev_merged[n]),
                .merged_clr   (merged_clr)
            );

            // ------------------------------------------------ scheduler
            wire        sm_stage_we, sm_commit;
            wire [3:0]  sm_stage_slot;
            wire [63:0] sm_stage_val;
            wire        ovr_clr = wen_sched_status[n] & sm_sched_status_overrun[n];
            wire        mis_clr = wen_sched_status[n] & sm_sched_status_missed_update[n];
            assign stage_we[n]            = sm_stage_we;
            assign stage_slot[4*n +: 4]   = sm_stage_slot;
            assign stage_val[64*n +: 64]  = sm_stage_val;

            psm_l_sched u_sched (
                .clk            (clk),
                .rst_n          (rst_n),
                .en             (sched_run[n]),
                .restart        (div_restart[n]),
                .tick           (tick[n]),
                .stage_we       (sm_stage_we),
                .stage_slot     (sm_stage_slot),
                .stage_val      (sm_stage_val[15:0]),
                .commit         (sm_commit),
                .missed_en      (inhibit_cfg_missed_en[n]),
                .missed_k       (inhibit_cfg_missed_k),
                .overrun_clr    (ovr_clr),
                .missed_clr     (mis_clr),
                .counter        (counter[n]),
                .period_a       (period_a[n]),
                .adc_a          (adc_a[n]),
                .boundary       (boundary[n]),
                .load           (sched_load[n]),
                .take           (sched_take[n]),
                .commit_applied (commit_applied[n]),
                .pending_v      (pending_v[n]),
                .overrun        (overrun[n]),
                .adc_trig       (adc_trig[n]),
                .missed_trip    (missed_trip[n]),
                .missed_flag    (missed_flag[n]),
                .missed_cnt     (missed_cnt[n])
            );

            // ------------------------------------------------ engine
            // status word for `mov rd, status`: [15:8] the scheduled local lanes, [5] armed, [4:3] latches,
            // [2] overrun, [1] commit pending, [0] timeout
            assign status_w[n] = {16'b0, ~ch_cfg_direct[8*n +: 8],
                                   2'b00, armed, latch,
                                   overrun[n], pending_v[n], timeout_f[n] };

            wire [7:0] capture_lanes = capture_pins[8*n +: 8];
            wire [4:0] capture_source = sm_capture_sel_source[5*n +: 5];
            logic [7:0] capture_prev;
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n)
                    capture_prev <= '0;
                else
                    capture_prev <= capture_lanes;
            end
            wire [7:0] capture_rise = capture_lanes & ~capture_prev;
            wire [7:0] capture_fall = ~capture_lanes & capture_prev;
            // boundary_q and adc_trig are registered alongside the updated counter.
            wire [31:0] capture_sources = {6'b0, capture_events, adc_trig[n],
                                            boundary_q[n], capture_fall, capture_rise};
            wire [31:0] capture_result;

            psm_l_sm #(.DEPTH(128)) u_sm (
                .clk             (clk),
                .rst_n           (rst_n),
                .run             (sm_enable[n]),
                .restart         (sm_restart[n]),
                .tick            (tick[n]),
                .pc_o            (pc[n]),
                .instr_in        (st_word[n]),
                .tx_level        (fifo_clear[n] ? 3'd0 : tx_level[n]),
                .tx_data         (tx_head[n]),
                .tx_pop          (sm_tx_pop),
                .rx_room         (fifo_clear[n] ? 3'd0 : (3'd4 - rx_level[n])),
                .rx_push         (sm_rx_push),
                .rx_data         (sm_rx_data),
                .ev_pending      (ev_pending[n]),
                .ev_consume      (sm_consume),
                .ev_consume_mask (sm_consume_mask),
                .stage_we        (sm_stage_we),
                .stage_slot      (sm_stage_slot),
                .stage_val       (sm_stage_val),
                .commit          (sm_commit),
                .direct_mask     (ch_cfg_direct[8*n +: 8]),
                .side_base       (sm_io_cfg_side_base[3*n +: 3]),
                .side_count      (sm_io_cfg_side_count[3*n +: 3]),
                .in_right        (sm_io_cfg_in_right[n]),
                .out_right       (sm_io_cfg_out_right[n]),
                .in_base         (sm_io_cfg_in_base[3*n +: 3]),
                .out_base        (sm_io_cfg_out_base[3*n +: 3]),
                .direct_out      (direct_level[8*n +: 8]),
                .direct_oe       (direct_oe[8*n +: 8]),
                .src_counter     (counter[n]),
                .src_status      (status_w[n]),
                .src_timestamp   (timestamp),
                .src_levels      (lvl_q),
                .src_forced      (force_sync),
                .src_oe          (oe_q),
                .capture_pins    (capture_lanes),
                .capture_trigger (capture_sources[capture_source]),
                .capture_bus_cmd (wen_capture_cmd[n] ? sm_capture_cmd_command[2*n +: 2] : 2'd0),
                .capture_result  (capture_result),
                .irqf_set        (irqf_set[n]),
                .irqf_clr        (irqf_clr[n]),
                .irqf_num        (irqf_num[n]),
                .emit            (emit[4*n +: 4]),
                .mb_wr_req       (mb_wr_req[n]),
                .mb_wr_idx       (mb_wr_idx[3*n +: 3]),
                .mb_wr_data      (mb_wr_data[32*n +: 32]),
                .mb_wr_err       (mb_wr_err[n]),
                .mb_rd_idx       (mb_rd_idx[3*n +: 3]),
                .mb_rd_data      (mb_rd_data[32*n +: 32]),
                .illegal_stop    (illegal_stop[n]),
                .halt_stop       (halt_stop[n]),
                .instr_o         (cur_instr[n]),
                .stall_code      (stall_code[n]),
                .stalled         (stalled[n]),
                .last_match      (last_match[n]),
                .timeout_f       (timeout_f[n]),
                .tcnt_o          (tcnt[n]),
                .regs_o          (regs[n])
            );

            // ------------------------------------------------ register read values of this SM
            assign sm_addr_pc[7*n +: 7]                  = pc[n];
            assign sm_instr_value[32*n +: 32]            = cur_instr[n];
            assign sm_dbg_state_stall[3*n +: 3]          = stall_code[n];
            assign sm_ev_status_pending[8*n +: 8]        = ev_pending[n];
            assign sm_ev_status_merged_rdata[8*n +: 8]   = ev_merged[n];
            assign sm_last_match_match[8*n +: 8]         = last_match[n];
            assign sm_last_match_timeout[n]              = timeout_f[n];
            assign sm_sched_status_commit_pending[n]     = pending_v[n];
            assign sm_sched_status_overrun_rdata[n]      = overrun[n];
            assign sm_sched_status_missed_update_rdata[n] = missed_flag[n];
            assign sm_sched_status_running[n]            = sched_run[n];
            assign sm_sched_status_missed[8*n +: 8]      = missed_cnt[n];
            assign sm_counter_value[16*n +: 16]          = counter[n];
            assign sm_period_value[16*n +: 16]           = period_a[n];
            assign sm_adc_phase_value[16*n +: 16]        = adc_a[n];
            assign sm_dbg_x_value[32*n +: 32]            = regs[n][64*0 +: 32];
            assign sm_dbg_x_hi_value[32*n +: 32]           = regs[n][64*0+32 +: 32];
            assign sm_dbg_y_value[32*n +: 32]            = regs[n][64*1 +: 32];
            assign sm_dbg_y_hi_value[32*n +: 32]           = regs[n][64*1+32 +: 32];
            assign sm_dbg_r2_value[32*n +: 32]           = regs[n][64*2 +: 32];
            assign sm_dbg_r2_hi_value[32*n +: 32]           = regs[n][64*2+32 +: 32];
            assign sm_dbg_r3_value[32*n +: 32]           = regs[n][64*3 +: 32];
            assign sm_dbg_r3_hi_value[32*n +: 32]           = regs[n][64*3+32 +: 32];
            assign sm_tcnt_value[16*n +: 16]             = tcnt[n];
            assign sm_capture_data_pins[8*n +: 8]       = capture_result[7:0];
            assign sm_capture_data_phase[16*n +: 16]    = capture_result[23:8];
            assign sm_capture_data_armed[n]             = capture_result[29];
            assign sm_capture_data_overrun[n]           = capture_result[30];
            assign sm_capture_data_valid[n]             = capture_result[31];
        end
    endgenerate

    // ===================================================================
    // Output stage: the 32 lanes with per-lane selection and common safety override
    psm_l_chan #(.NCH(NCH), .NSM(NSM)) u_chan (
        .clk         (clk),
        .rst_n       (rst_n),
        .direct_mask (ch_cfg_direct),
        .direct_level(direct_level),
        .direct_oe   (direct_oe),
        .safe        (ch_cfg_safe),
        .stage_we    (stage_we),
        .stage_slot  (stage_slot),
        .stage_val   (stage_val),
        .load        (sched_load),
        .take        (sched_take),
        .counter     (counter_v),
        .tick        (tick),
        .pair_en     (pair_pair),
        .dt          (deadtime),
        .force_sync  (force_sync),
        .force_async (force_async),
        .ch_out      (ch_out),
        .ch_oe       (ch_oe),
        .lvl_q       (lvl_q),
        .oe_q        (oe_q),
        .cmp_a       (cmp_a),
        .mode_a      (mode_a)
    );
    assign ch_status_cmp  = cmp_a;
    assign ch_status_mode = mode_a;

    // ===================================================================
    // DREQ: TX not full, RX not empty (bit 2n / 2n+1)
    for (genvar k = 0; k < NSM; k++) begin : g_dreq
        assign dreq[2*k]   = ~tx_full[k];
        assign dreq[2*k+1] = ~rx_empty[k];
    end

    // ===================================================================
    // Interrupts. Every source is a level (the sticky state lives at the source; clear it there). 40 sources in two
    // words: INTR bits 0-3 RX not empty SM n, 4-7 TX not full, 8-15 IRQ flags 0-7, 16-19 illegal (FDEBUG), 20-23 halted,
    // 24-27 event MERGED, 28-31 commit overrun; INTR2 bits 0-1 trip latch 0/1 set, 4-7 missed update (sticky
    // SCHED_STATUS.MISSED_UPDATE). The psm_irq vector is {INTR2[7:0], INTR[31:0]}.
    localparam int NIRQ = 40;
    wire [NIRQ-1:0] irq_src = { missed_flag, 2'b00, latch,
                                overrun,
                                |ev_merged[3], |ev_merged[2], |ev_merged[1], |ev_merged[0],
                                fdebug_halted,
                                fdebug_illegal,
                                irq_flags,
                                ~tx_full,
                                ~rx_empty };
    wire [NIRQ-1:0] intr_v, ints0, ints1;

    function automatic logic [NIRQ-1:0] ivec(input logic [3:0] rxne, input logic [3:0] txnf, input logic [7:0] flag,
                                             input logic [3:0] ill, input logic [3:0] hlt, input logic [3:0] mrg,
                                             input logic [3:0] ovr, input logic [1:0] trp, input logic [3:0] mis);
        ivec = {mis, 2'b00, trp, ovr, mrg, hlt, ill, flag, txnf, rxne};
    endfunction

    psm_irq #(.N(NIRQ)) u_irq (
        .clk       (clk),
        .rst_n     (rst_n),
        .set       ('0),
        .level_src (irq_src),
        .w1c       ('0),
        .inte0     (ivec(irq_inte_rxnempty[3:0], irq_inte_txnfull[3:0], irq_inte_flag[7:0], irq_inte_illegal[3:0],
                         irq_inte_halted[3:0], irq_inte_merged[3:0], irq_inte_overrun[3:0], irq_inte2_tripped[1:0],
                         irq_inte2_missed_update[3:0])),
        .inte1     (ivec(irq_inte_rxnempty[7:4], irq_inte_txnfull[7:4], irq_inte_flag[15:8], irq_inte_illegal[7:4],
                         irq_inte_halted[7:4], irq_inte_merged[7:4], irq_inte_overrun[7:4], irq_inte2_tripped[3:2],
                         irq_inte2_missed_update[7:4])),
        .intf0     (ivec(irq_intf_rxnempty[3:0], irq_intf_txnfull[3:0], irq_intf_flag[7:0], irq_intf_illegal[3:0],
                         irq_intf_halted[3:0], irq_intf_merged[3:0], irq_intf_overrun[3:0], irq_intf2_tripped[1:0],
                         irq_intf2_missed_update[3:0])),
        .intf1     (ivec(irq_intf_rxnempty[7:4], irq_intf_txnfull[7:4], irq_intf_flag[15:8], irq_intf_illegal[7:4],
                         irq_intf_halted[7:4], irq_intf_merged[7:4], irq_intf_overrun[7:4], irq_intf2_tripped[3:2],
                         irq_intf2_missed_update[7:4])),
        .intr      (intr_v),
        .ints0     (ints0),
        .ints1     (ints1),
        .irq0      (irq0),
        .irq1      (irq1)
    );
    assign intr_rxnempty = intr_v[3:0];
    assign intr_txnfull  = intr_v[7:4];
    assign intr_flag     = intr_v[15:8];
    assign intr_illegal  = intr_v[19:16];
    assign intr_halted   = intr_v[23:20];
    assign intr_merged   = intr_v[27:24];
    assign intr_overrun  = intr_v[31:28];
    assign intr2_tripped       = intr_v[33:32];
    assign intr2_missed_update = intr_v[39:36];
    assign irq_ints_rxnempty = {ints1[3:0],   ints0[3:0]};
    assign irq_ints_txnfull  = {ints1[7:4],   ints0[7:4]};
    assign irq_ints_flag     = {ints1[15:8],  ints0[15:8]};
    assign irq_ints_illegal  = {ints1[19:16], ints0[19:16]};
    assign irq_ints_halted   = {ints1[23:20], ints0[23:20]};
    assign irq_ints_merged   = {ints1[27:24], ints0[27:24]};
    assign irq_ints_overrun  = {ints1[31:28], ints0[31:28]};
    assign irq_ints2_tripped       = {ints1[33:32], ints0[33:32]};
    assign irq_ints2_missed_update = {ints1[39:36], ints0[39:36]};

    // ===================================================================
    // Frame read values
    assign fstat_rxfull  = rx_full;
    assign fstat_rxempty = rx_empty;
    assign fstat_txfull  = tx_full;
    assign fstat_txempty = tx_empty;
    assign flevel_tx0 = {1'b0, tx_level[0]};
    assign flevel_rx0 = {1'b0, rx_level[0]};
    assign flevel_tx1 = {1'b0, tx_level[1]};
    assign flevel_rx1 = {1'b0, rx_level[1]};
    assign flevel_tx2 = {1'b0, tx_level[2]};
    assign flevel_rx2 = {1'b0, rx_level[2]};
    assign flevel_tx3 = {1'b0, tx_level[3]};
    assign flevel_rx3 = {1'b0, rx_level[3]};
    assign rxf0_value = rx_empty[0] ? 32'h0 : rx_head[0][31:0];
    assign rxf1_value = rx_empty[1] ? 32'h0 : rx_head[1][31:0];
    assign rxf2_value = rx_empty[2] ? 32'h0 : rx_head[2][31:0];
    assign rxf3_value = rx_empty[3] ? 32'h0 : rx_head[3][31:0];
    assign dbg_halt_halted        = dbg_halt;
    assign timestamp_value        = timestamp;
    assign trip_status_latch      = latch;
    assign trip_status_trip_level = trip_filt;
    assign trip_status_src_active = src_active;
    assign trip_status_armed      = armed;
    assign trip_cause_cause0      = cause[7:0];
    assign trip_cause_cause1      = cause[15:8];
    assign ch_level_level         = lvl_q;
    assign ch_oe_oe               = oe_q;
    assign ch_forced_forced       = force_sync;

    /* verilator lint_off UNUSEDSIGNAL */
    wire _unused_hand = &{1'b0, evch[0], evch_level[0], intr_v[35:34], ints0[35:34], ints1[35:34],
                          instr_a0_instr, instr_a1_instr, instr_a2_instr, instr_a3_instr, instr_a4_instr, instr_a5_instr, instr_a6_instr, instr_a7_instr, instr_a8_instr, instr_a9_instr, instr_a10_instr, instr_a11_instr, instr_a12_instr, instr_a13_instr, instr_a14_instr, instr_a15_instr, instr_a16_instr, instr_a17_instr, instr_a18_instr, instr_a19_instr, instr_a20_instr, instr_a21_instr, instr_a22_instr, instr_a23_instr, instr_a24_instr, instr_a25_instr, instr_a26_instr, instr_a27_instr, instr_a28_instr, instr_a29_instr, instr_a30_instr, instr_a31_instr, instr_a32_instr, instr_a33_instr, instr_a34_instr, instr_a35_instr, instr_a36_instr, instr_a37_instr, instr_a38_instr, instr_a39_instr, instr_a40_instr, instr_a41_instr, instr_a42_instr, instr_a43_instr, instr_a44_instr, instr_a45_instr, instr_a46_instr, instr_a47_instr, instr_a48_instr, instr_a49_instr, instr_a50_instr, instr_a51_instr, instr_a52_instr, instr_a53_instr, instr_a54_instr, instr_a55_instr, instr_a56_instr, instr_a57_instr, instr_a58_instr, instr_a59_instr, instr_a60_instr, instr_a61_instr, instr_a62_instr, instr_a63_instr, instr_a64_instr, instr_a65_instr, instr_a66_instr, instr_a67_instr, instr_a68_instr, instr_a69_instr, instr_a70_instr, instr_a71_instr, instr_a72_instr, instr_a73_instr, instr_a74_instr, instr_a75_instr, instr_a76_instr, instr_a77_instr, instr_a78_instr, instr_a79_instr, instr_a80_instr, instr_a81_instr, instr_a82_instr, instr_a83_instr, instr_a84_instr, instr_a85_instr, instr_a86_instr, instr_a87_instr, instr_a88_instr, instr_a89_instr, instr_a90_instr, instr_a91_instr, instr_a92_instr, instr_a93_instr, instr_a94_instr, instr_a95_instr, instr_a96_instr, instr_a97_instr, instr_a98_instr, instr_a99_instr, instr_a100_instr, instr_a101_instr, instr_a102_instr, instr_a103_instr, instr_a104_instr, instr_a105_instr, instr_a106_instr, instr_a107_instr, instr_a108_instr, instr_a109_instr, instr_a110_instr, instr_a111_instr, instr_a112_instr, instr_a113_instr, instr_a114_instr, instr_a115_instr, instr_a116_instr, instr_a117_instr, instr_a118_instr, instr_a119_instr, instr_a120_instr, instr_a121_instr, instr_a122_instr, instr_a123_instr, instr_a124_instr, instr_a125_instr, instr_a126_instr, instr_a127_instr, instr_b0_instr, instr_b1_instr, instr_b2_instr, instr_b3_instr, instr_b4_instr, instr_b5_instr, instr_b6_instr, instr_b7_instr, instr_b8_instr, instr_b9_instr, instr_b10_instr, instr_b11_instr, instr_b12_instr, instr_b13_instr, instr_b14_instr, instr_b15_instr, instr_b16_instr, instr_b17_instr, instr_b18_instr, instr_b19_instr, instr_b20_instr, instr_b21_instr, instr_b22_instr, instr_b23_instr, instr_b24_instr, instr_b25_instr, instr_b26_instr, instr_b27_instr, instr_b28_instr, instr_b29_instr, instr_b30_instr, instr_b31_instr, instr_b32_instr, instr_b33_instr, instr_b34_instr, instr_b35_instr, instr_b36_instr, instr_b37_instr, instr_b38_instr, instr_b39_instr, instr_b40_instr, instr_b41_instr, instr_b42_instr, instr_b43_instr, instr_b44_instr, instr_b45_instr, instr_b46_instr, instr_b47_instr, instr_b48_instr, instr_b49_instr, instr_b50_instr, instr_b51_instr, instr_b52_instr, instr_b53_instr, instr_b54_instr, instr_b55_instr, instr_b56_instr, instr_b57_instr, instr_b58_instr, instr_b59_instr, instr_b60_instr, instr_b61_instr, instr_b62_instr, instr_b63_instr, instr_b64_instr, instr_b65_instr, instr_b66_instr, instr_b67_instr, instr_b68_instr, instr_b69_instr, instr_b70_instr, instr_b71_instr, instr_b72_instr, instr_b73_instr, instr_b74_instr, instr_b75_instr, instr_b76_instr, instr_b77_instr, instr_b78_instr, instr_b79_instr, instr_b80_instr, instr_b81_instr, instr_b82_instr, instr_b83_instr, instr_b84_instr, instr_b85_instr, instr_b86_instr, instr_b87_instr, instr_b88_instr, instr_b89_instr, instr_b90_instr, instr_b91_instr, instr_b92_instr, instr_b93_instr, instr_b94_instr, instr_b95_instr, instr_b96_instr, instr_b97_instr, instr_b98_instr, instr_b99_instr, instr_b100_instr, instr_b101_instr, instr_b102_instr, instr_b103_instr, instr_b104_instr, instr_b105_instr, instr_b106_instr, instr_b107_instr, instr_b108_instr, instr_b109_instr, instr_b110_instr, instr_b111_instr, instr_b112_instr, instr_b113_instr, instr_b114_instr, instr_b115_instr, instr_b116_instr, instr_b117_instr, instr_b118_instr, instr_b119_instr, instr_b120_instr, instr_b121_instr, instr_b122_instr, instr_b123_instr, instr_b124_instr, instr_b125_instr, instr_b126_instr, instr_b127_instr,
                          txf0_value, txf1_value, txf2_value, txf3_value, cause[15], cause[7],
                          ren_sm0_ev_status, ren_sm1_ev_status, ren_sm2_ev_status, ren_sm3_ev_status,
                          ren_sm0_sched_status, ren_sm1_sched_status, ren_sm2_sched_status, ren_sm3_sched_status,
                          ren_fdebug, stalled};
    /* verilator lint_on UNUSEDSIGNAL */

endmodule

`default_nettype wire
