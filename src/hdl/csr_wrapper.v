//=============================================================================
// Module  : csr_wrapper.v
// Project : Extended TRNG on RISC-V (ZedBoard)
// Author  : (Your Name)
// Date    : 2026
// Description:
//   AXI4-Lite slave wrapper providing a memory-mapped CSR interface to the
//   TRNG core.  The RISC-V PicoRV32 processor accesses these registers using
//   memory-mapped load/store instructions via the AXI interconnect.
//
//   Register Map (word-aligned, 32-bit):
//   ┌──────────────┬────────┬──────────────────────────────────────────────┐
//   │ Register     │ Offset │ Description                                  │
//   ├──────────────┼────────┼──────────────────────────────────────────────┤
//   │ CTRL         │ 0x00   │ [0] ENABLE — set 1 to start ES16 sampling    │
//   │ STATUS       │ 0x04   │ [29:24] FIFO count, [27] data valid, [9:2] active, [1:0] state │
//   │ DATA         │ 0x08   │ [15:0] latest 16-bit random word (RO)        │
//   │ FAULT        │ 0x0C   │ [7:0] per-stage health fail bitmask (RO)     │
//   │ RCT_CNT      │ 0x10   │ [7:0] RCT counter of stage 0 (RO, debug)    │
//   │ APT_CNT      │ 0x14   │ [9:0] APT count of stage 0 (RO, debug)      │
//   └──────────────┴────────┴──────────────────────────────────────────────┘
//
//   AXI4-Lite Compliance:
//   - All transactions are single-beat (no bursts).
//   - Write response is always OKAY (2'b00).
//   - Read response is always OKAY (2'b00).
//   - Latency: 1 clock cycle (registered outputs).
//
//   DATA register is updated every time data_valid_i pulses from trng_top.
//
// Parameters:
//   BASE_ADDR  - Not used in RTL (set in Vivado address editor)
//   AXI_DW    - AXI data width (must be 32)
//   AXI_AW    - AXI address width (must be 32)
//=============================================================================

`timescale 1ns / 1ps

module csr_wrapper #(
    parameter AXI_DW = 32,
    parameter AXI_AW = 32
)(
    //--- AXI4-Lite Global ---
    input  wire                clk_i,
    input  wire                rst_n_i,

    //--- AXI4-Lite Write Address Channel ---
    input  wire [AXI_AW-1:0]  s_axi_awaddr,
    input  wire                s_axi_awvalid,
    output reg                 s_axi_awready,

    //--- AXI4-Lite Write Data Channel ---
    input  wire [AXI_DW-1:0]  s_axi_wdata,
    input  wire [AXI_DW/8-1:0] s_axi_wstrb,
    input  wire                s_axi_wvalid,
    output reg                 s_axi_wready,

    //--- AXI4-Lite Write Response Channel ---
    output reg  [1:0]          s_axi_bresp,
    output reg                 s_axi_bvalid,
    input  wire                s_axi_bready,

    //--- AXI4-Lite Read Address Channel ---
    input  wire [AXI_AW-1:0]  s_axi_araddr,
    input  wire                s_axi_arvalid,
    output reg                 s_axi_arready,

    //--- AXI4-Lite Read Data Channel ---
    output reg  [AXI_DW-1:0]  s_axi_rdata,
    output reg  [1:0]          s_axi_rresp,
    output reg                 s_axi_rvalid,
    input  wire                s_axi_rready,

    //--- TRNG Core Interface ---
    output wire         trng_enable_o,
    
    // Read interface for FIFO
    output reg         trng_rd_en_o,
    input  wire        trng_data_valid_i,
    input  wire [15:0] trng_data_i,
    input  wire [5:0]  trng_fifo_count_i,
    
    // Status/Debug
    input  wire [1:0]  trng_fsm_state_i,
    input  wire [7:0]  trng_fault_stages_i,
    input  wire [7:0]  trng_active_stages_i,
    input  wire [7:0]  trng_rct_cnt_i,
    input  wire [9:0]  trng_apt_cnt_i
);

    //=========================================================================
    // CSR Register Addresses (byte offset)
    //=========================================================================
    localparam ADDR_CTRL    = 8'h00;
    localparam ADDR_STATUS  = 8'h04;
    localparam ADDR_DATA    = 8'h08;
    localparam ADDR_FAULT   = 8'h0C;
    localparam ADDR_RCT_CNT = 8'h10;
    localparam ADDR_APT_CNT = 8'h14;

    //=========================================================================
    // Internal shadow registers
    //=========================================================================
    reg         ctrl_enable;     // CTRL[0]
    // ILA probe: latched random data word
    (* mark_debug = "true", keep = "true" *) reg  [15:0] data_shadow;     // Latched 16-bit random word

    // Latch random data when TRNG produces a new word
    always @(posedge clk_i) begin
        if (!rst_n_i)
            data_shadow <= 16'd0;
        else if (trng_data_valid_i)
            data_shadow <= trng_data_i;
    end

    //=========================================================================
    // AXI4-Lite Write FSM
    //=========================================================================
    // ILA probe: AXI write channel handshake signals
    (* mark_debug = "true", keep = "true" *) reg [AXI_AW-1:0] wr_addr_lat;
    reg               wr_addr_done, wr_data_done;

    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            s_axi_awready  <= 1'b0;
            s_axi_wready   <= 1'b0;
            s_axi_bvalid   <= 1'b0;
            s_axi_bresp    <= 2'b00;
            ctrl_enable    <= 1'b0;
            wr_addr_done   <= 1'b0;
            wr_data_done   <= 1'b0;
            wr_addr_lat    <= {AXI_AW{1'b0}};
        end else begin
            // Accept write address
            if (s_axi_awvalid && !s_axi_awready && !wr_addr_done) begin
                s_axi_awready <= 1'b1;
                wr_addr_lat   <= s_axi_awaddr;
                wr_addr_done  <= 1'b1;
            end else begin
                s_axi_awready <= 1'b0;
            end

            // Accept write data
            if (s_axi_wvalid && !s_axi_wready && !wr_data_done) begin
                s_axi_wready <= 1'b1;
                wr_data_done <= 1'b1;
            end else begin
                s_axi_wready <= 1'b0;
            end

            // Perform write when both address and data are captured
            if (wr_addr_done && wr_data_done) begin
                case (wr_addr_lat[7:0])
                    ADDR_CTRL: ctrl_enable <= s_axi_wdata[0];
                    default: ; // other regs are read-only
                endcase
                wr_addr_done <= 1'b0;
                wr_data_done <= 1'b0;
                s_axi_bvalid <= 1'b1;
                s_axi_bresp  <= 2'b00;
            end else if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
        end
    end

    //=========================================================================
    // AXI4-Lite Read FSM
    //=========================================================================
    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            s_axi_arready <= 1'b0;
            s_axi_rvalid  <= 1'b0;
            s_axi_rdata   <= {AXI_DW{1'b0}};
            s_axi_rresp   <= 2'b00;
            trng_rd_en_o  <= 1'b0;
        end else begin
            trng_rd_en_o <= 1'b0; // default (1-cycle pulse)
            if (s_axi_arvalid && !s_axi_arready) begin
                s_axi_arready <= 1'b1;
                s_axi_rvalid  <= 1'b1;
                s_axi_rresp   <= 2'b00;
                case (s_axi_araddr[7:0])
                    ADDR_CTRL:    s_axi_rdata <= {31'd0, ctrl_enable};
                    // STATUS: [29:24]=fifo_count[5:0], [27]=data_valid, [11:4]=active_stages, [1:0]=fsm_state
                    // Note: bit 27 is also within the fifo_count area, but we'll pack fifo count in [29:24] and keep data_valid separate for backwards compatibility with older firmware if needed, or we just pack them.
                    // Let's pack fifo_count in [29:24] and keep data_valid at [27] which overlaps. Wait, if fifo_count is 32 (100000), bit 29 is 1. Bit 27 is bit 3 of fifo_count. This would corrupt data_valid!
                    // Let's keep data_valid at [27] and map fifo_count to [25:20].
                    // Actually, let's use the layout from riscv_csr_reg.v to keep things clean.
                    // Wait, the firmware trng_csr.h expects:
                    // #define TRNG_GET_FIFO_COUNT(status)    ((uint8_t)(((status) >> 24) & 0x07))
                    // Let's change STATUS to: [27]=data_valid, [26:21]=fifo_count[5:0], [11:4]=active_stages, [1:0]=fsm_state
                    ADDR_STATUS:  s_axi_rdata <= {4'd0, trng_data_valid_i, trng_fifo_count_i[5:0], 9'd0, trng_active_stages_i, 2'd0, trng_fsm_state_i};
                    ADDR_DATA:    begin
                                      s_axi_rdata <= {16'd0, data_shadow};
                                      // If we're reading DATA and the FIFO isn't empty, pop it
                                      if (trng_data_valid_i)
                                          trng_rd_en_o <= 1'b1;
                                  end
                    ADDR_FAULT:   s_axi_rdata <= {24'd0, trng_fault_stages_i};
                    ADDR_RCT_CNT: s_axi_rdata <= {24'd0, trng_rct_cnt_i};
                    ADDR_APT_CNT: s_axi_rdata <= {22'd0, trng_apt_cnt_i};
                    default:      s_axi_rdata <= 32'hDEAD_BEEF;
                endcase
            end else begin
                s_axi_arready <= 1'b0;
                if (s_axi_rvalid && s_axi_rready)
                    s_axi_rvalid <= 1'b0;
            end
        end
    end

    //=========================================================================
    // Drive TRNG enable from CSR
    //=========================================================================
    // ILA probe: TRNG enable output driven by CTRL register
    (* mark_debug = "true", keep = "true" *) reg trng_enable_reg;
    always @(posedge clk_i) begin
        if (!rst_n_i)
            trng_enable_reg <= 1'b0;
        else
            trng_enable_reg <= ctrl_enable;
    end
    assign trng_enable_o = trng_enable_reg;

endmodule
