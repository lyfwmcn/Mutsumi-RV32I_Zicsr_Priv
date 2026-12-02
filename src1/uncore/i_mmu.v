`timescale 1ns / 1ns

/**
 * 接口说明：
 * i_core_request_vaddr:   vaddr[31:2]
 * i_core_respond_a_fault: access fault
 * i_core_respond_p_fault: page fault
 * i_core_respond_data:    读出数据
 */
module i_mmu (
    input              clk,
    input              rst_n,

    // 第一周期
    input      [1:0]   privilege,
    input      [31:0]  pmpaddr0,
    input      [31:0]  pmpaddr1,
    input      [31:0]  pmpaddr2,
    input      [31:0]  pmpaddr3,
    input      [31:0]  pmpcfg0,
    input      [31:0]  satp,

    // 第一周期
    input      [29:0]  i_core_request_vaddr,
    output reg         i_core_request_busy,

    // 第三周期
    input              i_core_request_valid,
    output reg         i_core_respond_valid,
    output reg         i_core_respond_flush,
    output reg         i_core_respond_a_fault,
    output reg         i_core_respond_p_fault,
    output reg [31:0]  i_core_respond_data,

    // d-mmu 通信
    input              d_mmu_request_flush,
    input              d_mmu_request_f_by_va,
    input      [19:0]  d_mmu_request_vaddr,
    output reg         d_mmu_respond_ready,

    // 第一周期
    input              i_cache_request_busy,
    output     [9:0]   i_cache_request_paddr_lo,

    // 第二周期
    output     [21:0]  i_cache_request_paddr_hi,

    // 第三周期
    input              i_cache_respond_valid,
    input              i_cache_respond_flush,
    input      [31:0]  i_cache_respond_data,
    output reg         i_cache_request_valid,

    // d_cache 通信
    input              d_cache_respond_valid,
    input      [31:0]  d_cache_respond_data,
    output reg         d_cache_request_valid,
    output reg [31:0]  d_cache_request_paddr
);

wire        s0_tlb_used;
wire        s0_tlb_index;
wire        s0_pwc_used;
wire        s0_pwc_index;
wire        s0_tp_fill;
wire        s0_fill_src;
wire        s0_pwc_g;
wire        s0_p_fault;
wire [31:0] s0_paddr;

reg         s1_tlb_used;
reg         s1_tlb_index;
reg         s1_pwc_used;
reg         s1_pwc_index;
reg         s1_tp_fill;
reg         s1_fill_src;
reg         s1_pwc_g;
reg         s1_p_fault;
reg  [31:0] s1_paddr;

reg  [29:0] s1_vaddr;

wire        _s1_tp_fill;
wire        s1_a_fault;

reg         s2_tlb_used;
reg         s2_tlb_index;
reg         s2_pwc_used;
reg         s2_pwc_index;
reg         s2_a_fault;
reg         s2_p_fault;
reg  [29:0] s2_vaddr;
reg         s2_tp_fill;
reg         s2_fill_src;
reg  [31:0] s2_paddr;
reg         s2_pwc_g;

reg s_wait;

always @(posedge clk) begin
    if (!s_wait) begin
        s1_tlb_used  <= s0_tlb_used;
        s1_tlb_index <= s0_tlb_index;
        s1_pwc_used  <= s0_pwc_used;
        s1_pwc_index <= s0_pwc_index;
        s1_tp_fill   <= s0_tp_fill;
        s1_fill_src  <= s0_fill_src;
        s1_pwc_g     <= s0_pwc_g;
        s1_p_fault   <= s0_p_fault;
        s1_paddr     <= s0_paddr;

        s1_vaddr     <= i_core_request_vaddr;

        s2_tlb_used  <= s1_tlb_used;
        s2_tlb_index <= s1_tlb_index;
        s2_pwc_used  <= s1_pwc_used;
        s2_pwc_index <= s1_pwc_index;
        s2_a_fault   <= s1_a_fault;
        s2_p_fault   <= s1_p_fault;
        s2_vaddr     <= s1_vaddr;
        s2_tp_fill   <= _s1_tp_fill;
        s2_fill_src  <= s1_fill_src;
        s2_paddr     <= s1_paddr;
        s2_pwc_g     <= s1_pwc_g;
    end
end

reg tlb_we;
reg pwc_we;

reg flush;

i_translate u_i_translate (
    .clk         (clk),
    .rst_n       (rst_n),

    .s2_tlb_used (s2_tlb_used & i_core_request_valid),
    .s2_tlb_index(s2_tlb_index),
    .s2_tlb_addr (s2_vaddr[13:10]),
    .s2_pwc_used (s2_pwc_used & i_core_request_valid),
    .s2_pwc_index(s2_pwc_index),
    .s2_pwc_addr (s2_vaddr[21:20]),

    .flush       (flush),
    .f_by_va     (d_mmu_request_f_by_va),
    .f_va        (d_mmu_request_vaddr),

    .tlb_we      (tlb_we),
    .tlb_waddr   (s2_vaddr[13:10]),
    .tlb_in      (d_cache_respond_data),
    .tlb_tag_in  ({s2_vaddr[29:14], satp[30:22], s2_pwc_g}),

    .pwc_we      (pwc_we),
    .pwc_waddr   (s2_vaddr[21:20]),
    .pwc_in      (d_cache_respond_data),
    .pwc_tag_in  ({s2_vaddr[29:22], satp[30:22]}),

    .privilege   (privilege),
    .satp        (satp),

    .vaddr       (i_core_request_vaddr),
    .s0_tlb_used (s0_tlb_used),
    .s0_tlb_index(s0_tlb_index),
    .s0_pwc_used (s0_pwc_used),
    .s0_pwc_index(s0_pwc_index),
    .s0_tp_fill  (s0_tp_fill),
    .s0_fill_src (s0_fill_src),
    .s0_pwc_g    (s0_pwc_g),
    .s0_p_fault  (s0_p_fault),
    .s0_paddr    (s0_paddr)
);

i_paddr_check u_i_paddr_check (
    .privilege (privilege),
    .pmpaddr0  (pmpaddr0),
    .pmpaddr1  (pmpaddr1),
    .pmpaddr2  (pmpaddr2),
    .pmpaddr3  (pmpaddr3),
    .pmpcfg0   (pmpcfg0),

    .tp_fill   (s1_tp_fill),
    .paddr     (s1_paddr),
    .s1_tp_fill(_s1_tp_fill),
    .s1_a_fault(s1_a_fault)
);

assign i_cache_request_paddr_lo = i_core_request_vaddr[9:0];
assign i_cache_request_paddr_hi = s1_paddr[31:10];

reg t_set;
reg t;
always @(posedge clk) begin
    if (t_set) begin
        t <= 1'h1;
    end
    else if (t != 1'h0) begin
        t <= 1'h0;
    end
end

// #region 状态机
reg [1:0] nxt_status;

localparam IDLE    = 2'h0;
localparam WAIT    = 2'h1;
localparam RECOV   = 2'h2;
localparam FLUSH   = 2'h3;

reg [1:0] status;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        status <= IDLE;
    end
    else begin
        status <= nxt_status;
    end
end
// #endregion


always @(*) begin
    i_core_request_busy    = i_cache_request_busy;
    i_core_respond_valid   = 1'h0;
    i_core_respond_flush   = 1'h0;
    i_core_respond_a_fault = s2_a_fault;
    i_core_respond_p_fault = s2_p_fault;
    i_core_respond_data    = i_cache_respond_data;
    d_mmu_respond_ready    = 1'h0;
    i_cache_request_valid  = 1'h0;
    d_cache_request_valid  = 1'h0;
    d_cache_request_paddr  = s2_paddr;
    s_wait                 = 1'h0;
    tlb_we                 = 1'h0;
    pwc_we                 = 1'h0;
    flush                  = 1'h0;
    t_set                  = 1'h0;
    nxt_status             = IDLE;
    case (status)
        IDLE: begin
            i_core_respond_flush = i_cache_respond_flush;
            if (d_mmu_request_flush) begin
                nxt_status = FLUSH;
                i_core_respond_flush = 1'h1;
            end
            else if (i_core_request_valid) begin
                if (s2_tp_fill) begin
                    // valid = 0, flush = 1
                    // 下一拍开始请求 d_cache
                    nxt_status = WAIT;
                    i_core_respond_flush = 1'h1;
                    s_wait = 1'h1;
                end
                else if (s2_a_fault || s2_p_fault) begin
                    nxt_status = IDLE;
                    i_core_respond_valid = 1'h1;
                end
                else begin
                    // 正常请求 d_cache
                    // 如果 flush = 1，传递到下侧
                    // 可能需要等
                    nxt_status = IDLE;
                    i_cache_request_valid = 1'h1;
                    i_core_respond_valid = i_cache_respond_valid;
                    i_core_respond_flush = i_cache_respond_flush;
                    if (!i_cache_respond_valid && !i_cache_respond_flush) begin
                        s_wait = 1'h1;
                    end
                end
            end
            else begin
                nxt_status = IDLE;
            end
        end
        WAIT: begin
            s_wait = 1'h1;
            i_core_request_busy = 1'h1;
            d_cache_request_valid = 1'h1;
            if (d_mmu_request_flush) begin
                nxt_status = FLUSH;
            end
            else if (d_cache_respond_valid) begin
                nxt_status = RECOV;
                t_set = 1'h1;
                if (s2_fill_src) begin
                    pwc_we = 1'h1;
                end
                else begin
                    tlb_we = 1'h1;
                end
            end
            else begin
                nxt_status = WAIT;
            end
        end
        RECOV: begin
            if (t == 1'h1) begin
                nxt_status = RECOV;
            end
            else begin
                nxt_status = IDLE;
            end
        end
        default: begin
            nxt_status = RECOV;
            s_wait = 1'h1;
            i_core_request_busy = 1'h1;
            d_mmu_respond_ready = 1'h1;
            flush = 1'h1;
        end
    endcase
end

endmodule
