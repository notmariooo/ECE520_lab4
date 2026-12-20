`timescale 1ns / 1ps

module tb_multiplier_16_bit;

reg clk = 0;
reg rst_n = 0;
reg [15:0] a = 0;
reg [15:0] b = 0;
wire [31:0] prod;

reg [31:0] expected;
integer i;
integer errors = 0;

multiplier_16_bit uut (
    .clk(clk),
    .rst_n(rst_n),
    .a(a),
    .b(b),
    .prod(prod)
);

// 125 MHz clock
always #4 clk = ~clk;

initial begin
    // hold reset for a few clocks
    repeat (3) @(posedge clk);
    rst_n = 1;

    // 32 pairs, new inputs every clock
    for (i = 1; i <= 32; i = i + 1) begin
        @(negedge clk);
        a = i;
        b = i;
        expected = i * i;

        @(posedge clk);
        #1;
        if (prod !== expected) begin
            $display("FAIL: %0d x %0d = %0d, expected %0d", a, b, prod, expected);
            errors = errors + 1;
        end
    end

    // largest possible product
    @(negedge clk);
    a = 16'hFFFF;
    b = 16'hFFFF;
    @(posedge clk);
    #1;
    if (prod !== 32'hFFFE0001) begin
        $display("FAIL: FFFF x FFFF = %h", prod);
        errors = errors + 1;
    end

    if (errors == 0)
        $display("ALL TESTS PASSED");
    else
        $display("%0d TESTS FAILED", errors);

    $finish;
end

endmodule
