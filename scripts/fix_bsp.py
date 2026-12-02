import vitis
import os

ws_dir = "C:/Users/VLSI/Desktop/TRNG/vitis_workspace"

print("Starting Vitis Client...")
client = vitis.create_client()

print("Setting Workspace...")
client.set_workspace(path=ws_dir)

print("Getting Platform Component...")
platform = client.get_component(name="trng_platform")

print("Getting Domain and BSP...")
domain = platform.get_domain(name="standalone_ps7_cortexa9_0")
bsp = domain.get_bsp()

print("Setting STDIN and STDOUT...")
bsp.set_property(name="stdin", value="ps7_uart_1")
bsp.set_property(name="stdout", value="ps7_uart_1")

print("Rebuilding Platform Component...")
platform.build()

print("Getting Application Component...")
app = client.get_component(name="trng_app")

print("Rebuilding Application Component...")
app.build()

print("Vitis BSP Fix Completed Successfully!")
