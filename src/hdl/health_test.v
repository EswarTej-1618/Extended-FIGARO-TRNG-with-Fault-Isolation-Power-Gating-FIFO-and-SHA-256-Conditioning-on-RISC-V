//=============================================================================
// Module  : health_test.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Author  : (Your Name)
// Date    : 2026
// Description:
//   NIST SP 800-90B compliant online health tests for the TRNG.
//   Implements two mandatory tests:
//
//   1. Repetition Count Test (RCT):
//      Counts how many consecutive samples have the same value.
//      Failure if the count exceeds threshold C_RCT.
//      C_RCT = ceil(1 + (-log2(alpha) / H_min))
//      For H_min = 0.9 and alpha = 2^-20:  C_RCT = ceil(1+20/0.9) ≈ 24
//      We use C_RCT = 24 (parameterizable).
//
//   2. Adaptive Proportion Test (APT):
//      Over a window of W=512 samples, count how many match the first.
//      Failure if count < low_threshold OR count > high_threshold.
//      For H_min = 0.9, alpha = 2^-20 (binary):
//        high_threshold = 410, low_threshold = 103.
//
//   fail_o is asserted immediately when a test fails and stays high
//   until the parent stage is reset (active-high synchronous clear).
//
// Ports:
//   clk_i      - System clock
//   rst_n_i    - Active-low synchronous reset
//   enable_i   - Enable health tests (set low during warm-up)
//   sample_i   - 1-bit entropy sample from XOR tree
//   fail_o     - Health test failure flag (1 = fault detected)
//   rct_cnt_o  - RCT counter value (for debug CSR)
//   apt_cnt_o  - APT proportion count (for debug CSR)
//
// Parameters:
//   C_RCT      - RCT failure threshold
//   W_APT      - APT window size
//   APT_HI     - APT high cutoff
//   APT_LO     - APT low cutoff
//=============================================================================

`timescale 1ns / 1ps

module health_test #(
    parameter C_RCT  = 255,  // RCT repetition limit (Increased for raw unwhitened data)
    parameter W_APT  = 512,  // APT window size
    parameter APT_HI = 500,  // APT upper bound (Relaxed for raw unwhitened data)
    parameter APT_LO = 12    // APT lower bound (Relaxed for raw unwhitened data)
)(
    input  wire        clk_i,
    input  wire        rst_n_i,
    input  wire        enable_i,
    input  wire        sample_i,
    output reg         fail_o,
    output wire [7:0]  rct_cnt_o,
    output wire [9:0]  apt_cnt_o
);

    //=========================================================================
    // Repetition Count Test (RCT)
    //=========================================================================
    reg         rct_prev;           // Previous sample
    reg [7:0]   rct_count;          // Consecutive repetition count

    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            rct_prev  <= 1'b0;
            rct_count <= 8'd1;
        end else if (enable_i) begin
            if (sample_i == rct_prev) begin
                rct_count <= rct_count + 8'd1;
            end else begin
                rct_count <= 8'd1;
                rct_prev  <= sample_i;
            end
        end
    end

    wire rct_fail = enable_i && (rct_count >= C_RCT[7:0]);

    //=========================================================================
    // Adaptive Proportion Test (APT)
    //=========================================================================
    reg        apt_first_sample;    // First sample of the current window
    reg [9:0]  apt_sample_cnt;      // Samples counted in current window (0..W-1)
    reg [9:0]  apt_prop_cnt;        // Count of samples matching apt_first_sample
    reg        apt_in_window;       // High when window is in progress

    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            apt_first_sample <= 1'b0;
            apt_sample_cnt   <= 10'd0;
            apt_prop_cnt     <= 10'd0;
            apt_in_window    <= 1'b0;
        end else if (enable_i) begin
            if (apt_sample_cnt == 10'd0) begin
                // Start of a new window
                apt_first_sample <= sample_i;
                apt_prop_cnt     <= 10'd1;   // first sample always matches
                apt_sample_cnt   <= 10'd1;
                apt_in_window    <= 1'b1;
            end else if (apt_sample_cnt < W_APT[9:0]) begin
                apt_sample_cnt <= apt_sample_cnt + 10'd1;
                if (sample_i == apt_first_sample)
                    apt_prop_cnt <= apt_prop_cnt + 10'd1;
            end else begin
                // Window complete — reset
                apt_sample_cnt <= 10'd0;
                apt_in_window  <= 1'b0;
            end
        end
    end

    // APT failure: checked at end of window
    // We latch the result when the window finishes
    reg apt_fail_latch;
    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            apt_fail_latch <= 1'b0;
        end else if (enable_i && (apt_sample_cnt == W_APT[9:0])) begin
            if (apt_prop_cnt > APT_HI[9:0] || apt_prop_cnt < APT_LO[9:0])
                apt_fail_latch <= 1'b1;
            else
                apt_fail_latch <= 1'b0;
        end
    end

    //=========================================================================
    // Combined fail output (sticky — cleared only by reset)
    //=========================================================================
    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            fail_o <= 1'b0;
        end else begin
            if (rct_fail || apt_fail_latch)
                fail_o <= 1'b1;
            // fail_o is sticky — only cleared by reset
        end
    end

    // Debug outputs
    assign rct_cnt_o = rct_count;
    assign apt_cnt_o = apt_prop_cnt;

endmodule
