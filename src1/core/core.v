`timescale 1ns / 1ns

module core (
    input              clk,
    input              rst_n,

    // 中断
    input              external_clear,
    input              external_set,
    input              timer_clear,
    input              timer_set,

    output             MPRV,
    output             MXR,
    output             SUM,
    output     [1:0]   MPP,
    output     [1:0]   privilege,
    output     [31:0]  pmpaddr0,
    output     [31:0]  pmpaddr1,
    output     [31:0]  pmpaddr2,
    output     [31:0]  pmpaddr3,
    output     [31:0]  pmpcfg0,
    output     [31:0]  satp,

    input              d_mmu_request_busy,
    output reg [2:0]   d_mmu_request_op,
    output reg [3:0]   d_mmu_request_sel,
    output reg [29:0]  d_mmu_request_vaddr,
    output reg [31:0]  d_mmu_request_data,

    input              d_mmu_respond_valid,
    input              d_mmu_respond_flush,
    input              d_mmu_respond_a_fault,
    input              d_mmu_respond_p_fault,
    input      [31:0]  d_mmu_respond_data,
    output reg         d_mmu_request_valid,

    input              i_mmu_request_busy,
    output reg [29:0]  i_mmu_request_vaddr,

    input              i_mmu_respond_valid,
    input              i_mmu_respond_flush,
    input              i_mmu_respond_a_fault,
    input              i_mmu_respond_p_fault,
    input      [31:0]  i_mmu_respond_data,
    output reg         i_mmu_request_valid
);

reg_file u_reg_file (
    .clk      (clk),
    .reg_wr   (),
    .rd       (),
    .rs1      (),
    .rs2      (),
    .reg_in   (),
    .reg_out_a(),
    .reg_out_b()
);

id_stage u_id_stage (
    .clk            (clk),
    .rst_n          (),
    .flush          (),
    .stall          (),
    .TSR            (),
    .TVM            (),
    .TW             (),
    .privilege      (),
    .id_jump        (),
    .id_wait        (),
    .id_jump_addr   (),

    .id_csr_out     (),
    .id_reg_out_a   (),
    .id_reg_out_b   (),
    .id_rs1         (),
    .id_rs2         (),
    .id_csr_rd      (),

    .me_is_instr    (),
    .me_reg_wr      (),
    .me_reg_src     (),
    .me_rd          (),
    .me_raw_reg_in  (),

    .wb_is_instr    (),
    .wb_reg_wr      (),
    .wb_rd          (),
    .wb_reg_in      (),

    .id_i_a_fault   (),
    .id_i_p_fault   (),
    .id_is_instr    (),
    .id_pc          (),
    .id_pcplus      (),
    .id_instr       (),
    .ex_alu_in_a_src(),
    .ex_alu_in_b_src(),
    .ex_csr_wr      (),
    .ex_ebreak      (),
    .ex_ecall       (),
    .ex_i_a_fault   (),
    .ex_i_i_fault   (),
    .ex_i_p_fault   (),
    .ex_is_csr      (),
    .ex_is_instr    (),
    .ex_mem_valid   (),
    .ex_reg_wr      (),
    .ex_ret         (),
    .ex_ret_type    (),
    .ex_rs2_src     (),
    .ex_wfi         (),
    .ex_csr_ctr     (),
    .ex_reg_src     (),
    .ex_alu_ctr     (),
    .ex_branch_ctr  (),
    .ex_rd          (),
    .ex_mem_ctr     (),
    .ex_csr_rd      (),
    .ex_pc          (),
    .ex_pcplus      (),
    .ex_pcplusimm   (),
    .ex_alu_in_a    (),
    .ex_alu_in_b    (),
    .ex_csr_out     (),
    .ex_imm         (),
    .ex_reg_out_b   (),
    .ex_instr       ()
);

endmodule
