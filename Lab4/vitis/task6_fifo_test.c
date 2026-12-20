#include <stdio.h>
#include "platform.h"
#include "xil_printf.h"
#include "xil_io.h"

// Check this in the Vivado Address Editor
#define FIFO_BASE_ADDR  0x43C10000

#define FPGA_REV_REG    (FIFO_BASE_ADDR + 0x00)
#define FIFO_RST_REG    (FIFO_BASE_ADDR + 0x04)
#define WR_DATA_REG     (FIFO_BASE_ADDR + 0x08)
#define RD_REQ_REG      (FIFO_BASE_ADDR + 0x0C)
#define RD_DATA_REG     (FIFO_BASE_ADDR + 0x10)
#define STATUS_REG      (FIFO_BASE_ADDR + 0x14)
#define DATA_COUNT_REG  (FIFO_BASE_ADDR + 0x18)
#define CONFIG_REG      (FIFO_BASE_ADDR + 0x1C)
#define THRESHOLD_REG   (FIFO_BASE_ADDR + 0x20)

#define RD_VALID_BIT    0x10

void print_status()
{
    int status = Xil_In32(STATUS_REG);
    xil_printf("  status = 0x%02x, count = %d\r\n", status, Xil_In32(DATA_COUNT_REG));
}

// returns 1 if a word was read, 0 if the FIFO was empty
int fifo_read(int *data)
{
    Xil_Out32(RD_REQ_REG, 1);

    // wait for RD_VALID, give up after a while if the FIFO is empty
    for (int tries = 0; tries < 100; tries++) {
        if (Xil_In32(STATUS_REG) & RD_VALID_BIT) {
            *data = Xil_In32(RD_DATA_REG);
            return 1;
        }
    }
    return 0;
}

int main()
{
    int data;

    init_platform();

    xil_printf("ECE 520L Lab 4 FIFO Test - Mario\r\n\r\n");

    xil_printf("FPGA_REV  = 0x%08x\r\n", Xil_In32(FPGA_REV_REG));
    xil_printf("CONFIG    = 0x%08x\r\n", Xil_In32(CONFIG_REG));
    xil_printf("THRESHOLD = 0x%08x\r\n\r\n", Xil_In32(THRESHOLD_REG));

    // Test 1: write two values and read them back
    xil_printf("Test 1: write 0xFAFA and 0x1111, read them back\r\n");
    Xil_Out32(FIFO_RST_REG, 1);
    Xil_Out32(WR_DATA_REG, 0xFAFA);
    Xil_Out32(WR_DATA_REG, 0x1111);
    print_status();
    if (fifo_read(&data)) xil_printf("  read 0x%04x\r\n", data);
    if (fifo_read(&data)) xil_printf("  read 0x%04x\r\n", data);
    print_status();

    // Test 2: read when the FIFO is empty
    xil_printf("\r\nTest 2: read when empty\r\n");
    if (fifo_read(&data))
        xil_printf("  got data, this should not happen\r\n");
    else
        xil_printf("  no data, RD_VALID stayed 0\r\n");

    // Test 3: software reset
    xil_printf("\r\nTest 3: reset with data in the FIFO\r\n");
    Xil_Out32(WR_DATA_REG, 0x2222);
    Xil_Out32(WR_DATA_REG, 0x1234);
    print_status();
    Xil_Out32(FIFO_RST_REG, 1);
    xil_printf("  after reset:\r\n");
    print_status();

    // Test 4: fill it up, then empty it
    xil_printf("\r\nTest 4: write 32 values until full\r\n");
    for (int i = 0; i < 32; i++)
        Xil_Out32(WR_DATA_REG, i);
    print_status();

    xil_printf("  extra write while full:\r\n");
    Xil_Out32(WR_DATA_REG, 0xBEEF);
    print_status();

    xil_printf("  reading all 32 values:\r\n");
    int errors = 0;
    for (int i = 0; i < 32; i++) {
        fifo_read(&data);
        if (data != i) errors++;
    }
    xil_printf("  %d values wrong\r\n", errors);
    print_status();

    xil_printf("\r\nDone\r\n");

    cleanup_platform();
    return 0;
}
