###############################################################################
# Script  : test_faults_with_init.tcl
###############################################################################

puts "============================================================"
puts "  TRNG Live Health Check"
puts "============================================================"

connect
targets -set -filter {name =~ "ARM*#0"}

# MUST stop and reset before ps7_init can access memory
puts "Stopping processor and resetting system..."
stop
rst -system
after 1000

# Re-connect to target after reset
targets -set -filter {name =~ "ARM*#0"}

puts "Running PS7 Initialization..."
source C:/Users/VLSI/Desktop/TRNG/vivado_build/trng_zedboard.gen/sources_1/bd/trng_bd/ip/trng_bd_ps7_0/ps7_init.tcl
ps7_init
ps7_post_config
puts "PS7 Initialized successfully."

# Wake up the TRNG
puts "Waking up TRNG (ENABLE=1)..."
mwr -force 0x43C00000 0x00000001
after 500

# Read status
set status [mrd -force -value 0x43C00004]
set fault  [mrd -force -value 0x43C0000C]

# Decode
set fsm_state [expr {$status & 0x3}]
set active_mask [expr {($status >> 4) & 0xFF}]
set fifo_cnt  [expr {($status >> 24) & 0x3}]
set fault_map [expr {$fault & 0xFF}]

set active_count 0
for {set i 0} {$i < 8} {incr i} {
    if {($active_mask & (1 << $i)) != 0} {
        incr active_count
    }
}

puts "STATUS Register : [format 0x%08X $status]"
puts "FAULT  Register : [format 0x%08X $fault]"
puts "----------------------------------------"
puts "FSM State       : $fsm_state (2=ES16, 3=DEAD)"
puts "Active Stages   : $active_count / 8 (Mask: [format 0x%02X $active_mask])"
puts "Fault Map       : [format 0x%02X $fault_map]"
puts "FIFO Count      : $fifo_cnt"
puts "----------------------------------------"
