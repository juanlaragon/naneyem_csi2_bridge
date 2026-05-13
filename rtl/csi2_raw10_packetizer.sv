`timescale 1ns / 1ps

module csi2_raw10_packetizer #(
    parameter int IMAGE_WIDTH  = 320,
    parameter int IMAGE_HEIGHT = 320,
    parameter logic [1:0] VC   = 2'd0
) (
    input  logic clk_i,
    input  logic rst_i,
    input  logic pixel_valid_i,
    input  logic [9:0] pixel_i,
    input  logic line_start_i,
    input  logic frame_start_i,
    input  logic frame_end_i,
    input  logic byte_ready_i,
    output logic byte_valid_o,
    output logic [7:0] byte_o,
    output logic overflow_o
);

    localparam int LINE_BYTES = (IMAGE_WIDTH * 10) / 8;
    localparam logic [15:0] LINE_WORD_COUNT = LINE_BYTES;
    localparam logic [5:0] DT_FRAME_START = 6'h00;
    localparam logic [5:0] DT_FRAME_END   = 6'h01;
    localparam logic [5:0] DT_RAW10       = 6'h2b;

    typedef enum logic [3:0] {
        ST_IDLE,
        ST_FS0, ST_FS1, ST_FS2, ST_FS3,
        ST_LH0, ST_LH1, ST_LH2, ST_LH3,
        ST_PAYLOAD,
        ST_CRC0, ST_CRC1,
        ST_FE0, ST_FE1, ST_FE2, ST_FE3
    } state_t;

    state_t state;
    logic fs_pending;
    logic fe_pending;
    logic line_pending;
    logic [15:0] frame_number;
    logic [23:0] header;
    logic [7:0] header_ecc;
    logic [15:0] crc;
    logic [15:0] crc_next;
    logic [9:0] line_mem [0:IMAGE_WIDTH-1];
    logic [$clog2(IMAGE_WIDTH+1)-1:0] wr_count;
    logic [$clog2(IMAGE_WIDTH+1)-1:0] rd_base;
    logic [2:0] payload_byte_idx;
    logic [8:0] payload_group_count;
    logic [7:0] payload_byte;
    logic payload_byte_valid;

    csi2_ecc u_ecc (
        .header_i(header),
        .ecc_o   (header_ecc)
    );

    csi2_crc16 u_crc (
        .crc_i (crc),
        .data_i(payload_byte),
        .crc_o (crc_next)
    );

    always_comb begin
        unique case (payload_byte_idx)
            3'd0: payload_byte = line_mem[rd_base + 0][9:2];
            3'd1: payload_byte = line_mem[rd_base + 1][9:2];
            3'd2: payload_byte = line_mem[rd_base + 2][9:2];
            3'd3: payload_byte = line_mem[rd_base + 3][9:2];
            default: payload_byte = {
                line_mem[rd_base + 3][1:0],
                line_mem[rd_base + 2][1:0],
                line_mem[rd_base + 1][1:0],
                line_mem[rd_base + 0][1:0]
            };
        endcase
        payload_byte_valid = (state == ST_PAYLOAD);
    end

    task automatic send_header(input logic [5:0] dt, input logic [15:0] wc);
        begin
            header = {wc, VC, dt};
        end
    endtask

    always_ff @(posedge clk_i) begin
        if (rst_i) begin
            state               <= ST_IDLE;
            fs_pending          <= 1'b0;
            fe_pending          <= 1'b0;
            line_pending        <= 1'b0;
            frame_number        <= 16'd0;
            header              <= '0;
            crc                 <= 16'hffff;
            wr_count            <= '0;
            rd_base             <= '0;
            payload_byte_idx    <= '0;
            payload_group_count <= '0;
            byte_valid_o        <= 1'b0;
            byte_o              <= '0;
            overflow_o          <= 1'b0;
        end else begin
            byte_valid_o <= 1'b0;

            if (frame_start_i) begin
                fs_pending   <= 1'b1;
                frame_number <= frame_number + 1'b1;
            end
            if (frame_end_i) begin
                fe_pending <= 1'b1;
            end
            if (line_start_i) begin
                if (line_pending) begin
                    overflow_o <= 1'b1;
                end
                wr_count <= '0;
            end

            if (pixel_valid_i) begin
                if (wr_count < IMAGE_WIDTH) begin
                    line_mem[wr_count] <= pixel_i;
                    if (wr_count == IMAGE_WIDTH-1) begin
                        line_pending <= 1'b1;
                    end
                    wr_count <= wr_count + 1'b1;
                end else begin
                    overflow_o <= 1'b1;
                end
            end

            if (byte_ready_i) begin
                unique case (state)
                    ST_IDLE: begin
                        if (fs_pending) begin
                            fs_pending <= 1'b0;
                            send_header(DT_FRAME_START, frame_number);
                            state <= ST_FS0;
                        end else if (line_pending) begin
                            line_pending        <= 1'b0;
                            payload_byte_idx    <= '0;
                            payload_group_count <= '0;
                            rd_base             <= '0;
                            crc                 <= 16'hffff;
                            send_header(DT_RAW10, LINE_WORD_COUNT);
                            state <= ST_LH0;
                        end else if (fe_pending) begin
                            fe_pending <= 1'b0;
                            send_header(DT_FRAME_END, frame_number);
                            state <= ST_FE0;
                        end
                    end

                    ST_FS0, ST_LH0, ST_FE0: begin
                        byte_valid_o <= 1'b1;
                        byte_o       <= header[7:0];
                        if (state == ST_FS0) state <= ST_FS1;
                        else if (state == ST_LH0) state <= ST_LH1;
                        else state <= ST_FE1;
                    end
                    ST_FS1, ST_LH1, ST_FE1: begin
                        byte_valid_o <= 1'b1;
                        byte_o       <= header[15:8];
                        if (state == ST_FS1) state <= ST_FS2;
                        else if (state == ST_LH1) state <= ST_LH2;
                        else state <= ST_FE2;
                    end
                    ST_FS2, ST_LH2, ST_FE2: begin
                        byte_valid_o <= 1'b1;
                        byte_o       <= header[23:16];
                        if (state == ST_FS2) state <= ST_FS3;
                        else if (state == ST_LH2) state <= ST_LH3;
                        else state <= ST_FE3;
                    end
                    ST_FS3, ST_FE3: begin
                        byte_valid_o <= 1'b1;
                        byte_o       <= header_ecc;
                        state        <= ST_IDLE;
                    end
                    ST_LH3: begin
                        byte_valid_o <= 1'b1;
                        byte_o       <= header_ecc;
                        state        <= ST_PAYLOAD;
                    end

                    ST_PAYLOAD: begin
                        byte_valid_o <= payload_byte_valid;
                        byte_o       <= payload_byte;
                        crc          <= crc_next;
                        if (payload_byte_idx == 3'd4) begin
                            payload_byte_idx <= '0;
                            rd_base          <= rd_base + 3'd4;
                            if (payload_group_count == (IMAGE_WIDTH/4)-1) begin
                                state <= ST_CRC0;
                            end else begin
                                payload_group_count <= payload_group_count + 1'b1;
                            end
                        end else begin
                            payload_byte_idx <= payload_byte_idx + 1'b1;
                        end
                    end

                    ST_CRC0: begin
                        byte_valid_o <= 1'b1;
                        byte_o       <= crc[7:0];
                        state        <= ST_CRC1;
                    end
                    ST_CRC1: begin
                        byte_valid_o <= 1'b1;
                        byte_o       <= crc[15:8];
                        state        <= ST_IDLE;
                    end

                    default: state <= ST_IDLE;
                endcase
            end
        end
    end

endmodule
