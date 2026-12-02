connect -url TCP:127.0.0.1:3121
targets -set -filter {name =~ "ARM*#0"}
configparams force-mem-accesses 1

set BASE 0x43C00000
set status [mrd -force -value [format "0x%08X" [expr {$BASE + 0x04}]]]
set fault  [mrd -force -value [format "0x%08X" [expr {$BASE + 0x0C}]]]

puts "STATUS : [format "0x%08X" $status]"
puts "FAULT  : [format "0x%08X" $fault]"

exit