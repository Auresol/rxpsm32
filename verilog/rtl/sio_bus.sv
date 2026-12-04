// hw-proj: GENERATE HEADER BEGIN
module sio_bus (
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

    // master core1.data (hazard3_cpu_2port)
    input  wire [31:0] m_core1_data_haddr,
    input  wire m_core1_data_hwrite,
    input  wire [1:0] m_core1_data_htrans,
    input  wire [2:0] m_core1_data_hsize,
    input  wire [31:0] m_core1_data_hwdata,
    output wire [31:0] m_core1_data_hrdata,
    output wire m_core1_data_hready,
    output wire m_core1_data_hresp,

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

    // master reset fence (adr/master-reset-fence/), one pair per decoder of a fenced master port
    input  wire fence_core0_data,
    output wire fence_ack_core0_data,
    input  wire fence_core1_data,
    output wire fence_ack_core1_data
);
// hw-proj: GENERATE HEADER END

    // hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    wire [0:0][31:0] dec_core0_data_haddr;   // decoder of core0.data: slave side, one entry per reachable slave
    wire [0:0]       dec_core0_data_hwrite;
    wire [0:0][1:0]  dec_core0_data_htrans;
    wire [0:0][2:0]  dec_core0_data_hsize;
    wire [0:0][31:0] dec_core0_data_hwdata;
    wire [0:0][31:0] dec_core0_data_hrdata;
    wire [0:0]       dec_core0_data_hready;
    wire [0:0]       dec_core0_data_hresp;
    wire [0:0]       dec_core0_data_gnt;
    wire [0:0][31:0] dec_core1_data_haddr;   // decoder of core1.data: slave side, one entry per reachable slave
    wire [0:0]       dec_core1_data_hwrite;
    wire [0:0][1:0]  dec_core1_data_htrans;
    wire [0:0][2:0]  dec_core1_data_hsize;
    wire [0:0][31:0] dec_core1_data_hwdata;
    wire [0:0][31:0] dec_core1_data_hrdata;
    wire [0:0]       dec_core1_data_hready;
    wire [0:0]       dec_core1_data_hresp;
    wire [0:0]       dec_core1_data_gnt;
    wire [0:0][31:0] mux_sio0_c0_haddr;      // mux of sio0.c0: master side, one entry per master, priority order
    wire [0:0]       mux_sio0_c0_hwrite;
    wire [0:0][1:0]  mux_sio0_c0_htrans;
    wire [0:0][2:0]  mux_sio0_c0_hsize;
    wire [0:0][31:0] mux_sio0_c0_hwdata;
    wire [0:0][31:0] mux_sio0_c0_hrdata;
    wire [0:0]       mux_sio0_c0_hready;
    wire [0:0]       mux_sio0_c0_hresp;
    wire [0:0]       mux_sio0_c0_gnt;
    wire [0:0][31:0] mux_sio0_c1_haddr;      // mux of sio0.c1: master side, one entry per master, priority order
    wire [0:0]       mux_sio0_c1_hwrite;
    wire [0:0][1:0]  mux_sio0_c1_htrans;
    wire [0:0][2:0]  mux_sio0_c1_hsize;
    wire [0:0][31:0] mux_sio0_c1_hwdata;
    wire [0:0][31:0] mux_sio0_c1_hrdata;
    wire [0:0]       mux_sio0_c1_hready;
    wire [0:0]       mux_sio0_c1_hresp;
    wire [0:0]       mux_sio0_c1_gnt;

    // Module instances
    // Decoders: one per master port
    sio_bus_core0_data_decoder u_dec_core0_data (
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
        .s_haddr(dec_core0_data_haddr),
        .s_hwrite(dec_core0_data_hwrite),
        .s_htrans(dec_core0_data_htrans),
        .s_hsize(dec_core0_data_hsize),
        .s_hwdata(dec_core0_data_hwdata),
        .s_hrdata(dec_core0_data_hrdata),
        .s_hready(dec_core0_data_hready),
        .s_hresp(dec_core0_data_hresp),
        .s_gnt(dec_core0_data_gnt),
        .fence(fence_core0_data),
        .fence_ack(fence_ack_core0_data)
    );
    sio_bus_core1_data_decoder u_dec_core1_data (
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
        .s_haddr(dec_core1_data_haddr),
        .s_hwrite(dec_core1_data_hwrite),
        .s_htrans(dec_core1_data_htrans),
        .s_hsize(dec_core1_data_hsize),
        .s_hwdata(dec_core1_data_hwdata),
        .s_hrdata(dec_core1_data_hrdata),
        .s_hready(dec_core1_data_hready),
        .s_hresp(dec_core1_data_hresp),
        .s_gnt(dec_core1_data_gnt),
        .fence(fence_core1_data),
        .fence_ack(fence_ack_core1_data)
    );

    // Muxes: one per reachable slave
    sio_bus_sio0_c0_mux u_mux_sio0_c0 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_sio0_c0_haddr),
        .m_hwrite(mux_sio0_c0_hwrite),
        .m_htrans(mux_sio0_c0_htrans),
        .m_hsize(mux_sio0_c0_hsize),
        .m_hwdata(mux_sio0_c0_hwdata),
        .m_hrdata(mux_sio0_c0_hrdata),
        .m_hready(mux_sio0_c0_hready),
        .m_hresp(mux_sio0_c0_hresp),
        .m_gnt(mux_sio0_c0_gnt),
        .s_haddr(s_sio0_c0_haddr),
        .s_hwrite(s_sio0_c0_hwrite),
        .s_htrans(s_sio0_c0_htrans),
        .s_hsize(s_sio0_c0_hsize),
        .s_hwdata(s_sio0_c0_hwdata),
        .s_hrdata(s_sio0_c0_hrdata),
        .s_hready(s_sio0_c0_hready),
        .s_hresp(s_sio0_c0_hresp)
    );
    sio_bus_sio0_c1_mux u_mux_sio0_c1 (
        .clk(clk),
        .rst_n(rst_n),
        .m_haddr(mux_sio0_c1_haddr),
        .m_hwrite(mux_sio0_c1_hwrite),
        .m_htrans(mux_sio0_c1_htrans),
        .m_hsize(mux_sio0_c1_hsize),
        .m_hwdata(mux_sio0_c1_hwdata),
        .m_hrdata(mux_sio0_c1_hrdata),
        .m_hready(mux_sio0_c1_hready),
        .m_hresp(mux_sio0_c1_hresp),
        .m_gnt(mux_sio0_c1_gnt),
        .s_haddr(s_sio0_c1_haddr),
        .s_hwrite(s_sio0_c1_hwrite),
        .s_htrans(s_sio0_c1_htrans),
        .s_hsize(s_sio0_c1_hsize),
        .s_hwdata(s_sio0_c1_hwdata),
        .s_hrdata(s_sio0_c1_hrdata),
        .s_hready(s_sio0_c1_hready),
        .s_hresp(s_sio0_c1_hresp)
    );

    // Links: decoder slave index to mux master index
    // core0.data -> sio0.c0   (decoder slave 0, mux master 0)
    assign mux_sio0_c0_haddr[0]  = dec_core0_data_haddr[0];
    assign mux_sio0_c0_hwrite[0] = dec_core0_data_hwrite[0];
    assign mux_sio0_c0_htrans[0] = dec_core0_data_htrans[0];
    assign mux_sio0_c0_hsize[0]  = dec_core0_data_hsize[0];
    assign mux_sio0_c0_hwdata[0] = dec_core0_data_hwdata[0];
    assign dec_core0_data_hrdata[0] = mux_sio0_c0_hrdata[0];
    assign dec_core0_data_hready[0] = mux_sio0_c0_hready[0];
    assign dec_core0_data_hresp[0]  = mux_sio0_c0_hresp[0];
    assign dec_core0_data_gnt[0]    = mux_sio0_c0_gnt[0];

    // core1.data -> sio0.c1   (decoder slave 0, mux master 0)
    assign mux_sio0_c1_haddr[0]  = dec_core1_data_haddr[0];
    assign mux_sio0_c1_hwrite[0] = dec_core1_data_hwrite[0];
    assign mux_sio0_c1_htrans[0] = dec_core1_data_htrans[0];
    assign mux_sio0_c1_hsize[0]  = dec_core1_data_hsize[0];
    assign mux_sio0_c1_hwdata[0] = dec_core1_data_hwdata[0];
    assign dec_core1_data_hrdata[0] = mux_sio0_c1_hrdata[0];
    assign dec_core1_data_hready[0] = mux_sio0_c1_hready[0];
    assign dec_core1_data_hresp[0]  = mux_sio0_c1_hresp[0];
    assign dec_core1_data_gnt[0]    = mux_sio0_c1_gnt[0];

    // hw-proj: GENERATE END

endmodule
