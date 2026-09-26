`timescale 1ns / 1ps

// Board-side UART receiver.  This module is deliberately kept outside the
// portable ASIC core.
module uart_rx_8n1 #(
    parameter integer CLK_HZ = 27000000,
    parameter integer BAUD   = 115200
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,
    output reg  [7:0] data,
    output reg        valid
);
    localparam integer CLKS_PER_BIT = CLK_HZ / BAUD;
    localparam integer HALF_BIT     = (CLKS_PER_BIT - 1) / 2;
    localparam integer COUNT_W      = $clog2(CLKS_PER_BIT + 1);

    localparam [1:0] IDLE  = 2'd0;
    localparam [1:0] START = 2'd1;
    localparam [1:0] BITS  = 2'd2;
    localparam [1:0] STOP  = 2'd3;

    reg rx_meta;
    reg rx_sync;
    reg [1:0] state;
    reg [COUNT_W-1:0] clock_count;
    reg [2:0] bit_index;

    always @(posedge clk) begin
        if (!rst_n) begin
            rx_meta     <= 1'b1;
            rx_sync     <= 1'b1;
            data        <= 8'd0;
            valid       <= 1'b0;
            state       <= IDLE;
            clock_count <= {COUNT_W{1'b0}};
            bit_index   <= 3'd0;
        end else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
            valid   <= 1'b0;

            case (state)
                IDLE: begin
                    if (!rx_sync) begin
                        clock_count <= HALF_BIT;
                        state       <= START;
                    end
                end

                START: begin
                    if (clock_count == 0) begin
                        if (!rx_sync) begin
                            clock_count <= CLKS_PER_BIT - 1;
                            bit_index   <= 3'd0;
                            state       <= BITS;
                        end else begin
                            state <= IDLE;
                        end
                    end else begin
                        clock_count <= clock_count - 1'b1;
                    end
                end

                BITS: begin
                    if (clock_count == 0) begin
                        data[bit_index] <= rx_sync;
                        clock_count    <= CLKS_PER_BIT - 1;
                        if (bit_index == 3'd7) begin
                            state <= STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end else begin
                        clock_count <= clock_count - 1'b1;
                    end
                end

                STOP: begin
                    if (clock_count == 0) begin
                        if (rx_sync)
                            valid <= 1'b1;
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
