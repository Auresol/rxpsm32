/**********************************************************************
 * DO WHAT THE FUCK YOU WANT TO AND DON'T BLAME US PUBLIC LICENSE     *
 *                    Version 3, April 2008                           *
 *                                                                    *
 * Copyright (C) 2021 Luke Wren                                       *
 *                                                                    *
 * Everyone is permitted to copy and distribute verbatim or modified  *
 * copies of this license document and accompanying software, and     *
 * changing either is allowed.                                        *
 *                                                                    *
 *   TERMS AND CONDITIONS FOR COPYING, DISTRIBUTION AND MODIFICATION  *
 *                                                                    *
 * 0. You just DO WHAT THE FUCK YOU WANT TO.                          *
 * 1. We're NOT RESPONSIBLE WHEN IT DOESN'T FUCKING WORK.             *
 *                                                                    *
 *********************************************************************/

// rxpsm32 copy of libfpga mem/ahb_cache_readonly.v (9d50e12), changed:
//
// 1. An `invalidate` input, passed to our cache_mem_set_associative (its valid
// bits are resettable flops there). xip_flash drives it from XIP_CTRL.FLUSH.
//
// 2. hw-proj AHB-Lite ports (2026-11-10). src_ is hw-proj's ahb-lite slave: one
// hready output (was src_hready_resp), no hready input (it was always tied to
// src_hready_resp by xip_flash), no hburst/hprot/hmastlock. dst_ is hw-proj's
// ahb-lite master: hready is an input (was dst_hready_resp; the dst_hready
// output, a copy of it, is gone), no hburst/hprot/hmastlock.
//
// 3. The line fill is NONSEQ single transfers at consecutive addresses, not an
// INCR burst (hw-proj's ahb-lite has no bursts). The addresses and the timing
// are the same; the SPI reader continues its open read by address (BUG-0113),
// so a fill is still one 03h command.
//
// 4. cache_mem_set_associative is the child u_mem (children:, 2026-11-10): hw-proj
// writes its instance and wires in the zone, so it can have a testbench of its own.
// The TMEM_PRELOAD / DMEM_PRELOAD parameters are gone (never set; the child keeps
// its own, default "").
//
// 5. The burst counter is also cleared when a dst ERROR ends a fill (S_ERR_PH0),
// not only in S_MISS_DONE: xip's bit-bang ERROR ends fills in the middle of the
// line (BUG-0219, 2026-12-01).

module ahb_cache_readonly #(
	parameter N_WAYS = 1,
	parameter W_ADDR = 32,
	parameter W_DATA = 32,
	// Cache line width must be be power of two times W_DATA. The cache will fill
	// one entire cache line on each miss, using a naturally-aligned burst.
	// Default: the chip's configuration (xip_flash passes the same), so a unit testbench tests it.
	parameter W_LINE = 128,
	parameter DEPTH = 256 // Capacity in bits = DEPTH * W_LINE * N_WAYS (4 KB, A-4K)
) (
	// Globals
	input wire                clk,
	input wire                rst_n,

	// Pulse: drop every cached line
	input wire                invalidate,

	// Upstream AHB-Lite slave (hw-proj ahb-lite, prefix src_)
	input  wire [W_ADDR-1:0]  src_haddr,
	input  wire               src_hwrite,
	input  wire [1:0]         src_htrans,
	input  wire [2:0]         src_hsize,
	input  wire [W_DATA-1:0]  src_hwdata,
	output wire [W_DATA-1:0]  src_hrdata,
	output wire               src_hready,
	output wire               src_hresp,

	// Downstream AHB-Lite master (hw-proj ahb-lite, prefix dst_)
	output wire [W_ADDR-1:0]  dst_haddr,
	output wire               dst_hwrite,
	output wire [1:0]         dst_htrans,
	output wire [2:0]         dst_hsize,
	output wire [W_DATA-1:0]  dst_hwdata,
	input  wire [W_DATA-1:0]  dst_hrdata,
	input  wire               dst_hready,
	input  wire               dst_hresp
);

// hw-proj: GENERATE BEGIN

    // Wires of the children
    // children: mem (cache_mem_set_associative)
    wire        mem_invalidate;         // in
    wire [31:0] mem_t_addr;             // in
    wire        mem_t_ren;              // in
    wire        mem_t_wen;              // in
    wire        mem_t_wvalid;           // in
    wire        mem_t_wdirty;           // in
    wire        mem_way_mask_direct;    // in
    wire        mem_way_mask_direct_en; // in
    wire        mem_hit;                // out
    wire        mem_dirty;              // out
    wire [31:0] mem_dirty_addr;         // out
    wire [31:0] mem_d_addr;             // in
    wire        mem_d_ren;              // in
    wire [3:0]  mem_d_wen;              // in
    wire [31:0] mem_wdata;              // in
    wire [31:0] mem_rdata;              // out

    // Instances of the children
    // children: mem (cache_mem_set_associative)
    cache_mem_set_associative #(
        .DEPTH(DEPTH),
        .N_WAYS(N_WAYS),
        .TRACK_DIRTY(0),
        .W_ADDR(W_ADDR),
        .W_DATA(W_DATA),
        .W_LINE(W_LINE)
    ) u_mem (
        .clk(clk),
        .rst_n(rst_n),
        .invalidate(mem_invalidate),
        .t_addr(mem_t_addr),
        .t_ren(mem_t_ren),
        .t_wen(mem_t_wen),
        .t_wvalid(mem_t_wvalid),
        .t_wdirty(mem_t_wdirty),
        .way_mask_direct(mem_way_mask_direct),
        .way_mask_direct_en(mem_way_mask_direct_en),
        .hit(mem_hit),
        .dirty(mem_dirty),
        .dirty_addr(mem_dirty_addr),
        .d_addr(mem_d_addr),
        .d_ren(mem_d_ren),
        .d_wen(mem_d_wen),
        .wdata(mem_wdata),
        .rdata(mem_rdata)
    );

// hw-proj: GENERATE END

localparam BURST_SIZE = W_LINE / W_DATA;

// ----------------------------------------------------------------------------
// Cache control state machine

localparam W_STATE           = 3;
localparam S_IDLE            = 3'd0;
localparam S_CHECK           = 3'd1;
localparam S_MISS_WAIT_BURST = 3'd2;
localparam S_MISS_WAIT_LAST  = 3'd3;
localparam S_MISS_DONE       = 3'd4;
localparam S_ERR_PH0         = 3'd5;
localparam S_ERR_PH1         = 3'd6;

reg [W_STATE-1:0]    cache_state;
reg [W_ADDR-1:0]     src_addr_dphase;

// Status signal from cache:
wire cache_hit;

// An address phase is taken while this slave's own hready is high (no hready input: the
// crossbar is NONSEQ-only with one slave per data phase, so the bus HREADY is ours)
wire src_aphase_active = src_hready && src_htrans[1] && !src_hwrite;

always @ (posedge clk or negedge rst_n) begin
	if (!rst_n) begin
		src_addr_dphase <= {W_ADDR{1'b0}};
	end else if (src_aphase_active) begin
		src_addr_dphase <= src_haddr;
	end
end

wire [W_STATE-1:0] s_next_or_idle = src_aphase_active ? S_CHECK : S_IDLE;

wire last_aphase_of_burst;
wire dst_data_capture;

always @ (posedge clk or negedge rst_n) begin
	if (!rst_n) begin
		cache_state <= S_IDLE;
	end else case (cache_state)
		S_IDLE: begin
			cache_state <= s_next_or_idle;
		end
		S_CHECK: begin
			if (cache_hit) begin
				cache_state <= s_next_or_idle;
			end else begin
				// IDLE-to-OKAY rule means we don't need to check hready before going to
				// next dst aphase, because this aphase must complete immediately.
				cache_state <= BURST_SIZE > 1 ? S_MISS_WAIT_BURST : S_MISS_WAIT_LAST;
			end
		end
		S_MISS_WAIT_BURST: if (dst_hready) begin
			if (dst_hresp) begin
				cache_state <= S_ERR_PH0;
			end else if (dst_data_capture) begin
				if (last_aphase_of_burst)
					cache_state <= S_MISS_WAIT_LAST;
			end
		end
		S_MISS_WAIT_LAST: if (dst_hready) begin
			if (dst_hresp)
				cache_state <= S_ERR_PH0;
			else
				cache_state <= S_MISS_DONE;
		end
		S_MISS_DONE: begin
			// Purpose of this state is really to allow us to register the downstream
			// hrdata before passing to upstream hrdata
			cache_state <= s_next_or_idle;
		end
		S_ERR_PH0: begin
			cache_state <= S_ERR_PH1;
		end
		S_ERR_PH1: begin
			// src is permitted but *not required* to deassert its next transfer during S_ERR_PH0.
			cache_state <= s_next_or_idle;
		end
	endcase
end

// ----------------------------------------------------------------------------
// Burst address generation

// Also need to provide a flag for when the burst data phase address matches
// the upstream request, so that the correct word can be captured and passed
// upstream. We don't return the data early, since this would also cause an
// AHB-Lite master to drop its next address, but we can still save a cycle by
// forwarding the registered data instead of reading back from the cache.

parameter W_BURST_ADDR = $clog2(W_LINE / W_DATA);
parameter [2:0] BUS_SIZE_BYTES = $clog2(W_DATA / 8);

wire [W_ADDR-1:0] burst_addr_aphase;
wire [W_ADDR-1:0] burst_addr_dphase;
wire dst_dphase_addr_matches_src_addr;

generate
if (BURST_SIZE == 1) begin: no_fill_ctr

	// Source address is aligned down, since transfer is size of data bus.
	assign burst_addr_aphase = {src_addr_dphase[W_ADDR-1:BUS_SIZE_BYTES], {BUS_SIZE_BYTES{1'b0}}};
	assign burst_addr_dphase = burst_addr_aphase;

	assign dst_dphase_addr_matches_src_addr = 1'b1;
	assign last_aphase_of_burst = 1'b1;

end else begin: has_fill_ctr

	// We don't want a 32 bit counter :)
	reg [W_BURST_ADDR-1:0] burst_addr_ctr;
	reg burst_ctr_prev_matched_src;

	always @ (posedge clk or negedge rst_n) begin
		if (!rst_n) begin
			burst_addr_ctr <= {W_BURST_ADDR{1'b0}};
			burst_ctr_prev_matched_src <= 1'b0;
		end else if (cache_state == S_MISS_DONE || cache_state == S_ERR_PH0) begin
			// A fill ends here either way: done, or abandoned on a dst ERROR (xip's bit-bang ERROR answers a fill
			// in the middle of the line). Without the clear on ERROR the next fill started at the word after the
			// error and marked a half-fetched line valid (BUG-0219).
			burst_addr_ctr <= {W_BURST_ADDR{1'b0}};
			burst_ctr_prev_matched_src <= 1'b0;
		end else if (dst_hready && ((cache_state == S_CHECK && !cache_hit) || cache_state == S_MISS_WAIT_BURST)) begin
			burst_addr_ctr <= burst_addr_ctr + 1'b1;
			burst_ctr_prev_matched_src <= burst_addr_ctr == src_addr_dphase[BUS_SIZE_BYTES +: W_BURST_ADDR];
		end
	end

	wire [W_ADDR-W_BURST_ADDR-BUS_SIZE_BYTES-1:0] src_addr_dphase_passthrough =
		src_addr_dphase[W_ADDR-1:BUS_SIZE_BYTES+W_BURST_ADDR];

	assign burst_addr_aphase = {src_addr_dphase_passthrough,  burst_addr_ctr,         {BUS_SIZE_BYTES{1'b0}}};
	assign burst_addr_dphase = {src_addr_dphase_passthrough, {burst_addr_ctr - 1'b1}, {BUS_SIZE_BYTES{1'b0}}};

	assign dst_dphase_addr_matches_src_addr = burst_ctr_prev_matched_src;
	assign last_aphase_of_burst = &burst_addr_ctr;

end
endgenerate

// ----------------------------------------------------------------------------
// Cache interfacing

// For read-only cache, we never pass different addresses to tmem/dmem.
wire [W_ADDR-1:0] cache_addr;
wire [W_DATA-1:0] cache_wdata;
wire [W_DATA-1:0] cache_rdata;
wire              cache_ren;
wire              cache_fill;

assign cache_ren = src_aphase_active;
assign cache_addr = cache_state == S_MISS_WAIT_BURST || cache_state == S_MISS_WAIT_LAST ? burst_addr_dphase : src_haddr;

assign cache_wdata = dst_hrdata;
assign cache_fill = dst_data_capture;

// The tag and data memory: the child u_mem (children: in doc/ahb_cache_readonly.yaml), its
// instance and wires written by hw-proj in the zone above.
assign mem_invalidate         = invalidate;
assign mem_t_addr             = cache_addr;
assign mem_t_ren              = cache_ren;
assign mem_t_wen              = cache_fill;
assign mem_t_wvalid           = !dst_hresp;
assign mem_t_wdirty           = 1'b0;
assign mem_way_mask_direct_en = 1'b0;
assign mem_way_mask_direct    = 1'b0;
assign cache_hit              = mem_hit;
assign mem_d_addr             = cache_addr;
assign mem_d_wen              = {W_DATA/8{cache_fill}};
assign mem_d_ren              = cache_ren;
assign mem_wdata              = cache_wdata;
assign cache_rdata            = mem_rdata;
wire   _unused_mem            = &{1'b0, mem_dirty, mem_dirty_addr};   // a read-only cache tracks no dirty lines

// ----------------------------------------------------------------------------
// Downstream bus handling

// Generate downstream request

assign dst_haddr = burst_addr_aphase;

// NONSEQ for every beat of the line fill (hw-proj ahb-lite has no bursts).
localparam HTRANS_IDLE = 2'b00;
localparam HTRANS_NSEQ = 2'b10;

// Registered flag, high in second phase (ph1) of downstream error response,
// so we can terminate the burst cleanly.
reg dst_err_ph1;
always @ (posedge clk or negedge rst_n) begin
	if (!rst_n) begin
		dst_err_ph1 <= 1'b0;
	end else begin
		dst_err_ph1 <= dst_hresp && !dst_hready;
	end
end

assign dst_htrans =
	dst_err_ph1                          ? HTRANS_IDLE :
	cache_state == S_CHECK && !cache_hit ? HTRANS_NSEQ :
	cache_state == S_MISS_WAIT_BURST     ? HTRANS_NSEQ : HTRANS_IDLE;

// Capture and route downstream response

assign dst_data_capture = (
	cache_state == S_MISS_WAIT_BURST ||
	cache_state == S_MISS_WAIT_LAST) && dst_hready;

reg [W_DATA-1:0] dst_hrdata_reg;
always @ (posedge clk or negedge rst_n) begin
	if (!rst_n) begin
		dst_hrdata_reg <= {W_DATA{1'b0}};
	end else if (dst_data_capture && dst_dphase_addr_matches_src_addr) begin
		// Pick out the correct word to forward on to src once burst finishes.
		dst_hrdata_reg <= dst_hrdata;
	end
end

assign src_hrdata = cache_state == S_MISS_DONE ? dst_hrdata_reg : cache_rdata;

assign src_hready =
	cache_state == S_IDLE ||
	(cache_state == S_CHECK && cache_hit) ||
	cache_state == S_MISS_DONE ||
	cache_state == S_ERR_PH1;

assign src_hresp = cache_state == S_ERR_PH0 || cache_state == S_ERR_PH1;

// Tie off unused or fixed controls

assign dst_hwrite = 1'b0;
assign dst_hsize = BUS_SIZE_BYTES;
assign dst_hwdata = {W_DATA{1'b0}};

// Unused: write data and size of the slave side (read-only cache; a write is answered OKAY and dropped)
wire _unused = &{1'b0, src_hwdata, src_hsize, src_htrans[0]};

endmodule
