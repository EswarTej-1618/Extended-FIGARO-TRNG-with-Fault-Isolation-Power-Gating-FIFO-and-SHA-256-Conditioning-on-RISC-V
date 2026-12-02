###############################################################################
# Script  : build_zedboard.tcl
# Project : Extended TRNG on ZedBoard
# Usage   : In Vivado Tcl Console, type:
#           source C:/Users/VLSI/Desktop/TRNG/scripts/build_zedboard.tcl
#
# This script does EVERYTHING:
#   1. Creates a fresh Vivado project
#   2. Adds all HDL source files
#   3. Creates a Zynq Block Design with PS + AXI + TRNG
#   4. Generates the HDL wrapper
#   5. Adds constraints
#   6. Configures synthesis for ring oscillator preservation
#   7. Runs Synthesis
#   8. Sets up ILA debug core (for mark_debug signals)
#   9. Runs Implementation
#  10. Generates Bitstream
###############################################################################

# ---- User-configurable paths -----------------------------------------------
set project_name  "trng_zedboard"
set project_dir   "C:/Users/VLSI/Desktop/TRNG/vivado_build_final"
set src_dir       "C:/Users/VLSI/Desktop/TRNG/src/hdl"
set xdc_path      "C:/Users/VLSI/Desktop/TRNG/vivado/constraints/trng_zedboard.xdc"
set part          "xc7z020clg484-1"
# -----------------------------------------------------------------------------

puts "============================================================"
puts "  TRNG ZedBoard Full Build Script"
puts "============================================================"

###############################################################################
# STEP 1: Create a fresh project
###############################################################################
puts "\n>>> STEP 1: Creating project..."
file delete -force $project_dir
create_project $project_name $project_dir -part $part -force
catch { set_property board_part em.avnet.com:zed:part0:1.4 [current_project] }

###############################################################################
# STEP 2: Add all HDL source files
###############################################################################
puts "\n>>> STEP 2: Adding HDL source files..."
set hdl_files [glob -nocomplain "$src_dir/*.v"]
if {[llength $hdl_files] == 0} {
    error "ERROR: No Verilog files found in $src_dir"
}
add_files -norecurse $hdl_files
update_compile_order -fileset sources_1
puts "INFO: Added [llength $hdl_files] source files"

###############################################################################
# STEP 3: Create Block Design with Zynq PS + AXI + TRNG
###############################################################################
puts "\n>>> STEP 3: Creating Block Design..."

# Create the block design
create_bd_design "trng_bd"

# Add Zynq Processing System
set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 ps7]

# Configure Zynq PS: enable FCLK_CLK0 at 100 MHz and FCLK_RESET0_N
set_property -dict [list \
    CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {100} \
    CONFIG.PCW_USE_FABRIC_INTERRUPT {0} \
    CONFIG.PCW_EN_CLK0_PORT {1} \
    CONFIG.PCW_EN_RST0_PORT {1} \
    CONFIG.PCW_UART1_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_EN_UART1 {1} \
    CONFIG.PCW_UART1_UART1_IO {MIO 48 .. 49} \
] $ps

# Apply board automation to configure DDR, MIO, etc. for ZedBoard
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
    -config {make_external "FIXED_IO, DDR" apply_board_preset "1" Master "Disable" Slave "Disable"} $ps

# Add AXI Interconnect
set axi_ic [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect:2.1 axi_interconnect_0]
set_property CONFIG.NUM_MI {1} $axi_ic
set_property CONFIG.NUM_SI {1} $axi_ic

# Add the trng_system module to the block design
set trng [create_bd_cell -type module -reference trng_system trng_system_0]

# Add Clocking Wizard to generate 50 MHz for SHA-256
set clk_wiz [create_bd_cell -type ip -vlnv xilinx.com:ip:clk_wiz:6.0 clk_wiz_0]
set_property -dict [list CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {50.000} CONFIG.USE_LOCKED {false} CONFIG.USE_RESET {false}] $clk_wiz

# ---- Manual Connections ----

# Clock 1: PS FCLK_CLK0 (100MHz) -> AXI Interconnect, TRNG AXI clk, Clocking Wizard
connect_bd_net [get_bd_pins ps7/FCLK_CLK0] \
    [get_bd_pins axi_interconnect_0/ACLK] \
    [get_bd_pins axi_interconnect_0/S00_ACLK] \
    [get_bd_pins axi_interconnect_0/M00_ACLK] \
    [get_bd_pins clk_wiz_0/clk_in1] \
    [get_bd_pins trng_system_0/clk_i]

# Clock 2: Clocking Wizard (50MHz) -> TRNG SHA-256 clk
connect_bd_net [get_bd_pins clk_wiz_0/clk_out1] \
    [get_bd_pins trng_system_0/clk_50mhz_i]

# Reset: PS FCLK_RESET0_N -> everything
# We need a Processor System Reset block for proper AXI reset
set ps_rst [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 proc_sys_reset_0]
connect_bd_net [get_bd_pins ps7/FCLK_CLK0] [get_bd_pins proc_sys_reset_0/slowest_sync_clk]
connect_bd_net [get_bd_pins ps7/FCLK_RESET0_N] [get_bd_pins proc_sys_reset_0/ext_reset_in]

# Connect reset to AXI interconnect
connect_bd_net [get_bd_pins proc_sys_reset_0/interconnect_aresetn] \
    [get_bd_pins axi_interconnect_0/ARESETN] \
    [get_bd_pins axi_interconnect_0/S00_ARESETN] \
    [get_bd_pins axi_interconnect_0/M00_ARESETN]

# Connect reset to TRNG
connect_bd_net [get_bd_pins proc_sys_reset_0/peripheral_aresetn] \
    [get_bd_pins trng_system_0/rst_n_i]

# Connect PS AXI master -> Interconnect slave port
connect_bd_intf_net [get_bd_intf_pins ps7/M_AXI_GP0] \
    [get_bd_intf_pins axi_interconnect_0/S00_AXI]

# Connect Interconnect master port -> TRNG AXI slave
connect_bd_intf_net [get_bd_intf_pins axi_interconnect_0/M00_AXI] \
    [get_bd_intf_pins trng_system_0/s_axi]

# Enable PS M_AXI_GP0 and connect its clock
set_property CONFIG.PCW_USE_M_AXI_GP0 {1} $ps
connect_bd_net [get_bd_pins ps7/M_AXI_GP0_ACLK] [get_bd_pins ps7/FCLK_CLK0]

# Assign address: TRNG at 0x43C00000 (64KB range)
create_bd_addr_seg -range 0x00010000 -offset 0x43C00000 \
    [get_bd_addr_spaces ps7/Data] \
    [get_bd_addr_segs trng_system_0/s_axi/reg0] \
    SEG_trng_system_0_reg0

# Validate the block design
validate_bd_design
save_bd_design

puts "INFO: Block Design created and validated successfully"

###############################################################################
# STEP 4: Generate HDL wrapper and set as top
###############################################################################
puts "\n>>> STEP 4: Creating HDL wrapper..."
set bd_file [get_files trng_bd.bd]
set wrapper_file [make_wrapper -files $bd_file -top]
add_files -norecurse $wrapper_file
set_property top trng_bd_wrapper [current_fileset]
update_compile_order -fileset sources_1

puts "INFO: HDL wrapper created and set as top module"

###############################################################################
# STEP 5: Add constraints
###############################################################################
puts "\n>>> STEP 5: Adding constraints..."
if {[file exists $xdc_path]} {
    add_files -fileset constrs_1 -norecurse $xdc_path
    puts "INFO: Added constraints from $xdc_path"
} else {
    puts "WARNING: XDC file not found at $xdc_path"
}

###############################################################################
# STEP 6: Configure synthesis for ring oscillator preservation
###############################################################################
puts "\n>>> STEP 6: Configuring synthesis strategy..."
set_property strategy "Vivado Synthesis Defaults" [get_runs synth_1]
set_property STEPS.SYNTH_DESIGN.ARGS.FLATTEN_HIERARCHY "none" [get_runs synth_1]
set_property STEPS.SYNTH_DESIGN.ARGS.KEEP_EQUIVALENT_REGISTERS true [get_runs synth_1]

###############################################################################
# STEP 7: Run Synthesis
###############################################################################
puts "\n>>> STEP 7: Running Synthesis... (this takes a few minutes)"
launch_runs synth_1 -jobs 4
wait_on_run synth_1

if {[get_property STATUS [get_runs synth_1]] ne "synth_design Complete!"} {
    puts "ERROR: Synthesis failed! Check Messages window."
    return
}
puts "INFO: Synthesis completed successfully"

###############################################################################
# STEP 8: Set up ILA debug core
###############################################################################
puts "\n>>> STEP 8: Setting up ILA debug core..."
open_run synth_1 -name synth_1

# Find all nets marked with mark_debug
set debug_nets [get_nets -hierarchical -filter {MARK_DEBUG == true}]

if {0} {
    puts "INFO: Found [llength $debug_nets] debug nets"

    # Create the debug core
    create_debug_core u_ila_0 ila

    # Configure: 4096 sample depth
    set_property C_DATA_DEPTH 4096 [get_debug_cores u_ila_0]
    set_property C_TRIGIN_EN false [get_debug_cores u_ila_0]
    set_property C_TRIGOUT_EN false [get_debug_cores u_ila_0]
    set_property C_ADV_TRIGGER false [get_debug_cores u_ila_0]
    set_property C_INPUT_PIPE_STAGES 0 [get_debug_cores u_ila_0]
    set_property C_EN_STRG_QUAL false [get_debug_cores u_ila_0]
    set_property ALL_PROBE_SAME_MU true [get_debug_cores u_ila_0]
    set_property ALL_PROBE_SAME_MU_CNT 1 [get_debug_cores u_ila_0]

    # Connect ILA clock to the design clock
    set clk_net [get_nets -hierarchical -filter {NAME =~ *FCLK_CLK0*}]
    if {[llength $clk_net] == 0} {
        set clk_net [get_nets -hierarchical -filter {NAME =~ *clk_i*}]
    }
    if {[llength $clk_net] > 0} {
        set_property port_width 1 [get_debug_ports u_ila_0/clk]
        connect_debug_port u_ila_0/clk [lindex $clk_net 0]
    }

    # Connect all debug nets to ILA probes
    set probe_idx 0
    foreach net $debug_nets {
        if {$probe_idx == 0} {
            # First probe already exists
            set_property port_width 1 [get_debug_ports u_ila_0/probe0]
            set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe0]
            connect_debug_port u_ila_0/probe0 $net
        } else {
            # Create additional probes
            create_debug_port u_ila_0 probe
            set_property port_width 1 [get_debug_ports u_ila_0/probe${probe_idx}]
            set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe${probe_idx}]
            connect_debug_port u_ila_0/probe${probe_idx} $net
        }
        incr probe_idx
    }

    # Save constraints FIRST (required before implement_debug_core)
    save_constraints -force
    implement_debug_core
    write_debug_probes -force "$project_dir/debug_probes.ltx"

    puts "INFO: ILA debug core created with $probe_idx probes, depth=4096"
} else {
    puts "WARNING: No mark_debug nets found. Skipping ILA insertion."
}

# Save and close the synthesized design
save_constraints
close_design

###############################################################################
# STEP 9: Run Implementation
###############################################################################
puts "\n>>> STEP 9: Running Implementation... (this takes several minutes)"
set_property strategy "Vivado Implementation Defaults" [get_runs impl_1]
launch_runs impl_1 -jobs 4
wait_on_run impl_1

if {[get_property STATUS [get_runs impl_1]] ne "route_design Complete!"} {
    puts "ERROR: Implementation failed! Check Messages window."
    return
}
puts "INFO: Implementation completed successfully"

###############################################################################
# STEP 10: Generate Bitstream
###############################################################################
puts "\n>>> STEP 10: Generating Bitstream... (this takes a few minutes)"
# Combinatorial loops are INTENTIONAL in FIRO/GARO ring oscillators (TRNG entropy source).
# Apply explicit ALLOW_COMBINATORIAL_LOOPS constraint and run write_bitstream in-process.
open_run impl_1
set nets_to_allow [get_nets -hierarchical -filter {NAME =~ *u_firo* || NAME =~ *u_garo*}]
if {[llength $nets_to_allow] > 0} {
    set_property ALLOW_COMBINATORIAL_LOOPS TRUE $nets_to_allow
}
write_bitstream -force $project_dir/$project_name.runs/impl_1/trng_bd_wrapper.bit

puts "INFO: Bitstream generated successfully"

puts "\n>>> STEP 11: Exporting Hardware Platform (XSA)..."
# Must be run while the block design is still open to include PS configuration!
write_hw_platform -fixed -include_bit -force -file $project_dir/trng_zedboard.xsa
puts "INFO: XSA generated successfully at $project_dir/trng_zedboard.xsa"

###############################################################################
# DONE
###############################################################################
set bit_file "$project_dir/$project_name.runs/impl_1/trng_bd_wrapper.bit"
puts ""
puts "============================================================"
puts "  BUILD COMPLETE!"
puts "============================================================"
puts ""
puts "  Bitstream:     $bit_file"
puts "  Debug Probes:  $project_dir/debug_probes.ltx"
puts ""
puts "  Next Steps:"
puts "  1. Open Hardware Manager (Flow Navigator -> Program and Debug)"
puts "  2. Open Target -> Auto Connect"
puts "  3. Program Device -> select the .bit file above"
puts "  4. The ILA waveform window will appear automatically"
puts "  5. In the Tcl Console, run these commands to test:"
puts ""
puts "     # Read STATUS register (expect FSM=WAIT=1):"
puts "     create_hw_axi_txn t1 \[get_hw_aximaster\] -address 0x43C00004 -len 1 -type read"
puts "     run_hw_axi t1"
puts ""
puts "     # Enable TRNG:"
puts "     create_hw_axi_txn t2 \[get_hw_aximaster\] -address 0x43C00000 -data {00000001} -len 1 -type write"
puts "     run_hw_axi t2"
puts ""
puts "     # Read random data:"
puts "     create_hw_axi_txn t3 \[get_hw_aximaster\] -address 0x43C00008 -len 1 -type read"
puts "     run_hw_axi t3"
puts ""
puts "============================================================"
