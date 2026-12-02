connect
targets -set -filter {name =~ "ARM*#0"}
puts "Rebooting PicoRV32..."
mwr 0xF8000240 0x1
after 100
mwr 0xF8000240 0x0
disconnect
puts "Done"
