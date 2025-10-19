module npu_read_buffer_manager_top(
    input   logic                       clk_i,
    input   logic                       rst_n,
    
    // 系统控制信号
    input   logic                       sys_en_i,                   // 系统全局使能
    input   logic                       conv_start_i,               // 卷积开始触发信号
    output  logic                       conv_done_o,                // 卷积完成信号
    
    // 配置寄存器接口
    input   logic   [10:0]              reg_MEM_IN1_offset_x,       // mat1的x偏移
    input   logic   [3:0]               reg_MEM_IN1_offset_y,       // mat1的y偏移
    input   logic   [10:0]              reg_MEM_IN2_offset_x,       // mat2的x偏移
    input   logic   [3:0]               reg_MEM_IN2_offset_y,       // mat2的y偏移
    input   logic   [7:0]               reg_CONV_MODE_mode,         // 卷积模式
    input   logic   [10:0]              reg_FM_ROW1_row,            // mat1的总行数
    input   logic   [10:0]              reg_FM_COL1_col,            // mat1的总列数
    input   logic   [10:0]              reg_FM_ROW2_row,            // mat2的总行数
    input   logic   [10:0]              reg_FM_COL2_col,            // mat2的总列数
    
    // SRAM接口
    output  logic   [15:0]              sram_cs_o,                  // SRAM片选信号
    output  logic   [15:0][10:0]        sram_addr_o,                // SRAM地址
    input   logic   [15:0][127:0]       sram_data_i,                // SRAM读取数据
    
    // 输出接口
    output  logic                       result_valid_o,             // 结果有效信号
    output  logic                       result_last_o,              // 最后一个结果标志
    output  logic   [7:0][9:0][15:0]    result_data_o,              // 结果数据
    input   logic                       result_ready_i,             // 下游模块准备接收数据
    
    // 调试接口
    output  logic   [9:0]               debug_row_valid_o,          // 行有效信号
    output  logic   [7:0]               debug_col_valid_o           // 列有效信号
);

    // 内部信号定义
    logic                               mat_fm_out_irdy;            // 矩阵输出准备好
    logic                               mat_fm_out_last;            // 矩阵输出最后一个
    logic   [9:0]                       mat_row_valid;              // 矩阵行有效
    logic   [7:0]                       mat_col_valid;              // 矩阵列有效
    logic   [7:0][9:0][15:0]            mat_fm_out;                 // 矩阵输出数据
    
    // 状态机定义
    typedef enum logic [1:0] {
        IDLE,           // 空闲状态
        PROCESSING,     // 处理中
        DONE            // 完成状态
    } state_t;
    
    state_t current_state, next_state;
    
    // 状态机逻辑
    always_ff @(posedge clk_i or negedge rst_n) begin
        if (~rst_n) begin
            current_state <= IDLE;
        end else begin
            current_state <= next_state;
        end
    end
    
    // 状态转换逻辑
    always_comb begin
        next_state = current_state;
        
        case (current_state)
            IDLE: begin
                if (conv_start_i && sys_en_i)
                    next_state = PROCESSING;
            end
            
            PROCESSING: begin
                // 当处理完成时转换到DONE状态
                // 这里可以根据实际需求设置完成条件
                if (mat_fm_out_last && mat_fm_out_irdy && result_ready_i)
                    next_state = DONE;
            end
            
            DONE: begin
                next_state = IDLE;
            end
            
            default: next_state = IDLE;
        endcase
    end
    
    // 输出控制逻辑
    always_ff @(posedge clk_i or negedge rst_n) begin
        if (~rst_n) begin
            conv_done_o <= 1'b0;
        end else if (current_state == DONE) begin
            conv_done_o <= 1'b1;
        end else begin
            conv_done_o <= 1'b0;
        end
    end
    
    // 例化npu_read_buffer_manager_mat模块
    npu_read_buffer_manager_mat u_npu_read_buffer_manager_mat (
        .clk_i              (clk_i),
        .rst_n              (rst_n),
        .conv_start_i       (conv_start_i),
        
        // SRAM接口连接
        .read_cs_o          (sram_cs_o),
        .read_addr_o        (sram_addr_o),
        .read_data_out_i    (sram_data_i),
        
        // 配置寄存器连接
        .reg_MEM_IN1_offset_x (reg_MEM_IN1_offset_x),
        .reg_MEM_IN1_offset_y (reg_MEM_IN1_offset_y),
        .reg_MEM_IN2_offset_x (reg_MEM_IN2_offset_x),
        .reg_MEM_IN2_offset_y (reg_MEM_IN2_offset_y),
        .reg_CONV_MODE_mode   (reg_CONV_MODE_mode),
        .reg_FM_ROW1_row      (reg_FM_ROW1_row),
        .reg_FM_COL1_col      (reg_FM_COL1_col),
        .reg_FM_ROW2_row      (reg_FM_ROW2_row),
        .reg_FM_COL2_col      (reg_FM_COL2_col),
        .en_i                 (sys_en_i),
        
        // 输出接口连接
        .fm_out_o           (mat_fm_out),
        .fm_out_irdy_o      (mat_fm_out_irdy),
        .fm_out_trdy_i      (result_ready_i),
        .fm_out_last_o      (mat_fm_out_last),
        .fm_out_row_valid_o (mat_row_valid),
        .fm_out_ch_valid_o  (mat_col_valid)
    );
    
    // 输出信号连接
    assign result_valid_o = mat_fm_out_irdy;
    assign result_last_o = mat_fm_out_last;
    assign result_data_o = mat_fm_out;
    assign debug_row_valid_o = mat_row_valid;
    assign debug_col_valid_o = mat_col_valid;
    
    // 调试信息
    // synthesis translate_off
    always_ff @(posedge clk_i) begin
        if (conv_start_i)
            $display("Info: 卷积开始，模式=%0d", reg_CONV_MODE_mode);
            
        if (mat_fm_out_irdy && result_ready_i)
            $display("Info: 数据传输中，last=%0d", mat_fm_out_last);
            
        if (current_state == DONE)
            $display("Info: 卷积完成");
    end
    // synthesis translate_on

endmodule