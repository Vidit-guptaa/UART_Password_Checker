`timescale 1ns/1ps

module UART_rx_Byte_adapter (
    input  wire       clk,
    input  wire       reset,

    // UART RX FIFO interface
    input  wire       rx_fifo_empty,
    output reg        rx_rd_en,
    input  wire [7:0]  rx_rd_data,
    input  wire       rx_rd_valid,

    // Password controller interface
    output reg  [7:0]  byte_data,
    output reg        byte_valid,
    input  wire       byte_ready
);

    localparam [1:0] A_IDLE = 2'd0,
                     A_WAIT = 2'd1,
                     A_HOLD = 2'd2;

    reg [1:0] state;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state      <= A_IDLE;
            rx_rd_en   <= 1'b0;
            byte_data  <= 8'b0;
            byte_valid <= 1'b0;
        end else begin
            // Default to no FIFO read request.
            rx_rd_en <= 1'b0;

            case (state)

                A_IDLE: begin
                    if (!rx_fifo_empty) begin
                        rx_rd_en <= 1'b1;
                        state    <= A_WAIT;
                    end
                end

                A_WAIT: begin
                    if (rx_rd_valid) begin
                        byte_data  <= rx_rd_data;
                        byte_valid <= 1'b1;
                        state      <= A_HOLD;
                    end
                end

                A_HOLD: begin
                    if (byte_valid && byte_ready) begin
                        byte_valid <= 1'b0;
                        state      <= A_IDLE;
                    end
                end

                default: begin
                    state      <= A_IDLE;
                    byte_valid <= 1'b0;
                end

            endcase
        end
    end

endmodule
