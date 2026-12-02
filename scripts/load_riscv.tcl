# load_riscv.tcl
# XSCT script to load RISC-V firmware into BRAM and start PicoRV32

connect
puts "Connected to hardware."

# Target the ARM processor to issue memory commands
targets -set -filter {name =~ "ARM*#0"}

puts "Programming Bitstream..."
fpga "C:/Users/VLSI/Desktop/TRNG/vivado_build_riscv/trng_riscv.runs/impl_1/trng_bd_wrapper.bit"

# Step 1: Load the hardware platform memory map
puts "Loading hardware platform memory map..."
loadhw C:/Users/VLSI/Desktop/TRNG/vivado_build_riscv/trng_riscv.xsa

# Step 4: Initialize PS (clocks, DDR, level shifters to PL)
puts "Initializing Zynq PS..."
source C:/Users/VLSI/Desktop/TRNG/vivado_build_riscv/trng_riscv.gen/sources_1/bd/trng_bd/ip/trng_bd_ps7_0/ps7_init.tcl
ps7_init
ps7_post_config
puts "PS Initialized. Level shifters enabled."

# Step 5: Release PL reset so BRAM controller is alive
puts "Ensuring BRAM controller is awake (PL reset released)..."
mwr 0xF8000240 0x0
after 100

# Step 6: Write firmware binary directly into BRAM at 0x40000000
puts "Loading firmware.bin into BRAM at 0x40000000..."
dow -data src/fw/firmware.bin 0x40000000

# Step 7: Pulse PL reset to cleanly boot PicoRV32 from start of firmware
puts "Rebooting PicoRV32..."
mwr 0xF8000240 0x1
after 100
mwr 0xF8000240 0x0

# Step 8: Disconnect the ARM debugger to stop AXI debug probes (eliminates contention)
puts "Disconnecting ARM debugger to eliminate AXI contention..."
disconnect

puts "======================================================="
puts "RISC-V Firmware is successfully running on the TRNG!"
puts "ARM debugger disconnected. PicoRV32 has exclusive bus access."
puts "Run 'python scripts/uart_rx.py COMx' to capture data."
puts "======================================================="
