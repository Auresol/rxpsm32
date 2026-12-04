// sky130 hand flop of the rcc's two-control flops, negedge clk (the boot source's clock enables on clk_pin): as async_dffsr.sv with
// dfbbn (CLK_N). s and r active high, the set wins (dfbbn: set dominate).
module hwp_async_dffsr_n (input clk, input d, input s, input r, output q);
    wire s_n, r_n;
    sky130_fd_sc_hd__inv_1 u_inv_s (.A(s), .Y(s_n));
    sky130_fd_sc_hd__inv_1 u_inv_r (.A(r), .Y(r_n));
    sky130_fd_sc_hd__dfbbn_1 u_cell (.CLK_N(clk), .D(d), .SET_B(s_n), .RESET_B(r_n), .Q(q), .Q_N());
endmodule
