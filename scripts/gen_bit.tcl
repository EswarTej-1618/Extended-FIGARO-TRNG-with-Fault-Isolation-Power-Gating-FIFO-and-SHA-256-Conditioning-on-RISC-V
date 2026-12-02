open_checkpoint vivado_build/trng_zedboard.runs/impl_1/trng_bd_wrapper_routed.dcp
set nets_to_allow [get_nets -hierarchical -filter {NAME =~ *u_firo* || NAME =~ *u_garo*}]
set_property ALLOW_COMBINATORIAL_LOOPS TRUE $nets_to_allow
write_bitstream -force vivado_build/trng_zedboard.runs/impl_1/trng_bd_wrapper.bit
