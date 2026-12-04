// sky130 hand cell of the rcc's asynchronous set/reset trees (hw-proj, clone BUG-0177): kept out of the resizer.
module hwp_async_and2 (input a, input b, output y);
    sky130_fd_sc_hd__and2_1 u_cell (.A(a), .B(b), .X(y));
endmodule
