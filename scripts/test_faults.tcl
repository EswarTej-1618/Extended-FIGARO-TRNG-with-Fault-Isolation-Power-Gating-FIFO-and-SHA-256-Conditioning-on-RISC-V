###############################################################################
# Script  : test_faults.tcl
# Usage   : Run in XSDB to observe TRNG state during fault injection
###############################################################################

puts "============================================================"
puts "  TRNG Fault Injection Test"
puts "============================================================"

# 1. Connect and find the processor
connect
targets -set -filter {name =~ "ARM*#0"}

# 2. Re-enable the TRNG via AXI just in case
mwr 0x43C00000 0x00000001

# 3. Read status
set status [mrd -value 0x43C00004]
set fault  [mrd -value 0x43C0000C]

# 4. Decode
set fsm_state [expr {($status >> 30) & 0x3}]
set active    [expr {($status >> 27) & 0x7}]
set fifo_cnt  [expr {($status >> 24) & 0x3}]
set fault_map [expr {($status >> 16) & 0xFF}]

puts "STATUS Register : [format 0x%08X $status]"
puts "FAULT  Register : [format 0x%08X $fault]"
puts "----------------------------------------"
puts "FSM State       : $fsm_state (2=ES16, 3=DEAD)"
puts "Active Stages   : $active / 8"
puts "Fault Map       : [format 0x%02X $fault_map]"
puts "FIFO Count      : $fifo_cnt"
puts "----------------------------------------"
puts "To inject faults, open the Vivado Hardware Manager,"
puts "open the VIO dashboard, and toggle bits on vio_fault_inject_i."
puts "Then run this script again to see the active stages drop!"
