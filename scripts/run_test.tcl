connect

puts "Selecting ARM Core..."
targets -set -filter {name =~ "ARM*#0"}
puts "Resetting entire system..."
rst -system
after 1000

puts "Selecting FPGA PL..."
targets -set -filter {name =~ "xc7z020*"}
puts "Programming bitstream..."
fpga "C:/Users/VLSI/Desktop/TRNG/vivado_build_final/trng_zedboard.runs/impl_1/trng_bd_wrapper.bit"

puts "Selecting ARM Core..."
targets -set -filter {name =~ "ARM*#0"}
puts "Loading hardware definition..."
loadhw "C:/Users/VLSI/Desktop/TRNG/vivado_build_final/trng_zedboard.xsa"

puts "Initializing Zynq PS..."
source "C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2/trng_platform/hw/sdt/ps7_init.tcl"
ps7_init
ps7_post_config
after 1000

puts "Downloading ELF..."
dow "C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2/trng_app/build/trng_app.elf"

puts "Running execution..."
con
puts "Done."
