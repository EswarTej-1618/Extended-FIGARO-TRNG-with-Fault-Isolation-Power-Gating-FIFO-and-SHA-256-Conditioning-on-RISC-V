import sys
import os

def main():
    if len(sys.argv) < 2:
        print("Usage: python clean_data.py <input.bin> <output.bin>")
        return

    in_file = sys.argv[1]
    out_file = sys.argv[2]
    
    with open(in_file, 'rb') as f_in:
        data = f_in.read()

    # The C software sends 1020 bytes of entropy, followed by 4 bytes of STATUS.
    # We want to extract only the 1020-byte chunks.
    PACKET_SIZE = 1024
    ENTROPY_SIZE = 1020

    cleaned_data = bytearray()
    
    for i in range(0, len(data), PACKET_SIZE):
        chunk = data[i:i+PACKET_SIZE]
        if len(chunk) >= ENTROPY_SIZE:
            cleaned_data.extend(chunk[:ENTROPY_SIZE])
        else:
            cleaned_data.extend(chunk)

    with open(out_file, 'wb') as f_out:
        f_out.write(cleaned_data)
        
    print(f"Cleaned data! Removed {(len(data) - len(cleaned_data)) // 4} status words.")
    print(f"Original size: {len(data):,} bytes")
    print(f"Cleaned size : {len(cleaned_data):,} bytes")

if __name__ == '__main__':
    main()
