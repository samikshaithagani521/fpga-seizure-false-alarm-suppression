`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.10.2026 15:34:57
// Design Name: 
// Module Name: tb_uart_interface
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


module tb_uart_interface;

    localparam integer CLK_FREQ  = 1000;
    localparam integer BAUD_RATE = 100;

    localparam integer CLK_PERIOD_NS = 10;
    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;
    localparam integer BIT_PERIOD_NS = CLK_PERIOD_NS * CLKS_PER_BIT;

    reg clk = 1'b0;
    reg rst = 1'b1;
    reg alarm_event = 1'b0;

    wire uart_tx_pin;
    wire uart_busy;

    integer i;
    reg [7:0] received_byte;

    alarm_uart_reporter #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) dut (
        .clk(clk),
        .rst(rst),
        .alarm_event(alarm_event),
        .uart_tx_pin(uart_tx_pin),
        .uart_busy(uart_busy)
    );

    always #(CLK_PERIOD_NS / 2) clk = ~clk;

    function [7:0] expected_byte;
    input integer index;
    begin
        case (index)
            0:  expected_byte = "S";
            1:  expected_byte = "E";
            2:  expected_byte = "I";
            3:  expected_byte = "Z";
            4:  expected_byte = "U";
            5:  expected_byte = "R";
            6:  expected_byte = "E";
            7:  expected_byte = " ";
            8:  expected_byte = "A";
            9:  expected_byte = "L";
            10: expected_byte = "E";
            11: expected_byte = "R";
            12: expected_byte = "T";
            13: expected_byte = "!";
            14: expected_byte = 8'h0D; // Carriage return
            15: expected_byte = 8'h0A; // Line feed
            default: expected_byte = 8'h00;
        endcase
    end
endfunction

    task receive_uart_byte;
        output reg [7:0] rx_byte;
        integer b;
        begin
            @(negedge uart_tx_pin);

            #(BIT_PERIOD_NS + BIT_PERIOD_NS/2);

            for (b = 0; b < 8; b = b + 1) begin
                rx_byte[b] = uart_tx_pin;
                #BIT_PERIOD_NS;
            end

            if (uart_tx_pin !== 1'b1) begin
                $display("FAIL: UART stop bit is not high");
                $finish;
            end
        end
    endtask

    initial begin
        $display("Starting UART interface test");

        repeat (4) @(negedge clk);
        rst = 1'b0;

        @(negedge clk);
        alarm_event = 1'b1;

        @(negedge clk);
        alarm_event = 1'b0;

        for (i = 0; i < 16; i = i + 1) begin
            receive_uart_byte(received_byte);

            $display("Byte %0d = 0x%02h", i, received_byte);

            if (received_byte !== expected_byte(i)) begin
                $display("FAIL: Incorrect UART byte at index %0d", i);
                $display("Expected 0x%02h, got 0x%02h",
                         expected_byte(i), received_byte);
                $finish;
            end
        end

        $display("PASS: All UART bytes are correct");

        wait (uart_busy == 1'b0);
        $display("UART interface test completed");
        $finish;
    end

    initial begin
        #500000;
        $display("FAIL: UART test timed out");
        $finish;
    end
endmodule
