// hw-proj: GENERATE HEADER BEGIN
module periph (
    input  wire clk,
    input  wire rst_n,

    // from bus main_crossbar (bridge)
    input  wire [31:0] m_main_crossbar_haddr,
    input  wire m_main_crossbar_hwrite,
    input  wire [1:0] m_main_crossbar_htrans,
    input  wire [2:0] m_main_crossbar_hsize,
    input  wire [31:0] m_main_crossbar_hwdata,
    output wire [31:0] m_main_crossbar_hrdata,
    output wire m_main_crossbar_hready,
    output wire m_main_crossbar_hresp,

    // slave gpio0 (gpio) 0x40000000 + 0x10000
    output wire [31:0] s_gpio0_paddr,
    output wire s_gpio0_psel,
    output wire s_gpio0_penable,
    output wire s_gpio0_pwrite,
    output wire [31:0] s_gpio0_pwdata,
    output wire [3:0] s_gpio0_pstrb,
    input  wire [31:0] s_gpio0_prdata,
    input  wire s_gpio0_pready,
    input  wire s_gpio0_pslverr,

    // slave uart0 (uart) 0x40034000 + 0x4000
    output wire [31:0] s_uart0_paddr,
    output wire s_uart0_psel,
    output wire s_uart0_penable,
    output wire s_uart0_pwrite,
    output wire [31:0] s_uart0_pwdata,
    output wire [3:0] s_uart0_pstrb,
    input  wire [31:0] s_uart0_prdata,
    input  wire s_uart0_pready,
    input  wire s_uart0_pslverr,

    // slave uart1 (uart) 0x40038000 + 0x4000
    output wire [31:0] s_uart1_paddr,
    output wire s_uart1_psel,
    output wire s_uart1_penable,
    output wire s_uart1_pwrite,
    output wire [31:0] s_uart1_pwdata,
    output wire [3:0] s_uart1_pstrb,
    input  wire [31:0] s_uart1_prdata,
    input  wire s_uart1_pready,
    input  wire s_uart1_pslverr,

    // slave spi0 (spi) 0x4003C000 + 0x4000
    output wire [31:0] s_spi0_paddr,
    output wire s_spi0_psel,
    output wire s_spi0_penable,
    output wire s_spi0_pwrite,
    output wire [31:0] s_spi0_pwdata,
    output wire [3:0] s_spi0_pstrb,
    input  wire [31:0] s_spi0_prdata,
    input  wire s_spi0_pready,
    input  wire s_spi0_pslverr,

    // slave spi1 (spi) 0x40040000 + 0x4000
    output wire [31:0] s_spi1_paddr,
    output wire s_spi1_psel,
    output wire s_spi1_penable,
    output wire s_spi1_pwrite,
    output wire [31:0] s_spi1_pwdata,
    output wire [3:0] s_spi1_pstrb,
    input  wire [31:0] s_spi1_prdata,
    input  wire s_spi1_pready,
    input  wire s_spi1_pslverr,

    // slave i2c0 (i2c) 0x40044000 + 0x4000
    output wire [31:0] s_i2c0_paddr,
    output wire s_i2c0_psel,
    output wire s_i2c0_penable,
    output wire s_i2c0_pwrite,
    output wire [31:0] s_i2c0_pwdata,
    output wire [3:0] s_i2c0_pstrb,
    input  wire [31:0] s_i2c0_prdata,
    input  wire s_i2c0_pready,
    input  wire s_i2c0_pslverr,

    // slave timer0 (timer) 0x40050000 + 0x4000
    output wire [31:0] s_timer0_paddr,
    output wire s_timer0_psel,
    output wire s_timer0_penable,
    output wire s_timer0_pwrite,
    output wire [31:0] s_timer0_pwdata,
    output wire [3:0] s_timer0_pstrb,
    input  wire [31:0] s_timer0_prdata,
    input  wire s_timer0_pready,
    input  wire s_timer0_pslverr,

    // slave rcc0 (reset_clock_controller) 0x40054000 + 0x4000
    output wire [31:0] s_rcc0_paddr,
    output wire s_rcc0_psel,
    output wire s_rcc0_penable,
    output wire s_rcc0_pwrite,
    output wire [31:0] s_rcc0_pwdata,
    output wire [3:0] s_rcc0_pstrb,
    input  wire [31:0] s_rcc0_prdata,
    input  wire s_rcc0_pready,
    input  wire s_rcc0_pslverr,

    // slave watchdog0 (watchdog) 0x40058000 + 0x4000
    output wire [31:0] s_watchdog0_paddr,
    output wire s_watchdog0_psel,
    output wire s_watchdog0_penable,
    output wire s_watchdog0_pwrite,
    output wire [31:0] s_watchdog0_pwdata,
    output wire [3:0] s_watchdog0_pstrb,
    input  wire [31:0] s_watchdog0_prdata,
    input  wire s_watchdog0_pready,
    input  wire s_watchdog0_pslverr,

    // slave sysinfo0 (sysinfo) 0x4005C000 + 0x4000
    output wire [31:0] s_sysinfo0_paddr,
    output wire s_sysinfo0_psel,
    output wire s_sysinfo0_penable,
    output wire s_sysinfo0_pwrite,
    output wire [31:0] s_sysinfo0_pwdata,
    output wire [3:0] s_sysinfo0_pstrb,
    input  wire [31:0] s_sysinfo0_prdata,
    input  wire s_sysinfo0_pready,
    input  wire s_sysinfo0_pslverr,

    // slave adc0 (adc) 0x40060000 + 0x4000
    output wire [31:0] s_adc0_paddr,
    output wire s_adc0_psel,
    output wire s_adc0_penable,
    output wire s_adc0_pwrite,
    output wire [31:0] s_adc0_pwdata,
    output wire [3:0] s_adc0_pstrb,
    input  wire [31:0] s_adc0_prdata,
    input  wire s_adc0_pready,
    input  wire s_adc0_pslverr,

    // slave xip_ctrl0 (xip_ctrl) 0x40064000 + 0x4000
    output wire [31:0] s_xip_ctrl0_paddr,
    output wire s_xip_ctrl0_psel,
    output wire s_xip_ctrl0_penable,
    output wire s_xip_ctrl0_pwrite,
    output wire [31:0] s_xip_ctrl0_pwdata,
    output wire [3:0] s_xip_ctrl0_pstrb,
    input  wire [31:0] s_xip_ctrl0_prdata,
    input  wire s_xip_ctrl0_pready,
    input  wire s_xip_ctrl0_pslverr,

    // slave mlacc0 (mlacc) 0x40068000 + 0x4000
    output wire [31:0] s_mlacc0_paddr,
    output wire s_mlacc0_psel,
    output wire s_mlacc0_penable,
    output wire s_mlacc0_pwrite,
    output wire [31:0] s_mlacc0_pwdata,
    output wire [3:0] s_mlacc0_pstrb,
    input  wire [31:0] s_mlacc0_prdata,
    input  wire s_mlacc0_pready,
    input  wire s_mlacc0_pslverr,

    // slave psmx0 (psm_padx) 0x4006C000 + 0x4000
    output wire [31:0] s_psmx0_paddr,
    output wire s_psmx0_psel,
    output wire s_psmx0_penable,
    output wire s_psmx0_pwrite,
    output wire [31:0] s_psmx0_pwdata,
    output wire [3:0] s_psmx0_pstrb,
    input  wire [31:0] s_psmx0_prdata,
    input  wire s_psmx0_pready,
    input  wire s_psmx0_pslverr
);
// hw-proj: GENERATE HEADER END

    // hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    reg  [31:0] addr_r;       // captured address
    reg         write_r;      // captured direction
    reg  [2:0]  size_r;       // captured transfer size
    reg  [31:0] wdata_r;      // captured write data
    reg  [31:0] rdata_r;      // captured read data
    reg  [13:0] hit_r;        // captured select: the slave the transfer goes to
    reg         wdata_st_r;   // state WDATA: the write data is being captured
    reg         setup_r;      // state SETUP: psel, penable low
    reg         access_r;     // state ACCESS: psel, penable high
    reg         err1_r;       // state ERR1: first cycle of the error answer
    reg         err2_r;       // state ERR2: second cycle of the error answer
    wire [13:0] hit;          // the address on the AHB side is in the window of each slave
    wire        miss;         // the address is in the window of no slave
    wire        start;        // an address phase is accepted this cycle
    wire        ready;        // the AHB side is ready: hready
    wire [31:0] sel_prdata;   // read data of the selected slave
    wire        sel_pready;   // ready of the selected slave
    wire        sel_pslverr;  // error of the selected slave
    wire [3:0]  strb;         // byte strobes of the write: the lanes of its size and address, 0 for a read

    // Select: which slave the address belongs to
    assign hit[0] = (m_main_crossbar_haddr[31:16] == 16'h4000);  // gpio0 (gpio) 0x40000000 + 0x10000
    assign hit[1] = (m_main_crossbar_haddr[31:14] == 18'h1000D);  // uart0 (uart) 0x40034000 + 0x4000
    assign hit[2] = (m_main_crossbar_haddr[31:14] == 18'h1000E);  // uart1 (uart) 0x40038000 + 0x4000
    assign hit[3] = (m_main_crossbar_haddr[31:14] == 18'h1000F);  // spi0 (spi) 0x4003C000 + 0x4000
    assign hit[4] = (m_main_crossbar_haddr[31:14] == 18'h10010);  // spi1 (spi) 0x40040000 + 0x4000
    assign hit[5] = (m_main_crossbar_haddr[31:14] == 18'h10011);  // i2c0 (i2c) 0x40044000 + 0x4000
    assign hit[6] = (m_main_crossbar_haddr[31:14] == 18'h10014);  // timer0 (timer) 0x40050000 + 0x4000
    assign hit[7] = (m_main_crossbar_haddr[31:14] == 18'h10015);  // rcc0 (reset_clock_controller) 0x40054000 + 0x4000
    assign hit[8] = (m_main_crossbar_haddr[31:14] == 18'h10016);  // watchdog0 (watchdog) 0x40058000 + 0x4000
    assign hit[9] = (m_main_crossbar_haddr[31:14] == 18'h10017);  // sysinfo0 (sysinfo) 0x4005C000 + 0x4000
    assign hit[10] = (m_main_crossbar_haddr[31:14] == 18'h10018);  // adc0 (adc) 0x40060000 + 0x4000
    assign hit[11] = (m_main_crossbar_haddr[31:14] == 18'h10019);  // xip_ctrl0 (xip_ctrl) 0x40064000 + 0x4000
    assign hit[12] = (m_main_crossbar_haddr[31:14] == 18'h1001A);  // mlacc0 (mlacc) 0x40068000 + 0x4000
    assign hit[13] = (m_main_crossbar_haddr[31:14] == 18'h1001B);  // psmx0 (psm_padx) 0x4006C000 + 0x4000
    assign miss = ~|hit;
    assign start = ready & m_main_crossbar_htrans[1];

    // Registers: address phase, write data, read data
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            addr_r <= 32'b0;
            write_r <= 1'b0;
            size_r <= 3'b0;
            hit_r <= 14'b0;
            wdata_r <= 32'b0;
            rdata_r <= 32'b0;
        end else begin
            if (start) begin
                addr_r <= m_main_crossbar_haddr;
                write_r <= m_main_crossbar_hwrite;
                size_r <= m_main_crossbar_hsize;
                hit_r <= hit;
            end
            if (wdata_st_r) wdata_r <= m_main_crossbar_hwdata;
            if (access_r & sel_pready) rdata_r <= sel_prdata;
        end
    end

    // Registers: the state of the transfer
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wdata_st_r <= 1'b0;
            setup_r <= 1'b0;
            access_r <= 1'b0;
            err1_r <= 1'b0;
            err2_r <= 1'b0;
        end else begin
            wdata_st_r <= start & ~miss & m_main_crossbar_hwrite;
            setup_r <= (start & ~miss & ~m_main_crossbar_hwrite) | wdata_st_r;
            access_r <= setup_r | (access_r & ~sel_pready);
            err1_r <= (start & miss) | (access_r & sel_pready & sel_pslverr);
            err2_r <= err1_r;
        end
    end

    // Return multiplexer: the answer of the selected slave
    assign sel_prdata = ({32{hit_r[0]}} & s_gpio0_prdata) |
        ({32{hit_r[1]}} & s_uart0_prdata) |
        ({32{hit_r[2]}} & s_uart1_prdata) |
        ({32{hit_r[3]}} & s_spi0_prdata) |
        ({32{hit_r[4]}} & s_spi1_prdata) |
        ({32{hit_r[5]}} & s_i2c0_prdata) |
        ({32{hit_r[6]}} & s_timer0_prdata) |
        ({32{hit_r[7]}} & s_rcc0_prdata) |
        ({32{hit_r[8]}} & s_watchdog0_prdata) |
        ({32{hit_r[9]}} & s_sysinfo0_prdata) |
        ({32{hit_r[10]}} & s_adc0_prdata) |
        ({32{hit_r[11]}} & s_xip_ctrl0_prdata) |
        ({32{hit_r[12]}} & s_mlacc0_prdata) |
        ({32{hit_r[13]}} & s_psmx0_prdata);
    assign sel_pready = (hit_r[0] & s_gpio0_pready) |
        (hit_r[1] & s_uart0_pready) |
        (hit_r[2] & s_uart1_pready) |
        (hit_r[3] & s_spi0_pready) |
        (hit_r[4] & s_spi1_pready) |
        (hit_r[5] & s_i2c0_pready) |
        (hit_r[6] & s_timer0_pready) |
        (hit_r[7] & s_rcc0_pready) |
        (hit_r[8] & s_watchdog0_pready) |
        (hit_r[9] & s_sysinfo0_pready) |
        (hit_r[10] & s_adc0_pready) |
        (hit_r[11] & s_xip_ctrl0_pready) |
        (hit_r[12] & s_mlacc0_pready) |
        (hit_r[13] & s_psmx0_pready);
    assign sel_pslverr = (hit_r[0] & s_gpio0_pslverr) |
        (hit_r[1] & s_uart0_pslverr) |
        (hit_r[2] & s_uart1_pslverr) |
        (hit_r[3] & s_spi0_pslverr) |
        (hit_r[4] & s_spi1_pslverr) |
        (hit_r[5] & s_i2c0_pslverr) |
        (hit_r[6] & s_timer0_pslverr) |
        (hit_r[7] & s_rcc0_pslverr) |
        (hit_r[8] & s_watchdog0_pslverr) |
        (hit_r[9] & s_sysinfo0_pslverr) |
        (hit_r[10] & s_adc0_pslverr) |
        (hit_r[11] & s_xip_ctrl0_pslverr) |
        (hit_r[12] & s_mlacc0_pslverr) |
        (hit_r[13] & s_psmx0_pslverr);

    // AHB answer: hready, hresp, hrdata
    assign ready = ~|{wdata_st_r, setup_r, access_r, err1_r};
    assign m_main_crossbar_hready = ready;
    assign m_main_crossbar_hresp = err1_r | err2_r;
    assign m_main_crossbar_hrdata = rdata_r;

    // APB master side: address, select, enable, write, write data
    // the byte strobes: the lanes the transfer's size and address write
    assign strb = ~write_r ? 4'h0 : (size_r[2:1] != 2'd0) ? 4'hF : size_r[0] ? (addr_r[1] ? 4'hC : 4'h3) : (4'h1 << addr_r[1:0]);

    // slave gpio0
    assign s_gpio0_paddr   = addr_r;
    assign s_gpio0_psel    = hit_r[0] & (setup_r | access_r);
    assign s_gpio0_penable = hit_r[0] & access_r;
    assign s_gpio0_pwrite  = write_r;
    assign s_gpio0_pwdata  = wdata_r;
    assign s_gpio0_pstrb   = strb;

    // slave uart0
    assign s_uart0_paddr   = addr_r;
    assign s_uart0_psel    = hit_r[1] & (setup_r | access_r);
    assign s_uart0_penable = hit_r[1] & access_r;
    assign s_uart0_pwrite  = write_r;
    assign s_uart0_pwdata  = wdata_r;
    assign s_uart0_pstrb   = strb;

    // slave uart1
    assign s_uart1_paddr   = addr_r;
    assign s_uart1_psel    = hit_r[2] & (setup_r | access_r);
    assign s_uart1_penable = hit_r[2] & access_r;
    assign s_uart1_pwrite  = write_r;
    assign s_uart1_pwdata  = wdata_r;
    assign s_uart1_pstrb   = strb;

    // slave spi0
    assign s_spi0_paddr   = addr_r;
    assign s_spi0_psel    = hit_r[3] & (setup_r | access_r);
    assign s_spi0_penable = hit_r[3] & access_r;
    assign s_spi0_pwrite  = write_r;
    assign s_spi0_pwdata  = wdata_r;
    assign s_spi0_pstrb   = strb;

    // slave spi1
    assign s_spi1_paddr   = addr_r;
    assign s_spi1_psel    = hit_r[4] & (setup_r | access_r);
    assign s_spi1_penable = hit_r[4] & access_r;
    assign s_spi1_pwrite  = write_r;
    assign s_spi1_pwdata  = wdata_r;
    assign s_spi1_pstrb   = strb;

    // slave i2c0
    assign s_i2c0_paddr   = addr_r;
    assign s_i2c0_psel    = hit_r[5] & (setup_r | access_r);
    assign s_i2c0_penable = hit_r[5] & access_r;
    assign s_i2c0_pwrite  = write_r;
    assign s_i2c0_pwdata  = wdata_r;
    assign s_i2c0_pstrb   = strb;

    // slave timer0
    assign s_timer0_paddr   = addr_r;
    assign s_timer0_psel    = hit_r[6] & (setup_r | access_r);
    assign s_timer0_penable = hit_r[6] & access_r;
    assign s_timer0_pwrite  = write_r;
    assign s_timer0_pwdata  = wdata_r;
    assign s_timer0_pstrb   = strb;

    // slave rcc0
    assign s_rcc0_paddr   = addr_r;
    assign s_rcc0_psel    = hit_r[7] & (setup_r | access_r);
    assign s_rcc0_penable = hit_r[7] & access_r;
    assign s_rcc0_pwrite  = write_r;
    assign s_rcc0_pwdata  = wdata_r;
    assign s_rcc0_pstrb   = strb;

    // slave watchdog0
    assign s_watchdog0_paddr   = addr_r;
    assign s_watchdog0_psel    = hit_r[8] & (setup_r | access_r);
    assign s_watchdog0_penable = hit_r[8] & access_r;
    assign s_watchdog0_pwrite  = write_r;
    assign s_watchdog0_pwdata  = wdata_r;
    assign s_watchdog0_pstrb   = strb;

    // slave sysinfo0
    assign s_sysinfo0_paddr   = addr_r;
    assign s_sysinfo0_psel    = hit_r[9] & (setup_r | access_r);
    assign s_sysinfo0_penable = hit_r[9] & access_r;
    assign s_sysinfo0_pwrite  = write_r;
    assign s_sysinfo0_pwdata  = wdata_r;
    assign s_sysinfo0_pstrb   = strb;

    // slave adc0
    assign s_adc0_paddr   = addr_r;
    assign s_adc0_psel    = hit_r[10] & (setup_r | access_r);
    assign s_adc0_penable = hit_r[10] & access_r;
    assign s_adc0_pwrite  = write_r;
    assign s_adc0_pwdata  = wdata_r;
    assign s_adc0_pstrb   = strb;

    // slave xip_ctrl0
    assign s_xip_ctrl0_paddr   = addr_r;
    assign s_xip_ctrl0_psel    = hit_r[11] & (setup_r | access_r);
    assign s_xip_ctrl0_penable = hit_r[11] & access_r;
    assign s_xip_ctrl0_pwrite  = write_r;
    assign s_xip_ctrl0_pwdata  = wdata_r;
    assign s_xip_ctrl0_pstrb   = strb;

    // slave mlacc0
    assign s_mlacc0_paddr   = addr_r;
    assign s_mlacc0_psel    = hit_r[12] & (setup_r | access_r);
    assign s_mlacc0_penable = hit_r[12] & access_r;
    assign s_mlacc0_pwrite  = write_r;
    assign s_mlacc0_pwdata  = wdata_r;
    assign s_mlacc0_pstrb   = strb;

    // slave psmx0
    assign s_psmx0_paddr   = addr_r;
    assign s_psmx0_psel    = hit_r[13] & (setup_r | access_r);
    assign s_psmx0_penable = hit_r[13] & access_r;
    assign s_psmx0_pwrite  = write_r;
    assign s_psmx0_pwdata  = wdata_r;
    assign s_psmx0_pstrb   = strb;

    // AHB signals nothing here reads, read on purpose
    wire _unused = &{1'b0, m_main_crossbar_htrans[0]};

    // hw-proj: GENERATE END

endmodule
