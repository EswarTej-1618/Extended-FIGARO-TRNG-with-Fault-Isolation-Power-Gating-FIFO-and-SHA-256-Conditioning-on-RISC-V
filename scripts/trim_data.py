import sys

def main():
    log_file = 'C:/Users/VLSI/Desktop/TRNG/trng_status.log'
    bin_file = 'C:/Users/VLSI/Desktop/TRNG/trng_data.bin'
    out_file = 'C:/Users/VLSI/Desktop/TRNG/trng_data_trimmed.bin'
    
    # Each packet contributes 1020 bytes to trng_data.bin
    PACKET_SIZE = 1020
    
    with open(log_file, 'r') as f:
        lines = f.readlines()
        
    # First line is header
    lines = lines[1:]
    
    # Find the index where it stabilizes at 8
    # We want to find the first index where ALL subsequent packets are 8
    first_stable_idx = 0
    for i in range(len(lines)-1, -1, -1):
        stages = int(lines[i].strip().split(',')[1])
        if stages != 8:
            first_stable_idx = i + 1
            break
            
    print(f"Data stabilizes at packet index: {first_stable_idx}")
    
    with open(bin_file, 'rb') as f:
        data = f.read()
        
    # Trim the data
    trimmed_data = data[first_stable_idx * PACKET_SIZE:]
    
    with open(out_file, 'wb') as f:
        f.write(trimmed_data)
        
    print(f"Original size: {len(data)} bytes")
    print(f"Trimmed size:  {len(trimmed_data)} bytes")

if __name__ == "__main__":
    main()