`timescale 1ns/1ps

module password_controller (
    input  wire       clk,
    input  wire       reset,

    // Incoming byte
    input  wire [7:0] data_in,
    input  wire       in_valid,
    output wire       in_ready,

    // Outgoing response
    output reg  [7:0] response_data,
    output reg        response_valid,
    input  wire       response_ready,

    // Current access status
    output reg        unlocked
);

    localparam [1:0] S_COMMAND = 2'd0,
                     S_DIGIT   = 2'd1,
                     S_VERIFY  = 2'd2,
                     S_RESPOND = 2'd3;

    reg [1:0] state;
    reg [1:0] digit_index;
    reg       mismatch;

    wire [7:0] expected_digit;

    assign expected_digit = (digit_index == 2'd0) ? 8'h31 :
                            (digit_index == 2'd1) ? 8'h32 :
                            (digit_index == 2'd2) ? 8'h33 :
                                                    8'h34 ;

    assign in_ready = (state == S_COMMAND) ||
                      (state == S_DIGIT);

    always @(posedge clk or posedge reset) begin
    if (reset) begin
        state          <= S_COMMAND;
        digit_index    <= 0;
        mismatch       <= 1'b0;
        unlocked       <= 1'b0;
        response_data  <= 8'b0;
        response_valid <= 1'b0;
    end 
    else begin
        case (state)

            S_COMMAND: begin
                if (in_valid && in_ready) begin
                    case (data_in)

                        8'h4C: begin // L - Login
                            digit_index <= 0;
                            mismatch    <= 1'b0;
                            state       <= S_DIGIT;
                        end

                        8'h53: begin // S - Status
                            response_data  <= unlocked ? 8'h55 : 8'h4B;
                            response_valid <= 1'b1;
                            state          <= S_RESPOND;
                        end

                        8'h4F: begin // O - Logout
                            unlocked       <= 1'b0;
                            response_data  <= 8'h4F;
                            response_valid <= 1'b1;
                            state          <= S_RESPOND;
                        end

                        default: begin // Invalid command
                            response_data  <= 8'h45;
                            response_valid <= 1'b1;
                            state          <= S_RESPOND;
                        end

                    endcase
                end
            end

            S_DIGIT: begin
                if (in_valid && in_ready) begin
                    if (data_in != expected_digit)
                        mismatch <= 1'b1;

                    if (digit_index == 2'd3) begin
                        state <= S_VERIFY;
                    end else begin
                        digit_index <= digit_index + 1'b1;
                    end
                end
            end

            S_VERIFY: begin
                if (!mismatch) begin
                    unlocked      <= 1'b1;
                    response_data <= 8'h47; // G
                end else begin
                    unlocked      <= 1'b0;
                    response_data <= 8'h44; // D
                end

                response_valid <= 1'b1;
                state          <= S_RESPOND;
            end

            S_RESPOND: begin
                if (response_valid && response_ready) begin
                    response_valid <= 1'b0;
                    state          <= S_COMMAND;
                end
            end

            default: begin
                state          <= S_COMMAND;
                unlocked       <= 1'b0;
                mismatch       <= 1'b0;
                digit_index    <= 0;
                response_valid <= 1'b0;
            end
        endcase
    end
    end

endmodule
