// hw-proj: GENERATE HEADER BEGIN
module crossbar_central (
    input  wire clk,
    input  wire rst_n,

    // master core0.data (hazard3_cpu_2port)
    input  wire [31:0] m_core0_data_haddr,
    input  wire m_core0_data_hwrite,
    input  wire [1:0] m_core0_data_htrans,
    input  wire [2:0] m_core0_data_hsize,
    input  wire [31:0] m_core0_data_hwdata,
    output wire [31:0] m_core0_data_hrdata,
    output wire m_core0_data_hready,
    output wire m_core0_data_hresp,
    input  wire m_core0_data_hexcl,
    output wire m_core0_data_hexokay,

    // master core1.data (hazard3_cpu_2port)
    input  wire [31:0] m_core1_data_haddr,
    input  wire m_core1_data_hwrite,
    input  wire [1:0] m_core1_data_htrans,
    input  wire [2:0] m_core1_data_hsize,
    input  wire [31:0] m_core1_data_hwdata,
    output wire [31:0] m_core1_data_hrdata,
    output wire m_core1_data_hready,
    output wire m_core1_data_hresp,
    input  wire m_core1_data_hexcl,
    output wire m_core1_data_hexokay,

    // master core0.instruction (hazard3_cpu_2port)
    input  wire [31:0] m_core0_instruction_haddr,
    input  wire m_core0_instruction_hwrite,
    input  wire [1:0] m_core0_instruction_htrans,
    input  wire [2:0] m_core0_instruction_hsize,
    input  wire [31:0] m_core0_instruction_hwdata,
    output wire [31:0] m_core0_instruction_hrdata,
    output wire m_core0_instruction_hready,
    output wire m_core0_instruction_hresp,

    // master core1.instruction (hazard3_cpu_2port)
    input  wire [31:0] m_core1_instruction_haddr,
    input  wire m_core1_instruction_hwrite,
    input  wire [1:0] m_core1_instruction_htrans,
    input  wire [2:0] m_core1_instruction_hsize,
    input  wire [31:0] m_core1_instruction_hwdata,
    output wire [31:0] m_core1_instruction_hrdata,
    output wire m_core1_instruction_hready,
    output wire m_core1_instruction_hresp,

    // master dma0.mem (dma)
    input  wire [31:0] m_dma0_mem_haddr,
    input  wire m_dma0_mem_hwrite,
    input  wire [1:0] m_dma0_mem_htrans,
    input  wire [2:0] m_dma0_mem_hsize,
    input  wire [31:0] m_dma0_mem_hwdata,
    output wire [31:0] m_dma0_mem_hrdata,
    output wire m_dma0_mem_hready,
    output wire m_dma0_mem_hresp,

    // master mlacc0.mem (mlacc)
    input  wire [31:0] m_mlacc0_mem_haddr,
    input  wire m_mlacc0_mem_hwrite,
    input  wire [1:0] m_mlacc0_mem_htrans,
    input  wire [2:0] m_mlacc0_mem_hsize,
    input  wire [31:0] m_mlacc0_mem_hwdata,
    output wire [31:0] m_mlacc0_mem_hrdata,
    output wire m_mlacc0_mem_hready,
    output wire m_mlacc0_mem_hresp,

    // master sba0.mem (hazard3_sbus_to_ahb)
    input  wire [31:0] m_sba0_mem_haddr,
    input  wire m_sba0_mem_hwrite,
    input  wire [1:0] m_sba0_mem_htrans,
    input  wire [2:0] m_sba0_mem_hsize,
    input  wire [31:0] m_sba0_mem_hwdata,
    output wire [31:0] m_sba0_mem_hrdata,
    output wire m_sba0_mem_hready,
    output wire m_sba0_mem_hresp,

    // slave rom0 (ahb_rom) 0x0 + 0x1000
    output wire [31:0] s_rom0_haddr,
    output wire s_rom0_hwrite,
    output wire [1:0] s_rom0_htrans,
    output wire [2:0] s_rom0_hsize,
    output wire [31:0] s_rom0_hwdata,
    input  wire [31:0] s_rom0_hrdata,
    input  wire s_rom0_hready,
    input  wire s_rom0_hresp,

    // slave xip (xip_flash) 0x10000000 + 0x1000000
    output wire [31:0] s_xip_haddr,
    output wire s_xip_hwrite,
    output wire [1:0] s_xip_htrans,
    output wire [2:0] s_xip_hsize,
    output wire [31:0] s_xip_hwdata,
    input  wire [31:0] s_xip_hrdata,
    input  wire s_xip_hready,
    input  wire s_xip_hresp,

    // slave sram0 (sram_bank) 0x20000000 + 0x2000
    output wire [31:0] s_sram0_haddr,
    output wire s_sram0_hwrite,
    output wire [1:0] s_sram0_htrans,
    output wire [2:0] s_sram0_hsize,
    output wire [31:0] s_sram0_hwdata,
    input  wire [31:0] s_sram0_hrdata,
    input  wire s_sram0_hready,
    input  wire s_sram0_hresp,

    // slave sram1 (sram_bank) 0x20002000 + 0x2000
    output wire [31:0] s_sram1_haddr,
    output wire s_sram1_hwrite,
    output wire [1:0] s_sram1_htrans,
    output wire [2:0] s_sram1_hsize,
    output wire [31:0] s_sram1_hwdata,
    input  wire [31:0] s_sram1_hrdata,
    input  wire s_sram1_hready,
    input  wire s_sram1_hresp,

    // slave sram2 (sram_bank) 0x20004000 + 0x2000
    output wire [31:0] s_sram2_haddr,
    output wire s_sram2_hwrite,
    output wire [1:0] s_sram2_htrans,
    output wire [2:0] s_sram2_hsize,
    output wire [31:0] s_sram2_hwdata,
    input  wire [31:0] s_sram2_hrdata,
    input  wire s_sram2_hready,
    input  wire s_sram2_hresp,

    // slave sram3 (sram_bank) 0x20006000 + 0x2000
    output wire [31:0] s_sram3_haddr,
    output wire s_sram3_hwrite,
    output wire [1:0] s_sram3_htrans,
    output wire [2:0] s_sram3_hsize,
    output wire [31:0] s_sram3_hwdata,
    input  wire [31:0] s_sram3_hrdata,
    input  wire s_sram3_hready,
    input  wire s_sram3_hresp,

    // slave sram4 (sram_bank) 0x20008000 + 0x2000
    output wire [31:0] s_sram4_haddr,
    output wire s_sram4_hwrite,
    output wire [1:0] s_sram4_htrans,
    output wire [2:0] s_sram4_hsize,
    output wire [31:0] s_sram4_hwdata,
    input  wire [31:0] s_sram4_hrdata,
    input  wire s_sram4_hready,
    input  wire s_sram4_hresp,

    // slave sram5 (sram_bank) 0x2000A000 + 0x2000
    output wire [31:0] s_sram5_haddr,
    output wire s_sram5_hwrite,
    output wire [1:0] s_sram5_htrans,
    output wire [2:0] s_sram5_hsize,
    output wire [31:0] s_sram5_hwdata,
    input  wire [31:0] s_sram5_hrdata,
    input  wire s_sram5_hready,
    input  wire s_sram5_hresp,

    // slave sram6 (sram_bank) 0x2000C000 + 0x2000
    output wire [31:0] s_sram6_haddr,
    output wire s_sram6_hwrite,
    output wire [1:0] s_sram6_htrans,
    output wire [2:0] s_sram6_hsize,
    output wire [31:0] s_sram6_hwdata,
    input  wire [31:0] s_sram6_hrdata,
    input  wire s_sram6_hready,
    input  wire s_sram6_hresp,

    // slave sram7 (sram_bank) 0x2000E000 + 0x2000
    output wire [31:0] s_sram7_haddr,
    output wire s_sram7_hwrite,
    output wire [1:0] s_sram7_htrans,
    output wire [2:0] s_sram7_hsize,
    output wire [31:0] s_sram7_hwdata,
    input  wire [31:0] s_sram7_hrdata,
    input  wire s_sram7_hready,
    input  wire s_sram7_hresp,

    // slave dma0 (dma) 0x50000000 + 0x4000
    output wire [31:0] s_dma0_haddr,
    output wire s_dma0_hwrite,
    output wire [1:0] s_dma0_htrans,
    output wire [2:0] s_dma0_hsize,
    output wire [31:0] s_dma0_hwdata,
    input  wire [31:0] s_dma0_hrdata,
    input  wire s_dma0_hready,
    input  wire s_dma0_hresp,

    // slave psme0 (psm_e) 0x50200000 + 0x1000
    output wire [31:0] s_psme0_haddr,
    output wire s_psme0_hwrite,
    output wire [1:0] s_psme0_htrans,
    output wire [2:0] s_psme0_hsize,
    output wire [31:0] s_psme0_hwdata,
    input  wire [31:0] s_psme0_hrdata,
    input  wire s_psme0_hready,
    input  wire s_psme0_hresp,

    // slave psml0 (psm_l) 0x50300000 + 0x1000
    output wire [31:0] s_psml0_haddr,
    output wire s_psml0_hwrite,
    output wire [1:0] s_psml0_htrans,
    output wire [2:0] s_psml0_hsize,
    output wire [31:0] s_psml0_hwdata,
    input  wire [31:0] s_psml0_hrdata,
    input  wire s_psml0_hready,
    input  wire s_psml0_hresp,

    // slave psmshr0 (psm_shr) 0x50500000 + 0x1000
    output wire [31:0] s_psmshr0_haddr,
    output wire s_psmshr0_hwrite,
    output wire [1:0] s_psmshr0_htrans,
    output wire [2:0] s_psmshr0_hsize,
    output wire [31:0] s_psmshr0_hwdata,
    input  wire [31:0] s_psmshr0_hrdata,
    input  wire s_psmshr0_hready,
    input  wire s_psmshr0_hresp,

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
    input  wire s_psmx0_pslverr,

    // slave sio0.c0 (sio) 0xD0000000 + 0x1000
    output wire [31:0] s_sio0_c0_haddr,
    output wire s_sio0_c0_hwrite,
    output wire [1:0] s_sio0_c0_htrans,
    output wire [2:0] s_sio0_c0_hsize,
    output wire [31:0] s_sio0_c0_hwdata,
    input  wire [31:0] s_sio0_c0_hrdata,
    input  wire s_sio0_c0_hready,
    input  wire s_sio0_c0_hresp,

    // slave sio0.c1 (sio) 0xD0000000 + 0x1000
    output wire [31:0] s_sio0_c1_haddr,
    output wire s_sio0_c1_hwrite,
    output wire [1:0] s_sio0_c1_htrans,
    output wire [2:0] s_sio0_c1_hsize,
    output wire [31:0] s_sio0_c1_hwdata,
    input  wire [31:0] s_sio0_c1_hrdata,
    input  wire s_sio0_c1_hready,
    input  wire s_sio0_c1_hresp,

    // master reset fence (adr/master-reset-fence/), one set per fenced unit: fence_req_<unit> and rst_n_<unit>_fence (the unit's reset copy for the fences) from the controller, fence_ack_<unit> back
    input  wire fence_req_core0,
    output wire fence_ack_core0,
    input  wire rst_n_core0_fence,
    input  wire fence_req_core1,
    output wire fence_ack_core1,
    input  wire rst_n_core1_fence,
    input  wire fence_req_dma0,
    output wire fence_ack_dma0,
    input  wire rst_n_dma0_fence,
    input  wire fence_req_mlacc0,
    output wire fence_ack_mlacc0,
    input  wire rst_n_mlacc0_fence
);
// hw-proj: GENERATE HEADER END

    // hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    wire [31:0]      pc_sba0_mem_haddr;                     // protocol completer of sba0.mem: downstream side
    wire             pc_sba0_mem_hwrite;
    wire [1:0]       pc_sba0_mem_htrans;
    wire [2:0]       pc_sba0_mem_hsize;
    wire [31:0]      pc_sba0_mem_hwdata;
    wire [31:0]      pc_sba0_mem_hrdata;
    wire             pc_sba0_mem_hready;
    wire             pc_sba0_mem_hresp;
    wire             pc_sba0_mem_drop;                      // protocol completer of sba0.mem: it dropped a transfer that waited for ready (illegal: fence)
    wire [31:0]      pf_core0_data_haddr;                   // port fence of core0.data: crossbar side
    wire             pf_core0_data_hwrite;
    wire [1:0]       pf_core0_data_htrans;
    wire [2:0]       pf_core0_data_hsize;
    wire [31:0]      pf_core0_data_hwdata;
    wire [31:0]      pf_core0_data_hrdata;
    wire             pf_core0_data_hready;
    wire             pf_core0_data_hresp;
    wire             pf_core0_data_hexcl;
    wire             pf_core0_data_hexokay;
    wire [31:0]      pf_core1_data_haddr;                   // port fence of core1.data: crossbar side
    wire             pf_core1_data_hwrite;
    wire [1:0]       pf_core1_data_htrans;
    wire [2:0]       pf_core1_data_hsize;
    wire [31:0]      pf_core1_data_hwdata;
    wire [31:0]      pf_core1_data_hrdata;
    wire             pf_core1_data_hready;
    wire             pf_core1_data_hresp;
    wire             pf_core1_data_hexcl;
    wire             pf_core1_data_hexokay;
    wire [31:0]      pf_core0_instruction_haddr;            // port fence of core0.instruction: crossbar side
    wire             pf_core0_instruction_hwrite;
    wire [1:0]       pf_core0_instruction_htrans;
    wire [2:0]       pf_core0_instruction_hsize;
    wire [31:0]      pf_core0_instruction_hwdata;
    wire [31:0]      pf_core0_instruction_hrdata;
    wire             pf_core0_instruction_hready;
    wire             pf_core0_instruction_hresp;
    wire [31:0]      pf_core1_instruction_haddr;            // port fence of core1.instruction: crossbar side
    wire             pf_core1_instruction_hwrite;
    wire [1:0]       pf_core1_instruction_htrans;
    wire [2:0]       pf_core1_instruction_hsize;
    wire [31:0]      pf_core1_instruction_hwdata;
    wire [31:0]      pf_core1_instruction_hrdata;
    wire             pf_core1_instruction_hready;
    wire             pf_core1_instruction_hresp;
    wire [31:0]      pf_dma0_mem_haddr;                     // port fence of dma0.mem: crossbar side
    wire             pf_dma0_mem_hwrite;
    wire [1:0]       pf_dma0_mem_htrans;
    wire [2:0]       pf_dma0_mem_hsize;
    wire [31:0]      pf_dma0_mem_hwdata;
    wire [31:0]      pf_dma0_mem_hrdata;
    wire             pf_dma0_mem_hready;
    wire             pf_dma0_mem_hresp;
    wire [31:0]      pf_mlacc0_mem_haddr;                   // port fence of mlacc0.mem: crossbar side
    wire             pf_mlacc0_mem_hwrite;
    wire [1:0]       pf_mlacc0_mem_htrans;
    wire [2:0]       pf_mlacc0_mem_hsize;
    wire [31:0]      pf_mlacc0_mem_hwdata;
    wire [31:0]      pf_mlacc0_mem_hrdata;
    wire             pf_mlacc0_mem_hready;
    wire             pf_mlacc0_mem_hresp;
    wire [1:0][31:0] spl_core0_data_haddr;
    wire [1:0]       spl_core0_data_hwrite;
    wire [1:0][1:0]  spl_core0_data_htrans;
    wire [1:0][2:0]  spl_core0_data_hsize;
    wire [1:0][31:0] spl_core0_data_hwdata;
    wire [1:0][31:0] spl_core0_data_hrdata;
    wire [1:0]       spl_core0_data_hready;
    wire [1:0]       spl_core0_data_hresp;
    wire [1:0]       spl_core0_data_hexcl;
    wire [1:0]       spl_core0_data_hexokay;
    wire [1:0][31:0] spl_core1_data_haddr;
    wire [1:0]       spl_core1_data_hwrite;
    wire [1:0][1:0]  spl_core1_data_htrans;
    wire [1:0][2:0]  spl_core1_data_hsize;
    wire [1:0][31:0] spl_core1_data_hwdata;
    wire [1:0][31:0] spl_core1_data_hrdata;
    wire [1:0]       spl_core1_data_hready;
    wire [1:0]       spl_core1_data_hresp;
    wire [1:0]       spl_core1_data_hexcl;
    wire [1:0]       spl_core1_data_hexokay;
    wire [31:0]      l_main_crossbar_periph_haddr;          // link: bus main_crossbar to bus periph
    wire             l_main_crossbar_periph_hwrite;
    wire [1:0]       l_main_crossbar_periph_htrans;
    wire [2:0]       l_main_crossbar_periph_hsize;
    wire [31:0]      l_main_crossbar_periph_hwdata;
    wire [31:0]      l_main_crossbar_periph_hrdata;
    wire             l_main_crossbar_periph_hready;
    wire             l_main_crossbar_periph_hresp;
    wire             fack_main_crossbar_core0_data;         // answer of the decoder of core0.data on bus main_crossbar
    wire             fack_main_crossbar_core1_data;         // answer of the decoder of core1.data on bus main_crossbar
    wire             fack_main_crossbar_core0_instruction;  // answer of the decoder of core0.instruction on bus main_crossbar
    wire             fack_main_crossbar_core1_instruction;  // answer of the decoder of core1.instruction on bus main_crossbar
    wire             fack_main_crossbar_dma0_mem;           // answer of the decoder of dma0.mem on bus main_crossbar
    wire             fack_main_crossbar_mlacc0_mem;         // answer of the decoder of mlacc0.mem on bus main_crossbar
    wire             fack_sio_bus_core0_data;               // answer of the decoder of core0.data on bus sio_bus
    wire             fack_sio_bus_core1_data;               // answer of the decoder of core1.data on bus sio_bus

    // Module instances
    // Protocol completers: one per master port whose module spec says illegal: complete (adr/port-completer/)
    sba0_mem_port_completer u_pc_sba0_mem (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(m_sba0_mem_haddr),
        .m_hwrite(m_sba0_mem_hwrite),
        .m_htrans(m_sba0_mem_htrans),
        .m_hsize(m_sba0_mem_hsize),
        .m_hwdata(m_sba0_mem_hwdata),
        .m_hrdata(m_sba0_mem_hrdata),
        .m_hready(m_sba0_mem_hready),
        .m_hresp(m_sba0_mem_hresp),
        .s_haddr(pc_sba0_mem_haddr),
        .s_hwrite(pc_sba0_mem_hwrite),
        .s_htrans(pc_sba0_mem_htrans),
        .s_hsize(pc_sba0_mem_hsize),
        .s_hwdata(pc_sba0_mem_hwdata),
        .s_hrdata(pc_sba0_mem_hrdata),
        .s_hready(pc_sba0_mem_hready),
        .s_hresp(pc_sba0_mem_hresp),
        .drop(pc_sba0_mem_drop)
    );

    // Port fences: one per master port of a fenced unit (adr/master-reset-fence/)
    core0_data_port_fence u_pf_core0_data (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(m_core0_data_haddr),
        .m_hwrite(m_core0_data_hwrite),
        .m_htrans(m_core0_data_htrans),
        .m_hsize(m_core0_data_hsize),
        .m_hwdata(m_core0_data_hwdata),
        .m_hrdata(m_core0_data_hrdata),
        .m_hready(m_core0_data_hready),
        .m_hresp(m_core0_data_hresp),
        .m_hexcl(m_core0_data_hexcl),
        .m_hexokay(m_core0_data_hexokay),
        .s_haddr(pf_core0_data_haddr),
        .s_hwrite(pf_core0_data_hwrite),
        .s_htrans(pf_core0_data_htrans),
        .s_hsize(pf_core0_data_hsize),
        .s_hwdata(pf_core0_data_hwdata),
        .s_hrdata(pf_core0_data_hrdata),
        .s_hready(pf_core0_data_hready),
        .s_hresp(pf_core0_data_hresp),
        .s_hexcl(pf_core0_data_hexcl),
        .s_hexokay(pf_core0_data_hexokay),
        .fence(fence_req_core0),
        .mst_rst_n(rst_n_core0_fence)
    );
    core1_data_port_fence u_pf_core1_data (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(m_core1_data_haddr),
        .m_hwrite(m_core1_data_hwrite),
        .m_htrans(m_core1_data_htrans),
        .m_hsize(m_core1_data_hsize),
        .m_hwdata(m_core1_data_hwdata),
        .m_hrdata(m_core1_data_hrdata),
        .m_hready(m_core1_data_hready),
        .m_hresp(m_core1_data_hresp),
        .m_hexcl(m_core1_data_hexcl),
        .m_hexokay(m_core1_data_hexokay),
        .s_haddr(pf_core1_data_haddr),
        .s_hwrite(pf_core1_data_hwrite),
        .s_htrans(pf_core1_data_htrans),
        .s_hsize(pf_core1_data_hsize),
        .s_hwdata(pf_core1_data_hwdata),
        .s_hrdata(pf_core1_data_hrdata),
        .s_hready(pf_core1_data_hready),
        .s_hresp(pf_core1_data_hresp),
        .s_hexcl(pf_core1_data_hexcl),
        .s_hexokay(pf_core1_data_hexokay),
        .fence(fence_req_core1),
        .mst_rst_n(rst_n_core1_fence)
    );
    core0_instruction_port_fence u_pf_core0_instruction (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(m_core0_instruction_haddr),
        .m_hwrite(m_core0_instruction_hwrite),
        .m_htrans(m_core0_instruction_htrans),
        .m_hsize(m_core0_instruction_hsize),
        .m_hwdata(m_core0_instruction_hwdata),
        .m_hrdata(m_core0_instruction_hrdata),
        .m_hready(m_core0_instruction_hready),
        .m_hresp(m_core0_instruction_hresp),
        .s_haddr(pf_core0_instruction_haddr),
        .s_hwrite(pf_core0_instruction_hwrite),
        .s_htrans(pf_core0_instruction_htrans),
        .s_hsize(pf_core0_instruction_hsize),
        .s_hwdata(pf_core0_instruction_hwdata),
        .s_hrdata(pf_core0_instruction_hrdata),
        .s_hready(pf_core0_instruction_hready),
        .s_hresp(pf_core0_instruction_hresp),
        .fence(fence_req_core0),
        .mst_rst_n(rst_n_core0_fence)
    );
    core1_instruction_port_fence u_pf_core1_instruction (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(m_core1_instruction_haddr),
        .m_hwrite(m_core1_instruction_hwrite),
        .m_htrans(m_core1_instruction_htrans),
        .m_hsize(m_core1_instruction_hsize),
        .m_hwdata(m_core1_instruction_hwdata),
        .m_hrdata(m_core1_instruction_hrdata),
        .m_hready(m_core1_instruction_hready),
        .m_hresp(m_core1_instruction_hresp),
        .s_haddr(pf_core1_instruction_haddr),
        .s_hwrite(pf_core1_instruction_hwrite),
        .s_htrans(pf_core1_instruction_htrans),
        .s_hsize(pf_core1_instruction_hsize),
        .s_hwdata(pf_core1_instruction_hwdata),
        .s_hrdata(pf_core1_instruction_hrdata),
        .s_hready(pf_core1_instruction_hready),
        .s_hresp(pf_core1_instruction_hresp),
        .fence(fence_req_core1),
        .mst_rst_n(rst_n_core1_fence)
    );
    dma0_mem_port_fence u_pf_dma0_mem (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(m_dma0_mem_haddr),
        .m_hwrite(m_dma0_mem_hwrite),
        .m_htrans(m_dma0_mem_htrans),
        .m_hsize(m_dma0_mem_hsize),
        .m_hwdata(m_dma0_mem_hwdata),
        .m_hrdata(m_dma0_mem_hrdata),
        .m_hready(m_dma0_mem_hready),
        .m_hresp(m_dma0_mem_hresp),
        .s_haddr(pf_dma0_mem_haddr),
        .s_hwrite(pf_dma0_mem_hwrite),
        .s_htrans(pf_dma0_mem_htrans),
        .s_hsize(pf_dma0_mem_hsize),
        .s_hwdata(pf_dma0_mem_hwdata),
        .s_hrdata(pf_dma0_mem_hrdata),
        .s_hready(pf_dma0_mem_hready),
        .s_hresp(pf_dma0_mem_hresp),
        .fence(fence_req_dma0),
        .mst_rst_n(rst_n_dma0_fence)
    );
    mlacc0_mem_port_fence u_pf_mlacc0_mem (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(m_mlacc0_mem_haddr),
        .m_hwrite(m_mlacc0_mem_hwrite),
        .m_htrans(m_mlacc0_mem_htrans),
        .m_hsize(m_mlacc0_mem_hsize),
        .m_hwdata(m_mlacc0_mem_hwdata),
        .m_hrdata(m_mlacc0_mem_hrdata),
        .m_hready(m_mlacc0_mem_hready),
        .m_hresp(m_mlacc0_mem_hresp),
        .s_haddr(pf_mlacc0_mem_haddr),
        .s_hwrite(pf_mlacc0_mem_hwrite),
        .s_htrans(pf_mlacc0_mem_htrans),
        .s_hsize(pf_mlacc0_mem_hsize),
        .s_hwdata(pf_mlacc0_mem_hwdata),
        .s_hrdata(pf_mlacc0_mem_hrdata),
        .s_hready(pf_mlacc0_mem_hready),
        .s_hresp(pf_mlacc0_mem_hresp),
        .fence(fence_req_mlacc0),
        .mst_rst_n(rst_n_mlacc0_fence)
    );

    // Splitters: one per master port on several buses
    core0_data_splitter u_spl_core0_data (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(pf_core0_data_haddr),
        .m_hwrite(pf_core0_data_hwrite),
        .m_htrans(pf_core0_data_htrans),
        .m_hsize(pf_core0_data_hsize),
        .m_hwdata(pf_core0_data_hwdata),
        .m_hrdata(pf_core0_data_hrdata),
        .m_hready(pf_core0_data_hready),
        .m_hresp(pf_core0_data_hresp),
        .m_hexcl(pf_core0_data_hexcl),
        .m_hexokay(pf_core0_data_hexokay),
        .s_haddr(spl_core0_data_haddr),
        .s_hwrite(spl_core0_data_hwrite),
        .s_htrans(spl_core0_data_htrans),
        .s_hsize(spl_core0_data_hsize),
        .s_hwdata(spl_core0_data_hwdata),
        .s_hrdata(spl_core0_data_hrdata),
        .s_hready(spl_core0_data_hready),
        .s_hresp(spl_core0_data_hresp),
        .s_hexcl(spl_core0_data_hexcl),
        .s_hexokay(spl_core0_data_hexokay)
    );
    core1_data_splitter u_spl_core1_data (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(pf_core1_data_haddr),
        .m_hwrite(pf_core1_data_hwrite),
        .m_htrans(pf_core1_data_htrans),
        .m_hsize(pf_core1_data_hsize),
        .m_hwdata(pf_core1_data_hwdata),
        .m_hrdata(pf_core1_data_hrdata),
        .m_hready(pf_core1_data_hready),
        .m_hresp(pf_core1_data_hresp),
        .m_hexcl(pf_core1_data_hexcl),
        .m_hexokay(pf_core1_data_hexokay),
        .s_haddr(spl_core1_data_haddr),
        .s_hwrite(spl_core1_data_hwrite),
        .s_htrans(spl_core1_data_htrans),
        .s_hsize(spl_core1_data_hsize),
        .s_hwdata(spl_core1_data_hwdata),
        .s_hrdata(spl_core1_data_hrdata),
        .s_hready(spl_core1_data_hready),
        .s_hresp(spl_core1_data_hresp),
        .s_hexcl(spl_core1_data_hexcl),
        .s_hexokay(spl_core1_data_hexokay)
    );

    // Buses
    main_crossbar u_main_crossbar (
        .clk(clk),
        .rst_n(rst_n),
        .m_core0_data_haddr(spl_core0_data_haddr[0]),
        .m_core0_data_hwrite(spl_core0_data_hwrite[0]),
        .m_core0_data_htrans(spl_core0_data_htrans[0]),
        .m_core0_data_hsize(spl_core0_data_hsize[0]),
        .m_core0_data_hwdata(spl_core0_data_hwdata[0]),
        .m_core0_data_hrdata(spl_core0_data_hrdata[0]),
        .m_core0_data_hready(spl_core0_data_hready[0]),
        .m_core0_data_hresp(spl_core0_data_hresp[0]),
        .m_core0_data_hexcl(spl_core0_data_hexcl[0]),
        .m_core0_data_hexokay(spl_core0_data_hexokay[0]),
        .m_core1_data_haddr(spl_core1_data_haddr[0]),
        .m_core1_data_hwrite(spl_core1_data_hwrite[0]),
        .m_core1_data_htrans(spl_core1_data_htrans[0]),
        .m_core1_data_hsize(spl_core1_data_hsize[0]),
        .m_core1_data_hwdata(spl_core1_data_hwdata[0]),
        .m_core1_data_hrdata(spl_core1_data_hrdata[0]),
        .m_core1_data_hready(spl_core1_data_hready[0]),
        .m_core1_data_hresp(spl_core1_data_hresp[0]),
        .m_core1_data_hexcl(spl_core1_data_hexcl[0]),
        .m_core1_data_hexokay(spl_core1_data_hexokay[0]),
        .m_core0_instruction_haddr(pf_core0_instruction_haddr),
        .m_core0_instruction_hwrite(pf_core0_instruction_hwrite),
        .m_core0_instruction_htrans(pf_core0_instruction_htrans),
        .m_core0_instruction_hsize(pf_core0_instruction_hsize),
        .m_core0_instruction_hwdata(pf_core0_instruction_hwdata),
        .m_core0_instruction_hrdata(pf_core0_instruction_hrdata),
        .m_core0_instruction_hready(pf_core0_instruction_hready),
        .m_core0_instruction_hresp(pf_core0_instruction_hresp),
        .m_core1_instruction_haddr(pf_core1_instruction_haddr),
        .m_core1_instruction_hwrite(pf_core1_instruction_hwrite),
        .m_core1_instruction_htrans(pf_core1_instruction_htrans),
        .m_core1_instruction_hsize(pf_core1_instruction_hsize),
        .m_core1_instruction_hwdata(pf_core1_instruction_hwdata),
        .m_core1_instruction_hrdata(pf_core1_instruction_hrdata),
        .m_core1_instruction_hready(pf_core1_instruction_hready),
        .m_core1_instruction_hresp(pf_core1_instruction_hresp),
        .m_dma0_mem_haddr(pf_dma0_mem_haddr),
        .m_dma0_mem_hwrite(pf_dma0_mem_hwrite),
        .m_dma0_mem_htrans(pf_dma0_mem_htrans),
        .m_dma0_mem_hsize(pf_dma0_mem_hsize),
        .m_dma0_mem_hwdata(pf_dma0_mem_hwdata),
        .m_dma0_mem_hrdata(pf_dma0_mem_hrdata),
        .m_dma0_mem_hready(pf_dma0_mem_hready),
        .m_dma0_mem_hresp(pf_dma0_mem_hresp),
        .m_mlacc0_mem_haddr(pf_mlacc0_mem_haddr),
        .m_mlacc0_mem_hwrite(pf_mlacc0_mem_hwrite),
        .m_mlacc0_mem_htrans(pf_mlacc0_mem_htrans),
        .m_mlacc0_mem_hsize(pf_mlacc0_mem_hsize),
        .m_mlacc0_mem_hwdata(pf_mlacc0_mem_hwdata),
        .m_mlacc0_mem_hrdata(pf_mlacc0_mem_hrdata),
        .m_mlacc0_mem_hready(pf_mlacc0_mem_hready),
        .m_mlacc0_mem_hresp(pf_mlacc0_mem_hresp),
        .m_sba0_mem_haddr(pc_sba0_mem_haddr),
        .m_sba0_mem_hwrite(pc_sba0_mem_hwrite),
        .m_sba0_mem_htrans(pc_sba0_mem_htrans),
        .m_sba0_mem_hsize(pc_sba0_mem_hsize),
        .m_sba0_mem_hwdata(pc_sba0_mem_hwdata),
        .m_sba0_mem_hrdata(pc_sba0_mem_hrdata),
        .m_sba0_mem_hready(pc_sba0_mem_hready),
        .m_sba0_mem_hresp(pc_sba0_mem_hresp),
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
        .s_periph_haddr(l_main_crossbar_periph_haddr),
        .s_periph_hwrite(l_main_crossbar_periph_hwrite),
        .s_periph_htrans(l_main_crossbar_periph_htrans),
        .s_periph_hsize(l_main_crossbar_periph_hsize),
        .s_periph_hwdata(l_main_crossbar_periph_hwdata),
        .s_periph_hrdata(l_main_crossbar_periph_hrdata),
        .s_periph_hready(l_main_crossbar_periph_hready),
        .s_periph_hresp(l_main_crossbar_periph_hresp),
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
        .fence_core0_data(fence_req_core0),
        .fence_ack_core0_data(fack_main_crossbar_core0_data),
        .fence_core1_data(fence_req_core1),
        .fence_ack_core1_data(fack_main_crossbar_core1_data),
        .fence_core0_instruction(fence_req_core0),
        .fence_ack_core0_instruction(fack_main_crossbar_core0_instruction),
        .fence_core1_instruction(fence_req_core1),
        .fence_ack_core1_instruction(fack_main_crossbar_core1_instruction),
        .fence_dma0_mem(fence_req_dma0),
        .fence_ack_dma0_mem(fack_main_crossbar_dma0_mem),
        .fence_mlacc0_mem(fence_req_mlacc0),
        .fence_ack_mlacc0_mem(fack_main_crossbar_mlacc0_mem)
    );
    periph u_periph (
        .clk(clk),
        .rst_n(rst_n),
        .m_main_crossbar_haddr(l_main_crossbar_periph_haddr),
        .m_main_crossbar_hwrite(l_main_crossbar_periph_hwrite),
        .m_main_crossbar_htrans(l_main_crossbar_periph_htrans),
        .m_main_crossbar_hsize(l_main_crossbar_periph_hsize),
        .m_main_crossbar_hwdata(l_main_crossbar_periph_hwdata),
        .m_main_crossbar_hrdata(l_main_crossbar_periph_hrdata),
        .m_main_crossbar_hready(l_main_crossbar_periph_hready),
        .m_main_crossbar_hresp(l_main_crossbar_periph_hresp),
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
        .s_psmx0_pslverr(s_psmx0_pslverr)
    );
    sio_bus u_sio_bus (
        .clk(clk),
        .rst_n(rst_n),
        .m_core0_data_haddr(spl_core0_data_haddr[1]),
        .m_core0_data_hwrite(spl_core0_data_hwrite[1]),
        .m_core0_data_htrans(spl_core0_data_htrans[1]),
        .m_core0_data_hsize(spl_core0_data_hsize[1]),
        .m_core0_data_hwdata(spl_core0_data_hwdata[1]),
        .m_core0_data_hrdata(spl_core0_data_hrdata[1]),
        .m_core0_data_hready(spl_core0_data_hready[1]),
        .m_core0_data_hresp(spl_core0_data_hresp[1]),
        .m_core1_data_haddr(spl_core1_data_haddr[1]),
        .m_core1_data_hwrite(spl_core1_data_hwrite[1]),
        .m_core1_data_htrans(spl_core1_data_htrans[1]),
        .m_core1_data_hsize(spl_core1_data_hsize[1]),
        .m_core1_data_hwdata(spl_core1_data_hwdata[1]),
        .m_core1_data_hrdata(spl_core1_data_hrdata[1]),
        .m_core1_data_hready(spl_core1_data_hready[1]),
        .m_core1_data_hresp(spl_core1_data_hresp[1]),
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
        .fence_core0_data(fence_req_core0),
        .fence_ack_core0_data(fack_sio_bus_core0_data),
        .fence_core1_data(fence_req_core1),
        .fence_ack_core1_data(fack_sio_bus_core1_data)
    );

    // Fence answers: every decoder of the unit's master ports has answered
    assign fence_ack_core0 = fack_main_crossbar_core0_data & fack_main_crossbar_core0_instruction & fack_sio_bus_core0_data;
    assign fence_ack_core1 = fack_main_crossbar_core1_data & fack_main_crossbar_core1_instruction & fack_sio_bus_core1_data;
    assign fence_ack_dma0 = fack_main_crossbar_dma0_mem;
    assign fence_ack_mlacc0 = fack_main_crossbar_mlacc0_mem;

    // Exclusive monitor: hexokay of the buses that have none is 0
    assign spl_core0_data_hexokay[1] = 1'b0;
    assign spl_core1_data_hexokay[1] = 1'b0;

    // hw-proj: GENERATE END

endmodule
