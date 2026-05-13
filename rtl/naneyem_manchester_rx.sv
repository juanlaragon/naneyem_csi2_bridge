`timescale 1ns / 1ps

module naneyem_manchester_rx #(
    parameter int SAMPLES_PER_BIT = 12,
    parameter logic [1:0] MANCHESTER_ONE = 2'b10
) (
    input  logic clk_i,
    input  logic rst_i,
    input  logic rx_i,
    output logic bit_valid_o,
    output logic bit_o,
    output logic locked_o
);

    localparam int CNT_W = $clog2(SAMPLES_PER_BIT);
    localparam int Q1    = SAMPLES_PER_BIT / 4;
    localparam int Q3    = (SAMPLES_PER_BIT * 3) / 4;
    localparam int SCORE_W = $clog2(SAMPLES_PER_BIT+1);
    localparam logic [SCORE_W-1:0] SCORE_MAX = SAMPLES_PER_BIT;

    logic rx_meta;
    logic rx_sync;
    logic rx_prev;
    logic [CNT_W-1:0] sample_count;
    logic first_half;
    logic second_half;
    logic [SCORE_W-1:0] transition_score;

    always_ff @(posedge clk_i) begin
        if (rst_i) begin
            rx_meta          <= 1'b0;
            rx_sync          <= 1'b0;
            rx_prev          <= 1'b0;
            sample_count     <= '0;
            first_half       <= 1'b0;
            second_half      <= 1'b0;
            transition_score <= '0;
            bit_valid_o      <= 1'b0;
            bit_o            <= 1'b0;
            locked_o         <= 1'b0;
        end else begin
            rx_meta     <= rx_i;
            rx_sync     <= rx_meta;
            rx_prev     <= rx_sync;
            bit_valid_o <= 1'b0;

            if (rx_sync != rx_prev) begin
                sample_count <= '0;
                if (transition_score != SCORE_MAX) begin
                    transition_score <= transition_score + 1'b1;
                end
            end else if (sample_count == SAMPLES_PER_BIT-1) begin
                sample_count <= '0;
            end else begin
                sample_count <= sample_count + 1'b1;
            end

            if (sample_count == Q1[CNT_W-1:0]) begin
                first_half <= rx_sync;
            end

            if (sample_count == Q3[CNT_W-1:0]) begin
                second_half <= rx_sync;
            end

            if (sample_count == SAMPLES_PER_BIT-1) begin
                bit_valid_o <= (first_half != second_half);
                bit_o       <= ({first_half, second_half} == MANCHESTER_ONE);
                locked_o    <= locked_o | (transition_score > (SAMPLES_PER_BIT/2));
                if (first_half == second_half && transition_score != '0) begin
                    transition_score <= transition_score - 1'b1;
                end
            end
        end
    end

endmodule
