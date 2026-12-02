###############################################################################
# Script  : build_riscv.tcl
# Project : TRNG RISC-V Integration
# Description:
#   Adds PicoRV32 as a co-processor on the AXI bus.
#   ARM Zynq PS and PicoRV32 can BOTH access the TRNG system.
###############################################################################

set project_name  "trng_riscv"
set project_dir   "C:/Users/VLSI/Desktop/TRNG/vivado_build_riscv"
set src_dir       "C:/Users/VLSI/Desktop/TRNG/src/hdl"
set xdc_path      "C:/Users/VLSI/Desktop/TRNG/vivado/constraints/trng_zedboard.xdc"
set part          "xc7z020clg484-1"

puts "============================================================"
puts "  TRNG RISC-V Integration Build Script"
puts "============================================================"

file delete -force $project_dir
create_project $project_name $project_dir -part $part -force
catch { set_property board_part em.avnet.com:zed:part0:1.4 [current_project] }

set hdl_files [glob -nocomplain "$src_dir/*.v"]
add_files -norecurse $hdl_files
update_compile_order -fileset sources_1

create_bd_design "trng_bd"

set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 ps7]

set_property -dict [list \
    CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {100} \
    CONFIG.PCW_EN_CLK0_PORT {1} \
    CONFIG.PCW_EN_RST0_PORT {1} \
    CONFIG.PCW_UART1_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_EN_UART1 {1} \
    CONFIG.PCW_UART1_UART1_IO {MIO 48 .. 49} \
    CONFIG.PCW_USE_M_AXI_GP0 {1} \
    CONFIG.PCW_USE_S_AXI_GP0 {1} \
] $ps

apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
    -config {make_external "FIXED_IO, DDR" apply_board_preset "1" Master "Disable" Slave "Disable"} $ps

# Use SmartConnect instead of legacy AXI Interconnect to handle ID width mismatches automatically
set axi_ic [create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 smartconnect_0]
set_property CONFIG.NUM_MI {3} $axi_ic
set_property CONFIG.NUM_SI {2} $axi_ic

# Add PicoRV32 AXI
set picorv32 [create_bd_cell -type module -reference picorv32_axi picorv32_axi_0]
set_property -dict [list CONFIG.PROGADDR_RESET {0x40000000}] $picorv32

# Add TRNG
set trng [create_bd_cell -type module -reference trng_system trng_system_0]

# Add Clocking Wizard (50MHz) for TRNG
set clk_wiz [create_bd_cell -type ip -vlnv xilinx.com:ip:clk_wiz:6.0 clk_wiz_0]
set_property -dict [list CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {50.000} CONFIG.USE_LOCKED {false} CONFIG.USE_RESET {false}] $clk_wiz

# Add BRAM for PicoRV32 firmware
set bram_ctrl [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_bram_ctrl:4.1 axi_bram_ctrl_0]
set_property CONFIG.SINGLE_PORT_BRAM {1} $bram_ctrl
set bram [create_bd_cell -type ip -vlnv xilinx.com:ip:blk_mem_gen:8.4 blk_mem_gen_0]
connect_bd_intf_net [get_bd_intf_pins axi_bram_ctrl_0/BRAM_PORTA] [get_bd_intf_pins blk_mem_gen_0/BRAM_PORTA]

# Connect Masters
connect_bd_intf_net [get_bd_intf_pins ps7/M_AXI_GP0] [get_bd_intf_pins smartconnect_0/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins picorv32_axi_0/mem_axi] [get_bd_intf_pins smartconnect_0/S01_AXI]

# Connect Slaves
connect_bd_intf_net [get_bd_intf_pins smartconnect_0/M00_AXI] [get_bd_intf_pins trng_system_0/s_axi]
connect_bd_intf_net [get_bd_intf_pins smartconnect_0/M01_AXI] [get_bd_intf_pins ps7/S_AXI_GP0]
connect_bd_intf_net [get_bd_intf_pins smartconnect_0/M02_AXI] [get_bd_intf_pins axi_bram_ctrl_0/S_AXI]

# Clocks
connect_bd_net [get_bd_pins ps7/FCLK_CLK0] \
    [get_bd_pins smartconnect_0/aclk] \
    [get_bd_pins ps7/M_AXI_GP0_ACLK] \
    [get_bd_pins ps7/S_AXI_GP0_ACLK] \
    [get_bd_pins picorv32_axi_0/clk] \
    [get_bd_pins axi_bram_ctrl_0/s_axi_aclk] \
    [get_bd_pins clk_wiz_0/clk_in1] \
    [get_bd_pins trng_system_0/clk_i]

connect_bd_net [get_bd_pins clk_wiz_0/clk_out1] [get_bd_pins trng_system_0/clk_50mhz_i]

# Resets
set ps_rst [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 proc_sys_reset_0]
connect_bd_net [get_bd_pins ps7/FCLK_CLK0] [get_bd_pins proc_sys_reset_0/slowest_sync_clk]
connect_bd_net [get_bd_pins ps7/FCLK_RESET0_N] [get_bd_pins proc_sys_reset_0/ext_reset_in]

connect_bd_net [get_bd_pins proc_sys_reset_0/interconnect_aresetn] \
    [get_bd_pins smartconnect_0/aresetn]

connect_bd_net [get_bd_pins proc_sys_reset_0/peripheral_aresetn] \
    [get_bd_pins picorv32_axi_0/resetn] \
    [get_bd_pins axi_bram_ctrl_0/s_axi_aresetn] \
    [get_bd_pins trng_system_0/rst_n_i]

# Addressing
create_bd_addr_seg -range 0x00010000 -offset 0x43C00000 [get_bd_addr_spaces ps7/Data] [get_bd_addr_segs trng_system_0/s_axi/reg0] SEG_trng_system_0_reg0_ps
create_bd_addr_seg -range 0x00010000 -offset 0x43C00000 [get_bd_addr_spaces picorv32_axi_0/mem_axi] [get_bd_addr_segs trng_system_0/s_axi/reg0] SEG_trng_system_0_reg0_pico

create_bd_addr_seg -range 0x10000000 -offset 0xE0000000 [get_bd_addr_spaces picorv32_axi_0/mem_axi] [get_bd_addr_segs ps7/S_AXI_GP0/GP0_IOP] SEG_ps7_GP0_IOP

# Map BRAM to 0x40000000 for both PicoRV32 and PS (MUST be contiguous/same for AXI BRAM Controller)
create_bd_addr_seg -range 0x00010000 -offset 0x40000000 [get_bd_addr_spaces picorv32_axi_0/mem_axi] [get_bd_addr_segs axi_bram_ctrl_0/S_AXI/Mem0] SEG_bram_pico
create_bd_addr_seg -range 0x00010000 -offset 0x40000000 [get_bd_addr_spaces ps7/Data] [get_bd_addr_segs axi_bram_ctrl_0/S_AXI/Mem0] SEG_bram_ps

# Exclude loopback segments for PS to clear critical warnings
exclude_bd_addr_seg [get_bd_addr_segs ps7/S_AXI_GP0/GP0_M_AXI_GP0] -target_address_space [get_bd_addr_spaces ps7/Data]
exclude_bd_addr_seg [get_bd_addr_segs ps7/S_AXI_GP0/GP0_IOP] -target_address_space [get_bd_addr_spaces ps7/Data]
exclude_bd_addr_seg [get_bd_addr_segs ps7/S_AXI_GP0/GP0_DDR_LOWOCM] -target_address_space [get_bd_addr_spaces ps7/Data]

validate_bd_design
save_bd_design

puts "INFO: RISC-V Block Design complete."

set bd_file [get_files trng_bd.bd]
set wrapper_file [make_wrapper -files $bd_file -top]
add_files -norecurse $wrapper_file
set_property top trng_bd_wrapper [current_fileset]

add_files -fileset constrs_1 -norecurse $xdc_path

set_property strategy "Vivado Synthesis Defaults" [get_runs synth_1]
set_property STEPS.SYNTH_DESIGN.ARGS.FLATTEN_HIERARCHY "none" [get_runs synth_1]
set_property STEPS.SYNTH_DESIGN.ARGS.KEEP_EQUIVALENT_REGISTERS true [get_runs synth_1]

puts "INFO: Generating VIO IP for Fault Injection..."
create_ip -name vio -vendor xilinx.com -library ip -version 3.0 -module_name vio_0
set_property -dict [list \
    CONFIG.C_NUM_PROBE_OUT {1} \
    CONFIG.C_PROBE_OUT0_WIDTH {8} \
    CONFIG.C_NUM_PROBE_IN {1} \
    CONFIG.C_PROBE_IN0_WIDTH {8} \
] [get_ips vio_0]
generate_target all [get_ips vio_0]
synth_ip [get_ips vio_0]

puts "INFO: Starting Synthesis..."
launch_runs synth_1 -jobs 4
wait_on_run synth_1

puts "INFO: Starting Implementation..."
set_property strategy "Vivado Implementation Defaults" [get_runs impl_1]
launch_runs impl_1 -jobs 4
wait_on_run impl_1

puts "INFO: Generating Bitstream..."
open_run impl_1
set nets_to_allow [get_nets -hierarchical -filter {NAME =~ *u_firo* || NAME =~ *u_garo*}]
if {[llength $nets_to_allow] > 0} {
    set_property ALLOW_COMBINATORIAL_LOOPS TRUE $nets_to_allow
}
write_bitstream -force $project_dir/$project_name.runs/impl_1/trng_bd_wrapper.bit

write_hw_platform -fixed -include_bit -force -file $project_dir/trng_riscv.xsa

puts "============================================================"
puts "  RISC-V BUILD COMPLETE!"
puts "============================================================"
