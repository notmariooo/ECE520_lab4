`timescale 1ns / 1ps

// 16-bit x 16-bit unsigned multiplier with a registered output

module multiplier_16_bit
(
    input clk,
    input rst_n,
    input [15:0] a,
    input [15:0] b,
    output reg [31:0] prod
);

always @(posedge clk) begin
    if (!rst_n)
        prod <= 0;
    else
        prod <= a * b;
end

endmodule
