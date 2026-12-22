`timescale 1ns / 1ps

module tb_cic_filter;

    // Parameters
    localparam int DATA_WIDTH = 16;
    localparam real FS_IN = 6.0e6; // 6 MHz Input
    localparam int R = 4;          // Testing Decimation by 4 (Output 1.5 MHz)
    
    // Signals
    logic clk;
    logic rst_n;
    logic [4:0] rate;
    logic valid_i;
    logic signed [DATA_WIDTH-1:0] data_i;
    logic valid_o;
    logic signed [DATA_WIDTH-1:0] data_o;
    
    int fd;
    real t;
    real val_pass, val_stop, val_total;
    int i;

    // DUT
    cic_filter #(
        .DATA_WIDTH(DATA_WIDTH)
    ) u_dut (
        .clk(clk),
        .rst_n(rst_n),
        .rate_i(rate),
        .valid_i(valid_i),
        .data_i(data_i),
        .valid_o(valid_o),
        .data_o(data_o)
    );

    // Clock
    initial begin
        clk = 0;
        forever #5 clk = ~clk; // 100 MHz System Clock
    end

    // Simulation
    initial begin
        $dumpfile("cic_filter.vcd");
        $dumpvars(0, tb_cic_filter);
        
        fd = $fopen("cic_io.txt", "w");
        
        // Init
        rst_n = 0;
        valid_i = 0;
        data_i = 0;
        rate = R; // Set decimation rate
        
        repeat(10) @(posedge clk);
        rst_n = 1;
        repeat(10) @(posedge clk);
        
        $display("Starting CIC Simulation (R=%0d)...", R);
        
        // Drive 2048 Samples
        for (i = 0; i < 2048; i++) begin
            @(posedge clk);
            t = real'(i) / FS_IN;
            
            // 100 kHz (Passband)
            val_pass = $sin(2.0 * 3.14159 * 0.1e6 * t);
            
            // 2.0 MHz (Stopband for R=4, aliasing zone)
            // CIC should attenuate this significantly (sinc nulls at multiples of fs_out=1.5M?)
            // First null is at fs_in/R = 1.5MHz. 
            // 2.0MHz is in the side lobe, should be attenuated.
            val_stop = $sin(2.0 * 3.14159 * 2.0e6 * t);
            
            val_total = (val_pass + val_stop) * 0.5; // Scale to fit
            
            data_i <= $rtoi(val_total * 32767.0);
            valid_i <= 1;
        end
        
        @(posedge clk);
        valid_i = 0;
        
        repeat(100) @(posedge clk);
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

