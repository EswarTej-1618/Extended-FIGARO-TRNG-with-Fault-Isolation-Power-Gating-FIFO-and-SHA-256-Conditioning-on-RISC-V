connect
targets -set -filter {name =~ "ARM*#0"}
configparams force-mem-accesses 1
mwr -force 0x43C00000 0x00000001
puts "TRNG Enabled!"
exit