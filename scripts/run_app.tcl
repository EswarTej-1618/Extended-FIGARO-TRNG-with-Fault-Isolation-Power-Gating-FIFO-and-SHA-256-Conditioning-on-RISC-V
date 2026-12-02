connect
targets -set -filter {name =~ "ARM*#0"}
rst -system
fpga -f C:/Users/VLSI/Desktop/TRNG/vivado_build_final/trng_zedboard.runs/impl_1/trng_bd_wrapper.bit
loadhw C:/Users/VLSI/Desktop/TRNG/vivado_build_final/trng_zedboard.xsa
source C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2/trng_platform/hw/sdt/ps7_init.tcl
ps7_init
ps7_post_config
dow C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2/trng_app/build/trng_app.elf
con
