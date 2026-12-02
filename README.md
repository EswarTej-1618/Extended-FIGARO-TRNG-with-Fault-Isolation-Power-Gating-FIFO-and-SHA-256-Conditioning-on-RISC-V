# Extended FIGARO TRNG Architecture on RISC-V

[![Platform](https://img.shields.io/badge/FPGA-Xilinx%20Zynq--7020%20(ZedBoard)-blue.svg)](#hardware-platform--results)
[![Processor](https://img.shields.io/badge/CPU-PicoRV32%20RISC--V-informational.svg)](#risc-v-integration--csr-map)
[![HDL](https://img.shields.io/badge/HDL-Verilog-orange.svg)](#repository-structure)
[![Standards](https://img.shields.io/badge/Compliance-NIST%20SP%20800--90B%20%7C%20800--22%20%7C%20BSI%20AIS%2031-brightgreen.svg)](#security--statistical-validation)

An all-digital, fault-tolerant, low-power **True Random Number Generator (TRNG)** hardware IP built around an 8-stage **FIGARO (Fibonacci-Galois Ring Oscillator)** entropy source and integrated as a memory-mapped **AXI4-Lite peripheral** on a **PicoRV32 RISC-V** soft-core processor (Xilinx Zynq-7020 / Digilent ZedBoard).

> **Publication:** *An Extended FIGARO TRNG Architecture with Fault Isolation, Power Gating, Burst FIFO, and SHA-256 Conditioning on RISC-V* ([ieee_paper.tex](ieee_paper.tex) / [ieee_paper.pdf](ieee_paper.pdf))  
> **Authors:** D. Eswar Pavan Teja, K. Harshitha, and Dr. Riyaz Hussain — Department of ECE, Rajiv Gandhi University of Knowledge Technologies (RGUKT), Andhra Pradesh, India.

---

## Table of Contents

- [Key Architectural Extensions](#key-architectural-extensions)
- [System Architecture](#system-architecture)
- [RISC-V Integration & CSR Map](#risc-v-integration--csr-map)
- [Hardware Platform & Results](#hardware-platform--results)
- [Security & Statistical Validation](#security--statistical-validation)
- [Repository Structure](#repository-structure)
- [Build & Verification Flow](#build--verification-flow)
- [Engineering Challenges Solved](#engineering-challenges-solved)

---

## Key Architectural Extensions

While baseline ring-oscillator TRNGs prioritize raw throughput, real-world embedded SoCs require reliability, power efficiency, non-blocking bus access, and cryptographic conditioning. This design adds four unified hardware extensions on top of an 8-stage coprime FIGARO core:

1. **Per-Stage Fault Isolation (`fault_isolation_ctrl.v`, `health_test.v`)**
   - Runs continuous **NIST SP 800-90B Repetition Count Test (RCT)** and **Adaptive Proportion Test (APT)** independently on each of the 8 FIGARO stages.
   - Dynamically masks out locked or faulty stages from the XOR compression tree rather than crashing the entire TRNG, surviving up to **50% oscillator failure (4 out of 8 stages disabled)**.
2. **Demand-Driven Power Gating (`power_gate_ctrl.v`)**
   - Uses Xilinx **`BUFGCE`** clock-gating primitives controlled by the host `ENABLE` CSR bit to halt ring oscillators when idle.
   - Achieves **zero-latency warmup resumption** because the downstream SHA-256 conditioner inherently buffers 512 raw bits before releasing any conditioned digest.
3. **32-Word Synchronous Burst FIFO (`entropy_fifo.v`)**
   - Decouples physical entropy accumulation from RISC-V processor read timing, eliminating polling stalls via burst draining over AXI4-Lite.
4. **Hardware SHA-256 Conditioning (`sha256_core.v`)**
   - FIPS 180-4 compliant hardware engine running at **50 MHz** that compresses 512-bit raw entropy blocks into 256-bit conditioned digests, removing sequential correlations and elevating min-entropy to **$H_{\min} \approx 0.999$**.

---

## System Architecture

<p align="center">
  <img src="block_transparent.png" alt="Extended FIGARO TRNG Block Diagram" width="85%">
</p>

### Entropy Source Design
- **8 Mutually Coprime FIGARO Stages (`figaro_stage.v`, `firo.v`, `garo.v`):** Combines Fibonacci and Galois Ring Oscillators with mutually coprime loop lengths across stages (ranging from `5/7` up to `19/21`) to prevent **injection locking** to substrate noise or the system clock.
- **Balanced Compression (`xor_tree.v`):** Combines outputs from all healthy, unmasked oscillator stages before feeding the conditioning pipeline.

### Vivado SoC Block Design

<p align="center">
  <img src="vivado_block_design.png" alt="Vivado Block Design with PicoRV32 and TRNG IP" width="85%">
</p>

---

## RISC-V Integration & CSR Map

The TRNG subsystem connects as an **AXI4-Lite slave** (`csr_wrapper.v`) to the **PicoRV32** RISC-V master in the FPGA Programmable Logic (PL) at base address `0x43C00000` (see [src/fw/trng_csr.h](src/fw/trng_csr.h)).

| Offset | Register | Access | Bitfield Layout & Description |
| :--- | :--- | :---: | :--- |
| `0x00` | `CTRL` | R/W | `[0]` `ENABLE` — Set to `1` to enable ring oscillators and sampling; `0` to clock-gate |
| `0x04` | `STATUS` | RO | `[27]` `data_valid`, `[26:21]` `fifo_count[5:0]`, `[11:4]` `active_stages[7:0]`, `[1:0]` `fsm_state[1:0]` |
| `0x08` | `DATA` | RO | `[15:0]` 16-bit conditioned random word (reading automatically pops the FIFO) |
| `0x0C` | `FAULT` | RO | `[7:0]` Per-stage health failure bitmask (`1` = stage isolated) |
| `0x10` | `RCT_CNT` | RO | `[7:0]` Stage 0 Repetition Count Test counter (debug) |
| `0x14` | `APT_CNT` | RO | `[9:0]` Stage 0 Adaptive Proportion Test counter (debug) |

---

## Hardware Platform & Results

All metrics were measured post-implementation in **Xilinx Vivado** and validated on physical **Digilent ZedBoard (Zynq-7020 XC7Z020)** silicon.

### Resource Utilization (Zynq-7020)

| Resource | TRNG IP Only | Full SoC (incl. PicoRV32) | Available |
| :--- | :---: | :---: | :---: |
| **Slice LUTs** | 4,100 (7.71%) | 12,098 (22.74%) | 53,200 |
| **Flip-Flops** | 2,733 (2.57%) | 12,105 (11.38%) | 106,400 |
| **Block RAM** | 0 | 16 | 140 |
| **DSPs** | 0 | 0 | 220 |

### Power Efficiency

- **TRNG IP Power:** `36 mW` (active) → `33 mW` (sleep via `BUFGCE` clock gating).
- **Controller Overhead:** Running TRNG management firmware on the **PicoRV32** soft-core consumes **`9 mW`** dynamic power compared to **`1,529 mW`** for the ARM Cortex-A9 PS7 — a **>99% reduction** in processor management power overhead.

---

## Security & Statistical Validation

### Standards Compliance (20 MB Hardware Captures)

| Standard | Test / Track | Tool Used | Result | Status |
| :--- | :--- | :--- | :--- | :---: |
| **NIST SP 800-90B** | Non-IID Min-Entropy ($H_{\min}$) | `ea_non_iid` | **$H_{\min} = 0.9997$ / bit** | **PASS** |
| **NIST SP 800-90B** | IID Min-Entropy ($H_{\min}$) | `ea_iid` | **$H_{\min} = 0.99686425$ / bit** | **PASS** |
| **NIST SP 800-22 Rev. 1a** | 15 Statistical Tests (10 Mbit) | STS v2.1.2 (`assess`) | **15 / 15 Passed** | **PASS** |
| **BSI AIS 31 (Proc. A)** | Randomness Tests (T1–T5) | BSI Evaluator v1.0 | **All Passed** | **PASS** |
| **BSI AIS 31 (Proc. B)** | Shannon Entropy ($H_S$) | BSI Evaluator v1.0 | **$H_S = 0.99993788$ / bit** | **PASS** |

* **Cold-Start Physical Baseline:** A 5 MB raw bitstream captured immediately after physical cold power-on yielded $H_{\min} = 0.9378$, confirming intrinsic physical jitter independent of thermal drift.

### Fault-Injection Sweep (Vivado VIO)

| Injected Faults | Active Stages | $H_S$ (AIS-31) | $H_{\min}$ (SP 800-90B) | NIST Check |
| :---: | :---: | :---: | :---: | :---: |
| 0 (Baseline) | 8 / 8 | 1.0000 | 0.9996 | 7/7 PASS |
| 1 | 7 / 8 | 1.0000 | 0.9997 | 7/7 PASS |
| 2 | 6 / 8 | 1.0000 | 0.9996 | 7/7 PASS |
| 3 | 5 / 8 | 1.0000 | 0.9996 | 7/7 PASS |
| **4 (50% Failure)** | **4 / 8** | **0.9997** | **0.9997** | **7/7 PASS** |

---

## Repository Structure

```text
TRNG/
├── src/
│   ├── hdl/                        # Synthesizable Verilog RTL
│   │   ├── trng_top.v              # Top-level TRNG core & FSM
│   │   ├── trng_system.v           # Integrated SoC top wrapper
│   │   ├── figaro_stage.v          # Single FIGARO entropy stage
│   │   ├── firo.v / garo.v         # Fibonacci & Galois ring oscillators
│   │   ├── xor_tree.v              # Stage output compression tree
│   │   ├── health_test.v           # Per-stage NIST RCT & APT monitors
│   │   ├── fault_isolation_ctrl.v  # Dynamic fault masking controller
│   │   ├── power_gate_ctrl.v       # BUFGCE clock-gating FSM
│   │   ├── sha256_core.v           # Hardware FIPS 180-4 SHA-256 conditioner
│   │   ├── entropy_fifo.v          # 32-word synchronous burst FIFO
│   │   ├── csr_wrapper.v           # AXI4-Lite slave CSR interface
│   │   └── picorv32.v              # PicoRV32 RISC-V soft-core
│   ├── fw/                         # Bare-metal RISC-V firmware
│   │   ├── main_riscv.c            # Duty-cycled burst capture & UART TX
│   │   ├── trng_csr.h              # CSR memory map & helper macros
│   │   ├── start.S                 # RISC-V startup assembly
│   │   ├── sections.ld             # Linker script
│   │   └── build_firmware.sh       # GCC build & .mem generation script
│   └── c/
│       └── main.c                  # ARM PS bootstrap / reference firmware
├── tb/
│   └── tb_trng_top.v               # Verilog simulation testbench
├── scripts/                        # Vivado Tcl builds, VIO fault tests & Python analysis
├── SP800-90B_EntropyAssessment/    # NIST SP 800-90B evaluation suite
├── sts-2.1.2/                      # NIST SP 800-22 statistical test suite
├── ais31-testsuite-v1.0/           # BSI AIS 31 test suite
├── ieee_paper.tex                  # IEEE Access paper LaTeX source
└── project_report.tex              # Full Mini Project-I LaTeX report
```

---

## Build & Verification Flow

### 1. Compile RISC-V Firmware
Requires the RISC-V GNU toolchain (`riscv64-unknown-elf-gcc`) and Python 3 (run in Linux/WSL):
```bash
cd src/fw
chmod +x build_firmware.sh
./build_firmware.sh
```
This compiles `start.S` and `main_riscv.c` (`-march=rv32i -mabi=ilp32`) and generates `firmware.elf`, `firmware.bin`, and `firmware.mem` for BRAM initialization.

### 2. Synthesize & Implement FPGA Bitstream
Run the Vivado Tcl scripts in `scripts/` (e.g., `build_riscv.tcl`, `gen_bit.tcl`, `program_board.tcl`) to build the Zynq-7020 bitstream, measure power (`measure_power.tcl`), and run VIO fault injection (`test_faults.tcl`).

### 3. Capture & Run Statistical Suites
- Stream entropy over UART using `scripts/uart_rx.py` (uses `0xAA55AA55` packet sync framing).
- Evaluate bitstreams against **NIST SP 800-90B** (`ea_iid` / `ea_non_iid`), **NIST SP 800-22** (`sts-2.1.2`), and **BSI AIS 31** (`ais31-testsuite-v1.0`).

### 4. Compile Documentation
```powershell
.\tectonic.exe ieee_paper.tex
.\tectonic.exe project_report.tex
```

---

## Engineering Challenges Solved

1. **Injection Locking:** Identical oscillator loop lengths initially coupled through substrate noise and locked onto the 100 MHz clock; resolved by assigning mutually coprime loop lengths across all 8 stages.
2. **AXI Bus Stale Reads:** Polling faster than hardware generation produced 50% adjacent duplicate words (identified via `scripts/check_dups.py`); fixed via strict `FIFO_COUNT` / `data_valid` gating and the 32-word burst FIFO.
3. **UART Framing Drops ("18-Packet Ghost"):** Raw byte drops corrupted packet boundaries during 5 MB captures; fixed with a `0xAA55AA55` sync header in firmware and `uart_rx.py`, achieving a **100% packet acceptance rate (5,141 / 5,141)**.
