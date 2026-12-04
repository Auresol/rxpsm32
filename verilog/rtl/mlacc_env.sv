// mlacc_env: the envelope of the ML accelerator mlacc (doc/mlacc_env.yaml, todo/ml-accel/README.md). Hand-written, no
// GENERATE markers. Owner 2026-12-03: envelope mode accepted (per-input min / max tracker, the FND-0142 method).
//
// Combinational. Lane i is the signed int8 at bits [8i +: 8] of x, env_min, env_max, new_min, new_max.
//   detect  flags[i] = x_i < max(-128, env_min_i - margin)  or  x_i > min(127, env_max_i + margin); count = popcount(flags)
//   learn   new_min_i = min(env_min_i, x_i), new_max_i = max(env_max_i, x_i)
// margin is unsigned (0..255). mlacc decides when to use which (ENV.MODE) and holds the envelope in its registers.

`default_nettype none

module mlacc_env (
    input  wire         clk,      // unused by the logic: hw-proj's unit testbench needs a clock (no clockless benches yet, adr/testbench/)
    input  wire [127:0] x,        // 16 signed int8 inputs
    input  wire [127:0] env_min,  // the learned minimum of each input
    input  wire [127:0] env_max,  // the learned maximum of each input
    input  wire [7:0]   margin,   // unsigned margin outside the learned range

    output wire [15:0]  flags,    // input i out of range
    output wire [4:0]   count,    // inputs flagged
    output wire [127:0] new_min,  // min(env_min, x) per input
    output wire [127:0] new_max   // max(env_max, x) per input
);

    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : g_lane
            wire signed [7:0]  xi   = x[8 * i +: 8];
            wire signed [7:0]  mn   = env_min[8 * i +: 8];
            wire signed [7:0]  mx   = env_max[8 * i +: 8];
            // the bounds in 10 bits, then saturated to int8
            wire signed [9:0]  lo_w = $signed({{2{mn[7]}}, mn}) - $signed({2'b00, margin});
            wire signed [9:0]  hi_w = $signed({{2{mx[7]}}, mx}) + $signed({2'b00, margin});
            wire signed [7:0]  lo   = (lo_w < -10'sd128) ? -8'sd128 : lo_w[7:0];
            wire signed [7:0]  hi   = (hi_w >  10'sd127) ?  8'sd127 : hi_w[7:0];
            assign flags[i]             = (xi < lo) || (xi > hi);
            assign new_min[8 * i +: 8]  = (xi < mn) ? xi : mn;
            assign new_max[8 * i +: 8]  = (xi > mx) ? xi : mx;
        end
    endgenerate

    // popcount of the 16 flags
    reg [4:0] cnt;
    integer k;
    always @(*) begin
        cnt = 5'd0;
        for (k = 0; k < 16; k = k + 1)
            cnt = cnt + {4'd0, flags[k]};
    end
    assign count = cnt;

    wire _unused_clk = clk;

endmodule

`default_nettype wire
