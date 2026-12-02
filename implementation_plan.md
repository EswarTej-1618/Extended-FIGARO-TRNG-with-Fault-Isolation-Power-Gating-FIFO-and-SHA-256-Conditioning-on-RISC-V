# Final Phase: RISC-V PicoRV32 Integration

Now that the TRNG is fully verified and mathematically proven using the NIST suite, we must fulfill the core promise of your IEEE paper: **"Extending the Instruction Set Architecture of RISC-V Processors."**

Currently, your TRNG is controlled by the ZedBoard's ARM Cortex-A9 processor. To prove it works as a RISC-V extension, we need to rip out the ARM processor and replace it with an open-source RISC-V soft-core (PicoRV32).

## User Review Required

Integrating a soft-core processor from scratch involves several moving parts. Please review the proposed architecture below.

> [!IMPORTANT]
> Because you are on Windows, we will use your **WSL (Ubuntu) terminal** to compile the RISC-V C code. I will provide the commands to install the RISC-V compiler (`gcc-riscv64-unknown-elf`).

## Open Questions

> [!WARNING]
> How do you want to verify that the RISC-V processor successfully reads the TRNG? 
> **Option A (Easiest):** We connect the PicoRV32 to the ZedBoard LEDs. It reads random numbers from the TRNG and displays them as a random flashing pattern on the 8 LEDs.
> **Option B (Standard):** We add a UART IP block so the PicoRV32 can print "Random Number: 0xA1F3..." to your computer's Serial Terminal (TeraTerm/PuTTY).
> 
> *I highly recommend **Option B** as it looks much more professional for an academic paper!*

## Proposed Changes

We will execute this integration in three major steps:

### 1. Hardware Integration (Vivado)
- Download the official `picorv32.v` open-source verilog code.
- Package `picorv32_axi` as a custom IP in Vivado.
- Modify your `trng_bd` block design:
  - **[DELETE]** The Zynq ARM Processing System (`processing_system7_0`).
  - **[NEW]** Add the PicoRV32 AXI IP.
  - **[NEW]** Add a Block RAM (BRAM) controller so the RISC-V has memory to store its instructions.
  - **[NEW]** Connect the RISC-V AXI Master to your TRNG's AXI Slave interface.

### 2. Software (RISC-V Firmware)
- Create a bare-metal C program `main.c` that targets the RISC-V architecture.
- The C program will write `0x1` to address `0x43C00000` (Enabling the TRNG).
- The C program will then continuously read `0x43C00008` (Reading random numbers).
- Compile `main.c` using the RISC-V GCC toolchain inside WSL to generate a `.mem` file.

### 3. Deployment
- Load the `.mem` file into the Vivado Block RAM.
- Generate a final Bitstream.
- Program the FPGA. Since the RISC-V soft-core starts running immediately on boot, you won't need to use XSDB or TCL scripts anymore!

## Verification Plan

### Automated Tests
- N/A (Hardware deployment)

### Manual Verification
- We will program the ZedBoard and either watch the LEDs flash completely randomly (Option A) or connect a Serial Terminal and watch the RISC-V print the entropy data to the screen (Option B).