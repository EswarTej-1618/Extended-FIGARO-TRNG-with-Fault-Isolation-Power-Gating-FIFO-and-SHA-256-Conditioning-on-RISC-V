import sys
import struct
import argparse

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("input", help="Input binary file")
    parser.add_argument("output", help="Output unpacked binary file")
    args = parser.parse_args()

    with open(args.input, 'rb') as f:
        data = f.read()

    with open(args.output, 'wb') as out:
        # Read 2 bytes at a time (16-bit words)
        for i in range(0, len(data), 2):
            if i + 1 >= len(data):
                break
            byte0 = data[i]
            byte1 = data[i+1]
            
            # Little-endian
            word = byte0 | (byte1 << 8)
            
            # MSB to LSB
            for b in range(15, -1, -1):
                bit = (word >> b) & 1
                out.write(bytes([bit]))

    print(f"Unpacked {len(data)} bytes into {len(data)*8} unpacked bits.")

if __name__ == "__main__":
    main()