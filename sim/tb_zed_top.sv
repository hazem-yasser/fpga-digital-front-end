`timescale 1ns / 1ps

/**
 * Testbench: tb_zed_top
 *
 * Simulates zed_top with:
 *  - 100 MHz board clock (CLOCK_100) -> MMCM (clk_wiz_0) -> 50 MHz internal clock
 *  - BTNC active-HIGH reset
 *  - Switch-driven CIC modes, notch tone, pure sine and Nyquist noise
 *  - Logs zed_top_io.txt for Python time-domain / FFT plotting
 */
module tb_zed_top;

    logic       CLOCK_100;
    logic       BTNC;
    logic [6:0] SW;
    logic [7:0] LEDR;

    // Instantiate top level
    zed_top u_top (
        .CLOCK_100 (CLOCK_100),
        .BTNC      (BTNC),
        .SW        (SW),
        .LEDR      (LEDR)
    );

    // 100 MHz clock generator (period = 10 ns)
    initial begin
        CLOCK_100 = 1'b0;
        forever #5 CLOCK_100 = ~CLOCK_100;
    end

    // Internal 50 MHz clock produced by the MMCM model
    wire clk50 = u_top.CLOCK_50;

    // File output / counters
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
        int prev_in;
        int prev_out;
        int delta_in;
        int delta_out;

        // Initial conditions: reset held (BTNC = 1)
        BTNC = 1'b1;
        // SW[1] = 1 (decimate by 4), SW[4] = 1 (2.4 MHz notch tone)
        SW   = 7'b0010010;

        fd = $fopen("zed_top_io.txt", "w");
        if (fd == 0) begin
            $display("Error: Could not open zed_top_io.txt for writing.");
            $finish;
        end

        $display("=======================================================================");
        $display(" Starting ZedBoard DFE + Multi-Tone DDS Testbench");
        $display(" Board Clock: 100 MHz | Internal Clock: 50 MHz | Input Rate: 9.0 MHz");
        $display("=======================================================================");

        // Hold reset for a while, then release
        #200;
        BTNC = 1'b0;
        $display("[TB] BTNC released at %0t", $time);

        // Wait for the MMCM to lock, then for the reset synchronizer to release
        wait (u_top.pll_locked === 1'b1);
        $display("[TB] MMCM locked at %0t", $time);
        wait (u_top.rst_n === 1'b1);
        repeat (10) @(posedge clk50);
        $display("[TB] Reset released internally at %0t", $time);

        logging_en = 1'b1;

        // ---------------------------------------------------------------
        // Mode 1: decimate by 4 (1.5 MSPS) with 2.4 MHz notch tone
        // ---------------------------------------------------------------
        $display("[TB] Running Mode 1: CIC Decimate by 4 (1.50 MSPS output)...");
        prev_in  = in_sample_cnt;
        prev_out = out_sample_cnt;

        while ((in_sample_cnt - prev_in) < 4096) @(posedge clk50);

        delta_in  = in_sample_cnt - prev_in;
        delta_out = out_sample_cnt - prev_out;
        $display("[TB] Mode 1 Complete: Input Samples=%0d, Output Samples=%0d", delta_in, delta_out);
        $display("[TB] Measured Decimation Ratio: %0.4f (Theoretical: 6.0000)",
                 real'(delta_in) / real'(delta_out));
        check_ratio(real'(delta_in) / real'(delta_out), 6.0000);
        logging_en = 1'b0;
        $fclose(fd);
        $display("[TB] zed_top_io.txt closed (4096 samples captured for Python).");

        // ---------------------------------------------------------------
        // Mode 2: bypass (6.0 MSPS)
        // ---------------------------------------------------------------
        @(posedge clk50);
        SW[3:0] = 4'b0000;
        $display("[TB] Running Mode 2: CIC Bypass (6.00 MSPS output)...");
        prev_in  = in_sample_cnt;
        prev_out = out_sample_cnt;
        while ((in_sample_cnt - prev_in) < 2000) @(posedge clk50);
        delta_in  = in_sample_cnt - prev_in;
        delta_out = out_sample_cnt - prev_out;
        $display("[TB] Mode 2 Complete: Input Samples=%0d, Output Samples=%0d", delta_in, delta_out);
        $display("[TB] Measured Decimation Ratio: %0.4f (Theoretical: 1.5000)",
                 real'(delta_in) / real'(delta_out));
        check_ratio(real'(delta_in) / real'(delta_out), 1.5000);

        // ---------------------------------------------------------------
        // Mode 3: decimate by 2 (3.0 MSPS)
        // ---------------------------------------------------------------
        @(posedge clk50);
        SW[3:0] = 4'b0001;
        $display("[TB] Running Mode 3: CIC Decimate by 2 (3.00 MSPS output)...");
        prev_in  = in_sample_cnt;
        prev_out = out_sample_cnt;
        while ((in_sample_cnt - prev_in) < 2000) @(posedge clk50);
        delta_in  = in_sample_cnt - prev_in;
        delta_out = out_sample_cnt - prev_out;
        $display("[TB] Mode 3 Complete: Input Samples=%0d, Output Samples=%0d", delta_in, delta_out);
        $display("[TB] Measured Decimation Ratio: %0.4f (Theoretical: 3.0000)",
                 real'(delta_in) / real'(delta_out));
        check_ratio(real'(delta_in) / real'(delta_out), 3.0000);

        // ---------------------------------------------------------------
        // Mode 4: decimate by 8 (750 kHz)
        // ---------------------------------------------------------------
        @(posedge clk50);
        SW[3:0] = 4'b0100;
        $display("[TB] Running Mode 4: CIC Decimate by 8 (750 kHz output)...");
        prev_in  = in_sample_cnt;
        prev_out = out_sample_cnt;
        while ((in_sample_cnt - prev_in) < 2000) @(posedge clk50);
        delta_in  = in_sample_cnt - prev_in;
        delta_out = out_sample_cnt - prev_out;
        $display("[TB] Mode 4 Complete: Input Samples=%0d, Output Samples=%0d", delta_in, delta_out);
        $display("[TB] Measured Decimation Ratio: %0.4f (Theoretical: 12.0000)",
                 real'(delta_in) / real'(delta_out));
        check_ratio(real'(delta_in) / real'(delta_out), 12.0000);

        // ---------------------------------------------------------------
        // Mode 4b: decimate by 16 (375 kHz)
        // ---------------------------------------------------------------
        @(posedge clk50);
        SW[3:0] = 4'b1000;
        $display("[TB] Running Mode 4b: CIC Decimate by 16 (375 kHz output)...");
        prev_in  = in_sample_cnt;
        prev_out = out_sample_cnt;
        while ((in_sample_cnt - prev_in) < 2000) @(posedge clk50);
        delta_in  = in_sample_cnt - prev_in;
        delta_out = out_sample_cnt - prev_out;
        $display("[TB] Mode 4b Complete: Input Samples=%0d, Output Samples=%0d", delta_in, delta_out);
        $display("[TB] Measured Decimation Ratio: %0.4f (Theoretical: 24.0000)",
                 real'(delta_in) / real'(delta_out));
        check_ratio(real'(delta_in) / real'(delta_out), 24.0000);

        // ---------------------------------------------------------------
        // Mode 5: pure 1.0 MHz sine (bypass)
        // ---------------------------------------------------------------
        @(posedge clk50);
        SW[5]   = 1'b1;
        SW[3:0] = 4'b0000;
        $display("[TB] Running Mode 5: Clean 1.0 MHz Pure Sine Stimulus...");
        prev_in = in_sample_cnt;
        while ((in_sample_cnt - prev_in) < 1000) @(posedge clk50);
        $display("[TB] Mode 5 Complete.");

        // ---------------------------------------------------------------
        // Mode 6: Nyquist noise enabled
        // ---------------------------------------------------------------
        @(posedge clk50);
        SW[6] = 1'b1;
        $display("[TB] Running Mode 6: Nyquist Noise (+/-4096) Enabled...");
        prev_in = in_sample_cnt;
        while ((in_sample_cnt - prev_in) < 1000) @(posedge clk50);
        $display("[TB] Mode 6 Complete.");

        repeat (100) @(posedge clk50);
        $display("=======================================================================");
        if (errors == 0) $display(" PASS: all decimation rates correct");
        else             $display(" FAIL: %0d wrong decimation rates", errors);
        $display(" Logged file: zed_top_io.txt ready for Python plotting.");
        $display("=======================================================================");
        $finish;
    end

    // Monitor and log samples
    always @(posedge clk50) begin
        if (u_top.rst_n) begin
            if (u_top.sample_ce)
                in_sample_cnt <= in_sample_cnt + 1;
            if (u_top.dfe_valid_o)
                out_sample_cnt <= out_sample_cnt + 1;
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