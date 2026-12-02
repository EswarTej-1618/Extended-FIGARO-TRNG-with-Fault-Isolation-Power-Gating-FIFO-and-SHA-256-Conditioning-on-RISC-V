import vitis
import os

ws_dir = "C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2"
xsa_file = "C:/Users/VLSI/Desktop/TRNG/vivado_build_final/trng_zedboard.xsa"

print("Starting Vitis Client...")
client = vitis.create_client()

print("Setting Workspace...")
client.set_workspace(path=ws_dir)

print("Getting Platform Component...")
platform = client.get_component(name="trng_platform")

print("Updating Hardware Platform with new XSA...")
platform.update_hw(hw_design=xsa_file)

print("Building Platform Component (generating new BSP)...")
platform.build()

print("Getting Application Component...")
app = client.get_component(name="trng_app")

print("Building Application Component...")
app.build()

print("Vitis Build Completed Successfully! The ELF is ready.")
