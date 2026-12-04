// sky130 hand cell of the rcc's asynchronous set/reset trees (hw-proj, clone BUG-0177): kept out of the resizer.
module hwp_async_inv (input a, output y);
    sky130_fd_sc_hd__inv_1 u_cell (.A(a), .Y(y));
endmodule
