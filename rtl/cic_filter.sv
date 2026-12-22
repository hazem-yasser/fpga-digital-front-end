`timescale 1ns / 1ps

module cic_filter #(
    parameter int DATA_WIDTH = 16
)(
    input  logic                    clk,
    input  logic                    rst_n,
    input  logic [4:0]              rate_i,
    input  logic                    valid_i,
    input  logic signed [DATA_WIDTH-1:0] data_i,
    
    output logic                    valid_o,
    output logic signed [DATA_WIDTH-1:0] data_o
);

    localparam int INTERNAL_WIDTH = 36;
    localparam int STAGES = 5;

    // =========================================================================
    // 1. Integrators
    // =========================================================================
    logic signed [INTERNAL_WIDTH-1:0] int_in;
    logic signed [INTERNAL_WIDTH-1:0] integrators [0:STAGES-1];
    
    assign int_in = {{ (INTERNAL_WIDTH-DATA_WIDTH){data_i[DATA_WIDTH-1]} }, data_i};

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < STAGES; i++) integrators[i] <= '0;
        end else if (valid_i) begin
            integrators[0] <= integrators[0] + int_in;
            for (int i = 1; i < STAGES; i++) begin
                integrators[i] <= integrators[i] + integrators[i-1];
            end
        end
    end

    // =========================================================================
    // 2. Decimator Control
    // =========================================================================
    logic [4:0] count;
    logic       comb_pulse;
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= 0;
            comb_pulse <= 0;
        end else if (valid_i) begin
            if (rate_i > 1) begin
                if (count == rate_i - 1) begin
                    count <= 0;
                    comb_pulse <= 1;
                end else begin
                    count <= count + 1;
                    comb_pulse <= 0;
                end
            end else begin
                comb_pulse <= 0;
                count <= 0;
            end
        end else begin
            comb_pulse <= 0;
        end
    end

    // =========================================================================
    // 3. Combs
    // =========================================================================
    logic signed [INTERNAL_WIDTH-1:0] comb_in;
    logic signed [INTERNAL_WIDTH-1:0] combs [0:STAGES-1];
    logic signed [INTERNAL_WIDTH-1:0] comb_delays [0:STAGES-1];
    logic       valid_decim_reg;

    assign comb_in = integrators[STAGES-1];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < STAGES; i++) begin
                combs[i] <= '0;
                comb_delays[i] <= '0;
            end
            valid_decim_reg <= 0;
        end else if (comb_pulse) begin
            combs[0]       <= comb_in - comb_delays[0];
            comb_delays[0] <= comb_in;
            for (int i = 1; i < STAGES; i++) begin
                combs[i]       <= combs[i-1] - comb_delays[i];
                comb_delays[i] <= combs[i-1];
            end
            valid_decim_reg <= 1;
        end else begin
            valid_decim_reg <= 0;
        end
    end

    // =========================================================================
    // 4. Output Scaling & Muxing
    // =========================================================================
    logic signed [INTERNAL_WIDTH-1:0] scaled_data;
    // Helper wire for slicing to avoid Icarus "constant select" errors
    logic signed [DATA_WIDTH-1:0]     scaled_sliced;
    logic [4:0] shift_amount;

    always_comb begin
        case (rate_i)
            5'd2:    shift_amount = 5;
            5'd4:    shift_amount = 10;
            5'd8:    shift_amount = 15;
            5'd16:   shift_amount = 20;
            default: shift_amount = 0;
        endcase
    end
    
    assign scaled_data = combs[STAGES-1] >>> shift_amount;
    assign scaled_sliced = scaled_data[DATA_WIDTH-1:0];

    always_comb begin
        if (rate_i <= 1) begin
            // Bypass Mode
            valid_o = valid_i;
            data_o  = data_i;
        end else begin
            // Decimation Mode
            valid_o = valid_decim_reg;
            
            // Saturation Logic
            if (scaled_data > 32767)       data_o = 32767;
            else if (scaled_data < -32768) data_o = -32768;
            else                           data_o = scaled_sliced;
        end
    end

endmodule


