import vitis
import os

ws_dir = "C:/Users/VLSI/Desktop/TRNG/vitis_workspace"
xsa_file = "C:/Users/VLSI/Desktop/TRNG/vivado_build/trng_zedboard.xsa"

print("Starting Vitis Client...")
client = vitis.create_client()

print("Setting Workspace...")
client.set_workspace(path=ws_dir)

print("Getting Platform Component...")
platform = client.get_component(name="trng_platform")

print("Updating Hardware Platform...")
platform.update_hw(hw_design=xsa_file)

print("Building Platform Component (generating new BSP with UART)...")
platform.build()

print("Getting Application Component...")
app = client.get_component(name="trng_app")

print("Building Application Component...")
app.build()

print("Vitis Build Completed Successfully!")
