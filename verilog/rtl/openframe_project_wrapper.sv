module openframe_project_wrapper (
`ifdef USE_POWER_PINS
    inout  wire vdda,
    inout  wire vdda1,
    inout  wire vdda2,
    inout  wire vssa,
    inout  wire vssa1,
    inout  wire vssa2,
    inout  wire vccd,
    inout  wire vccd1,
    inout  wire vccd2,
    inout  wire vssd,
    inout  wire vssd1,
    inout  wire vssd2,
    inout  wire vddio,
    inout  wire vssio,
`endif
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
    input  wire [43:0] gpio_loopback_zero
);

    // hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    // Pad bundle, between the chip top and the frame adapter
    wire [43:0] pad_out;
    wire [43:0] pad_oe;
    wire [43:0] pad_ie;
    wire [43:0] pad_pull_up;
    wire [43:0] pad_pull_down;
    wire [43:0] pad_open_drain;
    wire [43:0] pad_open_source;
    wire [43:0] pad_slow;
    wire [43:0] pad_ttl;
    wire [43:0] pad_in;

    // Named pins, from the frame adapter to the chip top
    wire porb;
    wire resetb;
    wire clk_strap;

    // Module instances
    // The chip top: it reaches the outside only through the pads
    rxpsm32 u_chip (
        .pad_out(pad_out),
        .pad_oe(pad_oe),
        .pad_ie(pad_ie),
        .pad_pull_up(pad_pull_up),
        .pad_pull_down(pad_pull_down),
        .pad_open_drain(pad_open_drain),
        .pad_open_source(pad_open_source),
        .pad_slow(pad_slow),
        .pad_ttl(pad_ttl),
        .pad_in(pad_in),
        .porb(porb),
        .resetb(resetb),
        .clk_strap(clk_strap),
        .analog_adcm0_inn_analog(analog_io[23]),
        .analog_adcm0_inp_analog(analog_io[24])
    );

    // The frame adapter: it owns every port of the wrapper
    pad_adapter #(
        .PINS(44),
        .ANALOG_PADS(44'h00001800000)
    ) u_adapter (
        .porb_h(porb_h),
        .porb_l(porb_l),
        .por_l(por_l),
        .resetb_h(resetb_h),
        .resetb_l(resetb_l),
        .mask_rev(mask_rev),
        .gpio_in(gpio_in),
        .gpio_in_h(gpio_in_h),
        .gpio_out(gpio_out),
        .gpio_oeb(gpio_oeb),
        .gpio_inp_dis(gpio_inp_dis),
        .gpio_ib_mode_sel(gpio_ib_mode_sel),
        .gpio_vtrip_sel(gpio_vtrip_sel),
        .gpio_slow_sel(gpio_slow_sel),
        .gpio_holdover(gpio_holdover),
        .gpio_analog_en(gpio_analog_en),
        .gpio_analog_sel(gpio_analog_sel),
        .gpio_analog_pol(gpio_analog_pol),
        .gpio_dm2(gpio_dm2),
        .gpio_dm1(gpio_dm1),
        .gpio_dm0(gpio_dm0),
        .analog_io(analog_io),
        .analog_noesd_io(analog_noesd_io),
        .gpio_loopback_one(gpio_loopback_one),
        .gpio_loopback_zero(gpio_loopback_zero),
        .pad_out(pad_out),
        .pad_oe(pad_oe),
        .pad_ie(pad_ie),
        .pad_pull_up(pad_pull_up),
        .pad_pull_down(pad_pull_down),
        .pad_open_drain(pad_open_drain),
        .pad_open_source(pad_open_source),
        .pad_slow(pad_slow),
        .pad_ttl(pad_ttl),
        .pad_in(pad_in),
        .porb(porb),
        .resetb(resetb),
        .clk_strap(clk_strap)
    );

    // hw-proj: GENERATE END

endmodule
