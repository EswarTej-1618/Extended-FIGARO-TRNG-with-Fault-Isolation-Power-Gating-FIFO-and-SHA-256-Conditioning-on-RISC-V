connect
targets -set -filter {name =~ "ARM*#0"}
puts "Resetting system..."
rst -system
after 1000
puts "Programming FPGA..."
if {[catch {fpga -f C:/Users/VLSI/Desktop/TRNG/vivado_build_final/trng_zedboard.runs/impl_1/trng_bd_wrapper.bit} msg]} { puts "FPGA Error: $msg" }
after 1000
puts "Loading XSA..."
if {[catch {loadhw C:/Users/VLSI/Desktop/TRNG/vivado_build_final/trng_zedboard.xsa} msg]} { puts "loadhw Error: $msg" }
after 1000
puts "Running ps7_init..."
if {[catch {source C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2/trng_platform/export/trng_platform/hw/sdt/ps7_init.tcl} msg]} { puts "source Error: $msg" }
if {[catch {ps7_init} msg]} { puts "ps7_init Error: $msg" }
if {[catch {ps7_post_config} msg]} { puts "ps7_post_config Error: $msg" }
after 1000
puts "Downloading ELF..."
if {[catch {dow -force C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2/trng_app/build/trng_app.elf} msg]} { puts "dow Error: $msg" }
after 1000
puts "Starting CPU..."
if {[catch {con} msg]} { puts "con Error: $msg" }
puts "Done!"
exit