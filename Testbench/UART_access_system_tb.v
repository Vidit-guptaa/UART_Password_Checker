`timescale 1ns/1ps

module UART_access_system_tb;

    localparam CLK_FREQ  = 50000000;
    localparam BAUD_RATE = 9600;

    reg clk;
    reg reset;

    // Host transmitter inputs
    reg        host_start;
    reg [7:0]  host_data;

    wire host_tx;
    wire host_busy;

    // Password system outputs
    wire system_tx;
    wire unlocked;
    wire tx_busy;
    wire parity_error;
    wire framing_error;
    wire rx_overflow;

    // Host receiver outputs
    wire [7:0] host_rx_data;
    wire       host_rx_valid;
    wire       host_parity_error;
    wire       host_framing_error;

    // External UART transmitter
    UART_tx #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) host_transmitter (
        .clk     (clk),
        .reset   (reset),
        .start   (host_start),
        .data_in (host_data),
        .tx      (host_tx),
        .busy    (host_busy)
    );

    // Design under test
	UART_access_system #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE),
        .OVERSAMPLE(16),
        .TX_FIFO_DEPTH(4),
        .RX_FIFO_DEPTH(8)
    ) dut (
        .clk           (clk),
        .reset         (reset),
        .rx            (host_tx),
        .tx            (system_tx),
        .unlocked      (unlocked),
        .tx_busy       (tx_busy),
        .parity_error  (parity_error),
        .framing_error (framing_error),
        .rx_overflow   (rx_overflow)
    );

    // External UART receiver
    UART_rx #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE),
        .OVERSAMPLE(16)
    ) host_receiver (
        .clk           (clk),
        .reset         (reset),
        .rx            (system_tx),
        .data_out      (host_rx_data),
        .data_valid    (host_rx_valid),
        .parity_error  (host_parity_error),
        .framing_error (host_framing_error)
    );

    // 50 MHz clock
    initial begin
        clk = 1'b0;
        forever #10 clk = ~clk;
    end

    // Initial reset
    initial begin
        reset      = 1'b1;
        host_start = 1'b0;
        host_data  = 8'b0;

        #40;
        reset = 1'b0;
    end

    // Waveform generation
    initial begin
        $dumpfile("uart_access_system.vcd");
        $dumpvars(1, UART_access_system_tb);
        $dumpvars(1, dut);
        $dumpvars(0, dut.controller);
        $dumpvars(0, dut.rx_adapter);
    end

// Transmit one ASCII bit
task send_uart_byte;
    input [7:0] data;
    begin
        // Wait until the host transmitter is available.
        wait (host_busy === 1'b0);

        @(negedge clk);
        host_data  = data;
        host_start = 1'b1;

        // The transmitter accepts the byte on the rising edge.
        @(negedge clk);
        host_start = 1'b0;

        // Wait for the entire UART frame to finish.
        wait (host_busy === 1'b0);

        $display("Sent UART byte=%h", data);
    end
endtask

//check the response arriving at the host receiver
task check_uart_response;
    input [7:0] expected;
    begin
        // Wait for the host receiver to finish or report an error.
        wait ((host_rx_valid === 1'b1) ||
              (host_parity_error === 1'b1) ||
              (host_framing_error === 1'b1));

        #1;

        if ((host_rx_valid !== 1'b1) ||
            (host_rx_data !== expected) ||
            (host_parity_error !== 1'b0) ||
            (host_framing_error !== 1'b0)) begin

            $display("FAIL: UART response mismatch");
            $display("Expected=%h Got=%h valid=%b",
                     expected, host_rx_data, host_rx_valid);
            $display("parity_error=%b framing_error=%b",
                     host_parity_error, host_framing_error);
            $finish;
        end

        $display("PASS: UART response=%h", host_rx_data);
    end
endtask

//Main Sequence
initial begin
    @(negedge reset);

    // Send L1234 through the host UART transmitter.
    send_uart_byte(8'h4C); // L
    send_uart_byte(8'h31); // 1
    send_uart_byte(8'h32); // 2
    send_uart_byte(8'h33); // 3
    send_uart_byte(8'h34); // 4

    // The system should return G for a successful login.
    check_uart_response(8'h47); // G

    if (unlocked !== 1'b1) begin
        $display("FAIL: Successful login did not unlock access");
        $finish;
    end

    $display("PASS: UART login successful");

// Send an incorrect password: L1235
send_uart_byte(8'h4C); // L
send_uart_byte(8'h31); // 1
send_uart_byte(8'h32); // 2
send_uart_byte(8'h33); // 3
send_uart_byte(8'h35); // 5

check_uart_response(8'h44); // D

if (unlocked !== 1'b0) begin
    $display("FAIL: Incorrect password did not lock access");
    $finish;
end

$display("PASS: UART incorrect password denied");

// Confirm access is locked after the failed login.
send_uart_byte(8'h53);       // S
check_uart_response(8'h4B);   // K

// Log in again.
send_uart_byte(8'h4C); // L
send_uart_byte(8'h31); // 1
send_uart_byte(8'h32); // 2
send_uart_byte(8'h33); // 3
send_uart_byte(8'h34); // 4

check_uart_response(8'h47); // G

// Confirm access is unlocked.
send_uart_byte(8'h53);       // S
check_uart_response(8'h55);  // U

// Log out and confirm the system is locked.
send_uart_byte(8'h4F);       // O
check_uart_response(8'h4F);   // O

if (unlocked !== 1'b0) begin
    $display("FAIL: Logout did not lock access");
    $finish;
end

send_uart_byte(8'h53);       // S
check_uart_response(8'h4B);  // K

$display("PASS: UART status and logout");

// Send an unsupported command.
send_uart_byte(8'h58); // X

check_uart_response(8'h45); // E

if (unlocked !== 1'b0) begin
    $display("FAIL: Invalid command changed access state");
    $finish;
end

$display("PASS: UART invalid command rejected");

// Incomplete login
send_uart_byte(8'h4C); // L
send_uart_byte(8'h31); // 1
send_uart_byte(8'h32); // 2

// Reset while the controller is waiting for two more digits.
@(negedge clk);
reset = 1'b1;

repeat (3) @(negedge clk);
reset = 1'b0;

// Check that access is locked.
if (unlocked !== 1'b0) begin
    $display("FAIL: Reset did not lock access");
    $finish;
end

send_uart_byte(8'h53); // S
check_uart_response(8'h4B); // K - Locked

$display("PASS: Reset cleared partial password");

// Verify login works after reset.
send_uart_byte(8'h4C); // L
send_uart_byte(8'h31); // 1
send_uart_byte(8'h32); // 2
send_uart_byte(8'h33); // 3
send_uart_byte(8'h34); // 4

check_uart_response(8'h47); // G

if (unlocked !== 1'b1) begin
    $display("FAIL: Login after reset did not unlock access");
    $finish;
end

$display("PASS: UART login after reset");

    $finish;
end

initial begin
    #45000000; 
    $display("FAIL: UART access system timeout");
    $finish;
end

endmodule
