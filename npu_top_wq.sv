module npu_top # (
    parameter ADDR_WIDTH       = 'd32               ,
    parameter CMD_LEN          = 'd32               ,
	parameter CMD_DEPTH        = 'd10               ,
    parameter INT_NUM          = 'd8                ,
    parameter REG_IDX          = 'd32               ,
    parameter REG_VAL          = 'd16               ,
    parameter DATA_WIDTH       = 32                 ,
    parameter WWIDTH		   = 'd256              ,
    parameter WINWIDTH		   = 'd32               ,
    parameter AFIFO_DEPTH      = 5'd16              ,
    parameter AFIFO_AWIDTH     = 3'd4               ,
    parameter SFIFO_WIDTH      = 9'd64              ,
	parameter SFIFO_ADDRW      = 3'd5               ,
    parameter SFIFO_DEPTH      = 6'd32              ,
    parameter  W_data          = 16                 ,
    parameter  W_wt            = 8                  ,
    parameter  W_psum          = 32                 ,
    parameter  W_mul           = W_data + W_wt + 1  ,
    parameter  DEPTH           = 1024               ,
    parameter  W_coarse_shift  = 5                  , 
    parameter  W_fine_shift    = 4                  , 
    parameter  W_bias          = 16                 , 
    parameter  W_bn_beta       = 8                  , 
    parameter  W_bn_gamma      = 16                 , 
    parameter  W_bn_shift      = 4                  , 
    parameter  W_prelu_alpha   = 16                 , 
    parameter  W_relu6_th      = 16                 , 
    parameter  SFIFO_ADDRW     = 5             
) (
    //---Clock and Reset---//
    input  logic                 clk               ,
    input  logic                 rst_n             ,
    //top signal 
    output logic                 ifu_interrupt     ,

    //---AHB Master Interface---//
    input logic                  m_i_hready        ,                  //Generated within the accessed slave. When logic high, i_hready signal indicates the transfer has finished
    input logic                  m_i_hresp         ,                  //Generated within the accessed slave. When logic low, the transfer status is OKAY, when logic high the status is ERROR
    input logic [DATA_WIDTH-1:0] m_i_hrdata        ,                  //During read operation, the read data bus transfers data from the selected slave to the master. 
    input logic [2:0]            m_i_hburst        ,                  //Burst type indicates if the transfer is a single transfer of forms a part of a burst. Here, fixed bursts of 4, 8 and 16 are supported for both incrementing/wrapping types.  

    output logic [ADDR_WIDTH-1:0] m_o_haddr        ,                  //Sampled i_haddr bus
    output logic                  m_o_hwrite       ,                  //Sampled i_hwrite signal
    output logic [2:0]            m_o_hsize        ,                  //Sampled i_hsize bus
    output logic [1:0]            m_o_htrans       ,                  //Indicates the transfer type, i.e. IDLE, BUSY, NONSEQUENTIAL, SEQUENTIAL
    output logic [DATA_WIDTH-1:0] m_o_hwdata       ,                  //Sampled i_hwdata bus
    output logic [2:0]            m_o_hburst       ,                  //Burst type

    //---AHB Slave Interface---// 
    input logic                   s_i_hsel         ,              //Slave select signal
    input logic [ADDR_WIDTH-1:0]  s_i_haddr        ,              //Address bus
    input logic                   s_i_hwrite       ,              //Indicates the transfer direction. Logic high values indicates a 'write' and logic low a 'read'
    input logic [2:0]             s_i_hsize        ,              //Indicates the size of the transfer, i.e. byte, half word or word 
    input logic [1:0]             s_i_htrans       ,              //Indicates the transfer type, i.e. IDLE, BUSY, NONSEQUENTIAL, SEQUENTIAL
    input logic                   s_i_hreadyin     ,              //HREADY is also required as an input so that the slave can determine when the previously selected slave has completed its final transfer and the first data phase transfer for this slave is about to commence.
    input logic [DATA_WIDTH-1:0]  s_i_hwdata       ,              //Write data bus for 'write' transfers from the master to a slave

    //Outpus
    output logic                  s_o_hreadyout    ,              //Slave's 'o_hreadyout' signal indicates that a trasnfer has finished on the bus with the specific slave
    output logic                  s_o_hresp        ,              //Slaves 'hresp' signal is the transfer response : when LOW the transfer status is OK and when HIGH the status is ERROR
    output logic [DATA_WIDTH-1:0] s_o_hrdata       ,              //Slave's read data bus

    //---dma---//
    input  logic                  dma_end          ,
    output logic [2:0]            dma_start        , 
	output logic                  sel_cpu_npu      , 

    // DMA sram if lut interface    
    input    logic   [15:0]       dma_lut_cs       ,
    input    logic   [15:0]       dma_lut_we       ,
    input    logic   [15:0][11:0] dma_lut_addr     ,
    input    logic   [15:0][15:0] dma_lut_din      ,
    input    logic   [15:0][1:0]  dma_lut_byte_en  ,
    output   logic   [15:0][15:0] dma_lut_dout     ,   

    // DMA sram if BM interface
    output logic   [15:0]         bankA_bm_cs      ,
    output logic   [15:0]         bankA_bm_we      ,
    output logic   [15:0][9:0]    bankA_bm_addr    , //different from doc
    output logic   [15:0][63:0]   bankA_bm_din     , //dif from doc
    output logic   [15:0][7:0]    bankA_bm_byte_en ,
    input  logic   [15:0][63:0]   bankA_bm_dout    , //dif from doc
    output logic   [15:0]         bankB_bm_cs      ,
    output logic   [15:0]         bankB_bm_we      ,
    output logic   [15:0][9:0]    bankB_bm_addr    , //different from doc
    output logic   [15:0][63:0]   bankB_bm_din     , //dif from doc
    output logic   [15:0][7:0]    bankB_bm_byte_en ,
    input  logic   [15:0][63:0]   bankB_bm_dout    , //dif from doc

    // ---- CPU Read/Write Interafce ---- //
    input  [31:0]                base_reg_addr , // Assume to be a contant
    input  [31:0]                sys_addr      ,
    input                        sys_wr        ,
    input                        sys_rd        ,
    input  [REG_VAL-1:0]         sys_wr_val    ,
    output logic                 sys_ack       ,
    output logic [REG_VAL-1:0]   sys_rd_val    ,

    // ---- Launch ---- //
    input  logic [ADDR_WIDTH-1:0] base_reg_addr    ,
    input                         enable           ,
    input                         go               ,
    output logic                  CDMA_INTERRUPT
);
// REG
logic                 reg_CTRL1_en             ;
logic                 reg_CTRL2_go             ;
logic                 reg_CONV_MODE_upsample   ;
logic                 reg_CONV_MODE_ch_st      ;
logic                 reg_CONV_MODE_full_ch    ;
logic                 reg_CONV_MODE_AB_order   ;
logic   [1:0]         reg_CONV_MODE_trim       ;
logic                 reg_CONV_MODE_lut_en     ;
logic                 reg_CONV_MODE_lut_dma    ;
logic   [1:0]         reg_CONV_MODE_relu_mode  ;
logic   [7:0]         reg_CONV_MODE_mode       ;
logic   [10:0]        reg_FM_ROW_row           ; 
logic   [10:0]        reg_FM_COL_col           ; 
logic   [11:0]        reg_FM_ICH_ich           ; 
logic   [11:0]        reg_FM_OCH_ST_och_st     ; 
logic   [11:0]        reg_FM_OCH_ED_och_ed     ; 
logic   [10:0]        reg_MEM_IN1_offset_x     ;
logic   [3:0]         reg_MEM_IN1_offset_y     ;
logic   [10:0]        reg_MEM_IN2_offset_x     ;
logic   [3:0]         reg_MEM_IN2_offset_y     ;
logic   [10:0]        reg_MEM_OUT_offset_x     ;
logic   [3:0]         reg_MEM_OUT_offset_y     ;
logic   [7:0]         reg_CROP_row_st          ;
logic   [7:0]         reg_CROP_col_st          ;
logic   [10:0]        reg_CROP_ROW_row_out     ;    
logic   [10:0]        reg_CROP_COL_col_out     ;    
logic   [7:0]         reg_PAD1_t               ;
logic   [7:0]         reg_PAD1_b               ;
logic   [7:0]         reg_PAD2_l               ;
logic   [7:0]         reg_PAD2_r               ;  
logic   [1:0]         reg_NL_MODE_LUT_en       ; 
logic   [2:0]         reg_NL_MODE_nl_order     ;
logic                 reg_NL_MODE_nl_en        ;
logic                 reg_NL_MODE_bn_en        ;
logic                 reg_NL_MODE_relu_en      ;
logic                 reg_NL_MODE_pool_en      ;
logic   [1:0]         reg_NL_MODE_relu_mode    ;
logic   [1:0]         reg_NL_MODE_pool_stride  ;
logic                 reg_NL_MODE_pool_kernel  ;
logic   [1:0]         reg_NL_MODE_pool_mode    ;
logic   [1:0]         reg_POOL_PAD_t           ;
logic   [1:0]         reg_POOL_PAD_b           ;
logic   [1:0]         reg_POOL_PAD_l           ;
logic   [1:0]         reg_POOL_PAD_r           ;
logic   [10:0]        reg_MEM_PSM_offset_x     ;
logic   [3:0]         reg_MEM_PSM_offset_y     ;

//row_col_num_manager  
logic   [10:0]        fm_row_num               ;
logic   [7:0]         row_frame_num            ;
logic   [10:0]        psum_row_num             ;
logic   [10:0]        psum_col_num             ;
logic   [10:0]        nl_row_num               ;
logic   [10:0]        nl_col_num               ;

logic   [10:0]              nl_col_num         ;
logic   [10:0]              nl_row_num         ;
logic   [10:0]              rbm_col_num_pe     ;
logic   [7:0][9:0][15:0]    fm_out             ;
logic                       fm_out_irdy_bm     ;
logic                       fm_in_trdy_cu      ;
logic                       fm_out_last        ;
logic   [9:0]               fm_out_row_valid   ;
logic   [7:0]               fm_out_ch_valid    ;
logic   [3:0][7:0][15:0]    fm_in              ;
logic   [7:0]               fm_in_row_valid    ;
logic                       fm_out_irdy_trunc  ;
logic                       fm_in_trdy_bm      ;//how to control this signal set to 1
logic                       fm_in_last         ;//what does it mean : end of row frame
logic   [3:0]               fm_in_ch_valid     ;
logic                       datapath_finish    ;
logic                       row_frame_p        ;

//RAM ARB
logic   [15:0]                        cs_spad_o          ;
logic   [15:0][15:0]                  byte_en_spad_o     ;
logic   [15:0][10:0]                  addr_spad_o        ;
logic   [15:0]                        we_spad_o          ;
logic   [15:0][4*W_psum-1:0]          data_w_spad_o      ;
logic   [15:0][4*W_psum-1:0]          data_r_arb_o       ;
logic                                 data_trdy_arb_o    ;
logic   [15:0]                        bankA_cs_arb_o              ;
logic   [15:0][15:0]                  bankA_byte_enable_arb_o     ;
logic   [15:0]                        bankA_we_arb_o              ; 
logic   [15:0][10:0]                  bankA_addr_arb_o            ; 
logic   [15:0][127:0]                 bankA_data_write_arb_o      ;
logic   [15:0][127:0]                 bankA_data_read_sram_o      ; 
logic   [15:0]                        bankB_cs_arb_o              ;
logic   [15:0][15:0]                  bankB_byte_enable_arb_o     ;
logic   [15:0]                        bankB_we_arb_o              ;
logic   [15:0][10:0]                  bankB_addr_arb_o            ; 
logic   [15:0][127:0]                 bankB_data_write_arb_o      ;
logic   [15:0][127:0]                 bankB_data_read_sram_o      ; 

// DMA --- NPU BUFERR //
logic [15:0]                bankA_dma_cs            ;
logic [15:0]                bankA_dma_we            ;
logic [15:0][8:0]           bankA_dma_addr          ;
logic [15:0][127:0]         bankA_dma_din           ;
logic [15:0][15:0]          bankA_dma_byte_en       ;
logic [15:0][127:0]         bankA_dma_dout          ;

logic [15:0]                bankB_dma_cs            ;
logic [15:0]                bankB_dma_we            ;
logic [15:0][8:0]           bankB_dma_addr          ;
logic [15:0][127:0]         bankB_dma_din           ;
logic [15:0][15:0]          bankB_dma_byte_en       ;
logic [15:0][127:0]         bankB_dma_dout          ;

//  CM  //
// ---- Internal Control for NPU ---- //
logic                  conv_end         ;
logic                  reg_inc          ;
logic [REG_IDX-1:0]    npu_wr_idx       ;
logic [REG_VAL-1:0]    npu_wr_val       ;
logic [INT_NUM-1:0]    interrupt        ;
logic                  conv_start       ;
logic                  conv_busy        ;

// Weight input for wdec
logic [WINWIDTH-1:0]	    wt_in 	   ;
logic               		wt_w 	   ;
logic               		wt_full	   ;
logic               		wt_afull   ;
logic [SFIFO_ADDRW-1:0]     fifo_count ;

datapath_top #(
    .W_data(16),
    .W_wt(8),
    .W_psum(32),
    .W_mul(W_data + W_wt + 1),
    .DEPTH(1024),
    .W_coarse_shift(5),
    .W_fine_shift(4),
    .W_bias(16),
    .W_bn_beta(8),
    .W_bn_gamma(16),
    .W_bn_shift(4),
    .W_prelu_alpha(16),
    .W_relu6_th(16),
    .SFIFO_ADDRW(5)
) u_datapath_top (
    .clk(clk),
    .rst_n(rst_n),
    .sel_cpu_npu_i(sel_cpu_npu),
    .dma_lut_cs(dma_lut_cs),
    .dma_lut_we(dma_lut_we),
    .dma_lut_addr(dma_lut_addr),
    .dma_lut_din(dma_lut_din),
    .dma_lut_byte_en(dma_lut_byte_en),
    .dma_lut_dout(dma_lut_dout),
    //configure register
    .npu_en(en || reg_CTRL1_en),
    .conv_busy_i(conv_busy),
    .fm_ich_num_i(reg_FM_ICH_ich),
    .conv_start_i(conv_start),
    .conv_finish_i(conv_end),
    .mode_i(reg_CONV_MODE_mode),
    .trim_i(reg_CONV_MODE_trim),
    .ch_st_i(reg_CONV_MODE_ch_st),
    .full_ch_i(reg_CONV_MODE_full_ch),
    .fm_och_num_st(reg_FM_OCH_ST_och_st),
    .fm_och_num_ed(reg_FM_OCH_ED_och_ed),
    .nl_en_i(reg_NL_MODE_nl_en),
    .reg_order_i(reg_NL_MODE_nl_order),
    .psum_round_mode_i(),
    .MATMUL_round_mode(),
    .pool_round_mode_i(),
    .relu_round_mode_i(),
    .bn_round_mode_i(),
    .bn_en_i(reg_NL_MODE_bn_en),
    .pool_en_i(reg_NL_MODE_pool_en),
    .lut_en_i(reg_NL_MODE_LUT_en),
    .relu_en_i(reg_NL_MODE_relu_en),
    .relu_mode_i(reg_NL_MODE_relu_mode),
    .pool_stride_i(reg_NL_MODE_pool_stride),
    .pool_kernel_i(reg_NL_MODE_pool_kernel),
    .pool_mode_i(reg_NL_MODE_pool_mode),
    .pool_pad_t_i(reg_POOL_PAD_t),
    .pool_pad_b_i(reg_POOL_PAD_b),
    .pool_pad_l_i(reg_POOL_PAD_l),
    .pool_pad_r_i(reg_POOL_PAD_r),
    // npu_row_col_num_manager interface
    .row_frame_num_i(row_frame_num),
    // cu input feature map interface
    .fm_i(fm_out),
    .fm_in_irdy_i(fm_out_irdy_bm),
    .fm_in_trdy_o(fm_in_trdy_cu),
    .fm_in_last_i(fm_out_last),
    .fm_row_valid_i(fm_out_row_valid),
    .fm_ich_valid_i(fm_out_ch_valid),
    //scratchpad interface 
    .spad_out_trdy_arb(data_trdy_arb_o),
    .datapath_finish_o(datapath_finish),
    .cs_o(cs_spad_o),
    .en_we_o(we_spad_o),
    .byte_en_o(byte_en_spad_o),
    .addr_o(addr_spad_o),
    .data_write_o(data_w_spad_o),
    .data_read_i(data_r_arb_o),
    .row_col_num(psum_col_num),
    .offset_x_i(reg_MEM_PSM_offset_x),  //reg
    .offset_y_i(reg_MEM_PSM_offset_y),  //reg
    //nl interface
    .cu2nl_row_num(psum_row_num),
    .cu2nl_col_num(psum_col_num),
    .nl2wbm_col_num(nl_col_num),
    .row_frame_p(row_frame_p),
    .fm_out_trdy_i(fm_in_trdy_bm),
    .fm_out_irdy_o(fm_out_irdy_trunc),
    .fm_out_o(fm_in),
    .fm_out_last_o(fm_in_last),
    .fm_out_row_valid_o(fm_in_row_valid),
    .fm_out_ch_valid_o(fm_in_ch_valid),
    
    // weight fifio interface  
    .fifo_count(fifo_count),
    .wt_data_i(fifo_wt_in),
    .fifo_req_o(fifo_req)
);

// Module instance
npu_reg #(
    .REG_IDX(32),
    .REG_VAL(16),
    .REG_IDX_BITS($clog2(32))
) npu_reg_inst (
    // ---- Clock and Reset ---- //
    .clk(clk),             
    .rst_n(rst_n),         
    
    // ---- CPU Read/Write Interface ---- //
    .base_reg_addr(base_reg_addr), 
    .sys_addr(sys_addr),      
    .sys_wr(sys_wr),        
    .sys_rd(sys_rd),        
    .sys_wr_val(sys_wr_val),    
    .sys_ack(sys_ack),       
    .sys_rd_val(sys_rd_val),    
    
    // ---- Command Manager Interface ---- //
    .npu_wr_idx(npu_wr_idx),   
    .npu_wr_val(npu_wr_val),   
    .reg_inc(reg_inc),      
    .sel_cpu_npu(sel_cpu_npu), 
    
    // ---- Register Value Output ---- //
    .reg_CTRL1_en(reg_CTRL1_en),                             
    .reg_CTRL2_go(reg_CTRL2_go),                             
    .reg_CONV_MODE_upsample(reg_CONV_MODE_upsample),                   
    .reg_CONV_MODE_ch_st(reg_CONV_MODE_ch_st),                      
    .reg_CONV_MODE_full_ch(reg_CONV_MODE_full_ch),                    
    .reg_CONV_MODE_AB_order(reg_CONV_MODE_AB_order),                   
    .reg_CONV_MODE_round_mode(),                 
    .reg_CONV_MODE_trim(reg_CONV_MODE_trim),                       
    .reg_CONV_MODE_transpose_mode(),             
    .reg_CONV_MODE_mode(reg_CONV_MODE_mode),                       
            
    .reg_FM_ROW1_row(),                         
    .reg_FM_COL1_col(),                          
            
    .reg_FM_ROW2_row(),                          
    .reg_FM_COL2_col(),                          
            
    .reg_FM_ICH_ich(reg_FM_ICH_ich),                           
    .reg_FM_OCH_ST_och_st(reg_FM_OCH_ST_och_st),                     
    .reg_FM_OCH_ED_och_ed(reg_FM_OCH_ED_och_ed),                     
            
    .reg_NL_MODE1_bn_round_mode(),               
    .reg_NL_MODE1_relu_round_mode(),             
    .reg_NL_MODE1_pool_round_mode(),             
    .reg_NL_MODE1_lut_en(reg_NL_MODE_LUT_en),                     
    .reg_NL_MODE1_bn_en(reg_NL_MODE_bn_en),                      
    .reg_NL_MODE1_relu_en(reg_NL_MODE_relu_en),                     
    .reg_NL_MODE1_pool_en(reg_NL_MODE_pool_en),                     
             
    .reg_NL_MODE2_relu_mode(reg_NL_MODE_relu_mode),                   
    .reg_NL_MODE2_pool_stride(reg_NL_MODE_pool_stride),                 
    .reg_NL_MODE2_pool_kernel(reg_NL_MODE_pool_kernel),                 
    .reg_NL_MODE2_pool_mode(reg_NL_MODE_pool_mode),                   
    .reg_NL_MODE2_t(),                           
    .reg_NL_MODE2_b(),                           
    .reg_NL_MODE2_l(),                           
    .reg_NL_MODE2_r(),                           
            
    .reg_MEM_IN1_offset_x(reg_MEM_IN1_offset_x),                     
    .reg_MEM_IN1_offset_y(reg_MEM_IN1_offset_y),                     
    .reg_MEM_IN2_offset_x(reg_MEM_IN2_offset_x),                     
    .reg_MEM_IN2_offset_y(reg_MEM_IN2_offset_y),                     
    .reg_MEM_OUT_offset_x(reg_MEM_OUT_offset_x),                     
    .reg_MEM_OUT_offset_y(reg_MEM_OUT_offset_y),                     
            
    .reg_CROP1_row_st(),                         
    .reg_CROP1_col_st(),                         
    .reg_CROP_ROW1_row_out(),                    
    .reg_CROP_COL1_col_out(),                  
            
    .reg_CROP2_row_st(),                         
    .reg_CROP2_col_st(),                         
    .reg_CROP_ROW2_row_out(),                    
    .reg_CROP_COL2_col_out(),                  
            
    .reg_PAD1_t(reg_PAD1_t),                               
    .reg_PAD1_b(reg_PAD1_b),                               
    .reg_PAD2_l(reg_PAD2_l),                               
    .reg_PAD2_r(reg_PAD2_r),                               
            
    .reg_MEM_SPM_offset_x(reg_MEM_PSM_offset_x),                     
    .reg_MEM_SPM_offset_y(reg_MEM_PSM_offset_y),                     
            
    // .reg_DMAC_EN_dmac_en(reg_DMAC_EN_dmac_en),                      
    // .reg_CH0_SAR_L_sra_l(reg_CH0_SAR_L_sra_l),                      
    // .reg_CH0_SAR_H_sra_h(reg_CH0_SAR_H_sra_h),                      
    // .reg_CH0_DAR_L_dar_l(reg_CH0_DAR_L_dar_l),                      
    // .reg_CH0_DAR_H_dar_h(reg_CH0_DAR_H_dar_h),                      
    // .reg_CH0_LEN_L_len_l(reg_CH0_LEN_L_len_l),                      
    // .reg_CH0_LEN_H_len_h(reg_CH0_LEN_H_len_h),                      
            
    // .reg_CH1_DRAM_AR_L_dram_ar_l(reg_CH1_DRAM_AR_L_dram_ar_l),              
    // .reg_CH1_DRAM_AR_H_dram_ar_h(reg_CH1_DRAM_AR_H_dram_ar_h),              
    // .reg_CH1_DRAM_OFFSET_L_dram_offset_l(reg_CH1_DRAM_OFFSET_L_dram_offset_l),      
    // .reg_CH1_DRAM_OFFSET_H_dram_offset_h(reg_CH1_DRAM_OFFSET_H_dram_offset_h),      
    // .reg_CH1_CH_PITCH_NUM_L_ch_pitch_num_l(reg_CH1_CH_PITCH_NUM_L_ch_pitch_num_l),    
    // .reg_CH1_CH_PITCH_NUM_H_ch_pitch_num_h(reg_CH1_CH_PITCH_NUM_H_ch_pitch_num_h),    
    // .reg_CH1_CH_PITCH_LEN_L_ch_pitch_len_l(reg_CH1_CH_PITCH_LEN_L_ch_pitch_len_l),    
    // .reg_CH1_CH_PITCH_LEN_H_ch_pitch_len_h(reg_CH1_CH_PITCH_LEN_H_ch_pitch_len_h),    
    // .reg_CH1_ROW_LEN_L_row_len_l(reg_CH1_ROW_LEN_L_row_len_l),              
    // .reg_CH1_ROW_LEN_H_row_len_h(reg_CH1_ROW_LEN_H_row_len_h),              
    // .reg_CH1_ROW_PITCH_NUM_L_row_pitch_num_l(reg_CH1_ROW_PITCH_NUM_L_row_pitch_num_l),  
    // .reg_CH1_ROW_PITCH_NUM_H_row_pitch_num_h(reg_CH1_ROW_PITCH_NUM_H_row_pitch_num_h),  
    // .reg_CH1_ROW_PITCH_LEN_L_row_pitch_len_l(reg_CH1_ROW_PITCH_LEN_L_row_pitch_len_l),  
    // .reg_CH1_ROW_PITCH_LEN_H_row_pitch_len_h(reg_CH1_ROW_PITCH_LEN_H_row_pitch_len_h),  
    // .reg_CH1_CH_GROUP_SIZE_L_ch_group_size_l(reg_CH1_CH_GROUP_SIZE_L_ch_group_size_l),  
    // .reg_CH1_CH_GROUP_SIZE_H_ch_group_size_h(reg_CH1_CH_GROUP_SIZE_H_ch_group_size_h),  

    // .reg_CH1_AR_OFFSET_bank_id(reg_CH1_AR_OFFSET_bank_id),                
    // .reg_CH1_AR_OFFSET_offset_x(reg_CH1_AR_OFFSET_offset_x),               
    // .reg_CH1_AR_OFFSET_offset_y(reg_CH1_AR_OFFSET_offset_y),               

    // .reg_CH1_CFG_entry_format(reg_CH1_CFG_entry_format),                 
    // .reg_CH1_CFG_round_mode(reg_CH1_CFG_round_mode),                   
    // .reg_CH1_CFG_preprocess_type(reg_CH1_CFG_preprocess_type),              
    // .reg_CH1_CFG_direction(reg_CH1_CFG_direction),                    

    // .reg_CH2_SAR_L_sra_l(reg_CH2_SAR_L_sra_l),                      
    // .reg_CH2_SAR_H_sra_h(reg_CH2_SAR_H_sra_h),                      
    // .reg_CH2_DAR_L_dar_l(reg_CH2_DAR_L_dar_l),                      
    // .reg_CH2_DAR_H_dar_h(reg_CH2_DAR_H_dar_h),                      
    // .reg_CH2_LEN_L_len_l(reg_CH2_LEN_L_len_l),                      
    // .reg_CH2_LEN_H_len_h(reg_CH2_LEN_H_len_h),                      

    // .reg_CH2_CFG_datawidth(reg_CH2_CFG_datawidth),                    

    // .reg_TESTMODE_reserved(reg_TESTMODE_reserved),                    
    // .reg_TESTMODE_dch_pulse(reg_TESTMODE_dch_pulse)                       
);

npu_buffer_manager u_bm(
    .clk_i                      (   clk                    ),          
    .rst_n                      (   rst_n                  ),
    //trigger signal   
    .conv_start_i               (   conv_start             ),
    .conv_finish_o              (   conv_end               ),
    //bank A ram interface 
    .bankA_cs_o                 (   bankA_bm_cs            ),
    .bankA_we_o                 (   bankA_bm_we            ),
    .bankA_addr_o               (   bankA_bm_addr          ),
    .bankA_data_in_o            (   bankA_bm_din           ),
    .bankA_byte_enable_o        (   bankA_bm_byte_en       ),
    .bankA_data_out_i           (   bankA_bm_dout          ),
    //bank B ram interface 
    .bankB_cs_o                 (   bankB_bm_cs            ),
    .bankB_we_o                 (   bankB_bm_we            ),
    .bankB_addr_o               (   bankB_bm_addr          ),
    .bankB_data_in_o            (   bankB_bm_din           ),
    .bankB_byte_enable_o        (   bankB_bm_byte_en       ),
    .bankB_data_out_i           (   bankB_bm_dout          ),
    //configuration registers 
    .reg_CONV_MODE_mode         (   reg_CONV_MODE_mode     ),
    .reg_CONV_MODE_upsample     (   reg_CONV_MODE_upsample ),
    .reg_FM_ROW_row             (   reg_FM_ROW_row         ),
    .reg_FM_COL_col             (   reg_FM_COL_col         ),
    .reg_FM_ICH_ich             (   reg_FM_ICH_ich         ),
    .reg_FM_OCH_ST_och_st       (   reg_FM_OCH_ST_och_st   ),
    .reg_FM_OCH_ED_och_ed       (   reg_FM_OCH_ED_och_ed   ),
    .reg_CONV_MODE_AB_order     (   reg_CONV_MODE_AB_order ),
    // .reg_CONV_MODE_output_bw    (   reg_flop_other_CONV_MODE_output_bw_arr[0]   ),
    // .reg_CONV_MODE_input_bw     (   reg_flop_other_CONV_MODE_input_bw_arr [0]   ),
    .reg_MEM_IN1_offset_x       (   reg_MEM_IN1_offset_x   ),
    .reg_MEM_IN1_offset_y       (   reg_MEM_IN1_offset_y   ),
    .reg_MEM_IN2_offset_x       (   reg_MEM_IN2_offset_x   ),
    .reg_MEM_IN2_offset_y       (   reg_MEM_IN2_offset_y   ),
    .reg_MEM_OUT_offset_x       (   reg_MEM_OUT_offset_x   ),
    .reg_MEM_OUT_offset_y       (   reg_MEM_OUT_offset_y   ),
    .reg_CROP_row_st            (   reg_CROP_row_st        ),
    .reg_CROP_col_st            (   reg_CROP_col_st        ),
    .reg_CROP_ROW_row_out       (   reg_CROP_ROW_row_out   ),
    .reg_CROP_COL_col_out       (   reg_CROP_COL_col_out   ),
    .reg_PAD1_t                 (   reg_PAD1_t             ),
    .reg_PAD1_b                 (   reg_PAD1_b             ),
    .reg_PAD2_l                 (   reg_PAD2_l             ),
    .reg_PAD2_r                 (   reg_PAD2_r             ),
    .reg_CONV_MODE_full_ch      (   reg_CONV_MODE_full_ch  ),
    .reg_NL_MODE_pool_en        (   reg_NL_MODE_pool_en    ),
    .en_i                       (   en || reg_CTRL1_en     ),
    //from row_col_num_manager 
    .nl_col_num_i               (   nl_col_num             ),
    .nl_row_num_i               (   nl_row_num             ), 
    .rbm_col_num_pe_i           (   rbm_col_num_pe         ),
    //data path read port   
    .fm_out_o                   (   fm_out                 ), 
    .fm_out_irdy_o              (   fm_out_irdy_bm         ), 
    .fm_out_trdy_i              (   fm_in_trdy_cu          ), 
    .fm_out_last_o              (   fm_out_last            ), 
    .fm_out_row_valid_o         (   fm_out_row_valid       ), 
    .fm_out_ch_valid_o          (   fm_out_ch_valid        ), 
    //data path write port  
    .fm_in_i                    (   fm_in                  ), 
    .fm_in_row_valid_i          (   fm_in_row_valid        ), 
    .fm_in_irdy_i               (   fm_out_irdy_trunc      ), 
    .fm_in_trdy_o               (   fm_in_trdy_bm          ), 
    .fm_in_last_i               (   fm_in_last             ), 
    .fm_in_ch_valid_i           (   fm_in_ch_valid         ), 
    .datapath_finish_i          (   datapath_finish        ), 
    .row_frame_p                (   row_frame_p            )
);  

npu_ram_arbiter u_arb( 
    .clk                        (   clk                       ),
    .rst_n                      (   rst_n                     ),
    .cs_psum                    (   cs_spad_o                 ),
    .byte_en_psum               (   byte_en_spad_o            ),
    .addr_psum_wr               (   addr_spad_o               ),
    .we_en_psum                 (   we_spad_o                 ),
    .data_psum_w                (   data_w_spad_o             ),
    .data_psum_r                (   data_r_arb_o              ),
    .data_psum_trdy_o           (   data_trdy_arb_o           ),
    .bm_bankA_cs_i              (   bankA_cs_o                ),
    .bm_bankA_we_i              (   bankA_we_o                ),
    .bm_bankA_addr_i            (   bankA_addr_o              ),
    .bm_bankA_data_in_i         (   bankA_data_in_o           ),
    .bm_bankA_byte_enable_i     (   bankA_byte_enable_o       ),
    .bm_bankA_data_out_o        (   bankA_data_out_i          ),
    .bm_bankB_cs_i              (   bankB_cs_o                ),
    .bm_bankB_we_i              (   bankB_we_o                ), 
    .bm_bankB_addr_i            (   bankB_addr_o              ),
    .bm_bankB_data_in_i         (   bankB_data_in_o           ),
    .bm_bankB_byte_enable_i     (   bankB_byte_enable_o       ),
    .bm_bankB_data_out_o        (   bankB_data_out_i          ),
    .sram_bankA_cs_o            (   bankA_cs_arb_o            ),
    .sram_bankA_byte_enable_o   (   bankA_byte_enable_arb_o   ),
    .sram_bankA_we_o            (   bankA_we_arb_o            ),
    .sram_bankA_addr_o          (   bankA_addr_arb_o          ),
    .sram_bankA_data_in_o       (   bankA_data_write_arb_o    ),
    .sram_bankA_data_out_i      (   bankA_data_read_sram_o    ),
    .sram_bankB_cs_o            (   bankB_cs_arb_o            ),
    .sram_bankB_byte_enable_o   (   bankB_byte_enable_arb_o   ),
    .sram_bankB_we_o            (   bankB_we_arb_o            ),
    .sram_bankB_addr_o          (   bankB_addr_arb_o          ),
    .sram_bankB_data_in_o       (   bankB_data_write_arb_o    ),
    .sram_bankB_data_out_i      (   bankB_data_read_sram_o    ),
    .reg_CONV_MODE_AB_order     (   reg_CONV_MODE_AB_order    )
);  

npu_buffer u_npu_buffer (
    .clk           ( clk                     ),
    .rst_n         ( rst_n                   ),    
    .en            ( en || reg_CTRL1_en      ),
    .sel_cpu_npu   ( sel_cpu_npu             ),
    // Bank interface: From buffer manager
    .A_bm_cs       ( bankA_cs_arb_o          ),
    .A_bm_we       ( bankA_we_arb_o          ),
    .A_bm_addr     ( bankA_addr_arb_o        ), //different from doc
    .A_bm_din      ( bankA_data_write_arb_o  ), //dif from doc
    .A_bm_byte_en  ( bankA_byte_enable_arb_o ),
    .A_bm_dout     ( bankA_data_read_sram_o  ), //dif from doc
    .B_bm_cs       ( bankB_cs_arb_o          ),
    .B_bm_we       ( bankB_we_arb_o          ),
    .B_bm_addr     ( bankB_addr_arb_o        ), //different from doc
    .B_bm_din      ( bankB_data_write_arb_o  ), //dif from doc
    .B_bm_byte_en  ( bankB_byte_enable_arb_o ),
    .B_bm_dout     ( bankB_data_read_sram_o  ), //dif from doc

    // Bank interface: From DMA
    .A_dma_cs        ( bankA_dma_cs        ),
    .A_dma_we        ( bankA_dma_we        ),
    .A_dma_addr      ( bankA_dma_addr      ), //different from doc
    .A_dma_din       ( bankA_dma_din       ), //dif from doc
    .A_dma_byte_en   ( bankA_dma_byte_en   ),
    .A_dma_dout      ( bankA_dma_dout      ), //dif from doc
    .B_dma_cs        ( bankB_dma_cs        ),
    .B_dma_we        ( bankB_dma_we        ),
    .B_dma_addr      ( bankB_dma_addr      ), //different from doc
    .B_dma_din       ( bankB_dma_din       ), //dif from doc
    .B_dma_byte_en   ( bankB_dma_byte_en   ),
    .B_dma_dout      ( bankB_dma_dout      )
);

cm_top u_cm_top (
    // Clock and Reset
    .clk(clk),
    .rst_n(rstn),

    // Top Signal
    .ifu_interrupt(ifu_interrupt),

    // AHB Master Interface
    .m_i_hready(m_i_hready),
    .m_i_hresp(m_i_hresp),
    .m_i_hrdata(m_i_hrdata),
    .m_i_hburst(m_i_hburst),
    .m_o_haddr(m_o_haddr),
    .m_o_hwrite(m_o_hwrite),
    .m_o_hsize(m_o_hsize),
    .m_o_htrans(m_o_htrans),
    .m_o_hwdata(m_o_hwdata),
    .m_o_hburst(m_o_hburst),

    // AHB Slave Interface
    .s_i_hsel(s_i_hsel),
    .s_i_haddr(s_i_haddr),
    .s_i_hwrite(s_i_hwrite),
    .s_i_hsize(s_i_hsize),
    .s_i_htrans(s_i_htrans),
    .s_i_hreadyin(s_i_hreadyin),
    .s_i_hwdata(s_i_hwdata),
    .s_o_hreadyout(s_o_hreadyout),
    .s_o_hresp(s_o_hresp),
    .s_o_hrdata(s_o_hrdata),

    // Internal Control for NPU
    .conv_end(conv_end),
    .reg_inc(reg_inc),
    .npu_wr_idx(npu_wr_idx),
    .npu_wr_val(npu_wr_val),
    .interrupt(interrupt),
    .conv_busy(conv_busy),
    .conv_start(conv_start),

    // DMA
    .dma_start(dma_start),
    .sel_cpu_npu(sel_cpu_npu),

    // Launch
    .base_reg_addr(base_reg_addr),
    .enable(enable),
    .go(go),
    .CDMA_INTERRUPT(CDMA_INTERRUPT)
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
    .clk_ahb                    (   clk                             ),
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