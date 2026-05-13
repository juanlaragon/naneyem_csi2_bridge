`timescale 1ns / 1ps

(* black_box, syn_black_box *)
module lattice_csi2_dphy_tx (
    input  logic clk_byte_i,
    input  logic rst_i,
    input  logic byte_valid_i,
    input  logic [7:0] byte_i,
    output logic byte_ready_o,
    output logic csi_clk_p_o,
    output logic csi_clk_n_o,
    output logic csi_d0_p_o,
    output logic csi_d0_n_o
);

`ifndef SYNTHESIS
    assign byte_ready_o = 1'b1;
    assign csi_clk_p_o  = clk_byte_i;
    assign csi_clk_n_o  = ~clk_byte_i;
    assign csi_d0_p_o   = byte_valid_i ^ byte_i[0] ^ rst_i;
    assign csi_d0_n_o   = ~(byte_valid_i ^ byte_i[0] ^ rst_i);
`endif

endmodule

