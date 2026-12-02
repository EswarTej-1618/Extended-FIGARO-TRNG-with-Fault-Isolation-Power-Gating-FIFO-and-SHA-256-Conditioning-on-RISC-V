#ifndef TRNG_CSR_H
#define TRNG_CSR_H

#include <stdint.h>

// PicoRV32 RISC-V firmware interface for TRNG CSRs
// CSR Base Address as mapped in Vivado (0x43C00000)
#define TRNG_CSR_BASE 0x43C00000

// Register Offsets (matching csr_wrapper.v)
#define TRNG_REG_CTRL   0x00
#define TRNG_REG_STATUS 0x04
#define TRNG_REG_DATA   0x08
#define TRNG_REG_FAULT  0x0C

// Memory mapped register access
static inline uint32_t trng_read_reg(uint32_t offset) {
    return *(volatile uint32_t*)(TRNG_CSR_BASE + offset);
}

static inline void trng_write_reg(uint32_t offset, uint32_t val) {
    *(volatile uint32_t*)(TRNG_CSR_BASE + offset) = val;
}

// Higher-level accessors for RISC-V Firmware
static inline void trng_enable(int enable) {
    trng_write_reg(TRNG_REG_CTRL, enable ? 1 : 0);
}

static inline uint32_t trng_get_status() {
    return trng_read_reg(TRNG_REG_STATUS);
}

static inline uint16_t trng_get_entropy() {
    // Reading this register automatically pops the FIFO
    return (uint16_t)(trng_read_reg(TRNG_REG_DATA) & 0xFFFF);
}

static inline uint8_t trng_get_fault_stages() {
    return (uint8_t)(trng_read_reg(TRNG_REG_FAULT) & 0xFF);
}

// STATUS Bitfield extractors
#define TRNG_GET_FSM_STATE(status)     ((uint8_t)((status) & 0x03))
#define TRNG_GET_ACTIVE_STAGES(status) ((uint8_t)(((status) >> 4) & 0xFF))
#define TRNG_GET_FIFO_COUNT(status)    ((uint8_t)(((status) >> 21) & 0x3F))
#define TRNG_GET_DATA_VALID(status)    ((uint8_t)(((status) >> 27) & 0x01))

// Wait for data helper
static inline void trng_wait_ready() {
    while (TRNG_GET_FIFO_COUNT(trng_get_status()) == 0);
}

#endif // TRNG_CSR_H
