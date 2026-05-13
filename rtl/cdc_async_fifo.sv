`timescale 1ns / 1ps

module cdc_async_fifo #(
    parameter int DATA_WIDTH = 8,
    parameter int ADDR_WIDTH = 5
) (
    input  logic wr_clk_i,
    input  logic wr_rst_i,
    input  logic wr_en_i,
    input  logic [DATA_WIDTH-1:0] wr_data_i,
    output logic full_o,

    input  logic rd_clk_i,
    input  logic rd_rst_i,
    input  logic rd_en_i,
    output logic [DATA_WIDTH-1:0] rd_data_o,
    output logic empty_o
);

    localparam int DEPTH = 1 << ADDR_WIDTH;

    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    logic [ADDR_WIDTH:0] wr_bin, wr_gray;
    logic [ADDR_WIDTH:0] rd_bin, rd_gray;
    logic [ADDR_WIDTH:0] rd_gray_wr1, rd_gray_wr2;
    logic [ADDR_WIDTH:0] wr_gray_rd1, wr_gray_rd2;
    logic [ADDR_WIDTH:0] wr_bin_next, wr_gray_next;
    logic [ADDR_WIDTH:0] rd_bin_next, rd_gray_next;

    function automatic logic [ADDR_WIDTH:0] bin2gray(input logic [ADDR_WIDTH:0] bin);
        bin2gray = (bin >> 1) ^ bin;
    endfunction

    assign wr_bin_next  = wr_bin + ((wr_en_i && !full_o) ? 1'b1 : 1'b0);
    assign wr_gray_next = bin2gray(wr_bin_next);
    assign rd_bin_next  = rd_bin + ((rd_en_i && !empty_o) ? 1'b1 : 1'b0);
    assign rd_gray_next = bin2gray(rd_bin_next);

    assign full_o = (wr_gray_next == {~rd_gray_wr2[ADDR_WIDTH:ADDR_WIDTH-1],
                                      rd_gray_wr2[ADDR_WIDTH-2:0]});
    assign empty_o = (rd_gray == wr_gray_rd2);
    assign rd_data_o = mem[rd_bin[ADDR_WIDTH-1:0]];

    always_ff @(posedge wr_clk_i) begin
        if (wr_rst_i) begin
            wr_bin      <= '0;
            wr_gray     <= '0;
            rd_gray_wr1 <= '0;
            rd_gray_wr2 <= '0;
        end else begin
            rd_gray_wr1 <= rd_gray;
            rd_gray_wr2 <= rd_gray_wr1;
            if (wr_en_i && !full_o) begin
                mem[wr_bin[ADDR_WIDTH-1:0]] <= wr_data_i;
                wr_bin  <= wr_bin_next;
                wr_gray <= wr_gray_next;
            end
        end
    end

    always_ff @(posedge rd_clk_i) begin
        if (rd_rst_i) begin
            rd_bin      <= '0;
            rd_gray     <= '0;
            wr_gray_rd1 <= '0;
            wr_gray_rd2 <= '0;
        end else begin
            wr_gray_rd1 <= wr_gray;
            wr_gray_rd2 <= wr_gray_rd1;
            if (rd_en_i && !empty_o) begin
                rd_bin  <= rd_bin_next;
                rd_gray <= rd_gray_next;
            end
        end
    end

endmodule

