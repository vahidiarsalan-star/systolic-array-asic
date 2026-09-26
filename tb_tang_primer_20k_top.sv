`timescale 1ns / 1ps

module tb_tang_primer_20k_top;
    localparam integer N = 8;
    localparam integer CLK_HZ = 1600000;
    localparam integer BAUD = 100000;
    localparam integer CLKS_PER_BIT = CLK_HZ / BAUD;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg uart_rx = 1'b1;
    wire uart_tx;

    integer matrix_a [0:N*N-1];
    integer matrix_b [0:N*N-1];
    integer expected [0:N*N-1];
    integer row;
    integer col;
    integer inner;
    integer byte_index;
    integer got;
    reg [7:0] received_byte;
    reg [31:0] received_word;

    tang_primer_20k_top #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .uart_rx(uart_rx),
        .uart_tx(uart_tx)
    );

    always #5 clk = ~clk;

    task uart_send_byte;
        input [7:0] value;
        integer bit_number;
        begin
            @(negedge clk);
            uart_rx = 1'b0;
            repeat (CLKS_PER_BIT) @(negedge clk);
            for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                uart_rx = value[bit_number];
                repeat (CLKS_PER_BIT) @(negedge clk);
            end
            uart_rx = 1'b1;
            repeat (CLKS_PER_BIT) @(negedge clk);
        end
    endtask

    task uart_receive_byte;
        output [7:0] value;
        integer bit_number;
        begin
            @(negedge uart_tx);
            repeat (CLKS_PER_BIT + CLKS_PER_BIT/2) @(posedge clk);
            for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                value[bit_number] = uart_tx;
                repeat (CLKS_PER_BIT) @(posedge clk);
            end
            if (!uart_tx) begin
                $display("FAIL: UART stop bit was low");
                $fatal;
            end
        end
    endtask

    initial begin
        for (row = 0; row < N; row = row + 1)
            for (col = 0; col < N; col = col + 1) begin
                matrix_a[row*N + col] =
                    ((row*71 + col*37 + 11) % 255) - 127;
                matrix_b[row*N + col] =
                    ((row*43 + col*83 + 19) % 255) - 127;
                expected[row*N + col] = 0;
            end

        matrix_a[0] = -128;
        matrix_a[1] = 127;
        matrix_b[0] = -128;
        matrix_b[N] = 127;

        for (row = 0; row < N; row = row + 1)
            for (col = 0; col < N; col = col + 1)
                for (inner = 0; inner < N; inner = inner + 1)
                    expected[row*N + col] = expected[row*N + col]
                        + matrix_a[row*N + inner]
                        * matrix_b[inner*N + col];

        repeat (5) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);

        uart_send_byte(8'hA5);
        for (row = 0; row < N*N; row = row + 1)
            uart_send_byte(matrix_a[row]);
        for (row = 0; row < N*N; row = row + 1)
            uart_send_byte(matrix_b[row]);

        uart_receive_byte(received_byte);
        if (received_byte !== 8'h5A) begin
            $display("FAIL: response header was 0x%02x, expected 0x5A",
                     received_byte);
            $fatal;

        end

        for (row = 0; row < N*N; row = row + 1) begin
            received_word = 32'd0;
            for (byte_index = 0; byte_index < 4; byte_index = byte_index + 1) begin
                uart_receive_byte(received_byte);
                received_word[byte_index*8 +: 8] = received_byte;
            end
            got = $signed(received_word);
            if (got !== expected[row]) begin
                $display("FAIL: result %0d was %0d, expected %0d",
                         row, got, expected[row]);
                $fatal;
            end
        end

        $display("PASS: Tang Primer UART-to-8x8-array path verified");
        $finish;
    end

    initial begin
        #5000000;
        $display("FAIL: testbench timeout");
        $fatal;
    end
endmodule
