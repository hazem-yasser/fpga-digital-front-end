`timescale 1ns / 1ps

/**
 * Module: de10_top
 * 
 * Top-Level FPGA Wrapper for Terasic DE10-Standard (Cyclone V 5CSXFC6D6F31C6N)
 * Interfaces the Digital Front-End (DFE) with an on-chip, time-accurate Multi-Tone DDS
 * emulator matching the SystemVerilog testbench (tb_dfe_top).
 *
 * Board Resources Used:
 *  - CLOCK_50 (Pin AF14): 50 MHz Master Clock
 *  - KEY[0]   (Pin AJ4) : Active-Low System Reset (rst_n)
 *
 * Slide Switch Mapping:
 *  - SW[3:0]  (Pins AC30, AB28, Y27, AB30): CIC Decimation Rate Control:
 *      * 4'b0000 : Bypass Mode  (Rate = 1  -> 6.0 MSPS output)
 *      * SW[0]=1 : Decimate by 2 (Rate = 2  -> 3.0 MSPS output)
 *      * SW[1]=1 : Decimate by 4 (Rate = 4  -> 1.5 MSPS output)
 *      * SW[2]=1 : Decimate by 8 (Rate = 8  -> 750 kHz output)
 *      * SW[3]=1 : Decimate by 16(Rate = 16 -> 375 kHz output)
 *  - SW[4]    (Pin W25) : 2.4 MHz Notch Tone Enable (1 = Inject tone, 0 = Passband only)
 *  - SW[5]    (Pin V25) : Stimulus Select (0 = Multi-Tone DDS, 1 = Clean 1.0 MHz Pure Sine)
 *  - SW[6]    (Pin AC28): Nyquist High-Frequency Noise (+/-4096) Enable
 *
 * Red LED Status Indicators:
 *  - LEDR[0]  (Pin AA24): Anti-pruning XOR output anchor (^dfe_data_o ^ dfe_valid_o)
 *  - LEDR[1]  (Pin AB23): Input 9 MSPS sample activity heartbeat (~1.07 Hz blink)
 *  - LEDR[2]  (Pin AC23): Output sample activity heartbeat (rate-dependent blink)
 *  - LEDR[3]  (Pin AD24): Reset released operational indicator (Solid ON when running)
 *  - LEDR[4]  (Pin AG25): Active indicator for CIC Decimate by 2 (3.0 MSPS)
 *  - LEDR[5]  (Pin AF25): Active indicator for CIC Decimate by 4 (1.5 MSPS)
 *  - LEDR[6]  (Pin AE24): Active indicator for CIC Decimate by 8 (750 kHz)
 *  - LEDR[7]  (Pin AF24): Active indicator for CIC Decimate by 16 (375 kHz)
 *  - LEDR[8]  (Pin AB22): Notch 2.4 MHz tone injected indicator (mirrors SW[4])
 *  - LEDR[9]  (Pin AC22): Nyquist Noise injected indicator (mirrors SW[6])
 *
 * Sampling Rates:
 *  - Master Clock: 50.0 MHz
 *  - DFE Input   : 9.000 MHz (generated via exact 9/50 fractional accumulator)
 *  - Upsampler x2: 18.000 MHz
 *  - Downsample/3: 6.000 MHz
 *  - Notch Filter: 6.000 MHz (suppresses 2.4 MHz interference tone)
 *  - CIC Filter  : 6.000 MHz (Bypass), 3.000 MHz (/2), 1.500 MHz (/4), 750 kHz (/8), 375 kHz (/16)
 */
module de10_top #(
    parameter int CLK_FREQ_HZ = 50_000_000 // DE10-Standard 50 MHz
)(
    input  logic       CLOCK_50,
    input  logic [0:0] KEY,      // KEY[0] = Active-low pushbutton reset
    input  logic [6:0] SW,       // SW[6:0] Active slide switches
    output logic [9:0] LEDR      // LEDR[9:0] Status and heartbeat LEDs
);

    // =========================================================================
    // 1. Reset Synchronizer (Asynchronous Assert, Synchronous Deassert)
    //    Guarantees clean reset release without metastability across 5,859 FFs.
    // =========================================================================
    logic rst_sync_1, rst_n;

    always_ff @(posedge CLOCK_50 or negedge KEY[0]) begin
        if (!KEY[0]) begin
            rst_sync_1 <= 1'b0;
            rst_n      <= 1'b0;
        end else begin
            rst_sync_1 <= 1'b1;
            rst_n      <= rst_sync_1;
        end
    end

    // =========================================================================
    // 2. Synthesizable Time-Accurate Multi-Tone DDS (Emulates tb_dfe_top)
    //    Generates:
    //      - 9.0 MHz sample strobe from 50 MHz master clock (step 9 modulo 50)
    //      - Passband: 0.2 MHz + 1.0 MHz + 4.0 MHz (0.5x amplitude)
    //      - Notch Tone: 2.4 MHz (enabled via SW[4])
    //      - Single Tone: 1.0 MHz pure sine (enabled via SW[5])
    //      - Noise Tone: +/- 4096 (enabled via SW[6])
    // =========================================================================
    (* keep = "true" *) logic               sample_ce;
    (* keep = "true" *) logic signed [15:0] stimulus_data;

    dfe_stimulus_dds #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .DATA_WIDTH  (16)
    ) u_stimulus_dds (
        .clk            (CLOCK_50),
        .rst_n          (rst_n),
        .enable         (1'b1),
        .notch_en       (SW[4]), // SW[4]=1 -> Inject 2.4 MHz notch tone
        .single_tone_en (SW[5]), // SW[5]=1 -> Pure 1.0 MHz sine
        .noise_en       (SW[6]), // SW[6]=1 -> High-frequency Nyquist noise
        .sample_valid_o (sample_ce),
        .sample_data_o  (stimulus_data)
    );

    // =========================================================================
    // 3. DFE Core Configuration (CIC Decimation Rate Selection)
    //    SW[3:0] exposes the 4 CIC decimation rates (with priority encoding):
    //      - SW[3:0] = 4'b0000 : Bypass Mode  (Rate = 1  -> 6.0 MSPS output)
    //      - SW[0]   = 1       : Decimate by 2 (Rate = 2  -> 3.0 MSPS output)
    //      - SW[1]   = 1       : Decimate by 4 (Rate = 4  -> 1.5 MSPS output)
    //      - SW[2]   = 1       : Decimate by 8 (Rate = 8  -> 750 kHz output)
    //      - SW[3]   = 1       : Decimate by 16(Rate = 16 -> 375 kHz output)
    // =========================================================================
    logic [3:0] sw_rate_sel;
    assign sw_rate_sel = SW[3:0];

    (* keep = "true" *) logic [4:0] cic_rate;

    always_comb begin
        case (sw_rate_sel)
            4'b0000: cic_rate = 5'd1;  // All 4 down: Bypass (Rate 1 -> 6.0 MSPS)
            4'b0001: cic_rate = 5'd2;  // SW[0] up: Decimate by 2 -> 3.0 MSPS
            4'b0010: cic_rate = 5'd4;  // SW[1] up: Decimate by 4 -> 1.5 MSPS
            4'b0100: cic_rate = 5'd8;  // SW[2] up: Decimate by 8 -> 750 kHz
            4'b1000: cic_rate = 5'd16; // SW[3] up: Decimate by 16 -> 375 kHz
            default: begin
                // Priority fallback if multiple switches are active:
                if (sw_rate_sel[3])      cic_rate = 5'd16;
                else if (sw_rate_sel[2]) cic_rate = 5'd8;
                else if (sw_rate_sel[1]) cic_rate = 5'd4;
                else if (sw_rate_sel[0]) cic_rate = 5'd2;
                else                     cic_rate = 5'd1;
            end
        endcase
    end

    // Output Probes (Preserved with keep pragma for Signal Tap acquisition)
    (* keep = "true" *) logic               dfe_valid_o;
    (* keep = "true" *) logic signed [15:0] dfe_data_o;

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

    // =========================================================================
    // 4. Activity Heartbeats, Status Indicators & Anti-Pruning Outputs
    // =========================================================================
    // LEDR[0]: Anti-pruning XOR anchor (prevents Quartus from trimming unused outputs)
    assign LEDR[0] = ^dfe_data_o ^ dfe_valid_o;

    // LEDR[1]: Heartbeat driven by 9 MSPS input sample valid pulses (~1.07 Hz blink)
    logic [22:0] in_activity_cnt;
    always_ff @(posedge CLOCK_50 or negedge rst_n) begin
        if (!rst_n) begin
            in_activity_cnt <= '0;
        end else if (sample_ce) begin
            in_activity_cnt <= in_activity_cnt + 1'b1;
        end
    end
    assign LEDR[1] = in_activity_cnt[22];

    // LEDR[2]: Heartbeat driven by output sample valid pulses (rate-dependent blink)
    logic [21:0] out_activity_cnt;
    always_ff @(posedge CLOCK_50 or negedge rst_n) begin
        if (!rst_n) begin
            out_activity_cnt <= '0;
        end else if (dfe_valid_o) begin
            out_activity_cnt <= out_activity_cnt + 1'b1;
        end
    end
    assign LEDR[2] = out_activity_cnt[21];

    // LEDR[3]: Reset Status (Solid ON when running normally)
    assign LEDR[3] = rst_n;

    // LEDR[7:4]: Active CIC Decimation Rate Indicator
    assign LEDR[4] = (cic_rate == 5'd2);  // Decimate by 2 active (3.0 MSPS)
    assign LEDR[5] = (cic_rate == 5'd4);  // Decimate by 4 active (1.5 MSPS)
    assign LEDR[6] = (cic_rate == 5'd8);  // Decimate by 8 active (750 kHz)
    assign LEDR[7] = (cic_rate == 5'd16); // Decimate by 16 active (375 kHz)

    // LEDR[8]: Notch Tone Active Indicator
    assign LEDR[8] = SW[4];

    // LEDR[9]: Nyquist Noise Active Indicator
    assign LEDR[9] = SW[6];

endmodule
