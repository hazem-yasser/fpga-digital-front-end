`timescale 1ns / 1ps

// Streams samples from a hex file through dfe_top and logs what comes out of
// each stage. Pass/fail is decided by check_dfe.py, which compares the log
// with the bit-exact model.
//
//   +IN=<hex file>  +N=<samples>  +RATE=<1|2|4|8|16>  +OUT=<log file>
//
// The input strobe repeats at 9 MSPS on a 50 MHz clock (5 or 6 clocks apart),
// the same pattern the on-chip stimulus generator produces on the boards.
module tb_dfe_stream;

    logic               clk = 0;
    logic               rst_n = 0;
    logic [4:0]         rate;
    logic               valid_i = 0;
    logic signed [15:0] data_i = 0;
    logic               valid_o;
    logic signed [15:0] data_o;

    logic [15:0] samples [0:65535];
    string in_file, out_file;
    int num_samples, rate_arg, fd;
    int index = 0;
    int acc = 0;

    dfe_top dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .cic_rate_i (rate),
        .valid_i    (valid_i),
        .data_i     (data_i),
        .valid_o    (valid_o),
        .data_o     (data_o)
    );

    always #10 clk = ~clk;

    initial begin
        if (!$value$plusargs("IN=%s", in_file))     $fatal(1, "missing +IN");
        if (!$value$plusargs("OUT=%s", out_file))   $fatal(1, "missing +OUT");
        if (!$value$plusargs("N=%d", num_samples))  $fatal(1, "missing +N");
        if (!$value$plusargs("RATE=%d", rate_arg))  $fatal(1, "missing +RATE");
        $readmemh(in_file, samples, 0, num_samples - 1);
        fd   = $fopen(out_file, "w");
        rate = rate_arg[4:0];

        repeat (5) @(negedge clk);
        rst_n = 1;
        repeat (5) @(negedge clk);

        while (index < num_samples) begin
            @(negedge clk);
            acc += 9;
            if (acc >= 50) begin
                acc -= 50;
                valid_i = 1;
                data_i  = samples[index];
                index++;
            end else begin
                valid_i = 0;
            end
        end
        @(negedge clk);
        valid_i = 0;
        repeat (100) @(negedge clk);
        $fclose(fd);
        $finish;
    end

    // U = upsampler, R = resampler, N = notch, O = DFE output
    always @(negedge clk) if (rst_n) begin
        if (dut.u_stage1_resampler.s1_valid) $fdisplay(fd, "U %0d", dut.u_stage1_resampler.s1_data);
        if (dut.w_resamp_valid)              $fdisplay(fd, "R %0d", dut.w_resamp_data);
        if (dut.w_notch_valid)               $fdisplay(fd, "N %0d", dut.w_notch_data);
        if (valid_o)                         $fdisplay(fd, "O %0d", data_o);
    end

endmodule
