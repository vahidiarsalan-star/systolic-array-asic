`timescale 1ns / 1ps

// Streaming signed N x N matrix-multiply systolic array.
//
// Each packed input lane is a DATA_W-bit two's-complement value.  Products
// are accumulated into signed ACC_W-bit registers; 32-bit accumulation is
// the default used by common INT8 inference datapaths.
module systolic_array #(
    parameter integer N       = 4,
    parameter integer DATA_W  = 8,
    parameter integer ACC_W   = 32
) (
    input  wire                   clk,
    input  wire                   rst_n,
    input  wire                   clear,
    input  wire                   input_valid,
    input  wire [N*DATA_W-1:0]   a_in,
    input  wire [N*DATA_W-1:0]   b_in,
    output wire [N*N*ACC_W-1:0] c_out,
    output reg                    result_valid
);

    localparam integer LAST_INPUT_CYCLE = 3 * N - 2;

    reg signed [DATA_W-1:0] a_pipe [0:N*N-1];
    reg signed [DATA_W-1:0] b_pipe [0:N*N-1];
    reg signed [ACC_W-1:0]  accumulator [0:N*N-1];
    integer input_cycle;
    integer row;
    integer col;
    integer index;

    genvar g;
    generate
        for (g = 0; g < N*N; g = g + 1) begin : OUTPUT_PACKING
            assign c_out[g*ACC_W +: ACC_W] = accumulator[g];
        end
    endgenerate

    always @(posedge clk) begin
        if (!rst_n || clear) begin
            input_cycle <= 0;
            result_valid <= 1'b0;
            for (index = 0; index < N*N; index = index + 1) begin
                a_pipe[index] <= {DATA_W{1'b0}};
                b_pipe[index] <= {DATA_W{1'b0}};
                accumulator[index] <= {ACC_W{1'b0}};
            end
        end else begin
            result_valid <= 1'b0;
            if (input_valid) begin
                // All PEs update together.  Nonblocking assignments make
                // a_pipe and b_pipe advance one cell per clock.
                for (row = 0; row < N; row = row + 1) begin
                    for (col = 0; col < N; col = col + 1) begin
                        index = row*N + col;
                        if (col == 0)
                            a_pipe[index] <= a_in[row*DATA_W +: DATA_W];
                        else
                            a_pipe[index] <= a_pipe[index-1];

                        if (row == 0)
                            b_pipe[index] <= b_in[col*DATA_W +: DATA_W];
                        else
                            b_pipe[index] <= b_pipe[index-N];

                        accumulator[index] <= accumulator[index]
                                            + ($signed(a_pipe[index])
                                               * $signed(b_pipe[index]));
                    end
                end

                if (input_cycle == LAST_INPUT_CYCLE)
                    result_valid <= 1'b1;
                input_cycle <= input_cycle + 1;
            end
        end
    end
endmodule
