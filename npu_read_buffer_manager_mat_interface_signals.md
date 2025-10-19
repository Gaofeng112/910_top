# npu_read_buffer_manager_mat 接口信号说明

## 1) 时钟与复位
- input logic clk_i
  - 系统时钟信号。模块内部寄存器与状态机在 clk_i 的上升沿更新。
- input logic rst_n
  - 低有效复位。rst_n=0 时，模块寄存器与内部状态清零或回到初始态；rst_n=1 恢复正常工作。

## 2) 全局使能与启动触发
- input logic en_i
  - 全局开关。关闭（0）时模块不响应，内部寄存器保持或清零（视具体实现），防止在未使能情况下误操作。
- input logic conv_start_i
  - 运算启动触发信号。在其有效的时刻，将所有“配置寄存器输入端口”的当前值一次性锁存到模块内部快照寄存器，确保本次运算过程中的配置参数稳定不变（实现运算的原子性）。

## 3) SRAM接口信号（外部存储阵列交互）
- output logic [15:0] read_cs_o
  - 读片选信号。16位，每一位对应一个SRAM Bank（也可视为阵列中一行/一片）。某位为1表示本周期选择该Bank进行读取。支持“并行多Bank读取”，可灵活选中部分Bank以节能。
- output logic [15:0][10:0] read_addr_o
  - 读地址信号。对每个Bank给出11位地址（2^11=2048），指示在该Bank内部要读取的地址单元。数组下标对应 read_cs_o 的位选择。
- input logic [15:0][127:0] read_data_out_i
  - 读数据输入。从16个Bank并行返回的数据，每个Bank一个128位数据。只有被 read_cs_o 选中的Bank，其返回的数据在当前周期被视为“有效并消费”。

说明：该组信号实现“并行多Bank读取”架构。模块根据内部地址生成器输出的 start_ind_x/y 以及矩阵模式，将逻辑坐标映射为物理SRAM地址与片选，实现高带宽数据获取。

## 4) 配置寄存器输入（在 conv_start_i 高时锁存）
- input logic [10:0] reg_MEM_IN1_offset_x
- input logic [3:0]  reg_MEM_IN1_offset_y
  - 矩阵1（mat1）的基地址偏移（逻辑起始位置）。用于定义本次运算中 mat1 在SRAM的起始坐标，属于“用户/算法视角”的逻辑地址，会在硬件中被映射到物理SRAM地址。
- input logic [10:0] reg_MEM_IN2_offset_x
- input logic [3:0]  reg_MEM_IN2_offset_y
  - 矩阵2（mat2）的基地址偏移（逻辑起始位置）。同上，用于定义 mat2 的起始坐标。
- input logic [7:0] reg_CONV_MODE_mode
  - 运算模式选择。典型取值：9 表示矩阵乘法（matmul），10 表示转置（transpose）。不同模式下，地址生成与状态机分支的遍历策略不同。
- input logic [10:0] reg_FM_ROW1_row
- input logic [10:0] reg_FM_COL1_col
  - 矩阵1的行数与列数（总尺寸）。用于确定遍历范围、输出有效位（row/ch 有效）生成、以及在计数边界处的“行/列跳转”行为。
- input logic [10:0] reg_FM_ROW2_row
- input logic [10:0] reg_FM_COL2_col
  - 矩阵2的行数与列数（总尺寸）。同上，用于控制 mat2 的访问与输出组织。

说明：这些输入端口通常由软件在启动前写好，conv_start_i 有效时被一次性锁存到模块内部。锁存后，即使外部 reg_* 发生变化，也不会影响正在进行的本轮运算。

## 5) 读端口输出（面向下游计算单元）
- output logic [7:0][9:0][15:0] fm_out_o
  - 特征图/矩阵数据输出。固定块大小为 10 行 × 8 列 × 16 位元素。模块将从多个Bank读回的128位数据按内部连线与选择逻辑并行重组，填充到该结构中。
- output logic fm_out_irdy_o
  - 输入就绪（Input Ready）。为高表示本模块已准备好一份新的 fm_out_o 数据块，可以发起一次传输。
- input logic fm_out_trdy_i
  - 传输就绪（Transfer Ready）。来自下游模块的握手反馈。只有当 fm_out_irdy_o 与 fm_out_trdy_i 同时为高时，才完成一次有效数据传输。
- output logic fm_out_last_o
  - 最后数据块指示。为高表示本轮（或当前维度）最后一个数据块被发送，用于通知下游一次数据序列的结束。不同模式下“最后”的判定略有差异：
    - matmul：通常指当前行的最后一个 mat1 子块完成；
    - transpose：通常指当前列的最后一个子块完成。
- output logic [9:0] fm_out_row_valid_o
  - 行有效掩码。指示 fm_out_o 中哪些行（最多10行）是有效数据，便于处理非整齐尺寸或需要 padding 的场景。
- output logic [7:0] fm_out_ch_valid_o
  - 列/通道有效掩码。指示 fm_out_o 中哪些列（最多8列）是有效数据，同样服务于非整齐尺寸的场景。

握手与流控说明：当 fm_out_irdy_o=1 且 fm_out_trdy_i=0（下游尚未准备好）时，模块会保持当前地址与计数不前进，避免数据丢失与时序竞争；当两者同时为高时，才消耗当前数据并进入下一步。

## 6) 接口协同工作方式（简述）
- 在 conv_start_i 触发后，模块将配置寄存器输入锁存，随后根据 reg_CONV_MODE_mode（如 matmul/transpose）选择不同的访问模式：
  - matmul：mat1 按“行优先”遍历，mat2 按“列优先”遍历；两者协同为下游计算提供匹配的 8×8 子块序列。
  - transpose：仅对 mat1 进行“行列翻转式”的访问遍历；mat2通道保持不变（若未参与）。
- 地址生成器根据 start_ind_x/y 计算每周期的 read_cs_o 与 read_addr_o，驱动外部SRAM并行返回 read_data_out_i；随后将数据重组为 fm_out_o，并通过 fm_out_irdy_o / fm_out_trdy_i 与下游完成可靠传输。

## 7) 端口分类速览
- 输入端口（来自系统与上游）：
  - clk_i, rst_n, en_i, conv_start_i
  - reg_MEM_IN1_offset_x/y, reg_MEM_IN2_offset_x/y
  - reg_CONV_MODE_mode
  - reg_FM_ROW1_row, reg_FM_COL1_col, reg_FM_ROW2_row, reg_FM_COL2_col
  - fm_out_trdy_i
- 输出端口（到外部SRAM与下游）：
  - read_cs_o, read_addr_o
  - fm_out_o, fm_out_irdy_o, fm_out_last_o, fm_out_row_valid_o, fm_out_ch_valid_o
  - read_data_out_i 为输入（来自SRAM），在接口命名上虽带“out”但其方向为 input（表示从外部SRAM到本模块的“数据输出”）。

备注：read_data_out_i 的命名体现了“相对于SRAM而言是输出到模块”的语义，因此该端口方向为 input；从模块视角，它接收SRAM返回的数据。