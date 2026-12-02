//=============================================================================
// Module  : xor_tree.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Author  : (Your Name)
// Date    : 2026
// Description:
//   XOR compression tree for combining the outputs of multiple ring
//   oscillators (both FiROs and GaROs) into a single bit.
//
//   This uses a balanced binary XOR tree to minimise routing skew.
//   The number of inputs must be a power of 2; for non-power-of-2 counts
//   tie unused inputs to 1'b0.
//
//   All intermediate wire nodes are preserved with KEEP/DONT_TOUCH so
//   the synthesiser cannot simplify the tree and eliminate oscillator
//   outputs.
//
// Parameters:
//   NUM_INPUTS - Number of oscillator inputs (default 8: 4 FiROs + 4 GaROs)
//=============================================================================

`timescale 1ns / 1ps

module xor_tree #(
    parameter NUM_INPUTS = 8
)(
    input  wire [NUM_INPUTS-1:0] in_bits,
    output wire                  out_bit
);

    // Level-1: XOR pairs (4 outputs from 8 inputs)
    (* KEEP = "true", DONT_TOUCH = "true" *)
    wire [NUM_INPUTS/2-1:0] lvl1;

    genvar i;
    generate
        for (i = 0; i < NUM_INPUTS/2; i = i + 1) begin : xor_lvl1
            (* KEEP = "true", DONT_TOUCH = "true" *)
            assign lvl1[i] = in_bits[2*i] ^ in_bits[2*i+1];
        end
    endgenerate

    // Level-2: XOR pairs of level-1 outputs (2 outputs from 4)
    (* KEEP = "true", DONT_TOUCH = "true" *)
    wire [NUM_INPUTS/4-1:0] lvl2;

    generate
        for (i = 0; i < NUM_INPUTS/4; i = i + 1) begin : xor_lvl2
            (* KEEP = "true", DONT_TOUCH = "true" *)
            assign lvl2[i] = lvl1[2*i] ^ lvl1[2*i+1];
        end
    endgenerate

    // Level-3: Final XOR (1 output from 2) — for NUM_INPUTS=8
    (* KEEP = "true", DONT_TOUCH = "true" *)
    wire lvl3;
    assign lvl3 = lvl2[0] ^ lvl2[1];

    assign out_bit = lvl3;

endmodule
