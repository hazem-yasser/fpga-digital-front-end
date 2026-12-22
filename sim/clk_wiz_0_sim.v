// Simulation stand-in for the Vivado Clocking Wizard IP (100 MHz in, 50 MHz out).
// Vivado builds use the real clk_wiz_0 IP instead of this file.
`timescale 1ns / 1ps
module clk_wiz_0 (
    input  wire clk_in1,
    output reg  clk_out1 = 1'b0,
    output reg  locked   = 1'b0
);
    always @(posedge clk_in1) clk_out1 <= ~clk_out1;
    initial #500 locked = 1'b1;
endmodule
