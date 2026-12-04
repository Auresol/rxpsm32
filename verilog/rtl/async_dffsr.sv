// sky130 hand flop of the rcc's two-control flops (hw-proj adr/formal-slang/rcc-two-control-flops-are-hand-flop-cells; clone handoff
// rcc-hand-flop-vendor-cells): posedge clk, s and r active high, the set wins. dfbbp lets the set dominate (udp_dff$NSR "set dominate",
// liberty clear_preset_var1 : H), so no priority logic; one inverter per active-low pin. Kept out of the resizer like the gates.
module hwp_async_dffsr (input clk, input d, input s, input r, output q);
    wire s_n, r_n;
    sky130_fd_sc_hd__inv_1 u_inv_s (.A(s), .Y(s_n));
    sky130_fd_sc_hd__inv_1 u_inv_r (.A(r), .Y(r_n));
    sky130_fd_sc_hd__dfbbp_1 u_cell (.CLK(clk), .D(d), .SET_B(s_n), .RESET_B(r_n), .Q(q), .Q_N());
endmodule
