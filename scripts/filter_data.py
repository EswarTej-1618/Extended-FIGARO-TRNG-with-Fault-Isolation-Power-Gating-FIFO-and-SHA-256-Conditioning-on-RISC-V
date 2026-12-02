import sys

def main():
    log_file = 'C:/Users/VLSI/Desktop/TRNG/trng_status.log'
    bin_file = 'C:/Users/VLSI/Desktop/TRNG/trng_data.bin'
    out_file = 'C:/Users/VLSI/Desktop/TRNG/trng_data_filtered.bin'
    
    PACKET_SIZE = 1020
    
    with open(log_file, 'r') as f:
        lines = f.readlines()
        
    lines = lines[1:]  # skip header
    
    with open(bin_file, 'rb') as f:
        data = f.read()
        
    filtered_data = bytearray()
    
    packets_kept = 0
    packets_dropped = 0
    
    for i, line in enumerate(lines):
        stages = int(line.strip().split(',')[1])
        packet = data[i * PACKET_SIZE : (i + 1) * PACKET_SIZE]
        if stages == 8:
            filtered_data.extend(packet)
            packets_kept += 1
        else:
            packets_dropped += 1
            
    with open(out_file, 'wb') as f:
        f.write(filtered_data)
        
    print(f"Original packets: {len(lines)}")
    print(f"Kept packets: {packets_kept} ({packets_kept * PACKET_SIZE / 1024 / 1024:.2f} MB)")
    print(f"Dropped packets: {packets_dropped}")

if __name__ == "__main__":
    main()