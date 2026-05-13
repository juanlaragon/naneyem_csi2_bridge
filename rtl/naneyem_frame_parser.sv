`timescale 1ns / 1ps

module naneyem_frame_parser #(
    parameter int IMAGE_WIDTH      = 320,
    parameter int IMAGE_HEIGHT     = 320,
    parameter int ROW_PREFIX_WORDS = 8,
    parameter int EOF_WORDS        = 8,
    parameter logic START_BIT      = 1'b0,
    parameter logic STOP_BIT       = 1'b1
) (
    input  logic clk_i,
    input  logic rst_i,
    input  logic bit_valid_i,
    input  logic bit_i,
    output logic pixel_valid_o,
    output logic [9:0] pixel_o,
    output logic line_start_o,
    output logic frame_start_o,
    output logic frame_end_o,
    output logic frame_active_o,
    output logic locked_o
);

    typedef enum logic [1:0] {
        ST_PREFIX,
        ST_PIXELS,
        ST_EOF
    } state_t;

    state_t state;
    logic [11:0] shreg;
    logic [3:0] bit_count;
    logic word_valid;
    logic [9:0] word_payload;
    logic [$clog2(IMAGE_WIDTH+1)-1:0] x_count;
    logic [$clog2(IMAGE_HEIGHT+1)-1:0] y_count;
    logic [$clog2(ROW_PREFIX_WORDS+1)-1:0] prefix_count;
    logic [$clog2(EOF_WORDS+1)-1:0] eof_count;
    logic [3:0] good_words;
    logic [11:0] next_word;

    always_comb begin
        next_word    = {shreg[10:0], bit_i};
        word_valid   = 1'b0;
        word_payload = shreg[10:1];
        if (bit_count == 4'd11 && bit_valid_i) begin
            word_valid   = (next_word[11] == START_BIT) &&
                           (next_word[0]  == STOP_BIT);
            word_payload = next_word[10:1];
        end
    end

    always_ff @(posedge clk_i) begin
        if (rst_i) begin
            shreg          <= '0;
            bit_count      <= '0;
            state          <= ST_PREFIX;
            x_count        <= '0;
            y_count        <= '0;
            prefix_count   <= '0;
            eof_count      <= '0;
            good_words     <= '0;
            pixel_valid_o  <= 1'b0;
            pixel_o        <= '0;
            line_start_o   <= 1'b0;
            frame_start_o  <= 1'b0;
            frame_end_o    <= 1'b0;
            frame_active_o <= 1'b0;
            locked_o       <= 1'b0;
        end else begin
            pixel_valid_o <= 1'b0;
            line_start_o  <= 1'b0;
            frame_start_o <= 1'b0;
            frame_end_o   <= 1'b0;

            if (bit_valid_i) begin
                shreg <= {shreg[10:0], bit_i};
                if (bit_count == 4'd11) begin
                    bit_count <= '0;
                end else begin
                    bit_count <= bit_count + 1'b1;
                end
            end

            if (word_valid) begin
                if (good_words != 4'hf) begin
                    good_words <= good_words + 1'b1;
                end
                locked_o <= (good_words >= 4'd7);

                unique case (state)
                    ST_PREFIX: begin
                        frame_active_o <= 1'b1;
                        if (y_count == '0 && prefix_count == '0) begin
                            frame_start_o <= 1'b1;
                        end
                        if (prefix_count == ROW_PREFIX_WORDS-1) begin
                            prefix_count <= '0;
                            x_count      <= '0;
                            line_start_o <= 1'b1;
                            state        <= ST_PIXELS;
                        end else begin
                            prefix_count <= prefix_count + 1'b1;
                        end
                    end

                    ST_PIXELS: begin
                        pixel_valid_o <= 1'b1;
                        pixel_o       <= word_payload;
                        if (x_count == IMAGE_WIDTH-1) begin
                            x_count <= '0;
                            if (y_count == IMAGE_HEIGHT-1) begin
                                y_count <= '0;
                                state   <= ST_EOF;
                            end else begin
                                y_count <= y_count + 1'b1;
                                state   <= ST_PREFIX;
                            end
                        end else begin
                            x_count <= x_count + 1'b1;
                        end
                    end

                    ST_EOF: begin
                        if (eof_count == EOF_WORDS-1) begin
                            eof_count      <= '0;
                            frame_end_o    <= 1'b1;
                            frame_active_o <= 1'b0;
                            state          <= ST_PREFIX;
                        end else begin
                            eof_count <= eof_count + 1'b1;
                        end
                    end

                    default: state <= ST_PREFIX;
                endcase
            end else if (bit_valid_i && bit_count == 4'd11) begin
                good_words   <= '0;
                locked_o     <= 1'b0;
                state        <= ST_PREFIX;
                prefix_count <= '0;
                x_count      <= '0;
                y_count      <= '0;
            end
        end
    end

endmodule
