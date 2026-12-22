`timescale 1ns / 1ps

module dfe_top #(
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

    // =========================================================================
    // 1. Input Pipeline Registers (CRITICAL FOR TIMING)
    //    Isolates IO Pins from the heavy fanout of the filters.
    // =========================================================================
    logic signed [DATA_WIDTH-1:0] r_data_i;
    logic                         r_valid_i;
    logic [4:0]                   r_cic_rate;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            r_data_i   <= 0;
            r_valid_i  <= 0;
            r_cic_rate <= 1;
        end else begin
            r_data_i   <= data_i;
            r_valid_i  <= valid_i;
            r_cic_rate <= cic_rate_i;
        end
    end

    // =========================================================================
    // Interconnect Signals (Marked keep for Signal Tap / ILA visibility)
    // =========================================================================
    (* keep = "true" *) logic signed [DATA_WIDTH-1:0] w_resamp_data;
    (* keep = "true" *) logic                         w_resamp_valid;
    (* keep = "true" *) logic signed [DATA_WIDTH-1:0] w_notch_data;
    (* keep = "true" *) logic                         w_notch_valid;
    
    // Internal Output Signals
    (* keep = "true" *) logic signed [DATA_WIDTH-1:0] w_final_data;
    (* keep = "true" *) logic                         w_final_valid;

    // =========================================================================
    // Stage 1: Polyphase Resampler
    // =========================================================================
    polyphase_resampler u_stage1_resampler (
        .clk        (clk),
        .rst_n      (rst_n),
        .i_valid    (r_valid_i),  // Connect to Pipelined Register
        .i_data     (r_data_i),   // Connect to Pipelined Register
        .o_valid    (w_resamp_valid),
        .o_data     (w_resamp_data)
    );

    // =========================================================================
    // Stage 2: Notch Filter
    // =========================================================================
    notch_filter #(
        .DATA_WIDTH (DATA_WIDTH)
    ) u_stage2_notch (
        .clk        (clk),
        .rst_n      (rst_n),
        .valid_i    (w_resamp_valid),
        .data_i     (w_resamp_data),
        .valid_o    (w_notch_valid),
        .data_o     (w_notch_data)
    );

    // =========================================================================
    // Stage 3: CIC Filter
    // =========================================================================
    cic_filter #(
        .DATA_WIDTH (DATA_WIDTH)
    ) u_stage3_cic (
        .clk        (clk),
        .rst_n      (rst_n),
        .rate_i     (r_cic_rate), // Connect to Pipelined Register
        .valid_i    (w_notch_valid),
        .data_i     (w_notch_data),
        .valid_o    (w_final_valid),
        .data_o     (w_final_data)
    );

    // =========================================================================
    // 2. Output Pipeline Registers
    //    Improves timing for signals leaving the chip to PMODs/LEDs
    // =========================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_o <= 0;
            data_o  <= 0;
        end else begin
            valid_o <= w_final_valid;
            data_o  <= w_final_data;
        end
    end

endmodule


