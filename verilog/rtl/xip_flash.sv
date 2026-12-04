// XIP flash window: ahb_cache_readonly in front of spimemio (picosoc's QSPI
// reader, adr memory/xip-qspi-v2): 03h or EBh reads, SCK = clk/2. One AHB-Lite
// slave on the main crossbar; the reader's registers are xip_ctrl0's (APB),
// whose fields come in on the cfg_* ports. The flash pins cs_n, sck, io0 out and
// io1 in are fixed pins in doc/pinout.yaml, live from reset so the chip boots
// from flash before any FUNCSEL is written; the other IO ports reach no pad yet
// (each IO pad a bidirectional fixed pin, hw-proj fixed: {out, oe, in}; io2 pad 36, io3 pad 37).
//
// The crossbar is NONSEQ-only with no hready input to its slaves, so the
// cache's hready input is its own hready_resp, as in the hand-written top
// this replaces. The cache's fill port (dst_*, AHB-Lite master) is adapted
// here to spimemio's valid/ready read port: an address phase is held as a
// pending read (pend, pend_addr) until ready; a write is answered OKAY at once
// and reaches nothing (the flash is read-only through XIP, req-xip-4). While
// XIP_CTRL.BITBANG is 1 (bit-bang) spimemio answers no read, so a pending read is
// answered with the two-cycle ERROR instead (a fill in flight when BITBANG goes
// 1); every access that starts while BITBANG is 1, a cache hit and a write
// included, is answered ERROR by the guard in front of the cache (BUG-0216):
// software that touches the window during bit-bang gets a bus fault, never a
// wait and never a stale word.
//
// The cache drops every line on reset (its valid bits are flops) and on
// XIP_CTRL.FLUSH (cfg_flush, one clk). Our copies of ahb_cache_readonly /
// cache_mem_set_associative (libfpga 9d50e12) and spimemio carry their own
// change lists.
//
// The block bounds its own wait (spec xip_flash, adr bus/no-bus-status-v1: the
// chip has no bus timeout). A healthy miss holds hready low at most about 450
// clk and the reader never waits on the flash (a dead flash reads as its pins),
// so only a fault in this logic can hold hready low for TIMEOUT clk. Then the
// guard answers the two-cycle AHB ERROR itself and the window stays dead: every
// later access is answered ERROR at once until the XIP block is reset. The
// children share our rst_n, so the stuck fill cannot be cancelled; it never
// reaches the bus again (its htrans is held IDLE and its hready is not passed on).

`default_nettype none

module xip_flash #(
    parameter N_WAYS = 1,
    parameter W_LINE = 128,  // 4-word lines (BUG-0113)
    parameter DEPTH  = 256,    // 256 lines x 16 B = 4 KB (A-4K: the data in a 1024x32 SRAM macro)
    parameter TIMEOUT = 512    // clk of hready low before the guard answers ERROR (> the 450 worst case)
) (
    input  wire        clk,
    input  wire        rst_n,

    // AHB-Lite slave
    input  wire [31:0] haddr,
    input  wire        hwrite,
    input  wire [1:0]  htrans,
    input  wire [2:0]  hsize,
    input  wire [31:0] hwdata,
    output wire [31:0] hrdata,
    output wire        hready,
    output wire        hresp,

    // Flash pins (pads: cs_n 39, sck 40, io0 41, io1 42, io2 36, io3 37; each IO bidirectional)
    output wire        flash_cs_n,
    output wire        flash_sck,
    output wire        flash_io0_out,  // io0 out (pad 41)
    output wire        flash_io0_oe,
    input  wire        flash_io0_in,
    output wire        flash_io1_out,
    output wire        flash_io1_oe,
    input  wire        flash_io1_in,   // io1 in (pad 42)
    output wire        flash_io2_out,
    output wire        flash_io2_oe,
    input  wire        flash_io2_in,
    output wire        flash_io3_out,
    output wire        flash_io3_oe,
    input  wire        flash_io3_in,

    // Reader control (xip_ctrl0: XIP_CTRL fields, XIP_STAT inputs)
    input  wire        cfg_write,
    input  wire        cfg_flush,
    input  wire        cfg_bitbang,   // XIP_CTRL.BITBANG: 1 = software drives the pins
    input  wire        cfg_sample_dly,
    input  wire        cfg_qspi,
    input  wire        cfg_cont,
    input  wire [3:0]  cfg_dummy,
    input  wire [3:0]  cfg_oe,
    input  wire        cfg_csb,
    input  wire        cfg_clk,
    input  wire [3:0]  cfg_do,
    output wire [3:0]  pins_in,
    output wire        dead,
    output wire        fill_busy
);

// hw-proj: GENERATE BEGIN

    // Wires of the children
    // children: cache (ahb_cache_readonly)
    wire        cache_invalidate;      // in
    wire [31:0] cache_src_haddr;       // in
    wire        cache_src_hwrite;      // in
    wire [1:0]  cache_src_htrans;      // in
    wire [2:0]  cache_src_hsize;       // in
    wire [31:0] cache_src_hwdata;      // in
    wire [31:0] cache_src_hrdata;      // out
    wire        cache_src_hready;      // out
    wire        cache_src_hresp;       // out
    wire [31:0] cache_dst_haddr;       // out
    wire        cache_dst_hwrite;      // out
    wire [1:0]  cache_dst_htrans;      // out
    wire [2:0]  cache_dst_hsize;       // out
    wire [31:0] cache_dst_hwdata;      // out
    wire [31:0] cache_dst_hrdata;      // in
    wire        cache_dst_hready;      // in
    wire        cache_dst_hresp;       // in

    // children: reader (spimemio)
    wire        reader_valid;          // in
    wire        reader_ready;          // out
    wire [23:0] reader_addr;           // in
    wire [31:0] reader_rdata;          // out
    wire        reader_flash_csb;      // out
    wire        reader_flash_clk;      // out
    wire        reader_flash_io0_oe;   // out
    wire        reader_flash_io1_oe;   // out
    wire        reader_flash_io2_oe;   // out
    wire        reader_flash_io3_oe;   // out
    wire        reader_flash_io0_do;   // out
    wire        reader_flash_io1_do;   // out
    wire        reader_flash_io2_do;   // out
    wire        reader_flash_io3_do;   // out
    wire        reader_flash_io0_di;   // in
    wire        reader_flash_io1_di;   // in
    wire        reader_flash_io2_di;   // in
    wire        reader_flash_io3_di;   // in
    wire        reader_cfg_write;      // in
    wire        reader_cfg_en;         // in
    wire        reader_cfg_sample_dly; // in
    wire        reader_cfg_qspi;       // in
    wire        reader_cfg_cont;       // in
    wire [3:0]  reader_cfg_dummy;      // in
    wire [3:0]  reader_cfg_oe;         // in
    wire        reader_cfg_csb;        // in
    wire        reader_cfg_clk;        // in
    wire [3:0]  reader_cfg_do;         // in

    // Instances of the children
    // children: cache (ahb_cache_readonly)
    ahb_cache_readonly #(
        .DEPTH(DEPTH),
        .N_WAYS(N_WAYS),
        .W_LINE(W_LINE)
    ) u_cache (
        .clk(clk),
        .rst_n(rst_n),
        .invalidate(cache_invalidate),
        .src_haddr(cache_src_haddr),
        .src_hwrite(cache_src_hwrite),
        .src_htrans(cache_src_htrans),
        .src_hsize(cache_src_hsize),
        .src_hwdata(cache_src_hwdata),
        .src_hrdata(cache_src_hrdata),
        .src_hready(cache_src_hready),
        .src_hresp(cache_src_hresp),
        .dst_haddr(cache_dst_haddr),
        .dst_hwrite(cache_dst_hwrite),
        .dst_htrans(cache_dst_htrans),
        .dst_hsize(cache_dst_hsize),
        .dst_hwdata(cache_dst_hwdata),
        .dst_hrdata(cache_dst_hrdata),
        .dst_hready(cache_dst_hready),
        .dst_hresp(cache_dst_hresp)
    );

    // children: reader (spimemio)
    spimemio u_reader (
        .clk(clk),
        .rst_n(rst_n),
        .valid(reader_valid),
        .ready(reader_ready),
        .addr(reader_addr),
        .rdata(reader_rdata),
        .flash_csb(reader_flash_csb),
        .flash_clk(reader_flash_clk),
        .flash_io0_oe(reader_flash_io0_oe),
        .flash_io1_oe(reader_flash_io1_oe),
        .flash_io2_oe(reader_flash_io2_oe),
        .flash_io3_oe(reader_flash_io3_oe),
        .flash_io0_do(reader_flash_io0_do),
        .flash_io1_do(reader_flash_io1_do),
        .flash_io2_do(reader_flash_io2_do),
        .flash_io3_do(reader_flash_io3_do),
        .flash_io0_di(reader_flash_io0_di),
        .flash_io1_di(reader_flash_io1_di),
        .flash_io2_di(reader_flash_io2_di),
        .flash_io3_di(reader_flash_io3_di),
        .cfg_write(reader_cfg_write),
        .cfg_en(reader_cfg_en),
        .cfg_sample_dly(reader_cfg_sample_dly),
        .cfg_qspi(reader_cfg_qspi),
        .cfg_cont(reader_cfg_cont),
        .cfg_dummy(reader_cfg_dummy),
        .cfg_oe(reader_cfg_oe),
        .cfg_csb(reader_cfg_csb),
        .cfg_clk(reader_cfg_clk),
        .cfg_do(reader_cfg_do)
    );

// hw-proj: GENERATE END

// The cache's source port is the bus slave; its destination port is adapted
// to the reader below. The guard sits in front of the cache and answers the
// bus itself in two cases, each with the two-cycle AHB ERROR (err_ph0 hready
// low, err_ph1 hready high, both hresp high, hrdata 0):
//   - blocked: every address phase (read, cache hit, write) taken while the
//     window is dead or XIP_CTRL.BITBANG is 1 (BUG-0216: the window is not
//     available; the cache never sees it);
//   - timeout: a data phase the cache holds with hready low for TIMEOUT clk;
//     the guard answers it and dead_q is set (req-xip-5).
// cache_dp says the cache owns the data phase in progress: one it took before
// the window was blocked is still answered by the cache (a fill in flight when
// BITBANG goes 1 ends in the fill adapter's own ERROR below), never swallowed.
localparam W_CNT = $clog2(TIMEOUT + 1);
reg [W_CNT-1:0] wait_cnt;
reg             err_ph0, err_ph1, dead_q, cache_dp;
wire            blocked  = dead_q || cfg_bitbang;
wire            guard_dp = err_ph0 || err_ph1;
wire            timeout  = cache_dp && !cache_src_hready && wait_cnt == TIMEOUT - 1;
wire            take     = hready && htrans[1];   // an address phase taken this clk

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        wait_cnt <= {W_CNT{1'b0}};
        err_ph0  <= 1'b0;
        err_ph1  <= 1'b0;
        dead_q   <= 1'b0;
        cache_dp <= 1'b0;
    end else begin
        err_ph1 <= err_ph0;
        if (timeout)
            dead_q <= 1'b1;
        if (!cache_dp || cache_src_hready)
            wait_cnt <= {W_CNT{1'b0}};
        else
            wait_cnt <= wait_cnt + 1'b1;
        err_ph0  <= timeout || take && blocked;
        cache_dp <= take ? !blocked : cache_dp && !cache_src_hready && !timeout;
    end
end

assign dead               = dead_q;
assign hready             = guard_dp ? !err_ph0 : cache_dp ? cache_src_hready : 1'b1;
assign hresp              = guard_dp || (cache_dp && cache_src_hresp);
assign hrdata             = cache_dp ? cache_src_hrdata : 32'h0;
assign cache_src_haddr    = haddr;
assign cache_src_hwrite   = hwrite;
assign cache_src_htrans   = blocked || err_ph0 ? 2'b00 : htrans;
assign cache_src_hsize    = hsize;
assign cache_src_hwdata   = hwdata;
assign cache_invalidate   = cfg_flush;

// Fill adapter: cache dst (AHB-Lite master) -> reader valid/ready. pend holds
// a read's data phase; it ends when the reader is ready (OKAY, the word) or,
// in bit-bang mode, with the two-cycle ERROR (bb_err1 hready low, bb_err2
// hready high, both hresp high). A write has no pending phase: OKAY at once.
reg        pend;
reg [23:0] pend_addr;
reg        bb_err2;
wire       bb_err1  = pend && cfg_bitbang && !bb_err2;
wire       rd_done  = pend && !cfg_bitbang && reader_ready;
wire       dst_hrdy = !pend || rd_done || bb_err2;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        pend      <= 1'b0;
        pend_addr <= 24'h0;
        bb_err2   <= 1'b0;
    end else begin
        bb_err2 <= bb_err1;
        if (dst_hrdy) begin
            pend <= cache_dst_htrans[1] && !cache_dst_hwrite;
            if (cache_dst_htrans[1])
                pend_addr <= {cache_dst_haddr[23:2], 2'b00};
        end
    end
end

assign reader_valid       = pend && !cfg_bitbang;
assign reader_addr        = pend_addr;
assign cache_dst_hrdata   = reader_rdata;
assign cache_dst_hready   = dst_hrdy;
assign cache_dst_hresp    = bb_err1 || bb_err2;

// fill_busy: a line fill is in flight, from the cache's first address phase to
// the reader's last word (the cache issues the next word's address phase in the
// clk the last ends, so it stays high over the whole fill and drops for at least
// the clk of S_MISS_DONE). xip_ctrl0 holds a write of XIP_CTRL while it is high
// (busy_write stall), so a write never restarts the reader under a fill and the
// 450-clk bound holds (BUG-0222). Low while the window is dead: a fill that never
// ends must not hold XIP_CTRL (the stall's max bounds it anyway).
assign fill_busy = (pend || cache_dst_htrans[1] && !cache_dst_hwrite) && !dead_q;

// Reader control and pins.
assign reader_cfg_write      = cfg_write;
assign reader_cfg_en         = !cfg_bitbang;   // spimemio keeps its EN sense (1 = reader)
assign reader_cfg_sample_dly = cfg_sample_dly;
assign reader_cfg_qspi       = cfg_qspi;
assign reader_cfg_cont       = cfg_cont && cfg_qspi;   // CRM only in EBh: in 03h it would make a jump skip the command (BUG-0217)
assign reader_cfg_dummy      = cfg_dummy;
assign reader_cfg_oe         = cfg_oe;
assign reader_cfg_csb        = cfg_csb;
assign reader_cfg_clk        = cfg_clk;
assign reader_cfg_do         = cfg_do;

assign flash_cs_n    = reader_flash_csb;
assign flash_sck     = reader_flash_clk;
assign flash_io0_out = reader_flash_io0_do;
assign flash_io0_oe  = reader_flash_io0_oe;
assign flash_io1_out = reader_flash_io1_do;
assign flash_io1_oe  = reader_flash_io1_oe;
assign flash_io2_out = reader_flash_io2_do;
assign flash_io2_oe  = reader_flash_io2_oe;
assign flash_io3_out = reader_flash_io3_do;
assign flash_io3_oe  = reader_flash_io3_oe;
assign reader_flash_io0_di = flash_io0_in;
assign reader_flash_io1_di = flash_io1_in;
assign reader_flash_io2_di = flash_io2_in;
assign reader_flash_io3_di = flash_io3_in;

// XIP_STAT.IO_IN: the pins through two flops (bit-bang reads the flash here).
reg [3:0] pins_s1, pins_s2;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        pins_s1 <= 4'h0;
        pins_s2 <= 4'h0;
    end else begin
        pins_s1 <= {flash_io3_in, flash_io2_in, flash_io1_in, flash_io0_in};
        pins_s2 <= pins_s1;
    end
end
assign pins_in = pins_s2;

endmodule
