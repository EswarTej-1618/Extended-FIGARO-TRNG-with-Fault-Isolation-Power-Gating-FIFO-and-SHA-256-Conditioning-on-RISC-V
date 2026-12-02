//=============================================================================
// Module  : figaro_stage.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Author  : (Your Name)
// Date    : 2026
// Description:
//   One FiGaRO entropy source stage combining:
//     - 4 Fibonacci Ring Oscillators (FiROs) with different tap configs
//     - 4 Galois Ring Oscillators (GaROs) with different tap configs
//     - 1 XOR compression tree (8→1)
//     - 1 health test block (RCT + APT)
//
//   The sampled output bit from the XOR tree is registered on each rising
//   clock edge.  The health test monitors this bit stream.
//
//   Each FiGaRO stage instance in trng_top.v uses different oscillator
//   configurations (tap values) to guarantee diversity of entropy sources.
//
// Ports:
//   clk_i       - Sampling / system clock
//   rst_n_i     - Active-low synchronous reset (clears health test state)
//   enable_i    - Enable bit (low during warm-up / power-gating)
//   sample_o    - 1-bit entropy output (registered)
//   fail_o      - Health test failure (sticky)
//   rct_cnt_o   - RCT diagnostic counter
//   apt_cnt_o   - APT diagnostic counter
//
// Parameters:
//   FIRO_TAPS_0..3  - Fibonacci tap index for each FiRO
//   GARO_TAPS_0..3  - Galois tap bitmask for each GaRO
//   C_RCT, W_APT, APT_HI, APT_LO  - Health test thresholds
//=============================================================================

`timescale 1ns / 1ps

module figaro_stage #(
    // --- FiRO configurations: length MUST be ODD and unique per stage ---
    parameter FIRO_LEN   = 5,
    parameter FIRO_TAP_0 = 0,
    parameter FIRO_TAP_1 = 1,
    parameter FIRO_TAP_2 = 2,
    parameter FIRO_TAP_3 = 3,
    // --- GaRO configurations: length MUST be ODD and unique per stage ---
    // GARO_LEN drives the width of SEL_TAPS bitmask
    parameter GARO_LEN   = 7,
    parameter [127:0] GARO_TAP_0 = 7'b0000010,
    parameter [127:0] GARO_TAP_1 = 7'b0001000,
    parameter [127:0] GARO_TAP_2 = 7'b0010010,
    parameter [127:0] GARO_TAP_3 = 7'b0100001,
    // --- Health test parameters ---
    parameter C_RCT  = 255,
    parameter W_APT  = 512,
    parameter APT_HI = 500,
    parameter APT_LO = 12
)(
    input  wire        clk_i,
    input  wire        rst_n_i,
    input  wire        enable_i,
    input  wire        fault_inject_i,
    output reg         sample_o,
    output wire        fail_o,
    output wire [7:0]  rct_cnt_o,
    output wire [9:0]  apt_cnt_o
);

    //=========================================================================
    // Instantiate 4 FiROs — all with the SAME FIRO_LEN for this stage
    // but each with a different tap position for independence
    //=========================================================================
    wire firo_out_0, firo_out_1, firo_out_2, firo_out_3;

    firo #(.NUM_INV(FIRO_LEN), .SEL_TAPS(FIRO_TAP_0 % FIRO_LEN)) u_firo_0 (.out(firo_out_0));
    firo #(.NUM_INV(FIRO_LEN), .SEL_TAPS(FIRO_TAP_1 % FIRO_LEN)) u_firo_1 (.out(firo_out_1));
    firo #(.NUM_INV(FIRO_LEN), .SEL_TAPS(FIRO_TAP_2 % FIRO_LEN)) u_firo_2 (.out(firo_out_2));
    firo #(.NUM_INV(FIRO_LEN), .SEL_TAPS(FIRO_TAP_3 % FIRO_LEN)) u_firo_3 (.out(firo_out_3));

    //=========================================================================
    // Instantiate 4 GaROs — all with the SAME GARO_LEN for this stage
    //=========================================================================
    wire garo_out_0, garo_out_1, garo_out_2, garo_out_3;

    garo #(.NUM_INV(GARO_LEN), .SEL_TAPS(GARO_TAP_0[GARO_LEN-1:0])) u_garo_0 (.out(garo_out_0));
    garo #(.NUM_INV(GARO_LEN), .SEL_TAPS(GARO_TAP_1[GARO_LEN-1:0])) u_garo_1 (.out(garo_out_1));
    garo #(.NUM_INV(GARO_LEN), .SEL_TAPS(GARO_TAP_2[GARO_LEN-1:0])) u_garo_2 (.out(garo_out_2));
    garo #(.NUM_INV(GARO_LEN), .SEL_TAPS(GARO_TAP_3[GARO_LEN-1:0])) u_garo_3 (.out(garo_out_3));

    //=========================================================================
    // XOR Tree: 8 oscillator outputs → 1 raw entropy bit
    //=========================================================================
    wire raw_bit;

    xor_tree #(.NUM_INPUTS(8)) u_xor_tree (
        .in_bits({garo_out_3, garo_out_2, garo_out_1, garo_out_0,
                  firo_out_3, firo_out_2, firo_out_1, firo_out_0}),
        .out_bit(raw_bit)
    );

    //=========================================================================
    // Sample the raw bit on each clock edge (when enabled)
    //=========================================================================
    always @(posedge clk_i) begin
        if (!rst_n_i)
            sample_o <= 1'b0;
        else if (enable_i) begin
            if (fault_inject_i)
                sample_o <= 1'b0;
            else
                sample_o <= raw_bit;
        end
    end

    //=========================================================================
    // Online Health Test
    //=========================================================================
    health_test #(
        .C_RCT  (C_RCT),
        .W_APT  (W_APT),
        .APT_HI (APT_HI),
        .APT_LO (APT_LO)
    ) u_health_test (
        .clk_i     (clk_i),
        .rst_n_i   (rst_n_i),
        .enable_i  (enable_i),
        .sample_i  (sample_o),
        .fail_o    (fail_o),
        .rct_cnt_o (rct_cnt_o),
        .apt_cnt_o (apt_cnt_o)
    );

endmodule
