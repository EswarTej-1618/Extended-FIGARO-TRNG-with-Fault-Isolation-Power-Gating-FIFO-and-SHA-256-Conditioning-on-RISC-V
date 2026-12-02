connect
targets -set -filter {name =~ "ARM*#0"}
rst -processor

puts "Running ps7_init..."
source C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2/trng_platform/hw/sdt/ps7_init.tcl
ps7_init
ps7_post_config

puts "Downloading ELF..."
dow C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2/trng_app/build/trng_app.elf
con
puts "Done!"
exit