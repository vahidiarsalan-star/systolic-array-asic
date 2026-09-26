`timescale 1ns / 1ps

module tb_systolic_array_4x4;
    localparam integer N = 4;
    localparam integer DATA_W = 8;
    localparam integer ACC_W = 32;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg clear = 1'b0;
    reg input_valid = 1'b0;
    reg [N*DATA_W-1:0] a_in = '0;
    reg [N*DATA_W-1:0] b_in = '0;
    wire [N*N*ACC_W-1:0] c_out;
    wire result_valid;

    integer a [0:N-1][0:N-1];
    integer b [0:N-1][0:N-1];
    integer expected [0:N-1][0:N-1];
    integer i, j, k, t, got;

    systolic_array_4x4 #(.DATA_W(DATA_W), .ACC_W(ACC_W)) dut (
        .clk(clk), .rst_n(rst_n), .clear(clear), .input_valid(input_valid),
        .a_in(a_in), .b_in(b_in), .c_out(c_out), .result_valid(result_valid)
    );

    always #5 clk = ~clk;

    initial begin
        // Signed INT8 matrices containing positive and negative values.
        for (i = 0; i < N; i = i + 1)
            for (j = 0; j < N; j = j + 1) begin
                a[i][j] = ((i*71 + j*37 + 11) % 255) - 127;
                b[i][j] = ((i*43 + j*83 + 19) % 255) - 127;
                expected[i][j] = 0;
            end
        // Exercise both signed INT8 endpoints explicitly.
        a[0][0] = -128;
        a[0][1] = 127;
        b[0][0] = -128;
        b[1][0] = 127;
        for (i = 0; i < N; i = i + 1)
            for (j = 0; j < N; j = j + 1)
                for (k = 0; k < N; k = k + 1)
                    expected[i][j] = expected[i][j] + a[i][k] * b[k][j];

        // Drive control and data on the falling edge, leaving a full half
        // cycle of setup time before the DUT samples on the rising edge.
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        clear = 1'b1;
        @(posedge clk);
        @(negedge clk);
        clear = 1'b0;

        // Skew the A rows and B columns to align products diagonally.
        for (t = 0; t < 3*N-1; t = t + 1) begin
            @(negedge clk);
            a_in = '0;
            b_in = '0;
            for (i = 0; i < N; i = i + 1) begin
                if ((t >= i) && ((t-i) < N))
                    a_in[i*DATA_W +: DATA_W] = a[i][t-i];
                if ((t >= i) && ((t-i) < N))
                    b_in[i*DATA_W +: DATA_W] = b[t-i][i];
            end
            input_valid = 1'b1;
            @(posedge clk);
        end
        @(negedge clk);
        input_valid = 1'b0;
        a_in = '0;
        b_in = '0;

        #1;
        if (!result_valid) begin
            $display("FAIL: result_valid did not assert at the expected time");
            $fatal;
        end
        for (i = 0; i < N; i = i + 1)
            for (j = 0; j < N; j = j + 1) begin
                got = $signed(c_out[(i*N+j)*ACC_W +: ACC_W]);
                if (got !== expected[i][j]) begin
                    $display("FAIL C[%0d][%0d]: expected %0d, got %0d", i, j, expected[i][j], got);
                    $fatal;
                end
            end
        $display("PASS: signed INT8 4x4 systolic-array matrix multiply verified");
        $finish;
    end
endmodule
