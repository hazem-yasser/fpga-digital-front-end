`timescale 1ns / 1ps

/**
 * Module: dfe_stimulus_dds
 * 
 * Synthesizable Direct Digital Synthesizer (DDS) & Multi-Tone Stimulus Generator
 * Emulates the tb_dfe_top testbench with cycle- and time-accurate values.
 *
 * Clocking & Rates:
 *  - Master Clock (clk): 50 MHz (DE10-Standard CLOCK_50)
 *  - Sample Rate (sample_ce): 9.0 MHz (exact 9/50 fractional accumulator)
 *  - Spacing between pulses: Alternating 5 and 6 clock cycles (>= 3 clocks required by interpolator)
 *
 * Multi-Tone Signal Composition (evaluated at Fs = 9 MSPS, exact 90-sample period = 10 us):
 *  1. f1 = 0.2 MHz (200 kHz passband tone)
 *  2. f2 = 1.0 MHz (passband tone)
 *  3. f3 = 2.4 MHz (Notch filter target interference tone, selectable via notch_en)
 *  4. f4 = 4.0 MHz (High-frequency tone, 0.5 amplitude)
 *
 * Switch Controls:
 *  - enable: Master enable (active high)
 *  - notch_en: Injects the 2.4 MHz interference tone when 1 (Passband only when 0)
 *  - single_tone_en: Selects pure 1.0 MHz sine tone when 1
 *  - noise_en: Adds +/- 4096 high-frequency Nyquist interference when 1
 */
module dfe_stimulus_dds #(
    parameter int CLK_FREQ_HZ = 50_000_000,
    parameter int DATA_WIDTH  = 16
)(
    input  logic                         clk,
    input  logic                         rst_n,
    input  logic                         enable,
    input  logic                         notch_en,        // 1 = Include 2.4 MHz notch tone
    input  logic                         single_tone_en,  // 1 = Clean 1.0 MHz single sine
    input  logic                         noise_en,        // 1 = Add +/- 4096 noise tone
    output logic                         sample_valid_o,  // 9.0 MHz sample strobe (1 clk pulse)
    output logic signed [DATA_WIDTH-1:0] sample_data_o    // Q1.15 signed output
);

    // =========================================================================
    // 1. Exact 9.0 MHz Sample Strobe from 50.0 MHz Clock
    //    Step 9 modulo 50: (50 MHz * 9 / 50 = 9.000000 MHz)
    //    Intervals between pulses: alternating 5 and 6 clock cycles.
    // =========================================================================
    logic [5:0] rate_acc;
    logic       sample_ce;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rate_acc  <= 6'd0;
            sample_ce <= 1'b0;
        end else if (!enable) begin
            rate_acc  <= 6'd0;
            sample_ce <= 1'b0;
        end else begin
            if (rate_acc >= 6'd41) begin // 50 - 9 = 41
                rate_acc  <= rate_acc + 6'd9 - 6'd50;
                sample_ce <= 1'b1;
            end else begin
                rate_acc  <= rate_acc + 6'd9;
                sample_ce <= 1'b0;
            end
        end
    end

    assign sample_valid_o = sample_ce;

    // =========================================================================
    // 2. 90-Sample Table Counter (Advances on each 9 MHz sample strobe)
    // =========================================================================
    logic [6:0] lut_idx;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lut_idx <= 7'd0;
        end else if (sample_ce) begin
            if (lut_idx >= 7'd89)
                lut_idx <= 7'd0;
            else
                lut_idx <= lut_idx + 1'b1;
        end
    end

    // =========================================================================
    // 3. Time-Accurate Precomputed Tone Table (Synthesized into LUT ROM)
    //    Bit-exact reproduction of tb_dfe_top equations at Fs = 9.0 MSPS:
    //    - s_pass   = (sin(2*pi*0.2M*t) + sin(2*pi*1.0M*t) + 0.5*sin(2*pi*4.0M*t)) * 0.25 * 32767
    //    - s_notch  = sin(2*pi*2.4M*t) * 0.25 * 32767
    //    - s_single = sin(2*pi*1.0M*t) * 0.50 * 32767
    // =========================================================================
    logic signed [15:0] s_pass;
    logic signed [15:0] s_notch;
    logic signed [15:0] s_single;

    always_comb begin
        case (lut_idx)
            7'd 0: begin s_pass = 16'sh0000; s_notch = 16'sh0000; s_single = 16'sh0000; end // t= 0.00us, pass=     0, notch=     0, single=     0
            7'd 1: begin s_pass = 16'sh1E7E; s_notch = 16'sh1FD3; s_single = 16'sh2923; end // t= 0.11us, pass=  7806, notch=  8147, single= 10531
            7'd 2: begin s_pass = 16'sh1E0C; s_notch = 16'shF959; s_single = 16'sh3F06; end // t= 0.22us, pass=  7692, notch= -1703, single= 16134
            7'd 3: begin s_pass = 16'sh3695; s_notch = 16'shE191; s_single = 16'sh376C; end // t= 0.33us, pass= 13973, notch= -7791, single= 14188
            7'd 4: begin s_pass = 16'sh0C25; s_notch = 16'sh0D03; s_single = 16'sh15E3; end // t= 0.44us, pass=  3109, notch=  3331, single=  5603
            7'd 5: begin s_pass = 16'sh1961; s_notch = 16'sh1BB6; s_single = 16'shEA1D; end // t= 0.56us, pass=  6497, notch=  7094, single= -5603
            7'd 6: begin s_pass = 16'shEE37; s_notch = 16'shED31; s_single = 16'shC894; end // t= 0.67us, pass= -4553, notch= -4815, single=-14188
            7'd 7: begin s_pass = 16'sh054C; s_notch = 16'shE83A; s_single = 16'shC0FA; end // t= 0.78us, pass=  1356, notch= -6086, single=-16134
            7'd 8: begin s_pass = 16'sh02B8; s_notch = 16'sh17C7; s_single = 16'shD6DD; end // t= 0.89us, pass=   696, notch=  6087, single=-10531
            7'd 9: begin s_pass = 16'sh1E6E; s_notch = 16'sh12CF; s_single = 16'sh0000; end // t= 1.00us, pass=  7790, notch=  4815, single=     0
            7'd10: begin s_pass = 16'sh398D; s_notch = 16'shE44A; s_single = 16'sh2923; end // t= 1.11us, pass= 14733, notch= -7094, single= 10531
            7'd11: begin s_pass = 16'sh3535; s_notch = 16'shF2FC; s_single = 16'sh3F06; end // t= 1.22us, pass= 13621, notch= -3332, single= 16134
            7'd12: begin s_pass = 16'sh4964; s_notch = 16'sh1E6F; s_single = 16'sh376C; end // t= 1.33us, pass= 18788, notch=  7791, single= 14188
            7'd13: begin s_pass = 16'sh1A3C; s_notch = 16'sh06A7; s_single = 16'sh15E3; end // t= 1.44us, pass=  6716, notch=  1703, single=  5603
            7'd14: begin s_pass = 16'sh227B; s_notch = 16'shE02D; s_single = 16'shEA1D; end // t= 1.56us, pass=  8827, notch= -8147, single= -5603
            7'd15: begin s_pass = 16'shF225; s_notch = 16'sh0000; s_single = 16'shC894; end // t= 1.67us, pass= -3547, notch=     0, single=-14188
            7'd16: begin s_pass = 16'sh03FC; s_notch = 16'sh1FD3; s_single = 16'shC0FA; end // t= 1.78us, pass=  1020, notch=  8147, single=-16134
            7'd17: begin s_pass = 16'shFC31; s_notch = 16'shF958; s_single = 16'shD6DD; end // t= 1.89us, pass=  -975, notch= -1704, single=-10531
            7'd18: begin s_pass = 16'sh12CE; s_notch = 16'shE193; s_single = 16'sh0000; end // t= 2.00us, pass=  4814, notch= -7789, single=     0
            7'd19: begin s_pass = 16'sh2910; s_notch = 16'sh0D04; s_single = 16'sh2923; end // t= 2.11us, pass= 10512, notch=  3332, single= 10531
            7'd20: begin s_pass = 16'sh202C; s_notch = 16'sh1BB6; s_single = 16'sh3F06; end // t= 2.22us, pass=  8236, notch=  7094, single= 16134
            7'd21: begin s_pass = 16'sh3038; s_notch = 16'shED31; s_single = 16'sh376C; end // t= 2.33us, pass= 12344, notch= -4815, single= 14188
            7'd22: begin s_pass = 16'shFD6C; s_notch = 16'shE838; s_single = 16'sh15E3; end // t= 2.44us, pass=  -660, notch= -6088, single=  5603
            7'd23: begin s_pass = 16'sh0294; s_notch = 16'sh17C8; s_single = 16'shEA1D; end // t= 2.56us, pass=   660, notch=  6088, single= -5603
            7'd24: begin s_pass = 16'shCFC8; s_notch = 16'sh12CF; s_single = 16'shC894; end // t= 2.67us, pass=-12344, notch=  4815, single=-14188
            7'd25: begin s_pass = 16'shDFD4; s_notch = 16'shE44A; s_single = 16'shC0FA; end // t= 2.78us, pass= -8236, notch= -7094, single=-16134
            7'd26: begin s_pass = 16'shD6F0; s_notch = 16'shF2FC; s_single = 16'shD6DD; end // t= 2.89us, pass=-10512, notch= -3332, single=-10531
            7'd27: begin s_pass = 16'shED32; s_notch = 16'sh1E6D; s_single = 16'sh0000; end // t= 3.00us, pass= -4814, notch=  7789, single=     0
            7'd28: begin s_pass = 16'sh03CF; s_notch = 16'sh06A8; s_single = 16'sh2923; end // t= 3.11us, pass=   975, notch=  1704, single= 10531
            7'd29: begin s_pass = 16'shFC04; s_notch = 16'shE02D; s_single = 16'sh3F06; end // t= 3.22us, pass= -1020, notch= -8147, single= 16134
            7'd30: begin s_pass = 16'sh0DDB; s_notch = 16'sh0000; s_single = 16'sh376C; end // t= 3.33us, pass=  3547, notch=     0, single= 14188
            7'd31: begin s_pass = 16'shDD85; s_notch = 16'sh1FD3; s_single = 16'sh15E3; end // t= 3.44us, pass= -8827, notch=  8147, single=  5603
            7'd32: begin s_pass = 16'shE5C4; s_notch = 16'shF959; s_single = 16'shEA1D; end // t= 3.56us, pass= -6716, notch= -1703, single= -5603
            7'd33: begin s_pass = 16'shB69C; s_notch = 16'shE191; s_single = 16'shC894; end // t= 3.67us, pass=-18788, notch= -7791, single=-14188
            7'd34: begin s_pass = 16'shCACB; s_notch = 16'sh0D04; s_single = 16'shC0FA; end // t= 3.78us, pass=-13621, notch=  3332, single=-16134
            7'd35: begin s_pass = 16'shC673; s_notch = 16'sh1BB6; s_single = 16'shD6DD; end // t= 3.89us, pass=-14733, notch=  7094, single=-10531
            7'd36: begin s_pass = 16'shE192; s_notch = 16'shED31; s_single = 16'sh0000; end // t= 4.00us, pass= -7790, notch= -4815, single=     0
            7'd37: begin s_pass = 16'shFD48; s_notch = 16'shE839; s_single = 16'sh2923; end // t= 4.11us, pass=  -696, notch= -6087, single= 10531
            7'd38: begin s_pass = 16'shFAB4; s_notch = 16'sh17C6; s_single = 16'sh3F06; end // t= 4.22us, pass= -1356, notch=  6086, single= 16134
            7'd39: begin s_pass = 16'sh11C9; s_notch = 16'sh12CF; s_single = 16'sh376C; end // t= 4.33us, pass=  4553, notch=  4815, single= 14188
            7'd40: begin s_pass = 16'shE69F; s_notch = 16'shE44A; s_single = 16'sh15E3; end // t= 4.44us, pass= -6497, notch= -7094, single=  5603
            7'd41: begin s_pass = 16'shF3DB; s_notch = 16'shF2FD; s_single = 16'shEA1D; end // t= 4.56us, pass= -3109, notch= -3331, single= -5603
            7'd42: begin s_pass = 16'shC96B; s_notch = 16'sh1E6F; s_single = 16'shC894; end // t= 4.67us, pass=-13973, notch=  7791, single=-14188
            7'd43: begin s_pass = 16'shE1F4; s_notch = 16'sh06A7; s_single = 16'shC0FA; end // t= 4.78us, pass= -7692, notch=  1703, single=-16134
            7'd44: begin s_pass = 16'shE182; s_notch = 16'shE02D; s_single = 16'shD6DD; end // t= 4.89us, pass= -7806, notch= -8147, single=-10531
            7'd45: begin s_pass = 16'sh0000; s_notch = 16'sh0000; s_single = 16'sh0000; end // t= 5.00us, pass=     0, notch=     0, single=     0
            7'd46: begin s_pass = 16'sh1E7E; s_notch = 16'sh1FD3; s_single = 16'sh2923; end // t= 5.11us, pass=  7806, notch=  8147, single= 10531
            7'd47: begin s_pass = 16'sh1E0C; s_notch = 16'shF959; s_single = 16'sh3F06; end // t= 5.22us, pass=  7692, notch= -1703, single= 16134
            7'd48: begin s_pass = 16'sh3695; s_notch = 16'shE191; s_single = 16'sh376C; end // t= 5.33us, pass= 13973, notch= -7791, single= 14188
            7'd49: begin s_pass = 16'sh0C25; s_notch = 16'sh0D03; s_single = 16'sh15E3; end // t= 5.44us, pass=  3109, notch=  3331, single=  5603
            7'd50: begin s_pass = 16'sh1961; s_notch = 16'sh1BB6; s_single = 16'shEA1D; end // t= 5.56us, pass=  6497, notch=  7094, single= -5603
            7'd51: begin s_pass = 16'shEE37; s_notch = 16'shED31; s_single = 16'shC894; end // t= 5.67us, pass= -4553, notch= -4815, single=-14188
            7'd52: begin s_pass = 16'sh054C; s_notch = 16'shE83A; s_single = 16'shC0FA; end // t= 5.78us, pass=  1356, notch= -6086, single=-16134
            7'd53: begin s_pass = 16'sh02B8; s_notch = 16'sh17C7; s_single = 16'shD6DD; end // t= 5.89us, pass=   696, notch=  6087, single=-10531
            7'd54: begin s_pass = 16'sh1E6E; s_notch = 16'sh12CF; s_single = 16'sh0000; end // t= 6.00us, pass=  7790, notch=  4815, single=     0
            7'd55: begin s_pass = 16'sh398D; s_notch = 16'shE44A; s_single = 16'sh2923; end // t= 6.11us, pass= 14733, notch= -7094, single= 10531
            7'd56: begin s_pass = 16'sh3535; s_notch = 16'shF2FC; s_single = 16'sh3F06; end // t= 6.22us, pass= 13621, notch= -3332, single= 16134
            7'd57: begin s_pass = 16'sh4964; s_notch = 16'sh1E6F; s_single = 16'sh376C; end // t= 6.33us, pass= 18788, notch=  7791, single= 14188
            7'd58: begin s_pass = 16'sh1A3C; s_notch = 16'sh06A7; s_single = 16'sh15E3; end // t= 6.44us, pass=  6716, notch=  1703, single=  5603
            7'd59: begin s_pass = 16'sh227B; s_notch = 16'shE02D; s_single = 16'shEA1D; end // t= 6.56us, pass=  8827, notch= -8147, single= -5603
            7'd60: begin s_pass = 16'shF225; s_notch = 16'sh0000; s_single = 16'shC894; end // t= 6.67us, pass= -3547, notch=     0, single=-14188
            7'd61: begin s_pass = 16'sh03FC; s_notch = 16'sh1FD3; s_single = 16'shC0FA; end // t= 6.78us, pass=  1020, notch=  8147, single=-16134
            7'd62: begin s_pass = 16'shFC31; s_notch = 16'shF958; s_single = 16'shD6DD; end // t= 6.89us, pass=  -975, notch= -1704, single=-10531
            7'd63: begin s_pass = 16'sh12CE; s_notch = 16'shE193; s_single = 16'sh0000; end // t= 7.00us, pass=  4814, notch= -7789, single=     0
            7'd64: begin s_pass = 16'sh2910; s_notch = 16'sh0D04; s_single = 16'sh2923; end // t= 7.11us, pass= 10512, notch=  3332, single= 10531
            7'd65: begin s_pass = 16'sh202C; s_notch = 16'sh1BB6; s_single = 16'sh3F06; end // t= 7.22us, pass=  8236, notch=  7094, single= 16134
            7'd66: begin s_pass = 16'sh3038; s_notch = 16'shED31; s_single = 16'sh376C; end // t= 7.33us, pass= 12344, notch= -4815, single= 14188
            7'd67: begin s_pass = 16'shFD6C; s_notch = 16'shE838; s_single = 16'sh15E3; end // t= 7.44us, pass=  -660, notch= -6088, single=  5603
            7'd68: begin s_pass = 16'sh0294; s_notch = 16'sh17C8; s_single = 16'shEA1D; end // t= 7.56us, pass=   660, notch=  6088, single= -5603
            7'd69: begin s_pass = 16'shCFC8; s_notch = 16'sh12CF; s_single = 16'shC894; end // t= 7.67us, pass=-12344, notch=  4815, single=-14188
            7'd70: begin s_pass = 16'shDFD4; s_notch = 16'shE44A; s_single = 16'shC0FA; end // t= 7.78us, pass= -8236, notch= -7094, single=-16134
            7'd71: begin s_pass = 16'shD6F0; s_notch = 16'shF2FC; s_single = 16'shD6DD; end // t= 7.89us, pass=-10512, notch= -3332, single=-10531
            7'd72: begin s_pass = 16'shED32; s_notch = 16'sh1E6D; s_single = 16'sh0000; end // t= 8.00us, pass= -4814, notch=  7789, single=     0
            7'd73: begin s_pass = 16'sh03CF; s_notch = 16'sh06A8; s_single = 16'sh2923; end // t= 8.11us, pass=   975, notch=  1704, single= 10531
            7'd74: begin s_pass = 16'shFC04; s_notch = 16'shE02D; s_single = 16'sh3F06; end // t= 8.22us, pass= -1020, notch= -8147, single= 16134
            7'd75: begin s_pass = 16'sh0DDB; s_notch = 16'sh0000; s_single = 16'sh376C; end // t= 8.33us, pass=  3547, notch=     0, single= 14188
            7'd76: begin s_pass = 16'shDD85; s_notch = 16'sh1FD3; s_single = 16'sh15E3; end // t= 8.44us, pass= -8827, notch=  8147, single=  5603
            7'd77: begin s_pass = 16'shE5C4; s_notch = 16'shF959; s_single = 16'shEA1D; end // t= 8.56us, pass= -6716, notch= -1703, single= -5603
            7'd78: begin s_pass = 16'shB69C; s_notch = 16'shE191; s_single = 16'shC894; end // t= 8.67us, pass=-18788, notch= -7791, single=-14188
            7'd79: begin s_pass = 16'shCACB; s_notch = 16'sh0D04; s_single = 16'shC0FA; end // t= 8.78us, pass=-13621, notch=  3332, single=-16134
            7'd80: begin s_pass = 16'shC673; s_notch = 16'sh1BB6; s_single = 16'shD6DD; end // t= 8.89us, pass=-14733, notch=  7094, single=-10531
            7'd81: begin s_pass = 16'shE192; s_notch = 16'shED31; s_single = 16'sh0000; end // t= 9.00us, pass= -7790, notch= -4815, single=     0
            7'd82: begin s_pass = 16'shFD48; s_notch = 16'shE839; s_single = 16'sh2923; end // t= 9.11us, pass=  -696, notch= -6087, single= 10531
            7'd83: begin s_pass = 16'shFAB4; s_notch = 16'sh17C6; s_single = 16'sh3F06; end // t= 9.22us, pass= -1356, notch=  6086, single= 16134
            7'd84: begin s_pass = 16'sh11C9; s_notch = 16'sh12CF; s_single = 16'sh376C; end // t= 9.33us, pass=  4553, notch=  4815, single= 14188
            7'd85: begin s_pass = 16'shE69F; s_notch = 16'shE44A; s_single = 16'sh15E3; end // t= 9.44us, pass= -6497, notch= -7094, single=  5603
            7'd86: begin s_pass = 16'shF3DB; s_notch = 16'shF2FD; s_single = 16'shEA1D; end // t= 9.56us, pass= -3109, notch= -3331, single= -5603
            7'd87: begin s_pass = 16'shC96B; s_notch = 16'sh1E6F; s_single = 16'shC894; end // t= 9.67us, pass=-13973, notch=  7791, single=-14188
            7'd88: begin s_pass = 16'shE1F4; s_notch = 16'sh06A7; s_single = 16'shC0FA; end // t= 9.78us, pass= -7692, notch=  1703, single=-16134
            7'd89: begin s_pass = 16'shE182; s_notch = 16'shE02D; s_single = 16'shD6DD; end // t= 9.89us, pass= -7806, notch= -8147, single=-10531
            default: begin
                s_pass   = 16'sd0;
                s_notch  = 16'sd0;
                s_single = 16'sd0;
            end
        endcase
    end

    // =========================================================================
    // 4. Tone Selection, Noise Injection, and Saturated Output Register
    // =========================================================================
    logic signed [15:0] noise_val;
    assign noise_val = noise_en ? (lut_idx[0] ? 16'sd4096 : -16'sd4096) : 16'sd0;

    logic signed [17:0] base_tone;
    always_comb begin
        if (single_tone_en) begin
            base_tone = s_single;
        end else begin
            if (notch_en)
                base_tone = s_pass + s_notch;
            else
                base_tone = s_pass;
        end
    end

    logic signed [18:0] sum_raw;
    assign sum_raw = base_tone + noise_val;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sample_data_o <= '0;
        end else if (sample_ce) begin
            // Signed 16-bit saturation
            if (sum_raw > 19'sd32767)
                sample_data_o <= 16'sd32767;
            else if (sum_raw < -19'sd32768)
                sample_data_o <= -16'sd32768;
            else
                sample_data_o <= sum_raw[15:0];
        end
    end

endmodule
