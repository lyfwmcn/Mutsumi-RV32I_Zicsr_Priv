`timescale 1ns / 1ns

/**
 * 接口说明：
 * i_mmu_request_paddr_lo:  paddr[11:2]
 * i_mmu_request_paddr_hi:  paddr[33:12]
 * i_mmu_respond_data:      读出数据
 */
module i_cache (
    input              clk,
    input              rst_n,

    // 第一周期
    input      [9:0]   i_mmu_request_paddr_lo,
    output reg         i_mmu_request_busy,

    // 第二周期
    input      [21:0]  i_mmu_request_paddr_hi,

    // 第三周期
    input              i_mmu_request_valid,
    output reg         i_mmu_respond_valid,
    output reg         i_mmu_respond_flush,
    output     [31:0]  i_mmu_respond_data,

    // d-cache 通信
    input              d_cache_request_flush,
    input              d_cache_request_done,
    output reg         d_cache_respond_done,

    // ram 通信
    input              i_ram_request_busy,
    input              i_ram_respond_valid,
    input      [15:0]  i_ram_respond_data,
    output reg         i_ram_request_valid,
    output     [31:0]  i_ram_request_addr
);

// #region 流水线寄存器
reg          s1_wait;
reg          s2_wait;


wire [9:0]   s0_paddr_lo = i_mmu_request_paddr_lo;
wire [21:0]  s1_paddr_hi = i_mmu_request_paddr_hi;
wire         s2_valid    = i_mmu_request_valid;


wire [2:0]   s1_plru;
wire [22:0]  s1_tag_out0;
wire [22:0]  s1_tag_out1;
wire [22:0]  s1_tag_out2;
wire [22:0]  s1_tag_out3;
wire [127:0] s1_cache_out0;
wire [127:0] s1_cache_out1;
wire [127:0] s1_cache_out2;
wire [127:0] s1_cache_out3;

reg  [9:0]   s1_paddr_lo;

wire         s1_hit;
wire [1:0]   s1_hit_index;
wire [1:0]   s1_wb_index;
wire [31:0]  s1_cache_out;


reg  [31:0]  s2_paddr;

reg          s2_hit;
reg  [1:0]   s2_hit_index;
reg  [1:0]   s2_wb_index;
reg  [31:0]  s2_cache_out;

always @(posedge clk) begin
    if (!s1_wait) begin
        s1_paddr_lo     <= s0_paddr_lo;
    end
    if (!s2_wait) begin
        s2_paddr        <= {s1_paddr_hi, s1_paddr_lo};
        s2_hit          <= s1_hit;
        s2_hit_index    <= s1_hit_index;
        s2_wb_index     <= s1_wb_index;
        s2_cache_out    <= s1_cache_out;
    end
end
// #endregion



// #region 接收缓存
reg [15:0] low_word;

wire [31:0] word = {i_ram_respond_data, low_word};

always @(posedge clk) begin
    low_word <= i_ram_respond_data;
end
// #endregion



// #region 计时器
reg t_1_set;
reg t_2_set;
reg t_3_add;

reg t_1;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        t_1 <= 1'h0;
    end
    else if (t_1_set) begin
        t_1 <= 1'h1;
    end
    else if (t_1 != 1'h0) begin
        t_1 <= 1'h0;
    end
end

reg [2:0] t_2;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        t_2 <= 3'h7;
    end
    else if (t_2_set || t_2 != 3'h7) begin
        t_2 <= t_2 - 3'h1;
    end
end

reg [7:0] t_3;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        t_3 <= 8'h0;
    end
    else if (t_3_add) begin
        t_3 <= t_3 + 8'h1;
    end
end
// #endregion



// #region 请求 / 响应配置
reg       valid;
reg       flush;
reg       cache_r_src;
reg       we;
reg       sw_cache_w_src;
reg       nxt_cache_w_src;
reg       sw_ram_src;
reg [1:0] nxt_ram_src;
reg       sw_res_src;


reg cache_w_src; // 0: 正常写  1: 写回行
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cache_w_src <= 1'h0;
    end
    else if (sw_cache_w_src) begin
        cache_w_src <= nxt_cache_w_src;
    end
end

reg [3:0]  tag_we;
reg [15:0] cache_we;
always @(*) begin
    if (we) begin
        case (cache_w_src)
            1'h0: begin
                case (s2_wb_index)
                    2'h0:    tag_we = 4'h1;
                    2'h1:    tag_we = 4'h2;
                    2'h2:    tag_we = 4'h4;
                    default: tag_we = 4'h8;
                endcase
                cache_we = 16'h1 << {s2_wb_index, ~t_2[2:1]};
            end
            default: begin
                case (s2_wb_index)
                    2'h0:    tag_we = 4'h1;
                    2'h1:    tag_we = 4'h2;
                    2'h2:    tag_we = 4'h4;
                    default: tag_we = 4'h8;
                endcase
                cache_we = 16'h0;
            end
        endcase
    end
    else begin
        tag_we = 4'h0;
        cache_we = 16'h0;
    end
end

reg [7:0] raddr;
always @(*) begin
    case (cache_r_src)
        1'h0:    raddr = s0_paddr_lo[9:2];
        default: raddr = t_3;
    endcase
end

reg [22:0] tag_in;
always @(*) begin
    case (cache_w_src)
        1'h0: begin
            tag_in = {s2_paddr[31:10], 1'h1};
        end
        default: begin
            tag_in = 23'h0;
        end
    endcase
end

i_cache_ram u_i_cache_ram (
    .clk       (clk),

    .re        (!s1_wait),
    .raddr     (raddr),
    .plru      (s1_plru),
    .tag_out0  (s1_tag_out0),
    .tag_out1  (s1_tag_out1),
    .tag_out2  (s1_tag_out2),
    .tag_out3  (s1_tag_out3),
    .cache_out0(s1_cache_out0),
    .cache_out1(s1_cache_out1),
    .cache_out2(s1_cache_out2),
    .cache_out3(s1_cache_out3),

    .tag_we    (tag_we),
    .cache_we  (cache_we),
    .waddr     (cache_w_src ? t_3 : s2_paddr[9:2]),
    .tag_in    (tag_in),
    .cache_in  (word),

    .cache_used(s2_valid && s2_hit),
    .used_index(s2_hit_index),
    .used_addr (s2_paddr[9:2])
);

i_cache_judge u_i_cache_judge (
    .paddr_lo  (s1_paddr_lo[1:0]),
    .paddr_hi  (s1_paddr_hi),

    .plru      (s1_plru),
    .tag_out0  (s1_tag_out0),
    .tag_out1  (s1_tag_out1),
    .tag_out2  (s1_tag_out2),
    .tag_out3  (s1_tag_out3),
    .cache_out0(s1_cache_out0),
    .cache_out1(s1_cache_out1),
    .cache_out2(s1_cache_out2),
    .cache_out3(s1_cache_out3),

    .hit       (s1_hit),
    .hit_index (s1_hit_index),
    .wb_index  (s1_wb_index),
    .cache_out (s1_cache_out)
);

reg [1:0] ram_src; // 0: 非缓存读写  1: 写回  2: 读回
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ram_src <= 2'h0;
    end
    else if (sw_ram_src) begin
        ram_src <= nxt_ram_src;
    end
end

assign i_ram_request_addr = s2_paddr;

reg res_src;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        res_src <= 1'h0;
    end
    else if (sw_res_src) begin
        res_src <= ~res_src;
    end
end

assign i_mmu_respond_data = s2_cache_out;
// #endregion



// #region 状态机
reg [2:0] nxt_status;

reg [2:0] status;
localparam IDLE    = 3'h0;
localparam C_SEND  = 3'h1;
localparam C_FILL  = 3'h2;
localparam RECOV   = 3'h3;
localparam FLUSH   = 3'h4;
localparam F_DONE  = 3'h5;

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
    i_mmu_request_busy    = 1'h0;
    i_mmu_respond_valid   = 1'h0;
    i_mmu_respond_flush   = 1'h0;
    d_cache_respond_done  = 1'h0;
    i_ram_request_valid   = 1'h0;
    s1_wait               = 1'h0;
    s2_wait               = 1'h0;
    t_1_set               = 1'h0;
    t_2_set               = 1'h0;
    t_3_add               = 1'h0;
    valid                 = 1'h0;
    flush                 = 1'h0;
    cache_r_src           = 1'h0;
    we                    = 1'h0;
    sw_cache_w_src        = 1'h0;
    nxt_cache_w_src       = 1'h0;
    sw_ram_src            = 1'h0;
    nxt_ram_src           = 2'h0;
    sw_res_src            = 1'h0;
    nxt_status            = IDLE;
    case (status)
        IDLE: begin
            if (d_cache_request_flush) begin
                nxt_status = FLUSH;
                i_mmu_respond_flush = 1'h1;
                sw_cache_w_src = 1'h1;
                nxt_cache_w_src = 1'h1;
                s2_wait = 1'h1;
                t_3_add = 1'h1;
            end
            else if (s2_valid) begin
                if (s2_hit) begin
                    // 缓存读写
                    nxt_status = IDLE;
                    valid = 1'h1;
                end
                else begin
                    // 读行
                    nxt_status = C_SEND;
                    flush = 1'h1;
                    s2_wait = 1'h1;
                    cache_r_src = 1'h1;
                    sw_ram_src = 1'h1;
                    nxt_ram_src = 2'h1;
                end
            end
            else begin
                nxt_status = IDLE;
            end
        end
        C_SEND: begin
            i_mmu_request_busy = 1'h1;
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            if (!i_ram_request_busy) begin
                // 发送请求
                nxt_status = C_FILL;
                i_ram_request_valid = 1'h1;
            end
            else begin
                nxt_status = C_SEND;
            end
        end
        C_FILL: begin
            i_mmu_request_busy = 1'h1;
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            if (i_ram_respond_valid) begin
                if (t_2 == 3'h7) begin
                    t_2_set = 1'h1;
                    nxt_status = C_FILL;
                end
                else begin
                    we = ~t_2[0];
                    if (t_2 == 3'h0) begin
                        t_1_set = 1'h1;
                        nxt_status = RECOV;
                    end
                    else begin
                        nxt_status = C_FILL;
                    end
                end
            end
            else begin
                nxt_status = C_FILL;
            end
        end
        RECOV: begin
            if (t_1 == 1'h1) begin
                nxt_status = RECOV;
            end
            else begin
                nxt_status = IDLE;
            end
        end
        FLUSH: begin
            i_mmu_request_busy = 1'h1;
            t_3_add = 1'h1;
            we = 1'h1;
            if (t_3 == 8'hff) begin
                nxt_status = F_DONE;
            end
            else begin
                nxt_status = FLUSH;
            end
        end
        default: begin
            i_mmu_request_busy = 1'h1;
            d_cache_respond_done = 1'h1;
            if (d_cache_request_done) begin
                nxt_status = RECOV;
            end
            else begin
                nxt_status = F_DONE;
            end
        end
    endcase
end

endmodule
