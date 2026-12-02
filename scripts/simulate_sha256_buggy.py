#!/usr/bin/env python3
"""
simulate_sha256_buggy.py  —  BUGGY SHA-256 Pipeline (matches hardware bug)

Replicates the EXACT hardware bug where init and next fire on the same
clock edge in FSM_HASH1:

  - init resets h[0..7] to IV (non-blocking write)
  - next reads CURRENT h[0..7] into working vars a,b,c... (stale values!)

Because Verilog non-blocking assignments read-before-write within the same
always block, the working variables start from the PREVIOUS message's
h[] state, not from the fresh IV.

This creates a chaining effect where each SHA-256 is NOT independent.

Usage:
  py -3.11 scripts/simulate_sha256_buggy.py --out trng_simulated_buggy_5mb.bin --megabytes 5.0
"""

import argparse
import os
import struct
import time

# SHA-256 constants
H_IV = [
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
]

K = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
    0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
    0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
    0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
    0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
    0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
]

M32 = 0xFFFFFFFF

def rotr(x, n):
    return ((x >> n) | (x << (32 - n))) & M32

def sha256_compress(h_state, block_bytes):
    """
    Run SHA-256 compression on a single 512-bit block.
    
    h_state: list of 8 x 32-bit words (the current hash state)
    block_bytes: 64 bytes (512 bits)
    
    Returns: new h_state (list of 8 x 32-bit words)
    """
    # Parse block into 16 x 32-bit words (big-endian)
    w = list(struct.unpack(">16I", block_bytes))
    
    # Extend to 64 words
    for i in range(16, 64):
        s0 = rotr(w[i-15], 7) ^ rotr(w[i-15], 18) ^ (w[i-15] >> 3)
        s1 = rotr(w[i-2], 17) ^ rotr(w[i-2], 19) ^ (w[i-2] >> 10)
        w.append((w[i-16] + s0 + w[i-7] + s1) & M32)
    
    # Initialize working variables from h_state
    a, b, c, d, e, f, g, hh = h_state
    
    # 64 rounds
    for i in range(64):
        S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
        ch = (e & f) ^ ((~e & M32) & g)
        t1 = (hh + S1 + ch + K[i] + w[i]) & M32
        S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
        maj = (a & b) ^ (a & c) ^ (b & c)
        t2 = (S0 + maj) & M32
        
        hh = g
        g = f
        f = e
        e = (d + t1) & M32
        d = c
        c = b
        b = a
        a = (t1 + t2) & M32
    
    # Add compressed values back to h_state
    return [
        (h_state[0] + a) & M32,
        (h_state[1] + b) & M32,
        (h_state[2] + c) & M32,
        (h_state[3] + d) & M32,
        (h_state[4] + e) & M32,
        (h_state[5] + f) & M32,
        (h_state[6] + g) & M32,
        (h_state[7] + hh) & M32,
    ]


def sha256_buggy_two_block(prev_h, data_64bytes):
    """
    Simulate the EXACT hardware bug for a 2-block SHA-256 message.
    
    The hardware does:
      FSM_HASH1: init=1, next=1 simultaneously
        - h[] gets IV (from init, non-blocking write)
        - working vars a,b,c... get OLD h[] (from next, reads current)
        - Compression runs with wrong initial working vars
        - After compression: h[] = IV + compress(OLD_working_vars, block1)
      
      FSM_HASH2: init=0, next=1
        - working vars get h[] from Block 1 result (correct for block 2)
        - After compression: final digest
    
    prev_h: the h[] state BEFORE init fires (previous message's final h[])
    data_64bytes: the 512-bit entropy block
    
    Returns: (digest_bytes, new_h_state)
    """
    # === BLOCK 1 (data) ===
    # BUG: init resets h[] to IV, but working vars load from prev_h
    # In hardware: h[] <= IV (non-blocking), a <= h[0] reads OLD value
    
    # The compression function takes h_state for the "add back" step
    # and uses it to initialize working vars.
    # 
    # In the buggy hardware:
    #   - working vars init from: prev_h (OLD, before init)
    #   - add-back uses: IV (because init wrote it before compression finishes)
    #
    # So we need to:
    #   1. Run compression with working vars starting from prev_h
    #   2. Add back to IV (not to prev_h)
    
    # Parse block into words
    w = list(struct.unpack(">16I", data_64bytes))
    for i in range(16, 64):
        s0 = rotr(w[i-15], 7) ^ rotr(w[i-15], 18) ^ (w[i-15] >> 3)
        s1 = rotr(w[i-2], 17) ^ rotr(w[i-2], 19) ^ (w[i-2] >> 10)
        w.append((w[i-16] + s0 + w[i-7] + s1) & M32)
    
    # Working vars start from prev_h (THE BUG)
    a, b, c, d, e, f, g, hh = prev_h
    
    for i in range(64):
        S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
        ch = (e & f) ^ ((~e & M32) & g)
        t1 = (hh + S1 + ch + K[i] + w[i]) & M32
        S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
        maj = (a & b) ^ (a & c) ^ (b & c)
        t2 = (S0 + maj) & M32
        hh = g; g = f; f = e; e = (d + t1) & M32
        d = c; c = b; b = a; a = (t1 + t2) & M32
    
    # Add back to IV (because init wrote IV to h[] on same cycle)
    h_after_block1 = [
        (H_IV[0] + a) & M32, (H_IV[1] + b) & M32,
        (H_IV[2] + c) & M32, (H_IV[3] + d) & M32,
        (H_IV[4] + e) & M32, (H_IV[5] + f) & M32,
        (H_IV[6] + g) & M32, (H_IV[7] + hh) & M32,
    ]
    
    # === BLOCK 2 (padding) ===
    # This is correct: init=0, next=1
    # Working vars start from h_after_block1 (normal behavior)
    
    # Padding block for 512-bit (64-byte) message:
    # 0x80 followed by 55 zero bytes, then 8-byte big-endian length (512 = 0x200)
    padding = b'\x80' + b'\x00' * 55 + struct.pack(">Q", 512)
    
    h_final = sha256_compress(h_after_block1, padding)
    
    # Convert to bytes
    digest = struct.pack(">8I", *h_final)
    
    return digest, h_final


def main():
    parser = argparse.ArgumentParser(description="Buggy SHA-256 pipeline simulator")
    parser.add_argument("--out", required=True, help="Output binary file")
    parser.add_argument("--megabytes", type=float, default=5.0, help="Target size in MB")
    args = parser.parse_args()

    target_bytes = int(args.megabytes * 1024 * 1024)
    digest_size = 32
    input_size = 64
    num_rounds = (target_bytes + digest_size - 1) // digest_size

    print("=" * 60)
    print("  SHA-256 Pipeline Simulator (BUGGY — matches hardware)")
    print("=" * 60)
    print(f"  BUG: init+next fire on same clock edge")
    print(f"  Working vars start from PREVIOUS digest, not fresh IV")
    print(f"  Input per round : {input_size} bytes (512 bits of entropy)")
    print(f"  Output per round: {digest_size} bytes (256-bit digest)")
    print(f"  Target output   : {args.megabytes} MB ({target_bytes:,} bytes)")
    print(f"  Rounds needed   : {num_rounds:,}")
    print(f"  Output file     : {args.out}")
    print("=" * 60)

    start = time.time()
    written = 0

    # Start with IV (matches hardware reset state)
    prev_h = list(H_IV)

    with open(args.out, "wb") as f_out:
        for i in range(num_rounds):
            entropy_512 = os.urandom(input_size)
            
            # Run the buggy 2-block SHA-256
            digest, prev_h = sha256_buggy_two_block(prev_h, entropy_512)
            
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
