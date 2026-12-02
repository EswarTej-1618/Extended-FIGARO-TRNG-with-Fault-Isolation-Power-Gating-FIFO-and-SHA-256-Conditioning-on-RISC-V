//=============================================================================
// Module  : firo.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Author  : (Your Name)
// Date    : 2026
// Description:
//   Fibonacci Ring Oscillator (FiRO) stage.
//   A configurable-length inverter ring with a configurable tap for XOR
//   feedback that creates the Fibonacci connection.
//
//   IMPORTANT SYNTHESIS NOTE:
//   The (* KEEP="true" *) and (* DONT_TOUCH="true" *) attributes are
//   critical. Without them, Vivado will optimise away the ring oscillator
//   during synthesis. Each stage element is individually preserved.
//
//   The parameter SEL_TAPS selects which internal node is XOR'd back into
//   the first stage input.  Different FiRO instances in the top-level
//   must use DIFFERENT tap values so they oscillate at different effective
//   frequencies and are therefore statistically independent.
//
// Parameters:
//   NUM_INV  - Total number of inverter stages (must be ODD for oscillation)
//   SEL_TAPS - Fibonacci tap position (0 … NUM_INV-1)
//=============================================================================

`timescale 1ns / 1ps

module firo #(
    parameter NUM_INV  = 5,   // Must be odd
    parameter SEL_TAPS = 2    // Fibonacci tap index (0-based)
)(
    output wire out           // Sampled oscillator output
);

    // Ring of inverter nodes — must not be optimised away
    (* KEEP = "true", DONT_TOUCH = "true" *)
    wire [NUM_INV-1:0] stage;

    // Generate inverter chain
    genvar i;
    generate
        for (i = 0; i < NUM_INV; i = i + 1) begin : inv_chain
            if (i == 0) begin
                // First stage: Input is XOR of last stage and tap stage
                // This is the "Fibonacci" connection
                (* KEEP = "true", DONT_TOUCH = "true" *)
                assign stage[0] = ~(stage[NUM_INV-1] ^ stage[SEL_TAPS]);
            end else begin
                (* KEEP = "true", DONT_TOUCH = "true" *)
                assign stage[i] = ~stage[i-1];
            end
        end
    endgenerate

    // Output is taken from the last stage
    assign out = stage[NUM_INV-1];

endmodule
