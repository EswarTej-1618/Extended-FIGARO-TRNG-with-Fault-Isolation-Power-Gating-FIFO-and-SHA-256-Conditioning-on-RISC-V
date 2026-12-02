#!/usr/bin/env python3
"""
build_app.py - Builds the TRNG firmware using Vitis 2024.2.
Run with Vitis Python:
  C:/Xilinx/Vitis/2024.2/bin/vitis.bat -s C:/Users/VLSI/Desktop/TRNG/scripts/build_app.py

Or directly via system Python (this script handles both cases):
"""
import subprocess
import sys
import os

VITIS_BAT  = "C:/Xilinx/Vitis/2024.2/bin/vitis.bat"
WORKSPACE  = "C:/Users/VLSI/Desktop/TRNG/vitis_workspace_vn2"
COMP_NAME  = "trng_app"
ELF_PATH   = f"{WORKSPACE}/{COMP_NAME}/build/Debug/{COMP_NAME}.elf"

def build_via_vitis_python():
    """Called when this script is executed BY Vitis's own Python interpreter."""
    import vitis
    client = vitis.create_client()
    client.set_workspace(WORKSPACE)
    comp = client.get_component(COMP_NAME)
    comp.build()
    print(f"\nBuild complete. ELF: {ELF_PATH}")

def build_via_subprocess():
    """Called when running from system Python — launches Vitis Python."""
    if not os.path.exists(VITIS_BAT):
        print(f"ERROR: Vitis not found at {VITIS_BAT}")
        sys.exit(1)
    print(f"Launching Vitis to build {COMP_NAME}...")
    result = subprocess.run(
        [VITIS_BAT, "-s", os.path.abspath(__file__)],
        capture_output=False
    )
    sys.exit(result.returncode)

if __name__ == "__main__":
    try:
        import vitis
        # Already inside Vitis Python
        build_via_vitis_python()
    except ImportError:
        # Running from system Python — re-launch via Vitis
        build_via_subprocess()