`timescale 1ns / 1ps

// ====================================================================
// Project: Digital Front-End (DFE) with Multi-Tone DDS on ZedBoard
// Module : zed_top
// Target : Digilent ZedBoard (Xilinx Zynq-7000 XC7Z020-CLG484-1)
// Description:
//   Top-level FPGA wrapper interfacing the DFE filter chain with an
//   on-chip synthesizable DDS stimulus generator.
//
// Clocks & Resets:
//   CLOCK_100 (Pin Y9)  : 100 MHz oscillator -> clk_wiz_0 -> 50 MHz CLOCK_50
//   BTNC      (Pin P16) : Active-HIGH Pushbutton Reset
//
// Switches:
//   SW[3:0] : CIC Decimation Rate (0: Bypass, 1: /2, 2: /4, 4: /8, 8: /16)
//   SW[4]   : Enable 2.4 MHz notch interference tone
//   SW[5]   : Enable 1.0 MHz single test tone (overrides multi-tone)
//   SW[6]   : Enable Nyquist noise injection
//
// LEDs (LD0..LD7):
//   LEDR[0] : XOR output anchor (^dfe_data_o ^ dfe_valid_o)
//   LEDR[1] : 9 MSPS input activity heartbeat (~1.07 Hz blink)
//   LEDR[2] : Output valid heartbeat
//   LEDR[3] : Reset state (Solid ON when ready)
//   LEDR[4] : CIC Decimate /2 active (3.0 MSPS)
//   LEDR[5] : CIC Decimate /4 active (1.5 MSPS)
//   LEDR[6] : CIC Decimate /8 active (750 kHz)
//   LEDR[7] : CIC Decimate /16 active (375 kHz)
// ====================================================================

module zed_top #(
    parameter int CLK_FREQ_HZ = 50_000_000
)(
    input  logic       CLOCK_100,
    input  logic       BTNC,      // Active-HIGH pushbutton reset
    input  logic [6:0] SW,        // Slide switches
    output logic [7:0] LEDR       // Status and heartbeat LEDs
);

    // ----------------------------------------------------------------
    // 1. Clock Generation (100 MHz -> 50 MHz via MMCM)
    // ----------------------------------------------------------------
    wire CLOCK_50;
    wire pll_locked;

    clk_wiz_0 u_clk (
        .clk_in1  (CLOCK_100),
        .clk_out1 (CLOCK_50),
        .locked   (pll_locked)
    );

    // ----------------------------------------------------------------
    // 2. Reset Synchronizer (Active-HIGH input -> Active-LOW internal)
    // ----------------------------------------------------------------
    logic [1:0] rst_sync;
    logic       rst_n;

    always_ff @(posedge CLOCK_50 or posedge BTNC) begin
        if (BTNC) begin
            rst_sync <= 2'b00;
        end else if (!pll_locked) begin
            rst_sync <= 2'b00;
        end else begin
            rst_sync <= {rst_sync[0], 1'b1};
        end
    end

    assign rst_n = rst_sync[1];

    // ----------------------------------------------------------------
    // 3. Probing Signals (marked keep for Xilinx ILA core)
    // ----------------------------------------------------------------
    (* keep = "true" *) logic               sample_ce;
    (* keep = "true" *) logic signed [15:0] stimulus_data;
    (* keep = "true" *) logic [4:0]         cic_rate;
    (* keep = "true" *) logic               dfe_valid_o;
    (* keep = "true" *) logic signed [15:0] dfe_data_o;

    // ----------------------------------------------------------------
    // 4. On-Chip DDS Stimulus Generator (9 MSPS ADC Emulation)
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
    // 5. CIC Decimation Rate Selection (Priority Encoding)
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
    // 6. DFE Core Instance (Resampler -> Notch Filter -> CIC Filter)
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

endmodule
