//=============================================================================
// Module  : fault_isolation_ctrl.v
// Project : Extended TRNG on RISC-V (ZedBoard) - Extension 1
// Description:
//   Fault isolation controller for RISC-V health monitoring. Monitors the 
//   `fail_o` flags from all 8 FiGaRO stages. When a stage fails its health
//   masked out so its output no longer contributes to the XOR tree.
//   The TRNG continues to operate as long as at least one stage is active.
//   If all stages fail, the DEAD state flag is asserted.
//=============================================================================

`timescale 1ns / 1ps

module fault_isolation_ctrl #(
    parameter NUM_STAGES = 8
)(
    input  wire                  clk_i,
    input  wire                  rst_n_i,
    input  wire [NUM_STAGES-1:0] stage_fail_i,
    
    output wire [NUM_STAGES-1:0] active_stages_o,
    output wire [NUM_STAGES-1:0] stage_fault_map_o,
    output wire                  force_dead_o
);

    reg [NUM_STAGES-1:0] active_mask;

    // A stage is active if it hasn't failed
    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            active_mask <= {NUM_STAGES{1'b1}}; // All stages active on reset
        end else begin
            active_mask <= ~stage_fail_i;
        end
    end

    assign active_stages_o   = active_mask;
    assign stage_fault_map_o = ~active_mask;
    
    // If active mask is 0 (all stages failed), force system to DEAD state
    assign force_dead_o = (active_mask == {NUM_STAGES{1'b0}});

endmodule
