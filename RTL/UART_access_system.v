`timescale 1ns/1ps

module UART_access_system #(
    parameter CLK_FREQ      = 50000000,
    parameter BAUD_RATE     = 9600,
    parameter OVERSAMPLE    = 16,
    parameter TX_FIFO_DEPTH = 16,
    parameter RX_FIFO_DEPTH = 16
) (
    input  wire clk,
    input  wire reset,

    input  wire rx,
    output wire tx,

    output wire unlocked,
    output wire tx_busy,
    output wire parity_error,
    output wire framing_error,
    output wire rx_overflow
);

    // UART TX FIFO signals
    wire       tx_wr_en;
    wire [7:0] tx_wr_data;
    wire       tx_fifo_full;

    // UART RX FIFO signals
    wire       rx_rd_en;
    wire [7:0] rx_rd_data;
    wire       rx_rd_valid;
    wire       rx_fifo_empty;

    UART_SYSTEM #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE),
        .OVERSAMPLE(OVERSAMPLE),
        .TX_FIFO_DEPTH(TX_FIFO_DEPTH),
        .RX_FIFO_DEPTH(RX_FIFO_DEPTH)
    ) uart_system (
        .clk           (clk),
        .reset         (reset),

        .tx_wr_en      (tx_wr_en),
        .tx_wr_data    (tx_wr_data),
        .tx            (tx),
        .tx_busy       (tx_busy),
        .tx_fifo_full  (tx_fifo_full),
        .tx_fifo_empty (),

        .rx            (rx),
        .rx_rd_en      (rx_rd_en),
        .rx_rd_data    (rx_rd_data),
        .rx_rd_valid   (rx_rd_valid),
        .rx_fifo_full  (),
        .rx_fifo_empty (rx_fifo_empty),

        .parity_error  (parity_error),
        .framing_error (framing_error),
        .rx_overflow   (rx_overflow)
    );

// Adapter to password controller
wire [7:0] byte_data;
wire       byte_valid;
wire       byte_ready;

// Password controller to TX FIFO
wire [7:0] response_data;
wire       response_valid;
wire       response_ready;

// RX byte adapter
UART_rx_Byte_adapter rx_adapter (
    .clk           (clk),
    .reset         (reset),
    .rx_fifo_empty (rx_fifo_empty),
    .rx_rd_en      (rx_rd_en),
    .rx_rd_data    (rx_rd_data),
    .rx_rd_valid   (rx_rd_valid),
    .byte_data     (byte_data),
    .byte_valid    (byte_valid),
    .byte_ready    (byte_ready)
);

// Password controller
password_controller controller (
    .clk            (clk),
    .reset          (reset),
    .data_in        (byte_data),
    .in_valid       (byte_valid),
    .in_ready       (byte_ready),
    .response_data  (response_data),
    .response_valid (response_valid),
    .response_ready (response_ready),
    .unlocked       (unlocked)
);

// Response handshake with UART TX FIFO
assign response_ready = !tx_fifo_full;

assign tx_wr_en   = response_valid && response_ready;
assign tx_wr_data = response_data;

endmodule
