// mlacc_post: the decision stage of the ML accelerator mlacc (doc/mlacc_post.yaml, todo/ml-accel/README.md). Hand-written,
// no GENERATE markers. Owner 2026-12-03: full output vector (stored by mlacc), top-2 margin, act on change (mlacc).
//
// It watches the last layer's rows as the datapath finishes them, in output order 0, 1, ... (row_valid, row_sum):
//   clear      one clock before the first row of a last layer: forget the previous vector
//   best       the largest sum so far and its index (a tie keeps the earlier index)
//   second     the second largest sum so far (-2^31 while fewer than two rows were seen)
//   margin     best - second as an unsigned 32-bit number (exact: two int32 differ by at most 2^32 - 1); 0 before any row
//   first_sum  the sum of output 0 (threshold mode)
//   rows       the rows seen since clear
//   mask       multi-label (owner 2026-12-03): bit i = output i's sum > thresh (signed), outputs 0..63; later rows set no bit
// All outputs are flops (or a subtraction of flops) and hold until the next clear.

`default_nettype none

module mlacc_post (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        clear,       // forget the previous vector (wins over a row of the same clock)
    input  wire        row_valid,   // a last-layer row is finished this clock
    input  wire [31:0] row_sum,     // its int32 sum
    input  wire [31:0] thresh,      // signed threshold of the mask

    output reg  [7:0]  best_idx,    // index of the largest sum (first of equals)
    output reg  [31:0] best_sum,    // the largest sum
    output reg  [31:0] second_sum,  // the second largest sum (-2^31 with fewer than two rows)
    output wire [31:0] margin,      // best_sum - second_sum, unsigned; 0 with no row
    output reg  [31:0] first_sum,   // the sum of output 0
    output reg  [8:0]  rows,        // rows seen since clear
    output reg  [63:0] mask         // bit i: output i above thresh
);

    wire signed [31:0] s    = $signed(row_sum);
    wire               gt_b = (rows == 9'd0) || (s > $signed(best_sum));
    wire               gt_s = (s > $signed(second_sum));

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            best_idx <= 8'd0; best_sum <= 32'h0; second_sum <= 32'h8000_0000; first_sum <= 32'h0; rows <= 9'd0; mask <= 64'h0;
        end else if (clear) begin
            best_idx <= 8'd0; best_sum <= 32'h0; second_sum <= 32'h8000_0000; first_sum <= 32'h0; rows <= 9'd0; mask <= 64'h0;
        end else if (row_valid) begin
            rows <= rows + 9'd1;
            if (rows < 9'd64 && s > $signed(thresh)) mask[rows[5:0]] <= 1'b1;
            if (rows == 9'd0) first_sum <= row_sum;
            if (gt_b) begin
                if (rows != 9'd0) second_sum <= best_sum;
                best_sum <= row_sum;
                best_idx <= rows[7:0];
            end else if (gt_s) begin
                second_sum <= row_sum;
            end
        end
    end

    assign margin = (rows == 9'd0) ? 32'h0 : (best_sum - second_sum);

endmodule

`default_nettype wire
