# ECE520L Lab 4 Custom AXI-Lite IP

## Overview
This lab involved creating custom AXI4-Lite IP cores in Vivado and connecting them to the Zynq processing system on the Zybo Z7-10. The first part was a 16-bit multiplier IP that stores its results in BRAM through a C program running on the ARM processor. The second part was packaging the FIFO from Lab 3 as an AXI4-Lite IP so it could be controlled from software.

## Design Summary
The multiplier_16_bit module takes two 16-bit unsigned inputs and produces a registered 32-bit unsigned product on each clock edge. It has an active low synchronous reset that clears the product to 0. The module was packaged as a custom AXI4-Lite IP named mult_16_bit. Register 0 at offset 0x00 holds input A, register 1 at offset 0x04 holds input B, and offset 0x08 is a read-only register that returns the product.

The block design includes the Zynq processing system, the mult_16_bit IP at 0x43C0_0000, the sc_fifo_axi IP at 0x43C1_0000, and an AXI BRAM Controller with a Block Memory Generator at 0x4000_0000.

![Block design]<img width="1920" height="1080" alt="lab4_block_design" src="https://github.com/user-attachments/assets/856db00c-8859-48b3-8ff5-9921134476b2" />


For Task 5, the C program writes the values 1 through 32 into both multiplier inputs, reads back each product, and stores it in BRAM at BRAM_BASE_ADDR + (i * 4). After all 32 operations, the program reads the BRAM back and prints each result to the serial terminal.

For Task 6, the sc_fifo module from Lab 3 was instantiated inside a new AXI4-Lite IP named sc_fifo_axi with 16 registers. The AXI clock drives the FIFO clock, and the active low AXI reset is inverted and combined with a software reset to make the active high FIFO reset. Writing to the reset, write data, and read request registers creates single clock pulses so each write only performs one FIFO operation. Since the FIFO output is delayed by READ_LATENCY, a read valid bit is set when the data comes out and cleared on the next read request, so the software knows when the read data register is ready. The read registers include a revision register, the read data, a status register with the full, empty, almost full, almost empty, and read valid flags, the data count, and the FIFO configuration and thresholds.

## Verification and Results
The multiplier was simulated first with a testbench that multiplies the values 1 through 32 by themselves and checks every product, plus the largest case of 0xFFFF x 0xFFFF = 0xFFFE0001. The simulation finished with 0 errors.

![Multiplier simulation]<img width="1920" height="1080" alt="lab4_multiplier_sim (1)" src="https://github.com/user-attachments/assets/bb45eb58-50bd-4fa0-b32f-2fe909f4bdad" />


For Task 5, the bitstream was generated, the hardware was exported to Vitis, and the program was run on the Zybo Z7-10 board. The serial terminal at 115200 baud printed all 32 BRAM entries, from 1 x 1 = 1 to 32 x 32 = 1024, and every product was correct.

![Task 5 serial terminal output]<img width="1920" height="1080" alt="lab4_task5_serial_output (1)" src="https://github.com/user-attachments/assets/e764c19e-ef70-4044-a9c3-245732bc8be0" />


For Task 6, the sc_fifo_axi IP was added to the block design, the design passed validation, and the bitstream was generated successfully.

![Bitstream generation completed]<img width="1920" height="1080" alt="lab4_bitstream_complete" src="https://github.com/user-attachments/assets/180a5370-6f36-4a76-8353-31b4cd0b352b" />

The updated hardware was exported to Vitis and a FIFO test application was built for it. The program reads the revision, configuration, and threshold registers, writes two values and reads them back, attempts a read while the FIFO is empty, tests the software reset, and fills the FIFO to 32 entries with an overflow attempt before reading all 32 values back and checking them. The application compiled and built with no errors.

![FIFO test application build]<img width="1920" height="1080" alt="lab4_fifo_app_build" src="https://github.com/user-attachments/assets/54ffa915-a705-4b83-836a-ee794d49e45a" />

## Known Issues or Limitations
Task 5 works as intended on hardware.

The first attempt at Task 6 failed synthesis with "module 'sc_fifo' not found" because sc_fifo.v was not included in the packaged IP's synthesis file group. This was fixed by merging the file group changes in the IP Packager, re-packaging the IP, and upgrading it in the block design. After that, the bitstream generated successfully.

The Task 6 test program was built but not run on the board, because the Zybo Z7-10 was no longer available. The hardware and software are ready to run once the board is available.

## References
ECE 520/L Lab 4 - Custom AXI-Lite IP Manual.
Claude

