#include <stdio.h>
#include <string.h>
#include "xparameters.h"
#include "xil_printf.h"
#include "xil_io.h"
#include "xuartps_hw.h"
#include "xuartps.h"

// TRNG Memory Map
#define TRNG_BASE_ADDR   0x43C00000
#define TRNG_CTRL_REG    (TRNG_BASE_ADDR + 0x00)
#define TRNG_STATUS_REG  (TRNG_BASE_ADDR + 0x04)
#define TRNG_DATA_REG    (TRNG_BASE_ADDR + 0x08)
#define TRNG_FAULT_REG   (TRNG_BASE_ADDR + 0x0C)

#define PACKET_WORDS 512  // 512 words = 1024 bytes
#define TIMEOUT_CYCLES 50000000 // 50 million cycles timeout (~75ms on 666MHz CPU)

// Correct bit mappings based on csr_wrapper.v 32-bit truncation:
// [30]    = data_valid
// [29:24] = fifo_count (6 bits)
// [11:4]  = active_stages (8 bits)
// [1:0]   = fsm_state (2 bits)
#define STATUS_DATA_VALID_BIT 30
#define STATUS_FIFO_COUNT_SHIFT 24
#define STATUS_FIFO_COUNT_MASK 0x3F
#define STATUS_ACTIVE_STAGES_SHIFT 4
#define STATUS_ACTIVE_STAGES_MASK 0xFF
#define STATUS_FSM_STATE_SHIFT 0
#define STATUS_FSM_STATE_MASK 0x03

void send_byte(u8 byte) {
    XUartPs_SendByte(XPAR_XUARTPS_0_BASEADDR, byte);
}

void send_word_little_endian(u16 word) {
    send_byte((u8)(word & 0xFF));
    send_byte((u8)((word >> 8) & 0xFF));
}

void print_timeout_msg(u32 status) {
    char msg[128];
    u32 fifo_count = (status >> STATUS_FIFO_COUNT_SHIFT) & STATUS_FIFO_COUNT_MASK;
    u32 fsm_state = (status >> STATUS_FSM_STATE_SHIFT) & STATUS_FSM_STATE_MASK;
    u32 data_valid = (status >> STATUS_DATA_VALID_BIT) & 0x01;
    u8 mask = (status >> STATUS_ACTIVE_STAGES_SHIFT) & STATUS_ACTIVE_STAGES_MASK;
    
    snprintf(msg, sizeof(msg), "\r\nTIMEOUT! FSM=%lu, Valid=%lu, FIFO=%lu, Mask=0x%02X, Reg=0x%08lX\r\n", 
             fsm_state, data_valid, fifo_count, mask, status);
    
    // Raw blocking send to bypass xil_printf buffers
    for (int k = 0; msg[k] != '\0'; k++) {
        send_byte(msg[k]);
    }
}

int main() {
    xil_printf("\r\n========================================\r\n");
    xil_printf("TRNG Booting with Correct Bitmasks...\r\n");
    xil_printf("========================================\r\n");

    // 1. Initialize TRNG
    Xil_Out32(TRNG_CTRL_REG, 1); // ENABLE = 1
    
    // 2. Perform Live Status Check
    u32 initial_status = Xil_In32(TRNG_STATUS_REG);
    xil_printf("\r\nTRNG Live Check\r\n");
    xil_printf("STATUS Reg: 0x%08lX\r\n", initial_status);
    u8 active_stages = (initial_status >> STATUS_ACTIVE_STAGES_SHIFT) & STATUS_ACTIVE_STAGES_MASK;
    int count = 0;
    for(int i=0; i<8; i++) {
        if (active_stages & (1<<i)) count++;
    }
    xil_printf("Active Stages: %d / 8\r\n", count);
    xil_printf("========================================\r\n");
    xil_printf("Starting High-Speed UART Dump...\r\n");
    
    // 3. Fast Polling Loop
    while (1) {
        for (int i = 0; i < PACKET_WORDS; i++) {
            u32 current_status;
            u8 mask;
            u32 timeout = 0;
            
            // Wait until data is valid (bit 30 of STATUS)
            while (1) {
                current_status = Xil_In32(TRNG_STATUS_REG);
                mask = (current_status >> STATUS_ACTIVE_STAGES_SHIFT) & STATUS_ACTIVE_STAGES_MASK;
                
                if (++timeout > TIMEOUT_CYCLES) {
                    print_timeout_msg(current_status);
                    while(1); // Halt
                }
                
                if (mask == 0) continue; // Keep spinning if all stages dead (safeguarded by timeout)
                if ((current_status >> STATUS_DATA_VALID_BIT) & 1) break; // Data is valid!
            }
            
            // Read TRNG Data
            u16 data = (u16)Xil_In32(TRNG_DATA_REG);
            
            // Send Data (2 bytes)
            send_word_little_endian(data);
        }
    }
    
    return 0;
}
