import serial
import sys
import time

port = sys.argv[1] if len(sys.argv) > 1 else "COM4"
print(f"Listening on {port} at 115200 baud...")
sys.stdout.flush()

try:
    ser = serial.Serial(port, 115200, timeout=1)
    while True:
        data = ser.read(100)
        if data:
            try:
                text = data.decode('ascii')
                print(text, end="")
            except:
                print(data.hex(), end="")
            sys.stdout.flush()
except Exception as e:
    print("Error:", e)
