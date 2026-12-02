open_checkpoint C:/Users/VLSI/Desktop/TRNG/vivado_build_riscv/trng_riscv.runs/impl_1/trng_bd_wrapper_routed.dcp

set en_pin [get_pins -hierarchical -filter {NAME =~ "*/enable_i"}]
puts "INFO: Found ENABLE pin: $en_pin"

set en_net [get_nets -of_objects $en_pin]
puts "INFO: Found ENABLE net: $en_net"

puts "INFO: Running Power Analysis with ENABLE = 1 (Active Mode)..."
set_case_analysis 1 $en_net
report_power -file C:/Users/VLSI/Desktop/TRNG/power_active.rpt -name {power_active}

puts "INFO: Running Power Analysis with ENABLE = 0 (Sleep Mode)..."
set_case_analysis 0 $en_net
report_power -file C:/Users/VLSI/Desktop/TRNG/power_sleep.rpt -name {power_sleep}

puts "========================================================="
puts " POWER MEASUREMENT COMPLETE!"
puts "========================================================="
