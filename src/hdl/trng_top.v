//=============================================================================
// Module  : trng_top.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Author  : (Your Name)
// Date    : 2026
// Description:
//   RISC-V TRNG Core instantiating 8 FiGaRO stages and the main FSM.
//   Each stage has unique oscillator tap configurations for independence.
//
//   FSM States:
//     BIST  - Built-In Self-Test: all stages enabled, health tests running
//             Waits WARMUP_CYCLES before transitioning to WAIT
//     WAIT  - Idle: waits for the host to set ENABLE in the CSR
//     ES16  - Entropy Sampling: accumulates 16 bits and asserts data_valid_o
//     DEAD  - Failure state: one or more health tests failed; only exits
//             on external reset
//
//   Data output:
//     The 8 stage outputs are XOR'd together each clock cycle. When 16
//     output bits have been accumulated, data_valid_o pulses for 1 cycle
//     and data_o presents the 16-bit random word.
//
//   CSR interface ports are exposed for the csr_wrapper.v layer.
//
// Ports:
//   clk_i           - System clock (from AXI4-Lite / PL clock)
//   rst_n_i         - Active-low synchronous reset
//   enable_i        - Host-controlled enable (from CSR ENABLE bit)
//   data_o          - 16-bit random output word
//   data_valid_o    - Pulses high for 1 cycle when data_o is valid
//   fault_stages_o  - 8-bit mask of which stages reported a health failure
//   fsm_state_o     - 2-bit FSM state for CSR STATUS field
//   active_stages_o - 8-bit mask of stages currently active (not masked)
//
//   Parameters:
//     NUM_STAGES    - Number of FiGaRO stages (must be 8)
//     WARMUP_CYCLES - Cycles to wait after clock-gating release
//=============================================================================

`timescale 1ns / 1ps

module trng_top #(
    parameter NUM_STAGES    = 8,
    parameter WARMUP_CYCLES = 1024,
    parameter FIFO_DEPTH    = 32
)(
    input  wire        clk_i,
    input  wire        clk_50mhz_i,
    input  wire        rst_n_i,
    input  wire        enable_i,
    
    // Read interface for FIFO
    input  wire        rd_en_i,
    output wire [15:0] data_o,
    output wire        data_valid_o,
    output wire [5:0]  fifo_count_o,
    
    // Status/Debug
    output wire [7:0]  fault_stages_o,
    output wire [1:0]  fsm_state_o,
    output wire [7:0]  active_stages_o,
    
    // Fault Injection
    input  wire [7:0]  vio_fault_inject_i
);

    //=========================================================================
    // Controller instances
    //=========================================================================
    wire                  clk_gated;
    // ILA probe: warmup completion, fault, and active stage mask
    (* mark_debug = "true", keep = "true" *) wire warmup_done;
    (* mark_debug = "true", keep = "true" *) wire [NUM_STAGES-1:0] active_stages_mask;
    (* mark_debug = "true", keep = "true" *) wire force_dead;
    
    power_gate_ctrl #(
        .WARMUP_CYCLES(WARMUP_CYCLES)
    ) u_power_gate (
        .clk_i         (clk_i),
        .rst_n_i       (rst_n_i),
        .enable_i      (enable_i),
        .clk_gated_o   (clk_gated),
        .warmup_done_o (warmup_done)
    );

    //=========================================================================
    // FSM State Encoding
    //=========================================================================
    localparam FSM_BIST   = 3'd0;
    localparam FSM_WAIT   = 3'd1;
    localparam FSM_ACCUM  = 3'd2; // Shift in 512 raw bits
    localparam FSM_HASH1  = 3'd3; // Run block 1
    localparam FSM_HASH2  = 3'd4; // Run block 2 (padding)
    localparam FSM_WRITE  = 3'd5; // Push 16 words to FIFO
    localparam FSM_DEAD   = 3'd6;

    // ILA probe: FSM state registers
    (* mark_debug = "true", keep = "true" *) reg [2:0] fsm_state, fsm_next;

    //=========================================================================
    // Stage signals
    //=========================================================================
    // ILA probe: per-stage entropy samples and health fail flags
    (* mark_debug = "true", keep = "true" *) wire [NUM_STAGES-1:0] stage_sample;
    (* mark_debug = "true", keep = "true" *) wire [NUM_STAGES-1:0] stage_fail;
    wire [7:0]            rct_cnt [0:NUM_STAGES-1]; // per-stage RCT counter
    wire [9:0]            apt_cnt [0:NUM_STAGES-1]; // per-stage APT counter

    // Enable per-stage: during BIST and ES16, all non-faulted stages enabled
    reg [NUM_STAGES-1:0] stage_enable;

    //=========================================================================
    // Instantiate 8 FiGaRO stages — each with a UNIQUE chain length!
    //
    // This is the KEY fix for injection locking.
    // When all stages have the same length, they all oscillate at the same
    // frequency and lock onto the 100MHz system clock together.
    //
    // By giving each stage a different ODD prime length, they each oscillate
    // at a DIFFERENT natural frequency. This makes it impossible for the
    // system clock to lock all of them simultaneously.
    //
    //   Stage | FIRO_LEN | GARO_LEN | Approx FIRO freq | Approx GARO freq
    //   ------+----------+----------+------------------+-----------------
    //     0   |    5     |    7     |    ~333 MHz      |    ~238 MHz
    //     1   |    7     |    9     |    ~238 MHz      |    ~185 MHz
    //     2   |    9     |   11     |    ~185 MHz      |    ~152 MHz
    //     3   |   11     |   13     |    ~152 MHz      |    ~128 MHz
    //     4   |   13     |   15     |    ~128 MHz      |    ~111 MHz
    //     5   |   15     |   17     |    ~111 MHz      |     ~98 MHz
    //     6   |   17     |   19     |     ~98 MHz      |     ~88 MHz
    //     7   |   19     |   21     |     ~88 MHz      |     ~79 MHz
    //
    // GARO_TAP bitmasks are 21-bits wide (for the largest stage, stage 7)
    // Smaller stages just use the lower bits automatically via [GARO_LEN-1:0]
    //=========================================================================

    // Stage 0: FIRO_LEN=5, GARO_LEN=7
    figaro_stage #(
        .FIRO_LEN(5), .FIRO_TAP_0(0), .FIRO_TAP_1(1), .FIRO_TAP_2(2), .FIRO_TAP_3(3),
        .GARO_LEN(7),
        .GARO_TAP_0(21'b000000000000000_0000010),
        .GARO_TAP_1(21'b000000000000000_0001000),
        .GARO_TAP_2(21'b000000000000000_0010010),
        .GARO_TAP_3(21'b000000000000000_0100000))
    u_stage_0(.clk_i(clk_gated),.rst_n_i(rst_n_i),.enable_i(stage_enable[0]),
              .fault_inject_i(vio_fault_inject_i[0]),
              .sample_o(stage_sample[0]),.fail_o(stage_fail[0]),
              .rct_cnt_o(rct_cnt[0]),.apt_cnt_o(apt_cnt[0]));

    // Stage 1: FIRO_LEN=7, GARO_LEN=9
    figaro_stage #(
        .FIRO_LEN(7), .FIRO_TAP_0(1), .FIRO_TAP_1(2), .FIRO_TAP_2(3), .FIRO_TAP_3(0),
        .GARO_LEN(9),
        .GARO_TAP_0(21'b000000000000_000000101),
        .GARO_TAP_1(21'b000000000000_000010000),
        .GARO_TAP_2(21'b000000000000_000100100),
        .GARO_TAP_3(21'b000000000000_000001001))
    u_stage_1(.clk_i(clk_gated),.rst_n_i(rst_n_i),.enable_i(stage_enable[1]),
              .fault_inject_i(vio_fault_inject_i[1]),
              .sample_o(stage_sample[1]),.fail_o(stage_fail[1]),
              .rct_cnt_o(rct_cnt[1]),.apt_cnt_o(apt_cnt[1]));

    // Stage 2: FIRO_LEN=9, GARO_LEN=11
    figaro_stage #(
        .FIRO_LEN(9), .FIRO_TAP_0(2), .FIRO_TAP_1(3), .FIRO_TAP_2(4), .FIRO_TAP_3(0),
        .GARO_LEN(11),
        .GARO_TAP_0(21'b0000000000_00000001010),
        .GARO_TAP_1(21'b0000000000_00000100000),
        .GARO_TAP_2(21'b0000000000_00000001001),
        .GARO_TAP_3(21'b0000000000_00000010010))
    u_stage_2(.clk_i(clk_gated),.rst_n_i(rst_n_i),.enable_i(stage_enable[2]),
              .fault_inject_i(vio_fault_inject_i[2]),
              .sample_o(stage_sample[2]),.fail_o(stage_fail[2]),
              .rct_cnt_o(rct_cnt[2]),.apt_cnt_o(apt_cnt[2]));

    // Stage 3: FIRO_LEN=11, GARO_LEN=13
    figaro_stage #(
        .FIRO_LEN(11), .FIRO_TAP_0(3), .FIRO_TAP_1(4), .FIRO_TAP_2(0), .FIRO_TAP_3(1),
        .GARO_LEN(13),
        .GARO_TAP_0(21'b00000000_0000000010100),
        .GARO_TAP_1(21'b00000000_0000000000001),
        .GARO_TAP_2(21'b00000000_0000000100010),
        .GARO_TAP_3(21'b00000000_0000000001100))
    u_stage_3(.clk_i(clk_gated),.rst_n_i(rst_n_i),.enable_i(stage_enable[3]),
              .fault_inject_i(vio_fault_inject_i[3]),
              .sample_o(stage_sample[3]),.fail_o(stage_fail[3]),
              .rct_cnt_o(rct_cnt[3]),.apt_cnt_o(apt_cnt[3]));

    // Stage 4: FIRO_LEN=13, GARO_LEN=15
    figaro_stage #(
        .FIRO_LEN(13), .FIRO_TAP_0(4), .FIRO_TAP_1(0), .FIRO_TAP_2(1), .FIRO_TAP_3(2),
        .GARO_LEN(15),
        .GARO_TAP_0(21'b000000_000000000101000),
        .GARO_TAP_1(21'b000000_000000000000011),
        .GARO_TAP_2(21'b000000_000000000001010),
        .GARO_TAP_3(21'b000000_000000000010100))
    u_stage_4(.clk_i(clk_gated),.rst_n_i(rst_n_i),.enable_i(stage_enable[4]),
              .fault_inject_i(vio_fault_inject_i[4]),
              .sample_o(stage_sample[4]),.fail_o(stage_fail[4]),
              .rct_cnt_o(rct_cnt[4]),.apt_cnt_o(apt_cnt[4]));

    // Stage 5: FIRO_LEN=15, GARO_LEN=17
    figaro_stage #(
        .FIRO_LEN(15), .FIRO_TAP_0(0), .FIRO_TAP_1(2), .FIRO_TAP_2(4), .FIRO_TAP_3(1),
        .GARO_LEN(17),
        .GARO_TAP_0(21'b0000_00000000000010001),
        .GARO_TAP_1(21'b0000_00000000000001010),
        .GARO_TAP_2(21'b0000_00000000000100100),
        .GARO_TAP_3(21'b0000_00000000000000101))
    u_stage_5(.clk_i(clk_gated),.rst_n_i(rst_n_i),.enable_i(stage_enable[5]),
              .fault_inject_i(vio_fault_inject_i[5]),
              .sample_o(stage_sample[5]),.fail_o(stage_fail[5]),
              .rct_cnt_o(rct_cnt[5]),.apt_cnt_o(apt_cnt[5]));

    // Stage 6: FIRO_LEN=17, GARO_LEN=19
    figaro_stage #(
        .FIRO_LEN(17), .FIRO_TAP_0(1), .FIRO_TAP_1(3), .FIRO_TAP_2(0), .FIRO_TAP_3(4),
        .GARO_LEN(19),
        .GARO_TAP_0(21'b00_0000000000000100000),
        .GARO_TAP_1(21'b00_0000000000000010100),
        .GARO_TAP_2(21'b00_0000000000000000110),
        .GARO_TAP_3(21'b00_0000000000000001001))
    u_stage_6(.clk_i(clk_gated),.rst_n_i(rst_n_i),.enable_i(stage_enable[6]),
              .fault_inject_i(vio_fault_inject_i[6]),
              .sample_o(stage_sample[6]),.fail_o(stage_fail[6]),
              .rct_cnt_o(rct_cnt[6]),.apt_cnt_o(apt_cnt[6]));

    // Stage 7: FIRO_LEN=19, GARO_LEN=21
    figaro_stage #(
        .FIRO_LEN(19), .FIRO_TAP_0(2), .FIRO_TAP_1(4), .FIRO_TAP_2(1), .FIRO_TAP_3(3),
        .GARO_LEN(21),
        .GARO_TAP_0(21'b000000000000000000111),
        .GARO_TAP_1(21'b000000000000001010100),
        .GARO_TAP_2(21'b000000000000000010001),
        .GARO_TAP_3(21'b000000000000000100010))
    u_stage_7(.clk_i(clk_gated),.rst_n_i(rst_n_i),.enable_i(stage_enable[7]),
              .fault_inject_i(vio_fault_inject_i[7]),
              .sample_o(stage_sample[7]),.fail_o(stage_fail[7]),
              .rct_cnt_o(rct_cnt[7]),.apt_cnt_o(apt_cnt[7]));


    //=========================================================================
    // Fault Isolation
    //=========================================================================
    fault_isolation_ctrl #(
        .NUM_STAGES(NUM_STAGES)
    ) u_fault_iso (
        .clk_i             (clk_i),     // System clock
        .rst_n_i           (rst_n_i),
        .stage_fail_i      (stage_fail),
        .active_stages_o   (active_stages_mask),
        .stage_fault_map_o (fault_stages_o),
        .force_dead_o      (force_dead)
    );

    //=========================================================================
    // Raw Entropy (Undecimated XOR of all 8 stages)
    //=========================================================================
    (* mark_debug = "true", keep = "true" *) wire entropy_bit;
    assign entropy_bit = ^stage_sample; 

    // Accumulate 512 raw bits
    (* mark_debug = "true", keep = "true" *) reg [511:0] raw_buf;
    (* mark_debug = "true", keep = "true" *) reg [9:0]   bit_count;

    //=========================================================================
    // SHA-256 Conditioning Core
    //=========================================================================
    reg          sha_init_100;
    reg          sha_next_100;
    reg  [511:0] sha_block;
    wire [255:0] sha_digest;
    wire         sha_ready;

    // CDC Pulse stretchers: 100MHz 1-cycle pulses stretched to 2 cycles
    reg sha_init_d, sha_next_d;
    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            sha_init_d <= 1'b0;
            sha_next_d <= 1'b0;
        end else begin
            sha_init_d <= sha_init_100;
            sha_next_d <= sha_next_100;
        end
    end
    wire sha_init = sha_init_100 | sha_init_d;
    wire sha_next = sha_next_100 | sha_next_d;

    sha256_core u_sha256 (
        .clk_i    (clk_50mhz_i),
        .rst_n_i  (rst_n_i),
        .init_i   (sha_init),
        .next_i   (sha_next),
        .block_i  (sha_block),
        .digest_o (sha_digest),
        .ready_o  (sha_ready)
    );

    // 2-Block Message Padding (FIPS 180-4 standard padding for L=512)
    // Block 1 is the 512 raw bits themselves.
    // Block 2 is the padding: '1' bit, then 447 zeros, then the 64-bit length (L=512 = 0x200).
    wire [511:0] PADDING_BLOCK = {1'b1, 447'd0, 64'h0000000000000200};

    // FIFO Writeback
    reg [255:0] digest_shift;
    reg [4:0]   word_count;
    reg         fifo_wr_en;
    wire [15:0] fifo_wr_data = digest_shift[255:240]; // Write MSB 16 bits first

    //=========================================================================
    // FSM: Sequential (state register)
    //=========================================================================
    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            fsm_state    <= FSM_BIST;
            raw_buf      <= 512'd0;
            bit_count    <= 10'd0;
            digest_shift <= 256'd0;
            word_count   <= 5'd0;
            fifo_wr_en   <= 1'b0;
            sha_init_100 <= 1'b0;
            sha_next_100 <= 1'b0;
            sha_block    <= 512'd0;
        end else begin
            fsm_state <= fsm_next;
            
            // Default strobes
            fifo_wr_en <= 1'b0;

            case (fsm_state)
                FSM_BIST, FSM_WAIT, FSM_DEAD: begin
                    bit_count <= 10'd0;
                    word_count <= 5'd0;
                end
                
                FSM_ACCUM: begin
                    // If we just looped back from FSM_WRITE, word_count is 17. Reset it.
                    if (word_count == 5'd17) begin
                        bit_count <= 10'd0;
                        word_count <= 5'd0;
                    end else begin
                        bit_count <= bit_count + 1'b1;
                    end
                    
                    raw_buf <= {raw_buf[510:0], entropy_bit};
                end
                
                FSM_HASH1: begin
                    if (bit_count == 10'd512) begin
                        // Step 1: Assert INIT to reset H-state to IV
                        sha_block <= raw_buf;
                        sha_init_100  <= 1'b1;
                        sha_next_100  <= 1'b0;
                        bit_count <= 10'd513; 
                    end else if (bit_count == 10'd513) begin
                        // Wait 1 cycle for IV to latch
                        sha_init_100  <= 1'b0;
                        sha_next_100  <= 1'b0;
                        bit_count <= 10'd514;
                    end else if (bit_count == 10'd514) begin
                        // Step 2: Assert NEXT to start Block 1 with fresh IV
                        sha_init_100  <= 1'b0;
                        sha_next_100  <= 1'b1;
                        bit_count <= 10'd515; 
                    end else if (bit_count >= 10'd515 && bit_count <= 10'd518) begin
                        // Stretch next pulse to 4 cycles for safe CDC
                        sha_init_100  <= 1'b0;
                        sha_next_100  <= 1'b1;
                        bit_count <= bit_count + 1'b1; 
                    end else if (bit_count == 10'd519) begin
                        // Wait for sha_ready to drop to 0 (core started)
                        sha_init_100  <= 1'b0;
                        sha_next_100  <= 1'b0;
                        if (!sha_ready) bit_count <= 10'd520;
                    end else begin
                        // Stay at 520 and wait for sha_ready to go to 1
                        sha_init_100  <= 1'b0;
                        sha_next_100  <= 1'b0;
                    end
                end

                FSM_HASH2: begin
                    if (bit_count == 10'd520) begin
                        // Core finished Block 1. Load Padding block and start
                        sha_block <= PADDING_BLOCK;
                        sha_init_100  <= 1'b0;
                        sha_next_100  <= 1'b1;
                        bit_count <= 10'd521; 
                    end else if (bit_count >= 10'd521 && bit_count <= 10'd524) begin
                        // Stretch next pulse to 4 cycles for safe CDC
                        sha_init_100  <= 1'b0;
                        sha_next_100  <= 1'b1;
                        bit_count <= bit_count + 1'b1; 
                    end else if (bit_count == 10'd525) begin
                        // Wait for sha_ready to drop to 0 (core started)
                        sha_init_100  <= 1'b0;
                        sha_next_100  <= 1'b0;
                        if (!sha_ready) bit_count <= 10'd526;
                    end else begin
                        // Stay at 526 and wait for sha_ready to go to 1
                        sha_init_100  <= 1'b0;
                        sha_next_100  <= 1'b0;
                    end
                end

                FSM_WRITE: begin
                    if (word_count == 5'd0 && sha_ready) begin
                        // Core finished Block 2. Capture digest
                        digest_shift <= sha_digest;
                        word_count   <= 5'd1;
                        fifo_wr_en   <= 1'b1; // Start writing immediately next cycle
                    end else if (word_count >= 5'd1 && word_count <= 5'd15) begin
                        fifo_wr_en   <= 1'b1;
                        digest_shift <= {digest_shift[239:0], 16'd0}; // Shift left 16 bits
                        word_count   <= word_count + 1'b1;
                    end else if (word_count == 5'd16) begin
                        fifo_wr_en   <= 1'b0; // Stop writing
                        digest_shift <= {digest_shift[239:0], 16'd0};
                        word_count   <= word_count + 1'b1; // Go to 17
                    end
                end
            endcase
        end
    end

    // FSM: Combinational (next-state logic)
    always @(*) begin
        fsm_next = fsm_state;
        case (fsm_state)
            FSM_BIST: begin
                if (force_dead)       fsm_next = FSM_DEAD;
                else if (warmup_done) fsm_next = FSM_WAIT;
            end
            FSM_WAIT: begin
                if (force_dead)       fsm_next = FSM_DEAD;
                else if (enable_i && warmup_done)  fsm_next = FSM_ACCUM;
            end
            FSM_ACCUM: begin
                if (force_dead)       fsm_next = FSM_DEAD;
                else if (!enable_i)   fsm_next = FSM_WAIT;
                else if (bit_count == 10'd511) fsm_next = FSM_HASH1;
            end
            FSM_HASH1: begin
                if (force_dead)       fsm_next = FSM_DEAD;
                else if (bit_count == 10'd520 && sha_ready) fsm_next = FSM_HASH2;
            end
            FSM_HASH2: begin
                if (force_dead)       fsm_next = FSM_DEAD;
                else if (bit_count == 10'd526 && sha_ready) fsm_next = FSM_WRITE;
            end
            FSM_WRITE: begin
                if (force_dead)       fsm_next = FSM_DEAD;
                else if (word_count == 5'd17) fsm_next = FSM_ACCUM; // Loop back for next 512 bits
            end
            FSM_DEAD: begin
                fsm_next = FSM_DEAD; // sticky; only reset clears it
            end
            default: fsm_next = FSM_BIST;
        endcase
    end

    //=========================================================================
    // Stage enable: active in BIST and ACCUM
    //=========================================================================
    always @(*) begin
        if (fsm_state == FSM_BIST || fsm_state == FSM_ACCUM)
            stage_enable = active_stages_mask; // Use fault isolator mask
        else
            stage_enable = 8'h00;
    end

    //=========================================================================
    // Entropy FIFO Instance
    //=========================================================================
    wire fifo_full, fifo_empty;
    
    entropy_fifo #(
        .DEPTH(FIFO_DEPTH),
        .DWIDTH(16)
    ) u_entropy_fifo (
        .clk_i        (clk_i),
        .rst_n_i      (rst_n_i),
        .wr_en_i      (fifo_wr_en),
        .wr_data_i    (fifo_wr_data),
        .full_o       (fifo_full),
        .rd_en_i      (rd_en_i),
        .rd_data_o    (data_o),
        .empty_o      (fifo_empty),
        .fifo_count_o (fifo_count_o)
    );

    assign data_valid_o = !fifo_empty;
    
    //=========================================================================
    // Output assignments
    //=========================================================================
    // Map internal 3-bit state to legacy 2-bit state for CSR Status field
    // 0: BIST, 1: WAIT, 2: GEN (Accum/Hash/Write), 3: DEAD
    assign fsm_state_o     = (fsm_state == FSM_BIST) ? 2'd0 : 
                             (fsm_state == FSM_WAIT) ? 2'd1 : 
                             (fsm_state == FSM_DEAD) ? 2'd3 : 2'd2;
                             
    assign active_stages_o = active_stages_mask;

endmodule
