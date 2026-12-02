###############################################################################
# Script  : create_project.tcl
# Project : Extended TRNG on RISC-V (ZedBoard)
# Author  : (Your Name)
# Date    : 2026
# Usage   : vivado -mode batch -source scripts/create_project.tcl
#
# Description:
#   Creates a new Vivado project for the ZedBoard (xc7z020clg484-1),
#   adds all Verilog source files, sets the top-level module, configures
#   synthesis strategies for ring oscillator preservation, and creates a
#   simulation run for the top-level testbench.
#
#   After running this script, open the generated .xpr in Vivado GUI to:
#   1. Run behavioral simulation (tb_trng_top)
#   2. Run synthesis and check the schematic for ring oscillator LUTs
#   3. Run implementation and generate bitstream
###############################################################################

# ---- User-configurable paths ------------------------------------------------
set project_name  "trng_zedboard"
set project_dir   "[file normalize [file dirname [info script]]/../vivado]"
set src_dir       "[file normalize [file dirname [info script]]/../src/hdl]"
set tb_dir        "[file normalize [file dirname [info script]]/../tb]"
set part          "xc7z020clg484-1"
set board_part    "em.avnet.com:zed:part0:1.4"
# -----------------------------------------------------------------------------

puts "INFO: Creating Vivado project '$project_name' in '$project_dir'"

# Create project
create_project $project_name $project_dir -part $part -force

# Set board part (ZedBoard)
catch { set_property board_part $board_part [current_project] }

# ---- Add all HDL source files -----------------------------------------------
set hdl_files [glob -nocomplain "$src_dir/*.v"]
if {[llength $hdl_files] == 0} {
    error "ERROR: No Verilog files found in $src_dir"
}
add_files -norecurse $hdl_files
puts "INFO: Added HDL files: $hdl_files"

# ---- Add testbench files ----------------------------------------------------
set tb_files [glob -nocomplain "$tb_dir/*.v"]
if {[llength $tb_files] > 0} {
    add_files -fileset sim_1 -norecurse $tb_files
    puts "INFO: Added testbench files: $tb_files"
}

# ---- Set top-level modules --------------------------------------------------
set_property top trng_top        [get_filesets sources_1]
set_property top tb_trng_top     [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]

# ---- Synthesis strategy: preserve ring oscillators --------------------------
# Use "Flow_RuntimeOptimized" for faster runs, or "Vivado Synthesis Defaults"
# The key is the -flatten_hierarchy setting.
set_property strategy "Vivado Synthesis Defaults" [get_runs synth_1]
set_property STEPS.SYNTH_DESIGN.ARGS.FLATTEN_HIERARCHY "none" [get_runs synth_1]
# Prevent Vivado from removing logic it considers redundant
set_property STEPS.SYNTH_DESIGN.ARGS.KEEP_EQUIVALENT_REGISTERS true [get_runs synth_1]

puts "INFO: Synthesis strategy configured for ring oscillator preservation."

# ---- Implementation strategy ------------------------------------------------
set_property strategy "Vivado Implementation Defaults" [get_runs impl_1]
set_property STEPS.WRITE_BITSTREAM.ARGS.BIN_FILE true [get_runs impl_1]

# ---- XDC Constraints --------------------------------------------------------
set xdc_path "$project_dir/constraints/trng_zedboard.xdc"
if { [file exists $xdc_path] } {
    puts "INFO: Found existing XDC constraints at $xdc_path"
    add_files -fileset constrs_1 -norecurse $xdc_path
} else {
    puts "WARNING: XDC file not found at $xdc_path. Please provide constraints."
}

# ---- Launch simulation -------------------------------------------------------
puts "INFO: Project created. To run simulation in batch mode, uncomment below."
# launch_simulation -simset sim_1 -mode behavioral
# run all
# close_sim

puts ""
puts "###########################################################################"
puts "  Vivado project '$project_name' created successfully."
puts "  Location: $project_dir/$project_name.xpr"
puts ""
puts "  Next steps:"
puts "  1. Open the .xpr in Vivado GUI"
puts "  2. Run Simulation → tb_trng_top"
puts "  3. Run Synthesis and inspect schematic"
puts "  4. Add AXI4-Lite IP and Zynq PS in Block Design for ZedBoard"
puts "###########################################################################"
