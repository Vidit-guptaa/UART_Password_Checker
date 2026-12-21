`timescale 1ns/1ps

module UART_rx_Byte_adapter_tb;

    reg clk;
    reg reset;

    // FIFO write interface
    reg        wr_en;
    reg [7:0]  wr_data;

    // FIFO to adapter
    wire        rx_fifo_empty;
    wire        rx_fifo_full;
    wire        rx_rd_en;
    wire [7:0]  rx_rd_data;
    wire        rx_rd_valid;

    // Adapter to controller
    wire [7:0] byte_data;
    wire       byte_valid;
    reg        byte_ready;

    Sync_FIFO #(
        .DATA_WIDTH(8),
        .DEPTH(4)
    ) fifo (
        .clk      (clk),
        .reset    (reset),
        .wr_en    (wr_en),
        .wr_data  (wr_data),
        .rd_en    (rx_rd_en),
        .rd_data  (rx_rd_data),
        .rd_valid (rx_rd_valid),
        .full     (rx_fifo_full),
        .empty    (rx_fifo_empty)
    );

    UART_rx_Byte_adapter dut (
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

    initial begin
        clk = 1'b0;
        forever #10 clk = ~clk;
    end

    initial begin
        reset      = 1'b1;
        wr_en      = 1'b0;
        wr_data    = 8'b0;
        byte_ready = 1'b0;

        #40;
        reset = 1'b0;
    end

    initial begin
        $dumpfile("UART_rx_Byte_adapter.vcd");
        $dumpvars(0, UART_rx_Byte_adapter_tb);
    end

    initial begin
    @(negedge reset);

    // Write ASCII L into the FIFO.
    @(negedge clk);
    wr_data = 8'h4C;
    wr_en   = 1'b1;

    @(negedge clk);
    wr_en = 1'b0;

    // Wait for the adapter to capture the byte.
    wait (byte_valid === 1'b1);
    @(negedge clk);

    // Keep the controller unready for five clock cycles.
    repeat (5) begin
        if ((byte_valid !== 1'b1) ||
            (byte_data !== 8'h4C)) begin
            $display("FAIL: Adapter lost byte during backpressure");
            $finish;
        end

        @(negedge clk);
    end

    $display("PASS: Adapter held byte during backpressure");

    // Accept the byte on the next rising edge.
    byte_ready = 1'b1;
    @(negedge clk);
    byte_ready = 1'b0;

    if ((byte_valid !== 1'b0) ||
        (rx_fifo_empty !== 1'b1)) begin
        $display("FAIL: Adapter did not complete the transfer");
        $finish;
    end

    $display("PASS: Adapter transfer completed");
    $finish;
end

initial begin
    #5000;
    $display("FAIL: RX adapter testbench timeout");
    $finish;
end

endmodule
