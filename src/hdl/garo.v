//=============================================================================
// Module  : garo.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Author  : (Your Name)
// Date    : 2026
// Description:
//   Galois Ring Oscillator (GaRO) stage.
//   Unlike a Fibonacci RO, the GaRO places the XOR feedback AT each tap
//   position within the ring (like a Galois LFSR), distributing the
//   jitter sources more evenly throughout the oscillator.
//
//   The parameter SEL_TAPS is a bitmask — bit[i]=1 means there is an
//   XOR injection at stage i.  Multiple taps can be active simultaneously.
//
//   IMPORTANT SYNTHESIS NOTE:
//   All internal nodes carry (* KEEP="true" *) and (* DONT_TOUCH="true" *)
//   to prevent Vivado from collapsing the ring.
//
// Parameters:
//   NUM_INV  - Total number of stages (must be ODD for oscillation)
//   SEL_TAPS - Bitmask of Galois tap positions
//=============================================================================

`timescale 1ns / 1ps

module garo #(
    parameter NUM_INV  = 7,
    parameter [31:0] SEL_TAPS = 7'b0001010  // Taps at bit positions 1 and 3
)(
    output wire out
);

    // Internal stage nodes — preserved in synthesis
    (* KEEP = "true", DONT_TOUCH = "true" *)
    wire [NUM_INV-1:0] stage;

    genvar i;
    generate
        for (i = 0; i < NUM_INV; i = i + 1) begin : galois_chain
            if (i == NUM_INV-1) begin
                // Last inverter: feeds back to close the ring.
                // Galois feedback comes ONLY from this last stage.
                (* KEEP = "true", DONT_TOUCH = "true" *)
                assign stage[NUM_INV-1] = ~stage[NUM_INV-2];
            end else if (i == 0) begin
                // First stage: ring closure point, XOR with last stage
                // if tap[0] is set, otherwise just invert previous
                if (SEL_TAPS[0]) begin
                    (* KEEP = "true", DONT_TOUCH = "true" *)
                    assign stage[0] = ~(stage[NUM_INV-1] ^ stage[0]);
                    // Galois feedback: invert XOR of last stage and tap[0]
                end else begin
                    (* KEEP = "true", DONT_TOUCH = "true" *)
                    assign stage[0] = ~stage[NUM_INV-1];
                end
            end else begin
                // Middle stages: insert XOR at tap positions (Galois style)
                if (SEL_TAPS[i]) begin
                    (* KEEP = "true", DONT_TOUCH = "true" *)
                    assign stage[i] = ~(stage[i-1] ^ stage[NUM_INV-1]);
                end else begin
                    (* KEEP = "true", DONT_TOUCH = "true" *)
                    assign stage[i] = ~stage[i-1];
                end
            end
        end
    endgenerate

    // Output from last stage
    assign out = stage[NUM_INV-1];

endmodule
