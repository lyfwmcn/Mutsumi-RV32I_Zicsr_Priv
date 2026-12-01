`timescale 1ns / 1ns

module d_cache_judge (
    input      [1:0]   paddr_lo,
    input      [21:0]  paddr_hi,

    input      [2:0]   plru,
    input      [23:0]  tag_out0,
    input      [23:0]  tag_out1,
    input      [23:0]  tag_out2,
    input      [23:0]  tag_out3,
    input      [127:0] cache_out0,
    input      [127:0] cache_out1,
    input      [127:0] cache_out2,
    input      [127:0] cache_out3,

    output             hit,
    output reg         wb,
    output     [1:0]   hit_index,
    output     [1:0]   wb_index,
    output reg [31:0]  cache_out
);

wire hit0 = tag_out0[0] && tag_out0[22:1] == paddr_hi;
wire hit1 = tag_out1[0] && tag_out1[22:1] == paddr_hi;
wire hit2 = tag_out2[0] && tag_out2[22:1] == paddr_hi;
wire hit3 = tag_out3[0] && tag_out3[22:1] == paddr_hi;

assign hit = hit0 || hit1 || hit2 || hit3;

assign hit_index = hit0 ? 2'h0 :
                   hit1 ? 2'h1 :
                   hit2 ? 2'h2 :
                   2'h3;

assign wb_index = !tag_out0[0] ? 2'h0 :
                  !tag_out1[0] ? 2'h1 :
                  !tag_out2[0] ? 2'h2 :
                  !tag_out3[0] ? 2'h3 :
                  plru[0] ? {1'h0, ~plru[1]} : {1'h1, ~plru[2]};

always @(*) begin
    case (wb_index)
        2'h0:    wb = tag_out0[23];
        2'h1:    wb = tag_out1[23];
        2'h2:    wb = tag_out2[23];
        default: wb = tag_out3[23];
    endcase
    case (hit_index)
        2'h0:    cache_out = cache_out0[{paddr_lo, 5'h0} +: 32];
        2'h1:    cache_out = cache_out1[{paddr_lo, 5'h0} +: 32];
        2'h2:    cache_out = cache_out2[{paddr_lo, 5'h0} +: 32];
        default: cache_out = cache_out3[{paddr_lo, 5'h0} +: 32];
    endcase
end

endmodule
