// hw-proj: GENERATE HEADER BEGIN
module main_crossbar (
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

    // slave periph (bus link) 0x40000000 + 0x80000
    output wire [31:0] s_periph_haddr,
    output wire s_periph_hwrite,
    output wire [1:0] s_periph_htrans,
    output wire [2:0] s_periph_hsize,
    output wire [31:0] s_periph_hwdata,
    input  wire [31:0] s_periph_hrdata,
    input  wire s_periph_hready,
    input  wire s_periph_hresp,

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

    // slave psml1 (psm_l) 0x50400000 + 0x1000
    output wire [31:0] s_psml1_haddr,
    output wire s_psml1_hwrite,
    output wire [1:0] s_psml1_htrans,
    output wire [2:0] s_psml1_hsize,
    output wire [31:0] s_psml1_hwdata,
    input  wire [31:0] s_psml1_hrdata,
    input  wire s_psml1_hready,
    input  wire s_psml1_hresp,

    // slave psmshr0 (psm_shr) 0x50500000 + 0x1000
    output wire [31:0] s_psmshr0_haddr,
    output wire s_psmshr0_hwrite,
    output wire [1:0] s_psmshr0_htrans,
    output wire [2:0] s_psmshr0_hsize,
    output wire [31:0] s_psmshr0_hwdata,
    input  wire [31:0] s_psmshr0_hrdata,
    input  wire s_psmshr0_hready,
    input  wire s_psmshr0_hresp,

    // master reset fence (adr/master-reset-fence/), one pair per decoder of a fenced master port
    input  wire fence_core0_data,
    output wire fence_ack_core0_data,
    input  wire fence_core1_data,
    output wire fence_ack_core1_data,
    input  wire fence_core0_instruction,
    output wire fence_ack_core0_instruction,
    input  wire fence_core1_instruction,
    output wire fence_ack_core1_instruction,
    input  wire fence_dma0_mem,
    output wire fence_ack_dma0_mem,
    input  wire fence_mlacc0_mem,
    output wire fence_ack_mlacc0_mem
);
// hw-proj: GENERATE HEADER END

    // hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    wire [15:0][31:0] dec_core0_data_haddr;          // decoder of core0.data: slave side, one entry per reachable slave
    wire [15:0]       dec_core0_data_hwrite;
    wire [15:0][1:0]  dec_core0_data_htrans;
    wire [15:0][2:0]  dec_core0_data_hsize;
    wire [15:0][31:0] dec_core0_data_hwdata;
    wire [15:0][31:0] dec_core0_data_hrdata;
    wire [15:0]       dec_core0_data_hready;
    wire [15:0]       dec_core0_data_hresp;
    wire [15:0]       dec_core0_data_gnt;
    wire [15:0]       dec_core0_data_hexcl;
    wire [15:0][31:0] dec_core1_data_haddr;          // decoder of core1.data: slave side, one entry per reachable slave
    wire [15:0]       dec_core1_data_hwrite;
    wire [15:0][1:0]  dec_core1_data_htrans;
    wire [15:0][2:0]  dec_core1_data_hsize;
    wire [15:0][31:0] dec_core1_data_hwdata;
    wire [15:0][31:0] dec_core1_data_hrdata;
    wire [15:0]       dec_core1_data_hready;
    wire [15:0]       dec_core1_data_hresp;
    wire [15:0]       dec_core1_data_gnt;
    wire [15:0]       dec_core1_data_hexcl;
    wire [9:0][31:0]  dec_core0_instruction_haddr;   // decoder of core0.instruction: slave side, one entry per reachable slave
    wire [9:0]        dec_core0_instruction_hwrite;
    wire [9:0][1:0]   dec_core0_instruction_htrans;
    wire [9:0][2:0]   dec_core0_instruction_hsize;
    wire [9:0][31:0]  dec_core0_instruction_hwdata;
    wire [9:0][31:0]  dec_core0_instruction_hrdata;
    wire [9:0]        dec_core0_instruction_hready;
    wire [9:0]        dec_core0_instruction_hresp;
    wire [9:0]        dec_core0_instruction_gnt;
    wire [9:0][31:0]  dec_core1_instruction_haddr;   // decoder of core1.instruction: slave side, one entry per reachable slave
    wire [9:0]        dec_core1_instruction_hwrite;
    wire [9:0][1:0]   dec_core1_instruction_htrans;
    wire [9:0][2:0]   dec_core1_instruction_hsize;
    wire [9:0][31:0]  dec_core1_instruction_hwdata;
    wire [9:0][31:0]  dec_core1_instruction_hrdata;
    wire [9:0]        dec_core1_instruction_hready;
    wire [9:0]        dec_core1_instruction_hresp;
    wire [9:0]        dec_core1_instruction_gnt;
    wire [15:0][31:0] dec_dma0_mem_haddr;            // decoder of dma0.mem: slave side, one entry per reachable slave
    wire [15:0]       dec_dma0_mem_hwrite;
    wire [15:0][1:0]  dec_dma0_mem_htrans;
    wire [15:0][2:0]  dec_dma0_mem_hsize;
    wire [15:0][31:0] dec_dma0_mem_hwdata;
    wire [15:0][31:0] dec_dma0_mem_hrdata;
    wire [15:0]       dec_dma0_mem_hready;
    wire [15:0]       dec_dma0_mem_hresp;
    wire [15:0]       dec_dma0_mem_gnt;
    wire [2:0][31:0]  dec_mlacc0_mem_haddr;          // decoder of mlacc0.mem: slave side, one entry per reachable slave
    wire [2:0]        dec_mlacc0_mem_hwrite;
    wire [2:0][1:0]   dec_mlacc0_mem_htrans;
    wire [2:0][2:0]   dec_mlacc0_mem_hsize;
    wire [2:0][31:0]  dec_mlacc0_mem_hwdata;
    wire [2:0][31:0]  dec_mlacc0_mem_hrdata;
    wire [2:0]        dec_mlacc0_mem_hready;
    wire [2:0]        dec_mlacc0_mem_hresp;
    wire [2:0]        dec_mlacc0_mem_gnt;
    wire [13:0][31:0] dec_sba0_mem_haddr;            // decoder of sba0.mem: slave side, one entry per reachable slave
    wire [13:0]       dec_sba0_mem_hwrite;
    wire [13:0][1:0]  dec_sba0_mem_htrans;
    wire [13:0][2:0]  dec_sba0_mem_hsize;
    wire [13:0][31:0] dec_sba0_mem_hwdata;
    wire [13:0][31:0] dec_sba0_mem_hrdata;
    wire [13:0]       dec_sba0_mem_hready;
    wire [13:0]       dec_sba0_mem_hresp;
    wire [13:0]       dec_sba0_mem_gnt;
    wire [4:0][31:0]  mux_rom0_haddr;                // mux of rom0: master side, one entry per master, priority order
    wire [4:0]        mux_rom0_hwrite;
    wire [4:0][1:0]   mux_rom0_htrans;
    wire [4:0][2:0]   mux_rom0_hsize;
    wire [4:0][31:0]  mux_rom0_hwdata;
    wire [4:0][31:0]  mux_rom0_hrdata;
    wire [4:0]        mux_rom0_hready;
    wire [4:0]        mux_rom0_hresp;
    wire [4:0]        mux_rom0_gnt;
    wire [5:0][31:0]  mux_xip_haddr;                 // mux of xip: master side, one entry per master, priority order
    wire [5:0]        mux_xip_hwrite;
    wire [5:0][1:0]   mux_xip_htrans;
    wire [5:0][2:0]   mux_xip_hsize;
    wire [5:0][31:0]  mux_xip_hwdata;
    wire [5:0][31:0]  mux_xip_hrdata;
    wire [5:0]        mux_xip_hready;
    wire [5:0]        mux_xip_hresp;
    wire [5:0]        mux_xip_gnt;
    wire [5:0][31:0]  mux_sram0_haddr;               // mux of sram0: master side, one entry per master, priority order
    wire [5:0]        mux_sram0_hwrite;
    wire [5:0][1:0]   mux_sram0_htrans;
    wire [5:0][2:0]   mux_sram0_hsize;
    wire [5:0][31:0]  mux_sram0_hwdata;
    wire [5:0][31:0]  mux_sram0_hrdata;
    wire [5:0]        mux_sram0_hready;
    wire [5:0]        mux_sram0_hresp;
    wire [5:0]        mux_sram0_gnt;
    wire [5:0]        mux_sram0_refuse;
    wire [5:0]        mux_sram0_landed;
    wire [5:0][31:0]  mux_sram1_haddr;               // mux of sram1: master side, one entry per master, priority order
    wire [5:0]        mux_sram1_hwrite;
    wire [5:0][1:0]   mux_sram1_htrans;
    wire [5:0][2:0]   mux_sram1_hsize;
    wire [5:0][31:0]  mux_sram1_hwdata;
    wire [5:0][31:0]  mux_sram1_hrdata;
    wire [5:0]        mux_sram1_hready;
    wire [5:0]        mux_sram1_hresp;
    wire [5:0]        mux_sram1_gnt;
    wire [5:0]        mux_sram1_refuse;
    wire [5:0]        mux_sram1_landed;
    wire [5:0][31:0]  mux_sram2_haddr;               // mux of sram2: master side, one entry per master, priority order
    wire [5:0]        mux_sram2_hwrite;
    wire [5:0][1:0]   mux_sram2_htrans;
    wire [5:0][2:0]   mux_sram2_hsize;
    wire [5:0][31:0]  mux_sram2_hwdata;
    wire [5:0][31:0]  mux_sram2_hrdata;
    wire [5:0]        mux_sram2_hready;
    wire [5:0]        mux_sram2_hresp;
    wire [5:0]        mux_sram2_gnt;
    wire [5:0]        mux_sram2_refuse;
    wire [5:0]        mux_sram2_landed;
    wire [5:0][31:0]  mux_sram3_haddr;               // mux of sram3: master side, one entry per master, priority order
    wire [5:0]        mux_sram3_hwrite;
    wire [5:0][1:0]   mux_sram3_htrans;
    wire [5:0][2:0]   mux_sram3_hsize;
    wire [5:0][31:0]  mux_sram3_hwdata;
    wire [5:0][31:0]  mux_sram3_hrdata;
    wire [5:0]        mux_sram3_hready;
    wire [5:0]        mux_sram3_hresp;
    wire [5:0]        mux_sram3_gnt;
    wire [5:0]        mux_sram3_refuse;
    wire [5:0]        mux_sram3_landed;
    wire [5:0][31:0]  mux_sram4_haddr;               // mux of sram4: master side, one entry per master, priority order
    wire [5:0]        mux_sram4_hwrite;
    wire [5:0][1:0]   mux_sram4_htrans;
    wire [5:0][2:0]   mux_sram4_hsize;
    wire [5:0][31:0]  mux_sram4_hwdata;
    wire [5:0][31:0]  mux_sram4_hrdata;
    wire [5:0]        mux_sram4_hready;
    wire [5:0]        mux_sram4_hresp;
    wire [5:0]        mux_sram4_gnt;
    wire [5:0]        mux_sram4_refuse;
    wire [5:0]        mux_sram4_landed;
    wire [5:0][31:0]  mux_sram5_haddr;               // mux of sram5: master side, one entry per master, priority order
    wire [5:0]        mux_sram5_hwrite;
    wire [5:0][1:0]   mux_sram5_htrans;
    wire [5:0][2:0]   mux_sram5_hsize;
    wire [5:0][31:0]  mux_sram5_hwdata;
    wire [5:0][31:0]  mux_sram5_hrdata;
    wire [5:0]        mux_sram5_hready;
    wire [5:0]        mux_sram5_hresp;
    wire [5:0]        mux_sram5_gnt;
    wire [5:0]        mux_sram5_refuse;
    wire [5:0]        mux_sram5_landed;
    wire [6:0][31:0]  mux_sram6_haddr;               // mux of sram6: master side, one entry per master, priority order
    wire [6:0]        mux_sram6_hwrite;
    wire [6:0][1:0]   mux_sram6_htrans;
    wire [6:0][2:0]   mux_sram6_hsize;
    wire [6:0][31:0]  mux_sram6_hwdata;
    wire [6:0][31:0]  mux_sram6_hrdata;
    wire [6:0]        mux_sram6_hready;
    wire [6:0]        mux_sram6_hresp;
    wire [6:0]        mux_sram6_gnt;
    wire [6:0]        mux_sram6_refuse;
    wire [6:0]        mux_sram6_landed;
    wire [6:0][31:0]  mux_sram7_haddr;               // mux of sram7: master side, one entry per master, priority order
    wire [6:0]        mux_sram7_hwrite;
    wire [6:0][1:0]   mux_sram7_htrans;
    wire [6:0][2:0]   mux_sram7_hsize;
    wire [6:0][31:0]  mux_sram7_hwdata;
    wire [6:0][31:0]  mux_sram7_hrdata;
    wire [6:0]        mux_sram7_hready;
    wire [6:0]        mux_sram7_hresp;
    wire [6:0]        mux_sram7_gnt;
    wire [6:0]        mux_sram7_refuse;
    wire [6:0]        mux_sram7_landed;
    wire [3:0][31:0]  mux_periph_haddr;              // mux of periph: master side, one entry per master, priority order
    wire [3:0]        mux_periph_hwrite;
    wire [3:0][1:0]   mux_periph_htrans;
    wire [3:0][2:0]   mux_periph_hsize;
    wire [3:0][31:0]  mux_periph_hwdata;
    wire [3:0][31:0]  mux_periph_hrdata;
    wire [3:0]        mux_periph_hready;
    wire [3:0]        mux_periph_hresp;
    wire [3:0]        mux_periph_gnt;
    wire [3:0][31:0]  mux_dma0_haddr;                // mux of dma0: master side, one entry per master, priority order
    wire [3:0]        mux_dma0_hwrite;
    wire [3:0][1:0]   mux_dma0_htrans;
    wire [3:0][2:0]   mux_dma0_hsize;
    wire [3:0][31:0]  mux_dma0_hwdata;
    wire [3:0][31:0]  mux_dma0_hrdata;
    wire [3:0]        mux_dma0_hready;
    wire [3:0]        mux_dma0_hresp;
    wire [3:0]        mux_dma0_gnt;
    wire [3:0][31:0]  mux_psme0_haddr;               // mux of psme0: master side, one entry per master, priority order
    wire [3:0]        mux_psme0_hwrite;
    wire [3:0][1:0]   mux_psme0_htrans;
    wire [3:0][2:0]   mux_psme0_hsize;
    wire [3:0][31:0]  mux_psme0_hwdata;
    wire [3:0][31:0]  mux_psme0_hrdata;
    wire [3:0]        mux_psme0_hready;
    wire [3:0]        mux_psme0_hresp;
    wire [3:0]        mux_psme0_gnt;
    wire [3:0][31:0]  mux_psml0_haddr;               // mux of psml0: master side, one entry per master, priority order
    wire [3:0]        mux_psml0_hwrite;
    wire [3:0][1:0]   mux_psml0_htrans;
    wire [3:0][2:0]   mux_psml0_hsize;
    wire [3:0][31:0]  mux_psml0_hwdata;
    wire [3:0][31:0]  mux_psml0_hrdata;
    wire [3:0]        mux_psml0_hready;
    wire [3:0]        mux_psml0_hresp;
    wire [3:0]        mux_psml0_gnt;
    wire [3:0][31:0]  mux_psml1_haddr;               // mux of psml1: master side, one entry per master, priority order
    wire [3:0]        mux_psml1_hwrite;
    wire [3:0][1:0]   mux_psml1_htrans;
    wire [3:0][2:0]   mux_psml1_hsize;
    wire [3:0][31:0]  mux_psml1_hwdata;
    wire [3:0][31:0]  mux_psml1_hrdata;
    wire [3:0]        mux_psml1_hready;
    wire [3:0]        mux_psml1_hresp;
    wire [3:0]        mux_psml1_gnt;
    wire [3:0][31:0]  mux_psmshr0_haddr;             // mux of psmshr0: master side, one entry per master, priority order
    wire [3:0]        mux_psmshr0_hwrite;
    wire [3:0][1:0]   mux_psmshr0_htrans;
    wire [3:0][2:0]   mux_psmshr0_hsize;
    wire [3:0][31:0]  mux_psmshr0_hwdata;
    wire [3:0][31:0]  mux_psmshr0_hrdata;
    wire [3:0]        mux_psmshr0_hready;
    wire [3:0]        mux_psmshr0_hresp;
    wire [3:0]        mux_psmshr0_gnt;

    // Exclusive monitor (adr/exclusive-monitor/)
    reg         x_core0_data_valid_r;        // the entry holds a reservation
    reg  [13:0] x_core0_data_word_r;         // the reserved word
    reg         x_core0_data_okay_r;         // the data phase is an exclusive access that was granted
    wire        x_core0_data_ok;             // the entry holds the word of the presented request
    wire        x_core0_data_refuse;         // the presented request is an exclusive write the entry does not allow
    wire        x_core0_data_xgnt;           // an exclusive mux accepted the request this cycle
    wire        x_core0_data_snoop;          // a write landed on the word of the entry
    reg         x_core1_data_valid_r;        // the entry holds a reservation
    reg  [13:0] x_core1_data_word_r;         // the reserved word
    reg         x_core1_data_okay_r;         // the data phase is an exclusive access that was granted
    wire        x_core1_data_ok;             // the entry holds the word of the presented request
    wire        x_core1_data_refuse;         // the presented request is an exclusive write the entry does not allow
    wire        x_core1_data_xgnt;           // an exclusive mux accepted the request this cycle
    wire        x_core1_data_snoop;          // a write landed on the word of the entry
    wire        x_core0_data_landed;         // a write of core0_data landed this cycle
    wire [13:0] x_core0_data_word;           // the word of the presented request of core0_data
    wire        x_core1_data_landed;         // a write of core1_data landed this cycle
    wire [13:0] x_core1_data_word;           // the word of the presented request of core1_data
    wire        x_core0_instruction_landed;  // a write of core0_instruction landed this cycle
    wire [13:0] x_core0_instruction_word;    // the word of the presented request of core0_instruction
    wire        x_core1_instruction_landed;  // a write of core1_instruction landed this cycle
    wire [13:0] x_core1_instruction_word;    // the word of the presented request of core1_instruction
    wire        x_dma0_mem_landed;           // a write of dma0_mem landed this cycle
    wire [13:0] x_dma0_mem_word;             // the word of the presented request of dma0_mem
    wire        x_sba0_mem_landed;           // a write of sba0_mem landed this cycle
    wire [13:0] x_sba0_mem_word;             // the word of the presented request of sba0_mem
    wire        x_mlacc0_mem_landed;         // a write of mlacc0_mem landed this cycle
    wire [13:0] x_mlacc0_mem_word;           // the word of the presented request of mlacc0_mem

    // Module instances
    // Decoders: one per master port
    main_crossbar_core0_data_decoder u_dec_core0_data (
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
        .s_haddr(dec_core0_data_haddr),
        .s_hwrite(dec_core0_data_hwrite),
        .s_htrans(dec_core0_data_htrans),
        .s_hsize(dec_core0_data_hsize),
        .s_hwdata(dec_core0_data_hwdata),
        .s_hrdata(dec_core0_data_hrdata),
        .s_hready(dec_core0_data_hready),
        .s_hresp(dec_core0_data_hresp),
        .s_hexcl(dec_core0_data_hexcl),
        .s_gnt(dec_core0_data_gnt),
        .fence(fence_core0_data),
        .fence_ack(fence_ack_core0_data)
    );
    main_crossbar_core1_data_decoder u_dec_core1_data (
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
        .s_haddr(dec_core1_data_haddr),
        .s_hwrite(dec_core1_data_hwrite),
        .s_htrans(dec_core1_data_htrans),
        .s_hsize(dec_core1_data_hsize),
        .s_hwdata(dec_core1_data_hwdata),
        .s_hrdata(dec_core1_data_hrdata),
        .s_hready(dec_core1_data_hready),
        .s_hresp(dec_core1_data_hresp),
        .s_hexcl(dec_core1_data_hexcl),
        .s_gnt(dec_core1_data_gnt),
        .fence(fence_core1_data),
        .fence_ack(fence_ack_core1_data)
    );
    main_crossbar_core0_instruction_decoder u_dec_core0_instruction (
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
        .s_haddr(dec_core0_instruction_haddr),
        .s_hwrite(dec_core0_instruction_hwrite),
        .s_htrans(dec_core0_instruction_htrans),
        .s_hsize(dec_core0_instruction_hsize),
        .s_hwdata(dec_core0_instruction_hwdata),
        .s_hrdata(dec_core0_instruction_hrdata),
        .s_hready(dec_core0_instruction_hready),
        .s_hresp(dec_core0_instruction_hresp),
        .s_gnt(dec_core0_instruction_gnt),
        .fence(fence_core0_instruction),
        .fence_ack(fence_ack_core0_instruction)
    );
    main_crossbar_core1_instruction_decoder u_dec_core1_instruction (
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
        .s_haddr(dec_core1_instruction_haddr),
        .s_hwrite(dec_core1_instruction_hwrite),
        .s_htrans(dec_core1_instruction_htrans),
        .s_hsize(dec_core1_instruction_hsize),
        .s_hwdata(dec_core1_instruction_hwdata),
        .s_hrdata(dec_core1_instruction_hrdata),
        .s_hready(dec_core1_instruction_hready),
        .s_hresp(dec_core1_instruction_hresp),
        .s_gnt(dec_core1_instruction_gnt),
        .fence(fence_core1_instruction),
        .fence_ack(fence_ack_core1_instruction)
    );
    main_crossbar_dma0_mem_decoder u_dec_dma0_mem (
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
        .s_haddr(dec_dma0_mem_haddr),
        .s_hwrite(dec_dma0_mem_hwrite),
        .s_htrans(dec_dma0_mem_htrans),
        .s_hsize(dec_dma0_mem_hsize),
        .s_hwdata(dec_dma0_mem_hwdata),
        .s_hrdata(dec_dma0_mem_hrdata),
        .s_hready(dec_dma0_mem_hready),
        .s_hresp(dec_dma0_mem_hresp),
        .s_gnt(dec_dma0_mem_gnt),
        .fence(fence_dma0_mem),
        .fence_ack(fence_ack_dma0_mem)
    );
    main_crossbar_mlacc0_mem_decoder u_dec_mlacc0_mem (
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
        .s_haddr(dec_mlacc0_mem_haddr),
        .s_hwrite(dec_mlacc0_mem_hwrite),
        .s_htrans(dec_mlacc0_mem_htrans),
        .s_hsize(dec_mlacc0_mem_hsize),
        .s_hwdata(dec_mlacc0_mem_hwdata),
        .s_hrdata(dec_mlacc0_mem_hrdata),
        .s_hready(dec_mlacc0_mem_hready),
        .s_hresp(dec_mlacc0_mem_hresp),
        .s_gnt(dec_mlacc0_mem_gnt),
        .fence(fence_mlacc0_mem),
        .fence_ack(fence_ack_mlacc0_mem)
    );
    main_crossbar_sba0_mem_decoder u_dec_sba0_mem (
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
        .s_haddr(dec_sba0_mem_haddr),
        .s_hwrite(dec_sba0_mem_hwrite),
        .s_htrans(dec_sba0_mem_htrans),
        .s_hsize(dec_sba0_mem_hsize),
        .s_hwdata(dec_sba0_mem_hwdata),
        .s_hrdata(dec_sba0_mem_hrdata),
        .s_hready(dec_sba0_mem_hready),
        .s_hresp(dec_sba0_mem_hresp),
        .s_gnt(dec_sba0_mem_gnt)
    );

    // Muxes: one per reachable slave
    main_crossbar_rom0_mux u_mux_rom0 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_rom0_haddr),
        .m_hwrite(mux_rom0_hwrite),
        .m_htrans(mux_rom0_htrans),
        .m_hsize(mux_rom0_hsize),
        .m_hwdata(mux_rom0_hwdata),
        .m_hrdata(mux_rom0_hrdata),
        .m_hready(mux_rom0_hready),
        .m_hresp(mux_rom0_hresp),
        .m_gnt(mux_rom0_gnt),
        .s_haddr(s_rom0_haddr),
        .s_hwrite(s_rom0_hwrite),
        .s_htrans(s_rom0_htrans),
        .s_hsize(s_rom0_hsize),
        .s_hwdata(s_rom0_hwdata),
        .s_hrdata(s_rom0_hrdata),
        .s_hready(s_rom0_hready),
        .s_hresp(s_rom0_hresp)
    );
    main_crossbar_xip_mux u_mux_xip (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_xip_haddr),
        .m_hwrite(mux_xip_hwrite),
        .m_htrans(mux_xip_htrans),
        .m_hsize(mux_xip_hsize),
        .m_hwdata(mux_xip_hwdata),
        .m_hrdata(mux_xip_hrdata),
        .m_hready(mux_xip_hready),
        .m_hresp(mux_xip_hresp),
        .m_gnt(mux_xip_gnt),
        .s_haddr(s_xip_haddr),
        .s_hwrite(s_xip_hwrite),
        .s_htrans(s_xip_htrans),
        .s_hsize(s_xip_hsize),
        .s_hwdata(s_xip_hwdata),
        .s_hrdata(s_xip_hrdata),
        .s_hready(s_xip_hready),
        .s_hresp(s_xip_hresp)
    );
    main_crossbar_sram0_mux u_mux_sram0 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_sram0_haddr),
        .m_hwrite(mux_sram0_hwrite),
        .m_htrans(mux_sram0_htrans),
        .m_hsize(mux_sram0_hsize),
        .m_hwdata(mux_sram0_hwdata),
        .m_hrdata(mux_sram0_hrdata),
        .m_hready(mux_sram0_hready),
        .m_hresp(mux_sram0_hresp),
        .m_refuse(mux_sram0_refuse),
        .m_landed(mux_sram0_landed),
        .m_gnt(mux_sram0_gnt),
        .s_haddr(s_sram0_haddr),
        .s_hwrite(s_sram0_hwrite),
        .s_htrans(s_sram0_htrans),
        .s_hsize(s_sram0_hsize),
        .s_hwdata(s_sram0_hwdata),
        .s_hrdata(s_sram0_hrdata),
        .s_hready(s_sram0_hready),
        .s_hresp(s_sram0_hresp)
    );
    main_crossbar_sram1_mux u_mux_sram1 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_sram1_haddr),
        .m_hwrite(mux_sram1_hwrite),
        .m_htrans(mux_sram1_htrans),
        .m_hsize(mux_sram1_hsize),
        .m_hwdata(mux_sram1_hwdata),
        .m_hrdata(mux_sram1_hrdata),
        .m_hready(mux_sram1_hready),
        .m_hresp(mux_sram1_hresp),
        .m_refuse(mux_sram1_refuse),
        .m_landed(mux_sram1_landed),
        .m_gnt(mux_sram1_gnt),
        .s_haddr(s_sram1_haddr),
        .s_hwrite(s_sram1_hwrite),
        .s_htrans(s_sram1_htrans),
        .s_hsize(s_sram1_hsize),
        .s_hwdata(s_sram1_hwdata),
        .s_hrdata(s_sram1_hrdata),
        .s_hready(s_sram1_hready),
        .s_hresp(s_sram1_hresp)
    );
    main_crossbar_sram2_mux u_mux_sram2 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_sram2_haddr),
        .m_hwrite(mux_sram2_hwrite),
        .m_htrans(mux_sram2_htrans),
        .m_hsize(mux_sram2_hsize),
        .m_hwdata(mux_sram2_hwdata),
        .m_hrdata(mux_sram2_hrdata),
        .m_hready(mux_sram2_hready),
        .m_hresp(mux_sram2_hresp),
        .m_refuse(mux_sram2_refuse),
        .m_landed(mux_sram2_landed),
        .m_gnt(mux_sram2_gnt),
        .s_haddr(s_sram2_haddr),
        .s_hwrite(s_sram2_hwrite),
        .s_htrans(s_sram2_htrans),
        .s_hsize(s_sram2_hsize),
        .s_hwdata(s_sram2_hwdata),
        .s_hrdata(s_sram2_hrdata),
        .s_hready(s_sram2_hready),
        .s_hresp(s_sram2_hresp)
    );
    main_crossbar_sram3_mux u_mux_sram3 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_sram3_haddr),
        .m_hwrite(mux_sram3_hwrite),
        .m_htrans(mux_sram3_htrans),
        .m_hsize(mux_sram3_hsize),
        .m_hwdata(mux_sram3_hwdata),
        .m_hrdata(mux_sram3_hrdata),
        .m_hready(mux_sram3_hready),
        .m_hresp(mux_sram3_hresp),
        .m_refuse(mux_sram3_refuse),
        .m_landed(mux_sram3_landed),
        .m_gnt(mux_sram3_gnt),
        .s_haddr(s_sram3_haddr),
        .s_hwrite(s_sram3_hwrite),
        .s_htrans(s_sram3_htrans),
        .s_hsize(s_sram3_hsize),
        .s_hwdata(s_sram3_hwdata),
        .s_hrdata(s_sram3_hrdata),
        .s_hready(s_sram3_hready),
        .s_hresp(s_sram3_hresp)
    );
    main_crossbar_sram4_mux u_mux_sram4 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_sram4_haddr),
        .m_hwrite(mux_sram4_hwrite),
        .m_htrans(mux_sram4_htrans),
        .m_hsize(mux_sram4_hsize),
        .m_hwdata(mux_sram4_hwdata),
        .m_hrdata(mux_sram4_hrdata),
        .m_hready(mux_sram4_hready),
        .m_hresp(mux_sram4_hresp),
        .m_refuse(mux_sram4_refuse),
        .m_landed(mux_sram4_landed),
        .m_gnt(mux_sram4_gnt),
        .s_haddr(s_sram4_haddr),
        .s_hwrite(s_sram4_hwrite),
        .s_htrans(s_sram4_htrans),
        .s_hsize(s_sram4_hsize),
        .s_hwdata(s_sram4_hwdata),
        .s_hrdata(s_sram4_hrdata),
        .s_hready(s_sram4_hready),
        .s_hresp(s_sram4_hresp)
    );
    main_crossbar_sram5_mux u_mux_sram5 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_sram5_haddr),
        .m_hwrite(mux_sram5_hwrite),
        .m_htrans(mux_sram5_htrans),
        .m_hsize(mux_sram5_hsize),
        .m_hwdata(mux_sram5_hwdata),
        .m_hrdata(mux_sram5_hrdata),
        .m_hready(mux_sram5_hready),
        .m_hresp(mux_sram5_hresp),
        .m_refuse(mux_sram5_refuse),
        .m_landed(mux_sram5_landed),
        .m_gnt(mux_sram5_gnt),
        .s_haddr(s_sram5_haddr),
        .s_hwrite(s_sram5_hwrite),
        .s_htrans(s_sram5_htrans),
        .s_hsize(s_sram5_hsize),
        .s_hwdata(s_sram5_hwdata),
        .s_hrdata(s_sram5_hrdata),
        .s_hready(s_sram5_hready),
        .s_hresp(s_sram5_hresp)
    );
    main_crossbar_sram6_mux u_mux_sram6 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_sram6_haddr),
        .m_hwrite(mux_sram6_hwrite),
        .m_htrans(mux_sram6_htrans),
        .m_hsize(mux_sram6_hsize),
        .m_hwdata(mux_sram6_hwdata),
        .m_hrdata(mux_sram6_hrdata),
        .m_hready(mux_sram6_hready),
        .m_hresp(mux_sram6_hresp),
        .m_refuse(mux_sram6_refuse),
        .m_landed(mux_sram6_landed),
        .m_gnt(mux_sram6_gnt),
        .s_haddr(s_sram6_haddr),
        .s_hwrite(s_sram6_hwrite),
        .s_htrans(s_sram6_htrans),
        .s_hsize(s_sram6_hsize),
        .s_hwdata(s_sram6_hwdata),
        .s_hrdata(s_sram6_hrdata),
        .s_hready(s_sram6_hready),
        .s_hresp(s_sram6_hresp)
    );
    main_crossbar_sram7_mux u_mux_sram7 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_sram7_haddr),
        .m_hwrite(mux_sram7_hwrite),
        .m_htrans(mux_sram7_htrans),
        .m_hsize(mux_sram7_hsize),
        .m_hwdata(mux_sram7_hwdata),
        .m_hrdata(mux_sram7_hrdata),
        .m_hready(mux_sram7_hready),
        .m_hresp(mux_sram7_hresp),
        .m_refuse(mux_sram7_refuse),
        .m_landed(mux_sram7_landed),
        .m_gnt(mux_sram7_gnt),
        .s_haddr(s_sram7_haddr),
        .s_hwrite(s_sram7_hwrite),
        .s_htrans(s_sram7_htrans),
        .s_hsize(s_sram7_hsize),
        .s_hwdata(s_sram7_hwdata),
        .s_hrdata(s_sram7_hrdata),
        .s_hready(s_sram7_hready),
        .s_hresp(s_sram7_hresp)
    );
    main_crossbar_periph_mux u_mux_periph (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_periph_haddr),
        .m_hwrite(mux_periph_hwrite),
        .m_htrans(mux_periph_htrans),
        .m_hsize(mux_periph_hsize),
        .m_hwdata(mux_periph_hwdata),
        .m_hrdata(mux_periph_hrdata),
        .m_hready(mux_periph_hready),
        .m_hresp(mux_periph_hresp),
        .m_gnt(mux_periph_gnt),
        .s_haddr(s_periph_haddr),
        .s_hwrite(s_periph_hwrite),
        .s_htrans(s_periph_htrans),
        .s_hsize(s_periph_hsize),
        .s_hwdata(s_periph_hwdata),
        .s_hrdata(s_periph_hrdata),
        .s_hready(s_periph_hready),
        .s_hresp(s_periph_hresp)
    );
    main_crossbar_dma0_mux u_mux_dma0 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_dma0_haddr),
        .m_hwrite(mux_dma0_hwrite),
        .m_htrans(mux_dma0_htrans),
        .m_hsize(mux_dma0_hsize),
        .m_hwdata(mux_dma0_hwdata),
        .m_hrdata(mux_dma0_hrdata),
        .m_hready(mux_dma0_hready),
        .m_hresp(mux_dma0_hresp),
        .m_gnt(mux_dma0_gnt),
        .s_haddr(s_dma0_haddr),
        .s_hwrite(s_dma0_hwrite),
        .s_htrans(s_dma0_htrans),
        .s_hsize(s_dma0_hsize),
        .s_hwdata(s_dma0_hwdata),
        .s_hrdata(s_dma0_hrdata),
        .s_hready(s_dma0_hready),
        .s_hresp(s_dma0_hresp)
    );
    main_crossbar_psme0_mux u_mux_psme0 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_psme0_haddr),
        .m_hwrite(mux_psme0_hwrite),
        .m_htrans(mux_psme0_htrans),
        .m_hsize(mux_psme0_hsize),
        .m_hwdata(mux_psme0_hwdata),
        .m_hrdata(mux_psme0_hrdata),
        .m_hready(mux_psme0_hready),
        .m_hresp(mux_psme0_hresp),
        .m_gnt(mux_psme0_gnt),
        .s_haddr(s_psme0_haddr),
        .s_hwrite(s_psme0_hwrite),
        .s_htrans(s_psme0_htrans),
        .s_hsize(s_psme0_hsize),
        .s_hwdata(s_psme0_hwdata),
        .s_hrdata(s_psme0_hrdata),
        .s_hready(s_psme0_hready),
        .s_hresp(s_psme0_hresp)
    );
    main_crossbar_psml0_mux u_mux_psml0 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_psml0_haddr),
        .m_hwrite(mux_psml0_hwrite),
        .m_htrans(mux_psml0_htrans),
        .m_hsize(mux_psml0_hsize),
        .m_hwdata(mux_psml0_hwdata),
        .m_hrdata(mux_psml0_hrdata),
        .m_hready(mux_psml0_hready),
        .m_hresp(mux_psml0_hresp),
        .m_gnt(mux_psml0_gnt),
        .s_haddr(s_psml0_haddr),
        .s_hwrite(s_psml0_hwrite),
        .s_htrans(s_psml0_htrans),
        .s_hsize(s_psml0_hsize),
        .s_hwdata(s_psml0_hwdata),
        .s_hrdata(s_psml0_hrdata),
        .s_hready(s_psml0_hready),
        .s_hresp(s_psml0_hresp)
    );
    main_crossbar_psml1_mux u_mux_psml1 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_psml1_haddr),
        .m_hwrite(mux_psml1_hwrite),
        .m_htrans(mux_psml1_htrans),
        .m_hsize(mux_psml1_hsize),
        .m_hwdata(mux_psml1_hwdata),
        .m_hrdata(mux_psml1_hrdata),
        .m_hready(mux_psml1_hready),
        .m_hresp(mux_psml1_hresp),
        .m_gnt(mux_psml1_gnt),
        .s_haddr(s_psml1_haddr),
        .s_hwrite(s_psml1_hwrite),
        .s_htrans(s_psml1_htrans),
        .s_hsize(s_psml1_hsize),
        .s_hwdata(s_psml1_hwdata),
        .s_hrdata(s_psml1_hrdata),
        .s_hready(s_psml1_hready),
        .s_hresp(s_psml1_hresp)
    );
    main_crossbar_psmshr0_mux u_mux_psmshr0 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_psmshr0_haddr),
        .m_hwrite(mux_psmshr0_hwrite),
        .m_htrans(mux_psmshr0_htrans),
        .m_hsize(mux_psmshr0_hsize),
        .m_hwdata(mux_psmshr0_hwdata),
        .m_hrdata(mux_psmshr0_hrdata),
        .m_hready(mux_psmshr0_hready),
        .m_hresp(mux_psmshr0_hresp),
        .m_gnt(mux_psmshr0_gnt),
        .s_haddr(s_psmshr0_haddr),
        .s_hwrite(s_psmshr0_hwrite),
        .s_htrans(s_psmshr0_htrans),
        .s_hsize(s_psmshr0_hsize),
        .s_hwdata(s_psmshr0_hwdata),
        .s_hrdata(s_psmshr0_hrdata),
        .s_hready(s_psmshr0_hready),
        .s_hresp(s_psmshr0_hresp)
    );

    // Links: decoder slave index to mux master index
    // core0.data -> rom0   (decoder slave 0, mux master 0)
    assign mux_rom0_haddr[0]  = dec_core0_data_haddr[0];
    assign mux_rom0_hwrite[0] = dec_core0_data_hwrite[0];
    assign mux_rom0_htrans[0] = dec_core0_data_htrans[0];
    assign mux_rom0_hsize[0]  = dec_core0_data_hsize[0];
    assign mux_rom0_hwdata[0] = dec_core0_data_hwdata[0];
    assign dec_core0_data_hrdata[0] = mux_rom0_hrdata[0];
    assign dec_core0_data_hready[0] = mux_rom0_hready[0];
    assign dec_core0_data_hresp[0]  = mux_rom0_hresp[0];
    assign dec_core0_data_gnt[0]    = mux_rom0_gnt[0];

    // core0.data -> xip   (decoder slave 1, mux master 0)
    assign mux_xip_haddr[0]  = dec_core0_data_haddr[1];
    assign mux_xip_hwrite[0] = dec_core0_data_hwrite[1];
    assign mux_xip_htrans[0] = dec_core0_data_htrans[1];
    assign mux_xip_hsize[0]  = dec_core0_data_hsize[1];
    assign mux_xip_hwdata[0] = dec_core0_data_hwdata[1];
    assign dec_core0_data_hrdata[1] = mux_xip_hrdata[0];
    assign dec_core0_data_hready[1] = mux_xip_hready[0];
    assign dec_core0_data_hresp[1]  = mux_xip_hresp[0];
    assign dec_core0_data_gnt[1]    = mux_xip_gnt[0];

    // core0.data -> sram0   (decoder slave 2, mux master 0)
    assign mux_sram0_haddr[0]  = dec_core0_data_haddr[2];
    assign mux_sram0_hwrite[0] = dec_core0_data_hwrite[2];
    assign mux_sram0_htrans[0] = dec_core0_data_htrans[2];
    assign mux_sram0_hsize[0]  = dec_core0_data_hsize[2];
    assign mux_sram0_hwdata[0] = dec_core0_data_hwdata[2];
    assign dec_core0_data_hrdata[2] = mux_sram0_hrdata[0];
    assign dec_core0_data_hready[2] = mux_sram0_hready[0];
    assign dec_core0_data_hresp[2]  = mux_sram0_hresp[0];
    assign dec_core0_data_gnt[2]    = mux_sram0_gnt[0];

    // core0.data -> sram1   (decoder slave 3, mux master 0)
    assign mux_sram1_haddr[0]  = dec_core0_data_haddr[3];
    assign mux_sram1_hwrite[0] = dec_core0_data_hwrite[3];
    assign mux_sram1_htrans[0] = dec_core0_data_htrans[3];
    assign mux_sram1_hsize[0]  = dec_core0_data_hsize[3];
    assign mux_sram1_hwdata[0] = dec_core0_data_hwdata[3];
    assign dec_core0_data_hrdata[3] = mux_sram1_hrdata[0];
    assign dec_core0_data_hready[3] = mux_sram1_hready[0];
    assign dec_core0_data_hresp[3]  = mux_sram1_hresp[0];
    assign dec_core0_data_gnt[3]    = mux_sram1_gnt[0];

    // core0.data -> sram2   (decoder slave 4, mux master 0)
    assign mux_sram2_haddr[0]  = dec_core0_data_haddr[4];
    assign mux_sram2_hwrite[0] = dec_core0_data_hwrite[4];
    assign mux_sram2_htrans[0] = dec_core0_data_htrans[4];
    assign mux_sram2_hsize[0]  = dec_core0_data_hsize[4];
    assign mux_sram2_hwdata[0] = dec_core0_data_hwdata[4];
    assign dec_core0_data_hrdata[4] = mux_sram2_hrdata[0];
    assign dec_core0_data_hready[4] = mux_sram2_hready[0];
    assign dec_core0_data_hresp[4]  = mux_sram2_hresp[0];
    assign dec_core0_data_gnt[4]    = mux_sram2_gnt[0];

    // core0.data -> sram3   (decoder slave 5, mux master 0)
    assign mux_sram3_haddr[0]  = dec_core0_data_haddr[5];
    assign mux_sram3_hwrite[0] = dec_core0_data_hwrite[5];
    assign mux_sram3_htrans[0] = dec_core0_data_htrans[5];
    assign mux_sram3_hsize[0]  = dec_core0_data_hsize[5];
    assign mux_sram3_hwdata[0] = dec_core0_data_hwdata[5];
    assign dec_core0_data_hrdata[5] = mux_sram3_hrdata[0];
    assign dec_core0_data_hready[5] = mux_sram3_hready[0];
    assign dec_core0_data_hresp[5]  = mux_sram3_hresp[0];
    assign dec_core0_data_gnt[5]    = mux_sram3_gnt[0];

    // core0.data -> sram4   (decoder slave 6, mux master 0)
    assign mux_sram4_haddr[0]  = dec_core0_data_haddr[6];
    assign mux_sram4_hwrite[0] = dec_core0_data_hwrite[6];
    assign mux_sram4_htrans[0] = dec_core0_data_htrans[6];
    assign mux_sram4_hsize[0]  = dec_core0_data_hsize[6];
    assign mux_sram4_hwdata[0] = dec_core0_data_hwdata[6];
    assign dec_core0_data_hrdata[6] = mux_sram4_hrdata[0];
    assign dec_core0_data_hready[6] = mux_sram4_hready[0];
    assign dec_core0_data_hresp[6]  = mux_sram4_hresp[0];
    assign dec_core0_data_gnt[6]    = mux_sram4_gnt[0];

    // core0.data -> sram5   (decoder slave 7, mux master 0)
    assign mux_sram5_haddr[0]  = dec_core0_data_haddr[7];
    assign mux_sram5_hwrite[0] = dec_core0_data_hwrite[7];
    assign mux_sram5_htrans[0] = dec_core0_data_htrans[7];
    assign mux_sram5_hsize[0]  = dec_core0_data_hsize[7];
    assign mux_sram5_hwdata[0] = dec_core0_data_hwdata[7];
    assign dec_core0_data_hrdata[7] = mux_sram5_hrdata[0];
    assign dec_core0_data_hready[7] = mux_sram5_hready[0];
    assign dec_core0_data_hresp[7]  = mux_sram5_hresp[0];
    assign dec_core0_data_gnt[7]    = mux_sram5_gnt[0];

    // core0.data -> sram6   (decoder slave 8, mux master 0)
    assign mux_sram6_haddr[0]  = dec_core0_data_haddr[8];
    assign mux_sram6_hwrite[0] = dec_core0_data_hwrite[8];
    assign mux_sram6_htrans[0] = dec_core0_data_htrans[8];
    assign mux_sram6_hsize[0]  = dec_core0_data_hsize[8];
    assign mux_sram6_hwdata[0] = dec_core0_data_hwdata[8];
    assign dec_core0_data_hrdata[8] = mux_sram6_hrdata[0];
    assign dec_core0_data_hready[8] = mux_sram6_hready[0];
    assign dec_core0_data_hresp[8]  = mux_sram6_hresp[0];
    assign dec_core0_data_gnt[8]    = mux_sram6_gnt[0];

    // core0.data -> sram7   (decoder slave 9, mux master 0)
    assign mux_sram7_haddr[0]  = dec_core0_data_haddr[9];
    assign mux_sram7_hwrite[0] = dec_core0_data_hwrite[9];
    assign mux_sram7_htrans[0] = dec_core0_data_htrans[9];
    assign mux_sram7_hsize[0]  = dec_core0_data_hsize[9];
    assign mux_sram7_hwdata[0] = dec_core0_data_hwdata[9];
    assign dec_core0_data_hrdata[9] = mux_sram7_hrdata[0];
    assign dec_core0_data_hready[9] = mux_sram7_hready[0];
    assign dec_core0_data_hresp[9]  = mux_sram7_hresp[0];
    assign dec_core0_data_gnt[9]    = mux_sram7_gnt[0];

    // core0.data -> periph   (decoder slave 10, mux master 0)
    assign mux_periph_haddr[0]  = dec_core0_data_haddr[10];
    assign mux_periph_hwrite[0] = dec_core0_data_hwrite[10];
    assign mux_periph_htrans[0] = dec_core0_data_htrans[10];
    assign mux_periph_hsize[0]  = dec_core0_data_hsize[10];
    assign mux_periph_hwdata[0] = dec_core0_data_hwdata[10];
    assign dec_core0_data_hrdata[10] = mux_periph_hrdata[0];
    assign dec_core0_data_hready[10] = mux_periph_hready[0];
    assign dec_core0_data_hresp[10]  = mux_periph_hresp[0];
    assign dec_core0_data_gnt[10]    = mux_periph_gnt[0];

    // core0.data -> dma0   (decoder slave 11, mux master 0)
    assign mux_dma0_haddr[0]  = dec_core0_data_haddr[11];
    assign mux_dma0_hwrite[0] = dec_core0_data_hwrite[11];
    assign mux_dma0_htrans[0] = dec_core0_data_htrans[11];
    assign mux_dma0_hsize[0]  = dec_core0_data_hsize[11];
    assign mux_dma0_hwdata[0] = dec_core0_data_hwdata[11];
    assign dec_core0_data_hrdata[11] = mux_dma0_hrdata[0];
    assign dec_core0_data_hready[11] = mux_dma0_hready[0];
    assign dec_core0_data_hresp[11]  = mux_dma0_hresp[0];
    assign dec_core0_data_gnt[11]    = mux_dma0_gnt[0];

    // core0.data -> psme0   (decoder slave 12, mux master 0)
    assign mux_psme0_haddr[0]  = dec_core0_data_haddr[12];
    assign mux_psme0_hwrite[0] = dec_core0_data_hwrite[12];
    assign mux_psme0_htrans[0] = dec_core0_data_htrans[12];
    assign mux_psme0_hsize[0]  = dec_core0_data_hsize[12];
    assign mux_psme0_hwdata[0] = dec_core0_data_hwdata[12];
    assign dec_core0_data_hrdata[12] = mux_psme0_hrdata[0];
    assign dec_core0_data_hready[12] = mux_psme0_hready[0];
    assign dec_core0_data_hresp[12]  = mux_psme0_hresp[0];
    assign dec_core0_data_gnt[12]    = mux_psme0_gnt[0];

    // core0.data -> psml0   (decoder slave 13, mux master 0)
    assign mux_psml0_haddr[0]  = dec_core0_data_haddr[13];
    assign mux_psml0_hwrite[0] = dec_core0_data_hwrite[13];
    assign mux_psml0_htrans[0] = dec_core0_data_htrans[13];
    assign mux_psml0_hsize[0]  = dec_core0_data_hsize[13];
    assign mux_psml0_hwdata[0] = dec_core0_data_hwdata[13];
    assign dec_core0_data_hrdata[13] = mux_psml0_hrdata[0];
    assign dec_core0_data_hready[13] = mux_psml0_hready[0];
    assign dec_core0_data_hresp[13]  = mux_psml0_hresp[0];
    assign dec_core0_data_gnt[13]    = mux_psml0_gnt[0];

    // core0.data -> psml1   (decoder slave 14, mux master 0)
    assign mux_psml1_haddr[0]  = dec_core0_data_haddr[14];
    assign mux_psml1_hwrite[0] = dec_core0_data_hwrite[14];
    assign mux_psml1_htrans[0] = dec_core0_data_htrans[14];
    assign mux_psml1_hsize[0]  = dec_core0_data_hsize[14];
    assign mux_psml1_hwdata[0] = dec_core0_data_hwdata[14];
    assign dec_core0_data_hrdata[14] = mux_psml1_hrdata[0];
    assign dec_core0_data_hready[14] = mux_psml1_hready[0];
    assign dec_core0_data_hresp[14]  = mux_psml1_hresp[0];
    assign dec_core0_data_gnt[14]    = mux_psml1_gnt[0];

    // core0.data -> psmshr0   (decoder slave 15, mux master 0)
    assign mux_psmshr0_haddr[0]  = dec_core0_data_haddr[15];
    assign mux_psmshr0_hwrite[0] = dec_core0_data_hwrite[15];
    assign mux_psmshr0_htrans[0] = dec_core0_data_htrans[15];
    assign mux_psmshr0_hsize[0]  = dec_core0_data_hsize[15];
    assign mux_psmshr0_hwdata[0] = dec_core0_data_hwdata[15];
    assign dec_core0_data_hrdata[15] = mux_psmshr0_hrdata[0];
    assign dec_core0_data_hready[15] = mux_psmshr0_hready[0];
    assign dec_core0_data_hresp[15]  = mux_psmshr0_hresp[0];
    assign dec_core0_data_gnt[15]    = mux_psmshr0_gnt[0];

    // core1.data -> rom0   (decoder slave 0, mux master 1)
    assign mux_rom0_haddr[1]  = dec_core1_data_haddr[0];
    assign mux_rom0_hwrite[1] = dec_core1_data_hwrite[0];
    assign mux_rom0_htrans[1] = dec_core1_data_htrans[0];
    assign mux_rom0_hsize[1]  = dec_core1_data_hsize[0];
    assign mux_rom0_hwdata[1] = dec_core1_data_hwdata[0];
    assign dec_core1_data_hrdata[0] = mux_rom0_hrdata[1];
    assign dec_core1_data_hready[0] = mux_rom0_hready[1];
    assign dec_core1_data_hresp[0]  = mux_rom0_hresp[1];
    assign dec_core1_data_gnt[0]    = mux_rom0_gnt[1];

    // core1.data -> xip   (decoder slave 1, mux master 1)
    assign mux_xip_haddr[1]  = dec_core1_data_haddr[1];
    assign mux_xip_hwrite[1] = dec_core1_data_hwrite[1];
    assign mux_xip_htrans[1] = dec_core1_data_htrans[1];
    assign mux_xip_hsize[1]  = dec_core1_data_hsize[1];
    assign mux_xip_hwdata[1] = dec_core1_data_hwdata[1];
    assign dec_core1_data_hrdata[1] = mux_xip_hrdata[1];
    assign dec_core1_data_hready[1] = mux_xip_hready[1];
    assign dec_core1_data_hresp[1]  = mux_xip_hresp[1];
    assign dec_core1_data_gnt[1]    = mux_xip_gnt[1];

    // core1.data -> sram0   (decoder slave 2, mux master 1)
    assign mux_sram0_haddr[1]  = dec_core1_data_haddr[2];
    assign mux_sram0_hwrite[1] = dec_core1_data_hwrite[2];
    assign mux_sram0_htrans[1] = dec_core1_data_htrans[2];
    assign mux_sram0_hsize[1]  = dec_core1_data_hsize[2];
    assign mux_sram0_hwdata[1] = dec_core1_data_hwdata[2];
    assign dec_core1_data_hrdata[2] = mux_sram0_hrdata[1];
    assign dec_core1_data_hready[2] = mux_sram0_hready[1];
    assign dec_core1_data_hresp[2]  = mux_sram0_hresp[1];
    assign dec_core1_data_gnt[2]    = mux_sram0_gnt[1];

    // core1.data -> sram1   (decoder slave 3, mux master 1)
    assign mux_sram1_haddr[1]  = dec_core1_data_haddr[3];
    assign mux_sram1_hwrite[1] = dec_core1_data_hwrite[3];
    assign mux_sram1_htrans[1] = dec_core1_data_htrans[3];
    assign mux_sram1_hsize[1]  = dec_core1_data_hsize[3];
    assign mux_sram1_hwdata[1] = dec_core1_data_hwdata[3];
    assign dec_core1_data_hrdata[3] = mux_sram1_hrdata[1];
    assign dec_core1_data_hready[3] = mux_sram1_hready[1];
    assign dec_core1_data_hresp[3]  = mux_sram1_hresp[1];
    assign dec_core1_data_gnt[3]    = mux_sram1_gnt[1];

    // core1.data -> sram2   (decoder slave 4, mux master 1)
    assign mux_sram2_haddr[1]  = dec_core1_data_haddr[4];
    assign mux_sram2_hwrite[1] = dec_core1_data_hwrite[4];
    assign mux_sram2_htrans[1] = dec_core1_data_htrans[4];
    assign mux_sram2_hsize[1]  = dec_core1_data_hsize[4];
    assign mux_sram2_hwdata[1] = dec_core1_data_hwdata[4];
    assign dec_core1_data_hrdata[4] = mux_sram2_hrdata[1];
    assign dec_core1_data_hready[4] = mux_sram2_hready[1];
    assign dec_core1_data_hresp[4]  = mux_sram2_hresp[1];
    assign dec_core1_data_gnt[4]    = mux_sram2_gnt[1];

    // core1.data -> sram3   (decoder slave 5, mux master 1)
    assign mux_sram3_haddr[1]  = dec_core1_data_haddr[5];
    assign mux_sram3_hwrite[1] = dec_core1_data_hwrite[5];
    assign mux_sram3_htrans[1] = dec_core1_data_htrans[5];
    assign mux_sram3_hsize[1]  = dec_core1_data_hsize[5];
    assign mux_sram3_hwdata[1] = dec_core1_data_hwdata[5];
    assign dec_core1_data_hrdata[5] = mux_sram3_hrdata[1];
    assign dec_core1_data_hready[5] = mux_sram3_hready[1];
    assign dec_core1_data_hresp[5]  = mux_sram3_hresp[1];
    assign dec_core1_data_gnt[5]    = mux_sram3_gnt[1];

    // core1.data -> sram4   (decoder slave 6, mux master 1)
    assign mux_sram4_haddr[1]  = dec_core1_data_haddr[6];
    assign mux_sram4_hwrite[1] = dec_core1_data_hwrite[6];
    assign mux_sram4_htrans[1] = dec_core1_data_htrans[6];
    assign mux_sram4_hsize[1]  = dec_core1_data_hsize[6];
    assign mux_sram4_hwdata[1] = dec_core1_data_hwdata[6];
    assign dec_core1_data_hrdata[6] = mux_sram4_hrdata[1];
    assign dec_core1_data_hready[6] = mux_sram4_hready[1];
    assign dec_core1_data_hresp[6]  = mux_sram4_hresp[1];
    assign dec_core1_data_gnt[6]    = mux_sram4_gnt[1];

    // core1.data -> sram5   (decoder slave 7, mux master 1)
    assign mux_sram5_haddr[1]  = dec_core1_data_haddr[7];
    assign mux_sram5_hwrite[1] = dec_core1_data_hwrite[7];
    assign mux_sram5_htrans[1] = dec_core1_data_htrans[7];
    assign mux_sram5_hsize[1]  = dec_core1_data_hsize[7];
    assign mux_sram5_hwdata[1] = dec_core1_data_hwdata[7];
    assign dec_core1_data_hrdata[7] = mux_sram5_hrdata[1];
    assign dec_core1_data_hready[7] = mux_sram5_hready[1];
    assign dec_core1_data_hresp[7]  = mux_sram5_hresp[1];
    assign dec_core1_data_gnt[7]    = mux_sram5_gnt[1];

    // core1.data -> sram6   (decoder slave 8, mux master 1)
    assign mux_sram6_haddr[1]  = dec_core1_data_haddr[8];
    assign mux_sram6_hwrite[1] = dec_core1_data_hwrite[8];
    assign mux_sram6_htrans[1] = dec_core1_data_htrans[8];
    assign mux_sram6_hsize[1]  = dec_core1_data_hsize[8];
    assign mux_sram6_hwdata[1] = dec_core1_data_hwdata[8];
    assign dec_core1_data_hrdata[8] = mux_sram6_hrdata[1];
    assign dec_core1_data_hready[8] = mux_sram6_hready[1];
    assign dec_core1_data_hresp[8]  = mux_sram6_hresp[1];
    assign dec_core1_data_gnt[8]    = mux_sram6_gnt[1];

    // core1.data -> sram7   (decoder slave 9, mux master 1)
    assign mux_sram7_haddr[1]  = dec_core1_data_haddr[9];
    assign mux_sram7_hwrite[1] = dec_core1_data_hwrite[9];
    assign mux_sram7_htrans[1] = dec_core1_data_htrans[9];
    assign mux_sram7_hsize[1]  = dec_core1_data_hsize[9];
    assign mux_sram7_hwdata[1] = dec_core1_data_hwdata[9];
    assign dec_core1_data_hrdata[9] = mux_sram7_hrdata[1];
    assign dec_core1_data_hready[9] = mux_sram7_hready[1];
    assign dec_core1_data_hresp[9]  = mux_sram7_hresp[1];
    assign dec_core1_data_gnt[9]    = mux_sram7_gnt[1];

    // core1.data -> periph   (decoder slave 10, mux master 1)
    assign mux_periph_haddr[1]  = dec_core1_data_haddr[10];
    assign mux_periph_hwrite[1] = dec_core1_data_hwrite[10];
    assign mux_periph_htrans[1] = dec_core1_data_htrans[10];
    assign mux_periph_hsize[1]  = dec_core1_data_hsize[10];
    assign mux_periph_hwdata[1] = dec_core1_data_hwdata[10];
    assign dec_core1_data_hrdata[10] = mux_periph_hrdata[1];
    assign dec_core1_data_hready[10] = mux_periph_hready[1];
    assign dec_core1_data_hresp[10]  = mux_periph_hresp[1];
    assign dec_core1_data_gnt[10]    = mux_periph_gnt[1];

    // core1.data -> dma0   (decoder slave 11, mux master 1)
    assign mux_dma0_haddr[1]  = dec_core1_data_haddr[11];
    assign mux_dma0_hwrite[1] = dec_core1_data_hwrite[11];
    assign mux_dma0_htrans[1] = dec_core1_data_htrans[11];
    assign mux_dma0_hsize[1]  = dec_core1_data_hsize[11];
    assign mux_dma0_hwdata[1] = dec_core1_data_hwdata[11];
    assign dec_core1_data_hrdata[11] = mux_dma0_hrdata[1];
    assign dec_core1_data_hready[11] = mux_dma0_hready[1];
    assign dec_core1_data_hresp[11]  = mux_dma0_hresp[1];
    assign dec_core1_data_gnt[11]    = mux_dma0_gnt[1];

    // core1.data -> psme0   (decoder slave 12, mux master 1)
    assign mux_psme0_haddr[1]  = dec_core1_data_haddr[12];
    assign mux_psme0_hwrite[1] = dec_core1_data_hwrite[12];
    assign mux_psme0_htrans[1] = dec_core1_data_htrans[12];
    assign mux_psme0_hsize[1]  = dec_core1_data_hsize[12];
    assign mux_psme0_hwdata[1] = dec_core1_data_hwdata[12];
    assign dec_core1_data_hrdata[12] = mux_psme0_hrdata[1];
    assign dec_core1_data_hready[12] = mux_psme0_hready[1];
    assign dec_core1_data_hresp[12]  = mux_psme0_hresp[1];
    assign dec_core1_data_gnt[12]    = mux_psme0_gnt[1];

    // core1.data -> psml0   (decoder slave 13, mux master 1)
    assign mux_psml0_haddr[1]  = dec_core1_data_haddr[13];
    assign mux_psml0_hwrite[1] = dec_core1_data_hwrite[13];
    assign mux_psml0_htrans[1] = dec_core1_data_htrans[13];
    assign mux_psml0_hsize[1]  = dec_core1_data_hsize[13];
    assign mux_psml0_hwdata[1] = dec_core1_data_hwdata[13];
    assign dec_core1_data_hrdata[13] = mux_psml0_hrdata[1];
    assign dec_core1_data_hready[13] = mux_psml0_hready[1];
    assign dec_core1_data_hresp[13]  = mux_psml0_hresp[1];
    assign dec_core1_data_gnt[13]    = mux_psml0_gnt[1];

    // core1.data -> psml1   (decoder slave 14, mux master 1)
    assign mux_psml1_haddr[1]  = dec_core1_data_haddr[14];
    assign mux_psml1_hwrite[1] = dec_core1_data_hwrite[14];
    assign mux_psml1_htrans[1] = dec_core1_data_htrans[14];
    assign mux_psml1_hsize[1]  = dec_core1_data_hsize[14];
    assign mux_psml1_hwdata[1] = dec_core1_data_hwdata[14];
    assign dec_core1_data_hrdata[14] = mux_psml1_hrdata[1];
    assign dec_core1_data_hready[14] = mux_psml1_hready[1];
    assign dec_core1_data_hresp[14]  = mux_psml1_hresp[1];
    assign dec_core1_data_gnt[14]    = mux_psml1_gnt[1];

    // core1.data -> psmshr0   (decoder slave 15, mux master 1)
    assign mux_psmshr0_haddr[1]  = dec_core1_data_haddr[15];
    assign mux_psmshr0_hwrite[1] = dec_core1_data_hwrite[15];
    assign mux_psmshr0_htrans[1] = dec_core1_data_htrans[15];
    assign mux_psmshr0_hsize[1]  = dec_core1_data_hsize[15];
    assign mux_psmshr0_hwdata[1] = dec_core1_data_hwdata[15];
    assign dec_core1_data_hrdata[15] = mux_psmshr0_hrdata[1];
    assign dec_core1_data_hready[15] = mux_psmshr0_hready[1];
    assign dec_core1_data_hresp[15]  = mux_psmshr0_hresp[1];
    assign dec_core1_data_gnt[15]    = mux_psmshr0_gnt[1];

    // core0.instruction -> rom0   (decoder slave 0, mux master 2)
    assign mux_rom0_haddr[2]  = dec_core0_instruction_haddr[0];
    assign mux_rom0_hwrite[2] = dec_core0_instruction_hwrite[0];
    assign mux_rom0_htrans[2] = dec_core0_instruction_htrans[0];
    assign mux_rom0_hsize[2]  = dec_core0_instruction_hsize[0];
    assign mux_rom0_hwdata[2] = dec_core0_instruction_hwdata[0];
    assign dec_core0_instruction_hrdata[0] = mux_rom0_hrdata[2];
    assign dec_core0_instruction_hready[0] = mux_rom0_hready[2];
    assign dec_core0_instruction_hresp[0]  = mux_rom0_hresp[2];
    assign dec_core0_instruction_gnt[0]    = mux_rom0_gnt[2];

    // core0.instruction -> xip   (decoder slave 1, mux master 2)
    assign mux_xip_haddr[2]  = dec_core0_instruction_haddr[1];
    assign mux_xip_hwrite[2] = dec_core0_instruction_hwrite[1];
    assign mux_xip_htrans[2] = dec_core0_instruction_htrans[1];
    assign mux_xip_hsize[2]  = dec_core0_instruction_hsize[1];
    assign mux_xip_hwdata[2] = dec_core0_instruction_hwdata[1];
    assign dec_core0_instruction_hrdata[1] = mux_xip_hrdata[2];
    assign dec_core0_instruction_hready[1] = mux_xip_hready[2];
    assign dec_core0_instruction_hresp[1]  = mux_xip_hresp[2];
    assign dec_core0_instruction_gnt[1]    = mux_xip_gnt[2];

    // core0.instruction -> sram0   (decoder slave 2, mux master 2)
    assign mux_sram0_haddr[2]  = dec_core0_instruction_haddr[2];
    assign mux_sram0_hwrite[2] = dec_core0_instruction_hwrite[2];
    assign mux_sram0_htrans[2] = dec_core0_instruction_htrans[2];
    assign mux_sram0_hsize[2]  = dec_core0_instruction_hsize[2];
    assign mux_sram0_hwdata[2] = dec_core0_instruction_hwdata[2];
    assign dec_core0_instruction_hrdata[2] = mux_sram0_hrdata[2];
    assign dec_core0_instruction_hready[2] = mux_sram0_hready[2];
    assign dec_core0_instruction_hresp[2]  = mux_sram0_hresp[2];
    assign dec_core0_instruction_gnt[2]    = mux_sram0_gnt[2];

    // core0.instruction -> sram1   (decoder slave 3, mux master 2)
    assign mux_sram1_haddr[2]  = dec_core0_instruction_haddr[3];
    assign mux_sram1_hwrite[2] = dec_core0_instruction_hwrite[3];
    assign mux_sram1_htrans[2] = dec_core0_instruction_htrans[3];
    assign mux_sram1_hsize[2]  = dec_core0_instruction_hsize[3];
    assign mux_sram1_hwdata[2] = dec_core0_instruction_hwdata[3];
    assign dec_core0_instruction_hrdata[3] = mux_sram1_hrdata[2];
    assign dec_core0_instruction_hready[3] = mux_sram1_hready[2];
    assign dec_core0_instruction_hresp[3]  = mux_sram1_hresp[2];
    assign dec_core0_instruction_gnt[3]    = mux_sram1_gnt[2];

    // core0.instruction -> sram2   (decoder slave 4, mux master 2)
    assign mux_sram2_haddr[2]  = dec_core0_instruction_haddr[4];
    assign mux_sram2_hwrite[2] = dec_core0_instruction_hwrite[4];
    assign mux_sram2_htrans[2] = dec_core0_instruction_htrans[4];
    assign mux_sram2_hsize[2]  = dec_core0_instruction_hsize[4];
    assign mux_sram2_hwdata[2] = dec_core0_instruction_hwdata[4];
    assign dec_core0_instruction_hrdata[4] = mux_sram2_hrdata[2];
    assign dec_core0_instruction_hready[4] = mux_sram2_hready[2];
    assign dec_core0_instruction_hresp[4]  = mux_sram2_hresp[2];
    assign dec_core0_instruction_gnt[4]    = mux_sram2_gnt[2];

    // core0.instruction -> sram3   (decoder slave 5, mux master 2)
    assign mux_sram3_haddr[2]  = dec_core0_instruction_haddr[5];
    assign mux_sram3_hwrite[2] = dec_core0_instruction_hwrite[5];
    assign mux_sram3_htrans[2] = dec_core0_instruction_htrans[5];
    assign mux_sram3_hsize[2]  = dec_core0_instruction_hsize[5];
    assign mux_sram3_hwdata[2] = dec_core0_instruction_hwdata[5];
    assign dec_core0_instruction_hrdata[5] = mux_sram3_hrdata[2];
    assign dec_core0_instruction_hready[5] = mux_sram3_hready[2];
    assign dec_core0_instruction_hresp[5]  = mux_sram3_hresp[2];
    assign dec_core0_instruction_gnt[5]    = mux_sram3_gnt[2];

    // core0.instruction -> sram4   (decoder slave 6, mux master 2)
    assign mux_sram4_haddr[2]  = dec_core0_instruction_haddr[6];
    assign mux_sram4_hwrite[2] = dec_core0_instruction_hwrite[6];
    assign mux_sram4_htrans[2] = dec_core0_instruction_htrans[6];
    assign mux_sram4_hsize[2]  = dec_core0_instruction_hsize[6];
    assign mux_sram4_hwdata[2] = dec_core0_instruction_hwdata[6];
    assign dec_core0_instruction_hrdata[6] = mux_sram4_hrdata[2];
    assign dec_core0_instruction_hready[6] = mux_sram4_hready[2];
    assign dec_core0_instruction_hresp[6]  = mux_sram4_hresp[2];
    assign dec_core0_instruction_gnt[6]    = mux_sram4_gnt[2];

    // core0.instruction -> sram5   (decoder slave 7, mux master 2)
    assign mux_sram5_haddr[2]  = dec_core0_instruction_haddr[7];
    assign mux_sram5_hwrite[2] = dec_core0_instruction_hwrite[7];
    assign mux_sram5_htrans[2] = dec_core0_instruction_htrans[7];
    assign mux_sram5_hsize[2]  = dec_core0_instruction_hsize[7];
    assign mux_sram5_hwdata[2] = dec_core0_instruction_hwdata[7];
    assign dec_core0_instruction_hrdata[7] = mux_sram5_hrdata[2];
    assign dec_core0_instruction_hready[7] = mux_sram5_hready[2];
    assign dec_core0_instruction_hresp[7]  = mux_sram5_hresp[2];
    assign dec_core0_instruction_gnt[7]    = mux_sram5_gnt[2];

    // core0.instruction -> sram6   (decoder slave 8, mux master 2)
    assign mux_sram6_haddr[2]  = dec_core0_instruction_haddr[8];
    assign mux_sram6_hwrite[2] = dec_core0_instruction_hwrite[8];
    assign mux_sram6_htrans[2] = dec_core0_instruction_htrans[8];
    assign mux_sram6_hsize[2]  = dec_core0_instruction_hsize[8];
    assign mux_sram6_hwdata[2] = dec_core0_instruction_hwdata[8];
    assign dec_core0_instruction_hrdata[8] = mux_sram6_hrdata[2];
    assign dec_core0_instruction_hready[8] = mux_sram6_hready[2];
    assign dec_core0_instruction_hresp[8]  = mux_sram6_hresp[2];
    assign dec_core0_instruction_gnt[8]    = mux_sram6_gnt[2];

    // core0.instruction -> sram7   (decoder slave 9, mux master 2)
    assign mux_sram7_haddr[2]  = dec_core0_instruction_haddr[9];
    assign mux_sram7_hwrite[2] = dec_core0_instruction_hwrite[9];
    assign mux_sram7_htrans[2] = dec_core0_instruction_htrans[9];
    assign mux_sram7_hsize[2]  = dec_core0_instruction_hsize[9];
    assign mux_sram7_hwdata[2] = dec_core0_instruction_hwdata[9];
    assign dec_core0_instruction_hrdata[9] = mux_sram7_hrdata[2];
    assign dec_core0_instruction_hready[9] = mux_sram7_hready[2];
    assign dec_core0_instruction_hresp[9]  = mux_sram7_hresp[2];
    assign dec_core0_instruction_gnt[9]    = mux_sram7_gnt[2];

    // core1.instruction -> rom0   (decoder slave 0, mux master 3)
    assign mux_rom0_haddr[3]  = dec_core1_instruction_haddr[0];
    assign mux_rom0_hwrite[3] = dec_core1_instruction_hwrite[0];
    assign mux_rom0_htrans[3] = dec_core1_instruction_htrans[0];
    assign mux_rom0_hsize[3]  = dec_core1_instruction_hsize[0];
    assign mux_rom0_hwdata[3] = dec_core1_instruction_hwdata[0];
    assign dec_core1_instruction_hrdata[0] = mux_rom0_hrdata[3];
    assign dec_core1_instruction_hready[0] = mux_rom0_hready[3];
    assign dec_core1_instruction_hresp[0]  = mux_rom0_hresp[3];
    assign dec_core1_instruction_gnt[0]    = mux_rom0_gnt[3];

    // core1.instruction -> xip   (decoder slave 1, mux master 3)
    assign mux_xip_haddr[3]  = dec_core1_instruction_haddr[1];
    assign mux_xip_hwrite[3] = dec_core1_instruction_hwrite[1];
    assign mux_xip_htrans[3] = dec_core1_instruction_htrans[1];
    assign mux_xip_hsize[3]  = dec_core1_instruction_hsize[1];
    assign mux_xip_hwdata[3] = dec_core1_instruction_hwdata[1];
    assign dec_core1_instruction_hrdata[1] = mux_xip_hrdata[3];
    assign dec_core1_instruction_hready[1] = mux_xip_hready[3];
    assign dec_core1_instruction_hresp[1]  = mux_xip_hresp[3];
    assign dec_core1_instruction_gnt[1]    = mux_xip_gnt[3];

    // core1.instruction -> sram0   (decoder slave 2, mux master 3)
    assign mux_sram0_haddr[3]  = dec_core1_instruction_haddr[2];
    assign mux_sram0_hwrite[3] = dec_core1_instruction_hwrite[2];
    assign mux_sram0_htrans[3] = dec_core1_instruction_htrans[2];
    assign mux_sram0_hsize[3]  = dec_core1_instruction_hsize[2];
    assign mux_sram0_hwdata[3] = dec_core1_instruction_hwdata[2];
    assign dec_core1_instruction_hrdata[2] = mux_sram0_hrdata[3];
    assign dec_core1_instruction_hready[2] = mux_sram0_hready[3];
    assign dec_core1_instruction_hresp[2]  = mux_sram0_hresp[3];
    assign dec_core1_instruction_gnt[2]    = mux_sram0_gnt[3];

    // core1.instruction -> sram1   (decoder slave 3, mux master 3)
    assign mux_sram1_haddr[3]  = dec_core1_instruction_haddr[3];
    assign mux_sram1_hwrite[3] = dec_core1_instruction_hwrite[3];
    assign mux_sram1_htrans[3] = dec_core1_instruction_htrans[3];
    assign mux_sram1_hsize[3]  = dec_core1_instruction_hsize[3];
    assign mux_sram1_hwdata[3] = dec_core1_instruction_hwdata[3];
    assign dec_core1_instruction_hrdata[3] = mux_sram1_hrdata[3];
    assign dec_core1_instruction_hready[3] = mux_sram1_hready[3];
    assign dec_core1_instruction_hresp[3]  = mux_sram1_hresp[3];
    assign dec_core1_instruction_gnt[3]    = mux_sram1_gnt[3];

    // core1.instruction -> sram2   (decoder slave 4, mux master 3)
    assign mux_sram2_haddr[3]  = dec_core1_instruction_haddr[4];
    assign mux_sram2_hwrite[3] = dec_core1_instruction_hwrite[4];
    assign mux_sram2_htrans[3] = dec_core1_instruction_htrans[4];
    assign mux_sram2_hsize[3]  = dec_core1_instruction_hsize[4];
    assign mux_sram2_hwdata[3] = dec_core1_instruction_hwdata[4];
    assign dec_core1_instruction_hrdata[4] = mux_sram2_hrdata[3];
    assign dec_core1_instruction_hready[4] = mux_sram2_hready[3];
    assign dec_core1_instruction_hresp[4]  = mux_sram2_hresp[3];
    assign dec_core1_instruction_gnt[4]    = mux_sram2_gnt[3];

    // core1.instruction -> sram3   (decoder slave 5, mux master 3)
    assign mux_sram3_haddr[3]  = dec_core1_instruction_haddr[5];
    assign mux_sram3_hwrite[3] = dec_core1_instruction_hwrite[5];
    assign mux_sram3_htrans[3] = dec_core1_instruction_htrans[5];
    assign mux_sram3_hsize[3]  = dec_core1_instruction_hsize[5];
    assign mux_sram3_hwdata[3] = dec_core1_instruction_hwdata[5];
    assign dec_core1_instruction_hrdata[5] = mux_sram3_hrdata[3];
    assign dec_core1_instruction_hready[5] = mux_sram3_hready[3];
    assign dec_core1_instruction_hresp[5]  = mux_sram3_hresp[3];
    assign dec_core1_instruction_gnt[5]    = mux_sram3_gnt[3];

    // core1.instruction -> sram4   (decoder slave 6, mux master 3)
    assign mux_sram4_haddr[3]  = dec_core1_instruction_haddr[6];
    assign mux_sram4_hwrite[3] = dec_core1_instruction_hwrite[6];
    assign mux_sram4_htrans[3] = dec_core1_instruction_htrans[6];
    assign mux_sram4_hsize[3]  = dec_core1_instruction_hsize[6];
    assign mux_sram4_hwdata[3] = dec_core1_instruction_hwdata[6];
    assign dec_core1_instruction_hrdata[6] = mux_sram4_hrdata[3];
    assign dec_core1_instruction_hready[6] = mux_sram4_hready[3];
    assign dec_core1_instruction_hresp[6]  = mux_sram4_hresp[3];
    assign dec_core1_instruction_gnt[6]    = mux_sram4_gnt[3];

    // core1.instruction -> sram5   (decoder slave 7, mux master 3)
    assign mux_sram5_haddr[3]  = dec_core1_instruction_haddr[7];
    assign mux_sram5_hwrite[3] = dec_core1_instruction_hwrite[7];
    assign mux_sram5_htrans[3] = dec_core1_instruction_htrans[7];
    assign mux_sram5_hsize[3]  = dec_core1_instruction_hsize[7];
    assign mux_sram5_hwdata[3] = dec_core1_instruction_hwdata[7];
    assign dec_core1_instruction_hrdata[7] = mux_sram5_hrdata[3];
    assign dec_core1_instruction_hready[7] = mux_sram5_hready[3];
    assign dec_core1_instruction_hresp[7]  = mux_sram5_hresp[3];
    assign dec_core1_instruction_gnt[7]    = mux_sram5_gnt[3];

    // core1.instruction -> sram6   (decoder slave 8, mux master 3)
    assign mux_sram6_haddr[3]  = dec_core1_instruction_haddr[8];
    assign mux_sram6_hwrite[3] = dec_core1_instruction_hwrite[8];
    assign mux_sram6_htrans[3] = dec_core1_instruction_htrans[8];
    assign mux_sram6_hsize[3]  = dec_core1_instruction_hsize[8];
    assign mux_sram6_hwdata[3] = dec_core1_instruction_hwdata[8];
    assign dec_core1_instruction_hrdata[8] = mux_sram6_hrdata[3];
    assign dec_core1_instruction_hready[8] = mux_sram6_hready[3];
    assign dec_core1_instruction_hresp[8]  = mux_sram6_hresp[3];
    assign dec_core1_instruction_gnt[8]    = mux_sram6_gnt[3];

    // core1.instruction -> sram7   (decoder slave 9, mux master 3)
    assign mux_sram7_haddr[3]  = dec_core1_instruction_haddr[9];
    assign mux_sram7_hwrite[3] = dec_core1_instruction_hwrite[9];
    assign mux_sram7_htrans[3] = dec_core1_instruction_htrans[9];
    assign mux_sram7_hsize[3]  = dec_core1_instruction_hsize[9];
    assign mux_sram7_hwdata[3] = dec_core1_instruction_hwdata[9];
    assign dec_core1_instruction_hrdata[9] = mux_sram7_hrdata[3];
    assign dec_core1_instruction_hready[9] = mux_sram7_hready[3];
    assign dec_core1_instruction_hresp[9]  = mux_sram7_hresp[3];
    assign dec_core1_instruction_gnt[9]    = mux_sram7_gnt[3];

    // dma0.mem -> rom0   (decoder slave 0, mux master 4)
    assign mux_rom0_haddr[4]  = dec_dma0_mem_haddr[0];
    assign mux_rom0_hwrite[4] = dec_dma0_mem_hwrite[0];
    assign mux_rom0_htrans[4] = dec_dma0_mem_htrans[0];
    assign mux_rom0_hsize[4]  = dec_dma0_mem_hsize[0];
    assign mux_rom0_hwdata[4] = dec_dma0_mem_hwdata[0];
    assign dec_dma0_mem_hrdata[0] = mux_rom0_hrdata[4];
    assign dec_dma0_mem_hready[0] = mux_rom0_hready[4];
    assign dec_dma0_mem_hresp[0]  = mux_rom0_hresp[4];
    assign dec_dma0_mem_gnt[0]    = mux_rom0_gnt[4];

    // dma0.mem -> xip   (decoder slave 1, mux master 4)
    assign mux_xip_haddr[4]  = dec_dma0_mem_haddr[1];
    assign mux_xip_hwrite[4] = dec_dma0_mem_hwrite[1];
    assign mux_xip_htrans[4] = dec_dma0_mem_htrans[1];
    assign mux_xip_hsize[4]  = dec_dma0_mem_hsize[1];
    assign mux_xip_hwdata[4] = dec_dma0_mem_hwdata[1];
    assign dec_dma0_mem_hrdata[1] = mux_xip_hrdata[4];
    assign dec_dma0_mem_hready[1] = mux_xip_hready[4];
    assign dec_dma0_mem_hresp[1]  = mux_xip_hresp[4];
    assign dec_dma0_mem_gnt[1]    = mux_xip_gnt[4];

    // dma0.mem -> sram0   (decoder slave 2, mux master 4)
    assign mux_sram0_haddr[4]  = dec_dma0_mem_haddr[2];
    assign mux_sram0_hwrite[4] = dec_dma0_mem_hwrite[2];
    assign mux_sram0_htrans[4] = dec_dma0_mem_htrans[2];
    assign mux_sram0_hsize[4]  = dec_dma0_mem_hsize[2];
    assign mux_sram0_hwdata[4] = dec_dma0_mem_hwdata[2];
    assign dec_dma0_mem_hrdata[2] = mux_sram0_hrdata[4];
    assign dec_dma0_mem_hready[2] = mux_sram0_hready[4];
    assign dec_dma0_mem_hresp[2]  = mux_sram0_hresp[4];
    assign dec_dma0_mem_gnt[2]    = mux_sram0_gnt[4];

    // dma0.mem -> sram1   (decoder slave 3, mux master 4)
    assign mux_sram1_haddr[4]  = dec_dma0_mem_haddr[3];
    assign mux_sram1_hwrite[4] = dec_dma0_mem_hwrite[3];
    assign mux_sram1_htrans[4] = dec_dma0_mem_htrans[3];
    assign mux_sram1_hsize[4]  = dec_dma0_mem_hsize[3];
    assign mux_sram1_hwdata[4] = dec_dma0_mem_hwdata[3];
    assign dec_dma0_mem_hrdata[3] = mux_sram1_hrdata[4];
    assign dec_dma0_mem_hready[3] = mux_sram1_hready[4];
    assign dec_dma0_mem_hresp[3]  = mux_sram1_hresp[4];
    assign dec_dma0_mem_gnt[3]    = mux_sram1_gnt[4];

    // dma0.mem -> sram2   (decoder slave 4, mux master 4)
    assign mux_sram2_haddr[4]  = dec_dma0_mem_haddr[4];
    assign mux_sram2_hwrite[4] = dec_dma0_mem_hwrite[4];
    assign mux_sram2_htrans[4] = dec_dma0_mem_htrans[4];
    assign mux_sram2_hsize[4]  = dec_dma0_mem_hsize[4];
    assign mux_sram2_hwdata[4] = dec_dma0_mem_hwdata[4];
    assign dec_dma0_mem_hrdata[4] = mux_sram2_hrdata[4];
    assign dec_dma0_mem_hready[4] = mux_sram2_hready[4];
    assign dec_dma0_mem_hresp[4]  = mux_sram2_hresp[4];
    assign dec_dma0_mem_gnt[4]    = mux_sram2_gnt[4];

    // dma0.mem -> sram3   (decoder slave 5, mux master 4)
    assign mux_sram3_haddr[4]  = dec_dma0_mem_haddr[5];
    assign mux_sram3_hwrite[4] = dec_dma0_mem_hwrite[5];
    assign mux_sram3_htrans[4] = dec_dma0_mem_htrans[5];
    assign mux_sram3_hsize[4]  = dec_dma0_mem_hsize[5];
    assign mux_sram3_hwdata[4] = dec_dma0_mem_hwdata[5];
    assign dec_dma0_mem_hrdata[5] = mux_sram3_hrdata[4];
    assign dec_dma0_mem_hready[5] = mux_sram3_hready[4];
    assign dec_dma0_mem_hresp[5]  = mux_sram3_hresp[4];
    assign dec_dma0_mem_gnt[5]    = mux_sram3_gnt[4];

    // dma0.mem -> sram4   (decoder slave 6, mux master 4)
    assign mux_sram4_haddr[4]  = dec_dma0_mem_haddr[6];
    assign mux_sram4_hwrite[4] = dec_dma0_mem_hwrite[6];
    assign mux_sram4_htrans[4] = dec_dma0_mem_htrans[6];
    assign mux_sram4_hsize[4]  = dec_dma0_mem_hsize[6];
    assign mux_sram4_hwdata[4] = dec_dma0_mem_hwdata[6];
    assign dec_dma0_mem_hrdata[6] = mux_sram4_hrdata[4];
    assign dec_dma0_mem_hready[6] = mux_sram4_hready[4];
    assign dec_dma0_mem_hresp[6]  = mux_sram4_hresp[4];
    assign dec_dma0_mem_gnt[6]    = mux_sram4_gnt[4];

    // dma0.mem -> sram5   (decoder slave 7, mux master 4)
    assign mux_sram5_haddr[4]  = dec_dma0_mem_haddr[7];
    assign mux_sram5_hwrite[4] = dec_dma0_mem_hwrite[7];
    assign mux_sram5_htrans[4] = dec_dma0_mem_htrans[7];
    assign mux_sram5_hsize[4]  = dec_dma0_mem_hsize[7];
    assign mux_sram5_hwdata[4] = dec_dma0_mem_hwdata[7];
    assign dec_dma0_mem_hrdata[7] = mux_sram5_hrdata[4];
    assign dec_dma0_mem_hready[7] = mux_sram5_hready[4];
    assign dec_dma0_mem_hresp[7]  = mux_sram5_hresp[4];
    assign dec_dma0_mem_gnt[7]    = mux_sram5_gnt[4];

    // dma0.mem -> sram6   (decoder slave 8, mux master 4)
    assign mux_sram6_haddr[4]  = dec_dma0_mem_haddr[8];
    assign mux_sram6_hwrite[4] = dec_dma0_mem_hwrite[8];
    assign mux_sram6_htrans[4] = dec_dma0_mem_htrans[8];
    assign mux_sram6_hsize[4]  = dec_dma0_mem_hsize[8];
    assign mux_sram6_hwdata[4] = dec_dma0_mem_hwdata[8];
    assign dec_dma0_mem_hrdata[8] = mux_sram6_hrdata[4];
    assign dec_dma0_mem_hready[8] = mux_sram6_hready[4];
    assign dec_dma0_mem_hresp[8]  = mux_sram6_hresp[4];
    assign dec_dma0_mem_gnt[8]    = mux_sram6_gnt[4];

    // dma0.mem -> sram7   (decoder slave 9, mux master 4)
    assign mux_sram7_haddr[4]  = dec_dma0_mem_haddr[9];
    assign mux_sram7_hwrite[4] = dec_dma0_mem_hwrite[9];
    assign mux_sram7_htrans[4] = dec_dma0_mem_htrans[9];
    assign mux_sram7_hsize[4]  = dec_dma0_mem_hsize[9];
    assign mux_sram7_hwdata[4] = dec_dma0_mem_hwdata[9];
    assign dec_dma0_mem_hrdata[9] = mux_sram7_hrdata[4];
    assign dec_dma0_mem_hready[9] = mux_sram7_hready[4];
    assign dec_dma0_mem_hresp[9]  = mux_sram7_hresp[4];
    assign dec_dma0_mem_gnt[9]    = mux_sram7_gnt[4];

    // dma0.mem -> periph   (decoder slave 10, mux master 2)
    assign mux_periph_haddr[2]  = dec_dma0_mem_haddr[10];
    assign mux_periph_hwrite[2] = dec_dma0_mem_hwrite[10];
    assign mux_periph_htrans[2] = dec_dma0_mem_htrans[10];
    assign mux_periph_hsize[2]  = dec_dma0_mem_hsize[10];
    assign mux_periph_hwdata[2] = dec_dma0_mem_hwdata[10];
    assign dec_dma0_mem_hrdata[10] = mux_periph_hrdata[2];
    assign dec_dma0_mem_hready[10] = mux_periph_hready[2];
    assign dec_dma0_mem_hresp[10]  = mux_periph_hresp[2];
    assign dec_dma0_mem_gnt[10]    = mux_periph_gnt[2];

    // dma0.mem -> dma0   (decoder slave 11, mux master 2)
    assign mux_dma0_haddr[2]  = dec_dma0_mem_haddr[11];
    assign mux_dma0_hwrite[2] = dec_dma0_mem_hwrite[11];
    assign mux_dma0_htrans[2] = dec_dma0_mem_htrans[11];
    assign mux_dma0_hsize[2]  = dec_dma0_mem_hsize[11];
    assign mux_dma0_hwdata[2] = dec_dma0_mem_hwdata[11];
    assign dec_dma0_mem_hrdata[11] = mux_dma0_hrdata[2];
    assign dec_dma0_mem_hready[11] = mux_dma0_hready[2];
    assign dec_dma0_mem_hresp[11]  = mux_dma0_hresp[2];
    assign dec_dma0_mem_gnt[11]    = mux_dma0_gnt[2];

    // dma0.mem -> psme0   (decoder slave 12, mux master 2)
    assign mux_psme0_haddr[2]  = dec_dma0_mem_haddr[12];
    assign mux_psme0_hwrite[2] = dec_dma0_mem_hwrite[12];
    assign mux_psme0_htrans[2] = dec_dma0_mem_htrans[12];
    assign mux_psme0_hsize[2]  = dec_dma0_mem_hsize[12];
    assign mux_psme0_hwdata[2] = dec_dma0_mem_hwdata[12];
    assign dec_dma0_mem_hrdata[12] = mux_psme0_hrdata[2];
    assign dec_dma0_mem_hready[12] = mux_psme0_hready[2];
    assign dec_dma0_mem_hresp[12]  = mux_psme0_hresp[2];
    assign dec_dma0_mem_gnt[12]    = mux_psme0_gnt[2];

    // dma0.mem -> psml0   (decoder slave 13, mux master 2)
    assign mux_psml0_haddr[2]  = dec_dma0_mem_haddr[13];
    assign mux_psml0_hwrite[2] = dec_dma0_mem_hwrite[13];
    assign mux_psml0_htrans[2] = dec_dma0_mem_htrans[13];
    assign mux_psml0_hsize[2]  = dec_dma0_mem_hsize[13];
    assign mux_psml0_hwdata[2] = dec_dma0_mem_hwdata[13];
    assign dec_dma0_mem_hrdata[13] = mux_psml0_hrdata[2];
    assign dec_dma0_mem_hready[13] = mux_psml0_hready[2];
    assign dec_dma0_mem_hresp[13]  = mux_psml0_hresp[2];
    assign dec_dma0_mem_gnt[13]    = mux_psml0_gnt[2];

    // dma0.mem -> psml1   (decoder slave 14, mux master 2)
    assign mux_psml1_haddr[2]  = dec_dma0_mem_haddr[14];
    assign mux_psml1_hwrite[2] = dec_dma0_mem_hwrite[14];
    assign mux_psml1_htrans[2] = dec_dma0_mem_htrans[14];
    assign mux_psml1_hsize[2]  = dec_dma0_mem_hsize[14];
    assign mux_psml1_hwdata[2] = dec_dma0_mem_hwdata[14];
    assign dec_dma0_mem_hrdata[14] = mux_psml1_hrdata[2];
    assign dec_dma0_mem_hready[14] = mux_psml1_hready[2];
    assign dec_dma0_mem_hresp[14]  = mux_psml1_hresp[2];
    assign dec_dma0_mem_gnt[14]    = mux_psml1_gnt[2];

    // dma0.mem -> psmshr0   (decoder slave 15, mux master 2)
    assign mux_psmshr0_haddr[2]  = dec_dma0_mem_haddr[15];
    assign mux_psmshr0_hwrite[2] = dec_dma0_mem_hwrite[15];
    assign mux_psmshr0_htrans[2] = dec_dma0_mem_htrans[15];
    assign mux_psmshr0_hsize[2]  = dec_dma0_mem_hsize[15];
    assign mux_psmshr0_hwdata[2] = dec_dma0_mem_hwdata[15];
    assign dec_dma0_mem_hrdata[15] = mux_psmshr0_hrdata[2];
    assign dec_dma0_mem_hready[15] = mux_psmshr0_hready[2];
    assign dec_dma0_mem_hresp[15]  = mux_psmshr0_hresp[2];
    assign dec_dma0_mem_gnt[15]    = mux_psmshr0_gnt[2];

    // mlacc0.mem -> xip   (decoder slave 0, mux master 5)
    assign mux_xip_haddr[5]  = dec_mlacc0_mem_haddr[0];
    assign mux_xip_hwrite[5] = dec_mlacc0_mem_hwrite[0];
    assign mux_xip_htrans[5] = dec_mlacc0_mem_htrans[0];
    assign mux_xip_hsize[5]  = dec_mlacc0_mem_hsize[0];
    assign mux_xip_hwdata[5] = dec_mlacc0_mem_hwdata[0];
    assign dec_mlacc0_mem_hrdata[0] = mux_xip_hrdata[5];
    assign dec_mlacc0_mem_hready[0] = mux_xip_hready[5];
    assign dec_mlacc0_mem_hresp[0]  = mux_xip_hresp[5];
    assign dec_mlacc0_mem_gnt[0]    = mux_xip_gnt[5];

    // mlacc0.mem -> sram6   (decoder slave 1, mux master 5)
    assign mux_sram6_haddr[5]  = dec_mlacc0_mem_haddr[1];
    assign mux_sram6_hwrite[5] = dec_mlacc0_mem_hwrite[1];
    assign mux_sram6_htrans[5] = dec_mlacc0_mem_htrans[1];
    assign mux_sram6_hsize[5]  = dec_mlacc0_mem_hsize[1];
    assign mux_sram6_hwdata[5] = dec_mlacc0_mem_hwdata[1];
    assign dec_mlacc0_mem_hrdata[1] = mux_sram6_hrdata[5];
    assign dec_mlacc0_mem_hready[1] = mux_sram6_hready[5];
    assign dec_mlacc0_mem_hresp[1]  = mux_sram6_hresp[5];
    assign dec_mlacc0_mem_gnt[1]    = mux_sram6_gnt[5];

    // mlacc0.mem -> sram7   (decoder slave 2, mux master 5)
    assign mux_sram7_haddr[5]  = dec_mlacc0_mem_haddr[2];
    assign mux_sram7_hwrite[5] = dec_mlacc0_mem_hwrite[2];
    assign mux_sram7_htrans[5] = dec_mlacc0_mem_htrans[2];
    assign mux_sram7_hsize[5]  = dec_mlacc0_mem_hsize[2];
    assign mux_sram7_hwdata[5] = dec_mlacc0_mem_hwdata[2];
    assign dec_mlacc0_mem_hrdata[2] = mux_sram7_hrdata[5];
    assign dec_mlacc0_mem_hready[2] = mux_sram7_hready[5];
    assign dec_mlacc0_mem_hresp[2]  = mux_sram7_hresp[5];
    assign dec_mlacc0_mem_gnt[2]    = mux_sram7_gnt[5];

    // sba0.mem -> sram0   (decoder slave 0, mux master 5)
    assign mux_sram0_haddr[5]  = dec_sba0_mem_haddr[0];
    assign mux_sram0_hwrite[5] = dec_sba0_mem_hwrite[0];
    assign mux_sram0_htrans[5] = dec_sba0_mem_htrans[0];
    assign mux_sram0_hsize[5]  = dec_sba0_mem_hsize[0];
    assign mux_sram0_hwdata[5] = dec_sba0_mem_hwdata[0];
    assign dec_sba0_mem_hrdata[0] = mux_sram0_hrdata[5];
    assign dec_sba0_mem_hready[0] = mux_sram0_hready[5];
    assign dec_sba0_mem_hresp[0]  = mux_sram0_hresp[5];
    assign dec_sba0_mem_gnt[0]    = mux_sram0_gnt[5];

    // sba0.mem -> sram1   (decoder slave 1, mux master 5)
    assign mux_sram1_haddr[5]  = dec_sba0_mem_haddr[1];
    assign mux_sram1_hwrite[5] = dec_sba0_mem_hwrite[1];
    assign mux_sram1_htrans[5] = dec_sba0_mem_htrans[1];
    assign mux_sram1_hsize[5]  = dec_sba0_mem_hsize[1];
    assign mux_sram1_hwdata[5] = dec_sba0_mem_hwdata[1];
    assign dec_sba0_mem_hrdata[1] = mux_sram1_hrdata[5];
    assign dec_sba0_mem_hready[1] = mux_sram1_hready[5];
    assign dec_sba0_mem_hresp[1]  = mux_sram1_hresp[5];
    assign dec_sba0_mem_gnt[1]    = mux_sram1_gnt[5];

    // sba0.mem -> sram2   (decoder slave 2, mux master 5)
    assign mux_sram2_haddr[5]  = dec_sba0_mem_haddr[2];
    assign mux_sram2_hwrite[5] = dec_sba0_mem_hwrite[2];
    assign mux_sram2_htrans[5] = dec_sba0_mem_htrans[2];
    assign mux_sram2_hsize[5]  = dec_sba0_mem_hsize[2];
    assign mux_sram2_hwdata[5] = dec_sba0_mem_hwdata[2];
    assign dec_sba0_mem_hrdata[2] = mux_sram2_hrdata[5];
    assign dec_sba0_mem_hready[2] = mux_sram2_hready[5];
    assign dec_sba0_mem_hresp[2]  = mux_sram2_hresp[5];
    assign dec_sba0_mem_gnt[2]    = mux_sram2_gnt[5];

    // sba0.mem -> sram3   (decoder slave 3, mux master 5)
    assign mux_sram3_haddr[5]  = dec_sba0_mem_haddr[3];
    assign mux_sram3_hwrite[5] = dec_sba0_mem_hwrite[3];
    assign mux_sram3_htrans[5] = dec_sba0_mem_htrans[3];
    assign mux_sram3_hsize[5]  = dec_sba0_mem_hsize[3];
    assign mux_sram3_hwdata[5] = dec_sba0_mem_hwdata[3];
    assign dec_sba0_mem_hrdata[3] = mux_sram3_hrdata[5];
    assign dec_sba0_mem_hready[3] = mux_sram3_hready[5];
    assign dec_sba0_mem_hresp[3]  = mux_sram3_hresp[5];
    assign dec_sba0_mem_gnt[3]    = mux_sram3_gnt[5];

    // sba0.mem -> sram4   (decoder slave 4, mux master 5)
    assign mux_sram4_haddr[5]  = dec_sba0_mem_haddr[4];
    assign mux_sram4_hwrite[5] = dec_sba0_mem_hwrite[4];
    assign mux_sram4_htrans[5] = dec_sba0_mem_htrans[4];
    assign mux_sram4_hsize[5]  = dec_sba0_mem_hsize[4];
    assign mux_sram4_hwdata[5] = dec_sba0_mem_hwdata[4];
    assign dec_sba0_mem_hrdata[4] = mux_sram4_hrdata[5];
    assign dec_sba0_mem_hready[4] = mux_sram4_hready[5];
    assign dec_sba0_mem_hresp[4]  = mux_sram4_hresp[5];
    assign dec_sba0_mem_gnt[4]    = mux_sram4_gnt[5];

    // sba0.mem -> sram5   (decoder slave 5, mux master 5)
    assign mux_sram5_haddr[5]  = dec_sba0_mem_haddr[5];
    assign mux_sram5_hwrite[5] = dec_sba0_mem_hwrite[5];
    assign mux_sram5_htrans[5] = dec_sba0_mem_htrans[5];
    assign mux_sram5_hsize[5]  = dec_sba0_mem_hsize[5];
    assign mux_sram5_hwdata[5] = dec_sba0_mem_hwdata[5];
    assign dec_sba0_mem_hrdata[5] = mux_sram5_hrdata[5];
    assign dec_sba0_mem_hready[5] = mux_sram5_hready[5];
    assign dec_sba0_mem_hresp[5]  = mux_sram5_hresp[5];
    assign dec_sba0_mem_gnt[5]    = mux_sram5_gnt[5];

    // sba0.mem -> sram6   (decoder slave 6, mux master 6)
    assign mux_sram6_haddr[6]  = dec_sba0_mem_haddr[6];
    assign mux_sram6_hwrite[6] = dec_sba0_mem_hwrite[6];
    assign mux_sram6_htrans[6] = dec_sba0_mem_htrans[6];
    assign mux_sram6_hsize[6]  = dec_sba0_mem_hsize[6];
    assign mux_sram6_hwdata[6] = dec_sba0_mem_hwdata[6];
    assign dec_sba0_mem_hrdata[6] = mux_sram6_hrdata[6];
    assign dec_sba0_mem_hready[6] = mux_sram6_hready[6];
    assign dec_sba0_mem_hresp[6]  = mux_sram6_hresp[6];
    assign dec_sba0_mem_gnt[6]    = mux_sram6_gnt[6];

    // sba0.mem -> sram7   (decoder slave 7, mux master 6)
    assign mux_sram7_haddr[6]  = dec_sba0_mem_haddr[7];
    assign mux_sram7_hwrite[6] = dec_sba0_mem_hwrite[7];
    assign mux_sram7_htrans[6] = dec_sba0_mem_htrans[7];
    assign mux_sram7_hsize[6]  = dec_sba0_mem_hsize[7];
    assign mux_sram7_hwdata[6] = dec_sba0_mem_hwdata[7];
    assign dec_sba0_mem_hrdata[7] = mux_sram7_hrdata[6];
    assign dec_sba0_mem_hready[7] = mux_sram7_hready[6];
    assign dec_sba0_mem_hresp[7]  = mux_sram7_hresp[6];
    assign dec_sba0_mem_gnt[7]    = mux_sram7_gnt[6];

    // sba0.mem -> periph   (decoder slave 8, mux master 3)
    assign mux_periph_haddr[3]  = dec_sba0_mem_haddr[8];
    assign mux_periph_hwrite[3] = dec_sba0_mem_hwrite[8];
    assign mux_periph_htrans[3] = dec_sba0_mem_htrans[8];
    assign mux_periph_hsize[3]  = dec_sba0_mem_hsize[8];
    assign mux_periph_hwdata[3] = dec_sba0_mem_hwdata[8];
    assign dec_sba0_mem_hrdata[8] = mux_periph_hrdata[3];
    assign dec_sba0_mem_hready[8] = mux_periph_hready[3];
    assign dec_sba0_mem_hresp[8]  = mux_periph_hresp[3];
    assign dec_sba0_mem_gnt[8]    = mux_periph_gnt[3];

    // sba0.mem -> dma0   (decoder slave 9, mux master 3)
    assign mux_dma0_haddr[3]  = dec_sba0_mem_haddr[9];
    assign mux_dma0_hwrite[3] = dec_sba0_mem_hwrite[9];
    assign mux_dma0_htrans[3] = dec_sba0_mem_htrans[9];
    assign mux_dma0_hsize[3]  = dec_sba0_mem_hsize[9];
    assign mux_dma0_hwdata[3] = dec_sba0_mem_hwdata[9];
    assign dec_sba0_mem_hrdata[9] = mux_dma0_hrdata[3];
    assign dec_sba0_mem_hready[9] = mux_dma0_hready[3];
    assign dec_sba0_mem_hresp[9]  = mux_dma0_hresp[3];
    assign dec_sba0_mem_gnt[9]    = mux_dma0_gnt[3];

    // sba0.mem -> psme0   (decoder slave 10, mux master 3)
    assign mux_psme0_haddr[3]  = dec_sba0_mem_haddr[10];
    assign mux_psme0_hwrite[3] = dec_sba0_mem_hwrite[10];
    assign mux_psme0_htrans[3] = dec_sba0_mem_htrans[10];
    assign mux_psme0_hsize[3]  = dec_sba0_mem_hsize[10];
    assign mux_psme0_hwdata[3] = dec_sba0_mem_hwdata[10];
    assign dec_sba0_mem_hrdata[10] = mux_psme0_hrdata[3];
    assign dec_sba0_mem_hready[10] = mux_psme0_hready[3];
    assign dec_sba0_mem_hresp[10]  = mux_psme0_hresp[3];
    assign dec_sba0_mem_gnt[10]    = mux_psme0_gnt[3];

    // sba0.mem -> psml0   (decoder slave 11, mux master 3)
    assign mux_psml0_haddr[3]  = dec_sba0_mem_haddr[11];
    assign mux_psml0_hwrite[3] = dec_sba0_mem_hwrite[11];
    assign mux_psml0_htrans[3] = dec_sba0_mem_htrans[11];
    assign mux_psml0_hsize[3]  = dec_sba0_mem_hsize[11];
    assign mux_psml0_hwdata[3] = dec_sba0_mem_hwdata[11];
    assign dec_sba0_mem_hrdata[11] = mux_psml0_hrdata[3];
    assign dec_sba0_mem_hready[11] = mux_psml0_hready[3];
    assign dec_sba0_mem_hresp[11]  = mux_psml0_hresp[3];
    assign dec_sba0_mem_gnt[11]    = mux_psml0_gnt[3];

    // sba0.mem -> psml1   (decoder slave 12, mux master 3)
    assign mux_psml1_haddr[3]  = dec_sba0_mem_haddr[12];
    assign mux_psml1_hwrite[3] = dec_sba0_mem_hwrite[12];
    assign mux_psml1_htrans[3] = dec_sba0_mem_htrans[12];
    assign mux_psml1_hsize[3]  = dec_sba0_mem_hsize[12];
    assign mux_psml1_hwdata[3] = dec_sba0_mem_hwdata[12];
    assign dec_sba0_mem_hrdata[12] = mux_psml1_hrdata[3];
    assign dec_sba0_mem_hready[12] = mux_psml1_hready[3];
    assign dec_sba0_mem_hresp[12]  = mux_psml1_hresp[3];
    assign dec_sba0_mem_gnt[12]    = mux_psml1_gnt[3];

    // sba0.mem -> psmshr0   (decoder slave 13, mux master 3)
    assign mux_psmshr0_haddr[3]  = dec_sba0_mem_haddr[13];
    assign mux_psmshr0_hwrite[3] = dec_sba0_mem_hwrite[13];
    assign mux_psmshr0_htrans[3] = dec_sba0_mem_htrans[13];
    assign mux_psmshr0_hsize[3]  = dec_sba0_mem_hsize[13];
    assign mux_psmshr0_hwdata[3] = dec_sba0_mem_hwdata[13];
    assign dec_sba0_mem_hrdata[13] = mux_psmshr0_hrdata[3];
    assign dec_sba0_mem_hready[13] = mux_psmshr0_hready[3];
    assign dec_sba0_mem_hresp[13]  = mux_psmshr0_hresp[3];
    assign dec_sba0_mem_gnt[13]    = mux_psmshr0_gnt[3];

    // Exclusive monitor: the verdict on each presented request
    // the word of each writer's presented request, and whether its write lands on an exclusive slave this cycle
    assign x_core0_data_word = dec_core0_data_haddr[2][15:2];
    assign x_core0_data_landed = mux_sram0_landed[0] | mux_sram1_landed[0] | mux_sram2_landed[0] | mux_sram3_landed[0] | mux_sram4_landed[0] | mux_sram5_landed[0] | mux_sram6_landed[0] | mux_sram7_landed[0];
    assign x_core1_data_word = dec_core1_data_haddr[2][15:2];
    assign x_core1_data_landed = mux_sram0_landed[1] | mux_sram1_landed[1] | mux_sram2_landed[1] | mux_sram3_landed[1] | mux_sram4_landed[1] | mux_sram5_landed[1] | mux_sram6_landed[1] | mux_sram7_landed[1];
    assign x_core0_instruction_word = dec_core0_instruction_haddr[2][15:2];
    assign x_core0_instruction_landed = mux_sram0_landed[2] | mux_sram1_landed[2] | mux_sram2_landed[2] | mux_sram3_landed[2] | mux_sram4_landed[2] | mux_sram5_landed[2] | mux_sram6_landed[2] | mux_sram7_landed[2];
    assign x_core1_instruction_word = dec_core1_instruction_haddr[2][15:2];
    assign x_core1_instruction_landed = mux_sram0_landed[3] | mux_sram1_landed[3] | mux_sram2_landed[3] | mux_sram3_landed[3] | mux_sram4_landed[3] | mux_sram5_landed[3] | mux_sram6_landed[3] | mux_sram7_landed[3];
    assign x_dma0_mem_word = dec_dma0_mem_haddr[2][15:2];
    assign x_dma0_mem_landed = mux_sram0_landed[4] | mux_sram1_landed[4] | mux_sram2_landed[4] | mux_sram3_landed[4] | mux_sram4_landed[4] | mux_sram5_landed[4] | mux_sram6_landed[4] | mux_sram7_landed[4];
    assign x_sba0_mem_word = dec_sba0_mem_haddr[0][15:2];
    assign x_sba0_mem_landed = mux_sram0_landed[5] | mux_sram1_landed[5] | mux_sram2_landed[5] | mux_sram3_landed[5] | mux_sram4_landed[5] | mux_sram5_landed[5] | mux_sram6_landed[6] | mux_sram7_landed[6];
    assign x_mlacc0_mem_word = dec_mlacc0_mem_haddr[1][15:2];
    assign x_mlacc0_mem_landed = mux_sram6_landed[5] | mux_sram7_landed[5];
    // own entry: held and on the word of the presented request; refuse: an exclusive write the entry does not allow
    assign x_core0_data_ok = x_core0_data_valid_r & (x_core0_data_word_r == x_core0_data_word);
    assign x_core0_data_refuse = dec_core0_data_hexcl[2] & dec_core0_data_hwrite[2] & ~x_core0_data_ok;
    assign x_core0_data_xgnt = mux_sram0_gnt[0] | mux_sram1_gnt[0] | mux_sram2_gnt[0] | mux_sram3_gnt[0] | mux_sram4_gnt[0] | mux_sram5_gnt[0] | mux_sram6_gnt[0] | mux_sram7_gnt[0];
    assign x_core0_data_snoop = (x_core0_data_landed & (x_core0_data_word == x_core0_data_word_r)) | (x_core1_data_landed & (x_core1_data_word == x_core0_data_word_r)) | (x_core0_instruction_landed & (x_core0_instruction_word == x_core0_data_word_r)) | (x_core1_instruction_landed & (x_core1_instruction_word == x_core0_data_word_r)) | (x_dma0_mem_landed & (x_dma0_mem_word == x_core0_data_word_r)) | (x_sba0_mem_landed & (x_sba0_mem_word == x_core0_data_word_r)) | (x_mlacc0_mem_landed & (x_mlacc0_mem_word == x_core0_data_word_r));
    assign x_core1_data_ok = x_core1_data_valid_r & (x_core1_data_word_r == x_core1_data_word);
    assign x_core1_data_refuse = dec_core1_data_hexcl[2] & dec_core1_data_hwrite[2] & ~x_core1_data_ok;
    assign x_core1_data_xgnt = mux_sram0_gnt[1] | mux_sram1_gnt[1] | mux_sram2_gnt[1] | mux_sram3_gnt[1] | mux_sram4_gnt[1] | mux_sram5_gnt[1] | mux_sram6_gnt[1] | mux_sram7_gnt[1];
    assign x_core1_data_snoop = (x_core0_data_landed & (x_core0_data_word == x_core1_data_word_r)) | (x_core1_data_landed & (x_core1_data_word == x_core1_data_word_r)) | (x_core0_instruction_landed & (x_core0_instruction_word == x_core1_data_word_r)) | (x_core1_instruction_landed & (x_core1_instruction_word == x_core1_data_word_r)) | (x_dma0_mem_landed & (x_dma0_mem_word == x_core1_data_word_r)) | (x_sba0_mem_landed & (x_sba0_mem_word == x_core1_data_word_r)) | (x_mlacc0_mem_landed & (x_mlacc0_mem_word == x_core1_data_word_r));
    // the verdict handed to the mux of each exclusive slave, one entry per master
    assign mux_sram0_refuse[0] = x_core0_data_refuse;
    assign mux_sram0_refuse[1] = x_core1_data_refuse;
    assign mux_sram0_refuse[2] = 1'b0;
    assign mux_sram0_refuse[3] = 1'b0;
    assign mux_sram0_refuse[4] = 1'b0;
    assign mux_sram0_refuse[5] = 1'b0;
    assign mux_sram1_refuse[0] = x_core0_data_refuse;
    assign mux_sram1_refuse[1] = x_core1_data_refuse;
    assign mux_sram1_refuse[2] = 1'b0;
    assign mux_sram1_refuse[3] = 1'b0;
    assign mux_sram1_refuse[4] = 1'b0;
    assign mux_sram1_refuse[5] = 1'b0;
    assign mux_sram2_refuse[0] = x_core0_data_refuse;
    assign mux_sram2_refuse[1] = x_core1_data_refuse;
    assign mux_sram2_refuse[2] = 1'b0;
    assign mux_sram2_refuse[3] = 1'b0;
    assign mux_sram2_refuse[4] = 1'b0;
    assign mux_sram2_refuse[5] = 1'b0;
    assign mux_sram3_refuse[0] = x_core0_data_refuse;
    assign mux_sram3_refuse[1] = x_core1_data_refuse;
    assign mux_sram3_refuse[2] = 1'b0;
    assign mux_sram3_refuse[3] = 1'b0;
    assign mux_sram3_refuse[4] = 1'b0;
    assign mux_sram3_refuse[5] = 1'b0;
    assign mux_sram4_refuse[0] = x_core0_data_refuse;
    assign mux_sram4_refuse[1] = x_core1_data_refuse;
    assign mux_sram4_refuse[2] = 1'b0;
    assign mux_sram4_refuse[3] = 1'b0;
    assign mux_sram4_refuse[4] = 1'b0;
    assign mux_sram4_refuse[5] = 1'b0;
    assign mux_sram5_refuse[0] = x_core0_data_refuse;
    assign mux_sram5_refuse[1] = x_core1_data_refuse;
    assign mux_sram5_refuse[2] = 1'b0;
    assign mux_sram5_refuse[3] = 1'b0;
    assign mux_sram5_refuse[4] = 1'b0;
    assign mux_sram5_refuse[5] = 1'b0;
    assign mux_sram6_refuse[0] = x_core0_data_refuse;
    assign mux_sram6_refuse[1] = x_core1_data_refuse;
    assign mux_sram6_refuse[2] = 1'b0;
    assign mux_sram6_refuse[3] = 1'b0;
    assign mux_sram6_refuse[4] = 1'b0;
    assign mux_sram6_refuse[5] = 1'b0;
    assign mux_sram6_refuse[6] = 1'b0;
    assign mux_sram7_refuse[0] = x_core0_data_refuse;
    assign mux_sram7_refuse[1] = x_core1_data_refuse;
    assign mux_sram7_refuse[2] = 1'b0;
    assign mux_sram7_refuse[3] = 1'b0;
    assign mux_sram7_refuse[4] = 1'b0;
    assign mux_sram7_refuse[5] = 1'b0;
    assign mux_sram7_refuse[6] = 1'b0;

    // Exclusive monitor: the entry and the answer of each exclusive master
    // core0_data
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x_core0_data_valid_r <= 1'b0;
            x_core0_data_word_r <= 14'd0;
            x_core0_data_okay_r <= 1'b0;
        end else begin
            if (x_core0_data_snoop | (x_core0_data_xgnt & x_core0_data_refuse) | (x_core0_data_okay_r & m_core0_data_hresp) | fence_core0_data)
                x_core0_data_valid_r <= 1'b0;
            else if (x_core0_data_xgnt & dec_core0_data_hexcl[2] & ~dec_core0_data_hwrite[2]) begin
                x_core0_data_valid_r <= 1'b1;
                x_core0_data_word_r <= x_core0_data_word;
            end
            if (x_core0_data_xgnt)
                x_core0_data_okay_r <= dec_core0_data_hexcl[2] & ~x_core0_data_refuse;
            else if (m_core0_data_hready)
                x_core0_data_okay_r <= 1'b0;
        end
    end
    // core1_data
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x_core1_data_valid_r <= 1'b0;
            x_core1_data_word_r <= 14'd0;
            x_core1_data_okay_r <= 1'b0;
        end else begin
            if (x_core1_data_snoop | (x_core1_data_xgnt & x_core1_data_refuse) | (x_core1_data_okay_r & m_core1_data_hresp) | fence_core1_data)
                x_core1_data_valid_r <= 1'b0;
            else if (x_core1_data_xgnt & dec_core1_data_hexcl[2] & ~dec_core1_data_hwrite[2]) begin
                x_core1_data_valid_r <= 1'b1;
                x_core1_data_word_r <= x_core1_data_word;
            end
            if (x_core1_data_xgnt)
                x_core1_data_okay_r <= dec_core1_data_hexcl[2] & ~x_core1_data_refuse;
            else if (m_core1_data_hready)
                x_core1_data_okay_r <= 1'b0;
        end
    end

    // Exclusive monitor: hexokay with the data phase
    assign m_core0_data_hexokay = x_core0_data_okay_r & ~m_core0_data_hresp;
    assign m_core1_data_hexokay = x_core1_data_okay_r & ~m_core1_data_hresp;

    // hw-proj: GENERATE END

endmodule
