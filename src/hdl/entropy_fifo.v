//=============================================================================
// Module  : entropy_fifo.v
// Project : Extended TRNG on RISC-V (ZedBoard) - Extension 3
// Description:
//   Output FIFO to decouple generation from RISC-V host reads.
//   Instead of stalling the RISC-V PicoRV32 while 16 bits are generated, the TRNG
//   continuously pushes words into this FIFO (if ENABLE=1). The RISC-V
//   can read words in a burst until FIFO_COUNT is 0.
//=============================================================================

`timescale 1ns / 1ps

module entropy_fifo #(
    parameter DEPTH = 32,    // Must be a power of 2
    parameter DWIDTH = 16
)(
    input  wire              clk_i,
    input  wire              rst_n_i,
    
    // Write interface (from TRNG generator)
    input  wire              wr_en_i,
    input  wire [DWIDTH-1:0] wr_data_i,
    output wire              full_o,
    
    // Read interface (to CSR wrapper)
    input  wire              rd_en_i,
    output wire [DWIDTH-1:0] rd_data_o,
    output wire              empty_o,
    
    // Status
    output wire [5:0]        fifo_count_o // 0 to 32 (for DEPTH=32)
);

    // Memory array
    reg [DWIDTH-1:0] mem [0:DEPTH-1];
    
    // Pointers (one extra bit to distinguish full from empty)
    reg [5:0] wr_ptr;
    reg [5:0] rd_ptr;
    
    // Full and empty logic
    assign empty_o = (wr_ptr == rd_ptr);
    assign full_o  = (wr_ptr[5] != rd_ptr[5]) && (wr_ptr[4:0] == rd_ptr[4:0]);
    
    // FIFO count calculation
    assign fifo_count_o = wr_ptr - rd_ptr;

    // Read data (asynchronous read for simple FW compatibility)
    assign rd_data_o = mem[rd_ptr[4:0]];

    // Write process
    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            wr_ptr <= 6'd0;
        end else if (wr_en_i && !full_o) begin
            mem[wr_ptr[4:0]] <= wr_data_i;
            wr_ptr <= wr_ptr + 6'd1;
        end
    end

    // Read process
    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            rd_ptr <= 6'd0;
        end else if (rd_en_i && !empty_o) begin
            rd_ptr <= rd_ptr + 6'd1;
        end
    end

endmodule
