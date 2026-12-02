connect
targets -set -filter {name =~ "ARM*#0"}
stop
puts "TRNG_CTRL:"
mrd 0x43C00000
puts "TRNG_STATUS:"
mrd 0x43C00004
puts "TRNG_DATA:"
mrd 0x43C00008
puts "TRNG_FAULT:"
mrd 0x43C0000C
con
