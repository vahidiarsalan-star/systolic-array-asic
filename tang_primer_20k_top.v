`timescale 1ns / 1ps

// Tang Primer 20K hardware wrapper for the portable 8x8 ASIC compute core.
//
// UART request, 8N1:
//   0xA5
//   64 bytes: matrix A, signed INT8, row-major
//   64 bytes: matrix B, signed INT8, row-major
//
// UART response, 8N1:
//   0x5A
//   64 signed INT32 results, row-major, little-endian (256 bytes)
module tang_primer_20k_top #(
    parameter integer CLK_HZ = 27000000,
    parameter integer BAUD   = 115200
) (
    input  wire clk,
    input  wire rst_n,
    input  wire uart_rx,
    output wire uart_tx
);
    localparam integer N = 8;
    localparam integer DATA_W = 8;
    localparam integer ACC_W = 32;
    localparam integer LAST_FEED_CYCLE = 3*N - 2;

    localparam [3:0] WAIT_COMMAND = 4'd0;
    localparam [3:0] LOAD_A       = 4'd1;
    localparam [3:0] LOAD_B       = 4'd2;
    localparam [3:0] CLEAR_ARRAY  = 4'd3;
    localparam [3:0] FEED_ARRAY   = 4'd4;
    localparam [3:0] WAIT_RESULT  = 4'd5;
    localparam [3:0] SEND_HEADER  = 4'd6;
    localparam [3:0] SEND_RESULTS = 4'd7;
    localparam [3:0] WAIT_TX_DONE = 4'd8;

    reg [3:0] state;
    reg [5:0] load_index;
    reg [4:0] feed_cycle;
    reg [5:0] result_word_index;
    reg [1:0] result_byte_index;

    reg signed [7:0] matrix_a [0:63];
    reg signed [7:0] matrix_b [0:63];

    wire [7:0] rx_data;
    wire rx_valid;
    wire tx_busy;
    wire tx_start;
    wire [7:0] tx_data;

    reg [N*DATA_W-1:0] a_stream;
    reg [N*DATA_W-1:0] b_stream;
    wire [N*N*ACC_W-1:0] array_result;
    wire array_result_valid;
    wire array_clear;
    wire array_input_valid;

    wire [31:0] selected_result_word;
    wire [7:0] selected_result_byte;

    integer lane;

    assign array_clear       = (state == CLEAR_ARRAY);
    assign array_input_valid = (state == FEED_ARRAY);

    assign selected_result_word =
        array_result[result_word_index*ACC_W +: ACC_W];
    assign selected_result_byte =
        selected_result_word[result_byte_index*8 +: 8];

    assign tx_start = ((state == SEND_HEADER) ||
                       (state == SEND_RESULTS)) && !tx_busy;
    assign tx_data = (state == SEND_HEADER) ? 8'h5A : selected_result_byte;

    // Convert the two row-major matrices into the time-skewed edge streams
    // required by the systolic array.
    always @* begin
        a_stream = {N*DATA_W{1'b0}};
        b_stream = {N*DATA_W{1'b0}};
        for (lane = 0; lane < N; lane = lane + 1) begin
            if ((feed_cycle >= lane) && ((feed_cycle - lane) < N)) begin
                a_stream[lane*DATA_W +: DATA_W] =
                    matrix_a[lane*N + (feed_cycle - lane)];
                b_stream[lane*DATA_W +: DATA_W] =
                    matrix_b[(feed_cycle - lane)*N + lane];
            end
        end
    end

    uart_rx_8n1 #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) u_uart_rx (
        .clk(clk), .rst_n(rst_n), .rx(uart_rx),
        .data(rx_data), .valid(rx_valid)
    );

    uart_tx_8n1 #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) u_uart_tx (
        .clk(clk), .rst_n(rst_n), .data(tx_data), .start(tx_start),
        .tx(uart_tx), .busy(tx_busy)
    );

    systolic_array_8x8 #(.DATA_W(DATA_W), .ACC_W(ACC_W)) u_array (
        .clk(clk),
        .rst_n(rst_n),
        .clear(array_clear),
        .input_valid(array_input_valid),
        .a_in(a_stream),
        .b_in(b_stream),
        .c_out(array_result),
        .result_valid(array_result_valid)
    );

    always @(posedge clk) begin
        if (!rst_n) begin
            state             <= WAIT_COMMAND;
            load_index        <= 6'd0;
            feed_cycle        <= 5'd0;
            result_word_index <= 6'd0;
            result_byte_index <= 2'd0;
        end else begin
            case (state)
                WAIT_COMMAND: begin
                    if (rx_valid && (rx_data == 8'hA5)) begin
                        load_index <= 6'd0;
                        state      <= LOAD_A;
                    end
                end

                LOAD_A: begin
                    if (rx_valid) begin
                        matrix_a[load_index] <= rx_data;
                        if (load_index == 6'd63) begin
                            load_index <= 6'd0;
                            state      <= LOAD_B;
                        end else begin
                            load_index <= load_index + 1'b1;
                        end
                    end
                end

                LOAD_B: begin
                    if (rx_valid) begin
                        matrix_b[load_index] <= rx_data;
                        if (load_index == 6'd63) begin
                            feed_cycle <= 5'd0;
                            state      <= CLEAR_ARRAY;
                        end else begin
                            load_index <= load_index + 1'b1;
                        end
                    end
                end

                CLEAR_ARRAY: begin
                    feed_cycle <= 5'd0;
                    state      <= FEED_ARRAY;
                end

                FEED_ARRAY: begin
                    if (feed_cycle == LAST_FEED_CYCLE) begin
                        state <= WAIT_RESULT;
                    end else begin
                        feed_cycle <= feed_cycle + 1'b1;
                    end
                end

                WAIT_RESULT: begin
                    if (array_result_valid) begin
                        result_word_index <= 6'd0;
                        result_byte_index <= 2'd0;
                        state             <= SEND_HEADER;
                    end
                end

                SEND_HEADER: begin
                    if (!tx_busy)
                        state <= SEND_RESULTS;
                end

                SEND_RESULTS: begin
                    if (!tx_busy) begin
                        if ((result_word_index == 6'd63)
                            && (result_byte_index == 2'd3)) begin
                            state <= WAIT_TX_DONE;
                        end else if (result_byte_index == 2'd3) begin
                            result_byte_index <= 2'd0;
                            result_word_index <= result_word_index + 1'b1;
                        end else begin
                            result_byte_index <= result_byte_index + 1'b1;
                        end
                    end
                end

                WAIT_TX_DONE: begin
                    if (!tx_busy)
                        state <= WAIT_COMMAND;
                end

                default: state <= WAIT_COMMAND;
            endcase
        end
    end
endmodule
