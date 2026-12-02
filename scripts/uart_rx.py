import serial
import time
import sys
import argparse

def main():
    parser = argparse.ArgumentParser(description="Bulletproof TRNG UART Receiver")
    parser.add_argument("--port", type=str, default="COM4", help="Serial port")
    parser.add_argument("--baud", type=int, default=115200, help="Baud rate")
    parser.add_argument("--out", type=str, default="trng_data_sha256_final.bin", help="Output file")
    parser.add_argument("--megabytes", type=float, default=5.0, help="Target MB to capture")
    args = parser.parse_args()

    target_bytes = int(args.megabytes * 1024 * 1024)
    print("=" * 60)
    print(" NEW BULLETPROOF UART CAPTURE SCRIPT")
    print("=" * 60)
    print(f" Port   : {args.port}")
    print(f" Target : {target_bytes:,} bytes ({args.megabytes} MB)")
    print(f" Output : {args.out}")
    print("=" * 60)

    try:
        ser = serial.Serial(args.port, args.baud, timeout=1.0)
    except Exception as e:
        print(f"FATAL ERROR: Could not open {args.port}. Is it plugged in and not used by another program?")
        print(e)
        sys.exit(1)

    print("\nWaiting for board to send data...")
    ser.reset_input_buffer()

    total_captured = 0
    start_time = time.time()
    last_print_time = start_time
    
    with open(args.out, "wb") as f_out:
        while total_captured < target_bytes:
            # Try reading a chunk
            chunk = ser.read(4096)
            
            if len(chunk) > 0:
                f_out.write(chunk)
                total_captured += len(chunk)
            
            # Print progress every second
            now = time.time()
            if now - last_print_time >= 1.0:
                elapsed = now - start_time
                if elapsed > 0:
                    rate = (total_captured / 1024.0) / elapsed
                else:
                    rate = 0.0
                
                percent = (total_captured / target_bytes) * 100.0
                print(f"Captured: {total_captured:,} / {target_bytes:,} bytes | {percent:.1f}% | {rate:.1f} KB/s")
                last_print_time = now

    end_time = time.time()
    total_time = end_time - start_time
    print("\n" + "=" * 60)
    print(" CAPTURE COMPLETE!")
    print(f" Total Bytes: {total_captured:,}")
    print(f" Total Time : {total_time:.2f} seconds")
    print(f" Avg Rate   : {(total_captured / 1024.0) / total_time:.1f} KB/s")
    print("=" * 60)
    ser.close()

if __name__ == "__main__":
    main()
