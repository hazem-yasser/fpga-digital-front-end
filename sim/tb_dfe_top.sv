`timescale 1ns / 1ps

module tb_dfe_top;

    // Parameters
    localparam int DATA_WIDTH = 16;
    localparam real FS_IN = 9.0e6;       
    localparam int NUM_SAMPLES = 4096;   

    // Signals
    logic                    clk;
    logic                    rst_n;
    logic [4:0]              cic_rate;
    logic                    valid_i;
    logic signed [DATA_WIDTH-1:0] data_i;
    logic                    valid_o;
    logic signed [DATA_WIDTH-1:0] data_o;

    int fd;
    real t;
    real val_0_2m, val_1_0m, val_2_4m, val_4_0m, val_total;
    integer i;
    int temp_val;

    // DUT
    dfe_top #(
        .DATA_WIDTH(DATA_WIDTH)
    ) u_dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .cic_rate_i (cic_rate),
        .valid_i    (valid_i),
        .data_i     (data_i),
        .valid_o    (valid_o),
        .data_o     (data_o)
    );

    // Clock (100 MHz)
    initial begin
        clk = 0;
        forever #5 clk = ~clk; 
    end

    // VCD
    initial begin
        $dumpfile("dfe_top.vcd");
        $dumpvars(0, tb_dfe_top);
    end

    // Stimulus
    initial begin
        rst_n    = 0;
        valid_i  = 0;
        data_i   = 0;
        cic_rate = 4; 
        
        fd = $fopen("dfe_io.txt", "w");
        if (fd == 0) begin
            $display("Error: Could not open output file.");
            $finish;
        end

        repeat(10) @(posedge clk);
        rst_n = 1;
        repeat(10) @(posedge clk);

        $display("Starting DFE Simulation...");
        $display("Input Fs: 9 MHz (Simulated Rate)");
        
        // ---------------------------------------------------------
        // DATA DRIVER LOOP
        // ---------------------------------------------------------
        for (i = 0; i < NUM_SAMPLES; i++) begin
            @(posedge clk);
            
            // 1. Calculate Signal Value
            t = real'(i) / FS_IN;
            val_0_2m = $sin(2.0 * 3.14159 * 0.2e6 * t);
            val_1_0m = $sin(2.0 * 3.14159 * 1.0e6 * t);
            val_2_4m = $sin(2.0 * 3.14159 * 2.4e6 * t);
            val_4_0m = $sin(2.0 * 3.14159 * 4.0e6 * t) * 0.5;

            val_total = val_0_2m + val_1_0m + val_2_4m + val_4_0m;
            temp_val = $rtoi(val_total * 0.25 * 32767.0); // Scale to Q1.15
            
            if (temp_val > 32767) temp_val = 32767;
            if (temp_val < -32768) temp_val = -32768;

            // 2. Drive Valid Pulse
            data_i  <= temp_val[15:0];
            valid_i <= 1'b1;

            // 3. Wait / Throttle
            // The Interpolator (L=2) needs 2 clock cycles to process 1 input.
            // If we drive every cycle, it resets and fails to interpolate.
            // We assert valid for 1 cycle, then deassert.
            @(posedge clk);
            valid_i <= 1'b0;
            
            // Wait an extra cycle to ensure the 2-phase filter finishes
            // (Total period = 2 clocks, Rate = 50 MHz vs 100 MHz clk)
            @(posedge clk); 
        end

        @(posedge clk);
        valid_i = 0;
        data_i  = 0;

        repeat(200) @(posedge clk);
        $fclose(fd);
        $display("Simulation Finished.");
        $finish;
    end

    // File Write
    always @(posedge clk) begin
        if (rst_n) begin
            $fdisplay(fd, "%d, %d, %d, %d", valid_i, data_i, valid_o, data_o);
        end
    end

endmodule


