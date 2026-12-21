`timescale 1ns/1ps

module password_controller_tb;

    reg clk;
    reg reset;

    reg [7:0] data_in;
    reg       in_valid;
    wire      in_ready;

    wire [7:0] response_data;
    wire       response_valid;
    reg        response_ready;

    wire unlocked;

    password_controller dut (
        .clk            (clk),
        .reset          (reset),
        .data_in        (data_in),
        .in_valid       (in_valid),
        .in_ready       (in_ready),
        .response_data  (response_data),
        .response_valid (response_valid),
        .response_ready (response_ready),
        .unlocked       (unlocked)
    );

    // 50 MHz clock
    initial begin
        clk = 1'b0;
        forever #10 clk = ~clk;
    end

    // Initial reset
    initial begin
        reset          = 1'b1;
        data_in        = 8'b0;
        in_valid       = 1'b0;
        response_ready = 1'b0;

        #40;
        reset = 1'b0;
    end

//Send one ASCII Byte
task send_byte;
    input [7:0] byte_data;
    begin
        @(negedge clk);

        data_in  = byte_data;
        in_valid = 1'b1;

        // Wait for a rising edge where the byte is accepted.
        @(posedge clk);

        while (in_ready !== 1'b1)
            @(posedge clk);

        // Remove the request after acceptance.
        @(negedge clk);
        in_valid = 1'b0;
    end
endtask

//Check if the expected response matches
task check_response;
    input [7:0] expected;
    input integer stall_cycles;
    integer i;
    begin
        // Wait for the controller to produce a response.
        wait (response_valid === 1'b1);
        @(negedge clk);

        // Check the initial response.
        if (response_data !== expected) begin
            $display("FAIL: Expected=%h Got=%h",
                     expected, response_data);
            $finish;
        end

        // Keep ready low to test backpressure.
        repeat (stall_cycles) begin
            @(negedge clk);

            if ((response_valid !== 1'b1) ||
                (response_data !== expected)) begin
                $display("FAIL: Response changed while stalled");
                $finish;
            end
        end

        // Accept the response on the next rising edge.
        response_ready = 1'b1;
        @(negedge clk);
        response_ready = 1'b0;

        // The controller should clear valid after acceptance.
        if (response_valid !== 1'b0) begin
            $display("FAIL: Response was not cleared");
            $finish;
        end

        $display("PASS: Response=%h", expected);
    end
endtask

//Testing a successful login
initial begin
    @(negedge reset);

    // Send login command and password
    send_byte(8'h4C); // L
    send_byte(8'h31); // 1
    send_byte(8'h32); // 2
    send_byte(8'h33); // 3
    send_byte(8'h34); // 4

    // Expect G, with response_ready held low for 5 cycles
    check_response(8'h47, 5);

    if (unlocked !== 1'b1) begin
        $display("FAIL: Successful login did not unlock access");
        $finish;
    end

    $display("PASS: Successful login");

    //Unsuccessful Login
    send_byte(8'h4C); // L
    send_byte(8'h31); // 1
    send_byte(8'h32); // 2
    send_byte(8'h33); // 3
    send_byte(8'h35); // 5 instead of 4

    // Expect D for denied access
    check_response(8'h44, 3);

    if (unlocked !== 1'b0) begin
        $display("FAIL: Incorrect password did not lock access");
        $finish;
    end

    $display("PASS: Incorrect password denied");


    // Check status after failed login
    send_byte(8'h53);           // S
    check_response(8'h4B, 2);   // K - Locked
 
    // Log in again
    send_byte(8'h4C);           // L
    send_byte(8'h31);           // 1
    send_byte(8'h32);           // 2
    send_byte(8'h33);           // 3
    send_byte(8'h34);           // 4

    check_response(8'h47, 2);   // G - Granted

    // Check unlocked status
    send_byte(8'h53);           // S
    check_response(8'h55, 2);   // U - Unlocked

    // Log out
    send_byte(8'h4F);           // O
    check_response(8'h4F, 2);   // O - Logout successful

    if (unlocked !== 1'b0) begin
        $display("FAIL: Logout did not lock access");
    end
    $display("PASS: Status and logout");

    // Test an invalid command
    send_byte(8'h58);          // X
    check_response(8'h45, 3);  // E - Error

    if (unlocked !== 1'b0) begin
        $display("FAIL: Invalid command changed access state");
        $finish;
    end

    $display("PASS: Invalid command rejected");

    // Test mismatch on the first digit
    send_byte(8'h4C); // L
    send_byte(8'h39); // 9 instead of 1
    send_byte(8'h32); // 2
    send_byte(8'h33); // 3
    send_byte(8'h34); // 4

    check_response(8'h44, 3); // D

    if (unlocked !== 1'b0) begin
        $display("FAIL: Early mismatch allowed access");
        $finish;
    end

    $display("PASS: Early mismatch retained");
    $finish;
end

    initial begin
        #10000;
        $display("FAIL: Password controller timeout");
        $finish;
    end

    initial begin
        $dumpfile("password_controller.vcd");
        $dumpvars(0, password_controller_tb);
    end

endmodule
