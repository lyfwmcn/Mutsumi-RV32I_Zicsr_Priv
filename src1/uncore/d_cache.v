`timescale 1ns / 1ns

/**
 * 接口说明：
 * d_mmu_request_op:       0: R  1: W  2: ALL_WRITE_BACK
 * d_mmu_request_sel:      (W  valid) 字节使能
 * d_mmu_request_paddr_lo: (RW valid) paddr[11:2]
 * d_mmu_request_data:     (W  valid) 写入数据
 * d_mmu_request_paddr_hi: (RW valid) paddr[33:12]
 * d_mmu_request_cache:    (RW valid) 读写是否可缓存
 * d_mmu_respond_data:     (R  valid) 读出数据
 * i_mmu_request_paddr:    paddr[33:2]
 * i_mmu_respond_data:     读出数据
 */
module d_cache (
    input              clk,
    input              rst_n,

    // 第一周期
    input      [1:0]   d_mmu_request_op,
    input      [3:0]   d_mmu_request_sel,
    input      [9:0]   d_mmu_request_paddr_lo,
    input      [31:0]  d_mmu_request_data,
    output reg         d_mmu_request_busy,

    // 第二周期
    input      [21:0]  d_mmu_request_paddr_hi,

    // 第三周期
    input              d_mmu_request_valid,
    input              d_mmu_request_cache,
    output             d_mmu_respond_valid,
    output             d_mmu_respond_flush,
    output     [31:0]  d_mmu_respond_data,

    // i-mmu 通信
    input              i_mmu_request_valid,
    input      [31:0]  i_mmu_request_paddr,
    output             i_mmu_respond_valid,
    output     [31:0]  i_mmu_respond_data,

    // i-cache 通信
    input              i_cache_respond_done,
    output reg         i_cache_request_done,
    output reg         i_cache_request_flush,

    // ram 通信
    input              d_ram_request_busy,
    input              d_ram_respond_valid,
    input      [15:0]  d_ram_respond_data,
    output reg         d_ram_request_valid,
    output reg         d_ram_request_op,
    output reg [15:0]  d_ram_request_sel,
    output reg [31:0]  d_ram_request_addr,
    output reg [127:0] d_ram_request_data
);

// #region 流水线寄存器
reg          s1_wait;
reg          s2_wait;
reg          spe;
reg  [1:0]   spe_index;


wire [1:0]   s0_op       = i_mmu_request_valid ? 2'h0 : d_mmu_request_op;
wire [9:0]   s0_paddr_lo = i_mmu_request_valid ? i_mmu_request_paddr[9:0] : d_mmu_request_paddr_lo;
wire [21:0]  s1_paddr_hi = s1_i_valid ? i_mmu_request_paddr[31:10] : d_mmu_request_paddr_hi;
wire         s2_valid    = s2_i_valid ? 1'h1 : d_mmu_request_valid;
wire         s2_cache    = s2_i_valid ? 1'h1 : d_mmu_request_cache;


wire [2:0]   s1_plru;
wire [23:0]  s1_tag_out0;
wire [23:0]  s1_tag_out1;
wire [23:0]  s1_tag_out2;
wire [23:0]  s1_tag_out3;
wire [127:0] s1_cache_out0;
wire [127:0] s1_cache_out1;
wire [127:0] s1_cache_out2;
wire [127:0] s1_cache_out3;

reg  [1:0]   s1_op;
reg  [3:0]   s1_sel;
reg  [9:0]   s1_paddr_lo;
reg  [31:0]  s1_wdata;

reg          s1_i_valid;

reg          s1_pre_valid;
reg  [29:0]  s1_pre_paddr_hi;
reg  [31:0]  s1_pre_data;

wire         s1_hit;
wire         s1_wb;
wire [1:0]   s1_hit_index;
wire [1:0]   s1_wb_index;
wire [31:0]  s1_cache_out;


reg  [1:0]   s2_op;
reg  [3:0]   s2_sel;
reg  [31:0]  s2_paddr;
reg  [31:0]  s2_wdata;

reg          s2_hit;
reg          s2_wb;
reg  [1:0]   s2_hit_index;
reg  [1:0]   s2_wb_index;
reg  [31:0]  s2_cache_out;

reg          s2_i_valid;

wire         s2_pre_valid = s2_valid && s2_op == 2'h1 && s2_cache && s2_hit;
wire [29:0]  s2_pre_paddr_hi = s2_paddr[31:2];
wire [31:0]  s2_pre_data = s2_t_data;

wire [31:0]  s2_t_data = {s2_sel[3] ? s2_wdata[31:24] : s2_cache_out[31:24],
                          s2_sel[2] ? s2_wdata[23:16] : s2_cache_out[23:16],
                          s2_sel[1] ? s2_wdata[15:8]  : s2_cache_out[15:8] ,
                          s2_sel[0] ? s2_wdata[7:0]   : s2_cache_out[7:0]  };


always @(posedge clk) begin
    if (!s1_wait) begin
        s1_op           <= s0_op;
        s1_sel          <= d_mmu_request_sel;
        s1_paddr_lo     <= s0_paddr_lo;
        s1_wdata        <= d_mmu_request_data;
        s1_i_valid      <= !flush && !i_mmu_respond_valid && i_mmu_request_valid;
        s1_pre_valid    <= s2_pre_valid;
        s1_pre_paddr_hi <= s2_pre_paddr_hi;
        s1_pre_data     <= s2_pre_data;
    end
    if (!s2_wait) begin
        s2_op           <= s1_op;
        s2_sel          <= s1_sel;
        s2_paddr        <= {s1_paddr_hi, s1_paddr_lo};
        s2_wdata        <= s1_wdata;
        s2_hit          <= s1_hit;
        s2_wb           <= s1_wb;
        s2_hit_index    <= s1_hit_index;
        s2_wb_index     <= s1_wb_index;
        s2_cache_out    <= s2_pre_valid && s2_pre_paddr_hi == {s1_paddr_hi, s1_paddr_lo[9:2]} ? s2_pre_data :
                           s1_pre_valid && s1_pre_paddr_hi == {s1_paddr_hi, s1_paddr_lo[9:2]} ? s1_pre_data :
                           s1_cache_out;
        s2_i_valid      <= !flush && !i_mmu_respond_valid && s1_i_valid;
    end
    if (spe) begin
        s2_wb_index <= spe_index;
    end
end
// #endregion



// #region 接收缓存
reg [15:0] low_word;

wire [31:0] word = {d_ram_respond_data, low_word};

always @(posedge clk) begin
    low_word <= d_ram_respond_data;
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
reg [1:0] cache_r_src;
reg       we;
reg       sw_cache_w_src;
reg [1:0] nxt_cache_w_src;
reg       sw_ram_src;
reg [1:0] nxt_ram_src;
reg       sw_res_src;


reg [1:0] cache_w_src; // 0: 正常写  1: 写回行
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cache_w_src <= 2'h0;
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
            2'h0: begin
                case (s2_hit_index)
                    2'h0:    tag_we = 4'h1;
                    2'h1:    tag_we = 4'h2;
                    2'h2:    tag_we = 4'h4;
                    default: tag_we = 4'h8;
                endcase
                cache_we = 16'h1 << {s2_hit_index, s2_paddr[1:0]};
            end
            2'h1: begin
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
        2'h0:    raddr = s0_paddr_lo[9:2];
        2'h1:    raddr = s2_paddr[9:2];
        default: raddr = t_3;
    endcase
end

reg [23:0] tag_in;
always @(*) begin
    case (cache_w_src)
        2'h0: begin
            tag_in = {1'h1, s2_paddr[31:10], 1'h1};
        end
        2'h1: begin
            tag_in = {1'h0, s2_paddr[31:10], 1'h1};
        end
        default: begin
            case (s2_wb_index)
                2'h0:    tag_in = {1'h0, s1_tag_out0[22:0]};
                2'h1:    tag_in = {1'h0, s1_tag_out1[22:0]};
                2'h2:    tag_in = {1'h0, s1_tag_out2[22:0]};
                default: tag_in = {1'h0, s1_tag_out3[22:0]};
            endcase
        end
    endcase
end

d_cache_ram u_d_cache_ram (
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
    .waddr     (cache_w_src[1] ? t_3 : s2_paddr[9:2]),
    .tag_in    (tag_in),
    .cache_in  (cache_w_src[0] ? word : s2_t_data),

    .cache_used(s2_valid && !s2_op[1] && s2_cache && s2_hit),
    .used_index(s2_hit_index),
    .used_addr (s2_paddr[9:2])
);

d_cache_judge u_d_cache_judge (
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
    .wb        (s1_wb),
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

wire [127:0] rdata [3:0];
wire [23:0]  tag [3:0];
wire [15:0]  sel [3:0];
assign rdata[0] = s1_cache_out0;
assign rdata[1] = s1_cache_out1;
assign rdata[2] = s1_cache_out2;
assign rdata[3] = s1_cache_out3;
assign tag[0]   = s1_tag_out0;
assign tag[1]   = s1_tag_out1;
assign tag[2]   = s1_tag_out2;
assign tag[3]   = s1_tag_out3;
assign sel[0]   = {12'h0, s2_sel};
assign sel[1]   = {8'h0, s2_sel, 4'h0};
assign sel[2]   = {4'h0, s2_sel, 8'h0};
assign sel[3]   = {s2_sel, 12'h0};
always @(*) begin
    case (ram_src)
        2'h0: begin
            d_ram_request_op = s2_op[0];
            d_ram_request_sel = sel[s2_paddr[1:0]];
            d_ram_request_addr = s2_paddr;
            d_ram_request_data = {4{s2_wdata}};
        end
        2'h1: begin
            d_ram_request_op = 1'h1;
            d_ram_request_sel = 16'hffff;
            d_ram_request_addr = {tag[s2_wb_index][22:1], s2_paddr[9:0]};
            d_ram_request_data = rdata[s2_wb_index];
        end
        2'h2: begin
            d_ram_request_op = 1'h0;
            d_ram_request_sel = 16'hffff;
            d_ram_request_addr = {s2_paddr[31:2], 2'h0};
            d_ram_request_data = rdata[s2_wb_index];
        end
        default: begin
            d_ram_request_op = 1'h1;
            d_ram_request_sel = 16'hffff;
            d_ram_request_addr = {tag[s2_wb_index][22:1], t_3, 2'h0};
            d_ram_request_data = rdata[s2_wb_index];
        end
    endcase
end

reg res_src;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        res_src <= 1'h0;
    end
    else if (sw_res_src) begin
        res_src <= ~res_src;
    end
end

assign d_mmu_respond_valid = s2_i_valid ? 1'h0 : valid;
assign d_mmu_respond_flush = s2_i_valid ? 1'h0 : flush;
assign d_mmu_respond_data  = res_src ? word : s2_cache_out;
assign i_mmu_respond_valid = s2_i_valid ? valid : 1'h0;
assign i_mmu_respond_data  = s2_cache_out;
// #endregion



// #region 状态机
reg [3:0] nxt_status;

reg [3:0] status;
localparam IDLE    = 4'h0;
localparam UC_SEND = 4'h1;
localparam UC_GET  = 4'h2;
localparam C_WB    = 4'h3;
localparam C_SEND  = 4'h4;
localparam C_FILL  = 4'h5;
localparam RECOV   = 4'h6;
localparam WB_READ = 4'h7;
localparam WB_0    = 4'h8;
localparam WB_1    = 4'h9;
localparam WB_2    = 4'ha;
localparam WB_3    = 4'hb;
localparam WB_DONE = 4'hc;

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
    d_mmu_request_busy    = i_mmu_request_valid;
    i_cache_request_done  = 1'h0;
    i_cache_request_flush = 1'h0;
    d_ram_request_valid   = 1'h0;
    s1_wait               = 1'h0;
    s2_wait               = 1'h0;
    spe                   = 1'h0;
    spe_index             = 2'h0;
    t_1_set               = 1'h0;
    t_2_set               = 1'h0;
    t_3_add               = 1'h0;
    valid                 = 1'h0;
    flush                 = 1'h0;
    cache_r_src           = 2'h0;
    we                    = 1'h0;
    sw_cache_w_src        = 1'h0;
    nxt_cache_w_src       = 2'h0;
    sw_ram_src            = 1'h0;
    nxt_ram_src           = 2'h0;
    sw_res_src            = 1'h0;
    nxt_status            = IDLE;
    case (status)
        IDLE: begin
            if (s2_valid) begin
                if (s2_op[1]) begin
                    // fence.i
                    nxt_status = WB_READ;
                    s1_wait = 1'h1;
                    s2_wait = 1'h1;
                    sw_ram_src = 1'h1;
                    nxt_ram_src = 2'h3;
                    sw_cache_w_src = 1'h1;
                    nxt_cache_w_src = 2'h2;
                end
                else if (!s2_cache) begin
                    // 非缓存读写
                    nxt_status = UC_SEND;
                    sw_ram_src = 1'h1;
                    nxt_ram_src = 2'h0;
                    s1_wait = 1'h1;
                    s2_wait = 1'h1;
                end
                else if (s2_hit) begin
                    // 缓存读写
                    nxt_status = IDLE;
                    valid = 1'h1;
                    we = s2_op[0];
                end
                else begin
                    // 读行
                    nxt_status = C_WB;
                    flush = 1'h1;
                    s2_wait = 1'h1;
                    cache_r_src = 2'h1;
                    sw_ram_src = 1'h1;
                    nxt_ram_src = 2'h1;
                    sw_cache_w_src = 1'h1;
                    nxt_cache_w_src = 2'h1;
                end
            end
            else begin
                nxt_status = IDLE;
            end
        end
        UC_SEND: begin
            // 非缓存读写
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            if (!d_ram_request_busy) begin
                if (s2_op[0]) begin
                    nxt_status = IDLE;
                    valid = 1'h1;
                end
                else begin
                    nxt_status = UC_GET;
                end
                d_ram_request_valid = 1'h1;
            end
            else begin
                nxt_status = UC_SEND;
            end
        end
        UC_GET: begin
            // 接收非缓存读
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            if (d_ram_respond_valid) begin
                if (!t_1) begin
                    t_1_set = 1'h1;
                    nxt_status = UC_GET;
                    sw_res_src = 1'h1;
                end
                else begin
                    nxt_status = IDLE;
                    valid = 1'h1;
                    sw_res_src = 1'h1;
                end
            end
            else begin
                nxt_status = UC_GET;
            end
        end
        C_WB: begin
            d_mmu_request_busy = 1'h1;
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            if (s2_wb) begin
                if (!d_ram_request_busy) begin
                    // 发送请求
                    d_ram_request_valid = 1'h1;
                    sw_ram_src = 1'h1;
                    nxt_ram_src = 2'h2;
                    nxt_status = C_SEND;
                end
                else begin
                    nxt_status = C_WB;
                end
            end
            else begin
                sw_ram_src = 1'h1;
                nxt_ram_src = 2'h2;
                nxt_status = C_SEND;
            end
        end
        C_SEND: begin
            d_mmu_request_busy = 1'h1;
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            if (!d_ram_request_busy) begin
                // 发送请求
                nxt_status = C_FILL;
                d_ram_request_valid = 1'h1;
            end
            else begin
                nxt_status = C_SEND;
            end
        end
        C_FILL: begin
            d_mmu_request_busy = 1'h1;
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            if (d_ram_respond_valid) begin
                if (t_2 == 3'h7) begin
                    t_2_set = 1'h1;
                    nxt_status = C_FILL;
                end
                else begin
                    we = ~t_2[0];
                    if (t_2 == 3'h0) begin
                        t_1_set = 1'h1;
                        nxt_status = RECOV;
                        sw_cache_w_src = 1'h1;
                        nxt_cache_w_src = 2'h0;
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
        WB_READ: begin
            i_cache_request_flush = 1'h1;
            cache_r_src = 2'h2;
            nxt_status = WB_0;
            s2_wait = 1'h1;
            spe = 1'h1;
            spe_index = 2'h0;
        end
        WB_0: begin
            i_cache_request_flush = 1'h1;
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            we = 1'h1;
            if (s1_tag_out0[23] && s1_tag_out0[0]) begin
                if (!d_ram_request_busy) begin
                    nxt_status = WB_1;
                    spe = 1'h1;
                    spe_index = 2'h1;
                    d_ram_request_valid = 1'h1;
                end
                else begin
                    nxt_status = WB_0;
                end
            end
            else begin
                nxt_status = WB_1;
                spe = 1'h1;
                spe_index = 2'h1;
            end
        end
        WB_1: begin
            i_cache_request_flush = 1'h1;
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            we = 1'h1;
            if (s1_tag_out1[23] && s1_tag_out1[0]) begin
                if (!d_ram_request_busy) begin
                    nxt_status = WB_2;
                    spe = 1'h1;
                    spe_index = 2'h2;
                    d_ram_request_valid = 1'h1;
                end
                else begin
                    nxt_status = WB_1;
                end
            end
            else begin
                nxt_status = WB_2;
                spe = 1'h1;
                spe_index = 2'h2;
            end
        end
        WB_2: begin
            i_cache_request_flush = 1'h1;
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            we = 1'h1;
            if (s1_tag_out2[23] && s1_tag_out2[0]) begin
                if (!d_ram_request_busy) begin
                    nxt_status = WB_3;
                    spe = 1'h1;
                    spe_index = 2'h3;
                    d_ram_request_valid = 1'h1;
                end
                else begin
                    nxt_status = WB_2;
                end
            end
            else begin
                nxt_status = WB_3;
                spe = 1'h1;
                spe_index = 2'h3;
            end
        end
        WB_3: begin
            i_cache_request_flush = 1'h1;
            s1_wait = 1'h1;
            s2_wait = 1'h1;
            we = 1'h1;
            if (s1_tag_out3[23] && s1_tag_out3[0]) begin
                if (!d_ram_request_busy) begin
                    t_3_add = 1'h1;
                    if (t_3 == 8'hff) begin
                        nxt_status = WB_DONE;
                    end
                    else begin
                        nxt_status = WB_READ;
                    end
                    d_ram_request_valid = 1'h1;
                end
                else begin
                    nxt_status = WB_3;
                end
            end
            else begin
                t_3_add = 1'h1;
                if (t_3 == 8'hff) begin
                    nxt_status = WB_DONE;
                end
                else begin
                    nxt_status = WB_READ;
                end
            end
        end
        default: begin
            i_cache_request_flush = 1'h1;
            i_cache_request_done = 1'h1;
            if (i_cache_respond_done) begin
                nxt_status = RECOV;
                sw_cache_w_src = 1'h1;
                nxt_cache_w_src = 2'h0;
                valid = 1'h1;
                flush = 1'h1;
            end
            else begin
                nxt_status = WB_DONE;
            end
        end
    endcase
end

endmodule
