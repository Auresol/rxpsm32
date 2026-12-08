// mlacc_dp: the datapath of the ML accelerator mlacc (doc/mlacc_dp.yaml, todo/ml-accel/README.md). Hand-written, no
// GENERATE markers. Owner 2026-12-02: 16 lanes, ternary and int4 / int8 bit planes, 3 pipeline stages.
//
// One chunk = 16 weights against 16 int8 activations, presented with in_valid. The sequencer (not in this file) walks
// layer -> row -> chunk and tells the datapath, per chunk, where it is in the row:
//   in_first  the first chunk of a row: the accumulator restarts from this chunk's sum
//   in_dbl    bit-plane mode, the first chunk of a plane after the row's first plane: acc = 2 * acc + sum (Horner)
//   in_last   the last chunk of the row: row_valid / row_sum / row_q read 1 / the row after the 3rd clock edge counting
//             the edge that samples this chunk (one flop per stage)
// in_first wins over in_dbl. A clock with in_valid 0 changes nothing.
//
// Weights (lane j = activation byte j = in_act[8j +: 8], signed):
//   in_plane 0 (ternary): in_w holds 16 2-bit codes, lane j at bits 2j+1:2j: 00 -> 0, 01 -> +a, 11 -> -a, 10 -> 0 (never
//              produced by the tools; read as 0, not an error)
//   in_plane 1 (bit plane): in_w[31:16] (in_hi 1) or in_w[15:0] (in_hi 0) holds one bit per lane; a 1 adds a (in_neg 0) or
//              subtracts a (in_neg 1: the sign plane, weighed -2^(B-1)); a 0 adds nothing
// Negation without 16 incrementers: a negated lane adds ~a (= -a - 1) and the tree adds the count of negated lanes.
//
// Stages (each ends in a flop):
//   1 SELECT  the chunk is registered and its weights decoded into one code pair (nonzero, negative) per lane
//   2 TREE    the 16 lane values plus the 16 negation bits are summed in one carry-save tree (|sum| <= 2048: 13 bits)
//   3 ACC     acc = sum | acc + sum | 2 * acc + sum; on in_last the new acc is copied to row_sum with row_valid
// Bias (owner 2026-12-03, Ln_CFG.BIAS): in_bias, presented with every chunk of a row, is added ONCE to the finished row
// (row_sum = acc + bias). It cannot start the accumulator: bit-plane rows double the accumulator before each later plane.
// The addition is after the stage-3 flops (row_acc + row_bias), so it does not lengthen the accumulator path.
// row_q is the requantisation of row_sum (combinational from flops): with rq_relu a negative sum gives 0; then an
// arithmetic right shift by rq_shift; then a clamp to 0..127 (rq_relu 1) or -128..127 (rq_relu 0). rq_shift / rq_relu
// travel down the pipeline with the chunk, so a layer change between rows is safe.
//
// Overflow: the accumulator is 32 bits and wraps (two's complement); a layer of K <= 256 inputs with int8 weights and
// activations stays below 2^24, so no supported layer reaches it.

`default_nettype none

module mlacc_dp (
    input  wire         clk,
    input  wire         rst_n,

    input  wire         in_valid,   // a chunk is presented this clock
    input  wire [31:0]  in_w,       // weight word: 16 ternary codes, or two 16-bit planes
    input  wire [127:0] in_act,     // 16 signed int8 activations, lane j at [8j +: 8]
    input  wire         in_plane,   // 0 ternary codes, 1 one bit plane
    input  wire         in_hi,      // bit-plane mode: 1 takes in_w[31:16], 0 in_w[15:0]
    input  wire         in_neg,     // bit-plane mode: this is the sign plane (a 1 subtracts)
    input  wire         in_first,   // first chunk of a row
    input  wire         in_dbl,     // bit-plane mode: first chunk of a later plane (acc doubles first)
    input  wire         in_last,    // last chunk of a row
    input  wire [4:0]   rq_shift,   // requantisation right shift of this row
    input  wire         rq_relu,    // requantisation: negative sums become 0, clamp to 0..127
    input  wire [31:0]  in_bias,    // the row's bias, added once to the finished row (0: none); travels with the chunk

    output reg          row_valid,  // one clock: row_sum / row_q hold a finished row (3rd edge counting the one sampling in_last)
    output wire [31:0]  row_sum,    // the row's int32 sum, bias included
    output wire [7:0]   row_q       // the row's requantised int8
);

    // ---------------------------------------------------------------------------------------------------------------
    // Stage 1: SELECT
    // ---------------------------------------------------------------------------------------------------------------
    reg  [15:0] dec_nz, dec_neg;             // per lane: weight is nonzero, weight is negative (decoded from in_w)
    integer j;
    always @(*) begin
        for (j = 0; j < 16; j = j + 1) begin
            if (in_plane) begin
                dec_nz[j]  = in_hi ? in_w[16 + j] : in_w[j];
                dec_neg[j] = in_neg;
            end else begin
                dec_nz[j]  = in_w[2 * j];                       // 01 and 11
                dec_neg[j] = in_w[2 * j + 1] & in_w[2 * j];     // 11 only (10 is 0)
            end
        end
    end

    reg         s1_valid, s1_first, s1_dbl, s1_last, s1_relu;
    reg [4:0]   s1_shift;
    reg [31:0]  s1_bias;
    reg [15:0]  s1_nz, s1_neg;
    reg [127:0] s1_act;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s1_valid <= 1'b0; s1_first <= 1'b0; s1_dbl <= 1'b0; s1_last <= 1'b0; s1_relu <= 1'b0; s1_shift <= 5'd0;
            s1_nz <= 16'h0; s1_neg <= 16'h0; s1_act <= 128'h0; s1_bias <= 32'h0;
        end else begin
            s1_valid <= in_valid;
            if (in_valid) begin
                s1_first <= in_first; s1_dbl <= in_dbl & in_plane; s1_last <= in_last; s1_relu <= rq_relu; s1_shift <= rq_shift;
                s1_nz <= dec_nz; s1_neg <= dec_neg & dec_nz; s1_act <= in_act; s1_bias <= in_bias;
            end
        end
    end

    // ---------------------------------------------------------------------------------------------------------------
    // Stage 2: LANES + TREE
    // ---------------------------------------------------------------------------------------------------------------
    // the 16 lane values: a, ~a (= -a - 1) or 0, sign-extended to 9 bits
    wire signed [8:0] lane [0:15];
    genvar g;
    generate
        for (g = 0; g < 16; g = g + 1) begin : g_lane
            assign lane[g] = s1_nz[g] ? ($signed({s1_act[8 * g + 7], s1_act[8 * g +: 8]}) ^ {9{s1_neg[g]}}) : 9'sd0;
        end
    endgenerate
    // One multi-operand sum, written as a single expression on purpose: synthesis (yosys alumacc / maccmap) turns it into a
    // carry-save tree with one final carry-propagating adder. Measured (FND-0196): 37 gate levels for the tree, against 45
    // for a serial chain or an explicit pairwise tree of ripple adders (chained ripple adders overlap their carries). The
    // negation corrections enter as 16 one-bit terms, so they ride in the same tree.
    wire signed [12:0] tree_sum =
        lane[0] + lane[1] + lane[2] + lane[3] + lane[4] + lane[5] + lane[6] + lane[7]
        + lane[8] + lane[9] + lane[10] + lane[11] + lane[12] + lane[13] + lane[14] + lane[15]
        + $signed({12'd0, s1_neg[0]}) + $signed({12'd0, s1_neg[1]}) + $signed({12'd0, s1_neg[2]}) + $signed({12'd0, s1_neg[3]})
        + $signed({12'd0, s1_neg[4]}) + $signed({12'd0, s1_neg[5]}) + $signed({12'd0, s1_neg[6]}) + $signed({12'd0, s1_neg[7]})
        + $signed({12'd0, s1_neg[8]}) + $signed({12'd0, s1_neg[9]}) + $signed({12'd0, s1_neg[10]}) + $signed({12'd0, s1_neg[11]})
        + $signed({12'd0, s1_neg[12]}) + $signed({12'd0, s1_neg[13]}) + $signed({12'd0, s1_neg[14]}) + $signed({12'd0, s1_neg[15]});

    reg               s2_valid, s2_first, s2_dbl, s2_last, s2_relu;
    reg        [4:0]  s2_shift;
    reg        [31:0] s2_bias;
    reg signed [12:0] s2_sum;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s2_valid <= 1'b0; s2_first <= 1'b0; s2_dbl <= 1'b0; s2_last <= 1'b0; s2_relu <= 1'b0; s2_shift <= 5'd0;
            s2_sum <= 13'sd0; s2_bias <= 32'h0;
        end else begin
            s2_valid <= s1_valid;
            if (s1_valid) begin
                s2_first <= s1_first; s2_dbl <= s1_dbl; s2_last <= s1_last; s2_relu <= s1_relu; s2_shift <= s1_shift;
                s2_sum <= tree_sum; s2_bias <= s1_bias;
            end
        end
    end

    // ---------------------------------------------------------------------------------------------------------------
    // Stage 3: ACCUMULATE
    // ---------------------------------------------------------------------------------------------------------------
    reg  [31:0] acc;
    wire [31:0] sum_ext = {{19{s2_sum[12]}}, s2_sum};
    wire [31:0] acc_next = s2_first ? sum_ext : (s2_dbl ? {acc[30:0], 1'b0} : acc) + sum_ext;

    reg         q_relu;
    reg  [4:0]  q_shift;
    reg  [31:0] row_acc, row_bias;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            acc <= 32'h0; row_valid <= 1'b0; row_acc <= 32'h0; row_bias <= 32'h0; q_relu <= 1'b0; q_shift <= 5'd0;
        end else begin
            row_valid <= s2_valid & s2_last;
            if (s2_valid) begin
                acc <= acc_next;
                if (s2_last) begin
                    row_acc <= acc_next; row_bias <= s2_bias; q_relu <= s2_relu; q_shift <= s2_shift;
                end
            end
        end
    end

    // ---------------------------------------------------------------------------------------------------------------
    // Requantisation of the finished row (combinational from row_sum and its latched settings)
    // ---------------------------------------------------------------------------------------------------------------
    assign row_sum = row_acc + row_bias;
    wire signed [31:0] rq_in      = (q_relu && row_sum[31]) ? 32'sd0 : $signed(row_sum);
    wire signed [31:0] rq_shifted = rq_in >>> q_shift;
    assign row_q = (rq_shifted > 32'sd127)  ? 8'h7F :
                   (rq_shifted < -32'sd128) ? 8'h80 : rq_shifted[7:0];

endmodule

`default_nettype wire
