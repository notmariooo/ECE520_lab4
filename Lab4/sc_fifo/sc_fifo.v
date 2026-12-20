//////////////////////////////////////////////////////////////////////////////////
// Title       : ECE 520/L Lab 3 - BRAM FIFO
// File        : sc_fifo.v
// Description : Parameterized single-clock (common-clock) FIFO.
//               The storage array is written so that Vivado INFERS Block RAM,
//               which keeps WIDTH and DEPTH truly parameterized (an IP core
//               would be locked to the size it was generated with).
//
// Read timing : read_enable sampled on clock edge N
//               -> data_out / valid appear after edge N + READ_LATENCY
//               READ_LATENCY = 1 is the BRAM's own registered output
//               (the "baseline output register" from the handout).
//               Each extra unit of READ_LATENCY adds one pipeline register.
//////////////////////////////////////////////////////////////////////////////////

`timescale 1ns / 1ps

module sc_fifo #(
    parameter WIDTH                  = 16,
    parameter DEPTH                  = 32,  // must be a power of two
    parameter ALMOST_EMPTY_THRESHOLD = 1,
    parameter ALMOST_FULL_THRESHOLD  = 31,
    parameter READ_LATENCY           = 1,   // 1 to 8

    // Derived widths: do not override
    parameter ADDR_WIDTH  = $clog2(DEPTH),
    parameter COUNT_WIDTH = $clog2(DEPTH + 1)
)(
    input  wire                   clk,
    input  wire                   srst,          // synchronous, active high

    input  wire                   write_enable,
    input  wire [WIDTH-1:0]       data_in,
    input  wire                   read_enable,

    output wire [WIDTH-1:0]       data_out,
    output wire                   valid,

    output wire                   full,
    output wire                   almost_full,
    output wire                   almost_empty,
    output wire                   empty,
    output wire [COUNT_WIDTH-1:0] data_count
);

    // ---------------------------------------------------------------
    // 1. Bookkeeping: pointers and word count
    // ---------------------------------------------------------------
    reg [ADDR_WIDTH-1:0]  wr_ptr;
    reg [ADDR_WIDTH-1:0]  rd_ptr;
    reg [COUNT_WIDTH-1:0] count;

    // A request is only "accepted" if it is legal right now.
    // Full + write  -> overflow, ignored.  Empty + read -> underflow, ignored.
    // Both at once while full  -> only the read is accepted (spec 2.5).
    // Both at once while empty -> only the write is accepted (spec 2.5).
    // Those two rules fall out of these two lines automatically.
    wire wr_accept = write_enable && !full;
    wire rd_accept = read_enable  && !empty;

    always @(posedge clk) begin
        if (srst) begin
            wr_ptr <= {ADDR_WIDTH{1'b0}};
            rd_ptr <= {ADDR_WIDTH{1'b0}};
            count  <= {COUNT_WIDTH{1'b0}};
        end else begin
            // DEPTH is a power of two, so the pointers wrap 31 -> 0 by themselves
            if (wr_accept) wr_ptr <= wr_ptr + 1'b1;
            if (rd_accept) rd_ptr <= rd_ptr + 1'b1;

            case ({wr_accept, rd_accept})
                2'b10:   count <= count + 1'b1;  // write only
                2'b01:   count <= count - 1'b1;  // read only
                default: count <= count;         // neither, or both (net zero)
            endcase
        end
    end

    // Status flags are decoded straight from the registered count,
    // so they are glitch-free and do not depend on READ_LATENCY.
    assign full         = (count == DEPTH);
    assign empty        = (count == 0);
    assign almost_full  = (count >= ALMOST_FULL_THRESHOLD);
    assign almost_empty = (count <= ALMOST_EMPTY_THRESHOLD);
    assign data_count   = count;

    // ---------------------------------------------------------------
    // 2. Storage: simple dual-port RAM with a synchronous read.
    //    Write port uses wr_ptr, read port uses rd_ptr, same clock.
    //    The registered read (rd_data <= mem[...] inside a clocked block)
    //    is the pattern Vivado maps onto a RAMB18/RAMB36 primitive.
    // ---------------------------------------------------------------
    (* ram_style = "block" *)
    reg [WIDTH-1:0] mem [0:DEPTH-1];

    reg [WIDTH-1:0] rd_data;   // BRAM output register = latency stage 1
    reg             rd_valid;  // travels alongside rd_data

    always @(posedge clk) begin
        if (wr_accept)
            mem[wr_ptr] <= data_in;
    end

    always @(posedge clk) begin
        if (srst) begin
            rd_data  <= {WIDTH{1'b0}};   // output returns to 0 on reset
            rd_valid <= 1'b0;
        end else begin
            rd_valid <= rd_accept;
            if (rd_accept)
                rd_data <= mem[rd_ptr];  // hold last word otherwise
        end
    end

    // ---------------------------------------------------------------
    // 3. Optional extra pipeline stages (READ_LATENCY - 1 of them).
    //    The BRAM output register above is stage 1. Each extra stage
    //    copies the one before it, so data and valid stay lined up.
    // ---------------------------------------------------------------
    generate
        if (READ_LATENCY == 1) begin : g_no_pipe
            assign data_out = rd_data;
            assign valid    = rd_valid;
        end else begin : g_pipe
            localparam EXTRA = READ_LATENCY - 1;

            reg [WIDTH-1:0] data_pipe  [0:EXTRA-1];
            reg             valid_pipe [0:EXTRA-1];
            integer k;

            always @(posedge clk) begin
                if (srst) begin
                    for (k = 0; k < EXTRA; k = k + 1) begin
                        data_pipe[k]  <= {WIDTH{1'b0}};
                        valid_pipe[k] <= 1'b0;
                    end
                end else begin
                    data_pipe[0]  <= rd_data;
                    valid_pipe[0] <= rd_valid;
                    for (k = 1; k < EXTRA; k = k + 1) begin
                        data_pipe[k]  <= data_pipe[k-1];
                        valid_pipe[k] <= valid_pipe[k-1];
                    end
                end
            end

            assign data_out = data_pipe[EXTRA-1];
            assign valid    = valid_pipe[EXTRA-1];
        end
    endgenerate

    // ---------------------------------------------------------------
    // 4. Parameter sanity checks (simulation only; synthesis ignores these)
    // ---------------------------------------------------------------
    // synthesis translate_off
    initial begin
        if ((1 << ADDR_WIDTH) != DEPTH)
            $display("ERROR: sc_fifo DEPTH (%0d) must be a power of two", DEPTH);
        if (READ_LATENCY < 1 || READ_LATENCY > 8)
            $display("ERROR: sc_fifo READ_LATENCY (%0d) must be 1..8", READ_LATENCY);
    end
    // synthesis translate_on

endmodule
