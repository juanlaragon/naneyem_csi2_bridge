`timescale 1ns / 1ps

module csi2_crc16 (
    input  logic [15:0] crc_i,
    input  logic [7:0] data_i,
    output logic [15:0] crc_o
);

    integer i;
    logic [15:0] c;
    logic fb;

    always_comb begin
        c = crc_i;
        for (i = 0; i < 8; i = i + 1) begin
            fb = c[0] ^ data_i[i];
            c = {1'b0, c[15:1]};
            if (fb) begin
                c = c ^ 16'h8408;
            end
        end
        crc_o = c;
    end

endmodule

