`timescale 1ns / 1ps

module tb_csi2_raw10_packetizer;
    logic clk = 1'b0;
    logic rst = 1'b1;
    logic pixel_valid;
    logic [9:0] pixel;
    logic line_start;
    logic frame_start;
    logic frame_end;
    logic byte_ready = 1'b1;
    logic byte_valid;
    logic [7:0] byte_data;
    logic overflow;

    always #5 clk = ~clk;

    csi2_raw10_packetizer #(
        .IMAGE_WIDTH(320),
        .IMAGE_HEIGHT(320),
        .VC(2'd0)
    ) dut (
        .clk_i(clk),
        .rst_i(rst),
        .pixel_valid_i(pixel_valid),
        .pixel_i(pixel),
        .line_start_i(line_start),
        .frame_start_i(frame_start),
        .frame_end_i(frame_end),
        .byte_ready_i(byte_ready),
        .byte_valid_o(byte_valid),
        .byte_o(byte_data),
        .overflow_o(overflow)
    );

    initial begin
        pixel_valid = 1'b0;
        line_start  = 1'b0;
        frame_start = 1'b0;
        frame_end   = 1'b0;
        pixel       = '0;

        repeat (5) @(posedge clk);
        rst <= 1'b0;

        @(posedge clk);
        frame_start <= 1'b1;
        line_start  <= 1'b1;
        @(posedge clk);
        frame_start <= 1'b0;
        line_start  <= 1'b0;

        for (int i = 0; i < 320; i++) begin
            @(posedge clk);
            pixel_valid <= 1'b1;
            pixel       <= i[9:0];
        end

        @(posedge clk);
        pixel_valid <= 1'b0;
        repeat (600) @(posedge clk);
        frame_end <= 1'b1;
        @(posedge clk);
        frame_end <= 1'b0;
        repeat (20) @(posedge clk);
        $finish;
    end
endmodule

