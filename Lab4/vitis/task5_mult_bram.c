#include <stdio.h>
#include "platform.h"
#include "xil_printf.h"
#include "xil_io.h"

// Check these in the Vivado Address Editor
#define MULT_BASE_ADDR  0x43C00000
#define BRAM_BASE_ADDR  0x40000000

#define A_REG        (MULT_BASE_ADDR + 0x00)
#define B_REG        (MULT_BASE_ADDR + 0x04)
#define PRODUCT_REG  (MULT_BASE_ADDR + 0x08)

int main()
{
    init_platform();

    xil_printf("ECE 520L Lab 4 - Mario\r\n");
    xil_printf("Multiplying 1x1 to 32x32 and storing in BRAM\r\n\r\n");

    for (int i = 0; i < 32; i++) {
        int num = i + 1;

        Xil_Out32(A_REG, num);
        Xil_Out32(B_REG, num);
        int product = Xil_In32(PRODUCT_REG);

        // each BRAM entry is 4 bytes apart
        Xil_Out32(BRAM_BASE_ADDR + i * 4, product);
    }

    xil_printf("Reading back BRAM:\r\n");
    for (int i = 0; i < 32; i++) {
        int value = Xil_In32(BRAM_BASE_ADDR + i * 4);
        xil_printf("BRAM[%d] = %d x %d = %d\r\n", i, i + 1, i + 1, value);
    }

    cleanup_platform();
    return 0;
}
