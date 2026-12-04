// Reader control of the XIP window (doc/xip_ctrl.yaml, spec xip_flash req-xip-7,
// adr memory/xip-qspi-v2). The register zone is generated; the stored fields of
// XIP_CTRL reach xip (xip_flash) by their port: keys. The hand logic is two
// strobes and the two status inputs: any write of XIP_CTRL (every window, a CLR
// write too) restarts the reader, a write with FLUSH 1 empties the cache.

`default_nettype none

// hw-proj: GENERATE HEADER BEGIN
module xip_ctrl (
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

    // Reader
    output wire cfg_write,  // high for the clk of a write of XIP_CTRL (any window): the reader restarts (FFh, ABh, then the read command), as a write of spimemio's cfgreg did
    output wire cfg_flush,  // high for the clk of a write of XIP_CTRL with FLUSH 1: empties the XIP cache
    output wire cfg_bitbang,  // XIP_CTRL.BITBANG
    output wire cfg_sample_dly,  // XIP_CTRL.SAMPLE_DLY
    output wire cfg_qspi,  // XIP_CTRL.QSPI
    output wire cfg_cont,  // XIP_CTRL.CRM
    output wire [3:0] cfg_dummy,  // XIP_CTRL.DUMMY
    output wire [3:0] cfg_oe,  // XIP_CTRL.OE
    output wire cfg_csb,  // XIP_CTRL.CS
    output wire cfg_clk,  // XIP_CTRL.SCK
    output wire [3:0] cfg_do,  // XIP_CTRL.IO

    // Status
    input  wire [3:0] pins_in,  // the flash IO0..IO3 inputs, synchronised by xip (two flops)
    input  wire dead,  // xip's guard fired: the window answers ERROR until the XIP block is reset (req-xip-5)
    input  wire fill_busy  // xip has a line fill in flight: a write of XIP_CTRL waits (pready low) until it ends, at most 450 clk, so it never restarts the reader under a fill (BUG-0222)
);
// hw-proj: GENERATE HEADER END

    // hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    // Bus stage
    wire        bus_wr;         // write strobe, valid with bus_wdata
    wire        bus_rd;         // read strobe
    wire [11:0] bus_addr;       // register address of the data phase (the byte lane is 0)
    wire [1:0]  bus_op;         // window of the data phase: 0 plain, 1 XOR, 2 SET, 3 CLR
    wire [31:0] bus_wdata;      // write data
    reg  [31:0] bus_rdata;      // read data, driven by the read mux
    wire        bus_verb_err;   // a write through an alias verb with a 1 for a field that has no flop: answered ERROR, nothing is written
    wire        bus_miss;       // a transfer at an offset no register is at: answered ERROR
    wire        bus_refused;    // a write the zone refuses whole (ERROR; no strobe, no field changes, no stall): a verb, a narrow write, a gate then: error, an error line
    wire        bus_stall;      // a write is held back while its level holds (gate then: stall): the bus is not ready
    reg  [8:0]  bus_stall_cnt;  // the wait cycles of the write held back

    // Strobes: which register the bus writes or reads
    wire wen_xip_ctrl;      // write enable of XIP_CTRL
    wire wen_xip_ctrl_any;  // write enable of XIP_CTRL in every window, for its stored fields (wen_xip_ctrl is the plain window's)

    // Register field wires: read them in your logic, drive the ones marked
    wire [3:0] xip_ctrl_io;          // XIP_CTRL.IO [3:0] rw
    wire       xip_ctrl_sck;         // XIP_CTRL.SCK [4:4] rw
    wire       xip_ctrl_cs;          // XIP_CTRL.CS [5:5] rw
    wire [3:0] xip_ctrl_oe;          // XIP_CTRL.OE [11:8] rw
    wire [3:0] xip_ctrl_dummy;       // XIP_CTRL.DUMMY [19:16] rw
    wire       xip_ctrl_crm;         // XIP_CTRL.CRM [20:20] rw
    wire       xip_ctrl_qspi;        // XIP_CTRL.QSPI [21:21] rw
    wire       xip_ctrl_sample_dly;  // XIP_CTRL.SAMPLE_DLY [28:28] rw
    wire       xip_ctrl_qe_ok;       // XIP_CTRL.QE_OK [29:29] rw
    wire       xip_ctrl_flush;       // XIP_CTRL.FLUSH [30:30] wf, strobe wen_xip_ctrl
    wire       xip_ctrl_bitbang;     // XIP_CTRL.BITBANG [31:31] rw
    wire [3:0] xip_stat_io_in;       // XIP_STAT.IO_IN [3:0] ro, drive it in your logic
    wire       xip_stat_dead;        // XIP_STAT.DEAD [8:8] ro, drive it in your logic

    // Field flops
    reg  [3:0] reg_xip_ctrl_io;
    reg        reg_xip_ctrl_sck;
    reg        reg_xip_ctrl_cs;
    reg  [3:0] reg_xip_ctrl_oe;
    reg  [3:0] reg_xip_ctrl_dummy;
    reg        reg_xip_ctrl_crm;
    reg        reg_xip_ctrl_qspi;
    reg        reg_xip_ctrl_sample_dly;
    reg        reg_xip_ctrl_qe_ok;
    reg        reg_xip_ctrl_bitbang;

    // APB strobes, address and write data; the answer on the bus
    assign bus_wr    = psel & penable &  pwrite & ~bus_stall & ~bus_refused;
    assign bus_rd    = psel & penable & ~pwrite;
    assign bus_addr  = {paddr[11:2], 2'b0};
    assign bus_op    = paddr[13:12];
    assign bus_wdata = (pstrb == 4'hF) ? pwdata :
          (pstrb[1:0] == 2'b11 || pstrb[3:2] == 2'b11) ? {2{pstrb[0] ? pwdata[15:0] : pwdata[31:16]}} :
          {4{pstrb[0] ? pwdata[7:0] : pstrb[1] ? pwdata[15:8] : pstrb[2] ? pwdata[23:16] : pwdata[31:24]}};
    // alias verbs: a write through a window or an alias register with a 1 for a field that has no flop (wf, rf, ext) is answered ERROR and writes nothing
    assign bus_verb_err = (psel & penable &  pwrite)
          && ((((bus_op != 2'd0 && (bus_addr == 12'h000))) && (bus_wdata & 32'h40000000) != 32'd0));
    // refuse, then stall, then land: a write that answers ERROR changes nothing in its register (no field, no strobe), and a refused write never waits
    assign bus_refused = bus_miss
          | bus_verb_err;
    assign prdata  = bus_rdata;
    // an offset no register is at: the stage answers ERROR
    assign bus_miss = (bus_rd | (psel & penable &  pwrite))
          && !(bus_addr == 12'h000
               || bus_addr == 12'h004);
    assign pready  = ~bus_stall;   // no wait states but the hold of a stall
    // gate then: stall: the write waits while its level holds, for at most max cycles
    assign bus_stall = psel & penable &  pwrite
          && (((bus_addr == 12'h000) && fill_busy && bus_stall_cnt < 9'd450 && !bus_refused)
          || ((bus_addr == 12'h000) && fill_busy && bus_stall_cnt < 9'd450 && !bus_refused)
          || ((bus_addr == 12'h000) && fill_busy && bus_stall_cnt < 9'd450 && !bus_refused)
          || ((bus_addr == 12'h000) && fill_busy && bus_stall_cnt < 9'd450 && !bus_refused)
          || ((bus_addr == 12'h000) && fill_busy && bus_stall_cnt < 9'd450 && !bus_refused)
          || ((bus_addr == 12'h000) && fill_busy && bus_stall_cnt < 9'd450 && !bus_refused)
          || ((bus_addr == 12'h000) && fill_busy && bus_stall_cnt < 9'd450 && !bus_refused)
          || ((bus_addr == 12'h000) && fill_busy && bus_stall_cnt < 9'd450 && !bus_refused)
          || ((bus_addr == 12'h000) && fill_busy && bus_stall_cnt < 9'd450 && !bus_refused)
          || ((bus_addr == 12'h000) && fill_busy && bus_stall_cnt < 9'd450 && !bus_refused));
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) bus_stall_cnt <= 9'd0;
        else     bus_stall_cnt <= bus_stall ? bus_stall_cnt + 9'd1 : 9'd0;
    end
    assign pslverr = bus_refused;   // ERROR: a refused write (bus_refused: an offset no register is at, a narrow write, an alias verb with a 1 for a field with no flop, a gate then: error or an error line of the register), which changes nothing

    // Which register is being written or read
    // write enable per register
    assign wen_xip_ctrl = bus_wr && (bus_op == 2'd0) && (bus_addr == 12'h000);
    assign wen_xip_ctrl_any = bus_wr && (bus_addr == 12'h000);

    // Field flops: reset, hardware, bus writes
    // rw and wo fields, and the ro fields only hardware writes: reset, hardware tiers, writes from the bus, alias effects
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_xip_ctrl_io <= 4'h0;
            reg_xip_ctrl_sck <= 1'b0;
            reg_xip_ctrl_cs <= 1'b1;
            reg_xip_ctrl_oe <= 4'h0;
            reg_xip_ctrl_dummy <= 4'h8;
            reg_xip_ctrl_crm <= 1'b0;
            reg_xip_ctrl_qspi <= 1'b0;
            reg_xip_ctrl_sample_dly <= 1'b1;
            reg_xip_ctrl_qe_ok <= 1'b0;
            reg_xip_ctrl_bitbang <= 1'b0;
        end else begin
            if (wen_xip_ctrl_any) reg_xip_ctrl_io <= (bus_op == 2'd0) ? bus_wdata[3:0] :
                                                     (bus_op == 2'd1) ? reg_xip_ctrl_io ^ bus_wdata[3:0] :
                                                     (bus_op == 2'd2) ? reg_xip_ctrl_io | bus_wdata[3:0] :
                                                                        reg_xip_ctrl_io & ~bus_wdata[3:0];
            if (wen_xip_ctrl_any) reg_xip_ctrl_sck <= (bus_op == 2'd0) ? bus_wdata[4:4] :
                                                      (bus_op == 2'd1) ? reg_xip_ctrl_sck ^ bus_wdata[4:4] :
                                                      (bus_op == 2'd2) ? reg_xip_ctrl_sck | bus_wdata[4:4] :
                                                                         reg_xip_ctrl_sck & ~bus_wdata[4:4];
            if (wen_xip_ctrl_any) reg_xip_ctrl_cs <= (bus_op == 2'd0) ? bus_wdata[5:5] :
                                                     (bus_op == 2'd1) ? reg_xip_ctrl_cs ^ bus_wdata[5:5] :
                                                     (bus_op == 2'd2) ? reg_xip_ctrl_cs | bus_wdata[5:5] :
                                                                        reg_xip_ctrl_cs & ~bus_wdata[5:5];
            if (wen_xip_ctrl_any) reg_xip_ctrl_oe <= (bus_op == 2'd0) ? bus_wdata[11:8] :
                                                     (bus_op == 2'd1) ? reg_xip_ctrl_oe ^ bus_wdata[11:8] :
                                                     (bus_op == 2'd2) ? reg_xip_ctrl_oe | bus_wdata[11:8] :
                                                                        reg_xip_ctrl_oe & ~bus_wdata[11:8];
            if (wen_xip_ctrl_any) reg_xip_ctrl_dummy <= (bus_op == 2'd0) ? bus_wdata[19:16] :
                                                        (bus_op == 2'd1) ? reg_xip_ctrl_dummy ^ bus_wdata[19:16] :
                                                        (bus_op == 2'd2) ? reg_xip_ctrl_dummy | bus_wdata[19:16] :
                                                                           reg_xip_ctrl_dummy & ~bus_wdata[19:16];
            if (wen_xip_ctrl_any) reg_xip_ctrl_crm <= (bus_op == 2'd0) ? bus_wdata[20:20] :
                                                      (bus_op == 2'd1) ? reg_xip_ctrl_crm ^ bus_wdata[20:20] :
                                                      (bus_op == 2'd2) ? reg_xip_ctrl_crm | bus_wdata[20:20] :
                                                                         reg_xip_ctrl_crm & ~bus_wdata[20:20];
            if (wen_xip_ctrl_any) reg_xip_ctrl_qspi <= (bus_op == 2'd0) ? bus_wdata[21:21] :
                                                       (bus_op == 2'd1) ? reg_xip_ctrl_qspi ^ bus_wdata[21:21] :
                                                       (bus_op == 2'd2) ? reg_xip_ctrl_qspi | bus_wdata[21:21] :
                                                                          reg_xip_ctrl_qspi & ~bus_wdata[21:21];
            if (wen_xip_ctrl_any) reg_xip_ctrl_sample_dly <= (bus_op == 2'd0) ? bus_wdata[28:28] :
                                                             (bus_op == 2'd1) ? reg_xip_ctrl_sample_dly ^ bus_wdata[28:28] :
                                                             (bus_op == 2'd2) ? reg_xip_ctrl_sample_dly | bus_wdata[28:28] :
                                                                                reg_xip_ctrl_sample_dly & ~bus_wdata[28:28];
            if (wen_xip_ctrl_any) reg_xip_ctrl_qe_ok <= (bus_op == 2'd0) ? bus_wdata[29:29] :
                                                        (bus_op == 2'd1) ? reg_xip_ctrl_qe_ok ^ bus_wdata[29:29] :
                                                        (bus_op == 2'd2) ? reg_xip_ctrl_qe_ok | bus_wdata[29:29] :
                                                                           reg_xip_ctrl_qe_ok & ~bus_wdata[29:29];
            if (wen_xip_ctrl_any) reg_xip_ctrl_bitbang <= (bus_op == 2'd0) ? bus_wdata[31:31] :
                                                          (bus_op == 2'd1) ? reg_xip_ctrl_bitbang ^ bus_wdata[31:31] :
                                                          (bus_op == 2'd2) ? reg_xip_ctrl_bitbang | bus_wdata[31:31] :
                                                                             reg_xip_ctrl_bitbang & ~bus_wdata[31:31];
        end
    end

    // Fields connected to their flops, the write data and the module ports
    assign xip_ctrl_io = reg_xip_ctrl_io;
    assign xip_ctrl_sck = reg_xip_ctrl_sck;
    assign xip_ctrl_cs = reg_xip_ctrl_cs;
    assign xip_ctrl_oe = reg_xip_ctrl_oe;
    assign xip_ctrl_dummy = reg_xip_ctrl_dummy;
    assign xip_ctrl_crm = reg_xip_ctrl_crm;
    assign xip_ctrl_qspi = reg_xip_ctrl_qspi;
    assign xip_ctrl_sample_dly = reg_xip_ctrl_sample_dly;
    assign xip_ctrl_qe_ok = reg_xip_ctrl_qe_ok;
    assign xip_ctrl_bitbang = reg_xip_ctrl_bitbang;

    assign xip_ctrl_flush = bus_wdata[30:30];

    assign cfg_do = xip_ctrl_io;   // XIP_CTRL.IO passes through to port cfg_do
    assign cfg_clk = xip_ctrl_sck;   // XIP_CTRL.SCK passes through to port cfg_clk
    assign cfg_csb = xip_ctrl_cs;   // XIP_CTRL.CS passes through to port cfg_csb
    assign cfg_oe = xip_ctrl_oe;   // XIP_CTRL.OE passes through to port cfg_oe
    assign cfg_dummy = xip_ctrl_dummy;   // XIP_CTRL.DUMMY passes through to port cfg_dummy
    assign cfg_cont = xip_ctrl_crm;   // XIP_CTRL.CRM passes through to port cfg_cont
    assign cfg_qspi = xip_ctrl_qspi;   // XIP_CTRL.QSPI passes through to port cfg_qspi
    assign cfg_sample_dly = xip_ctrl_sample_dly;   // XIP_CTRL.SAMPLE_DLY passes through to port cfg_sample_dly
    assign cfg_bitbang = xip_ctrl_bitbang;   // XIP_CTRL.BITBANG passes through to port cfg_bitbang

    // Read mux: bus_rdata by register address
    always_comb begin
        bus_rdata = 32'h0;
        if (bus_rd) begin
            case (bus_addr)
                12'h000: begin
                    bus_rdata[3:0] = xip_ctrl_io;
                    bus_rdata[4:4] = xip_ctrl_sck;
                    bus_rdata[5:5] = xip_ctrl_cs;
                    bus_rdata[11:8] = xip_ctrl_oe;
                    bus_rdata[19:16] = xip_ctrl_dummy;
                    bus_rdata[20:20] = xip_ctrl_crm;
                    bus_rdata[21:21] = xip_ctrl_qspi;
                    bus_rdata[28:28] = xip_ctrl_sample_dly;
                    bus_rdata[29:29] = xip_ctrl_qe_ok;
                    bus_rdata[31:31] = xip_ctrl_bitbang;
                end
                12'h004: begin
                    bus_rdata[3:0] = xip_stat_io_in;
                    bus_rdata[8:8] = xip_stat_dead;
                end
                default: ;
            endcase
        end
    end

    // Bus signals nothing in this zone reads, read here on purpose
    wire _unused = &{1'b0, paddr[31:14], paddr[1:0], bus_wdata[27:22], bus_wdata[15:12], bus_wdata[7:6]};

    // hw-proj: GENERATE END

assign cfg_write      = wen_xip_ctrl_any;
assign cfg_flush      = wen_xip_ctrl && xip_ctrl_flush;
assign xip_stat_io_in = pins_in;
assign xip_stat_dead  = dead;

endmodule
