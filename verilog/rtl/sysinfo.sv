// sysinfo.sv - Read-only system identification (spec/module/sysinfo.adoc, req-sysinfo-1..4).
//
// Register map (byte offset from the instance base, sysinfo0 at 0x4005C000):
//   0x00  CHIP_ID    [31:0]  chip name, four ASCII bytes "RX32" = 0x52583332, the same on every version
//   0x04  PLATFORM   [31:0]  0 = ASIC (the base version), 1 = FPGA board, 2 = software simulation
//   0x08  GITREV     [31:0]  32 leading bits of the git commit of the RTL freeze, 0 until the freeze
//   0x0C  BOOT_FORMAT [31:0]  1 = RX32V1 flash header
//
// The values are the module parameters, set per version in the sysinfo0 line of system.yaml. All words
// are read-only: the generated APB zone ignores writes and answers with no wait state and no error. No
// interrupt, no state: a reset changes nothing. The only hand RTL is the three assigns below.
//
// Planted faults (spec-tests, never set in a normal build):
//   FAULT_SYSINFO_1_OLD_NAME        CHIP_ID reads the old "RPS2" (req-sysinfo-1)
//   FAULT_SYSINFO_2_PLATFORM_FIXED  PLATFORM reads 2 whatever the parameter (the old "dual-core") (req-sysinfo-2)
//   FAULT_SYSINFO_3_GITREV_WIRED    GITREV reads the CHIP_ID word (req-sysinfo-3)

`default_nettype none

// hw-proj: GENERATE HEADER BEGIN
module sysinfo #(
    parameter CHIP_ID = 32'h52583332,  // "RX32", the same on every version (req-sysinfo-1)
    parameter PLATFORM = 32'h00000000,  // 0 ASIC, 1 FPGA, 2 software simulation; system.yaml sets it per version (req-sysinfo-2)
    parameter GITREV = 32'h00000000  // 32 leading bits of the git commit of the RTL freeze, 0 until then (req-sysinfo-3)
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
    output wire pslverr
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

    // Register field wires: read them in your logic, drive the ones marked
    wire [31:0] chip_id_value;   // CHIP_ID.VALUE [31:0] ro, drive it in your logic
    wire [31:0] platform_value;  // PLATFORM.VALUE [31:0] ro, drive it in your logic
    wire [31:0] gitrev_value;    // GITREV.VALUE [31:0] ro, drive it in your logic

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
               || bus_addr == 12'h00C);
    assign pready  = 1'b1;   // no wait states
    assign pslverr = bus_miss;   // ERROR: a transfer at an offset no register is at

    // Read mux: bus_rdata by register address
    always_comb begin
        bus_rdata = 32'h0;
        if (bus_rd) begin
            case (bus_addr)
                12'h000: begin
                    bus_rdata[31:0] = chip_id_value;
                end
                12'h004: begin
                    bus_rdata[31:0] = platform_value;
                end
                12'h008: begin
                    bus_rdata[31:0] = gitrev_value;
                end
                12'h00C: begin
                    bus_rdata[31:0] = 32'h00000001;   // BOOT_FORMAT.VERSION const
                end
                default: ;
            endcase
        end
    end

    // Bus signals nothing in this zone reads, read here on purpose
    wire _unused = &{1'b0, paddr[31:12], paddr[1:0], bus_wr, bus_wdata};

// hw-proj: GENERATE END

// No flop anywhere (the zone of three ro words has none): the clock and the reset are read by nothing.
wire _unused_clk_rst = &{1'b0, clk, rst_n};

// Identification values come from the module parameters.
`ifdef FAULT_SYSINFO_1_OLD_NAME
assign chip_id_value  = 32'h52505332;
`else
assign chip_id_value  = CHIP_ID;
`endif

`ifdef FAULT_SYSINFO_2_PLATFORM_FIXED
assign platform_value = 32'h00000002;
`else
assign platform_value = PLATFORM;
`endif

`ifdef FAULT_SYSINFO_3_GITREV_WIRED
assign gitrev_value   = CHIP_ID;
`else
assign gitrev_value   = GITREV;
`endif

endmodule
