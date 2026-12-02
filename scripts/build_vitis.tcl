# build_vitis.tcl — uses XSCT (the old, reliable TCL API)
set ws_dir      "C:/Users/VLSI/Desktop/TRNG/vitis_workspace_xsct"
set xsa_file    "C:/Users/VLSI/Desktop/TRNG/vivado_build_final/trng_zedboard.xsa"
set app_src_dir "C:/Users/VLSI/Desktop/TRNG/src/c"

# Set workspace
setws $ws_dir

# Create platform from the new XSA (UART enabled)
platform create -name trng_platform -hw $xsa_file -os standalone -proc ps7_cortexa9_0
platform generate

# Create application
app create -name trng_app -platform trng_platform -domain standalone_domain -template "Empty Application(C)"
importsources -name trng_app -path $app_src_dir -soft-link

# Build application
app build -name trng_app

puts "Vitis Build Completed Successfully!"
