connect
targets -set -filter {name =~ "ARM*#0"}
puts "STATUS REG:"
puts [mrd 0x43C00004]
exit