`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.10.2026 15:36:04
// Design Name: 
// Module Name: tb_persistence_filter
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
module tb_persistence_filter;
    reg clk = 0, rst = 1, window_valid = 0, history_clear = 0, classifier_positive = 0;
    wire persistence_positive;
    integer errors = 0;

    persistence_filter #(.M(5), .N(3)) dut (
        .clk(clk), .rst(rst), .window_valid(window_valid),
        .history_clear(history_clear), .classifier_positive(classifier_positive),
        .persistence_positive(persistence_positive));

    always #5 clk = ~clk;

    task win(input c, input expected);
        begin
            @(negedge clk);
            classifier_positive = c;
            window_valid = 1;
            @(negedge clk);
            window_valid = 0;
            if (persistence_positive !== expected) begin
                errors = errors + 1;
                $display("FAIL: input=%b got=%b expected=%b", c, persistence_positive, expected);
            end
        end
    endtask

    task reset_filter;
        begin
            @(negedge clk); rst = 1;
            @(negedge clk); rst = 0;
        end
    endtask

    initial begin
        repeat (3) @(negedge clk);
        rst = 0;

        win(0,0); win(1,0); win(0,0); win(0,0); win(0,0); win(0,0);

        reset_filter;
        win(1,0); win(1,0); win(1,1);

        reset_filter;
        win(1,0); win(0,0); win(1,0); win(0,0); win(1,1);

        reset_filter;
        win(1,0); win(1,0);
        @(negedge clk); history_clear = 1;
        @(negedge clk); history_clear = 0;
        win(1,0); 

        if (errors == 0) $display("ALL PERSISTENCE TESTS PASSED");
        else $display("PERSISTENCE TESTBENCH FAILED: %0d errors", errors);
        $finish;
    end
endmodule
