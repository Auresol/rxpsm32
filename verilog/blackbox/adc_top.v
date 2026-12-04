// Blackbox of adc_top (SKY130_SAR-ADC1, verilog/gl/adc_top.v's port list): the signal pins of the final LEF. Not here: VDD/VSS
// (supplies never appear in RTL, hw-proj supply:) and clk_dig_dummy (a hardening-only CTS pin, absent from the LEF).
(* blackbox *)
module adc_top (
    input  wire        clk_vcm,
    input  wire        rst_n,
    input  wire        inp_analog,
    input  wire        inn_analog,
    input  wire        start_conversion_in,
    input  wire [15:0] config_1_in,
    input  wire [15:0] config_2_in,
    output wire [15:0] result_out,
    output wire        conversion_finished_out,
    output wire        conversion_finished_osr_out
);
endmodule
