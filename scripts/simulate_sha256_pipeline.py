#!/usr/bin/env python3
"""
simulate_sha256_pipeline.py  —  CORRECT SHA-256 Conditioning Simulator

Replicates the INTENDED hardware data path:
  1. Collect 512 bits (64 bytes) of random entropy
  2. Compute standard SHA-256(entropy)  →  256-bit (32-byte) digest
     (Python's hashlib handles the 2-block padding internally,
      identical to our hardware's explicit Block1 + Block2)
  3. Each hash starts with a FRESH IV (H0..H7)  →  independent outputs
  4. Write the 32-byte digest to the output file
  5. Repeat until we have the target amount of data

Usage:
  py -3.11 scripts/simulate_sha256_pipeline.py --out trng_simulated_5mb.bin --megabytes 5.0
"""

import argparse
import hashlib
import os
import sys
import time

def main():
    parser = argparse.ArgumentParser(description="Correct SHA-256 pipeline simulator")
    parser.add_argument("--out", required=True, help="Output binary file")
    parser.add_argument("--megabytes", type=float, default=5.0, help="Target size in MB")
    args = parser.parse_args()

    target_bytes = int(args.megabytes * 1024 * 1024)
    digest_size = 32  # SHA-256 = 256 bits = 32 bytes
    input_size = 64   # 512 bits = 64 bytes per hash input
    num_rounds = (target_bytes + digest_size - 1) // digest_size

    print("=" * 60)
    print("  SHA-256 Pipeline Simulator (CORRECT Algorithm)")
    print("=" * 60)
    print(f"  Input per round : {input_size} bytes (512 bits of entropy)")
    print(f"  Output per round: {digest_size} bytes (256-bit SHA-256 digest)")
    print(f"  Target output   : {args.megabytes} MB ({target_bytes:,} bytes)")
    print(f"  Rounds needed   : {num_rounds:,}")
    print(f"  Output file     : {args.out}")
    print("=" * 60)

    start = time.time()
    written = 0

    with open(args.out, "wb") as f_out:
        for i in range(num_rounds):
            # Generate 512 bits of random entropy (simulating ring oscillators)
            entropy_512 = os.urandom(input_size)

            # Standard SHA-256 with FRESH IV every time
            # hashlib.sha256() always starts from H0..H7 (the IV)
            # and internally pads the 64-byte message into 2 blocks:
            #   Block 1: the 64 bytes of data
            #   Block 2: padding (1-bit + zeros + 64-bit length)
            digest = hashlib.sha256(entropy_512).digest()

            # Write the 32-byte digest
            f_out.write(digest)
            written += digest_size

            if (i + 1) % 10000 == 0:
                elapsed = time.time() - start
                pct = 100.0 * written / target_bytes
                print(f"  [{pct:5.1f}%] {written:,} bytes written ({elapsed:.1f}s)")

    elapsed = time.time() - start
    print()
    print("=" * 60)
    print(f"  DONE — {written:,} bytes written in {elapsed:.2f}s")
    print(f"  Output: {args.out}")
    print("=" * 60)

if __name__ == "__main__":
    main()
