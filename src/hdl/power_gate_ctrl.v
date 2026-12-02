//=============================================================================
// Module  : power_gate_ctrl.v
// Project : Extended TRNG on RISC-V (ZedBoard) - Extension 2
// Description:
//   Demand-driven power gating controller. Uses a Xilinx BUFGCE primitive
//   to clock-gate the entire TRNG generator core when the RISC-V host sets
//   ENABLE=0. When ENABLE transitions 0->1, it waits for WARMUP_CYCLES
//   before signalling the FSM to resume entropy generation.
//=============================================================================

`timescale 1ns / 1ps

module power_gate_ctrl #(
    parameter WARMUP_CYCLES = 1024
)(
    input  wire clk_i,        // Un-gated system clock from AXI
    input  wire rst_n_i,
    input  wire enable_i,     // From CSR ENABLE bit
    
    output wire clk_gated_o,  // Gated clock to drive the TRNG stages
    output wire warmup_done_o // Indicates safe to generate entropy
);

    //=========================================================================
    // Clock Gating using Xilinx Primitive
    //=========================================================================
    // When enable_i is 1, the clock passes through.
    // When enable_i is 0, the clock is stopped (power saved).
    BUFGCE u_bufgce (
        .O  (clk_gated_o),
        .I  (clk_i),
        .CE (enable_i)
    );

    //=========================================================================
    // Warm-up Counter on the Ungated Clock
    //=========================================================================
    reg [15:0] warmup_cnt;
    reg        warmup_done;
    reg        enable_prev;

    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            warmup_cnt  <= 16'd0;
            warmup_done <= 1'b0;
            enable_prev <= 1'b0;
        end else begin
            enable_prev <= enable_i;
            
            // Detect rising edge of enable_i to start warm-up
            if (enable_i && !enable_prev) begin
                warmup_cnt  <= 16'd0;
                warmup_done <= 1'b0;
            end else if (enable_i) begin
                if (warmup_cnt < WARMUP_CYCLES[15:0]) begin
                    warmup_cnt <= warmup_cnt + 16'd1;
                end else begin
                    warmup_done <= 1'b1;
                end
            end else begin
                warmup_cnt  <= 16'd0;
                warmup_done <= 1'b0;
            end
        end
    end

    assign warmup_done_o = warmup_done;

endmodule
