###############################################################################
## trng_zedboard.xdc
## Project : Extended TRNG on ZedBoard (xc7z020clg484-1)
## Description:
##   Full XDC constraints for hardware testing of the TRNG design.
##
##   Clock Source:
##     ZedBoard Y9 = 33.333 MHz crystal -> Zynq PS PLL -> FCLK_CLK0 = 100 MHz
##     The PS block auto-generates FCLK_CLK0 and drives it to the PL fabric.
##     There is NO external clock pin on the PL side - the clock is fully
##     internal (PS -> PL via block design connection).
##
##   In your Block Design:
##     1. Zynq PS -> FCLK_CLK0 (set to 100 MHz) -> clk_i of csr_wrapper/trng_top
##     2. Zynq PS -> FCLK_RESET0_N -> rst_n_i
##     3. csr_wrapper as AXI4-Lite slave at base address 0x43C00000
###############################################################################

###############################################################################
# 1. CLOCK - from Zynq PS FCLK_CLK0 (internal, driven by Y9 crystal via PS PLL)
###############################################################################
## STANDALONE MODE only (uncomment if NOT using Zynq block design):
## create_clock -period 10.000 -name clk_i [get_ports clk_i]

###############################################################################
# 2. RING OSCILLATOR FALSE PATH CONSTRAINTS
###############################################################################
set_false_path -through [get_cells -hierarchical -filter {NAME =~ *u_firo*}]
set_false_path -through [get_cells -hierarchical -filter {NAME =~ *u_garo*}]
set_false_path -through [get_cells -hierarchical -filter {NAME =~ *u_xor_tree*}]

###############################################################################
# 3. RING OSCILLATOR PLACEMENT - Pblock
###############################################################################
create_pblock pb_trng_osc
add_cells_to_pblock [get_pblocks pb_trng_osc] [get_cells -hierarchical -filter {NAME =~ *u_stage_*}]
# Fixed: Instance names in trng_top are u_stage_0 to u_stage_7

###############################################################################
# 4. RESET - Asynchronous assert, synchronous deassert
###############################################################################
## Uncomment if rst_n_i is exposed as a top-level port:
## set_false_path -from [get_ports rst_n_i]

###############################################################################
# 5. BITSTREAM CONFIGURATION
###############################################################################
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]

###############################################################################



set_property ALLOW_COMBINATORIAL_LOOPS true [get_nets -hierarchical -filter {NAME =~ *u_firo* || NAME =~ *u_garo*}]
