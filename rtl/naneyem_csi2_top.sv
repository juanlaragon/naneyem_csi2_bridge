`timescale 1ns / 1ps

module naneyem_csi2_top #(
    parameter int IMAGE_WIDTH       = 320,
    parameter int IMAGE_HEIGHT      = 320,
    parameter int SAMPLES_PER_BIT   = 12,
    parameter int ROW_PREFIX_WORDS  = 8,
    parameter int EOF_WORDS         = 8
) (
    input  logic clk_sample_i,
    input  logic clk_tx_i,
    input  logic rst_n_i,

    // Digital output of the external NanEyeM LVDS/comparator frontend.
    input  logic naneyem_rx_i,

    output logic csi_clk_p_o,
    output logic csi_clk_n_o,
    output logic csi_d0_p_o,
    output logic csi_d0_n_o,

    output logic locked_o,
    output logic frame_active_o,
    output logic overflow_o
);

    logic rst_sample;
    logic rst_tx;

    assign rst_sample = ~rst_n_i;
    assign rst_tx     = ~rst_n_i;

    logic bit_valid;
    logic bit_value;
    logic bit_lock;

    naneyem_manchester_rx #(
        .SAMPLES_PER_BIT(SAMPLES_PER_BIT),
        .MANCHESTER_ONE (2'b10)
    ) u_rx (
        .clk_i       (clk_sample_i),
        .rst_i       (rst_sample),
        .rx_i        (naneyem_rx_i),
        .bit_valid_o (bit_valid),
        .bit_o       (bit_value),
        .locked_o    (bit_lock)
    );

    logic pixel_valid;
    logic line_start;
    logic frame_start;
    logic frame_end;
    logic [9:0] pixel_data;

    naneyem_frame_parser #(
        .IMAGE_WIDTH     (IMAGE_WIDTH),
        .IMAGE_HEIGHT    (IMAGE_HEIGHT),
        .ROW_PREFIX_WORDS(ROW_PREFIX_WORDS),
        .EOF_WORDS       (EOF_WORDS),
        .START_BIT       (1'b0),
        .STOP_BIT        (1'b1)
    ) u_parser (
        .clk_i         (clk_sample_i),
        .rst_i         (rst_sample),
        .bit_valid_i   (bit_valid),
        .bit_i         (bit_value),
        .pixel_valid_o (pixel_valid),
        .pixel_o       (pixel_data),
        .line_start_o  (line_start),
        .frame_start_o (frame_start),
        .frame_end_o   (frame_end),
        .frame_active_o(frame_active_o),
        .locked_o      (locked_o)
    );

    logic csi_byte_valid;
    logic [7:0] csi_byte;
    logic csi_byte_ready;
    logic pkt_overflow;
    logic fifo_full;
    logic fifo_empty;
    logic [7:0] fifo_rdata;
    logic dphy_byte_ready;

    csi2_raw10_packetizer #(
        .IMAGE_WIDTH (IMAGE_WIDTH),
        .IMAGE_HEIGHT(IMAGE_HEIGHT),
        .VC          (2'd0)
    ) u_packetizer (
        .clk_i          (clk_sample_i),
        .rst_i          (rst_sample),
        .pixel_valid_i  (pixel_valid),
        .pixel_i        (pixel_data),
        .line_start_i   (line_start),
        .frame_start_i  (frame_start),
        .frame_end_i    (frame_end),
        .byte_ready_i   (~fifo_full),
        .byte_valid_o   (csi_byte_valid),
        .byte_o         (csi_byte),
        .overflow_o     (pkt_overflow)
    );

    cdc_async_fifo #(
        .DATA_WIDTH(8),
        .ADDR_WIDTH(5)
    ) u_csi_fifo (
        .wr_clk_i (clk_sample_i),
        .wr_rst_i (rst_sample),
        .wr_en_i  (csi_byte_valid & ~fifo_full),
        .wr_data_i(csi_byte),
        .full_o   (fifo_full),
        .rd_clk_i (clk_tx_i),
        .rd_rst_i (rst_tx),
        .rd_en_i  (dphy_byte_ready & ~fifo_empty),
        .rd_data_o(fifo_rdata),
        .empty_o  (fifo_empty)
    );

    assign csi_byte_ready = ~fifo_full;
    assign overflow_o = pkt_overflow | (csi_byte_valid & fifo_full);

    lattice_csi2_dphy_tx u_dphy_tx (
        .clk_byte_i   (clk_tx_i),
        .rst_i        (rst_tx),
        .byte_valid_i (~fifo_empty),
        .byte_i       (fifo_rdata),
        .byte_ready_o (dphy_byte_ready),
        .csi_clk_p_o  (csi_clk_p_o),
        .csi_clk_n_o  (csi_clk_n_o),
        .csi_d0_p_o   (csi_d0_p_o),
        .csi_d0_n_o   (csi_d0_n_o)
    );

endmodule
