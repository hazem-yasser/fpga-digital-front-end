`timescale 1ns / 1ps

// ====================================================================
// Project: Digital Front-End (DFE) with Multi-Tone DDS on DE10-Standard
// Module : de10_top
// Description:
//   Top-level FPGA wrapper interfacing the DFE filter chain with an
//   on-chip synthesizable DDS stimulus generator.
//
// Switches:
//   SW[3:0] - CIC Decimation Rate (0: Bypass, 1: /2, 2: /4, 4: /8, 8: /16)
//   SW[4]   - Enable 2.4 MHz notch interference tone
//   SW[5]   - Enable 1.0 MHz single test tone (overrides multi-tone)
//   SW[6]   - Enable Nyquist noise injection
//
// Pushbuttons:
//   KEY[0]  - Active-low system reset
//
// LEDs:
//   LEDR[0]   - XOR output anchor
//   LEDR[1]   - 9 MSPS input activity heartbeat
//   LEDR[2]   - Output valid heartbeat
//   LEDR[3]   - Reset state (ON when ready)
//   LEDR[7:4] - CIC decimation rate indicators
//   LEDR[8]   - Notch tone active
//   LEDR[9]   - Noise active
// ====================================================================

module de10_top #(
    parameter int CLK_FREQ_HZ = 50_000_000
)(
    input  logic       CLOCK_50,
    input  logic [0:0] KEY,      // KEY[0] = Active-low pushbutton reset
    input  logic [6:0] SW,       // Slide switches
    output logic [9:0] LEDR      // Status and heartbeat LEDs
);

    // ----------------------------------------------------------------
    // 1. Reset Synchronizer
    // ----------------------------------------------------------------
    logic [1:0] rst_sync;
    logic       rst_n;

    always_ff @(posedge CLOCK_50 or negedge KEY[0]) begin
        if (!KEY[0]) begin
            rst_sync <= 2'b00;
        end else begin
            rst_sync <= {rst_sync[0], 1'b1};
        end
    end

    assign rst_n = rst_sync[1];

    // ----------------------------------------------------------------
    // 2. Probing Signals (kept for Signal Tap / ILA)
    // ----------------------------------------------------------------
    (* keep = "true" *) logic               sample_ce;
    (* keep = "true" *) logic signed [15:0] stimulus_data;
    (* keep = "true" *) logic [4:0]         cic_rate;
    (* keep = "true" *) logic               dfe_valid_o;
    (* keep = "true" *) logic signed [15:0] dfe_data_o;

    // ----------------------------------------------------------------
    // 3. On-Chip DDS Stimulus Generator (9 MSPS emulated ADC samples)
    // ----------------------------------------------------------------
    dfe_stimulus_dds #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .DATA_WIDTH  (16)
    ) u_stimulus_dds (
        .clk            (CLOCK_50),
        .rst_n          (rst_n),
        .enable         (1'b1),
        .notch_en       (SW[4]),
        .single_tone_en (SW[5]),
        .noise_en       (SW[6]),
        .sample_valid_o (sample_ce),
        .sample_data_o  (stimulus_data)
    );

    // ----------------------------------------------------------------
    // 4. CIC Decimation Rate Selection (Priority Encoding)
    // ----------------------------------------------------------------
    always_comb begin
        casez (SW[3:0])
            4'b1???: cic_rate = 5'd16; // SW[3]=1 -> Decimate /16 (375 kHz)
            4'b01??: cic_rate = 5'd8;  // SW[2]=1 -> Decimate /8  (750 kHz)
            4'b001?: cic_rate = 5'd4;  // SW[1]=1 -> Decimate /4  (1.50 MSPS)
            4'b0001: cic_rate = 5'd2;  // SW[0]=1 -> Decimate /2  (3.00 MSPS)
            default: cic_rate = 5'd1;  // All 0   -> Bypass mode  (6.00 MSPS)
        endcase
    end

    // ----------------------------------------------------------------
    // 5. DFE Core Instance (Resampler -> Notch Filter -> CIC Filter)
    // ----------------------------------------------------------------
    dfe_top #(
        .DATA_WIDTH (16)
    ) u_dfe (
        .clk        (CLOCK_50),
        .rst_n      (rst_n),
        .cic_rate_i (cic_rate),
        .valid_i    (sample_ce),
        .data_i     (stimulus_data),
        .valid_o    (dfe_valid_o),
        .data_o     (dfe_data_o)
    );

    // ----------------------------------------------------------------
    // 6. Signal Tap Logic Analyzer IP Core (IP Catalog Instantiation)
    // ----------------------------------------------------------------
    // Total Bus Width: 39 bits
    //   [15:0]  : stimulus_data (ADC emulation tone)
    //   [31:16] : dfe_data_o    (Filtered output tone)
    //   [36:32] : cic_rate      (Decimation mode setting)
    //   [37]    : sample_ce     (Input 9 MSPS strobe)
    //   [38]    : dfe_valid_o   (Output valid strobe)
    wire [38:0] stp_data_bus;
    assign stp_data_bus = {
        dfe_valid_o,    // [38]
        sample_ce,      // [37]
        cic_rate,       // [36:32]
        dfe_data_o,     // [31:16]
        stimulus_data   // [15:0]
    };

    stp_ila u_signaltap (
        .acq_clk        (CLOCK_50),
        .acq_data_in    (stp_data_bus),
        .acq_trigger_in (sample_ce) // Trigger acquisition when sample_ce pulses
    );

    // ----------------------------------------------------------------
    // 7. Activity Heartbeats & Board LEDs
    // ----------------------------------------------------------------
    logic [22:0] in_cnt;
    logic [21:0] out_cnt;

    always_ff @(posedge CLOCK_50 or negedge rst_n) begin
        if (!rst_n) begin
            in_cnt  <= '0;
            out_cnt <= '0;
        end else begin
            if (sample_ce)   in_cnt  <= in_cnt + 1'b1;
            if (dfe_valid_o) out_cnt <= out_cnt + 1'b1;
        end
    end

    // LED status mapping
    assign LEDR[0] = ^dfe_data_o ^ dfe_valid_o; // XOR anchor prevents trimming unused outputs
    assign LEDR[1] = in_cnt[22];                // 9 MSPS input heartbeat (~1 Hz blink)
    assign LEDR[2] = out_cnt[21];               // DFE output valid heartbeat
    assign LEDR[3] = rst_n;                     // Solid ON when not in reset
    assign LEDR[4] = (cic_rate == 5'd2);        // Decimate /2 active
    assign LEDR[5] = (cic_rate == 5'd4);        // Decimate /4 active
    assign LEDR[6] = (cic_rate == 5'd8);        // Decimate /8 active
    assign LEDR[7] = (cic_rate == 5'd16);       // Decimate /16 active
    assign LEDR[8] = SW[4];                     // Notch filter active indicator
    assign LEDR[9] = SW[6];                     // High-frequency noise active indicator

endmodule

// ====================================================================
// Simulation Stub for Third-Party Simulators (iverilog / ModelSim)
// When compiling in Quartus, Quartus defines SYNTHESIS and compiles
// the real IP core generated in 'stp_ila/synthesis/stp_ila.v'.
// ====================================================================
`ifndef ALTERA_RESERVED_QIS
module stp_ila (
    input  logic        acq_clk,
    input  logic [38:0] acq_data_in,
    input  logic [0:0]  acq_trigger_in
);
    // Simulation stub - does not consume FPGA resources
endmodule
`endif
