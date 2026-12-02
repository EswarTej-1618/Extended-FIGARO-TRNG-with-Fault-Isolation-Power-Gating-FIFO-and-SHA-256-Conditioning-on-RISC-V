###############################################################################
# Script  : collect_entropy.tcl
# Usage   : Run in XSDB to collect large amounts of TRNG data for NIST tests.
#           exec xsdb collect_entropy.tcl
###############################################################################

puts "============================================================"
puts "  TRNG Entropy Collection for NIST STS"
puts "============================================================"

# Connect and find the processor
connect
targets -set -filter {name =~ "ARM*#0"}

# Configuration
set NUM_WORDS 65536 ;# 65536 words * 16 bits = 1 Mbit (128 KB)
set OUT_FILE "C:/Users/VLSI/Desktop/TRNG/trng_output_1Mbit.bin"

puts "Target: $NUM_WORDS words (1 Mbit)"
puts "Output: $OUT_FILE"

# Open file for binary writing
set fp [open $OUT_FILE w]
fconfigure $fp -translation binary

# Enable TRNG
mwr 0x43C00000 0x00000001
puts "TRNG Enabled. Collecting data..."

set words_read 0
set start_time [clock seconds]

# Loop until we have enough words
while {$words_read < $NUM_WORDS} {
    # Check if FIFO has data (FIFO_COUNT > 0)
    set status [mrd -value 0x43C00004]
    set fifo_cnt [expr {($status >> 24) & 0x3}]
    
    if {$fifo_cnt > 0} {
        # Read the random word (lower 16 bits of entropy register)
        set rand_word [expr {$status & 0xFFFF}]
        
        # Write 2 bytes (16 bits) to the binary file
        # Pack as unsigned short, little-endian (or big-endian depending on NIST config)
        puts -nonewline $fp [binary format s $rand_word]
        
        incr words_read
        if {($words_read % 10000) == 0} {
            puts "Collected $words_read / $NUM_WORDS words..."
        }
    }
}

close $fp
set end_time [clock seconds]
set elapsed [expr {$end_time - $start_time}]

puts "------------------------------------------------------------"
puts "Done! Collected $words_read words in $elapsed seconds."
puts "File saved to $OUT_FILE"
puts "Ready for NIST Statistical Test Suite!"
