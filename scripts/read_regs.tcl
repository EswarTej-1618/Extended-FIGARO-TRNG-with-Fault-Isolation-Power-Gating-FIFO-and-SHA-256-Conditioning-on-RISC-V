connect
targets -set -filter {name =~ "ARM*#0"}
puts "TRNG_CTRL_REG:"
mrd 0x43C00000
puts "TRNG_STATUS_REG:"
mrd 0x43C00004
puts "TRNG_DATA_REG:"
mrd 0x43C00008
puts "TRNG_FAULT_REG:"
mrd 0x43C0000C
exit
