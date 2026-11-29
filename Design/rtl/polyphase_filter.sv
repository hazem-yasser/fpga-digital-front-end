`timescale 1ns / 1ps

module polyphase_filter #(
    parameter        COEFF_FILE     = "interp_l2_128.mem",
    parameter int    DATA_WIDTH     = 16,
    parameter int    COEFF_WIDTH    = 16,
    parameter int    PHASES         = 8,
    parameter int    TAPS_PER_PHASE = 16,
    parameter bit    IS_DECIMATION  = 0
)(
    input  logic                         clk,
    input  logic                         rst_n,
    input  logic                         valid_i,
    input  logic signed [DATA_WIDTH-1:0] data_i,
    output logic                         valid_o,
    output logic signed [DATA_WIDTH-1:0] data_o
);

    localparam int GAIN_BITS  = $clog2(PHASES);
    localparam int TOTAL_TAPS = PHASES * TAPS_PER_PHASE;
    localparam int PHASE_W    = (PHASES > 1) ? $clog2(PHASES) : 1;

    logic signed [COEFF_WIDTH-1:0] coeff_rom [0:TOTAL_TAPS-1];
    initial begin
        $readmemh(COEFF_FILE, coeff_rom);
    end

    logic [PHASE_W-1:0]             phase_counter;
    logic [PHASE_W-1:0]             active_phase;
    logic signed [DATA_WIDTH-1:0]   data_latched;
    logic signed [DATA_WIDTH-1:0]   a_reg [0:TAPS_PER_PHASE-1];
    logic signed [COEFF_WIDTH-1:0]  b_reg [0:TAPS_PER_PHASE-1];
    logic signed [2*DATA_WIDTH-1:0] p_reg [0:TOTAL_TAPS-1];
    logic signed [2*DATA_WIDTH-1:0] product_sum;

    typedef enum logic [1:0] {IDLE, GAP, PULSE} state_t;
    state_t state;
    logic active_cycle;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_o       <= 1'b0;
            data_o        <= '0;
            phase_counter <= '0;
            active_phase  <= '0;
            data_latched  <= '0;
            state         <= IDLE;
            product_sum   <= '0;
            active_cycle  <= 1'b0;
            for (int i = 0; i < TAPS_PER_PHASE; i++) a_reg[i] <= '0;
            for (int i = 0; i < TAPS_PER_PHASE; i++) b_reg[i] <= '0;
            for (int i = 0; i < TOTAL_TAPS; i++)     p_reg[i] <= '0;
        end else begin
            valid_o      <= 1'b0;
            active_cycle <= 1'b0;

            if (!IS_DECIMATION) begin
                case (state)
                    IDLE: begin
                        if (valid_i) begin
                            data_latched  <= data_i;
                            active_phase  <= '0;
                            active_cycle  <= 1'b1;
                            phase_counter <= 1;
                            state         <= GAP;
                        end
                    end
                    GAP: begin
                        active_cycle <= 1'b0;
                        state        <= PULSE;
                    end
                    PULSE: begin
                        active_phase <= phase_counter;
                        active_cycle <= 1'b1;
                        if (phase_counter == PHASES - 1) begin
                            state         <= IDLE;
                            phase_counter <= '0;
                        end else begin
                            phase_counter <= phase_counter + 1'b1;
                            state         <= GAP;
                        end
                    end
                    default: state <= IDLE;
                endcase

                if (active_cycle) begin
                    valid_o <= 1'b1;
                    for (int t = 0; t < TAPS_PER_PHASE; t++) begin
                        if (active_phase == 0) a_reg[t] <= data_latched;
                        b_reg[t] <= coeff_rom[t*PHASES + active_phase];

                        if (t == TAPS_PER_PHASE - 1)
                            p_reg[t*PHASES + (PHASES-1)] <= a_reg[t] * b_reg[t];
                        else
                            p_reg[t*PHASES + (PHASES-1)] <= (a_reg[t] * b_reg[t]) + p_reg[(t+1)*PHASES];

                        for (int m = 0; m < PHASES - 1; m++)
                            p_reg[t*PHASES + m] <= p_reg[t*PHASES + m + 1];
                    end
                    data_o <= p_reg[0][2*DATA_WIDTH-2-GAIN_BITS -: DATA_WIDTH];
                end
            end else begin
                if (valid_i) begin
                    data_latched <= data_i;
                    active_phase <= phase_counter;
                    active_cycle <= 1'b1;
                    if (phase_counter > 0) phase_counter <= phase_counter - 1'b1;
                    else                   phase_counter <= PHASES - 1;
                end

                if (active_cycle) begin
                    for (int t = 0; t < TAPS_PER_PHASE; t++) begin
                        a_reg[t] <= data_latched;
                        b_reg[t] <= coeff_rom[t*PHASES + active_phase];

                        if (t == TAPS_PER_PHASE - 1)
                            p_reg[t*PHASES + (PHASES-1)] <= a_reg[t] * b_reg[t];
                        else
                            p_reg[t*PHASES + (PHASES-1)] <= (a_reg[t] * b_reg[t]) + p_reg[(t+1)*PHASES];

                        for (int m = 0; m < PHASES - 1; m++)
                            p_reg[t*PHASES + m] <= p_reg[t*PHASES + m + 1];
                    end

                    if (active_phase > 0) begin
                        product_sum <= p_reg[0] + product_sum;
                    end else begin
                        logic signed [2*DATA_WIDTH-1:0] final_val;
                        final_val = p_reg[0] + product_sum;
                        data_o      <= final_val[2*DATA_WIDTH-2 -: DATA_WIDTH];
                        valid_o     <= 1'b1;
                        product_sum <= '0;
                    end
                end
            end
        end
    end
endmodule
