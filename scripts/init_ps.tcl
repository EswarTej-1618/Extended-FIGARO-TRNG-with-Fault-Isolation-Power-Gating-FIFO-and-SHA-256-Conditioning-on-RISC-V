connect
puts "Connected to hardware server"
targets -set -filter {name =~ "ARM*#0"}
puts "Selected ARM core"
source C:/Users/VLSI/Desktop/TRNG/vivado_build/trng_zedboard.gen/sources_1/bd/trng_bd/ip/trng_bd_ps7_0/ps7_init.tcl
puts "Sourced ps7_init.tcl"
ps7_init
puts "ps7_init completed"
ps7_post_config
puts "ps7_post_config completed. Clock is now running!"
exit
