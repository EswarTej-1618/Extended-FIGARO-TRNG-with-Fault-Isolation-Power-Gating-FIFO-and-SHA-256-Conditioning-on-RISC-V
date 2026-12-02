#!/usr/bin/env python3
"""
build_ablation.py - Builds TRNG bitstreams for the ablation study.

Usage:
  python build_ablation.py N=1   -> builds N=1 (diversified stages, no decimation)
  python build_ablation.py N=4   -> builds N=4 (diversified stages + decimation)
  python build_ablation.py N=8   -> builds N=8
  python build_ablation.py N=16  -> builds N=16

Each build patches trng_system.v DECIMATION_FACTOR, triggers Vivado, then restores.
"""
import sys
import re
import subprocess
import shutil
import os

TRNG_SYS = "C:/Users/VLSI/Desktop/TRNG/src/hdl/trng_system.v"
BUILD_TCL = "C:/Users/VLSI/Desktop/TRNG/scripts/build_zedboard.tcl"
VIVADO    = "C:/Xilinx/Vivado/2024.2/bin/vivado.bat"
TRNG_DIR  = "C:/Users/VLSI/Desktop/TRNG"

def patch_decimation(n: int):
    with open(TRNG_SYS, 'r') as f:
        content = f.read()
    patched = re.sub(
        r'(parameter\s+DECIMATION_FACTOR\s*=\s*)\d+',
        rf'\g<1>{n}',
        content
    )
    if patched == content:
        raise ValueError(f"DECIMATION_FACTOR pattern not found in {TRNG_SYS}")
    with open(TRNG_SYS, 'w') as f:
        f.write(patched)
    print(f"[build_ablation] Patched DECIMATION_FACTOR = {n} in trng_system.v")

def patch_tcl_dir(build_dir: str):
    with open(BUILD_TCL, 'r') as f:
        content = f.read()
    patched = re.sub(
        r'(set project_dir\s+")([^"]+)(")',
        rf'\g<1>{build_dir}\g<3>',
        content
    )
    with open(BUILD_TCL, 'w') as f:
        f.write(patched)
    print(f"[build_ablation] Patched project_dir = {build_dir}")

def main():
    if len(sys.argv) < 2 or not sys.argv[1].startswith("N="):
        print("Usage: python build_ablation.py N=<1|4|8|16>")
        sys.exit(1)

    n = int(sys.argv[1].split("=")[1])
    build_dir = f"C:/Users/VLSI/Desktop/TRNG/vivado_build_n{n}_ablation"

    print(f"\n{'='*60}")
    print(f"  Ablation Build: DECIMATION_FACTOR = {n}")
    print(f"  Output: {build_dir}")
    print(f"{'='*60}\n")

    # Backup originals
    with open(TRNG_SYS, 'r') as f:
        orig_sys = f.read()
    with open(BUILD_TCL, 'r') as f:
        orig_tcl = f.read()

    try:
        patch_decimation(n)
        patch_tcl_dir(build_dir)

        print("[build_ablation] Starting Vivado synthesis...")
        result = subprocess.run(
            [VIVADO, "-mode", "batch", "-source", BUILD_TCL],
            cwd=TRNG_DIR, capture_output=False
        )
        if result.returncode != 0:
            print(f"[build_ablation] ERROR: Vivado exited with code {result.returncode}")
            sys.exit(1)

        bit_path = f"{build_dir}/trng_zedboard.runs/impl_1/trng_bd_wrapper.bit"
        if os.path.exists(bit_path):
            print(f"\n[build_ablation] SUCCESS!")
            print(f"  Bitstream: {bit_path}")
        else:
            print(f"\n[build_ablation] WARNING: Bitstream not found at expected path")

    finally:
        # Always restore originals
        with open(TRNG_SYS, 'w') as f:
            f.write(orig_sys)
        with open(BUILD_TCL, 'w') as f:
            f.write(orig_tcl)
        print("\n[build_ablation] Restored original trng_system.v and build_zedboard.tcl")

if __name__ == "__main__":
    main()
