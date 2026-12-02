//=============================================================================
// Module  : riscv_trng_bridge.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Description:
//   A simple memory-mapped bridge connecting PicoRV32's native memory 
//   interface to the single 32-bit TRNG CSR register.
//   Also acts as the instruction and data memory for PicoRV32 (BRAM).
//=============================================================================

`timescale 1ns / 1ps

module riscv_trng_bridge #(
    parameter MEM_WORDS = 2048,   // 8KB memory
    parameter TRNG_ADDR = 32'h10000000
)(
    input  wire        clk_i,
    input  wire        rst_n_i,
    
    // PicoRV32 Memory Interface
    input  wire        mem_valid_i,
    input  wire        mem_instr_i,
    output reg         mem_ready_o,
    input  wire [31:0] mem_addr_i,
    input  wire [31:0] mem_wdata_i,
    input  wire [3:0]  mem_wstrb_i,
    output reg  [31:0] mem_rdata_o,
    
    // TRNG CSR Interface
    output reg         csr_we_o,
    output reg  [31:0] csr_wdata_o,
    input  wire [31:0] csr_rdata_i,
    
    // TRNG Read Enable (to pop FIFO)
    output reg         trng_rd_en_o
);

    // Main memory (BRAM) for PicoRV32
    reg [31:0] ram [0:MEM_WORDS-1];
    
    // Initialize memory with a safe loop if no firmware is loaded
    // (Actual firmware will be loaded via Vivado updatemem or sim)
    integer i;
    initial begin
        for (i = 0; i < MEM_WORDS; i = i + 1) begin
            ram[i] = 32'h00000013; // NOP instruction
        end
    end

    // Memory access logic
    wire is_trng_access = (mem_addr_i == TRNG_ADDR);
    
    // Word address for BRAM
    wire [29:0] word_addr = mem_addr_i[31:2];
    wire addr_in_ram = (word_addr < MEM_WORDS) && !is_trng_access;
    
    // TRNG data read state to generate exactly one rd_en pulse
    reg trng_read_pending;
    
    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            mem_ready_o <= 1'b0;
            mem_rdata_o <= 32'h0;
            csr_we_o <= 1'b0;
            csr_wdata_o <= 32'h0;
            trng_rd_en_o <= 1'b0;
            trng_read_pending <= 1'b0;
        end else begin
            // Defaults
            csr_we_o <= 1'b0;
            trng_rd_en_o <= 1'b0;
            
            if (mem_valid_i && !mem_ready_o) begin
                if (is_trng_access) begin
                    if (|mem_wstrb_i) begin
                        // Write to TRNG CSR
                        csr_we_o <= 1'b1;
                        csr_wdata_o <= mem_wdata_i;
                        mem_ready_o <= 1'b1;
                    end else begin
                        // Read from TRNG CSR
                        // On the first cycle of a read access to TRNG, grab the data
                        mem_rdata_o <= csr_rdata_i;
                        // And pulse rd_en_o once to pop the FIFO (if data is valid)
                        // Wait, we only want to pop if data is valid, but the FIFO handles empty state.
                        trng_rd_en_o <= 1'b1;
                        mem_ready_o <= 1'b1;
                    end
                end else if (addr_in_ram) begin
                    // Write to RAM
                    if (mem_wstrb_i[0]) ram[word_addr][ 7: 0] <= mem_wdata_i[ 7: 0];
                    if (mem_wstrb_i[1]) ram[word_addr][15: 8] <= mem_wdata_i[15: 8];
                    if (mem_wstrb_i[2]) ram[word_addr][23:16] <= mem_wdata_i[23:16];
                    if (mem_wstrb_i[3]) ram[word_addr][31:24] <= mem_wdata_i[31:24];
                    
                    // Read from RAM
                    // Standard synchronous BRAM read
                    // mem_ready_o will be asserted next cycle for 1 wait state
                    trng_read_pending <= 1'b1; // reuse this as a 1-cycle delay
                end else begin
                    // Unmapped address
                    mem_rdata_o <= 32'hDEADBEEF;
                    mem_ready_o <= 1'b1;
                end
            end else if (trng_read_pending) begin
                mem_rdata_o <= ram[word_addr];
                mem_ready_o <= 1'b1;
                trng_read_pending <= 1'b0;
            end else begin
                mem_ready_o <= 1'b0;
            end
        end
    end

endmodule
