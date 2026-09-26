`timescale 1ns/1ps
module tb_uart;
    parameter integer DIV = 16;
    reg clk = 0, rst_n = 0;
    reg start = 0;
    reg [7:0] data = 0;
    wire tx, busy;
    reg manual = 1, manual_rx = 1;
    wire rx = manual ? manual_rx : tx;
    wire [7:0] rx_data;
    wire valid;
    integer received = 0, index;
    reg [7:0] expected;
    uart_tx_8n1 #(.CLK_HZ(DIV*1000), .BAUD(1000)) transmitter (.*);
    uart_rx_8n1 #(.CLK_HZ(DIV*1000), .BAUD(1000)) receiver (
        .clk(clk), .rst_n(rst_n), .rx(rx), .data(rx_data), .valid(valid));
    always #5 clk = ~clk;
    always @(posedge clk) begin
        if (valid) begin
            if (manual) $fatal(1, "Malformed frame produced RX data");
            if (rx_data !== expected) $fatal(1, "UART byte mismatch");
            received = received + 1;
        end
    end
    initial begin
        repeat (4) @(negedge clk); rst_n = 1;
        manual_rx = 0;
        repeat (DIV/4) @(negedge clk); manual_rx = 1;
        repeat (2*DIV) @(negedge clk);
        if (received != 0) $fatal(1, "False start accepted");
        manual_rx = 0;
        repeat (10*DIV) @(negedge clk); manual_rx = 1;
        repeat (12*DIV) @(negedge clk);
        if (received != 0) $fatal(1, "Bad stop bit accepted");
        manual = 0;
        for (index = 0; index < 256; index = index + 1) begin
            expected = index; data = index; start = 1;
            @(negedge clk); start = 0;
            wait (received == index + 1);
            wait (!busy);
            repeat (2*DIV) @(negedge clk);
        end
        if (received != 256) $fatal(1, "Incorrect receive count");
        $display("PASS: UART divisor=%0d bytes=%0d false-start and bad-stop rejection", DIV, received);
        $finish;
    end
    initial begin
        repeat (1000000) @(posedge clk);
        $fatal(1, "UART timeout");
    end
endmodule
