//=============================================================================
// Module  : trng_system.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Description:
//   System-level wrapper that instantiates both csr_wrapper (AXI4-Lite slave)
//   and trng_top (entropy generator core), connecting them internally.
//
//   Only the AXI4-Lite bus, clock, and reset are exposed to the outside.
//   This module is what gets added to the Zynq Block Design.
//
//   Zynq PS (Idle) <--> AXI Interconnect <--> trng_system (this module)
//                                              ^
//   PicoRV32 RISC-V ---------------------------+
//                                              |
//                                    +---------+---------+
//                                    |                   |
//                               csr_wrapper          trng_top
//                             (AXI4-Lite slave)    (entropy core)
//=============================================================================

`timescale 1ns / 1ps

module trng_system #(
    parameter AXI_DW = 32,
    parameter AXI_AW = 32
)(
    //--- AXI4-Lite Global ---
    input  wire                clk_i,
    input  wire                clk_50mhz_i,
    input  wire                rst_n_i,

    //--- AXI4-Lite Write Address Channel ---
    input  wire [AXI_AW-1:0]  s_axi_awaddr,
    input  wire                s_axi_awvalid,
    output wire                s_axi_awready,

    //--- AXI4-Lite Write Data Channel ---
    input  wire [AXI_DW-1:0]  s_axi_wdata,
    input  wire [AXI_DW/8-1:0] s_axi_wstrb,
    input  wire                s_axi_wvalid,
    output wire                s_axi_wready,

    //--- AXI4-Lite Write Response Channel ---
    output wire [1:0]          s_axi_bresp,
    output wire                s_axi_bvalid,
    input  wire                s_axi_bready,

    //--- AXI4-Lite Read Address Channel ---
    input  wire [AXI_AW-1:0]  s_axi_araddr,
    input  wire                s_axi_arvalid,
    output wire                s_axi_arready,

    //--- AXI4-Lite Read Data Channel ---
    output wire [AXI_DW-1:0]  s_axi_rdata,
    output wire [1:0]          s_axi_rresp,
    output wire                s_axi_rvalid,
    input  wire                s_axi_rready
);

    //=========================================================================
    // Internal wires between CSR wrapper and TRNG core
    //=========================================================================
    wire        trng_enable;
    wire        trng_rd_en;
    wire        trng_data_valid;
    wire [15:0] trng_data;
    wire [5:0]  trng_fifo_count;
    wire [1:0]  trng_fsm_state;
    wire [7:0]  trng_fault_stages;
    wire [7:0]  trng_active_stages;
    
    // VIO Fault Injection Signals
    wire [7:0]  vio_fault_inject;

    //=========================================================================
    // CSR Wrapper (AXI4-Lite slave)
    //=========================================================================
    csr_wrapper #(
        .AXI_DW (AXI_DW),
        .AXI_AW (AXI_AW)
    ) u_csr (
        .clk_i                (clk_i),
        .rst_n_i              (rst_n_i),
        // AXI4-Lite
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
        // TRNG interface
        .trng_enable_o        (trng_enable),
        .trng_rd_en_o         (trng_rd_en),
        .trng_data_valid_i    (trng_data_valid),
        .trng_data_i          (trng_data),
        .trng_fifo_count_i    (trng_fifo_count),
        .trng_fsm_state_i     (trng_fsm_state),
        .trng_fault_stages_i  (trng_fault_stages),
        .trng_active_stages_i (trng_active_stages),
        .trng_rct_cnt_i       (8'd0),   // Not exposed from trng_top
        .trng_apt_cnt_i       (10'd0)   // Not exposed from trng_top
    );

    //=========================================================================
    // VIO Fault Injection Core
    //=========================================================================
    vio_0 u_vio (
        .clk        (clk_i),
        .probe_in0  (trng_active_stages),
        .probe_out0 (vio_fault_inject)
    );

    //=========================================================================
    // TRNG Core
    //=========================================================================
    trng_top #(
        .NUM_STAGES    (8),
        .WARMUP_CYCLES (1024),
        .FIFO_DEPTH    (32)
    ) u_trng (
        .clk_i           (clk_i),
        .clk_50mhz_i     (clk_50mhz_i),
        .rst_n_i         (rst_n_i),
        .enable_i        (trng_enable),
        .rd_en_i         (trng_rd_en),
        .data_o          (trng_data),
        .data_valid_o    (trng_data_valid),
        .fifo_count_o    (trng_fifo_count),
        .fault_stages_o  (trng_fault_stages),
        .fsm_state_o     (trng_fsm_state),
        .active_stages_o (trng_active_stages),
        .vio_fault_inject_i (vio_fault_inject)
    );

endmodule
