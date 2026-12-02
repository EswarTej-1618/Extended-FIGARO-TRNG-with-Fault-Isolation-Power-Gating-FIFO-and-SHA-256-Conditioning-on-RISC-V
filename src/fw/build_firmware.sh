#!/bin/bash
# build_firmware.sh
# Compiles the RISC-V firmware for PicoRV32

cd "$(dirname "$0")"

echo "Compiling RISC-V firmware..."
riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -O2 -ffreestanding -nostdlib -T sections.ld start.S main_riscv.c -o firmware.elf

echo "Extracting binary..."
riscv64-unknown-elf-objcopy -O binary firmware.elf firmware.bin

echo "Converting to Vivado .mem format..."
# Use python or od to convert bin to hex words for Vivado updatemem
python3 -c "
import sys
with open('firmware.bin', 'rb') as f:
    data = f.read()
# Pad to 4-byte boundary
if len(data) % 4 != 0:
    data += b'\x00' * (4 - (len(data) % 4))
with open('firmware.mem', 'w') as f:
    for i in range(0, len(data), 4):
        word = int.from_bytes(data[i:i+4], byteorder='little')
        f.write(f'{word:08X}\n')
"

echo "Done! Generated firmware.bin and firmware.mem"
