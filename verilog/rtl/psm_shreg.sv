// psm_shreg.sv — PSM fabric: array-style shared registers between the PSM state machines and the bus
//
// Decisions: todo/spec-questions.md "PSM decisions (2026-11-30" ("owner agree all", "Shared registers, outputs",
// "Fabric versions"). Register map, choices and area: todo/psm/shreg_evhub_notes.md.
//
// Mailbox v2: adr peripherals/psm-mailbox-v2 (owner 2026-12-03).
//
// N words (boxes) of 32 bits (N = 1..8; base N = 8). Six SM ports in this order: 0-1 PSM-E SM0/SM1,
// 2-3 PSM-L0 SM0/SM1, 4-5 PSM-L1 SM0/SM1; the bus (CPU / DMA) is writer code 6.
// - One writer per word: OWNER k (4 bits, 0-5 = that SM, 6 = bus, 7 = nobody, 8 + e = ext writer port e (owner
//   2026-12-03: port 0 mlacc0's result word, port 1 adc0's latest result), 10-15 = nobody; reset 7). An SM write to a
//   word it does not own, or to an index >= N: wr_err[s] that clock (combinational), nothing stored; the same for an
//   ext port (ext_wr_err[e]). The bus writes WORD k only when OWNER k is 6 (BUG-0306): else, and for k >= N,
//   reg_refuse / reg_err, nothing stored. OWNER k is bus-writable at any time (seeding a box: OWNER 6, write, hand it
//   back). With OWNER_EN 1 a word has one writer, so no two writers store the same word in one clock.
// - OWNER_EN = 0: no OWNER registers, anyone may write (the bus too). Same-clock collision on one word: the lowest SM
//   index wins, then ext port 0, then ext port 1, then the bus; the losers get no error (their write is simply lost).
//   Index >= N still gives wr_err / ext_wr_err / reg_err.
// - REFUSED (0x094): bit c sticky when writer code c was refused (0-5 wr_err, 6 a bus write attempt reg_try that
//   reg_refuse refuses, or a write at an unclaimed offset (reg_miss; every bus write ERROR, a read never), 8 + e ext_wr_err), W1C; a refusal in the clock of the clear stays.
// - EVSRC j (0x098 + 4j, j < NEV): 32-bit mask over src = {emit, written[7:0]}; evline[j] = |(EVSRC j & src),
//   combinational from flops (written is registered; the EMIT lines are flops in the PSMs). Reset EVSRC j = 1 << j.
// - words: every word's current value (word k at [32k +: 32]), for mlacc0's mailbox input (owner 2026-12-03).
// - Reads (rd_idx per SM, bus WORD reads) are the current stored value, combinational, never consume, never stall;
//   index >= N reads 0. A read in the clock of a store returns the old value.
// - written[k]: registered one-clock pulse the clock AFTER word k was stored.
// - IRQ_EN: INTR[k] set on every store of word k (sticky, W1C; a store in the clock of the clear wins), INTE,
//   INTS = INTR & INTE, irq = |INTS.
// - DREQ_EN: NEW[k] set on a store of word k, cleared by a bus read (reg_re) of WORD k (a store in the same clock
//   wins: the read returned the old value); SM reads do not touch it; dreq[k] = NEW[k].
// A disabled feature has no flops: its outputs are 0 and its registers read 0.
//
// The register port is a simple one-clock strobe port (reg_we / reg_re with reg_addr, combinational reg_rdata /
// reg_err), as in psm_l_top; the hw-proj register zone may replace it. reg_refuse is the same refusal as reg_err
// without reg_we (BUG-0264): a function of reg_addr and the owner state only, the source of a zone's error line, whose
// write strobe (reg_we) is gated by that line (reg_err from reg_we would be a combinational loop). All offset decoding is in ONE always_comb
// block ("Register decode") that produces write strobes, read data and reg_err.

`default_nettype none

module psm_shreg #(
    parameter int N        = 4,
    parameter int OWNER_EN = 1,
    parameter int IRQ_EN   = 0,
    parameter int DREQ_EN  = 0,
    parameter int NEV      = 0,       // EVSRC lines (0: none; base 4)
    parameter int ADC_BOX  = 8       // Optional fixed owner 9; 8 leaves all owners programmable
) (
    input  wire            clk,
    input  wire            rst_n,
    // SM side: port s = bits [3s +: 3] / [32s +: 32]
    input  wire  [5:0]     wr_req,
    input  wire  [17:0]    wr_idx,
    input  wire  [191:0]   wr_data,
    output logic [5:0]     wr_err,
    input  wire  [17:0]    rd_idx,
    output logic [191:0]   rd_data,
    // ext writer ports, port e = writer code 8 + e = bits [e] / [3e +: 3] / [32e +: 32] (0 mlacc0, 1 adc0)
    input  wire  [1:0]     ext_wr_req,
    input  wire  [5:0]     ext_wr_idx,
    input  wire  [63:0]    ext_wr_data,
    output logic [1:0]     ext_wr_err,
    // every word's current value, word k at [32k +: 32]
    output logic [32*N-1:0] words,
    // outputs
    output logic [N-1:0]   written,
    output wire            irq,
    output wire  [N-1:0]   dreq,
    // EVSRC: the EMIT lines in, the selected lines out
    input  wire  [23:0]    emit,
    output logic [(NEV > 0 ? NEV : 1)-1:0] evline,
    // bus register port
    input  wire  [11:0]    reg_addr,
    input  wire  [31:0]    reg_wdata,
    input  wire            reg_we,
    input  wire            reg_re,
    input  wire            reg_try,        // a bus write attempt at reg_addr, before the zone's gate (one clock)
    input  wire            reg_miss,       // a bus write at an offset no register claims (the zone answers ERROR): REFUSED bit 6 (req-psmx-10)
    output logic [31:0]    reg_rdata,
    output logic           reg_err,
    output logic           reg_refuse      // a write at reg_addr would be refused (reg_err without reg_we): no strobe in it
);

    localparam int NS = 6;                    // SM ports
    localparam logic [3:0] OWN_NONE = 4'd7;
    localparam int         NE       = 2;      // ext writer ports, codes 8 and 9
    localparam logic [3:0] N4       = 4'(N);
    localparam int         IW       = (N > 1) ? $clog2(N) : 1;   // array index width

    localparam logic [11:0] A_WORD     = 12'h000;   // + 4k
    localparam logic [11:0] A_OWNER    = 12'h040;   // + 4k
    localparam logic [11:0] A_INTR     = 12'h080;
    localparam logic [11:0] A_INTE     = 12'h084;
    localparam logic [11:0] A_INTS     = 12'h088;
    localparam logic [11:0] A_NEW      = 12'h08C;
    localparam logic [11:0] A_IDENTITY = 12'h090;
    localparam logic [11:0] A_REFUSED  = 12'h094;
    localparam logic [11:0] A_EVSRC0   = 12'h098;   // + 4j, j < NEV

    // IDENTITY: [7:0] N, [8] OWNER_EN, [9] IRQ_EN, [10] DREQ_EN
    localparam logic [31:0] IDENTITY = {21'h0, (DREQ_EN != 0), (IRQ_EN != 0), (OWNER_EN != 0), 8'(N)};

    // ---------------------------------------------------------------------------------------------------------------
    // State
    logic [31:0]  word  [N];
    logic [3:0]   owner [N];      // constant OWN_NONE when OWNER_EN = 0 (no flops)
    logic [N-1:0] intr, inte, newf;
    logic [9:0]   refused;
    logic [31:0]  evsrc [4];

    // ---------------------------------------------------------------------------------------------------------------
    // Register decode (bus side): write strobes, read data, reg_err
    logic         b_word_we;      // bus write of WORD b_k, allowed
    logic         b_owner_we;     // bus write of OWNER b_k
    logic         b_intr_w1c, b_inte_we, b_ref_w1c;
    logic [3:0]   b_evsrc_we;
    logic         b_word_re;      // bus read of WORD b_k (clears NEW)
    logic [3:0]   b_k;

    always_comb begin
        b_word_we  = 1'b0;
        b_owner_we = 1'b0;
        b_intr_w1c = 1'b0;
        b_inte_we  = 1'b0;
        b_ref_w1c  = 1'b0;
        b_evsrc_we = 4'h0;
        b_word_re  = 1'b0;
        reg_err    = 1'b0;
        reg_refuse = 1'b0;
        reg_rdata  = 32'h0;
        b_k        = reg_addr[5:2];

        if (reg_addr[11:6] == A_WORD[11:6]) begin                 // 0x000 .. 0x03C  WORD k
            if (b_k < N4) begin
                reg_rdata = word[b_k[IW-1:0]];
                b_word_re = reg_re;
                if (OWNER_EN != 0 && owner[b_k[IW-1:0]] != 4'd6) begin
                    reg_refuse = 1'b1;                              // the bus is not the owner (BUG-0306)
                    reg_err    = reg_we;
                end else begin
                    b_word_we  = reg_we;
                end
            end else begin
                reg_refuse = 1'b1;                                  // no such word
                reg_err    = reg_we;
            end
        end else if (reg_addr[11:6] == A_OWNER[11:6]) begin       // 0x040 .. 0x07C  OWNER k
            if (b_k < N4) begin
                if (OWNER_EN != 0) reg_rdata = {28'h0, owner[b_k[IW-1:0]]};
                if (OWNER_EN != 0 && int'(b_k) == ADC_BOX) begin
                    reg_refuse = 1'b1;
                    reg_err = reg_we;
                end else begin
                    b_owner_we = reg_we;
                end
            end else begin
                reg_refuse = 1'b1;                                  // no such word
                reg_err    = reg_we;
            end
        end else begin
            case ({reg_addr[11:2], 2'b00})
                A_INTR:     begin reg_rdata = 32'(intr);        b_intr_w1c = reg_we; end
                A_INTE:     begin reg_rdata = 32'(inte);        b_inte_we  = reg_we; end
                A_INTS:           reg_rdata = 32'(intr & inte);
                A_NEW:            reg_rdata = 32'(newf);
                A_IDENTITY:       reg_rdata = IDENTITY;
                A_REFUSED:  begin reg_rdata = 32'(refused);     b_ref_w1c  = reg_we; end
                default: begin
                    reg_rdata = 32'h0;                          // unmapped: reads 0, writes ignored
                    for (int j = 0; j < NEV; j++)
                        if ({reg_addr[11:2], 2'b00} == A_EVSRC0 + 12'(4 * j)) begin
                            reg_rdata     = evsrc[j];
                            b_evsrc_we[j] = reg_we;
                        end
                end
            endcase
        end
    end

    // ---------------------------------------------------------------------------------------------------------------
    // SM write checks
    logic [NS-1:0] sm_ok;         // write accepted (owner + range)

    always_comb begin
        for (int s = 0; s < NS; s++) begin
            logic [2:0] idx;
            idx      = wr_idx[3*s +: 3];
            sm_ok[s] = 1'b0;
            wr_err[s] = 1'b0;
            if (wr_req[s]) begin
                if ({1'b0, idx} >= N4)
                    wr_err[s] = 1'b1;
                else if (OWNER_EN != 0 && owner[idx[IW-1:0]] != 4'(s))
                    wr_err[s] = 1'b1;
                else
                    sm_ok[s] = 1'b1;
            end
        end
    end

    // ext port write checks
    logic [NE-1:0] ext_ok;
    always_comb begin
        for (int e = 0; e < NE; e++) begin
            logic [2:0] idx;
            idx           = ext_wr_idx[3*e +: 3];
            ext_ok[e]     = 1'b0;
            ext_wr_err[e] = 1'b0;
            if (ext_wr_req[e]) begin
                if ({1'b0, idx} >= N4)
                    ext_wr_err[e] = 1'b1;
                else if (OWNER_EN != 0 && owner[idx[IW-1:0]] != 4'(8 + e))
                    ext_wr_err[e] = 1'b1;
                else
                    ext_ok[e] = 1'b1;
            end
        end
    end

    // Per word: the store enable and the data (lowest SM wins, then ext port 0, then ext port 1, then the bus)
    logic [N-1:0] st_en;
    logic [31:0]  st_data [N];

    always_comb begin
        for (int k = 0; k < N; k++) begin
            st_en[k]   = 1'b0;
            st_data[k] = reg_wdata;
            for (int s = NS - 1; s >= 0; s--) begin
                if (sm_ok[s] && wr_idx[3*s +: 3] == 3'(k)) begin
                    st_en[k]   = 1'b1;
                    st_data[k] = wr_data[32*s +: 32];
                end
            end
            for (int e = 0; e < NE; e++) begin
                if (!st_en[k] && ext_ok[e] && ext_wr_idx[3*e +: 3] == 3'(k)) begin
                    st_en[k]   = 1'b1;
                    st_data[k] = ext_wr_data[32*e +: 32];
                end
            end
            if (!st_en[k] && b_word_we && b_k[2:0] == 3'(k))
                st_en[k] = 1'b1;
        end
    end

    // ---------------------------------------------------------------------------------------------------------------
    // Words, written pulse
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int k = 0; k < N; k++)
                word[k] <= 32'h0;
            written <= '0;
        end else begin
            for (int k = 0; k < N; k++)
                if (st_en[k]) word[k] <= st_data[k];
            written <= st_en;
        end
    end

    // Owner
    generate
        if (OWNER_EN != 0) begin : g_owner
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    for (int k = 0; k < N; k++)
                        owner[k] <= (k == ADC_BOX) ? 4'd9 : OWN_NONE;
                end else if (b_owner_we) begin
                    owner[b_k[IW-1:0]] <= reg_wdata[3:0];
                end
            end
        end else begin : g_no_owner
            for (genvar k = 0; k < N; k++) begin : g_k
                assign owner[k] = OWN_NONE;
            end
        end
    endgenerate

    // IRQ
    generate
        if (IRQ_EN != 0) begin : g_irq
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    intr <= '0;
                    inte <= '0;
                end else begin
                    intr <= (intr & ~(b_intr_w1c ? reg_wdata[N-1:0] : '0)) | st_en;
                    if (b_inte_we) inte <= reg_wdata[N-1:0];
                end
            end
        end else begin : g_no_irq
            assign intr = '0;
            assign inte = '0;
        end
    endgenerate

    assign irq = |(intr & inte);

    // DREQ
    generate
        if (DREQ_EN != 0) begin : g_dreq
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    newf <= '0;
                end else begin
                    for (int k = 0; k < N; k++) begin
                        if (st_en[k])
                            newf[k] <= 1'b1;
                        else if (b_word_re && b_k[2:0] == 3'(k))
                            newf[k] <= 1'b0;
                    end
                end
            end
        end else begin : g_no_dreq
            assign newf = '0;
        end
    endgenerate

    assign dreq = newf;

    // REFUSED: sticky per writer code
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            refused <= '0;
        end else begin
            refused <= (refused & ~(b_ref_w1c ? reg_wdata[9:0] : 10'h0))
                     | {ext_wr_err, 1'b0, (reg_try & reg_refuse) | reg_miss, wr_err};
        end
    end

    // EVSRC
    wire [31:0] ev_src = {emit, 8'(written)};
    generate
        for (genvar j = 0; j < 4; j++) begin : g_ev
            if (j < NEV) begin : g_on
                always_ff @(posedge clk or negedge rst_n) begin
                    if (!rst_n)              evsrc[j] <= 32'h1 << j;
                    else if (b_evsrc_we[j])  evsrc[j] <= reg_wdata;
                end
                assign evline[j] = |(evsrc[j] & ev_src);
            end else begin : g_off
                assign evsrc[j] = 32'h0;
            end
        end
        if (NEV == 0) begin : g_no_ev
            assign evline = 1'b0;
        end
    endgenerate

    // ---------------------------------------------------------------------------------------------------------------
    // All words
    always_comb begin
        for (int k = 0; k < N; k++)
            words[32*k +: 32] = word[k];
    end

    // ---------------------------------------------------------------------------------------------------------------
    // SM read ports
    always_comb begin
        for (int s = 0; s < NS; s++) begin
            if ({1'b0, rd_idx[3*s +: 3]} < N4)
                rd_data[32*s +: 32] = word[rd_idx[3*s +: IW]];
            else
                rd_data[32*s +: 32] = 32'h0;
        end
    end

    // reg_addr[1:0] (byte lanes) and the upper reg_wdata bits are not used; the strobes of a disabled feature neither
    /* verilator lint_off UNUSEDSIGNAL */
    wire unused_ok = &{1'b0, reg_addr[1:0], reg_wdata, b_owner_we, b_intr_w1c, b_inte_we, b_word_re, b_evsrc_we, emit};
    /* verilator lint_on UNUSEDSIGNAL */

endmodule

`default_nettype wire
