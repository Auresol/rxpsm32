// PSM pad crossbar. Each routable pad selects one output driver, while PSM
// input lanes and trip inputs select synchronized listeners independently.

// hw-proj: GENERATE HEADER BEGIN
module psm_padx (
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

    // PSM-L channels
    input  wire [31:0] psml_ch_out,  // psml0's 32 channel levels (registered in psml0)
    input  wire [31:0] psml_ch_oe,  // psml0's 32 channel output enables

    // PSM-L capture
    output wire [31:0] psml_capture,  // Eight synchronized input lanes per SM, packed at bit 8*SM+lane

    // PSM-L trips
    output wire [1:0] trip_out,  // Synchronized pad or PSM-L input lane selected by TRIP_INSELk

    // PSM-E pins
    input  wire [7:0] psme_pin_out,  // psme0's 8 pin values
    input  wire [7:0] psme_pin_oe,  // psme0's 8 pin output enables
    output wire [7:0] psme_pin_in,  // psme0 pin j input: pad_sync of the pad PSME_INSELj names (0 while it names no pad)

    // Pads
    input  wire [43:0] pad_sync,  // gpio0.pad_sync: every pad after gpio's synchroniser and INOVER, whatever drives it
    output wire [29:0] pad_out,  // the routable pads' levels: bit k = pad P(k)
    output wire [29:0] pad_oe  // the routable pads' output enables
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
    wire wen_padsel0;       // write enable of PADSEL0
    wire wen_padsel1;       // write enable of PADSEL1
    wire wen_padsel2;       // write enable of PADSEL2
    wire wen_padsel3;       // write enable of PADSEL3
    wire wen_padsel4;       // write enable of PADSEL4
    wire wen_padsel5;       // write enable of PADSEL5
    wire wen_padsel6;       // write enable of PADSEL6
    wire wen_padsel7;       // write enable of PADSEL7
    wire wen_padsel8;       // write enable of PADSEL8
    wire wen_padsel9;       // write enable of PADSEL9
    wire wen_padsel10;      // write enable of PADSEL10
    wire wen_padsel11;      // write enable of PADSEL11
    wire wen_padsel12;      // write enable of PADSEL12
    wire wen_padsel13;      // write enable of PADSEL13
    wire wen_padsel14;      // write enable of PADSEL14
    wire wen_padsel15;      // write enable of PADSEL15
    wire wen_padsel16;      // write enable of PADSEL16
    wire wen_padsel17;      // write enable of PADSEL17
    wire wen_padsel18;      // write enable of PADSEL18
    wire wen_padsel19;      // write enable of PADSEL19
    wire wen_padsel20;      // write enable of PADSEL20
    wire wen_padsel21;      // write enable of PADSEL21
    wire wen_padsel22;      // write enable of PADSEL22
    wire wen_padsel23;      // write enable of PADSEL23
    wire wen_padsel24;      // write enable of PADSEL24
    wire wen_padsel25;      // write enable of PADSEL25
    wire wen_padsel26;      // write enable of PADSEL26
    wire wen_padsel27;      // write enable of PADSEL27
    wire wen_padsel28;      // write enable of PADSEL28
    wire wen_padsel29;      // write enable of PADSEL29
    wire wen_psme_insel0;   // write enable of PSME_INSEL0
    wire wen_psme_insel1;   // write enable of PSME_INSEL1
    wire wen_psme_insel2;   // write enable of PSME_INSEL2
    wire wen_psme_insel3;   // write enable of PSME_INSEL3
    wire wen_psme_insel4;   // write enable of PSME_INSEL4
    wire wen_psme_insel5;   // write enable of PSME_INSEL5
    wire wen_psme_insel6;   // write enable of PSME_INSEL6
    wire wen_psme_insel7;   // write enable of PSME_INSEL7
    wire wen_trip_insel0;   // write enable of TRIP_INSEL0
    wire wen_trip_insel1;   // write enable of TRIP_INSEL1
    wire wen_psml_insel0;   // write enable of PSML_INSEL0
    wire wen_psml_insel1;   // write enable of PSML_INSEL1
    wire wen_psml_insel2;   // write enable of PSML_INSEL2
    wire wen_psml_insel3;   // write enable of PSML_INSEL3
    wire wen_psml_insel4;   // write enable of PSML_INSEL4
    wire wen_psml_insel5;   // write enable of PSML_INSEL5
    wire wen_psml_insel6;   // write enable of PSML_INSEL6
    wire wen_psml_insel7;   // write enable of PSML_INSEL7
    wire wen_psml_insel8;   // write enable of PSML_INSEL8
    wire wen_psml_insel9;   // write enable of PSML_INSEL9
    wire wen_psml_insel10;  // write enable of PSML_INSEL10
    wire wen_psml_insel11;  // write enable of PSML_INSEL11
    wire wen_psml_insel12;  // write enable of PSML_INSEL12
    wire wen_psml_insel13;  // write enable of PSML_INSEL13
    wire wen_psml_insel14;  // write enable of PSML_INSEL14
    wire wen_psml_insel15;  // write enable of PSML_INSEL15
    wire wen_psml_insel16;  // write enable of PSML_INSEL16
    wire wen_psml_insel17;  // write enable of PSML_INSEL17
    wire wen_psml_insel18;  // write enable of PSML_INSEL18
    wire wen_psml_insel19;  // write enable of PSML_INSEL19
    wire wen_psml_insel20;  // write enable of PSML_INSEL20
    wire wen_psml_insel21;  // write enable of PSML_INSEL21
    wire wen_psml_insel22;  // write enable of PSML_INSEL22
    wire wen_psml_insel23;  // write enable of PSML_INSEL23
    wire wen_psml_insel24;  // write enable of PSML_INSEL24
    wire wen_psml_insel25;  // write enable of PSML_INSEL25
    wire wen_psml_insel26;  // write enable of PSML_INSEL26
    wire wen_psml_insel27;  // write enable of PSML_INSEL27
    wire wen_psml_insel28;  // write enable of PSML_INSEL28
    wire wen_psml_insel29;  // write enable of PSML_INSEL29
    wire wen_psml_insel30;  // write enable of PSML_INSEL30
    wire wen_psml_insel31;  // write enable of PSML_INSEL31

    // Register field wires: read them in your logic, drive the ones marked
    wire [179:0] padsel_src;           // PADSEL%s.SRC [5:0] rw (dim=30 array)
    wire [47:0]  psme_insel_pad;       // PSME_INSEL%s.PAD [5:0] rw (dim=8 array)
    wire [11:0]  trip_insel_pad;       // TRIP_INSEL%s.PAD [5:0] rw (dim=2 array)
    wire [1:0]   trip_insel_use_lane;  // TRIP_INSEL%s.USE_LANE [8:8] rw (dim=2 array)
    wire [9:0]   trip_insel_lane;      // TRIP_INSEL%s.LANE [13:9] rw (dim=2 array)
    wire [191:0] psml_insel_pad;       // PSML_INSEL%s.PAD [5:0] rw (dim=32 array)

    // Field flops
    reg  [5:0] reg_padsel0_src;
    reg  [5:0] reg_padsel1_src;
    reg  [5:0] reg_padsel2_src;
    reg  [5:0] reg_padsel3_src;
    reg  [5:0] reg_padsel4_src;
    reg  [5:0] reg_padsel5_src;
    reg  [5:0] reg_padsel6_src;
    reg  [5:0] reg_padsel7_src;
    reg  [5:0] reg_padsel8_src;
    reg  [5:0] reg_padsel9_src;
    reg  [5:0] reg_padsel10_src;
    reg  [5:0] reg_padsel11_src;
    reg  [5:0] reg_padsel12_src;
    reg  [5:0] reg_padsel13_src;
    reg  [5:0] reg_padsel14_src;
    reg  [5:0] reg_padsel15_src;
    reg  [5:0] reg_padsel16_src;
    reg  [5:0] reg_padsel17_src;
    reg  [5:0] reg_padsel18_src;
    reg  [5:0] reg_padsel19_src;
    reg  [5:0] reg_padsel20_src;
    reg  [5:0] reg_padsel21_src;
    reg  [5:0] reg_padsel22_src;
    reg  [5:0] reg_padsel23_src;
    reg  [5:0] reg_padsel24_src;
    reg  [5:0] reg_padsel25_src;
    reg  [5:0] reg_padsel26_src;
    reg  [5:0] reg_padsel27_src;
    reg  [5:0] reg_padsel28_src;
    reg  [5:0] reg_padsel29_src;
    reg  [5:0] reg_psme_insel0_pad;
    reg  [5:0] reg_psme_insel1_pad;
    reg  [5:0] reg_psme_insel2_pad;
    reg  [5:0] reg_psme_insel3_pad;
    reg  [5:0] reg_psme_insel4_pad;
    reg  [5:0] reg_psme_insel5_pad;
    reg  [5:0] reg_psme_insel6_pad;
    reg  [5:0] reg_psme_insel7_pad;
    reg  [5:0] reg_trip_insel0_pad;
    reg        reg_trip_insel0_use_lane;
    reg  [4:0] reg_trip_insel0_lane;
    reg  [5:0] reg_trip_insel1_pad;
    reg        reg_trip_insel1_use_lane;
    reg  [4:0] reg_trip_insel1_lane;
    reg  [5:0] reg_psml_insel0_pad;
    reg  [5:0] reg_psml_insel1_pad;
    reg  [5:0] reg_psml_insel2_pad;
    reg  [5:0] reg_psml_insel3_pad;
    reg  [5:0] reg_psml_insel4_pad;
    reg  [5:0] reg_psml_insel5_pad;
    reg  [5:0] reg_psml_insel6_pad;
    reg  [5:0] reg_psml_insel7_pad;
    reg  [5:0] reg_psml_insel8_pad;
    reg  [5:0] reg_psml_insel9_pad;
    reg  [5:0] reg_psml_insel10_pad;
    reg  [5:0] reg_psml_insel11_pad;
    reg  [5:0] reg_psml_insel12_pad;
    reg  [5:0] reg_psml_insel13_pad;
    reg  [5:0] reg_psml_insel14_pad;
    reg  [5:0] reg_psml_insel15_pad;
    reg  [5:0] reg_psml_insel16_pad;
    reg  [5:0] reg_psml_insel17_pad;
    reg  [5:0] reg_psml_insel18_pad;
    reg  [5:0] reg_psml_insel19_pad;
    reg  [5:0] reg_psml_insel20_pad;
    reg  [5:0] reg_psml_insel21_pad;
    reg  [5:0] reg_psml_insel22_pad;
    reg  [5:0] reg_psml_insel23_pad;
    reg  [5:0] reg_psml_insel24_pad;
    reg  [5:0] reg_psml_insel25_pad;
    reg  [5:0] reg_psml_insel26_pad;
    reg  [5:0] reg_psml_insel27_pad;
    reg  [5:0] reg_psml_insel28_pad;
    reg  [5:0] reg_psml_insel29_pad;
    reg  [5:0] reg_psml_insel30_pad;
    reg  [5:0] reg_psml_insel31_pad;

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
               || bus_addr == 12'h100
               || bus_addr == 12'h104
               || bus_addr == 12'h108
               || bus_addr == 12'h10C
               || bus_addr == 12'h110
               || bus_addr == 12'h114
               || bus_addr == 12'h118
               || bus_addr == 12'h11C
               || bus_addr == 12'h180
               || bus_addr == 12'h184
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
               || bus_addr == 12'h244
               || bus_addr == 12'h248
               || bus_addr == 12'h24C
               || bus_addr == 12'h250
               || bus_addr == 12'h254
               || bus_addr == 12'h258
               || bus_addr == 12'h25C
               || bus_addr == 12'h260
               || bus_addr == 12'h264
               || bus_addr == 12'h268
               || bus_addr == 12'h26C
               || bus_addr == 12'h270
               || bus_addr == 12'h274
               || bus_addr == 12'h278
               || bus_addr == 12'h27C);
    assign pready  = 1'b1;   // no wait states
    assign pslverr = bus_miss;   // ERROR: a transfer at an offset no register is at

    // Which register is being written or read
    // write enable per register
    assign wen_padsel0 = bus_wr && (bus_addr == 12'h000);
    assign wen_padsel1 = bus_wr && (bus_addr == 12'h004);
    assign wen_padsel2 = bus_wr && (bus_addr == 12'h008);
    assign wen_padsel3 = bus_wr && (bus_addr == 12'h00C);
    assign wen_padsel4 = bus_wr && (bus_addr == 12'h010);
    assign wen_padsel5 = bus_wr && (bus_addr == 12'h014);
    assign wen_padsel6 = bus_wr && (bus_addr == 12'h018);
    assign wen_padsel7 = bus_wr && (bus_addr == 12'h01C);
    assign wen_padsel8 = bus_wr && (bus_addr == 12'h020);
    assign wen_padsel9 = bus_wr && (bus_addr == 12'h024);
    assign wen_padsel10 = bus_wr && (bus_addr == 12'h028);
    assign wen_padsel11 = bus_wr && (bus_addr == 12'h02C);
    assign wen_padsel12 = bus_wr && (bus_addr == 12'h030);
    assign wen_padsel13 = bus_wr && (bus_addr == 12'h034);
    assign wen_padsel14 = bus_wr && (bus_addr == 12'h038);
    assign wen_padsel15 = bus_wr && (bus_addr == 12'h03C);
    assign wen_padsel16 = bus_wr && (bus_addr == 12'h040);
    assign wen_padsel17 = bus_wr && (bus_addr == 12'h044);
    assign wen_padsel18 = bus_wr && (bus_addr == 12'h048);
    assign wen_padsel19 = bus_wr && (bus_addr == 12'h04C);
    assign wen_padsel20 = bus_wr && (bus_addr == 12'h050);
    assign wen_padsel21 = bus_wr && (bus_addr == 12'h054);
    assign wen_padsel22 = bus_wr && (bus_addr == 12'h058);
    assign wen_padsel23 = bus_wr && (bus_addr == 12'h05C);
    assign wen_padsel24 = bus_wr && (bus_addr == 12'h060);
    assign wen_padsel25 = bus_wr && (bus_addr == 12'h064);
    assign wen_padsel26 = bus_wr && (bus_addr == 12'h068);
    assign wen_padsel27 = bus_wr && (bus_addr == 12'h06C);
    assign wen_padsel28 = bus_wr && (bus_addr == 12'h070);
    assign wen_padsel29 = bus_wr && (bus_addr == 12'h074);
    assign wen_psme_insel0 = bus_wr && (bus_addr == 12'h100);
    assign wen_psme_insel1 = bus_wr && (bus_addr == 12'h104);
    assign wen_psme_insel2 = bus_wr && (bus_addr == 12'h108);
    assign wen_psme_insel3 = bus_wr && (bus_addr == 12'h10C);
    assign wen_psme_insel4 = bus_wr && (bus_addr == 12'h110);
    assign wen_psme_insel5 = bus_wr && (bus_addr == 12'h114);
    assign wen_psme_insel6 = bus_wr && (bus_addr == 12'h118);
    assign wen_psme_insel7 = bus_wr && (bus_addr == 12'h11C);
    assign wen_trip_insel0 = bus_wr && (bus_addr == 12'h180);
    assign wen_trip_insel1 = bus_wr && (bus_addr == 12'h184);
    assign wen_psml_insel0 = bus_wr && (bus_addr == 12'h200);
    assign wen_psml_insel1 = bus_wr && (bus_addr == 12'h204);
    assign wen_psml_insel2 = bus_wr && (bus_addr == 12'h208);
    assign wen_psml_insel3 = bus_wr && (bus_addr == 12'h20C);
    assign wen_psml_insel4 = bus_wr && (bus_addr == 12'h210);
    assign wen_psml_insel5 = bus_wr && (bus_addr == 12'h214);
    assign wen_psml_insel6 = bus_wr && (bus_addr == 12'h218);
    assign wen_psml_insel7 = bus_wr && (bus_addr == 12'h21C);
    assign wen_psml_insel8 = bus_wr && (bus_addr == 12'h220);
    assign wen_psml_insel9 = bus_wr && (bus_addr == 12'h224);
    assign wen_psml_insel10 = bus_wr && (bus_addr == 12'h228);
    assign wen_psml_insel11 = bus_wr && (bus_addr == 12'h22C);
    assign wen_psml_insel12 = bus_wr && (bus_addr == 12'h230);
    assign wen_psml_insel13 = bus_wr && (bus_addr == 12'h234);
    assign wen_psml_insel14 = bus_wr && (bus_addr == 12'h238);
    assign wen_psml_insel15 = bus_wr && (bus_addr == 12'h23C);
    assign wen_psml_insel16 = bus_wr && (bus_addr == 12'h240);
    assign wen_psml_insel17 = bus_wr && (bus_addr == 12'h244);
    assign wen_psml_insel18 = bus_wr && (bus_addr == 12'h248);
    assign wen_psml_insel19 = bus_wr && (bus_addr == 12'h24C);
    assign wen_psml_insel20 = bus_wr && (bus_addr == 12'h250);
    assign wen_psml_insel21 = bus_wr && (bus_addr == 12'h254);
    assign wen_psml_insel22 = bus_wr && (bus_addr == 12'h258);
    assign wen_psml_insel23 = bus_wr && (bus_addr == 12'h25C);
    assign wen_psml_insel24 = bus_wr && (bus_addr == 12'h260);
    assign wen_psml_insel25 = bus_wr && (bus_addr == 12'h264);
    assign wen_psml_insel26 = bus_wr && (bus_addr == 12'h268);
    assign wen_psml_insel27 = bus_wr && (bus_addr == 12'h26C);
    assign wen_psml_insel28 = bus_wr && (bus_addr == 12'h270);
    assign wen_psml_insel29 = bus_wr && (bus_addr == 12'h274);
    assign wen_psml_insel30 = bus_wr && (bus_addr == 12'h278);
    assign wen_psml_insel31 = bus_wr && (bus_addr == 12'h27C);

    // Field flops: reset, hardware, bus writes
    // rw and wo fields, and the ro fields only hardware writes: reset, hardware tiers, writes from the bus, alias effects
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_padsel0_src <= 6'h00;
            reg_padsel1_src <= 6'h00;
            reg_padsel2_src <= 6'h00;
            reg_padsel3_src <= 6'h00;
            reg_padsel4_src <= 6'h00;
            reg_padsel5_src <= 6'h00;
            reg_padsel6_src <= 6'h00;
            reg_padsel7_src <= 6'h00;
            reg_padsel8_src <= 6'h00;
            reg_padsel9_src <= 6'h00;
            reg_padsel10_src <= 6'h00;
            reg_padsel11_src <= 6'h00;
            reg_padsel12_src <= 6'h00;
            reg_padsel13_src <= 6'h00;
            reg_padsel14_src <= 6'h00;
            reg_padsel15_src <= 6'h00;
            reg_padsel16_src <= 6'h00;
            reg_padsel17_src <= 6'h00;
            reg_padsel18_src <= 6'h00;
            reg_padsel19_src <= 6'h00;
            reg_padsel20_src <= 6'h00;
            reg_padsel21_src <= 6'h00;
            reg_padsel22_src <= 6'h00;
            reg_padsel23_src <= 6'h00;
            reg_padsel24_src <= 6'h00;
            reg_padsel25_src <= 6'h00;
            reg_padsel26_src <= 6'h00;
            reg_padsel27_src <= 6'h00;
            reg_padsel28_src <= 6'h00;
            reg_padsel29_src <= 6'h00;
            reg_psme_insel0_pad <= 6'h3F;
            reg_psme_insel1_pad <= 6'h3F;
            reg_psme_insel2_pad <= 6'h3F;
            reg_psme_insel3_pad <= 6'h3F;
            reg_psme_insel4_pad <= 6'h3F;
            reg_psme_insel5_pad <= 6'h3F;
            reg_psme_insel6_pad <= 6'h3F;
            reg_psme_insel7_pad <= 6'h3F;
            reg_trip_insel0_pad <= 6'h3F;
            reg_trip_insel0_use_lane <= 1'b0;
            reg_trip_insel0_lane <= 5'h00;
            reg_trip_insel1_pad <= 6'h3F;
            reg_trip_insel1_use_lane <= 1'b0;
            reg_trip_insel1_lane <= 5'h00;
            reg_psml_insel0_pad <= 6'h3F;
            reg_psml_insel1_pad <= 6'h3F;
            reg_psml_insel2_pad <= 6'h3F;
            reg_psml_insel3_pad <= 6'h3F;
            reg_psml_insel4_pad <= 6'h3F;
            reg_psml_insel5_pad <= 6'h3F;
            reg_psml_insel6_pad <= 6'h3F;
            reg_psml_insel7_pad <= 6'h3F;
            reg_psml_insel8_pad <= 6'h3F;
            reg_psml_insel9_pad <= 6'h3F;
            reg_psml_insel10_pad <= 6'h3F;
            reg_psml_insel11_pad <= 6'h3F;
            reg_psml_insel12_pad <= 6'h3F;
            reg_psml_insel13_pad <= 6'h3F;
            reg_psml_insel14_pad <= 6'h3F;
            reg_psml_insel15_pad <= 6'h3F;
            reg_psml_insel16_pad <= 6'h3F;
            reg_psml_insel17_pad <= 6'h3F;
            reg_psml_insel18_pad <= 6'h3F;
            reg_psml_insel19_pad <= 6'h3F;
            reg_psml_insel20_pad <= 6'h3F;
            reg_psml_insel21_pad <= 6'h3F;
            reg_psml_insel22_pad <= 6'h3F;
            reg_psml_insel23_pad <= 6'h3F;
            reg_psml_insel24_pad <= 6'h3F;
            reg_psml_insel25_pad <= 6'h3F;
            reg_psml_insel26_pad <= 6'h3F;
            reg_psml_insel27_pad <= 6'h3F;
            reg_psml_insel28_pad <= 6'h3F;
            reg_psml_insel29_pad <= 6'h3F;
            reg_psml_insel30_pad <= 6'h3F;
            reg_psml_insel31_pad <= 6'h3F;
        end else begin
            if (wen_padsel0) reg_padsel0_src <= bus_wdata[5:0];
            if (wen_padsel1) reg_padsel1_src <= bus_wdata[5:0];
            if (wen_padsel2) reg_padsel2_src <= bus_wdata[5:0];
            if (wen_padsel3) reg_padsel3_src <= bus_wdata[5:0];
            if (wen_padsel4) reg_padsel4_src <= bus_wdata[5:0];
            if (wen_padsel5) reg_padsel5_src <= bus_wdata[5:0];
            if (wen_padsel6) reg_padsel6_src <= bus_wdata[5:0];
            if (wen_padsel7) reg_padsel7_src <= bus_wdata[5:0];
            if (wen_padsel8) reg_padsel8_src <= bus_wdata[5:0];
            if (wen_padsel9) reg_padsel9_src <= bus_wdata[5:0];
            if (wen_padsel10) reg_padsel10_src <= bus_wdata[5:0];
            if (wen_padsel11) reg_padsel11_src <= bus_wdata[5:0];
            if (wen_padsel12) reg_padsel12_src <= bus_wdata[5:0];
            if (wen_padsel13) reg_padsel13_src <= bus_wdata[5:0];
            if (wen_padsel14) reg_padsel14_src <= bus_wdata[5:0];
            if (wen_padsel15) reg_padsel15_src <= bus_wdata[5:0];
            if (wen_padsel16) reg_padsel16_src <= bus_wdata[5:0];
            if (wen_padsel17) reg_padsel17_src <= bus_wdata[5:0];
            if (wen_padsel18) reg_padsel18_src <= bus_wdata[5:0];
            if (wen_padsel19) reg_padsel19_src <= bus_wdata[5:0];
            if (wen_padsel20) reg_padsel20_src <= bus_wdata[5:0];
            if (wen_padsel21) reg_padsel21_src <= bus_wdata[5:0];
            if (wen_padsel22) reg_padsel22_src <= bus_wdata[5:0];
            if (wen_padsel23) reg_padsel23_src <= bus_wdata[5:0];
            if (wen_padsel24) reg_padsel24_src <= bus_wdata[5:0];
            if (wen_padsel25) reg_padsel25_src <= bus_wdata[5:0];
            if (wen_padsel26) reg_padsel26_src <= bus_wdata[5:0];
            if (wen_padsel27) reg_padsel27_src <= bus_wdata[5:0];
            if (wen_padsel28) reg_padsel28_src <= bus_wdata[5:0];
            if (wen_padsel29) reg_padsel29_src <= bus_wdata[5:0];
            if (wen_psme_insel0) reg_psme_insel0_pad <= bus_wdata[5:0];
            if (wen_psme_insel1) reg_psme_insel1_pad <= bus_wdata[5:0];
            if (wen_psme_insel2) reg_psme_insel2_pad <= bus_wdata[5:0];
            if (wen_psme_insel3) reg_psme_insel3_pad <= bus_wdata[5:0];
            if (wen_psme_insel4) reg_psme_insel4_pad <= bus_wdata[5:0];
            if (wen_psme_insel5) reg_psme_insel5_pad <= bus_wdata[5:0];
            if (wen_psme_insel6) reg_psme_insel6_pad <= bus_wdata[5:0];
            if (wen_psme_insel7) reg_psme_insel7_pad <= bus_wdata[5:0];
            if (wen_trip_insel0) reg_trip_insel0_pad <= bus_wdata[5:0];
            if (wen_trip_insel0) reg_trip_insel0_use_lane <= bus_wdata[8:8];
            if (wen_trip_insel0) reg_trip_insel0_lane <= bus_wdata[13:9];
            if (wen_trip_insel1) reg_trip_insel1_pad <= bus_wdata[5:0];
            if (wen_trip_insel1) reg_trip_insel1_use_lane <= bus_wdata[8:8];
            if (wen_trip_insel1) reg_trip_insel1_lane <= bus_wdata[13:9];
            if (wen_psml_insel0) reg_psml_insel0_pad <= bus_wdata[5:0];
            if (wen_psml_insel1) reg_psml_insel1_pad <= bus_wdata[5:0];
            if (wen_psml_insel2) reg_psml_insel2_pad <= bus_wdata[5:0];
            if (wen_psml_insel3) reg_psml_insel3_pad <= bus_wdata[5:0];
            if (wen_psml_insel4) reg_psml_insel4_pad <= bus_wdata[5:0];
            if (wen_psml_insel5) reg_psml_insel5_pad <= bus_wdata[5:0];
            if (wen_psml_insel6) reg_psml_insel6_pad <= bus_wdata[5:0];
            if (wen_psml_insel7) reg_psml_insel7_pad <= bus_wdata[5:0];
            if (wen_psml_insel8) reg_psml_insel8_pad <= bus_wdata[5:0];
            if (wen_psml_insel9) reg_psml_insel9_pad <= bus_wdata[5:0];
            if (wen_psml_insel10) reg_psml_insel10_pad <= bus_wdata[5:0];
            if (wen_psml_insel11) reg_psml_insel11_pad <= bus_wdata[5:0];
            if (wen_psml_insel12) reg_psml_insel12_pad <= bus_wdata[5:0];
            if (wen_psml_insel13) reg_psml_insel13_pad <= bus_wdata[5:0];
            if (wen_psml_insel14) reg_psml_insel14_pad <= bus_wdata[5:0];
            if (wen_psml_insel15) reg_psml_insel15_pad <= bus_wdata[5:0];
            if (wen_psml_insel16) reg_psml_insel16_pad <= bus_wdata[5:0];
            if (wen_psml_insel17) reg_psml_insel17_pad <= bus_wdata[5:0];
            if (wen_psml_insel18) reg_psml_insel18_pad <= bus_wdata[5:0];
            if (wen_psml_insel19) reg_psml_insel19_pad <= bus_wdata[5:0];
            if (wen_psml_insel20) reg_psml_insel20_pad <= bus_wdata[5:0];
            if (wen_psml_insel21) reg_psml_insel21_pad <= bus_wdata[5:0];
            if (wen_psml_insel22) reg_psml_insel22_pad <= bus_wdata[5:0];
            if (wen_psml_insel23) reg_psml_insel23_pad <= bus_wdata[5:0];
            if (wen_psml_insel24) reg_psml_insel24_pad <= bus_wdata[5:0];
            if (wen_psml_insel25) reg_psml_insel25_pad <= bus_wdata[5:0];
            if (wen_psml_insel26) reg_psml_insel26_pad <= bus_wdata[5:0];
            if (wen_psml_insel27) reg_psml_insel27_pad <= bus_wdata[5:0];
            if (wen_psml_insel28) reg_psml_insel28_pad <= bus_wdata[5:0];
            if (wen_psml_insel29) reg_psml_insel29_pad <= bus_wdata[5:0];
            if (wen_psml_insel30) reg_psml_insel30_pad <= bus_wdata[5:0];
            if (wen_psml_insel31) reg_psml_insel31_pad <= bus_wdata[5:0];
        end
    end

    // Fields connected to their flops, the write data and the module ports
    assign padsel_src[0*6 +: 6] = reg_padsel0_src;
    assign padsel_src[1*6 +: 6] = reg_padsel1_src;
    assign padsel_src[2*6 +: 6] = reg_padsel2_src;
    assign padsel_src[3*6 +: 6] = reg_padsel3_src;
    assign padsel_src[4*6 +: 6] = reg_padsel4_src;
    assign padsel_src[5*6 +: 6] = reg_padsel5_src;
    assign padsel_src[6*6 +: 6] = reg_padsel6_src;
    assign padsel_src[7*6 +: 6] = reg_padsel7_src;
    assign padsel_src[8*6 +: 6] = reg_padsel8_src;
    assign padsel_src[9*6 +: 6] = reg_padsel9_src;
    assign padsel_src[10*6 +: 6] = reg_padsel10_src;
    assign padsel_src[11*6 +: 6] = reg_padsel11_src;
    assign padsel_src[12*6 +: 6] = reg_padsel12_src;
    assign padsel_src[13*6 +: 6] = reg_padsel13_src;
    assign padsel_src[14*6 +: 6] = reg_padsel14_src;
    assign padsel_src[15*6 +: 6] = reg_padsel15_src;
    assign padsel_src[16*6 +: 6] = reg_padsel16_src;
    assign padsel_src[17*6 +: 6] = reg_padsel17_src;
    assign padsel_src[18*6 +: 6] = reg_padsel18_src;
    assign padsel_src[19*6 +: 6] = reg_padsel19_src;
    assign padsel_src[20*6 +: 6] = reg_padsel20_src;
    assign padsel_src[21*6 +: 6] = reg_padsel21_src;
    assign padsel_src[22*6 +: 6] = reg_padsel22_src;
    assign padsel_src[23*6 +: 6] = reg_padsel23_src;
    assign padsel_src[24*6 +: 6] = reg_padsel24_src;
    assign padsel_src[25*6 +: 6] = reg_padsel25_src;
    assign padsel_src[26*6 +: 6] = reg_padsel26_src;
    assign padsel_src[27*6 +: 6] = reg_padsel27_src;
    assign padsel_src[28*6 +: 6] = reg_padsel28_src;
    assign padsel_src[29*6 +: 6] = reg_padsel29_src;
    assign psme_insel_pad[0*6 +: 6] = reg_psme_insel0_pad;
    assign psme_insel_pad[1*6 +: 6] = reg_psme_insel1_pad;
    assign psme_insel_pad[2*6 +: 6] = reg_psme_insel2_pad;
    assign psme_insel_pad[3*6 +: 6] = reg_psme_insel3_pad;
    assign psme_insel_pad[4*6 +: 6] = reg_psme_insel4_pad;
    assign psme_insel_pad[5*6 +: 6] = reg_psme_insel5_pad;
    assign psme_insel_pad[6*6 +: 6] = reg_psme_insel6_pad;
    assign psme_insel_pad[7*6 +: 6] = reg_psme_insel7_pad;
    assign trip_insel_pad[0*6 +: 6] = reg_trip_insel0_pad;
    assign trip_insel_use_lane[0*1 +: 1] = reg_trip_insel0_use_lane;
    assign trip_insel_lane[0*5 +: 5] = reg_trip_insel0_lane;
    assign trip_insel_pad[1*6 +: 6] = reg_trip_insel1_pad;
    assign trip_insel_use_lane[1*1 +: 1] = reg_trip_insel1_use_lane;
    assign trip_insel_lane[1*5 +: 5] = reg_trip_insel1_lane;
    assign psml_insel_pad[0*6 +: 6] = reg_psml_insel0_pad;
    assign psml_insel_pad[1*6 +: 6] = reg_psml_insel1_pad;
    assign psml_insel_pad[2*6 +: 6] = reg_psml_insel2_pad;
    assign psml_insel_pad[3*6 +: 6] = reg_psml_insel3_pad;
    assign psml_insel_pad[4*6 +: 6] = reg_psml_insel4_pad;
    assign psml_insel_pad[5*6 +: 6] = reg_psml_insel5_pad;
    assign psml_insel_pad[6*6 +: 6] = reg_psml_insel6_pad;
    assign psml_insel_pad[7*6 +: 6] = reg_psml_insel7_pad;
    assign psml_insel_pad[8*6 +: 6] = reg_psml_insel8_pad;
    assign psml_insel_pad[9*6 +: 6] = reg_psml_insel9_pad;
    assign psml_insel_pad[10*6 +: 6] = reg_psml_insel10_pad;
    assign psml_insel_pad[11*6 +: 6] = reg_psml_insel11_pad;
    assign psml_insel_pad[12*6 +: 6] = reg_psml_insel12_pad;
    assign psml_insel_pad[13*6 +: 6] = reg_psml_insel13_pad;
    assign psml_insel_pad[14*6 +: 6] = reg_psml_insel14_pad;
    assign psml_insel_pad[15*6 +: 6] = reg_psml_insel15_pad;
    assign psml_insel_pad[16*6 +: 6] = reg_psml_insel16_pad;
    assign psml_insel_pad[17*6 +: 6] = reg_psml_insel17_pad;
    assign psml_insel_pad[18*6 +: 6] = reg_psml_insel18_pad;
    assign psml_insel_pad[19*6 +: 6] = reg_psml_insel19_pad;
    assign psml_insel_pad[20*6 +: 6] = reg_psml_insel20_pad;
    assign psml_insel_pad[21*6 +: 6] = reg_psml_insel21_pad;
    assign psml_insel_pad[22*6 +: 6] = reg_psml_insel22_pad;
    assign psml_insel_pad[23*6 +: 6] = reg_psml_insel23_pad;
    assign psml_insel_pad[24*6 +: 6] = reg_psml_insel24_pad;
    assign psml_insel_pad[25*6 +: 6] = reg_psml_insel25_pad;
    assign psml_insel_pad[26*6 +: 6] = reg_psml_insel26_pad;
    assign psml_insel_pad[27*6 +: 6] = reg_psml_insel27_pad;
    assign psml_insel_pad[28*6 +: 6] = reg_psml_insel28_pad;
    assign psml_insel_pad[29*6 +: 6] = reg_psml_insel29_pad;
    assign psml_insel_pad[30*6 +: 6] = reg_psml_insel30_pad;
    assign psml_insel_pad[31*6 +: 6] = reg_psml_insel31_pad;

    // Read mux: bus_rdata by register address
    always_comb begin
        bus_rdata = 32'h0;
        if (bus_rd) begin
            case (bus_addr)
                12'h000: begin
                    bus_rdata[5:0] = padsel_src[5:0];
                end
                12'h004: begin
                    bus_rdata[5:0] = padsel_src[11:6];
                end
                12'h008: begin
                    bus_rdata[5:0] = padsel_src[17:12];
                end
                12'h00C: begin
                    bus_rdata[5:0] = padsel_src[23:18];
                end
                12'h010: begin
                    bus_rdata[5:0] = padsel_src[29:24];
                end
                12'h014: begin
                    bus_rdata[5:0] = padsel_src[35:30];
                end
                12'h018: begin
                    bus_rdata[5:0] = padsel_src[41:36];
                end
                12'h01C: begin
                    bus_rdata[5:0] = padsel_src[47:42];
                end
                12'h020: begin
                    bus_rdata[5:0] = padsel_src[53:48];
                end
                12'h024: begin
                    bus_rdata[5:0] = padsel_src[59:54];
                end
                12'h028: begin
                    bus_rdata[5:0] = padsel_src[65:60];
                end
                12'h02C: begin
                    bus_rdata[5:0] = padsel_src[71:66];
                end
                12'h030: begin
                    bus_rdata[5:0] = padsel_src[77:72];
                end
                12'h034: begin
                    bus_rdata[5:0] = padsel_src[83:78];
                end
                12'h038: begin
                    bus_rdata[5:0] = padsel_src[89:84];
                end
                12'h03C: begin
                    bus_rdata[5:0] = padsel_src[95:90];
                end
                12'h040: begin
                    bus_rdata[5:0] = padsel_src[101:96];
                end
                12'h044: begin
                    bus_rdata[5:0] = padsel_src[107:102];
                end
                12'h048: begin
                    bus_rdata[5:0] = padsel_src[113:108];
                end
                12'h04C: begin
                    bus_rdata[5:0] = padsel_src[119:114];
                end
                12'h050: begin
                    bus_rdata[5:0] = padsel_src[125:120];
                end
                12'h054: begin
                    bus_rdata[5:0] = padsel_src[131:126];
                end
                12'h058: begin
                    bus_rdata[5:0] = padsel_src[137:132];
                end
                12'h05C: begin
                    bus_rdata[5:0] = padsel_src[143:138];
                end
                12'h060: begin
                    bus_rdata[5:0] = padsel_src[149:144];
                end
                12'h064: begin
                    bus_rdata[5:0] = padsel_src[155:150];
                end
                12'h068: begin
                    bus_rdata[5:0] = padsel_src[161:156];
                end
                12'h06C: begin
                    bus_rdata[5:0] = padsel_src[167:162];
                end
                12'h070: begin
                    bus_rdata[5:0] = padsel_src[173:168];
                end
                12'h074: begin
                    bus_rdata[5:0] = padsel_src[179:174];
                end
                12'h100: begin
                    bus_rdata[5:0] = psme_insel_pad[5:0];
                end
                12'h104: begin
                    bus_rdata[5:0] = psme_insel_pad[11:6];
                end
                12'h108: begin
                    bus_rdata[5:0] = psme_insel_pad[17:12];
                end
                12'h10C: begin
                    bus_rdata[5:0] = psme_insel_pad[23:18];
                end
                12'h110: begin
                    bus_rdata[5:0] = psme_insel_pad[29:24];
                end
                12'h114: begin
                    bus_rdata[5:0] = psme_insel_pad[35:30];
                end
                12'h118: begin
                    bus_rdata[5:0] = psme_insel_pad[41:36];
                end
                12'h11C: begin
                    bus_rdata[5:0] = psme_insel_pad[47:42];
                end
                12'h180: begin
                    bus_rdata[5:0] = trip_insel_pad[5:0];
                    bus_rdata[8:8] = trip_insel_use_lane[0:0];
                    bus_rdata[13:9] = trip_insel_lane[4:0];
                end
                12'h184: begin
                    bus_rdata[5:0] = trip_insel_pad[11:6];
                    bus_rdata[8:8] = trip_insel_use_lane[1:1];
                    bus_rdata[13:9] = trip_insel_lane[9:5];
                end
                12'h200: begin
                    bus_rdata[5:0] = psml_insel_pad[5:0];
                end
                12'h204: begin
                    bus_rdata[5:0] = psml_insel_pad[11:6];
                end
                12'h208: begin
                    bus_rdata[5:0] = psml_insel_pad[17:12];
                end
                12'h20C: begin
                    bus_rdata[5:0] = psml_insel_pad[23:18];
                end
                12'h210: begin
                    bus_rdata[5:0] = psml_insel_pad[29:24];
                end
                12'h214: begin
                    bus_rdata[5:0] = psml_insel_pad[35:30];
                end
                12'h218: begin
                    bus_rdata[5:0] = psml_insel_pad[41:36];
                end
                12'h21C: begin
                    bus_rdata[5:0] = psml_insel_pad[47:42];
                end
                12'h220: begin
                    bus_rdata[5:0] = psml_insel_pad[53:48];
                end
                12'h224: begin
                    bus_rdata[5:0] = psml_insel_pad[59:54];
                end
                12'h228: begin
                    bus_rdata[5:0] = psml_insel_pad[65:60];
                end
                12'h22C: begin
                    bus_rdata[5:0] = psml_insel_pad[71:66];
                end
                12'h230: begin
                    bus_rdata[5:0] = psml_insel_pad[77:72];
                end
                12'h234: begin
                    bus_rdata[5:0] = psml_insel_pad[83:78];
                end
                12'h238: begin
                    bus_rdata[5:0] = psml_insel_pad[89:84];
                end
                12'h23C: begin
                    bus_rdata[5:0] = psml_insel_pad[95:90];
                end
                12'h240: begin
                    bus_rdata[5:0] = psml_insel_pad[101:96];
                end
                12'h244: begin
                    bus_rdata[5:0] = psml_insel_pad[107:102];
                end
                12'h248: begin
                    bus_rdata[5:0] = psml_insel_pad[113:108];
                end
                12'h24C: begin
                    bus_rdata[5:0] = psml_insel_pad[119:114];
                end
                12'h250: begin
                    bus_rdata[5:0] = psml_insel_pad[125:120];
                end
                12'h254: begin
                    bus_rdata[5:0] = psml_insel_pad[131:126];
                end
                12'h258: begin
                    bus_rdata[5:0] = psml_insel_pad[137:132];
                end
                12'h25C: begin
                    bus_rdata[5:0] = psml_insel_pad[143:138];
                end
                12'h260: begin
                    bus_rdata[5:0] = psml_insel_pad[149:144];
                end
                12'h264: begin
                    bus_rdata[5:0] = psml_insel_pad[155:150];
                end
                12'h268: begin
                    bus_rdata[5:0] = psml_insel_pad[161:156];
                end
                12'h26C: begin
                    bus_rdata[5:0] = psml_insel_pad[167:162];
                end
                12'h270: begin
                    bus_rdata[5:0] = psml_insel_pad[173:168];
                end
                12'h274: begin
                    bus_rdata[5:0] = psml_insel_pad[179:174];
                end
                12'h278: begin
                    bus_rdata[5:0] = psml_insel_pad[185:180];
                end
                12'h27C: begin
                    bus_rdata[5:0] = psml_insel_pad[191:186];
                end
                default: ;
            endcase
        end
    end

    // Bus signals nothing in this zone reads, read here on purpose
    wire _unused = &{1'b0, paddr[31:12], paddr[1:0], bus_wdata[31:14], bus_wdata[7:6]};

    // hw-proj: GENERATE END

    // ---------------------------------------------------------------- writers: one per pad
    localparam int NPAD = 30;
    logic [NPAD-1:0] out_v, oe_v;
    always_comb begin
        for (int k = 0; k < NPAD; k++) begin
            logic [5:0] s;
            s = padsel_src[6*k +: 6];
            out_v[k] = 1'b0;
            oe_v[k]  = 1'b0;
            if (s >= 6'd1 && s <= 6'd24) begin
                out_v[k] = psml_ch_out[5'(s - 6'd1)];
                oe_v[k]  = psml_ch_oe[5'(s - 6'd1)];
            end else if (s >= 6'd25 && s <= 6'd32) begin
                out_v[k] = psme_pin_out[3'(s - 6'd25)];
                oe_v[k]  = psme_pin_oe[3'(s - 6'd25)];
            end else if (s >= 6'd33 && s <= 6'd40) begin
                out_v[k] = psml_ch_out[5'(s - 6'd9)];
                oe_v[k]  = psml_ch_oe[5'(s - 6'd9)];
            end
        end
    end
    assign pad_out = out_v;
    assign pad_oe  = oe_v;

    // ---------------------------------------------------------------- listeners: any pad, whoever drives it
    function automatic logic hear(input logic [5:0] p, input logic [43:0] v);
        hear = (p < 6'd44) ? v[p] : 1'b0;
    endfunction
    for (genvar j = 0; j < 8; j++) begin : g_pin
        assign psme_pin_in[j] = hear(psme_insel_pad[6*j +: 6], pad_sync);
    end
    for (genvar j = 0; j < 32; j++) begin : g_capture_pin
        assign psml_capture[j] = hear(psml_insel_pad[6*j +: 6], pad_sync);
    end
    for (genvar k = 0; k < 2; k++) begin : g_trip
        assign trip_out[k] = trip_insel_use_lane[k]
                           ? psml_capture[trip_insel_lane[5*k +: 5]]
                           : hear(trip_insel_pad[6*k +: 6], pad_sync);
    end


endmodule
