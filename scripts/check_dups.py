import struct
import sys

def check_dups(filepath):
    print(f"Analyzing {filepath} for duplicate 16-bit words...")
    with open(filepath, 'rb') as f:
        data = f.read()

    words = []
    for i in range(0, len(data), 2):
        if i + 1 >= len(data):
            break
        # Read as little-endian 16-bit word
        word = struct.unpack('<H', data[i:i+2])[0]
        words.append(word)

    duplicates = 0
    max_consecutive = 0
    current_consecutive = 0
    
    for i in range(1, len(words)):
        if words[i] == words[i-1]:
            duplicates += 1
            current_consecutive += 1
            if current_consecutive > max_consecutive:
                max_consecutive = current_consecutive
        else:
            current_consecutive = 0
            
    print(f"Total 16-bit words: {len(words)}")
    print(f"Consecutive duplicate words: {duplicates}")
    print(f"Max consecutive identical words: {max_consecutive + 1}")
    
    # Check what the actual words are
    print("\nFirst 20 words:")
    for i in range(20):
        print(f"{words[i]:04X}")

if __name__ == '__main__':
    check_dups('C:/Users/VLSI/Desktop/TRNG/trng_data.bin')
