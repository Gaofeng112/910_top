module npu_top#(
    // ---- Parameter ---- //

    //DMA----------------
    parameter DMA_DATA_WIDTH = 32,
    parameter DMA_ADDR_WIDTH = 32,
    parameter DMA_STRB_WIDTH = (DATA_WIDTH/8),
    parameter DMA_ID_WIDTH   = 8,  // AXI ID 宽度 (新增)
    // ---- DMA 功能参数 ---- //
    parameter DMA_LEN_WIDTH  = 32,
    parameter DMA_REG_IDX      = 'd64,
    parameter DMA_REG_IDX_BITS = $clog2(REG_IDX)
)(
     // Clock and reset  
    input                                                       clk_axi                 ,
    input                                                       clk                     ,
    input                                                       rst_n                   ,
                                
    // System Interface                                         
    input                                                       en                      ,
    input                                                       go                      ,
    input  [31:0]                                               base_reg_addr           , // Assume to be a constant
    input  [31:0]                                               sys_addr                ,
    input                                                       sys_wr                  ,
    input  [REG_VAL-1:0]                                        sys_wr_val              ,
    input                                                       sys_rd                  ,
    output logic                                                sys_ack                 ,
    output logic [REG_VAL-1:0]                                  sys_rd_val              ,
    output logic [INT_NUM-1:0]                                  interrupt               ,
    output logic [CMD_LEN-1:0]                                  cmd_out                 ,

    
    //--- AXI Slave 接口 (用于CPU配置) ---//
    input  logic [DMA_ID_WIDTH-1:0]           s_axi_awid,
    input  logic [DMA_ADDR_WIDTH-1:0]         s_axi_awaddr,
    input  logic [7:0]                    s_axi_awlen,
    input  logic [2:0]                    s_axi_awsize,
    input  logic [1:0]                    s_axi_awburst,
    input  logic                          s_axi_awlock,
    input  logic [3:0]                    s_axi_awcache,
    input  logic [2:0]                    s_axi_awprot,
    input  logic                          s_axi_awvalid,
    output logic                          s_axi_awready,
    input  logic [DMA_DATA_WIDTH-1:0]         s_axi_wdata,
    input  logic [DMA_STRB_WIDTH-1:0]         s_axi_wstrb,
    input  logic                          s_axi_wlast,
    input  logic                          s_axi_wvalid,
    output logic                          s_axi_wready,
    output logic [DMA_ID_WIDTH-1:0]           s_axi_bid,
    output logic [1:0]                    s_axi_bresp,
    output logic                          s_axi_bvalid,
    input  logic                          s_axi_bready,

    input  logic [DMA_ID_WIDTH-1:0]           s_axi_arid,
    input  logic [DMA_ADDR_WIDTH-1:0]         s_axi_araddr,
    input  logic [7:0]                    s_axi_arlen,
    input  logic [2:0]                    s_axi_arsize,
    input  logic [1:0]                    s_axi_arburst,
    input  logic                          s_axi_arlock,
    input  logic [3:0]                    s_axi_arcache,
    input  logic [2:0]                    s_axi_arprot,
    input  logic                          s_axi_arvalid,
    output logic                          s_axi_arready,
    output logic [DMA_ID_WIDTH-1:0]           s_axi_rid,
    output logic [DMA_DATA_WIDTH-1:0]         s_axi_rdata,
    output logic [1:0]                    s_axi_rresp,
    output logic                          s_axi_rlast,
    output logic                          s_axi_rvalid,
    input  logic                          s_axi_rready,

    /*
     * AXI Master 0 接口 (Weight DMA 专用)
     */
    output logic [DMA_ID_WIDTH-1:0]           m0_axi_awid,
    output logic [DMA_ADDR_WIDTH-1:0]         m0_axi_awaddr,
    output logic [7:0]                    m0_axi_awlen,
    output logic [2:0]                    m0_axi_awsize,
    output logic [1:0]                    m0_axi_awburst,
    output logic                          m0_axi_awlock,
    output logic [3:0]                    m0_axi_awcache,
    output logic [2:0]                    m0_axi_awprot,
    output logic                          m0_axi_awvalid,
    input  logic                          m0_axi_awready,
    output logic [DMA_DATA_WIDTH-1:0]         m0_axi_wdata,
    output logic [DMA_STRB_WIDTH-1:0]         m0_axi_wstrb,
    output logic                          m0_axi_wlast,
    output logic                          m0_axi_wvalid,
    input  logic                          m0_axi_wready,
    input  logic [DMA_ID_WIDTH-1:0]           m0_axi_bid,
    input  logic [1:0]                    m0_axi_bresp,
    input  logic                          m0_axi_bvalid,
    output logic                          m0_axi_bready,

    output logic [DMA_ID_WIDTH-1:0]           m0_axi_arid,
    output logic [DMA_ADDR_WIDTH-1:0]         m0_axi_araddr,
    output logic [7:0]                    m0_axi_arlen,
    output logic [2:0]                    m0_axi_arsize,
    output logic [1:0]                    m0_axi_arburst,
    output logic                          m0_axi_arlock,
    output logic [3:0]                    m0_axi_arcache,
    output logic [2:0]                    m0_axi_arprot,
    output logic                          m0_axi_arvalid,
    input  logic                          m0_axi_arready,
    input  logic [DMA_ID_WIDTH-1:0]           m0_axi_rid,
    input  logic [DMA_DATA_WIDTH-1:0]         m0_axi_rdata,
    input  logic [1:0]                    m0_axi_rresp,
    input  logic                          m0_axi_rlast,
    input  logic                          m0_axi_rvalid,
    output logic                          m0_axi_rready,

    /*
     * AXI Master 1 接口 (Data/GP DMA 共享)
     */
    output logic [DMA_ID_WIDTH-1:0]           m1_axi_awid,
    output logic [DMA_ADDR_WIDTH-1:0]         m1_axi_awaddr,
    output logic [7:0]                    m1_axi_awlen,
    output logic [2:0]                    m1_axi_awsize,
    output logic [1:0]                    m1_axi_awburst,
    output logic                          m1_axi_awlock,
    output logic [3:0]                    m1_axi_awcache,
    output logic [2:0]                    m1_axi_awprot,
    output logic                          m1_axi_awvalid,
    input  logic                          m1_axi_awready,
    output logic [DMA_DATA_WIDTH-1:0]         m1_axi_wdata,
    output logic [DMA_STRB_WIDTH-1:0]         m1_axi_wstrb,
    output logic                          m1_axi_wlast,
    output logic                          m1_axi_wvalid,
    input  logic                          m1_axi_wready,
    input  logic [DMA_ID_WIDTH-1:0]           m1_axi_bid,
    input  logic [1:0]                    m1_axi_bresp,
    input  logic                          m1_axi_bvalid,
    output logic                          m1_axi_bready,

    output logic [DMA_ID_WIDTH-1:0]           m1_axi_arid,
    output logic [DMA_ADDR_WIDTH-1:0]         m1_axi_araddr,
    output logic [7:0]                    m1_axi_arlen,
    output logic [2:0]                    m1_axi_arsize,
    output logic [1:0]                    m1_axi_arburst,
    output logic                          m1_axi_arlock,
    output logic [3:0]                    m1_axi_arcache,
    output logic [2:0]                    m1_axi_arprot,
    output logic                          m1_axi_arvalid,
    input  logic                          m1_axi_arready,
    input  logic [DMA_ID_WIDTH-1:0]           m1_axi_rid,
    input  logic [DMA_DATA_WIDTH-1:0]         m1_axi_rdata,
    input  logic [1:0]                    m1_axi_rresp,
    input  logic                          m1_axi_rlast,
    input  logic                          m1_axi_rvalid,
    output logic                          m1_axi_rready

	// Weight input                                 
	input   [WINWIDTH-1:0]	                                    wt_in 	                ,
	input                		                                wt_w 	                ,
	output                		                                wt_full	                ,
	output                		                                wt_afull                ,
    output  [SFIFO_ADDRW-1:0]                                   fifo_count              ,
	input                                                       cmd_cs                  ,
    input                                                       cmd_we                  ,
    input   [CMD_DEPTH-1:0]                                     cmd_addr                ,
    input   [CMD_LEN-1:0]                                       cmd                     
);

//DMA 内部定义
logic [3:0][15:0]                                   bankA_dma_cs            ,
logic [3:0][15:0][15:0]                             bankA_dma_byte_en       ,
logic [3:0][15:0][10:0]                             bankA_dma_addr          ,
logic [3:0][15:0]                                   bankA_dma_en_we         ,
logic [3:0][15:0][127:0]                            bankA_dma_data_write    ,
logic [3:0][15:0][127:0]                            bankA_dma_data_read     ,
logic [3:0][15:0]                                   bankB_dma_cs            ,
logic [3:0][15:0][15:0]                             bankB_dma_byte_en       ,
logic [3:0][15:0][10:0]                             bankB_dma_addr          ,
logic [3:0][15:0]                                   bankB_dma_en_we         ,
logic [3:0][15:0][127:0]                            bankB_dma_data_write    ,
logic [3:0][15:0][127:0]                            bankB_dma_data_read     ,    
// LUT DMA interface
logic   [15:0]                                      dma_lut_cs              ,
logic   [15:0]                                      dma_lut_we              ,
logic   [15:0][11:0]                                dma_lut_addr            ,
logic   [15:0][15:0]                                dma_lut_din             ,
logic   [15:0][1:0]                                 dma_lut_byte_en         ,
logic   [15:0][15:0]                                dma_lut_dout            ,



logic                                       reg_ctrl                    ,       // 0: CPU, 1: SRAMIF
logic [2:0]                                 dma_start_i                 ,    // 外部触发信号
logic                                       testmode_enable             ,

logic                                       INT_CH0_DMA                 ,
logic                                       INT_CH1_DMA                 ,
logic                                       INT_CH2_DMA                 ,

// WeightIF
logic [DMA_DATA_WIDTH-1:0]         npu_weightif_data,
logic [DMA_ADDR_WIDTH-1:0]         npu_weightif_addr,
// GP SRAM
logic [DMA_DATA_WIDTH-1:0]         npu_gp_sram_data,
logic [DMA_ADDR_WIDTH-1:0]         npu_gp_sram_addr,
// DDMA SRAM
logic [DMA_DATA_WIDTH-1:0]         npu_ddma_sram_data_o,
logic [DMA_DATA_WIDTH-1:0]         npu_ddma_sram_data_i,
logic [DMA_ADDR_WIDTH-1:0]         npu_ddma_sram_addr,
logic [DMA_ADDR_WIDTH-1:0]         CH1_SRAM_AR,
// ---- NPU 配置接口 (当 reg_ctrl = 1) ---- //
logic [31:0]                        npu_addr,
logic                               npu_wr,
logic                               npu_rd,
logic [DMA_DATA_WIDTH-1:0]          npu_wr_val,
logic                               npu_ack,
logic [DMA_DATA_WIDTH-1:0]          npu_rd_val,


logic   [WWIDTH-1:0]                        fifo_wt_in                  ;
logic                                       fifo_req                    ;
//------------------------------------------------------------------------------------------------
npu_buffer_manager u_bm0(
    .clk_i                      (   clk                                         ),          
    .rst_n                      (   rst_n                                       ),
    .conv_start_i               (   conv_start_flop_other_arr[0][2]             ),
    .conv_finish_o              (   conv_finish_bm_o[0]                         ),
    .bankA_cs_o                 (   bankA_cs_bm_o[0]                            ),            
    .bankA_we_o                 (   bankA_we_bm_o[0]                            ),
    .bankA_addr_o               (   bankA_addr_bm_o[0]                          ),
    .bankA_data_in_o            (   bankA_data_write_bm_o[0]                    ),
    .bankA_byte_enable_o        (   bankA_byte_enable_bm_o[0]                   ),
    .bankA_data_out_i           (   bankA_data_read_arb_o[0]                    ),
    .bankB_cs_o                 (   bankB_cs_bm_o[0]                            ),
    .bankB_we_o                 (   bankB_we_bm_o[0]                            ),
    .bankB_addr_o               (   bankB_addr_bm_o[0]                          ),
    .bankB_data_in_o            (   bankB_data_write_bm_o[0]                    ),
    .bankB_byte_enable_o        (   bankB_byte_enable_bm_o[0]                   ),
    .bankB_data_out_i           (   bankB_data_read_arb_o[0]                    ),
    .reg_CONV_MODE_mode         (   reg_flop_other_CONV_MODE_mode_arr     [0]   ),
    .reg_CONV_MODE_upsample     (   reg_flop_other_CONV_MODE_upsample_arr [0]   ),
    .reg_FM_ROW_row             (   reg_flop_other_FM_ROW_row_arr         [0]   ),
    .reg_FM_COL_col             (   reg_flop_other_FM_COL_col_arr         [0]   ),
    .reg_FM_ICH_ich             (   reg_flop_other_FM_ICH_ich_arr         [0]   ),
    .reg_FM_OCH_ST_och_st       (   reg_flop_other_FM_OCH_ST_och_st_arr   [0]   ),
    .reg_FM_OCH_ED_och_ed       (   reg_flop_other_FM_OCH_ED_och_ed_arr   [0]   ),
    .reg_CONV_MODE_AB_order     (   reg_flop_other_CONV_MODE_AB_order_arr [0]   ),
    .reg_CONV_MODE_output_bw    (   reg_flop_other_CONV_MODE_output_bw_arr[0]   ),
    .reg_CONV_MODE_input_bw     (   reg_flop_other_CONV_MODE_input_bw_arr [0]   ),
    .reg_MEM_IN1_offset_x       (   reg_flop_other_MEM_IN1_offset_x_arr   [0]   ),
    .reg_MEM_IN1_offset_y       (   reg_flop_other_MEM_IN1_offset_y_arr   [0]   ),
    .reg_MEM_IN2_offset_x       (   reg_flop_other_MEM_IN2_offset_x_arr   [0]   ),
    .reg_MEM_IN2_offset_y       (   reg_flop_other_MEM_IN2_offset_y_arr   [0]   ),
    .reg_MEM_OUT_offset_x       (   reg_flop_other_MEM_OUT_offset_x_arr   [0]   ),
    .reg_MEM_OUT_offset_y       (   reg_flop_other_MEM_OUT_offset_y_arr   [0]   ),
    .reg_CROP_row_st            (   reg_flop_other_CROP_row_st_arr        [0]   ),
    .reg_CROP_col_st            (   reg_flop_other_CROP_col_st_arr        [0]   ),
    .reg_CROP_ROW_row_out       (   reg_flop_other_CROP_ROW_row_out_arr   [0]   ),
    .reg_CROP_COL_col_out       (   reg_flop_other_CROP_COL_col_out_arr   [0]   ),
    .reg_PAD1_t                 (   reg_flop_other_PAD1_t_arr             [0]   ),
    .reg_PAD1_b                 (   reg_flop_other_PAD1_b_arr             [0]   ),
    .reg_PAD2_l                 (   reg_flop_other_PAD2_l_arr             [0]   ),
    .reg_PAD2_r                 (   reg_flop_other_PAD2_r_arr             [0]   ),
    .reg_CONV_MODE_full_ch      (   reg_flop_other_CONV_MODE_full_ch_arr  [0]   ),
    .reg_NL_MODE_pool_en        (   reg_flop_other_NL_MODE_pool_en_arr    [0]   ),
    .en_i                       (   en || reg_flop_other_CTRL1_en_arr     [0]   ),
    .nl_col_num_i               (   nl_col_num_flop_other_arr[0]                ),
    .nl_row_num_i               (   nl_row_num_flop_other_arr[0]                    ), 
    .rbm_col_num_pe_i           (   rbm_col_num_pe_flop_other_arr[0]            ), 
    .fm_out_o                   (   fm_out_bm_o[0]                              ), 
    .fm_out_irdy_o              (   fm_out_irdy_bm_o[0]                         ), 
    .fm_out_trdy_i              (   fm_in_trdy_cu_o_0                           ), 
    .fm_out_last_o              (   fm_out_last_bm_o[0]                         ), 
    .fm_out_row_valid_o         (   fm_out_row_valid_bm_o[0]                    ), 
    .fm_out_ch_valid_o          (   fm_out_ch_valid_bm_o[0]                     ), 
    .fm_in_i                    (   fm_out_trunc_o[0]                           ), 
    .fm_in_row_valid_i          (   fm_out_row_valid_trunc_o[0]                 ), 
    .fm_in_irdy_i               (   fm_out_irdy_trunc_o[0]                      ), 
    .fm_in_trdy_o               (   fm_in_trdy_bm_o[0]                          ), 
    .fm_in_last_i               (   fm_out_last_trunc_o[0]                      ), 
    .fm_in_ch_valid_i           (   fm_out_ch_valid_trunc_o[0]                  ), 
    .datapath_finish_i          (   datapath_finish_spad_o[0]                   ), 
    .row_frame_p                (   row_frame_p_trunc_o[0]                      )   
);  

wdec #(
    .DATA_WIDTH                 ( WINWIDTH          ),
	.WEIGHT_WIDTH               ( WWIDTH            ),
    .AFIFO_WIDTH                ( WINWIDTH          ),
    .AFIFO_DEPTH                ( AFIFO_DEPTH       ),
    .AFIFO_AWIDTH               ( AFIFO_AWIDTH      ),
    .SFIFO_WIDTH                ( SFIFO_WIDTH       ),
    .SFIFO_DEPTH                ( SFIFO_DEPTH       )
) u_wdec (
    .clk_axi                    (   clk_axi                         ),
    .clk                        (   clk                             ),
    .rstn                       (   rst_n                           ),
    .afifo_wr                   (   wt_w                            ),
    .afifo_full                 (   wt_full                         ),
    .afifo_afull                (   wt_afull                        ),
    .data_in                    (   wt_in                           ),
    .read                       (   fifo_req                        ),
    .weight                     (   fifo_wt_in                      ),
    .wfifo_cnt                  (   fifo_count                      )
);

endmodule