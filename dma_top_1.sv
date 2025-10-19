//`include "interconnect_constant.sv" //lyq
module dma_top # (
    // ---- 总线参数 ---- //
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32,
    parameter STRB_WIDTH = (DATA_WIDTH/8),
    parameter ID_WIDTH   = 8,  // AXI ID 宽度 (新增)
    // ---- DMA 功能参数 ---- //
    parameter LEN_WIDTH  = 32,
    parameter REG_IDX      = 'd64,
    parameter REG_IDX_BITS = $clog2(REG_IDX)
) (
    // ---- 时钟与复位 ---- //
    input  logic                          HCLK,
    input  logic                          HRESETn,

    //--- DMA 控制接口 ---//
    input  logic                          reg_ctrl,       // 0: CPU, 1: SRAMIF
    input  logic [2:0]                    dma_start_i,    // 外部触发信号
    input  logic                          testmode_enable,

    //--- 中断输出 ---//
    output logic                          INT_CH0_DMA,
    output logic                          INT_CH1_DMA,
    output logic                          INT_CH2_DMA,

    // ---- NPU 内部 SRAM 接口 ---- //
    // WeightIF
    output logic [DATA_WIDTH-1:0]         npu_weightif_data,
    output logic [ADDR_WIDTH-1:0]         npu_weightif_addr,
    // GP SRAM
    output logic [DATA_WIDTH-1:0]         npu_gp_sram_data,
    output logic [ADDR_WIDTH-1:0]         npu_gp_sram_addr,
    // DDMA SRAM
    output logic [DATA_WIDTH-1:0]         npu_ddma_sram_data_o,
    input  logic [DATA_WIDTH-1:0]         npu_ddma_sram_data_i,
    output logic [ADDR_WIDTH-1:0]         npu_ddma_sram_addr,
    input  logic [ADDR_WIDTH-1:0]         CH1_SRAM_AR,

    // ---- NPU 配置接口 (当 reg_ctrl = 1) ---- //
    input  logic [31:0]                   npu_addr,
    input  logic                          npu_wr,
    input  logic                          npu_rd,
    input  logic [DATA_WIDTH-1:0]         npu_wr_val,
    output logic                          npu_ack,
    output logic [DATA_WIDTH-1:0]         npu_rd_val,

    //--- AXI Slave 接口 (用于CPU配置) ---//
    input  logic [ID_WIDTH-1:0]           s_axi_awid,
    input  logic [ADDR_WIDTH-1:0]         s_axi_awaddr,
    input  logic [7:0]                    s_axi_awlen,
    input  logic [2:0]                    s_axi_awsize,
    input  logic [1:0]                    s_axi_awburst,
    input  logic                          s_axi_awlock,
    input  logic [3:0]                    s_axi_awcache,
    input  logic [2:0]                    s_axi_awprot,
    input  logic                          s_axi_awvalid,
    output logic                          s_axi_awready,
    input  logic [DATA_WIDTH-1:0]         s_axi_wdata,
    input  logic [STRB_WIDTH-1:0]         s_axi_wstrb,
    input  logic                          s_axi_wlast,
    input  logic                          s_axi_wvalid,
    output logic                          s_axi_wready,
    output logic [ID_WIDTH-1:0]           s_axi_bid,
    output logic [1:0]                    s_axi_bresp,
    output logic                          s_axi_bvalid,
    input  logic                          s_axi_bready,

    input  logic [ID_WIDTH-1:0]           s_axi_arid,
    input  logic [ADDR_WIDTH-1:0]         s_axi_araddr,
    input  logic [7:0]                    s_axi_arlen,
    input  logic [2:0]                    s_axi_arsize,
    input  logic [1:0]                    s_axi_arburst,
    input  logic                          s_axi_arlock,
    input  logic [3:0]                    s_axi_arcache,
    input  logic [2:0]                    s_axi_arprot,
    input  logic                          s_axi_arvalid,
    output logic                          s_axi_arready,
    output logic [ID_WIDTH-1:0]           s_axi_rid,
    output logic [DATA_WIDTH-1:0]         s_axi_rdata,
    output logic [1:0]                    s_axi_rresp,
    output logic                          s_axi_rlast,
    output logic                          s_axi_rvalid,
    input  logic                          s_axi_rready,

    /*
     * AXI Master 0 接口 (Weight DMA 专用)
     */
    output logic [ID_WIDTH-1:0]           m0_axi_awid,
    output logic [ADDR_WIDTH-1:0]         m0_axi_awaddr,
    output logic [7:0]                    m0_axi_awlen,
    output logic [2:0]                    m0_axi_awsize,
    output logic [1:0]                    m0_axi_awburst,
    output logic                          m0_axi_awlock,
    output logic [3:0]                    m0_axi_awcache,
    output logic [2:0]                    m0_axi_awprot,
    output logic                          m0_axi_awvalid,
    input  logic                          m0_axi_awready,
    output logic [DATA_WIDTH-1:0]         m0_axi_wdata,
    output logic [STRB_WIDTH-1:0]         m0_axi_wstrb,
    output logic                          m0_axi_wlast,
    output logic                          m0_axi_wvalid,
    input  logic                          m0_axi_wready,
    input  logic [ID_WIDTH-1:0]           m0_axi_bid,
    input  logic [1:0]                    m0_axi_bresp,
    input  logic                          m0_axi_bvalid,
    output logic                          m0_axi_bready,

    output logic [ID_WIDTH-1:0]           m0_axi_arid,
    output logic [ADDR_WIDTH-1:0]         m0_axi_araddr,
    output logic [7:0]                    m0_axi_arlen,
    output logic [2:0]                    m0_axi_arsize,
    output logic [1:0]                    m0_axi_arburst,
    output logic                          m0_axi_arlock,
    output logic [3:0]                    m0_axi_arcache,
    output logic [2:0]                    m0_axi_arprot,
    output logic                          m0_axi_arvalid,
    input  logic                          m0_axi_arready,
    input  logic [ID_WIDTH-1:0]           m0_axi_rid,
    input  logic [DATA_WIDTH-1:0]         m0_axi_rdata,
    input  logic [1:0]                    m0_axi_rresp,
    input  logic                          m0_axi_rlast,
    input  logic                          m0_axi_rvalid,
    output logic                          m0_axi_rready,

    /*
     * AXI Master 1 接口 (Data/GP DMA 共享)
     */
    output logic [ID_WIDTH-1:0]           m1_axi_awid,
    output logic [ADDR_WIDTH-1:0]         m1_axi_awaddr,
    output logic [7:0]                    m1_axi_awlen,
    output logic [2:0]                    m1_axi_awsize,
    output logic [1:0]                    m1_axi_awburst,
    output logic                          m1_axi_awlock,
    output logic [3:0]                    m1_axi_awcache,
    output logic [2:0]                    m1_axi_awprot,
    output logic                          m1_axi_awvalid,
    input  logic                          m1_axi_awready,
    output logic [DATA_WIDTH-1:0]         m1_axi_wdata,
    output logic [STRB_WIDTH-1:0]         m1_axi_wstrb,
    output logic                          m1_axi_wlast,
    output logic                          m1_axi_wvalid,
    input  logic                          m1_axi_wready,
    input  logic [ID_WIDTH-1:0]           m1_axi_bid,
    input  logic [1:0]                    m1_axi_bresp,
    input  logic                          m1_axi_bvalid,
    output logic                          m1_axi_bready,

    output logic [ID_WIDTH-1:0]           m1_axi_arid,
    output logic [ADDR_WIDTH-1:0]         m1_axi_araddr,
    output logic [7:0]                    m1_axi_arlen,
    output logic [2:0]                    m1_axi_arsize,
    output logic [1:0]                    m1_axi_arburst,
    output logic                          m1_axi_arlock,
    output logic [3:0]                    m1_axi_arcache,
    output logic [2:0]                    m1_axi_arprot,
    output logic                          m1_axi_arvalid,
    input  logic                          m1_axi_arready,
    input  logic [ID_WIDTH-1:0]           m1_axi_rid,
    input  logic [DATA_WIDTH-1:0]         m1_axi_rdata,
    input  logic [1:0]                    m1_axi_rresp,
    input  logic                          m1_axi_rlast,
    input  logic                          m1_axi_rvalid,
    output logic                          m1_axi_rready
);

    // ---- 内部信号定义 ---- //

    // 来自寄存器模块的配置信号
    logic                      DMAC_EN;
    logic [15:0]               CH0_SAR_L, CH0_SAR_H, CH0_DAR_L, CH0_DAR_H, CH0_LEN_L, CH0_LEN_H;
    logic [15:0]               CH1_DRAM_AR_L, CH1_DRAM_AR_H, CH1_DRAM_OFFSET_L, CH1_DRAM_OFFSET_H;
    logic [8:0]                offset_x;
    logic [3:0]                offset_y;
    logic [15:0]               CH1_CH_PITCHNUM_L, CH1_CH_PITCHNUM_H, CH1_CH_PITCHLEN_L, CH1_CH_PITCHLEN_H;
    logic [15:0]               CH1_ROW_LEN_L, CH1_ROW_LEN_H, CH1_ROW_PITCHNUM_L, CH1_ROW_PITCHNUM_H;
    logic [15:0]               CH1_ROW_PITCHLEN_L, CH1_ROW_PITCHLEN_H, CH1_CH_GROUP_SIZE_L, CH1_CH_GROUP_SIZE_H;
    logic                      BANK_ID;
    logic                      DIRECTION;
    logic [1:0]                PREPROCESSTYPE, ENTRY_FORMAT, ROUND_MODE;
    logic [15:0]               CH2_SAR_L, CH2_SAR_H, CH2_DAR_L, CH2_DAR_H, CH2_LEN_L, CH2_LEN_H;
    logic [1:0]                DATAWIDTH;
    logic                      DCH_PULSE;

    // FSM -> master 接口信号
    // wdma (channel 0)
    logic [ADDR_WIDTH-1:0]     w_dram_addr;
    logic [DATA_WIDTH-1:0]     w_dram_data;
    logic                      w_valid;
    logic                      w_ready;
    logic [LEN_WIDTH-1:0]      w_len;
    logic                      w_master_enable;
    logic                      w_m_axi_fsm_status_valid;

    // gp_dma (channel 2)
    logic [ADDR_WIDTH-1:0]     gp_dram_addr;
    logic [DATA_WIDTH-1:0]     gp_dram_data;
    logic                      gp_valid;
    logic                      gp_ready;
    logic [LEN_WIDTH-1:0]      gp_len;
    logic                      gp_master_enable;
    logic                      gp_m_axi_fsm_status_valid;

    // ddma (channel 1)
    logic [ADDR_WIDTH-1:0]     d_dram_addr;
    logic [DATA_WIDTH-1:0]     d_dram_data_didma; // data in dma
    logic [DATA_WIDTH-1:0]     d_dram_data_dodma; // data out dma
    logic                      d_valid;
    logic                      d_ready;
    logic [LEN_WIDTH-1:0]      d_len;
    logic                      d_master_enable;
    logic                      d_m_axi_fsm_status_valid;

    // MUX -> master 1 接口信号
    logic [ADDR_WIDTH-1:0]     muxed_dram_addr;
    logic [DATA_WIDTH-1:0]     muxed_dram_data_i; // data in dma
    logic [DATA_WIDTH-1:0]     muxed_dram_data_o; // data out dma
    logic                      muxed_valid;
    logic                      muxed_ready;
    logic [LEN_WIDTH-1:0]      muxed_len;
    logic                      muxed_master_enable;
    logic                      muxed_m_axi_fsm_status_valid;

    logic                      data_last                  ;
    logic                      ddma_done                  ;  

    // ---- 模块实例化 ---- //

    dma_register u_dma_register (
        .HCLK                 (HCLK),
        .HRESETn              (HRESETn),
        .base_reg_addr        (32'h60000000), // 建议参数化
        .testmode_enable      (testmode_enable),
        .reg_ctrl             (reg_ctrl),

        // Sramif 接口
        .npu_addr             (npu_addr),
        .npu_wr               (npu_wr),
        .npu_rd               (npu_rd),
        .npu_wr_val           (npu_wr_val),
        .npu_ack              (npu_ack),
        .npu_rd_val           (npu_rd_val),

        // AXI Slave 接口
        .s_axi_awid           (s_axi_awid),
        .s_axi_awaddr         (s_axi_awaddr),
        .s_axi_awlen          (s_axi_awlen),
        .s_axi_awsize         (s_axi_awsize),
        .s_axi_awburst        (s_axi_awburst),
        .s_axi_awlock         (s_axi_awlock),
        .s_axi_awcache        (s_axi_awcache),
        .s_axi_awprot         (s_axi_awprot),
        .s_axi_awvalid        (s_axi_awvalid),
        .s_axi_awready        (s_axi_awready),
        .s_axi_wdata          (s_axi_wdata),
        .s_axi_wstrb          (s_axi_wstrb),
        .s_axi_wlast          (s_axi_wlast),
        .s_axi_wvalid         (s_axi_wvalid),
        .s_axi_wready         (s_axi_wready),
        .s_axi_bid            (s_axi_bid),
        .s_axi_bresp          (s_axi_bresp),
        .s_axi_bvalid         (s_axi_bvalid),
        .s_axi_bready         (s_axi_bready),
        .s_axi_arid           (s_axi_arid),
        .s_axi_araddr         (s_axi_araddr),
        .s_axi_arlen          (s_axi_arlen),
        .s_axi_arsize         (s_axi_arsize),
        .s_axi_arburst        (s_axi_arburst),
        .s_axi_arlock         (s_axi_arlock),
        .s_axi_arcache        (s_axi_arcache),
        .s_axi_arprot         (s_axi_arprot),
        .s_axi_arvalid        (s_axi_arvalid),
        .s_axi_arready        (s_axi_arready),
        .s_axi_rid            (s_axi_rid),
        .s_axi_rdata          (s_axi_rdata),
        .s_axi_rresp          (s_axi_rresp),
        .s_axi_rlast          (s_axi_rlast),
        .s_axi_rvalid         (s_axi_rvalid),
        .s_axi_rready         (s_axi_rready),

        // 寄存器输出
        .DMAC_EN              (DMAC_EN),
        .CH0_SAR_L            (CH0_SAR_L),
        .CH0_SAR_H            (CH0_SAR_H),
        .CH0_DAR_L            (CH0_DAR_L),
        .CH0_DAR_H            (CH0_DAR_H),
        .CH0_LEN_L            (CH0_LEN_L),
        .CH0_LEN_H            (CH0_LEN_H),
        .CH1_DRAM_AR_L        (CH1_DRAM_AR_L),
        .CH1_DRAM_AR_H        (CH1_DRAM_AR_H),
        .CH1_DRAM_OFFSET_L    (CH1_DRAM_OFFSET_L),
        .CH1_DRAM_OFFSET_H    (CH1_DRAM_OFFSET_H),
        .offset_x             (offset_x),
        .offset_y             (offset_y),
        .CH1_CH_PITCHNUM_L    (CH1_CH_PITCHNUM_L),
        .CH1_CH_PITCHNUM_H    (CH1_CH_PITCHNUM_H),
        .CH1_CH_PITCHLEN_L    (CH1_CH_PITCHLEN_L),
        .CH1_CH_PITCHLEN_H    (CH1_CH_PITCHLEN_H),
        .CH1_ROW_LEN_L        (CH1_ROW_LEN_L),
        .CH1_ROW_LEN_H        (CH1_ROW_LEN_H),
        .CH1_ROW_PITCHNUM_L   (CH1_ROW_PITCHNUM_L),
        .CH1_ROW_PITCHNUM_H   (CH1_ROW_PITCHNUM_H),
        .CH1_ROW_PITCHLEN_L   (CH1_ROW_PITCHLEN_L),
        .CH1_ROW_PITCHLEN_H   (CH1_ROW_PITCHLEN_H),
        .CH1_CH_GROUP_SIZE_L  (CH1_CH_GROUP_SIZE_L),
        .CH1_CH_GROUP_SIZE_H  (CH1_CH_GROUP_SIZE_H),
        .BANK_ID              (BANK_ID),
        .DIRECTION            (DIRECTION),
        .PREPROCESSTYPE       (PREPROCESSTYPE),
        .ENTRY_FORMAT         (ENTRY_FORMAT),
        .ROUND_MODE           (ROUND_MODE),
        .CH2_SAR_L            (CH2_SAR_L),
        .CH2_SAR_H            (CH2_SAR_H),
        .CH2_DAR_L            (CH2_DAR_L),
        .CH2_DAR_H            (CH2_DAR_H),
        .CH2_LEN_L            (CH2_LEN_L),
        .CH2_LEN_H            (CH2_LEN_H),
        .DATAWIDTH            (DATAWIDTH),
        .DCH_PULSE            (DCH_PULSE)
    );

    gp_fsm u_gpdma_fsm (
        .HCLK                      (HCLK),
        .HRESETn                   (HRESETn),
        .INT_CH2_DMA               (INT_CH2_DMA),
        .DMAC_EN                   (DMAC_EN),
        .dma_start_i               (dma_start_i),
        .DIRECTION                 (DIRECTION), // TODO: Consider channel-specific direction
        .CH2_SAR_L                 (CH2_SAR_L),
        .CH2_SAR_H                 (CH2_SAR_H),
        .CH2_DAR_L                 (CH2_DAR_L),
        .CH2_DAR_H                 (CH2_DAR_H),
        .CH2_LEN_L                 (CH2_LEN_L),
        .CH2_LEN_H                 (CH2_LEN_H),
        .DATAWIDTH                 (DATAWIDTH),
        .DCH_PULSE                 (DCH_PULSE),
        .sram_addr                 (npu_gp_sram_addr),
        .sram_data_o               (npu_gp_sram_data),
        .dram_addr                 (gp_dram_addr),
        .dram_data_i               (gp_dram_data),
        .valid                     (gp_valid),
        .ready                     (gp_ready),
        .len                       (gp_len),
        .master_enable             (gp_master_enable),
        .m_axi_fsm_status_valid    (gp_m_axi_fsm_status_valid)
    );
    
    ddma_fsm #(
	    .ADDR_WIDTH               ( ADDR_WIDTH               ),
        .DATA_WIDTH               ( DATA_WIDTH               )
    ) u_ddma_fsm (
        .HCLK                      (HCLK),
        .HRESETn                   (HRESETn),
        .INT_CH1_DMA               (INT_CH1_DMA),
        .dma_start_i               (dma_start_i),
        .DMAC_EN                   (DMAC_EN),
        .CH1_DRAM_AR_L             (CH1_DRAM_AR_L),
        .CH1_DRAM_AR_H             (CH1_DRAM_AR_H),
        .CH1_DRAM_OFFSET_L         (CH1_DRAM_OFFSET_L),
        .CH1_DRAM_OFFSET_H         (CH1_DRAM_OFFSET_H),
        .offset_x                  (offset_x),
        .offset_y                  (offset_y),
        .CH1_CH_PITCHNUM_L         (CH1_CH_PITCHNUM_L),
        .CH1_CH_PITCHNUM_H         (CH1_CH_PITCHNUM_H),
        .CH1_CH_PITCHLEN_L         (CH1_CH_PITCHLEN_L),
        .CH1_CH_PITCHLEN_H         (CH1_CH_PITCHLEN_H),
        .CH1_ROW_LEN_L             (CH1_ROW_LEN_L),
        .CH1_ROW_LEN_H             (CH1_ROW_LEN_H),
        .CH1_ROW_PITCHNUM_L        (CH1_ROW_PITCHNUM_L),
        .CH1_ROW_PITCHNUM_H        (CH1_ROW_PITCHNUM_H),
        .CH1_ROW_PITCHLEN_L        (CH1_ROW_PITCHLEN_L),
        .CH1_ROW_PITCHLEN_H        (CH1_ROW_PITCHLEN_H),
        .CH1_CH_GROUP_SIZE_L       (CH1_CH_GROUP_SIZE_L),
        .CH1_CH_GROUP_SIZE_H       (CH1_CH_GROUP_SIZE_H),
        .BANK_ID                   (BANK_ID),
        .DIRECTION                 (DIRECTION), // TODO: Consider channel-specific direction
        .PREPROCESSTYPE            (PREPROCESSTYPE),
        .ENTRY_FORMAT              (ENTRY_FORMAT),
        .ROUND_MODE                (ROUND_MODE),
        .DCH_PULSE                 (DCH_PULSE),
        .CH1_SRAM_AR               (CH1_SRAM_AR),
        .sram_addr                 (npu_ddma_sram_addr),
        .sram_data_o               (npu_ddma_sram_data_o),
        .sram_data_i               (npu_ddma_sram_data_i),
        .dram_addr                 (d_dram_addr),
        .dram_data_i               (d_dram_data_didma),
        .dram_data_o               (d_dram_data_dodma),
        .valid                     (d_valid),
        .ready                     (d_ready),
        .len                       (d_len),
        .master_enable             (d_master_enable),
        .m_axi_fsm_status_valid    (d_m_axi_fsm_status_valid),
        .data_last                 (data_last),
        .ddma_done                 (ddma_done)
    );
    
    mux_master u_mux_master #(
	    .ADDR_WIDTH               ( ADDR_WIDTH               )
        .DATA_WIDTH               ( DATA_WIDTH               )
    ) u_mux_master (
        
        // GP DMA inputs
        .gp_dram_addr               (gp_dram_addr),
        .gp_dram_data_o             (gp_dram_data),
        .gp_valid                   (gp_valid),
        .gp_ready                   (gp_ready),
        .gp_len                     (gp_len),
        .gp_master_enable           (gp_master_enable),
        .gp_m_axi_fsm_status_valid  (gp_m_axi_fsm_status_valid),
        
        // DDMA inputs
        .d_dram_addr                (d_dram_addr),
        .d_dram_data_i              (d_dram_data_dodma),
        .d_dram_data_o              (d_dram_data_didma),
        .d_valid                    (d_valid),
        .d_ready                    (d_ready),
        .d_len                      (d_len),
        .d_master_enable            (d_master_enable),
        .d_m_axi_fsm_status_valid   (d_m_axi_fsm_status_valid),
        
        // Muxed outputs to Master 1
        .dram_addr                  (muxed_dram_addr),
        .dram_data_i                (muxed_dram_data_i),
        .dram_data_o                (muxed_dram_data_o),
        .valid                      (muxed_valid),
        .ready                      (muxed_ready),
        .len                        (muxed_len),
        .master_enable              (muxed_master_enable),
        .m_axi_fsm_status_valid     (muxed_m_axi_fsm_status_valid)
    );

     // Master 1: Handles data/gp DMA, connected to the MUX output
    dma_axi_master_1 u_dma_axi_master (
        .HCLK                       (HCLK),
        .HRESETn                    (HRESETn),
        .DIRECTION                  (DIRECTION),
        .s_axi_fsm_read_addr        (muxed_dram_addr),
        .s_axi_fsm_write_addr       (muxed_dram_addr),
        .s_axi_fsm_read_data        (muxed_dram_data_i),
        .s_axi_fsm_write_data       (muxed_dram_data_o),
        .s_axi_fsm_len              (muxed_len),
        .s_fsm_valid                (muxed_valid),
        .s_axi_fsm_ready            (muxed_ready),
        .m_axi_fsm_status_valid     (muxed_m_axi_fsm_status_valid),
        .master_enable              (muxed_master_enable),
        // AXI Master 1 bus
        .m_axi_awid                 (m1_axi_awid),
        .m_axi_awaddr               (m1_axi_awaddr),
        .m_axi_awlen                (m1_axi_awlen),
        .m_axi_awsize               (m1_axi_awsize),
        .m_axi_awburst              (m1_axi_awburst),
        .m_axi_awlock               (m1_axi_awlock),
        .m_axi_awcache              (m1_axi_awcache),
        .m_axi_awprot               (m1_axi_awprot),
        .m_axi_awvalid              (m1_axi_awvalid),
        .m_axi_awready              (m1_axi_awready),
        .m_axi_wdata                (m1_axi_wdata),
        .m_axi_wstrb                (m1_axi_wstrb),
        .m_axi_wlast                (m1_axi_wlast),
        .m_axi_wvalid               (m1_axi_wvalid),
        .m_axi_wready               (m1_axi_wready),
        .m_axi_bid                  (m1_axi_bid),
        .m_axi_bresp                (m1_axi_bresp),
        .m_axi_bvalid               (m1_axi_bvalid),
        .m_axi_bready               (m1_axi_bready),
        .m_axi_arid                 (m1_axi_arid),
        .m_axi_araddr               (m1_axi_araddr),
        .m_axi_arlen                (m1_axi_arlen),
        .m_axi_arsize               (m1_axi_arsize),
        .m_axi_arburst              (m1_axi_arburst),
        .m_axi_arlock               (m1_axi_arlock),
        .m_axi_arcache              (m1_axi_arcache),
        .m_axi_arprot               (m1_axi_arprot),
        .m_axi_arvalid              (m1_axi_arvalid),
        .m_axi_arready              (m1_axi_arready),
        .m_axi_rid                  (m1_axi_rid),
        .m_axi_rdata                (m1_axi_rdata),
        .m_axi_rresp                (m1_axi_rresp),
        .m_axi_rlast                (m1_axi_rlast),
        .m_axi_rvalid               (m1_axi_rvalid),
        .m_axi_rready               (m1_axi_rready),  
        .data_last                  (data_last),
        .ddma_done                  (ddma_done)
    );
        
    wdma_fsm u_wdma_fsm (
        .HCLK                      (HCLK),
        .HRESETn                   (HRESETn),
        .INT_CH0_DMA               (INT_CH0_DMA),
        .DMAC_EN                   (DMAC_EN),
        .dma_start_i               (dma_start_i),
        .CH0_SAR_L                 (CH0_SAR_L),
        .CH0_SAR_H                 (CH0_SAR_H),
        .CH0_DAR_L                 (CH0_DAR_L),
        .CH0_DAR_H                 (CH0_DAR_H),
        .CH0_LEN_L                 (CH0_LEN_L),
        .CH0_LEN_H                 (CH0_LEN_H),
        .sram_addr                 (npu_weightif_addr),
        .sram_data                 (npu_weightif_data),
        .dram_addr                 (w_dram_addr),
        .dram_data                 (w_dram_data),
        .valid                     (w_valid),
        .ready                     (w_ready),
        .len                       (w_len),
        .master_enable             (w_master_enable),
        .m_axi_fsm_status_valid    (w_m_axi_fsm_status_valid)
    );
    
    // Master 0: Handles weight DMA, directly connected to wdma_fsm
    dma_weight_axi_master u_dma_weight_axi_master (
        .HCLK                       (HCLK),
        .HRESETn                    (HRESETn),
        .s_axi_fsm_read_addr        (w_dram_addr),
        .s_axi_fsm_read_data        (w_dram_data), // Master provides read data to FSM
        .s_axi_fsm_len              (w_len),
        .s_axi_fsm_valid            (w_valid),
        .s_axi_fsm_ready            (w_ready),
        .m_fsm_status_valid         (w_m_axi_fsm_status_valid),
        .master_enable              (w_master_enable),
        // AXI Master 0 bus
        .m_axi_awid                 (m0_axi_awid),
        .m_axi_awaddr               (m0_axi_awaddr),
        .m_axi_awlen                (m0_axi_awlen),
        .m_axi_awsize               (m0_axi_awsize),
        .m_axi_awburst              (m0_axi_awburst),
        .m_axi_awlock               (m0_axi_awlock),
        .m_axi_awcache              (m0_axi_awcache),
        .m_axi_awprot               (m0_axi_awprot),
        .m_axi_awvalid              (m0_axi_awvalid),
        .m_axi_awready              (m0_axi_awready),
        .m_axi_wdata                (m0_axi_wdata),
        .m_axi_wstrb                (m0_axi_wstrb),
        .m_axi_wlast                (m0_axi_wlast),
        .m_axi_wvalid               (m0_axi_wvalid),
        .m_axi_wready               (m0_axi_wready),
        .m_axi_bid                  (m0_axi_bid),
        .m_axi_bresp                (m0_axi_bresp),
        .m_axi_bvalid               (m0_axi_bvalid),
        .m_axi_bready               (m0_axi_bready),
        .m_axi_arid                 (m0_axi_arid),
        .m_axi_araddr               (m0_axi_araddr),
        .m_axi_arlen                (m0_axi_arlen),
        .m_axi_arsize               (m0_axi_arsize),
        .m_axi_arburst              (m0_axi_arburst),
        .m_axi_arlock               (m0_axi_arlock),
        .m_axi_arcache              (m0_axi_arcache),
        .m_axi_arprot               (m0_axi_arprot),
        .m_axi_arvalid              (m0_axi_arvalid),
        .m_axi_arready              (m0_axi_arready),
        .m_axi_rid                  (m0_axi_rid),
        .m_axi_rdata                (m0_axi_rdata),
        .m_axi_rresp                (m0_axi_rresp),
        .m_axi_rlast                (m0_axi_rlast),
        .m_axi_rvalid               (m0_axi_rvalid),
        .m_axi_rready               (m0_axi_rready)
    );

endmodule