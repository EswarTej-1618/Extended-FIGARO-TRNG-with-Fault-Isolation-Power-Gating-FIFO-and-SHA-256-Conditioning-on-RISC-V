import vitis
import os
import shutil

ws_dir  = "C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2"
xsa_file = "C:/Users/VLSI/Desktop/TRNG/vivado_build_final/trng_zedboard.xsa"
src_dir = "C:/Users/VLSI/Desktop/TRNG/src/c"

client = vitis.create_client()
client.set_workspace(path=ws_dir)

# Platform already exists in vn2 — just get it, don't recreate
print("Getting existing platform...")
platform = client.get_component(name="trng_platform")

# Delete the broken trng_app and re-create it fresh
app_dir = os.path.join(ws_dir.replace("/", "\\"), "trng_app")
if os.path.exists(app_dir):
    print("Removing old trng_app...")
    shutil.rmtree(app_dir, ignore_errors=True)

xpfm_path = os.path.join(ws_dir, "trng_platform", "export", "trng_platform", "trng_platform.xpfm")
print("Creating Application Component...")
app = client.create_app_component(name="trng_app", platform=xpfm_path, domain="standalone_ps7_cortexa9_0")

print("Importing C sources...")
app.import_files(from_loc=src_dir, files=["main.c"], dest_dir_in_cmp="src")

print("Building Application Component...")
app.build()

print("Vitis Build Completed Successfully!")
