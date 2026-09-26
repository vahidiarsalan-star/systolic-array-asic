`timescale 1ns / 1ps

// Board-side UART transmitter.  A byte is accepted when start is high while
// busy is low.  Data is sent LSB first with one start and one stop bit.
module uart_tx_8n1 #(
    parameter integer CLK_HZ = 27000000,
    parameter integer BAUD   = 115200
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] data,
    input  wire       start,
    output reg        tx,
    output reg        busy
);
    localparam integer CLKS_PER_BIT = CLK_HZ / BAUD;
    localparam integer COUNT_W      = $clog2(CLKS_PER_BIT + 1);

    localparam [1:0] IDLE  = 2'd0;
    localparam [1:0] START = 2'd1;
    localparam [1:0] BITS  = 2'd2;
    localparam [1:0] STOP  = 2'd3;

    reg [1:0] state;
    reg [COUNT_W-1:0] clock_count;
    reg [2:0] bit_index;
    reg [7:0] data_latch;

    always @(posedge clk) begin
        if (!rst_n) begin
            tx          <= 1'b1;
            busy        <= 1'b0;
            state       <= IDLE;
            clock_count <= {COUNT_W{1'b0}};
            bit_index   <= 3'd0;
            data_latch  <= 8'd0;
        end else begin
            case (state)
                IDLE: begin
                    tx   <= 1'b1;
                    busy <= 1'b0;
                    if (start) begin
                        data_latch  <= data;
                        tx          <= 1'b0;
                        busy        <= 1'b1;
                        clock_count <= CLKS_PER_BIT - 1;
                        state       <= START;
                    end
                end

                START: begin
                    if (clock_count == 0) begin
                        tx          <= data_latch[0];
                        bit_index   <= 3'd0;
                        clock_count <= CLKS_PER_BIT - 1;
                        state       <= BITS;
                    end else begin
                        clock_count <= clock_count - 1'b1;
                    end
                end

                BITS: begin
                    if (clock_count == 0) begin
                        clock_count <= CLKS_PER_BIT - 1;
                        if (bit_index == 3'd7) begin
                            tx    <= 1'b1;
                            state <= STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                            tx        <= data_latch[bit_index + 1'b1];
                        end
                    end else begin
                        clock_count <= clock_count - 1'b1;
                    end
                end

                STOP: begin
                    if (clock_count == 0) begin
                        tx    <= 1'b1;
                        busy  <= 1'b0;
                        state <= IDLE;
                    end else begin
                        clock_count <= clock_count - 1'b1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
