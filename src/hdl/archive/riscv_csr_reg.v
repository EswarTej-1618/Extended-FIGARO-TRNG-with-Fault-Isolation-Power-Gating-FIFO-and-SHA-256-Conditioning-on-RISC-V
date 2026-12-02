//=============================================================================
// Module  : riscv_csr_reg.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Description:
//   Single 32-bit CSR register packing to match the paper's specification
//   for the RISC-V ISA extension.
//
//   Register Map (32-bit):
//   [31:30] OPST          (2 bits: FSM State)
//   [29:27] ACTIVE_STAGES (3 bits: 0-8 count of active stages)
//   [26]    ENABLE        (1 bit:  Host writable)
//   [25:24] FIFO_COUNT    (2 bits: FIFO fill level)
//   [23:16] STAGE_FAULT   (8 bits: Per-stage fault bitmap)
//   [15:0]  Entropy       (16 bits: Random word)
//=============================================================================

`timescale 1ns / 1ps

module riscv_csr_reg (
    input  wire        clk_i,
    input  wire        rst_n_i,
    
    // Interface from RISC-V (write ENABLE)
    input  wire        csr_we_i,
    input  wire [31:0] csr_wdata_i,
    
    // Interface to RISC-V (read CSR)
    output wire [31:0] csr_rdata_o,
    
    // Interface to TRNG top
    output wire        trng_enable_o,
    
    input  wire        trng_data_valid_i,
    input  wire [15:0] trng_data_i,
    input  wire [5:0]  trng_fifo_count_i,
    input  wire [1:0]  trng_fsm_state_i,
    input  wire [7:0]  trng_fault_stages_i,
    input  wire [7:0]  trng_active_stages_i
);

    // Register for ENABLE bit (bit 26)
    reg enable_reg;
    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            enable_reg <= 1'b0;
        end else if (csr_we_i) begin
            enable_reg <= csr_wdata_i[26];
        end
    end

    // TRNG Enable Output
    assign trng_enable_o = enable_reg;

    // We count the number of active stages (0 to 8) from the 8-bit mask
    reg [3:0] active_count;
    integer i;
    always @(*) begin
        active_count = 4'd0;
        for (i = 0; i < 8; i = i + 1) begin
            if (trng_active_stages_i[i]) begin
                active_count = active_count + 1'b1;
            end
        end
    end

    // Pack the 32-bit CSR
    // Note: FIFO_COUNT from TRNG is 6 bits (0-32). We map the upper 2 bits of the 
    // useful range for the 2-bit field in the paper [25:24].
    // Since depth is 32 (5 bits), we map [4:3] to [25:24] to give a coarse indication.
    wire [1:0] mapped_fifo_count = trng_fifo_count_i[4:3];
    
    assign csr_rdata_o = {
        trng_fsm_state_i,          // [31:30]
        active_count[2:0],         // [29:27] - 3 bits for 0-8 count
        enable_reg,                // [26]
        mapped_fifo_count,         // [25:24]
        trng_fault_stages_i,       // [23:16]
        trng_data_i                // [15:0]
    };
    
endmodule
