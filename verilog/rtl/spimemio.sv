/*
 *  PicoSoC - A simple example SoC using PicoRV32
 *
 *  Copyright (C) 2017  Claire Xenia Wolf <claire@yosyshq.com>
 *
 *  Permission to use, copy, modify, and/or distribute this software for any
 *  purpose with or without fee is hereby granted, provided that the above
 *  copyright notice and this permission notice appear in all copies.
 *
 *  THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 *  WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 *  MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 *  ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 *  WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
 *  ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
 *  OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
 *
 */

// rxpsm32 copy of picosoc/spimemio.v (YosysHQ/picorv32 100e421, 2021-12-02;
// the repo was archived 2026-09-08), the QSPI flash reader behind the XIP
// cache (adr memory/xip-qspi-v2). Changed:
//
// 1. Reset. The chip reset is asynchronous and active low (rst_n), as in every
// rxpsm32 block; the control state (rd_valid, rd_addr, rd_wait, rd_inc, the
// FSM) is reset too, the data registers (rdata, buffer, obuffer, ibuffer) are
// not. The internal restarts stay synchronous: softreset (a config write, or
// bit-bang mode) and xfer_resetn (the FSM's own CS release between commands)
// are logic, not resets.
//
// 2. No config register. The original's cfgreg (cfgreg_we/di/do, the config_*
// flops) is removed: the fields come in as cfg_* ports from the generated
// register XIP_CTRL of xip_ctrl (doc/xip_ctrl.yaml), the one copy of the state.
// cfg_write is high for the clk of a write of XIP_CTRL and restarts the reader
// as a cfgreg write did (FFh, ABh, then the read command). The pin readback of
// the original's cfgreg_do is xip_flash's flash_io_in, synchronised there.
//
// 3. No DDR and no dual I/O (owner 2026-11-30, sky130 limitation). The DDR path
// launched the IO from negedge flops half a clk before the SCK edge; it is
// removed with its negedge flops, and so is dual I/O (BBh), which the original
// selected with the same DDR bit. The reader sends 03h (cfg_qspi 0) or EBh
// (cfg_qspi 1); spimemio_xfer keeps its single and quad paths only.
//
// 4. Sample delay (cfg_sample_dly, XIP_CTRL.SAMPLE_DLY, reset 1). The original
// samples IO on the clk edge where SCK rises: the flash's bit, driven after
// the previous falling SCK, has one clk to come back through the pads and the
// board. With cfg_sample_dly 1 the bit is sampled one clk later, on the edge
// where SCK falls (as spi_03h_xip did, decision 70, sample_delay: 1 in
// doc/xip_flash.yaml); the flash changes the bit only after that fall reaches
// it. The last bit of a byte is then taken on the edge that ends the byte, so
// dout_valid comes one clk later (dout_valid_q).
//
// 5. Port names in the rxpsm32 style (rst_n, cfg_*); the flash side keeps the
// original names.
//
// Behaviour kept: SCK = clk/2 in mode 0; FFh then ABh after every (re)start
// (FFh ends a continuous read the flash may still be in, ABh wakes it);
// continuous read mode (cfg_cont: mode byte A5h, a jump re-sends the address
// only); cfg_dummy SCK cycles after the mode byte (EBh only, 03h has none);
// the word after the one read is prefetched and held (a read of it is ready
// at once), and three bytes of the one after wait with CS low; a read is
// never answered while bit-bang mode is on (cfg_en 0): xip_flash answers it.

`default_nettype none

module spimemio (
	input  wire        clk,
	input  wire        rst_n,

	input  wire        valid,
	output wire        ready,
	input  wire [23:0] addr,
	output reg  [31:0] rdata,

	output wire        flash_csb,
	output wire        flash_clk,

	output wire        flash_io0_oe,
	output wire        flash_io1_oe,
	output wire        flash_io2_oe,
	output wire        flash_io3_oe,

	output wire        flash_io0_do,
	output wire        flash_io1_do,
	output wire        flash_io2_do,
	output wire        flash_io3_do,

	input  wire        flash_io0_di,
	input  wire        flash_io1_di,
	input  wire        flash_io2_di,
	input  wire        flash_io3_di,

	// XIP_CTRL fields (xip_ctrl), was cfgreg
	input  wire        cfg_write,       // a write of XIP_CTRL: restart the reader
	input  wire        cfg_en,          // 1 = reader, 0 = bit-bang (= !XIP_CTRL.BITBANG [31])
	input  wire        cfg_sample_dly,  // [28] sample one clk late
	input  wire        cfg_qspi,        // [21] EBh instead of 03h
	input  wire        cfg_cont,        // [20] continuous read (mode byte A5h)
	input  wire [3:0]  cfg_dummy,       // [19:16] dummy SCK after the mode byte
	input  wire [3:0]  cfg_oe,          // [11:8] bit-bang IO output enables
	input  wire        cfg_csb,         // [5] bit-bang CS
	input  wire        cfg_clk,         // [4] bit-bang SCK
	input  wire [3:0]  cfg_do           // [3:0] bit-bang IO data out
);
	reg        xfer_resetn;
	reg        din_valid;
	wire       din_ready;
	reg  [7:0] din_data;
	reg  [3:0] din_tag;
	reg        din_cont;
	reg        din_qspi;
	reg        din_rd;

	wire       dout_valid;
	wire [7:0] dout_data;
	wire [3:0] dout_tag;

	reg [23:0] buffer;

	reg [23:0] rd_addr;
	reg rd_valid;
	reg rd_wait;
	reg rd_inc;

	assign ready = valid && (addr == rd_addr) && rd_valid;
	wire jump = valid && !ready && (addr != rd_addr+4) && rd_valid;

	reg softreset;

	always @(posedge clk or negedge rst_n) begin
		if (!rst_n)
			softreset <= 1;
		else
			softreset <= !cfg_en || cfg_write;
	end

	wire xfer_csb;
	wire xfer_clk;

	wire xfer_io0_oe;
	wire xfer_io1_oe;
	wire xfer_io2_oe;
	wire xfer_io3_oe;

	wire xfer_io0_do;
	wire xfer_io1_do;
	wire xfer_io2_do;
	wire xfer_io3_do;

	assign flash_csb = cfg_en ? xfer_csb : cfg_csb;
	assign flash_clk = cfg_en ? xfer_clk : cfg_clk;

	assign flash_io0_oe = cfg_en ? xfer_io0_oe : cfg_oe[0];
	assign flash_io1_oe = cfg_en ? xfer_io1_oe : cfg_oe[1];
	assign flash_io2_oe = cfg_en ? xfer_io2_oe : cfg_oe[2];
	assign flash_io3_oe = cfg_en ? xfer_io3_oe : cfg_oe[3];

	assign flash_io0_do = cfg_en ? xfer_io0_do : cfg_do[0];
	assign flash_io1_do = cfg_en ? xfer_io1_do : cfg_do[1];
	assign flash_io2_do = cfg_en ? xfer_io2_do : cfg_do[2];
	assign flash_io3_do = cfg_en ? xfer_io3_do : cfg_do[3];

	spimemio_xfer xfer (
		.clk          (clk           ),
		.rst_n        (rst_n         ),
		.resetn       (xfer_resetn   ),
		.sample_dly   (cfg_sample_dly),
		.din_valid    (din_valid     ),
		.din_ready    (din_ready     ),
		.din_data     (din_data      ),
		.din_tag      (din_tag       ),
		.din_cont     (din_cont      ),
		.din_qspi     (din_qspi      ),
		.din_rd       (din_rd        ),
		.dout_valid   (dout_valid    ),
		.dout_data    (dout_data     ),
		.dout_tag     (dout_tag      ),
		.flash_csb    (xfer_csb      ),
		.flash_clk    (xfer_clk      ),
		.flash_io0_oe (xfer_io0_oe   ),
		.flash_io1_oe (xfer_io1_oe   ),
		.flash_io2_oe (xfer_io2_oe   ),
		.flash_io3_oe (xfer_io3_oe   ),
		.flash_io0_do (xfer_io0_do   ),
		.flash_io1_do (xfer_io1_do   ),
		.flash_io2_do (xfer_io2_do   ),
		.flash_io3_do (xfer_io3_do   ),
		.flash_io0_di (flash_io0_di  ),
		.flash_io1_di (flash_io1_di  ),
		.flash_io2_di (flash_io2_di  ),
		.flash_io3_di (flash_io3_di  )
	);

	reg [3:0] state;

	// Data registers: no reset (rdata is read only with rd_valid, buffer only
	// as the low bytes of rdata).
	always @(posedge clk) begin
		if (dout_valid && dout_tag == 1) buffer[ 7: 0] <= dout_data;
		if (dout_valid && dout_tag == 2) buffer[15: 8] <= dout_data;
		if (dout_valid && dout_tag == 3) buffer[23:16] <= dout_data;
		if (dout_valid && dout_tag == 4) rdata <= {dout_data, buffer};
	end

	always @(posedge clk or negedge rst_n) begin
		if (!rst_n) begin
			xfer_resetn <= 0;
			din_valid <= 0;
			state <= 0;
			rd_valid <= 0;
			rd_addr <= 0;
			rd_wait <= 0;
			rd_inc <= 0;
			din_data <= 0;
			din_tag <= 0;
			din_cont <= 0;
			din_qspi <= 0;
			din_rd <= 0;
		end else begin
			xfer_resetn <= 1;
			din_valid <= 0;

			if (softreset) begin
				state <= 0;
				xfer_resetn <= 0;
				rd_valid <= 0;
				din_tag <= 0;
				din_cont <= 0;
				din_qspi <= 0;
				din_rd <= 0;
			end else begin
				if (dout_valid && dout_tag == 4) begin
					rd_addr <= rd_inc ? rd_addr + 4 : addr;
					rd_valid <= 1;
					rd_wait <= rd_inc;
					rd_inc <= 1;
				end

				if (valid)
					rd_wait <= 0;

				case (state)
					0: begin
						din_valid <= 1;
						din_data <= 8'h ff;
						din_tag <= 0;
						if (din_ready) begin
							din_valid <= 0;
							state <= 1;
						end
					end
					1: begin
						if (dout_valid) begin
							xfer_resetn <= 0;
							state <= 2;
						end
					end
					2: begin
						din_valid <= 1;
						din_data <= 8'h ab;
						din_tag <= 0;
						if (din_ready) begin
							din_valid <= 0;
							state <= 3;
						end
					end
					3: begin
						if (dout_valid) begin
							xfer_resetn <= 0;
							state <= 4;
						end
					end
					4: begin
						rd_inc <= 0;
						din_valid <= 1;
						din_tag <= 0;
						din_data <= cfg_qspi ? 8'h EB : 8'h 03;
						if (din_ready) begin
							din_valid <= 0;
							state <= 5;
						end
					end
					5: begin
						if (valid && !ready) begin
							din_valid <= 1;
							din_tag <= 0;
							din_data <= addr[23:16];
							din_qspi <= cfg_qspi;
							if (din_ready) begin
								din_valid <= 0;
								state <= 6;
							end
						end
					end
					6: begin
						din_valid <= 1;
						din_tag <= 0;
						din_data <= addr[15:8];
						if (din_ready) begin
							din_valid <= 0;
							state <= 7;
						end
					end
					7: begin
						din_valid <= 1;
						din_tag <= 0;
						din_data <= addr[7:0];
						if (din_ready) begin
							din_valid <= 0;
							din_data <= 0;
							state <= cfg_qspi ? 8 : 9;
						end
					end
					8: begin
						din_valid <= 1;
						din_tag <= 0;
						din_data <= cfg_cont ? 8'h A5 : 8'h FF;
						if (din_ready) begin
							din_rd <= 1;
							din_data <= {4'h0, cfg_dummy};
							din_valid <= 0;
							state <= 9;
						end
					end
					9: begin
						din_valid <= 1;
						din_tag <= 1;
						if (din_ready) begin
							din_valid <= 0;
							state <= 10;
						end
					end
					10: begin
						din_valid <= 1;
						din_data <= 8'h 00;
						din_tag <= 2;
						if (din_ready) begin
							din_valid <= 0;
							state <= 11;
						end
					end
					11: begin
						din_valid <= 1;
						din_tag <= 3;
						if (din_ready) begin
							din_valid <= 0;
							state <= 12;
						end
					end
					12: begin
						if (!rd_wait || valid) begin
							din_valid <= 1;
							din_tag <= 4;
							if (din_ready) begin
								din_valid <= 0;
								state <= 9;
							end
						end
					end
					default: state <= 0;
				endcase

				if (jump) begin
					rd_inc <= 0;
					rd_valid <= 0;
					xfer_resetn <= 0;
					if (cfg_cont) begin
						state <= 5;
					end else begin
						state <= 4;
						din_qspi <= 0;
					end
					din_rd <= 0;
				end
			end
		end
	end
endmodule

module spimemio_xfer (
	input  wire       clk,
	input  wire       rst_n,        // the chip reset (asynchronous)
	input  wire       resetn,       // the reader's restart (synchronous): CS high, idle
	input  wire       sample_dly,   // 1: sample IO where SCK falls, not where it rises

	input  wire       din_valid,
	output wire       din_ready,
	input  wire [7:0] din_data,
	input  wire [3:0] din_tag,
	input  wire       din_cont,
	input  wire       din_qspi,
	input  wire       din_rd,

	output wire       dout_valid,
	output wire [7:0] dout_data,
	output wire [3:0] dout_tag,

	output reg  flash_csb,
	output reg  flash_clk,

	output reg  flash_io0_oe,
	output reg  flash_io1_oe,
	output reg  flash_io2_oe,
	output reg  flash_io3_oe,

	output reg  flash_io0_do,
	output reg  flash_io1_do,
	output reg  flash_io2_do,
	output reg  flash_io3_do,

	input  wire flash_io0_di,
	input  wire flash_io1_di,
	input  wire flash_io2_di,
	input  wire flash_io3_di
);
	reg [7:0] obuffer;
	reg [7:0] ibuffer;

	reg [3:0] count;
	reg [3:0] dummy_count;

	reg xfer_cont;
	reg xfer_qspi;
	reg xfer_rd;
	reg [3:0] xfer_tag;
	reg [3:0] xfer_tag_q;

	reg [7:0] next_obuffer;
	reg [7:0] next_ibuffer;
	reg [3:0] next_count;

	reg fetch;
	reg next_fetch;
	reg dout_valid_q;

	always @(posedge clk or negedge rst_n) begin
		if (!rst_n)
			xfer_tag_q <= 0;
		else
			xfer_tag_q <= xfer_tag;
	end

	assign din_ready = din_valid && resetn && next_fetch;

	// The byte is complete in ibuffer in the clk where the count reaches 0; with
	// sample_dly its last bit is taken on that clk's edge, so it is complete one
	// clk later. xfer_tag_q still holds its tag then (it lags xfer_tag by one).
	wire dout_now = next_fetch && !fetch;
	assign dout_valid = (sample_dly ? dout_valid_q : dout_now) && resetn;
	assign dout_data = ibuffer;
	assign dout_tag = xfer_tag_q;

	// A sample is taken in the clk where SCK is low (its edge raises SCK), or
	// with sample_dly where SCK is high (its edge lowers SCK).
	wire sample = sample_dly ? flash_clk : !flash_clk;

	always @* begin
		flash_io0_oe = 0;
		flash_io1_oe = 0;
		flash_io2_oe = 0;
		flash_io3_oe = 0;

		flash_io0_do = 0;
		flash_io1_do = 0;
		flash_io2_do = 0;
		flash_io3_do = 0;

		next_obuffer = obuffer;
		next_ibuffer = ibuffer;
		next_count = count;
		next_fetch = 0;

		if (dummy_count == 0) begin
			if (!xfer_qspi) begin
				flash_io0_oe = 1;
				flash_io0_do = obuffer[7];

				if (flash_clk) begin
					next_obuffer = {obuffer[6:0], 1'b 0};
					next_count = count - {3'b0, |count};
				end
				if (sample)
					next_ibuffer = {ibuffer[6:0], flash_io1_di};

				next_fetch = (next_count == 0);
			end else begin
				flash_io0_oe = !xfer_rd;
				flash_io1_oe = !xfer_rd;
				flash_io2_oe = !xfer_rd;
				flash_io3_oe = !xfer_rd;

				flash_io0_do = obuffer[4];
				flash_io1_do = obuffer[5];
				flash_io2_do = obuffer[6];
				flash_io3_do = obuffer[7];

				if (flash_clk) begin
					next_obuffer = {obuffer[3:0], 4'b 0000};
					next_count = count - {1'b0, |count, 2'b00};
				end
				if (sample)
					next_ibuffer = {ibuffer[3:0], flash_io3_di, flash_io2_di, flash_io1_di, flash_io0_di};

				next_fetch = (next_count == 0);
			end
		end
	end

	always @(posedge clk or negedge rst_n) begin
		if (!rst_n) begin
			fetch <= 1;
			dout_valid_q <= 0;
			flash_csb <= 1;
			flash_clk <= 0;
			count <= 0;
			dummy_count <= 0;
			xfer_tag <= 0;
			xfer_cont <= 0;
			xfer_qspi <= 0;
			xfer_rd <= 0;
			obuffer <= 0;
			ibuffer <= 0;
		end else if (!resetn) begin
			fetch <= 1;
			dout_valid_q <= 0;
			flash_csb <= 1;
			flash_clk <= 0;
			count <= 0;
			dummy_count <= 0;
			xfer_tag <= 0;
			xfer_cont <= 0;
			xfer_qspi <= 0;
			xfer_rd <= 0;
		end else begin
			fetch <= next_fetch;
			dout_valid_q <= dout_now;
			if (dummy_count != 0) begin
				flash_clk <= !flash_clk && !flash_csb;
				dummy_count <= dummy_count - {3'b0, flash_clk};
			end else
			if (count != 0) begin
				flash_clk <= !flash_clk && !flash_csb;
				obuffer <= next_obuffer;
				ibuffer <= next_ibuffer;
				count <= next_count;
			end
			if (din_valid && din_ready) begin
				flash_csb <= 0;
				flash_clk <= 0;

				count <= 8;
				dummy_count <= din_rd ? din_data[3:0] : 4'd0;
				obuffer <= din_data;

				xfer_tag <= din_tag;
				xfer_cont <= din_cont;
				xfer_qspi <= din_qspi;
				xfer_rd <= din_rd;
			end
		end
	end
endmodule
