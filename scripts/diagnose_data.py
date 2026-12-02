import sys
import struct
from collections import Counter

def main():
    fname = sys.argv[1] if len(sys.argv) > 1 else "trng_data_sha256.bin"
    with open(fname, "rb") as f:
        data = f.read()
    
    print(f"File: {fname}")
    print(f"Size: {len(data):,} bytes")
    print()

    # --- 1. Byte frequency analysis ---
    byte_counts = Counter(data)
    expected = len(data) / 256
    most_common = byte_counts.most_common(10)
    
    print("=" * 60)
    print("1. BYTE FREQUENCY ANALYSIS")
    print("=" * 60)
    print(f"   Expected count per byte value (uniform): {expected:.1f}")
    print(f"   Top 10 most frequent bytes:")
    for val, cnt in most_common:
        ratio = cnt / expected
        print(f"     0x{val:02X} ({val:3d}): {cnt:8d}  ({ratio:.4f}x expected)")
    
    max_ratio = max(c / expected for c in byte_counts.values())
    print(f"\n   Max ratio: {max_ratio:.4f} (Ideal is ~1.00)")
    if max_ratio > 1.5:
        print("   >>> SEVERE BIAS: some bytes appear 50%+ more than expected")
    elif max_ratio > 1.05:
        print("   >>> MODERATE BIAS: some bytes appear slightly more than expected")
    else:
        print("   >>> Byte distribution looks beautifully flat!")

    # --- 2. 32-byte (256-bit) repeating pattern check ---
    print()
    print("=" * 60)
    print("2. DIGEST-WIDTH PATTERN CHECK (32-byte blocks)")
    print("=" * 60)
    block_size = 32
    blocks = [data[i:i+block_size] for i in range(0, len(data) - block_size + 1, block_size)]
    
    block_counts = Counter(blocks)
    repeated_blocks = sum(1 for c in block_counts.values() if c > 1)
    print(f"   Total 32-byte blocks: {len(blocks):,}")
    print(f"   Repeated 32-byte blocks: {repeated_blocks:,}")
    if repeated_blocks > 0:
        print("   >>> CRITICAL: Repeated 32-byte blocks found! SHA-256 may be stuck.")
    else:
        print("   >>> No repeated blocks (Excellent!)")

    # --- 3. First 128 bytes hex dump ---
    print()
    print("=" * 60)
    print("3. FIRST 128 BYTES HEX DUMP")
    print("=" * 60)
    for row in range(8):
        offset = row * 16
        hex_str = " ".join(f"{data[offset+i]:02X}" for i in range(16))
        print(f"   {offset:04X}: {hex_str}")

if __name__ == "__main__":
    main()
