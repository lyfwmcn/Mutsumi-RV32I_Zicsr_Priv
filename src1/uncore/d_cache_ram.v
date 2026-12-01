`timescale 1ns / 1ns

/**
 * raddr/waddr: addr[11:4]
 * tag: dirty + paddr[33:12] + valid
 * valid 依靠 EBR 初始化
 * cache_we: 高 2 位为行选择，低 2 位为行内选择
 */
module d_cache_ram (
    input              clk,

    input              re,
    input      [7:0]   raddr,
    output     [2:0]   plru,
    output     [23:0]  tag_out0,
    output     [23:0]  tag_out1,
    output     [23:0]  tag_out2,
    output     [23:0]  tag_out3,
    output     [127:0] cache_out0,
    output     [127:0] cache_out1,
    output     [127:0] cache_out2,
    output     [127:0] cache_out3,

    input      [3:0]   tag_we,
    input      [15:0]  cache_we,
    input      [7:0]   waddr,
    input      [23:0]  tag_in,
    input      [31:0]  cache_in,

    input              cache_used,
    input      [1:0]   used_index,
    input      [7:0]   used_addr
);

wire [127:0] d_cache_out [3:0];
assign cache_out0 = d_cache_out[0];
assign cache_out1 = d_cache_out[1];
assign cache_out2 = d_cache_out[2];
assign cache_out3 = d_cache_out[3];

wire [23:0] tag_out_out [3:0];
assign tag_out0 = tag_out_out[0];
assign tag_out1 = tag_out_out[1];
assign tag_out2 = tag_out_out[2];
assign tag_out3 = tag_out_out[3];

genvar g_i, g_j;
generate
    (* ram_style = "block" *)
    reg [2:0] plru_mem [255:0];
    reg [2:0] q;
    always @(posedge clk) begin
        if (re) begin
            q <= plru_mem[raddr];
        end
        if (cache_used) begin
            plru_mem[used_addr][0] <= used_index[1];
            if (used_index[1]) begin
                plru_mem[used_addr][2] <= used_index[0];
            end
            else begin
                plru_mem[used_addr][1] <= used_index[0];
            end
        end
    end
    assign plru = q;

    for (g_i = 0; g_i < 4; g_i = g_i + 1) begin : g_line

        (* ram_style = "block" *)
        reg [23:0] tag_mem [255:0];
        integer k;
        initial begin
            for (k = 0; k < 256; k = k + 1) begin
                tag_mem[k] = 24'h0;
            end
        end
        reg [23:0] q;
        always @(posedge clk) begin
            if (re) begin
                q <= tag_mem[raddr];
            end
            if (tag_we[g_i]) begin
                tag_mem[waddr] <= tag_in;
            end
        end
        assign tag_out_out[g_i] = q;

        for (g_j = 0; g_j < 4; g_j = g_j + 1) begin : g_word
            (* ram_style = "block" *)
            reg [31:0] cache_mem [255:0];
            reg [31:0] q;
            always @(posedge clk) begin
                if (re) begin
                    q <= cache_mem[raddr];
                end
                if (cache_we[{g_i[1:0], g_j[1:0]}]) begin
                    cache_mem[waddr] <= cache_in;
                end
            end
            assign d_cache_out[g_i][{g_j[1:0], 5'h0} +: 32] = q;
        end

    end
endgenerate

endmodule
