`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.10.2026 15:29:32
// Design Name: 
// Module Name: alarm_uart_reporter
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
module alarm_uart_reporter #(
    parameter integer CLK_FREQ  = 100_000_000,
    parameter integer BAUD_RATE = 115200
)(
    input  wire clk,
    input  wire rst,
    input  wire alarm_event,

    output wire uart_tx_pin,
    output wire uart_busy
);

    localparam [4:0] LAST_CHAR = 5'd15;

    reg alarm_event_d;
    reg pending;
    reg sending;

    reg [4:0] char_index;
    reg [7:0] tx_data;
    reg tx_start;

    wire tx_busy;
    wire tx_done;

    wire new_event = alarm_event && !alarm_event_d;
    function [7:0] message_byte;
    input [4:0] index;
    begin
        case (index)
            0:  message_byte = "S";
            1:  message_byte = "E";
            2:  message_byte = "I";
            3:  message_byte = "Z";
            4:  message_byte = "U";
            5:  message_byte = "R";
            6:  message_byte = "E";
            7:  message_byte = " ";
            8:  message_byte = "A";
            9:  message_byte = "L";
            10: message_byte = "E";
            11: message_byte = "R";
            12: message_byte = "T";
            13: message_byte = "!";
            14: message_byte = 8'h0D;
            15: message_byte = 8'h0A;
            default: message_byte = 8'h20;
        endcase
    end
endfunction

    uart_tx #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) uart_inst (
        .clk(clk),
        .rst(rst),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx(uart_tx_pin),
        .tx_busy(tx_busy),
        .tx_done(tx_done)
    );

    assign uart_busy = tx_busy | sending | pending;

    always @(posedge clk) begin
        if (rst) begin
            alarm_event_d <= 1'b0;
            pending       <= 1'b0;
            sending       <= 1'b0;
            char_index    <= 0;
            tx_data       <= 0;
            tx_start      <= 1'b0;
        end else begin
            alarm_event_d <= alarm_event;
            tx_start <= 1'b0;
            if (new_event)
                pending <= 1'b1;

            if (!sending && !tx_busy && (pending || new_event)) begin
                sending    <= 1'b1;
                char_index <= 0;
                tx_data    <= message_byte(0);
                tx_start   <= 1'b1;
                pending    <= 1'b0;
            end else if (sending && tx_done) begin
                if (char_index == LAST_CHAR) begin
                    sending <= 1'b0;
                end else begin
                    char_index <= char_index + 1'b1;
                    tx_data <= message_byte(char_index + 1'b1);
                    tx_start <= 1'b1;
                end
            end
        end
    end

endmodule