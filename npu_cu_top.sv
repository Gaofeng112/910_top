// CU top module without psum deliver
module npu_cu_top #(
    parameter W_data = 16,
    parameter W_wt = 8,
    parameter W_mul = W_data + W_wt + 1,
    parameter W_psum = 32
)(
    // system interface
    input  logic                                    clk                  ,
    input  logic                                    rst_n                ,
    input  logic                                    npu_en               ,
    input  logic                                    conv_finish_i        ,
    input  logic [7:0]                              mode_i               ,  // 0:BYPASS, 1:3*3, 2:3*3RGBA, 3:3*3DW, 4:1*1
    input  logic                                    pool_en_i            ,
    input  logic [1:0]                              trim_i               ,  // 0:stride = 1; 1:stride = 2
    input  logic [7:0]                              row_frame_num_i      ,  // num of row frames per channel group
    input  logic [1:0]                              MATMUL_round_mode    ,
    input  logic [3:0]                              coarse_shift_value   ,
    input  logic [3:0]                              fine_shift_vaule     ,

    // cu input feature map interface
    input  logic [7:0][9:0][W_data-1:0]             fm_i                 ,  // feature map in 
    input  logic                                    fm_in_irdy_i         ,  // rbm to CU irdy
    output logic                                    fm_in_trdy_o         ,  // CU to rbm trdy
    input  logic                                    fm_in_last_i         ,  // featrue map in last
    input  logic [9:0]                              fm_row_valid_i       ,  // input feature map row valid
    input  logic [7:0]                              fm_ich_valid_i       ,  // input channel valid
    
    // cu output psum interface
    output logic [3:0][7:0][W_psum+2:0]             psum_o               ,   // output psum, inculde 8row, 16feature
    output logic                                    psum_out_irdy_o      ,   // CU to psum irdy
    input  logic                                    psum_out_trdy_i      ,   // psum to CU trdy
    output logic                                    psum_out_last_o      ,
    output logic [7:0]                              psum_row_valid_o     ,   // output psum row valid
    // param interface
    input  logic                                    param_rdy            ,

    // weight interface    
    output logic                                    weight_load_req_o    ,    // finish one channel group need to load new weight
    input   logic   [48*W_wt-1:0]                   wt_data_i            ,
    output  logic   [48*W_wt-1:0]                   wt_data_out          ,
    input   logic   [8:0]                           wt_ich_group_count_i ,
    input   logic   [8:0]                           wt_ich_group_count_o ,
    input   logic                                   wt_fifo_req_i        ,
    output  logic                                   wt_fifo_req_o        
);

logic [7:0][9:0][W_data-1:0]                data_col_0         ;
logic [7:0][9:0][W_data-1:0]                data_col_1         ;
logic [3:0][9:0][W_data-1:0]                data_col_0_16      ;
logic [3:0][9:0][W_data-1:0]                data_col_1_16      ;
logic [3:0][9:0][W_data-1:0]                fm_i_16            ;
logic [3:0][7:0][8:0]                       cu_en              ;
logic [7:0]                                 mode               ;
logic                                       pipe_stall_psum    ;
logic [3:0][7:0][8:0][W_mul-1:0]            mul                ;
logic [1:0]                                 rf_s3              ;          
logic                                       psum_out_rdy       ;
logic                                       element_wise_irdy  ;
logic                                       reset              ;
logic [1:0]                                 trim               ;
logic                                       pool_en            ;
logic [7:0]                                 row_frame_count_dly;
logic [3:0][7:0][W_psum+2:0]                elementwise_add    ;

//weight interface
logic [3:0][8:0][W_wt-1:0]                  wt_i                    ;   // 4 channels and 9 weights input from weight_buffer block  
logic                                       pre_load_weight_rdy_i   ;   // weight_buffer block preload weight ready or not
logic [2:0]                                 count_conv_o            ;
logic [1:0]                                 count_ch_o              ;

npu_cu_control #(W_data, W_wt, W_psum) u_npu_cu_control (
    // system interface
    .clk                            ( clk                           ),
    .rst_n                          ( rst_n                         ),
    .npu_en                         ( npu_en                        ),
    .conv_finish_i                  ( conv_finish_i                 ),
    .mode_i                         ( mode_i                        ),
    .pool_en_i                      ( pool_en_i                     ),
    .trim_i                         ( trim_i                        ),
    .row_frame_num_i                ( row_frame_num_i               ),
  // cu input feature map interface   
    .fm_i                           ( fm_i                          ),
    .fm_in_irdy_i                   ( fm_in_irdy_i                  ),
    .fm_in_trdy_o                   ( fm_in_trdy_o                  ),
    .fm_in_last_i                   ( fm_in_last_i                  ),
    .fm_row_valid_i                 ( fm_row_valid_i                ),
    .fm_ich_valid_i                 ( fm_ich_valid_i                ),
    // cu output psum interface  
    .psum_out_irdy_o                ( psum_out_irdy_o               ),
    .psum_out_trdy_i                ( psum_out_trdy_i               ),
    .psum_out_last_o                ( psum_out_last_o               ),
    .psum_row_valid_o               ( psum_row_valid_o              ),
    // param interface
    .param_rdy                      (param_rdy                      ) ,
    // weight interface
    .pre_load_weight_rdy_i          ( pre_load_weight_rdy_i         ),
    .weight_load_req_o              ( weight_load_req_o             ),
    .count_conv_o                   ( count_conv_o                  ),
    .count_ch_o                     ( count_ch_o                    ),
    // internal interface
    .data_col_0                     ( data_col_0                    ),
    .data_col_1                     ( data_col_1                    ),
    .data_col_0_16                  ( data_col_0_16                 ),
    .data_col_1_16                  ( data_col_1_16                 ),
    .fm_i_16                        ( fm_i_16                       ),
    .cu_en                          ( cu_en                         ),
    .mode                           ( mode                          ),
    .pipe_stall_psum                ( pipe_stall_psum               ),
    .rf_s3                          ( rf_s3                         ),
    .element_wise_irdy              ( element_wise_irdy             ),
    .reset                          ( reset                         ),
    .trim                           ( trim                          ),
    .row_frame_count_dly            ( row_frame_count_dly           ),
    .pool_en                        ( pool_en                       ),
    .psum_out_rdy                   ( psum_out_rdy                  )
);

npu_cu_mul #(W_data, W_wt, W_mul, W_psum) u_npu_cu_mul (
    .clk                   (clk            ),
    .rst_n                 (rst_n          ),
    .pipe_stall_psum       (pipe_stall_psum),
    .mode                  (mode           ),
    .cu_en                 (cu_en          ),
    .wt_i                  (wt_i           ),
    .fm_i                  (fm_i           ),
    .data_col_0            (data_col_0     ),
    .data_col_1            (data_col_1     ),
    .data_col_0_16         (data_col_0_16  ),
    .data_col_1_16         (data_col_1_16  ),
    .fm_i_16               (fm_i_16        ),
    .count_conv_o          (count_conv_o   ), 
    .mul                   (mul            )
);

npu_cu_add #(W_data, W_wt, W_mul, W_psum) u_npu_cu_add (
    .clk                         (clk                ),
    .rst_n                       (rst_n              ),
    .reset                       (reset              ),
    .mode                        (mode               ),   
    .trim                        (trim               ),
    .round_mode                  (MATMUL_round_mode  ),
    .coarse_shift_value          (coarse_shift_value ),
    .fine_shift_vaule            (fine_shift_vaule   ),
    .pipe_stall_psum             (pipe_stall_psum    ),
    .count_conv_o                (count_conv_o       ),
    .elementwise_add             (elementwise_add    ),
    .fm_i_16                     (fm_i_16            ),
    .rf_s3                       (rf_s3              ),
    .psum_out_rdy                (psum_out_rdy       ),
    .row_frame_count_dly         (row_frame_count_dly),
    .psum_o                      (psum_o             ),  // output psum, inculde 8row, 16feature
    .mul                         (mul                )
);

npu_elementwise_add #(W_data, W_wt, W_mul, W_psum) u_npu_elementwise_add (
    .clk                            ( clk                           ),
    .rst_n                          ( rst_n                         ),
    .wt_i                           ( wt_i                          ),
    .fm_i_16                        ( fm_i_16                       ),
    .data_col_0_16                  ( data_col_0_16                 ),
    .fm_in_irdy_i                   ( fm_in_irdy_i                  ),
    .element_wise_irdy              ( element_wise_irdy             ),
    .pipe_stall_psum                ( pipe_stall_psum               ),
    .elementwise_add                ( elementwise_add               )
);


npu_weight_block u_npu_weight_block(
    .clk                    (clk                        ),
    .rst_n                  (rst_n                      ),
    .weight_load_req        (weight_load_req_o          ),
    .mode_i                 (mode_i                     ),
    .pool_en_i              (pool_en_i                  ),
    .conv_idx               (count_conv_o               ),
    .count_ch               (count_ch_o                 ),
    .data_in                (wt_data_i                  ),
    .cu_wt_pre_rdy          (pre_load_weight_rdy_i      ),
    .cu_wt_out              (wt_i                       ),
    .weight_data_out        (wt_data_out                ),
    .ich_group_count_i      (wt_ich_group_count_i       ),
    .ich_group_count_o      (wt_ich_group_count_o       ),
    .fifo_req_i             (wt_fifo_req_i              ),
    .fifo_req_o             (wt_fifo_req_o              )
);

endmodule