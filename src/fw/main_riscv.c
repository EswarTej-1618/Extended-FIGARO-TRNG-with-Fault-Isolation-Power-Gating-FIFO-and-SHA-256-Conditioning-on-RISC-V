#include <stdint.h>
#include "trng_csr.h"

// Zynq PS UART1 is mapped to 0xE0001000.
// Data register is at offset 0x30.
#define UART1_BASE 0xE0001000
#define UART1_FIFO (UART1_BASE + 0x30)
#define UART1_SR   (UART1_BASE + 0x2C)

// UART Status Register Bit 4 is TXFULL
#define UART_SR_TXFULL  (1 << 4)

static inline void uart_send_byte(uint8_t byte) {
    // Wait until TX FIFO is not full
    while (*(volatile uint32_t*)UART1_SR & UART_SR_TXFULL);
    *(volatile uint32_t*)UART1_FIFO = byte;
}

static inline void uart_send_word_little_endian(uint16_t word) {
    uart_send_byte((uint8_t)(word & 0xFF));
    uart_send_byte((uint8_t)((word >> 8) & 0xFF));
}

#define PACKET_WORDS 512

// FIFO BURST PARAMETER FOR PHASE 4C
// We will test 16, 8, 4, and 1 words.
#define SIMULATED_FIFO_DEPTH 16

int main() {
    // Wait for ARM/JTAG debug module to settle
    for (volatile int i = 0; i < 5000000; i++);

    // Send 4-byte sync marker (AA 55 AA 55)
    uart_send_byte(0xAA);
    uart_send_byte(0x55);
    uart_send_byte(0xAA);
    uart_send_byte(0x55);

    // Phase 4c FIFO Burst Sweep Loop
    while (1) {
        // 1. Wake up the TRNG
        trng_enable(1);

        // 2. Wait until the hardware FIFO buffers our simulated depth
        // (This naturally includes the hardware warmup time!)
        uint32_t status;
        while (1) {
            status = trng_get_status();
            if (TRNG_GET_FIFO_COUNT(status) >= SIMULATED_FIFO_DEPTH) break;
        }

        // 3. Put TRNG back to sleep IMMEDIATELY to save power!
        trng_enable(0);

        // 4. Drain our burst of data from the hardware FIFO
        for (int w = 0; w < SIMULATED_FIFO_DEPTH; w++) {
            uint16_t data = trng_get_entropy();
            uart_send_word_little_endian(data);
        }

        // 5. Sleep for a fixed off-time to simulate duty-cycling (e.g. 10,000 cycles)
        // A deeper FIFO amortizes this sleep penalty, boosting throughput!
        for (volatile int i = 0; i < 10000; i++);
    }
    
    return 0;
}
