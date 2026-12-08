module pad_adapter #(
    parameter int PINS = 44,
    // the pads given to an analog port of a hard macro (wiring.yaml analog:, hw-proj adr hard-macro/analog-pads-dedicated): gen sets
    // one bit per pad; such a pad is wired port to port to analog_io[n] by the wrapper, and here its digital side is off
    parameter bit [PINS-1:0] ANALOG_PADS = '0
) (
    // Frame side: the ports of the wrapper of frame openframe, same names, directions and widths; the power ports are not here
    input  wire porb_h,
    input  wire porb_l,
    input  wire por_l,
    input  wire resetb_h,
    input  wire resetb_l,
    input  wire [31:0] mask_rev,
    input  wire [43:0] gpio_in,
    input  wire [43:0] gpio_in_h,
    output wire [43:0] gpio_out,
    output wire [43:0] gpio_oeb,
    output wire [43:0] gpio_inp_dis,
    output wire [43:0] gpio_ib_mode_sel,
    output wire [43:0] gpio_vtrip_sel,
    output wire [43:0] gpio_slow_sel,
    output wire [43:0] gpio_holdover,
    output wire [43:0] gpio_analog_en,
    output wire [43:0] gpio_analog_sel,
    output wire [43:0] gpio_analog_pol,
    output wire [43:0] gpio_dm2,
    output wire [43:0] gpio_dm1,
    output wire [43:0] gpio_dm0,
    inout  wire [43:0] analog_io,
    inout  wire [43:0] analog_noesd_io,
    input  wire [43:0] gpio_loopback_one,
    input  wire [43:0] gpio_loopback_zero,

    // Our side: the pad bundle of gpio (PINS wide), read here, and one output for each named pin of a source
    input  wire [PINS-1:0] pad_out,
    input  wire [PINS-1:0] pad_oe,
    input  wire [PINS-1:0] pad_ie,
    input  wire [PINS-1:0] pad_pull_up,
    input  wire [PINS-1:0] pad_pull_down,
    input  wire [PINS-1:0] pad_open_drain,
    input  wire [PINS-1:0] pad_open_source,
    input  wire [PINS-1:0] pad_slow,
    input  wire [PINS-1:0] pad_ttl,
    output wire [PINS-1:0] pad_in,
    output wire porb,
    output wire resetb,
    output wire clk_strap
);

    // Pad translation: the pad bundle of gpio to the sky130 GPIOv2 controls of
    // openframe, per pin. Pure combinational: no clock, no reset, no flops.
    //
    // GPIOv2 drive modes dm[2:0] (REVIEW against the sky130_fd_io__top_gpiov2
    // cell docs; the frame datasheet does not list them, the PDK is on pc-nixos):
    //   001 input only (the frame template's default)
    //   010 strong 0 / weak (5k) 1     011 weak 0 / strong 1
    //   100 strong 0 / hi-Z            101 hi-Z / strong 1
    //   110 strong push-pull
    // A pull on an undriven pad is the weak half of 010/011 with the output
    // buffer on and out = the pull level, as Caravel's gpio_control_block does.
    // An open-drain pad with a pull-up (I2C) is 010: out = 0 drives low,
    // out = 1 is the weak pull-up, so releasing the line keeps the pull.
    // gpio decodes BIAS/DRIVE code 3 as 0, so up+down or drain+source never
    // reach here both at once.

    logic [43:0] dm0, dm1, dm2, out, oeb;

    always_comb begin
        for (int k = 0; k < 44; k++) begin
            logic [2:0] dm;
            out[k] = pad_out[k];
            oeb[k] = 1'b0;
            if (k < PINS && ANALOG_PADS[k]) begin
                dm = 3'b000; out[k] = 1'b0; oeb[k] = 1'b1;   // analog pad: output driver off, no pull (dm 000), input off below
            end else if (pad_oe[k]) begin
                if (pad_open_drain[k])       dm = pad_pull_up[k]   ? 3'b010 : 3'b100;
                else if (pad_open_source[k]) dm = pad_pull_down[k] ? 3'b011 : 3'b101;
                else                         dm = 3'b110;
            end else if (pad_pull_up[k]) begin
                dm = 3'b010; out[k] = 1'b1;
            end else if (pad_pull_down[k]) begin
                dm = 3'b011; out[k] = 1'b0;
            end else begin
                dm = 3'b001; oeb[k] = 1'b1;
            end
            {dm2[k], dm1[k], dm0[k]} = dm;
        end
    end

    assign gpio_out         = out;
    assign gpio_oeb         = oeb;
    assign gpio_dm0         = dm0;
    assign gpio_dm1         = dm1;
    assign gpio_dm2         = dm2;
    assign gpio_inp_dis     = ~pad_ie | 44'(ANALOG_PADS);   // an analog pad's input buffer off: no current from a mid-level
    assign gpio_vtrip_sel   = pad_ttl;      // 1 = LVTTL trip point, 0 = CMOS
    assign gpio_slow_sel    = pad_slow;
    // Dedicated analog pads have their digital receivers disabled.
    // Keep the unused digital GPIO input low when the receiver floats.
    assign pad_in           = gpio_in & ~ANALOG_PADS;

    // Ties, as the frame template: analog_en MUST be 0 (1 joins the pad to the
    // analog bus; two such pads short).
    assign gpio_ib_mode_sel = 44'b0;
    assign gpio_holdover    = 44'b0;
    assign gpio_analog_en   = 44'b0;
    assign gpio_analog_sel  = 44'b0;
    assign gpio_analog_pol  = 44'b0;

    // Named pins: 1.8 V frame resets, active low (active_low: in system.yaml).
    // porb_h, resetb_h (3.3 V), por_l, the loopbacks and mask_rev (the shuttle
    // project ID, set in the harness vias at tapeout) stay unread.
    assign porb   = porb_l;
    assign resetb = resetb_l;

    // The clock boot strap (system.yaml clk boot: {strap: clk_strap, ...}, owner 2026-12-03): pad 43's input, which gpio
    // resets to input on with a pull-up (pinout.yaml 43: bias: pull-up). rcc0 latches it while the power-on reset is held:
    // 1 (open) boots on clk_pin, 0 (a resistor to GND) on the RC. After the reset the pad is a plain GPIO.
    assign clk_strap = gpio_in[43];

endmodule
