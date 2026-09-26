`timescale 1ns / 1ps

module systolic_array_8x8 #(
    parameter integer DATA_W = 8,
    parameter integer ACC_W  = 32
) (
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 clear,
    input  wire                 input_valid,
    input  wire [8*DATA_W-1:0] a_in,
    input  wire [8*DATA_W-1:0] b_in,
    output wire [64*ACC_W-1:0] c_out,
    output wire                 result_valid
);
    systolic_array #(.N(8), .DATA_W(DATA_W), .ACC_W(ACC_W)) u_array (
        .clk(clk), .rst_n(rst_n), .clear(clear), .input_valid(input_valid),
        .a_in(a_in), .b_in(b_in), .c_out(c_out), .result_valid(result_valid)
    );
endmodule
