import math
import zlib
import bz2
import lzma
import os
import sys

def calculate_entropy(data):
    if not data:
        return 0
    entropy = 0
    for x in range(256):
        p_x = data.count(x) / len(data)
        if p_x > 0:
            entropy += - p_x * math.log2(p_x)
    return entropy

def analyze(filepath):
    print(f"Analyzing {filepath}...")
    with open(filepath, 'rb') as f:
        data = f.read()
    
    size = len(data)
    print(f"File size: {size} bytes")
    
    ones = sum(bin(byte).count('1') for byte in data)
    total_bits = size * 8
    print(f"Proportion of 1s: {ones / total_bits:.4f} (Ideal: 0.5000)")
    
    ent = calculate_entropy(data)
    print(f"Shannon Entropy: {ent:.4f} bits/byte (Ideal: 8.0000)")
    
    # Compressibility tests
    zlib_data = zlib.compress(data)
    bz2_data = bz2.compress(data)
    lzma_data = lzma.compress(data)
    
    print(f"zlib compression ratio:  {len(zlib_data) / size:.4f}")
    print(f"bz2 compression ratio:   {len(bz2_data) / size:.4f}")
    print(f"lzma compression ratio:  {len(lzma_data) / size:.4f}")

if __name__ == '__main__':
    if len(sys.argv) > 1:
        filepath = sys.argv[1]
    else:
        filepath = 'C:/Users/VLSI/Desktop/TRNG/trng_data_sha256_riscv_20mb.bin'
    analyze(filepath)
