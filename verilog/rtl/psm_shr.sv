// psm_shr.sv — the bus side of the PSM shared registers (instance psmshr0): the hw-proj AHB-Lite slave and register
// zone (doc/psm_shr.yaml, between the GENERATE markers) in front of psm_shreg, the shared-register module of the
// shared-register session (psm_shreg.sv, its own simple register port). Every register of the spec is an ext field,
// so the zone only decodes the offsets and answers; psm_shreg keeps its decode, state and refusals:
//   - reg_addr / reg_wdata are the zone's data-phase address and write data; reg_we / reg_re fire only for an
//     offset the spec declares. An offset no register claims is answered ERROR by the zone itself (bus_miss, a read
//     too; a write also sets REFUSED bit 6 through reg_miss); WORD / OWNER 8-15 are declared and read 0.
//   - a WORD write psm_shreg refuses (the bus is not the owner) is the error line shr_refused: bus ERROR. It is
//     psm_shreg's reg_refuse (address and owner state only), never reg_err: reg_err is made from reg_we, the zone's
//     strobe that shr_refused gates, a combinational loop (BUG-0264; hw-proj adr/zone-strobe/).
// Parameters of base: N 8 (owner 2026-12-03, was 4), OWNER_EN 1, IRQ_EN 0, DREQ_EN 0 (the minimal fabric; irq and dreq are not ports here).
// Integration: todo/psm/integration_notes.md.

`default_nettype none

// hw-proj: GENERATE HEADER BEGIN
module psm_shr #(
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

    // SM ports
    input  wire [5:0] wr_req,  // bit s: SM port s writes word wr_idx[3s +: 3] this clock
    input  wire [17:0] wr_idx,  // word index per SM port
    input  wire [191:0] wr_data,  // word per SM port
    output wire [5:0] wr_err,  // bit s: the write is refused (not the owner, or index >= 5): combinational, the SM stops on it
    input  wire [17:0] rd_idx,  // read index per SM port
    output wire [191:0] rd_data,  // the current word per SM port (combinational)

    // Result writers
    input  wire [1:0] ext_wr_req,  // bit e: ext writer port e (writer code 8 + e: 0 unused, 1 adc0's latest result) writes box ext_wr_idx[3e +: 3] this clock
    input  wire [5:0] ext_wr_idx,  // box index per ext writer port
    input  wire [63:0] ext_wr_data,  // word per ext writer port
    output wire [1:0] ext_wr_err,  // bit e: the ext write is refused (OWNERk is not 8 + e, or index >= 5): combinational; also sets REFUSED bit 8 + e

    // Boxes
    output wire [159:0] words,  // Five current mailbox values, box k at [32k +: 32]
    output wire [4:0] written,  // One-cycle pulse for each stored box, including ADC box 4

    // EMIT inputs
    input  wire [23:0] emit,  // EVSRC sources: bits 7:0 psme0 EMIT 0-7, 23:8 psml0 EMIT 0-15 (SM n at 4n+3:4n) (one-clock pulses from flops)

    // Events
    output wire [3:0] evline,  // bit j: psmev line j+1 = OR of the sources EVSRCj selects ({emit, box-written[7:0]}); a combinational OR of flop outputs, so a line pulses in the same clock as its source (box written: the clock after the store, as SHR_WRITTENk before)

    // Interrupt
    output wire shr_irq  // |(INTR & INTE)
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
    wire wen_word0;     // write enable of WORD0
    wire wen_word1;     // write enable of WORD1
    wire wen_word2;     // write enable of WORD2
    wire wen_word3;     // write enable of WORD3
    wire wen_word4;     // write enable of WORD4
    wire wen_word5;     // write enable of WORD5
    wire wen_word6;     // write enable of WORD6
    wire wen_word7;     // write enable of WORD7
    wire wen_word8;     // write enable of WORD8
    wire wen_word9;     // write enable of WORD9
    wire wen_word10;    // write enable of WORD10
    wire wen_word11;    // write enable of WORD11
    wire wen_word12;    // write enable of WORD12
    wire wen_word13;    // write enable of WORD13
    wire wen_word14;    // write enable of WORD14
    wire wen_word15;    // write enable of WORD15
    wire wen_owner0;    // write enable of OWNER0
    wire wen_owner1;    // write enable of OWNER1
    wire wen_owner2;    // write enable of OWNER2
    wire wen_owner3;    // write enable of OWNER3
    wire wen_owner4;    // write enable of OWNER4
    wire wen_owner5;    // write enable of OWNER5
    wire wen_owner6;    // write enable of OWNER6
    wire wen_owner7;    // write enable of OWNER7
    wire wen_owner8;    // write enable of OWNER8
    wire wen_owner9;    // write enable of OWNER9
    wire wen_owner10;   // write enable of OWNER10
    wire wen_owner11;   // write enable of OWNER11
    wire wen_owner12;   // write enable of OWNER12
    wire wen_owner13;   // write enable of OWNER13
    wire wen_owner14;   // write enable of OWNER14
    wire wen_owner15;   // write enable of OWNER15
    wire wen_intr;      // write enable of INTR
    wire wen_inte;      // write enable of INTE
    wire wen_ints;      // write enable of INTS
    wire wen_new;       // write enable of NEW
    wire wen_identity;  // write enable of IDENTITY
    wire wen_refused;   // write enable of REFUSED
    wire wen_evsrc0;    // write enable of EVSRC0
    wire wen_evsrc1;    // write enable of EVSRC1
    wire wen_evsrc2;    // write enable of EVSRC2
    wire wen_evsrc3;    // write enable of EVSRC3
    wire try_word0;     // write attempt of WORD0: high for a write the zone refuses too (wen_word0 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word1;     // write attempt of WORD1: high for a write the zone refuses too (wen_word1 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word2;     // write attempt of WORD2: high for a write the zone refuses too (wen_word2 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word3;     // write attempt of WORD3: high for a write the zone refuses too (wen_word3 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word4;     // write attempt of WORD4: high for a write the zone refuses too (wen_word4 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word5;     // write attempt of WORD5: high for a write the zone refuses too (wen_word5 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word6;     // write attempt of WORD6: high for a write the zone refuses too (wen_word6 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word7;     // write attempt of WORD7: high for a write the zone refuses too (wen_word7 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word8;     // write attempt of WORD8: high for a write the zone refuses too (wen_word8 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word9;     // write attempt of WORD9: high for a write the zone refuses too (wen_word9 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word10;    // write attempt of WORD10: high for a write the zone refuses too (wen_word10 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word11;    // write attempt of WORD11: high for a write the zone refuses too (wen_word11 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word12;    // write attempt of WORD12: high for a write the zone refuses too (wen_word12 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word13;    // write attempt of WORD13: high for a write the zone refuses too (wen_word13 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word14;    // write attempt of WORD14: high for a write the zone refuses too (wen_word14 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_word15;    // write attempt of WORD15: high for a write the zone refuses too (wen_word15 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner4;    // write attempt of OWNER4: high for a write the zone refuses too (wen_owner4 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner5;    // write attempt of OWNER5: high for a write the zone refuses too (wen_owner5 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner6;    // write attempt of OWNER6: high for a write the zone refuses too (wen_owner6 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner7;    // write attempt of OWNER7: high for a write the zone refuses too (wen_owner7 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner8;    // write attempt of OWNER8: high for a write the zone refuses too (wen_owner8 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner9;    // write attempt of OWNER9: high for a write the zone refuses too (wen_owner9 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner10;   // write attempt of OWNER10: high for a write the zone refuses too (wen_owner10 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner11;   // write attempt of OWNER11: high for a write the zone refuses too (wen_owner11 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner12;   // write attempt of OWNER12: high for a write the zone refuses too (wen_owner12 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner13;   // write attempt of OWNER13: high for a write the zone refuses too (wen_owner13 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner14;   // write attempt of OWNER14: high for a write the zone refuses too (wen_owner14 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire try_owner15;   // write attempt of OWNER15: high for a write the zone refuses too (wen_owner15 is not); never drive an error line of this register from it (a loop), REFUSAL_REGISTERED = 1: high in the capture cycle
    wire ren_word0;     // read enable of WORD0
    wire ren_word1;     // read enable of WORD1
    wire ren_word2;     // read enable of WORD2
    wire ren_word3;     // read enable of WORD3
    wire ren_word4;     // read enable of WORD4
    wire ren_word5;     // read enable of WORD5
    wire ren_word6;     // read enable of WORD6
    wire ren_word7;     // read enable of WORD7
    wire ren_word8;     // read enable of WORD8
    wire ren_word9;     // read enable of WORD9
    wire ren_word10;    // read enable of WORD10
    wire ren_word11;    // read enable of WORD11
    wire ren_word12;    // read enable of WORD12
    wire ren_word13;    // read enable of WORD13
    wire ren_word14;    // read enable of WORD14
    wire ren_word15;    // read enable of WORD15
    wire ren_owner0;    // read enable of OWNER0
    wire ren_owner1;    // read enable of OWNER1
    wire ren_owner2;    // read enable of OWNER2
    wire ren_owner3;    // read enable of OWNER3
    wire ren_owner4;    // read enable of OWNER4
    wire ren_owner5;    // read enable of OWNER5
    wire ren_owner6;    // read enable of OWNER6
    wire ren_owner7;    // read enable of OWNER7
    wire ren_owner8;    // read enable of OWNER8
    wire ren_owner9;    // read enable of OWNER9
    wire ren_owner10;   // read enable of OWNER10
    wire ren_owner11;   // read enable of OWNER11
    wire ren_owner12;   // read enable of OWNER12
    wire ren_owner13;   // read enable of OWNER13
    wire ren_owner14;   // read enable of OWNER14
    wire ren_owner15;   // read enable of OWNER15
    wire ren_intr;      // read enable of INTR
    wire ren_inte;      // read enable of INTE
    wire ren_ints;      // read enable of INTS
    wire ren_new;       // read enable of NEW
    wire ren_identity;  // read enable of IDENTITY
    wire ren_refused;   // read enable of REFUSED
    wire ren_evsrc0;    // read enable of EVSRC0
    wire ren_evsrc1;    // read enable of EVSRC1
    wire ren_evsrc2;    // read enable of EVSRC2
    wire ren_evsrc3;    // read enable of EVSRC3

    // Register field wires: read them in your logic, drive the ones marked
    wire [31:0] word0_value;              // WORD0.VALUE [31:0] ext, strobe wen_word0
    wire [31:0] word0_value_rdata;        // WORD0.VALUE [31:0] ext read data, drive it; read strobe ren_word0
    wire [31:0] word1_value;              // WORD1.VALUE [31:0] ext, strobe wen_word1
    wire [31:0] word1_value_rdata;        // WORD1.VALUE [31:0] ext read data, drive it; read strobe ren_word1
    wire [31:0] word2_value;              // WORD2.VALUE [31:0] ext, strobe wen_word2
    wire [31:0] word2_value_rdata;        // WORD2.VALUE [31:0] ext read data, drive it; read strobe ren_word2
    wire [31:0] word3_value;              // WORD3.VALUE [31:0] ext, strobe wen_word3
    wire [31:0] word3_value_rdata;        // WORD3.VALUE [31:0] ext read data, drive it; read strobe ren_word3
    wire [31:0] word4_value;              // WORD4.VALUE [31:0] ext, strobe wen_word4
    wire [31:0] word4_value_rdata;        // WORD4.VALUE [31:0] ext read data, drive it; read strobe ren_word4
    wire [31:0] word5_value;              // WORD5.VALUE [31:0] ext, strobe wen_word5
    wire [31:0] word5_value_rdata;        // WORD5.VALUE [31:0] ext read data, drive it; read strobe ren_word5
    wire [31:0] word6_value;              // WORD6.VALUE [31:0] ext, strobe wen_word6
    wire [31:0] word6_value_rdata;        // WORD6.VALUE [31:0] ext read data, drive it; read strobe ren_word6
    wire [31:0] word7_value;              // WORD7.VALUE [31:0] ext, strobe wen_word7
    wire [31:0] word7_value_rdata;        // WORD7.VALUE [31:0] ext read data, drive it; read strobe ren_word7
    wire [31:0] word8_value;              // WORD8.VALUE [31:0] ext, strobe wen_word8
    wire [31:0] word8_value_rdata;        // WORD8.VALUE [31:0] ext read data, drive it; read strobe ren_word8
    wire [31:0] word9_value;              // WORD9.VALUE [31:0] ext, strobe wen_word9
    wire [31:0] word9_value_rdata;        // WORD9.VALUE [31:0] ext read data, drive it; read strobe ren_word9
    wire [31:0] word10_value;             // WORD10.VALUE [31:0] ext, strobe wen_word10
    wire [31:0] word10_value_rdata;       // WORD10.VALUE [31:0] ext read data, drive it; read strobe ren_word10
    wire [31:0] word11_value;             // WORD11.VALUE [31:0] ext, strobe wen_word11
    wire [31:0] word11_value_rdata;       // WORD11.VALUE [31:0] ext read data, drive it; read strobe ren_word11
    wire [31:0] word12_value;             // WORD12.VALUE [31:0] ext, strobe wen_word12
    wire [31:0] word12_value_rdata;       // WORD12.VALUE [31:0] ext read data, drive it; read strobe ren_word12
    wire [31:0] word13_value;             // WORD13.VALUE [31:0] ext, strobe wen_word13
    wire [31:0] word13_value_rdata;       // WORD13.VALUE [31:0] ext read data, drive it; read strobe ren_word13
    wire [31:0] word14_value;             // WORD14.VALUE [31:0] ext, strobe wen_word14
    wire [31:0] word14_value_rdata;       // WORD14.VALUE [31:0] ext read data, drive it; read strobe ren_word14
    wire [31:0] word15_value;             // WORD15.VALUE [31:0] ext, strobe wen_word15
    wire [31:0] word15_value_rdata;       // WORD15.VALUE [31:0] ext read data, drive it; read strobe ren_word15
    wire [3:0]  owner0_owner;             // OWNER0.OWNER [3:0] ext, strobe wen_owner0
    wire [3:0]  owner0_owner_rdata;       // OWNER0.OWNER [3:0] ext read data, drive it; read strobe ren_owner0
    wire [3:0]  owner1_owner;             // OWNER1.OWNER [3:0] ext, strobe wen_owner1
    wire [3:0]  owner1_owner_rdata;       // OWNER1.OWNER [3:0] ext read data, drive it; read strobe ren_owner1
    wire [3:0]  owner2_owner;             // OWNER2.OWNER [3:0] ext, strobe wen_owner2
    wire [3:0]  owner2_owner_rdata;       // OWNER2.OWNER [3:0] ext read data, drive it; read strobe ren_owner2
    wire [3:0]  owner3_owner;             // OWNER3.OWNER [3:0] ext, strobe wen_owner3
    wire [3:0]  owner3_owner_rdata;       // OWNER3.OWNER [3:0] ext read data, drive it; read strobe ren_owner3
    wire [3:0]  owner4_owner;             // OWNER4.OWNER [3:0] ext, strobe wen_owner4
    wire [3:0]  owner4_owner_rdata;       // OWNER4.OWNER [3:0] ext read data, drive it; read strobe ren_owner4
    wire [3:0]  owner5_owner;             // OWNER5.OWNER [3:0] ext, strobe wen_owner5
    wire [3:0]  owner5_owner_rdata;       // OWNER5.OWNER [3:0] ext read data, drive it; read strobe ren_owner5
    wire [3:0]  owner6_owner;             // OWNER6.OWNER [3:0] ext, strobe wen_owner6
    wire [3:0]  owner6_owner_rdata;       // OWNER6.OWNER [3:0] ext read data, drive it; read strobe ren_owner6
    wire [3:0]  owner7_owner;             // OWNER7.OWNER [3:0] ext, strobe wen_owner7
    wire [3:0]  owner7_owner_rdata;       // OWNER7.OWNER [3:0] ext read data, drive it; read strobe ren_owner7
    wire [3:0]  owner8_owner;             // OWNER8.OWNER [3:0] ext, strobe wen_owner8
    wire [3:0]  owner8_owner_rdata;       // OWNER8.OWNER [3:0] ext read data, drive it; read strobe ren_owner8
    wire [3:0]  owner9_owner;             // OWNER9.OWNER [3:0] ext, strobe wen_owner9
    wire [3:0]  owner9_owner_rdata;       // OWNER9.OWNER [3:0] ext read data, drive it; read strobe ren_owner9
    wire [3:0]  owner10_owner;            // OWNER10.OWNER [3:0] ext, strobe wen_owner10
    wire [3:0]  owner10_owner_rdata;      // OWNER10.OWNER [3:0] ext read data, drive it; read strobe ren_owner10
    wire [3:0]  owner11_owner;            // OWNER11.OWNER [3:0] ext, strobe wen_owner11
    wire [3:0]  owner11_owner_rdata;      // OWNER11.OWNER [3:0] ext read data, drive it; read strobe ren_owner11
    wire [3:0]  owner12_owner;            // OWNER12.OWNER [3:0] ext, strobe wen_owner12
    wire [3:0]  owner12_owner_rdata;      // OWNER12.OWNER [3:0] ext read data, drive it; read strobe ren_owner12
    wire [3:0]  owner13_owner;            // OWNER13.OWNER [3:0] ext, strobe wen_owner13
    wire [3:0]  owner13_owner_rdata;      // OWNER13.OWNER [3:0] ext read data, drive it; read strobe ren_owner13
    wire [3:0]  owner14_owner;            // OWNER14.OWNER [3:0] ext, strobe wen_owner14
    wire [3:0]  owner14_owner_rdata;      // OWNER14.OWNER [3:0] ext read data, drive it; read strobe ren_owner14
    wire [3:0]  owner15_owner;            // OWNER15.OWNER [3:0] ext, strobe wen_owner15
    wire [3:0]  owner15_owner_rdata;      // OWNER15.OWNER [3:0] ext read data, drive it; read strobe ren_owner15
    wire [7:0]  intr_written;             // INTR.WRITTEN [7:0] ext, strobe wen_intr
    wire [7:0]  intr_written_rdata;       // INTR.WRITTEN [7:0] ext read data, drive it; read strobe ren_intr
    wire [7:0]  inte_written;             // INTE.WRITTEN [7:0] ext, strobe wen_inte
    wire [7:0]  inte_written_rdata;       // INTE.WRITTEN [7:0] ext read data, drive it; read strobe ren_inte
    wire [7:0]  ints_written;             // INTS.WRITTEN [7:0] ext, strobe wen_ints
    wire [7:0]  ints_written_rdata;       // INTS.WRITTEN [7:0] ext read data, drive it; read strobe ren_ints
    wire [7:0]  new_word;                 // NEW.WORD [7:0] ext, strobe wen_new
    wire [7:0]  new_word_rdata;           // NEW.WORD [7:0] ext read data, drive it; read strobe ren_new
    wire [7:0]  identity_n;               // IDENTITY.N [7:0] ext, strobe wen_identity
    wire [7:0]  identity_n_rdata;         // IDENTITY.N [7:0] ext read data, drive it; read strobe ren_identity
    wire        identity_owner_en;        // IDENTITY.OWNER_EN [8:8] ext, strobe wen_identity
    wire        identity_owner_en_rdata;  // IDENTITY.OWNER_EN [8:8] ext read data, drive it; read strobe ren_identity
    wire        identity_irq_en;          // IDENTITY.IRQ_EN [9:9] ext, strobe wen_identity
    wire        identity_irq_en_rdata;    // IDENTITY.IRQ_EN [9:9] ext read data, drive it; read strobe ren_identity
    wire        identity_dreq_en;         // IDENTITY.DREQ_EN [10:10] ext, strobe wen_identity
    wire        identity_dreq_en_rdata;   // IDENTITY.DREQ_EN [10:10] ext read data, drive it; read strobe ren_identity
    wire [9:0]  refused_code;             // REFUSED.CODE [9:0] ext, strobe wen_refused
    wire [9:0]  refused_code_rdata;       // REFUSED.CODE [9:0] ext read data, drive it; read strobe ren_refused
    wire [31:0] evsrc0_mask;              // EVSRC0.MASK [31:0] ext, strobe wen_evsrc0
    wire [31:0] evsrc0_mask_rdata;        // EVSRC0.MASK [31:0] ext read data, drive it; read strobe ren_evsrc0
    wire [31:0] evsrc1_mask;              // EVSRC1.MASK [31:0] ext, strobe wen_evsrc1
    wire [31:0] evsrc1_mask_rdata;        // EVSRC1.MASK [31:0] ext read data, drive it; read strobe ren_evsrc1
    wire [31:0] evsrc2_mask;              // EVSRC2.MASK [31:0] ext, strobe wen_evsrc2
    wire [31:0] evsrc2_mask_rdata;        // EVSRC2.MASK [31:0] ext read data, drive it; read strobe ren_evsrc2
    wire [31:0] evsrc3_mask;              // EVSRC3.MASK [31:0] ext, strobe wen_evsrc3
    wire [31:0] evsrc3_mask_rdata;        // EVSRC3.MASK [31:0] ext read data, drive it; read strobe ren_evsrc3
    wire        shr_refused;              // error line of wen_word0, wen_word1, wen_word2, wen_word3, wen_word4, wen_word5, wen_word6, wen_word7, wen_word8, wen_word9, wen_word10, wen_word11, wen_word12, wen_word13, wen_word14, wen_word15, wen_owner4, wen_owner5, wen_owner6, wen_owner7, wen_owner8, wen_owner9, wen_owner10, wen_owner11, wen_owner12, wen_owner13, wen_owner14 and wen_owner15, drive it in your logic: a write to it while the line is high is answered with ERROR and has no write strobe; drive it from state, the address and the write data, never from a strobe of this zone

    // Address phase captured for the data phase
    // registered refusal (adr/bus-hready/): with REFUSAL_REGISTERED = 1 a write to a register whose refusal reads the write data waits one cycle to capture it
    localparam bus_refusal_registered = (REFUSAL_REGISTERED != 0);
    assign bus_gated = bus_refusal_registered && (bus_addr == 12'h000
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
               || bus_addr == 12'h07C);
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
    assign bus_refused_d = ((bus_wr_cap) && ((bus_addr == 12'h000)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h004)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h008)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h00C)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h010)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h014)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h018)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h01C)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h020)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h024)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h028)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h02C)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h030)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h034)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h038)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h03C)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h050)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h054)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h058)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h05C)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h060)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h064)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h068)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h06C)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h070)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h074)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h078)) && shr_refused)
          | ((bus_wr_cap) && ((bus_addr == 12'h07C)) && shr_refused);
    assign bus_refused = bus_refusal_registered ? (bus_miss
          | (bus_wr_ans & bus_refused_r))
          : (bus_miss
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h000)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h004)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h008)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h00C)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h010)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h014)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h018)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h01C)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h020)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h024)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h028)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h02C)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h030)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h034)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h038)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h03C)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h050)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h054)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h058)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h05C)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h060)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h064)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h068)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h06C)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h070)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h074)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h078)) && shr_refused)
          | ((bus_sel_r & bus_write_r) && ((bus_addr == 12'h07C)) && shr_refused));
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
               || bus_addr == 12'h0A4);
    assign hready = ~(bus_refused | bus_wr_cap);   // the first cycle of an ERROR is not ready, otherwise no wait states; and the capture cycle of a write to a register whose refusal reads the write data
    assign hresp  = bus_refused | bus_err2_r;   // the two-cycle AHB answer: hresp high in both (first not ready, second ready); ERROR: a refused write (bus_refused: an offset no register is at, a narrow write, an alias verb with a 1 for a field with no flop, a gate then: error or an error line of the register), which changes nothing

    // Which register is being written or read
    // write enable per register
    assign wen_word0 = bus_wr && (bus_addr == 12'h000);
    assign wen_word1 = bus_wr && (bus_addr == 12'h004);
    assign wen_word2 = bus_wr && (bus_addr == 12'h008);
    assign wen_word3 = bus_wr && (bus_addr == 12'h00C);
    assign wen_word4 = bus_wr && (bus_addr == 12'h010);
    assign wen_word5 = bus_wr && (bus_addr == 12'h014);
    assign wen_word6 = bus_wr && (bus_addr == 12'h018);
    assign wen_word7 = bus_wr && (bus_addr == 12'h01C);
    assign wen_word8 = bus_wr && (bus_addr == 12'h020);
    assign wen_word9 = bus_wr && (bus_addr == 12'h024);
    assign wen_word10 = bus_wr && (bus_addr == 12'h028);
    assign wen_word11 = bus_wr && (bus_addr == 12'h02C);
    assign wen_word12 = bus_wr && (bus_addr == 12'h030);
    assign wen_word13 = bus_wr && (bus_addr == 12'h034);
    assign wen_word14 = bus_wr && (bus_addr == 12'h038);
    assign wen_word15 = bus_wr && (bus_addr == 12'h03C);
    assign wen_owner0 = bus_wr && (bus_addr == 12'h040);
    assign wen_owner1 = bus_wr && (bus_addr == 12'h044);
    assign wen_owner2 = bus_wr && (bus_addr == 12'h048);
    assign wen_owner3 = bus_wr && (bus_addr == 12'h04C);
    assign wen_owner4 = bus_wr && (bus_addr == 12'h050);
    assign wen_owner5 = bus_wr && (bus_addr == 12'h054);
    assign wen_owner6 = bus_wr && (bus_addr == 12'h058);
    assign wen_owner7 = bus_wr && (bus_addr == 12'h05C);
    assign wen_owner8 = bus_wr && (bus_addr == 12'h060);
    assign wen_owner9 = bus_wr && (bus_addr == 12'h064);
    assign wen_owner10 = bus_wr && (bus_addr == 12'h068);
    assign wen_owner11 = bus_wr && (bus_addr == 12'h06C);
    assign wen_owner12 = bus_wr && (bus_addr == 12'h070);
    assign wen_owner13 = bus_wr && (bus_addr == 12'h074);
    assign wen_owner14 = bus_wr && (bus_addr == 12'h078);
    assign wen_owner15 = bus_wr && (bus_addr == 12'h07C);
    assign wen_intr = bus_wr && (bus_addr == 12'h080);
    assign wen_inte = bus_wr && (bus_addr == 12'h084);
    assign wen_ints = bus_wr && (bus_addr == 12'h088);
    assign wen_new = bus_wr && (bus_addr == 12'h08C);
    assign wen_identity = bus_wr && (bus_addr == 12'h090);
    assign wen_refused = bus_wr && (bus_addr == 12'h094);
    assign wen_evsrc0 = bus_wr && (bus_addr == 12'h098);
    assign wen_evsrc1 = bus_wr && (bus_addr == 12'h09C);
    assign wen_evsrc2 = bus_wr && (bus_addr == 12'h0A0);
    assign wen_evsrc3 = bus_wr && (bus_addr == 12'h0A4);

    // write attempt per register with an error: line (high for a refused write too, wen_<reg> is not; never drive an error line from it)
    assign try_word0 = bus_try && (bus_addr == 12'h000);
    assign try_word1 = bus_try && (bus_addr == 12'h004);
    assign try_word2 = bus_try && (bus_addr == 12'h008);
    assign try_word3 = bus_try && (bus_addr == 12'h00C);
    assign try_word4 = bus_try && (bus_addr == 12'h010);
    assign try_word5 = bus_try && (bus_addr == 12'h014);
    assign try_word6 = bus_try && (bus_addr == 12'h018);
    assign try_word7 = bus_try && (bus_addr == 12'h01C);
    assign try_word8 = bus_try && (bus_addr == 12'h020);
    assign try_word9 = bus_try && (bus_addr == 12'h024);
    assign try_word10 = bus_try && (bus_addr == 12'h028);
    assign try_word11 = bus_try && (bus_addr == 12'h02C);
    assign try_word12 = bus_try && (bus_addr == 12'h030);
    assign try_word13 = bus_try && (bus_addr == 12'h034);
    assign try_word14 = bus_try && (bus_addr == 12'h038);
    assign try_word15 = bus_try && (bus_addr == 12'h03C);
    assign try_owner4 = bus_try && (bus_addr == 12'h050);
    assign try_owner5 = bus_try && (bus_addr == 12'h054);
    assign try_owner6 = bus_try && (bus_addr == 12'h058);
    assign try_owner7 = bus_try && (bus_addr == 12'h05C);
    assign try_owner8 = bus_try && (bus_addr == 12'h060);
    assign try_owner9 = bus_try && (bus_addr == 12'h064);
    assign try_owner10 = bus_try && (bus_addr == 12'h068);
    assign try_owner11 = bus_try && (bus_addr == 12'h06C);
    assign try_owner12 = bus_try && (bus_addr == 12'h070);
    assign try_owner13 = bus_try && (bus_addr == 12'h074);
    assign try_owner14 = bus_try && (bus_addr == 12'h078);
    assign try_owner15 = bus_try && (bus_addr == 12'h07C);

    // read enable per register with a read-from-FIFO field
    assign ren_word0 = bus_rd && (bus_addr == 12'h000);
    assign ren_word1 = bus_rd && (bus_addr == 12'h004);
    assign ren_word2 = bus_rd && (bus_addr == 12'h008);
    assign ren_word3 = bus_rd && (bus_addr == 12'h00C);
    assign ren_word4 = bus_rd && (bus_addr == 12'h010);
    assign ren_word5 = bus_rd && (bus_addr == 12'h014);
    assign ren_word6 = bus_rd && (bus_addr == 12'h018);
    assign ren_word7 = bus_rd && (bus_addr == 12'h01C);
    assign ren_word8 = bus_rd && (bus_addr == 12'h020);
    assign ren_word9 = bus_rd && (bus_addr == 12'h024);
    assign ren_word10 = bus_rd && (bus_addr == 12'h028);
    assign ren_word11 = bus_rd && (bus_addr == 12'h02C);
    assign ren_word12 = bus_rd && (bus_addr == 12'h030);
    assign ren_word13 = bus_rd && (bus_addr == 12'h034);
    assign ren_word14 = bus_rd && (bus_addr == 12'h038);
    assign ren_word15 = bus_rd && (bus_addr == 12'h03C);
    assign ren_owner0 = bus_rd && (bus_addr == 12'h040);
    assign ren_owner1 = bus_rd && (bus_addr == 12'h044);
    assign ren_owner2 = bus_rd && (bus_addr == 12'h048);
    assign ren_owner3 = bus_rd && (bus_addr == 12'h04C);
    assign ren_owner4 = bus_rd && (bus_addr == 12'h050);
    assign ren_owner5 = bus_rd && (bus_addr == 12'h054);
    assign ren_owner6 = bus_rd && (bus_addr == 12'h058);
    assign ren_owner7 = bus_rd && (bus_addr == 12'h05C);
    assign ren_owner8 = bus_rd && (bus_addr == 12'h060);
    assign ren_owner9 = bus_rd && (bus_addr == 12'h064);
    assign ren_owner10 = bus_rd && (bus_addr == 12'h068);
    assign ren_owner11 = bus_rd && (bus_addr == 12'h06C);
    assign ren_owner12 = bus_rd && (bus_addr == 12'h070);
    assign ren_owner13 = bus_rd && (bus_addr == 12'h074);
    assign ren_owner14 = bus_rd && (bus_addr == 12'h078);
    assign ren_owner15 = bus_rd && (bus_addr == 12'h07C);
    assign ren_intr = bus_rd && (bus_addr == 12'h080);
    assign ren_inte = bus_rd && (bus_addr == 12'h084);
    assign ren_ints = bus_rd && (bus_addr == 12'h088);
    assign ren_new = bus_rd && (bus_addr == 12'h08C);
    assign ren_identity = bus_rd && (bus_addr == 12'h090);
    assign ren_refused = bus_rd && (bus_addr == 12'h094);
    assign ren_evsrc0 = bus_rd && (bus_addr == 12'h098);
    assign ren_evsrc1 = bus_rd && (bus_addr == 12'h09C);
    assign ren_evsrc2 = bus_rd && (bus_addr == 12'h0A0);
    assign ren_evsrc3 = bus_rd && (bus_addr == 12'h0A4);

    // Fields connected to their flops, the write data and the module ports
    assign word0_value = bus_wdata[31:0];
    assign word1_value = bus_wdata[31:0];
    assign word2_value = bus_wdata[31:0];
    assign word3_value = bus_wdata[31:0];
    assign word4_value = bus_wdata[31:0];
    assign word5_value = bus_wdata[31:0];
    assign word6_value = bus_wdata[31:0];
    assign word7_value = bus_wdata[31:0];
    assign word8_value = bus_wdata[31:0];
    assign word9_value = bus_wdata[31:0];
    assign word10_value = bus_wdata[31:0];
    assign word11_value = bus_wdata[31:0];
    assign word12_value = bus_wdata[31:0];
    assign word13_value = bus_wdata[31:0];
    assign word14_value = bus_wdata[31:0];
    assign word15_value = bus_wdata[31:0];
    assign owner0_owner = bus_wdata[3:0];
    assign owner1_owner = bus_wdata[3:0];
    assign owner2_owner = bus_wdata[3:0];
    assign owner3_owner = bus_wdata[3:0];
    assign owner4_owner = bus_wdata[3:0];
    assign owner5_owner = bus_wdata[3:0];
    assign owner6_owner = bus_wdata[3:0];
    assign owner7_owner = bus_wdata[3:0];
    assign owner8_owner = bus_wdata[3:0];
    assign owner9_owner = bus_wdata[3:0];
    assign owner10_owner = bus_wdata[3:0];
    assign owner11_owner = bus_wdata[3:0];
    assign owner12_owner = bus_wdata[3:0];
    assign owner13_owner = bus_wdata[3:0];
    assign owner14_owner = bus_wdata[3:0];
    assign owner15_owner = bus_wdata[3:0];
    assign intr_written = bus_wdata[7:0];
    assign inte_written = bus_wdata[7:0];
    assign ints_written = bus_wdata[7:0];
    assign new_word = bus_wdata[7:0];
    assign identity_n = bus_wdata[7:0];
    assign identity_owner_en = bus_wdata[8:8];
    assign identity_irq_en = bus_wdata[9:9];
    assign identity_dreq_en = bus_wdata[10:10];
    assign refused_code = bus_wdata[9:0];
    assign evsrc0_mask = bus_wdata[31:0];
    assign evsrc1_mask = bus_wdata[31:0];
    assign evsrc2_mask = bus_wdata[31:0];
    assign evsrc3_mask = bus_wdata[31:0];

    // Read mux: bus_rdata by register address
    always_comb begin
        bus_rdata = 32'h0;
        if (bus_rd) begin
            case (bus_addr)
                12'h000: begin
                    bus_rdata[31:0] = word0_value_rdata;
                end
                12'h004: begin
                    bus_rdata[31:0] = word1_value_rdata;
                end
                12'h008: begin
                    bus_rdata[31:0] = word2_value_rdata;
                end
                12'h00C: begin
                    bus_rdata[31:0] = word3_value_rdata;
                end
                12'h010: begin
                    bus_rdata[31:0] = word4_value_rdata;
                end
                12'h014: begin
                    bus_rdata[31:0] = word5_value_rdata;
                end
                12'h018: begin
                    bus_rdata[31:0] = word6_value_rdata;
                end
                12'h01C: begin
                    bus_rdata[31:0] = word7_value_rdata;
                end
                12'h020: begin
                    bus_rdata[31:0] = word8_value_rdata;
                end
                12'h024: begin
                    bus_rdata[31:0] = word9_value_rdata;
                end
                12'h028: begin
                    bus_rdata[31:0] = word10_value_rdata;
                end
                12'h02C: begin
                    bus_rdata[31:0] = word11_value_rdata;
                end
                12'h030: begin
                    bus_rdata[31:0] = word12_value_rdata;
                end
                12'h034: begin
                    bus_rdata[31:0] = word13_value_rdata;
                end
                12'h038: begin
                    bus_rdata[31:0] = word14_value_rdata;
                end
                12'h03C: begin
                    bus_rdata[31:0] = word15_value_rdata;
                end
                12'h040: begin
                    bus_rdata[3:0] = owner0_owner_rdata;
                end
                12'h044: begin
                    bus_rdata[3:0] = owner1_owner_rdata;
                end
                12'h048: begin
                    bus_rdata[3:0] = owner2_owner_rdata;
                end
                12'h04C: begin
                    bus_rdata[3:0] = owner3_owner_rdata;
                end
                12'h050: begin
                    bus_rdata[3:0] = owner4_owner_rdata;
                end
                12'h054: begin
                    bus_rdata[3:0] = owner5_owner_rdata;
                end
                12'h058: begin
                    bus_rdata[3:0] = owner6_owner_rdata;
                end
                12'h05C: begin
                    bus_rdata[3:0] = owner7_owner_rdata;
                end
                12'h060: begin
                    bus_rdata[3:0] = owner8_owner_rdata;
                end
                12'h064: begin
                    bus_rdata[3:0] = owner9_owner_rdata;
                end
                12'h068: begin
                    bus_rdata[3:0] = owner10_owner_rdata;
                end
                12'h06C: begin
                    bus_rdata[3:0] = owner11_owner_rdata;
                end
                12'h070: begin
                    bus_rdata[3:0] = owner12_owner_rdata;
                end
                12'h074: begin
                    bus_rdata[3:0] = owner13_owner_rdata;
                end
                12'h078: begin
                    bus_rdata[3:0] = owner14_owner_rdata;
                end
                12'h07C: begin
                    bus_rdata[3:0] = owner15_owner_rdata;
                end
                12'h080: begin
                    bus_rdata[7:0] = intr_written_rdata;
                end
                12'h084: begin
                    bus_rdata[7:0] = inte_written_rdata;
                end
                12'h088: begin
                    bus_rdata[7:0] = ints_written_rdata;
                end
                12'h08C: begin
                    bus_rdata[7:0] = new_word_rdata;
                end
                12'h090: begin
                    bus_rdata[7:0] = identity_n_rdata;
                    bus_rdata[8:8] = identity_owner_en_rdata;
                    bus_rdata[9:9] = identity_irq_en_rdata;
                    bus_rdata[10:10] = identity_dreq_en_rdata;
                end
                12'h094: begin
                    bus_rdata[9:0] = refused_code_rdata;
                end
                12'h098: begin
                    bus_rdata[31:0] = evsrc0_mask_rdata;
                end
                12'h09C: begin
                    bus_rdata[31:0] = evsrc1_mask_rdata;
                end
                12'h0A0: begin
                    bus_rdata[31:0] = evsrc2_mask_rdata;
                end
                12'h0A4: begin
                    bus_rdata[31:0] = evsrc3_mask_rdata;
                end
                default: ;
            endcase
        end
    end

    // Bus signals nothing in this zone reads, read here on purpose
    wire _unused = &{1'b0, haddr[31:12], htrans[0], try_word0, try_word1, try_word2, try_word3, try_word4, try_word5, try_word6, try_word7, try_word8, try_word9, try_word10, try_word11, try_word12, try_word13, try_word14, try_word15, try_owner4, try_owner5, try_owner6, try_owner7, try_owner8, try_owner9, try_owner10, try_owner11, try_owner12, try_owner13, try_owner14, try_owner15};

// hw-proj: GENERATE END

// =====================================================================================================================
// Hand logic: psm_shreg behind the zone
// =====================================================================================================================
// Four general words plus ADC word 4. Other word addresses read zero,
// and their writes use the same refusal path as writes to the fixed ADC word.
wire wen_any = wen_word0 | wen_word1 | wen_word2 | wen_word3 | wen_word4 | wen_word5 | wen_word6 | wen_word7 |
               wen_word8 | wen_word9 | wen_word10 | wen_word11 | wen_word12 | wen_word13 | wen_word14 | wen_word15
               | wen_owner0 | wen_owner1 | wen_owner2 | wen_owner3 | wen_owner4 | wen_owner5 | wen_owner6 |
               wen_owner7 | wen_owner8 | wen_owner9 | wen_owner10 | wen_owner11 | wen_owner12 | wen_owner13 |
               wen_owner14 | wen_owner15 | wen_intr | wen_inte | wen_ints | wen_new | wen_identity | wen_refused |
               wen_evsrc0 | wen_evsrc1 | wen_evsrc2 | wen_evsrc3;
wire ren_any = ren_word0 | ren_word1 | ren_word2 | ren_word3 | ren_word4 | ren_word5 | ren_word6 | ren_word7 |
               ren_word8 | ren_word9 | ren_word10 | ren_word11 | ren_word12 | ren_word13 | ren_word14 | ren_word15
               | ren_owner0 | ren_owner1 | ren_owner2 | ren_owner3 | ren_owner4 | ren_owner5 | ren_owner6 |
               ren_owner7 | ren_owner8 | ren_owner9 | ren_owner10 | ren_owner11 | ren_owner12 | ren_owner13 |
               ren_owner14 | ren_owner15 | ren_intr | ren_inte | ren_ints | ren_new | ren_identity | ren_refused |
               ren_evsrc0 | ren_evsrc1 | ren_evsrc2 | ren_evsrc3;
// a bus write attempt at an address the zone gates (before the gate): REFUSED bit 6 when psm_shreg refuses it
wire try_any = try_word0 | try_word1 | try_word2 | try_word3 | try_word4 | try_word5 | try_word6 | try_word7 |
               try_word8 | try_word9 | try_word10 | try_word11 | try_word12 | try_word13 | try_word14 | try_word15 |
               try_owner4 | try_owner5 | try_owner6 | try_owner7 |
               try_owner8 | try_owner9 | try_owner10 | try_owner11 | try_owner12 | try_owner13 | try_owner14 |
               try_owner15;
wire [31:0] sh_rdata;
wire        sh_err;       // reg_err: from the strobe, unused (a loop if it drove shr_refused)
wire        sh_refuse;    // reg_refuse: the refusal of a write at bus_addr, from state and address only

psm_shreg #(.N(5), .ADC_BOX(4), .OWNER_EN(1), .IRQ_EN(1), .DREQ_EN(0), .NEV(4)) u_shreg (
    .clk       (clk),
    .rst_n     (rst_n),
    .wr_req    (wr_req),
    .wr_idx    (wr_idx),
    .wr_data   (wr_data),
    .wr_err    (wr_err),
    .rd_idx    (rd_idx),
    .rd_data   (rd_data),
    .ext_wr_req  (ext_wr_req),
    .ext_wr_idx  (ext_wr_idx),
    .ext_wr_data (ext_wr_data),
    .ext_wr_err  (ext_wr_err),
    .words     (words),
    .written   (written),
    .irq       (shr_irq),
    /* verilator lint_off PINCONNECTEMPTY */
    .dreq      (),
    /* verilator lint_on PINCONNECTEMPTY */
    .emit      (emit),
    .evline    (evline),
    .reg_addr  (bus_addr),
    .reg_wdata (bus_wdata),
    .reg_we    (wen_any),
    .reg_re    (ren_any),
    .reg_try   (try_any),
    .reg_miss  (bus_sel_r & bus_write_r & bus_miss),   // a write at an unclaimed offset: ERROR, REFUSED bit 6 (req-psmx-10)
    .reg_rdata (sh_rdata),
    .reg_err   (sh_err),
    .reg_refuse(sh_refuse)
);

// a refused WORD write, or a write of WORD / OWNER k >= N: ERROR (the zone ANDs it with a write at a gated offset)
assign shr_refused = sh_refuse;

// read data: psm_shreg answers for the address of the read in progress
assign word0_value_rdata       = sh_rdata;
assign word1_value_rdata       = sh_rdata;
assign word2_value_rdata       = sh_rdata;
assign word3_value_rdata       = sh_rdata;
assign word4_value_rdata      = sh_rdata;
assign word5_value_rdata      = sh_rdata;
assign word6_value_rdata      = sh_rdata;
assign word7_value_rdata      = sh_rdata;
assign word8_value_rdata      = sh_rdata;
assign word9_value_rdata      = sh_rdata;
assign word10_value_rdata     = sh_rdata;
assign word11_value_rdata     = sh_rdata;
assign word12_value_rdata     = sh_rdata;
assign word13_value_rdata     = sh_rdata;
assign word14_value_rdata     = sh_rdata;
assign word15_value_rdata     = sh_rdata;
assign owner0_owner_rdata      = sh_rdata[3:0];
assign owner1_owner_rdata      = sh_rdata[3:0];
assign owner2_owner_rdata      = sh_rdata[3:0];
assign owner3_owner_rdata      = sh_rdata[3:0];
assign owner4_owner_rdata     = sh_rdata[3:0];
assign owner5_owner_rdata     = sh_rdata[3:0];
assign owner6_owner_rdata     = sh_rdata[3:0];
assign owner7_owner_rdata     = sh_rdata[3:0];
assign owner8_owner_rdata     = sh_rdata[3:0];
assign owner9_owner_rdata     = sh_rdata[3:0];
assign owner10_owner_rdata    = sh_rdata[3:0];
assign owner11_owner_rdata    = sh_rdata[3:0];
assign owner12_owner_rdata    = sh_rdata[3:0];
assign owner13_owner_rdata    = sh_rdata[3:0];
assign owner14_owner_rdata    = sh_rdata[3:0];
assign owner15_owner_rdata    = sh_rdata[3:0];
assign intr_written_rdata      = sh_rdata[7:0];
assign inte_written_rdata      = sh_rdata[7:0];
assign ints_written_rdata      = sh_rdata[7:0];
assign new_word_rdata          = sh_rdata[7:0];
assign refused_code_rdata      = sh_rdata[9:0];
assign evsrc0_mask_rdata       = sh_rdata;
assign evsrc1_mask_rdata       = sh_rdata;
assign evsrc2_mask_rdata       = sh_rdata;
assign evsrc3_mask_rdata       = sh_rdata;
assign identity_n_rdata        = sh_rdata[7:0];
assign identity_owner_en_rdata = sh_rdata[8];
assign identity_irq_en_rdata   = sh_rdata[9];
assign identity_dreq_en_rdata  = sh_rdata[10];

/* verilator lint_off UNUSEDSIGNAL */
wire _unused_hand = &{1'b0, sh_rdata[31:11], sh_err, word0_value, word1_value, word2_value, word3_value, owner0_owner,
                      owner1_owner, owner2_owner, owner3_owner, intr_written, inte_written, ints_written, new_word,
                      identity_n, identity_owner_en, identity_irq_en, identity_dreq_en,
                      word4_value, word5_value, word6_value, word7_value, word8_value, word9_value, word10_value, word11_value, word12_value, word13_value, word14_value, word15_value,
                      owner4_owner, owner5_owner, owner6_owner, owner7_owner, owner8_owner, owner9_owner, owner10_owner, owner11_owner, owner12_owner, owner13_owner, owner14_owner, owner15_owner,
                      refused_code, evsrc0_mask, evsrc1_mask, evsrc2_mask, evsrc3_mask};
/* verilator lint_on UNUSEDSIGNAL */

endmodule

`default_nettype wire
