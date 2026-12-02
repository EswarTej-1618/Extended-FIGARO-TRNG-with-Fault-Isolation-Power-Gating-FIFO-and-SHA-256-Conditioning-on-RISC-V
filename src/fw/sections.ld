/* sections.ld */
MEMORY
{
    /* 64KB BRAM mapped at 0x40000000 */
    BRAM (rwx) : ORIGIN = 0x40000000, LENGTH = 0x10000
}

SECTIONS
{
    .text :
    {
        *(.text)
        *(.text.*)
        *(.rodata)
        *(.rodata.*)
    } > BRAM

    .data :
    {
        *(.data)
        *(.data.*)
        *(.sdata)
        *(.sdata.*)
    } > BRAM

    .bss :
    {
        _sbss = .;
        *(.bss)
        *(.bss.*)
        *(.sbss)
        *(.sbss.*)
        *(COMMON)
        _ebss = .;
    } > BRAM
}
