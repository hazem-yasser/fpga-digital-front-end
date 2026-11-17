`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/05/2025 11:48:33 AM
// Design Name: 
// Module Name: FPGA_top
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module FPGA_top #(
    parameter int DATA_WIDTH = 16
)(
    input  logic                    clk,
    input  logic                    rst_n,
    
    // Configuration
    input  logic [4:0]              cic_rate_i,
    
    // Input Stream
    input  logic                    valid_i,
    input  logic signed [DATA_WIDTH-1:0] data_i,
    
    // Output Stream
    output logic                    valid_o,
    output logic signed [DATA_WIDTH-1:0] data_o
);

    // a clk divider ouput 75 MHz to fix timing violations
    logic clk2 ;
    clk_wiz_0 clk2_inst (
        .clk_in1(clk),
        .reset(~rst_n),
        .clk_out1(clk2)
    );
    
    dfe_top  #(
    .DATA_WIDTH(DATA_WIDTH)
) u1(
        .clk(clk2),
        .*
);
    

endmodule
