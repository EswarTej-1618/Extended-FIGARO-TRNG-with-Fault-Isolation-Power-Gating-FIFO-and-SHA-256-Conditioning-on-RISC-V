/* start.S */
.section .text
.global _start
_start:
    /* Set up stack pointer to end of 64KB BRAM at 0x40000000 */
    li sp, 0x40010000
    
    /* Zero the BSS segment */
    la a0, _sbss
    la a1, _ebss
    bge a0, a1, 2f
1:
    sw zero, 0(a0)
    addi a0, a0, 4
    blt a0, a1, 1b
2:
    /* Call main */
    call main
    
    /* Loop forever if main returns */
3:
    j 3b
