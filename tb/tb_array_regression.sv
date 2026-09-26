`timescale 1ns/1ps
// Python supplies operands and independently calculated, row-major results.
module tb_array_regression;
    parameter integer N = 4;
    parameter integer CASES = 72;
    localparam integer WORDS = N*N;
    reg clk = 0, rst_n = 0, clear = 0, input_valid = 0;
    reg [N*8-1:0] a_in = 0, b_in = 0;
    wire [WORDS*32-1:0] c_out;
    wire result_valid;
    reg [31:0] vectors [0:CASES*WORDS*3-1];
    reg [WORDS*32-1:0] held;
    string vector_file;
    integer test_id, t, lane, pos, base;
    systolic_array #(.N(N)) dut (.*);
    always #5 clk = ~clk;

    task idle_check;
        begin
            @(negedge clk);
            input_valid = 0;
            a_in = '1;
            b_in = '1;
            held = c_out;
            @(posedge clk); #1;
            if (c_out !== held || result_valid !== 0)
                $fatal(1, "N=%0d case=%0d idle changed state or asserted done", N, test_id);
        end
    endtask

    initial begin
        if (!$value$plusargs("VECTORS=%s", vector_file))
            $fatal(1, "Missing VECTORS file");
        $readmemh(vector_file, vectors);
        repeat (2) @(negedge clk);
        rst_n = 1;
        for (test_id = 0; test_id < CASES; test_id = test_id + 1) begin
            base = test_id*WORDS*3;
            @(negedge clk); clear = 1; input_valid = 0;
            @(posedge clk); #1;
            if (c_out !== '0 || result_valid !== 0) $fatal(1, "Clear failed");
            @(negedge clk); clear = 0;

            // Abort nonzero work, with input_valid still high, before recovery.
            if (test_id == 6 || test_id == 7) begin
                a_in = {N{8'd7}}; b_in = {N{8'd9}}; input_valid = 1;
                repeat (4) @(negedge clk);
                if (c_out === '0) $fatal(1, "Abort test did not create partial work");
                if (test_id == 6) rst_n = 0; else clear = 1;
                @(posedge clk); #1;
                if (c_out !== '0 || result_valid !== 0) $fatal(1, "Abort failed");
                @(negedge clk); rst_n = 1; clear = 0; input_valid = 0;
            end
            for (t = 0; t < 3*N-1; t = t + 1) begin
                // Pauses include the cycle immediately before completion.
                if ((test_id % 2) != 0 && ((t % 3) == 1 || t == 3*N-2))
                    repeat (2) idle_check;
                @(negedge clk);
                a_in = 0; b_in = 0; input_valid = 1;
                for (lane = 0; lane < N; lane = lane + 1) begin
                    if (t >= lane && t-lane < N) begin
                        a_in[lane*8 +: 8] = vectors[base + lane*N + t-lane];
                        b_in[lane*8 +: 8] = vectors[base + WORDS + (t-lane)*N + lane];
                    end
                end
                @(posedge clk); #1;
                if (result_valid !== (t == 3*N-2))
                    $fatal(1, "N=%0d case=%0d wrong done timing at enabled cycle %0d", N, test_id, t);
            end
            for (pos = 0; pos < WORDS; pos = pos + 1)
                if (c_out[pos*32 +: 32] !== vectors[base + 2*WORDS + pos])
                    $fatal(1, "N=%0d case=%0d result=%0d expected=%0d got=%0d",
                           N, test_id, pos, $signed(vectors[base+2*WORDS+pos]),
                           $signed(c_out[pos*32 +: 32]));
            repeat (3) idle_check;
        end
        $display("PASS: array regression N=%0d cases=%0d results=%0d", N, CASES, CASES*WORDS);
        $finish;
    end
    initial begin
        #10000000;
        $fatal(1, "Array regression timeout");
    end
endmodule
