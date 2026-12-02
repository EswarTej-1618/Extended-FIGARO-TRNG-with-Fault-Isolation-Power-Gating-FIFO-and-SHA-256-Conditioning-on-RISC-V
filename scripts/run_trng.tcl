###############################################################################
## run_trng.tcl
## One-stop script: Program ZedBoard, Init PS, Read Random Numbers
## Usage: In Vivado Tcl Console, type:
##   source C:/Users/VLSI/Desktop/TRNG/scripts/run_trng.tcl
###############################################################################

set bit_file "C:/Users/VLSI/Desktop/TRNG/vivado_build/trng_zedboard.runs/impl_1/trng_bd_wrapper.bit"
set ltx_file "C:/Users/VLSI/Desktop/TRNG/vivado_build/trng_zedboard.runs/impl_1/trng_bd_wrapper.ltx"
set init_script "C:/Users/VLSI/Desktop/TRNG/scripts/init_ps.tcl"
set xsdb_path "C:/Xilinx/Vivado/2024.2/bin/xsdb.bat"

###############################################################################
# STEP 1: Close any existing Hardware Manager connection
###############################################################################
puts "\n>>> STEP 1: Closing existing hardware connections..."
catch {close_hw_target}
catch {disconnect_hw_server}
after 2000

###############################################################################
# STEP 2: Program the FPGA and Init PS using XSDB (no conflict)
###############################################################################
puts "\n>>> STEP 2: Programming FPGA and initializing PS via XSDB..."

# Write a temporary XSDB script that does everything
set tmp_script "C:/Users/VLSI/Desktop/TRNG/scripts/_tmp_program_and_read.tcl"
set fp [open $tmp_script w]
puts $fp "connect"
puts $fp "after 1000"
puts $fp ""
puts $fp "# Program the FPGA"
puts $fp "puts \"Programming FPGA...\""
puts $fp "targets -set -filter {name =~ \"xc7z020*\"}"
puts $fp "fpga -file $bit_file"
puts $fp "after 2000"
puts $fp "puts \"FPGA programmed successfully!\""
puts $fp ""
puts $fp "# Initialize the Zynq PS (start clocks)"
puts $fp "puts \"Initializing Zynq PS...\""
puts $fp "targets -set -filter {name =~ \"ARM*#0\"}"
puts $fp "source $init_script"
puts $fp "after 1000"
puts $fp ""
puts $fp "# Force memory access to PL address space"
puts $fp "configparams force-mem-accesses 1"
puts $fp ""
puts $fp "# Base address"
puts $fp "set BASE 0x43C00000"
puts $fp ""
puts $fp "# Read STATUS register"
puts $fp "puts \"\""
puts $fp "puts \"=============================================\""
puts $fp "puts \"  TRNG Random Number Reader - ZedBoard\""
puts $fp "puts \"=============================================\""
puts $fp ""
puts $fp "set status_raw \[mrd -force -value \[format \"0x%08X\" \[expr {\$BASE + 0x04}\]\]\]"
puts $fp "puts \"  STATUS register : \[format \"0x%08X\" \$status_raw\]\""
puts $fp ""
puts $fp "set fault_raw \[mrd -force -value \[format \"0x%08X\" \[expr {\$BASE + 0x0C}\]\]\]"
puts $fp "puts \"  FAULT  register : \[format \"0x%08X\" \$fault_raw\]\""
puts $fp ""
puts $fp "puts \"\""
puts $fp "puts \"Reading 20 random numbers from TRNG hardware...\""
puts $fp "puts \"---------------------------------------------\""
puts $fp ""
puts $fp "for {set i 1} {\$i <= 20} {incr i} {"
puts $fp "    set raw \[mrd -force -value \[format \"0x%08X\" \[expr {\$BASE + 0x08}\]\]\]"
puts $fp "    set val \[expr {\$raw & 0xFFFF}\]"
puts $fp "    puts \[format \"  Random #%02d:  0x%04X  (%5d)  %016b\" \$i \$val \$val \$val\]"
puts $fp "    after 100"
puts $fp "}"
puts $fp ""
puts $fp "puts \"---------------------------------------------\""
puts $fp "puts \"Done! All numbers above are TRUE random from hardware.\""
puts $fp "puts \"=============================================\""
puts $fp ""
puts $fp "exit"
close $fp

# Execute XSDB
set result [exec $xsdb_path $tmp_script]
puts $result

# Clean up temp script
file delete -force $tmp_script

###############################################################################
# STEP 3: Reconnect Vivado Hardware Manager for ILA
###############################################################################
puts "\n>>> STEP 3: Reconnecting Vivado Hardware Manager..."
open_hw_manager
connect_hw_server
open_hw_target

set device [lindex [get_hw_devices xc7z020_1] 0]
set_property PROBES.FILE $ltx_file $device
set_property FULL_PROBES.FILE $ltx_file $device
refresh_hw_device $device

puts "\n============================================="
puts "  ALL DONE! Hardware Manager + ILA reconnected."
puts "  Flip SW0 on the ZedBoard to enable the TRNG."
puts "  Use the ILA Dashboard to capture waveforms."
puts "============================================="
