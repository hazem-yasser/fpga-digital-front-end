`timescale 1ns / 1ps

/**
 * Testbench: tb_de10_top
 * 
 * Verifies de10_top on-chip hardware emulation:
 *  - 50.0 MHz master clock (20 ns period)
 *  - Synthesizable DDS generator asserting sample_ce at 9.0 MHz
 *  - CIC decimation modes via SW[3:0]:
 *      * Rate 4 (SW[1]=1): Decimate by 4 -> 1.50 MSPS output
 *      * Rate 1 (SW=0)   : Bypass Mode    -> 6.00 MSPS output
 *      * Rate 2 (SW[0]=1): Decimate by 2 -> 3.00 MSPS output
 *      * Rate 8 (SW[2]=1): Decimate by 8 -> 750 kHz output
 *      * Rate 16(SW[3]=1): Decimate by 16-> 375 kHz output
 *  - Notch filter tone injection via SW[4]=1 (2.4 MHz tone)
 *  - Stimulus select via SW[5] (0=Multi-tone, 1=Pure 1.0 MHz sine)
 *  - Noise injection via SW[6] (+/-4096 Nyquist noise)
 *  - Logs de10_top_io.txt for Python time-domain and FFT spectrum plotting.
 */
module tb_de10_top;

    logic       CLOCK_50;
    logic [0:0] KEY;
    logic [6:0] SW;
    logic [9:0] LEDR;

    // Instantiate Top-Level Design
    de10_top u_top (
        .CLOCK_50 (CLOCK_50),
        .KEY      (KEY),
        .SW       (SW),
        .LEDR     (LEDR)
    );

    // 50 MHz Clock Generator (Period = 20 ns)
    initial begin
        CLOCK_50 = 1'b0;
        forever #10 CLOCK_50 = ~CLOCK_50;
    end

    // File Output for Verification
    int fd;
    int in_sample_cnt  = 0;
    int out_sample_cnt = 0;
    bit logging_en     = 0;
    int errors         = 0;

    task check_ratio(input real measured, input real expected);
        if (measured < expected * 0.98 || measured > expected * 1.02) begin
            errors++;
            $display("ERROR: rate ratio %0.4f, expected %0.4f", measured, expected);
        end
    endtask

    initial begin
        $dumpfile("de10_top.vcd");
        $dumpvars(0, tb_de10_top);
    end

    initial begin
        int prev_in;
        int prev_out;
        int delta_in;
        int delta_out;

        // Initial conditions: Active Reset
        KEY[0] = 1'b0;
        // SW[1] = 1 (CIC Decimate by 4 -> 1.50 MSPS)
        // SW[4] = 1 (2.4 MHz notch tone enabled)
        // SW[5] = 0 (Multi-Tone DDS: 0.2 MHz + 1.0 MHz + 2.4 MHz + 4.0 MHz)
        // SW[6] = 0 (Noise disabled)
        SW     = 7'b0010010; // SW[4]=1, SW[1]=1
        
        fd = $fopen("de10_top_io.txt", "w");
        if (fd == 0) begin
            $display("Error: Could not open de10_top_io.txt for writing.");
            $finish;
        end

        $display("=======================================================================");
        $display(" Starting DE10-Standard DFE + Multi-Tone DDS Emulation Testbench");
        $display(" Master Clock: 50.0 MHz | Input Sample Rate: 9.0 MHz");
        $display("=======================================================================");

        repeat(25) @(posedge CLOCK_50);
        KEY[0] = 1'b1; // Release Reset
        $display("[TB] Reset released at time %0t ns", $time);

        // Wait 10 cycles for reset synchronizer deassertion
        repeat(10) @(posedge CLOCK_50);
        logging_en = 1'b1; // Enable sample logging for Python visualization

        // ---------------------------------------------------------------------
        // Test Mode 1: CIC Decimate-by-4 (1.50 MSPS Output) with 2.4 MHz Notch Tone
        // Matches the standard visualization mode (4096 input samples)
        // ---------------------------------------------------------------------
        $display("[TB] Running Mode 1: CIC Decimate by 4 (1.50 MSPS output)...");
        prev_in  = in_sample_cnt;
        prev_out = out_sample_cnt;

        while ((in_sample_cnt - prev_in) < 4096) @(posedge CLOCK_50);

        delta_in  = in_sample_cnt - prev_in;
        delta_out = out_sample_cnt - prev_out;
        $display("[TB] Mode 1 Complete: Input Samples=%0d, Output Samples=%0d", delta_in, delta_out);
        $display("[TB] Measured Decimation Ratio: %0.4f (Theoretical: 6.0000 -> 9.0 MHz / 1.5 MHz)",
                 real'(delta_in) / real'(delta_out));
        check_ratio(real'(delta_in) / real'(delta_out), 6.0000);
        logging_en = 1'b0; // Stop logging to preserve pure Mode 1 for Python plotting
        $fclose(fd);
        $display("[TB] de10_top_io.txt closed successfully (4096 samples captured for Python analysis).");

        // ---------------------------------------------------------------------
        // Test Mode 2: CIC Bypass Mode (SW[3:0] = 4'b0000 -> 6.00 MSPS Output)
        // ---------------------------------------------------------------------
        @(posedge CLOCK_50);
        SW[3:0] = 4'b0000;
        $display("[TB] Running Mode 2: CIC Bypass (6.00 MSPS output)...");
        prev_in  = in_sample_cnt;
        prev_out = out_sample_cnt;

        while ((in_sample_cnt - prev_in) < 2000) @(posedge CLOCK_50);

        delta_in  = in_sample_cnt - prev_in;
        delta_out = out_sample_cnt - prev_out;
        $display("[TB] Mode 2 Complete: Input Samples=%0d, Output Samples=%0d", delta_in, delta_out);
        $display("[TB] Measured Decimation Ratio: %0.4f (Theoretical: 1.5000 -> 9.0 MHz / 6.0 MHz)",
                 real'(delta_in) / real'(delta_out));
        check_ratio(real'(delta_in) / real'(delta_out), 1.5000);

        // ---------------------------------------------------------------------
        // Test Mode 3: CIC Decimate-by-2 (SW[3:0] = 4'b0001 -> 3.00 MSPS Output)
        // ---------------------------------------------------------------------
        @(posedge CLOCK_50);
        SW[3:0] = 4'b0001;
        $display("[TB] Running Mode 3: CIC Decimate by 2 (3.00 MSPS output)...");
        prev_in  = in_sample_cnt;
        prev_out = out_sample_cnt;

        while ((in_sample_cnt - prev_in) < 2000) @(posedge CLOCK_50);

        delta_in  = in_sample_cnt - prev_in;
        delta_out = out_sample_cnt - prev_out;
        $display("[TB] Mode 3 Complete: Input Samples=%0d, Output Samples=%0d", delta_in, delta_out);
        $display("[TB] Measured Decimation Ratio: %0.4f (Theoretical: 3.0000 -> 9.0 MHz / 3.0 MHz)",
                 real'(delta_in) / real'(delta_out));
        check_ratio(real'(delta_in) / real'(delta_out), 3.0000);

        // ---------------------------------------------------------------------
        // Test Mode 4: CIC Decimate-by-8 (SW[3:0] = 4'b0100 -> 750 kHz Output)
        // ---------------------------------------------------------------------
        @(posedge CLOCK_50);
        SW[3:0] = 4'b0100;
        $display("[TB] Running Mode 4: CIC Decimate by 8 (750 kHz output)...");
        prev_in  = in_sample_cnt;
        prev_out = out_sample_cnt;

        while ((in_sample_cnt - prev_in) < 2000) @(posedge CLOCK_50);

        delta_in  = in_sample_cnt - prev_in;
        delta_out = out_sample_cnt - prev_out;
        $display("[TB] Mode 4 Complete: Input Samples=%0d, Output Samples=%0d", delta_in, delta_out);
        $display("[TB] Measured Decimation Ratio: %0.4f (Theoretical: 12.0000 -> 9.0 MHz / 0.75 MHz)",
                 real'(delta_in) / real'(delta_out));
        check_ratio(real'(delta_in) / real'(delta_out), 12.0000);

        // ---------------------------------------------------------------------
        // Test Mode 4b: CIC Decimate-by-16 (SW[3:0] = 4'b1000 -> 375 kHz Output)
        // ---------------------------------------------------------------------
        @(posedge CLOCK_50);
        SW[3:0] = 4'b1000;
        $display("[TB] Running Mode 4b: CIC Decimate by 16 (375 kHz output)...");
        prev_in  = in_sample_cnt;
        prev_out = out_sample_cnt;

        while ((in_sample_cnt - prev_in) < 2000) @(posedge CLOCK_50);

        delta_in  = in_sample_cnt - prev_in;
        delta_out = out_sample_cnt - prev_out;
        $display("[TB] Mode 4b Complete: Input Samples=%0d, Output Samples=%0d", delta_in, delta_out);
        $display("[TB] Measured Decimation Ratio: %0.4f (Theoretical: 24.0000 -> 9.0 MHz / 0.375 MHz)",
                 real'(delta_in) / real'(delta_out));
        check_ratio(real'(delta_in) / real'(delta_out), 24.0000);

        // ---------------------------------------------------------------------
        // Test Mode 5: Pure Sine Stimulus (SW[5] = 1, 1.0 MHz Clean Sine)
        // ---------------------------------------------------------------------
        @(posedge CLOCK_50);
        SW[5]   = 1'b1;
        SW[3:0] = 4'b0000; // Bypass mode to observe clean 1.0 MHz sine directly
        $display("[TB] Running Mode 5: Clean 1.0 MHz Pure Sine Stimulus...");
        prev_in = in_sample_cnt;
        while ((in_sample_cnt - prev_in) < 1000) @(posedge CLOCK_50);
        $display("[TB] Mode 5 Complete.");

        // ---------------------------------------------------------------------
        // Test Mode 6: Nyquist Noise Enabled (SW[6] = 1)
        // ---------------------------------------------------------------------
        @(posedge CLOCK_50);
        SW[6] = 1'b1;
        $display("[TB] Running Mode 6: Nyquist Noise (+/-4096) Enabled...");
        prev_in = in_sample_cnt;
        while ((in_sample_cnt - prev_in) < 1000) @(posedge CLOCK_50);
        $display("[TB] Mode 6 Complete.");

        repeat(100) @(posedge CLOCK_50);
        $display("=======================================================================");
        if (errors == 0) $display(" PASS: all decimation rates correct");
        else             $display(" FAIL: %0d wrong decimation rates", errors);
        $display(" Logged file: de10_top_io.txt ready for Python plotting.");
        $display("=======================================================================");
        $finish;
    end

    // Monitor and Log Samples
    always @(posedge CLOCK_50) begin
        if (KEY[0]) begin
            if (u_top.sample_ce) begin
                in_sample_cnt <= in_sample_cnt + 1;
            end
            if (u_top.dfe_valid_o) begin
                out_sample_cnt <= out_sample_cnt + 1;
            end
            if (logging_en && (u_top.sample_ce || u_top.dfe_valid_o)) begin
                $fdisplay(fd, "%0d, %0d, %0d, %0d", 
                          u_top.sample_ce, 
                          u_top.stimulus_data, 
                          u_top.dfe_valid_o, 
                          u_top.dfe_data_o);
            end
        end
    end

endmodule
