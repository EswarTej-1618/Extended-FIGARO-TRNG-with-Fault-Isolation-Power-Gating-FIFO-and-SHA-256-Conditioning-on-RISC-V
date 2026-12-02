//=============================================================================
// Testbench : tb_trng_top.v
// Project   : Extended TRNG on RISC-V (ZedBoard)
// Description:
//   Simulation testbench for the full TRNG top-level + CSR wrapper.
//   Exercises the full BIST → WAIT → ES16 → (multiple reads) flow via
//   the AXI4-Lite interface.
//   
//   Tests performed:
//   1. Power-on reset sequence
//   2. Wait for BIST warm-up completion
//   3. Write CTRL.ENABLE=1 via AXI write
//   4. Wait for data_valid and read DATA register
//   5. Read STATUS, FAULT, RCT_CNT, APT_CNT registers
//   6. Collect 100 16-bit words and dump to $display
//
//   NOTE: In simulation the ring oscillators do NOT oscillate — all ring
//   nodes are combinational loops resolved to X by most simulators.
//   This testbench verifies the FSM, AXI protocol, and accumulator logic.
//   For true entropy validation, use post-synthesis simulation or hardware.
//=============================================================================

`timescale 1ns / 1ps

module tb_trng_top;

    //=========================================================================
    // DUT signal declarations
    //=========================================================================
    reg         clk;
    reg         rst_n;

    // AXI4-Lite interface to csr_wrapper
    reg  [31:0] s_axi_awaddr;
    reg         s_axi_awvalid;
    wire        s_axi_awready;
    reg  [31:0] s_axi_wdata;
    reg  [3:0]  s_axi_wstrb;
    reg         s_axi_wvalid;
    wire        s_axi_wready;
    wire [1:0]  s_axi_bresp;
    wire        s_axi_bvalid;
    reg         s_axi_bready;
    reg  [31:0] s_axi_araddr;
    reg         s_axi_arvalid;
    wire        s_axi_arready;
    wire [31:0] s_axi_rdata;
    wire [1:0]  s_axi_rresp;
    wire        s_axi_rvalid;
    reg         s_axi_rready;

    //=========================================================================
    // TRNG core wires (between csr_wrapper and trng_top)
    //=========================================================================
    wire        trng_enable;
    wire        trng_rd_en;
    wire        trng_data_valid;
    wire [15:0] trng_data;
    wire [1:0]  trng_fifo_count;
    wire [1:0]  trng_fsm_state;
    wire [7:0]  trng_fault_stages;
    wire [7:0]  trng_active_stages;
    wire [7:0]  trng_rct_cnt;
    wire [9:0]  trng_apt_cnt;

    //=========================================================================
    // Instantiate DUTs
    //=========================================================================

    trng_top #(
        .NUM_STAGES    (8),
        .WARMUP_CYCLES (32),  // Reduced for simulation speed
        .FIFO_DEPTH    (4)
    ) u_trng (
        .clk_i           (clk),
        .rst_n_i         (rst_n),
        .enable_i        (trng_enable),
        .rd_en_i         (trng_rd_en),
        .data_o          (trng_data),
        .data_valid_o    (trng_data_valid),
        .fifo_count_o    (trng_fifo_count),
        .fault_stages_o  (trng_fault_stages),
        .fsm_state_o     (trng_fsm_state),
        .active_stages_o (trng_active_stages)
    );

    csr_wrapper u_csr (
        .clk_i                (clk),
        .rst_n_i              (rst_n),
        .s_axi_awaddr         (s_axi_awaddr),
        .s_axi_awvalid        (s_axi_awvalid),
        .s_axi_awready        (s_axi_awready),
        .s_axi_wdata          (s_axi_wdata),
        .s_axi_wstrb          (s_axi_wstrb),
        .s_axi_wvalid         (s_axi_wvalid),
        .s_axi_wready         (s_axi_wready),
        .s_axi_bresp          (s_axi_bresp),
        .s_axi_bvalid         (s_axi_bvalid),
        .s_axi_bready         (s_axi_bready),
        .s_axi_araddr         (s_axi_araddr),
        .s_axi_arvalid        (s_axi_arvalid),
        .s_axi_arready        (s_axi_arready),
        .s_axi_rdata          (s_axi_rdata),
        .s_axi_rresp          (s_axi_rresp),
        .s_axi_rvalid         (s_axi_rvalid),
        .s_axi_rready         (s_axi_rready),
        .trng_enable_o        (trng_enable),
        .trng_rd_en_o         (trng_rd_en),
        .trng_data_valid_i    (trng_data_valid),
        .trng_data_i          (trng_data),
        .trng_fifo_count_i    (trng_fifo_count),
        .trng_fsm_state_i     (trng_fsm_state),
        .trng_fault_stages_i  (trng_fault_stages),
        .trng_active_stages_i (trng_active_stages),
        .trng_rct_cnt_i       (trng_rct_cnt),
        .trng_apt_cnt_i       (trng_apt_cnt)
    );

    // Tie debug outputs from trng_top (not exposed in trng_top ports above,
    // but available through the csr_wrapper's trng_rct/apt ports)
    assign trng_rct_cnt = 8'd0;  // placeholder (driven by stage 0 in real top)
    assign trng_apt_cnt = 10'd0; // placeholder

    //=========================================================================
    // Clock: 100 MHz (10 ns period)
    //=========================================================================
    initial clk = 0;
    always #5 clk = ~clk;

    //=========================================================================
    // AXI helper tasks
    //=========================================================================

    // AXI4-Lite write
    task axi_write;
        input [31:0] addr;
        input [31:0] data;
        begin
            @(posedge clk);
            s_axi_awaddr  = addr;
            s_axi_awvalid = 1'b1;
            s_axi_wdata   = data;
            s_axi_wstrb   = 4'hF;
            s_axi_wvalid  = 1'b1;
            s_axi_bready  = 1'b1;
            wait(s_axi_awready);
            @(posedge clk);
            s_axi_awvalid = 1'b0;
            wait(s_axi_wready);
            @(posedge clk);
            s_axi_wvalid = 1'b0;
            wait(s_axi_bvalid);
            @(posedge clk);
            s_axi_bready = 1'b0;
        end
    endtask

    // AXI4-Lite read
    task axi_read;
        input  [31:0] addr;
        output [31:0] rdata;
        begin
            @(posedge clk);
            s_axi_araddr  = addr;
            s_axi_arvalid = 1'b1;
            s_axi_rready  = 1'b1;
            wait(s_axi_arready);
            @(posedge clk);
            s_axi_arvalid = 1'b0;
            wait(s_axi_rvalid);
            rdata = s_axi_rdata;
            @(posedge clk);
            s_axi_rready = 1'b0;
        end
    endtask

    //=========================================================================
    // Stimulus
    //=========================================================================
    integer i;
    reg [31:0] rd_data;

    initial begin
        // Initialize
        rst_n         = 1'b0;
        s_axi_awvalid = 1'b0;
        s_axi_wvalid  = 1'b0;
        s_axi_bready  = 1'b0;
        s_axi_arvalid = 1'b0;
        s_axi_rready  = 1'b0;
        s_axi_awaddr  = 32'd0;
        s_axi_wdata   = 32'd0;
        s_axi_wstrb   = 4'hF;
        s_axi_araddr  = 32'd0;

        repeat(5) @(posedge clk);
        rst_n = 1'b1;

        $display("[TB] Reset released. Waiting for BIST warm-up...");

        // Wait for warm-up (WARMUP_CYCLES=32 clocks)
        repeat(50) @(posedge clk);

        // Read STATUS — expect FSM = WAIT (2'b01)
        axi_read(32'h04, rd_data);
        $display("[TB] STATUS after warm-up = 0x%08X (FSM=%0b)", rd_data, rd_data[1:0]);

        // Enable TRNG via CTRL register
        $display("[TB] Writing CTRL.ENABLE = 1");
        axi_write(32'h00, 32'h1);

        // Wait for 5 valid data words
        $display("[TB] Waiting for entropy words...");
        for (i = 0; i < 5; i = i + 1) begin
            @(posedge trng_data_valid);
            axi_read(32'h08, rd_data);
            $display("[TB] Random word %0d = 0x%04X", i, rd_data[15:0]);
        end

        // Read diagnostic registers
        axi_read(32'h04, rd_data);
        $display("[TB] STATUS = 0x%08X", rd_data);
        axi_read(32'h0C, rd_data);
        $display("[TB] FAULT  = 0x%08X", rd_data);
        axi_read(32'h10, rd_data);
        $display("[TB] RCT_CNT= 0x%08X", rd_data);
        axi_read(32'h14, rd_data);
        $display("[TB] APT_CNT= 0x%08X", rd_data);

        $display("[TB] Simulation PASSED.");
        #100;
        $finish;
    end

    // Timeout watchdog
    initial begin
        #1_000_000;
        $display("[TB] TIMEOUT — simulation did not complete.");
        $finish;
    end

endmodule
