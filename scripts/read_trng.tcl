connect -url TCP:127.0.0.1:3121
after 1000
targets
targets -set -filter {name =~ "APU*"}
targets -set -filter {name =~ "ARM*#0"}
configparams force-mem-accesses 1

puts "============================================="
puts "  TRNG Random Number Reader"
puts "============================================="
puts ""

# Base address of TRNG system
set BASE 0x43C00000

# Register offsets
set STATUS_ADDR [format "0x%08X" [expr {$BASE + 0x04}]]
set DATA_ADDR   [format "0x%08X" [expr {$BASE + 0x08}]]
set FAULT_ADDR  [format "0x%08X" [expr {$BASE + 0x0C}]]

# Read status
set status [mrd -force $STATUS_ADDR]
puts "STATUS register: $status"

# Read fault
set fault [mrd -force $FAULT_ADDR]
puts "FAULT  register: $fault"

puts ""
puts "Reading 20 random numbers from TRNG..."
puts "---------------------------------------------"

for {set i 1} {$i <= 20} {incr i} {
    set raw [mrd -force -value $DATA_ADDR]
    set val [expr {$raw & 0xFFFF}]
    puts [format "  Random #%02d:  0x%04X  (%5d decimal)  Binary: %s" $i $val $val [format "%016b" [expr {$val & 0xFFFF}]]]
    after 100
}

puts "---------------------------------------------"
puts "Done! 20 random numbers read from hardware."
puts "============================================="

exit
