module npu_top#(
        // ---- Parameter ---- //
    parameter CMD_LEN        = 'd32 , 
    parameter CMD_DEPTH      = 'd10 ,
    parameter INT_NUM        = 'd8  , 
    parameter REG_IDX        = 'd32 ,   // One-hot index
    parameter REG_VAL        = 'd16 ,
    parameter WWIDTH		 = 'd1920,
    parameter WINWIDTH		 = 'd128,
    parameter AFIFO_DEPTH    = 5'd16,
    parameter AFIFO_AWIDTH   = 3'd4,
    parameter SFIFO_WIDTH    = 9'd160,
	parameter SFIFO_ADDRW    = 3'd5,
    parameter SFIFO_DEPTH    = 6'd32,
    parameter REG_IDX_BITS   = $clog2(REG_IDX),
    parameter W_psum = 32,

    parameter W_data = 16,
    parameter W_wt = 10,
    parameter W_mul = W_data + W_wt,

    parameter W_coarse_shift = 5,
    parameter W_fine_shift = 4,
    parameter W_bias = 16,
    parameter W_bn_beta = 8,
    parameter W_bn_gamma = 16,
    parameter W_bn_shift = 4,
    parameter W_prelu_alpha = 16,
    parameter W_relu6_th = 16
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

logic   [REG_IDX-1:0]                       npu_wr_idx                  ;
logic   [REG_VAL-1:0]                       npu_wr_val                  ;
logic                                       reg_inc                     ;
logic                                       conv_start                  ;
logic                                       conv_busy                   ;
logic                                       sel_cpu_npu                 ;

logic                                       reg_CTRL1_en                ;
logic                                       reg_CTRL2_go                ;
logic                                       reg_CONV_MODE_upsample      ;
logic                                       reg_CONV_MODE_ch_st         ;
logic                                       reg_CONV_MODE_full_ch       ;
logic                                       reg_CONV_MODE_AB_order      ;
logic   [1:0]                               reg_CONV_MODE_trim          ;
logic   [7:0]                               reg_CONV_MODE_mode          ;
logic   [10:0]                              reg_FM_ROW_row              ; 
logic   [10:0]                              reg_FM_COL_col              ; 
logic   [11:0]                              reg_FM_ICH_ich              ; 
logic   [11:0]                              reg_FM_OCH_ST_och_st        ; 
logic   [11:0]                              reg_FM_OCH_ED_och_ed        ; 
logic   [1:0]                               reg_NL_MODE_LUT_en          ; 
logic   [2:0]                               reg_NL_MODE_nl_order        ;
logic                                       reg_NL_MODE_nl_en           ;
logic                                       reg_NL_MODE_bn_en           ;
logic                                       reg_NL_MODE_relu_en         ;
logic                                       reg_NL_MODE_pool_en         ;
logic   [1:0]                               reg_NL_MODE_relu_mode       ;
logic   [1:0]                               reg_NL_MODE_pool_stride     ;
logic                                       reg_NL_MODE_pool_kernel     ;
logic   [1:0]                               reg_NL_MODE_pool_mode       ;
logic   [1:0]                               reg_POOL_PAD_t              ;
logic   [1:0]                               reg_POOL_PAD_b              ;
logic   [1:0]                               reg_POOL_PAD_l              ;
logic   [1:0]                               reg_POOL_PAD_r              ;
logic   [10:0]                              reg_MEM_IN1_offset_x        ;
logic   [3:0]                               reg_MEM_IN1_offset_y        ;
logic   [10:0]                              reg_MEM_IN2_offset_x        ;
logic   [3:0]                               reg_MEM_IN2_offset_y        ;
logic   [10:0]                              reg_MEM_OUT_offset_x        ;
logic   [3:0]                               reg_MEM_OUT_offset_y        ;
logic   [7:0]                               reg_CROP_row_st             ;
logic   [7:0]                               reg_CROP_col_st             ;
logic   [10:0]                              reg_CROP_ROW_row_out        ;    
logic   [10:0]                              reg_CROP_COL_col_out        ;    
logic   [7:0]                               reg_PAD1_t                  ;
logic   [7:0]                               reg_PAD1_b                  ;
logic   [7:0]                               reg_PAD2_l                  ;
logic   [7:0]                               reg_PAD2_r                  ; 
logic   [10:0]                              reg_MEM_PSM_offset_x        ;
logic   [3:0]                               reg_MEM_PSM_offset_y        ;
logic                                       reg_CONV_MODE_output_bw     ;
logic                                       reg_CONV_MODE_input_bw      ;

//row_col_num_manager            
logic   [10:0]                              rbm_col_num_pe              ;
logic   [10:0]                              psum_row_num                ;
logic   [10:0]                              psum_col_num                ;
logic   [10:0]                              nl_row_num                  ;
logic   [10:0]                              nl_col_num                  ;

//bm
logic   [3:0]                               conv_finish_bm_o            ;       

logic   [3:0][7:0][9:0][W_data-1:0]         fm_out_bm_o                 ;
logic   [3:0]                               fm_out_irdy_bm_o            ;
logic   [3:0]                               fm_out_last_bm_o            ;
logic   [3:0][9:0]                          fm_out_row_valid_bm_o       ;
logic   [3:0][7:0]                          fm_out_ch_valid_bm_o        ;
logic   [3:0][3:0][7:0][15:0]               fm_out_nl_o                 ;
logic   [3:0][7:0]                          fm_out_row_valid_nl_o       ;
logic   [3:0]                               fm_out_irdy_nl_o            ;
logic   [3:0]                               fm_in_trdy_bm_o             ;
logic   [3:0]                               fm_out_last_nl_o            ;
logic   [3:0][3:0]                          fm_out_ch_valid_nl_o        ;
logic   [3:0]                               datapath_finish_spad_o      ;
logic   [3:0]                               row_frame_p_nl_o            ;
// logic   [3:0]                               row_frame_p_lut_o           ;

logic   [3:0] [15:0]                        cs_spad_o                   ;
logic   [3:0] [15:0][15:0]                  byte_en_spad_o              ;
logic   [3:0] [15:0][10:0]                  addr_spad_o                 ;
logic   [3:0] [15:0]                        we_spad_o                   ;
logic   [3:0] [15:0][4*W_psum-1:0]          data_w_spad_o               ;
logic   [3:0] [15:0][4*W_psum-1:0]          data_r_arb_o                ;
logic   [3:0]                               data_trdy_arb_o             ;

logic   [3:0][15:0]                         bankA_cs_bm_o               ;
logic   [3:0][15:0]                         bankA_we_bm_o               ;
logic   [3:0][15:0][10:0]                   bankA_addr_bm_o             ;
logic   [3:0][15:0][127:0]                  bankA_data_write_bm_o       ;
logic   [3:0][15:0][15:0]                   bankA_byte_enable_bm_o      ;
logic   [3:0][15:0][127:0]                  bankA_data_read_arb_o       ;
logic   [3:0][15:0]                         bankB_cs_bm_o               ;
logic   [3:0][15:0]                         bankB_we_bm_o               ;
logic   [3:0][15:0][10:0]                   bankB_addr_bm_o             ;
logic   [3:0][15:0][127:0]                  bankB_data_write_bm_o       ;
logic   [3:0][15:0][15:0]                   bankB_byte_enable_bm_o      ;
logic   [3:0][15:0][127:0]                  bankB_data_read_arb_o       ;

logic   [3:0][15:0]                         bankA_cs_arb_o              ;
logic   [3:0][15:0][15:0]                   bankA_byte_enable_arb_o     ;
logic   [3:0][15:0]                         bankA_we_arb_o              ; 
logic   [3:0][15:0][10:0]                   bankA_addr_arb_o            ; 
logic   [3:0][15:0][127:0]                  bankA_data_write_arb_o      ;
logic   [3:0][15:0][127:0]                  bankA_data_read_sram_o      ; 
logic   [3:0][15:0]                         bankB_cs_arb_o              ;
logic   [3:0][15:0][15:0]                   bankB_byte_enable_arb_o     ;
logic   [3:0][15:0]                         bankB_we_arb_o              ;
logic   [3:0][15:0][10:0]                   bankB_addr_arb_o            ; 
logic   [3:0][15:0][127:0]                  bankB_data_write_arb_o      ;
logic   [3:0][15:0][127:0]                  bankB_data_read_sram_o      ; 
logic   [15:0][3:0][8:0][1:0][W_wt-1:0]     wt_i                        ;
logic   [15:0]                              pre_load_weight_rdy         ;
logic   [15:0]                              weight_load_req_o           ;
logic   [15:0][2:0]                         count_conv_o                ;
logic   [15:0][1:0]                         count_ch_o                  ;

logic   [10:0]                              fm_row_num                  ;
logic   [7:0]                               row_frame_num               ;

logic   [3:0]                               fm_in_trdy_spad_o           ;
logic   [3:0][3:0][W_bn_beta-1:0]           bn_beta                     ;
logic   [3:0][3:0][W_bn_gamma-1:0]          bn_gama                     ;
logic   [3:0][3:0][W_bn_shift-1:0]          bn_shift                    ;
logic   [3:0][3:0][W_relu6_th-1:0]          relu6_threshold             ;
logic   [3:0][3:0][W_prelu_alpha-1:0]       relu_prelu_a                ;
logic   [3:0]                               bn_load_req                 ;
logic   [3:0]                               relu_load_req               ;

logic   [3:0][3:0]                          fm_out_ch_valid_lut_o       ;
logic   [3:0]                               fm_out_last_spad_o          ;
logic   [3:0]                               fm_out_irdy_spad_o          ;
logic   [3:0]                               fm_in_trdy_lut_o            ;
logic   [3:0][7:0]                          fm_out_row_valid_spad_o     ;
logic   [3:0][3:0][15:0]                    psum_bias                   ;
logic   [3:0][3:0][3:0]                     psum_fine_shift             ;
logic   [3:0][3:0][7:0][15:0]               fm_out_spad_o               ;
logic   [3:0][3:0]                          fm_out_ch_valid_spad_o      ;    

logic   [3:0]                               psum_load_req               ;
logic   [3:0]                               pre_load_param_rdy          ;
logic   [3:0][3:0][2:0]                     psum_coarse_shift           ;    
logic   [3:0]                               fm_in_trdy_nl_o             ;
logic   [3:0]                               fm_out_irdy_lut_o           ;
logic   [3:0]                               fm_out_last_lut_o           ;
logic   [3:0][7:0]                          fm_out_row_valid_lut_o      ;
logic   [3:0][3:0][7:0][15:0]               fm_out_lut_o                ;

//npu_cu_top_old
logic                                       fm_in_trdy_cu_o_0           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_0               ;
logic                                       fm_out_irdy_cu_o_0          ;
logic                                       fm_out_last_cu_o_0          ;
logic   [9:0]                               fm_out_row_valid_cu_o_0     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_0      ;
logic                                       psum_in_trdy_cu_o_0         ;
logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_0             ;
logic                                       psum_out_irdy_cu_o_0        ;
logic                                       psum_in_trdy_cu_o_4         ;
logic                                       psum_out_last_cu_o_0        ;
logic   [7:0]                               psum_out_row_valid_cu_o_0   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_0    ;
logic   [3:0][7:0][W_psum+2:0]              b_fm_out_cu_o_4             ;               
logic                                       b_fm_out_irdy_cu_o_4        ;          
logic                                       b_fm_out_last_cu_o_4        ;       
logic   [7:0]                               b_fm_out_row_valid_cu_o_4   ;     
logic   [3:0]                               b_fm_out_ch_valid_cu_o_4    ;     
logic   [3:0][7:0][W_psum+2:0]              b_fm_out_cu_o_0             ;
logic                                       b_fm_out_irdy_cu_o_0        ;
logic                                       b_fm_in_trdy_cu_o_0         ;
logic                                       b_fm_out_last_cu_o_0        ;      
logic   [7:0]                               b_fm_out_row_valid_cu_o_0   ;     
logic   [3:0]                               b_fm_out_ch_valid_cu_o_0    ; 

logic                                       fm_in_trdy_cu_o_1           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_1               ;
logic                                       fm_out_irdy_cu_o_1          ;
logic                                       fm_out_last_cu_o_1          ;
logic   [9:0]                               fm_out_row_valid_cu_o_1     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_1      ;
logic                                       psum_in_trdy_cu_o_1         ;
logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_1             ;
logic                                       psum_out_irdy_cu_o_1        ;
logic                                       psum_in_trdy_cu_o_5         ;
logic                                       psum_out_last_cu_o_1        ;
logic   [7:0]                               psum_out_row_valid_cu_o_1   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_1    ;

logic                                       fm_in_trdy_cu_o_2           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_2               ;
logic                                       fm_out_irdy_cu_o_2          ;
logic                                       fm_out_last_cu_o_2          ;
logic   [9:0]                               fm_out_row_valid_cu_o_2     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_2      ;
logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_2             ;
logic                                       psum_out_irdy_cu_o_2        ;
logic                                       psum_in_trdy_cu_o_6         ;
logic                                       psum_out_last_cu_o_2        ;
logic   [7:0]                               psum_out_row_valid_cu_o_2   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_2    ;  

logic                                       fm_in_trdy_cu_o_3           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_3               ;
logic                                       fm_out_irdy_cu_o_3          ;
logic                                       fm_out_last_cu_o_3          ;
logic   [9:0]                               fm_out_row_valid_cu_o_3     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_3      ;
logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_3             ;
logic                                       psum_out_irdy_cu_o_3        ;
logic                                       psum_in_trdy_cu_o_7         ;
logic                                       psum_out_last_cu_o_3        ;
logic   [7:0]                               psum_out_row_valid_cu_o_3   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_3    ; 

logic                                       fm_in_trdy_cu_o_4           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_4               ;
logic                                       fm_out_irdy_cu_o_4          ;
logic                                       fm_out_last_cu_o_4          ;
logic   [9:0]                               fm_out_row_valid_cu_o_4     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_4      ;

logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_4             ;
logic                                       psum_out_irdy_cu_o_4        ;
logic                                       psum_in_trdy_cu_o_8         ;
logic                                       psum_out_last_cu_o_4        ;
logic   [7:0]                               psum_out_row_valid_cu_o_4   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_4    ;
logic   [3:0][7:0][W_psum+2:0]              b_fm_out_cu_o_8             ;               
logic                                       b_fm_out_irdy_cu_o_8        ;          
logic                                       b_fm_out_last_cu_o_8        ;       
logic   [7:0]                               b_fm_out_row_valid_cu_o_8   ;     
logic   [3:0]                               b_fm_out_ch_valid_cu_o_8    ;     


logic                                       b_fm_in_trdy_cu_o_4         ;



logic   [3:0][7:0][W_psum+2:0]              b_fm_out_cu_o_5             ;               
logic                                       b_fm_out_irdy_cu_o_5        ;          
logic                                       b_fm_out_last_cu_o_5        ;       
logic   [7:0]                               b_fm_out_row_valid_cu_o_5   ;     
logic   [3:0]                               b_fm_out_ch_valid_cu_o_5    ;     
logic   [3:0][7:0][W_psum+2:0]              r_fm_out_cu_o_4             ;
logic                                       r_fm_out_irdy_cu_o_4        ;
logic                                       r_fm_in_trdy_cu_o_4         ;
logic                                       r_fm_out_last_cu_o_4        ;      
logic   [7:0]                               r_fm_out_row_valid_cu_o_4   ;     
logic   [3:0]                               r_fm_out_ch_valid_cu_o_4    ; 

logic                                       fm_in_trdy_cu_o_5           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_5               ;
logic                                       fm_out_irdy_cu_o_5          ;
logic                                       fm_out_last_cu_o_5          ;
logic   [9:0]                               fm_out_row_valid_cu_o_5     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_5      ;

logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_5             ;
logic                                       psum_out_irdy_cu_o_5        ;
logic                                       psum_in_trdy_cu_o_9         ;
logic                                       psum_out_last_cu_o_5        ;
logic   [7:0]                               psum_out_row_valid_cu_o_5   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_5    ;
logic   [3:0][7:0][W_psum+2:0]              b_fm_out_cu_o_9             ;               
logic                                       b_fm_out_irdy_cu_o_9        ;          
logic                                       b_fm_out_last_cu_o_9        ;       
logic   [7:0]                               b_fm_out_row_valid_cu_o_9   ;     
logic   [3:0]                               b_fm_out_ch_valid_cu_o_9    ;     


logic                                       b_fm_in_trdy_cu_o_5         ;




logic                                       fm_in_trdy_cu_o_6           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_6               ;
logic                                       fm_out_irdy_cu_o_6          ;
logic                                       fm_out_last_cu_o_6          ;
logic   [9:0]                               fm_out_row_valid_cu_o_6     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_6      ;
logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_6             ;
logic                                       psum_out_irdy_cu_o_6        ;
logic                                       psum_in_trdy_cu_o_10        ;
logic                                       psum_out_last_cu_o_6        ;
logic   [7:0]                               psum_out_row_valid_cu_o_6   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_6    ; 

logic                                       fm_in_trdy_cu_o_7           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_7               ;
logic                                       fm_out_irdy_cu_o_7          ;
logic                                       fm_out_last_cu_o_7          ;
logic   [9:0]                               fm_out_row_valid_cu_o_7     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_7      ;
logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_7             ;
logic                                       psum_out_irdy_cu_o_7        ;
logic                                       psum_in_trdy_cu_o_11        ;
logic                                       psum_out_last_cu_o_7        ;
logic   [7:0]                               psum_out_row_valid_cu_o_7   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_7    ; 

logic                                       fm_in_trdy_cu_o_8           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_8               ;
logic                                       fm_out_irdy_cu_o_8          ;
logic                                       fm_out_last_cu_o_8          ;
logic   [9:0]                               fm_out_row_valid_cu_o_8     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_8      ;

logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_8             ;
logic                                       psum_out_irdy_cu_o_8        ;
logic                                       psum_in_trdy_cu_o_12        ;
logic                                       psum_out_last_cu_o_8        ;
logic   [7:0]                               psum_out_row_valid_cu_o_8   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_8    ;
logic   [3:0][7:0][W_psum+2:0]              b_fm_out_cu_o_12            ;               
logic                                       b_fm_out_irdy_cu_o_12       ;          
logic                                       b_fm_out_last_cu_o_12       ;       
logic   [7:0]                               b_fm_out_row_valid_cu_o_12  ;     
logic   [3:0]                               b_fm_out_ch_valid_cu_o_12   ;     


logic                                       b_fm_in_trdy_cu_o_8         ;



logic   [3:0][7:0][W_psum+2:0]              r_fm_out_cu_o_9             ;               
logic                                       r_fm_out_irdy_cu_o_9        ;          
logic                                       r_fm_out_last_cu_o_9        ;       
logic   [7:0]                               r_fm_out_row_valid_cu_o_9   ;     
logic   [3:0]                               r_fm_out_ch_valid_cu_o_9    ;     
logic   [3:0][7:0][W_psum+2:0]              r_fm_out_cu_o_8             ;
logic                                       r_fm_out_irdy_cu_o_8        ;
logic                                       r_fm_in_trdy_cu_o_8         ;
logic                                       r_fm_out_last_cu_o_8        ;      
logic   [7:0]                               r_fm_out_row_valid_cu_o_8   ;     
logic   [3:0]                               r_fm_out_ch_valid_cu_o_8    ; 

logic                                       fm_in_trdy_cu_o_9           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_9               ;
logic                                       fm_out_irdy_cu_o_9          ;
logic                                       fm_out_last_cu_o_9          ;
logic   [9:0]                               fm_out_row_valid_cu_o_9     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_9      ;

logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_9             ;
logic                                       psum_out_irdy_cu_o_9        ;
logic                                       psum_in_trdy_cu_o_13        ;
logic                                       psum_out_last_cu_o_9        ;
logic   [7:0]                               psum_out_row_valid_cu_o_9   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_9    ;
logic   [3:0][7:0][W_psum+2:0]              b_fm_out_cu_o_13            ;               
logic                                       b_fm_out_irdy_cu_o_13       ;          
logic                                       b_fm_out_last_cu_o_13       ;       
logic   [7:0]                               b_fm_out_row_valid_cu_o_13  ;     
logic   [3:0]                               b_fm_out_ch_valid_cu_o_13   ;     


logic                                       b_fm_in_trdy_cu_o_9         ;



logic   [3:0][7:0][W_psum+2:0]              b_fm_out_cu_o_10            ;               
logic                                       b_fm_out_irdy_cu_o_10       ;          
logic                                       b_fm_out_last_cu_o_10       ;       
logic   [7:0]                               b_fm_out_row_valid_cu_o_10  ;     
logic   [3:0]                               b_fm_out_ch_valid_cu_o_10   ;     


logic                                       r_fm_in_trdy_cu_o_9         ;




logic                                       fm_in_trdy_cu_o_10          ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_10              ;
logic                                       fm_out_irdy_cu_o_10         ;
logic                                       fm_out_last_cu_o_10         ;
logic   [9:0]                               fm_out_row_valid_cu_o_10    ;
logic   [7:0]                               fm_out_ch_valid_cu_o_10     ;

logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_10            ;
logic                                       psum_out_irdy_cu_o_10       ;
logic                                       psum_in_trdy_cu_o_14        ;
logic                                       psum_out_last_cu_o_10       ;
logic   [7:0]                               psum_out_row_valid_cu_o_10  ;
logic   [3:0]                               psum_out_ch_valid_cu_o_10   ;
logic   [3:0][7:0][W_psum+2:0]              b_fm_out_cu_o_14            ;               
logic                                       b_fm_out_irdy_cu_o_14       ;          
logic                                       b_fm_out_last_cu_o_14       ;       
logic   [7:0]                               b_fm_out_row_valid_cu_o_14  ;     
logic   [3:0]                               b_fm_out_ch_valid_cu_o_14   ;     


logic                                       b_fm_in_trdy_cu_o_10        ;




logic                                       fm_in_trdy_cu_o_11          ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_11              ;
logic                                       fm_out_irdy_cu_o_11         ;
logic                                       fm_out_last_cu_o_11         ;
logic   [9:0]                               fm_out_row_valid_cu_o_11    ;
logic   [7:0]                               fm_out_ch_valid_cu_o_11     ;
logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_11            ;
logic                                       psum_out_irdy_cu_o_11       ;
logic                                       psum_in_trdy_cu_o_15        ;
logic                                       psum_out_last_cu_o_11       ;
logic   [7:0]                               psum_out_row_valid_cu_o_11  ;
logic   [3:0]                               psum_out_ch_valid_cu_o_11   ; 

logic                                       fm_in_trdy_cu_o_12          ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_12              ;
logic                                       fm_out_irdy_cu_o_12         ;
logic                                       fm_out_last_cu_o_12         ;
logic   [9:0]                               fm_out_row_valid_cu_o_12    ;
logic   [7:0]                               fm_out_ch_valid_cu_o_12     ;

logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_12            ;
logic                                       psum_out_irdy_cu_o_12       ;

logic                                       psum_out_last_cu_o_12       ;
logic   [7:0]                               psum_out_row_valid_cu_o_12  ;
logic   [3:0]                               psum_out_ch_valid_cu_o_12   ;

logic                                       b_fm_in_trdy_cu_o_12        ;

logic   [3:0][7:0][W_psum+2:0]              r_fm_out_cu_o_13            ;               
logic                                       r_fm_out_irdy_cu_o_13       ;          
logic                                       r_fm_out_last_cu_o_13       ;       
logic   [7:0]                               r_fm_out_row_valid_cu_o_13  ;     
logic   [3:0]                               r_fm_out_ch_valid_cu_o_13   ;     
logic   [3:0][7:0][W_psum+2:0]              r_fm_out_cu_o_12            ;
logic                                       r_fm_out_irdy_cu_o_12       ;
logic                                       r_fm_in_trdy_cu_o_12        ;
logic                                       r_fm_out_last_cu_o_12       ;      
logic   [7:0]                               r_fm_out_row_valid_cu_o_12  ;     
logic   [3:0]                               r_fm_out_ch_valid_cu_o_12   ; 

logic                                       fm_in_trdy_cu_o_13          ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_13              ;
logic                                       fm_out_irdy_cu_o_13         ;
logic                                       fm_out_last_cu_o_13         ;
logic   [9:0]                               fm_out_row_valid_cu_o_13    ;
logic   [7:0]                               fm_out_ch_valid_cu_o_13     ;

logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_13            ;
logic                                       psum_out_irdy_cu_o_13       ;

logic                                       psum_out_last_cu_o_13       ;
logic   [7:0]                               psum_out_row_valid_cu_o_13  ;
logic   [3:0]                               psum_out_ch_valid_cu_o_13   ;

logic                                       b_fm_in_trdy_cu_o_13        ;



logic   [3:0][7:0][W_psum+2:0]              r_fm_out_cu_o_14            ;               
logic                                       r_fm_out_irdy_cu_o_14       ;          
logic                                       r_fm_out_last_cu_o_14       ;       
logic   [7:0]                               r_fm_out_row_valid_cu_o_14  ;     
logic   [3:0]                               r_fm_out_ch_valid_cu_o_14   ;     


logic                                       r_fm_in_trdy_cu_o_13        ;




logic                                       fm_in_trdy_cu_o_14          ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_14              ;
logic                                       fm_out_irdy_cu_o_14         ;
logic                                       fm_out_last_cu_o_14         ;
logic   [9:0]                               fm_out_row_valid_cu_o_14    ;
logic   [7:0]                               fm_out_ch_valid_cu_o_14     ;

logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_14            ;
logic                                       psum_out_irdy_cu_o_14       ;

logic                                       psum_out_last_cu_o_14       ;
logic   [7:0]                               psum_out_row_valid_cu_o_14  ;
logic   [3:0]                               psum_out_ch_valid_cu_o_14   ;    


logic                                       b_fm_in_trdy_cu_o_14        ;



logic   [3:0][7:0][W_psum+2:0]              b_fm_out_cu_o_15            ;               
logic                                       b_fm_out_irdy_cu_o_15       ;          
logic                                       b_fm_out_last_cu_o_15       ;       
logic   [7:0]                               b_fm_out_row_valid_cu_o_15  ;     
logic   [3:0]                               b_fm_out_ch_valid_cu_o_15   ;     


logic                                       r_fm_in_trdy_cu_o_14        ;


logic   [3:0][7:0][W_psum+2:0]              r_fm_out_cu_o_15            ;               
logic                                       r_fm_out_irdy_cu_o_15       ;          
logic                                       r_fm_out_last_cu_o_15       ;       
logic   [7:0]                               r_fm_out_row_valid_cu_o_15  ;     
logic   [3:0]                               r_fm_out_ch_valid_cu_o_15   ;

logic   [3:0][7:0][W_psum+2:0]              r_fm_out_cu_o_10            ;               
logic                                       r_fm_out_irdy_cu_o_10       ;          
logic                                       r_fm_out_last_cu_o_10       ;       
logic   [7:0]                               r_fm_out_row_valid_cu_o_10  ;     
logic   [3:0]                               r_fm_out_ch_valid_cu_o_10   ;

logic   [3:0][7:0][W_psum+2:0]              r_fm_out_cu_o_5             ;               
logic                                       r_fm_out_irdy_cu_o_5        ;          
logic                                       r_fm_out_last_cu_o_5        ;       
logic   [7:0]                               r_fm_out_row_valid_cu_o_5   ;     
logic   [3:0]                               r_fm_out_ch_valid_cu_o_5    ;

logic   [3:0][7:0][W_psum+2:0]              r_fm_out_cu_o_0             ;               
logic                                       r_fm_out_irdy_cu_o_0        ;          
logic                                       r_fm_out_last_cu_o_0        ;       
logic   [7:0]                               r_fm_out_row_valid_cu_o_0   ;     
logic   [3:0]                               r_fm_out_ch_valid_cu_o_0    ;

logic                                       fm_in_trdy_cu_o_15           ;
logic   [7:0][9:0][W_data-1:0]              fm_out_cu_o_15               ;
logic                                       fm_out_irdy_cu_o_15          ;
logic                                       fm_out_last_cu_o_15          ;
logic   [9:0]                               fm_out_row_valid_cu_o_15     ;
logic   [7:0]                               fm_out_ch_valid_cu_o_15      ;

logic   [3:0][7:0][W_psum+2:0]              psum_out_cu_o_15             ;
logic                                       psum_out_irdy_cu_o_15        ;

logic                                       psum_out_last_cu_o_15        ;
logic   [7:0]                               psum_out_row_valid_cu_o_15   ;
logic   [3:0]                               psum_out_ch_valid_cu_o_15    ;   

logic                                       b_fm_in_trdy_cu_o_15         ;

logic   [3:0]                               fm_out_last_trunc_o         ;
logic   [3:0]                               fm_in_trdy_trunc_o          ;
logic   [3:0]                               fm_out_irdy_trunc_o         ;
logic   [3:0][7:0]                          fm_out_row_valid_trunc_o    ;
logic   [3:0][3:0][7:0][15:0]               fm_out_trunc_o              ; 
logic   [3:0][3:0]                          fm_out_ch_valid_trunc_o     ;
logic   [3:0]                               row_frame_p_trunc_o         ;
logic   [3:0][3:0][3:0]                     trunc_value                 ;

logic   [15:0][1:0]                         count_ch_cu_o               ;
logic   [3:0][1:0]                          count_ch_coarse             ;
logic   [3:0][1:0]                          count_ch_fine               ;
logic   [3:0][1:0]                          count_ch_relu               ;
logic   [3:0][1:0]                          count_ch_bn                 ;
logic   [3:0][1:0]                          count_ch_trunc              ;
// logic   [3:0]                            param_load_req_nl_o         ;
logic   [3:0]                               param_load_req_trunc_o      ;
logic   [15:0][48*W_wt-1:0]                 wt_data_cu_out              ;
logic   [15:0][8:0]                         wt_ich_group_count_cu_o     ;
logic   [15:0]                              wt_fifo_req_cu_o            ;
logic   [3:0][8:0]                          ctrl_ich_group_count_arr    ;

// logic   [3:0]                               param_req_o                 ;
logic [3:0]                                 param_req_arr                ;

//----------------pipe top------------------
logic   [WWIDTH-1:0]                        pip_fifo_wt_in1             ;
logic   [WWIDTH-1:0]                        pip_fifo_wt_in2             ;
logic   [WWIDTH-1:0]                        pip_fifo_wt_in3             ;
logic                                       pip_fifo_req1               ;
logic                                       pip_fifo_req2               ;
logic                                       pip_fifo_req3               ;
//----------------pipe top------------------

// //---------------------------------fifo count pip---------------------------------------
always_ff @(negedge rst_n, posedge clk) begin
    if(~rst_n)begin
        pip_fifo_wt_in1 <= 'b0 ;
        pip_fifo_wt_in2 <= 'b0;
        pip_fifo_wt_in3 <= 'b0;
    end else begin
        pip_fifo_wt_in1 <=  fifo_wt_in;
        pip_fifo_wt_in2 <=  pip_fifo_wt_in1;
        pip_fifo_wt_in3 <=  pip_fifo_wt_in2;
    end
end

always_ff @(negedge rst_n, posedge clk) begin
    if(~rst_n)begin
        pip_fifo_req1 <= 'b0 ;
        pip_fifo_req2 <= 'b0;
        pip_fifo_req3 <= 'b0;
    end else begin
        pip_fifo_req1 <=  fifo_req;
        pip_fifo_req2 <=  pip_fifo_req1;
        pip_fifo_req3 <=  pip_fifo_req2;
    end
end
// //---------------------------------fifo count pip---------------------------------------

// //---------------------------------param req count pip---------------------------------------
always_ff @(negedge rst_n, posedge clk) begin
    if(~rst_n)begin
        param_req_arr <= 4'b0 ;
    end else begin
        param_req_arr[0] <= param_load_req_trunc_o[3];
        param_req_arr[1] <=  param_req_arr[0];
        param_req_arr[2] <=  param_req_arr[1];
        param_req_arr[3] <=  param_req_arr[2];
    end
end
// //---------------------------------param req  count pip---------------------------------------

// register flop for bm spad nl truncate and lut. Flop "1" cycle. For example, [3:0] is the index of bm_0, bm_1, bm_2, bm_3.
logic [3:0][7:0]        reg_flop_other_CONV_MODE_mode_arr           ;  // bm
logic [3:0]             reg_flop_other_CONV_MODE_upsample_arr       ;  // bm
logic [3:0][10:0]       reg_flop_other_FM_ROW_row_arr               ;  // bm
logic [3:0][10:0]       reg_flop_other_FM_COL_col_arr               ;  // bm
logic [3:0][11:0]       reg_flop_other_FM_ICH_ich_arr               ;  // bm
logic [3:0][11:0]       reg_flop_other_FM_OCH_ST_och_st_arr         ;  // bm
logic [3:0][11:0]       reg_flop_other_FM_OCH_ED_och_ed_arr         ;  // bm
logic [3:0]             reg_flop_other_CONV_MODE_AB_order_arr       ;  // bm
logic [3:0]             reg_flop_other_CONV_MODE_output_bw_arr      ;  // bm
logic [3:0]             reg_flop_other_CONV_MODE_input_bw_arr       ;  // bm
logic [3:0][10:0]       reg_flop_other_MEM_IN1_offset_x_arr         ;  // bm
logic [3:0][3:0]        reg_flop_other_MEM_IN1_offset_y_arr         ;  // bm
logic [3:0][10:0]       reg_flop_other_MEM_IN2_offset_x_arr         ;  // bm
logic [3:0][3:0]        reg_flop_other_MEM_IN2_offset_y_arr         ;  // bm
logic [3:0][10:0]       reg_flop_other_MEM_OUT_offset_x_arr         ;  // bm
logic [3:0][3:0]        reg_flop_other_MEM_OUT_offset_y_arr         ;  // bm
logic [3:0][7:0]        reg_flop_other_CROP_row_st_arr              ;  // bm
logic [3:0][7:0]        reg_flop_other_CROP_col_st_arr              ;  // bm
logic [3:0][10:0]       reg_flop_other_CROP_ROW_row_out_arr         ;  // bm
logic [3:0][10:0]       reg_flop_other_CROP_COL_col_out_arr         ;  // bm
logic [3:0][7:0]        reg_flop_other_PAD1_t_arr                   ;  // bm
logic [3:0][7:0]        reg_flop_other_PAD1_b_arr                   ;  // bm
logic [3:0][7:0]        reg_flop_other_PAD2_l_arr                   ;  // bm
logic [3:0][7:0]        reg_flop_other_PAD2_r_arr                   ;  // bm
logic [3:0]             reg_flop_other_CONV_MODE_full_ch_arr        ;  // bm
logic [3:0]             reg_flop_other_NL_MODE_pool_en_arr          ;  // bm
logic [3:0]             reg_flop_other_CTRL1_en_arr                 ;  // bm

logic [3:0][1:0]        reg_flop_other_CONV_MODE_trim_arr           ;  // spad
logic [3:0]             reg_flop_other_CONV_MODE_ch_st_arr          ;  // spad
logic [3:0][10:0]       reg_flop_other_MEM_PSM_offset_x_arr         ;  // spad
logic [3:0][3:0]        reg_flop_other_MEM_PSM_offset_y_arr         ;  // spad

logic [3:0]             reg_flop_other_NL_MODE_nl_en_arr            ;  // nl
logic [3:0][2:0]        reg_flop_other_NL_MODE_nl_order_arr         ;  // nl
logic [3:0]             reg_flop_other_NL_MODE_bn_en_arr            ;  // nl
logic [3:0][1:0]        reg_flop_other_NL_MODE_pool_stride_arr      ;  // nl
logic [3:0]             reg_flop_other_NL_MODE_pool_kernel_arr      ;  // nl
logic [3:0][1:0]        reg_flop_other_NL_MODE_pool_mode_arr        ;  // nl
logic [3:0][1:0]        reg_flop_other_POOL_PAD_t_arr               ;  // nl
logic [3:0][1:0]        reg_flop_other_POOL_PAD_b_arr               ;  // nl
logic [3:0][1:0]        reg_flop_other_POOL_PAD_l_arr               ;  // nl
logic [3:0][1:0]        reg_flop_other_POOL_PAD_r_arr               ;  // nl
logic [3:0]             reg_flop_other_NL_MODE_relu_en_arr          ;  // nl
logic [3:0][1:0]        reg_flop_other_NL_MODE_relu_mode_arr        ;  // nl

logic [1:0]             reg_flop_lut_NL_MODE_LUT_en_arr             ;  // lut
logic                   reg_flop_lut_CTRL1_en_arr                   ;  // lut

always_ff @(negedge rst_n, posedge clk) begin
    if (~rst_n) begin
        reg_flop_other_CONV_MODE_mode_arr        <= 'b0;
        reg_flop_other_CONV_MODE_upsample_arr    <= 'b0;
        reg_flop_other_FM_ROW_row_arr            <= 'b0;
        reg_flop_other_FM_COL_col_arr            <= 'b0;
        reg_flop_other_FM_ICH_ich_arr            <= 'b0;
        reg_flop_other_FM_OCH_ST_och_st_arr      <= 'b0;
        reg_flop_other_FM_OCH_ED_och_ed_arr      <= 'b0;
        reg_flop_other_CONV_MODE_AB_order_arr    <= 'b0;
        reg_flop_other_CONV_MODE_output_bw_arr   <= 'b0;
        reg_flop_other_CONV_MODE_input_bw_arr    <= 'b0;
        reg_flop_other_MEM_IN1_offset_x_arr      <= 'b0;
        reg_flop_other_MEM_IN1_offset_y_arr      <= 'b0;
        reg_flop_other_MEM_IN2_offset_x_arr      <= 'b0;
        reg_flop_other_MEM_IN2_offset_y_arr      <= 'b0;
        reg_flop_other_MEM_OUT_offset_x_arr      <= 'b0;
        reg_flop_other_MEM_OUT_offset_y_arr      <= 'b0;
        reg_flop_other_CROP_row_st_arr           <= 'b0;
        reg_flop_other_CROP_col_st_arr           <= 'b0;
        reg_flop_other_CROP_ROW_row_out_arr      <= 'b0;
        reg_flop_other_CROP_COL_col_out_arr      <= 'b0;
        reg_flop_other_PAD1_t_arr                <= 'b0;
        reg_flop_other_PAD1_b_arr                <= 'b0;
        reg_flop_other_PAD2_l_arr                <= 'b0;
        reg_flop_other_PAD2_r_arr                <= 'b0;
        reg_flop_other_CONV_MODE_full_ch_arr     <= 'b0;
        reg_flop_other_NL_MODE_pool_en_arr       <= 'b0;
        reg_flop_other_CTRL1_en_arr              <= 'b0;
        reg_flop_other_MEM_PSM_offset_x_arr      <= 'b0;
        reg_flop_other_MEM_PSM_offset_y_arr      <= 'b0;
        reg_flop_other_CONV_MODE_trim_arr        <= 'b0;
        reg_flop_other_CONV_MODE_ch_st_arr       <= 'b0;
        reg_flop_other_NL_MODE_nl_en_arr         <= 'b0;
        reg_flop_other_NL_MODE_nl_order_arr      <= 'b0;
        reg_flop_other_NL_MODE_bn_en_arr         <= 'b0;
        reg_flop_other_NL_MODE_pool_stride_arr   <= 'b0;
        reg_flop_other_NL_MODE_pool_kernel_arr   <= 'b0;
        reg_flop_other_NL_MODE_pool_mode_arr     <= 'b0;
        reg_flop_other_POOL_PAD_t_arr            <= 'b0;
        reg_flop_other_POOL_PAD_b_arr            <= 'b0;
        reg_flop_other_POOL_PAD_l_arr            <= 'b0;
        reg_flop_other_POOL_PAD_r_arr            <= 'b0;
        reg_flop_other_NL_MODE_relu_en_arr       <= 'b0;
        reg_flop_other_NL_MODE_relu_mode_arr     <= 'b0;
    end else begin
        for (int i = 0; i < 4; ++i) begin
            reg_flop_other_CONV_MODE_mode_arr      [i]  <= reg_CONV_MODE_mode        ;
            reg_flop_other_CONV_MODE_upsample_arr  [i]  <= reg_CONV_MODE_upsample    ;
            reg_flop_other_FM_ROW_row_arr          [i]  <= reg_FM_ROW_row            ;
            reg_flop_other_FM_COL_col_arr          [i]  <= reg_FM_COL_col            ;
            reg_flop_other_FM_ICH_ich_arr          [i]  <= reg_FM_ICH_ich            ;
            reg_flop_other_FM_OCH_ST_och_st_arr    [i]  <= reg_FM_OCH_ST_och_st      ;
            reg_flop_other_FM_OCH_ED_och_ed_arr    [i]  <= reg_FM_OCH_ED_och_ed      ;
            reg_flop_other_CONV_MODE_AB_order_arr  [i]  <= reg_CONV_MODE_AB_order    ;
            reg_flop_other_CONV_MODE_output_bw_arr [i]  <= reg_CONV_MODE_output_bw   ;
            reg_flop_other_CONV_MODE_input_bw_arr  [i]  <= reg_CONV_MODE_input_bw    ;
            reg_flop_other_MEM_IN1_offset_x_arr    [i]  <= reg_MEM_IN1_offset_x      ;
            reg_flop_other_MEM_IN1_offset_y_arr    [i]  <= reg_MEM_IN1_offset_y      ;
            reg_flop_other_MEM_IN2_offset_x_arr    [i]  <= reg_MEM_IN2_offset_x      ;
            reg_flop_other_MEM_IN2_offset_y_arr    [i]  <= reg_MEM_IN2_offset_y      ;
            reg_flop_other_MEM_OUT_offset_x_arr    [i]  <= reg_MEM_OUT_offset_x      ;
            reg_flop_other_MEM_OUT_offset_y_arr    [i]  <= reg_MEM_OUT_offset_y      ;
            reg_flop_other_CROP_row_st_arr         [i]  <= reg_CROP_row_st           ;
            reg_flop_other_CROP_col_st_arr         [i]  <= reg_CROP_col_st           ;
            reg_flop_other_CROP_ROW_row_out_arr    [i]  <= reg_CROP_ROW_row_out      ;
            reg_flop_other_CROP_COL_col_out_arr    [i]  <= reg_CROP_COL_col_out      ;
            reg_flop_other_PAD1_t_arr              [i]  <= reg_PAD1_t                ;
            reg_flop_other_PAD1_b_arr              [i]  <= reg_PAD1_b                ;
            reg_flop_other_PAD2_l_arr              [i]  <= reg_PAD2_l                ;
            reg_flop_other_PAD2_r_arr              [i]  <= reg_PAD2_r                ;
            reg_flop_other_CONV_MODE_full_ch_arr   [i]  <= reg_CONV_MODE_full_ch     ;
            reg_flop_other_NL_MODE_pool_en_arr     [i]  <= reg_NL_MODE_pool_en       ;
            reg_flop_other_CTRL1_en_arr            [i]  <= reg_CTRL1_en              ;
            reg_flop_other_MEM_PSM_offset_x_arr    [i]  <= reg_MEM_PSM_offset_x      ;
            reg_flop_other_MEM_PSM_offset_y_arr    [i]  <= reg_MEM_PSM_offset_y      ;
            reg_flop_other_CONV_MODE_trim_arr      [i]  <= reg_CONV_MODE_trim        ;
            reg_flop_other_CONV_MODE_ch_st_arr     [i]  <= reg_CONV_MODE_ch_st       ;
            reg_flop_other_NL_MODE_nl_en_arr       [i]  <= reg_NL_MODE_nl_en         ;
            reg_flop_other_NL_MODE_nl_order_arr    [i]  <= reg_NL_MODE_nl_order      ;
            reg_flop_other_NL_MODE_bn_en_arr       [i]  <= reg_NL_MODE_bn_en         ;
            reg_flop_other_NL_MODE_pool_stride_arr [i]  <= reg_NL_MODE_pool_stride   ;
            reg_flop_other_NL_MODE_pool_kernel_arr [i]  <= reg_NL_MODE_pool_kernel   ;
            reg_flop_other_NL_MODE_pool_mode_arr   [i]  <= reg_NL_MODE_pool_mode     ;
            reg_flop_other_POOL_PAD_t_arr          [i]  <= reg_POOL_PAD_t            ;
            reg_flop_other_POOL_PAD_b_arr          [i]  <= reg_POOL_PAD_b            ;
            reg_flop_other_POOL_PAD_l_arr          [i]  <= reg_POOL_PAD_l            ;
            reg_flop_other_POOL_PAD_r_arr          [i]  <= reg_POOL_PAD_r            ;
            reg_flop_other_NL_MODE_relu_en_arr     [i]  <= reg_NL_MODE_relu_en       ;
            reg_flop_other_NL_MODE_relu_mode_arr   [i]  <= reg_NL_MODE_relu_mode     ;
        end
    end
end

always_ff @(negedge rst_n, posedge clk) begin
    if (~rst_n) begin
        reg_flop_lut_NL_MODE_LUT_en_arr   <= 'b0;
        reg_flop_lut_CTRL1_en_arr         <= 'b0;
    end else begin
        reg_flop_lut_NL_MODE_LUT_en_arr   <= reg_NL_MODE_LUT_en;
        reg_flop_lut_CTRL1_en_arr         <= reg_CTRL1_en;
    end
end

// register flop for cu. Flop "3" cycle.
// 0,1,4,5 use index 0; 2,3,6,7 use index 1; 8,9,12,13 use index 2; 10,11,14,15 use index 3
logic [3:0][2:0]            reg_flop_cu_CTRL1_en_arr            ;
logic [3:0][2:0][7:0]       reg_flop_cu_CONV_MODE_mode_arr      ;
logic [3:0][2:0]            reg_flop_cu_CONV_MODE_input_bw_arr  ;
logic [3:0][2:0]            reg_flop_cu_NL_MODE_pool_en_arr     ;
logic [3:0][2:0][1:0]       reg_flop_cu_CONV_MODE_trim_arr      ;

always_ff @(negedge rst_n, posedge clk) begin
    if (~rst_n) begin
        reg_flop_cu_CTRL1_en_arr           <= 'b0;
        reg_flop_cu_CONV_MODE_mode_arr     <= 'b0;
        reg_flop_cu_CONV_MODE_input_bw_arr <= 'b0;
        reg_flop_cu_NL_MODE_pool_en_arr    <= 'b0;
        reg_flop_cu_CONV_MODE_trim_arr     <= 'b0;
    end else begin
        for (int i = 0; i < 4; ++i) begin
            reg_flop_cu_CTRL1_en_arr           [i][0] <= reg_CTRL1_en           ;
            reg_flop_cu_CONV_MODE_mode_arr     [i][0] <= reg_CONV_MODE_mode     ;
            reg_flop_cu_CONV_MODE_input_bw_arr [i][0] <= reg_CONV_MODE_input_bw ;
            reg_flop_cu_NL_MODE_pool_en_arr    [i][0] <= reg_NL_MODE_pool_en    ;
            reg_flop_cu_CONV_MODE_trim_arr     [i][0] <= reg_CONV_MODE_trim     ;

            reg_flop_cu_CTRL1_en_arr           [i][1] <= reg_flop_cu_CTRL1_en_arr           [i][0] ;
            reg_flop_cu_CONV_MODE_mode_arr     [i][1] <= reg_flop_cu_CONV_MODE_mode_arr     [i][0] ;
            reg_flop_cu_CONV_MODE_input_bw_arr [i][1] <= reg_flop_cu_CONV_MODE_input_bw_arr [i][0] ;
            reg_flop_cu_NL_MODE_pool_en_arr    [i][1] <= reg_flop_cu_NL_MODE_pool_en_arr    [i][0] ;
            reg_flop_cu_CONV_MODE_trim_arr     [i][1] <= reg_flop_cu_CONV_MODE_trim_arr     [i][0] ;

            reg_flop_cu_CTRL1_en_arr           [i][2] <= reg_flop_cu_CTRL1_en_arr           [i][1] ;
            reg_flop_cu_CONV_MODE_mode_arr     [i][2] <= reg_flop_cu_CONV_MODE_mode_arr     [i][1] ;
            reg_flop_cu_CONV_MODE_input_bw_arr [i][2] <= reg_flop_cu_CONV_MODE_input_bw_arr [i][1] ;
            reg_flop_cu_NL_MODE_pool_en_arr    [i][2] <= reg_flop_cu_NL_MODE_pool_en_arr    [i][1] ;
            reg_flop_cu_CONV_MODE_trim_arr     [i][2] <= reg_flop_cu_CONV_MODE_trim_arr     [i][1] ;            
        end
    end
end

// system control flop for bm spad nl truncate and lut. Flop "2" cycle. For example, [3:0] is the index of bm_0, bm_1, bm_2, bm_3.
logic [3:0][1:0]    conv_finish_flop_other_arr          ;  // conv_finish flop 2
logic [1:0]         conv_finish_flop_lut_arr            ;  // conv_finish flop 2
logic [1:0]         conv_finish_flop_cm_arr             ;  // conv_finish flop 2
logic [3:0][2:0]    conv_start_flop_other_arr           ;  // conv_start  flop 3, reg flop 1, row col manager flop 1, another one for safe
logic [3:0][7:0]    row_frame_num_flop_other_arr        ;  // row col mamager. flop 1 cycle 
logic [3:0][10:0]   rbm_col_num_pe_flop_other_arr       ;  // row col mamager. flop 1 cycle 
logic [3:0][10:0]   psum_row_num_flop_other_arr         ;  // row col mamager. flop 1 cycle 
logic [3:0][10:0]   psum_col_num_flop_other_arr         ;  // row col mamager. flop 1 cycle 
logic [3:0][10:0]   nl_row_num_flop_other_arr           ;  // row col mamager. flop 1 cycle 
logic [3:0][10:0]   nl_col_num_flop_other_arr           ;  // row col mamager. flop 1 cycle 

always_ff @(negedge rst_n, posedge clk) begin
    if (~rst_n) begin
        conv_finish_flop_other_arr         <= 'b0;
        conv_finish_flop_lut_arr           <= 'b0;
        conv_finish_flop_cm_arr            <= 'b0;
        conv_start_flop_other_arr          <= 'b0;
    end else begin
        for (int i = 0; i < 4; ++i) begin
            conv_finish_flop_other_arr[i][0] <= conv_finish_bm_o[3];
            conv_finish_flop_other_arr[i][1] <= conv_finish_flop_other_arr[i][0];
        end
        for (int i = 0; i < 4; ++i) begin
            conv_start_flop_other_arr[i][0] <= conv_start;
            conv_start_flop_other_arr[i][1] <= conv_start_flop_other_arr[i][0];
            conv_start_flop_other_arr[i][2] <= conv_start_flop_other_arr[i][1];
        end
        conv_finish_flop_lut_arr           [0] <= conv_finish_bm_o[3]                   ;
        conv_finish_flop_cm_arr            [0] <= conv_finish_bm_o[3]                   ;

        conv_finish_flop_lut_arr           [1] <= conv_finish_flop_lut_arr           [0]    ;
        conv_finish_flop_cm_arr            [1] <= conv_finish_flop_cm_arr            [0]    ;
    end
end

always_ff @(negedge rst_n, posedge clk) begin
    if (~rst_n) begin
        row_frame_num_flop_other_arr         <= 'b0;
        rbm_col_num_pe_flop_other_arr        <= 'b0;
        psum_row_num_flop_other_arr          <= 'b0;
        psum_col_num_flop_other_arr          <= 'b0;
        nl_row_num_flop_other_arr            <= 'b0;
        nl_col_num_flop_other_arr            <= 'b0;
    end else begin
        for (int i = 0; i < 4; ++i) begin
            row_frame_num_flop_other_arr  [i] <= row_frame_num  ;
            rbm_col_num_pe_flop_other_arr [i] <= rbm_col_num_pe ;
            psum_row_num_flop_other_arr   [i] <= psum_row_num   ;
            psum_col_num_flop_other_arr   [i] <= psum_col_num   ;
            nl_row_num_flop_other_arr     [i] <= nl_row_num     ;
            nl_col_num_flop_other_arr     [i] <= nl_col_num     ;
        end
    end
end

// system control flop for cu. Flop "3" cycle.
logic [3:0][2:0]         conv_finish_flop_cu_arr          ;  // conv_finish flop 3
logic [3:0][2:0][7:0]    row_frame_num_flop_cu_arr        ;  // row col mamager. flop 3 cycle
always_ff @(negedge rst_n, posedge clk) begin
    if (~rst_n) begin
        conv_finish_flop_cu_arr           <= 'b0;
        row_frame_num_flop_cu_arr         <= 'b0;
    end else begin
        for (int i = 0; i < 4; ++i) begin
            conv_finish_flop_cu_arr    [i][0] <= conv_finish_bm_o[3];
            row_frame_num_flop_cu_arr  [i][0] <= row_frame_num;

            conv_finish_flop_cu_arr    [i][1] <= conv_finish_flop_cu_arr    [i][0];
            row_frame_num_flop_cu_arr  [i][1] <= row_frame_num_flop_cu_arr  [i][0];

            conv_finish_flop_cu_arr    [i][2] <= conv_finish_flop_cu_arr    [i][1];
            row_frame_num_flop_cu_arr  [i][2] <= row_frame_num_flop_cu_arr  [i][1];
        end
    end
end

dma_top u_dma_top(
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

npu_buffer_manager u_bm1(   
    .clk_i                      (   clk                                         ),          
    .rst_n                      (   rst_n                                       ),
    .conv_start_i               (   conv_start_flop_other_arr[1][2]             ),
    .conv_finish_o              (   conv_finish_bm_o[1]                         ),
    .bankA_cs_o                 (   bankA_cs_bm_o[1]                            ),            
    .bankA_we_o                 (   bankA_we_bm_o[1]                            ),
    .bankA_addr_o               (   bankA_addr_bm_o[1]                          ),
    .bankA_data_in_o            (   bankA_data_write_bm_o[1]                    ),
    .bankA_byte_enable_o        (   bankA_byte_enable_bm_o[1]                   ),
    .bankA_data_out_i           (   bankA_data_read_arb_o[1]                    ),
    .bankB_cs_o                 (   bankB_cs_bm_o[1]                            ),
    .bankB_we_o                 (   bankB_we_bm_o[1]                            ),
    .bankB_addr_o               (   bankB_addr_bm_o[1]                          ),
    .bankB_data_in_o            (   bankB_data_write_bm_o[1]                    ),
    .bankB_byte_enable_o        (   bankB_byte_enable_bm_o[1]                   ),
    .bankB_data_out_i           (   bankB_data_read_arb_o[1]                    ),
    .reg_CONV_MODE_mode         (   reg_flop_other_CONV_MODE_mode_arr     [1]   ),
    .reg_CONV_MODE_upsample     (   reg_flop_other_CONV_MODE_upsample_arr [1]   ),
    .reg_FM_ROW_row             (   reg_flop_other_FM_ROW_row_arr         [1]   ),
    .reg_FM_COL_col             (   reg_flop_other_FM_COL_col_arr         [1]   ),
    .reg_FM_ICH_ich             (   reg_flop_other_FM_ICH_ich_arr         [1]   ),
    .reg_FM_OCH_ST_och_st       (   reg_flop_other_FM_OCH_ST_och_st_arr   [1]   ),
    .reg_FM_OCH_ED_och_ed       (   reg_flop_other_FM_OCH_ED_och_ed_arr   [1]   ),
    .reg_CONV_MODE_AB_order     (   reg_flop_other_CONV_MODE_AB_order_arr [1]   ),
    .reg_CONV_MODE_output_bw    (   reg_flop_other_CONV_MODE_output_bw_arr[1]   ),
    .reg_CONV_MODE_input_bw     (   reg_flop_other_CONV_MODE_input_bw_arr [1]   ),
    .reg_MEM_IN1_offset_x       (   reg_flop_other_MEM_IN1_offset_x_arr   [1]   ),
    .reg_MEM_IN1_offset_y       (   reg_flop_other_MEM_IN1_offset_y_arr   [1]   ),
    .reg_MEM_IN2_offset_x       (   reg_flop_other_MEM_IN2_offset_x_arr   [1]   ),
    .reg_MEM_IN2_offset_y       (   reg_flop_other_MEM_IN2_offset_y_arr   [1]   ),
    .reg_MEM_OUT_offset_x       (   reg_flop_other_MEM_OUT_offset_x_arr   [1]   ),
    .reg_MEM_OUT_offset_y       (   reg_flop_other_MEM_OUT_offset_y_arr   [1]   ),
    .reg_CROP_row_st            (   reg_flop_other_CROP_row_st_arr        [1]   ),
    .reg_CROP_col_st            (   reg_flop_other_CROP_col_st_arr        [1]   ),
    .reg_CROP_ROW_row_out       (   reg_flop_other_CROP_ROW_row_out_arr   [1]   ),
    .reg_CROP_COL_col_out       (   reg_flop_other_CROP_COL_col_out_arr   [1]   ),
    .reg_PAD1_t                 (   reg_flop_other_PAD1_t_arr             [1]   ),
    .reg_PAD1_b                 (   reg_flop_other_PAD1_b_arr             [1]   ),
    .reg_PAD2_l                 (   reg_flop_other_PAD2_l_arr             [1]   ),
    .reg_PAD2_r                 (   reg_flop_other_PAD2_r_arr             [1]   ),
    .reg_CONV_MODE_full_ch      (   reg_flop_other_CONV_MODE_full_ch_arr  [1]   ),
    .reg_NL_MODE_pool_en        (   reg_flop_other_NL_MODE_pool_en_arr    [1]   ),
    .en_i                       (   en || reg_flop_other_CTRL1_en_arr     [1]   ),
    .nl_col_num_i               (   nl_col_num_flop_other_arr[1]                ),
    .nl_row_num_i               (   nl_row_num_flop_other_arr[1]                    ), 
    .rbm_col_num_pe_i           (   rbm_col_num_pe_flop_other_arr[1]            ), 
    .fm_out_o                   (   fm_out_bm_o[1]                              ), 
    .fm_out_irdy_o              (   fm_out_irdy_bm_o[1]                         ), 
    .fm_out_trdy_i              (   fm_in_trdy_cu_o_4                           ), 
    .fm_out_last_o              (   fm_out_last_bm_o[1]                         ), 
    .fm_out_row_valid_o         (   fm_out_row_valid_bm_o[1]                    ), 
    .fm_out_ch_valid_o          (   fm_out_ch_valid_bm_o[1]                     ), 
    .fm_in_i                    (   fm_out_trunc_o[1]                           ), 
    .fm_in_row_valid_i          (   fm_out_row_valid_trunc_o[1]                 ), 
    .fm_in_irdy_i               (   fm_out_irdy_trunc_o[1]                      ), 
    .fm_in_trdy_o               (   fm_in_trdy_bm_o[1]                          ), 
    .fm_in_last_i               (   fm_out_last_trunc_o[1]                      ), 
    .fm_in_ch_valid_i           (   fm_out_ch_valid_trunc_o[1]                  ), 
    .datapath_finish_i          (   datapath_finish_spad_o[1]                   ), 
    .row_frame_p                (   row_frame_p_trunc_o[1]                      )    
);  

npu_buffer_manager u_bm2(   
    .clk_i                      (   clk                                         ),          
    .rst_n                      (   rst_n                                       ),
    .conv_start_i               (   conv_start_flop_other_arr[2][2]             ),
    .conv_finish_o              (   conv_finish_bm_o[2]                         ),
    .bankA_cs_o                 (   bankA_cs_bm_o[2]                            ),            
    .bankA_we_o                 (   bankA_we_bm_o[2]                            ),
    .bankA_addr_o               (   bankA_addr_bm_o[2]                          ),
    .bankA_data_in_o            (   bankA_data_write_bm_o[2]                    ),
    .bankA_byte_enable_o        (   bankA_byte_enable_bm_o[2]                   ),
    .bankA_data_out_i           (   bankA_data_read_arb_o[2]                    ),
    .bankB_cs_o                 (   bankB_cs_bm_o[2]                            ),
    .bankB_we_o                 (   bankB_we_bm_o[2]                            ),
    .bankB_addr_o               (   bankB_addr_bm_o[2]                          ),
    .bankB_data_in_o            (   bankB_data_write_bm_o[2]                    ),
    .bankB_byte_enable_o        (   bankB_byte_enable_bm_o[2]                   ),
    .bankB_data_out_i           (   bankB_data_read_arb_o[2]                    ),
    .reg_CONV_MODE_mode         (   reg_flop_other_CONV_MODE_mode_arr     [2]   ),
    .reg_CONV_MODE_upsample     (   reg_flop_other_CONV_MODE_upsample_arr [2]   ),
    .reg_FM_ROW_row             (   reg_flop_other_FM_ROW_row_arr         [2]   ),
    .reg_FM_COL_col             (   reg_flop_other_FM_COL_col_arr         [2]   ),
    .reg_FM_ICH_ich             (   reg_flop_other_FM_ICH_ich_arr         [2]   ),
    .reg_FM_OCH_ST_och_st       (   reg_flop_other_FM_OCH_ST_och_st_arr   [2]   ),
    .reg_FM_OCH_ED_och_ed       (   reg_flop_other_FM_OCH_ED_och_ed_arr   [2]   ),
    .reg_CONV_MODE_AB_order     (   reg_flop_other_CONV_MODE_AB_order_arr [2]   ),
    .reg_CONV_MODE_output_bw    (   reg_flop_other_CONV_MODE_output_bw_arr[2]   ),
    .reg_CONV_MODE_input_bw     (   reg_flop_other_CONV_MODE_input_bw_arr [2]   ),
    .reg_MEM_IN1_offset_x       (   reg_flop_other_MEM_IN1_offset_x_arr   [2]   ),
    .reg_MEM_IN1_offset_y       (   reg_flop_other_MEM_IN1_offset_y_arr   [2]   ),
    .reg_MEM_IN2_offset_x       (   reg_flop_other_MEM_IN2_offset_x_arr   [2]   ),
    .reg_MEM_IN2_offset_y       (   reg_flop_other_MEM_IN2_offset_y_arr   [2]   ),
    .reg_MEM_OUT_offset_x       (   reg_flop_other_MEM_OUT_offset_x_arr   [2]   ),
    .reg_MEM_OUT_offset_y       (   reg_flop_other_MEM_OUT_offset_y_arr   [2]   ),
    .reg_CROP_row_st            (   reg_flop_other_CROP_row_st_arr        [2]   ),
    .reg_CROP_col_st            (   reg_flop_other_CROP_col_st_arr        [2]   ),
    .reg_CROP_ROW_row_out       (   reg_flop_other_CROP_ROW_row_out_arr   [2]   ),
    .reg_CROP_COL_col_out       (   reg_flop_other_CROP_COL_col_out_arr   [2]   ),
    .reg_PAD1_t                 (   reg_flop_other_PAD1_t_arr             [2]   ),
    .reg_PAD1_b                 (   reg_flop_other_PAD1_b_arr             [2]   ),
    .reg_PAD2_l                 (   reg_flop_other_PAD2_l_arr             [2]   ),
    .reg_PAD2_r                 (   reg_flop_other_PAD2_r_arr             [2]   ),
    .reg_CONV_MODE_full_ch      (   reg_flop_other_CONV_MODE_full_ch_arr  [2]   ),
    .reg_NL_MODE_pool_en        (   reg_flop_other_NL_MODE_pool_en_arr    [2]   ),
    .en_i                       (   en || reg_flop_other_CTRL1_en_arr     [2]   ),
    .nl_col_num_i               (   nl_col_num_flop_other_arr[2]                ),
    .nl_row_num_i               (   nl_row_num_flop_other_arr[2]                    ), 
    .rbm_col_num_pe_i           (   rbm_col_num_pe_flop_other_arr[2]            ), 
    .fm_out_o                   (   fm_out_bm_o[2]                              ), 
    .fm_out_irdy_o              (   fm_out_irdy_bm_o[2]                         ), 
    .fm_out_trdy_i              (   fm_in_trdy_cu_o_8                           ), 
    .fm_out_last_o              (   fm_out_last_bm_o[2]                         ), 
    .fm_out_row_valid_o         (   fm_out_row_valid_bm_o[2]                    ), 
    .fm_out_ch_valid_o          (   fm_out_ch_valid_bm_o[2]                     ), 
    .fm_in_i                    (   fm_out_trunc_o[2]                           ), 
    .fm_in_row_valid_i          (   fm_out_row_valid_trunc_o[2]                 ), 
    .fm_in_irdy_i               (   fm_out_irdy_trunc_o[2]                      ), 
    .fm_in_trdy_o               (   fm_in_trdy_bm_o[2]                          ), 
    .fm_in_last_i               (   fm_out_last_trunc_o[2]                      ), 
    .fm_in_ch_valid_i           (   fm_out_ch_valid_trunc_o[2]                  ), 
    .datapath_finish_i          (   datapath_finish_spad_o[2]                   ), 
    .row_frame_p                (   row_frame_p_trunc_o[2]                      )    
);  

npu_buffer_manager u_bm3(   
    .clk_i                      (   clk                                         ),          
    .rst_n                      (   rst_n                                       ),
    .conv_start_i               (   conv_start_flop_other_arr[3][2]             ),
    .conv_finish_o              (   conv_finish_bm_o[3]                         ),
    .bankA_cs_o                 (   bankA_cs_bm_o[3]                            ),            
    .bankA_we_o                 (   bankA_we_bm_o[3]                            ),
    .bankA_addr_o               (   bankA_addr_bm_o[3]                          ),
    .bankA_data_in_o            (   bankA_data_write_bm_o[3]                    ),
    .bankA_byte_enable_o        (   bankA_byte_enable_bm_o[3]                   ),
    .bankA_data_out_i           (   bankA_data_read_arb_o[3]                    ),
    .bankB_cs_o                 (   bankB_cs_bm_o[3]                            ),
    .bankB_we_o                 (   bankB_we_bm_o[3]                            ),
    .bankB_addr_o               (   bankB_addr_bm_o[3]                          ),
    .bankB_data_in_o            (   bankB_data_write_bm_o[3]                    ),
    .bankB_byte_enable_o        (   bankB_byte_enable_bm_o[3]                   ),
    .bankB_data_out_i           (   bankB_data_read_arb_o[3]                    ),
    .reg_CONV_MODE_mode         (   reg_flop_other_CONV_MODE_mode_arr     [3]   ),
    .reg_CONV_MODE_upsample     (   reg_flop_other_CONV_MODE_upsample_arr [3]   ),
    .reg_FM_ROW_row             (   reg_flop_other_FM_ROW_row_arr         [3]   ),
    .reg_FM_COL_col             (   reg_flop_other_FM_COL_col_arr         [3]   ),
    .reg_FM_ICH_ich             (   reg_flop_other_FM_ICH_ich_arr         [3]   ),
    .reg_FM_OCH_ST_och_st       (   reg_flop_other_FM_OCH_ST_och_st_arr   [3]   ),
    .reg_FM_OCH_ED_och_ed       (   reg_flop_other_FM_OCH_ED_och_ed_arr   [3]   ),
    .reg_CONV_MODE_AB_order     (   reg_flop_other_CONV_MODE_AB_order_arr [3]   ),
    .reg_CONV_MODE_output_bw    (   reg_flop_other_CONV_MODE_output_bw_arr[3]   ),
    .reg_CONV_MODE_input_bw     (   reg_flop_other_CONV_MODE_input_bw_arr [3]   ),
    .reg_MEM_IN1_offset_x       (   reg_flop_other_MEM_IN1_offset_x_arr   [3]   ),
    .reg_MEM_IN1_offset_y       (   reg_flop_other_MEM_IN1_offset_y_arr   [3]   ),
    .reg_MEM_IN2_offset_x       (   reg_flop_other_MEM_IN2_offset_x_arr   [3]   ),
    .reg_MEM_IN2_offset_y       (   reg_flop_other_MEM_IN2_offset_y_arr   [3]   ),
    .reg_MEM_OUT_offset_x       (   reg_flop_other_MEM_OUT_offset_x_arr   [3]   ),
    .reg_MEM_OUT_offset_y       (   reg_flop_other_MEM_OUT_offset_y_arr   [3]   ),
    .reg_CROP_row_st            (   reg_flop_other_CROP_row_st_arr        [3]   ),
    .reg_CROP_col_st            (   reg_flop_other_CROP_col_st_arr        [3]   ),
    .reg_CROP_ROW_row_out       (   reg_flop_other_CROP_ROW_row_out_arr   [3]   ),
    .reg_CROP_COL_col_out       (   reg_flop_other_CROP_COL_col_out_arr   [3]   ),
    .reg_PAD1_t                 (   reg_flop_other_PAD1_t_arr             [3]   ),
    .reg_PAD1_b                 (   reg_flop_other_PAD1_b_arr             [3]   ),
    .reg_PAD2_l                 (   reg_flop_other_PAD2_l_arr             [3]   ),
    .reg_PAD2_r                 (   reg_flop_other_PAD2_r_arr             [3]   ),
    .reg_CONV_MODE_full_ch      (   reg_flop_other_CONV_MODE_full_ch_arr  [3]   ),
    .reg_NL_MODE_pool_en        (   reg_flop_other_NL_MODE_pool_en_arr    [3]   ),
    .en_i                       (   en || reg_flop_other_CTRL1_en_arr     [3]   ),
    .nl_col_num_i               (   nl_col_num_flop_other_arr[3]                ),
    .nl_row_num_i               (   nl_row_num_flop_other_arr[3]                    ), 
    .rbm_col_num_pe_i           (   rbm_col_num_pe_flop_other_arr[3]            ), 
    .fm_out_o                   (   fm_out_bm_o[3]                              ), 
    .fm_out_irdy_o              (   fm_out_irdy_bm_o[3]                         ), 
    .fm_out_trdy_i              (   fm_in_trdy_cu_o_12                          ), 
    .fm_out_last_o              (   fm_out_last_bm_o[3]                         ), 
    .fm_out_row_valid_o         (   fm_out_row_valid_bm_o[3]                    ), 
    .fm_out_ch_valid_o          (   fm_out_ch_valid_bm_o[3]                     ), 
    .fm_in_i                    (   fm_out_trunc_o[3]                           ), 
    .fm_in_row_valid_i          (   fm_out_row_valid_trunc_o[3]                 ), 
    .fm_in_irdy_i               (   fm_out_irdy_trunc_o[3]                      ), 
    .fm_in_trdy_o               (   fm_in_trdy_bm_o[3]                          ), 
    .fm_in_last_i               (   fm_out_last_trunc_o[3]                      ), 
    .fm_in_ch_valid_i           (   fm_out_ch_valid_trunc_o[3]                  ), 
    .datapath_finish_i          (   datapath_finish_spad_o[3]                   ), 
    .row_frame_p                (   row_frame_p_trunc_o[3]                      )    
);  

npu_ram_arbiter u_arb0( 
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .cs_psum                    (   cs_spad_o[0]                            ),
    .byte_en_psum               (   byte_en_spad_o[0]                       ),
    .addr_psum_wr               (   addr_spad_o[0]                          ),
    .we_en_psum                 (   we_spad_o[0]                            ),
    .data_psum_w                (   data_w_spad_o[0]                        ),
    .data_psum_r                (   data_r_arb_o[0]                         ),
    .data_psum_trdy_o           (   data_trdy_arb_o[0]                      ),
    .bm_bankA_cs_i              (   bankA_cs_bm_o[0]                        ),
    .bm_bankA_we_i              (   bankA_we_bm_o[0]                        ),
    .bm_bankA_addr_i            (   bankA_addr_bm_o[0]                      ),
    .bm_bankA_data_in_i         (   bankA_data_write_bm_o[0]                ),
    .bm_bankA_byte_enable_i     (   bankA_byte_enable_bm_o[0]               ),
    .bm_bankA_data_out_o        (   bankA_data_read_arb_o[0]                ),
    .bm_bankB_cs_i              (   bankB_cs_bm_o[0]                        ),
    .bm_bankB_we_i              (   bankB_we_bm_o[0]                        ),
    .bm_bankB_addr_i            (   bankB_addr_bm_o[0]                      ),
    .bm_bankB_data_in_i         (   bankB_data_write_bm_o[0]                ),
    .bm_bankB_byte_enable_i     (   bankB_byte_enable_bm_o[0]               ),
    .bm_bankB_data_out_o        (   bankB_data_read_arb_o[0]                ),
    .sram_bankA_cs_o            (   bankA_cs_arb_o[0]                       ),
    .sram_bankA_byte_enable_o   (   bankA_byte_enable_arb_o[0]              ),
    .sram_bankA_we_o            (   bankA_we_arb_o[0]                       ),
    .sram_bankA_addr_o          (   bankA_addr_arb_o[0]                     ),
    .sram_bankA_data_in_o       (   bankA_data_write_arb_o[0]               ),
    .sram_bankA_data_out_i      (   bankA_data_read_sram_o[0]               ),
    .sram_bankB_cs_o            (   bankB_cs_arb_o[0]                       ),
    .sram_bankB_byte_enable_o   (   bankB_byte_enable_arb_o[0]              ),
    .sram_bankB_we_o            (   bankB_we_arb_o[0]                       ),
    .sram_bankB_addr_o          (   bankB_addr_arb_o[0]                     ),
    .sram_bankB_data_in_o       (   bankB_data_write_arb_o[0]               ),
    .sram_bankB_data_out_i      (   bankB_data_read_sram_o[0]               ),
    .reg_CONV_MODE_AB_order     (   reg_flop_other_CONV_MODE_AB_order_arr[0])
);      

npu_ram_arbiter u_arb1(     
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .cs_psum                    (   cs_spad_o[1]                            ),
    .byte_en_psum               (   byte_en_spad_o[1]                       ),
    .addr_psum_wr               (   addr_spad_o[1]                          ),
    .we_en_psum                 (   we_spad_o[1]                            ),
    .data_psum_w                (   data_w_spad_o[1]                        ),
    .data_psum_r                (   data_r_arb_o[1]                         ),
    .data_psum_trdy_o           (   data_trdy_arb_o[1]                      ),
    .bm_bankA_cs_i              (   bankA_cs_bm_o[1]                        ),
    .bm_bankA_we_i              (   bankA_we_bm_o[1]                        ),
    .bm_bankA_addr_i            (   bankA_addr_bm_o[1]                      ),
    .bm_bankA_data_in_i         (   bankA_data_write_bm_o[1]                ),
    .bm_bankA_byte_enable_i     (   bankA_byte_enable_bm_o[1]               ),
    .bm_bankA_data_out_o        (   bankA_data_read_arb_o[1]                ),
    .bm_bankB_cs_i              (   bankB_cs_bm_o[1]                        ),
    .bm_bankB_we_i              (   bankB_we_bm_o[1]                        ),
    .bm_bankB_addr_i            (   bankB_addr_bm_o[1]                      ),
    .bm_bankB_data_in_i         (   bankB_data_write_bm_o[1]                ),
    .bm_bankB_byte_enable_i     (   bankB_byte_enable_bm_o[1]               ),
    .bm_bankB_data_out_o        (   bankB_data_read_arb_o[1]                ),
    .sram_bankA_cs_o            (   bankA_cs_arb_o[1]                       ),
    .sram_bankA_byte_enable_o   (   bankA_byte_enable_arb_o[1]              ),
    .sram_bankA_we_o            (   bankA_we_arb_o[1]                       ),
    .sram_bankA_addr_o          (   bankA_addr_arb_o[1]                     ),
    .sram_bankA_data_in_o       (   bankA_data_write_arb_o[1]               ),
    .sram_bankA_data_out_i      (   bankA_data_read_sram_o[1]               ),
    .sram_bankB_cs_o            (   bankB_cs_arb_o[1]                       ),
    .sram_bankB_byte_enable_o   (   bankB_byte_enable_arb_o[1]              ),
    .sram_bankB_we_o            (   bankB_we_arb_o[1]                       ),
    .sram_bankB_addr_o          (   bankB_addr_arb_o[1]                     ),
    .sram_bankB_data_in_o       (   bankB_data_write_arb_o[1]               ),
    .sram_bankB_data_out_i      (   bankB_data_read_sram_o[1]               ),
    .reg_CONV_MODE_AB_order     (   reg_flop_other_CONV_MODE_AB_order_arr[1])
);      

npu_ram_arbiter u_arb2(     
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .cs_psum                    (   cs_spad_o[2]                            ),
    .byte_en_psum               (   byte_en_spad_o[2]                       ),
    .addr_psum_wr               (   addr_spad_o[2]                          ),
    .we_en_psum                 (   we_spad_o[2]                            ),
    .data_psum_w                (   data_w_spad_o[2]                        ),
    .data_psum_r                (   data_r_arb_o[2]                         ),
    .data_psum_trdy_o           (   data_trdy_arb_o[2]                      ),
    .bm_bankA_cs_i              (   bankA_cs_bm_o[2]                        ),
    .bm_bankA_we_i              (   bankA_we_bm_o[2]                        ),
    .bm_bankA_addr_i            (   bankA_addr_bm_o[2]                      ),
    .bm_bankA_data_in_i         (   bankA_data_write_bm_o[2]                ),
    .bm_bankA_byte_enable_i     (   bankA_byte_enable_bm_o[2]               ),
    .bm_bankA_data_out_o        (   bankA_data_read_arb_o[2]                ),
    .bm_bankB_cs_i              (   bankB_cs_bm_o[2]                        ),
    .bm_bankB_we_i              (   bankB_we_bm_o[2]                        ),
    .bm_bankB_addr_i            (   bankB_addr_bm_o[2]                      ),
    .bm_bankB_data_in_i         (   bankB_data_write_bm_o[2]                ),
    .bm_bankB_byte_enable_i     (   bankB_byte_enable_bm_o[2]               ),
    .bm_bankB_data_out_o        (   bankB_data_read_arb_o[2]                ),
    .sram_bankA_cs_o            (   bankA_cs_arb_o[2]                       ),
    .sram_bankA_byte_enable_o   (   bankA_byte_enable_arb_o[2]              ),
    .sram_bankA_we_o            (   bankA_we_arb_o[2]                       ),
    .sram_bankA_addr_o          (   bankA_addr_arb_o[2]                     ),
    .sram_bankA_data_in_o       (   bankA_data_write_arb_o[2]               ),
    .sram_bankA_data_out_i      (   bankA_data_read_sram_o[2]               ),
    .sram_bankB_cs_o            (   bankB_cs_arb_o[2]                       ),
    .sram_bankB_byte_enable_o   (   bankB_byte_enable_arb_o[2]              ),
    .sram_bankB_we_o            (   bankB_we_arb_o[2]                       ),
    .sram_bankB_addr_o          (   bankB_addr_arb_o[2]                     ),
    .sram_bankB_data_in_o       (   bankB_data_write_arb_o[2]               ),
    .sram_bankB_data_out_i      (   bankB_data_read_sram_o[2]               ),
    .reg_CONV_MODE_AB_order     (   reg_flop_other_CONV_MODE_AB_order_arr[2])
);      

npu_ram_arbiter u_arb3(     
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .cs_psum                    (   cs_spad_o[3]                            ),
    .byte_en_psum               (   byte_en_spad_o[3]                       ),
    .addr_psum_wr               (   addr_spad_o[3]                          ),
    .we_en_psum                 (   we_spad_o[3]                            ),
    .data_psum_w                (   data_w_spad_o[3]                        ),
    .data_psum_r                (   data_r_arb_o[3]                         ),
    .data_psum_trdy_o           (   data_trdy_arb_o[3]                      ),
    .bm_bankA_cs_i              (   bankA_cs_bm_o[3]                        ),
    .bm_bankA_we_i              (   bankA_we_bm_o[3]                        ),
    .bm_bankA_addr_i            (   bankA_addr_bm_o[3]                      ),
    .bm_bankA_data_in_i         (   bankA_data_write_bm_o[3]                ),
    .bm_bankA_byte_enable_i     (   bankA_byte_enable_bm_o[3]               ),
    .bm_bankA_data_out_o        (   bankA_data_read_arb_o[3]                ),
    .bm_bankB_cs_i              (   bankB_cs_bm_o[3]                        ),
    .bm_bankB_we_i              (   bankB_we_bm_o[3]                        ),
    .bm_bankB_addr_i            (   bankB_addr_bm_o[3]                      ),
    .bm_bankB_data_in_i         (   bankB_data_write_bm_o[3]                ),
    .bm_bankB_byte_enable_i     (   bankB_byte_enable_bm_o[3]               ),
    .bm_bankB_data_out_o        (   bankB_data_read_arb_o[3]                ),
    .sram_bankA_cs_o            (   bankA_cs_arb_o[3]                       ),
    .sram_bankA_byte_enable_o   (   bankA_byte_enable_arb_o[3]              ),
    .sram_bankA_we_o            (   bankA_we_arb_o[3]                       ),
    .sram_bankA_addr_o          (   bankA_addr_arb_o[3]                     ),
    .sram_bankA_data_in_o       (   bankA_data_write_arb_o[3]               ),
    .sram_bankA_data_out_i      (   bankA_data_read_sram_o[3]               ),
    .sram_bankB_cs_o            (   bankB_cs_arb_o[3]                       ),
    .sram_bankB_byte_enable_o   (   bankB_byte_enable_arb_o[3]              ),
    .sram_bankB_we_o            (   bankB_we_arb_o[3]                       ),
    .sram_bankB_addr_o          (   bankB_addr_arb_o[3]                     ),
    .sram_bankB_data_in_o       (   bankB_data_write_arb_o[3]               ),
    .sram_bankB_data_out_i      (   bankB_data_read_sram_o[3]               ),
    .reg_CONV_MODE_AB_order     (   reg_flop_other_CONV_MODE_AB_order_arr[3])
);      

npu_buffer u_bf0(       
    .clk                        (   clk                                     ),
    .rstn                       (   rst_n                                   ),
    .en                         (   en || reg_flop_other_CTRL1_en_arr[0]    ),
    .sel_cpu_npu                (   sel_cpu_npu                             ),
    .A_bm_cs                    (   bankA_cs_arb_o[0]                       ),
    .A_bm_we                    (   bankA_we_arb_o[0]                       ),
    .A_bm_addr                  (   bankA_addr_arb_o[0]                     ),  
    .A_bm_din                   (   bankA_data_write_arb_o[0]               ),
    .A_bm_byte_en               (   bankA_byte_enable_arb_o[0]              ),
    .A_bm_dout                  (   bankA_data_read_sram_o[0]               ),
    .B_bm_cs                    (   bankB_cs_arb_o[0]                       ),
    .B_bm_we                    (   bankB_we_arb_o[0]                       ),
    .B_bm_addr                  (   bankB_addr_arb_o[0]                     ),
    .B_bm_din                   (   bankB_data_write_arb_o[0]               ),
    .B_bm_byte_en               (   bankB_byte_enable_arb_o[0]              ),
    .B_bm_dout                  (   bankB_data_read_sram_o[0]               ),
    .A_dma_cs                   (   bankA_dma_cs[0]                         ),
    .A_dma_we                   (   bankA_dma_en_we[0]                      ),
    .A_dma_addr                 (   bankA_dma_addr[0]                       ),
    .A_dma_din                  (   bankA_dma_data_write[0]                 ),
    .A_dma_byte_en              (   bankA_dma_byte_en[0]                    ),
    .A_dma_dout                 (   bankA_dma_data_read[0]                  ),
    .B_dma_cs                   (   bankB_dma_cs[0]                         ),
    .B_dma_we                   (   bankB_dma_en_we[0]                      ),
    .B_dma_addr                 (   bankB_dma_addr[0]                       ),
    .B_dma_din                  (   bankB_dma_data_write[0]                 ),
    .B_dma_byte_en              (   bankB_dma_byte_en[0]                    ),
    .B_dma_dout                 (   bankB_dma_data_read[0]                  )
);      

npu_buffer u_bf1(       
    .clk                        (   clk                                     ),
    .rstn                       (   rst_n                                   ),
    .en                         (   en || reg_flop_other_CTRL1_en_arr[1]    ),
    .sel_cpu_npu                (   sel_cpu_npu                             ),
    .A_bm_cs                    (   bankA_cs_arb_o[1]                       ),
    .A_bm_we                    (   bankA_we_arb_o[1]                       ),
    .A_bm_addr                  (   bankA_addr_arb_o[1]                     ),  
    .A_bm_din                   (   bankA_data_write_arb_o[1]               ),
    .A_bm_byte_en               (   bankA_byte_enable_arb_o[1]              ),
    .A_bm_dout                  (   bankA_data_read_sram_o[1]               ),
    .B_bm_cs                    (   bankB_cs_arb_o[1]                       ),
    .B_bm_we                    (   bankB_we_arb_o[1]                       ),
    .B_bm_addr                  (   bankB_addr_arb_o[1]                     ),
    .B_bm_din                   (   bankB_data_write_arb_o[1]               ),
    .B_bm_byte_en               (   bankB_byte_enable_arb_o[1]              ),
    .B_bm_dout                  (   bankB_data_read_sram_o[1]               ),
    .A_dma_cs                   (   bankA_dma_cs[1]                         ),
    .A_dma_we                   (   bankA_dma_en_we[1]                      ),
    .A_dma_addr                 (   bankA_dma_addr[1]                       ),
    .A_dma_din                  (   bankA_dma_data_write[1]                 ),
    .A_dma_byte_en              (   bankA_dma_byte_en[1]                    ),
    .A_dma_dout                 (   bankA_dma_data_read[1]                  ),
    .B_dma_cs                   (   bankB_dma_cs[1]                         ),
    .B_dma_we                   (   bankB_dma_en_we[1]                      ),
    .B_dma_addr                 (   bankB_dma_addr[1]                       ),
    .B_dma_din                  (   bankB_dma_data_write[1]                 ),
    .B_dma_byte_en              (   bankB_dma_byte_en[1]                    ),
    .B_dma_dout                 (   bankB_dma_data_read[1]                  )
);      

npu_buffer u_bf2(       
    .clk                        (   clk                                     ),
    .rstn                       (   rst_n                                   ),
    .en                         (   en || reg_flop_other_CTRL1_en_arr[2]    ),
    .sel_cpu_npu                (   sel_cpu_npu                             ),
    .A_bm_cs                    (   bankA_cs_arb_o[2]                       ),
    .A_bm_we                    (   bankA_we_arb_o[2]                       ),
    .A_bm_addr                  (   bankA_addr_arb_o[2]                     ),  
    .A_bm_din                   (   bankA_data_write_arb_o[2]               ),
    .A_bm_byte_en               (   bankA_byte_enable_arb_o[2]              ),
    .A_bm_dout                  (   bankA_data_read_sram_o[2]               ),
    .B_bm_cs                    (   bankB_cs_arb_o[2]                       ),
    .B_bm_we                    (   bankB_we_arb_o[2]                       ),
    .B_bm_addr                  (   bankB_addr_arb_o[2]                     ),
    .B_bm_din                   (   bankB_data_write_arb_o[2]               ),
    .B_bm_byte_en               (   bankB_byte_enable_arb_o[2]              ),
    .B_bm_dout                  (   bankB_data_read_sram_o[2]               ),
    .A_dma_cs                   (   bankA_dma_cs[2]                         ),
    .A_dma_we                   (   bankA_dma_en_we[2]                      ),
    .A_dma_addr                 (   bankA_dma_addr[2]                       ),
    .A_dma_din                  (   bankA_dma_data_write[2]                 ),
    .A_dma_byte_en              (   bankA_dma_byte_en[2]                    ),
    .A_dma_dout                 (   bankA_dma_data_read[2]                  ),
    .B_dma_cs                   (   bankB_dma_cs[2]                         ),
    .B_dma_we                   (   bankB_dma_en_we[2]                      ),
    .B_dma_addr                 (   bankB_dma_addr[2]                       ),
    .B_dma_din                  (   bankB_dma_data_write[2]                 ),
    .B_dma_byte_en              (   bankB_dma_byte_en[2]                    ),
    .B_dma_dout                 (   bankB_dma_data_read[2]                  )
);      

npu_buffer u_bf3(       
    .clk                        (   clk                                     ),
    .rstn                       (   rst_n                                   ),
    .en                         (   en || reg_flop_other_CTRL1_en_arr[3]    ),
    .sel_cpu_npu                (   sel_cpu_npu                             ),
    .A_bm_cs                    (   bankA_cs_arb_o[3]                       ),
    .A_bm_we                    (   bankA_we_arb_o[3]                       ),
    .A_bm_addr                  (   bankA_addr_arb_o[3]                     ),  
    .A_bm_din                   (   bankA_data_write_arb_o[3]               ),
    .A_bm_byte_en               (   bankA_byte_enable_arb_o[3]              ),
    .A_bm_dout                  (   bankA_data_read_sram_o[3]               ),
    .B_bm_cs                    (   bankB_cs_arb_o[3]                       ),
    .B_bm_we                    (   bankB_we_arb_o[3]                       ),
    .B_bm_addr                  (   bankB_addr_arb_o[3]                     ),
    .B_bm_din                   (   bankB_data_write_arb_o[3]               ),
    .B_bm_byte_en               (   bankB_byte_enable_arb_o[3]              ),
    .B_bm_dout                  (   bankB_data_read_sram_o[3]               ),
    .A_dma_cs                   (   bankA_dma_cs[3]                         ),
    .A_dma_we                   (   bankA_dma_en_we[3]                      ),
    .A_dma_addr                 (   bankA_dma_addr[3]                       ),
    .A_dma_din                  (   bankA_dma_data_write[3]                 ),
    .A_dma_byte_en              (   bankA_dma_byte_en[3]                    ),
    .A_dma_dout                 (   bankA_dma_data_read[3]                  ),
    .B_dma_cs                   (   bankB_dma_cs[3]                         ),
    .B_dma_we                   (   bankB_dma_en_we[3]                      ),
    .B_dma_addr                 (   bankB_dma_addr[3]                       ),
    .B_dma_din                  (   bankB_dma_data_write[3]                 ),
    .B_dma_byte_en              (   bankB_dma_byte_en[3]                    ),
    .B_dma_dout                 (   bankB_dma_data_read[3]                  )
);      

npu_cu_top_pd_pipe u_cu0 (      
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[0][2]           ),           
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [0][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [0][2]),
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[0][2]),   
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [0][2]),               
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [0][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[0][2]         ),         
    .conv_dw_en_i               (   1'b1                                    ), 
    .conv_up_en_i               (   1'b1                                    ), 
    .fm_i                       (   fm_out_bm_o[0]                          ),                  
    .fm_in_irdy_i               (   fm_out_irdy_bm_o[0]                     ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_0                       ),          
    .fm_in_last_i               (   fm_out_last_bm_o[0]                     ),          
    .fm_row_valid_i             (   fm_out_row_valid_bm_o[0]                ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_bm_o[0]                 ),        
    .fm_o                       (   fm_out_cu_o_0                           ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_0                      ),
    .fm_out_last_o              (   fm_out_last_cu_o_0                      ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_0                 ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_0                  ),        
    .psum_i                     (   1120'b0                                 ),                
    .psum_in_irdy_i             (   1'b1                                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_0                     ), 
    .psum_in_last_i             (   1'b0                                    ),         
    .psum_o                     (   psum_out_cu_o_0                         ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_0                    ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_4                     ),       
    .psum_out_last_o            (   psum_out_last_cu_o_0                    ),    
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_0               ),   
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_0                ), 
    .weight_load_req_o          (   weight_load_req_o[0]                    ),
    .wt_data_i                  (   wt_data_cu_out[1]                       ),
    .tag_i                      (   2'd0                                    ),
    .wt_data_out                (   wt_data_cu_out[0]                       ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[1]              ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[0]              ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[1]                     ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[0]                     ),
    .path_mode                  (   2'b00                                   ),
    .b_fm_i                     (   b_fm_out_cu_o_4                         ),
    .b_fm_in_irdy_i             (   b_fm_out_irdy_cu_o_4                    ),
    .b_fm_in_trdy_o             (   b_fm_in_trdy_cu_o_0                     ),
    .b_fm_in_last_i             (   b_fm_out_last_cu_o_4                    ),
    .b_fm_row_valid_i           (   b_fm_out_row_valid_cu_o_4               ),
    .b_fm_ich_valid_i           (   b_fm_out_ch_valid_cu_o_4                ),
    // .b_fm_o                     (   b_fm_out_cu_o_0                     ),
    // .b_fm_out_irdy_o            (   b_fm_out_irdy_cu_o_0                ),
    .b_fm_out_trdy_i            (   1'b0                                    ),
    // .b_fm_out_last_o            (   b_fm_out_last_cu_o_0                ),
    // .b_fm_row_valid_o           (   b_fm_out_row_valid_cu_o_0           ),
    // .b_fm_ich_valid_o           (   b_fm_out_ch_valid_cu_o_0            ),
    .r_fm_i                     (   1120'b0                                 ),
    .r_fm_in_irdy_i             (   1'b0                                    ),
    // .r_fm_in_trdy_o             (   r_fm_in_trdy_cu_o_0                 ),
    .r_fm_in_last_i             (   1'b0                                    ),
    .r_fm_row_valid_i           (   8'b0                                    ),
    .r_fm_ich_valid_i           (   4'b0                                    ),
    .r_fm_o                     (   r_fm_out_cu_o_0                         ),
    .r_fm_out_irdy_o            (   r_fm_out_irdy_cu_o_0                    ),
    .r_fm_out_trdy_i            (   fm_in_trdy_spad_o[0]                    ),
    .r_fm_out_last_o            (   r_fm_out_last_cu_o_0                    ),
    .r_fm_row_valid_o           (   r_fm_out_row_valid_cu_o_0               ),
    .r_fm_ich_valid_o           (   r_fm_out_ch_valid_cu_o_0                )
    // .param_req_i                (   param_load_req_trunc_o[0]               ),
    // .param_req_o                (   param_req_o[0]                          )
);      

npu_cu_top_pipe u_cu1 (      
    .clk                        (   clk                                     ),                                                                                                                                                       
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[0][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [0][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [0][2]), 
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[0][2]),      
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [0][2]),
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [0][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[0][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b1                                    ), 
    .fm_i                       (   fm_out_cu_o_0                           ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_0                      ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_1                       ),           
    .fm_in_last_i               (   fm_out_last_cu_o_0                      ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_0                 ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_0                  ),        
    .fm_o                       (   fm_out_cu_o_1                           ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_1                      ),
    .fm_out_last_o              (   fm_out_last_cu_o_1                      ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_1                 ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_1                  ),        
    .psum_i                     (   1120'b0                                 ),                
    .psum_in_irdy_i             (   1'b1                                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_1                     ),  
    .psum_in_last_i             (   1'b0                                    ),        
    .psum_o                     (   psum_out_cu_o_1                         ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_1                    ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_5                     ),       
    .psum_out_last_o            (   psum_out_last_cu_o_1                    ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_1               ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_1                ),      
    .weight_load_req_o          (                                           ),
    .wt_data_i                  (   wt_data_cu_out[2]                       ),
    .tag_i                      (   2'd1                                    ),
    .wt_data_out                (   wt_data_cu_out[1]                       ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[2]              ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[1]              ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[2]                     ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[1]                     )
    // .param_req_i                (   param_req_o[0]                          ),
    // .param_req_o                (   param_req_o[1]                          )
);      

npu_cu_top_pipe u_cu2 (      
    .clk                        (   clk                                     ),                                                                                                                                                       
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[1][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [1][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [1][2]),
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[1][2]),    
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [1][2]),           
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [1][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[1][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b1                                    ), 
    .fm_i                       (   fm_out_cu_o_1                           ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_1                      ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_2                       ),           
    .fm_in_last_i               (   fm_out_last_cu_o_1                      ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_1                 ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_1                  ),        
    .fm_o                       (   fm_out_cu_o_2                           ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_2                      ),
    .fm_out_last_o              (   fm_out_last_cu_o_2                      ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_2                 ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_2                  ),        
    .psum_i                     (   1120'b0                                 ),                
    .psum_in_irdy_i             (   1'b1                                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_2                     ),  
    .psum_in_last_i             (   1'b0                                    ),        
    .psum_o                     (   psum_out_cu_o_2                         ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_2                    ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_6                     ),       
    .psum_out_last_o            (   psum_out_last_cu_o_2                    ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_2               ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_2                ),      
    .weight_load_req_o          (                                           ),
    .wt_data_i                  (   wt_data_cu_out[3]                       ),
    .tag_i                      (   2'd2                                    ),
    .wt_data_out                (   wt_data_cu_out[2]                       ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[3]              ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[2]              ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[3]                     ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[2]                     )
    // .param_req_i                (   param_req_o[1]                          ),
    // .param_req_o                (   param_req_o[2]                          )
);      

npu_cu_top_pipe u_cu3 (      
    .clk                        (   clk                                     ),                                                                                                                                                       
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[1][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [1][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [1][2]), 
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[1][2]),   
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [1][2]),               
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [1][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[1][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b1                                    ), 
    .fm_i                       (   fm_out_cu_o_2                           ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_2                      ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_3                       ),           
    .fm_in_last_i               (   fm_out_last_cu_o_2                      ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_2                 ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_2                  ),        
    .fm_o                       (   fm_out_cu_o_3                           ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_3                      ),
    .fm_out_last_o              (   fm_out_last_cu_o_3                      ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_3                 ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_3                  ),        
    .psum_i                     (   1120'b0                                 ),                
    .psum_in_irdy_i             (   1'b1                                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_3                     ),  
    .psum_in_last_i             (   1'b0                                    ),        
    .psum_o                     (   psum_out_cu_o_3                         ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_3                    ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_7                     ),       
    .psum_out_last_o            (   psum_out_last_cu_o_3                    ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_3               ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_3                ),      
    .weight_load_req_o          (   weight_load_req_o[3]                    ),
    .wt_data_i                  (   pip_fifo_wt_in3[479:0]                  ),
    .tag_i                      (   2'd3                                    ),
    .wt_data_out                (   wt_data_cu_out[3]                       ),
    .wt_ich_group_count_i       (   ctrl_ich_group_count_arr[0]             ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[3]              ),
    .wt_fifo_req_i              (   pip_fifo_req3                           ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[3]                     )
    // .param_req_i                (   param_req_o[2]                          ),
    // .param_req_o                (   param_req_o[3]                          )
);      

npu_cu_top_pd_pipe u_cu4 (      
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[0][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [0][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [0][2]),
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[0][2]),     
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [0][2]),              
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [0][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[0][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_bm_o[1]                          ),                  
    .fm_in_irdy_i               (   fm_out_irdy_bm_o[1]                     ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_4                       ),           
    .fm_in_last_i               (   fm_out_last_bm_o[1]                     ),          
    .fm_row_valid_i             (   fm_out_row_valid_bm_o[1]                ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_bm_o[1]                 ),        
    .fm_o                       (   fm_out_cu_o_4                           ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_4                      ),
    .fm_out_last_o              (   fm_out_last_cu_o_4                      ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_4                 ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_4                  ),        
    .psum_i                     (   psum_out_cu_o_0                         ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_0                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_4                     ),   
    .psum_in_last_i             (   psum_out_last_cu_o_0                    ),       
    .psum_o                     (   psum_out_cu_o_4                         ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_4                    ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_8                     ),       
    .psum_out_last_o            (   psum_out_last_cu_o_4                    ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_4               ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_4                ),      
    .weight_load_req_o          (   weight_load_req_o[4]                    ),
    .wt_data_i                  (   wt_data_cu_out[5]                       ),
    .tag_i                      (   2'd0                                    ),
    .wt_data_out                (   wt_data_cu_out[4]                       ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[5]              ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[4]              ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[5]                     ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[4]                     ),
    .path_mode                  (   2'b01                                   ),
    .b_fm_i                     (   b_fm_out_cu_o_8                         ),
    .b_fm_in_irdy_i             (   b_fm_out_irdy_cu_o_8                    ),
    .b_fm_in_trdy_o             (   b_fm_in_trdy_cu_o_4                     ),
    .b_fm_in_last_i             (   b_fm_out_last_cu_o_8                    ),
    .b_fm_row_valid_i           (   b_fm_out_row_valid_cu_o_8               ),
    .b_fm_ich_valid_i           (   b_fm_out_ch_valid_cu_o_8                ),
    .b_fm_o                     (   b_fm_out_cu_o_4                         ),
    .b_fm_out_irdy_o            (   b_fm_out_irdy_cu_o_4                    ),
    .b_fm_out_trdy_i            (   b_fm_in_trdy_cu_o_0                     ),
    .b_fm_out_last_o            (   b_fm_out_last_cu_o_4                    ),
    .b_fm_row_valid_o           (   b_fm_out_row_valid_cu_o_4               ),
    .b_fm_ich_valid_o           (   b_fm_out_ch_valid_cu_o_4                ),
    .r_fm_i                     (   r_fm_out_cu_o_5                         ),
    .r_fm_in_irdy_i             (   r_fm_out_irdy_cu_o_5                    ),
    .r_fm_in_trdy_o             (   r_fm_in_trdy_cu_o_4                     ),
    .r_fm_in_last_i             (   r_fm_out_last_cu_o_5                    ),
    .r_fm_row_valid_i           (   r_fm_out_row_valid_cu_o_5               ),
    .r_fm_ich_valid_i           (   r_fm_out_ch_valid_cu_o_5                ),
    .r_fm_o                     (   r_fm_out_cu_o_4                         ),
    .r_fm_out_irdy_o            (   r_fm_out_irdy_cu_o_4                    ),
    .r_fm_out_trdy_i            (   fm_in_trdy_spad_o[1]                    ),
    .r_fm_out_last_o            (   r_fm_out_last_cu_o_4                    ),
    .r_fm_row_valid_o           (   r_fm_out_row_valid_cu_o_4               ),
    .r_fm_ich_valid_o           (   r_fm_out_ch_valid_cu_o_4                )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);      

npu_cu_top_pd_pipe u_cu5 (      
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[0][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [0][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [0][2]),  
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[0][2]),     
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [0][2]),            
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [0][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[0][2]         ),         
    .conv_dw_en_i               (   1'b1                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_cu_o_4                           ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_4                      ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_5                       ),           
    .fm_in_last_i               (   fm_out_last_cu_o_4                      ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_4                 ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_4                  ),        
    .fm_o                       (   fm_out_cu_o_5                           ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_5                      ),
    .fm_out_last_o              (   fm_out_last_cu_o_5                      ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_5                 ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_5                  ),        
    .psum_i                     (   psum_out_cu_o_1                         ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_1                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_5                     ),
    .psum_in_last_i             (   psum_out_last_cu_o_1                    ),         
    .psum_o                     (   psum_out_cu_o_5                         ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_5                    ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_9                     ),       
    .psum_out_last_o            (   psum_out_last_cu_o_5                    ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_5               ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_5                ),      
    .weight_load_req_o          (                                           ),
    .wt_data_i                  (   wt_data_cu_out[6]                       ),
    .tag_i                      (   2'd1                                    ),
    .wt_data_out                (   wt_data_cu_out[5]                       ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[6]              ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[5]              ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[6]                     ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[5]                     ),
    .path_mode                  (   2'b00                                   ),
    .b_fm_i                     (   b_fm_out_cu_o_9                         ),
    .b_fm_in_irdy_i             (   b_fm_out_irdy_cu_o_9                    ),
    .b_fm_in_trdy_o             (   b_fm_in_trdy_cu_o_5                     ),
    .b_fm_in_last_i             (   b_fm_out_last_cu_o_9                    ),
    .b_fm_row_valid_i           (   b_fm_out_row_valid_cu_o_9               ),
    .b_fm_ich_valid_i           (   b_fm_out_ch_valid_cu_o_9                ),
    // .b_fm_o                     (   b_fm_out_cu_o_5                     ),
    // .b_fm_out_irdy_o            (   b_fm_out_irdy_cu_o_5                ),
    .b_fm_out_trdy_i            (   1'b0                                    ),
    // .b_fm_out_last_o            (   b_fm_out_last_cu_o_5                ),
    // .b_fm_row_valid_o           (   b_fm_out_row_valid_cu_o_5           ),
    // .b_fm_ich_valid_o           (   b_fm_out_ch_valid_cu_o_5            ),
    .r_fm_i                     (   1120'b0                                 ),
    .r_fm_in_irdy_i             (   1'b0                                    ),
    // .r_fm_in_trdy_o             (   r_fm_in_trdy_cu_o_5                 ),
    .r_fm_in_last_i             (   1'b0                                    ),
    .r_fm_row_valid_i           (   8'b0                                    ),
    .r_fm_ich_valid_i           (   4'b0                                    ),
    .r_fm_o                     (   r_fm_out_cu_o_5                         ),
    .r_fm_out_irdy_o            (   r_fm_out_irdy_cu_o_5                    ),
    .r_fm_out_trdy_i            (   r_fm_in_trdy_cu_o_4                     ),
    .r_fm_out_last_o            (   r_fm_out_last_cu_o_5                    ),
    .r_fm_row_valid_o           (   r_fm_out_row_valid_cu_o_5               ),
    .r_fm_ich_valid_o           (   r_fm_out_ch_valid_cu_o_5                )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);  

npu_cu_top_pipe u_cu6 (  
    .clk                        (   clk                                     ),                                                                                                                                                       
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[1][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [1][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [1][2]),  
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[1][2]),  
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [1][2]),               
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [1][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[1][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_cu_o_5                           ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_5                      ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_6                       ),           
    .fm_in_last_i               (   fm_out_last_cu_o_5                      ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_5                 ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_5                  ),        
    .fm_o                       (   fm_out_cu_o_6                           ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_6                      ),
    .fm_out_last_o              (   fm_out_last_cu_o_6                      ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_6                 ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_6                  ),        
    .psum_i                     (   psum_out_cu_o_2                         ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_2                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_6                     ),  
    .psum_in_last_i             (   psum_out_last_cu_o_2                    ),        
    .psum_o                     (   psum_out_cu_o_6                         ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_6                    ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_10                    ),       
    .psum_out_last_o            (   psum_out_last_cu_o_6                    ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_6               ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_6                ),      
    .weight_load_req_o          (                                           ),
    .wt_data_i                  (   wt_data_cu_out[7]                       ),
    .tag_i                      (   2'd2                                    ),
    .wt_data_out                (   wt_data_cu_out[6]                       ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[7]              ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[6]              ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[7]                     ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[6]                     )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);      

npu_cu_top_pipe u_cu7 (      
    .clk                        (   clk                                     ),                                                                                                                                                       
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[1][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [1][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [1][2]), 
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[1][2]),     
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [1][2]),             
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [1][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[1][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_cu_o_6                           ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_6                      ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_7                       ),           
    .fm_in_last_i               (   fm_out_last_cu_o_6                      ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_6                 ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_6                  ),        
    .fm_o                       (   fm_out_cu_o_7                           ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_7                      ),
    .fm_out_last_o              (   fm_out_last_cu_o_7                      ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_7                 ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_7                  ),        
    .psum_i                     (   psum_out_cu_o_3                         ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_3                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_7                     ),  
    .psum_in_last_i             (   psum_out_last_cu_o_3                    ),        
    .psum_o                     (   psum_out_cu_o_7                         ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_7                    ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_11                    ),       
    .psum_out_last_o            (   psum_out_last_cu_o_7                    ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_7               ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_7                ),      
    .weight_load_req_o          (   weight_load_req_o[7]                    ),
    .wt_data_i                  (   pip_fifo_wt_in3[959:480]                ),
    .tag_i                      (   2'd3                                    ),
    .wt_data_out                (   wt_data_cu_out[7]                       ),
    .wt_ich_group_count_i       (   ctrl_ich_group_count_arr[1]             ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[7]              ),
    .wt_fifo_req_i              (   pip_fifo_req3                           ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[7]                     )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);  

npu_cu_top_pd_pipe u_cu8 (  
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[2][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [2][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [2][2]),  
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[2][2]),   
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [2][2]),              
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [2][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[2][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_bm_o[2]                          ),                  
    .fm_in_irdy_i               (   fm_out_irdy_bm_o[2]                     ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_8                       ),           
    .fm_in_last_i               (   fm_out_last_bm_o[2]                     ),          
    .fm_row_valid_i             (   fm_out_row_valid_bm_o[2]                ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_bm_o[2]                 ),        
    .fm_o                       (   fm_out_cu_o_8                           ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_8                      ),
    .fm_out_last_o              (   fm_out_last_cu_o_8                      ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_8                 ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_8                  ),        
    .psum_i                     (   psum_out_cu_o_4                         ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_4                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_8                     ),   
    .psum_in_last_i             (   psum_out_last_cu_o_4                    ),       
    .psum_o                     (   psum_out_cu_o_8                         ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_8                    ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_12                    ),       
    .psum_out_last_o            (   psum_out_last_cu_o_8                    ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_8               ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_8                ),      
    .weight_load_req_o          (   weight_load_req_o[8]                    ),
    .wt_data_i                  (   wt_data_cu_out[9]                       ),
    .tag_i                      (   2'd0                                    ),
    .wt_data_out                (   wt_data_cu_out[8]                       ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[9]              ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[8]              ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[9]                     ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[8]                     ),
    .path_mode                  (   2'b01                                   ),
    .b_fm_i                     (   b_fm_out_cu_o_12                        ),
    .b_fm_in_irdy_i             (   b_fm_out_irdy_cu_o_12                   ),
    .b_fm_in_trdy_o             (   b_fm_in_trdy_cu_o_8                     ),
    .b_fm_in_last_i             (   b_fm_out_last_cu_o_12                   ),
    .b_fm_row_valid_i           (   b_fm_out_row_valid_cu_o_12              ),
    .b_fm_ich_valid_i           (   b_fm_out_ch_valid_cu_o_12               ),
    .b_fm_o                     (   b_fm_out_cu_o_8                         ),
    .b_fm_out_irdy_o            (   b_fm_out_irdy_cu_o_8                    ),
    .b_fm_out_trdy_i            (   b_fm_in_trdy_cu_o_4                     ),
    .b_fm_out_last_o            (   b_fm_out_last_cu_o_8                    ),
    .b_fm_row_valid_o           (   b_fm_out_row_valid_cu_o_8               ),
    .b_fm_ich_valid_o           (   b_fm_out_ch_valid_cu_o_8                ),
    .r_fm_i                     (   r_fm_out_cu_o_9                         ),
    .r_fm_in_irdy_i             (   r_fm_out_irdy_cu_o_9                    ),
    .r_fm_in_trdy_o             (   r_fm_in_trdy_cu_o_8                     ),
    .r_fm_in_last_i             (   r_fm_out_last_cu_o_9                    ),
    .r_fm_row_valid_i           (   r_fm_out_row_valid_cu_o_9               ),
    .r_fm_ich_valid_i           (   r_fm_out_ch_valid_cu_o_9                ),
    .r_fm_o                     (   r_fm_out_cu_o_8                         ),
    .r_fm_out_irdy_o            (   r_fm_out_irdy_cu_o_8                    ),
    .r_fm_out_trdy_i            (   fm_in_trdy_spad_o[2]                    ),
    .r_fm_out_last_o            (   r_fm_out_last_cu_o_8                    ),
    .r_fm_row_valid_o           (   r_fm_out_row_valid_cu_o_8               ),
    .r_fm_ich_valid_o           (   r_fm_out_ch_valid_cu_o_8                )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);  

npu_cu_top_pd_pipe u_cu9 (  
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[2][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [2][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [2][2]),
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[2][2]),     
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [2][2]),              
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [2][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[2][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_cu_o_8                           ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_8                      ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_9                       ),           
    .fm_in_last_i               (   fm_out_last_cu_o_8                      ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_8                 ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_8                  ),        
    .fm_o                       (   fm_out_cu_o_9                           ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_9                      ),
    .fm_out_last_o              (   fm_out_last_cu_o_9                      ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_9                 ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_9                  ),        
    .psum_i                     (   psum_out_cu_o_5                         ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_5                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_9                     ),   
    .psum_in_last_i             (   psum_out_last_cu_o_5                    ),       
    .psum_o                     (   psum_out_cu_o_9                         ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_9                    ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_13                    ),       
    .psum_out_last_o            (   psum_out_last_cu_o_9                    ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_9               ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_9                ),      
    .weight_load_req_o          (                                           ),
    .wt_data_i                  (   wt_data_cu_out[10]                      ),
    .tag_i                      (   2'd1                                    ),
    .wt_data_out                (   wt_data_cu_out[9]                       ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[10]             ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[9]              ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[10]                    ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[9]                     ),
    .path_mode                  (   2'b01                                   ),
    .b_fm_i                     (   b_fm_out_cu_o_13                        ),
    .b_fm_in_irdy_i             (   b_fm_out_irdy_cu_o_13                   ),
    .b_fm_in_trdy_o             (   b_fm_in_trdy_cu_o_9                     ),
    .b_fm_in_last_i             (   b_fm_out_last_cu_o_13                   ),
    .b_fm_row_valid_i           (   b_fm_out_row_valid_cu_o_13              ),
    .b_fm_ich_valid_i           (   b_fm_out_ch_valid_cu_o_13               ),
    .b_fm_o                     (   b_fm_out_cu_o_9                         ),
    .b_fm_out_irdy_o            (   b_fm_out_irdy_cu_o_9                    ),
    .b_fm_out_trdy_i            (   b_fm_in_trdy_cu_o_5                     ),
    .b_fm_out_last_o            (   b_fm_out_last_cu_o_9                    ),
    .b_fm_row_valid_o           (   b_fm_out_row_valid_cu_o_9               ),
    .b_fm_ich_valid_o           (   b_fm_out_ch_valid_cu_o_9                ),
    .r_fm_i                     (   r_fm_out_cu_o_10                        ),
    .r_fm_in_irdy_i             (   r_fm_out_irdy_cu_o_10                   ),
    .r_fm_in_trdy_o             (   r_fm_in_trdy_cu_o_9                     ),
    .r_fm_in_last_i             (   r_fm_out_last_cu_o_10                   ),
    .r_fm_row_valid_i           (   r_fm_out_row_valid_cu_o_10              ),
    .r_fm_ich_valid_i           (   r_fm_out_ch_valid_cu_o_10               ),
    .r_fm_o                     (   r_fm_out_cu_o_9                         ),
    .r_fm_out_irdy_o            (   r_fm_out_irdy_cu_o_9                    ),
    .r_fm_out_trdy_i            (   r_fm_in_trdy_cu_o_8                     ),
    .r_fm_out_last_o            (   r_fm_out_last_cu_o_9                    ),
    .r_fm_row_valid_o           (   r_fm_out_row_valid_cu_o_9               ),
    .r_fm_ich_valid_o           (   r_fm_out_ch_valid_cu_o_9                )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);      

npu_cu_top_pd_pipe u_cu10 ( 
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[3][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [3][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [3][2]), 
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[3][2]),   
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [3][2]),               
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [3][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[3][2]         ),         
    .conv_dw_en_i               (   1'b1                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_cu_o_9                           ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_9                      ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_10                      ),           
    .fm_in_last_i               (   fm_out_last_cu_o_9                      ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_9                 ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_9                  ),        
    .fm_o                       (   fm_out_cu_o_10                          ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_10                     ),
    .fm_out_last_o              (   fm_out_last_cu_o_10                     ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_10                ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_10                 ),        
    .psum_i                     (   psum_out_cu_o_6                         ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_6                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_10                    ),
    .psum_in_last_i             (   psum_out_last_cu_o_6                    ),         
    .psum_o                     (   psum_out_cu_o_10                        ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_10                   ),       
    .psum_out_trdy_i            (    psum_in_trdy_cu_o_14                   ),   
    .psum_out_last_o            (   psum_out_last_cu_o_10                   ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_10              ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_10               ),      
    .weight_load_req_o          (                                           ),  
    .wt_data_i                  (   wt_data_cu_out[11]                      ),
    .tag_i                      (   2'd2                                    ),
    .wt_data_out                (   wt_data_cu_out[10]                      ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[11]             ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[10]             ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[11]                    ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[10]                    ),
    .path_mode                  (   2'b00                                   ),
    .b_fm_i                     (   b_fm_out_cu_o_14                        ),
    .b_fm_in_irdy_i             (   b_fm_out_irdy_cu_o_14                   ),
    .b_fm_in_trdy_o             (   b_fm_in_trdy_cu_o_10                    ),
    .b_fm_in_last_i             (   b_fm_out_last_cu_o_14                   ),
    .b_fm_row_valid_i           (   b_fm_out_row_valid_cu_o_14              ),
    .b_fm_ich_valid_i           (   b_fm_out_ch_valid_cu_o_14               ),
    // .b_fm_o                     (   b_fm_out_cu_o_10                    ),
    // .b_fm_out_irdy_o            (   b_fm_out_irdy_cu_o_10               ),
    .b_fm_out_trdy_i            (   1'b0                                    ),
    // .b_fm_out_last_o            (   b_fm_out_last_cu_o_10               ),
    // .b_fm_row_valid_o           (   b_fm_out_row_valid_cu_o_10          ),
    // .b_fm_ich_valid_o           (   b_fm_out_ch_valid_cu_o_10           ),
    .r_fm_i                     (   1120'b0                                 ),
    .r_fm_in_irdy_i             (   1'b0                                    ),
    // .r_fm_in_trdy_o             (   r_fm_in_trdy_cu_o_10                ),
    .r_fm_in_last_i             (   1'b0                                    ),
    .r_fm_row_valid_i           (   8'b0                                    ),
    .r_fm_ich_valid_i           (   4'b0                                    ),
    .r_fm_o                     (   r_fm_out_cu_o_10                        ),
    .r_fm_out_irdy_o            (   r_fm_out_irdy_cu_o_10                   ),
    .r_fm_out_trdy_i            (   r_fm_in_trdy_cu_o_9                     ),
    .r_fm_out_last_o            (   r_fm_out_last_cu_o_10                   ),
    .r_fm_row_valid_o           (   r_fm_out_row_valid_cu_o_10              ),
    .r_fm_ich_valid_o           (   r_fm_out_ch_valid_cu_o_10               )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);  

npu_cu_top_pipe u_cu11 ( 
    .clk                        (   clk                                     ),                                                                                                                                                       
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[3][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [3][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [3][2]), 
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[3][2]),    
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [3][2]),              
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [3][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[3][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_cu_o_10                          ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_10                     ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_11                      ),           
    .fm_in_last_i               (   fm_out_last_cu_o_10                     ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_10                ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_10                 ),        
    .fm_o                       (   fm_out_cu_o_11                          ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_11                     ),
    .fm_out_last_o              (   fm_out_last_cu_o_11                     ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_11                ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_11                 ),        
    .psum_i                     (   psum_out_cu_o_7                         ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_7                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_11                    ),  
    .psum_in_last_i             (   psum_out_last_cu_o_7                    ),        
    .psum_o                     (   psum_out_cu_o_11                        ),                
    .psum_out_irdy_o            (   psum_out_irdy_cu_o_11                   ),       
    .psum_out_trdy_i            (   psum_in_trdy_cu_o_15                    ),       
    .psum_out_last_o            (   psum_out_last_cu_o_11                   ),
    .psum_row_valid_o           (   psum_out_row_valid_cu_o_11              ),      
    .psum_och_valid_o           (   psum_out_ch_valid_cu_o_11               ),      
    .weight_load_req_o          (   weight_load_req_o[11]                   ),
    .wt_data_i                  (   pip_fifo_wt_in3[1439:960]               ),
    .tag_i                      (   2'd3                                    ),
    .wt_data_out                (   wt_data_cu_out[11]                      ),
    .wt_ich_group_count_i       (   ctrl_ich_group_count_arr[2]             ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[11]             ),
    .wt_fifo_req_i              (   pip_fifo_req3                           ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[11]                    )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);  

npu_cu_top_pd_pipe u_cu12 ( 
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[2][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [2][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [2][2]),
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[2][2]),          
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [2][2]),         
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [2][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[2][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_bm_o[3]                          ),                  
    .fm_in_irdy_i               (   fm_out_irdy_bm_o[3]                     ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_12                      ),           
    .fm_in_last_i               (   fm_out_last_bm_o[3]                     ),          
    .fm_row_valid_i             (   fm_out_row_valid_bm_o[3]                ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_bm_o[3]                 ),        
    .fm_o                       (   fm_out_cu_o_12                          ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_12                     ),
    .fm_out_last_o              (   fm_out_last_cu_o_12                     ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_12                ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_12                 ),        
    .psum_i                     (   psum_out_cu_o_8                         ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_8                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_12                    ),   
    .psum_in_last_i             (   psum_out_last_cu_o_8                    ),       
    // .psum_o                     (                                       ),                
    // .psum_out_irdy_o            (                                       ),       
    .psum_out_trdy_i            (  1'b0                                     ),       
    // .psum_out_last_o            (                                       ),
    // .psum_row_valid_o           (                                       ),      
    // .psum_och_valid_o           (                                       ),
    .weight_load_req_o          (   weight_load_req_o[12]                   ),      

    .wt_data_i                  (   wt_data_cu_out[13]                      ),
    .tag_i                      (   2'd0                                    ),
    .wt_data_out                (   wt_data_cu_out[12]                      ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[13]             ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[12]             ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[13]                    ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[12]                    ),
    .path_mode                  (   2'b10                                   ),

    .b_fm_i                     (   1120'b0                                 ),
    .b_fm_in_irdy_i             (   1'b0                                    ),
    // .b_fm_in_trdy_o             (                                       ),
    .b_fm_in_last_i             (   1'b0                                    ),
    .b_fm_row_valid_i           (   8'b0                                    ),
    .b_fm_ich_valid_i           (   4'b0                                    ),
    .b_fm_o                     (   b_fm_out_cu_o_12                        ),
    .b_fm_out_irdy_o            (   b_fm_out_irdy_cu_o_12                   ),
    .b_fm_out_trdy_i            (   b_fm_in_trdy_cu_o_8                     ),
    .b_fm_out_last_o            (   b_fm_out_last_cu_o_12                   ),
    .b_fm_row_valid_o           (   b_fm_out_row_valid_cu_o_12              ),
    .b_fm_ich_valid_o           (   b_fm_out_ch_valid_cu_o_12               ),
    .r_fm_i                     (   r_fm_out_cu_o_13                        ),
    .r_fm_in_irdy_i             (   r_fm_out_irdy_cu_o_13                   ),
    .r_fm_in_trdy_o             (   r_fm_in_trdy_cu_o_12                    ),
    .r_fm_in_last_i             (   r_fm_out_last_cu_o_13                   ),
    .r_fm_row_valid_i           (   r_fm_out_row_valid_cu_o_13              ),
    .r_fm_ich_valid_i           (   r_fm_out_ch_valid_cu_o_13               ),
    .r_fm_o                     (   r_fm_out_cu_o_12                        ),
    .r_fm_out_irdy_o            (   r_fm_out_irdy_cu_o_12                   ),
    .r_fm_out_trdy_i            (   fm_in_trdy_spad_o[3]                    ),
    .r_fm_out_last_o            (   r_fm_out_last_cu_o_12                   ),
    .r_fm_row_valid_o           (   r_fm_out_row_valid_cu_o_12              ),
    .r_fm_ich_valid_o           (   r_fm_out_ch_valid_cu_o_12               )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);  

npu_cu_top_pd_pipe u_cu13 ( 
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[2][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [2][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [2][2]), 
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[2][2]),           
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [2][2]),       
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [2][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[2][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_cu_o_12                          ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_12                     ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_13                      ),           
    .fm_in_last_i               (   fm_out_last_cu_o_12                     ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_12                ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_12                 ),        
    .fm_o                       (   fm_out_cu_o_13                          ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_13                     ),
    .fm_out_last_o              (   fm_out_last_cu_o_13                     ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_13                ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_13                 ),        
    .psum_i                     (   psum_out_cu_o_9                         ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_9                    ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_13                    ),   
    .psum_in_last_i             (   psum_out_last_cu_o_9                    ),       
    // .psum_o                     (                                       ),                
    // .psum_out_irdy_o            (                                       ),       
    .psum_out_trdy_i            (   1'b0                                    ),       
    // .psum_out_last_o            (                                       ),
    // .psum_row_valid_o           (                                       ),      
    // .psum_och_valid_o           (                                       ),      
    .weight_load_req_o          (                                           ),
    .wt_data_i                  (   wt_data_cu_out[14]                      ),
    .tag_i                      (   2'd1                                    ),
    .wt_data_out                (   wt_data_cu_out[13]                      ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[14]             ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[13]             ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[14]                    ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[13]                    ),
    .path_mode                  (   2'b10                                   ),

    .b_fm_i                     (   1120'b0                                 ),
    .b_fm_in_irdy_i             (   1'b0                                    ),
    // .b_fm_in_trdy_o             (                                       ),
    .b_fm_in_last_i             (   1'b0                                    ),
    .b_fm_row_valid_i           (   8'b0                                    ),
    .b_fm_ich_valid_i           (   4'b0                                    ),
    .b_fm_o                     (   b_fm_out_cu_o_13                        ),
    .b_fm_out_irdy_o            (   b_fm_out_irdy_cu_o_13                   ),
    .b_fm_out_trdy_i            (   b_fm_in_trdy_cu_o_9                     ),
    .b_fm_out_last_o            (   b_fm_out_last_cu_o_13                   ),
    .b_fm_row_valid_o           (   b_fm_out_row_valid_cu_o_13              ),
    .b_fm_ich_valid_o           (   b_fm_out_ch_valid_cu_o_13               ),
    .r_fm_i                     (   r_fm_out_cu_o_14                        ),
    .r_fm_in_irdy_i             (   r_fm_out_irdy_cu_o_14                   ),
    .r_fm_in_trdy_o             (   r_fm_in_trdy_cu_o_13                    ),
    .r_fm_in_last_i             (   r_fm_out_last_cu_o_14                   ),
    .r_fm_row_valid_i           (   r_fm_out_row_valid_cu_o_14              ),
    .r_fm_ich_valid_i           (   r_fm_out_ch_valid_cu_o_14               ),
    .r_fm_o                     (   r_fm_out_cu_o_13                        ),
    .r_fm_out_irdy_o            (   r_fm_out_irdy_cu_o_13                   ),
    .r_fm_out_trdy_i            (   r_fm_in_trdy_cu_o_12                    ),
    .r_fm_out_last_o            (   r_fm_out_last_cu_o_13                   ),
    .r_fm_row_valid_o           (   r_fm_out_row_valid_cu_o_13              ),
    .r_fm_ich_valid_o           (   r_fm_out_ch_valid_cu_o_13               )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);  

npu_cu_top_pd_pipe u_cu14 ( 
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[3][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [3][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [3][2]),
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[3][2]),       
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [3][2]),            
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [3][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[3][2]         ),         
    .conv_dw_en_i               (   1'b0                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_cu_o_13                          ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_13                     ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_14                      ),           
    .fm_in_last_i               (   fm_out_last_cu_o_13                     ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_13                ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_13                 ),        
    .fm_o                       (   fm_out_cu_o_14                          ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_14                     ),
    .fm_out_last_o              (   fm_out_last_cu_o_14                     ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_14                ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_14                 ),        
    .psum_i                     (   psum_out_cu_o_10                        ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_10                   ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_14                    ),   
    .psum_in_last_i             (   psum_out_last_cu_o_10                   ),       
    // .psum_o                     (                                       ),                
    // .psum_out_irdy_o            (                                       ),       
    .psum_out_trdy_i            (   1'b0                                    ),       
    // .psum_out_last_o            (                                       ),
    // .psum_row_valid_o           (                                       ),      
    // .psum_och_valid_o           (                                       ),      
    .weight_load_req_o          (                                           ),
    .wt_data_i                  (   wt_data_cu_out[15]                      ),
    .tag_i                      (   2'd2                                    ),
    .wt_data_out                (   wt_data_cu_out[14]                      ),
    .wt_ich_group_count_i       (   wt_ich_group_count_cu_o[15]             ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[14]             ),
    .wt_fifo_req_i              (   wt_fifo_req_cu_o[15]                    ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[14]                    ),
    .path_mode                  (   2'b10                                   ),
    .b_fm_i                     (   1120'b0                                 ),
    .b_fm_in_irdy_i             (   1'b0                                    ),
    // .b_fm_in_trdy_o             (                                       ),
    .b_fm_in_last_i             (   1'b0                                    ),
    .b_fm_row_valid_i           (   8'b0                                    ),
    .b_fm_ich_valid_i           (   4'b0                                    ),
    .b_fm_o                     (   b_fm_out_cu_o_14                        ),
    .b_fm_out_irdy_o            (   b_fm_out_irdy_cu_o_14                   ),
    .b_fm_out_trdy_i            (   b_fm_in_trdy_cu_o_10                    ),
    .b_fm_out_last_o            (   b_fm_out_last_cu_o_14                   ),
    .b_fm_row_valid_o           (   b_fm_out_row_valid_cu_o_14              ),
    .b_fm_ich_valid_o           (   b_fm_out_ch_valid_cu_o_14               ),
    .r_fm_i                     (   r_fm_out_cu_o_15                        ),
    .r_fm_in_irdy_i             (   r_fm_out_irdy_cu_o_15                   ),
    .r_fm_in_trdy_o             (   r_fm_in_trdy_cu_o_14                    ),
    .r_fm_in_last_i             (   r_fm_out_last_cu_o_15                   ),
    .r_fm_row_valid_i           (   r_fm_out_row_valid_cu_o_15              ),
    .r_fm_ich_valid_i           (   r_fm_out_ch_valid_cu_o_15               ),
    .r_fm_o                     (   r_fm_out_cu_o_14                        ),
    .r_fm_out_irdy_o            (   r_fm_out_irdy_cu_o_14                   ),
    .r_fm_out_trdy_i            (   r_fm_in_trdy_cu_o_13                    ),
    .r_fm_out_last_o            (   r_fm_out_last_cu_o_14                   ),
    .r_fm_row_valid_o           (   r_fm_out_row_valid_cu_o_14              ),
    .r_fm_ich_valid_o           (   r_fm_out_ch_valid_cu_o_14               )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);  

npu_cu_top_pd_pipe u_cu15 ( 
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .conv_finish_i              (   conv_finish_flop_cu_arr[3][2]           ),
    .npu_en                     (   en || reg_flop_cu_CTRL1_en_arr    [3][2]),
    .mode_i                     (   reg_flop_cu_CONV_MODE_mode_arr    [3][2]), 
    .input_bw_i                 (   reg_flop_cu_CONV_MODE_input_bw_arr[3][2]),    
    .pool_en_i                  (   reg_flop_cu_NL_MODE_pool_en_arr   [3][2]),              
    .trim_i                     (   reg_flop_cu_CONV_MODE_trim_arr    [3][2]),                  
    .row_frame_num_i            (   row_frame_num_flop_cu_arr[3][2]         ),         
    .conv_dw_en_i               (   1'b1                                    ), 
    .conv_up_en_i               (   1'b0                                    ), 
    .fm_i                       (   fm_out_cu_o_14                          ),                  
    .fm_in_irdy_i               (   fm_out_irdy_cu_o_14                     ),          
    .fm_in_trdy_o               (   fm_in_trdy_cu_o_15                      ),           
    .fm_in_last_i               (   fm_out_last_cu_o_14                     ),          
    .fm_row_valid_i             (   fm_out_row_valid_cu_o_14                ),        
    .fm_ich_valid_i             (   fm_out_ch_valid_cu_o_14                 ),        
    .fm_o                       (   fm_out_cu_o_15                          ),
    .fm_out_irdy_o              (   fm_out_irdy_cu_o_15                     ),
    .fm_out_last_o              (   fm_out_last_cu_o_15                     ),         
    .fm_row_valid_o             (   fm_out_row_valid_cu_o_15                ),        
    .fm_ich_valid_o             (   fm_out_ch_valid_cu_o_15                 ),        
    .psum_i                     (   psum_out_cu_o_11                        ),                
    .psum_in_irdy_i             (   psum_out_irdy_cu_o_11                   ),        
    .psum_in_trdy_o             (   psum_in_trdy_cu_o_15                    ),
    .psum_in_last_i             (   psum_out_last_cu_o_11                   ),         
    // .psum_o                     (                                       ),                
    // .psum_out_irdy_o            (                                       ),       
    .psum_out_trdy_i            (   1'b0                                    ),       
    // .psum_out_last_o            (                                       ),
    // .psum_row_valid_o           (                                       ),      
    // .psum_och_valid_o           (                                           ),      
    .weight_load_req_o          (   weight_load_req_o[15]                   ),
    .wt_data_i                  (   pip_fifo_wt_in3[1919:1440 ]             ),
    .tag_i                      (   2'd3                                    ),
    .wt_data_out                (   wt_data_cu_out[15]                      ),
    .wt_ich_group_count_i       (   ctrl_ich_group_count_arr[3]             ),
    .wt_ich_group_count_o       (   wt_ich_group_count_cu_o[15]             ),
    .wt_fifo_req_i              (   pip_fifo_req3                           ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o[15]                    ),
    .path_mode                  (   2'b11                                   ),
    .b_fm_i                     (   1120'b0                                 ),
    .b_fm_in_irdy_i             (   1'b0                                    ),
    // .b_fm_in_trdy_o             (                                       ),
    .b_fm_in_last_i             (   1'b0                                    ),
    .b_fm_row_valid_i           (   8'b0                                    ),
    .b_fm_ich_valid_i           (   4'b0                                    ),
    // .b_fm_o                     (                                       ),
    // .b_fm_out_irdy_o            (                                       ),
    .b_fm_out_trdy_i            (   1'b0                                    ),
    // .b_fm_out_last_o            (                                       ),
    // .b_fm_row_valid_o           (                                       ),
    // .b_fm_ich_valid_o           (                                       ),
    .r_fm_i                     (   1120'b0                                 ),
    .r_fm_in_irdy_i             (   1'b0                                    ),
    // .r_fm_in_trdy_o             (   r_fm_in_trdy_cu_o_15                ),
    .r_fm_in_last_i             (   1'b0                                    ),
    .r_fm_row_valid_i           (   8'b0                                    ),
    .r_fm_ich_valid_i           (   4'b0                                    ),
    .r_fm_o                     (   r_fm_out_cu_o_15                        ),
    .r_fm_out_irdy_o            (   r_fm_out_irdy_cu_o_15                   ),
    .r_fm_out_trdy_i            (   r_fm_in_trdy_cu_o_14                    ),
    .r_fm_out_last_o            (   r_fm_out_last_cu_o_15                   ),
    .r_fm_row_valid_o           (   r_fm_out_row_valid_cu_o_15              ),
    .r_fm_ich_valid_o           (   r_fm_out_ch_valid_cu_o_15               )
    // .param_req_i                (                                           ),
    // .param_req_o                (                                           )
);

npu_scratchpad_pipe u_spad0(
    .clk                        (   clk                                 ),
    .rst_n                      (   rst_n                               ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr [0]   ),
    .trim_i                     (   reg_flop_other_CONV_MODE_trim_arr [0]   ),                 
    .fm_i                       (   r_fm_out_cu_o_0                     ),                 
    .fm_in_last_i               (   r_fm_out_last_cu_o_0                ),         
    .fm_out_last_o_nl           (   fm_out_last_spad_o[0]               ),
    .row_frame_num              (   row_frame_num_flop_other_arr[0]         ),
    .row_col_num                (   psum_col_num_flop_other_arr[0]          ),         
    .fm_ich_num                 (   reg_flop_other_FM_ICH_ich_arr     [0]   ),
    .fm_in_irdy_i               (   r_fm_out_irdy_cu_o_0                ),         
    .fm_in_trdy_o               (   fm_in_trdy_spad_o[0]                ),         
    .fm_out_irdy_o_nl           (   fm_out_irdy_spad_o[0]               ),     
    .fm_out_trdy_i_nl           (   fm_in_trdy_nl_o[0]                  ),  
    .fm_out_trdy_i_arb          (   data_trdy_arb_o[0]                  ),       
    .fm_row_valid_i             (   r_fm_out_row_valid_cu_o_0           ),      // 
    .fm_row_valid_o             (   fm_out_row_valid_spad_o[0]          ),       
    .bias_i                     (   psum_bias[0]                        ),
    .fine_shift_i               (   psum_fine_shift[0]                  ),
    .fm_o                       (   fm_out_spad_o[0]                    ),                 
    .fm_och_valid_o             (   fm_out_ch_valid_spad_o[0]           ),       
    .fm_ich_valid_i             (   r_fm_out_ch_valid_cu_o_0            ),
    .ch_st_i                    (   reg_flop_other_CONV_MODE_ch_st_arr   [0]),                
    .full_ch_i                  (   reg_flop_other_CONV_MODE_full_ch_arr [0]),              
    .datapath_finish_o          (   datapath_finish_spad_o[0]           ),
    .psum_load_req_o            (   psum_load_req[0]                    ),
    .param_rdy                  (   pre_load_param_rdy[0]               ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr   [0] ),
    .conv_finish                (   conv_finish_flop_other_arr[0][1]        ),
    .conv_start_i               (   conv_start_flop_other_arr[0][2]         ),
    .cs_o                       (   cs_spad_o[0]                        ),
    .byte_en_o                  (   byte_en_spad_o[0]                   ),
    .en_we_o                    (   we_spad_o[0]                        ),
    .addr_o                     (   addr_spad_o[0]                      ),
    .data_write_o               (   data_w_spad_o[0]                    ),
    .data_read_i                (   data_r_arb_o[0]                     ),
    .coarse_shift_value         (   psum_coarse_shift[0]                ),
    .offset_x_i                 (   reg_flop_other_MEM_PSM_offset_x_arr[0]  ),
    .offset_y_i                 (   reg_flop_other_MEM_PSM_offset_y_arr[0]  ),
    .count_ch_coarse_o          (   count_ch_coarse[0]                  ),
    .count_ch_fine_o            (   count_ch_fine[0]                    ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr[0]),
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr   [0])
);      

npu_scratchpad_pipe u_spad1(        
    .clk                        (   clk                                 ),
    .rst_n                      (   rst_n                               ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr    [1]),
    .trim_i                     (   reg_flop_other_CONV_MODE_trim_arr    [1]),                 
    .fm_i                       (   r_fm_out_cu_o_4                     ),                 
    .fm_in_last_i               (   r_fm_out_last_cu_o_4                ),         
    .fm_out_last_o_nl           (   fm_out_last_spad_o[1]               ),
    .row_frame_num              (   row_frame_num_flop_other_arr[1]         ),
    .row_col_num                (   psum_col_num_flop_other_arr[1]          ),         
    .fm_ich_num                 (   reg_flop_other_FM_ICH_ich_arr        [1]),
    .fm_in_irdy_i               (   r_fm_out_irdy_cu_o_4                ),         
    .fm_in_trdy_o               (   fm_in_trdy_spad_o[1]                ),         
    .fm_out_irdy_o_nl           (   fm_out_irdy_spad_o[1]               ),     
    .fm_out_trdy_i_nl           (   fm_in_trdy_nl_o[1]                  ),  
    .fm_out_trdy_i_arb          (   data_trdy_arb_o[1]                  ),       
    .fm_row_valid_i             (   r_fm_out_row_valid_cu_o_4           ),      // 
    .fm_row_valid_o             (   fm_out_row_valid_spad_o[1]          ),      
    .bias_i                     (   psum_bias[1]                        ),
    .fine_shift_i               (   psum_fine_shift[1]                  ),
    .fm_o                       (   fm_out_spad_o[1]                    ),                 
    .fm_och_valid_o             (   fm_out_ch_valid_spad_o[1]           ),       
    .fm_ich_valid_i             (   r_fm_out_ch_valid_cu_o_4            ),
    .ch_st_i                    (   reg_flop_other_CONV_MODE_ch_st_arr   [1]),                
    .full_ch_i                  (   reg_flop_other_CONV_MODE_full_ch_arr [1]),              
    .datapath_finish_o          (   datapath_finish_spad_o[1]           ),
    .psum_load_req_o            (   psum_load_req[1]                    ),
    .param_rdy                  (   pre_load_param_rdy[1]               ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr    [1]),
    .conv_finish                (   conv_finish_flop_other_arr[1][1]        ),
    .conv_start_i               (   conv_start_flop_other_arr[1][2]         ),
    .cs_o                       (   cs_spad_o[1]                        ),
    .byte_en_o                  (   byte_en_spad_o[1]                   ),
    .en_we_o                    (   we_spad_o[1]                        ),
    .addr_o                     (   addr_spad_o[1]                      ),
    .data_write_o               (   data_w_spad_o[1]                    ),
    .data_read_i                (   data_r_arb_o[1]                     ),
    .coarse_shift_value         (   psum_coarse_shift[1]                ),
    .offset_x_i                 (   reg_flop_other_MEM_PSM_offset_x_arr  [1]),
    .offset_y_i                 (   reg_flop_other_MEM_PSM_offset_y_arr  [1]),
    .count_ch_coarse_o          (   count_ch_coarse[1]                  ),
    .count_ch_fine_o            (   count_ch_fine[1]                    ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr[1]),
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr   [1])
);      

npu_scratchpad_pipe u_spad2(        
    .clk                        (   clk                                 ),
    .rst_n                      (   rst_n                               ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr    [2]),
    .trim_i                     (   reg_flop_other_CONV_MODE_trim_arr    [2]),                 
    .fm_i                       (   r_fm_out_cu_o_8                     ),                 
    .fm_in_last_i               (   r_fm_out_last_cu_o_8                ),         
    .fm_out_last_o_nl           (   fm_out_last_spad_o[2]               ),
    .row_frame_num              (   row_frame_num_flop_other_arr[2]         ),
    .row_col_num                (   psum_col_num_flop_other_arr[2]          ),         
    .fm_ich_num                 (   reg_flop_other_FM_ICH_ich_arr        [2]),
    .fm_in_irdy_i               (   r_fm_out_irdy_cu_o_8                ),         
    .fm_in_trdy_o               (   fm_in_trdy_spad_o[2]                ),         
    .fm_out_irdy_o_nl           (   fm_out_irdy_spad_o[2]               ),     
    .fm_out_trdy_i_nl           (   fm_in_trdy_nl_o[2]                  ),  
    .fm_out_trdy_i_arb          (   data_trdy_arb_o[2]                  ),       
    .fm_row_valid_i             (   r_fm_out_row_valid_cu_o_8           ),      // 
    .fm_row_valid_o             (   fm_out_row_valid_spad_o[2]          ),      
    .bias_i                     (   psum_bias[2]                        ),
    .fine_shift_i               (   psum_fine_shift[2]                  ),
    .fm_o                       (   fm_out_spad_o[2]                    ),                 
    .fm_och_valid_o             (   fm_out_ch_valid_spad_o[2]           ),       
    .fm_ich_valid_i             (   r_fm_out_ch_valid_cu_o_8            ),
    .ch_st_i                    (   reg_flop_other_CONV_MODE_ch_st_arr   [2]),                
    .full_ch_i                  (   reg_flop_other_CONV_MODE_full_ch_arr [2]),              
    .datapath_finish_o          (   datapath_finish_spad_o[2]           ),
    .psum_load_req_o            (   psum_load_req[2]                    ),
    .param_rdy                  (   pre_load_param_rdy[2]               ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr    [2]),
    .conv_finish                (   conv_finish_flop_other_arr[2][1]        ),
    .conv_start_i               (   conv_start_flop_other_arr[2][2]         ),
    .cs_o                       (   cs_spad_o[2]                        ),
    .byte_en_o                  (   byte_en_spad_o[2]                   ),
    .en_we_o                    (   we_spad_o[2]                        ),
    .addr_o                     (   addr_spad_o[2]                      ),
    .data_write_o               (   data_w_spad_o[2]                    ),
    .data_read_i                (   data_r_arb_o[2]                     ),
    .coarse_shift_value         (   psum_coarse_shift[2]                ),
    .offset_x_i                 (   reg_flop_other_MEM_PSM_offset_x_arr  [2]),
    .offset_y_i                 (   reg_flop_other_MEM_PSM_offset_y_arr  [2]),
    .count_ch_coarse_o          (   count_ch_coarse[2]                  ),
    .count_ch_fine_o            (   count_ch_fine[2]                    ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr[2]),
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr   [2]) 
);      

npu_scratchpad_pipe u_spad3(        
    .clk                        (   clk                                 ),
    .rst_n                      (   rst_n                               ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr    [3]),
    .trim_i                     (   reg_flop_other_CONV_MODE_trim_arr    [3]),                 
    .fm_i                       (   r_fm_out_cu_o_12                    ),                 
    .fm_in_last_i               (   r_fm_out_last_cu_o_12               ),         
    .fm_out_last_o_nl           (   fm_out_last_spad_o[3]               ),
    .row_frame_num              (   row_frame_num_flop_other_arr[3]         ),
    .row_col_num                (   psum_col_num_flop_other_arr[3]          ),         
    .fm_ich_num                 (   reg_flop_other_FM_ICH_ich_arr        [3]),
    .fm_in_irdy_i               (   r_fm_out_irdy_cu_o_12               ),         
    .fm_in_trdy_o               (   fm_in_trdy_spad_o[3]                ),         
    .fm_out_irdy_o_nl           (   fm_out_irdy_spad_o[3]               ),     
    .fm_out_trdy_i_nl           (   fm_in_trdy_nl_o[3]                  ),  
    .fm_out_trdy_i_arb          (   data_trdy_arb_o[3]                  ),       
    .fm_row_valid_i             (   r_fm_out_row_valid_cu_o_12          ),      // 
    .fm_row_valid_o             (   fm_out_row_valid_spad_o[3]          ),      
    .bias_i                     (   psum_bias[3]                        ),
    .fine_shift_i               (   psum_fine_shift[3]                  ),
    .fm_o                       (   fm_out_spad_o[3]                    ),                 
    .fm_och_valid_o             (   fm_out_ch_valid_spad_o[3]           ),       
    .fm_ich_valid_i             (   r_fm_out_ch_valid_cu_o_12           ),
    .ch_st_i                    (   reg_flop_other_CONV_MODE_ch_st_arr   [3]),                
    .full_ch_i                  (   reg_flop_other_CONV_MODE_full_ch_arr [3]),              
    .datapath_finish_o          (   datapath_finish_spad_o[3]           ),
    .psum_load_req_o            (   psum_load_req[3]                    ),
    .param_rdy                  (   pre_load_param_rdy[3]               ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr    [3]),
    .conv_finish                (   conv_finish_flop_other_arr[3][1]        ),
    .conv_start_i               (   conv_start_flop_other_arr[3][2]         ),
    .cs_o                       (   cs_spad_o[3]                        ),
    .byte_en_o                  (   byte_en_spad_o[3]                   ),
    .en_we_o                    (   we_spad_o[3]                        ),
    .addr_o                     (   addr_spad_o[3]                      ),
    .data_write_o               (   data_w_spad_o[3]                    ),
    .data_read_i                (   data_r_arb_o[3]                     ),
    .coarse_shift_value         (   psum_coarse_shift[3]                ),
    .offset_x_i                 (   reg_flop_other_MEM_PSM_offset_x_arr  [3]),
    .offset_y_i                 (   reg_flop_other_MEM_PSM_offset_y_arr  [3]),
    .count_ch_coarse_o          (   count_ch_coarse[3]                  ),
    .count_ch_fine_o            (   count_ch_fine[3]                    ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr[3]),
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr   [3])
);  

npu_lut u_lut   
(   
    .clk                        (   clk                                 ),
    .rst_n                      (   rst_n                               ),
    .sel_cpu_npu_i              (   sel_cpu_npu                         ),
    .dma_lut_cs                 (   dma_lut_cs                          ),
    .dma_lut_we                 (   dma_lut_we                          ),
    .dma_lut_addr               (   dma_lut_addr                        ),
    .dma_lut_din                (   dma_lut_din                         ),
    .dma_lut_byte_en            (   dma_lut_byte_en                     ),
    .dma_lut_dout               (   dma_lut_dout                        ),
    .fm_in_irdy_i               (   fm_out_irdy_nl_o                    ), //fm_out_irdy_o_nl
    .fm_in_last_i               (   fm_out_last_nl_o                    ), //fm_out_last_o_nl
    .fm_out_trdy_i              (   fm_in_trdy_trunc_o                  ),
    .fm_out_irdy_o              (   fm_out_irdy_lut_o                   ),
    .fm_out_last_o              (   fm_out_last_lut_o                   ),
    .fm_in_trdy_o               (   fm_in_trdy_lut_o                    ),//fm_out_trdy_i_nl
    .fm_row_valid_i             (   fm_out_row_valid_nl_o               ),//fm_row_valid_o_nl
    .fm_ich_valid_i             (   fm_out_ch_valid_nl_o                ),//fm_och_valid_o_nl
    .fm_row_valid_o             (   fm_out_row_valid_lut_o              ),
    .fm_och_valid_o             (   fm_out_ch_valid_lut_o               ),
    // .row_frame_p_i              (   row_frame_p_nl_o                    ),
    // .row_frame_p_o              (   row_frame_p_lut_o                   ),
    .lut_en_i                   (   reg_flop_lut_NL_MODE_LUT_en_arr         ), 
    .fm_i                       (   fm_out_nl_o                         ),//fm_o_nl
    .fm_o                       (   fm_out_lut_o                        ),
    .npu_en                     (   en || reg_flop_lut_CTRL1_en_arr         ),
    .conv_finish                (   conv_finish_flop_lut_arr[1]             )
);  

npu_nl_pipe u_nl0(  
    .clk                        (   clk                                     ),                   
    .rst_n                      (   rst_n                                   ),
    .nl_en_i                    (   reg_flop_other_NL_MODE_nl_en_arr      [0]   ),               
    .reg_order_i                (   reg_flop_other_NL_MODE_nl_order_arr   [0]   ),          
    .bn_en_i                    (   reg_flop_other_NL_MODE_bn_en_arr      [0]   ),               
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr    [0]   ),             
    .pool_stride_i              (   reg_flop_other_NL_MODE_pool_stride_arr[0]   ),
    .pool_kernel_i              (   reg_flop_other_NL_MODE_pool_kernel_arr[0]   ),
    .pool_mode_i                (   reg_flop_other_NL_MODE_pool_mode_arr  [0]   ),
    .pool_pad_t_i               (   reg_flop_other_POOL_PAD_t_arr         [0]   ),          
    .pool_pad_b_i               (   reg_flop_other_POOL_PAD_b_arr         [0]   ),
    .pool_pad_l_i               (   reg_flop_other_POOL_PAD_l_arr         [0]   ),
    .pool_pad_r_i               (   reg_flop_other_POOL_PAD_r_arr         [0]   ),
    .relu_en_i                  (   reg_flop_other_NL_MODE_relu_en_arr    [0]   ),             
    .relu_mode_i                (   reg_flop_other_NL_MODE_relu_mode_arr  [0]   ),
    .bn_beta_i                  (   bn_beta[0]                              ),
    .bn_gama_i                  (   bn_gama[0]                              ),
    .bn_shift_i                 (   bn_shift[0]                             ),
    .relu6_threshold_i          (   relu6_threshold[0]                      ),
    .relu_prelu_a_i             (   relu_prelu_a[0]                         ),
    .fm_in_trdy_o               (   fm_in_trdy_nl_o[0]                      ),
    .fm_in_irdy_i               (   fm_out_irdy_spad_o[0]                   ),	       
    .fm_in_i                    (   fm_out_spad_o[0]                        ),   		       
    .fm_in_last_i               (   fm_out_last_spad_o[0]                   ),	       
    .fm_in_row_valid_i          (   fm_out_row_valid_spad_o[0]              ),      
    .fm_in_ch_valid_i           (   fm_out_ch_valid_spad_o[0]               ),      
    .fm_out_trdy_i              (   fm_in_trdy_lut_o[0]                     ),
    .fm_out_irdy_o              (   fm_out_irdy_nl_o[0]                     ),	       
    .fm_out_o                   (   fm_out_nl_o[0]                          ),		       
    .fm_out_last_o              (   fm_out_last_nl_o[0]                     ),	       
    .fm_out_row_valid_o         (   fm_out_row_valid_nl_o[0]                ),    	
    .fm_out_ch_valid_o          (   fm_out_ch_valid_nl_o[0]                 ),      
    .conv_trim                  (   reg_flop_other_CONV_MODE_trim_arr     [0]   ),
    .cu2nl_row_num              (   psum_row_num_flop_other_arr[0]              ),
    .cu2nl_col_num              (   psum_col_num_flop_other_arr[0]              ),
    .row_frame_num              (   row_frame_num_flop_other_arr[0]             ),
    .nl2wbm_col_num             (   nl_col_num_flop_other_arr[0]                ),
    .conv_start                 (   conv_start_flop_other_arr[0][2]             ),
    .psum_load_req_i            (   psum_load_req[0]                        ),
    // .param_load_req_o             ( param_load_req_nl_o[0]               ),
    .bn_load_req_o              (   bn_load_req[0]                          ),
    .relu_load_req_o            (   relu_load_req[0]                        ),
    .param_rdy                  (   pre_load_param_rdy[0]                   ),
    .row_frame_p                (   row_frame_p_nl_o[0]                     ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr     [0]   ),
    .conv_finish                (   conv_finish_flop_other_arr[0][1]            ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr [0]   ),
    .count_ch_relu_o            (   count_ch_relu[0]                        ),
    .count_ch_bn_o              (   count_ch_bn[0]                          ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr     [0]   )
);  

npu_nl_pipe u_nl1(  
    .clk                        (   clk                                     ),                   
    .rst_n                      (   rst_n                                   ),
    .nl_en_i                    (   reg_flop_other_NL_MODE_nl_en_arr      [1]   ),               
    .reg_order_i                (   reg_flop_other_NL_MODE_nl_order_arr   [1]   ),          
    .bn_en_i                    (   reg_flop_other_NL_MODE_bn_en_arr      [1]   ),               
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr    [1]   ),             
    .pool_stride_i              (   reg_flop_other_NL_MODE_pool_stride_arr[1]   ),
    .pool_kernel_i              (   reg_flop_other_NL_MODE_pool_kernel_arr[1]   ),
    .pool_mode_i                (   reg_flop_other_NL_MODE_pool_mode_arr  [1]   ),
    .pool_pad_t_i               (   reg_flop_other_POOL_PAD_t_arr         [1]   ),          
    .pool_pad_b_i               (   reg_flop_other_POOL_PAD_b_arr         [1]   ),
    .pool_pad_l_i               (   reg_flop_other_POOL_PAD_l_arr         [1]   ),
    .pool_pad_r_i               (   reg_flop_other_POOL_PAD_r_arr         [1]   ),
    .relu_en_i                  (   reg_flop_other_NL_MODE_relu_en_arr    [1]   ),             
    .relu_mode_i                (   reg_flop_other_NL_MODE_relu_mode_arr  [1]   ),
    .bn_beta_i                  (   bn_beta[1]                              ),
    .bn_gama_i                  (   bn_gama[1]                              ),
    .bn_shift_i                 (   bn_shift[1]                             ),
    .relu6_threshold_i          (   relu6_threshold[1]                      ),
    .relu_prelu_a_i             (   relu_prelu_a[1]                         ),
    .fm_in_trdy_o               (   fm_in_trdy_nl_o[1]                      ),
    .fm_in_irdy_i               (   fm_out_irdy_spad_o[1]                   ),	       
    .fm_in_i                    (   fm_out_spad_o[1]                        ),   		       
    .fm_in_last_i               (   fm_out_last_spad_o[1]                   ),	       
    .fm_in_row_valid_i          (   fm_out_row_valid_spad_o[1]              ),      
    .fm_in_ch_valid_i           (   fm_out_ch_valid_spad_o[1]               ),      
    .fm_out_trdy_i              (   fm_in_trdy_lut_o[1]                     ),
    .fm_out_irdy_o              (   fm_out_irdy_nl_o[1]                     ),	       
    .fm_out_o                   (   fm_out_nl_o[1]                          ),		       
    .fm_out_last_o              (   fm_out_last_nl_o[1]                     ),	       
    .fm_out_row_valid_o         (   fm_out_row_valid_nl_o[1]                ),    	
    .fm_out_ch_valid_o          (   fm_out_ch_valid_nl_o[1]                 ),      
    .conv_trim                  (   reg_flop_other_CONV_MODE_trim_arr     [1]   ),
    .cu2nl_row_num              (   psum_row_num_flop_other_arr[1]              ),
    .cu2nl_col_num              (   psum_col_num_flop_other_arr[1]              ),
    .row_frame_num              (   row_frame_num_flop_other_arr[1]             ),
    .nl2wbm_col_num             (   nl_col_num_flop_other_arr[1]                ),
    .conv_start                 (   conv_start_flop_other_arr[1][2]             ),
    .psum_load_req_i            (   psum_load_req[1]                        ),
    .bn_load_req_o              (   bn_load_req[1]                          ),
    .relu_load_req_o            (   relu_load_req[1]                        ),
    .param_rdy                  (   pre_load_param_rdy[1]                   ),
    .row_frame_p                (   row_frame_p_nl_o[1]                     ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr     [1]   ),
    .conv_finish                (   conv_finish_flop_other_arr[1][1]            ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr [1]   ),
    .count_ch_relu_o            (   count_ch_relu[1]                        ),
    .count_ch_bn_o              (   count_ch_bn[1]                          ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr     [1]   )
);      
npu_nl_pipe u_nl2(      
    .clk                        (   clk                                     ),                   
    .rst_n                      (   rst_n                                   ),
    .nl_en_i                    (   reg_flop_other_NL_MODE_nl_en_arr      [2]   ),               
    .reg_order_i                (   reg_flop_other_NL_MODE_nl_order_arr   [2]   ),          
    .bn_en_i                    (   reg_flop_other_NL_MODE_bn_en_arr      [2]   ),               
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr    [2]   ),             
    .pool_stride_i              (   reg_flop_other_NL_MODE_pool_stride_arr[2]   ),
    .pool_kernel_i              (   reg_flop_other_NL_MODE_pool_kernel_arr[2]   ),
    .pool_mode_i                (   reg_flop_other_NL_MODE_pool_mode_arr  [2]   ),
    .pool_pad_t_i               (   reg_flop_other_POOL_PAD_t_arr         [2]   ),          
    .pool_pad_b_i               (   reg_flop_other_POOL_PAD_b_arr         [2]   ),
    .pool_pad_l_i               (   reg_flop_other_POOL_PAD_l_arr         [2]   ),
    .pool_pad_r_i               (   reg_flop_other_POOL_PAD_r_arr         [2]   ),
    .relu_en_i                  (   reg_flop_other_NL_MODE_relu_en_arr    [2]   ),             
    .relu_mode_i                (   reg_flop_other_NL_MODE_relu_mode_arr  [2]   ),
    .bn_beta_i                  (   bn_beta[2]                              ),
    .bn_gama_i                  (   bn_gama[2]                              ),
    .bn_shift_i                 (   bn_shift[2]                             ),
    .relu6_threshold_i          (   relu6_threshold[2]                      ),
    .relu_prelu_a_i             (   relu_prelu_a[2]                         ),
    .fm_in_trdy_o               (   fm_in_trdy_nl_o[2]                      ),
    .fm_in_irdy_i               (   fm_out_irdy_spad_o[2]                   ),	       
    .fm_in_i                    (   fm_out_spad_o[2]                        ),   		       
    .fm_in_last_i               (   fm_out_last_spad_o[2]                   ),	       
    .fm_in_row_valid_i          (   fm_out_row_valid_spad_o[2]              ),      
    .fm_in_ch_valid_i           (   fm_out_ch_valid_spad_o[2]               ),      
    .fm_out_trdy_i              (   fm_in_trdy_lut_o[2]                     ),
    .fm_out_irdy_o              (   fm_out_irdy_nl_o[2]                     ),	       
    .fm_out_o                   (   fm_out_nl_o[2]                          ),		       
    .fm_out_last_o              (   fm_out_last_nl_o[2]                     ),	       
    .fm_out_row_valid_o         (   fm_out_row_valid_nl_o[2]                ),    	
    .fm_out_ch_valid_o          (   fm_out_ch_valid_nl_o[2]                 ),      
    .conv_trim                  (   reg_flop_other_CONV_MODE_trim_arr     [2]   ),
    .cu2nl_row_num              (   psum_row_num_flop_other_arr[2]              ),
    .cu2nl_col_num              (   psum_col_num_flop_other_arr[2]              ),
    .row_frame_num              (   row_frame_num_flop_other_arr[2]             ),
    .nl2wbm_col_num             (   nl_col_num_flop_other_arr[2]                ),
    .conv_start                 (   conv_start_flop_other_arr[2][2]             ),
    .psum_load_req_i            (   psum_load_req[2]                        ),
    .bn_load_req_o              (   bn_load_req[2]                          ),
    .relu_load_req_o            (   relu_load_req[2]                        ),
    .param_rdy                  (   pre_load_param_rdy[2]                   ),
    .row_frame_p                (   row_frame_p_nl_o[2]                     ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr     [2]   ),
    .conv_finish                (   conv_finish_flop_other_arr[2][1]            ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr [2]   ),
    .count_ch_relu_o            (   count_ch_relu[2]                        ),
    .count_ch_bn_o              (   count_ch_bn[2]                          ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr     [2]   )
);  
npu_nl_pipe u_nl3(  
    .clk                        (   clk                                     ),                   
    .rst_n                      (   rst_n                                   ),
    .nl_en_i                    (   reg_flop_other_NL_MODE_nl_en_arr      [3]   ),               
    .reg_order_i                (   reg_flop_other_NL_MODE_nl_order_arr   [3]   ),          
    .bn_en_i                    (   reg_flop_other_NL_MODE_bn_en_arr      [3]   ),               
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr    [3]   ),             
    .pool_stride_i              (   reg_flop_other_NL_MODE_pool_stride_arr[3]   ),
    .pool_kernel_i              (   reg_flop_other_NL_MODE_pool_kernel_arr[3]   ),
    .pool_mode_i                (   reg_flop_other_NL_MODE_pool_mode_arr  [3]   ),
    .pool_pad_t_i               (   reg_flop_other_POOL_PAD_t_arr         [3]   ),          
    .pool_pad_b_i               (   reg_flop_other_POOL_PAD_b_arr         [3]   ),
    .pool_pad_l_i               (   reg_flop_other_POOL_PAD_l_arr         [3]   ),
    .pool_pad_r_i               (   reg_flop_other_POOL_PAD_r_arr         [3]   ),
    .relu_en_i                  (   reg_flop_other_NL_MODE_relu_en_arr    [3]   ),             
    .relu_mode_i                (   reg_flop_other_NL_MODE_relu_mode_arr  [3]   ),
    .bn_beta_i                  (   bn_beta[3]                              ),
    .bn_gama_i                  (   bn_gama[3]                              ),
    .bn_shift_i                 (   bn_shift[3]                             ),
    .relu6_threshold_i          (   relu6_threshold[3]                      ),
    .relu_prelu_a_i             (   relu_prelu_a[3]                         ),
    .fm_in_trdy_o               (   fm_in_trdy_nl_o[3]                      ),
    .fm_in_irdy_i               (   fm_out_irdy_spad_o[3]                   ),	       
    .fm_in_i                    (   fm_out_spad_o[3]                        ),   		       
    .fm_in_last_i               (   fm_out_last_spad_o[3]                   ),	       
    .fm_in_row_valid_i          (   fm_out_row_valid_spad_o[3]              ),      
    .fm_in_ch_valid_i           (   fm_out_ch_valid_spad_o[3]               ),      
    .fm_out_trdy_i              (   fm_in_trdy_lut_o[3]                     ),
    .fm_out_irdy_o              (   fm_out_irdy_nl_o[3]                     ),	       
    .fm_out_o                   (   fm_out_nl_o[3]                          ),		       
    .fm_out_last_o              (   fm_out_last_nl_o[3]                     ),	       
    .fm_out_row_valid_o         (   fm_out_row_valid_nl_o[3]                ),    	
    .fm_out_ch_valid_o          (   fm_out_ch_valid_nl_o[3]                 ),      
    .conv_trim                  (   reg_flop_other_CONV_MODE_trim_arr     [3]   ),
    .cu2nl_row_num              (   psum_row_num_flop_other_arr[3]              ),
    .cu2nl_col_num              (   psum_col_num_flop_other_arr[3]              ),
    .row_frame_num              (   row_frame_num_flop_other_arr[3]             ),
    .nl2wbm_col_num             (   nl_col_num_flop_other_arr[3]                ),
    .conv_start                 (   conv_start_flop_other_arr[3][2]             ),
    .psum_load_req_i            (   psum_load_req[3]                        ),
    .bn_load_req_o              (   bn_load_req[3]                          ),
    .relu_load_req_o            (   relu_load_req[3]                        ),
    .param_rdy                  (   pre_load_param_rdy[3]                   ),
    .row_frame_p                (   row_frame_p_nl_o[3]                     ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr     [3]   ),
    .conv_finish                (   conv_finish_flop_other_arr[3][1]            ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr [3]   ),
    .count_ch_relu_o            (   count_ch_relu[3]                        ),
    .count_ch_bn_o              (   count_ch_bn[3]                          ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr     [3]   )
);  

npu_truncate u_trunc_0( 
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr     [0]   ),
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr    [0]   ), 
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr [0]   ),
    .output_bw_i                (   reg_flop_other_CONV_MODE_output_bw_arr[0]   ),
    .trunc_value                (   trunc_value[0]                          ),
    .fm_in_trdy_o               (   fm_in_trdy_trunc_o[0]                   ),
    .fm_in_irdy_i               (   fm_out_irdy_lut_o[0]                    ),
    .fm_in_i                    (   fm_out_lut_o[0]                         ),
    .fm_in_last_i               (   fm_out_last_lut_o[0]                    ),
    .fm_in_row_valid_i          (   fm_out_row_valid_lut_o[0]               ),
    .fm_in_ch_valid_i           (   fm_out_ch_valid_lut_o[0]                ),
    .row_frame_p_i              (   row_frame_p_nl_o[0]                     ),
    .fm_out_trdy_i              (   fm_in_trdy_bm_o[0]                      ),
    .fm_out_irdy_o              (   fm_out_irdy_trunc_o[0]                  ),
    .fm_out_o                   (   fm_out_trunc_o[0]                       ),
    .fm_out_last_o              (   fm_out_last_trunc_o[0]                  ),
    .fm_out_row_valid_o         (   fm_out_row_valid_trunc_o[0]             ),
    .fm_out_ch_valid_o          (   fm_out_ch_valid_trunc_o[0]              ),
    .row_frame_p_o              (   row_frame_p_trunc_o[0]                  ),
    .row_frame_num              (   row_frame_num_flop_other_arr[0]             ),
    .param_rdy                  (   pre_load_param_rdy[0]                   ),
    .param_load_req_o           (   param_load_req_trunc_o[0]               ),
    .count_ch_o                 (   count_ch_trunc[0]                       ),
    .conv_finish                (   conv_finish_flop_other_arr[0][1]            ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr     [0]   )
);  
npu_truncate u_trunc_1( 
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr     [1]   ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr [1]   ),
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr    [1]   ), 
    .output_bw_i                (   reg_flop_other_CONV_MODE_output_bw_arr[1]   ),
    .trunc_value                (   trunc_value[1]                          ),
    .fm_in_trdy_o               (   fm_in_trdy_trunc_o[1]                   ),
    .fm_in_irdy_i               (   fm_out_irdy_lut_o[1]                    ),
    .fm_in_i                    (   fm_out_lut_o[1]                         ),
    .fm_in_last_i               (   fm_out_last_lut_o[1]                    ),
    .fm_in_row_valid_i          (   fm_out_row_valid_lut_o[1]               ),
    .fm_in_ch_valid_i           (   fm_out_ch_valid_lut_o[1]                ),
    .row_frame_p_i              (   row_frame_p_nl_o[1]                     ),
    .fm_out_trdy_i              (   fm_in_trdy_bm_o[1]                      ),
    .fm_out_irdy_o              (   fm_out_irdy_trunc_o[1]                  ),
    .fm_out_o                   (   fm_out_trunc_o[1]                       ),
    .fm_out_last_o              (   fm_out_last_trunc_o[1]                  ),
    .fm_out_row_valid_o         (   fm_out_row_valid_trunc_o[1]             ),
    .fm_out_ch_valid_o          (   fm_out_ch_valid_trunc_o[1]              ),
    .row_frame_p_o              (   row_frame_p_trunc_o[1]                  ),
    .row_frame_num              (   row_frame_num_flop_other_arr[1]             ),
    .param_rdy                  (   pre_load_param_rdy[1]                   ),
    .param_load_req_o           (   param_load_req_trunc_o[1]               ),
    .count_ch_o                 (   count_ch_trunc[1]                       ),
    .conv_finish                (   conv_finish_flop_other_arr[1][1]            ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr     [1]   )

);  
npu_truncate u_trunc_2( 
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr     [2]   ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr [2]   ),
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr    [2]   ), 
    .output_bw_i                (   reg_flop_other_CONV_MODE_output_bw_arr[2]   ),
    .trunc_value                (   trunc_value[2]                          ),
    .fm_in_trdy_o               (   fm_in_trdy_trunc_o[2]                   ),
    .fm_in_irdy_i               (   fm_out_irdy_lut_o[2]                    ),
    .fm_in_i                    (   fm_out_lut_o[2]                         ),
    .fm_in_last_i               (   fm_out_last_lut_o[2]                    ),
    .fm_in_row_valid_i          (   fm_out_row_valid_lut_o[2]               ),
    .fm_in_ch_valid_i           (   fm_out_ch_valid_lut_o[2]                ),
    .row_frame_p_i              (   row_frame_p_nl_o[2]                     ),
    .fm_out_trdy_i              (   fm_in_trdy_bm_o[2]                      ),
    .fm_out_irdy_o              (   fm_out_irdy_trunc_o[2]                  ),
    .fm_out_o                   (   fm_out_trunc_o[2]                       ),
    .fm_out_last_o              (   fm_out_last_trunc_o[2]                  ),
    .fm_out_row_valid_o         (   fm_out_row_valid_trunc_o[2]             ),
    .fm_out_ch_valid_o          (   fm_out_ch_valid_trunc_o[2]              ),
    .row_frame_p_o              (   row_frame_p_trunc_o[2]                  ),
    .row_frame_num              (   row_frame_num_flop_other_arr[2]             ),
    .param_rdy                  (   pre_load_param_rdy[2]                   ),
    .param_load_req_o           (   param_load_req_trunc_o[2]               ),
    .count_ch_o                 (   count_ch_trunc[2]                       ),
    .conv_finish                (   conv_finish_flop_other_arr[2][1]            ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr     [2]   )
);  
npu_truncate u_trunc_3( 
    .clk                        (   clk                                     ),
    .rst_n                      (   rst_n                                   ),
    .mode_i                     (   reg_flop_other_CONV_MODE_mode_arr     [3]   ),
    .input_bw_i                 (   reg_flop_other_CONV_MODE_input_bw_arr [3]   ),
    .pool_en_i                  (   reg_flop_other_NL_MODE_pool_en_arr    [3]   ), 
    .output_bw_i                (   reg_flop_other_CONV_MODE_output_bw_arr[3]   ),
    .trunc_value                (   trunc_value[3]                          ),
    .fm_in_trdy_o               (   fm_in_trdy_trunc_o[3]                   ),
    .fm_in_irdy_i               (   fm_out_irdy_lut_o[3]                    ),
    .fm_in_i                    (   fm_out_lut_o[3]                         ),
    .fm_in_last_i               (   fm_out_last_lut_o[3]                    ),
    .fm_in_row_valid_i          (   fm_out_row_valid_lut_o[3]               ),
    .fm_in_ch_valid_i           (   fm_out_ch_valid_lut_o[3]                ),
    .row_frame_p_i              (   row_frame_p_nl_o[3]                     ),
    .fm_out_trdy_i              (   fm_in_trdy_bm_o[3]                      ),
    .fm_out_irdy_o              (   fm_out_irdy_trunc_o[3]                  ),
    .fm_out_o                   (   fm_out_trunc_o[3]                       ),
    .fm_out_last_o              (   fm_out_last_trunc_o[3]                  ),
    .fm_out_row_valid_o         (   fm_out_row_valid_trunc_o[3]             ),
    .fm_out_ch_valid_o          (   fm_out_ch_valid_trunc_o[3]              ),
    .row_frame_p_o              (   row_frame_p_trunc_o[3]                  ),
    .row_frame_num              (   row_frame_num_flop_other_arr[3]             ),
    .param_rdy                  (   pre_load_param_rdy[3]                   ),
    .param_load_req_o           (   param_load_req_trunc_o[3]               ),
    .count_ch_o                 (   count_ch_trunc[3]                       ),
    .conv_finish                (   conv_finish_flop_other_arr[3][1]            ),
    .npu_en                     (   en || reg_flop_other_CTRL1_en_arr      [3]  )
);  

npu_wt_array u_wt_array(  
    .clk                        (   clk                                 ),
    .rst_n                      (   rst_n                               ),
    .weight_load_req_i          (   weight_load_req_o                   ),
    .mode                       (   reg_CONV_MODE_mode                  ),
    .input_bw                   (   reg_CONV_MODE_input_bw              ),
    .pool_en_i                  (   reg_NL_MODE_pool_en                 ),
    .count_ch_coarse_i          (   count_ch_coarse                     ),
    .count_ch_fine_i            (   count_ch_fine                       ),
    .count_ch_relu_i            (   count_ch_relu                       ),
    .count_ch_bn_i              (   count_ch_bn                         ),
    .count_ch_trunc_i           (   count_ch_trunc                      ),
    .psum_load_req_i            (   psum_load_req                       ),
    .bn_load_req_i              (   bn_load_req                         ),
    .relu_load_req_i            (   relu_load_req                       ),
    .param_load_req_i           (   param_load_req_trunc_o              ),
    .psum_coarse_shift_o        (   psum_coarse_shift                   ),
    .psum_bias_o                (   psum_bias                           ),
    .psum_fine_shift_o          (   psum_fine_shift                     ),
    .bn_beta_o                  (   bn_beta                             ),
    .bn_gama_o                  (   bn_gama                             ),
    .bn_shift_o                 (   bn_shift                            ),
    .relu6_threshold_o          (   relu6_threshold                     ),
    .relu_prelu_a_o             (   relu_prelu_a                        ),
    .pre_load_param_rdy_o       (   pre_load_param_rdy                  ),
    .fifo_req_o                 (   fifo_req                            ),
    .conv_finish                (   conv_finish_bm_o[3]                 ),
    .fm_och_num_st              (   reg_FM_OCH_ST_och_st                ),
    .fm_och_num_ed              (   reg_FM_OCH_ED_och_ed                ),
    .fm_ich_num                 (   reg_FM_ICH_ich                      ),
    .trunc_value                (   trunc_value                         ),
    .fifo_count                 (   fifo_count                          ),
    .conv_busy_i                (   conv_busy                           ),
    .npu_en                     (   en || reg_CTRL1_en                  ),
    .conv_start                 (   conv_start                          ),
    .ctrl_ich_group_count_arr   (   ctrl_ich_group_count_arr            ),
    .ctrl_ich_group_count_arr0_i(   wt_ich_group_count_cu_o[0]          ),
    .ctrl_ich_group_count_arr1_i(   wt_ich_group_count_cu_o[4]          ),
    .ctrl_ich_group_count_arr2_i(   wt_ich_group_count_cu_o[8]          ),
    .ctrl_ich_group_count_arr3_i(   wt_ich_group_count_cu_o[12]         ),
    .wt_data_out                (   wt_data_cu_out                      ),
    .wt_fifo_req_o              (   wt_fifo_req_cu_o                    ),
    .param_req_ctrl_i           (   param_req_arr[3]                    )
);  

npu_cm #(   
    .CMD_LEN                    ( CMD_LEN           ),  
	.CMD_DEPTH                  ( CMD_DEPTH         ),  
    .INT_NUM                    ( INT_NUM           ),  
    .REG_IDX                    ( REG_IDX           ),  
    .REG_VAL                    ( REG_VAL           )   
) u_npu_cm (                
    .clk                        (   clk                                 ),
    .rst_n                      (   rst_n                               ),
    .enable                     (   en || reg_CTRL1_en                  ), // Launch
    .go                         (   go || reg_CTRL2_go                  ), // Launch
    .cmd_cs                     (   cmd_cs                              ), // SRAM External Interface
    .cmd_we                     (   cmd_we                              ), // SRAM External Interface
    .cmd_addr                   (   cmd_addr                            ), // SRAM External Interface
    .cmd                        (   cmd                                 ), // SRAM External Interface
    .cmd_out                    (   cmd_out                             ),
	.npu_wr_idx                 (   npu_wr_idx                          ), // Internal Control
    .npu_wr_val                 (   npu_wr_val                          ), // Internal Control
    .reg_inc                    (   reg_inc                             ),  // Internal Control for NPU
    .interrupt                  (   interrupt                           ), // Internal Control
    .conv_start                 (   conv_start                          ), // Internal Control
    .conv_busy                  (   conv_busy                           ), // Internal Control  
    .conv_end                   (   conv_finish_flop_cm_arr[1]              ), // Internal Control
    .sel_cpu_npu                (   sel_cpu_npu                         )
);  

npu_reg #(  
    .REG_IDX                    ( REG_IDX           ),  
    .REG_VAL                    ( REG_VAL           ),  
    .REG_IDX_BITS               ( REG_IDX_BITS      )   
) u_npu_reg (   
    .clk                        (   clk                                 ),
    .rst_n                      (   rst_n                               ),
    .base_reg_addr              (   base_reg_addr                       ), 
    .sys_addr                   (   sys_addr                            ), 
    .sys_wr                     (   sys_wr                              ), 
    .sys_rd                     (   sys_rd                              ), 
    .sys_wr_val                 (   sys_wr_val                          ), 
    .sys_ack                    (   sys_ack                             ), 
    .sys_rd_val                 (   sys_rd_val                          ), 
    .npu_wr_idx                 (   npu_wr_idx                          ), 
    .npu_wr_val                 (   npu_wr_val                          ), 
    .reg_inc                    (   reg_inc                             ), 
	.sel_cpu_npu                (   sel_cpu_npu                         ), 
    .reg_CTRL1_en               (   reg_CTRL1_en                        ), 
    .reg_CTRL2_go               (   reg_CTRL2_go                        ), 
    .reg_CONV_MODE_upsample     (   reg_CONV_MODE_upsample              ),
    .reg_CONV_MODE_ch_st        (   reg_CONV_MODE_ch_st                 ),
    .reg_CONV_MODE_full_ch      (   reg_CONV_MODE_full_ch               ),
    .reg_CONV_MODE_AB_order     (   reg_CONV_MODE_AB_order              ), 
    .reg_CONV_MODE_output_bw    (   reg_CONV_MODE_output_bw             ),
    .reg_CONV_MODE_input_bw     (   reg_CONV_MODE_input_bw              ),
    .reg_CONV_MODE_trim         (   reg_CONV_MODE_trim                  ), 
    .reg_CONV_MODE_mode         (   reg_CONV_MODE_mode                  ), 
    .reg_FM_ROW_row             (   reg_FM_ROW_row                      ), 
    .reg_FM_COL_col             (   reg_FM_COL_col                      ), 
    .reg_FM_ICH_ich             (   reg_FM_ICH_ich                      ), 
    .reg_FM_OCH_ST_och_st       (   reg_FM_OCH_ST_och_st                ), 
    .reg_FM_OCH_ED_och_ed       (   reg_FM_OCH_ED_och_ed                ), 
    .reg_NL_MODE_LUT_en         (   reg_NL_MODE_LUT_en                  ),
    .reg_NL_MODE_nl_order       (   reg_NL_MODE_nl_order                ),
    .reg_NL_MODE_nl_en          (   reg_NL_MODE_nl_en                   ), 
    .reg_NL_MODE_bn_en          (   reg_NL_MODE_bn_en                   ), 
    .reg_NL_MODE_relu_en        (   reg_NL_MODE_relu_en                 ), 
    .reg_NL_MODE_pool_en        (   reg_NL_MODE_pool_en                 ), 
    .reg_NL_MODE_relu_mode      (   reg_NL_MODE_relu_mode               ), 
    .reg_NL_MODE_pool_stride    (   reg_NL_MODE_pool_stride             ), 
    .reg_NL_MODE_pool_kernel    (   reg_NL_MODE_pool_kernel             ), 
    .reg_NL_MODE_pool_mode      (   reg_NL_MODE_pool_mode               ), 
    .reg_POOL_PAD_t             (   reg_POOL_PAD_t                      ), 
    .reg_POOL_PAD_b             (   reg_POOL_PAD_b                      ), 
    .reg_POOL_PAD_l             (   reg_POOL_PAD_l                      ), 
    .reg_POOL_PAD_r             (   reg_POOL_PAD_r                      ), 
    .reg_MEM_IN1_offset_x       (   reg_MEM_IN1_offset_x                ), 
    .reg_MEM_IN1_offset_y       (   reg_MEM_IN1_offset_y                ), 
    .reg_MEM_IN2_offset_x       (   reg_MEM_IN2_offset_x                ), 
    .reg_MEM_IN2_offset_y       (   reg_MEM_IN2_offset_y                ), 
    .reg_MEM_OUT_offset_x       (   reg_MEM_OUT_offset_x                ), 
    .reg_MEM_OUT_offset_y       (   reg_MEM_OUT_offset_y                ), 
    .reg_CROP_row_st            (   reg_CROP_row_st                     ), 
    .reg_CROP_col_st            (   reg_CROP_col_st                     ), 
    .reg_CROP_ROW_row_out       (   reg_CROP_ROW_row_out                ), 
    .reg_CROP_COL_col_out       (   reg_CROP_COL_col_out                ), 
    .reg_PAD1_t                 (   reg_PAD1_t                          ), 
    .reg_PAD1_b                 (   reg_PAD1_b                          ), 
    .reg_PAD2_l                 (   reg_PAD2_l                          ), 
    .reg_PAD2_r                 (   reg_PAD2_r                          ), 
    .reg_MEM_PSM_offset_x       (   reg_MEM_PSM_offset_x                ),
    .reg_MEM_PSM_offset_y       (   reg_MEM_PSM_offset_y                )
);

npu_row_col_num_manager u_npu_row_col_num_manager(
    .clk                        (   clk                             ),
    .rst_n                      (   rst_n                           ),
    .reg_CONV_MODE_upsample     (   reg_CONV_MODE_upsample          ),
    .reg_CONV_MODE_trim         (   reg_CONV_MODE_trim              ),
    .reg_CONV_MODE_mode         (   reg_CONV_MODE_mode              ),
    .reg_CROP_ROW_row_out       (   reg_CROP_ROW_row_out            ),
    .reg_CROP_COL_col_out       (   reg_CROP_COL_col_out            ),
    .reg_PAD1_t                 (   reg_PAD1_t                      ),
    .reg_PAD1_b                 (   reg_PAD1_b                      ),
    .reg_PAD2_l                 (   reg_PAD2_l                      ),
    .reg_PAD2_r                 (   reg_PAD2_r                      ),
    .reg_NL_MODE_nl_en          (   reg_NL_MODE_nl_en               ),
    .reg_NL_MODE_pool_en        (   reg_NL_MODE_pool_en             ),
    .reg_NL_MODE_pool_stride    (   reg_NL_MODE_pool_stride         ),
    .reg_NL_MODE_pool_kernel    (   reg_NL_MODE_pool_kernel         ),
    .reg_POOL_PAD_t             (   reg_POOL_PAD_t                  ),
    .reg_POOL_PAD_b             (   reg_POOL_PAD_b                  ),
    .reg_POOL_PAD_l             (   reg_POOL_PAD_l                  ),
    .reg_POOL_PAD_r             (   reg_POOL_PAD_r                  ),
    .rbm_row_num_o              (   fm_row_num                      ),
    .row_frame_num_o            (   row_frame_num                   ),
    .rbm_col_num_pe_o           (   rbm_col_num_pe                  ),
    .psum_row_num_o             (   psum_row_num                    ),
    .psum_col_num_o             (   psum_col_num                    ),
    .nl_row_num_o               (   nl_row_num                      ),
    .nl_col_num_o               (   nl_col_num                      )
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