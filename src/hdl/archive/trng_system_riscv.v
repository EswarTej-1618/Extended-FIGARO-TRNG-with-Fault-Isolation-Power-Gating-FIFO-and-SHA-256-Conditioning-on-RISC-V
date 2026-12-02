//=============================================================================
// Module  : trng_system_riscv.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Description:
//   Top-level wrapper that instantiates:
//   1. PicoRV32 soft core
//   2. riscv_trng_bridge (memory and TRNG interface)
//   3. riscv_csr_reg (Single 32-bit CSR packer)
//   4. trng_top (The actual TRNG core)
//
//   This module can be instantiated in the Vivado block design, receiving
//   only a clock and reset. (Optionally UART, but here we can just use 
//   a simple memory-mapped UART or leave UART for the ARM). 
//   Actually, since the ARM code uses the PS UART, the RISC-V could either
//   have a PL UART or use shared memory.
//   Wait, the paper says "RISC-V Integration — PicoRV32 + AXI4-Lite CSR, firmware interface."
//   This implies PicoRV32 might just be added to the AXI bus and communicate with TRNG.
//   But the plan I gave says PicoRV32 connects directly to riscv_csr_reg.
//=============================================================================

`timescale 1ns / 1ps

module trng_system_riscv (
    input  wire clk_i,
    input  wire clk_50mhz_i,
    input  wire rst_n_i,
    
    // Simple UART TX port from PicoRV32 (optional for debug)
    output wire uart_tx_o
);

    //=========================================================================
    // PicoRV32 Core
    //=========================================================================
    wire        mem_valid;
    wire        mem_instr;
    wire        mem_ready;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    wire [31:0] mem_rdata;
    
    picorv32 #(
        .PROGADDR_RESET(32'h00000000),
        .PROGADDR_IRQ(32'h00000010),
        .ENABLE_COUNTERS(1),
        .ENABLE_COUNTERS64(1)
    ) cpu (
        .clk         (clk_i),
        .resetn      (rst_n_i),
        .trap        (),
        .mem_valid   (mem_valid),
        .mem_instr   (mem_instr),
        .mem_ready   (mem_ready),
        .mem_addr    (mem_addr),
        .mem_wdata   (mem_wdata),
        .mem_wstrb   (mem_wstrb),
        .mem_rdata   (mem_rdata)
    );

    //=========================================================================
    // Memory Bridge
    //=========================================================================
    wire        csr_we;
    wire [31:0] csr_wdata;
    wire [31:0] csr_rdata;
    wire        trng_rd_en;
    
    riscv_trng_bridge #(
        .MEM_WORDS(4096),        // 16KB memory for firmware
        .TRNG_ADDR(32'h10000000)
    ) bridge (
        .clk_i        (clk_i),
        .rst_n_i      (rst_n_i),
        .mem_valid_i  (mem_valid),
        .mem_instr_i  (mem_instr),
        .mem_ready_o  (mem_ready),
        .mem_addr_i   (mem_addr),
        .mem_wdata_i  (mem_wdata),
        .mem_wstrb_i  (mem_wstrb),
        .mem_rdata_o  (mem_rdata),
        
        .csr_we_o     (csr_we),
        .csr_wdata_o  (csr_wdata),
        .csr_rdata_i  (csr_rdata),
        .trng_rd_en_o (trng_rd_en)
    );

    //=========================================================================
    // RISC-V CSR Register (Paper Format)
    //=========================================================================
    wire        trng_enable;
    wire        trng_data_valid;
    wire [15:0] trng_data;
    wire [5:0]  trng_fifo_count;
    wire [1:0]  trng_fsm_state;
    wire [7:0]  trng_fault_stages;
    wire [7:0]  trng_active_stages;

    riscv_csr_reg csr_reg (
        .clk_i                (clk_i),
        .rst_n_i              (rst_n_i),
        .csr_we_i             (csr_we),
        .csr_wdata_i          (csr_wdata),
        .csr_rdata_o          (csr_rdata),
        .trng_enable_o        (trng_enable),
        .trng_data_valid_i    (trng_data_valid),
        .trng_data_i          (trng_data),
        .trng_fifo_count_i    (trng_fifo_count),
        .trng_fsm_state_i     (trng_fsm_state),
        .trng_fault_stages_i  (trng_fault_stages),
        .trng_active_stages_i (trng_active_stages)
    );

    //=========================================================================
    // TRNG Core (The unmodified baseline)
    //=========================================================================
    trng_top #(
        .NUM_STAGES    (8),
        .WARMUP_CYCLES (1024),
        .FIFO_DEPTH    (32)
    ) u_trng (
        .clk_i              (clk_i),
        .clk_50mhz_i        (clk_50mhz_i),
        .rst_n_i            (rst_n_i),
        .enable_i           (trng_enable),
        .rd_en_i            (trng_rd_en),
        .data_o             (trng_data),
        .data_valid_o       (trng_data_valid),
        .fifo_count_o       (trng_fifo_count),
        .fault_stages_o     (trng_fault_stages),
        .fsm_state_o        (trng_fsm_state),
        .active_stages_o    (trng_active_stages),
        .vio_fault_inject_i (8'h00) // Explicitly tie to 0
    );

    assign uart_tx_o = 1'b1; // Dummy tie-off for now

endmodule
