module datapath_top #(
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
)(
    input    logic                                      clk                  ,  
    input    logic                                      rst_n                ,  
	// SRAM CONTROL     
	input    logic                                      sel_cpu_npu_i        , //dma or npu read
    // DMA interface    
    input    logic   [15:0]                             dma_lut_cs           ,
    input    logic   [15:0]                             dma_lut_we           ,
    input    logic   [15:0][11:0]                       dma_lut_addr         ,
    input    logic   [15:0][15:0]                       dma_lut_din          ,
    input    logic   [15:0][1:0]                        dma_lut_byte_en      ,
    output   logic   [15:0][15:0]                       dma_lut_dout         ,   
    //configure register
    input    logic                                      npu_en               ,  
    input    logic                                      conv_busy_i          ,
    input    logic   [11:0]                             fm_ich_num_i         ,
    input    logic                                      conv_start_i         ,
    input    logic                                      conv_finish_i        , 
    input    logic                                      mode_i               ,  
    input    logic                                      trim_i               ,  
    input    logic                                      ch_st_i              ,        
    input    logic                                      full_ch_i            , 
    input    logic   [11:0]                             fm_och_num_st        ,
    input    logic   [11:0]                             fm_och_num_ed        ,      
    input    logic                                      nl_en_i              ,  
    input    logic   [1:0]                              psum_round_mode_i    ,
    input    logic   [1:0]                              MATMUL_round_mode    ,  
    input    logic   [1:0]                              pool_round_mode_i    ,
    input    logic   [1:0]                              relu_round_mode_i    ,
    input    logic   [1:0]                              bn_round_mode_i      ,
    input    logic                                      bn_en_i              ,  
    input    logic                                      pool_en_i            , 
    input    logic   [1:0]                              lut_en_i             , 
    input    logic                                      relu_en_i            ,  
    input    logic   [1:0]                              relu_mode_i          ,
    input    logic   [1:0]                              pool_stride_i        ,
    input    logic                                      pool_kernel_i        ,
    input    logic   [1:0]                              pool_mode_i          ,
    input    logic   [1:0]                              pool_pad_t_i         ,   
    input    logic   [1:0]                              pool_pad_b_i         ,
    input    logic   [1:0]                              pool_pad_l_i         ,
    input    logic   [1:0]                              pool_pad_r_i         ,
    input    logic   [10:0]                             row_col_num          ,
    input    logic   [10:0]                             offset_x_i           ,
    input    logic   [3:0]                              offset_y_i           ,
    // npu_row_col_num_manager interface
    input    logic   [7:0]                              row_frame_num_i      ,
    input    logic   [10:0]                             cu2nl_row_num        ,
    input    logic   [10:0]                             cu2nl_col_num        ,
    input    logic   [10:0]                             nl2wbm_col_num       ,
    // cu input feature map interface
    input    logic   [7:0][9:0][W_data-1:0]             fm_i                 ,  // feature map in 
    input    logic                                      fm_in_irdy_i         ,  // rbm to CU irdy
    output   logic                                      fm_in_trdy_o         ,  // CU to rbm trdy
    input    logic                                      fm_in_last_i         ,  // featrue map in last
    input    logic   [9:0]                              fm_row_valid_i       ,  // input feature map row valid
    input    logic   [7:0]                              fm_ich_valid_i       ,  // input channel valid
    //scratchpad interface 
    input    logic                                      spad_out_trdy_arb    ,
    output   logic   [15:0]                             cs_o                 ,
    output   logic   [15:0]                             en_we_o              ,
    output   logic   [15:0][15:0]                       byte_en_o            ,
    output   logic   [15:0][10:0]                       addr_o               ,
    output   logic   [15:0][4*W_psum-1:0]               data_write_o         ,
    input    logic   [15:0][4*W_psum-1:0]               data_read_i          ,

    //nl interface
    output   logic                                      row_frame_p          ,
    input    logic                                      fm_out_trdy_i        ,
    output   logic                                      fm_out_irdy_o        ,	//nl_out_output 1
    output   logic   [3:0][7:0][15:0]                   fm_out_o             ,	//nl_out_output 2
    output   logic                                      fm_out_last_o        ,   //nl_out_output 3
    output   logic   [7:0]                              fm_out_row_valid_o   ,	//nl_out_output 4
    output   logic   [3:0]                              fm_out_ch_valid_o    ,	//nl_out_output 5
    output   logic                                      datapath_finish_o    ,

    // weight fifio interface    
    input    logic   [SFIFO_ADDRW-1:0]                  fifo_count           ,
    input    logic   [48*W_wt-1:0]                      wt_data_i            ,
    output   logic                                      fifo_req_o    
);



// cu  interface
logic [3:0][7:0][W_psum+2:0]      psum_o                ;   // output psum, inculde 8row, 16feature
logic                             psum_out_irdy_o       ;   // CU to psum irdy
logic                             psum_out_trdy_i       ;   // psum to CU trdy
logic                             psum_out_last_o       ;
logic [7:0]                       psum_row_valid_o      ;   // output psum row valid
logic [48*W_wt-1:0]               wt_data_out           ;   
// npu_wt_array interface
logic [3:0]                       coarse_shift_value    ;
logic [3:0]                       fine_shift_vaule      ;
logic [1:0]                       count_ch_coarse       ;
logic [1:0]                       count_ch_relu         ;
logic [1:0]                       count_ch_bn           ; 
logic                             param_rdy             ;
logic                             psum_load_req         ;
logic                             relu_load_req         ;
logic                             bn_load_req           ;
logic                             cu_weight_load_req    ;
logic [8:0]                       cu_ich_group_count_i  ;
logic [8:0]                       cu_ich_group_count_oo ;
logic [2:0]                       fifo_req_d            ;
logic                             wt_fifo_req_o         ;
logic [3:0][15:0]                 psum_bias_i           ;
logic [3:0][7:0]                  bn_beta_i             ;
logic [3:0][15:0]                 bn_gama_i             ;
logic [3:0][3:0]                  bn_shift_i            ;
logic [3:0][15:0]                 relu6_threshold_i     ;
logic [3:0][15:0]                 relu_prelu_a_i        ;

//scratchpad output  interface
logic                             nl_fm_in_irdy         ;
logic                             nl_fm_in_trdy         ;
logic [3:0][7:0][15:0]            nl_fm_in              ;     
logic                             nl_fm_in_last         ;
logic [3:0]                       nl_fm_och_valid       ;
logic [7:0]                       nl_fm_row_valid       ;

always_ff @(negedge rst_n, posedge clk) begin
    if(~rst_n)begin
        fifo_req_d <= 'b0 ;
    end else begin
        fifo_req_d[0] <=  fifo_req_o   ;
        fifo_req_d[1] <=  fifo_req_d[0];
        fifo_req_d[2] <=  fifo_req_d[1];
    end
end

npu_cu_top #(
    .W_data (W_data),
    .W_wt   (W_wt  ),
    .W_mul  (W_mul ),
    .W_psum (W_psum)
)u_npu_cu_top(
    // system interface
    .clk                   (clk                   ),
    .rst_n                 (rst_n                 ),
    .npu_en                (npu_en                ),
    .conv_finish_i         (conv_finish_i         ),
    .mode_i                (mode_i                ),  
    .pool_en_i             (pool_en_i             ),
    .trim_i                (trim_i                ),  
    .row_frame_num_i       (row_frame_num_i       ),  
    .MATMUL_round_mode     (MATMUL_round_mode     ),
    .coarse_shift_value    (coarse_shift_value    ),
    .fine_shift_vaule      (fine_shift_vaule      ),
    .fm_i                  (fm_i                  ),  
    .fm_in_irdy_i          (fm_in_irdy_i          ),  
    .fm_in_trdy_o          (fm_in_trdy_o          ),  
    .fm_in_last_i          (fm_in_last_i          ),  
    .fm_row_valid_i        (fm_row_valid_i        ),  
    .fm_ich_valid_i        (fm_ich_valid_i        ),  
    .psum_o                (psum_o                ),  
    .psum_out_irdy_o       (psum_out_irdy_o       ),  
    .psum_out_trdy_i       (psum_out_trdy_i       ),  
    .psum_out_last_o       (psum_out_last_o       ),
    .psum_row_valid_o      (psum_row_valid_o      ),  
    .param_rdy             (param_rdy             ),
    .weight_load_req_o     (cu_weight_load_req    ),  
    .wt_data_i             (wt_data_i             ),
    .wt_data_out           (wt_data_out           ),
    .wt_ich_group_count_i  (cu_ich_group_count_i  ),
    .wt_ich_group_count_o  (cu_ich_group_count_o  ),
    .wt_fifo_req_i         (fifo_req_d[2]         ),
    .wt_fifo_req_o         (wt_fifo_req_o         )  //
);

//npu_nl_pipe 与 WBM和npu_cu_top相连
npu_nl_pipe u_npu_nl_pipe
(
    .clk                 (clk               ),
    .rst_n               (rst_n             ),
	.sel_cpu_npu_i       (sel_cpu_npu_i     ), 
    .dma_lut_cs          (dma_lut_cs        ),
    .dma_lut_we          (dma_lut_we        ),
    .dma_lut_addr        (dma_lut_addr      ),
    .dma_lut_din         (dma_lut_din       ),
    .dma_lut_byte_en     (dma_lut_byte_en   ),
    .dma_lut_dout        (dma_lut_dout      ),   
    .nl_en_i             (nl_en_i           ), 
    .pool_round_mode_i   (pool_round_mode_i ),
    .relu_round_mode_i   (relu_round_mode_i ),
    .bn_round_mode_i     (bn_round_mode_i   ),
    .bn_en_i             (bn_en_i           ), 
    .pool_en_i           (pool_en_i         ), 
    .pool_stride_i       (pool_stride_i     ),
    .pool_kernel_i       (pool_kernel_i     ),
    .pool_mode_i         (pool_mode_i       ),
    .pool_pad_t_i        (pool_pad_t_i      ), 
    .pool_pad_b_i        (pool_pad_b_i      ),
    .pool_pad_l_i        (pool_pad_l_i      ),
    .pool_pad_r_i        (pool_pad_r_i      ),
    .lut_en_i            (lut_en_i          ),
    .relu_en_i           (relu_en_i         ),// 
    .relu_mode_i         (relu_mode_i       ),//
    .bn_beta_i           (bn_beta_i         ),//
    .bn_gama_i           (bn_gama_i         ),//
    .bn_shift_i          (bn_shift_i        ),//
    .relu6_threshold_i   (relu6_threshold_i ),//
    .relu_prelu_a_i      (relu_prelu_a_i    ),//
    .fm_in_trdy_o        (nl_fm_in_trdy     ),//
    .fm_in_irdy_i        (nl_fm_in_irdy     ),//
    .fm_in_i             (nl_fm_in          ),//
    .fm_in_last_i        (nl_fm_in_last     ),//
    .fm_in_row_valid_i   (nl_fm_row_valid   ),//
    .fm_in_ch_valid_i    (nl_fm_och_valid   ),//
    .fm_out_trdy_i       (fm_out_trdy_i     ),//
    .fm_out_irdy_o       (fm_out_irdy_o     ),//
    .fm_out_o            (fm_out_o          ),//
    .fm_out_last_o       (fm_out_last_o     ),// 
    .fm_out_row_valid_o  (fm_out_row_valid_o),//
    .fm_out_ch_valid_o   (fm_out_ch_valid_o ),//
    .row_frame_p         (row_frame_p       ),//
    .conv_trim           (trim_i            ),//
    .cu2nl_row_num       (cu2nl_row_num     ),//
    .cu2nl_col_num       (cu2nl_col_num     ),//
    .row_frame_num       (row_frame_num_i   ),//
    .nl2wbm_col_num      (nl2wbm_col_num    ),//
    .conv_start_i        (conv_start_i      ),//
    .relu_load_req_o     (relu_load_req     ),//
    .bn_load_req_o       (bn_load_req       ),//
    .param_rdy           (param_rdy         ),//
    .npu_en              (npu_en            ),//
    .conv_finish_i       (conv_finish_i     ),//
    .count_ch_relu_o     (count_ch_relu     ),//
    .count_ch_bn_o       (count_ch_bn       ),//
    .mode_i              (mode_i            ) //
);

//npu_scratchpad_pipe 与 npu_cu_top,npu_ram_arbiter和npu_nl_pipe相连
npu_scratchpad_pipe #(
    .W_psum (W_psum),
    .DEPTH  (DEPTH )
)u_npu_scratchpad_pipe(
    .clk                 (clk               ),//
    .rst_n               (rst_n             ),//
    .mode_i              (mode_i            ),//
    .trim_i              (trim_i            ),// 
    .pool_en_i           (pool_en_i         ),//
    .psum_round_mode_i   (psum_round_mode_i ),//

    .fm_i                (psum_o            ),  //
    .fm_in_last_i        (psum_out_last_o   ), // 
    .row_frame_num       (row_frame_num_i   ), // 
    .fm_ich_num          (fm_ich_num_i      ), // 
    .fm_in_irdy_i        (psum_out_irdy_o   ),  //
    .fm_row_valid_i      (psum_row_valid_o  ), // 
    .fm_in_trdy_o        (psum_out_trdy_i   ), // 
    
    .fm_row_valid_o      (nl_fm_row_valid   ), //  
    .bias_i              (psum_bias_i       ),//

    .fm_o                (nl_fm_in          ),//
    .fm_out_last_o_nl    (nl_fm_in_last     ), //
    .fm_och_valid_o      (nl_fm_och_valid   ), //  
    .fm_out_irdy_o_nl    (nl_fm_in_irdy     ), //
    .fm_out_trdy_i_nl    (nl_fm_in_trdy     ), //  
    .fm_out_trdy_i_arb   (spad_out_trdy_arb ), //
    .ch_st_i             (ch_st_i           ), // 
    .full_ch_i           (full_ch_i         ), //
    .datapath_finish_o   (datapath_finish_o ), //
    .psum_load_req_o     (psum_load_req     ), //
    .param_rdy           (param_rdy         ), //
    .npu_en              (npu_en            ), //
    .conv_finish_i       (conv_finish_i     ), //
    .conv_start_i        (conv_start_i      ), //
    .fine_shift_i        (fine_shift_vaule  ),//
    .coarse_shift_value  (coarse_shift_value),//
    .count_ch_coarse_o   (count_ch_coarse   ),//
    .cs_o                (cs_o              ),//
    .en_we_o             (en_we_o           ),//
    .byte_en_o           (byte_en_o         ),//
    .addr_o              (addr_o            ),//
    .data_write_o        (data_write_o      ),//
    .data_read_i         (data_read_i       ),//
    .row_col_num         (row_col_num       ),//
    .offset_x_i          (offset_x_i        ),//
    .offset_y_i          (offset_y_i        ) //

);

// wt_array  与 DMA,npu_cu_top,npu_nl_pipe相连
npu_wt_array #(
    .W_wt           (W_wt          ),
    .W_coarse_shift (W_coarse_shift),
    .W_fine_shift   (W_fine_shift  ),
    .W_bias         (W_bias        ),
    .W_bn_beta      (W_bn_beta     ),
    .W_bn_gamma     (W_bn_gamma    ),
    .W_bn_shift     (W_bn_shift    ),
    .W_prelu_alpha  (W_prelu_alpha ),
    .W_relu6_th     (W_relu6_th    ),
	.SFIFO_ADDRW    (SFIFO_ADDRW   )
)u_npu_wt_array(
    .clk                        (clk                       ),
    .rst_n                      (rst_n                     ),
    .fm_och_num_st              (fm_och_num_st             ),//
    .fm_och_num_ed              (fm_och_num_ed             ),// 
    .fifo_count                 (fifo_count                ),//
    .fm_ich_num                 (fm_ich_num_i              ), //         
    .wt_fifo_req_i              (wt_fifo_req_o             ), //
    .weight_load_req_i          (cu_weight_load_req        ),//             
    .mode                       (mode_i                    ),//
    .pool_en_i                  (pool_en_i                 ),//
    .count_ch_coarse_i          (count_ch_coarse           ),//
    .count_ch_relu_i            (count_ch_relu             ),//
    .count_ch_bn_i              (count_ch_bn               ),//             
    .psum_load_req_i            (psum_load_req             ),//
    .bn_load_req_i              (bn_load_req               ),//
    .relu_load_req_i            (relu_load_req             ),//
    .psum_coarse_shift_o        (coarse_shift_value        ),//
    .psum_bias_o                (psum_bias_i               ),//
    .psum_fine_shift_o          (fine_shift_vaule          ),//
    .bn_beta_o                  (bn_beta_i                 ),//
    .bn_gama_o                  (bn_gama_i                 ),//
    .bn_shift_o                 (bn_shift_i                ),//
    .relu6_threshold_o          (relu6_threshold_i         ),//
    .relu_prelu_a_o             (relu_prelu_a_i            ),//
    .pre_load_param_rdy_o       (param_rdy                 ),//s
    .fifo_req_o                 (fifo_req_o                ),//
    .conv_busy_i                (conv_busy_i               ),//
    .npu_en                     (npu_en                    ),//
    .conv_finish_i              (conv_finish_i             ),//
    .conv_start_i               (conv_start_i              ),//
    .ich_group_count_o          (cu_ich_group_count_i      ),//
    .ich_group_count_i          (cu_ich_group_count_o      ),//
    .wt_data_i                  (wt_data_out               ) //
);


endmodule