// The sky130 technology clock gate of the failover mux (hw-proj adr/clock-failover/clock-gate-cell-per-vendor): an ICG,
// then an AND2 on en so a lost source's gate closes even in a high phase. hw-proj reads the instance names u_icg and u_and.
module clk_gate (input clk, input en, output gclk);
    wire gclk_icg;
    sky130_fd_sc_hd__dlclkp_1 u_icg (.CLK(clk), .GATE(en), .GCLK(gclk_icg));
    sky130_fd_sc_hd__and2_1   u_and (.A(gclk_icg), .B(en), .X(gclk));
endmodule
