puts "============================================================"
puts "  TRNG ZedBoard - Generating Hardware Resource Metrics"
puts "============================================================"

# Ensure the implemented design is open
if {[catch {current_design}]} {
    puts "INFO: Opening implemented design..."
    open_run impl_1
}

# 1. Report Utilization (LUT, FF, BRAM, DSP)
puts "\n--- Generating Utilization Report ---"
report_utilization -file C:/Users/VLSI/Desktop/TRNG/vivado_build/utilization_report.txt -hierarchical
puts "Saved to: vivado_build/utilization_report.txt"

# 2. Report Power
puts "\n--- Generating Power Report ---"
report_power -file C:/Users/VLSI/Desktop/TRNG/vivado_build/power_report.txt
puts "Saved to: vivado_build/power_report.txt"

puts "\n============================================================"
puts "  DONE! Metrics generation complete for Phase 5."
puts "============================================================"