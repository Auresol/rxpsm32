// hw-proj: GENERATE HEADER BEGIN
module rxpsm32 (
    // named pins of the clock and reset sources, from clocks: and reset: of system.yaml
    input  wire porb,
    input  wire resetb,
    input  wire clk_strap,

    // pad bundle of the frame (adr/pins/pad-bundle-decoded-flag-vectors.md), from gpio: the frame adapter reads it
    output wire [43:0] pad_out,
    output wire [43:0] pad_oe,
    output wire [43:0] pad_ie,
    output wire [43:0] pad_pull_up,
    output wire [43:0] pad_pull_down,
    output wire [43:0] pad_open_drain,
    output wire [43:0] pad_open_source,
    output wire [43:0] pad_slow,
    output wire [43:0] pad_ttl,
    input  wire [43:0] pad_in,

    // analog pads of the hard macros (analog: rows of pinout.yaml): each one is wired to its pad by the frame wrapper
    inout  wire analog_adcm0_inn_analog,
    inout  wire analog_adcm0_inp_analog
);
// hw-proj: GENERATE HEADER END

    // hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    // Pin sources, tapped from the pad bundle
    wire clk_pin;
    wire tck_pin;

    // Clock domains: outputs of rcc0
    wire clk_clk;  // clock of domain clk, the controller's own: its clk input takes it
    wire clk_tck;  // clock of domain tck

    // Reset clock controller rcc0: resets
    wire rst_n_debug;         // reset of group debug, released in step with its clock
    wire rst_n_debug_dmi;     // reset of group debug_dmi, released in step with its clock
    wire rst_n_debug_tck;     // reset of group debug_tck, released in step with its clock
    wire rst_n_watchdog;      // reset of group watchdog, released in step with its clock
    wire rst_n_system;        // reset of group system, released in step with its clock
    wire rst_n_xip;           // reset of group xip, released in step with its clock
    wire rst_n_core0;         // reset of group core0, released in step with its clock
    wire rst_n_core1;         // reset of group core1, released in step with its clock
    wire rst_n_psme0;         // software reset of psme0 (RESET.PSME0)
    wire rst_n_psml0;         // software reset of psml0 (RESET.PSML0)
    wire rst_n_psmshr0;       // software reset of psmshr0 (RESET.PSMSHR0)
    wire rst_n_uart0;         // software reset of uart0 (RESET.UART0)
    wire rst_n_spi0;          // software reset of spi0 (RESET.SPI0)
    wire rst_n_timer0;        // software reset of timer0 (RESET.TIMER0)
    wire rst_n_dma0;          // software reset of dma0 (RESET.DMA0)
    wire rst_n_adc0;          // software reset of adc0 (RESET.ADC0)
    wire rst_n_mlacc0;        // software reset of mlacc0 (RESET.MLACC0)
    wire rst_n_uart1;         // software reset of uart1 (RESET.UART1)
    wire rst_n_spi1;          // software reset of spi1 (RESET.SPI1)
    wire rst_n_i2c0;          // software reset of i2c0 (RESET.I2C0)
    wire fence_req_core0;     // fence request of core0: the controller asks the crossbar to stop its masters' ports before it resets them
    wire fence_ack_core0;     // fence answer of core0: every decoder of its master ports holds no request
    wire rst_n_core0_fence;   // reset of core0 for its port fences: a copy flop, same clear and edge as rst_n_core0
    wire fence_req_core1;     // fence request of core1: the controller asks the crossbar to stop its masters' ports before it resets them
    wire fence_ack_core1;     // fence answer of core1: every decoder of its master ports holds no request
    wire rst_n_core1_fence;   // reset of core1 for its port fences: a copy flop, same clear and edge as rst_n_core1
    wire fence_req_dma0;      // fence request of dma0: the controller asks the crossbar to stop its masters' ports before it resets them
    wire fence_ack_dma0;      // fence answer of dma0: every decoder of its master ports holds no request
    wire rst_n_dma0_fence;    // reset of dma0 for its port fences: a copy flop, same clear and edge as rst_n_dma0
    wire fence_req_mlacc0;    // fence request of mlacc0: the controller asks the crossbar to stop its masters' ports before it resets them
    wire fence_ack_mlacc0;    // fence answer of mlacc0: every decoder of its master ports holds no request
    wire rst_n_mlacc0_fence;  // reset of mlacc0 for its port fences: a copy flop, same clear and edge as rst_n_mlacc0

    // Bus: master core0.data (hazard3_cpu_2port)
    wire [31:0] m_core0_data_haddr;
    wire        m_core0_data_hwrite;
    wire [1:0]  m_core0_data_htrans;
    wire [2:0]  m_core0_data_hsize;
    wire [31:0] m_core0_data_hwdata;
    wire [31:0] m_core0_data_hrdata;
    wire        m_core0_data_hready;
    wire        m_core0_data_hresp;

    // Bus: master core0.data (hazard3_cpu_2port), exclusive monitor
    wire m_core0_data_hexcl;
    wire m_core0_data_hexokay;

    // Bus: master core1.data (hazard3_cpu_2port)
    wire [31:0] m_core1_data_haddr;
    wire        m_core1_data_hwrite;
    wire [1:0]  m_core1_data_htrans;
    wire [2:0]  m_core1_data_hsize;
    wire [31:0] m_core1_data_hwdata;
    wire [31:0] m_core1_data_hrdata;
    wire        m_core1_data_hready;
    wire        m_core1_data_hresp;

    // Bus: master core1.data (hazard3_cpu_2port), exclusive monitor
    wire m_core1_data_hexcl;
    wire m_core1_data_hexokay;

    // Bus: master core0.instruction (hazard3_cpu_2port)
    wire [31:0] m_core0_instruction_haddr;
    wire        m_core0_instruction_hwrite;
    wire [1:0]  m_core0_instruction_htrans;
    wire [2:0]  m_core0_instruction_hsize;
    wire [31:0] m_core0_instruction_hwdata;
    wire [31:0] m_core0_instruction_hrdata;
    wire        m_core0_instruction_hready;
    wire        m_core0_instruction_hresp;

    // Bus: master core1.instruction (hazard3_cpu_2port)
    wire [31:0] m_core1_instruction_haddr;
    wire        m_core1_instruction_hwrite;
    wire [1:0]  m_core1_instruction_htrans;
    wire [2:0]  m_core1_instruction_hsize;
    wire [31:0] m_core1_instruction_hwdata;
    wire [31:0] m_core1_instruction_hrdata;
    wire        m_core1_instruction_hready;
    wire        m_core1_instruction_hresp;

    // Bus: master dma0.mem (dma)
    wire [31:0] m_dma0_mem_haddr;
    wire        m_dma0_mem_hwrite;
    wire [1:0]  m_dma0_mem_htrans;
    wire [2:0]  m_dma0_mem_hsize;
    wire [31:0] m_dma0_mem_hwdata;
    wire [31:0] m_dma0_mem_hrdata;
    wire        m_dma0_mem_hready;
    wire        m_dma0_mem_hresp;

    // Bus: master mlacc0.mem (mlacc)
    wire [31:0] m_mlacc0_mem_haddr;
    wire        m_mlacc0_mem_hwrite;
    wire [1:0]  m_mlacc0_mem_htrans;
    wire [2:0]  m_mlacc0_mem_hsize;
    wire [31:0] m_mlacc0_mem_hwdata;
    wire [31:0] m_mlacc0_mem_hrdata;
    wire        m_mlacc0_mem_hready;
    wire        m_mlacc0_mem_hresp;

    // Bus: master sba0.mem (hazard3_sbus_to_ahb)
    wire [31:0] m_sba0_mem_haddr;
    wire        m_sba0_mem_hwrite;
    wire [1:0]  m_sba0_mem_htrans;
    wire [2:0]  m_sba0_mem_hsize;
    wire [31:0] m_sba0_mem_hwdata;
    wire [31:0] m_sba0_mem_hrdata;
    wire        m_sba0_mem_hready;
    wire        m_sba0_mem_hresp;

    // Bus: slave rom0 (ahb_rom)
    wire [31:0] s_rom0_haddr;
    wire        s_rom0_hwrite;
    wire [1:0]  s_rom0_htrans;
    wire [2:0]  s_rom0_hsize;
    wire [31:0] s_rom0_hwdata;
    wire [31:0] s_rom0_hrdata;
    wire        s_rom0_hready;
    wire        s_rom0_hresp;

    // Bus: slave xip (xip_flash)
    wire [31:0] s_xip_haddr;
    wire        s_xip_hwrite;
    wire [1:0]  s_xip_htrans;
    wire [2:0]  s_xip_hsize;
    wire [31:0] s_xip_hwdata;
    wire [31:0] s_xip_hrdata;
    wire        s_xip_hready;
    wire        s_xip_hresp;

    // Bus: slave sram0 (sram_bank)
    wire [31:0] s_sram0_haddr;
    wire        s_sram0_hwrite;
    wire [1:0]  s_sram0_htrans;
    wire [2:0]  s_sram0_hsize;
    wire [31:0] s_sram0_hwdata;
    wire [31:0] s_sram0_hrdata;
    wire        s_sram0_hready;
    wire        s_sram0_hresp;

    // Bus: slave sram1 (sram_bank)
    wire [31:0] s_sram1_haddr;
    wire        s_sram1_hwrite;
    wire [1:0]  s_sram1_htrans;
    wire [2:0]  s_sram1_hsize;
    wire [31:0] s_sram1_hwdata;
    wire [31:0] s_sram1_hrdata;
    wire        s_sram1_hready;
    wire        s_sram1_hresp;

    // Bus: slave sram2 (sram_bank)
    wire [31:0] s_sram2_haddr;
    wire        s_sram2_hwrite;
    wire [1:0]  s_sram2_htrans;
    wire [2:0]  s_sram2_hsize;
    wire [31:0] s_sram2_hwdata;
    wire [31:0] s_sram2_hrdata;
    wire        s_sram2_hready;
    wire        s_sram2_hresp;

    // Bus: slave sram3 (sram_bank)
    wire [31:0] s_sram3_haddr;
    wire        s_sram3_hwrite;
    wire [1:0]  s_sram3_htrans;
    wire [2:0]  s_sram3_hsize;
    wire [31:0] s_sram3_hwdata;
    wire [31:0] s_sram3_hrdata;
    wire        s_sram3_hready;
    wire        s_sram3_hresp;

    // Bus: slave sram4 (sram_bank)
    wire [31:0] s_sram4_haddr;
    wire        s_sram4_hwrite;
    wire [1:0]  s_sram4_htrans;
    wire [2:0]  s_sram4_hsize;
    wire [31:0] s_sram4_hwdata;
    wire [31:0] s_sram4_hrdata;
    wire        s_sram4_hready;
    wire        s_sram4_hresp;

    // Bus: slave sram5 (sram_bank)
    wire [31:0] s_sram5_haddr;
    wire        s_sram5_hwrite;
    wire [1:0]  s_sram5_htrans;
    wire [2:0]  s_sram5_hsize;
    wire [31:0] s_sram5_hwdata;
    wire [31:0] s_sram5_hrdata;
    wire        s_sram5_hready;
    wire        s_sram5_hresp;

    // Bus: slave sram6 (sram_bank)
    wire [31:0] s_sram6_haddr;
    wire        s_sram6_hwrite;
    wire [1:0]  s_sram6_htrans;
    wire [2:0]  s_sram6_hsize;
    wire [31:0] s_sram6_hwdata;
    wire [31:0] s_sram6_hrdata;
    wire        s_sram6_hready;
    wire        s_sram6_hresp;

    // Bus: slave sram7 (sram_bank)
    wire [31:0] s_sram7_haddr;
    wire        s_sram7_hwrite;
    wire [1:0]  s_sram7_htrans;
    wire [2:0]  s_sram7_hsize;
    wire [31:0] s_sram7_hwdata;
    wire [31:0] s_sram7_hrdata;
    wire        s_sram7_hready;
    wire        s_sram7_hresp;

    // Bus: slave dma0 (dma)
    wire [31:0] s_dma0_haddr;
    wire        s_dma0_hwrite;
    wire [1:0]  s_dma0_htrans;
    wire [2:0]  s_dma0_hsize;
    wire [31:0] s_dma0_hwdata;
    wire [31:0] s_dma0_hrdata;
    wire        s_dma0_hready;
    wire        s_dma0_hresp;

    // Bus: slave psme0 (psm_e)
    wire [31:0] s_psme0_haddr;
    wire        s_psme0_hwrite;
    wire [1:0]  s_psme0_htrans;
    wire [2:0]  s_psme0_hsize;
    wire [31:0] s_psme0_hwdata;
    wire [31:0] s_psme0_hrdata;
    wire        s_psme0_hready;
    wire        s_psme0_hresp;

    // Bus: slave psml0 (psm_l)
    wire [31:0] s_psml0_haddr;
    wire        s_psml0_hwrite;
    wire [1:0]  s_psml0_htrans;
    wire [2:0]  s_psml0_hsize;
    wire [31:0] s_psml0_hwdata;
    wire [31:0] s_psml0_hrdata;
    wire        s_psml0_hready;
    wire        s_psml0_hresp;

    // Bus: slave psmshr0 (psm_shr)
    wire [31:0] s_psmshr0_haddr;
    wire        s_psmshr0_hwrite;
    wire [1:0]  s_psmshr0_htrans;
    wire [2:0]  s_psmshr0_hsize;
    wire [31:0] s_psmshr0_hwdata;
    wire [31:0] s_psmshr0_hrdata;
    wire        s_psmshr0_hready;
    wire        s_psmshr0_hresp;

    // Bus: slave gpio0 (gpio)
    wire [31:0] s_gpio0_paddr;
    wire        s_gpio0_psel;
    wire        s_gpio0_penable;
    wire        s_gpio0_pwrite;
    wire [31:0] s_gpio0_pwdata;
    wire [3:0]  s_gpio0_pstrb;
    wire [31:0] s_gpio0_prdata;
    wire        s_gpio0_pready;
    wire        s_gpio0_pslverr;

    // Bus: slave uart0 (uart)
    wire [31:0] s_uart0_paddr;
    wire        s_uart0_psel;
    wire        s_uart0_penable;
    wire        s_uart0_pwrite;
    wire [31:0] s_uart0_pwdata;
    wire [3:0]  s_uart0_pstrb;
    wire [31:0] s_uart0_prdata;
    wire        s_uart0_pready;
    wire        s_uart0_pslverr;

    // Bus: slave uart1 (uart)
    wire [31:0] s_uart1_paddr;
    wire        s_uart1_psel;
    wire        s_uart1_penable;
    wire        s_uart1_pwrite;
    wire [31:0] s_uart1_pwdata;
    wire [3:0]  s_uart1_pstrb;
    wire [31:0] s_uart1_prdata;
    wire        s_uart1_pready;
    wire        s_uart1_pslverr;

    // Bus: slave spi0 (spi)
    wire [31:0] s_spi0_paddr;
    wire        s_spi0_psel;
    wire        s_spi0_penable;
    wire        s_spi0_pwrite;
    wire [31:0] s_spi0_pwdata;
    wire [3:0]  s_spi0_pstrb;
    wire [31:0] s_spi0_prdata;
    wire        s_spi0_pready;
    wire        s_spi0_pslverr;

    // Bus: slave spi1 (spi)
    wire [31:0] s_spi1_paddr;
    wire        s_spi1_psel;
    wire        s_spi1_penable;
    wire        s_spi1_pwrite;
    wire [31:0] s_spi1_pwdata;
    wire [3:0]  s_spi1_pstrb;
    wire [31:0] s_spi1_prdata;
    wire        s_spi1_pready;
    wire        s_spi1_pslverr;

    // Bus: slave i2c0 (i2c)
    wire [31:0] s_i2c0_paddr;
    wire        s_i2c0_psel;
    wire        s_i2c0_penable;
    wire        s_i2c0_pwrite;
    wire [31:0] s_i2c0_pwdata;
    wire [3:0]  s_i2c0_pstrb;
    wire [31:0] s_i2c0_prdata;
    wire        s_i2c0_pready;
    wire        s_i2c0_pslverr;

    // Bus: slave timer0 (timer)
    wire [31:0] s_timer0_paddr;
    wire        s_timer0_psel;
    wire        s_timer0_penable;
    wire        s_timer0_pwrite;
    wire [31:0] s_timer0_pwdata;
    wire [3:0]  s_timer0_pstrb;
    wire [31:0] s_timer0_prdata;
    wire        s_timer0_pready;
    wire        s_timer0_pslverr;

    // Bus: slave rcc0 (reset_clock_controller)
    wire [31:0] s_rcc0_paddr;
    wire        s_rcc0_psel;
    wire        s_rcc0_penable;
    wire        s_rcc0_pwrite;
    wire [31:0] s_rcc0_pwdata;
    wire [3:0]  s_rcc0_pstrb;
    wire [31:0] s_rcc0_prdata;
    wire        s_rcc0_pready;
    wire        s_rcc0_pslverr;

    // Bus: slave watchdog0 (watchdog)
    wire [31:0] s_watchdog0_paddr;
    wire        s_watchdog0_psel;
    wire        s_watchdog0_penable;
    wire        s_watchdog0_pwrite;
    wire [31:0] s_watchdog0_pwdata;
    wire [3:0]  s_watchdog0_pstrb;
    wire [31:0] s_watchdog0_prdata;
    wire        s_watchdog0_pready;
    wire        s_watchdog0_pslverr;

    // Bus: slave sysinfo0 (sysinfo)
    wire [31:0] s_sysinfo0_paddr;
    wire        s_sysinfo0_psel;
    wire        s_sysinfo0_penable;
    wire        s_sysinfo0_pwrite;
    wire [31:0] s_sysinfo0_pwdata;
    wire [3:0]  s_sysinfo0_pstrb;
    wire [31:0] s_sysinfo0_prdata;
    wire        s_sysinfo0_pready;
    wire        s_sysinfo0_pslverr;

    // Bus: slave adc0 (adc)
    wire [31:0] s_adc0_paddr;
    wire        s_adc0_psel;
    wire        s_adc0_penable;
    wire        s_adc0_pwrite;
    wire [31:0] s_adc0_pwdata;
    wire [3:0]  s_adc0_pstrb;
    wire [31:0] s_adc0_prdata;
    wire        s_adc0_pready;
    wire        s_adc0_pslverr;

    // Bus: slave xip_ctrl0 (xip_ctrl)
    wire [31:0] s_xip_ctrl0_paddr;
    wire        s_xip_ctrl0_psel;
    wire        s_xip_ctrl0_penable;
    wire        s_xip_ctrl0_pwrite;
    wire [31:0] s_xip_ctrl0_pwdata;
    wire [3:0]  s_xip_ctrl0_pstrb;
    wire [31:0] s_xip_ctrl0_prdata;
    wire        s_xip_ctrl0_pready;
    wire        s_xip_ctrl0_pslverr;

    // Bus: slave mlacc0 (mlacc)
    wire [31:0] s_mlacc0_paddr;
    wire        s_mlacc0_psel;
    wire        s_mlacc0_penable;
    wire        s_mlacc0_pwrite;
    wire [31:0] s_mlacc0_pwdata;
    wire [3:0]  s_mlacc0_pstrb;
    wire [31:0] s_mlacc0_prdata;
    wire        s_mlacc0_pready;
    wire        s_mlacc0_pslverr;

    // Bus: slave psmx0 (psm_padx)
    wire [31:0] s_psmx0_paddr;
    wire        s_psmx0_psel;
    wire        s_psmx0_penable;
    wire        s_psmx0_pwrite;
    wire [31:0] s_psmx0_pwdata;
    wire [3:0]  s_psmx0_pstrb;
    wire [31:0] s_psmx0_prdata;
    wire        s_psmx0_pready;
    wire        s_psmx0_pslverr;

    // Bus: slave sio0.c0 (sio)
    wire [31:0] s_sio0_c0_haddr;
    wire        s_sio0_c0_hwrite;
    wire [1:0]  s_sio0_c0_htrans;
    wire [2:0]  s_sio0_c0_hsize;
    wire [31:0] s_sio0_c0_hwdata;
    wire [31:0] s_sio0_c0_hrdata;
    wire        s_sio0_c0_hready;
    wire        s_sio0_c0_hresp;

    // Bus: slave sio0.c1 (sio)
    wire [31:0] s_sio0_c1_haddr;
    wire        s_sio0_c1_hwrite;
    wire [1:0]  s_sio0_c1_htrans;
    wire [2:0]  s_sio0_c1_hsize;
    wire [31:0] s_sio0_c1_hwdata;
    wire [31:0] s_sio0_c1_hrdata;
    wire        s_sio0_c1_hready;
    wire        s_sio0_c1_hresp;

    // Connections: xip_reader
    wire       xip_ctrl0_cfg_write;       // output of xip_ctrl0: the connections read it
    wire       xip_cfg_write;             // input of xip: the connections drive it
    wire       xip_ctrl0_cfg_flush;       // output of xip_ctrl0: the connections read it
    wire       xip_cfg_flush;             // input of xip: the connections drive it
    wire       xip_ctrl0_cfg_bitbang;     // output of xip_ctrl0: the connections read it
    wire       xip_cfg_bitbang;           // input of xip: the connections drive it
    wire       xip_ctrl0_cfg_sample_dly;  // output of xip_ctrl0: the connections read it
    wire       xip_cfg_sample_dly;        // input of xip: the connections drive it
    wire       xip_ctrl0_cfg_qspi;        // output of xip_ctrl0: the connections read it
    wire       xip_cfg_qspi;              // input of xip: the connections drive it
    wire       xip_ctrl0_cfg_cont;        // output of xip_ctrl0: the connections read it
    wire       xip_cfg_cont;              // input of xip: the connections drive it
    wire [3:0] xip_ctrl0_cfg_dummy;       // output of xip_ctrl0: the connections read it
    wire [3:0] xip_cfg_dummy;             // input of xip: the connections drive it
    wire [3:0] xip_ctrl0_cfg_oe;          // output of xip_ctrl0: the connections read it
    wire [3:0] xip_cfg_oe;                // input of xip: the connections drive it
    wire       xip_ctrl0_cfg_csb;         // output of xip_ctrl0: the connections read it
    wire       xip_cfg_csb;               // input of xip: the connections drive it
    wire       xip_ctrl0_cfg_clk;         // output of xip_ctrl0: the connections read it
    wire       xip_cfg_clk;               // input of xip: the connections drive it
    wire [3:0] xip_ctrl0_cfg_do;          // output of xip_ctrl0: the connections read it
    wire [3:0] xip_cfg_do;                // input of xip: the connections drive it
    wire [3:0] xip_pins_in;               // output of xip: the connections read it
    wire [3:0] xip_ctrl0_pins_in;         // input of xip_ctrl0: the connections drive it
    wire       xip_dead;                  // output of xip: the connections read it
    wire       xip_ctrl0_dead;            // input of xip_ctrl0: the connections drive it
    wire       xip_fill_busy;             // output of xip: the connections read it
    wire       xip_ctrl0_fill_busy;       // input of xip_ctrl0: the connections drive it

    // Connections: padx
    wire [23:0] psml0_ch_out;        // output of psml0: the connections read it
    wire [23:0] psmx0_psml_ch_out;   // input of psmx0: the connections drive it
    wire [23:0] psml0_ch_oe;         // output of psml0: the connections read it
    wire [23:0] psmx0_psml_ch_oe;    // input of psmx0: the connections drive it
    wire [1:0]  psmx0_trip_out;      // output of psmx0: the connections read it
    wire        psml0_trip0_in;      // input of psml0: the connections drive it
    wire        psml0_trip1_in;      // input of psml0: the connections drive it
    wire [7:0]  psme0_pin_out;       // output of psme0: the connections read it
    wire [7:0]  psmx0_psme_pin_out;  // input of psmx0: the connections drive it
    wire [7:0]  psme0_pin_oe;        // output of psme0: the connections read it
    wire [7:0]  psmx0_psme_pin_oe;   // input of psmx0: the connections drive it
    wire [7:0]  psmx0_psme_pin_in;   // output of psmx0: the connections read it
    wire [7:0]  psme0_pin_in;        // input of psme0: the connections drive it
    wire [43:0] gpio0_pad_sync;      // output of gpio0: the connections read it
    wire [43:0] psmx0_pad_sync;      // input of psmx0: the connections drive it

    // Connections: psm
    wire         core0_dbg_halted;     // output of core0: the connections read it
    wire [1:0]   psme0_dbg_halt;       // input of psme0: the connections drive it
    wire         core1_dbg_halted;     // output of core1: the connections read it
    wire [1:0]   psml0_dbg_halt;       // input of psml0: the connections drive it
    wire [1:0]   rcc0_lost_clk;        // output of rcc0: the connections read it
    wire         psml0_clk_lost;       // input of psml0: the connections drive it
    wire [1:0]   psme0_mb_wr_req;      // output of psme0: the connections read it
    wire [5:0]   psmshr0_wr_req;       // input of psmshr0: the connections drive it
    wire [5:0]   psme0_mb_wr_idx;      // output of psme0: the connections read it
    wire [17:0]  psmshr0_wr_idx;       // input of psmshr0: the connections drive it
    wire [63:0]  psme0_mb_wr_data;     // output of psme0: the connections read it
    wire [191:0] psmshr0_wr_data;      // input of psmshr0: the connections drive it
    wire [5:0]   psmshr0_wr_err;       // output of psmshr0: the connections read it
    wire [1:0]   psme0_mb_wr_err;      // input of psme0: the connections drive it
    wire [5:0]   psme0_mb_rd_idx;      // output of psme0: the connections read it
    wire [17:0]  psmshr0_rd_idx;       // input of psmshr0: the connections drive it
    wire [191:0] psmshr0_rd_data;      // output of psmshr0: the connections read it
    wire [63:0]  psme0_mb_rd_data;     // input of psme0: the connections drive it
    wire [7:0]   psmshr0_written;      // output of psmshr0: the connections read it
    wire [3:0]   mlacc0_mb_written;    // input of mlacc0: the connections drive it
    wire [255:0] psmshr0_words;        // output of psmshr0: the connections read it
    wire [127:0] mlacc0_mb_words;      // input of mlacc0: the connections drive it
    wire [7:0]   psme0_emit;           // output of psme0: the connections read it
    wire [23:0]  psmshr0_emit;         // input of psmshr0: the connections drive it
    wire [15:0]  psml0_emit;           // output of psml0: the connections read it
    wire         mlacc0_res_wr;        // output of mlacc0: the connections read it
    wire [1:0]   psmshr0_ext_wr_req;   // input of psmshr0: the connections drive it
    wire [2:0]   mlacc0_res_idx;       // output of mlacc0: the connections read it
    wire [5:0]   psmshr0_ext_wr_idx;   // input of psmshr0: the connections drive it
    wire [31:0]  mlacc0_res_word;      // output of mlacc0: the connections read it
    wire [63:0]  psmshr0_ext_wr_data;  // input of psmshr0: the connections drive it
    wire [1:0]   psmshr0_ext_wr_err;   // output of psmshr0: the connections read it
    wire         mlacc0_res_err;       // input of mlacc0: the connections drive it
    wire         adc0_mb_wr;           // output of adc0: the connections read it
    wire [2:0]   adc0_mb_idx;          // output of adc0: the connections read it
    wire [31:0]  adc0_mb_word;         // output of adc0: the connections read it
    wire         mlacc0_trip_req;      // output of mlacc0: the connections read it
    wire         psml0_ml_trip;        // input of psml0: the connections drive it
    wire [3:0]   psml0_mb_wr_req;      // output of psml0: the connections read it
    wire [11:0]  psml0_mb_wr_idx;      // output of psml0: the connections read it
    wire [127:0] psml0_mb_wr_data;     // output of psml0: the connections read it
    wire [3:0]   psml0_mb_wr_err;      // input of psml0: the connections drive it
    wire [11:0]  psml0_mb_rd_idx;      // output of psml0: the connections read it
    wire [127:0] psml0_mb_rd_data;     // input of psml0: the connections drive it

    // Connections: tick
    wire rcc0_tick_clk;      // output of rcc0: the connections read it
    wire timer0_tick_us;     // input of timer0: the connections drive it
    wire watchdog0_tick_us;  // input of watchdog0: the connections drive it

    // Connections: adc_macro
    wire        adc0_tick_us;                       // input of adc0: the connections drive it
    wire        adc0_mac_rst_n;                     // output of adc0: the connections read it
    wire        adcm0_rst_n_in;                     // input of adcm0: the connections drive it
    wire        adc0_mac_clk_vcm;                   // output of adc0: the connections read it
    wire        adcm0_clk_vcm;                      // input of adcm0: the connections drive it
    wire        adc0_mac_start;                     // output of adc0: the connections read it
    wire        adcm0_start_conversion_in;          // input of adcm0: the connections drive it
    wire [15:0] adc0_mac_cfg1;                      // output of adc0: the connections read it
    wire [15:0] adcm0_config_1_in;                  // input of adcm0: the connections drive it
    wire [15:0] adc0_mac_cfg2;                      // output of adc0: the connections read it
    wire [15:0] adcm0_config_2_in;                  // input of adcm0: the connections drive it
    wire [15:0] adcm0_result_out;                   // output of adcm0: the connections read it
    wire [15:0] adc0_mac_result;                    // input of adc0: the connections drive it
    wire        adcm0_conversion_finished_osr_out;  // output of adcm0: the connections read it
    wire        adc0_mac_done;                      // input of adc0: the connections drive it
    wire        adcm0_conversion_finished_out;      // output of adcm0: the connections read it
    wire        adc0_mac_sample_done;               // input of adc0: the connections drive it

    // Connections: machine_timer
    wire       sio0_timer_irq_c0;   // output of sio0: the connections read it
    wire       core0_timer_irq;     // input of core0: the connections drive it
    wire       sio0_timer_irq_c1;   // output of sio0: the connections read it
    wire       core1_timer_irq;     // input of core1: the connections drive it
    wire       sio0_dbg_halt_c0;    // input of sio0: the connections drive it
    wire       sio0_dbg_halt_c1;    // input of sio0: the connections drive it
    wire [1:0] timer0_dbg_halt;     // input of timer0: the connections drive it
    wire [1:0] watchdog0_dbg_halt;  // input of watchdog0: the connections drive it

    // Connections: debug
    wire [31:0] dm0_sbus_addr;                     // output of dm0: the connections read it
    wire [31:0] sba0_sbus_addr;                    // input of sba0: the connections drive it
    wire        dm0_sbus_write;                    // output of dm0: the connections read it
    wire        sba0_sbus_write;                   // input of sba0: the connections drive it
    wire [1:0]  dm0_sbus_size;                     // output of dm0: the connections read it
    wire [1:0]  sba0_sbus_size;                    // input of sba0: the connections drive it
    wire        dm0_sbus_vld;                      // output of dm0: the connections read it
    wire        sba0_sbus_vld;                     // input of sba0: the connections drive it
    wire [31:0] dm0_sbus_wdata;                    // output of dm0: the connections read it
    wire [31:0] sba0_sbus_wdata;                   // input of sba0: the connections drive it
    wire        sba0_sbus_rdy;                     // output of sba0: the connections read it
    wire        dm0_sbus_rdy;                      // input of dm0: the connections drive it
    wire        sba0_sbus_err;                     // output of sba0: the connections read it
    wire        dm0_sbus_err;                      // input of dm0: the connections drive it
    wire [31:0] sba0_sbus_rdata;                   // output of sba0: the connections read it
    wire [31:0] dm0_sbus_rdata;                    // input of dm0: the connections drive it
    wire        dtm0_dmi_psel;                     // output of dtm0: the connections read it
    wire        dm0_dmi_psel;                      // input of dm0: the connections drive it
    wire        dtm0_dmi_penable;                  // output of dtm0: the connections read it
    wire        dm0_dmi_penable;                   // input of dm0: the connections drive it
    wire        dtm0_dmi_pwrite;                   // output of dtm0: the connections read it
    wire        dm0_dmi_pwrite;                    // input of dm0: the connections drive it
    wire [8:0]  dtm0_dmi_paddr;                    // output of dtm0: the connections read it
    wire [8:0]  dm0_dmi_paddr;                     // input of dm0: the connections drive it
    wire [31:0] dtm0_dmi_pwdata;                   // output of dtm0: the connections read it
    wire [31:0] dm0_dmi_pwdata;                    // input of dm0: the connections drive it
    wire [31:0] dm0_dmi_prdata;                    // output of dm0: the connections read it
    wire [31:0] dtm0_dmi_prdata;                   // input of dtm0: the connections drive it
    wire        dm0_dmi_pready;                    // output of dm0: the connections read it
    wire        dtm0_dmi_pready;                   // input of dtm0: the connections drive it
    wire        dm0_dmi_pslverr;                   // output of dm0: the connections read it
    wire        dtm0_dmi_pslverr;                  // input of dtm0: the connections drive it
    wire [1:0]  dm0_hart_req_halt;                 // output of dm0: the connections read it
    wire        core0_dbg_req_halt;                // input of core0: the connections drive it
    wire        core1_dbg_req_halt;                // input of core1: the connections drive it
    wire [1:0]  dm0_hart_req_halt_on_reset;        // output of dm0: the connections read it
    wire        core0_dbg_req_halt_on_reset;       // input of core0: the connections drive it
    wire        core1_dbg_req_halt_on_reset;       // input of core1: the connections drive it
    wire [1:0]  dm0_hart_req_resume;               // output of dm0: the connections read it
    wire        core0_dbg_req_resume;              // input of core0: the connections drive it
    wire        core1_dbg_req_resume;              // input of core1: the connections drive it
    wire [63:0] dm0_hart_data0_rdata;              // output of dm0: the connections read it
    wire [31:0] core0_dbg_data0_rdata;             // input of core0: the connections drive it
    wire [31:0] core1_dbg_data0_rdata;             // input of core1: the connections drive it
    wire [63:0] dm0_hart_instr_data;               // output of dm0: the connections read it
    wire [31:0] core0_dbg_instr_data;              // input of core0: the connections drive it
    wire [31:0] core1_dbg_instr_data;              // input of core1: the connections drive it
    wire [1:0]  dm0_hart_instr_data_vld;           // output of dm0: the connections read it
    wire        core0_dbg_instr_data_vld;          // input of core0: the connections drive it
    wire        core1_dbg_instr_data_vld;          // input of core1: the connections drive it
    wire [1:0]  dm0_hart_halted;                   // input of dm0: the connections drive it
    wire        core0_dbg_running;                 // output of core0: the connections read it
    wire [1:0]  dm0_hart_running;                  // input of dm0: the connections drive it
    wire        core1_dbg_running;                 // output of core1: the connections read it
    wire [31:0] core0_dbg_data0_wdata;             // output of core0: the connections read it
    wire [63:0] dm0_hart_data0_wdata;              // input of dm0: the connections drive it
    wire [31:0] core1_dbg_data0_wdata;             // output of core1: the connections read it
    wire        core0_dbg_data0_wen;               // output of core0: the connections read it
    wire [1:0]  dm0_hart_data0_wen;                // input of dm0: the connections drive it
    wire        core1_dbg_data0_wen;               // output of core1: the connections read it
    wire        core0_dbg_instr_data_rdy;          // output of core0: the connections read it
    wire [1:0]  dm0_hart_instr_data_rdy;           // input of dm0: the connections drive it
    wire        core1_dbg_instr_data_rdy;          // output of core1: the connections read it
    wire        core0_dbg_instr_caught_exception;  // output of core0: the connections read it
    wire [1:0]  dm0_hart_instr_caught_exception;   // input of dm0: the connections drive it
    wire        core1_dbg_instr_caught_exception;  // output of core1: the connections read it
    wire        core0_dbg_instr_caught_ebreak;     // output of core0: the connections read it
    wire [1:0]  dm0_hart_instr_caught_ebreak;      // input of dm0: the connections drive it
    wire        core1_dbg_instr_caught_ebreak;     // output of core1: the connections read it

    // Reset clock controller rcc0: sources, waits and done signals
    wire       osc0_clk_out;           // output of osc0: the reset: section reads it
    wire       rcc0_rosc;              // input of rcc0: the reset: section drives it
    wire       watchdog0_wdog_reset;   // output of watchdog0: the reset: section reads it
    wire       rcc0_watchdog_req;      // input of rcc0: the reset: section drives it
    wire       dm0_sys_reset_req;      // output of dm0: the reset: section reads it
    wire       rcc0_ndmreset;          // input of rcc0: the reset: section drives it
    wire [1:0] dm0_hart_reset_req;     // output of dm0: the reset: section reads it
    wire       rcc0_hart_reset_req_0;  // input of rcc0: the reset: section drives it
    wire       rcc0_hart_reset_req_1;  // input of rcc0: the reset: section drives it
    wire       dtm0_dmihardreset_req;  // output of dtm0: the reset: section reads it
    wire       rcc0_dmihardreset_req;  // input of rcc0: the reset: section drives it
    wire       rcc0_done_system;       // output of rcc0: the reset: section reads it
    wire       dm0_sys_reset_done;     // input of dm0: the reset: section drives it
    wire       rcc0_done_core0;        // output of rcc0: the reset: section reads it
    wire [1:0] dm0_hart_reset_done;    // input of dm0: the reset: section drives it
    wire       rcc0_done_core1;        // output of rcc0: the reset: section reads it

    // selectors: dreq
    wire        uart0_uart_tx_dreq;  // output of uart0: the selectors: section reads it
    wire [24:0] dma0_dreq;           // input of dma0: the selectors: section drives it
    wire        uart0_uart_rx_dreq;  // output of uart0: the selectors: section reads it
    wire        spi0_spi_dreq_tx;    // output of spi0: the selectors: section reads it
    wire        spi0_spi_dreq;       // output of spi0: the selectors: section reads it
    wire        mlacc0_in_dreq;      // output of mlacc0: the selectors: section reads it
    wire        uart1_uart_tx_dreq;  // output of uart1: the selectors: section reads it
    wire        uart1_uart_rx_dreq;  // output of uart1: the selectors: section reads it
    wire        spi1_spi_dreq_tx;    // output of spi1: the selectors: section reads it
    wire        spi1_spi_dreq;       // output of spi1: the selectors: section reads it
    wire        i2c0_i2c_tx_dreq;    // output of i2c0: the selectors: section reads it
    wire        adc0_adc_dreq;       // output of adc0: the selectors: section reads it
    wire [3:0]  psme0_dreq;          // output of psme0: the selectors: section reads it
    wire [7:0]  psml0_dreq;          // output of psml0: the selectors: section reads it
    wire        i2c0_i2c_rx_dreq;    // output of i2c0: the selectors: section reads it

    // selectors: event
    wire [93:0] adc0_trig;           // input of adc0: the selectors: section drives it
    wire        adc0_adc_ready_evt;  // output of adc0: the selectors: section reads it
    wire [1:0]  psml0_tripped;       // output of psml0: the selectors: section reads it
    wire [3:0]  psml0_adc_trig;      // output of psml0: the selectors: section reads it
    wire [1:0]  rcc0_lost_evt;       // output of rcc0: the selectors: section reads it
    wire [7:0]  dma0_dma_done_evt;   // output of dma0: the selectors: section reads it
    wire        mlacc0_done_evt;     // output of mlacc0: the selectors: section reads it
    wire        mlacc0_chg_evt;      // output of mlacc0: the selectors: section reads it
    wire [93:0] timer0_capture;      // input of timer0: the selectors: section drives it

    // selectors: psmev
    wire [3:0] psmshr0_evline;     // output of psmshr0: the selectors: section reads it
    wire [8:0] psme0_evch;         // input of psme0: the selectors: section drives it
    wire       psml0_tripped_any;  // output of psml0: the selectors: section reads it
    wire [8:0] psml0_evch;         // input of psml0: the selectors: section drives it

    // gpio0 (gpio): functions
    wire        uart0_uart_tx;      // output of uart0: the function wiring of gpio reads it
    wire [49:0] gpio0_fn_out;       // input of gpio0: the function wiring of gpio drives it
    wire [49:0] gpio0_fn_oe;        // input of gpio0: the function wiring of gpio drives it
    wire [13:0] gpio0_fn_in;        // output of gpio0: the function wiring of gpio reads it
    wire        uart0_uart_rx;      // input of uart0: the function wiring of gpio drives it
    wire        uart0_uart_cts_n;   // input of uart0: the function wiring of gpio drives it
    wire        uart0_uart_rts_n;   // output of uart0: the function wiring of gpio reads it
    wire        spi0_spi_sclk;      // output of spi0: the function wiring of gpio reads it
    wire        spi0_spi_mosi;      // output of spi0: the function wiring of gpio reads it
    wire        spi0_spi_miso;      // input of spi0: the function wiring of gpio drives it
    wire        spi0_spi_cs_n;      // output of spi0: the function wiring of gpio reads it
    wire        rcc0_clkout;        // output of rcc0: the function wiring of gpio reads it
    wire [29:0] psmx0_pad_out;      // output of psmx0: the function wiring of gpio reads it
    wire [29:0] psmx0_pad_oe;       // output of psmx0: the function wiring of gpio reads it
    wire        uart1_uart_tx;      // output of uart1: the function wiring of gpio reads it
    wire        uart1_uart_rx;      // input of uart1: the function wiring of gpio drives it
    wire        uart1_uart_cts_n;   // input of uart1: the function wiring of gpio drives it
    wire        uart1_uart_rts_n;   // output of uart1: the function wiring of gpio reads it
    wire        spi1_spi_sclk;      // output of spi1: the function wiring of gpio reads it
    wire        spi1_spi_mosi;      // output of spi1: the function wiring of gpio reads it
    wire        spi1_spi_miso;      // input of spi1: the function wiring of gpio drives it
    wire        spi1_spi_cs_n;      // output of spi1: the function wiring of gpio reads it
    wire        i2c0_scl_oe;        // output of i2c0: the function wiring of gpio reads it
    wire        i2c0_scl_i;         // input of i2c0: the function wiring of gpio drives it
    wire        i2c0_sda_oe;        // output of i2c0: the function wiring of gpio reads it
    wire        i2c0_sda_i;         // input of i2c0: the function wiring of gpio drives it
    wire        dtm0_tms;           // input of dtm0: the function wiring of gpio drives it
    wire        dtm0_tdi;           // input of dtm0: the function wiring of gpio drives it
    wire        dtm0_tdo;           // output of dtm0: the function wiring of gpio reads it
    wire        xip_flash_io2_out;  // output of xip: the function wiring of gpio reads it
    wire        xip_flash_io2_oe;   // output of xip: the function wiring of gpio reads it
    wire        xip_flash_io2_in;   // input of xip: the function wiring of gpio drives it
    wire        xip_flash_io3_out;  // output of xip: the function wiring of gpio reads it
    wire        xip_flash_io3_oe;   // output of xip: the function wiring of gpio reads it
    wire        xip_flash_io3_in;   // input of xip: the function wiring of gpio drives it
    wire        xip_flash_cs_n;     // output of xip: the function wiring of gpio reads it
    wire        xip_flash_sck;      // output of xip: the function wiring of gpio reads it
    wire        xip_flash_io0_out;  // output of xip: the function wiring of gpio reads it
    wire        xip_flash_io0_oe;   // output of xip: the function wiring of gpio reads it
    wire        xip_flash_io0_in;   // input of xip: the function wiring of gpio drives it
    wire        xip_flash_io1_out;  // output of xip: the function wiring of gpio reads it
    wire        xip_flash_io1_oe;   // output of xip: the function wiring of gpio reads it
    wire        xip_flash_io1_in;   // input of xip: the function wiring of gpio drives it

    // Interrupts: irq0
    wire [2:0]  adc0_adc_irq;        // output of adc0: irq0 reads it
    wire [7:0]  dma0_dma_irq;        // output of dma0: irq0 reads it
    wire [43:0] gpio0_pad_irq;       // output of gpio0: irq0 reads it
    wire        i2c0_i2c_irq;        // output of i2c0: irq0 reads it
    wire        mlacc0_mlacc_irq;    // output of mlacc0: irq0 reads it
    wire        psme0_irq0;          // output of psme0: irq0 reads it
    wire        psme0_irq1;          // output of psme0: irq0 reads it
    wire        psml0_irq0;          // output of psml0: irq0 reads it
    wire        psml0_irq1;          // output of psml0: irq0 reads it
    wire        psmshr0_shr_irq;     // output of psmshr0: irq0 reads it
    wire [1:0]  rcc0_ready_clk;      // output of rcc0: irq0 reads it
    wire        rcc0_meas_done;      // output of rcc0: irq0 reads it
    wire        sio0_fifo_irq_c0;    // output of sio0: irq0 reads it
    wire        sio0_fifo_irq_c1;    // output of sio0: irq0 reads it
    wire        spi0_spi_irq;        // output of spi0: irq0 reads it
    wire        spi1_spi_irq;        // output of spi1: irq0 reads it
    wire [7:0]  timer0_timer_irq;    // output of timer0: irq0 reads it
    wire        uart0_uart_irq;      // output of uart0: irq0 reads it
    wire        uart1_uart_irq;      // output of uart1: irq0 reads it
    wire        watchdog0_wdog_irq;  // output of watchdog0: irq0 reads it
    wire [80:0] core0_irq;           // input of core0: irq0 drives it
    wire [80:0] core1_irq;           // input of core1: irq0 drives it

    // core0 (hazard3_cpu_2port): ports for you to wire
    wire        core0_pwrup_req;       // output of core0: nothing in the zone uses it
    wire        core0_clk_en;          // output of core0: nothing in the zone uses it
    wire        core0_unblock_out;     // output of core0: nothing in the zone uses it
    wire [2:0]  core0_i_hburst;        // output of core0: nothing in the zone uses it
    wire [3:0]  core0_i_hprot;         // output of core0: nothing in the zone uses it
    wire        core0_i_hmastlock;     // output of core0: nothing in the zone uses it
    wire [7:0]  core0_i_hmaster;       // output of core0: nothing in the zone uses it
    wire [2:0]  core0_d_hburst;        // output of core0: nothing in the zone uses it
    wire [3:0]  core0_d_hprot;         // output of core0: nothing in the zone uses it
    wire        core0_d_hmastlock;     // output of core0: nothing in the zone uses it
    wire [7:0]  core0_d_hmaster;       // output of core0: nothing in the zone uses it
    wire        core0_fence_i_vld;     // output of core0: nothing in the zone uses it
    wire        core0_fence_d_vld;     // output of core0: nothing in the zone uses it
    wire        core0_dbg_sbus_rdy;    // output of core0: nothing in the zone uses it
    wire        core0_dbg_sbus_err;    // output of core0: nothing in the zone uses it
    wire [31:0] core0_dbg_sbus_rdata;  // output of core0: nothing in the zone uses it

    // core0 (hazard3_cpu_2port): inputs at their default
    wire        core0_clk_always_on;   // input of core0: its default drives it
    wire        core0_pwrup_ack;       // input of core0: its default drives it
    wire        core0_unblock_in;      // input of core0: its default drives it
    wire        core0_fence_rdy;       // input of core0: its default drives it
    wire [31:0] core0_dbg_sbus_addr;   // input of core0: its default drives it
    wire        core0_dbg_sbus_write;  // input of core0: its default drives it
    wire [1:0]  core0_dbg_sbus_size;   // input of core0: its default drives it
    wire        core0_dbg_sbus_vld;    // input of core0: its default drives it
    wire [31:0] core0_dbg_sbus_wdata;  // input of core0: its default drives it
    wire [31:0] core0_mhartid_val;     // input of core0: its default drives it
    wire [3:0]  core0_eco_version;     // input of core0: its default drives it
    wire        core0_soft_irq;        // input of core0: its default drives it

    // core1 (hazard3_cpu_2port): ports for you to wire
    wire        core1_pwrup_req;       // output of core1: nothing in the zone uses it
    wire        core1_clk_en;          // output of core1: nothing in the zone uses it
    wire        core1_unblock_out;     // output of core1: nothing in the zone uses it
    wire [2:0]  core1_i_hburst;        // output of core1: nothing in the zone uses it
    wire [3:0]  core1_i_hprot;         // output of core1: nothing in the zone uses it
    wire        core1_i_hmastlock;     // output of core1: nothing in the zone uses it
    wire [7:0]  core1_i_hmaster;       // output of core1: nothing in the zone uses it
    wire [2:0]  core1_d_hburst;        // output of core1: nothing in the zone uses it
    wire [3:0]  core1_d_hprot;         // output of core1: nothing in the zone uses it
    wire        core1_d_hmastlock;     // output of core1: nothing in the zone uses it
    wire [7:0]  core1_d_hmaster;       // output of core1: nothing in the zone uses it
    wire        core1_fence_i_vld;     // output of core1: nothing in the zone uses it
    wire        core1_fence_d_vld;     // output of core1: nothing in the zone uses it
    wire        core1_dbg_sbus_rdy;    // output of core1: nothing in the zone uses it
    wire        core1_dbg_sbus_err;    // output of core1: nothing in the zone uses it
    wire [31:0] core1_dbg_sbus_rdata;  // output of core1: nothing in the zone uses it

    // core1 (hazard3_cpu_2port): inputs at their default
    wire        core1_clk_always_on;   // input of core1: its default drives it
    wire        core1_pwrup_ack;       // input of core1: its default drives it
    wire        core1_unblock_in;      // input of core1: its default drives it
    wire        core1_fence_rdy;       // input of core1: its default drives it
    wire [31:0] core1_dbg_sbus_addr;   // input of core1: its default drives it
    wire        core1_dbg_sbus_write;  // input of core1: its default drives it
    wire [1:0]  core1_dbg_sbus_size;   // input of core1: its default drives it
    wire        core1_dbg_sbus_vld;    // input of core1: its default drives it
    wire [31:0] core1_dbg_sbus_wdata;  // input of core1: its default drives it
    wire [31:0] core1_mhartid_val;     // input of core1: its default drives it
    wire [3:0]  core1_eco_version;     // input of core1: its default drives it
    wire        core1_soft_irq;        // input of core1: its default drives it

    // sba0 (hazard3_sbus_to_ahb): ports for you to wire
    wire [2:0] sba0_ahblm_hburst;     // output of sba0: nothing in the zone uses it
    wire [3:0] sba0_ahblm_hprot;      // output of sba0: nothing in the zone uses it
    wire       sba0_ahblm_hmastlock;  // output of sba0: nothing in the zone uses it

    // psme0 (psm_e): inputs at their default
    wire [8:0] psme0_evch_level;  // input of psme0: its default drives it

    // psml0 (psm_l): inputs at their default
    wire [8:0] psml0_evch_level;  // input of psml0: its default drives it

    // rcc0 (reset_clock_controller): ports for you to wire
    wire [1:0] rcc0_lost_now_clk;  // output of rcc0: nothing in the zone uses it
    wire       rcc0_range_clk;     // output of rcc0: nothing in the zone uses it

    // sram0 (sram_bank): ports for you to wire
    wire sram0_hexokay;  // output of sram0: nothing in the zone uses it

    // sram1 (sram_bank): ports for you to wire
    wire sram1_hexokay;  // output of sram1: nothing in the zone uses it

    // sram2 (sram_bank): ports for you to wire
    wire sram2_hexokay;  // output of sram2: nothing in the zone uses it

    // sram3 (sram_bank): ports for you to wire
    wire sram3_hexokay;  // output of sram3: nothing in the zone uses it

    // sram4 (sram_bank): ports for you to wire
    wire sram4_hexokay;  // output of sram4: nothing in the zone uses it

    // sram5 (sram_bank): ports for you to wire
    wire sram5_hexokay;  // output of sram5: nothing in the zone uses it

    // sram6 (sram_bank): ports for you to wire
    wire sram6_hexokay;  // output of sram6: nothing in the zone uses it

    // sram7 (sram_bank): ports for you to wire
    wire sram7_hexokay;  // output of sram7: nothing in the zone uses it

    // Pin sources on a GPIO, tapped from the pad bundle (not through gpio)
    assign clk_pin = pad_in[38];
    assign tck_pin = pad_in[32];

    // The connections of system.yaml, group by group
    // xip_reader
    assign xip_cfg_write = xip_ctrl0_cfg_write;            // xip_ctrl0_cfg_write
    assign xip_cfg_flush = xip_ctrl0_cfg_flush;            // xip_ctrl0_cfg_flush
    assign xip_cfg_bitbang = xip_ctrl0_cfg_bitbang;        // xip_ctrl0_cfg_bitbang
    assign xip_cfg_sample_dly = xip_ctrl0_cfg_sample_dly;  // xip_ctrl0_cfg_sample_dly
    assign xip_cfg_qspi = xip_ctrl0_cfg_qspi;              // xip_ctrl0_cfg_qspi
    assign xip_cfg_cont = xip_ctrl0_cfg_cont;              // xip_ctrl0_cfg_cont
    assign xip_cfg_dummy = xip_ctrl0_cfg_dummy;            // xip_ctrl0_cfg_dummy
    assign xip_cfg_oe = xip_ctrl0_cfg_oe;                  // xip_ctrl0_cfg_oe
    assign xip_cfg_csb = xip_ctrl0_cfg_csb;                // xip_ctrl0_cfg_csb
    assign xip_cfg_clk = xip_ctrl0_cfg_clk;                // xip_ctrl0_cfg_clk
    assign xip_cfg_do = xip_ctrl0_cfg_do;                  // xip_ctrl0_cfg_do
    assign xip_ctrl0_pins_in = xip_pins_in;                // xip_pins_in
    assign xip_ctrl0_dead = xip_dead;                      // xip_dead
    assign xip_ctrl0_fill_busy = xip_fill_busy;            // xip_fill_busy

    // padx
    assign psmx0_psml_ch_out = psml0_ch_out;    // psml0_ch_out
    assign psmx0_psml_ch_oe = psml0_ch_oe;      // psml0_ch_oe
    assign psml0_trip0_in = psmx0_trip_out[0];  // psmx0_trip_out
    assign psml0_trip1_in = psmx0_trip_out[1];  // psmx0_trip_out
    assign psmx0_psme_pin_out = psme0_pin_out;  // psme0_pin_out
    assign psmx0_psme_pin_oe = psme0_pin_oe;    // psme0_pin_oe
    assign psme0_pin_in = psmx0_psme_pin_in;    // psmx0_psme_pin_in
    assign psmx0_pad_sync = gpio0_pad_sync;     // gpio0_pad_sync

    // psm
    assign psme0_dbg_halt[0] = core0_dbg_halted;         // core0_dbg_halted: psme0 pauses while core0 is halted (DBG_HALT.PAUSE bit 0, default off)
    assign psme0_dbg_halt[1] = core1_dbg_halted;         // core1_dbg_halted
    assign psml0_dbg_halt[0] = core0_dbg_halted;         // core0_dbg_halted: psml0 inhibits while core0 is halted (DBG_HALT.DBG_INHIBIT bit 0, default on)
    assign psml0_dbg_halt[1] = core1_dbg_halted;         // core1_dbg_halted
    assign psml0_clk_lost = rcc0_lost_clk[0];            // rcc0_lost_clk: the pin clock (clk_pin) lost: an inhibit source of PSM-L (INHIBIT_CFG.CLK_LOST_EN, default on), forcing the channels without clk (BUG-0267); INTERIM: lost_clk is the CLK_CLK_LOST register, on clk, so a dead pin clock never raises it; becomes rcc's live verdict once hw-proj has it (handoff rcc-live-lost-verdict)
    assign psmshr0_wr_req[1:0] = psme0_mb_wr_req;        // psme0_mb_wr_req
    assign psmshr0_wr_idx[5:0] = psme0_mb_wr_idx;        // psme0_mb_wr_idx
    assign psmshr0_wr_data[63:0] = psme0_mb_wr_data;     // psme0_mb_wr_data
    assign psme0_mb_wr_err = psmshr0_wr_err[1:0];        // psmshr0_wr_err
    assign psmshr0_rd_idx[5:0] = psme0_mb_rd_idx;        // psme0_mb_rd_idx
    assign psme0_mb_rd_data = psmshr0_rd_data[63:0];     // psmshr0_rd_data
    assign mlacc0_mb_written = psmshr0_written[7:4];     // psmshr0_written: boxes 4-7 written: mlacc0's box requests (adr psm-mailbox-v2)
    assign mlacc0_mb_words = psmshr0_words[255:128];     // psmshr0_words: boxes 4-7 only (128 wires): mlacc0's mailbox inputs 0-3 with IN_CFG.SRC 1 (adr psm-mailbox-v2)
    assign psmshr0_emit[7:0] = psme0_emit;               // psme0_emit: EVSRC sources 15:8 (adr psm-mailbox-v2): a PSM wakes another PSM without a box
    assign psmshr0_emit[23:8] = psml0_emit;              // psml0_emit: EVSRC sources 23:8: psml0 EMIT 0-15 (SM n at 4n+3:4n)
    assign psmshr0_ext_wr_req[0] = mlacc0_res_wr;        // mlacc0_res_wr: mlacc0 writes its result (RES_CFG.WORD, or box k for a request of box 4+k with RES_CFG.PAIR) as writer code 8; EVSRC wakes the PSMs (adr psm-mailbox-v2)
    assign psmshr0_ext_wr_idx[2:0] = mlacc0_res_idx;     // mlacc0_res_idx
    assign psmshr0_ext_wr_data[31:0] = mlacc0_res_word;  // mlacc0_res_word
    assign mlacc0_res_err = psmshr0_ext_wr_err[0];       // psmshr0_ext_wr_err
    assign psmshr0_ext_wr_req[1] = adc0_mb_wr;           // adc0_mb_wr: adc0 writes its latest result as writer code 9 (MBOX, owner 2026-12-03)
    assign psmshr0_ext_wr_idx[5:3] = adc0_mb_idx;        // adc0_mb_idx
    assign psmshr0_ext_wr_data[63:32] = adc0_mb_word;    // adc0_mb_word
    assign psml0_ml_trip = mlacc0_trip_req;              // mlacc0_trip_req: mlacc0's trip request: a block-wide PSM-L trip cause with INHIBIT_CFG.ML_EN (owner 2026-12-03)
    assign psmshr0_wr_req[5:2] = psml0_mb_wr_req;        // psml0_mb_wr_req: psml0 SM0-3 are the mailbox ports 2-5 (writer codes 2-5)
    assign psmshr0_wr_idx[17:6] = psml0_mb_wr_idx;       // psml0_mb_wr_idx
    assign psmshr0_wr_data[191:64] = psml0_mb_wr_data;   // psml0_mb_wr_data
    assign psml0_mb_wr_err = psmshr0_wr_err[5:2];        // psmshr0_wr_err
    assign psmshr0_rd_idx[17:6] = psml0_mb_rd_idx;       // psml0_mb_rd_idx
    assign psml0_mb_rd_data = psmshr0_rd_data[191:64];   // psmshr0_rd_data

    // tick
    assign timer0_tick_us = rcc0_tick_clk;     // rcc0_tick_clk
    assign watchdog0_tick_us = rcc0_tick_clk;  // rcc0_tick_clk

    // adc_macro
    assign adc0_tick_us = rcc0_tick_clk;                          // rcc0_tick_clk
    assign adcm0_rst_n_in = adc0_mac_rst_n;                       // adc0_mac_rst_n
    assign adcm0_clk_vcm = adc0_mac_clk_vcm;                      // adc0_mac_clk_vcm
    assign adcm0_start_conversion_in = adc0_mac_start;            // adc0_mac_start
    assign adcm0_config_1_in = adc0_mac_cfg1;                     // adc0_mac_cfg1
    assign adcm0_config_2_in = adc0_mac_cfg2;                     // adc0_mac_cfg2
    assign adc0_mac_result = adcm0_result_out;                    // adcm0_result_out
    assign adc0_mac_done = adcm0_conversion_finished_osr_out;     // adcm0_conversion_finished_osr_out
    assign adc0_mac_sample_done = adcm0_conversion_finished_out;  // adcm0_conversion_finished_out

    // machine_timer
    assign core0_timer_irq = sio0_timer_irq_c0;       // sio0_timer_irq_c0: core0 machine timer interrupt (mtip); also external line 12, MTIMECMP_C0
    assign core1_timer_irq = sio0_timer_irq_c1;       // sio0_timer_irq_c1: core1 machine timer interrupt (mtip); also external line 13, MTIMECMP_C1
    assign sio0_dbg_halt_c0 = core0_dbg_halted;       // core0_dbg_halted: mtime pauses while core0 is halted in debug (MTIMECTRL.DBGPAUSE of port c0)
    assign sio0_dbg_halt_c1 = core1_dbg_halted;       // core1_dbg_halted: mtime pauses while core1 is halted in debug (MTIMECTRL.DBGPAUSE of port c1)
    assign timer0_dbg_halt[0] = core0_dbg_halted;     // core0_dbg_halted: timer0 time holds while core0 is halted (DBGPAUSE.DBG0, spec req-timer-4)
    assign timer0_dbg_halt[1] = core1_dbg_halted;     // core1_dbg_halted: timer0 time holds while core1 is halted (DBGPAUSE.DBG1)
    assign watchdog0_dbg_halt[0] = core0_dbg_halted;  // core0_dbg_halted: watchdog0 counter holds while core0 is halted (CTRL.PAUSE_DBG bit 0, spec req-wdt-7)
    assign watchdog0_dbg_halt[1] = core1_dbg_halted;  // core1_dbg_halted: watchdog0 counter holds while core1 is halted (CTRL.PAUSE_DBG bit 1)

    // debug
    assign sba0_sbus_addr = dm0_sbus_addr;                                         // dm0_sbus_addr
    assign sba0_sbus_write = dm0_sbus_write;                                       // dm0_sbus_write
    assign sba0_sbus_size = dm0_sbus_size;                                         // dm0_sbus_size
    assign sba0_sbus_vld = dm0_sbus_vld;                                           // dm0_sbus_vld
    assign sba0_sbus_wdata = dm0_sbus_wdata;                                       // dm0_sbus_wdata
    assign dm0_sbus_rdy = sba0_sbus_rdy;                                           // sba0_sbus_rdy
    assign dm0_sbus_err = sba0_sbus_err;                                           // sba0_sbus_err
    assign dm0_sbus_rdata = sba0_sbus_rdata;                                       // sba0_sbus_rdata
    assign dm0_dmi_psel = dtm0_dmi_psel;                                           // dtm0_dmi_psel
    assign dm0_dmi_penable = dtm0_dmi_penable;                                     // dtm0_dmi_penable
    assign dm0_dmi_pwrite = dtm0_dmi_pwrite;                                       // dtm0_dmi_pwrite
    assign dm0_dmi_paddr = dtm0_dmi_paddr;                                         // dtm0_dmi_paddr
    assign dm0_dmi_pwdata = dtm0_dmi_pwdata;                                       // dtm0_dmi_pwdata
    assign dtm0_dmi_prdata = dm0_dmi_prdata;                                       // dm0_dmi_prdata
    assign dtm0_dmi_pready = dm0_dmi_pready;                                       // dm0_dmi_pready
    assign dtm0_dmi_pslverr = dm0_dmi_pslverr;                                     // dm0_dmi_pslverr
    assign core0_dbg_req_halt = dm0_hart_req_halt[0];                              // dm0_hart_req_halt
    assign core1_dbg_req_halt = dm0_hart_req_halt[1];                              // dm0_hart_req_halt
    assign core0_dbg_req_halt_on_reset = dm0_hart_req_halt_on_reset[0];            // dm0_hart_req_halt_on_reset
    assign core1_dbg_req_halt_on_reset = dm0_hart_req_halt_on_reset[1];            // dm0_hart_req_halt_on_reset
    assign core0_dbg_req_resume = dm0_hart_req_resume[0];                          // dm0_hart_req_resume
    assign core1_dbg_req_resume = dm0_hart_req_resume[1];                          // dm0_hart_req_resume
    assign core0_dbg_data0_rdata = dm0_hart_data0_rdata[31:0];                     // dm0_hart_data0_rdata
    assign core1_dbg_data0_rdata = dm0_hart_data0_rdata[63:32];                    // dm0_hart_data0_rdata
    assign core0_dbg_instr_data = dm0_hart_instr_data[31:0];                       // dm0_hart_instr_data
    assign core1_dbg_instr_data = dm0_hart_instr_data[63:32];                      // dm0_hart_instr_data
    assign core0_dbg_instr_data_vld = dm0_hart_instr_data_vld[0];                  // dm0_hart_instr_data_vld
    assign core1_dbg_instr_data_vld = dm0_hart_instr_data_vld[1];                  // dm0_hart_instr_data_vld
    assign dm0_hart_halted[0] = core0_dbg_halted;                                  // core0_dbg_halted
    assign dm0_hart_halted[1] = core1_dbg_halted;                                  // core1_dbg_halted
    assign dm0_hart_running[0] = core0_dbg_running;                                // core0_dbg_running
    assign dm0_hart_running[1] = core1_dbg_running;                                // core1_dbg_running
    assign dm0_hart_data0_wdata[31:0] = core0_dbg_data0_wdata;                     // core0_dbg_data0_wdata
    assign dm0_hart_data0_wdata[63:32] = core1_dbg_data0_wdata;                    // core1_dbg_data0_wdata
    assign dm0_hart_data0_wen[0] = core0_dbg_data0_wen;                            // core0_dbg_data0_wen
    assign dm0_hart_data0_wen[1] = core1_dbg_data0_wen;                            // core1_dbg_data0_wen
    assign dm0_hart_instr_data_rdy[0] = core0_dbg_instr_data_rdy;                  // core0_dbg_instr_data_rdy
    assign dm0_hart_instr_data_rdy[1] = core1_dbg_instr_data_rdy;                  // core1_dbg_instr_data_rdy
    assign dm0_hart_instr_caught_exception[0] = core0_dbg_instr_caught_exception;  // core0_dbg_instr_caught_exception
    assign dm0_hart_instr_caught_exception[1] = core1_dbg_instr_caught_exception;  // core1_dbg_instr_caught_exception
    assign dm0_hart_instr_caught_ebreak[0] = core0_dbg_instr_caught_ebreak;        // core0_dbg_instr_caught_ebreak
    assign dm0_hart_instr_caught_ebreak[1] = core1_dbg_instr_caught_ebreak;        // core1_dbg_instr_caught_ebreak

    // Reset clock controller rcc0: sources, waits and done signals
    assign rcc0_rosc = osc0_clk_out;                       // rosc
    assign rcc0_watchdog_req = watchdog0_wdog_reset;       // watchdog_req
    assign rcc0_ndmreset = dm0_sys_reset_req;              // ndmreset
    assign rcc0_hart_reset_req_0 = dm0_hart_reset_req[0];  // hart_reset_req_0
    assign rcc0_hart_reset_req_1 = dm0_hart_reset_req[1];  // hart_reset_req_1
    assign rcc0_dmihardreset_req = dtm0_dmihardreset_req;  // dmihardreset_req
    assign dm0_sys_reset_done = rcc0_done_system;          // done_system
    assign dm0_hart_reset_done[0] = rcc0_done_core0;       // done_core0
    assign dm0_hart_reset_done[1] = rcc0_done_core1;       // done_core1

    // selectors: dreq
    assign dma0_dreq[1] = uart0_uart_tx_dreq;  // UART0_TX
    assign dma0_dreq[2] = uart0_uart_rx_dreq;  // UART0_RX
    assign dma0_dreq[3] = spi0_spi_dreq_tx;    // SPI0_TX
    assign dma0_dreq[4] = spi0_spi_dreq;       // SPI0_RX
    assign dma0_dreq[5] = mlacc0_in_dreq;      // MLACC0_IN
    assign dma0_dreq[6] = uart1_uart_tx_dreq;  // UART1_TX
    assign dma0_dreq[7] = uart1_uart_rx_dreq;  // UART1_RX
    assign dma0_dreq[8] = spi1_spi_dreq_tx;    // SPI1_TX
    assign dma0_dreq[9] = spi1_spi_dreq;       // SPI1_RX
    assign dma0_dreq[10] = i2c0_i2c_tx_dreq;   // I2C0_TX
    assign dma0_dreq[11] = adc0_adc_dreq;      // ADC0
    assign dma0_dreq[12] = psme0_dreq[0];      // PSME0_SM0_TX
    assign dma0_dreq[13] = psme0_dreq[1];      // PSME0_SM0_RX
    assign dma0_dreq[14] = psme0_dreq[2];      // PSME0_SM1_TX
    assign dma0_dreq[15] = psme0_dreq[3];      // PSME0_SM1_RX
    assign dma0_dreq[16] = psml0_dreq[0];      // PSML0_SM0_TX
    assign dma0_dreq[17] = psml0_dreq[1];      // PSML0_SM0_RX
    assign dma0_dreq[18] = psml0_dreq[2];      // PSML0_SM1_TX
    assign dma0_dreq[19] = psml0_dreq[3];      // PSML0_SM1_RX
    assign dma0_dreq[20] = psml0_dreq[4];      // PSML0_SM2_TX
    assign dma0_dreq[21] = psml0_dreq[5];      // PSML0_SM2_RX
    assign dma0_dreq[22] = psml0_dreq[6];      // PSML0_SM3_TX
    assign dma0_dreq[23] = psml0_dreq[7];      // PSML0_SM3_RX
    assign dma0_dreq[24] = i2c0_i2c_rx_dreq;   // I2C0_RX
    assign dma0_dreq[0] = 1'h0;                // bits not selected (0 selects nothing)

    // selectors: event
    assign adc0_trig[1] = gpio0_pad_sync[0];           // PAD0
    assign adc0_trig[2] = gpio0_pad_sync[1];           // PAD1
    assign adc0_trig[3] = gpio0_pad_sync[2];           // PAD2
    assign adc0_trig[4] = gpio0_pad_sync[3];           // PAD3
    assign adc0_trig[5] = gpio0_pad_sync[4];           // PAD4
    assign adc0_trig[6] = gpio0_pad_sync[5];           // PAD5
    assign adc0_trig[7] = gpio0_pad_sync[6];           // PAD6
    assign adc0_trig[8] = gpio0_pad_sync[7];           // PAD7
    assign adc0_trig[9] = gpio0_pad_sync[8];           // PAD8
    assign adc0_trig[10] = gpio0_pad_sync[9];          // PAD9
    assign adc0_trig[11] = gpio0_pad_sync[10];         // PAD10
    assign adc0_trig[12] = gpio0_pad_sync[11];         // PAD11
    assign adc0_trig[13] = gpio0_pad_sync[12];         // PAD12
    assign adc0_trig[14] = gpio0_pad_sync[13];         // PAD13
    assign adc0_trig[15] = gpio0_pad_sync[14];         // PAD14
    assign adc0_trig[16] = gpio0_pad_sync[15];         // PAD15
    assign adc0_trig[17] = gpio0_pad_sync[16];         // PAD16
    assign adc0_trig[18] = gpio0_pad_sync[17];         // PAD17
    assign adc0_trig[19] = gpio0_pad_sync[18];         // PAD18
    assign adc0_trig[20] = gpio0_pad_sync[19];         // PAD19
    assign adc0_trig[21] = gpio0_pad_sync[20];         // PAD20
    assign adc0_trig[22] = gpio0_pad_sync[21];         // PAD21
    assign adc0_trig[23] = gpio0_pad_sync[22];         // PAD22
    assign adc0_trig[24] = gpio0_pad_sync[23];         // PAD23
    assign adc0_trig[25] = gpio0_pad_sync[24];         // PAD24
    assign adc0_trig[26] = gpio0_pad_sync[25];         // PAD25
    assign adc0_trig[27] = gpio0_pad_sync[26];         // PAD26
    assign adc0_trig[28] = gpio0_pad_sync[27];         // PAD27
    assign adc0_trig[29] = gpio0_pad_sync[28];         // PAD28
    assign adc0_trig[30] = gpio0_pad_sync[29];         // PAD29
    assign adc0_trig[31] = gpio0_pad_sync[30];         // PAD30
    assign adc0_trig[32] = gpio0_pad_sync[31];         // PAD31
    assign adc0_trig[44] = gpio0_pad_sync[43];         // PAD43
    assign adc0_trig[49] = adc0_adc_ready_evt;         // ADC0_READY
    assign adc0_trig[50] = psme0_emit[0];              // PSME0_EMIT0
    assign adc0_trig[51] = psme0_emit[1];              // PSME0_EMIT1
    assign adc0_trig[52] = psme0_emit[2];              // PSME0_EMIT2
    assign adc0_trig[53] = psme0_emit[3];              // PSME0_EMIT3
    assign adc0_trig[54] = psme0_emit[4];              // PSME0_EMIT4
    assign adc0_trig[55] = psme0_emit[5];              // PSME0_EMIT5
    assign adc0_trig[56] = psme0_emit[6];              // PSME0_EMIT6
    assign adc0_trig[57] = psme0_emit[7];              // PSME0_EMIT7
    assign adc0_trig[58] = psml0_emit[0];              // PSML0_EMIT0
    assign adc0_trig[59] = psml0_emit[1];              // PSML0_EMIT1
    assign adc0_trig[60] = psml0_emit[2];              // PSML0_EMIT2
    assign adc0_trig[61] = psml0_emit[3];              // PSML0_EMIT3
    assign adc0_trig[62] = psml0_emit[4];              // PSML0_EMIT4
    assign adc0_trig[63] = psml0_emit[5];              // PSML0_EMIT5
    assign adc0_trig[64] = psml0_emit[6];              // PSML0_EMIT6
    assign adc0_trig[65] = psml0_emit[7];              // PSML0_EMIT7
    assign adc0_trig[66] = psml0_emit[8];              // PSML0_EMIT8
    assign adc0_trig[67] = psml0_emit[9];              // PSML0_EMIT9
    assign adc0_trig[68] = psml0_emit[10];             // PSML0_EMIT10
    assign adc0_trig[69] = psml0_emit[11];             // PSML0_EMIT11
    assign adc0_trig[70] = psml0_emit[12];             // PSML0_EMIT12
    assign adc0_trig[71] = psml0_emit[13];             // PSML0_EMIT13
    assign adc0_trig[72] = psml0_emit[14];             // PSML0_EMIT14
    assign adc0_trig[73] = psml0_emit[15];             // PSML0_EMIT15
    assign adc0_trig[74] = psml0_tripped[0];           // PSML0_TRIPPED0
    assign adc0_trig[75] = psml0_tripped[1];           // PSML0_TRIPPED1
    assign adc0_trig[78] = psml0_adc_trig[0];          // PSML0_ADC_TRIG0
    assign adc0_trig[79] = psml0_adc_trig[1];          // PSML0_ADC_TRIG1
    assign adc0_trig[80] = psml0_adc_trig[2];          // PSML0_ADC_TRIG2
    assign adc0_trig[81] = psml0_adc_trig[3];          // PSML0_ADC_TRIG3
    assign adc0_trig[82] = rcc0_lost_evt[0];           // CLK_LOST_PIN
    assign adc0_trig[83] = dma0_dma_done_evt[0];       // DMA0_DONE0
    assign adc0_trig[84] = dma0_dma_done_evt[1];       // DMA0_DONE1
    assign adc0_trig[85] = dma0_dma_done_evt[2];       // DMA0_DONE2
    assign adc0_trig[86] = dma0_dma_done_evt[3];       // DMA0_DONE3
    assign adc0_trig[87] = dma0_dma_done_evt[4];       // DMA0_DONE4
    assign adc0_trig[88] = dma0_dma_done_evt[5];       // DMA0_DONE5
    assign adc0_trig[89] = dma0_dma_done_evt[6];       // DMA0_DONE6
    assign adc0_trig[90] = dma0_dma_done_evt[7];       // DMA0_DONE7
    assign adc0_trig[91] = rcc0_lost_evt[1];           // CLK_LOST_ROSC
    assign adc0_trig[92] = mlacc0_done_evt;            // MLACC0_DONE
    assign adc0_trig[93] = mlacc0_chg_evt;             // MLACC0_CHG
    assign adc0_trig[0] = 1'h0;                        // bits not selected (0 selects nothing)
    assign adc0_trig[43:33] = 11'h0;                   // bits not selected (0 selects nothing)
    assign adc0_trig[48:45] = 4'h0;                    // bits not selected (0 selects nothing)
    assign adc0_trig[77:76] = 2'h0;                    // bits not selected (0 selects nothing)
    assign timer0_capture[1] = gpio0_pad_sync[0];      // PAD0
    assign timer0_capture[2] = gpio0_pad_sync[1];      // PAD1
    assign timer0_capture[3] = gpio0_pad_sync[2];      // PAD2
    assign timer0_capture[4] = gpio0_pad_sync[3];      // PAD3
    assign timer0_capture[5] = gpio0_pad_sync[4];      // PAD4
    assign timer0_capture[6] = gpio0_pad_sync[5];      // PAD5
    assign timer0_capture[7] = gpio0_pad_sync[6];      // PAD6
    assign timer0_capture[8] = gpio0_pad_sync[7];      // PAD7
    assign timer0_capture[9] = gpio0_pad_sync[8];      // PAD8
    assign timer0_capture[10] = gpio0_pad_sync[9];     // PAD9
    assign timer0_capture[11] = gpio0_pad_sync[10];    // PAD10
    assign timer0_capture[12] = gpio0_pad_sync[11];    // PAD11
    assign timer0_capture[13] = gpio0_pad_sync[12];    // PAD12
    assign timer0_capture[14] = gpio0_pad_sync[13];    // PAD13
    assign timer0_capture[15] = gpio0_pad_sync[14];    // PAD14
    assign timer0_capture[16] = gpio0_pad_sync[15];    // PAD15
    assign timer0_capture[17] = gpio0_pad_sync[16];    // PAD16
    assign timer0_capture[18] = gpio0_pad_sync[17];    // PAD17
    assign timer0_capture[19] = gpio0_pad_sync[18];    // PAD18
    assign timer0_capture[20] = gpio0_pad_sync[19];    // PAD19
    assign timer0_capture[21] = gpio0_pad_sync[20];    // PAD20
    assign timer0_capture[22] = gpio0_pad_sync[21];    // PAD21
    assign timer0_capture[23] = gpio0_pad_sync[22];    // PAD22
    assign timer0_capture[24] = gpio0_pad_sync[23];    // PAD23
    assign timer0_capture[25] = gpio0_pad_sync[24];    // PAD24
    assign timer0_capture[26] = gpio0_pad_sync[25];    // PAD25
    assign timer0_capture[27] = gpio0_pad_sync[26];    // PAD26
    assign timer0_capture[28] = gpio0_pad_sync[27];    // PAD27
    assign timer0_capture[29] = gpio0_pad_sync[28];    // PAD28
    assign timer0_capture[30] = gpio0_pad_sync[29];    // PAD29
    assign timer0_capture[31] = gpio0_pad_sync[30];    // PAD30
    assign timer0_capture[32] = gpio0_pad_sync[31];    // PAD31
    assign timer0_capture[44] = gpio0_pad_sync[43];    // PAD43
    assign timer0_capture[49] = adc0_adc_ready_evt;    // ADC0_READY
    assign timer0_capture[50] = psme0_emit[0];         // PSME0_EMIT0
    assign timer0_capture[51] = psme0_emit[1];         // PSME0_EMIT1
    assign timer0_capture[52] = psme0_emit[2];         // PSME0_EMIT2
    assign timer0_capture[53] = psme0_emit[3];         // PSME0_EMIT3
    assign timer0_capture[54] = psme0_emit[4];         // PSME0_EMIT4
    assign timer0_capture[55] = psme0_emit[5];         // PSME0_EMIT5
    assign timer0_capture[56] = psme0_emit[6];         // PSME0_EMIT6
    assign timer0_capture[57] = psme0_emit[7];         // PSME0_EMIT7
    assign timer0_capture[58] = psml0_emit[0];         // PSML0_EMIT0
    assign timer0_capture[59] = psml0_emit[1];         // PSML0_EMIT1
    assign timer0_capture[60] = psml0_emit[2];         // PSML0_EMIT2
    assign timer0_capture[61] = psml0_emit[3];         // PSML0_EMIT3
    assign timer0_capture[62] = psml0_emit[4];         // PSML0_EMIT4
    assign timer0_capture[63] = psml0_emit[5];         // PSML0_EMIT5
    assign timer0_capture[64] = psml0_emit[6];         // PSML0_EMIT6
    assign timer0_capture[65] = psml0_emit[7];         // PSML0_EMIT7
    assign timer0_capture[66] = psml0_emit[8];         // PSML0_EMIT8
    assign timer0_capture[67] = psml0_emit[9];         // PSML0_EMIT9
    assign timer0_capture[68] = psml0_emit[10];        // PSML0_EMIT10
    assign timer0_capture[69] = psml0_emit[11];        // PSML0_EMIT11
    assign timer0_capture[70] = psml0_emit[12];        // PSML0_EMIT12
    assign timer0_capture[71] = psml0_emit[13];        // PSML0_EMIT13
    assign timer0_capture[72] = psml0_emit[14];        // PSML0_EMIT14
    assign timer0_capture[73] = psml0_emit[15];        // PSML0_EMIT15
    assign timer0_capture[74] = psml0_tripped[0];      // PSML0_TRIPPED0
    assign timer0_capture[75] = psml0_tripped[1];      // PSML0_TRIPPED1
    assign timer0_capture[78] = psml0_adc_trig[0];     // PSML0_ADC_TRIG0
    assign timer0_capture[79] = psml0_adc_trig[1];     // PSML0_ADC_TRIG1
    assign timer0_capture[80] = psml0_adc_trig[2];     // PSML0_ADC_TRIG2
    assign timer0_capture[81] = psml0_adc_trig[3];     // PSML0_ADC_TRIG3
    assign timer0_capture[82] = rcc0_lost_evt[0];      // CLK_LOST_PIN
    assign timer0_capture[83] = dma0_dma_done_evt[0];  // DMA0_DONE0
    assign timer0_capture[84] = dma0_dma_done_evt[1];  // DMA0_DONE1
    assign timer0_capture[85] = dma0_dma_done_evt[2];  // DMA0_DONE2
    assign timer0_capture[86] = dma0_dma_done_evt[3];  // DMA0_DONE3
    assign timer0_capture[87] = dma0_dma_done_evt[4];  // DMA0_DONE4
    assign timer0_capture[88] = dma0_dma_done_evt[5];  // DMA0_DONE5
    assign timer0_capture[89] = dma0_dma_done_evt[6];  // DMA0_DONE6
    assign timer0_capture[90] = dma0_dma_done_evt[7];  // DMA0_DONE7
    assign timer0_capture[91] = rcc0_lost_evt[1];      // CLK_LOST_ROSC
    assign timer0_capture[92] = mlacc0_done_evt;       // MLACC0_DONE
    assign timer0_capture[93] = mlacc0_chg_evt;        // MLACC0_CHG
    assign timer0_capture[0] = 1'h0;                   // bits not selected (0 selects nothing)
    assign timer0_capture[43:33] = 11'h0;              // bits not selected (0 selects nothing)
    assign timer0_capture[48:45] = 4'h0;               // bits not selected (0 selects nothing)
    assign timer0_capture[77:76] = 2'h0;               // bits not selected (0 selects nothing)

    // selectors: psmev
    assign psme0_evch[1] = psmshr0_evline[0];   // SHR_EV0
    assign psme0_evch[2] = psmshr0_evline[1];   // SHR_EV1
    assign psme0_evch[3] = psmshr0_evline[2];   // SHR_EV2
    assign psme0_evch[4] = psmshr0_evline[3];   // SHR_EV3
    assign psme0_evch[5] = psml0_tripped_any;   // PSML0_TRIPPED
    assign psme0_evch[7] = adc0_adc_ready_evt;  // ADC0_READY
    assign psme0_evch[8] = rcc0_lost_evt[0];    // CLK_LOST_PIN
    assign psme0_evch[0] = 1'h0;                // bits not selected (0 selects nothing)
    assign psme0_evch[6] = 1'h0;                // bits not selected (0 selects nothing)
    assign psml0_evch[1] = psmshr0_evline[0];   // SHR_EV0
    assign psml0_evch[2] = psmshr0_evline[1];   // SHR_EV1
    assign psml0_evch[3] = psmshr0_evline[2];   // SHR_EV2
    assign psml0_evch[4] = psmshr0_evline[3];   // SHR_EV3
    assign psml0_evch[5] = psml0_tripped_any;   // PSML0_TRIPPED
    assign psml0_evch[7] = adc0_adc_ready_evt;  // ADC0_READY
    assign psml0_evch[8] = rcc0_lost_evt[0];    // CLK_LOST_PIN
    assign psml0_evch[0] = 1'h0;                // bits not selected (0 selects nothing)
    assign psml0_evch[6] = 1'h0;                // bits not selected (0 selects nothing)

    // gpio0 (gpio): functions
    assign gpio0_fn_out[0] = uart0_uart_tx;       // FN_UART0_TX
    assign gpio0_fn_oe[0] = 1'h0;                 // FN_UART0_TX (fn_oe bit unused)
    assign uart0_uart_rx = gpio0_fn_in[0];        // FN_UART0_RX
    assign uart0_uart_cts_n = gpio0_fn_in[1];     // FN_UART0_CTS
    assign gpio0_fn_out[1] = uart0_uart_rts_n;    // FN_UART0_RTS
    assign gpio0_fn_oe[1] = 1'h0;                 // FN_UART0_RTS (fn_oe bit unused)
    assign gpio0_fn_out[2] = spi0_spi_sclk;       // FN_SPI0_SCLK
    assign gpio0_fn_oe[2] = 1'h0;                 // FN_SPI0_SCLK (fn_oe bit unused)
    assign gpio0_fn_out[3] = spi0_spi_mosi;       // FN_SPI0_MOSI
    assign gpio0_fn_oe[3] = 1'h0;                 // FN_SPI0_MOSI (fn_oe bit unused)
    assign spi0_spi_miso = gpio0_fn_in[2];        // FN_SPI0_MISO
    assign gpio0_fn_out[4] = spi0_spi_cs_n;       // FN_SPI0_CS_N
    assign gpio0_fn_oe[4] = 1'h0;                 // FN_SPI0_CS_N (fn_oe bit unused)
    assign gpio0_fn_out[5] = rcc0_clkout;         // FN_RCC0_CLKOUT
    assign gpio0_fn_oe[5] = 1'h0;                 // FN_RCC0_CLKOUT (fn_oe bit unused)
    assign gpio0_fn_out[35:6] = psmx0_pad_out;    // FN_PSMX0_PAD
    assign gpio0_fn_oe[35:6] = psmx0_pad_oe;      // FN_PSMX0_PAD enable
    assign gpio0_fn_out[36] = uart1_uart_tx;      // FN_UART1_TX
    assign gpio0_fn_oe[36] = 1'h0;                // FN_UART1_TX (fn_oe bit unused)
    assign uart1_uart_rx = gpio0_fn_in[3];        // FN_UART1_RX
    assign uart1_uart_cts_n = gpio0_fn_in[4];     // FN_UART1_CTS
    assign gpio0_fn_out[37] = uart1_uart_rts_n;   // FN_UART1_RTS
    assign gpio0_fn_oe[37] = 1'h0;                // FN_UART1_RTS (fn_oe bit unused)
    assign gpio0_fn_out[38] = spi1_spi_sclk;      // FN_SPI1_SCLK
    assign gpio0_fn_oe[38] = 1'h0;                // FN_SPI1_SCLK (fn_oe bit unused)
    assign gpio0_fn_out[39] = spi1_spi_mosi;      // FN_SPI1_MOSI
    assign gpio0_fn_oe[39] = 1'h0;                // FN_SPI1_MOSI (fn_oe bit unused)
    assign spi1_spi_miso = gpio0_fn_in[5];        // FN_SPI1_MISO
    assign gpio0_fn_out[40] = spi1_spi_cs_n;      // FN_SPI1_CS_N
    assign gpio0_fn_oe[40] = 1'h0;                // FN_SPI1_CS_N (fn_oe bit unused)
    assign gpio0_fn_out[41] = 1'h0;               // FN_I2C0_SCL_OUT (fn_out bit unused)
    assign gpio0_fn_oe[41] = i2c0_scl_oe;         // FN_I2C0_SCL_OUT enable
    assign i2c0_scl_i = gpio0_fn_in[6];           // FN_I2C0_SCL_IN
    assign gpio0_fn_out[42] = 1'h0;               // FN_I2C0_SDA_OUT (fn_out bit unused)
    assign gpio0_fn_oe[42] = i2c0_sda_oe;         // FN_I2C0_SDA_OUT enable
    assign i2c0_sda_i = gpio0_fn_in[7];           // FN_I2C0_SDA_IN
    assign dtm0_tms = gpio0_fn_in[8];             // FN_FIXED_DTM0_TMS
    assign dtm0_tdi = gpio0_fn_in[9];             // FN_FIXED_DTM0_TDI
    assign gpio0_fn_out[43] = dtm0_tdo;           // FN_FIXED_DTM0_TDO
    assign gpio0_fn_oe[43] = 1'h0;                // FN_FIXED_DTM0_TDO (fn_oe bit unused)
    assign gpio0_fn_out[44] = xip_flash_io2_out;  // FN_FIXED_XIP_FLASH_IO2_OUT
    assign gpio0_fn_oe[44] = xip_flash_io2_oe;    // FN_FIXED_XIP_FLASH_IO2_OUT enable
    assign xip_flash_io2_in = gpio0_fn_in[10];    // FN_FIXED_XIP_FLASH_IO2_IN
    assign gpio0_fn_out[45] = xip_flash_io3_out;  // FN_FIXED_XIP_FLASH_IO3_OUT
    assign gpio0_fn_oe[45] = xip_flash_io3_oe;    // FN_FIXED_XIP_FLASH_IO3_OUT enable
    assign xip_flash_io3_in = gpio0_fn_in[11];    // FN_FIXED_XIP_FLASH_IO3_IN
    assign gpio0_fn_out[46] = xip_flash_cs_n;     // FN_FIXED_XIP_FLASH_CS_N
    assign gpio0_fn_oe[46] = 1'h0;                // FN_FIXED_XIP_FLASH_CS_N (fn_oe bit unused)
    assign gpio0_fn_out[47] = xip_flash_sck;      // FN_FIXED_XIP_FLASH_SCK
    assign gpio0_fn_oe[47] = 1'h0;                // FN_FIXED_XIP_FLASH_SCK (fn_oe bit unused)
    assign gpio0_fn_out[48] = xip_flash_io0_out;  // FN_FIXED_XIP_FLASH_IO0_OUT
    assign gpio0_fn_oe[48] = xip_flash_io0_oe;    // FN_FIXED_XIP_FLASH_IO0_OUT enable
    assign xip_flash_io0_in = gpio0_fn_in[12];    // FN_FIXED_XIP_FLASH_IO0_IN
    assign gpio0_fn_out[49] = xip_flash_io1_out;  // FN_FIXED_XIP_FLASH_IO1_OUT
    assign gpio0_fn_oe[49] = xip_flash_io1_oe;    // FN_FIXED_XIP_FLASH_IO1_OUT enable
    assign xip_flash_io1_in = gpio0_fn_in[13];    // FN_FIXED_XIP_FLASH_IO1_IN

    // Port defaults: the inputs nothing else drives
    assign core0_clk_always_on = clk_clk;  // clock_in
    assign core0_pwrup_ack = 1'h1;  // default
    assign core0_unblock_in = 1'h0;  // default
    assign core0_fence_rdy = 1'h1;  // default
    assign core0_dbg_sbus_addr = 32'h0;  // default
    assign core0_dbg_sbus_write = 1'h0;  // default
    assign core0_dbg_sbus_size = 2'h0;  // default
    assign core0_dbg_sbus_vld = 1'h0;  // default
    assign core0_dbg_sbus_wdata = 32'h0;  // default
    assign core0_mhartid_val = 32'h0;  // hart_id
    assign core0_eco_version = 4'h0;  // default
    assign core0_soft_irq = 1'h0;  // default

    assign core1_clk_always_on = clk_clk;  // clock_in
    assign core1_pwrup_ack = 1'h1;  // default
    assign core1_unblock_in = 1'h0;  // default
    assign core1_fence_rdy = 1'h1;  // default
    assign core1_dbg_sbus_addr = 32'h0;  // default
    assign core1_dbg_sbus_write = 1'h0;  // default
    assign core1_dbg_sbus_size = 2'h0;  // default
    assign core1_dbg_sbus_vld = 1'h0;  // default
    assign core1_dbg_sbus_wdata = 32'h0;  // default
    assign core1_mhartid_val = 32'h1;  // hart_id
    assign core1_eco_version = 4'h0;  // default
    assign core1_soft_irq = 1'h0;  // default

    assign psme0_evch_level = 9'h0;  // default

    assign psml0_evch_level = 9'h0;  // default

    // Constant bits of gpio's pad_irq and pad_sync, read on purpose
    wire _unused_gpio0_pad_irq = &{1'b0, gpio0_pad_irq[32], gpio0_pad_irq[33], gpio0_pad_irq[34], gpio0_pad_irq[35], gpio0_pad_irq[36], gpio0_pad_irq[37], gpio0_pad_irq[38], gpio0_pad_irq[39], gpio0_pad_irq[40], gpio0_pad_irq[41], gpio0_pad_irq[42]};  // pads 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42: clock, source or fixed pad, no detector and no selector line
    wire _unused_gpio0_pad_sync = &{1'b0, gpio0_pad_sync[32], gpio0_pad_sync[33], gpio0_pad_sync[34], gpio0_pad_sync[35], gpio0_pad_sync[36], gpio0_pad_sync[37], gpio0_pad_sync[38], gpio0_pad_sync[39], gpio0_pad_sync[40], gpio0_pad_sync[41], gpio0_pad_sync[42]};  // pads 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42: clock, source or fixed pad, no detector and no selector line

    // Module instances
    // Clock and reset
    reset_clock_controller #(.DELAY_SYSTEM(16)) rcc0 (
        .clk(clk_clk),
        .paddr(s_rcc0_paddr),
        .psel(s_rcc0_psel),
        .penable(s_rcc0_penable),
        .pwrite(s_rcc0_pwrite),
        .pwdata(s_rcc0_pwdata),
        .pstrb(s_rcc0_pstrb),
        .prdata(s_rcc0_prdata),
        .pready(s_rcc0_pready),
        .pslverr(s_rcc0_pslverr),
        .clk_pin(clk_pin),
        .tck_pin(tck_pin),
        .rosc(rcc0_rosc),
        .strap_clk(clk_strap),
        .clk_clk(clk_clk),
        .clk_tck(clk_tck),
        .ready_clk(rcc0_ready_clk),
        .lost_clk(rcc0_lost_clk),
        .lost_now_clk(rcc0_lost_now_clk),
        .range_clk(rcc0_range_clk),
        .lost_evt(rcc0_lost_evt),
        .tick_clk(rcc0_tick_clk),
        .meas_done(rcc0_meas_done),
        .clkout(rcc0_clkout),
        .por_n(porb),
        .resetb(resetb),
        .watchdog_req(rcc0_watchdog_req),
        .ndmreset(rcc0_ndmreset),
        .hart_reset_req_0(rcc0_hart_reset_req_0),
        .hart_reset_req_1(rcc0_hart_reset_req_1),
        .dmihardreset_req(rcc0_dmihardreset_req),
        .rst_n_debug(rst_n_debug),
        .rst_n_debug_dmi(rst_n_debug_dmi),
        .rst_n_debug_tck(rst_n_debug_tck),
        .rst_n_watchdog(rst_n_watchdog),
        .rst_n_system(rst_n_system),
        .rst_n_xip(rst_n_xip),
        .rst_n_core0(rst_n_core0),
        .rst_n_core1(rst_n_core1),
        .done_system(rcc0_done_system),
        .done_core0(rcc0_done_core0),
        .done_core1(rcc0_done_core1),
        .rst_n_psme0(rst_n_psme0),
        .rst_n_psml0(rst_n_psml0),
        .rst_n_psmshr0(rst_n_psmshr0),
        .rst_n_uart0(rst_n_uart0),
        .rst_n_spi0(rst_n_spi0),
        .rst_n_timer0(rst_n_timer0),
        .rst_n_dma0(rst_n_dma0),
        .rst_n_adc0(rst_n_adc0),
        .rst_n_mlacc0(rst_n_mlacc0),
        .rst_n_uart1(rst_n_uart1),
        .rst_n_spi1(rst_n_spi1),
        .rst_n_i2c0(rst_n_i2c0),
        .fence_req_core0(fence_req_core0),
        .fence_ack_core0(fence_ack_core0),
        .rst_n_core0_fence(rst_n_core0_fence),
        .fence_req_core1(fence_req_core1),
        .fence_ack_core1(fence_ack_core1),
        .rst_n_core1_fence(rst_n_core1_fence),
        .fence_req_dma0(fence_req_dma0),
        .fence_ack_dma0(fence_ack_dma0),
        .rst_n_dma0_fence(rst_n_dma0_fence),
        .fence_req_mlacc0(fence_req_mlacc0),
        .fence_ack_mlacc0(fence_ack_mlacc0),
        .rst_n_mlacc0_fence(rst_n_mlacc0_fence)
    );

    // Cores
    hazard3_cpu_2port #(
        .BREAKPOINT_TRIGGERS(4),
        .CSR_COUNTER(1),
        .DEBUG_SUPPORT(1),
        .EXTENSION_A(1),
        .EXTENSION_XH3IRQ(1),
        .EXTENSION_ZBA(1),
        .EXTENSION_ZBB(1),
        .EXTENSION_ZBS(1),
        .EXTENSION_ZCB(1),
        .EXTENSION_ZCMP(1),
        .EXTENSION_ZIFENCEI(1),
        .IRQ_PRIORITY_BITS(2),
        .MULH_FAST(1),
        .MUL_FAST(1),
        .NUM_IRQS(81),
        .RESET_VECTOR(32'h00000000)
    ) core0 (
        .clk(clk_clk),
        .clk_always_on(core0_clk_always_on),
        .rst_n(rst_n_core0),
        .pwrup_req(core0_pwrup_req),
        .pwrup_ack(core0_pwrup_ack),
        .clk_en(core0_clk_en),
        .unblock_out(core0_unblock_out),
        .unblock_in(core0_unblock_in),
        .i_haddr(m_core0_instruction_haddr),
        .i_hwrite(m_core0_instruction_hwrite),
        .i_htrans(m_core0_instruction_htrans),
        .i_hsize(m_core0_instruction_hsize),
        .i_hburst(core0_i_hburst),
        .i_hprot(core0_i_hprot),
        .i_hmastlock(core0_i_hmastlock),
        .i_hmaster(core0_i_hmaster),
        .i_hready(m_core0_instruction_hready),
        .i_hresp(m_core0_instruction_hresp),
        .i_hwdata(m_core0_instruction_hwdata),
        .i_hrdata(m_core0_instruction_hrdata),
        .d_haddr(m_core0_data_haddr),
        .d_hwrite(m_core0_data_hwrite),
        .d_htrans(m_core0_data_htrans),
        .d_hsize(m_core0_data_hsize),
        .d_hburst(core0_d_hburst),
        .d_hprot(core0_d_hprot),
        .d_hmastlock(core0_d_hmastlock),
        .d_hmaster(core0_d_hmaster),
        .d_hexcl(m_core0_data_hexcl),
        .d_hready(m_core0_data_hready),
        .d_hresp(m_core0_data_hresp),
        .d_hexokay(m_core0_data_hexokay),
        .d_hwdata(m_core0_data_hwdata),
        .d_hrdata(m_core0_data_hrdata),
        .fence_i_vld(core0_fence_i_vld),
        .fence_d_vld(core0_fence_d_vld),
        .fence_rdy(core0_fence_rdy),
        .dbg_req_halt(core0_dbg_req_halt),
        .dbg_req_halt_on_reset(core0_dbg_req_halt_on_reset),
        .dbg_req_resume(core0_dbg_req_resume),
        .dbg_halted(core0_dbg_halted),
        .dbg_running(core0_dbg_running),
        .dbg_data0_rdata(core0_dbg_data0_rdata),
        .dbg_data0_wdata(core0_dbg_data0_wdata),
        .dbg_data0_wen(core0_dbg_data0_wen),
        .dbg_instr_data(core0_dbg_instr_data),
        .dbg_instr_data_vld(core0_dbg_instr_data_vld),
        .dbg_instr_data_rdy(core0_dbg_instr_data_rdy),
        .dbg_instr_caught_exception(core0_dbg_instr_caught_exception),
        .dbg_instr_caught_ebreak(core0_dbg_instr_caught_ebreak),
        .dbg_sbus_addr(core0_dbg_sbus_addr),
        .dbg_sbus_write(core0_dbg_sbus_write),
        .dbg_sbus_size(core0_dbg_sbus_size),
        .dbg_sbus_vld(core0_dbg_sbus_vld),
        .dbg_sbus_rdy(core0_dbg_sbus_rdy),
        .dbg_sbus_err(core0_dbg_sbus_err),
        .dbg_sbus_wdata(core0_dbg_sbus_wdata),
        .dbg_sbus_rdata(core0_dbg_sbus_rdata),
        .mhartid_val(core0_mhartid_val),
        .eco_version(core0_eco_version),
        .irq(core0_irq),
        .soft_irq(core0_soft_irq),
        .timer_irq(core0_timer_irq)
    );
    hazard3_cpu_2port #(
        .BREAKPOINT_TRIGGERS(4),
        .CSR_COUNTER(1),
        .DEBUG_SUPPORT(1),
        .EXTENSION_A(1),
        .EXTENSION_XH3IRQ(1),
        .EXTENSION_ZBA(1),
        .EXTENSION_ZBB(1),
        .EXTENSION_ZBS(1),
        .EXTENSION_ZCB(1),
        .EXTENSION_ZCMP(1),
        .EXTENSION_ZIFENCEI(1),
        .IRQ_PRIORITY_BITS(2),
        .MULH_FAST(1),
        .MUL_FAST(1),
        .NUM_IRQS(81),
        .RESET_VECTOR(32'h00000000)
    ) core1 (
        .clk(clk_clk),
        .clk_always_on(core1_clk_always_on),
        .rst_n(rst_n_core1),
        .pwrup_req(core1_pwrup_req),
        .pwrup_ack(core1_pwrup_ack),
        .clk_en(core1_clk_en),
        .unblock_out(core1_unblock_out),
        .unblock_in(core1_unblock_in),
        .i_haddr(m_core1_instruction_haddr),
        .i_hwrite(m_core1_instruction_hwrite),
        .i_htrans(m_core1_instruction_htrans),
        .i_hsize(m_core1_instruction_hsize),
        .i_hburst(core1_i_hburst),
        .i_hprot(core1_i_hprot),
        .i_hmastlock(core1_i_hmastlock),
        .i_hmaster(core1_i_hmaster),
        .i_hready(m_core1_instruction_hready),
        .i_hresp(m_core1_instruction_hresp),
        .i_hwdata(m_core1_instruction_hwdata),
        .i_hrdata(m_core1_instruction_hrdata),
        .d_haddr(m_core1_data_haddr),
        .d_hwrite(m_core1_data_hwrite),
        .d_htrans(m_core1_data_htrans),
        .d_hsize(m_core1_data_hsize),
        .d_hburst(core1_d_hburst),
        .d_hprot(core1_d_hprot),
        .d_hmastlock(core1_d_hmastlock),
        .d_hmaster(core1_d_hmaster),
        .d_hexcl(m_core1_data_hexcl),
        .d_hready(m_core1_data_hready),
        .d_hresp(m_core1_data_hresp),
        .d_hexokay(m_core1_data_hexokay),
        .d_hwdata(m_core1_data_hwdata),
        .d_hrdata(m_core1_data_hrdata),
        .fence_i_vld(core1_fence_i_vld),
        .fence_d_vld(core1_fence_d_vld),
        .fence_rdy(core1_fence_rdy),
        .dbg_req_halt(core1_dbg_req_halt),
        .dbg_req_halt_on_reset(core1_dbg_req_halt_on_reset),
        .dbg_req_resume(core1_dbg_req_resume),
        .dbg_halted(core1_dbg_halted),
        .dbg_running(core1_dbg_running),
        .dbg_data0_rdata(core1_dbg_data0_rdata),
        .dbg_data0_wdata(core1_dbg_data0_wdata),
        .dbg_data0_wen(core1_dbg_data0_wen),
        .dbg_instr_data(core1_dbg_instr_data),
        .dbg_instr_data_vld(core1_dbg_instr_data_vld),
        .dbg_instr_data_rdy(core1_dbg_instr_data_rdy),
        .dbg_instr_caught_exception(core1_dbg_instr_caught_exception),
        .dbg_instr_caught_ebreak(core1_dbg_instr_caught_ebreak),
        .dbg_sbus_addr(core1_dbg_sbus_addr),
        .dbg_sbus_write(core1_dbg_sbus_write),
        .dbg_sbus_size(core1_dbg_sbus_size),
        .dbg_sbus_vld(core1_dbg_sbus_vld),
        .dbg_sbus_rdy(core1_dbg_sbus_rdy),
        .dbg_sbus_err(core1_dbg_sbus_err),
        .dbg_sbus_wdata(core1_dbg_sbus_wdata),
        .dbg_sbus_rdata(core1_dbg_sbus_rdata),
        .mhartid_val(core1_mhartid_val),
        .eco_version(core1_eco_version),
        .irq(core1_irq),
        .soft_irq(core1_soft_irq),
        .timer_irq(core1_timer_irq)
    );
    hazard3_sbus_to_ahb sba0 (
        .clk(clk_clk),
        .rst_n(rst_n_debug),
        .sbus_addr(sba0_sbus_addr),
        .sbus_write(sba0_sbus_write),
        .sbus_size(sba0_sbus_size),
        .sbus_vld(sba0_sbus_vld),
        .sbus_rdy(sba0_sbus_rdy),
        .sbus_err(sba0_sbus_err),
        .sbus_wdata(sba0_sbus_wdata),
        .sbus_rdata(sba0_sbus_rdata),
        .ahblm_haddr(m_sba0_mem_haddr),
        .ahblm_hwrite(m_sba0_mem_hwrite),
        .ahblm_htrans(m_sba0_mem_htrans),
        .ahblm_hsize(m_sba0_mem_hsize),
        .ahblm_hburst(sba0_ahblm_hburst),
        .ahblm_hprot(sba0_ahblm_hprot),
        .ahblm_hmastlock(sba0_ahblm_hmastlock),
        .ahblm_hready(m_sba0_mem_hready),
        .ahblm_hresp(m_sba0_mem_hresp),
        .ahblm_hwdata(m_sba0_mem_hwdata),
        .ahblm_hrdata(m_sba0_mem_hrdata)
    );

    // Memory
    ahb_rom rom0 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .haddr(s_rom0_haddr),
        .hwrite(s_rom0_hwrite),
        .htrans(s_rom0_htrans),
        .hsize(s_rom0_hsize),
        .hwdata(s_rom0_hwdata),
        .hrdata(s_rom0_hrdata),
        .hready(s_rom0_hready),
        .hresp(s_rom0_hresp)
    );
    sram_bank sram0 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .haddr(s_sram0_haddr),
        .hwrite(s_sram0_hwrite),
        .htrans(s_sram0_htrans),
        .hsize(s_sram0_hsize),
        .hwdata(s_sram0_hwdata),
        .hrdata(s_sram0_hrdata),
        .hready(s_sram0_hready),
        .hresp(s_sram0_hresp),
        .hexokay(sram0_hexokay)
    );
    sram_bank sram1 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .haddr(s_sram1_haddr),
        .hwrite(s_sram1_hwrite),
        .htrans(s_sram1_htrans),
        .hsize(s_sram1_hsize),
        .hwdata(s_sram1_hwdata),
        .hrdata(s_sram1_hrdata),
        .hready(s_sram1_hready),
        .hresp(s_sram1_hresp),
        .hexokay(sram1_hexokay)
    );
    sram_bank sram2 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .haddr(s_sram2_haddr),
        .hwrite(s_sram2_hwrite),
        .htrans(s_sram2_htrans),
        .hsize(s_sram2_hsize),
        .hwdata(s_sram2_hwdata),
        .hrdata(s_sram2_hrdata),
        .hready(s_sram2_hready),
        .hresp(s_sram2_hresp),
        .hexokay(sram2_hexokay)
    );
    sram_bank sram3 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .haddr(s_sram3_haddr),
        .hwrite(s_sram3_hwrite),
        .htrans(s_sram3_htrans),
        .hsize(s_sram3_hsize),
        .hwdata(s_sram3_hwdata),
        .hrdata(s_sram3_hrdata),
        .hready(s_sram3_hready),
        .hresp(s_sram3_hresp),
        .hexokay(sram3_hexokay)
    );
    sram_bank sram4 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .haddr(s_sram4_haddr),
        .hwrite(s_sram4_hwrite),
        .htrans(s_sram4_htrans),
        .hsize(s_sram4_hsize),
        .hwdata(s_sram4_hwdata),
        .hrdata(s_sram4_hrdata),
        .hready(s_sram4_hready),
        .hresp(s_sram4_hresp),
        .hexokay(sram4_hexokay)
    );
    sram_bank sram5 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .haddr(s_sram5_haddr),
        .hwrite(s_sram5_hwrite),
        .htrans(s_sram5_htrans),
        .hsize(s_sram5_hsize),
        .hwdata(s_sram5_hwdata),
        .hrdata(s_sram5_hrdata),
        .hready(s_sram5_hready),
        .hresp(s_sram5_hresp),
        .hexokay(sram5_hexokay)
    );
    sram_bank sram6 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .haddr(s_sram6_haddr),
        .hwrite(s_sram6_hwrite),
        .htrans(s_sram6_htrans),
        .hsize(s_sram6_hsize),
        .hwdata(s_sram6_hwdata),
        .hrdata(s_sram6_hrdata),
        .hready(s_sram6_hready),
        .hresp(s_sram6_hresp),
        .hexokay(sram6_hexokay)
    );
    sram_bank sram7 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .haddr(s_sram7_haddr),
        .hwrite(s_sram7_hwrite),
        .htrans(s_sram7_htrans),
        .hsize(s_sram7_hsize),
        .hwdata(s_sram7_hwdata),
        .hrdata(s_sram7_hrdata),
        .hready(s_sram7_hready),
        .hresp(s_sram7_hresp),
        .hexokay(sram7_hexokay)
    );
    xip_flash xip (
        .clk(clk_clk),
        .rst_n(rst_n_xip),
        .haddr(s_xip_haddr),
        .hwrite(s_xip_hwrite),
        .htrans(s_xip_htrans),
        .hsize(s_xip_hsize),
        .hwdata(s_xip_hwdata),
        .hrdata(s_xip_hrdata),
        .hready(s_xip_hready),
        .hresp(s_xip_hresp),
        .flash_cs_n(xip_flash_cs_n),
        .flash_sck(xip_flash_sck),
        .flash_io0_out(xip_flash_io0_out),
        .flash_io0_oe(xip_flash_io0_oe),
        .flash_io0_in(xip_flash_io0_in),
        .flash_io1_out(xip_flash_io1_out),
        .flash_io1_oe(xip_flash_io1_oe),
        .flash_io1_in(xip_flash_io1_in),
        .flash_io2_out(xip_flash_io2_out),
        .flash_io2_oe(xip_flash_io2_oe),
        .flash_io2_in(xip_flash_io2_in),
        .flash_io3_out(xip_flash_io3_out),
        .flash_io3_oe(xip_flash_io3_oe),
        .flash_io3_in(xip_flash_io3_in),
        .cfg_write(xip_cfg_write),
        .cfg_flush(xip_cfg_flush),
        .cfg_bitbang(xip_cfg_bitbang),
        .cfg_sample_dly(xip_cfg_sample_dly),
        .cfg_qspi(xip_cfg_qspi),
        .cfg_cont(xip_cfg_cont),
        .cfg_dummy(xip_cfg_dummy),
        .cfg_oe(xip_cfg_oe),
        .cfg_csb(xip_cfg_csb),
        .cfg_clk(xip_cfg_clk),
        .cfg_do(xip_cfg_do),
        .pins_in(xip_pins_in),
        .dead(xip_dead),
        .fill_busy(xip_fill_busy)
    );

    // Peripherals
    adc adc0 (
        .clk(clk_clk),
        .rst_n(rst_n_adc0),
        .paddr(s_adc0_paddr),
        .psel(s_adc0_psel),
        .penable(s_adc0_penable),
        .pwrite(s_adc0_pwrite),
        .pwdata(s_adc0_pwdata),
        .pstrb(s_adc0_pstrb),
        .prdata(s_adc0_prdata),
        .pready(s_adc0_pready),
        .pslverr(s_adc0_pslverr),
        .tick_us(adc0_tick_us),
        .trig(adc0_trig),
        .adc_ready_evt(adc0_adc_ready_evt),
        .mb_wr(adc0_mb_wr),
        .mb_idx(adc0_mb_idx),
        .mb_word(adc0_mb_word),
        .adc_dreq(adc0_adc_dreq),
        .adc_irq(adc0_adc_irq),
        .mac_rst_n(adc0_mac_rst_n),
        .mac_clk_vcm(adc0_mac_clk_vcm),
        .mac_start(adc0_mac_start),
        .mac_cfg1(adc0_mac_cfg1),
        .mac_cfg2(adc0_mac_cfg2),
        .mac_result(adc0_mac_result),
        .mac_done(adc0_mac_done),
        .mac_sample_done(adc0_mac_sample_done)
    );
    dma #(.REFUSAL_REGISTERED(1)) dma0 (
        .clk(clk_clk),
        .rst_n(rst_n_dma0),
        .s_haddr(s_dma0_haddr),
        .s_hwrite(s_dma0_hwrite),
        .s_htrans(s_dma0_htrans),
        .s_hsize(s_dma0_hsize),
        .s_hwdata(s_dma0_hwdata),
        .s_hrdata(s_dma0_hrdata),
        .s_hready(s_dma0_hready),
        .s_hresp(s_dma0_hresp),
        .m_haddr(m_dma0_mem_haddr),
        .m_hwrite(m_dma0_mem_hwrite),
        .m_htrans(m_dma0_mem_htrans),
        .m_hsize(m_dma0_mem_hsize),
        .m_hwdata(m_dma0_mem_hwdata),
        .m_hrdata(m_dma0_mem_hrdata),
        .m_hready(m_dma0_mem_hready),
        .m_hresp(m_dma0_mem_hresp),
        .dreq(dma0_dreq),
        .dma_irq(dma0_dma_irq),
        .dma_done_evt(dma0_dma_done_evt)
    );
    gpio gpio0 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .paddr(s_gpio0_paddr),
        .psel(s_gpio0_psel),
        .penable(s_gpio0_penable),
        .pwrite(s_gpio0_pwrite),
        .pwdata(s_gpio0_pwdata),
        .pstrb(s_gpio0_pstrb),
        .prdata(s_gpio0_prdata),
        .pready(s_gpio0_pready),
        .pslverr(s_gpio0_pslverr),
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
        .fn_out(gpio0_fn_out),
        .fn_oe(gpio0_fn_oe),
        .fn_in(gpio0_fn_in),
        .pad_irq(gpio0_pad_irq),
        .pad_sync(gpio0_pad_sync)
    );
    i2c i2c0 (
        .clk(clk_clk),
        .rst_n(rst_n_i2c0),
        .paddr(s_i2c0_paddr),
        .psel(s_i2c0_psel),
        .penable(s_i2c0_penable),
        .pwrite(s_i2c0_pwrite),
        .pwdata(s_i2c0_pwdata),
        .pstrb(s_i2c0_pstrb),
        .prdata(s_i2c0_prdata),
        .pready(s_i2c0_pready),
        .pslverr(s_i2c0_pslverr),
        .scl_oe(i2c0_scl_oe),
        .scl_i(i2c0_scl_i),
        .sda_oe(i2c0_sda_oe),
        .sda_i(i2c0_sda_i),
        .i2c_irq(i2c0_i2c_irq),
        .i2c_tx_dreq(i2c0_i2c_tx_dreq),
        .i2c_rx_dreq(i2c0_i2c_rx_dreq)
    );
    mlacc mlacc0 (
        .clk(clk_clk),
        .rst_n(rst_n_mlacc0),
        .paddr(s_mlacc0_paddr),
        .psel(s_mlacc0_psel),
        .penable(s_mlacc0_penable),
        .pwrite(s_mlacc0_pwrite),
        .pwdata(s_mlacc0_pwdata),
        .pstrb(s_mlacc0_pstrb),
        .prdata(s_mlacc0_prdata),
        .pready(s_mlacc0_pready),
        .pslverr(s_mlacc0_pslverr),
        .m_haddr(m_mlacc0_mem_haddr),
        .m_hwrite(m_mlacc0_mem_hwrite),
        .m_htrans(m_mlacc0_mem_htrans),
        .m_hsize(m_mlacc0_mem_hsize),
        .m_hwdata(m_mlacc0_mem_hwdata),
        .m_hrdata(m_mlacc0_mem_hrdata),
        .m_hready(m_mlacc0_mem_hready),
        .m_hresp(m_mlacc0_mem_hresp),
        .mb_words(mlacc0_mb_words),
        .mb_written(mlacc0_mb_written),
        .res_wr(mlacc0_res_wr),
        .res_idx(mlacc0_res_idx),
        .res_word(mlacc0_res_word),
        .trip_req(mlacc0_trip_req),
        .res_err(mlacc0_res_err),
        .in_dreq(mlacc0_in_dreq),
        .mlacc_irq(mlacc0_mlacc_irq),
        .done_evt(mlacc0_done_evt),
        .chg_evt(mlacc0_chg_evt)
    );
    psm_e psme0 (
        .clk(clk_clk),
        .rst_n(rst_n_psme0),
        .haddr(s_psme0_haddr),
        .hwrite(s_psme0_hwrite),
        .htrans(s_psme0_htrans),
        .hsize(s_psme0_hsize),
        .hwdata(s_psme0_hwdata),
        .hrdata(s_psme0_hrdata),
        .hready(s_psme0_hready),
        .hresp(s_psme0_hresp),
        .pin_in(psme0_pin_in),
        .pin_out(psme0_pin_out),
        .pin_oe(psme0_pin_oe),
        .dreq(psme0_dreq),
        .irq0(psme0_irq0),
        .irq1(psme0_irq1),
        .emit(psme0_emit),
        .evch(psme0_evch),
        .evch_level(psme0_evch_level),
        .dbg_halt(psme0_dbg_halt),
        .mb_wr_req(psme0_mb_wr_req),
        .mb_wr_idx(psme0_mb_wr_idx),
        .mb_wr_data(psme0_mb_wr_data),
        .mb_wr_err(psme0_mb_wr_err),
        .mb_rd_idx(psme0_mb_rd_idx),
        .mb_rd_data(psme0_mb_rd_data)
    );
    psm_l #(.REFUSAL_REGISTERED(1)) psml0 (
        .clk(clk_clk),
        .rst_n(rst_n_psml0),
        .haddr(s_psml0_haddr),
        .hwrite(s_psml0_hwrite),
        .htrans(s_psml0_htrans),
        .hsize(s_psml0_hsize),
        .hwdata(s_psml0_hwdata),
        .hrdata(s_psml0_hrdata),
        .hready(s_psml0_hready),
        .hresp(s_psml0_hresp),
        .ch_out(psml0_ch_out),
        .ch_oe(psml0_ch_oe),
        .trip0_in(psml0_trip0_in),
        .trip1_in(psml0_trip1_in),
        .ml_trip(psml0_ml_trip),
        .dreq(psml0_dreq),
        .irq0(psml0_irq0),
        .irq1(psml0_irq1),
        .emit(psml0_emit),
        .tripped(psml0_tripped),
        .tripped_any(psml0_tripped_any),
        .adc_trig(psml0_adc_trig),
        .evch(psml0_evch),
        .evch_level(psml0_evch_level),
        .dbg_halt(psml0_dbg_halt),
        .clk_lost(psml0_clk_lost),
        .mb_wr_req(psml0_mb_wr_req),
        .mb_wr_idx(psml0_mb_wr_idx),
        .mb_wr_data(psml0_mb_wr_data),
        .mb_wr_err(psml0_mb_wr_err),
        .mb_rd_idx(psml0_mb_rd_idx),
        .mb_rd_data(psml0_mb_rd_data)
    );
    psm_padx psmx0 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .paddr(s_psmx0_paddr),
        .psel(s_psmx0_psel),
        .penable(s_psmx0_penable),
        .pwrite(s_psmx0_pwrite),
        .pwdata(s_psmx0_pwdata),
        .pstrb(s_psmx0_pstrb),
        .prdata(s_psmx0_prdata),
        .pready(s_psmx0_pready),
        .pslverr(s_psmx0_pslverr),
        .psml_ch_out(psmx0_psml_ch_out),
        .psml_ch_oe(psmx0_psml_ch_oe),
        .trip_out(psmx0_trip_out),
        .psme_pin_out(psmx0_psme_pin_out),
        .psme_pin_oe(psmx0_psme_pin_oe),
        .psme_pin_in(psmx0_psme_pin_in),
        .pad_sync(psmx0_pad_sync),
        .pad_out(psmx0_pad_out),
        .pad_oe(psmx0_pad_oe)
    );
    psm_shr psmshr0 (
        .clk(clk_clk),
        .rst_n(rst_n_psmshr0),
        .haddr(s_psmshr0_haddr),
        .hwrite(s_psmshr0_hwrite),
        .htrans(s_psmshr0_htrans),
        .hsize(s_psmshr0_hsize),
        .hwdata(s_psmshr0_hwdata),
        .hrdata(s_psmshr0_hrdata),
        .hready(s_psmshr0_hready),
        .hresp(s_psmshr0_hresp),
        .wr_req(psmshr0_wr_req),
        .wr_idx(psmshr0_wr_idx),
        .wr_data(psmshr0_wr_data),
        .wr_err(psmshr0_wr_err),
        .rd_idx(psmshr0_rd_idx),
        .rd_data(psmshr0_rd_data),
        .ext_wr_req(psmshr0_ext_wr_req),
        .ext_wr_idx(psmshr0_ext_wr_idx),
        .ext_wr_data(psmshr0_ext_wr_data),
        .ext_wr_err(psmshr0_ext_wr_err),
        .words(psmshr0_words),
        .written(psmshr0_written),
        .emit(psmshr0_emit),
        .evline(psmshr0_evline),
        .shr_irq(psmshr0_shr_irq)
    );
    sio sio0 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .c0_haddr(s_sio0_c0_haddr),
        .c0_hwrite(s_sio0_c0_hwrite),
        .c0_htrans(s_sio0_c0_htrans),
        .c0_hsize(s_sio0_c0_hsize),
        .c0_hwdata(s_sio0_c0_hwdata),
        .c0_hrdata(s_sio0_c0_hrdata),
        .c0_hready(s_sio0_c0_hready),
        .c0_hresp(s_sio0_c0_hresp),
        .c1_haddr(s_sio0_c1_haddr),
        .c1_hwrite(s_sio0_c1_hwrite),
        .c1_htrans(s_sio0_c1_htrans),
        .c1_hsize(s_sio0_c1_hsize),
        .c1_hwdata(s_sio0_c1_hwdata),
        .c1_hrdata(s_sio0_c1_hrdata),
        .c1_hready(s_sio0_c1_hready),
        .c1_hresp(s_sio0_c1_hresp),
        .dbg_halt_c0(sio0_dbg_halt_c0),
        .dbg_halt_c1(sio0_dbg_halt_c1),
        .timer_irq_c0(sio0_timer_irq_c0),
        .timer_irq_c1(sio0_timer_irq_c1),
        .fifo_irq_c0(sio0_fifo_irq_c0),
        .fifo_irq_c1(sio0_fifo_irq_c1)
    );
    spi spi0 (
        .clk(clk_clk),
        .rst_n(rst_n_spi0),
        .paddr(s_spi0_paddr),
        .psel(s_spi0_psel),
        .penable(s_spi0_penable),
        .pwrite(s_spi0_pwrite),
        .pwdata(s_spi0_pwdata),
        .pstrb(s_spi0_pstrb),
        .prdata(s_spi0_prdata),
        .pready(s_spi0_pready),
        .pslverr(s_spi0_pslverr),
        .spi_sclk(spi0_spi_sclk),
        .spi_mosi(spi0_spi_mosi),
        .spi_miso(spi0_spi_miso),
        .spi_cs_n(spi0_spi_cs_n),
        .spi_irq(spi0_spi_irq),
        .spi_dreq(spi0_spi_dreq),
        .spi_dreq_tx(spi0_spi_dreq_tx)
    );
    spi spi1 (
        .clk(clk_clk),
        .rst_n(rst_n_spi1),
        .paddr(s_spi1_paddr),
        .psel(s_spi1_psel),
        .penable(s_spi1_penable),
        .pwrite(s_spi1_pwrite),
        .pwdata(s_spi1_pwdata),
        .pstrb(s_spi1_pstrb),
        .prdata(s_spi1_prdata),
        .pready(s_spi1_pready),
        .pslverr(s_spi1_pslverr),
        .spi_sclk(spi1_spi_sclk),
        .spi_mosi(spi1_spi_mosi),
        .spi_miso(spi1_spi_miso),
        .spi_cs_n(spi1_spi_cs_n),
        .spi_irq(spi1_spi_irq),
        .spi_dreq(spi1_spi_dreq),
        .spi_dreq_tx(spi1_spi_dreq_tx)
    );
    sysinfo #(
        .CHIP_ID(32'h5258_3332),
        .GITREV(32'h0000_0000),
        .PLATFORM(32'h0000_0000)
    ) sysinfo0 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .paddr(s_sysinfo0_paddr),
        .psel(s_sysinfo0_psel),
        .penable(s_sysinfo0_penable),
        .pwrite(s_sysinfo0_pwrite),
        .pwdata(s_sysinfo0_pwdata),
        .pstrb(s_sysinfo0_pstrb),
        .prdata(s_sysinfo0_prdata),
        .pready(s_sysinfo0_pready),
        .pslverr(s_sysinfo0_pslverr)
    );
    timer timer0 (
        .clk(clk_clk),
        .rst_n(rst_n_timer0),
        .paddr(s_timer0_paddr),
        .psel(s_timer0_psel),
        .penable(s_timer0_penable),
        .pwrite(s_timer0_pwrite),
        .pwdata(s_timer0_pwdata),
        .pstrb(s_timer0_pstrb),
        .prdata(s_timer0_prdata),
        .pready(s_timer0_pready),
        .pslverr(s_timer0_pslverr),
        .tick_us(timer0_tick_us),
        .dbg_halt(timer0_dbg_halt),
        .capture(timer0_capture),
        .timer_irq(timer0_timer_irq)
    );
    uart uart0 (
        .clk(clk_clk),
        .rst_n(rst_n_uart0),
        .paddr(s_uart0_paddr),
        .psel(s_uart0_psel),
        .penable(s_uart0_penable),
        .pwrite(s_uart0_pwrite),
        .pwdata(s_uart0_pwdata),
        .pstrb(s_uart0_pstrb),
        .prdata(s_uart0_prdata),
        .pready(s_uart0_pready),
        .pslverr(s_uart0_pslverr),
        .uart_tx(uart0_uart_tx),
        .uart_rx(uart0_uart_rx),
        .uart_rts_n(uart0_uart_rts_n),
        .uart_cts_n(uart0_uart_cts_n),
        .uart_tx_dreq(uart0_uart_tx_dreq),
        .uart_rx_dreq(uart0_uart_rx_dreq),
        .uart_irq(uart0_uart_irq)
    );
    uart uart1 (
        .clk(clk_clk),
        .rst_n(rst_n_uart1),
        .paddr(s_uart1_paddr),
        .psel(s_uart1_psel),
        .penable(s_uart1_penable),
        .pwrite(s_uart1_pwrite),
        .pwdata(s_uart1_pwdata),
        .pstrb(s_uart1_pstrb),
        .prdata(s_uart1_prdata),
        .pready(s_uart1_pready),
        .pslverr(s_uart1_pslverr),
        .uart_tx(uart1_uart_tx),
        .uart_rx(uart1_uart_rx),
        .uart_rts_n(uart1_uart_rts_n),
        .uart_cts_n(uart1_uart_cts_n),
        .uart_tx_dreq(uart1_uart_tx_dreq),
        .uart_rx_dreq(uart1_uart_rx_dreq),
        .uart_irq(uart1_uart_irq)
    );
    watchdog watchdog0 (
        .clk(clk_clk),
        .rst_n(rst_n_watchdog),
        .paddr(s_watchdog0_paddr),
        .psel(s_watchdog0_psel),
        .penable(s_watchdog0_penable),
        .pwrite(s_watchdog0_pwrite),
        .pwdata(s_watchdog0_pwdata),
        .pstrb(s_watchdog0_pstrb),
        .prdata(s_watchdog0_prdata),
        .pready(s_watchdog0_pready),
        .pslverr(s_watchdog0_pslverr),
        .tick_us(watchdog0_tick_us),
        .dbg_halt(watchdog0_dbg_halt),
        .wdog_reset(watchdog0_wdog_reset),
        .wdog_irq(watchdog0_wdog_irq)
    );
    xip_ctrl xip_ctrl0 (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .paddr(s_xip_ctrl0_paddr),
        .psel(s_xip_ctrl0_psel),
        .penable(s_xip_ctrl0_penable),
        .pwrite(s_xip_ctrl0_pwrite),
        .pwdata(s_xip_ctrl0_pwdata),
        .pstrb(s_xip_ctrl0_pstrb),
        .prdata(s_xip_ctrl0_prdata),
        .pready(s_xip_ctrl0_pready),
        .pslverr(s_xip_ctrl0_pslverr),
        .cfg_write(xip_ctrl0_cfg_write),
        .cfg_flush(xip_ctrl0_cfg_flush),
        .cfg_bitbang(xip_ctrl0_cfg_bitbang),
        .cfg_sample_dly(xip_ctrl0_cfg_sample_dly),
        .cfg_qspi(xip_ctrl0_cfg_qspi),
        .cfg_cont(xip_ctrl0_cfg_cont),
        .cfg_dummy(xip_ctrl0_cfg_dummy),
        .cfg_oe(xip_ctrl0_cfg_oe),
        .cfg_csb(xip_ctrl0_cfg_csb),
        .cfg_clk(xip_ctrl0_cfg_clk),
        .cfg_do(xip_ctrl0_cfg_do),
        .pins_in(xip_ctrl0_pins_in),
        .dead(xip_ctrl0_dead),
        .fill_busy(xip_ctrl0_fill_busy)
    );

    // Instances on no bus
    adc_jku adcm0 (
        .clk_vcm(adcm0_clk_vcm),
        .rst_n_in(adcm0_rst_n_in),
        .start_conversion_in(adcm0_start_conversion_in),
        .config_1_in(adcm0_config_1_in),
        .config_2_in(adcm0_config_2_in),
        .result_out(adcm0_result_out),
        .conversion_finished_out(adcm0_conversion_finished_out),
        .conversion_finished_osr_out(adcm0_conversion_finished_osr_out),
        .inp_analog(analog_adcm0_inp_analog),
        .inn_analog(analog_adcm0_inn_analog)
    );
    hazard3_dm #(
        .HAVE_SBA(1),
        .N_HARTS(2)
    ) dm0 (
        .clk(clk_clk),
        .rst_n(rst_n_debug),
        .dmi_psel(dm0_dmi_psel),
        .dmi_penable(dm0_dmi_penable),
        .dmi_pwrite(dm0_dmi_pwrite),
        .dmi_paddr(dm0_dmi_paddr),
        .dmi_pwdata(dm0_dmi_pwdata),
        .dmi_prdata(dm0_dmi_prdata),
        .dmi_pready(dm0_dmi_pready),
        .dmi_pslverr(dm0_dmi_pslverr),
        .sys_reset_req(dm0_sys_reset_req),
        .sys_reset_done(dm0_sys_reset_done),
        .hart_reset_req(dm0_hart_reset_req),
        .hart_reset_done(dm0_hart_reset_done),
        .hart_req_halt(dm0_hart_req_halt),
        .hart_req_halt_on_reset(dm0_hart_req_halt_on_reset),
        .hart_req_resume(dm0_hart_req_resume),
        .hart_halted(dm0_hart_halted),
        .hart_running(dm0_hart_running),
        .hart_data0_rdata(dm0_hart_data0_rdata),
        .hart_data0_wdata(dm0_hart_data0_wdata),
        .hart_data0_wen(dm0_hart_data0_wen),
        .hart_instr_data(dm0_hart_instr_data),
        .hart_instr_data_vld(dm0_hart_instr_data_vld),
        .hart_instr_data_rdy(dm0_hart_instr_data_rdy),
        .hart_instr_caught_exception(dm0_hart_instr_caught_exception),
        .hart_instr_caught_ebreak(dm0_hart_instr_caught_ebreak),
        .sbus_addr(dm0_sbus_addr),
        .sbus_write(dm0_sbus_write),
        .sbus_size(dm0_sbus_size),
        .sbus_vld(dm0_sbus_vld),
        .sbus_rdy(dm0_sbus_rdy),
        .sbus_err(dm0_sbus_err),
        .sbus_wdata(dm0_sbus_wdata),
        .sbus_rdata(dm0_sbus_rdata)
    );
    hazard3_jtag_dtm #(.IDCODE(32'h0525_8001)) dtm0 (
        .tck(clk_tck),
        .trst_n(rst_n_debug_tck),
        .tms(dtm0_tms),
        .tdi(dtm0_tdi),
        .tdo(dtm0_tdo),
        .dmihardreset_req(dtm0_dmihardreset_req),
        .clk_dmi(clk_clk),
        .rst_n_dmi(rst_n_debug_dmi),
        .dmi_psel(dtm0_dmi_psel),
        .dmi_penable(dtm0_dmi_penable),
        .dmi_pwrite(dtm0_dmi_pwrite),
        .dmi_paddr(dtm0_dmi_paddr),
        .dmi_pwdata(dtm0_dmi_pwdata),
        .dmi_prdata(dtm0_dmi_prdata),
        .dmi_pready(dtm0_dmi_pready),
        .dmi_pslverr(dtm0_dmi_pslverr)
    );
    rosc osc0 (
        .clk_out(osc0_clk_out)
    );

    // Fabric
    crossbar_central xbar (
        .clk(clk_clk),
        .rst_n(rst_n_system),
        .m_core0_data_haddr(m_core0_data_haddr),
        .m_core0_data_hwrite(m_core0_data_hwrite),
        .m_core0_data_htrans(m_core0_data_htrans),
        .m_core0_data_hsize(m_core0_data_hsize),
        .m_core0_data_hwdata(m_core0_data_hwdata),
        .m_core0_data_hrdata(m_core0_data_hrdata),
        .m_core0_data_hready(m_core0_data_hready),
        .m_core0_data_hresp(m_core0_data_hresp),
        .m_core0_data_hexcl(m_core0_data_hexcl),
        .m_core0_data_hexokay(m_core0_data_hexokay),
        .m_core1_data_haddr(m_core1_data_haddr),
        .m_core1_data_hwrite(m_core1_data_hwrite),
        .m_core1_data_htrans(m_core1_data_htrans),
        .m_core1_data_hsize(m_core1_data_hsize),
        .m_core1_data_hwdata(m_core1_data_hwdata),
        .m_core1_data_hrdata(m_core1_data_hrdata),
        .m_core1_data_hready(m_core1_data_hready),
        .m_core1_data_hresp(m_core1_data_hresp),
        .m_core1_data_hexcl(m_core1_data_hexcl),
        .m_core1_data_hexokay(m_core1_data_hexokay),
        .m_core0_instruction_haddr(m_core0_instruction_haddr),
        .m_core0_instruction_hwrite(m_core0_instruction_hwrite),
        .m_core0_instruction_htrans(m_core0_instruction_htrans),
        .m_core0_instruction_hsize(m_core0_instruction_hsize),
        .m_core0_instruction_hwdata(m_core0_instruction_hwdata),
        .m_core0_instruction_hrdata(m_core0_instruction_hrdata),
        .m_core0_instruction_hready(m_core0_instruction_hready),
        .m_core0_instruction_hresp(m_core0_instruction_hresp),
        .m_core1_instruction_haddr(m_core1_instruction_haddr),
        .m_core1_instruction_hwrite(m_core1_instruction_hwrite),
        .m_core1_instruction_htrans(m_core1_instruction_htrans),
        .m_core1_instruction_hsize(m_core1_instruction_hsize),
        .m_core1_instruction_hwdata(m_core1_instruction_hwdata),
        .m_core1_instruction_hrdata(m_core1_instruction_hrdata),
        .m_core1_instruction_hready(m_core1_instruction_hready),
        .m_core1_instruction_hresp(m_core1_instruction_hresp),
        .m_dma0_mem_haddr(m_dma0_mem_haddr),
        .m_dma0_mem_hwrite(m_dma0_mem_hwrite),
        .m_dma0_mem_htrans(m_dma0_mem_htrans),
        .m_dma0_mem_hsize(m_dma0_mem_hsize),
        .m_dma0_mem_hwdata(m_dma0_mem_hwdata),
        .m_dma0_mem_hrdata(m_dma0_mem_hrdata),
        .m_dma0_mem_hready(m_dma0_mem_hready),
        .m_dma0_mem_hresp(m_dma0_mem_hresp),
        .m_mlacc0_mem_haddr(m_mlacc0_mem_haddr),
        .m_mlacc0_mem_hwrite(m_mlacc0_mem_hwrite),
        .m_mlacc0_mem_htrans(m_mlacc0_mem_htrans),
        .m_mlacc0_mem_hsize(m_mlacc0_mem_hsize),
        .m_mlacc0_mem_hwdata(m_mlacc0_mem_hwdata),
        .m_mlacc0_mem_hrdata(m_mlacc0_mem_hrdata),
        .m_mlacc0_mem_hready(m_mlacc0_mem_hready),
        .m_mlacc0_mem_hresp(m_mlacc0_mem_hresp),
        .m_sba0_mem_haddr(m_sba0_mem_haddr),
        .m_sba0_mem_hwrite(m_sba0_mem_hwrite),
        .m_sba0_mem_htrans(m_sba0_mem_htrans),
        .m_sba0_mem_hsize(m_sba0_mem_hsize),
        .m_sba0_mem_hwdata(m_sba0_mem_hwdata),
        .m_sba0_mem_hrdata(m_sba0_mem_hrdata),
        .m_sba0_mem_hready(m_sba0_mem_hready),
        .m_sba0_mem_hresp(m_sba0_mem_hresp),
        .s_rom0_haddr(s_rom0_haddr),
        .s_rom0_hwrite(s_rom0_hwrite),
        .s_rom0_htrans(s_rom0_htrans),
        .s_rom0_hsize(s_rom0_hsize),
        .s_rom0_hwdata(s_rom0_hwdata),
        .s_rom0_hrdata(s_rom0_hrdata),
        .s_rom0_hready(s_rom0_hready),
        .s_rom0_hresp(s_rom0_hresp),
        .s_xip_haddr(s_xip_haddr),
        .s_xip_hwrite(s_xip_hwrite),
        .s_xip_htrans(s_xip_htrans),
        .s_xip_hsize(s_xip_hsize),
        .s_xip_hwdata(s_xip_hwdata),
        .s_xip_hrdata(s_xip_hrdata),
        .s_xip_hready(s_xip_hready),
        .s_xip_hresp(s_xip_hresp),
        .s_sram0_haddr(s_sram0_haddr),
        .s_sram0_hwrite(s_sram0_hwrite),
        .s_sram0_htrans(s_sram0_htrans),
        .s_sram0_hsize(s_sram0_hsize),
        .s_sram0_hwdata(s_sram0_hwdata),
        .s_sram0_hrdata(s_sram0_hrdata),
        .s_sram0_hready(s_sram0_hready),
        .s_sram0_hresp(s_sram0_hresp),
        .s_sram1_haddr(s_sram1_haddr),
        .s_sram1_hwrite(s_sram1_hwrite),
        .s_sram1_htrans(s_sram1_htrans),
        .s_sram1_hsize(s_sram1_hsize),
        .s_sram1_hwdata(s_sram1_hwdata),
        .s_sram1_hrdata(s_sram1_hrdata),
        .s_sram1_hready(s_sram1_hready),
        .s_sram1_hresp(s_sram1_hresp),
        .s_sram2_haddr(s_sram2_haddr),
        .s_sram2_hwrite(s_sram2_hwrite),
        .s_sram2_htrans(s_sram2_htrans),
        .s_sram2_hsize(s_sram2_hsize),
        .s_sram2_hwdata(s_sram2_hwdata),
        .s_sram2_hrdata(s_sram2_hrdata),
        .s_sram2_hready(s_sram2_hready),
        .s_sram2_hresp(s_sram2_hresp),
        .s_sram3_haddr(s_sram3_haddr),
        .s_sram3_hwrite(s_sram3_hwrite),
        .s_sram3_htrans(s_sram3_htrans),
        .s_sram3_hsize(s_sram3_hsize),
        .s_sram3_hwdata(s_sram3_hwdata),
        .s_sram3_hrdata(s_sram3_hrdata),
        .s_sram3_hready(s_sram3_hready),
        .s_sram3_hresp(s_sram3_hresp),
        .s_sram4_haddr(s_sram4_haddr),
        .s_sram4_hwrite(s_sram4_hwrite),
        .s_sram4_htrans(s_sram4_htrans),
        .s_sram4_hsize(s_sram4_hsize),
        .s_sram4_hwdata(s_sram4_hwdata),
        .s_sram4_hrdata(s_sram4_hrdata),
        .s_sram4_hready(s_sram4_hready),
        .s_sram4_hresp(s_sram4_hresp),
        .s_sram5_haddr(s_sram5_haddr),
        .s_sram5_hwrite(s_sram5_hwrite),
        .s_sram5_htrans(s_sram5_htrans),
        .s_sram5_hsize(s_sram5_hsize),
        .s_sram5_hwdata(s_sram5_hwdata),
        .s_sram5_hrdata(s_sram5_hrdata),
        .s_sram5_hready(s_sram5_hready),
        .s_sram5_hresp(s_sram5_hresp),
        .s_sram6_haddr(s_sram6_haddr),
        .s_sram6_hwrite(s_sram6_hwrite),
        .s_sram6_htrans(s_sram6_htrans),
        .s_sram6_hsize(s_sram6_hsize),
        .s_sram6_hwdata(s_sram6_hwdata),
        .s_sram6_hrdata(s_sram6_hrdata),
        .s_sram6_hready(s_sram6_hready),
        .s_sram6_hresp(s_sram6_hresp),
        .s_sram7_haddr(s_sram7_haddr),
        .s_sram7_hwrite(s_sram7_hwrite),
        .s_sram7_htrans(s_sram7_htrans),
        .s_sram7_hsize(s_sram7_hsize),
        .s_sram7_hwdata(s_sram7_hwdata),
        .s_sram7_hrdata(s_sram7_hrdata),
        .s_sram7_hready(s_sram7_hready),
        .s_sram7_hresp(s_sram7_hresp),
        .s_dma0_haddr(s_dma0_haddr),
        .s_dma0_hwrite(s_dma0_hwrite),
        .s_dma0_htrans(s_dma0_htrans),
        .s_dma0_hsize(s_dma0_hsize),
        .s_dma0_hwdata(s_dma0_hwdata),
        .s_dma0_hrdata(s_dma0_hrdata),
        .s_dma0_hready(s_dma0_hready),
        .s_dma0_hresp(s_dma0_hresp),
        .s_psme0_haddr(s_psme0_haddr),
        .s_psme0_hwrite(s_psme0_hwrite),
        .s_psme0_htrans(s_psme0_htrans),
        .s_psme0_hsize(s_psme0_hsize),
        .s_psme0_hwdata(s_psme0_hwdata),
        .s_psme0_hrdata(s_psme0_hrdata),
        .s_psme0_hready(s_psme0_hready),
        .s_psme0_hresp(s_psme0_hresp),
        .s_psml0_haddr(s_psml0_haddr),
        .s_psml0_hwrite(s_psml0_hwrite),
        .s_psml0_htrans(s_psml0_htrans),
        .s_psml0_hsize(s_psml0_hsize),
        .s_psml0_hwdata(s_psml0_hwdata),
        .s_psml0_hrdata(s_psml0_hrdata),
        .s_psml0_hready(s_psml0_hready),
        .s_psml0_hresp(s_psml0_hresp),
        .s_psmshr0_haddr(s_psmshr0_haddr),
        .s_psmshr0_hwrite(s_psmshr0_hwrite),
        .s_psmshr0_htrans(s_psmshr0_htrans),
        .s_psmshr0_hsize(s_psmshr0_hsize),
        .s_psmshr0_hwdata(s_psmshr0_hwdata),
        .s_psmshr0_hrdata(s_psmshr0_hrdata),
        .s_psmshr0_hready(s_psmshr0_hready),
        .s_psmshr0_hresp(s_psmshr0_hresp),
        .s_gpio0_paddr(s_gpio0_paddr),
        .s_gpio0_psel(s_gpio0_psel),
        .s_gpio0_penable(s_gpio0_penable),
        .s_gpio0_pwrite(s_gpio0_pwrite),
        .s_gpio0_pwdata(s_gpio0_pwdata),
        .s_gpio0_pstrb(s_gpio0_pstrb),
        .s_gpio0_prdata(s_gpio0_prdata),
        .s_gpio0_pready(s_gpio0_pready),
        .s_gpio0_pslverr(s_gpio0_pslverr),
        .s_uart0_paddr(s_uart0_paddr),
        .s_uart0_psel(s_uart0_psel),
        .s_uart0_penable(s_uart0_penable),
        .s_uart0_pwrite(s_uart0_pwrite),
        .s_uart0_pwdata(s_uart0_pwdata),
        .s_uart0_pstrb(s_uart0_pstrb),
        .s_uart0_prdata(s_uart0_prdata),
        .s_uart0_pready(s_uart0_pready),
        .s_uart0_pslverr(s_uart0_pslverr),
        .s_uart1_paddr(s_uart1_paddr),
        .s_uart1_psel(s_uart1_psel),
        .s_uart1_penable(s_uart1_penable),
        .s_uart1_pwrite(s_uart1_pwrite),
        .s_uart1_pwdata(s_uart1_pwdata),
        .s_uart1_pstrb(s_uart1_pstrb),
        .s_uart1_prdata(s_uart1_prdata),
        .s_uart1_pready(s_uart1_pready),
        .s_uart1_pslverr(s_uart1_pslverr),
        .s_spi0_paddr(s_spi0_paddr),
        .s_spi0_psel(s_spi0_psel),
        .s_spi0_penable(s_spi0_penable),
        .s_spi0_pwrite(s_spi0_pwrite),
        .s_spi0_pwdata(s_spi0_pwdata),
        .s_spi0_pstrb(s_spi0_pstrb),
        .s_spi0_prdata(s_spi0_prdata),
        .s_spi0_pready(s_spi0_pready),
        .s_spi0_pslverr(s_spi0_pslverr),
        .s_spi1_paddr(s_spi1_paddr),
        .s_spi1_psel(s_spi1_psel),
        .s_spi1_penable(s_spi1_penable),
        .s_spi1_pwrite(s_spi1_pwrite),
        .s_spi1_pwdata(s_spi1_pwdata),
        .s_spi1_pstrb(s_spi1_pstrb),
        .s_spi1_prdata(s_spi1_prdata),
        .s_spi1_pready(s_spi1_pready),
        .s_spi1_pslverr(s_spi1_pslverr),
        .s_i2c0_paddr(s_i2c0_paddr),
        .s_i2c0_psel(s_i2c0_psel),
        .s_i2c0_penable(s_i2c0_penable),
        .s_i2c0_pwrite(s_i2c0_pwrite),
        .s_i2c0_pwdata(s_i2c0_pwdata),
        .s_i2c0_pstrb(s_i2c0_pstrb),
        .s_i2c0_prdata(s_i2c0_prdata),
        .s_i2c0_pready(s_i2c0_pready),
        .s_i2c0_pslverr(s_i2c0_pslverr),
        .s_timer0_paddr(s_timer0_paddr),
        .s_timer0_psel(s_timer0_psel),
        .s_timer0_penable(s_timer0_penable),
        .s_timer0_pwrite(s_timer0_pwrite),
        .s_timer0_pwdata(s_timer0_pwdata),
        .s_timer0_pstrb(s_timer0_pstrb),
        .s_timer0_prdata(s_timer0_prdata),
        .s_timer0_pready(s_timer0_pready),
        .s_timer0_pslverr(s_timer0_pslverr),
        .s_rcc0_paddr(s_rcc0_paddr),
        .s_rcc0_psel(s_rcc0_psel),
        .s_rcc0_penable(s_rcc0_penable),
        .s_rcc0_pwrite(s_rcc0_pwrite),
        .s_rcc0_pwdata(s_rcc0_pwdata),
        .s_rcc0_pstrb(s_rcc0_pstrb),
        .s_rcc0_prdata(s_rcc0_prdata),
        .s_rcc0_pready(s_rcc0_pready),
        .s_rcc0_pslverr(s_rcc0_pslverr),
        .s_watchdog0_paddr(s_watchdog0_paddr),
        .s_watchdog0_psel(s_watchdog0_psel),
        .s_watchdog0_penable(s_watchdog0_penable),
        .s_watchdog0_pwrite(s_watchdog0_pwrite),
        .s_watchdog0_pwdata(s_watchdog0_pwdata),
        .s_watchdog0_pstrb(s_watchdog0_pstrb),
        .s_watchdog0_prdata(s_watchdog0_prdata),
        .s_watchdog0_pready(s_watchdog0_pready),
        .s_watchdog0_pslverr(s_watchdog0_pslverr),
        .s_sysinfo0_paddr(s_sysinfo0_paddr),
        .s_sysinfo0_psel(s_sysinfo0_psel),
        .s_sysinfo0_penable(s_sysinfo0_penable),
        .s_sysinfo0_pwrite(s_sysinfo0_pwrite),
        .s_sysinfo0_pwdata(s_sysinfo0_pwdata),
        .s_sysinfo0_pstrb(s_sysinfo0_pstrb),
        .s_sysinfo0_prdata(s_sysinfo0_prdata),
        .s_sysinfo0_pready(s_sysinfo0_pready),
        .s_sysinfo0_pslverr(s_sysinfo0_pslverr),
        .s_adc0_paddr(s_adc0_paddr),
        .s_adc0_psel(s_adc0_psel),
        .s_adc0_penable(s_adc0_penable),
        .s_adc0_pwrite(s_adc0_pwrite),
        .s_adc0_pwdata(s_adc0_pwdata),
        .s_adc0_pstrb(s_adc0_pstrb),
        .s_adc0_prdata(s_adc0_prdata),
        .s_adc0_pready(s_adc0_pready),
        .s_adc0_pslverr(s_adc0_pslverr),
        .s_xip_ctrl0_paddr(s_xip_ctrl0_paddr),
        .s_xip_ctrl0_psel(s_xip_ctrl0_psel),
        .s_xip_ctrl0_penable(s_xip_ctrl0_penable),
        .s_xip_ctrl0_pwrite(s_xip_ctrl0_pwrite),
        .s_xip_ctrl0_pwdata(s_xip_ctrl0_pwdata),
        .s_xip_ctrl0_pstrb(s_xip_ctrl0_pstrb),
        .s_xip_ctrl0_prdata(s_xip_ctrl0_prdata),
        .s_xip_ctrl0_pready(s_xip_ctrl0_pready),
        .s_xip_ctrl0_pslverr(s_xip_ctrl0_pslverr),
        .s_mlacc0_paddr(s_mlacc0_paddr),
        .s_mlacc0_psel(s_mlacc0_psel),
        .s_mlacc0_penable(s_mlacc0_penable),
        .s_mlacc0_pwrite(s_mlacc0_pwrite),
        .s_mlacc0_pwdata(s_mlacc0_pwdata),
        .s_mlacc0_pstrb(s_mlacc0_pstrb),
        .s_mlacc0_prdata(s_mlacc0_prdata),
        .s_mlacc0_pready(s_mlacc0_pready),
        .s_mlacc0_pslverr(s_mlacc0_pslverr),
        .s_psmx0_paddr(s_psmx0_paddr),
        .s_psmx0_psel(s_psmx0_psel),
        .s_psmx0_penable(s_psmx0_penable),
        .s_psmx0_pwrite(s_psmx0_pwrite),
        .s_psmx0_pwdata(s_psmx0_pwdata),
        .s_psmx0_pstrb(s_psmx0_pstrb),
        .s_psmx0_prdata(s_psmx0_prdata),
        .s_psmx0_pready(s_psmx0_pready),
        .s_psmx0_pslverr(s_psmx0_pslverr),
        .s_sio0_c0_haddr(s_sio0_c0_haddr),
        .s_sio0_c0_hwrite(s_sio0_c0_hwrite),
        .s_sio0_c0_htrans(s_sio0_c0_htrans),
        .s_sio0_c0_hsize(s_sio0_c0_hsize),
        .s_sio0_c0_hwdata(s_sio0_c0_hwdata),
        .s_sio0_c0_hrdata(s_sio0_c0_hrdata),
        .s_sio0_c0_hready(s_sio0_c0_hready),
        .s_sio0_c0_hresp(s_sio0_c0_hresp),
        .s_sio0_c1_haddr(s_sio0_c1_haddr),
        .s_sio0_c1_hwrite(s_sio0_c1_hwrite),
        .s_sio0_c1_htrans(s_sio0_c1_htrans),
        .s_sio0_c1_hsize(s_sio0_c1_hsize),
        .s_sio0_c1_hwdata(s_sio0_c1_hwdata),
        .s_sio0_c1_hrdata(s_sio0_c1_hrdata),
        .s_sio0_c1_hready(s_sio0_c1_hready),
        .s_sio0_c1_hresp(s_sio0_c1_hresp),
        .fence_req_core0(fence_req_core0),
        .fence_ack_core0(fence_ack_core0),
        .rst_n_core0_fence(rst_n_core0_fence),
        .fence_req_core1(fence_req_core1),
        .fence_ack_core1(fence_ack_core1),
        .rst_n_core1_fence(rst_n_core1_fence),
        .fence_req_dma0(fence_req_dma0),
        .fence_ack_dma0(fence_ack_dma0),
        .rst_n_dma0_fence(rst_n_dma0_fence),
        .fence_req_mlacc0(fence_req_mlacc0),
        .fence_ack_mlacc0(fence_ack_mlacc0),
        .rst_n_mlacc0_fence(rst_n_mlacc0_fence)
    );
    irq_router irq0 (
        .uart0_uart_irq(uart0_uart_irq),
        .uart1_uart_irq(uart1_uart_irq),
        .spi0_spi_irq(spi0_spi_irq),
        .spi1_spi_irq(spi1_spi_irq),
        .i2c0_i2c_irq(i2c0_i2c_irq),
        .dma0_dma_irq_0(dma0_dma_irq[0]),
        .psme0_irq0(psme0_irq0),
        .psml0_irq0(psml0_irq0),
        .timer0_timer_irq_0(timer0_timer_irq[0]),
        .mlacc0_mlacc_irq(mlacc0_mlacc_irq),
        .sio0_timer_irq_c0(sio0_timer_irq_c0),
        .sio0_timer_irq_c1(sio0_timer_irq_c1),
        .dma0_dma_irq_1(dma0_dma_irq[1]),
        .dma0_dma_irq_2(dma0_dma_irq[2]),
        .dma0_dma_irq_3(dma0_dma_irq[3]),
        .dma0_dma_irq_4(dma0_dma_irq[4]),
        .dma0_dma_irq_5(dma0_dma_irq[5]),
        .dma0_dma_irq_6(dma0_dma_irq[6]),
        .dma0_dma_irq_7(dma0_dma_irq[7]),
        .sio0_fifo_irq_c0(sio0_fifo_irq_c0),
        .sio0_fifo_irq_c1(sio0_fifo_irq_c1),
        .gpio0_pad_irq_0(gpio0_pad_irq[0]),
        .gpio0_pad_irq_1(gpio0_pad_irq[1]),
        .gpio0_pad_irq_2(gpio0_pad_irq[2]),
        .gpio0_pad_irq_3(gpio0_pad_irq[3]),
        .gpio0_pad_irq_4(gpio0_pad_irq[4]),
        .gpio0_pad_irq_5(gpio0_pad_irq[5]),
        .gpio0_pad_irq_6(gpio0_pad_irq[6]),
        .gpio0_pad_irq_7(gpio0_pad_irq[7]),
        .gpio0_pad_irq_8(gpio0_pad_irq[8]),
        .gpio0_pad_irq_9(gpio0_pad_irq[9]),
        .gpio0_pad_irq_10(gpio0_pad_irq[10]),
        .gpio0_pad_irq_11(gpio0_pad_irq[11]),
        .gpio0_pad_irq_12(gpio0_pad_irq[12]),
        .gpio0_pad_irq_13(gpio0_pad_irq[13]),
        .gpio0_pad_irq_14(gpio0_pad_irq[14]),
        .gpio0_pad_irq_19(gpio0_pad_irq[19]),
        .gpio0_pad_irq_20(gpio0_pad_irq[20]),
        .gpio0_pad_irq_21(gpio0_pad_irq[21]),
        .gpio0_pad_irq_22(gpio0_pad_irq[22]),
        .gpio0_pad_irq_23(gpio0_pad_irq[23]),
        .gpio0_pad_irq_24(gpio0_pad_irq[24]),
        .gpio0_pad_irq_25(gpio0_pad_irq[25]),
        .gpio0_pad_irq_26(gpio0_pad_irq[26]),
        .gpio0_pad_irq_27(gpio0_pad_irq[27]),
        .gpio0_pad_irq_28(gpio0_pad_irq[28]),
        .gpio0_pad_irq_29(gpio0_pad_irq[29]),
        .gpio0_pad_irq_30(gpio0_pad_irq[30]),
        .gpio0_pad_irq_31(gpio0_pad_irq[31]),
        .gpio0_pad_irq_32(gpio0_pad_irq[32]),
        .gpio0_pad_irq_33(gpio0_pad_irq[33]),
        .gpio0_pad_irq_34(gpio0_pad_irq[34]),
        .gpio0_pad_irq_35(gpio0_pad_irq[35]),
        .gpio0_pad_irq_36(gpio0_pad_irq[36]),
        .gpio0_pad_irq_37(gpio0_pad_irq[37]),
        .gpio0_pad_irq_43(gpio0_pad_irq[43]),
        .timer0_timer_irq_1(timer0_timer_irq[1]),
        .timer0_timer_irq_2(timer0_timer_irq[2]),
        .timer0_timer_irq_3(timer0_timer_irq[3]),
        .timer0_timer_irq_4(timer0_timer_irq[4]),
        .timer0_timer_irq_5(timer0_timer_irq[5]),
        .timer0_timer_irq_6(timer0_timer_irq[6]),
        .timer0_timer_irq_7(timer0_timer_irq[7]),
        .watchdog0_wdog_irq(watchdog0_wdog_irq),
        .rcc0_lost_clk_0(rcc0_lost_clk[0]),
        .rcc0_lost_clk_1(rcc0_lost_clk[1]),
        .rcc0_meas_done(rcc0_meas_done),
        .adc0_adc_irq_0(adc0_adc_irq[0]),
        .adc0_adc_irq_1(adc0_adc_irq[1]),
        .adc0_adc_irq_2(adc0_adc_irq[2]),
        .psme0_irq1(psme0_irq1),
        .psml0_irq1(psml0_irq1),
        .psmshr0_shr_irq(psmshr0_shr_irq),
        .rcc0_ready_clk_0(rcc0_ready_clk[0]),
        .rcc0_ready_clk_1(rcc0_ready_clk[1]),
        .core0_irq(core0_irq),
        .core1_irq(core1_irq)
    );

    // hw-proj: GENERATE END

endmodule
